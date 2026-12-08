"""Predict the top three classes for one or more JPG/PNG leaf images.

From the project root:
    python .\\Source_Code\\predict.py .\\Model\\tomatocare_logreg.joblib leaf.jpg
"""
import argparse
import hashlib
import json
import sys
from pathlib import Path

import joblib
import numpy as np
from PIL import Image, UnidentifiedImageError

from features import extract_features
from input_validation import validate_image


SUPPORTED_FORMATS = {"JPEG", "PNG"}
EXPECTED_FEATURES = 2306
POLICY_PATH = Path(__file__).resolve().parent / "prediction_policy.json"
REFERENCE_PATH = Path(__file__).resolve().parent / "feature_centroids.npz"


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("model", help="Saved TomatoCare joblib bundle")
    parser.add_argument("images", nargs="+", help="One or more JPG or PNG image paths")
    args = parser.parse_args(argv)

    model_path = Path(args.model)
    if not model_path.is_file():
        parser.error("model file does not exist: {}".format(model_path))
    try:
        bundle = joblib.load(str(model_path))
        model = bundle["model"]
        classes = list(bundle["classes"])
    except Exception as exc:
        print("Error: could not load model bundle '{}': {}".format(model_path, exc), file=sys.stderr)
        return 2

    if int(getattr(model, "n_features_in_", -1)) != EXPECTED_FEATURES:
        print("Error: saved model does not accept the expected 2306 features.", file=sys.stderr)
        return 2

    try:
        policy = json.loads(POLICY_PATH.read_text(encoding="utf-8"))
        model_hash = hashlib.sha256(model_path.read_bytes()).hexdigest().upper()
        if model_hash != policy["model_sha256"]:
            raise ValueError("model SHA-256 does not match the frozen validation policy")
    except Exception as exc:
        print("Error: prediction policy is missing or invalid: {}".format(exc), file=sys.stderr)
        return 2
    try:
        centroid_hash = hashlib.sha256(REFERENCE_PATH.read_bytes()).hexdigest().upper()
        if centroid_hash != policy["centroid_sha256"]:
            raise ValueError("centroid SHA-256 does not match the validation policy")
        with np.load(REFERENCE_PATH, allow_pickle=False) as reference:
            centers = np.asarray(reference["centers"], dtype=np.float32)
            distance_cutoff = float(reference["cutoff"])
        if centers.shape != (len(classes), EXPECTED_FEATURES) or not np.isfinite(centers).all():
            raise ValueError("centroid array shape or values are invalid")
        if not np.isclose(distance_cutoff, policy["feature_distance_cutoff"], rtol=0, atol=1e-6):
            raise ValueError("centroid cutoff differs from policy")
    except Exception as exc:
        print("Error: feature reference is missing or invalid: {}".format(exc), file=sys.stderr)
        return 2

    failed = False
    uncertain = False
    for image_path in args.images:
        path = Path(image_path)
        try:
            if path.suffix.lower() not in {".jpg", ".jpeg", ".png"}:
                raise ValueError("unsupported image extension; use JPG or PNG")
            if not path.is_file():
                raise FileNotFoundError("file does not exist")
            try:
                with Image.open(str(path)) as image:
                    if image.format not in SUPPORTED_FORMATS or image.width < 1 or image.height < 1:
                        raise ValueError("file is not a valid JPG or PNG image")
                    image.verify()
            except (UnidentifiedImageError, OSError, SyntaxError) as exc:
                raise ValueError("file is empty, corrupt, or not a readable image") from exc

            image_check = validate_image(path)
            if not image_check.accepted:
                raise ValueError("{}: {}".format(image_check.code, image_check.message))

            features = np.asarray(extract_features(str(path)), dtype=np.float32)
            if features.shape != (EXPECTED_FEATURES,):
                raise ValueError("feature extractor returned {} values; expected {}".format(
                    features.size, EXPECTED_FEATURES))
            scaled = model.named_steps["scaler"].transform(features.reshape(1, -1))[0]
            distance = float(np.min(np.sqrt(np.mean((centers - scaled) ** 2, axis=1))))
            if not np.isfinite(distance) or distance > distance_cutoff:
                uncertain = True
                print("Uncertain: image is outside the supported training-image feature range (distance {:.4f}).".format(distance))
                continue
            probabilities = np.asarray(model.predict_proba(features.reshape(1, -1))[0])
            if probabilities.shape != (len(classes),) or not np.isfinite(probabilities).all():
                raise ValueError("model returned invalid class probabilities")
            top = np.argsort(probabilities)[::-1][:3]
            margin = float(probabilities[top[0]] - probabilities[top[1]])
            if (float(probabilities[top[0]]) < policy["minimum_top1_probability"] or
                    margin < policy["minimum_top1_margin"]):
                uncertain = True
                print("Uncertain: no class is returned (top probability {:.4f}, margin {:.4f}).".format(
                    float(probabilities[top[0]]), margin))
                continue
            print(path)
            for index in top:
                print("   {:45s} {:5.1f}%".format(classes[int(index)], probabilities[index] * 100))
        except (FileNotFoundError, ValueError, OSError) as exc:
            failed = True
            print("Error for '{}': {}".format(path, exc), file=sys.stderr)
        except Exception as exc:
            failed = True
            print("Prediction failed for '{}': {}: {}".format(
                path, type(exc).__name__, exc), file=sys.stderr)
    return 1 if failed else (3 if uncertain else 0)


if __name__ == "__main__":
    sys.exit(main())
