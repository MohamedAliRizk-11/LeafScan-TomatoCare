"""Measure frozen-model Train/Validation performance and draw diagnostics.

This script does not access the TEST split and never saves or replaces a model.
Learning-curve points come from temporary clones of the saved pipeline, fit on
stratified subsets of the existing TRAIN split and scored on the existing VAL
split. It therefore does not change the official saved experiment.

Run from the ML project root:
    python .\\Source_Code\\model_diagnostics.py
"""
import csv
import json
import tempfile
import zipfile
from pathlib import Path

import joblib
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from sklearn.base import clone
from sklearn.metrics import (accuracy_score, auc, classification_report,
                             precision_recall_fscore_support, roc_curve)

from features import extract_features


ROOT = Path(__file__).resolve().parent.parent
ARCHIVE = ROOT / "Dataset" / "TomatoCare_Dataset.zip"
MODEL_PATH = ROOT / "Model" / "tomatocare_logreg.joblib"
RESULTS = ROOT / "Results"
SPLITS = ("train", "val")
EXTENSIONS = {".jpg", ".jpeg", ".png", ".bmp", ".tif", ".tiff"}
FRACTIONS = (0.2, 0.4, 0.6, 0.8, 1.0)
COLORS = ["#277DA1", "#F8961E", "#43AA8B", "#F94144", "#9B5DE5",
          "#577590", "#F3722C", "#90BE6D", "#D45087", "#4D908E"]


def font(size=14):
    try:
        return ImageFont.truetype("arial.ttf", size)
    except OSError:
        return ImageFont.load_default()


