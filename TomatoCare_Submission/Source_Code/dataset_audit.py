r"""Read-only integrity, duplicate, split, and distribution audit of the dataset ZIP.

Run from the ML project root using the project Python environment:
    python .\Source_Code\dataset_audit.py

No archive content is modified. Reports and charts are written under Results/.
"""
import argparse
import csv
import hashlib
import io
import json
import zipfile
from collections import Counter, defaultdict
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont


ROOT = Path(__file__).resolve().parent.parent
DEFAULT_ARCHIVE = ROOT / "Dataset" / "TomatoCare_Dataset.zip"
RESULTS = ROOT / "Results"
SPLITS = ("train", "val", "test")
IMAGE_EXTENSIONS = {".jpg", ".jpeg", ".png", ".bmp", ".tif", ".tiff", ".webp", ".gif"}
POPCOUNT = np.array([bin(value).count("1") for value in range(256)], dtype=np.uint8)


def dct_matrix(size=32):
    k = np.arange(size)[:, None]
    i = np.arange(size)[None, :]
    matrix = np.cos(np.pi * (2 * i + 1) * k / (2 * size)) * np.sqrt(2.0 / size)
    matrix[0, :] = np.sqrt(1.0 / size)
    return matrix


DCT = dct_matrix()


def bits_to_int(bits):
    return int.from_bytes(np.packbits(bits.flatten().astype(np.uint8)).tobytes(), "big")


def analyze_image(data):
    record = {"sha256": hashlib.sha256(data).hexdigest(), "corrupt": False}
    try:
        with Image.open(io.BytesIO(data)) as image:
            image.verify()
        with Image.open(io.BytesIO(data)) as image:
            image.load()
            record.update(format=image.format, mode=image.mode, width=image.width, height=image.height)
            gray = image.convert("L")
            resized = np.asarray(gray.resize((9, 8), Image.Resampling.LANCZOS), dtype=np.float32)
            record["dhash"] = bits_to_int(resized[:, 1:] > resized[:, :-1])
            resized = np.asarray(gray.resize((32, 32), Image.Resampling.LANCZOS), dtype=np.float64)
            low = (DCT @ resized @ DCT.T)[:8, :8]
            median = np.median(low.flatten()[1:])
            record["phash"] = bits_to_int(low > median)
    except Exception as exc:
        record.update(corrupt=True, error="{}: {}".format(type(exc).__name__, str(exc)[:180]))
    return record


def hamming(left, right):
    xor = np.bitwise_xor(left[:, None], right[None, :])
    view = xor.view(np.uint8).reshape(xor.shape + (8,))
    return POPCOUNT[view].sum(axis=-1).astype(np.uint8)


def find_near_pairs(records, split_a, split_b, threshold=4, chunk_size=96):
    a = [item for item in records if item["split"] == split_a and not item["corrupt"]]
    b = [item for item in records if item["split"] == split_b and not item["corrupt"]]
    result = []
    b_d = np.asarray([item["dhash"] for item in b], dtype=np.uint64)
    b_p = np.asarray([item["phash"] for item in b], dtype=np.uint64)
    for start in range(0, len(a), chunk_size):
        left = a[start:start + chunk_size]
        a_d = np.asarray([item["dhash"] for item in left], dtype=np.uint64)
        a_p = np.asarray([item["phash"] for item in left], dtype=np.uint64)
        distance_d = hamming(a_d, b_d)
        distance_p = hamming(a_p, b_p)
        for ai, bi in zip(*np.nonzero((distance_d <= threshold) | (distance_p <= threshold))):
            first, second = left[int(ai)], b[int(bi)]
            if first["sha256"] == second["sha256"]:
                continue
            result.append({
                "split_a": first["split"], "class_a": first["class"], "path_a": first["path"],
                "split_b": second["split"], "class_b": second["class"], "path_b": second["path"],
                "dhash_dist": int(distance_d[ai, bi]), "phash_dist": int(distance_p[ai, bi]),
                "same_class": first["class"] == second["class"],
            })
    return result


