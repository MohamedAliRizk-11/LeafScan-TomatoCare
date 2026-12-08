TomatoCare API
==============

Input checks reject degenerate/blurred images and compare handcrafted
features to TRAIN-derived class centroids. Low-margin inputs return HTTP 422
with an uncertain-prediction code. These safeguards are not a tomato-species
detector: the available dataset contains only tomato leaf classes, so real
non-plant/non-tomato acceptance rates are unknown. See
`D:\Downloads\TomatoCare_Submission\CRITICAL_INPUT_VALIDATION_AUDIT.md`.

This FastAPI service uses the existing Classical Machine Learning model:
handcrafted OpenCV/scikit-image features (2,306 values) -> the saved
StandardScaler -> the saved Logistic Regression classifier. It does not use
ResNet, CNN, PyTorch, TensorFlow, or model training.

Model and feature extractor
---------------------------
- `tomatocare_logreg.joblib` is a byte-identical copy of the production model
  at `D:\Downloads\TomatoCare_Submission\Model\tomatocare_logreg.joblib`.
- `features.py` is kept byte-identical to the ML project's `features.py`.
- The loaded model is validated at application startup. `/health` returns 503
  when the model cannot be loaded; prediction requests also return 503.
- To use another bundle path, set `TOMATOCARE_MODEL_PATH` before startup.

Python setup (PowerShell)
------------------------
Use Python 3.12 or another interpreter compatible with the pinned scikit-learn.

    cd D:\TomatoCare_API
    & "$env:LOCALAPPDATA\Programs\Python\Python312\python.exe" -m venv .venv
    .\.venv\Scripts\Activate.ps1
    python -m pip install -r requirements.txt
    python -m uvicorn main:app --host 0.0.0.0 --port 8000

If the existing environment is already installed, skip virtual-environment
creation and dependency installation. Interactive API docs are at
`http://127.0.0.1:8000/docs`.

Endpoints
---------
- `GET /` reports service status and class count.
- `GET /health` checks that the saved model loaded; 200 healthy, 503 unavailable.
- `POST /predict` accepts one multipart file field named `file`. JPG/JPEG and
  PNG images up to 10 MB are accepted. Success includes `predicted_class`, a
  human-readable `predicted_label`, `score_type: model_score`, the raw model
  score in the legacy `confidence` field, and up to three `top_predictions`.
- Rejections use `{success:false, detail:{code,message,retry}}`. Stable codes
  include `invalid_image`, `unsupported_image`, `image_too_large`,
  `invalid_dimensions`, `low_quality_image`, `uncertain_prediction`,
  `missing_or_invalid_request`, and `model_unavailable`.
- Unreadable images return 400, unsupported content 415, oversized uploads
  413, quality/uncertainty rejections 422, unavailable model 503, and internal
  inference errors return a generic 500 while details are logged server-side.

Request timing diagnostics
--------------------------
- Each request accepts a safe `X-Request-ID` or receives a generated ID. The
  response includes `X-Request-ID` and `X-API-Process-MS` for correlation with
  Flutter diagnostics.
- Server logs include upload read, image inspection/decode, quality validation,
  feature extraction, feature-distance gate, inference, and total processing
  timings. Logs contain no image bytes or filesystem paths.
- The API decodes the upload once and passes the in-memory BGR image to the
  existing quality validator and handcrafted feature extractor. This avoids
  repeat disk reads/decodes; feature parity with the existing path is covered
  by `tests/prediction_timeout_diagnostics.py`.
- A client connection timeout before any response (for example, when the API
  is stopped or unreachable) will have no server request ID. Check the API
  process, its bound host/port, and the Flutter `API_BASE_URL`; increasing a
  timeout cannot repair a missing route to the service.

Example requests
----------------

    Invoke-RestMethod http://127.0.0.1:8000/health
    curl.exe -F "file=@D:\path\to\tomato_leaf.jpg" http://127.0.0.1:8000/predict

By default, CORS permits localhost development origins. Set
`TOMATOCARE_CORS_ORIGINS` to a comma-separated list of exact origins when
serving a browser client. Native Android/iOS requests do not use browser CORS.
For Android emulators use `http://10.0.2.2:8000`; for a physical phone use the
computer's reachable LAN address. Do not expose this development server to the
public internet without authentication and transport security.

Confidence is the classifier's predicted probability score, not a calibrated
diagnostic certainty. The API includes a notice recommending confirmation by
an agricultural specialist.
