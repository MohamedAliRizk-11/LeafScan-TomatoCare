r"""Evaluate the frozen TomatoCare model against the original TEST split.

Run from the project root with:
    python .\Source_Code\evaluate.py

The test images are read from Dataset/TomatoCare_Dataset.zip by default. An
already extracted dataset can be supplied with --data PATH (folder containing
test/<class>/...). This script never fits or saves a model.
"""
import argparse
import csv
import json
import os
import sys
import tempfile
import zipfile
from pathlib import Path

import joblib
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from sklearn.metrics import (accuracy_score, classification_report,
                             confusion_matrix,
                             precision_recall_fscore_support)

from features import extract_features


ROOT = Path(__file__).resolve().parent.parent
MODEL_PATH = ROOT / "Model" / "tomatocare_logreg.joblib"
ZIP_PATH = ROOT / "Dataset" / "TomatoCare_Dataset.zip"
RESULTS_DIR = ROOT / "Results"
IMAGE_EXTENSIONS = {".jpg", ".jpeg", ".png", ".bmp", ".tif", ".tiff"}


def image_paths(data_root, classes):
    """Yield test image paths in saved class order from extracted test data."""
    for class_index, class_name in enumerate(classes):
        class_dir = data_root / "test" / class_name
        if not class_dir.is_dir():
            raise FileNotFoundError("Missing test class directory: {}".format(class_dir))
        files = sorted(p for p in class_dir.iterdir()
                       if p.is_file() and p.suffix.lower() in IMAGE_EXTENSIONS)
        for path in files:
            yield class_index, path


