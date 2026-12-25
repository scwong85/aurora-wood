"""Paints everything that is not a 3D render: tilesets, parallax layers, effects and UI frames.

Usage: python paint.py ASSETS_DIR [tiles] [backgrounds] [fx] [ui] [region ...]
Shapes are drawn at 4x and reduced, colours come from the region palettes below.
"""
import math
import os
import random
import sys

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

SS = 4
INK = (62, 42, 46)

THEMES = {
    "village": dict(sky=("8fd3f0", "dff3e6"), far=("a9d3c4", "8fc2b2"), mid=("8ac07a", "6fab66"), near=("5f9f58", "4b8a4d"),
                    grass=("8ed65e", "6fbf4a", "4f9b3c"), dirt=("b98556", "a27047", "8a5c3a"), wood=("c08b55", "9a6a3e")),
    "meadow": dict(sky=("ffcf8f", "fff1cf"), far=("e8c08f", "d9a878"), mid=("c9c26a", "adb055"), near=("8fa64a", "758f40"),
                   grass=("c4dc5a", "a3c243", "7b9c34"), dirt=("c48a58", "a87049", "8d5b3b"), wood=("c99659", "a27242")),
    "mine": dict(sky=("1f2540", "39406b"), far=("353c62", "2d3356"), mid=("2c3150", "252a45"), near=("20243b", "1a1d31"),
                 grass=("8b93b5", "6f7799", "565d7c"), dirt=("5d6382", "4c5270", "3e435e"), wood=("8f6a4a", "6e4e36")),
    "swamp": dict(sky=("86b8ad", "e9edc4"), far=("a3c4ae", "88b09c"), mid=("6f9f84", "578a72"), near=("3f6e60", "32594f"),
                  grass=("a5c95a", "7fa845", "567f3a"), dirt=("7d6a58", "675547", "524338"), wood=("9a8060", "766048")),
    "snow": dict(sky=("1d2c5c", "86b5dc"), far=("7f9fd0", "6787bd"), mid=("7fa3cf", "5f84b6"), near=("41649a", "334f80"),
                 grass=("ffffff", "e3f1fb", "b5d2ea"), dirt=("7d93b8", "667ca4", "52668c"), wood=("a87c56", "85603f")),
    "desert": dict(sky=("5fb4dc", "ffe9c4"), far=("eeb98a", "dc9c70"), mid=("e8b070", "cf8f56"), near=("c47f4c", "a5653d"),
                   grass=("ffe3a0", "f5c878", "dba254"), dirt=("d99c62", "c08049", "a0653a"), wood=("b9804a", "8f5f36")),
    "sky": dict(sky=("5aa7ee", "d8f0ff"), far=("cfe4f8", "b4d2f0"), mid=("e6f2fd", "c3dcf4"), near=("ffffff", "d6e8f8"),
                grass=("a5e6b4", "7ccf9c", "4fa77f"), dirt=("c8cfe6", "aab4d3", "8a94b8"), wood=("dcc08a", "b2935c")),
    "ruins": dict(sky=("2c1f55", "e58f8c"), far=("8b629a", "74508a"), mid=("6a4a84", "543a70"), near=("43305f", "33244c"),
                  grass=("86c6a4", "5fa389", "417a6e"), dirt=("8f82aa", "75698f", "5a5075"), wood=("a08a78", "7d6a5c")),
    "aurora": dict(sky=("101a4a", "4fb3a8"), far=("3f8f96", "2f6f86"), mid=("2b5a78", "214564"), near=("1c3a58", "142a45"),
                   grass=("8ff5cf", "4fcfa8", "2f8f86"), dirt=("5f6a9a", "4a5282", "373d66"), wood=("a88fd0", "7f6aac")),
    "shore": dict(sky=("7a6fc4", "ffc9a0"), far=("a88fd0", "7f7fc4"), mid=("5f8fc4", "3f6fae"), near=("f5d9a8", "d9ae7f"),
                  grass=("fff0c4", "f5d99a", "dcb478"), dirt=("d9b48a", "c0966c", "9f7654"), wood=("a8b0c0", "7f8aa0")),
    "deep": dict(sky=("3fb0c8", "163a78"), far=("2f86ac", "22608f"), mid=("235f92", "1a4678"), near=("173a66", "0f2748"),
                 grass=("8fe8d0", "4fc4b4", "2f8f98"), dirt=("5a7fa8", "46688f", "344f74"), wood=("c8a08f", "9a7468")),
}
BARE = {"mine", "snow", "desert", "shore"}  # regions without grass tufts


def rgb(text, alpha=255):
    return tuple(int(text[i:i + 2], 16) for i in (0, 2, 4)) + (alpha,)


def mix(a, b, t):
    return tuple(int(round(x + (y - x) * t)) for x, y in zip(a, b))


def canvas(w, h, color=(0, 0, 0, 0)):
    image = Image.new("RGBA", (w * SS, h * SS), color)
    return image, ImageDraw.Draw(image)


