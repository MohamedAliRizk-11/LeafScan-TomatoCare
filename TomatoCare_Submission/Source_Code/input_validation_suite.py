"""Exercise the input gate and selective prediction on VALIDATION-only data.

Synthetic cases are not substitutes for collected non-tomato leaves/objects.
Set TOMATOCARE_NEGATIVE_TEST_DIR to a consented, labeled folder to run real
non-plant and non-tomato leaf cases. This suite never reads TEST images.
"""
import json
import os
import tempfile
import zipfile
from pathlib import Path

import cv2
import joblib
import numpy as np
from sklearn.model_selection import train_test_split

from features import extract_features
from input_validation import validate_image

ROOT = Path(__file__).resolve().parent.parent
ARCHIVE = ROOT / "Dataset" / "TomatoCare_Dataset.zip"
MODEL_PATH = ROOT / "Model" / "tomatocare_logreg.joblib"
POLICY = json.loads((ROOT / "Source_Code" / "prediction_policy.json").read_text(encoding="utf-8"))
REFERENCE_PATH = ROOT / "Source_Code" / "feature_centroids.npz"
OUTPUT = ROOT / "Results" / "input_validation_suite.json"


def assess(path, model, classes, centers, distance_cutoff):
    quality = validate_image(path)
    if not quality.accepted:
        return {"accepted": False, "reason": quality.code, "message": quality.message}
    feature = np.asarray(extract_features(str(path)), dtype=np.float32)
    if feature.shape != (2306,):
        return {"accepted": False, "reason": "feature_error"}
    scaled = model.named_steps["scaler"].transform(feature.reshape(1, -1))[0]
    distance = float(np.min(np.sqrt(np.mean((centers - scaled) ** 2, axis=1))))
    probs = model.predict_proba(feature.reshape(1, -1))[0]
    top = np.argsort(probs)[::-1]
    margin = float(probs[top[0]] - probs[top[1]])
    shared = {"distance": distance, "top1_probability": float(probs[top[0]]),
              "margin": margin, "suggested_class_for_audit_only": classes[int(top[0])]}
    if distance > distance_cutoff:
        return {"accepted": False, "reason": "out_of_feature_range", **shared}
    if probs[top[0]] < POLICY["minimum_top1_probability"] or margin < POLICY["minimum_top1_margin"]:
        return {"accepted": False, "reason": "uncertain_prediction", **shared}
    return {"accepted": True, "reason": "accepted", "prediction": classes[int(top[0])],
            **shared}


def main():
    bundle = joblib.load(MODEL_PATH)
    model, classes = bundle["model"], list(bundle["classes"])
    with np.load(REFERENCE_PATH, allow_pickle=False) as ref:
        centers, distance_cutoff = ref["centers"], float(ref["cutoff"])
    results = {"synthetic_cases": {}, "validation_positive_holdout": {}, "external_negative_classes": {}}
    with tempfile.TemporaryDirectory(prefix="tomatocare_input_suite_") as td:
        tmp = Path(td)
        base = None
        val_items = []
        with zipfile.ZipFile(ARCHIVE) as archive:
            members = []
            for member in sorted(archive.namelist()):
                parts = Path(member.replace("\\", "/")).parts
                if len(parts) >= 3 and parts[0] == "val" and parts[1] in classes and Path(parts[-1]).suffix.lower() in {".jpg", ".jpeg", ".png"}:
                    members.append((member, parts, classes.index(parts[1])))
            labels = np.asarray([entry[2] for entry in members], dtype=int)
            _, hold = train_test_split(np.arange(len(labels)), test_size=.5, random_state=20261201, stratify=labels)
            hold = set(hold.tolist())
            for i, (member, parts, label) in enumerate(members):
                if i not in hold:
                    continue
                path = tmp.joinpath(*parts)
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_bytes(archive.read(member))
                val_items.append((path, label))
                if base is None:
                    base = cv2.imread(str(path), cv2.IMREAD_COLOR)
        if base is None:
            raise RuntimeError("No validation images found in the archive.")

        fixtures = {
            "solid_black": np.zeros_like(base),
            "solid_white": np.full_like(base, 255),
            "uniform_gray": np.full_like(base, 128),
            "random_noise_synthetic": np.random.default_rng(42).integers(0, 256, base.shape, dtype=np.uint8),
            "severely_blurred_tomato_leaf": cv2.GaussianBlur(base, (101, 101), 20),
        }
        for name, image in fixtures.items():
            image_path = tmp / (name + ".png")
            cv2.imwrite(str(image_path), image)
            results["synthetic_cases"][name] = assess(image_path, model, classes, centers, distance_cutoff)

        per_class = {name: {"accepted": 0, "rejected": 0} for name in classes}
        accepted_correct = accepted_total = rejected_total = 0
        scored = []
        rejection_reasons = {}
        for path, label in val_items:
            outcome = assess(path, model, classes, centers, distance_cutoff)
            per_class[classes[label]]["accepted" if outcome["accepted"] else "rejected"] += 1
            if not outcome["accepted"]:
                rejection_reasons[outcome["reason"]] = rejection_reasons.get(outcome["reason"], 0) + 1
            if outcome["accepted"]:
                accepted_total += 1
                accepted_correct += outcome["prediction"] == classes[label]
                scored.append((outcome["margin"], {**outcome, "true_class": classes[label]}))
            else:
                rejected_total += 1
                if "margin" in outcome:
                    scored.append((outcome["margin"], {**outcome, "true_class": classes[label]}))
        total = len(val_items)
        results["validation_positive_holdout"] = {
            "n": total, "accepted": accepted_total, "rejected": rejected_total,
            "coverage": accepted_total / total,
            "false_reject_rate_positive": rejected_total / total,
            "accuracy_on_accepted": accepted_correct / accepted_total if accepted_total else None,
            "rejection_reasons": rejection_reasons,
            "per_class_counts": per_class,
            "challenging_examples": [item[1] for item in sorted(scored, key=lambda entry: entry[0])[:10]],
        }

    negative_root = os.environ.get("TOMATOCARE_NEGATIVE_TEST_DIR")
    required_groups = ("non_plant", "non_tomato_leaf", "difficult_tomato", "ambiguous_tomato")
    if negative_root and Path(negative_root).is_dir():
        for group in required_groups:
            files = sorted(p for p in (Path(negative_root) / group).rglob("*") if p.suffix.lower() in {".jpg", ".jpeg", ".png"}) if (Path(negative_root) / group).exists() else []
            results["external_negative_classes"][group] = {"available": len(files) > 0, "count": len(files)}
    else:
        results["external_negative_classes"] = {group: {"available": False, "count": 0} for group in required_groups}
    results["negative_dataset_limitation"] = "No collected non-plant or non-tomato images exist in the project dataset. Synthetic cases cannot establish tomato-leaf identification."
    OUTPUT.write_text(json.dumps(results, indent=2), encoding="utf-8")
    print(json.dumps(results, indent=2))


if __name__ == "__main__":
    main()
