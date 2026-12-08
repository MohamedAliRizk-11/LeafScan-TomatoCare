# TomatoCare project completion report

Date: 2026-12-01

## Scope and model preservation

The existing production artifact `Model/tomatocare_logreg.joblib` was loaded and used for inference and evaluation. No training was run and the model was not overwritten. The copy used by the API was verified byte-identical to the production artifact (SHA-256 `A3406127E60EFAA66DCDCFDD3F4923E3008F07093B4968CC0F564842622A826A`).

The estimator is a scikit-learn `Pipeline(StandardScaler, LogisticRegression)`. It consumes 2,306 handcrafted features. Logistic Regression uses `C=0.1`, `class_weight='balanced'`, `max_iter=500`, and `random_state=42`. Its saved class order is bacterial_spot, early_blight, healthy, late_blight, leaf_mold, septoria_leaf_spot, spider_mites_two_spotted_spider_mite, target_spot, tomato_mosaic_virus, tomato_yellow_leaf_curl_virus.

`Source_Code/features.py` uses OpenCV, resizing valid input images to 128×128 with `INTER_AREA`, then extracts color statistics and ratios, spatial Lab features, multi-scale LBP, HOG, GLCM, and gradient statistics. The API copy uses the same implementation. Training source shows that scaling and model fitting used TRAIN data; validation was used for hyperparameter selection. The trained artifact is a pipeline, so inference applies its saved scaler before classification. Inference input is one decoded image path to the feature extractor, yielding a single 2,306-value feature row.

## Dataset audit

**VERIFIED** — Read-only audit of `Dataset/TomatoCare_Dataset.zip` found 18,146 images over 10 classes: 12,702 TRAIN, 2,719 VALIDATION, and 2,725 TEST (about 70/15/15). All decoded as 256×256 RGB JPEG images; no corrupt or unreadable images were found. Split class sets match. TRAIN class imbalance is 14.36:1 (largest/smallest class counts).

**VERIFIED** — No byte-identical image duplicates were detected. Perceptual-hash screening at Hamming distance ≤4 flagged 42 cross-split pairs: 14 train-validation, 24 train-test, and 4 validation-test. Eight pairs cross class labels. Visual review of the candidate contact sheets showed that perceptual hashes can flag distinct images; a train/validation healthy/late-blight pair appears especially similar and merits source review. Similarity does not prove same-leaf identity. There are 22 same-class near-match connections crossing train/test, so the reported test performance may be somewhat optimistic. No image was removed or moved. Future evaluation should use independently grouped plants/capture sessions where identity metadata exists.

**VERIFIED** — Existing split counts, class counts, corruption scan, exact hashes, perceptual candidates, and class distribution chart were written to Results. The archive itself was not changed.

## Frozen model performance

**VERIFIED** — Final command `python .\Source_Code\evaluate.py` was run from the ML project root using the existing Python 3.12 environment at `D:\TomatoCare_API\.venv\Scripts\python.exe`. It loaded the saved model and evaluated exactly 2,725 TEST images, writing the metrics, report, and confusion matrix files. No TRAIN or VALIDATION image was used in this final test evaluation.

| Metric | TEST |
|---|---:|
| Accuracy | 95.67% |
| Macro precision | 94.87% |
| Macro recall | 94.71% |
| Macro F1 | 94.78% |
| Weighted precision | 95.72% |
| Weighted recall | 95.67% |
| Weighted F1 | 95.69% |

Complete TEST classification report:

```text
                                      precision    recall  f1-score   support

                      bacterial_spot     0.9568    0.9688    0.9627       320
                        early_blight     0.8497    0.8667    0.8581       150
                             healthy     0.9958    0.9958    0.9958       238
                         late_blight     0.9100    0.9228    0.9164       285
                           leaf_mold     0.9650    0.9650    0.9650       143
                  septoria_leaf_spot     0.9655    0.9474    0.9564       266
spider_mites_two_spotted_spider_mite     0.9514    0.9325    0.9419       252
                         target_spot     0.9005    0.9431    0.9213       211
                 tomato_mosaic_virus     1.0000    0.9464    0.9725        56
       tomato_yellow_leaf_curl_virus     0.9925    0.9826    0.9875       804

                            accuracy                         0.9567      2725
                           macro avg     0.9487    0.9471    0.9478      2725
                        weighted avg     0.9572    0.9567    0.9569      2725
```

