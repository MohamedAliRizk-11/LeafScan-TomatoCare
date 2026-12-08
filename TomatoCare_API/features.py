"""
TomatoCare AI - handcrafted feature extraction.
No learned/pretrained model is used here: only classic image processing
(color statistics, texture, shape/edge descriptors).
"""
import numpy as np
import cv2
import os
from skimage.feature import local_binary_pattern, hog, graycomatrix, graycoprops

IMG_SIZE = 128  # working resolution


def _moments(ch):
    ch = ch.reshape(-1).astype(np.float32)
    m = ch.mean()
    s = ch.std() + 1e-6
    sk = np.mean(((ch - m) / s) ** 3)
    return [m, s, sk]


def _leaf_mask(bgr):
    """Rough leaf mask: PlantVillage leaves sit on a smooth gray background.
    Background = low saturation AND brightness close to the border median."""
    hsv = cv2.cvtColor(bgr, cv2.COLOR_BGR2HSV)
    lab = cv2.cvtColor(bgr, cv2.COLOR_BGR2LAB).astype(np.float32)
    border = np.concatenate([lab[:3].reshape(-1, 3), lab[-3:].reshape(-1, 3),
                             lab[:, :3].reshape(-1, 3), lab[:, -3:].reshape(-1, 3)])
    bg = np.median(border, axis=0)
    dist = np.linalg.norm(lab - bg, axis=2)
    mask = (dist > 18) | (hsv[..., 1] > 60)
    mask = cv2.morphologyEx(mask.astype(np.uint8), cv2.MORPH_OPEN, np.ones((3, 3), np.uint8))
    mask = cv2.morphologyEx(mask, cv2.MORPH_CLOSE, np.ones((5, 5), np.uint8))
    if mask.mean() < 0.15:  # fallback: use whole image
        mask = np.ones_like(mask)
    return mask.astype(bool)


