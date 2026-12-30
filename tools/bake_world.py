"""Builds the shared city textures from Poly Haven downloads.

python3 tools/bake_world.py <folder with *_diff.jpg / *_nor.jpg> <sky panorama.jpg> assets/world <font folder>

city_color.webp / city_normal.webp: 4x5 slices, imported as Texture2DArray.
The slice order is the layer order used by city_builder.gd.
"""
import math, os, random, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

Image.MAX_IMAGE_PIXELS = None
LAYERS = [
    # name, target mean colour or None, contrast
    ("clean_asphalt", (74, 75, 77), 1.35), ("concrete_pavement", (150, 145, 137), 1.0),
    ("white_stucco_02", (226, 224, 219), 1.0), ("leafy_grass", (92, 110, 56), 0.9),
    ("red_brick", None, 1.0), ("red_brick_03", None, 1.0), ("brick_wall_10", (92, 66, 58), 1.0),
    ("factory_brick", None, 1.0), ("yellow_brick", (178, 150, 108), 0.9), ("whitewashed_brick", (208, 200, 190), 1.0),
    ("painted_plaster_wall", (222, 216, 210), 1.0), ("concrete_wall_008", (168, 163, 152), 1.0),
    ("rectangular_facade_tiles", (104, 106, 106), 1.0), ("pavement_03", (150, 134, 120), 1.0),
    ("palm_tree_bark", (128, 112, 94), 1.0), ("asphalt_04", (120, 118, 114), 1.0),
]
SIZE = 1024


def layer(path, mean, contrast):
    image = np.asarray(Image.open(path).convert("RGB").resize((SIZE, SIZE), Image.LANCZOS), np.float32)
    if mean is not None:
        average = image.reshape(-1, 3).mean(0)
        image = (image / average - 1.0) * contrast + 1.0
        image = image * np.array(mean, np.float32)
    return Image.fromarray(np.clip(image, 0, 255).astype(np.uint8))


SIGNS = [
    ("Anyway Coffee", "pacifico-400", (46, 32, 26), (240, 226, 200)), ("LAST WORD BARBER", "bebas-neue-400", (236, 230, 218), (150, 32, 30)),
    ("SMALL TALK BOOKS", "abril-fatface-400", (24, 58, 52), (236, 220, 180)), ("SECOND OPINION PHARMACY", "barlow-condensed-700", (238, 240, 238), (18, 112, 72)),
    ("NO REFUNDS", "bebas-neue-400", (212, 168, 40), (24, 22, 20)), ("Side Eye Optics", "abril-fatface-400", (30, 34, 44), (232, 236, 240)),
    ("CORNER STORE  24H", "barlow-condensed-700", (176, 34, 30), (250, 244, 232)), ("Bagel Dispute", "pacifico-400", (232, 214, 180), (92, 52, 26)),
    ("CROSSED WIRES", "barlow-condensed-700", (20, 44, 92), (240, 240, 236)), ("Loud Shirts", "pacifico-400", (196, 88, 60), (252, 240, 220)),
    ("HARD FEELINGS GYM", "bebas-neue-400", (22, 22, 24), (238, 196, 60)), ("The Long Story", "abril-fatface-400", (72, 24, 34), (236, 214, 176)),
    ("COAST POLICE", "barlow-condensed-700", (18, 34, 62), (240, 243, 248)), ("LAUNDRY", "barlow-condensed-700", (222, 234, 240), (28, 84, 138)),
    ("Petty Flowers", "pacifico-400", (240, 236, 230), (128, 48, 86)), ("RECORDS & GRUDGES", "bebas-neue-400", (52, 38, 74), (246, 226, 150)),
]


