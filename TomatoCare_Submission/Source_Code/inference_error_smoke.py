r"""Exercise CLI prediction validation without changing the saved model.

Run from the ML project root with the same Python environment as inference.
"""
import contextlib
import io
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path

import numpy as np
import cv2

import predict
from features import extract_features


ROOT = Path(__file__).resolve().parent.parent
MODEL = ROOT / "Model" / "tomatocare_logreg.joblib"
ARCHIVE = ROOT / "Dataset" / "TomatoCare_Dataset.zip"


def run_cli(*arguments):
    return subprocess.run([sys.executable, str(Path(__file__).with_name("predict.py")),
                           str(MODEL)] + [str(argument) for argument in arguments],
                          capture_output=True, text=True)


def expect(name, condition, details=""):
    if not condition:
        raise AssertionError("{} failed: {}".format(name, details))
    print("PASS {}".format(name))


def main():
    with tempfile.TemporaryDirectory(prefix="tomatocare_inference_checks_") as directory:
        root = Path(directory)
        missing = root / "missing.jpg"
        unsupported = root / "leaf.gif"
        unsupported.write_bytes(b"not an image")
        non_image = root / "document.jpg"
        non_image.write_text("not an image", encoding="utf-8")
        empty = root / "empty.jpg"
        empty.write_bytes(b"")
        corrupt = root / "corrupt.jpg"
        corrupt.write_bytes(b"\xff\xd8\xff\x00truncated")
        bad_model = root / "bad.joblib"
        bad_model.write_text("not a joblib bundle", encoding="utf-8")

        result = run_cli(missing)
        expect("missing/incorrect image path", result.returncode == 1 and "does not exist" in result.stderr,
               result.stderr)
        result = run_cli(unsupported)
        expect("unsupported image extension", result.returncode == 1 and "unsupported image extension" in result.stderr,
               result.stderr)
        result = run_cli(non_image)
        expect("non-image file", result.returncode == 1 and "not a readable image" in result.stderr, result.stderr)
        result = run_cli(empty)
        expect("empty image file", result.returncode == 1 and "not a readable image" in result.stderr, result.stderr)
        result = run_cli(corrupt)
        expect("corrupted image", result.returncode == 1 and "not a readable image" in result.stderr, result.stderr)

        for name, image in (
            ("black", np.zeros((256, 256, 3), dtype=np.uint8)),
            ("white", np.full((256, 256, 3), 255, dtype=np.uint8)),
            ("uniform", np.full((256, 256, 3), 128, dtype=np.uint8)),
        ):
            path = root / (name + ".png")
            cv2.imwrite(str(path), image)
            result = run_cli(path)
            expect("{} image rejected by CLI quality gate".format(name),
                   result.returncode == 1 and "low_quality_image" in result.stderr, result.stderr)

        small = root / "small.png"
        cv2.imwrite(str(small), np.full((32, 32, 3), 128, dtype=np.uint8))
        result = run_cli(small)
        expect("undersized image rejected", result.returncode == 1 and "invalid_dimensions" in result.stderr,
               result.stderr)

        result = subprocess.run([sys.executable, str(Path(__file__).with_name("predict.py")),
                                 str(root / "absent-model.joblib"), str(missing)],
                                capture_output=True, text=True)
        expect("missing model file", result.returncode == 2 and "model file does not exist" in result.stderr,
               result.stderr)
        result = subprocess.run([sys.executable, str(Path(__file__).with_name("predict.py")),
                                 str(bad_model), str(missing)], capture_output=True, text=True)
        expect("model loading failure", result.returncode == 2 and "could not load model bundle" in result.stderr,
               result.stderr)
        evaluator = Path(__file__).with_name("evaluate.py")
        result = subprocess.run([sys.executable, str(evaluator), "--model", str(root / "absent-model.joblib")],
                                capture_output=True, text=True)
        expect("evaluation missing model", result.returncode == 2 and "model file not found" in result.stderr,
               result.stderr)
        result = subprocess.run([sys.executable, str(evaluator), "--model", str(bad_model)],
                                capture_output=True, text=True)
        expect("evaluation model load failure", result.returncode == 2 and "could not load model" in result.stderr,
               result.stderr)
        result = subprocess.run([sys.executable, str(evaluator), "--archive", str(root / "missing.zip")],
                                capture_output=True, text=True)
        expect("evaluation missing dataset archive",
               result.returncode == 1 and "Dataset archive not found" in result.stderr, result.stderr)

        try:
            extract_features(str(missing))
        except FileNotFoundError:
            print("PASS feature extractor missing-path error")
        else:
            raise AssertionError("feature extractor did not reject a missing image")
        try:
            extract_features(str(non_image))
        except ValueError:
            print("PASS feature extractor decode error")
        else:
            raise AssertionError("feature extractor did not reject a non-image")

        with zipfile.ZipFile(str(ARCHIVE)) as archive:
            member = next(name for name in archive.namelist()
                          if name.startswith("val/bacterial_spot/") and name.lower().endswith(".jpg"))
            valid = root / "valid.jpg"
            valid.write_bytes(archive.read(member))

        blur = root / "blurred.png"
        leaf_image = cv2.imread(str(valid), cv2.IMREAD_COLOR)
        cv2.imwrite(str(blur), cv2.GaussianBlur(leaf_image, (101, 101), 20))
        result = run_cli(blur)
        expect("severely blurred image rejected", result.returncode == 1 and "low_quality_image" in result.stderr,
               result.stderr)

        noise = root / "noise.png"
        cv2.imwrite(str(noise), np.random.default_rng(42).integers(0, 256, (256, 256, 3), dtype=np.uint8))
        result = run_cli(noise)
        expect("random noise abstains without a disease label", result.returncode == 3 and
               "Uncertain" in result.stdout and "healthy" not in result.stdout, result.stdout + result.stderr)
        previous_extractor = predict.extract_features
        predict.extract_features = lambda _path: np.zeros(7, dtype=np.float32)
        captured = io.StringIO()
        try:
            with contextlib.redirect_stderr(captured):
                status = predict.main([str(MODEL), str(valid)])
        finally:
            predict.extract_features = previous_extractor
        expect("incorrect feature dimension", status == 1 and "expected 2306" in captured.getvalue(),
               captured.getvalue())

        result = run_cli(valid)
        expect("valid single-image prediction", result.returncode == 0 and "bacterial_spot" in result.stdout,
               result.stdout + result.stderr)
    print("All inference error smoke checks passed.")


if __name__ == "__main__":
    main()
