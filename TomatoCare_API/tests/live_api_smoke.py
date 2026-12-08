r"""Live HTTP smoke tests for a running TomatoCare API (no pytest needed).

Run with the API running on localhost:
    python .\tests\live_api_smoke.py
"""
import io
import json
import os
import socket
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.request
import zipfile
import uuid
from pathlib import Path

import cv2
import numpy as np


API = "http://127.0.0.1:8000"
DATASET_ZIP = Path(r"D:\Downloads\TomatoCare_Submission\Dataset\TomatoCare_Dataset.zip")
MAX_SIZE = 10 * 1024 * 1024


def request(method, path, body=None, headers=None, base_url=API):
    headers = dict(headers or {})
    if method == "POST" and path == "/predict":
        headers.setdefault("X-Request-ID", "smoke-" + uuid.uuid4().hex)
    req = urllib.request.Request(base_url + path, data=body, headers=headers or {}, method=method)
    try:
        with urllib.request.urlopen(req, timeout=30) as response:
            return response.status, response.headers, response.read()
    except urllib.error.HTTPError as error:
        return error.code, error.headers, error.read()


def multipart(filename, content_type, contents):
    boundary = "----TomatoCareIntegrationBoundary"
    body = ("--{}\r\nContent-Disposition: form-data; name=\"file\"; filename=\"{}\"\r\n"
            "Content-Type: {}\r\n\r\n".format(boundary, filename, content_type)).encode("ascii")
    body += contents + "\r\n--{}--\r\n".format(boundary).encode("ascii")
    return body, {"Content-Type": "multipart/form-data; boundary={}".format(boundary)}


def post_file(filename, content_type, contents):
    body, headers = multipart(filename, content_type, contents)
    return request("POST", "/predict", body, headers)


def check(name, actual, expected):
    if actual != expected:
        raise AssertionError("{}: expected HTTP {}, received {}".format(name, expected, actual))
    print("PASS {} -> HTTP {}".format(name, actual))


def check_missing_model_service(valid_jpeg):
    with socket.socket() as sock:
        sock.bind(("127.0.0.1", 0))
        port = sock.getsockname()[1]
    base_url = "http://127.0.0.1:{}".format(port)
    env = os.environ.copy()
    env["TOMATOCARE_MODEL_PATH"] = str(Path(tempfile.gettempdir()) / "tomatocare-model-does-not-exist.joblib")
    process = subprocess.Popen(
        [sys.executable, "-m", "uvicorn", "main:app", "--host", "127.0.0.1", "--port", str(port)],
        cwd=str(Path(__file__).resolve().parent.parent), env=env,
        stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
        creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0),
    )
    try:
        deadline = time.time() + 20
        response = None
        while time.time() < deadline:
            if process.poll() is not None:
                raise RuntimeError("missing-model test server exited early")
            try:
                response = request("GET", "/health", base_url=base_url)
                break
            except (urllib.error.URLError, TimeoutError):
                time.sleep(0.25)
        if response is None:
            raise TimeoutError("missing-model test server did not start")
        check("health with missing model", response[0], 503)
        unavailable = json.loads(response[2].decode("utf-8"))
        assert unavailable["success"] is False
        assert unavailable["detail"]["code"] == "model_unavailable"
        body, headers = multipart("leaf.jpg", "image/jpeg", valid_jpeg)
        status, _, raw = request("POST", "/predict", body, headers, base_url)
        check("prediction with missing model", status, 503)
        unavailable = json.loads(raw.decode("utf-8"))
        assert unavailable["success"] is False
        assert unavailable["detail"]["code"] == "model_unavailable"
    finally:
        process.terminate()
        try:
            process.wait(timeout=5)
        except subprocess.TimeoutExpired:
            process.kill()
            process.wait(timeout=5)