def drawn(fonts):
    """Signs, door, shutter and road paint: (colour, height map) per layer."""
    signs = Image.new("RGB", (SIZE, SIZE))
    draw = ImageDraw.Draw(signs)
    for i, (text, font, back, front) in enumerate(SIGNS):
        x, y, w, h = i % 2 * 512, i // 2 * 128, 512, 128
        draw.rectangle([x, y, x + w, y + h], fill=back)
        size = 96
        while True:
            face = ImageFont.truetype(os.path.join(fonts, font + ".ttf"), size)
            box = draw.textbbox((0, 0), text, font=face)
            if box[2] - box[0] < 452 and box[3] - box[1] < 84:
                break
            size -= 2
        draw.text((x + (w - box[0] - box[2]) / 2, y + (h - box[1] - box[3]) / 2), text, font=face, fill=front)
    door = Image.new("L", (SIZE, SIZE), 200)
    draw = ImageDraw.Draw(door)
    for x in (90, 550):
        for y, h in ((80, 380), (540, 400)):
            for k in range(26):
                draw.rectangle([x + k, y + k, x + 384 - k, y + h - k], outline=200 - abs(13 - k) * -5 - 60)
    rng = np.random.default_rng(3)
    shutter = np.tile((np.sin(np.arange(SIZE) / SIZE * math.tau * 14) * 0.5 + 0.5)[:, None], (1, SIZE)) * 90 + 140
    noise = lambda n: np.asarray(Image.fromarray((rng.random((n, n)) * 255).astype(np.uint8)).resize((SIZE, SIZE), Image.BICUBIC), np.float32) / 255
    paint = 232 - 40 * noise(24) - 70 * np.clip(noise(256) * noise(40) * 3 - 0.9, 0, 1)
    gray = lambda a: Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).convert("RGB")
    heights = [np.zeros((SIZE, SIZE)), np.asarray(door, np.float32) / 24, shutter / 12, np.zeros((SIZE, SIZE))]
    colors = [signs, door.convert("RGB"), gray(shutter - 30 * noise(12)), gray(paint)]
    return colors, heights