**VERIFIED** — Saved-model TRAIN accuracy was 100.00%; VALIDATION accuracy was 95.73%, a 4.27 percentage-point train-validation gap. Validation macro F1 was 94.68% and weighted F1 95.72%. Temporary diagnostic models for learning curves were fitted only for diagnostics and were not saved or substituted for production. Their validation accuracy rose from 90.81% at 20% of TRAIN to 95.73% at 100%; train accuracy stayed at 100%. Validation macro one-vs-rest ROC AUC was 0.9974. This indicates a generalization gap, but not by itself proof of harmful overfitting; near-duplicate leakage is a caveat.

**VERIFIED** — Per-class validation metrics and ROC/learning-curve diagnostics are in Results. On TEST, early_blight was the weakest class (F1 85.81%); its support was 150. The macro score gives each class equal weight and therefore better exposes weaker minority-class behavior than accuracy alone.

## Implementation and test status

- **FIXED AND TESTED** — Added `Source_Code/evaluate.py` to load the artifact, extract/evaluate only TEST members, calculate requested metrics, and save JSON, text report, CSV matrix, and PNG heatmap.
- **FIXED AND TESTED** — Repaired `Source_Code/predict.py` CLI errors for missing paths/model, unsupported extensions, empty/corrupt/non-image inputs, model load errors, feature failures, and invalid feature dimensions. Valid image inference was smoke-tested.
- **FIXED AND TESTED** — Added guarded file/decode checks to ML and API feature extraction without changing the valid-image feature calculations.
- **FIXED AND TESTED** — Added `dataset_audit.py`, `model_diagnostics.py`, and `inference_error_smoke.py`; audit and model diagnostic outputs were generated from the existing archive/model.
- **FIXED AND TESTED** — FastAPI now loads and validates the classical pipeline at startup, exposes health/model state, validates upload type/size/image, returns meaningful HTTP errors, and produces class probabilities from the saved model. Live HTTP checks passed for health, CORS preflight, real image prediction, bad extension (415), invalid/empty image (400), oversized upload (413), missing form field (422), and missing model behavior (503).
- **SUPERSEDED BY FINAL INTEGRATION UPDATE BELOW** — Flutter analyzer/tests and live API integration results are stated with their final counts and exact VALIDATION-only sample source below.
- **SUPERSEDED BY FINAL INTEGRATION UPDATE BELOW** — Windows build and emulator gallery/camera verification are documented with captured evidence below; the earlier ADB interruption was resolved.
- **NOT POSSIBLE IN CURRENT ENVIRONMENT** — iOS build/run requires macOS and physical-device camera behavior was not tested. Emulator virtual-camera capture is documented below.

No test result or confidence value is hardcoded into inference. Error smoke checks all passed, including missing/corrupt images and missing/unloadable model cases.

## Generated result files

Under `Results/`:

- `metrics.json`
- `classification_report_test.txt`
- `confusion_matrix_test.csv`
- `confusion_matrix_test.png`
- `dataset_audit.json`
- `dataset_class_distribution.csv`
- `dataset_class_distribution.png`
- `near_duplicates_cross_split.csv`
- `corrupted_images.csv`
- `train_validation_diagnostics.json`
- `classification_report_train.txt`
- `classification_report_validation.txt`
- `per_class_metrics_validation.png`
- `learning_curve.csv`
- `learning_curve.png`
- `roc_curves_validation.png`

## Main files changed or added

ML: `Source_Code/evaluate.py`, `predict.py`, `features.py`, `dataset_audit.py`, `model_diagnostics.py`, `inference_error_smoke.py`, `requirements.txt`, `README.md`, and the Results outputs above.

