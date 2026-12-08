# TomatoCare: classical tomato leaf disease classification

## Input screening and uncertainty

Inference rejects degenerate images (blank/dark, overexposed, low-detail, too small/large, or severely blurred) before handcrafted features are sent to the frozen classifier. A separate TRAIN-derived class-centroid distance screen and an abstention rule selected on the development half of VALIDATION can return an uncertain/rejected response. The current frozen gate achieved 88.68% coverage and 98.59% accepted accuracy on its held-out positive validation half; this is selective prediction, not improvement to the underlying classifier. These checks do **not** establish tomato-leaf identity. The archive contains only tomato disease/healthy images, so non-plant and non-tomato-leaf false-acceptance rates are unknown. See `CRITICAL_INPUT_VALIDATION_AUDIT.md` and `Results/phase2_validation_analysis.json`.

Run the validation-only gate audit from PowerShell:

```powershell
& D:\TomatoCare_API\.venv\Scripts\python.exe .\Source_Code\input_validation_suite.py
```

The returned Logistic Regression probability is a model score, not guaranteed diagnostic certainty. Do not use it as a treatment recommendation.

TomatoCare classifies tomato leaf images with handcrafted image descriptors and
the existing scikit-learn Logistic Regression model. The model artifact is
`Model/tomatocare_logreg.joblib`; `Source_Code/predict.py` and the FastAPI
service use that saved estimator. No deep learning model is part of inference.

## Architecture and feature extraction

The production pipeline is:

1. Open a color image with OpenCV (BGR) and resize to 128×128 using area
interpolation.
2. Apply CLAHE to the Lab L channel for local contrast. The feature extractor
also creates a leaf mask from the original resized BGR image.
3. Build 2,306 handcrafted values: leaf-area ratio; joint HSV histogram;
per-channel BGR/HSV/Lab moments; symptom-color ratios; 4×4 spatial Lab layout;
multi-scale gray and Lab-a LBP histograms; HOG; GLCM texture properties; and
gradient statistics.
4. Apply the fitted `StandardScaler` inside the saved sklearn pipeline and
classify with Logistic Regression (`C=0.1`, `lbfgs`, `class_weight="balanced"`,
`max_iter=500`, `random_state=42`).

The model bundle stores the class labels in this order:

```text
bacterial_spot
early_blight
healthy
late_blight
leaf_mold
septoria_leaf_spot
spider_mites_two_spotted_spider_mite
target_spot
tomato_mosaic_virus
tomato_yellow_leaf_curl_virus
```

Training uses the existing 70/15/15 split. The feature extractor computes
features for TRAIN and VAL, selects `C` by validation macro F1 (accuracy is a
tie-break), then fits the final scaler and classifier on TRAIN only. The model
is serialized as a bundle containing `model`, `classes`, and selected `C`.
`data_preprocessing.py` is empty and is not a dependency.

## Dataset audit

The original archive contains 18,146 readable 256×256 RGB JPEGs in 10 classes:
12,702 train, 2,719 validation, and 2,725 test. The largest class has 3,749
training images and the smallest 261 (14.36:1). The split is unchanged.

`Source_Code/dataset_audit.py` reads the ZIP without modifying it and writes
counts, integrity results, near-duplicate candidates, and a class-distribution
chart into `Results/`. At dHash/pHash Hamming distance ≤4 it reports 42
cross-split near-duplicate pairs (14 train/val, 24 train/test, 4 val/test), 34
same-class and 8 cross-class. There are no exact byte duplicates and no
corrupted images. These perceptual-hash matches are candidates, not proof of
the same physical leaf. Manual contact-sheet review of the strongest pairs
shows similar-looking same-class specimens and also false matches across
classes. Visual review of a sample of the contact sheets confirms that some
hash candidates are unrelated; the dataset has no plant/leaf identity, so
same-leaf leakage
cannot be ruled out. The 95.67% test result may therefore be optimistic for
deployment on fully independent plants; no files were moved or removed.

## Evaluation and diagnostics

`Source_Code/evaluate.py` loads the frozen model and evaluates only the test
split. By default it extracts the test portion of `Dataset/TomatoCare_Dataset.zip`
to a temporary directory, then removes that temporary directory. It writes:

- `Results/metrics.json`
- `Results/classification_report_test.txt`
- `Results/confusion_matrix_test.csv`
- `Results/confusion_matrix_test.png`

The verified test metrics are accuracy 95.67%; macro precision 94.87%, recall
94.71%, F1 94.78%; weighted precision 95.72%, recall 95.67%, F1 95.69%.
Per-class precision/recall/F1 are in the classification report. The weighted
scores reflect the imbalanced class frequencies; macro scores give each class
equal weight. Confidence values are classifier probabilities and are not
calibrated diagnostic certainty.

`Source_Code/model_diagnostics.py` evaluates the saved pipeline on TRAIN and
VAL without fitting it, then fits temporary cloned pipelines on stratified
TRAIN subsets for diagnostic learning curves. It produces train/validation
reports, validation per-class scores, a validation one-vs-rest ROC plot, and
learning-curve files. It does not load or use TEST data, save a model, or alter
the official evaluation. Run it to calculate the actual train/validation
performance and overfit gap.

## Python setup and commands (Windows PowerShell)

Use Python 3.12 and install dependencies into a virtual environment. Python
3.6 is not supported by the current libraries or model artifact.

```powershell
cd D:\Downloads\TomatoCare_Submission
& "$env:LOCALAPPDATA\Programs\Python\Python312\python.exe" -m venv .venv
.\.venv\Scripts\Activate.ps1
python -m pip install -r requirements.txt
python .\Source_Code\evaluate.py
python .\Source_Code\predict.py .\Model\tomatocare_logreg.joblib "D:\path\to\leaf.jpg"
python .\Source_Code\dataset_audit.py
python .\Source_Code\model_diagnostics.py
```

On this workspace's existing environment, run a command explicitly with:

```powershell
& "D:\TomatoCare_API\.venv\Scripts\python.exe" .\Source_Code\evaluate.py
& "D:\TomatoCare_API\.venv\Scripts\python.exe" .\Source_Code\predict.py .\Model\tomatocare_logreg.joblib "D:\path\to\leaf.jpg"
```

The current machine's default `python` resolves to 32-bit Python 3.6.2. The
Python 3.12 base executable is under `%LOCALAPPDATA%\Programs\Python\Python312`;
in this workspace, the verified runtime was
`D:\TomatoCare_API\.venv\Scripts\python.exe`. Use that executable before the
script path if the default interpreter is still Python 3.6. Do not run
`train_tomatocare.py` to evaluate the production model;
it is the training workflow and writes a newly fitted bundle to its `--out`
directory.

## Backend and Flutter

See `D:\TomatoCare_API\README.txt` for API setup, endpoints, validation, and
HTTP status codes. The API uses the same saved model bundle and a byte-identical
copy of the feature extractor. From PowerShell:

```powershell
cd D:\TomatoCare_API
& "D:\TomatoCare_API\.venv\Scripts\python.exe" -m uvicorn main:app --host 0.0.0.0 --port 8000
```

For the Android emulator, Flutter defaults to `http://10.0.2.2:8000`. A
physical device needs a reachable server address supplied with
`--dart-define=API_BASE_URL=http://<computer-lan-ip>:8000`.
`D:\FlutterProjects\leaf_scan\README.md` documents Flutter checks and run
commands. On local HTTP, Android cleartext is enabled for the development
workflow; configure HTTPS and disable cleartext before a public release.

## Known limitations

- The dataset contains perceptual near-duplicates across splits and has no
  plant identity. A group-aware, independently collected test set is needed
  for a stronger generalization claim; changing the current split requires a
  separate approved experiment and a newly trained model.
- Class imbalance remains, especially for tomato mosaic virus and yellow leaf
  curl virus. Class balancing in Logistic Regression does not create new data.
- The model and preprocessing were developed for the supplied PlantVillage-
  style 256×256 RGB images. Field lighting, backgrounds, camera processing,
  and disease overlap may reduce performance.
- The saved probability score has not been calibrated and is not an agricultural
  diagnosis.
