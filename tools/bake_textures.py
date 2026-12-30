#!/usr/bin/env python3
"""Pack Rocketbox textures: python3 tools/bake_textures.py <Assets/Avatars> <cast.txt> <raw dir> <out dir>

<name>_color.png   body | head atlas, alpha = how much a texel is upper clothing
<name>_normal.jpg  matching normal atlas at half resolution
<name>_hair.png    alpha-tested hair and lashes
"""
import glob
import os
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SIZE = 1024
# Bone indices from bake_common.gd: spine, shoulders and arms are "upper body".
UPPER = {1, 2, 3, 6, 7, 8, 20, 21, 22}
HANDS = set(range(9, 20)) | set(range(23, 34))


def lab(rgb):
    c = rgb.astype(np.float32) / 255.0
    c = np.where(c > 0.04045, ((c + 0.055) / 1.055) ** 2.4, c / 12.92)
    m = np.array([[0.4124, 0.3576, 0.1805], [0.2126, 0.7152, 0.0722], [0.0193, 0.1192, 0.9505]], np.float32)
    x = c @ m.T / np.array([0.9505, 1.0, 1.089], np.float32)
    f = np.where(x > 0.008856, np.cbrt(x), 7.787 * x + 16 / 116)
    return np.stack([116 * f[..., 1] - 16, 500 * (f[..., 0] - f[..., 1]), 200 * (f[..., 1] - f[..., 2])], -1)


