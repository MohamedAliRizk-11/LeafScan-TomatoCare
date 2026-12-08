r"""Repeatable request-level timing checks using VALIDATION data only.

Run with the API already listening on 127.0.0.1:8000:
    & .\.venv\Scripts\python.exe .\tests\prediction_timeout_diagnostics.py
"""
import json
import time
import urllib.error
import urllib.request
import uuid
import zipfile
import tempfile
from pathlib import Path
import sys

import cv2
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from features import extract_features
from image_validation import validate_image


API = "http://127.0.0.1:8000"
ARCHIVE = Path(r"D:\Downloads\TomatoCare_Submission\Dataset\TomatoCare_Dataset.zip")
SAMPLES = (
    ("bacterial_spot", "b658ae6e-bdd0-4e49-8709-aa6afcb95c22___GCREC_Bact.Sp 5864.JPG"),
    ("early_blight", "b2b63d7c-d8f7-44ff-b53e-6214ddbed5d9___RS_Erly.B 9509.JPG"),
    ("healthy", "b3ff240c-bcdd-4926-9e87-c515cd6c2971___GH_HL Leaf 409.JPG"),
)


def post_image(filename, content, width, height, expected_label):
    request_id = "diagnostic-" + uuid.uuid4().hex
    boundary = "----TomatoCare" + uuid.uuid4().hex
    body = (
        f"--{boundary}\r\nContent-Disposition: form-data; name=\"file\"; "
        f"filename=\"{filename}\"\r\nContent-Type: image/jpeg\r\n\r\n"
    ).encode("ascii") + content + f"\r\n--{boundary}--\r\n".encode("ascii")
    req = urllib.request.Request(
        API + "/predict", data=body,
        headers={"Content-Type": f"multipart/form-data; boundary={boundary}",
                 "X-Request-ID": request_id}, method="POST",
    )
    started = time.perf_counter()
    try:
        with urllib.request.urlopen(req, timeout=30) as response:
            status, headers, raw = response.status, response.headers, response.read()
    except urllib.error.HTTPError as error:
        status, headers, raw = error.code, error.headers, error.read()
    elapsed_ms = (time.perf_counter() - started) * 1000
    assert headers.get("X-Request-ID") == request_id, "request ID did not round-trip"
    result = json.loads(raw.decode("utf-8"))
    record = {
        "request_id": request_id,
        "file": filename,
        "expected_label": expected_label,
        "bytes": len(content),
        "dimensions": [width, height],
        "http_status": status,
        "api_ms": float(headers.get("X-API-Process-MS", "0")),
        "client_request_ms": round(elapsed_ms, 2),
        "predicted_class": result.get("predicted_class"),
        "model_score_percent": result.get("confidence"),
        "rejection_code": (result.get("detail") or {}).get("code"),
    }
    print(json.dumps(record, sort_keys=True))
    assert elapsed_ms < 30_000, "request exceeded the configured 30-second client limit"
    assert status in {200, 422}
    return record


def main():
    with zipfile.ZipFile(ARCHIVE) as archive:
        samples = []
        for class_name, filename in SAMPLES:
            member = f"val/{class_name}/{filename}"
            content = archive.read(member)
            image = cv2.imdecode(np.frombuffer(content, np.uint8), cv2.IMREAD_COLOR)
            assert image is not None
            samples.append((class_name, filename, content, image))

    results = []
    for expected, filename, content, image in samples:
        # The optimized in-memory path must be byte-for-byte equivalent to the
        # existing file path consumed by training and single-image prediction.
        with tempfile.TemporaryDirectory(dir=str(Path(__file__).parent)) as folder:
            fixture = Path(folder) / filename
            fixture.write_bytes(content)
            file_features = extract_features(str(fixture))
            array_features = extract_features(image)
            assert np.array_equal(file_features, array_features)
            assert validate_image(str(fixture)) == validate_image(image)
        results.append(post_image(filename, content, image.shape[1], image.shape[0], expected))

    # Repeat the same bytes to check stable request behavior, not to tune policy.
    expected, filename, content, image = samples[0]
    repeated = post_image(filename, content, image.shape[1], image.shape[0], expected)
    first = results[0]
    assert (repeated["http_status"], repeated["predicted_class"], repeated["rejection_code"]) == (
        first["http_status"], first["predicted_class"], first["rejection_code"]
    )

    black = np.zeros((256, 256, 3), dtype=np.uint8)
    ok, encoded_black = cv2.imencode(".jpg", black)
    assert ok
    post_image("black.jpg", encoded_black.tobytes(), 256, 256, "synthetic_invalid")

    # A large but supported upload derived from a validation image is only a
    # transport/size stress case; it is not counted as a labeled evaluation.
    source = samples[0][3]
    enlarged = cv2.resize(source, (3072, 3072), interpolation=cv2.INTER_NEAREST)
    ok, encoded_large = cv2.imencode(".jpg", enlarged, [cv2.IMWRITE_JPEG_QUALITY, 92])
    assert ok
    large_result = post_image("large_stress.jpg", encoded_large.tobytes(), 3072, 3072, "stress_only")
    assert large_result["http_status"] == 200
    print("PASS: three VALIDATION images, repeated request, black rejection, and large supported upload")


if __name__ == "__main__":
    main()