def draw_line_chart(path, title, x_values, series, y_min=0.0, y_max=1.0,
                    x_label="Training fraction", y_label="Score"):
    width, height = 1200, 760
    left, top, right, bottom = 90, 80, 35, 135
    plot_w, plot_h = width - left - right, height - top - bottom
    image = Image.new("RGB", (width, height), "white")
    draw = ImageDraw.Draw(image)
    draw.text((left, 25), title, fill="#172B27", font=font(24))
    for tick in range(6):
        value = y_min + (y_max - y_min) * tick / 5
        y = top + plot_h - int(plot_h * tick / 5)
        draw.line((left, y, left + plot_w, y), fill="#E3E8E5", width=1)
        draw.text((left - 10, y), "{:.2f}".format(value), fill="#52625C", font=font(12), anchor="rm")
    for index, x_value in enumerate(x_values):
        x = left + int(plot_w * index / max(1, len(x_values) - 1))
        draw.line((x, top, x, top + plot_h), fill="#F0F2F1", width=1)
        draw.text((x, top + plot_h + 12), "{}%".format(int(round(x_value * 100))),
                  fill="#52625C", font=font(12), anchor="mt")
    for s_index, (name, values) in enumerate(series.items()):
        color = COLORS[s_index % len(COLORS)]
        coords = []
        for index, value in enumerate(values):
            x = left + int(plot_w * index / max(1, len(values) - 1))
            bounded = min(max(float(value), y_min), y_max)
            y = top + plot_h - int(plot_h * (bounded - y_min) / max(y_max - y_min, 1e-9))
            coords.append((x, y))
        if len(coords) > 1:
            draw.line(coords, fill=color, width=4)
        for x, y in coords:
            draw.ellipse((x - 5, y - 5, x + 5, y + 5), fill=color)
    legend_x, legend_y = left, height - 45
    for index, name in enumerate(series):
        x = legend_x + index * 300
        draw.line((x, legend_y, x + 28, legend_y), fill=COLORS[index % len(COLORS)], width=4)
        draw.text((x + 38, legend_y), name, fill="#26342F", font=font(13), anchor="lm")
    draw.text((left + plot_w // 2, height - 10), x_label, fill="#26342F", font=font(13), anchor="ms")
    image.save(path)


def draw_per_class(classes, metrics, output_path):
    width, height = 1600, 950
    left, top, right, bottom = 80, 80, 25, 300
    plot_w, plot_h = width - left - right, height - top - bottom
    image = Image.new("RGB", (width, height), "white")
    draw = ImageDraw.Draw(image)
    draw.text((left, 25), "Validation Per-class Precision, Recall and F1", fill="#172B27", font=font(24))
    for tick in range(6):
        y = top + plot_h - int(plot_h * tick / 5)
        draw.line((left, y, left + plot_w, y), fill="#E3E8E5", width=1)
        draw.text((left - 10, y), "{:.1f}".format(tick / 5), fill="#52625C", font=font(12), anchor="rm")
    colors = {"precision": "#277DA1", "recall": "#F8961E", "f1": "#43AA8B"}
    cluster_w = plot_w / len(classes)
    group_w, series_count = cluster_w * 0.82, 3
    bar_w = group_w / series_count
    for class_index, class_name in enumerate(classes):
        base_x = left + class_index * cluster_w + (cluster_w - group_w) / 2
        for j, key in enumerate(("precision", "recall", "f1")):
            value = metrics[class_index][key]
            x0, x1 = int(base_x + j * bar_w), int(base_x + (j + 1) * bar_w - 2)
            y0 = top + plot_h - int(plot_h * value)
            draw.rectangle((x0, y0, x1, top + plot_h), fill=colors[key])
        draw.multiline_text((left + (class_index + 0.5) * cluster_w, top + plot_h + 10),
                            class_name.replace("_", "\n"), fill="#26342F", font=font(11),
                            anchor="ma", align="center", spacing=1)
    for index, key in enumerate(("precision", "recall", "f1")):
        x = left + index * 150
        draw.rectangle((x, height - 37, x + 15, height - 23), fill=colors[key])
        draw.text((x + 22, height - 30), key.title(), fill="#26342F", font=font(12), anchor="lm")
    image.save(output_path)


def load_split(zf, split, classes, temporary_root):
    paths, labels = [], []
    member_map = []
    for name in zf.namelist():
        parts = Path(name.replace("\\", "/")).parts
        if len(parts) >= 3 and parts[0] == split and parts[1] in classes and not name.endswith("/"):
            if Path(parts[-1]).suffix.lower() in EXTENSIONS:
                member_map.append((name, parts, classes.index(parts[1])))
    member_map.sort(key=lambda item: item[0])
    for index, (name, parts, label) in enumerate(member_map, 1):
        destination = temporary_root.joinpath(*parts)
        destination.parent.mkdir(parents=True, exist_ok=True)
        with zf.open(name) as source, open(str(destination), "wb") as target:
            target.write(source.read())
        paths.append(destination)
        labels.append(label)
        if index % 1000 == 0:
            print("Extracted {} {} images".format(index, split), flush=True)
    return paths, np.asarray(labels, dtype=np.int64)


def extract_matrix(paths, split):
    rows = []
    for index, path in enumerate(paths, 1):
        feature = extract_features(str(path))
        if feature.shape != (2306,):
            raise ValueError("{} returned {} features instead of 2306".format(path, feature.size))
        rows.append(feature)
        if index % 500 == 0:
            print("Extracted features for {} {}/{}".format(split, index, len(paths)), flush=True)
    return np.stack(rows)


def stratified_indices(y, fraction, seed=42):
    rng = np.random.default_rng(seed)
    selected = []
    for class_index in np.unique(y):
        indices = np.flatnonzero(y == class_index)
        rng.shuffle(indices)
        count = max(1, int(round(len(indices) * fraction)))
        selected.extend(indices[:count].tolist())
    return np.asarray(sorted(selected), dtype=np.int64)


def main():
    bundle = joblib.load(str(MODEL_PATH))
    model = bundle["model"]
    classes = list(bundle["classes"])
    if int(model.n_features_in_) != 2306:
        raise ValueError("Saved model does not accept 2306 features.")
    RESULTS.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="tomatocare_train_val_") as temp_dir:
        temp_root = Path(temp_dir)
        with zipfile.ZipFile(str(ARCHIVE)) as zf:
            train_paths, y_train = load_split(zf, "train", classes, temp_root)
            val_paths, y_val = load_split(zf, "val", classes, temp_root)
        x_train = extract_matrix(train_paths, "train")
        x_val = extract_matrix(val_paths, "val")

    # These predictions use the frozen scaler and classifier as saved.
    y_train_pred = model.predict(x_train)
    y_val_pred = model.predict(x_val)
    labels = list(range(len(classes)))
    train_accuracy = float(accuracy_score(y_train, y_train_pred))
    val_accuracy = float(accuracy_score(y_val, y_val_pred))
    train_report = classification_report(y_train, y_train_pred, labels=labels,
                                         target_names=classes, digits=4, zero_division=0)
    val_report = classification_report(y_val, y_val_pred, labels=labels,
                                       target_names=classes, digits=4, zero_division=0)
    precision, recall, f1, support = precision_recall_fscore_support(
        y_val, y_val_pred, labels=labels, zero_division=0)
    per_class = [{"class": name, "precision": float(precision[i]), "recall": float(recall[i]),
                  "f1": float(f1[i]), "support": int(support[i])}
                 for i, name in enumerate(classes)]

    train_curve, val_curve, sizes = [], [], []
    for point, fraction in enumerate(FRACTIONS):
        indices = stratified_indices(y_train, fraction, seed=42 + point)
        diagnostic_model = clone(model)
        diagnostic_model.fit(x_train[indices], y_train[indices])
        train_curve.append(float(accuracy_score(y_train[indices], diagnostic_model.predict(x_train[indices]))))
        val_curve.append(float(accuracy_score(y_val, diagnostic_model.predict(x_val))))
        sizes.append(int(len(indices)))
        print("Learning curve {:.0f}%: {} samples, train {:.4f}, validation {:.4f}".format(
            fraction * 100, len(indices), train_curve[-1], val_curve[-1]), flush=True)

    # Multiclass one-vs-rest ROC-AUC uses only existing validation examples.
    probabilities = np.asarray(model.predict_proba(x_val))
    roc_data = {}
    roc_curves = []
    for class_index, class_name in enumerate(classes):
        binary_truth = (y_val == class_index).astype(np.uint8)
        false_positive, true_positive, _ = roc_curve(binary_truth, probabilities[:, class_index])
        class_auc = float(auc(false_positive, true_positive))
        roc_data[class_name] = class_auc
        roc_curves.append((false_positive, true_positive))

    payload = {
        "model_path": str(MODEL_PATH), "model_loaded_without_refitting": True,
        "features": 2306, "train_samples": int(len(y_train)), "validation_samples": int(len(y_val)),
        "saved_model_train_accuracy": train_accuracy,
        "saved_model_validation_accuracy": val_accuracy,
        "accuracy_gap_train_minus_validation": train_accuracy - val_accuracy,
        "train_report": train_report, "validation_report": val_report,
        "validation_per_class": per_class,
        "diagnostic_learning_curve": {
            "method": "stratified subsets of existing training split; cloned pipeline; validation split fixed",
            "fractions": list(FRACTIONS), "train_samples": sizes,
            "train_accuracy": train_curve, "validation_accuracy": val_curve,
        },
        "validation_ovr_roc_auc_by_class": roc_data,
        "validation_macro_ovr_roc_auc": float(np.mean(list(roc_data.values()))),
    }
    with open(RESULTS / "train_validation_diagnostics.json", "w", encoding="utf-8") as stream:
        json.dump(payload, stream, indent=2)
    with open(RESULTS / "classification_report_train.txt", "w", encoding="utf-8") as stream:
        stream.write(train_report)
    with open(RESULTS / "classification_report_validation.txt", "w", encoding="utf-8") as stream:
        stream.write(val_report)
    with open(RESULTS / "learning_curve.csv", "w", newline="", encoding="utf-8") as stream:
        writer = csv.writer(stream)
        writer.writerow(["fraction", "n_train", "train_accuracy", "validation_accuracy"])
        writer.writerows(zip(FRACTIONS, sizes, train_curve, val_curve))
    draw_line_chart(RESULTS / "learning_curve.png", "Diagnostic Learning Curve (Accuracy)", FRACTIONS,
                    {"Train subset": train_curve, "Validation": val_curve}, y_min=0.5, y_max=1.0)
    draw_per_class(classes, per_class, RESULTS / "per_class_metrics_validation.png")

    # Draw actual validation ROC curves as one-vs-rest; every curve uses a model score.
    width, height, left, top, right, bottom = 1050, 800, 85, 70, 30, 200
    plot_w, plot_h = width - left - right, height - top - bottom
    image = Image.new("RGB", (width, height), "white")
    draw = ImageDraw.Draw(image)
    draw.text((left, 22), "Validation One-vs-Rest ROC Curves", fill="#172B27", font=font(22))
    for tick in range(6):
        x = left + int(plot_w * tick / 5)
        y = top + plot_h - int(plot_h * tick / 5)
        draw.line((x, top, x, top + plot_h), fill="#E3E8E5", width=1)
        draw.line((left, y, left + plot_w, y), fill="#E3E8E5", width=1)
        draw.text((x, top + plot_h + 8), "{:.1f}".format(tick / 5), fill="#52625C", font=font(11), anchor="mt")
        draw.text((left - 8, y), "{:.1f}".format(tick / 5), fill="#52625C", font=font(11), anchor="rm")
    draw.line((left, top + plot_h, left + plot_w, top), fill="#AEB9B4", width=2)
    for index, (fpr, tpr) in enumerate(roc_curves):
        points = [(left + int(plot_w * float(x)), top + plot_h - int(plot_h * float(y)))
                  for x, y in zip(fpr, tpr)]
        if len(points) > 1:
            draw.line(points, fill=COLORS[index % len(COLORS)], width=2)
    for index, class_name in enumerate(classes):
        col, row = index % 2, index // 2
        x = left + col * 475
        y = height - 82 + row * 15
        draw.line((x, y, x + 20, y), fill=COLORS[index % len(COLORS)], width=3)
        draw.text((x + 28, y), "{} (AUC {:.3f})".format(class_name, roc_data[class_name]),
                  fill="#26342F", font=font(11), anchor="lm")
    image.save(RESULTS / "roc_curves_validation.png")

    print("Saved-model accuracy: train {:.4f}, validation {:.4f}".format(train_accuracy, val_accuracy))
    print("Train-validation accuracy gap: {:.4f}".format(train_accuracy - val_accuracy))
    print("Validation macro one-vs-rest ROC-AUC: {:.4f}".format(payload["validation_macro_ovr_roc_auc"]))
    print("Saved reports and charts to {}".format(RESULTS))


if __name__ == "__main__":
    main()