def reduce(image):
    # Resize premultiplied so transparent edges do not pick up dark fringes.
    data = np.asarray(image).astype(np.float32)
    alpha = data[..., 3:4] / 255
    pre = Image.fromarray(np.uint8(np.concatenate([data[..., :3] * alpha, data[..., 3:4]], -1) + 0.5), "RGBA")
    small = np.asarray(pre.resize((image.width // SS, image.height // SS), Image.LANCZOS)).astype(np.float32)
    a = np.maximum(small[..., 3:4], 1) / 255
    return Image.fromarray(np.uint8(np.clip(np.concatenate([small[..., :3] / a, small[..., 3:4]], -1), 0, 255)), "RGBA")


def save(image, *path):
    target = os.path.join(ROOT, *path)
    os.makedirs(os.path.dirname(target), exist_ok=True)
    image.save(target, optimize=True)


def sc(*values):
    return [v * SS for v in values]


def blob(draw, x, y, rx, ry, color):
    draw.ellipse(sc(x - rx, y - ry, x + rx, y + ry), fill=color)


# ---- Tilesets: 6x4 tiles of 64 px --------------------------------------------------------------

def tileset(theme):
    p = THEMES[theme]
    grass, dirt, wood = ([rgb(c) for c in p[k]] for k in ("grass", "dirt", "wood"))
    t = 64
    sheet = Image.new("RGBA", (t * 6, t * 4))
    rnd = random.Random(theme)

    def earth(column, top):
        image, draw = canvas(t, t, dirt[1])
        for _ in range(9):
            x, y, r = rnd.uniform(6, 58), rnd.uniform(26 if top else 6, 58), rnd.uniform(3, 8)
            # Keep stones clear of seams so neighbouring tiles always join.
            x, y = min(max(x, r + 2), t - r - 2), min(max(y, r + 2), t - r - 2)
            blob(draw, x, y + 1.5, r, r * 0.72, dirt[2])
            blob(draw, x, y, r, r * 0.68, mix(dirt[1], dirt[0], rnd.uniform(0.35, 1)))
        left, right = column in (0, 5), column in (4, 5)
        for flag, x0, x1 in ((left, 0, 4), (right, t - 4, t)):
            if flag:
                draw.rectangle(sc(x0 - 1, 0, x1, t), fill=INK + (255,))
                draw.rectangle(sc(*((4, 0, 9, t) if x0 == 0 else (t - 9, 0, t - 4, t))), fill=dirt[2])
        if top:
            # Turf cap with a scalloped lower edge.
            for i in range(-1, 9):
                blob(draw, i * 8 + 4, 17 + (i % 3) * 2.2 + 1.8, 6.5, 7.5, mix(dirt[2], INK + (255,), 0.35))
            for i in range(-1, 9):
                blob(draw, i * 8 + 4, 16 + (i % 3) * 2.2, 6, 7, grass[2])
            draw.rectangle(sc(0, 0, t, 15), fill=grass[1])
            for i in range(-1, 9):
                blob(draw, i * 8 + 4, 13 + (i % 3) * 1.6, 5.4, 5, grass[1])
            draw.rectangle(sc(0, 0, t, 6), fill=grass[0])
            draw.rectangle(sc(0, 0, t, 2.6), fill=INK + (255,))
        return reduce(image)

    def plank(column):
        image, draw = canvas(t, t)
        left, right = column in (0, 5), column in (4, 5)
        x0, x1 = 3 if left else -8, t - 3 if right else t + 8
        draw.rounded_rectangle(sc(x0, 0, x1, 27), radius=7 * SS, fill=INK + (255,))
        draw.rounded_rectangle(sc(x0 + 2.6, 2.6, x1 - 2.6, 24.4), radius=5 * SS, fill=wood[1])
        draw.rounded_rectangle(sc(x0 + 2.6, 2.6, x1 - 2.6, 18), radius=5 * SS, fill=wood[0])
        draw.rectangle(sc(max(x0 + 6, 0), 2.6, min(x1 - 6, t), 8), fill=grass[1])
        draw.rectangle(sc(max(x0 + 6, 0), 2.6, min(x1 - 6, t), 5), fill=grass[0])
        for i in range(8):
            x = i * 8 + 4
            if (not left or x > 9) and (not right or x < t - 9):
                blob(draw, x, 8, 3.6, 2.4 + i % 3, grass[1])
        seam = 20 + column * 9
        if not left and not right:
            draw.rectangle(sc(seam, 13, seam + 2, 24.4), fill=mix(wood[1], INK + (255,), 0.4))
        return reduce(image)

    for column in range(6):
        sheet.paste(earth(column, True), (column * t, 0))
        sheet.paste(earth(column, False), (column * t, t))
        sheet.paste(plank(column), (column * t, 2 * t))

    image, draw = canvas(t, t)  # ladder
    for x in (12, 44):
        draw.rectangle(sc(x, -2, x + 9, t + 2), fill=INK + (255,))
        draw.rectangle(sc(x + 2.2, -2, x + 6.8, t + 2), fill=wood[0])
    for y in (9, 41):
        draw.rounded_rectangle(sc(9, y, 56, y + 11), radius=4 * SS, fill=INK + (255,))
        draw.rounded_rectangle(sc(11.2, y + 2.2, 53.8, y + 8.8), radius=3 * SS, fill=mix(wood[0], (255, 255, 255, 255), 0.18))
    sheet.paste(reduce(image), (0, 3 * t))
    for column, knot in ((1, False), (2, True)):
        image, draw = canvas(t, t)
        draw.rectangle(sc(26, 0 if not knot else 8, 38, t), fill=INK + (255,))
        draw.rectangle(sc(28.2, 0 if not knot else 8, 35.8, t), fill=(214, 184, 128, 255))
        for y in range(0, t, 8):
            draw.line(sc(28, y + 6, 36, y + 1), fill=(168, 132, 82, 255), width=2 * SS)
        if knot:
            blob(draw, 32, 9, 12, 9, INK + (255,))
            blob(draw, 32, 8.4, 9.6, 6.8, (214, 184, 128, 255))
        sheet.paste(reduce(image), (column * t, 3 * t))
    for column in (3, 4, 5):  # tufts rising above the surface
        image, draw = canvas(t, t)
        if theme not in BARE or column == 4:
            for _ in range(7 if theme not in BARE else 3):
                x, h, lean = rnd.uniform(6, 58), rnd.uniform(6, 15), rnd.uniform(-4, 4)
                draw.polygon(sc(x - 3.4, t, x + lean, t - h - 2, x + 3.4, t), fill=grass[2])
                draw.polygon(sc(x - 2, t, x + lean, t - h, x + 2, t), fill=grass[rnd.randint(0, 1)])
        sheet.paste(reduce(image), (column * t, 3 * t))
    save(sheet, "tilesets", theme + ".png")


# ---- Parallax layers: tile horizontally -------------------------------------------------------------

BW, BH = 1600, 1000


def wave(seed, width, terms, amplitude):
    """Smooth periodic curve, so layers wrap without a seam."""
    rnd = random.Random(seed)
    x = np.arange(width) / width * math.tau
    y = sum(np.sin(x * k + rnd.uniform(0, math.tau)) * rnd.uniform(0.5, 1) / k ** 0.7 for k in terms)
    return y / np.abs(y).max() * amplitude


def ridge(seed, base, amplitude, terms, top, bottom, rim=None):
    line = base + wave(seed, BW, terms, amplitude)
    yy = np.arange(BH)[:, None]
    depth = np.clip((yy - line[None, :]) / 300, 0, 1)[..., None]
    color = np.array(top[:3]) * (1 - depth) + np.array(bottom[:3]) * depth
    if rim is not None:
        edge = np.clip(1 - np.abs(yy - line[None, :] - 5) / 7, 0, 1)[..., None] * 0.7
        color = color * (1 - edge) + np.array(rim[:3]) * edge
    alpha = np.clip(yy - line[None, :], 0, 1) * 255
    image = np.dstack([color, alpha])
    return Image.fromarray(np.uint8(image), "RGBA"), line


def wrapped(layer, draw_at, x, width):
    """Calls draw_at for x and its wrapped copy near the edge."""
    draw_at(x)
    if x + width > BW:
        draw_at(x - BW)
    if x - width < 0:
        draw_at(x + BW)


def stamp(layer, art, x, y):
    for offset in (-BW, 0, BW):
        px = int(x - art.width / 2 + offset)
        if px + art.width > 0 and px < BW:
            layer.alpha_composite(art, (max(px, 0), int(y - art.height)), (max(-px, 0), 0))


def round_tree(size, leaf, shade, trunk):
    image, draw = canvas(size, int(size * 1.35))
    s = size
    draw.rectangle(sc(s * 0.45, s * 0.75, s * 0.55, s * 1.35), fill=trunk)
    for x, y, r in ((0.5, 0.42, 0.36), (0.28, 0.6, 0.25), (0.72, 0.6, 0.25), (0.5, 0.68, 0.28)):
        blob(draw, x * s, y * s, r * s, r * s * 0.95, shade)
    for x, y, r in ((0.44, 0.36, 0.27), (0.25, 0.56, 0.17), (0.66, 0.54, 0.16)):
        blob(draw, x * s, y * s, r * s, r * s * 0.9, leaf)
    return reduce(image)


def pine(size, leaf, shade, trunk):
    image, draw = canvas(size, int(size * 1.6))
    s = size
    draw.rectangle(sc(s * 0.46, s * 1.2, s * 0.54, s * 1.6), fill=trunk)
    for i in range(4):
        y, w = s * (0.05 + i * 0.3), s * (0.22 + i * 0.085)
        draw.polygon(sc(s * 0.5 - w, y + s * 0.5, s * 0.5, y, s * 0.5 + w, y + s * 0.5), fill=shade)
        draw.polygon(sc(s * 0.5 - w * 0.8, y + s * 0.43, s * 0.5, y, s * 0.5 + w * 0.1, y + s * 0.43), fill=leaf)
    return reduce(image)


def willow(size, leaf, shade, trunk):
    image, draw = canvas(size, int(size * 1.35))
    s, rnd = size, random.Random(size)
    draw.polygon(sc(s * 0.42, s * 1.35, s * 0.47, s * 0.5, s * 0.55, s * 0.5, s * 0.6, s * 1.35), fill=trunk)
    for tone, reach in ((shade, 1.0), (leaf, 0.8)):
        for x, y, r in ((0.5, 0.32, 0.3), (0.26, 0.42, 0.2), (0.74, 0.42, 0.2)):
            blob(draw, x * s, y * s, r * s * reach, r * s * 0.8 * reach, tone)
        for i in range(13):
            x = s * (0.1 + 0.8 * i / 12)
            drop = s * reach * (0.62 + 0.3 * rnd.random() + 0.2 * abs(i / 6 - 1))
            draw.rounded_rectangle(sc(x - s * 0.035, s * 0.4, x + s * 0.035, drop), radius=s * 0.03 * SS, fill=tone)
    return reduce(image)


def aurora(sky, rnd):
    """Soft vertical curtains of light over a starry sky."""
    draw = ImageDraw.Draw(sky)
    for _ in range(150):
        x, y, r = rnd.uniform(0, BW), rnd.uniform(0, BH * 0.45), rnd.uniform(0.8, 2.2)
        draw.ellipse((x - r, y - r, x + r, y + r), fill=(235, 244, 255, 255))
    light = np.asarray(sky).astype(np.float32)
    yy = np.arange(BH)[:, None]
    for i, (color, base) in enumerate((("4fe0a8", 300), ("7ff0d8", 390), ("a98cff", 210))):
        line = base + wave("aurora%d" % i, BW, (1, 2, 3), 70)
        strands = 0.72 + 0.28 * np.sin(np.arange(BW) / BW * math.tau * (40 + i * 13) + wave("s%d" % i, BW, (1, 2, 5), 9))
        above = (line[None, :] - yy) / 210
        glow = np.where(above >= 0, np.clip(1 - above, 0, 1) ** 1.6, np.clip(1 + above * 7, 0, 1)) * strands[None, :] * 0.62
        light[..., :3] += (np.array(rgb(color)[:3]) - light[..., :3]) * glow[..., None]
    return Image.fromarray(np.uint8(np.clip(light, 0, 255)), "RGBA")


def cloud(width, color, shade):
    image, draw = canvas(width, width // 2)
    w = width
    for tone, dy in ((shade, 0.02), (color, -0.015)):
        for x, y, r in ((0.2, 0.36, 0.11), (0.36, 0.27, 0.16), (0.56, 0.24, 0.18), (0.75, 0.33, 0.13)):
            blob(draw, x * w, (y + dy) * w, r * w, r * w * 0.82, tone)
        draw.rounded_rectangle(sc(0.1 * w, (0.33 + dy) * w, 0.88 * w, (0.46 + dy) * w), radius=0.06 * w * SS, fill=tone)
    return reduce(image)


def backgrounds(theme):
    p = THEMES[theme]
    tone = {k: [rgb(c) for c in p[k]] for k in ("sky", "far", "mid", "near")}
    rnd = random.Random(theme + "bg")
    t = np.linspace(0, 1, BH)[:, None, None]
    sky = np.array(tone["sky"][0][:3]) * (1 - t) + np.array(tone["sky"][1][:3]) * t
    sky = Image.fromarray(np.uint8(np.dstack([np.broadcast_to(sky, (BH, BW, 3)), np.full((BH, BW), 255)])), "RGBA")
    if theme == "mine":
        draw = ImageDraw.Draw(sky)
        for _ in range(90):
            x, y, r = rnd.uniform(0, BW), rnd.uniform(0, BH * 0.8), rnd.uniform(1, 2.6)
            draw.ellipse((x - r, y - r, x + r, y + r), fill=mix(tone["sky"][1], rgb("9fe3ff"), rnd.uniform(0.3, 0.9)))
    elif theme in ("snow", "aurora"):
        sky = aurora(sky, rnd)
    elif theme == "deep":
        sky = sunbeams(sky, rnd)
    elif theme == "ruins":
        draw = ImageDraw.Draw(sky)
        for _ in range(190):
            x, y, r = rnd.uniform(0, BW), rnd.uniform(0, BH * 0.55) ** 1.0, rnd.uniform(0.7, 2.4)
            draw.ellipse((x - r, y - r, x + r, y + r), fill=mix(tone["sky"][0], (255, 246, 214, 255), rnd.uniform(0.5, 1)))
        stamp(sky, ringed_planet(), 1120, 410)
    else:
        glow = Image.new("RGBA", sky.size)
        draw = ImageDraw.Draw(glow)
        for r, a in ((250, 40), (170, 60), (100, 220)):
            draw.ellipse((1180 - r, 230 - r, 1180 + r, 230 + r), fill=(255, 250, 220, a))
        sky.alpha_composite(glow.filter(ImageFilter.GaussianBlur(7)))
        for i in range(9):
            w = rnd.randint(170, 340)
            stamp(sky, cloud(w, (255, 255, 255, 235), mix(tone["sky"][0], (255, 255, 255, 255), 0.55)), rnd.uniform(0, BW), rnd.uniform(170, 520))
    save(sky.convert("RGB"), "backgrounds", theme + "_sky.png")

    if theme == "mine":
        return cave(tone, rnd)
    if theme in ("desert", "sky", "ruins", "aurora", "shore", "deep"):
        return {"shore": seaside, "deep": sea_floor, "desert": dunes, "sky": cloudscape, "ruins": broken_city, "aurora": great_wood}[theme](tone, rnd)
    pale = (255, 255, 255, 255)
    far, line = ridge(theme + "f2", 560, 80, (1, 2, 3, 5), mix(tone["far"][0], tone["sky"][1], 0.55), tone["sky"][1])
    front, line = ridge(theme + "f1", 650, 60, (1, 2, 4), tone["far"][0], tone["far"][1], mix(tone["far"][0], pale, 0.25))
    for i in range(26):
        x = rnd.uniform(0, BW)
        size = rnd.randint(34, 58)
        if theme == "swamp":
            stamp(front, willow(size * 2, mix(tone["far"][1], pale, 0.1), mix(tone["far"][1], tone["mid"][1], 0.35), tone["far"][1]), x, line[int(x) % BW] + 12)
            continue
        stamp(front, pine(size, mix(tone["far"][1], pale, 0.1), mix(tone["far"][1], tone["mid"][1], 0.35), tone["far"][1]), x, line[int(x) % BW] + 12)
    far.alpha_composite(front)
    if theme == "swamp":
        haze(far, 640, 0.75)
    save(far, "backgrounds", theme + "_far.png")

    mid, line = ridge(theme + "m", 730, 46, (1, 2, 3, 5), tone["mid"][0], tone["mid"][1], mix(tone["mid"][0], pale, 0.3))
    for i in range(20):
        x = rnd.uniform(0, BW)
        make = {"swamp": willow, "snow": pine}.get(theme) or (round_tree if rnd.random() < 0.7 else pine)
        art = make(rnd.randint(80, 130) + (40 if theme == "swamp" else 0), mix(tone["mid"][0], pale, 0.6 if theme == "snow" else 0.12), mix(tone["mid"][1], tone["near"][1], 0.3), mix(tone["near"][1], INK + (255,), 0.3))
        stamp(mid, art, x, line[int(x) % BW] + 16)
    hills, _ = ridge(theme + "m2", 800, 26, (1, 3, 4), mix(tone["mid"][0], tone["mid"][1], 0.4), tone["mid"][1], mix(tone["mid"][0], pale, 0.2))
    mid.alpha_composite(hills)
    if theme == "swamp":
        haze(mid, 800, 0.6)
    save(mid, "backgrounds", theme + "_mid.png")

    near = Image.new("RGBA", (BW, BH))
    line = 890 + wave(theme + "n", BW, (1, 2, 5), 22)
    for i in range(34):
        x = i * BW / 34 + rnd.uniform(-12, 12)
        size = rnd.randint(90, 150)
        make = pine if theme == "snow" else round_tree
        art = make(size, mix(tone["near"][0], pale, 0.35 if theme == "snow" else 0), tone["near"][1], tone["near"][1])
        stamp(near, art, x, line[int(x) % BW] + size * (1.0 if theme == "snow" else 0.75))
    ground, _ = ridge(theme + "n", 905, 18, (1, 2, 5), tone["near"][0], tone["near"][1])
    near.alpha_composite(ground)
    save(near, "backgrounds", theme + "_near.png")


def great_tree(size, leaf, shade, trunk, lights, seed):
    """An old tree with a wide crown, roots like fingers and lights hanging from its branches."""
    w, h = int(size * 1.3), int(size * 1.7)
    image, draw = canvas(w, h)
    s, rnd = size, random.Random(seed)
    m = w / 2
    draw.polygon(sc(m - s * 0.09, s * 0.55, m + s * 0.09, s * 0.55, m + s * 0.1, s * 1.3, m + s * 0.3, h, m + s * 0.12, h - s * 0.1, m, h, m - s * 0.14, h - s * 0.1, m - s * 0.3, h, m - s * 0.1, s * 1.3), fill=trunk)
    for side in (-1, 1):
        draw.line(sc(m, s * 0.95, m + side * s * 0.2, s * 0.72, m + side * s * 0.42, s * 0.6), fill=trunk, width=int(s * 0.07 * SS))
    puffs = [(0, 0.3, 0.3), (-0.3, 0.42, 0.24), (0.3, 0.4, 0.25), (-0.12, 0.5, 0.24), (0.16, 0.52, 0.22), (-0.46, 0.56, 0.15), (0.47, 0.55, 0.16)]
    for x, y, r in puffs:
        blob(draw, m + x * s, y * s, r * s, r * s * 0.86, shade)
    for x, y, r in puffs[:5]:
        blob(draw, m + (x - 0.05) * s, (y - 0.05) * s, r * s * 0.72, r * s * 0.6, leaf)
    for i in range(7):
        x, top = m + s * (-0.48 + 0.16 * i), s * (0.6 + 0.08 * rnd.random())
        drop = top + s * rnd.uniform(0.08, 0.26)
        draw.line(sc(x, top, x, drop), fill=mix(lights, shade, 0.5), width=int(1.4 * SS))
        blob(draw, x, drop, s * 0.034, s * 0.034, mix(lights, shade, 0.4))
        blob(draw, x, drop, s * 0.022, s * 0.022, lights)
    return reduce(image)


def glow_dots(layer, count, y0, y1, tints, rnd, big=4.2):
    """Soft specks of light, bright in the middle."""
    dots = Image.new("RGBA", layer.size)
    draw = ImageDraw.Draw(dots)
    spots = [(rnd.uniform(12, BW - 12), rnd.uniform(y0, y1), rnd.uniform(1.6, big), rgb(rnd.choice(tints))) for _ in range(count)]
    for x, y, r, tint in spots:
        draw.ellipse((x - r * 3, y - r * 3, x + r * 3, y + r * 3), fill=tint[:3] + (70,))
    dots = dots.filter(ImageFilter.GaussianBlur(3))
    draw = ImageDraw.Draw(dots)
    for x, y, r, tint in spots:
        draw.ellipse((x - r, y - r, x + r, y + r), fill=mix(tint, (255, 255, 255, 255), 0.45))
    layer.alpha_composite(dots)


def great_wood(tone, rnd):
    """The Aurora Wood: trees as tall as hills, with the northern lights caught in their branches."""
    pale, tints = (255, 255, 255, 255), ("9ff5d0", "8fd8ff", "ffd0f0", "fff0a8")
    far, line = ridge("auroraf2", 600, 60, (1, 2, 3), mix(tone["far"][0], tone["sky"][1], 0.55), mix(tone["far"][0], tone["sky"][1], 0.75))
    for i in range(9):
        x = i * BW / 9 + rnd.uniform(-40, 40)
        stamp(far, great_tree(rnd.randint(170, 250), mix(tone["far"][0], tone["sky"][1], 0.45), mix(tone["far"][0], tone["sky"][1], 0.2), mix(tone["far"][1], tone["sky"][1], 0.3), rgb("c9ffe9"), i), x, line[int(x) % BW] + 40)
    front, line = ridge("auroraf1", 700, 40, (1, 2, 4), tone["far"][0], tone["far"][1], mix(tone["far"][0], pale, 0.25))
    for i in range(16):
        x = rnd.uniform(0, BW)
        stamp(front, round_tree(rnd.randint(60, 100), mix(tone["far"][0], pale, 0.1), tone["far"][1], tone["mid"][0]), x, line[int(x) % BW] + 20)
    haze(far, 660, 0.55)
    far.alpha_composite(front)
    save(far, "backgrounds", "aurora_far.png")

    mid, line = ridge("auroram", 790, 34, (1, 2, 3, 5), tone["mid"][0], tone["mid"][1], mix(tone["mid"][0], pale, 0.25))
    for i in range(6):
        x = i * BW / 6 + rnd.uniform(-60, 60)
        stamp(mid, great_tree(rnd.randint(250, 380), mix(tone["mid"][0], rgb("6fd8c0"), 0.32), mix(tone["mid"][0], tone["mid"][1], 0.3), mix(tone["mid"][1], INK + (255,), 0.25), rgb(tints[i % 4]), i + 20), x, line[int(x) % BW] + 46)
    glow_dots(mid, 46, 480, 860, tints, rnd)
    save(mid, "backgrounds", "aurora_mid.png")

    near = Image.new("RGBA", (BW, BH))
    line = 900 + wave("auroran", BW, (1, 2, 5), 18)
    for i in range(30):  # ferns and tall glowing caps
        x = i * BW / 30 + rnd.uniform(-14, 14)
        size = rnd.randint(70, 130)
        image, draw = canvas(size, size)
        if i % 5 == 2:
            draw.line(sc(size * 0.5, size, size * 0.46, size * 0.4), fill=tone["near"][1], width=int(size * 0.09 * SS))
            blob(draw, size * 0.46, size * 0.36, size * 0.3, size * 0.2, mix(tone["near"][0], rgb("6fe0ff"), 0.4))
            draw.rectangle(sc(0, size * 0.42, size, size * 0.6), fill=(0, 0, 0, 0))
            draw.line(sc(size * 0.5, size, size * 0.46, size * 0.42), fill=tone["near"][1], width=int(size * 0.09 * SS))
        else:
            for a in range(-70, 71, 20):
                tip = (size * 0.5 + math.sin(math.radians(a)) * size * 0.46, size - math.cos(math.radians(a)) * size * rnd.uniform(0.6, 0.85))
                bend = (size * 0.5 + math.sin(math.radians(a)) * size * 0.2, size * 0.45)
                draw.polygon(sc(size * 0.46, size, *bend, *tip, bend[0] + size * 0.07, bend[1] + size * 0.05, size * 0.54, size), fill=mix(tone["near"][0], tone["near"][1], rnd.random()))
        stamp(near, reduce(image), x, line[int(x) % BW] + 24)
    ground, _ = ridge("auroran", 908, 16, (1, 2, 5), tone["near"][0], tone["near"][1], mix(tone["near"][0], rgb("6fe0d0"), 0.35))
    near.alpha_composite(ground)
    glow_dots(near, 26, 800, 930, tints, rnd, 3.4)
    save(near, "backgrounds", "aurora_near.png")


def ringed_planet():
    image, draw = canvas(330, 250)
    body, shade, band = (255, 214, 170, 255), (226, 150, 140, 255), (255, 236, 200, 255)
    ring = (255, 240, 210, 210)
    draw.ellipse(sc(5, 92, 325, 162), outline=ring, width=9 * SS)
    draw.ellipse(sc(24, 98, 306, 156), outline=(214, 170, 190, 190), width=6 * SS)
    blob(draw, 165, 125, 82, 82, shade)
    blob(draw, 156, 117, 72, 72, body)
    for y, w in ((92, 50), (118, 66), (140, 56)):
        draw.rounded_rectangle(sc(156 - w, y, 156 + w * 0.8, y + 8), radius=4 * SS, fill=band)
    draw.arc(sc(5, 92, 325, 162), 8, 172, fill=ring, width=9 * SS)
    draw.arc(sc(24, 98, 306, 156), 8, 172, fill=(214, 170, 190, 220), width=6 * SS)
    return reduce(image)


def dunes(tone, rnd):
    """Pyramids and mesas behind rolling sand."""
    pale = (255, 246, 220, 255)
    far, _ = ridge("desertf2", 600, 34, (1, 2, 3), mix(tone["far"][0], tone["sky"][1], 0.5), tone["sky"][1])
    for x, w, h in ((250, 420, 250), (560, 280, 165), (1240, 360, 215)):
        art, draw = canvas(w, h)
        draw.polygon(sc(0, h, w * 0.5, 0, w, h), fill=mix(tone["far"][1], tone["sky"][1], 0.25))
        draw.polygon(sc(0, h, w * 0.5, 0, w * 0.62, h), fill=mix(tone["far"][0], pale, 0.35))
        for k in range(1, 7):
            y = h * k / 7
            draw.line(sc(w * 0.5 - w * 0.5 * k / 7, y, w * 0.5 + w * 0.5 * k / 7, y), fill=mix(tone["far"][1], tone["sky"][1], 0.1)[:3] + (90,), width=2 * SS)
        stamp(far, reduce(art), x, 650)
    front, _ = ridge("desertf1", 668, 40, (1, 2, 4), mix(tone["far"][0], pale, 0.15), tone["far"][1], mix(tone["far"][0], pale, 0.6))
    far.alpha_composite(front)
    save(far, "backgrounds", "desert_far.png")

    mid, line = ridge("desertm", 770, 40, (1, 2, 3), tone["mid"][0], tone["mid"][1], mix(tone["mid"][0], pale, 0.5))
    behind = Image.new("RGBA", mid.size)
    for i in range(6):
        w, h = rnd.randint(130, 260), rnd.randint(110, 230)
        art, draw = canvas(w, h)
        rock, dark = mix(tone["near"][0], tone["mid"][0], 0.45), mix(tone["near"][1], tone["mid"][1], 0.45)
        draw.polygon(sc(0, h, w * 0.14, h * 0.4, w * 0.12, h * 0.06, w * 0.3, 0, w * 0.84, h * 0.03, w * 0.88, h * 0.42, w, h), fill=dark)
        draw.polygon(sc(0, h, w * 0.14, h * 0.4, w * 0.12, h * 0.06, w * 0.3, 0, w * 0.56, h * 0.02, w * 0.6, h), fill=rock)
        for k in (0.2, 0.42, 0.62):
            draw.rectangle(sc(w * 0.13, h * k, w * 0.87, h * k + 7), fill=mix(rock, pale, 0.18))
        x = i * BW / 6 + rnd.uniform(0, 120)
        stamp(behind, reduce(art), x, line[int(x) % BW] + 40)
    behind.alpha_composite(mid)
    for i in range(14):
        x, size = rnd.uniform(0, BW), rnd.randint(46, 88)
        stamp(behind, cactus(size, rgb("7f9f68"), rgb("5f8258")), x, line[int(x) % BW] + rnd.uniform(18, 70))
    save(behind, "backgrounds", "desert_mid.png")

    near, line = ridge("desertn", 885, 30, (1, 2, 5), tone["near"][0], tone["near"][1], mix(tone["near"][0], pale, 0.35))
    behind = Image.new("RGBA", near.size)
    for i in range(9):
        x, size = i * BW / 9 + rnd.uniform(-50, 50), rnd.randint(130, 200)
        make = palm if i % 3 else cactus
        art = make(size, mix(rgb("6a8a4c"), tone["near"][0], 0.25), mix(rgb("4a6c42"), tone["near"][1], 0.3))
        stamp(behind, art, x, line[int(x) % BW] + 22)
    behind.alpha_composite(near)
    save(behind, "backgrounds", "desert_near.png")


def cactus(size, leaf, shade):
    image, draw = canvas(size, int(size * 1.3))
    s = size
    for tone, d in ((shade, 0.0), (leaf, -0.03)):
        k = 0.1 if d == 0 else 0.065
        for x, y0, y1 in ((0.5, 0.08, 1.4), (0.2, 0.42, 0.72), (0.8, 0.3, 0.62)):
            draw.rounded_rectangle(sc((x - k + d) * s, y0 * s, (x + k + d) * s, y1 * s), radius=k * s * SS, fill=tone)
        for x0, x1, y in ((0.2, 0.5, 0.66), (0.5, 0.8, 0.56)):
            draw.rounded_rectangle(sc((x0 - k + d) * s, (y - k) * s, (x1 + k * 0.6 + d) * s, (y + k * 0.7) * s), radius=k * s * SS * 0.8, fill=tone)
    return reduce(image)


def palm(size, leaf, shade):
    image, draw = canvas(int(size * 1.3), int(size * 1.4))
    s = size
    trunk = [(0.6 + 0.12 * math.sin(k / 10 * 1.6), 1.4 - k / 10 * 0.98) for k in range(11)]
    draw.line([(x * s * SS, y * s * SS) for x, y in trunk], fill=mix(shade, rgb("6b4a36"), 0.7), width=int(0.085 * s * SS), joint="curve")
    cx, cy = trunk[-1]
    for tone, reach in ((shade, 0.52), (leaf, 0.44)):
        for a in (-172, -140, -100, -58, -20, 12):
            t = math.radians(a)
            tip = (cx + math.cos(t) * reach, cy + math.sin(t) * reach * 0.62 + 0.16)
            bend = (cx + math.cos(t) * reach * 0.55, cy + math.sin(t) * reach * 0.62 - 0.1)
            under = (bend[0], bend[1] + 0.13)
            draw.polygon([(x * s * SS, y * s * SS) for x, y in ((cx, cy - 0.03), bend, tip, under, (cx, cy + 0.05))], fill=tone)
    return reduce(image)


def island(size, grass, rock, shade, seed):
    rnd = random.Random(seed)
    image, draw = canvas(size, int(size * 0.95))
    s = size
    draw.polygon(sc(0.06 * s, 0.4 * s, 0.94 * s, 0.4 * s, 0.76 * s, 0.6 * s, 0.6 * s, 0.68 * s, 0.5 * s, 0.94 * s, 0.38 * s, 0.7 * s, 0.2 * s, 0.6 * s), fill=shade)
    draw.polygon(sc(0.06 * s, 0.4 * s, 0.66 * s, 0.4 * s, 0.5 * s, 0.64 * s, 0.47 * s, 0.86 * s, 0.36 * s, 0.68 * s, 0.2 * s, 0.58 * s), fill=rock)
    draw.rounded_rectangle(sc(0.03 * s, 0.34 * s, 0.97 * s, 0.44 * s), radius=0.05 * s * SS, fill=grass)
    for x in (0.26, 0.42, 0.7) if seed % 2 else (0.34, 0.62):
        r = rnd.uniform(0.09, 0.14)
        draw.rectangle(sc((x - 0.012) * s, 0.2 * s, (x + 0.012) * s, 0.36 * s), fill=shade)
        blob(draw, x * s, 0.2 * s, r * s, r * s, mix(grass, shade, 0.35))
        blob(draw, (x - 0.02) * s, 0.18 * s, r * s * 0.75, r * s * 0.75, grass)
    return reduce(image)


def bank(layer, tone, y, count, low, high, rnd, spread=26):
    """A solid bank of cumulus: puffs along the top edge, filled below."""
    draw = ImageDraw.Draw(layer)
    top, bottom = tone
    puffs = [(i * BW / count + rnd.uniform(-20, 20), y + rnd.uniform(-spread, spread), rnd.uniform(low, high)) for i in range(count)]
    for color, dy, k in ((bottom, 0, 1.0), (top, -high * 0.12, 0.9)):
        for x, cy, r in puffs:
            for off in (-BW, 0, BW):
                draw.ellipse((x + off - r * k, cy + dy - r * 0.8 * k, x + off + r * k, cy + dy + r * 0.8 * k), fill=color)
        if color is bottom:
            draw.rectangle((0, y + high * 0.3, BW, BH), fill=bottom)
    grad = np.asarray(layer).astype(np.float32).copy()
    yy = np.clip((np.arange(BH)[:, None, None] - y) / 190, 0, 1)
    grad[..., :3] += (np.array(bottom[:3]) - grad[..., :3]) * yy
    layer.paste(Image.fromarray(np.uint8(grad), "RGBA"))


def smooth(layer):
    return layer.filter(ImageFilter.GaussianBlur(0.8))


def sunbeams(sky, rnd):
    """Light falling through the surface, and bubbles on their way up to it."""
    rays = Image.new("RGBA", sky.size)
    draw = ImageDraw.Draw(rays)
    for i in range(9):
        x, w, lean, deep = i * BW / 9 + rnd.uniform(-40, 40), rnd.uniform(26, 90), rnd.uniform(90, 170), rnd.uniform(480, 860)
        for off in (-BW, 0, BW):
            draw.polygon((x + off, -10, x + off + w, -10, x + off + w * 1.7 - lean, deep, x + off - w * 0.5 - lean, deep), fill=(210, 255, 240, rnd.randint(26, 58)))
    fade = np.asarray(rays).astype(float)
    fade[..., 3] *= np.clip(1 - np.arange(BH) / 900, 0, 1)[:, None]
    sky.alpha_composite(Image.fromarray(np.uint8(fade), "RGBA").filter(ImageFilter.GaussianBlur(9)))
    draw = ImageDraw.Draw(sky, "RGBA")
    for _ in range(70):
        x, y, r = rnd.uniform(10, BW - 10), rnd.uniform(0, BH * 0.85), rnd.uniform(1.5, 6)
        draw.ellipse((x - r, y - r, x + r, y + r), outline=(220, 255, 250, 120), width=2)
    return sky


def lighthouse(h, light, shade, roof):
    image = Image.new("RGBA", (h, h + 20))
    draw = ImageDraw.Draw(image)
    x = h / 2
    draw.polygon((x - h * 0.13, h + 20, x + h * 0.13, h + 20, x + h * 0.08, h * 0.24, x - h * 0.08, h * 0.24), fill=light)
    for a in (0.34, 0.58, 0.82):
        w = 0.08 + (a - 0.24) * 0.066
        draw.polygon((x - h * w, h * a, x + h * w, h * a, x + h * (w + 0.008), h * (a + 0.11), x - h * (w + 0.008), h * (a + 0.11)), fill=roof)
    draw.rectangle((x - h * 0.11, h * 0.21, x + h * 0.11, h * 0.245), fill=shade)
    draw.rectangle((x - h * 0.055, h * 0.11, x + h * 0.055, h * 0.21), fill=(255, 243, 176, 255))
    draw.polygon((x - h * 0.09, h * 0.11, x + h * 0.09, h * 0.11, x, h * 0.02), fill=roof)
    return image


def sail(size, hull, cloth):
    image = Image.new("RGBA", (size, size))
    draw = ImageDraw.Draw(image)
    draw.polygon((size * 0.12, size * 0.78, size * 0.88, size * 0.78, size * 0.74, size * 0.98, size * 0.26, size * 0.98), fill=hull)
    draw.polygon((size * 0.48, size * 0.06, size * 0.48, size * 0.72, size * 0.14, size * 0.72), fill=cloth)
    draw.polygon((size * 0.53, size * 0.18, size * 0.53, size * 0.72, size * 0.82, size * 0.72), fill=mix(cloth, hull, 0.18))
    return image


def sea(line_y, seed, top, bottom, foam, rows, rnd):
    """A band of water with rows of small wave crests."""
    layer, line = ridge(seed, line_y, 5, (6, 9, 14), top, bottom, foam)
    draw = ImageDraw.Draw(layer, "RGBA")
    for row in range(rows):
        y = line_y + 26 + row * 26
        for i in range(12):
            x, w = rnd.uniform(0, BW), rnd.uniform(24, 60) * (1 + row * 0.16)
            for off in (-BW, 0, BW):
                draw.arc((x + off - w, y - 6, x + off + w, y + 12), 200, 340, fill=foam[:3] + (130,), width=3)
    return layer


def seaside(tone, rnd):
    """An evening sea: a lighthouse on the far cliffs, boats, then dunes with reeds."""
    pale = (255, 255, 255, 255)
    far, line = ridge("shoref", 640, 70, (1, 2, 3, 5), mix(tone["far"][0], tone["sky"][1], 0.35), mix(tone["far"][1], tone["sky"][1], 0.3), mix(tone["far"][0], pale, 0.4))
    stamp(far, lighthouse(300, mix(rgb("fff5ea"), tone["far"][0], 0.35), mix(rgb("5a6a8f"), tone["far"][0], 0.3), mix(rgb("e8706a"), tone["far"][0], 0.35)), 420, line[420] + 16)
    far.alpha_composite(sea(716, "shoref2", mix(tone["mid"][0], tone["sky"][1], 0.4), mix(tone["mid"][0], tone["sky"][1], 0.15), mix(tone["sky"][1], pale, 0.6), 3, rnd))
    save(far, "backgrounds", "shore_far.png")
    mid = Image.new("RGBA", (BW, BH))
    for x, y, size, cloth in ((250, 812, 130, "fff0dc"), (920, 806, 96, "ffb0a0"), (1330, 816, 150, "ffe08a")):
        stamp(mid, sail(size, mix(rgb("8a6a5c"), tone["mid"][0], 0.25), mix(rgb(cloth), tone["mid"][0], 0.15)), x, y)
    mid.alpha_composite(sea(796, "shorem", tone["mid"][0], tone["mid"][1], mix(tone["mid"][0], pale, 0.6), 5, rnd))
    save(mid, "backgrounds", "shore_mid.png")
    near = Image.new("RGBA", (BW, BH))
    line = 906 + wave("shoren", BW, (1, 2, 4), 20)
    draw = ImageDraw.Draw(near)
    for _ in range(170):
        x = rnd.uniform(0, BW)
        h, lean, y = rnd.uniform(30, 86), rnd.uniform(-18, 18), line[int(x) % BW] + 14
        for off in (-BW, 0, BW):
            draw.polygon((x + off - 4, y, x + off + lean, y - h, x + off + 4, y), fill=mix(rgb("a8b87a"), tone["near"][1], rnd.uniform(0.1, 0.55)))
    ground, _ = ridge("shoren", 906, 20, (1, 2, 4), tone["near"][0], tone["near"][1], mix(tone["near"][0], pale, 0.5))
    near.alpha_composite(ground)
    save(near, "backgrounds", "shore_near.png")


def kelp(h, leaf, shade, rnd):
    image = Image.new("RGBA", (120, h))
    draw = ImageDraw.Draw(image)
    turn, lean = rnd.uniform(0, 6.28), rnd.uniform(14, 26)
    points = [(60 + math.sin(turn + i * 0.55) * lean * (i / 16), h - i * h / 17) for i in range(17)]
    draw.line(points, fill=shade, width=7, joint="curve")
    for i in range(2, 16):
        x, y = points[i]
        way = 1 if i % 2 else -1
        size = 34 - i
        draw.polygon((x, y + 5, x + way * size * 0.6, y - 13, x + way * size, y - 26, x + way * size * 0.3, y - 14), fill=leaf if i % 3 else shade)
    return image


def lost_house(w, h, wall, roof, window):
    """A house that slid into the sea with its lamps still lit."""
    image = Image.new("RGBA", (w * 2, h * 2))
    draw = ImageDraw.Draw(image)
    x = w / 2
    draw.rectangle((x, h * 0.9, x + w, h * 2), fill=wall)
    draw.polygon((x - w * 0.14, h * 0.92, x + w * 1.14, h * 0.92, x + w * 0.62, h * 0.42, x + w * 0.38, h * 0.42), fill=roof)
    draw.rectangle((x + w * 0.72, h * 0.36, x + w * 0.86, h * 0.7), fill=roof)
    for row in range(3):
        for col in range(3):
            draw.rounded_rectangle((x + w * (0.14 + col * 0.27), h * (1.03 + row * 0.3), x + w * (0.29 + col * 0.27), h * (1.19 + row * 0.3)), 4, fill=window if (row * 2 + col) % 3 else mix(wall, roof, 0.6))
    return image


def sea_floor(tone, rnd):
    """What people forgot lies here: houses, a clock tower, a wheel from a fair, all of it overgrown."""
    lamp = rgb("ffe9a0")
    far, line = ridge("deepf", 660, 46, (1, 2, 3, 5), tone["far"][0], tone["far"][1], mix(tone["far"][0], tone["sky"][0], 0.5))
    town = Image.new("RGBA", (BW, BH))
    for i, (x, w, h, lean) in enumerate(((120, 90, 120, 6), (260, 74, 160, -4), (520, 110, 110, 9), (980, 84, 150, -8), (1120, 96, 190, 3), (1440, 100, 120, -6))):
        house = lost_house(w, h, mix(tone["far"][0], tone["sky"][0], 0.2), mix(tone["far"][1], tone["mid"][0], 0.4), mix(lamp, tone["far"][0], 0.35)).rotate(lean, resample=Image.BICUBIC, expand=True)
        stamp(town, house, x, line[x] + 60)
    town.alpha_composite(far)
    save(town, "backgrounds", "deep_far.png")
    mid, line = ridge("deepm", 780, 34, (1, 2, 4, 5), tone["mid"][0], tone["mid"][1], mix(tone["mid"][0], tone["sky"][0], 0.35))
    things = Image.new("RGBA", (BW, BH))
    draw = ImageDraw.Draw(things)
    iron, x, y, r = mix(tone["mid"][0], tone["sky"][0], 0.28), 430, 600, 168  # a fairground wheel
    draw.polygon((x - 90, 840, x - 74, 840, x + 6, y, x - 6, y), fill=iron)
    draw.polygon((x + 74, 840, x + 90, 840, x + 6, y, x - 6, y), fill=iron)
    for ring in (r, r - 16):
        draw.ellipse((x - ring, y - ring, x + ring, y + ring), outline=iron, width=7)
    for i in range(12):
        a = i * math.tau / 12 + 0.1
        draw.line((x, y, x + math.cos(a) * r, y + math.sin(a) * r), fill=iron, width=4)
        cx, cy = x + math.cos(a) * r, y + math.sin(a) * r + 14
        draw.rounded_rectangle((cx - 15, cy - 12, cx + 15, cy + 12), 6, fill=mix(rgb(("ff9f8f", "ffd98a", "8fe0c8")[i % 3]), tone["mid"][0], 0.45))
    clock = lost_house(110, 210, mix(tone["mid"][0], tone["sky"][0], 0.2), mix(tone["mid"][1], tone["near"][0], 0.3), mix(lamp, tone["mid"][0], 0.2))
    dial = ImageDraw.Draw(clock)
    dial.ellipse((78, 98, 142, 162), fill=mix(lamp, tone["mid"][0], 0.25))
    dial.line((110, 130, 110, 108), fill=tone["near"][0], width=5)
    dial.line((110, 130, 127, 138), fill=tone["near"][0], width=5)
    stamp(things, clock.rotate(-7, resample=Image.BICUBIC, expand=True), 1190, 880)
    things.alpha_composite(mid)
    for _ in range(26):
        x = rnd.uniform(0, BW)
        stamp(things, kelp(rnd.randint(120, 300), mix(rgb("3f9f90"), tone["mid"][0], 0.35), mix(rgb("2f7f80"), tone["mid"][1], 0.4), rnd), x, line[int(x) % BW] + 26)
    save(things, "backgrounds", "deep_mid.png")
    near = Image.new("RGBA", (BW, BH))
    line = 912 + wave("deepn", BW, (1, 2, 5), 18)
    for _ in range(38):
        x = rnd.uniform(0, BW)
        stamp(near, kelp(rnd.randint(90, 210), mix(rgb("2f7f80"), tone["near"][0], 0.5), mix(tone["near"][0], tone["near"][1], 0.4), rnd), x, line[int(x) % BW] + 30)
    draw = ImageDraw.Draw(near)
    for _ in range(26):  # round corals
        x, r = rnd.uniform(0, BW), rnd.uniform(16, 44)
        y = line[int(x) % BW] + 8
        for off in (-BW, 0, BW):
            draw.pieslice((x + off - r, y - r, x + off + r, y + r), 180, 360, fill=mix(rgb(rnd.choice(("b0608f", "c07f6f", "6f6fb4"))), tone["near"][0], 0.55))
    ground, _ = ridge("deepn", 912, 18, (1, 2, 5), tone["near"][0], tone["near"][1], mix(tone["near"][0], rgb("5fc4c4"), 0.35))
    near.alpha_composite(ground)
    save(near, "backgrounds", "deep_near.png")


def cloudscape(tone, rnd):
    """Cloud banks with floating islands between them; the lowest cloud hides the ground's end."""
    leaf, rock, shade = rgb("8fd0b0"), rgb("b9c3e2"), rgb("8f9cc8")
    far = Image.new("RGBA", (BW, BH))
    for i, (x, y, size) in enumerate(((180, 520, 200), (620, 430, 130), (980, 560, 240), (1400, 450, 160))):
        stamp(far, island(size, mix(leaf, tone["sky"][1], 0.45), mix(rock, tone["sky"][1], 0.45), mix(shade, tone["sky"][1], 0.45), i), x, y)
    bank(far, (mix(tone["far"][0], (255, 255, 255, 255), 0.5), tone["far"][1]), 690, 22, 50, 95, rnd)
    save(smooth(far), "backgrounds", "sky_far.png")
    mid = Image.new("RGBA", (BW, BH))
    for i, (x, y, size) in enumerate(((420, 690, 300), (1180, 640, 260))):
        art = island(size, mix(leaf, tone["sky"][1], 0.15), mix(rock, tone["sky"][1], 0.15), mix(shade, tone["sky"][1], 0.15), i + 5)
        stamp(mid, art, x, y)
    draw = ImageDraw.Draw(mid)
    for x, y, r, c in ((800, 470, 46, "f2857a"), (110, 520, 34, "ffd27a"), (1480, 430, 38, "a78fe0")):  # balloons
        color = mix(rgb(c), tone["sky"][1], 0.2)
        draw.ellipse((x - r, y - r * 1.1, x + r, y + r), fill=color)
        draw.ellipse((x - r * 0.45, y - r * 1.1, x + r * 0.45, y + r), fill=mix(color, (255, 255, 255, 255), 0.45))
        draw.polygon((x - r * 0.62, y + r * 0.76, x + r * 0.62, y + r * 0.76, x + r * 0.2, y + r * 1.35, x - r * 0.2, y + r * 1.35), fill=mix(color, shade, 0.3))
        draw.rectangle((x - r * 0.24, y + r * 1.5, x + r * 0.24, y + r * 1.85), fill=rgb("a8805a"))
        for q in (-0.2, 0.2):
            draw.line((x + r * q, y + r * 1.3, x + r * q, y + r * 1.55), fill=rgb("a8805a"), width=2)
    bank(mid, tone["mid"], 800, 17, 60, 120, rnd)
    save(smooth(mid), "backgrounds", "sky_mid.png")
    near = Image.new("RGBA", (BW, BH))
    bank(near, tone["near"], 905, 13, 70, 130, rnd, 20)
    save(smooth(near), "backgrounds", "sky_near.png")


def column(w, h, light, shade, broken):
    image, draw = canvas(w, h)
    draw.rectangle(sc(w * 0.22, h * 0.08, w * 0.78, h), fill=shade)
    draw.rectangle(sc(w * 0.22, h * 0.08, w * 0.5, h), fill=light)
    for x in (0.34, 0.5, 0.66):
        draw.line(sc(w * x, h * 0.1, w * x, h), fill=mix(light, shade, 0.7), width=int(w * 0.035 * SS))
    if broken:
        draw.polygon(sc(w * 0.2, 0, w * 0.8, 0, w * 0.8, h * 0.13, w * 0.62, h * 0.09, w * 0.46, h * 0.17, w * 0.32, h * 0.1, w * 0.2, h * 0.15), fill=(0, 0, 0, 0))
    else:
        draw.rounded_rectangle(sc(w * 0.04, 0, w * 0.96, h * 0.05), radius=3 * SS, fill=light)
        draw.rectangle(sc(w * 0.13, h * 0.05, w * 0.87, h * 0.09), fill=shade)
    draw.rectangle(sc(w * 0.1, h * 0.94, w * 0.9, h), fill=shade)
    return reduce(image)


def arcade(w, h, light, shade, bays):
    image, draw = canvas(w, h)
    draw.rectangle(sc(0, h * 0.1, w, h), fill=light)
    draw.rectangle(sc(0, h * 0.1, w, h * 0.2), fill=mix(light, shade, 0.5))
    bay = w / bays
    for i in range(bays):
        x0, x1 = i * bay + bay * 0.2, (i + 1) * bay - bay * 0.2
        draw.pieslice(sc(x0, h * 0.34, x1, h * 0.34 + (x1 - x0)), 180, 360, fill=(0, 0, 0, 0))
        draw.rectangle(sc(x0, h * 0.34 + (x1 - x0) / 2, x1, h), fill=(0, 0, 0, 0))
    # Broken corner
    draw.polygon(sc(w * 0.72, 0, w, 0, w, h * 0.5, w * 0.93, h * 0.42, w * 0.88, h * 0.2, w * 0.8, h * 0.22, w * 0.74, h * 0.1), fill=(0, 0, 0, 0))
    return reduce(image)


def broken_city(tone, rnd):
    """A fallen observatory city at dusk."""
    pale = (255, 214, 190, 255)
    def tones(k, haze_amount):
        return mix(mix(tone[k][0], pale, 0.18), tone["sky"][1], haze_amount), mix(tone[k][1], tone["sky"][1], haze_amount)
    light, shade = tones("far", 0.3)
    far = Image.new("RGBA", (BW, BH))
    dome, draw = canvas(330, 330)
    draw.rectangle(sc(40, 150, 290, 330), fill=shade)
    draw.rectangle(sc(40, 150, 150, 330), fill=light)
    draw.pieslice(sc(30, 40, 300, 270), 180, 360, fill=shade)
    draw.pieslice(sc(30, 40, 240, 270), 180, 360, fill=light)
    draw.polygon(sc(190, 0, 214, 8, 176, 150, 140, 140), fill=mix(shade, rgb("33244c"), 0.4))
    draw.polygon(sc(196, 66, 246, 90, 262, 154, 224, 154), fill=(0, 0, 0, 0))
    stamp(far, reduce(dome), 420, 700)
    for x, w, h, b in ((760, 300, 190, 3), (1300, 360, 230, 4), (60, 220, 150, 2)):
        stamp(far, arcade(w, h, light, shade, b), x, 700)
    front, _ = ridge("ruinsf1", 668, 36, (1, 2, 4), tone["far"][0], tone["far"][1], mix(tone["far"][0], pale, 0.35))
    far.alpha_composite(front)
    save(far, "backgrounds", "ruins_far.png")

    light, shade = tones("mid", 0.08)
    front, line = ridge("ruinsm", 775, 32, (1, 2, 3, 5), tone["mid"][0], tone["mid"][1], mix(tone["mid"][0], pale, 0.3))
    mid = Image.new("RGBA", (BW, BH))
    for i in range(13):
        x, w = i * BW / 13 + rnd.uniform(-30, 30), rnd.randint(38, 64)
        stamp(mid, column(w, rnd.randint(120, 290), light, shade, rnd.random() < 0.6), x, line[int(x) % BW] + 20)
    stamp(mid, arcade(330, 210, light, shade, 3), 980, line[980] + 24)
    for i in range(12):  # floating stones
        x, y, r = rnd.uniform(0, BW), rnd.uniform(360, 620), rnd.uniform(8, 22)
        art, draw = canvas(int(r * 2.4), int(r * 2))
        draw.polygon(sc(0, r * 0.6, r * 0.9, 0, r * 2.2, r * 0.4, r * 1.9, r * 1.4, r * 0.9, r * 1.9, r * 0.3, r * 1.4), fill=shade)
        draw.polygon(sc(0, r * 0.6, r * 0.9, 0, r * 2.2, r * 0.4, r * 1.2, r * 0.8), fill=light)
        stamp(mid, reduce(art), x, y)
    mid.alpha_composite(front)
    save(mid, "backgrounds", "ruins_mid.png")

    front, line = ridge("ruinsn", 890, 24, (1, 2, 5), tone["near"][0], tone["near"][1], mix(tone["near"][0], pale, 0.16))
    near = Image.new("RGBA", (BW, BH))
    for i in range(10):
        x = i * BW / 10 + rnd.uniform(-40, 40)
        if i % 3 == 2:
            art = column(rnd.randint(70, 90), rnd.randint(110, 220), mix(tone["near"][0], pale, 0.1), tone["near"][1], True)
        else:
            art = pine(rnd.randint(80, 120), mix(rgb("3f6a70"), tone["near"][0], 0.5), mix(rgb("2f4f5c"), tone["near"][1], 0.5), tone["near"][1])
        stamp(near, art, x, line[int(x) % BW] + 24)
    near.alpha_composite(front)
    save(near, "backgrounds", "ruins_near.png")


def haze(layer, center, strength):
    """A band of mist that only covers what is already painted."""
    data = np.asarray(layer).astype(np.float32).copy()
    yy = np.arange(BH)[:, None] - (center + wave("haze%d" % center, BW, (1, 2, 3), 26))[None, :]
    amount = np.exp(-(yy / 90) ** 2)[..., None] * strength
    data[..., :3] += (np.array((236, 243, 220)) - data[..., :3]) * amount
    layer.paste(Image.fromarray(np.uint8(np.clip(data, 0, 255)), "RGBA"))


def cave(tone, rnd):
    pale = rgb("8f9fd6")
    for name, base, roof, teeth, size in (("far", 640, 210, 26, 90), ("mid", 760, 150, 18, 130), ("near", 890, 70, 12, 170)):
        top, bottom = tone[name]
        layer, line = ridge("cave" + name, base, 45, (1, 2, 3, 5), top, bottom, mix(top, pale, 0.25))
        ceiling, edge = ridge("roof" + name, BH - roof, 40, (1, 2, 4), top, bottom, mix(top, pale, 0.2))
        ceiling = ceiling.transpose(Image.FLIP_TOP_BOTTOM)
        for up in (True, False):
            for i in range(teeth):
                x = rnd.uniform(0, BW)
                h, w = rnd.uniform(0.5, 1.3) * size, rnd.uniform(0.16, 0.3) * size
                art, draw = canvas(int(w * 2) + 4, int(h) + 4)
                shape = (0, 0, w * 2, 0, w, h) if up else (0, h, w * 2, h, w, 0)
                draw.polygon(sc(*shape), fill=mix(top, bottom, 0.4))
                draw.polygon(sc(*((w * 0.25, 0, w * 0.9, 0, w, h * 0.95) if up else (w * 0.25, h, w * 0.9, h, w, h * 0.05))), fill=mix(top, pale, 0.12))
                art = reduce(art)
                if up:
                    stamp(ceiling, art, x, BH - edge[int(x) % BW] + h - 6)
                else:
                    stamp(layer, art, x, line[int(x) % BW] + 10)
        layer.alpha_composite(ceiling)
        glow = Image.new("RGBA", layer.size)
        draw = ImageDraw.Draw(glow)
        for i in range(10 if name != "near" else 5):
            x, y = rnd.uniform(40, BW - 40), 0
            y = line[int(x)] + 6
            color = rgb(rnd.choice(("6fd8ff", "9fb0ff", "7ff0d8")), 200)
            for k in (-1, 0, 1):
                h = rnd.uniform(14, 34) * (1.3 if name == "mid" else 1)
                draw.polygon((x + k * 9 - 6, y, x + k * 14, y - h, x + k * 9 + 6, y), fill=color)
        layer.alpha_composite(glow.filter(ImageFilter.GaussianBlur(9)))
        layer.alpha_composite(glow)
        save(layer, "backgrounds", "mine_" + name + ".png")


# ---- Effects: 6 frames of 128 px, near-white for tinting -----------------------------------------------

def fx_sheet(name, painter, frames=6, size=128):
    sheet = Image.new("RGBA", (size * frames, size))
    for i in range(frames):
        image, draw = canvas(size, size)
        painter(draw, i / (frames - 1), i)
        sheet.paste(reduce(image), (i * size, 0))
    save(sheet, "sprites", "fx", name + ".png")


def ring_points(cx, cy, rx, ry, a0, a1, n=40):
    return [(cx + math.cos(a0 + (a1 - a0) * i / n) * rx, cy + math.sin(a0 + (a1 - a0) * i / n) * ry) for i in range(n + 1)]


def crescent(draw, cx, cy, r, a0, a1, thick, color):
    outer = ring_points(cx, cy, r, r * 0.8, a0, a1)
    inner = []
    for i, (x, y) in enumerate(ring_points(cx, cy, r, r * 0.8, a0, a1)):
        k = 1 - thick * math.sin(math.pi * i / 40)
        inner.append((cx + (x - cx) * k, cy + (y - cy) * k))
    draw.polygon([(x * SS, y * SS) for x, y in outer + inner[::-1]], fill=color)


def star(draw, x, y, r, color, points=4, inner=0.32, turn=0.0):
    shape = []
    for i in range(points * 2):
        a = math.pi * i / points + turn
        k = r if i % 2 == 0 else r * inner
        shape.append(((x + math.sin(a) * k) * SS, (y - math.cos(a) * k) * SS))
    draw.polygon(shape, fill=color)


def fx():
    white, soft = (255, 255, 255), (232, 232, 238)

    def slash(d, t, i):
        a1 = -2.3 + 3.6 * min(1, t * 1.6 + 0.15)
        a0 = -2.3 + 3.3 * max(0, t * 1.5 - 0.45)
        fade = int(255 * (1 - max(0, t - 0.55) / 0.5))
        crescent(d, 52, 64, 58, a0, a1, 0.55, soft + (int(fade * 0.65),))
        crescent(d, 52, 64, 54, a0, a1, 0.32, white + (fade,))

    def impact(d, t, i):
        fade = int(255 * (1 - t) ** 0.6)
        star(d, 64, 64, 22 + 42 * t, soft + (int(fade * 0.7),), 8, 0.42 - 0.2 * t, 0.2)
        star(d, 64, 64, 16 + 34 * t, white + (fade,), 8, 0.4 - 0.25 * t)

    def hit(d, t, i):
        fade = int(255 * (1 - t))
        star(d, 64, 64, 18 + 30 * t, white + (fade,), 4, 0.25)
        for k in range(6):
            a = k * math.tau / 6 + 0.4
            blob(d, 64 + math.cos(a) * (14 + 40 * t), 64 + math.sin(a) * (14 + 40 * t), 5 * (1 - t) + 0.5, 5 * (1 - t) + 0.5, soft + (fade,))

    def spark(d, t, i):
        rnd = random.Random(i + 3)
        fade = int(255 * (1 - t * 0.8))
        for k in range(5):
            a = k * math.tau / 5 + i * 0.5
            x, y, points = 64, 64, [(64, 64)]
            for s in range(4):
                x += math.cos(a + rnd.uniform(-0.8, 0.8)) * (7 + 8 * t)
                y += math.sin(a + rnd.uniform(-0.8, 0.8)) * (7 + 8 * t)
                points.append((x, y))
            d.line([(px * SS, py * SS) for px, py in points], fill=white + (fade,), width=int(4 * SS * (1 - t * 0.6)), joint="curve")
        blob(d, 64, 64, 12 * (1 - t), 12 * (1 - t), white + (fade,))

    def flame(d, t, i):
        rnd = random.Random(9)
        for k in range(16):
            a = k * math.tau / 16
            dist = (20 + 34 * t) * rnd.uniform(0.6, 1.1)
            r = (16 - 12 * t) * rnd.uniform(0.7, 1.2)
            x, y = 64 + math.cos(a) * dist, 70 + math.sin(a) * dist * 0.6 - t * 18
            blob(d, x, y, r, r * 1.2, soft + (int(200 * (1 - t)),))
        for k in range(9):
            a = k * math.tau / 9 + 0.3
            dist = (10 + 34 * t) * rnd.uniform(0.6, 1.0)
            r = (15 - 12 * t) * rnd.uniform(0.6, 1.0)
            blob(d, 64 + math.cos(a) * dist, 70 + math.sin(a) * dist * 0.6 - t * 24, r, r * 1.25, white + (int(255 * (1 - t)),))

    def frost(d, t, i):
        fade = int(255 * (1 - t) ** 0.7)
        for k in range(6):
            a = k * math.tau / 6
            for s in (0.5, 1.0):
                x, y = 64 + math.sin(a) * 46 * s * (0.4 + 0.7 * t), 64 - math.cos(a) * 46 * s * (0.4 + 0.7 * t)
                star(d, x, y, 13 - 5 * s, white + (fade,), 4, 0.35, a)
        star(d, 64, 64, 20 * (1 - t * 0.6), soft + (fade,), 6, 0.4)

    def venom(d, t, i):
        slash(d, t, i)
        rnd = random.Random(2)
        for k in range(8):
            x, y = 64 + rnd.uniform(-34, 40), 56 + rnd.uniform(-26, 20) + t * 30
            r = rnd.uniform(3, 7) * (1 - t * 0.7)
            blob(d, x, y, r, r, white + (int(230 * (1 - t)),))

    def rising(shape):
        def paint(d, t, i):
            rnd = random.Random(5)
            fade = int(255 * math.sin(math.pi * min(1, t * 0.85 + 0.12)))
            for k in range(9):
                x = 64 + rnd.uniform(-38, 38)
                y = 106 - rnd.uniform(0, 34) - t * 52
                shape(d, x, y, rnd.uniform(5, 10) * (1 - t * 0.4), fade)
            for r in (0, 1):
                w = 46 - r * 9
                d.arc(sc(64 - w, 96 - w * 0.25, 64 + w, 96 + w * 0.25), 0, 360, fill=soft + (int(fade * 0.8),), width=3 * SS)
        return paint

    def plus(d, x, y, r, a):
        d.rounded_rectangle(sc(x - r, y - r * 0.34, x + r, y + r * 0.34), radius=2 * SS, fill=white + (a,))
        d.rounded_rectangle(sc(x - r * 0.34, y - r, x + r * 0.34, y + r), radius=2 * SS, fill=white + (a,))

    def shadow(d, t, i):
        fade = int(210 * (1 - t))
        for k in range(5):
            blob(d, 64 - k * 13 * (0.6 + t), 66, 22 - k * 3, (30 - k * 3) * (1 - t * 0.3), (soft if k else white) + (int(fade * (1 - k * 0.17)),))

    def levelup(d, t, i):
        fade = int(255 * (1 - t) ** 0.7)
        for k in range(12):
            a = k * math.tau / 12 + t
            d.line(sc(64 + math.cos(a) * 14, 64 + math.sin(a) * 14, 64 + math.cos(a) * (24 + 38 * t), 64 + math.sin(a) * (24 + 38 * t)), fill=soft + (fade,), width=4 * SS)
        for k in range(6):
            a = k * math.tau / 6 - t
            star(d, 64 + math.cos(a) * (18 + 34 * t), 64 + math.sin(a) * (18 + 34 * t), 11, white + (fade,), 5, 0.45)

    for name, painter in dict(slash=slash, impact=impact, hit=hit, spark=spark, flame=flame, frost=frost, venom=venom, heal=rising(plus),
                              aura=rising(lambda d, x, y, r, a: star(d, x, y, r * 1.3, white + (a,))), shadow=shadow, levelup=levelup).items():
        fx_sheet(name, painter)

    def portal(d, t, i):
        turn = i * math.tau / 6 / 3
        for rx, ry, color in ((40, 56, (52, 96, 140, 255)), (36, 52, (92, 178, 226, 255)), (28, 43, (150, 222, 246, 255)), (18, 30, (222, 248, 255, 255))):
            blob(d, 64, 66, rx, ry, color)
        for k in range(3):
            a = turn + k * math.tau / 3
            pts = [(64 + math.cos(a + s * 0.32) * (30 - s * 3.2), 66 + math.sin(a + s * 0.32) * (46 - s * 5)) for s in range(9)]
            d.line([(x * SS, y * SS) for x, y in pts], fill=(255, 255, 255, 210), width=5 * SS, joint="curve")
        for k in range(5):
            a = turn * 1.5 + k * math.tau / 5
            star(d, 64 + math.cos(a) * 46, 66 + math.sin(a) * 58, 5, (255, 246, 200, 255))

    fx_sheet("portal", portal)

    def single(name, w, h, painter):
        image, draw = canvas(w, h)
        painter(draw)
        save(reduce(image), "sprites", "fx", name + ".png")

    ink = INK + (255,)

    def arrow(d):
        d.line(sc(5, 10, 38, 10), fill=ink, width=6 * SS)
        d.line(sc(6, 10, 38, 10), fill=(214, 176, 120, 255), width=3 * SS)
        d.polygon(sc(33, 2, 47, 10, 33, 18, 36, 10), fill=ink)
        d.polygon(sc(36, 5.5, 44, 10, 36, 14.5, 38, 10), fill=(255, 255, 255, 255))
        for s in (-1, 1):
            d.polygon(sc(1, 10 + 8 * s, 9, 10 + 8 * s, 15, 10, 6, 10), fill=ink)
            d.polygon(sc(4, 10 + 6 * s, 8, 10 + 6 * s, 12, 10, 7, 10), fill=(255, 255, 255, 255))

    def bolt(d):
        for r, a in ((11, 90), (8.5, 170)):
            d.polygon(sc(2, 14, 34, 14 - r, 34, 14 + r), fill=(255, 255, 255, a // 2))
            blob(d, 34, 14, r, r, (235, 235, 255, a))
        blob(d, 34, 14, 6, 6, (255, 255, 255, 255))

    def throwing_star(d):
        star(d, 14, 14, 13.5, ink, 4, 0.42)
        star(d, 14, 14, 10, (255, 255, 255, 255), 4, 0.4)
        blob(d, 14, 14, 2.6, 2.6, ink)

    def orb(d):
        blob(d, 14, 14, 13, 13, (255, 255, 255, 90))
        blob(d, 14, 14, 10, 10, ink)
        blob(d, 14, 14, 8, 8, (240, 240, 240, 255))
        blob(d, 11.5, 11, 3, 3, (255, 255, 255, 255))

    single("arrow", 48, 20, arrow)
    single("bolt", 46, 28, bolt)
    single("spark_shot", 28, 28, orb)
    single("star", 28, 28, throwing_star)
    single("orb", 28, 28, orb)

    def root(d):
        d.polygon(sc(4, 160, 18, 60, 48, 2, 78, 60, 92, 160), fill=ink)
        d.polygon(sc(10, 160, 23, 62, 48, 13, 73, 62, 86, 160), fill=(138, 94, 66, 255))
        d.polygon(sc(16, 160, 28, 66, 47, 20, 44, 160), fill=(176, 126, 88, 255))
        for x, y in ((8, 110), (88, 94), (82, 128)):
            s = -1 if x < 48 else 1
            d.polygon(sc(48 + s * 30, y + 16, x + s * 6, y - 14, 48 + s * 36, y + 32), fill=ink)

    def acorn(d):
        blob(d, 24, 30, 17, 19, ink)
        blob(d, 24, 30, 14.2, 16.2, (214, 150, 78, 255))
        blob(d, 19, 28, 4, 7, (240, 190, 120, 255))
        d.pieslice(sc(3, 2, 45, 40), 180, 360, fill=ink)
        d.pieslice(sc(6, 5, 42, 37), 180, 360, fill=(124, 82, 58, 255))
        d.rectangle(sc(22, 0, 27, 6), fill=ink)

    def shock(d):
        for x, h in ((12, 20), (30, 34), (52, 46), (76, 34), (92, 18)):
            d.polygon(sc(x - 13, 50, x - 6, 50 - h, x + 13, 50), fill=ink)
        for x, h in ((12, 20), (30, 34), (52, 46), (76, 34), (92, 18)):
            d.polygon(sc(x - 9, 50, x - 5, 56 - h, x + 9, 50), fill=(224, 158, 92, 255))
        for x in (20, 44, 68, 88):
            blob(d, x, 48, 9, 5, (240, 214, 176, 230))

    single("hazard_root", 96, 160, root)
    single("hazard_acorn", 48, 50, acorn)
    single("hazard_wave", 104, 54, shock)

    def geyser(d):
        for inset, color in ((0, ink), (3.5, (86, 178, 200, 255)), (12, (150, 220, 232, 255))):
            d.polygon(sc(6 + inset, 160, 26 + inset * 0.6, 50, 22 + inset * 0.6, 22, 74 - inset * 0.6, 22, 70 - inset * 0.6, 50, 90 - inset, 160), fill=color)
        for x, y, r in ((22, 22, 17), (48, 15, 14), (74, 22, 17), (10, 38, 8), (86, 36, 8), (30, 150, 14), (66, 150, 14)):
            blob(d, x, y, r, r * 0.86, ink)
        for x, y, r in ((22, 22, 14), (48, 15, 11), (74, 22, 14), (10, 38, 5.5), (86, 36, 5.5), (30, 150, 11), (66, 150, 11)):
            blob(d, x, y, r, r * 0.84, (228, 248, 250, 255))
        for x in (40, 54):
            d.line(sc(x, 50, x - 3, 128), fill=(232, 250, 252, 255), width=4 * SS)

    def bubble(d):
        blob(d, 24, 25, 22, 22, ink)
        blob(d, 24, 25, 19, 19, (112, 196, 216, 255))
        blob(d, 24, 27, 14, 13, (158, 224, 236, 255))
        blob(d, 17, 17, 6, 4.5, (255, 255, 255, 255))
        blob(d, 32, 34, 2.6, 2.6, (255, 255, 255, 255))

    def tide(d):
        d.polygon(sc(2, 52, 8, 24, 26, 6, 52, 3, 74, 14, 102, 52), fill=ink)
        d.polygon(sc(6, 52, 12, 26, 28, 10, 51, 7, 71, 17, 95, 52), fill=(86, 178, 200, 255))
        d.polygon(sc(26, 52, 24, 34, 36, 22, 52, 21, 66, 30, 80, 52), fill=(150, 220, 232, 255))
        for x, y, r in ((12, 24, 9), (24, 12, 9), (40, 8, 9), (56, 9, 8), (20, 34, 6)):
            blob(d, x, y, r, r * 0.85, ink)
        for x, y, r in ((12, 24, 6.4), (24, 12, 6.4), (40, 8, 6.4), (56, 9, 5.6), (20, 34, 4)):
            blob(d, x, y, r, r * 0.84, (236, 250, 252, 255))

    def ice(d):
        for x, w, h in ((22, 17, 92), (74, 17, 104), (48, 24, 156)):
            d.polygon(sc(x - w, 160, x - w * 0.8, 160 - h * 0.72, x, 160 - h, x + w * 0.8, 160 - h * 0.72, x + w, 160), fill=ink)
            d.polygon(sc(x - w + 4, 160, x - w * 0.8 + 4, 163 - h * 0.72, x, 166 - h, x + w * 0.8 - 4, 163 - h * 0.72, x + w - 4, 160), fill=(140, 200, 240, 255))
            d.polygon(sc(x - w + 4, 160, x - w * 0.8 + 4, 163 - h * 0.72, x, 166 - h, x - 2, 160), fill=(222, 244, 255, 255))

    def icicle(d):
        d.polygon(sc(8, 4, 40, 4, 25, 49, 22, 49), fill=ink)
        d.polygon(sc(12, 7, 36, 7, 23.5, 43), fill=(140, 200, 240, 255))
        d.polygon(sc(12, 7, 24, 7, 23, 41), fill=(226, 246, 255, 255))

    def frostwave(d):
        for x, h in ((12, 24), (30, 40), (54, 50), (78, 38), (94, 20)):
            d.polygon(sc(x - 14, 54, x - 10, 54 - h, x + 13, 54), fill=ink)
        for x, h in ((12, 24), (30, 40), (54, 50), (78, 38), (94, 20)):
            d.polygon(sc(x - 10, 54, x - 8, 61 - h, x + 9, 54), fill=(150, 208, 244, 255))
            d.polygon(sc(x - 10, 54, x - 8, 61 - h, x - 2, 54), fill=(232, 248, 255, 255))

    def swirl(d):  # sandspout
        for inset, color in ((0, ink), (3.5, (214, 160, 92, 255))):
            d.polygon(sc(34 + inset, 160, 12 + inset, 70, 2 + inset, 12 + inset, 94 - inset, 12 + inset, 84 - inset, 70, 62 - inset, 160), fill=color)
        for i, y in enumerate((16, 38, 60, 82, 104, 126, 146)):
            w = 45 - i * 4.6
            d.ellipse(sc(48 - w, y - 9, 48 + w, y + 9), fill=ink)
            d.ellipse(sc(51 - w, y - 6.4, 45 + w, y + 6.4), fill=((250, 214, 146, 255), (232, 182, 112, 255))[i % 2])
        for x, y in ((8, 40), (90, 58), (18, 104), (80, 118)):
            blob(d, x, y, 5, 4, ink)
            blob(d, x, y, 2.8, 2, (250, 214, 146, 255))

    def sunstone(d):
        for i in range(8):
            a = i * math.tau / 8
            d.polygon(sc(24 + math.cos(a - 0.35) * 13, 24 + math.sin(a - 0.35) * 13, 24 + math.cos(a) * 24, 24 + math.sin(a) * 24, 24 + math.cos(a + 0.35) * 13, 24 + math.sin(a + 0.35) * 13), fill=ink)
        blob(d, 24, 24, 16.5, 16.5, ink)
        blob(d, 24, 24, 13.8, 13.8, (255, 146, 60, 255))
        blob(d, 22, 21, 9, 8.6, (255, 214, 110, 255))
        blob(d, 19, 18, 3.4, 3, (255, 248, 214, 255))

    def dune(d):
        d.polygon(sc(0, 54, 14, 30, 40, 8, 58, 2, 54, 18, 70, 32, 104, 54), fill=ink)
        d.polygon(sc(6, 54, 18, 32, 42, 12, 52, 7, 50, 20, 67, 35, 94, 54), fill=(232, 176, 100, 255))
        d.polygon(sc(24, 54, 30, 36, 44, 20, 47, 26, 60, 40, 76, 54), fill=(252, 216, 142, 255))

    def lightning(d):
        shape = (58, 0, 30, 66, 48, 66, 26, 116, 42, 116, 34, 160, 74, 98, 56, 98, 80, 50, 60, 50, 78, 0)
        for w in (7, 0):
            pts = [(shape[i], shape[i + 1]) for i in range(0, len(shape), 2)]
            if w:
                d.line([(x * SS, y * SS) for x, y in pts + pts[:2]], fill=ink, width=w * SS, joint="curve")
            d.polygon([(x * SS, y * SS) for x, y in pts], fill=ink if w else (255, 226, 110, 255))
        d.polygon(sc(60, 4, 40, 60, 56, 60, 40, 108, 50, 108, 64, 92, 50, 92, 70, 44, 54, 44, 70, 4), fill=(255, 250, 220, 255))

    def hail(d):
        for r, c in ((22, ink), (19, (150, 196, 236, 255))):
            d.polygon([((24 + math.cos(a * math.tau / 7) * r) * SS, (24 + math.sin(a * math.tau / 7) * r) * SS) for a in range(7)], fill=c)
        d.polygon(sc(10, 20, 22, 7, 36, 14, 26, 26, 13, 30), fill=(228, 246, 255, 255))

    def gust(d):
        for y, x0, x1, w in ((16, 26, 96, 11), (30, 4, 84, 12), (44, 22, 100, 10)):
            for k, c in ((0, ink), (3, (214, 236, 252, 255))):
                d.line(sc(x0 + k, y, x1 - k, y), fill=c, width=int((w - k * 1.7) * SS))
                blob(d, x0 + k, y, (w - k * 1.7) / 2, (w - k * 1.7) / 2, c)
            d.arc(sc(x1 - 13, y - 13, x1 + 3, y + 3), -170, 90, fill=ink, width=8 * SS)
            d.arc(sc(x1 - 11, y - 11, x1 + 1, y + 1), -160, 90, fill=(255, 255, 255, 255), width=4 * SS)

    def beam(d):
        for x0, x1, c in ((10, 86, ink), (14, 82, (126, 92, 214, 255)), (24, 72, (190, 156, 255, 255)), (36, 60, (255, 250, 255, 255))):
            d.rounded_rectangle(sc(x0, 0, x1, 168), radius=16 * SS, fill=c)
        for x, y, r in ((22, 30, 7), (75, 62, 8), (20, 96, 8), (74, 130, 7)):
            star(d, x, y, r + 3, ink, 4, 0.4)
            star(d, x, y, r, (255, 226, 130, 255), 4, 0.4)

    def comet(d):
        star(d, 24, 25, 24, ink, 5, 0.52)
        star(d, 24, 25, 19, (255, 206, 92, 255), 5, 0.52)
        star(d, 23, 24, 11, (255, 244, 196, 255), 5, 0.52)

    def eclipse(d):
        d.pieslice(sc(4, 2, 100, 106), 180, 360, fill=ink)
        d.pieslice(sc(8, 6, 96, 102), 180, 360, fill=(126, 92, 214, 255))
        d.pieslice(sc(20, 18, 84, 90), 180, 360, fill=(190, 156, 255, 255))
        d.pieslice(sc(32, 31, 72, 77), 180, 360, fill=ink)
        for x, y in ((20, 40), (38, 14), (66, 14), (86, 40)):
            star(d, x, y, 6, (255, 244, 196, 255), 4, 0.4)

    def thorn(d):
        for k, c in ((0, ink), (4, (92, 70, 130, 255))):
            d.polygon(sc(14 + k, 164, 26 + k, 96, 34 + k, 50, 60, 2 + k * 2.4, 58 - k * 0.4, 52, 70 - k, 104, 84 - k, 164), fill=c)
            for x, y, s in ((30, 104, -1), (64, 82, 1), (28, 140, -1), (74, 128, 1), (40, 52, -1)):
                d.polygon(sc(x, y + 12 - k, x + s * (25 - k * 1.6), y - 12 + k * 1.4, x, y - 8 + k), fill=c)
        d.polygon(sc(36, 160, 42, 96, 47, 50, 58, 20, 50, 60, 50, 110, 52, 160), fill=(150, 122, 196, 255))
        for x, y in ((58, 116), (38, 76), (64, 146)):
            blob(d, x, y, 5, 5, (150, 255, 214, 255))

    def antler(d):
        limbs = (((48, 166), (46, 110), (50, 60), (44, 8)), ((46, 122), (22, 100), (16, 66)), ((49, 96), (76, 78), (82, 44)), ((49, 62), (28, 46), (24, 22)), ((50, 44), (66, 30), (68, 8)))
        for w, c in ((17, ink), (10, (255, 206, 92, 255)), (4, (255, 246, 206, 255))):
            for limb in limbs:
                d.line([(x * SS, y * SS) for x, y in limb], fill=c, width=int((w + (4 if limb is limbs[0] and w > 4 else 0)) * SS), joint="curve")
                blob(d, *limb[-1], w * 0.5, w * 0.5, c)
        for x, y in ((16, 62), (82, 40), (24, 18), (44, 8), (68, 8)):
            blob(d, x, y, 9, 9, ink)
            blob(d, x, y, 6.2, 6.2, (120, 255, 222, 255))

    def seed(d):
        d.polygon(sc(24, 0, 44, 26, 24, 50, 4, 26), fill=ink)
        d.polygon(sc(24, 5, 39.5, 26, 24, 45, 8.5, 26), fill=(178, 140, 236, 255))
        d.polygon(sc(24, 9, 24, 41, 12, 26), fill=(214, 190, 255, 255))
        blob(d, 24, 27, 5.5, 7, (150, 255, 214, 255))

    def lightdrop(d):
        star(d, 24, 25, 24, ink, 8, 0.6)
        star(d, 24, 25, 19, (120, 255, 222, 255), 8, 0.56)
        blob(d, 24, 25, 9, 9, (244, 255, 250, 255))

    def petals(d):
        for x, y, r, a in ((14, 40, 15, 20), (34, 24, 18, -10), (58, 14, 16, 30), (52, 40, 17, 160), (76, 30, 17, 60), (92, 44, 12, 110)):
            for k, c in ((0, ink), (3.4, (255, 176, 224, 255)), (8, (255, 226, 244, 255))):
                t = math.radians(a)
                pts = [(math.cos(i * math.tau / 16) * (r - k), math.sin(i * math.tau / 16) * (r - k) * 0.55) for i in range(16)]
                d.polygon([((x + px * math.cos(t) - py * math.sin(t)) * SS, (y + px * math.sin(t) + py * math.cos(t)) * SS) for px, py in pts], fill=c)

    def aurora_wave(d):
        for k, c in ((0, ink), (4, (70, 196, 190, 255)), (12, (150, 255, 224, 255)), (21, (255, 246, 206, 255))):
            d.polygon(sc(0 + k * 1.4, 54, 12 + k, 26 + k * 0.7, 30 + k * 0.5, 34 + k * 0.5, 44, 2 + k * 1.5, 62, 20 + k * 0.8, 76 - k * 0.3, 8 + k * 1.3, 90 - k, 32 + k * 0.6, 104 - k * 1.4, 54), fill=c)

    for name, size, painter in (("thorn", (96, 160), thorn), ("antler", (96, 160), antler), ("seed", (48, 50), seed),
                                ("lightdrop", (48, 50), lightdrop), ("petals", (104, 54), petals), ("aurora", (104, 54), aurora_wave)):
        single("hazard_" + name, *size, painter)
    for name, painter in (("spout", swirl), ("lightning", lightning), ("beam", beam)):
        single("hazard_" + name, 96, 160, painter)
    for name, painter in (("sunstone", sunstone), ("hail", hail), ("comet", comet)):
        single("hazard_" + name, 48, 50, painter)
    for name, painter in (("dune", dune), ("gust", gust), ("eclipse", eclipse)):
        single("hazard_" + name, 104, 54, painter)
    single("hazard_geyser", 96, 160, geyser)
    single("hazard_bubble", 48, 48, bubble)
    single("hazard_tide", 104, 54, tide)
    single("hazard_ice", 96, 160, ice)
    single("hazard_icicle", 48, 52, icicle)
    single("hazard_frostwave", 104, 54, frostwave)

    y, x = np.mgrid[-1:1:128j, -1:1:128j]
    falloff = np.clip(1 - np.hypot(x, y), 0, 1) ** 1.8
    save(Image.fromarray(np.uint8(np.dstack([np.full((128, 128, 3), 255), falloff * 255])), "RGBA"), "sprites", "fx", "glow.png")


# ---- UI frames (nine-patch) ------------------------------------------------------------------------------

def ui():
    ink = INK + (255,)

    def frame(name, size, radius, layers, extra=None):
        image, draw = canvas(size, size)
        for inset, color in layers:
            draw.rounded_rectangle(sc(inset, inset, size - inset - 0.25, size - inset - 0.25), radius=max(1, radius - inset) * SS, fill=color)
        if extra:
            extra(draw)
        save(reduce(image), "ui", name + ".png")

    wood, wood_dark, wood_light = rgb("b07a48"), rgb("8a5a34"), rgb("cf9a62")
    paper, paper_edge = rgb("fbeecb"), rgb("ecd5a2")

    def nails(d):
        for x in (10, 86):
            for y in (10, 86):
                blob(d, x, y, 4, 4, ink)
                blob(d, x, y - 0.4, 2.8, 2.8, rgb("ffd98a"))

    frame("panel", 96, 20, [(0, ink), (2.5, wood_dark), (4, wood), (15, ink), (17, paper_edge), (20, paper)], nails)
    frame("card", 48, 12, [(0, rgb("cfae78")), (2, rgb("fff8e4"))])
    for state, top, bottom, edge in (("normal", "b9804a", "95622f", "3e2a2e"), ("hover", "d0965a", "a97038", "3e2a2e"), ("pressed", "7f9a4a", "64803a", "3e2a2e"), ("disabled", "b5a48c", "a08f78", "8b7b68")):
        image, draw = canvas(48, 40)
        draw.rounded_rectangle(sc(0, 0, 47.7, 39.7), radius=12 * SS, fill=rgb(edge))
        draw.rounded_rectangle(sc(2.5, 2.5, 45.2, 37.2), radius=9.5 * SS, fill=rgb(bottom))
        draw.rounded_rectangle(sc(2.5, 2.5, 45.2, 32.5), radius=9.5 * SS, fill=rgb(top))
        draw.rounded_rectangle(sc(7, 5, 41, 8), radius=1.5 * SS, fill=mix(rgb(top), (255, 255, 255, 255), 0.35))
        save(reduce(image), "ui", "button_" + state + ".png")
    for name, inner, edge in (("slot", "ead7ac", "7a5636"), ("slot_hover", "fff3cf", "b9804a")):
        frame(name, 48, 10, [(0, rgb(edge)), (3, mix(rgb(inner), ink, 0.12)), (5, rgb(inner))])
    image, draw = canvas(48, 48)
    draw.rounded_rectangle(sc(1, 1, 46.7, 46.7), radius=12 * SS, outline=rgb("ffd257"), width=4 * SS)
    save(reduce(image), "ui", "focus.png")
    # App icon: a night sky with an aurora over a tree
    image, draw = canvas(256, 256)
    draw.rounded_rectangle(sc(0, 0, 255, 255), radius=56 * SS, fill=rgb("24365a"))
    for i, color in enumerate(("4fd6a5", "6fe0c9", "8fb8ff")):
        points = [(x, 80 + i * 20 + math.sin(x / 30 + i) * 14) for x in range(22, 236, 6)]
        for k in range(22):
            draw.line([(x * SS, (y - k * 2) * SS) for x, y in points], fill=rgb(color, max(20, 200 - k * 9)), width=3 * SS)
    draw.pieslice(sc(-30, 180, 286, 330), 180, 360, fill=rgb("3f7d4a"))
    result = reduce(image)
    tree = round_tree(140, rgb("8ee06a"), rgb("4fa050"), rgb("7a5236"))
    result.alpha_composite(tree, (58, 42))
    mask, draw = canvas(256, 256)
    draw.rounded_rectangle(sc(0, 0, 255, 255), radius=56 * SS, fill=(255, 255, 255, 255))
    result.putalpha(ImageChops.multiply(result.getchannel("A"), reduce(mask).getchannel("A")))
    save(result, "ui", "icon.png")


if __name__ == "__main__":
    ROOT = sys.argv[1]
    parts = sys.argv[2:] or ["tiles", "backgrounds", "fx", "ui"]
    regions = [part for part in parts if part in THEMES] or list(THEMES)
    if "tiles" in parts:
        for region in regions:
            tileset(region)
    if "backgrounds" in parts:
        for region in regions:
            backgrounds(region)
    if "fx" in parts:
        fx()
    if "ui" in parts:
        ui()
