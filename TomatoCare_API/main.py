"""TomatoCare FastAPI service using the saved classical ML pipeline."""
import io
import json
import hashlib
import logging
import os
import re
import time
import uuid
from contextlib import asynccontextmanager
from pathlib import Path

import joblib
import cv2
import numpy as np
from fastapi import FastAPI, File, HTTPException, UploadFile, Request
from fastapi.exceptions import RequestValidationError
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from PIL import Image, UnidentifiedImageError

from features import extract_features
from image_validation import validate_image


LOGGER = logging.getLogger("tomatocare.api")
BASE_DIR = Path(__file__).resolve().parent
MODEL_PATH = Path(os.environ.get("TOMATOCARE_MODEL_PATH", str(BASE_DIR / "tomatocare_logreg.joblib")))
MAX_UPLOAD_BYTES = 10 * 1024 * 1024
ALLOWED_EXTENSIONS = {".jpg", ".jpeg", ".png"}
ALLOWED_FORMATS = {"JPEG", "PNG"}
EXPECTED_FEATURES = 2306
MIN_IMAGE_SIDE = 64
MAX_IMAGE_PIXELS = 20_000_000
REQUEST_ID_PATTERN = re.compile(r"^[A-Za-z0-9_.:-]{1,80}$")
POLICY_PATH = BASE_DIR / "prediction_policy.json"
FEATURE_REFERENCE_PATH = BASE_DIR / "feature_centroids.npz"
with POLICY_PATH.open("r", encoding="utf-8") as policy_file:
    PREDICTION_POLICY = json.load(policy_file)


def load_model_bundle(path=MODEL_PATH):
    """Load and validate the frozen model bundle; never fit a model here."""
    bundle = joblib.load(path)
    if not isinstance(bundle, dict) or "model" not in bundle or "classes" not in bundle:
        raise ValueError("Model file is not a TomatoCare model bundle.")
    model = bundle["model"]
    classes = list(bundle["classes"])
    if int(getattr(model, "n_features_in_", -1)) != EXPECTED_FEATURES:
        raise ValueError("Model must accept exactly {} features.".format(EXPECTED_FEATURES))
    if len(classes) != 10:
        raise ValueError("Model bundle must contain the ten TomatoCare classes.")
    if not hasattr(model, "predict_proba"):
        raise ValueError("Model must support probability predictions.")
    return {"model": model, "classes": classes}


def load_feature_centroids(path=FEATURE_REFERENCE_PATH):
    """Load the frozen TRAIN-derived distance references; this is not a classifier."""
    def sha256(file_path):
        digest = hashlib.sha256()
        with Path(file_path).open("rb") as stream:
            for chunk in iter(lambda: stream.read(1024 * 1024), b""):
                digest.update(chunk)
        return digest.hexdigest().upper()

    if sha256(MODEL_PATH) != PREDICTION_POLICY["model_sha256"]:
        raise ValueError("Saved model hash does not match the validation policy.")
    if sha256(path) != PREDICTION_POLICY["centroid_sha256"]:
        raise ValueError("Feature centroid hash does not match the validation policy.")
    with np.load(path, allow_pickle=False) as reference:
        centers = np.asarray(reference["centers"], dtype=np.float32)
        cutoff = float(reference["cutoff"])
    if centers.shape != (10, EXPECTED_FEATURES) or not np.isfinite(centers).all():
        raise ValueError("Feature centroid reference has an invalid shape or values.")
    if not np.isfinite(cutoff) or cutoff <= 0:
        raise ValueError("Feature distance cutoff is invalid.")
    if not np.isclose(cutoff, PREDICTION_POLICY["feature_distance_cutoff"], rtol=0, atol=1e-6):
        raise ValueError("Feature distance cutoff does not match the validation policy.")
    return {"centers": centers, "cutoff": cutoff}


@asynccontextmanager
async def lifespan(app: FastAPI):
    app.state.model_bundle = None
    app.state.feature_reference = None
    try:
        app.state.model_bundle = load_model_bundle()
        app.state.feature_reference = load_feature_centroids()
        LOGGER.info("Loaded TomatoCare model from %s", MODEL_PATH)
    except Exception:
        # Keep health available so an operator can see the service is not ready.
        LOGGER.exception("Unable to load TomatoCare model from %s", MODEL_PATH)
    yield


