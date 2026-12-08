"""One-pass Phase 2 analysis: rejection causes and predeclared tradeoffs.
Reads TRAIN only for centroids and VALIDATION only for thresholds/evaluation.
Never reads TEST and never fits/serializes the production classifier.
"""
import csv, json, tempfile, zipfile
from pathlib import Path

import cv2, joblib, numpy as np
from PIL import Image, ImageDraw, ImageFont
from sklearn.model_selection import train_test_split

from features import extract_features
from input_validation import validate_image

ROOT = Path(__file__).resolve().parent.parent
ARCHIVE = ROOT / "Dataset" / "TomatoCare_Dataset.zip"
MODEL = joblib.load(ROOT / "Model" / "tomatocare_logreg.joblib")
CLASSES = list(MODEL["classes"])
POLICY = json.loads((ROOT / "Source_Code" / "prediction_policy.json").read_text(encoding="utf-8"))
REF = np.load(ROOT / "Source_Code" / "feature_centroids.npz", allow_pickle=False)
CENTERS, DIST_CUTOFF = REF["centers"], float(REF["cutoff"])
RESULTS = ROOT / "Results"
SEED = 20261201


def main():
    rows = []
    with zipfile.ZipFile(ARCHIVE) as z, tempfile.TemporaryDirectory(prefix="tomatocare_phase2_") as td:
        members = []
        for name in sorted(z.namelist()):
            parts = Path(name.replace("\\", "/")).parts
            if len(parts) >= 3 and parts[0] == "val" and parts[1] in CLASSES and Path(parts[-1]).suffix.lower() in {".jpg", ".jpeg", ".png"}:
                members.append((name, parts, CLASSES.index(parts[1])))
        y = np.asarray([item[2] for item in members], dtype=np.int64)
        dev, hold = train_test_split(np.arange(len(y)), test_size=.5, random_state=SEED, stratify=y)
        dev_set, hold_set = set(dev.tolist()), set(hold.tolist())
        for ix, (name, parts, label) in enumerate(members):
            path = Path(td).joinpath(*parts)
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(z.read(name))
            img = cv2.imread(str(path), cv2.IMREAD_COLOR)
            gray = cv2.cvtColor(img, cv2.COLOR_BGR2GRAY)
            q = validate_image(path)
            feat = extract_features(str(path))
            scaled = MODEL["model"].named_steps["scaler"].transform(feat.reshape(1, -1))[0]
            distance = float(np.min(np.sqrt(np.mean((CENTERS - scaled) ** 2, axis=1))))
            probs = MODEL["model"].predict_proba(feat.reshape(1, -1))[0]
            top = np.argsort(probs)[::-1]
            margin = float(probs[top[0]] - probs[top[1]])
            reason = (q.code if not q.accepted else
                      "out_of_feature_range" if distance > DIST_CUTOFF else
                      "uncertain_prediction" if probs[top[0]] < POLICY["minimum_top1_probability"] or margin < POLICY["minimum_top1_margin"] else "accepted")
            rows.append({"idx": ix, "archive_name": name, "split_part": "development" if ix in dev_set else "heldout",
                "true_class": CLASSES[label], "predicted_class": CLASSES[int(top[0])], "correct": bool(top[0] == label),
                "reason": reason, "gray_mean": float(gray.mean()), "gray_std": float(gray.std()),
                "laplacian_variance": float(cv2.Laplacian(gray, cv2.CV_64F).var()),
                "distance": distance, "top1_probability": float(probs[top[0]]), "margin": margin,
                "accepted_by_quality": q.accepted})
            if (ix + 1) % 500 == 0: print("Analyzed VALIDATION", ix + 1, flush=True)

    # Compare operating points on development only. Freeze 98.5% dev-accuracy
    # policy before reading held-out outcomes; only that policy is then scored.
    gates = {}
    chosen_policy = None
    for target in (.98, .985, .99, .995):
        eligible = [r for r in rows if r["split_part"] == "development" and r["accepted_by_quality"] and r["distance"] <= DIST_CUTOFF]
        candidates = sorted({(r["top1_probability"], r["margin"]) for r in eligible}, reverse=True)
        chosen = None
        for pmin, mmin in candidates:
            accepted = [r for r in eligible if r["top1_probability"] >= pmin and r["margin"] >= mmin]
            if accepted and sum(r["correct"] for r in accepted) / len(accepted) >= target:
                if chosen is None or len(accepted) > chosen["dev_accepted"]:
                    chosen = {"pmin": pmin, "mmin": mmin, "dev_accepted": len(accepted), "dev_accuracy": sum(r["correct"] for r in accepted) / len(accepted)}
        if chosen is None:
            continue
        chosen.update({"target_dev_accuracy": target, "dev_coverage": chosen["dev_accepted"] / len(eligible)})
        gates[str(target)] = {k: v for k, v in chosen.items() if k not in {"pmin", "mmin"}}
        if target == .985:
            chosen_policy = chosen

    if chosen_policy is None:
        raise RuntimeError("Could not select a development policy at 98.5% accuracy.")
    # Freeze operating point using development rows only.
    POLICY["minimum_top1_probability"] = float(chosen_policy["pmin"])
    POLICY["minimum_top1_margin"] = float(chosen_policy["mmin"])
    POLICY["selection_target_development_accuracy"] = 0.985
    POLICY["selection_method"] = "max development coverage at >=98.5% development accuracy; stratified 50/50 validation split seed 20261201"
    policy_paths = [ROOT / "Source_Code" / "prediction_policy.json", Path(r"D:\TomatoCare_API\prediction_policy.json")]
    for policy_path in policy_paths:
        policy_path.write_text(json.dumps(POLICY, indent=2), encoding="utf-8")

    hold = [r for r in rows if r["split_part"] == "heldout"]
    for r in hold:
        r["final_accepted"] = bool(r["accepted_by_quality"] and r["distance"] <= DIST_CUTOFF and
            r["top1_probability"] >= POLICY["minimum_top1_probability"] and r["margin"] >= POLICY["minimum_top1_margin"])
    rej = [r for r in hold if r["reason"] != "accepted"]
    final_accepted = [r for r in hold if r["final_accepted"]]
    by_class = {}
    for cls in CLASSES:
        cr = [r for r in hold if r["true_class"] == cls]
        by_class[cls] = {"n": len(cr), "rejected": sum(r["reason"] != "accepted" for r in cr),
            "rejection_rate": sum(r["reason"] != "accepted" for r in cr) / len(cr),
            "reason_counts": {reason: sum(r["reason"] == reason for r in cr) for reason in sorted({x["reason"] for x in cr})}}
    reason_counts = {reason: sum(r["reason"] == reason for r in rej) for reason in sorted({r["reason"] for r in rej})}
    accepted = [r for r in hold if r["reason"] == "accepted"]
    def moments(items, key):
        a = np.asarray([r[key] for r in items], dtype=float)
        return {"n": int(len(a)), "mean": float(a.mean()), "median": float(np.median(a)), "p10": float(np.quantile(a,.1)), "p90": float(np.quantile(a,.9))}
    report = {"split": "only original VALIDATION; deterministic stratified seed 20261201", "dev_n": len(dev), "holdout_n": len(hold),
        "rejections_holdout": len(rej), "rejection_rule_counts": reason_counts, "per_class": by_class,
        "rejected_image_statistics": {k: moments(rej,k) for k in ("gray_mean","gray_std","laplacian_variance","distance","top1_probability","margin")},
        "accepted_image_statistics": {k: moments(accepted,k) for k in ("gray_mean","gray_std","laplacian_variance","distance","top1_probability","margin")},
        "development_operating_points_only": gates,
        "frozen_policy": {"minimum_top1_probability": POLICY["minimum_top1_probability"], "minimum_top1_margin": POLICY["minimum_top1_margin"], "minimum_feature_distance_max": DIST_CUTOFF, "accepted_holdout": len(final_accepted), "rejected_holdout": len(hold)-len(final_accepted), "coverage": len(final_accepted)/len(hold), "false_rejection_rate_positive": 1-len(final_accepted)/len(hold), "accuracy_accepted": sum(r["correct"] for r in final_accepted)/len(final_accepted) if final_accepted else None},
        "interpretation": "Image statistics are associations with fixed gates, not causal explanations. Dataset backgrounds are controlled; field/camera effects cannot be separated without metadata/negative data."}
    (RESULTS / "phase2_validation_analysis.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
    with (RESULTS / "phase2_rejected_validation.csv").open("w", newline="", encoding="utf-8-sig") as f:
        w = csv.DictWriter(f, fieldnames=list(rej[0].keys())); w.writeheader(); w.writerows(rej)
    # Labeled grid contact sheets, one per rejection rule.
    for reason in reason_counts:
        subset = [r for r in rej if r["reason"] == reason]
        thumbs=[]
        with zipfile.ZipFile(ARCHIVE) as z:
            for r in subset:
                bgr=cv2.imdecode(np.frombuffer(z.read(r["archive_name"]),np.uint8),cv2.IMREAD_COLOR)
                rgb=cv2.cvtColor(bgr,cv2.COLOR_BGR2RGB)
                im=Image.fromarray(rgb); im.thumbnail((112,112))
                tile=Image.new("RGB",(180,150),"white"); tile.paste(im,((180-im.width)//2,0))
                d=ImageDraw.Draw(tile); d.text((3,115),r["true_class"][:25],fill="black")
                d.text((3,132),"p={:.2f} m={:.2f}".format(r["top1_probability"],r["margin"]),fill="black")
                thumbs.append(tile)
        cols=8; rows_n=(len(thumbs)+cols-1)//cols
        sheet=Image.new("RGB",(cols*180,rows_n*150),"#dddddd")
        for i,im in enumerate(thumbs):sheet.paste(im,((i%cols)*180,(i//cols)*150))
        sheet.save(RESULTS / ("phase2_rejected_"+reason+".png"))
    print(json.dumps(report,indent=2))

if __name__ == "__main__": main()