def draw_distribution(class_counts, classes, output_path):
    width, height = 1600, 950
    left, top, right, bottom = 90, 75, 30, 280
    plot_w, plot_h = width - left - right, height - top - bottom
    image = Image.new("RGB", (width, height), "white")
    draw = ImageDraw.Draw(image)
    try:
        title_font = ImageFont.truetype("arial.ttf", 24)
        label_font = ImageFont.truetype("arial.ttf", 13)
        tick_font = ImageFont.truetype("arial.ttf", 12)
    except OSError:
        title_font = label_font = tick_font = ImageFont.load_default()
    draw.text((left, 25), "TomatoCare Dataset Class Distribution", fill="#172B27", font=title_font)
    max_value = max(class_counts[s][c] for s in SPLITS for c in classes)
    scale_max = int(np.ceil(max_value / 500.0) * 500)
    for tick in range(0, scale_max + 1, max(1, scale_max // 5)):
        y = top + plot_h - int(plot_h * tick / scale_max)
        draw.line((left, y, left + plot_w, y), fill="#E1E7E4", width=1)
        draw.text((left - 10, y), str(tick), fill="#52625C", font=tick_font, anchor="rm")
    colors = {"train": "#287D63", "val": "#E0A23D", "test": "#527FB5"}
    cluster_w = plot_w / len(classes)
    group_w = cluster_w * 0.78
    bar_w = group_w / len(SPLITS)
    for index, class_name in enumerate(classes):
        base_x = left + index * cluster_w + (cluster_w - group_w) / 2
        for split_index, split in enumerate(SPLITS):
            count = class_counts[split][class_name]
            bar_h = int(plot_h * count / scale_max)
            x0 = int(base_x + split_index * bar_w)
            x1 = int(base_x + (split_index + 1) * bar_w - 2)
            y0 = top + plot_h - bar_h
            draw.rectangle((x0, y0, x1, top + plot_h), fill=colors[split])
        wrapped = class_name.replace("_", "\n")
        draw.multiline_text((left + (index + 0.5) * cluster_w, top + plot_h + 12), wrapped,
                            fill="#26342F", font=label_font, anchor="ma", align="center", spacing=1)
    legend_x, legend_y = left, height - 38
    for split in SPLITS:
        draw.rectangle((legend_x, legend_y, legend_x + 18, legend_y + 16), fill=colors[split])
        draw.text((legend_x + 25, legend_y + 8), split.title(), fill="#26342F", font=tick_font, anchor="lm")
        legend_x += 140
    image.save(output_path)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--archive", default=str(DEFAULT_ARCHIVE))
    parser.add_argument("--near-threshold", type=int, default=4,
                        help="64-bit dHash/pHash Hamming threshold (default: 4)")
    args = parser.parse_args()
    archive = Path(args.archive)
    records, non_images = [], []
    counts = {split: Counter() for split in SPLITS}
    classes_by_split = {split: set() for split in SPLITS}

    with zipfile.ZipFile(str(archive)) as zf:
        image_members = []
        for name in zf.namelist():
            parts = Path(name.replace("\\", "/")).parts
            if len(parts) < 3 or parts[0] not in SPLITS:
                continue
            if name.endswith("/"):
                continue
            if Path(parts[-1]).suffix.lower() not in IMAGE_EXTENSIONS:
                non_images.append(name)
                continue
            image_members.append((name, parts[0], parts[1]))
        for index, (name, split, class_name) in enumerate(image_members, 1):
            data = zf.read(name)
            details = analyze_image(data)
            record = {"path": name, "split": split, "class": class_name, "size_bytes": len(data)}
            record.update(details)
            records.append(record)
            counts[split][class_name] += 1
            classes_by_split[split].add(class_name)
            if index % 2000 == 0:
                print("Scanned {} of {} image files".format(index, len(image_members)), flush=True)

    classes = sorted(set.union(*classes_by_split.values()))
    hash_groups = defaultdict(list)
    for record in records:
        if not record["corrupt"]:
            hash_groups[record["sha256"]].append(record)
    exact_groups = [group for group in hash_groups.values() if len(group) > 1]
    exact_cross_split = sum(len({item["split"] for item in group}) > 1 for group in exact_groups)
    bad_records = [record for record in records if record["corrupt"]]
    near_pairs = []
    for split_a, split_b in (("train", "val"), ("train", "test"), ("val", "test")):
        near_pairs.extend(find_near_pairs(records, split_a, split_b, args.near_threshold))

    split_totals = {split: sum(counts[split].values()) for split in SPLITS}
    minimum = min(counts["train"].values())
    maximum = max(counts["train"].values())
    class_distribution = {split: {class_name: counts[split][class_name] for class_name in classes}
                          for split in SPLITS}
    summary = {
        "archive": str(archive), "total_images": len(records), "non_image_files": len(non_images),
        "class_count": len(classes), "classes": classes, "class_distribution": class_distribution,
        "split_totals": split_totals,
        "split_percentages": {split: round(split_totals[split] * 100 / max(1, len(records)), 2)
                              for split in SPLITS},
        "corrupted_images": len(bad_records), "exact_duplicate_groups": len(exact_groups),
        "exact_duplicate_cross_split_groups": exact_cross_split,
        "near_duplicate_threshold": args.near_threshold,
        "near_duplicate_pairs": len(near_pairs),
        "near_duplicate_same_class": sum(pair["same_class"] for pair in near_pairs),
        "near_duplicate_cross_class": sum(not pair["same_class"] for pair in near_pairs),
        "near_duplicate_by_split_pair": {
            "train_val": sum(p["split_a"] == "train" and p["split_b"] == "val" for p in near_pairs),
            "train_test": sum(p["split_a"] == "train" and p["split_b"] == "test" for p in near_pairs),
            "val_test": sum(p["split_a"] == "val" and p["split_b"] == "test" for p in near_pairs),
        },
        "train_imbalance_ratio": maximum / minimum if minimum else None,
        "formats": dict(Counter(record.get("format", "unreadable") for record in records)),
        "color_modes": dict(Counter(record.get("mode", "unreadable") for record in records)),
        "image_dimensions": dict(Counter("{}x{}".format(record.get("width"), record.get("height"))
                                         for record in records if not record["corrupt"])),
    }

    RESULTS.mkdir(exist_ok=True)
    with open(RESULTS / "dataset_audit.json", "w", encoding="utf-8") as stream:
        json.dump(summary, stream, indent=2)
    with open(RESULTS / "dataset_class_distribution.csv", "w", newline="", encoding="utf-8") as stream:
        writer = csv.writer(stream)
        writer.writerow(["class"] + list(SPLITS) + ["total"])
        for class_name in classes:
            row = [counts[split][class_name] for split in SPLITS]
            writer.writerow([class_name] + row + [sum(row)])
    with open(RESULTS / "near_duplicates_cross_split.csv", "w", newline="", encoding="utf-8") as stream:
        fields = ["split_a", "class_a", "path_a", "split_b", "class_b", "path_b",
                  "dhash_dist", "phash_dist", "same_class"]
        writer = csv.DictWriter(stream, fieldnames=fields)
        writer.writeheader()
        writer.writerows(near_pairs)
    with open(RESULTS / "corrupted_images.csv", "w", newline="", encoding="utf-8") as stream:
        writer = csv.DictWriter(stream, fieldnames=["split", "class", "path", "error"])
        writer.writeheader()
        writer.writerows({key: record.get(key, "") for key in ("split", "class", "path", "error")}
                         for record in bad_records)
    draw_distribution(counts, classes, RESULTS / "dataset_class_distribution.png")

    print(json.dumps(summary, indent=2))
    print("Audit outputs written to {}".format(RESULTS))


if __name__ == "__main__":
    main()