app = FastAPI(
    title="TomatoCare AI API",
    description="Tomato leaf disease classification using handcrafted features and saved Logistic Regression.",
    version="2.1.0",
    lifespan=lifespan,
)


@app.middleware("http")
async def request_diagnostics(request: Request, call_next):
    supplied_id = request.headers.get("X-Request-ID", "")
    request_id = supplied_id if REQUEST_ID_PATTERN.fullmatch(supplied_id) else uuid.uuid4().hex
    request.scope.setdefault("state", {})["request_id"] = request_id
    started = time.perf_counter()
    try:
        response = await call_next(request)
    except Exception:
        LOGGER.exception("http_request_failed request_id=%s method=%s path=%s total_ms=%.2f",
                         request_id, request.method, request.url.path,
                         (time.perf_counter() - started) * 1000)
        raise
    total_ms = (time.perf_counter() - started) * 1000
    response.headers["X-Request-ID"] = request_id
    response.headers["X-API-Process-MS"] = "{:.2f}".format(total_ms)
    LOGGER.info("http_request_complete request_id=%s method=%s path=%s status=%s total_ms=%.2f",
                request_id, request.method, request.url.path, response.status_code,
                total_ms)
    return response


@app.exception_handler(HTTPException)
async def structured_http_error(_request: Request, exc: HTTPException):
    detail = exc.detail
    if isinstance(detail, dict) and "code" in detail:
        normalized = {"message": "The request was rejected.", "retry": True, **detail}
        payload = {"success": False, "detail": normalized}
    else:
        defaults = {
            400: ("invalid_image", "The image could not be read. Try another image.", True),
            413: ("image_too_large", "Image exceeds the 10 MB upload limit.", True),
            415: ("unsupported_image", "Upload a JPG or PNG image.", True),
            422: ("invalid_request", "The request is invalid. Check the image and try again.", True),
            503: ("model_unavailable", "Prediction service is unavailable. Try again later.", True),
        }
        code, message, retry = defaults.get(exc.status_code, ("request_failed", "Request failed.", True))
        payload = {"success": False, "detail": {"code": code, "message": str(detail or message), "retry": retry}}
    return JSONResponse(status_code=exc.status_code, content=payload, headers=exc.headers)


@app.exception_handler(RequestValidationError)
async def structured_request_error(_request: Request, _exc: RequestValidationError):
    return JSONResponse(status_code=422, content={"success": False, "detail": {
        "code": "missing_or_invalid_request", "message": "Provide one JPG or PNG image in the 'file' field.", "retry": True
    }})
allowed_origins = [origin.strip() for origin in os.environ.get(
    "TOMATOCARE_CORS_ORIGINS",
    "http://localhost:3000,http://127.0.0.1:3000,http://localhost:8080,http://127.0.0.1:8080",
).split(",") if origin.strip()]
app.add_middleware(
    CORSMiddleware,
    allow_origins=allowed_origins,
    allow_credentials=False,
    allow_methods=["GET", "POST", "OPTIONS"],
    allow_headers=["Accept", "Content-Type", "X-Request-ID"],
    expose_headers=["X-Request-ID", "X-API-Process-MS"],
)


def _bundle_or_503():
    bundle = getattr(app.state, "model_bundle", None)
    if bundle is None or getattr(app.state, "feature_reference", None) is None:
        raise HTTPException(status_code=503, detail="Prediction model is unavailable.")
    return bundle


@app.get("/")
def home():
    bundle = getattr(app.state, "model_bundle", None)
    ready = bundle is not None and getattr(app.state, "feature_reference", None) is not None
    return {
        "project": "TomatoCare AI",
        "status": "running" if ready else "unavailable",
        "classes_count": len(bundle["classes"]) if ready else 0,
        "predict_endpoint": "/predict",
    }