API: `main.py`, `features.py`, `README.txt`, `tests/live_api_smoke.py`.

Flutter: `android/app/src/main/AndroidManifest.xml`, `ios/Runner/Info.plist`, `lib/app/localization/app_strings.dart`, `windows/runner/main.cpp`, `README.md`, `test/live_api_integration_test.dart`.

## Run commands

From the ML root, use the verified environment:

```powershell
Set-Location D:\Downloads\TomatoCare_Submission
& D:\TomatoCare_API\.venv\Scripts\python.exe .\Source_Code\evaluate.py
& D:\TomatoCare_API\.venv\Scripts\python.exe .\Source_Code\predict.py --image .\Dataset\test\bacterial_spot\<image-name>.JPG
```

API, from `D:\TomatoCare_API`:

```powershell
& .\.venv\Scripts\python.exe -m uvicorn main:app --host 0.0.0.0 --port 8000
& .\.venv\Scripts\python.exe .\tests\live_api_smoke.py
```

Flutter, from `D:\FlutterProjects\leaf_scan` (emulator can reach host API at `10.0.2.2`):

```powershell
flutter pub get
flutter analyze
flutter test
flutter test --dart-define=TOMATOCARE_RUN_LIVE_API_TEST=true test\live_api_integration_test.dart
flutter run -d emulator-5554 --dart-define=API_BASE_URL=http://10.0.2.2:8000
```

## Remaining limitations

The Android system-picker and camera permission/capture flows were later completed and captured in the final integration update below. iOS and physical camera runs still require corresponding hardware/OS. Near-duplicate findings prevent ruling out modest optimistic bias in the current split; future data collection with plant-level grouping is recommended before making stronger generalization claims.

---

## Final integration completion update (2026-12-01)

This section supersedes prior deployment/validation status where it differs. The earlier 1,067 accepted / 293 rejected / 78.46% coverage / 99.16% accepted-accuracy result was measured under the prior strict uncertainty thresholds. Those are baseline figures, not current policy results and not a classifier improvement.

### Legacy ResNet-metadata artifact

**FIXED AND TESTED** — Project-wide source/configuration search found no use of `tomato_model.joblib`; active API explicitly loads `tomatocare_logreg.joblib`. The unused artifact had a LogisticRegression classifier with 512 inputs and metadata `feature_extractor='ResNet18 ImageNet pretrained'`, `input_size=224`, and `scaler=False`. Provenance remains unverified. It was moved, not deleted, outside all three project roots to `D:\Downloads\TomatoCare_Quarantine\Unverified_legacy_DL_metadata\tomato_model.joblib`. Its SHA-256 remains `BB322CE379E2360619396E9D1752C5F048DAD6768CF59F9832D61836855560DC`. The quarantine note records the original path and rationale.

### Validation analysis and frozen policy

**FIXED AND TESTED** — An audit of the old gate’s 293 held-out rejections found:

| Old rejection reason | Count |
|---|---:|
| Low image quality / blur | 15 |
| Outside TRAIN-centroid distance limit | 19 |
| Confidence/margin uncertainty | 259 |

The class rejection rates were highest for early blight (31/75, 41.33%) and late blight (57/141, 40.43%). Of the 19 centroid rejects, 17 were late blight and 2 leaf mold; contact sheets show leaves on dark/black backgrounds or with atypical crops, consistent with a background mismatch. All 15 blur-gate rejections were yellow-leaf-curl validation images; the contact sheet shows visibly softer leaves. The remaining rejected images had broadly overlapping brightness statistics with accepted examples, so brightness is not a supported general explanation. These are observed associations, not causal claims about camera or leaf conditions.

The quality and centroid gates were held fixed. Only top probability and top-two margin thresholds were selected from development VALIDATION. Development-only candidate results were:

