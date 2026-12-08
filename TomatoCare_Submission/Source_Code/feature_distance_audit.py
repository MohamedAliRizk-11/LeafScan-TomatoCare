"""Assess a separate centroid-distance OOD screen using TRAIN/VALIDATION only.

This does not fit or alter the production classifier. The screen is deployable
only if deterministic synthetic random noise lies beyond the cutoff and held-out
VALIDATION false rejection stays <=2%; it still cannot establish leaf semantics.
"""
import json
import tempfile
import zipfile
from pathlib import Path

import cv2
import joblib
import numpy as np
from sklearn.model_selection import train_test_split

from features import extract_features

ROOT = Path(__file__).resolve().parent.parent
ARCHIVE = ROOT / "Dataset" / "TomatoCare_Dataset.zip"
MODEL = joblib.load(ROOT / "Model" / "tomatocare_logreg.joblib")
CLASSES = list(MODEL["classes"])


def extract(archive, split, temp):
    rows, labels = [], []
    for member in sorted(archive.namelist()):
        parts = Path(member.replace("\\", "/")).parts
        if len(parts) < 3 or parts[0] != split or parts[1] not in CLASSES:
            continue
        if Path(parts[-1]).suffix.lower() not in {".jpg", ".jpeg", ".png"}:
            continue
        path = Path(temp).joinpath(*parts)
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(archive.read(member))
        rows.append(extract_features(str(path)))
        labels.append(CLASSES.index(parts[1]))
        if len(rows) % 1000 == 0:
            print(split, len(rows), flush=True)
    return np.stack(rows), np.asarray(labels, dtype=int)


def main():
    with zipfile.ZipFile(ARCHIVE) as archive, tempfile.TemporaryDirectory(prefix="tomatocare_distance_") as td:
        X_train, y_train = extract(archive, "train", Path(td) / "train")
        X_val, y_val = extract(archive, "val", Path(td) / "val")
    scaler = MODEL["model"].named_steps["scaler"]
    train_scaled = scaler.transform(X_train).astype(np.float32)
    val_scaled = scaler.transform(X_val).astype(np.float32)
    centers = np.stack([train_scaled[y_train == i].mean(axis=0) for i in range(len(CLASSES))])
    def distances(matrix):
        return np.sqrt(np.min(np.mean((matrix[:, None, :] - centers[None, :, :]) ** 2, axis=2), axis=1))
    val_distance = distances(val_scaled)
    val_probabilities = MODEL["model"].predict_proba(X_val)
    val_prediction = val_probabilities.argmax(axis=1)
    val_confidence = val_probabilities.max(axis=1)
    sorted_probabilities = np.sort(val_probabilities, axis=1)
    val_margin = sorted_probabilities[:, -1] - sorted_probabilities[:, -2]
    confidence_policy = json.loads((ROOT / "Source_Code" / "prediction_policy.json").read_text(encoding="utf-8"))
    dev, hold = train_test_split(np.arange(len(y_val)), test_size=.5, random_state=20261201, stratify=y_val)
    cutoff = float(np.quantile(val_distance[dev], .99))
    noise = np.random.default_rng(42).integers(0, 256, (256, 256, 3), dtype=np.uint8)
    with tempfile.TemporaryDirectory(prefix="tomatocare_noise_") as td:
        noise_path = Path(td) / "noise.png"
        cv2.imwrite(str(noise_path), noise)
        noise_feature = extract_features(str(noise_path)).reshape(1, -1)
    noise_distance = float(distances(scaler.transform(noise_feature).astype(np.float32))[0])
    rejected = val_distance[hold] > cutoff
    combined_accept = ((val_distance[hold] <= cutoff) &
                       (val_confidence[hold] >= confidence_policy["minimum_top1_probability"]) &
                       (val_margin[hold] >= confidence_policy["minimum_top1_margin"]))
    combined_accuracy = (val_prediction[hold][combined_accept] == y_val[hold][combined_accept])
    report = {
        "method": "RMS Euclidean distance in frozen StandardScaler feature space to nearest TRAIN class centroid",
        "fitted_data": "original TRAIN split only; standalone diagnostic centroids, production classifier unchanged",
        "cutoff_source": "99th percentile of half of original VALIDATION split; deterministic stratified 50/50 split",
        "cutoff": cutoff,
        "held_out_validation_count": int(len(hold)),
        "held_out_validation_rejected": int(rejected.sum()),
        "held_out_validation_false_reject_rate_positive": float(rejected.mean()),
        "combined_confidence_and_distance_gate_held_out_validation": {
            "accepted": int(combined_accept.sum()), "rejected": int((~combined_accept).sum()),
            "coverage": float(combined_accept.mean()),
            "false_reject_rate_positive": float((~combined_accept).mean()),
            "accuracy_accepted": float(combined_accuracy.mean()) if combined_accept.any() else None,
        },
        "synthetic_random_noise_distance": noise_distance,
        "synthetic_random_noise_rejected": bool(noise_distance > cutoff),
        "deployable_by_predeclared_criteria": bool(noise_distance > cutoff and rejected.mean() <= .02),
        "limitation": "A positive-only PlantVillage-derived centroid screen is not validated for arbitrary OOD content or tomato species identity.",
    }
    out = ROOT / "Results" / "feature_distance_audit.json"
    out.write_text(json.dumps(report, indent=2), encoding="utf-8")
    if report["deployable_by_predeclared_criteria"]:
        np.savez_compressed(ROOT / "Results" / "feature_centroids.npz", centers=centers, cutoff=np.float64(cutoff))
    print(json.dumps(report, indent=2))


if __name__ == "__main__":
    main()