@app.get("/health")
def health():
    bundle = getattr(app.state, "model_bundle", None)
    if bundle is None or getattr(app.state, "feature_reference", None) is None:
        raise HTTPException(status_code=503, detail="Prediction model is unavailable.")
    return {"status": "healthy", "model_loaded": True, "classes_count": len(bundle["classes"]),
            "input_screen_loaded": getattr(app.state, "feature_reference", None) is not None,
            "semantic_leaf_detection": False}


@app.post("/predict")
async def predict(request: Request, file: UploadFile = File(...)):
    request_id = getattr(getattr(request, "state", None), "request_id", "unknown")
    bundle = _bundle_or_503()
    extension = Path(file.filename or "").suffix.lower()
    if extension not in ALLOWED_EXTENSIONS:
        await file.close()
        raise HTTPException(status_code=415, detail="Upload a JPG or PNG image.")
    if file.content_type and file.content_type.lower() not in {"image/jpeg", "image/png"}:
        await file.close()
        raise HTTPException(status_code=415, detail="Upload a JPG or PNG image.")

    request_started = time.perf_counter()
    try:
        stage_started = time.perf_counter()
        contents = await file.read(MAX_UPLOAD_BYTES + 1)
        LOGGER.info("prediction_stage request_id=%s stage=upload_read ms=%.2f bytes=%d",
                    request_id, (time.perf_counter() - stage_started) * 1000, len(contents))
        if not contents:
            raise HTTPException(status_code=400, detail="The uploaded file is empty.")
        if len(contents) > MAX_UPLOAD_BYTES:
            raise HTTPException(status_code=413, detail="Image exceeds the 10 MB upload limit.")

        stage_started = time.perf_counter()
        try:
            with Image.open(io.BytesIO(contents)) as image:
                if image.format not in ALLOWED_FORMATS:
                    raise HTTPException(status_code=415, detail="Upload a valid JPG or PNG image.")
                width, height = image.size
                if width < MIN_IMAGE_SIDE or height < MIN_IMAGE_SIDE:
                    raise HTTPException(status_code=422, detail={
                        "code": "invalid_dimensions", "message": "Image must be at least 64×64 pixels.", "retry": True,
                    })
                if width * height > MAX_IMAGE_PIXELS:
                    raise HTTPException(status_code=422, detail={
                        "code": "invalid_dimensions", "message": "Image dimensions exceed the 20-megapixel limit.", "retry": True,
                    })
                image.verify()
        except (UnidentifiedImageError, OSError, SyntaxError) as exc:
            raise HTTPException(status_code=400, detail="The uploaded file is not a readable image.") from exc
        LOGGER.info("prediction_stage request_id=%s stage=image_inspection ms=%.2f width=%d height=%d",
                    request_id, (time.perf_counter() - stage_started) * 1000, width, height)

        stage_started = time.perf_counter()
        image_bgr = cv2.imdecode(np.frombuffer(contents, dtype=np.uint8), cv2.IMREAD_COLOR)
        LOGGER.info("prediction_stage request_id=%s stage=image_decode ms=%.2f",
                    request_id, (time.perf_counter() - stage_started) * 1000)
        if image_bgr is None or image_bgr.size == 0:
            raise HTTPException(status_code=400, detail="The uploaded file is not a readable image.")

        stage_started = time.perf_counter()
        image_check = validate_image(image_bgr)
        LOGGER.info("prediction_stage request_id=%s stage=image_validation ms=%.2f accepted=%s",
                    request_id, (time.perf_counter() - stage_started) * 1000, image_check.accepted)
        if not image_check.accepted:
            raise HTTPException(status_code=422, detail={
                "code": image_check.code,
                "message": image_check.message,
                "retry": True,
            })

        stage_started = time.perf_counter()
        features = np.asarray(extract_features(image_bgr), dtype=np.float32)
        LOGGER.info("prediction_stage request_id=%s stage=feature_extraction ms=%.2f feature_count=%d",
                    request_id, (time.perf_counter() - stage_started) * 1000, features.size)
        if features.shape != (EXPECTED_FEATURES,):
            LOGGER.error("Feature extractor returned shape %s", features.shape)
            raise HTTPException(status_code=500, detail="Image feature extraction failed.")

        reference = getattr(app.state, "feature_reference", None)
        if reference is None:
            raise HTTPException(status_code=503, detail="Input validation reference is unavailable.")
        stage_started = time.perf_counter()
        scaled_features = bundle["model"].named_steps["scaler"].transform(features.reshape(1, -1))[0]
        center_distances = np.sqrt(np.mean((reference["centers"] - scaled_features) ** 2, axis=1))
        nearest_distance = float(np.min(center_distances))
        if not np.isfinite(nearest_distance):
            raise HTTPException(status_code=500, detail="Input distance could not be calculated.")
        if nearest_distance > reference["cutoff"]:
            raise HTTPException(status_code=422, detail={
                "code": "uncertain_prediction",
                "message": "Image appearance is outside the supported training-image feature range. Use a clear tomato leaf image.",
                "retry": True,
                "nearest_feature_distance": round(nearest_distance, 4),
            })
        LOGGER.info("prediction_stage request_id=%s stage=feature_distance ms=%.2f nearest=%.4f",
                    request_id, (time.perf_counter() - stage_started) * 1000, nearest_distance)

        model = bundle["model"]
        classes = bundle["classes"]
        stage_started = time.perf_counter()
        probabilities = np.asarray(model.predict_proba(features.reshape(1, -1))[0], dtype=float)
        LOGGER.info("prediction_stage request_id=%s stage=model_inference ms=%.2f classes=%d",
                    request_id, (time.perf_counter() - stage_started) * 1000, probabilities.size)
        if probabilities.shape != (len(classes),) or not np.isfinite(probabilities).all():
            raise HTTPException(status_code=500, detail="Model returned an invalid prediction.")
        top_indices = np.argsort(probabilities)[::-1][:3]
        top_margin = float(probabilities[top_indices[0]] - probabilities[top_indices[1]])
        if (float(probabilities[top_indices[0]]) < PREDICTION_POLICY["minimum_top1_probability"] or
                top_margin < PREDICTION_POLICY["minimum_top1_margin"]):
            raise HTTPException(status_code=422, detail={
                "code": "uncertain_prediction",
                "message": "The model could not distinguish a class reliably. Try a clearer tomato leaf image.",
                "retry": True,
                "top1_probability": round(float(probabilities[top_indices[0]]), 6),
                "top1_margin": round(top_margin, 6),
            })
        predictions = [
            {"class_name": str(classes[int(index)]),
             "display_name": str(classes[int(index)]).replace("_", " ").title(),
             "confidence": round(float(probabilities[index]) * 100, 2)}
            for index in top_indices
        ]
        return {
            "success": True,
            "predicted_class": predictions[0]["class_name"],
            "predicted_label": predictions[0]["display_name"],
            "confidence": predictions[0]["confidence"],
            "top_predictions": predictions,
            "prediction_status": "prediction",
            "probability_margin": round(top_margin, 6),
            "nearest_feature_distance": round(nearest_distance, 4),
            "score_type": "model_score",
            "confidence_notice": "Model score only; not guaranteed correctness. This service cannot verify that an image shows a tomato leaf.",
            "notice": "AI prediction only. Confirm disease diagnosis with an agricultural specialist.",
        }
    except HTTPException as exc:
        detail = exc.detail
        error_code = detail.get("code", "http_error") if isinstance(detail, dict) else "http_error"
        LOGGER.info("prediction_rejected request_id=%s status=%d code=%s total_ms=%.2f",
                    request_id, exc.status_code, error_code,
                    (time.perf_counter() - request_started) * 1000)
        raise
    except (UnidentifiedImageError, OSError, ValueError) as exc:
        LOGGER.info("Rejected image upload: %s", exc)
        raise HTTPException(status_code=400, detail="The uploaded file could not be processed as an image.") from exc
    except Exception as exc:
        LOGGER.exception("Prediction request failed")
        raise HTTPException(status_code=500, detail="Prediction failed while processing the image.") from exc
    finally:
        await file.close()