| Minimum development accepted accuracy | Development accepted | Development coverage among quality/distance-eligible samples |
|---:|---:|---:|
| 98.0% | 1,223 | 91.89% |
| 98.5% (selected) | 1,177 | 88.43% |
| 99.0% | 1,050 | 78.89% |
| 99.5% | 939 | 70.55% |

The selected thresholds are top-1 probability ≥0.8899687 and top-1 minus top-2 margin ≥0.7918947. The feature-distance cutoff remains 1.7391965 and the image-quality cutoffs remain unchanged. With those thresholds frozen, the held-out VALIDATION half was evaluated once:

- Accepted: **1,206 / 1,360**
- Rejected: **154 / 1,360**
- Coverage: **88.68%**
- False rejection rate on positive tomato validation images: **11.32%**
- Accuracy among accepted images: **98.59%**

The policy increases coverage by 10.22 percentage points compared with the previous gate and lowers accepted accuracy by 0.57 points. This is a selective-prediction tradeoff; it does **not** change or improve the underlying classifier. No TEST samples were used in threshold selection.

**VERIFIED** — Detailed per-class baseline rejection counts, per-image CSV, contact sheets, development operating points, and the frozen-policy holdout result are in `Results/phase2_validation_analysis.json`, `Results/phase2_rejected_validation.csv`, and `Results/phase2_rejected_{low_quality_image,out_of_feature_range,uncertain_prediction}.png`. The previous `Results/input_validation_suite.json` is a historical result under the former policy.

### Backend response and Flutter integration changes

- **FIXED AND TESTED** — FastAPI errors now use `success:false` with structured `detail.code`, `detail.message`, and `detail.retry`. The missing multipart field, malformed/empty/unsupported/oversized input, quality rejection, uncertainty rejection, missing model, and processing errors have explicit HTTP statuses and generic client-safe messages.
- **FIXED AND TESTED** — Prediction success contains a human-readable `predicted_label`, class id, top predictions, `score_type:"model_score"`, and an explicit non-guarantee notice. Flutter continues to localize class names from its registry; it does not need to display an English-only server label.
- **FIXED AND TESTED** — Flutter maps oversized uploads to a distinct bilingual retryable error. Existing selection, loading, success/failure state, retry, and API timeout handling passed Flutter tests. API base URL remains centralized in `ApiConstants`; Android emulator uses `http://10.0.2.2:8000`, Windows uses `http://127.0.0.1:8000` through `--dart-define=API_BASE_URL=...`.
- **FIXED AND TESTED** — Final live API suite passed health, CORS, valid image prediction, five synthetic quality/OOD cases, invalid dimensions, unsupported extension, malformed/empty body, >10 MB upload, missing form field, and missing-model behavior.
- **FIXED AND TESTED** — Final Flutter `analyze` reported no issues; all 142 tests passed with one optional live test skipped by default. The opt-in live Flutter datasource/repository test passed using a real VALIDATION image against the live API.
- **FIXED AND TESTED** — Windows release build succeeded: `build\windows\x64\runner\Release\leaf_scan.exe`.
- **UPDATED BY EMULATOR RUN BELOW** — Initial ADB failure was temporary; ADB was restarted and device-level gallery flows were completed on `emulator-5554`. Camera, physical-device, and iOS coverage remain separate limitations.

### Final preservation and compliance checks

- **VERIFIED** — Approved model SHA-256 before and after this work: `A3406127E60EFAA66DCDCFDD3F4923E3008F07093B4968CC0F564842622A826A`. No model training or serialization was performed.
- **VERIFIED** — The only model in the ML submission’s `Model` directory is the approved production artifact. The ResNet-metadata artifact is preserved in quarantine outside active project roots.
- **VERIFIED** — Existing dataset archive and split were not modified. The ML/API feature extractor implementation remains the same; validation was added around it.
- **BLOCKED** — Real false-acceptance rates for non-plant images and non-tomato leaves cannot be established because those labeled negatives do not exist locally. The feature-distance safeguard is not a general OOD detector.

### Android emulator end-to-end verification (2026-12-01)

