"""Conservative degenerate/quality gate; this does not identify tomato leaves."""
from dataclasses import dataclass
from pathlib import Path

import cv2
import numpy as np
from PIL import Image, UnidentifiedImageError


MIN_SIDE = 64
MAX_PIXELS = 20_000_000
MIN_GRAY_STD = 3.0
MIN_GRAY_MEAN = 5.0
MAX_GRAY_MEAN = 250.0
# First percentile measured on threshold-development half of VALIDATION only.
MIN_LAPLACIAN_VARIANCE = 32.1690626634052


@dataclass(frozen=True)
class ImageCheck:
    accepted: bool
    code: str
    message: str
    gray_mean: float | None = None
    gray_std: float | None = None
    laplacian_variance: float | None = None


def validate_image(path: str | Path | np.ndarray) -> ImageCheck:
    if isinstance(path, np.ndarray):
        bgr = path
        if bgr.size == 0 or bgr.ndim != 3 or bgr.shape[2] != 3:
            return ImageCheck(False, "invalid_image", "The image could not be decoded.")
        height, width = bgr.shape[:2]
        if width < MIN_SIDE or height < MIN_SIDE:
            return ImageCheck(False, "invalid_dimensions", "Image must be at least 64×64 pixels.")
        if width * height > MAX_PIXELS:
            return ImageCheck(False, "invalid_dimensions", "Image dimensions exceed the 20-megapixel limit.")
    else:
        path = Path(path)
        if not path.is_file():
            return ImageCheck(False, "invalid_image", "Image file does not exist.")
        try:
            with Image.open(path) as im:
                if im.format not in {"JPEG", "PNG"}:
                    return ImageCheck(False, "unsupported_image", "Upload a JPG or PNG image.")
                width, height = im.size
                if width < MIN_SIDE or height < MIN_SIDE:
                    return ImageCheck(False, "invalid_dimensions", "Image must be at least 64×64 pixels.")
                if width * height > MAX_PIXELS:
                    return ImageCheck(False, "invalid_dimensions", "Image dimensions exceed the 20-megapixel limit.")
                im.verify()
        except (UnidentifiedImageError, OSError, SyntaxError, ValueError):
            return ImageCheck(False, "invalid_image", "The file is not a readable JPG or PNG image.")
        bgr = cv2.imread(str(path), cv2.IMREAD_COLOR)
        if bgr is None or bgr.size == 0:
            return ImageCheck(False, "invalid_image", "The image could not be decoded.")
    gray = cv2.cvtColor(bgr, cv2.COLOR_BGR2GRAY)
    mean, std = float(gray.mean()), float(gray.std())
    lap_var = float(cv2.Laplacian(gray, cv2.CV_64F).var())
    if not np.isfinite((mean, std, lap_var)).all():
        return ImageCheck(False, "low_quality_image", "Image quality could not be assessed.", mean, std, lap_var)
    if mean < MIN_GRAY_MEAN or mean > MAX_GRAY_MEAN or std < MIN_GRAY_STD:
        return ImageCheck(False, "low_quality_image", "Image is nearly blank, too dark, or overexposed. Retake it with even lighting.", mean, std, lap_var)
    if lap_var < MIN_LAPLACIAN_VARIANCE:
        return ImageCheck(False, "low_quality_image", "Image is too blurry to analyze. Retake it in focus.", mean, std, lap_var)
    return ImageCheck(True, "ok", "Image has sufficient basic visual detail.", mean, std, lap_var)