def extract_features(path):
    """Extract the established 2,306 features from a path or decoded BGR image.

    The path-based training/inference behavior is unchanged. The API may pass
    its already-decoded OpenCV image so validation and inference do not decode
    the same uploaded bytes again.
    """
    if isinstance(path, np.ndarray):
        bgr = path
        if bgr.size == 0 or bgr.ndim != 3 or bgr.shape[2] != 3:
            raise ValueError("Decoded image must be a non-empty three-channel BGR image.")
    else:
        if not os.path.isfile(path):
            raise FileNotFoundError("Image file does not exist: {}".format(path))
        bgr = cv2.imread(str(path), cv2.IMREAD_COLOR)
        if bgr is None or bgr.size == 0:
            raise ValueError("Image could not be decoded or is empty: {}".format(path))
    bgr = cv2.resize(bgr, (IMG_SIZE, IMG_SIZE), interpolation=cv2.INTER_AREA)
    # light denoise + local contrast normalisation on L channel (CLAHE)
    lab0 = cv2.cvtColor(bgr, cv2.COLOR_BGR2LAB)
    clahe = cv2.createCLAHE(clipLimit=2.0, tileGridSize=(4, 4))
    lab0[..., 0] = clahe.apply(lab0[..., 0])
    bgr_n = cv2.cvtColor(lab0, cv2.COLOR_LAB2BGR)

    mask = _leaf_mask(bgr)
    hsv = cv2.cvtColor(bgr_n, cv2.COLOR_BGR2HSV)
    lab = cv2.cvtColor(bgr_n, cv2.COLOR_BGR2LAB)
    gray = cv2.cvtColor(bgr_n, cv2.COLOR_BGR2GRAY)
    feats = []

    # 1) leaf area ratio
    feats.append([mask.mean()])

    # 2) joint HSV histogram on leaf pixels (H12 x S4 x V4), sqrt-normalised
    h = hsv[..., 0][mask].astype(np.float32) * 2.0  # 0..360
    s = hsv[..., 1][mask]
    v = hsv[..., 2][mask]
    hist, _ = np.histogramdd(np.stack([h, s, v], 1),
                             bins=(12, 4, 4), range=((0, 360), (0, 256), (0, 256)))
    hist = hist.ravel() / max(hist.sum(), 1)
    feats.append(np.sqrt(hist))

    # 3) per-channel moments on leaf pixels (RGB, HSV, Lab)
    for img in (bgr_n, hsv, lab):
        for c in range(3):
            feats.append(_moments(img[..., c][mask]))

    # 4) lesion / symptom colour ratios (relative to leaf area)
    a = lab[..., 1].astype(np.int16) - 128  # green(-) .. red(+)
    b = lab[..., 2].astype(np.int16) - 128  # blue(-) .. yellow(+)
    L = lab[..., 0]
    hh = hsv[..., 0]
    ss = hsv[..., 1]
    vv = hsv[..., 2]
    n = max(mask.sum(), 1)
    green = ((hh >= 30) & (hh <= 85) & (ss > 50)) & mask
    yellow = ((hh >= 18) & (hh < 30) & (ss > 60)) & mask
    brown = ((hh >= 5) & (hh < 18) & (ss > 50) & (vv < 200)) & mask
    dark = (vv < 70) & mask
    pale = ((ss < 50) & (vv > 150)) & mask
    reddish = (a > 8) & mask
    feats.append([green.sum() / n, yellow.sum() / n, brown.sum() / n, dark.sum() / n,
                  pale.sum() / n, reddish.sum() / n])

    # 5) spatial colour layout: 4x4 grid mean/std of a, b, L (spots location/pattern)
    g = 4
    step = IMG_SIZE // g
    lay = []
    for i in range(g):
        for j in range(g):
            blk_m = mask[i * step:(i + 1) * step, j * step:(j + 1) * step]
            for arr in (L, a, b):
                blk = arr[i * step:(i + 1) * step, j * step:(j + 1) * step]
                vals = blk[blk_m] if blk_m.sum() > 20 else blk.reshape(-1)
                lay.extend([vals.mean(), vals.std()])
    feats.append(lay)

    # 6) LBP (uniform) multi-scale on gray, global + 2x2 spatial
    for P, R in ((8, 1), (16, 2), (24, 3)):
        lbp = local_binary_pattern(gray, P, R, method="uniform")
        nb = P + 2
        hg, _ = np.histogram(lbp[mask], bins=nb, range=(0, nb))
        feats.append(np.sqrt(hg / max(hg.sum(), 1)))
        if P <= 16:
            half = IMG_SIZE // 2
            for i in range(2):
                for j in range(2):
                    sub = lbp[i * half:(i + 1) * half, j * half:(j + 1) * half]
                    hg, _ = np.histogram(sub, bins=nb, range=(0, nb))
                    feats.append(np.sqrt(hg / max(hg.sum(), 1)))

    # 7) LBP on the a-channel (texture of colour lesions)
    lbp_a = local_binary_pattern(lab[..., 1], 8, 1, method="uniform")
    hg, _ = np.histogram(lbp_a[mask], bins=10, range=(0, 10))
    feats.append(np.sqrt(hg / max(hg.sum(), 1)))

    # 8) HOG (shape / edge layout)
    hog_v = hog(gray, orientations=9, pixels_per_cell=(16, 16), cells_per_block=(2, 2),
                block_norm="L2-Hys", feature_vector=True)
    feats.append(hog_v)

    # 9) GLCM texture (quantised to 32 levels)
    q = (gray // 8).astype(np.uint8)
    glcm = graycomatrix(q, distances=[1, 3], angles=[0, np.pi / 4, np.pi / 2, 3 * np.pi / 4],
                        levels=32, symmetric=True, normed=True)
    for prop in ("contrast", "dissimilarity", "homogeneity", "energy", "correlation"):
        feats.append(graycoprops(glcm, prop).ravel())

    # 10) edge density & gradient statistics inside leaf
    gx = cv2.Sobel(gray, cv2.CV_32F, 1, 0, ksize=3)
    gy = cv2.Sobel(gray, cv2.CV_32F, 0, 1, ksize=3)
    mag = np.sqrt(gx ** 2 + gy ** 2)
    er = cv2.erode(mask.astype(np.uint8), np.ones((5, 5), np.uint8)).astype(bool)
    mm = mag[er] if er.sum() > 50 else mag.reshape(-1)
    feats.append([mm.mean(), mm.std(), np.percentile(mm, 90), (mm > 100).mean()])

    out = np.concatenate([np.asarray(f, dtype=np.float32).ravel() for f in feats])
    return np.nan_to_num(out)
