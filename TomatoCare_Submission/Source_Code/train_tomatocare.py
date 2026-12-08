"""
TomatoCare AI - tomato leaf disease classification with Logistic Regression ONLY.

Pipeline:
  handcrafted features (features.py) -> StandardScaler -> LogisticRegression
Protocol:
  * fit on TRAIN only
  * hyper-parameter (C) selection on VALIDATION only
  * TEST is loaded and evaluated exactly once, after the model is frozen

Usage:
  python train_tomatocare.py --data /path/to/TomatoCare_Dataset --out outputs
  (expects data/train, data/val, data/test, each with one folder per class)
"""
import argparse, glob, json, os, time, warnings
import numpy as np
import joblib
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from sklearn.linear_model import LogisticRegression
from sklearn.pipeline import Pipeline
from sklearn.preprocessing import StandardScaler
from sklearn.metrics import (accuracy_score, precision_recall_fscore_support,
                             classification_report, confusion_matrix, f1_score)
from features import extract_features

warnings.filterwarnings("ignore")
SEED = 42
C_GRID = [0.03, 0.1, 0.3, 1.0]          # selected on validation only


def load_split(data_dir, split, classes, cache_dir):
    cache = os.path.join(cache_dir, f"{split}.npz")
    if os.path.exists(cache):
        d = np.load(cache)
        return d["X"], d["y"]
    X, y = [], []
    for ci, c in enumerate(classes):
        for f in sorted(glob.glob(os.path.join(data_dir, split, c, "*"))):
            X.append(extract_features(f)); y.append(ci)
        print(f"[{split}] {c}: {len(y)} images so far", flush=True)
    X, y = np.stack(X), np.array(y)
    os.makedirs(cache_dir, exist_ok=True)
    np.savez_compressed(cache, X=X, y=y, classes=np.array(classes))
    return X, y


def plot_cm(cm, classes, path, title):
    fig, ax = plt.subplots(figsize=(10, 8))
    cmn = cm / cm.sum(1, keepdims=True)
    im = ax.imshow(cmn, cmap="Blues", vmin=0, vmax=1)
    ax.set_xticks(range(len(classes))); ax.set_yticks(range(len(classes)))
    ax.set_xticklabels(classes, rotation=60, ha="right", fontsize=8)
    ax.set_yticklabels(classes, fontsize=8)
    for i in range(len(classes)):
        for j in range(len(classes)):
            ax.text(j, i, cm[i, j], ha="center", va="center", fontsize=8,
                    color="white" if cmn[i, j] > 0.5 else "black")
    ax.set_xlabel("Predicted"); ax.set_ylabel("True"); ax.set_title(title)
    fig.colorbar(im, fraction=0.046); fig.tight_layout()
    fig.savefig(path, dpi=150); plt.close(fig)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--data", required=True)
    ap.add_argument("--out", default="outputs")
    ap.add_argument("--cache", default=None, help="feature cache dir (default: <out>/feature_cache)")
    a = ap.parse_args()
    os.makedirs(a.out, exist_ok=True)
    cache = a.cache or os.path.join(a.out, "feature_cache")
    classes = sorted(os.listdir(os.path.join(a.data, "train")))

    # ---- features for train / val (test is NOT touched yet) ----
    Xtr, ytr = load_split(a.data, "train", classes, cache)
    Xva, yva = load_split(a.data, "val", classes, cache)
    print("train", Xtr.shape, "val", Xva.shape)

    # ---- model selection on validation ----
    results = []
    for C in C_GRID:
        t = time.time()
        pipe = Pipeline([("scaler", StandardScaler()),
                         ("lr", LogisticRegression(C=C, max_iter=500, solver="lbfgs",
                                                   class_weight="balanced", random_state=SEED))])
        pipe.fit(Xtr, ytr)
        p = pipe.predict(Xva)
        r = dict(C=C, val_accuracy=accuracy_score(yva, p), val_macro_f1=f1_score(yva, p, average="macro"))
        results.append(r)
        print(f"C={C}: val acc={r['val_accuracy']:.4f} macro-F1={r['val_macro_f1']:.4f} ({time.time()-t:.0f}s)", flush=True)
    best = max(results, key=lambda r: (r["val_macro_f1"], r["val_accuracy"]))
    print("Selected C =", best["C"], "(by validation macro-F1)")

    # ---- final model: fit on TRAIN only with the chosen C ----
    final = Pipeline([("scaler", StandardScaler()),
                      ("lr", LogisticRegression(C=best["C"], max_iter=500, solver="lbfgs",
                                                class_weight="balanced", random_state=SEED))])
    final.fit(Xtr, ytr)
    joblib.dump({"model": final, "classes": classes, "C": best["C"]},
                os.path.join(a.out, "tomatocare_logreg.joblib"), compress=3)

    # ---- validation report (for reference) ----
    pva = final.predict(Xva)
    va_acc = accuracy_score(yva, pva)

    # ---- one-time TEST evaluation ----
    Xte, yte = load_split(a.data, "test", classes, cache)
    pte = final.predict(Xte)
    acc = accuracy_score(yte, pte)
    pm, rm, fm, _ = precision_recall_fscore_support(yte, pte, average="macro", zero_division=0)
    pw, rw, fw, _ = precision_recall_fscore_support(yte, pte, average="weighted", zero_division=0)
    cm = confusion_matrix(yte, pte)
    rep = classification_report(yte, pte, target_names=classes, digits=4, zero_division=0)
    print("\n=== TEST RESULTS ===")
    print(f"Accuracy           : {acc*100:.2f}%")
    print(f"Precision (macro)  : {pm*100:.2f}%   (weighted {pw*100:.2f}%)")
    print(f"Recall    (macro)  : {rm*100:.2f}%   (weighted {rw*100:.2f}%)")
    print(f"F1-score  (macro)  : {fm*100:.2f}%   (weighted {fw*100:.2f}%)")
    print(rep)

    plot_cm(cm, classes, os.path.join(a.out, "confusion_matrix_test.png"),
            f"TomatoCare AI - Logistic Regression - Test (acc {acc*100:.2f}%)")
    np.savetxt(os.path.join(a.out, "confusion_matrix_test.csv"), cm, fmt="%d", delimiter=",",
               header=",".join(classes), comments="")
    with open(os.path.join(a.out, "classification_report_test.txt"), "w") as f:
        f.write(rep)
    with open(os.path.join(a.out, "metrics.json"), "w") as f:
        json.dump({"selected_C": best["C"], "validation_grid": results,
                   "val_accuracy": va_acc, "test_accuracy": acc,
                   "test_precision_macro": pm, "test_recall_macro": rm, "test_f1_macro": fm,
                   "test_precision_weighted": pw, "test_recall_weighted": rw, "test_f1_weighted": fw,
                   "n_train": int(len(ytr)), "n_val": int(len(yva)), "n_test": int(len(yte)),
                   "n_features": int(Xtr.shape[1])}, f, indent=2)


if __name__ == "__main__":
    main()