def normal(height):
    dx = (np.roll(height, 1, 1) - np.roll(height, -1, 1)) * 0.5
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * 0.5
    n = np.stack([dx, dy, np.ones_like(height)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return Image.fromarray(((n * 0.5 + 0.5) * 255).astype(np.uint8))


def atlas(source, suffix, fonts):
    sheet = Image.new("RGB", (SIZE * 4, SIZE * 5))
    colors, heights = drawn(fonts)
    for i in range(4):
        sheet.paste(colors[i] if suffix == "diff" else normal(heights[i]), (i * SIZE, 4 * SIZE))
    for i, (name, mean, contrast) in enumerate(LAYERS):
        path = os.path.join(source, f"{name}_{suffix}.jpg")
        tile = layer(path, mean, contrast) if suffix == "diff" else Image.open(path).convert("RGB").resize((SIZE, SIZE), Image.LANCZOS)
        sheet.paste(tile, (i % 4 * SIZE, i // 4 * SIZE))
    return sheet


def bleed(image, rounds=24):
    """Spreads leaf colour under the transparent area so mipmaps do not go dark."""
    color, alpha = image.convert("RGB"), image.getchannel("A")
    for _ in range(rounds):
        spread = color.filter(ImageFilter.GaussianBlur(3))
        weight = alpha.filter(ImageFilter.GaussianBlur(3))
        mask = alpha.point(lambda v: 255 if v < 128 else 0)
        w = np.asarray(weight, np.float32)[..., None] / 255.0
        premultiplied = np.asarray(Image.composite(color, Image.new("RGB", color.size), alpha).filter(ImageFilter.GaussianBlur(3)), np.float32)
        filled = np.where(w > 0.004, premultiplied / np.maximum(w, 0.004), np.asarray(spread, np.float32))
        color = Image.composite(Image.fromarray(np.clip(filled, 0, 255).astype(np.uint8)), color, mask)
        alpha = Image.fromarray(np.maximum(np.asarray(alpha), (np.asarray(weight) > 6) * 255).astype(np.uint8))
    out = color.convert("RGBA")
    out.putalpha(image.getchannel("A"))
    return out


def frond():
    """One palm frond seen from above, the stem at the bottom."""
    random.seed(4)
    w, h, s = 512, 1024, 2
    image = Image.new("RGBA", (w * s, h * s), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)
    middle = w * s / 2
    for step in range(150):
        t = step / 149
        y = h * s * (0.93 - 0.86 * t)
        reach = w * s * 0.47 * math.sin(math.pi * min(1.0, 0.12 + t * 0.93)) ** 0.6 * (1.0 if t < 0.8 else 1.0 - (t - 0.8) * 2.2)
        for side in (-1, 1):
            length = reach * random.uniform(0.86, 1.04)
            rise = -h * s * (0.05 + 0.075 * t) * random.uniform(0.8, 1.2)
            thick = s * random.uniform(3.6, 5.6)
            tip = (middle + side * length, y + rise)
            bend = (middle + side * length * 0.5, y + rise * 0.72)
            shade = random.uniform(0.72, 1.12)
            green = tuple(int(c * shade) for c in (96, 122, 50))
            if random.random() < 0.05:
                green = (150, 132, 74)
            draw.polygon([(middle, y - thick), bend, tip, (bend[0], bend[1] + thick * 1.6), (middle, y + thick)], fill=green + (255,))
            draw.line([(middle, y), bend, tip], fill=tuple(int(c * 0.78) for c in green) + (255,), width=s)
    draw.polygon([(middle - 7 * s, h * s), (middle - 1 * s, h * s * 0.05), (middle + 1 * s, h * s * 0.05), (middle + 7 * s, h * s)], fill=(142, 138, 78, 255))
    return bleed(image.resize((w, h), Image.LANCZOS))


def leaves():
    """A twig cluster for broadleaf street trees."""
    random.seed(9)
    size, s = 1024, 2
    image = Image.new("RGBA", (size * s, size * s), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)
    c = size * s / 2
    twigs = []
    for i in range(16):
        angle = i / 16 * math.tau + random.uniform(-0.15, 0.15)
        length = size * s * random.uniform(0.3, 0.45)
        twigs.append((angle, length))
        draw.line([(c, c), (c + math.cos(angle) * length, c + math.sin(angle) * length)], fill=(84, 70, 52, 255), width=5 * s)
    items = []
    for angle, length in twigs:
        for j in range(44):
            t = random.uniform(0.08, 1.0)
            spread = random.gauss(0, 0.17)
            items.append((random.random(), angle + spread, length * t, angle + random.uniform(-1.3, 1.3)))
    items.sort()
    for depth, angle, distance, turn in items:
        x, y = c + math.cos(angle) * distance, c + math.sin(angle) * distance
        l, b = s * random.uniform(24, 38), s * random.uniform(9, 14)
        shade = 0.55 + 0.6 * depth
        green = tuple(int(v * shade * random.uniform(0.9, 1.1)) for v in (104, 128, 54))
        dx, dy = math.cos(turn), math.sin(turn)
        shape = []
        for k in range(14):
            a = k / 14 * math.tau
            u, v = math.cos(a) * l * 0.5, math.sin(a) * b * (0.55 + 0.45 * abs(math.sin(a)))
            shape.append((x + dx * (u + l * 0.5) - dy * v, y + dy * (u + l * 0.5) + dx * v))
        draw.polygon(shape, fill=green + (255,))
        draw.line([(x, y), (x + dx * l, y + dy * l)], fill=tuple(int(v * 1.25) for v in green) + (255,), width=s)
    return bleed(image.resize((size, size), Image.LANCZOS))


def main(source, sky, out, fonts):
    os.makedirs(out, exist_ok=True)
    atlas(source, "diff", fonts).save(os.path.join(out, "city_color.webp"), quality=88, method=4)
    atlas(source, "nor", fonts).save(os.path.join(out, "city_normal.webp"), quality=88, method=4)
    # The panorama mirrors itself below the horizon; the upper half is enough.
    panorama = Image.open(sky).convert("RGB")
    panorama.crop((0, 0, panorama.width, panorama.height // 2)).save(os.path.join(out, "sky.webp"), quality=92, method=4)
    frond().save(os.path.join(out, "frond.webp"), quality=90, exact=True)
    leaves().save(os.path.join(out, "leaves.webp"), quality=90, exact=True)


main(*sys.argv[1:5])