def main():
    status, _, raw = request("GET", "/health")
    check("health with saved model", status, 200)
    health = json.loads(raw.decode("utf-8"))
    assert health.get("model_loaded") is True

    status, headers, _ = request("OPTIONS", "/predict", headers={
        "Origin": "http://localhost:3000", "Access-Control-Request-Method": "POST",
        "Access-Control-Request-Headers": "content-type,x-request-id",
    })
    check("CORS preflight", status, 200)
    assert headers.get("Access-Control-Allow-Origin") == "http://localhost:3000"
    assert "x-request-id" in headers.get("Access-Control-Allow-Headers", "").lower()

    with zipfile.ZipFile(str(DATASET_ZIP)) as archive:
        image_name = next(name for name in archive.namelist()
                          if name.startswith("val/bacterial_spot/") and name.lower().endswith(".jpg"))
        valid_jpeg = archive.read(image_name)
    status, headers, raw = post_file("leaf.jpg", "image/jpeg", valid_jpeg)
    check("real VALIDATION dataset image", status, 200)
    assert headers.get("X-Request-ID", "").startswith("smoke-")
    assert float(headers.get("X-API-Process-MS", "0")) > 0
    prediction = json.loads(raw.decode("utf-8"))
    assert prediction["success"] is True
    assert prediction["predicted_class"] == prediction["top_predictions"][0]["class_name"]
    assert prediction["predicted_label"]
    assert prediction["score_type"] == "model_score"
    assert 0 <= prediction["confidence"] <= 100
    assert len(prediction["top_predictions"]) == 3
    print("  actual prediction: {} ({:.2f}%)".format(
        prediction["predicted_class"], prediction["confidence"]))

    with tempfile.TemporaryDirectory(prefix="tomatocare_api_quality_") as td:
        base = cv2.imdecode(np.frombuffer(valid_jpeg, np.uint8), cv2.IMREAD_COLOR)
        cases = {
            "black image": np.zeros_like(base),
            "white image": np.full_like(base, 255),
            "uniform image": np.full_like(base, 128),
            "severely blurred image": cv2.GaussianBlur(base, (101, 101), 20),
            "synthetic random noise OOD": np.random.default_rng(42).integers(0, 256, base.shape, dtype=np.uint8),
        }
        for label, image in cases.items():
            success, encoded = cv2.imencode(".png", image)
            assert success
            status, _, response = post_file("case.png", "image/png", encoded.tobytes())
            check(label, status, 422)
            detail = json.loads(response.decode("utf-8"))["detail"]
            assert detail["code"] in {"low_quality_image", "uncertain_prediction"}
            assert detail.get("message") and detail.get("retry") is True
        success, encoded = cv2.imencode(".png", np.full((32, 32, 3), 128, dtype=np.uint8))
        assert success
        status, _, response = post_file("small.png", "image/png", encoded.tobytes())
        check("invalid image dimensions", status, 422)
        detail = json.loads(response.decode("utf-8"))["detail"]
        assert detail["code"] == "invalid_dimensions" and detail["retry"] is True

    status, _, raw = post_file("leaf.gif", "image/gif", valid_jpeg)
    check("unsupported extension", status, 415)
    assert json.loads(raw.decode("utf-8"))["detail"]["code"] == "unsupported_image"
    status, _, raw = post_file("leaf.jpg", "image/jpeg", b"not an image")
    check("non-image content", status, 400)
    assert json.loads(raw.decode("utf-8"))["detail"]["code"] == "invalid_image"
    status, _, raw = post_file("leaf.jpg", "image/jpeg", b"")
    check("empty image upload", status, 400)
    assert json.loads(raw.decode("utf-8"))["detail"]["code"] == "invalid_image"
    status, _, raw = post_file("leaf.jpg", "image/jpeg", b"x" * (MAX_SIZE + 1))
    check("upload over 10 MB", status, 413)
    too_large = json.loads(raw.decode("utf-8"))
    assert too_large["success"] is False
    assert too_large["detail"]["code"] == "image_too_large"
    assert too_large["detail"]["retry"] is True

    status, _, raw = request("POST", "/predict", b"", {"Content-Type": "application/octet-stream"})
    check("missing multipart file field", status, 422)
    missing = json.loads(raw.decode("utf-8"))
    assert missing["success"] is False
    assert missing["detail"]["code"] == "missing_or_invalid_request"
    assert missing["detail"]["retry"] is True

    check_missing_model_service(valid_jpeg)

    print("All live API smoke checks passed.")


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print("FAIL: {}: {}".format(type(exc).__name__, exc), file=sys.stderr)
        raise