def draw_confusion_matrix(matrix, classes, output_path):
    """Write a compact, dependency-light PNG with counts and row-normalized color."""
    cell = 72
    left, top, right, bottom = 330, 100, 35, 180
    width = left + cell * len(classes) + right
    height = top + cell * len(classes) + bottom
    image = Image.new("RGB", (width, height), "white")
    draw = ImageDraw.Draw(image)
    try:
        font = ImageFont.truetype("arial.ttf", 12)
        small = ImageFont.truetype("arial.ttf", 10)
        title_font = ImageFont.truetype("arial.ttf", 22)
    except OSError:
        font = small = title_font = ImageFont.load_default()
    draw.text((left, 24), "TomatoCare TEST Confusion Matrix (counts)", fill="black", font=title_font)
    maximum = max(1, int(matrix.max()))
    row_totals = np.maximum(matrix.sum(axis=1), 1)
    for i, label in enumerate(classes):
        y = top + i * cell
        draw.text((left - 8, y + 25), label, fill="black", font=small, anchor="rm")
        for j in range(len(classes)):
            x = left + j * cell
            intensity = float(matrix[i, j]) / float(row_totals[i])
            shade = int(255 - 180 * intensity)
            draw.rectangle((x, y, x + cell, y + cell), fill=(shade, shade, 255), outline=(190, 190, 190))
            count = int(matrix[i, j])
            draw.text((x + cell // 2, y + cell // 2), str(count),
                      fill="white" if intensity > 0.55 else "black", font=font, anchor="mm")
    # Wrap long class labels under each column so the full names remain legible.
    for j, label in enumerate(classes):
        x = left + j * cell + cell // 2
        wrapped = label.replace("_", "\n")
        draw.multiline_text((x, top + cell * len(classes) + 8), wrapped,
                            fill="black", font=small, anchor="ma", align="center", spacing=1)
    draw.text((left + cell * len(classes) // 2, height - 28), "Predicted label",
              fill="black", font=font, anchor="mm")
    image.save(output_path)


def evaluate(data_root, model_bundle):
    classes = list(model_bundle["classes"])
    model = model_bundle["model"]
    if int(model.n_features_in_) != 2306:
        raise ValueError("Saved model expects {} features, expected the known 2306.".format(
            model.n_features_in_))
    true_labels, predictions = [], []
    total = 0
    for class_index, path in image_paths(data_root, classes):
        feature_row = extract_features(str(path))
        if feature_row.shape != (model.n_features_in_,):
            raise ValueError("{} produced {} features; model expects {}.".format(
                path, feature_row.size, model.n_features_in_))
        predictions.append(int(model.predict(feature_row.reshape(1, -1))[0]))
        true_labels.append(class_index)
        total += 1
        if total % 250 == 0:
            print("Evaluated {} TEST images...".format(total), flush=True)
    if not total:
        raise ValueError("No TEST images were found.")
    y_true, y_pred = np.asarray(true_labels), np.asarray(predictions)
    labels = list(range(len(classes)))
    accuracy = accuracy_score(y_true, y_pred)
    pm, rm, fm, _ = precision_recall_fscore_support(
        y_true, y_pred, labels=labels, average="macro", zero_division=0)
    pw, rw, fw, _ = precision_recall_fscore_support(
        y_true, y_pred, labels=labels, average="weighted", zero_division=0)
    matrix = confusion_matrix(y_true, y_pred, labels=labels)
    report = classification_report(y_true, y_pred, labels=labels,
                                   target_names=classes, digits=4, zero_division=0)
    return classes, total, accuracy, pm, rm, fm, pw, rw, fw, matrix, report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--data", help="Extracted dataset root with test/<class> folders")
    parser.add_argument("--model", default=str(MODEL_PATH), help="Saved joblib model bundle")
    parser.add_argument("--archive", default=str(ZIP_PATH), help="Original dataset ZIP")
    args = parser.parse_args()

    model_path = Path(args.model)
    if not model_path.is_file():
        print("Evaluation error: model file not found: {}".format(model_path), file=sys.stderr)
        return 2
    try:
        model_bundle = joblib.load(str(model_path))
    except Exception as exc:
        print("Evaluation error: could not load model '{}': {}: {}".format(
            model_path, type(exc).__name__, exc), file=sys.stderr)
        return 2
    if not isinstance(model_bundle, dict) or "model" not in model_bundle or "classes" not in model_bundle:
        print("Evaluation error: the model file is not a TomatoCare bundle.", file=sys.stderr)
        return 2
    classes = list(model_bundle["classes"])
    model = model_bundle["model"]
    print("Loaded saved model: {}".format(args.model))
    print("Pipeline: {}".format(model))
    print("Classes (saved order): {}".format(", ".join(classes)))
    print("Expected feature count: {}".format(model.n_features_in_))

    RESULTS_DIR.mkdir(exist_ok=True)
    try:
        if args.data:
            outcome = evaluate(Path(args.data), model_bundle)
        else:
            archive = Path(args.archive)
            if not archive.is_file():
                raise FileNotFoundError("Dataset archive not found: {}".format(archive))
            # Extract only the TEST split into a temporary directory; training and
            # validation files are never read or evaluated.
            with tempfile.TemporaryDirectory(prefix="tomatocare_test_") as temp_dir:
                with zipfile.ZipFile(str(archive)) as zf:
                    test_members = [name for name in zf.namelist()
                                    if name.startswith("test/") and not name.endswith("/")]
                    if not test_members:
                        raise ValueError("No test/ files found in {}".format(archive))
                    for member in test_members:
                        parts = Path(member.replace("\\", "/")).parts
                        if len(parts) < 3 or parts[1] not in classes:
                            continue
                        destination = Path(temp_dir).joinpath(*parts)
                        destination.parent.mkdir(parents=True, exist_ok=True)
                        with zf.open(member) as source, open(str(destination), "wb") as target:
                            target.write(source.read())
                outcome = evaluate(Path(temp_dir), model_bundle)
    except Exception as exc:
        print("Evaluation error: {}: {}".format(type(exc).__name__, exc), file=sys.stderr)
        return 1

    (classes, count, accuracy, pm, rm, fm, pw, rw, fw, matrix, report) = outcome
    metrics = {
        "test_accuracy": float(accuracy),
        "test_precision_macro": float(pm), "test_recall_macro": float(rm),
        "test_f1_macro": float(fm), "test_precision_weighted": float(pw),
        "test_recall_weighted": float(rw), "test_f1_weighted": float(fw),
        "n_test": int(count), "n_features": int(model.n_features_in_),
        "classes": classes, "evaluation_split": "test",
        "model_path": os.path.relpath(args.model, str(ROOT)),
    }
    with open(RESULTS_DIR / "metrics.json", "w", encoding="utf-8") as stream:
        json.dump(metrics, stream, indent=2)
    with open(RESULTS_DIR / "classification_report_test.txt", "w", encoding="utf-8") as stream:
        stream.write(report)
    with open(RESULTS_DIR / "confusion_matrix_test.csv", "w", newline="", encoding="utf-8") as stream:
        writer = csv.writer(stream)
        writer.writerow([""] + classes)
        for class_name, row in zip(classes, matrix):
            writer.writerow([class_name] + [int(value) for value in row])
    draw_confusion_matrix(matrix, classes, RESULTS_DIR / "confusion_matrix_test.png")

    print("\n=== TEST RESULTS ({} images) ===".format(count))
    print("Accuracy           : {:.2f}%".format(accuracy * 100))
    print("Precision (macro)  : {:.2f}%   (weighted {:.2f}%)".format(pm * 100, pw * 100))
    print("Recall    (macro)  : {:.2f}%   (weighted {:.2f}%)".format(rm * 100, rw * 100))
    print("F1-score  (macro)  : {:.2f}%   (weighted {:.2f}%)".format(fm * 100, fw * 100))
    print("\n" + report)
    print("Saved metrics, report, confusion matrix CSV and PNG in {}".format(RESULTS_DIR))
    return 0


if __name__ == "__main__":
    sys.exit(main())