def bleed(image):
    """Fill transparent texels with nearby hair colour so edges and mipmaps stay dark."""
    data = np.asarray(image, np.float32)
    alpha = np.clip((data[..., 3:] - 90.0) / 100.0, 0, 1)
    color = data[..., :3]
    filled, done = color * alpha, alpha.copy()
    for radius in (1.5, 4, 10, 30, 90):
        soft = np.stack([np.asarray(Image.fromarray((color[..., c] * alpha[..., 0]).astype(np.uint8)).filter(ImageFilter.GaussianBlur(radius)), np.float32) for c in range(3)], -1)
        weight = np.asarray(Image.fromarray((alpha[..., 0] * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(radius)), np.float32)[..., None] / 255.0
        guess = soft / np.maximum(weight, 1e-3)
        use = np.where(weight > 0.02, 1.0 - done, 0.0)
        filled += guess * use
        done += use
    out = np.dstack([np.clip(filled, 0, 255), data[..., 3]]).astype(np.uint8)
    return Image.fromarray(out)


def bake(job):
    folder, raw, out = job
    name = os.path.basename(folder).lower()
    files = {os.path.basename(p).lower().rsplit(".", 1)[0]: p for p in glob.glob(folder + "/Textures/*") if p.lower().endswith((".tga", ".png", ".jpg"))}

    def pick(*words):
        for key, path in sorted(files.items()):
            if all(w in key for w in words):
                return Image.open(path)
        return None

    body, head = pick("body", "color"), pick("head", "color")
    atlas = Image.new("RGB", (SIZE * 2, SIZE))
    atlas.paste(body.convert("RGB").resize((SIZE, SIZE), Image.LANCZOS), (0, 0))
    atlas.paste(head.convert("RGB").resize((SIZE, SIZE), Image.LANCZOS), (SIZE, 0))

    with open(f"{raw}/{name}.bin", "rb") as f:
        nv, ni = np.fromfile(f, np.uint32, 2)
        uv = np.fromfile(f, np.float32, nv * 2).reshape(-1, 2)
        bones = np.fromfile(f, np.int32, nv * 4).reshape(-1, 4)
        weights = np.fromfile(f, np.float32, nv * 4).reshape(-1, 4)
        index = np.fromfile(f, np.int32, ni).reshape(-1, 3)
    main = bones[np.arange(nv), weights.argmax(1)]
    region = Image.new("L", (SIZE, SIZE // 2), 0)
    hands = Image.new("L", (SIZE, SIZE // 2), 0)
    border = Image.new("L", (SIZE, SIZE // 2), 0)
    draw_border = ImageDraw.Draw(border)
    draw, draw_hands = ImageDraw.Draw(region), ImageDraw.Draw(hands)
    points = uv * np.array([SIZE, SIZE // 2])
    for tri in index:
        poly = [tuple(p) for p in points[tri]]
        votes = [int(main[v]) for v in tri]
        if sum(v in UPPER for v in votes) >= 2 and points[tri][:, 0].max() <= SIZE / 2 + 1:
            draw.polygon(poly, fill=255, outline=255)
        elif any(v in UPPER or v == 0 for v in votes) and points[tri][:, 0].max() <= SIZE / 2 + 1:
            draw_border.polygon(poly, fill=255, outline=255)
        if sum(v in HANDS for v in votes) == 3:
            draw_hands.polygon(poly, fill=255)
    small = lab(np.asarray(atlas.resize((SIZE, SIZE // 2), Image.BOX)))
    mask = np.asarray(region, np.float32) / 255.0
    skin = small[np.asarray(hands) > 0]
    if len(skin) > 50:
        tone = np.median(skin, 0)
        distance = np.abs(small[..., 0] - tone[0]) * 0.35 + np.hypot(small[..., 1] - tone[1], small[..., 2] - tone[2])
        mask = mask * np.clip((distance - 9.0) / 5.0, 0, 1)
    # Hems and cuffs sit in triangles shared with trousers and hands: take the
    # texels there that match one of the garment's main colours.
    cloth = small[mask > 0.9]
    if len(cloth) > 500:
        random = np.random.default_rng(1)
        centres = cloth[random.choice(len(cloth), 4, replace=False)]
        for _ in range(12):
            nearest = ((cloth[:, None] - centres) ** 2).sum(-1).argmin(1)
            centres = np.stack([cloth[nearest == k].mean(0) if (nearest == k).any() else centres[k] for k in range(4)])
        share = np.bincount(nearest, minlength=4) / len(cloth)
        gap = np.sqrt(((small[:, :, None] - centres[share > 0.12]) ** 2).sum(-1)).min(-1)
        hem = (np.asarray(border) > 0) * np.clip((13.0 - gap) / 4.0, 0, 1)
        mask = np.maximum(mask, hem)
    soft = Image.fromarray((mask * 255).astype(np.uint8)).filter(ImageFilter.MedianFilter(5)).filter(ImageFilter.GaussianBlur(1.0))
    atlas = atlas.convert("RGBA")
    atlas.putalpha(soft.resize(atlas.size, Image.BILINEAR))
    # WebP keeps the four channels small; colour stays visually lossless.
    atlas.save(f"{out}/{name}_color.webp", quality=88, alpha_quality=80, method=6, exact=True)

    half = SIZE // 2
    normal = Image.new("RGB", (SIZE, half), (128, 128, 255))
    for i, part in enumerate(["body", "head"]):
        image = pick(part, "normal")
        if image:
            normal.paste(image.convert("RGB").resize((half, half), Image.LANCZOS), (half * i, 0))
    normal.save(f"{out}/{name}_normal.webp", quality=88, method=6)
    hair = pick("opacity", "color")
    if hair:
        bleed(hair.convert("RGBA").resize((half, half), Image.BOX)).save(f"{out}/{name}_hair.webp", quality=88, alpha_quality=95, method=6, exact=True)
    return name, sorted(files), float(mask.mean())


if __name__ == "__main__":
    source, cast, raw, out = sys.argv[1:5]
    jobs = [(f"{source}/{line.strip()}", raw, out) for line in open(cast) if line.strip()]
    with ProcessPoolExecutor(4) as pool:
        for name, files, area in pool.map(bake, jobs):
            print(f"{name}: shirt {area:.3f} {len(files)} files")
