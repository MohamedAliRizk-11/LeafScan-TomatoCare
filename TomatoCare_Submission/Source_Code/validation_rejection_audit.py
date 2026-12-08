"""Select and hold out an abstention rule using VALIDATION only (never TEST)."""
import json
import tempfile
import zipfile
from pathlib import Path

import joblib
import numpy as np
from sklearn.metrics import accuracy_score, brier_score_loss
from sklearn.model_selection import train_test_split

from features import extract_features

ROOT = Path(__file__).resolve().parent.parent
ARCHIVE = ROOT / "Dataset" / "TomatoCare_Dataset.zip"
MODEL_PATH = ROOT / "Model" / "tomatocare_logreg.joblib"
OUTPUT = ROOT / "Results" / "prediction_rejection_audit.json"


def main():
    bundle = joblib.load(MODEL_PATH)
    model, classes = bundle["model"], list(bundle["classes"])
    with zipfile.ZipFile(ARCHIVE) as archive, tempfile.TemporaryDirectory(prefix="tomatocare_val_") as td:
        paths, labels = [], []
        for member in sorted(archive.namelist()):
            parts = Path(member.replace("\\", "/")).parts
            if len(parts) < 3 or parts[0] != "val" or parts[1] not in classes:
                continue
            if Path(parts[-1]).suffix.lower() not in {".jpg", ".jpeg", ".png"}:
                continue
            target = Path(td).joinpath(*parts)
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(archive.read(member))
            paths.append(target)
            labels.append(classes.index(parts[1]))
        y = np.asarray(labels, dtype=np.int64)
        X = np.stack([extract_features(str(path)) for path in paths])
    probabilities = model.predict_proba(X)
    predicted = probabilities.argmax(axis=1)
    confidence = probabilities.max(axis=1)
    sorted_probabilities = np.sort(probabilities, axis=1)
    margin = sorted_probabilities[:, -1] - sorted_probabilities[:, -2]
    correct = predicted == y
    calibration_idx, holdout_idx = train_test_split(
        np.arange(len(y)), test_size=0.5, random_state=20261201, stratify=y)

    # Select the highest-coverage (p_top1, top1-top2) gate achieving at least
    # 99% accuracy on the threshold-development half. This is not an OOD FPR.
    c_candidates = np.unique(np.quantile(confidence[calibration_idx], np.linspace(0, 1, 51)))
    m_candidates = np.unique(np.quantile(margin[calibration_idx], np.linspace(0, 1, 51)))
    selected = None
    for c in c_candidates:
        for m in m_candidates:
            accepted = (confidence[calibration_idx] >= c) & (margin[calibration_idx] >= m)
            coverage = float(accepted.mean())
            if coverage == 0:
                continue
            accuracy = float(correct[calibration_idx][accepted].mean())
            if accuracy >= 0.99 and (selected is None or coverage > selected["coverage"]):
                selected = {"min_top1_probability": float(c), "min_top1_margin": float(m),
                            "coverage": coverage, "accepted_accuracy": accuracy}
    if selected is None:
        selected = {"min_top1_probability": 1.01, "min_top1_margin": 1.01,
                    "coverage": 0.0, "accepted_accuracy": None}
    accepted_holdout = ((confidence[holdout_idx] >= selected["min_top1_probability"]) &
                        (margin[holdout_idx] >= selected["min_top1_margin"]))
    holdout_scores = probabilities[holdout_idx]
    onehot = np.eye(len(classes), dtype=np.float64)[y[holdout_idx]]
    ece = 0.0
    for lower in np.linspace(0.0, 1.0, 11)[:-1]:
        upper = lower + 0.1
        mask = (confidence[holdout_idx] >= lower) & (confidence[holdout_idx] < upper if upper < 1 else confidence[holdout_idx] <= upper)
        if mask.any():
            ece += float(mask.mean()) * abs(float(correct[holdout_idx][mask].mean()) - float(confidence[holdout_idx][mask].mean()))
    report = {
        "dataset": "original VALIDATION split only",
        "validation_images": int(len(y)),
        "development_images": int(len(calibration_idx)),
        "held_out_validation_images": int(len(holdout_idx)),
        "selection_rule": "maximize development coverage subject to >=99% accepted accuracy; thresholds searched over p_top1 and p_top1-p_top2 quantiles",
        "thresholds": selected,
        "held_out_validation": {
            "accepted": int(accepted_holdout.sum()), "rejected": int((~accepted_holdout).sum()),
            "coverage": float(accepted_holdout.mean()),
            "accuracy_all": float(accuracy_score(y[holdout_idx], predicted[holdout_idx])),
            "accuracy_accepted": float(correct[holdout_idx][accepted_holdout].mean()) if accepted_holdout.any() else None,
            "false_reject_rate_positive": float((~accepted_holdout).mean()),
        },
        "probability_diagnostics_holdout": {
            "multiclass_brier_score": float(np.mean(np.sum((holdout_scores - onehot) ** 2, axis=1))),
            "top_label_expected_calibration_error_10_bins": ece,
            "mean_top1_probability": float(confidence[holdout_idx].mean()),
            "top1_probability_percentiles": np.quantile(confidence[holdout_idx], [0, .05, .25, .5, .75, .95, 1]).tolist(),
        },
        "limitation": "This positive-only split cannot estimate false acceptance or OOD rejection. Threshold predicts class correctness on PlantVillage-like validation images only.",
    }
    OUTPUT.write_text(json.dumps(report, indent=2), encoding="utf-8")
    print(json.dumps(report, indent=2))


if __name__ == "__main__":
    main()