**VERIFIED** — The Android emulator `emulator-5554` installed and launched the Flutter app (initial home screen captured). From the app, the system gallery picker selected a tomato-leaf image; the app previewed it, sent it to `http://10.0.2.2:8000/predict`, and navigated to the result screen. The screen showed late blight and a UI-rounded 100% model score with a “not a guarantee” label/disclaimer. The exact source file/ground-truth label for that gallery selection was not captured, so this run does not establish a correct or incorrect diagnosis. Separately, the terminal predictor on the explicitly identified VALIDATION file `D:\Downloads\TomatoCare_Dataset\val\bacterial_spot\b658ae6e-bdd0-4e49-8709-aa6afcb95c22___GCREC_Bact.Sp 5864.JPG` returned `bacterial_spot` at 99.9%. This supports the warning that model scores are not correctness guarantees; no inference about the emulator-selected image’s label is made.

**VERIFIED** — A black 256×256 PNG was added to the emulator only as a synthetic QA input, selected through the gallery, previewed, and submitted to the same endpoint. The app displayed the Arabic low-quality/black/empty-image rejection with retry guidance, remained on the scan screen, and did not display a disease name or score. The live backend log recorded a successful prediction request and a 422 rejection request during these UI flows. The synthetic PNG was not added to the training/evaluation dataset.

**VERIFIED** — The emulator camera permission prompt appeared. After granting permission, the app opened its camera capture screen and captured the emulator’s virtual camera view (bookshelf/checkerboard test scene). That captured non-leaf scene was rejected with the app’s “could not identify a plant” retry message rather than shown as a disease result. This verifies the camera permission/capture-to-validation path on this emulator; it does not represent a physical camera test.

The screenshots were captured from the running emulator and copied to `Results/emulator_home.png`, `Results/emulator_valid_prediction.png`, `Results/emulator_black_rejection.png`, and `Results/emulator_camera_capture_rejection.png`. These cover the initial home screen, gallery success, black-image rejection, and camera capture of an unsupported virtual scene. Physical devices and iOS remain unverified. Android was verified on an emulator only.

### Final acceptance checklist

- [x] Active implementation uses Classical ML and handcrafted features only.
- [x] Suspicious legacy artifact moved to documented quarantine, preserved by hash.
- [x] Approved Logistic Regression artifact unchanged; expected hash verified.
- [x] Dataset split unchanged; TEST not used to tune thresholds.
- [x] ML inference and invalid/uncertain gates tested.
- [x] FastAPI starts; success and rejection responses tested live.
- [x] Flutter analyzer and tests pass; API integration test passes.
- [x] Windows release build succeeds.
- [x] Android emulator gallery-to-result flow and black-image rejection visually verified (screenshots below).
- [x] Android emulator camera permission, capture and rejected-scene handling verified (virtual emulator camera only).
- [ ] Real non-tomato/non-plant rejection measured (**BLOCKED: no labeled negative dataset**).

### Exact run commands

```powershell
# Backend
Set-Location D:\TomatoCare_API
& .\.venv\Scripts\python.exe -m uvicorn main:app --host 0.0.0.0 --port 8000
& .\.venv\Scripts\python.exe .\tests\live_api_smoke.py

# ML single-image prediction (JPG/PNG)
Set-Location D:\Downloads\TomatoCare_Submission
& D:\TomatoCare_API\.venv\Scripts\python.exe .\Source_Code\predict.py .\Model\tomatocare_logreg.joblib .\Dataset\val\bacterial_spot\<image>.JPG

# Flutter checks and Android emulator run
Set-Location D:\FlutterProjects\leaf_scan
flutter analyze
flutter test
flutter test --dart-define=TOMATOCARE_RUN_LIVE_API_TEST=true test\live_api_integration_test.dart
flutter run -d emulator-5554 --dart-define=API_BASE_URL=http://10.0.2.2:8000

# Windows desktop run
flutter run -d windows --dart-define=API_BASE_URL=http://127.0.0.1:8000
```
