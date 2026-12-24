"""Draws one full-colour picture per skill: python skill_icons.py OUT_DIR [id...]

The frame colour names the job and the frame shape names the kind of skill
(square = attack, hexagon = buff, wing = movement or heal, circle = passive).
Needs skia-python. Coordinates run from -50 to 50, y down."""
import json, math, sys
from pathlib import Path
import skia

SIZE = 96
DATA = Path(__file__).resolve().parents[2] / "data/skills"
JOBS = {  # frame, background light, background dark
    "novice": ("#c9a77a", "#8fb98a", "#3d5f55"),
    "vanguard": ("#d9683f", "#b8584a", "#4a1f2c"),
    "blademaster": ("#7fb4dc", "#4a7fb0", "#1a2b52"),
    "sword_saint": ("#ffd24a", "#8a5fb8", "#2a1648"),
}
OUT = "#241a2c"


def col(value, alpha=1.0):
    r, g, b = (int(value[i:i + 2], 16) for i in (1, 3, 5))
    return skia.Color(r, g, b, int(255 * alpha))


class Pen:
    def __init__(self, canvas):
        self.c = canvas

    def shape(self, path, fill, line=3.0, outline=OUT):
        if line:
            self.c.drawPath(path, skia.Paint(Color=col(outline), Style=skia.Paint.kStroke_Style, StrokeWidth=line * 2,
                                             StrokeJoin=skia.Paint.kRound_Join, AntiAlias=True))
        self.c.drawPath(path, skia.Paint(Color=col(fill), AntiAlias=True))

    def poly(self, points, fill, line=3.0):
        self.shape(poly(points), fill, line)

    def line(self, points, color, width, outline=3.0):
        path = poly(points, False)
        for tone, extra in ((OUT, outline * 2), (color, 0)):
            if extra or tone == color:
                self.c.drawPath(path, skia.Paint(Color=col(tone), Style=skia.Paint.kStroke_Style, StrokeWidth=width + extra,
                                                 StrokeCap=skia.Paint.kRound_Cap, StrokeJoin=skia.Paint.kRound_Join, AntiAlias=True))

    def disc(self, x, y, r, fill, line=3.0):
        self.shape(skia.Path().addCircle(x, y, r), fill, line)

    def glow(self, x, y, r, color, alpha=0.9):
        shader = skia.GradientShader.MakeRadial((x, y), r, [col(color, alpha), col(color, 0)])
        self.c.drawCircle(x, y, r, skia.Paint(Shader=shader, AntiAlias=True))

    def at(self, x, y, angle=0, scale=1.0):
        self.c.save(); self.c.translate(x, y); self.c.rotate(angle); self.c.scale(scale, scale)

    def back(self):
        self.c.restore()

    # Shared pictures -----------------------------------------------------------------------
    def sword(self, x, y, angle, length=70, blade="#eef4fb", shade="#a9bcd6", hilt="#f2b83c", width=6.5):
        """Tip points along `angle`; (x, y) is the hilt."""
        self.at(x, y, angle)
        w = width
        self.poly([(0, -w), (length * .82, -w), (length, 0), (length * .82, w), (0, w)], blade)
        self.poly([(0, 0), (length, 0), (length * .82, w), (0, w)], shade, 0)
        self.poly([(-15, -3), (0, -3), (0, 3), (-15, 3)], "#6a4030")
        self.poly([(-4, -w * 2), (3, -w * 2), (3, w * 2), (-4, w * 2)], hilt)
        self.disc(-17, 0, 4, hilt)
        self.back()

    def crescent(self, x, y, r, width, start, end, fill, heart="#ffffff", line=3.0, squash=1.0):
        def edge(thick, u):
            a = math.radians(start + (end - start) * u)
            t = r - thick * math.sin(math.pi * u ** 1.3) ** .8
            return (x + math.cos(a) * t, y + math.sin(a) * t * squash)
        steps = [i / 24 for i in range(25)]
        for thick, color, border in ((width, fill, line), (width * .45, heart, 0)):
            self.poly([edge(0, u) for u in steps] + [edge(thick, u) for u in reversed(steps)], color, border)

    def star(self, x, y, r, fill, points=4, inner=.32, line=3.0, turn=0):
        self.poly([(x + math.cos(math.radians(turn - 90 + i * 180 / points)) * r * (1 if i % 2 == 0 else inner),
                    y + math.sin(math.radians(turn - 90 + i * 180 / points)) * r * (1 if i % 2 == 0 else inner))
                   for i in range(points * 2)], fill, line)

    def shield(self, x, y, s, fill, shade, rim="#f3e4b8"):
        for scale, a, b, line in ((1, rim, rim, 3), (.78, fill, shade, 0)):
            k = s * scale
            p = skia.Path(); p.moveTo(x, y - k); p.quadTo(x + k * .5, y - k * .78, x + k * .85, y - k * .75)
            p.lineTo(x + k * .85, y); p.quadTo(x + k * .75, y + k * .7, x, y + k * 1.1)
            p.quadTo(x - k * .75, y + k * .7, x - k * .85, y); p.lineTo(x - k * .85, y - k * .75)
            p.quadTo(x - k * .5, y - k * .78, x, y - k); p.close()
            self.shape(p, a, line)
            if a != b:
                self.c.save(); self.c.clipRect(skia.Rect(x, y - 60, x + 60, y + 60)); self.shape(p, b, 0); self.c.restore()

    def heart(self, x, y, s, fill, line=3.0):
        p = skia.Path(); p.moveTo(x, y + s); p.cubicTo(x - s * 1.7, y - s * .1, x - s * .9, y - s * 1.2, x, y - s * .4)
        p.cubicTo(x + s * .9, y - s * 1.2, x + s * 1.7, y - s * .1, x, y + s); p.close()
        self.shape(p, fill, line)

    def plus(self, x, y, s, fill, line=3.0):
        t = s * .36
        self.poly([(x - t, y - s), (x + t, y - s), (x + t, y - t), (x + s, y - t), (x + s, y + t), (x + t, y + t), (x + t, y + s),
                   (x - t, y + s), (x - t, y + t), (x - s, y + t), (x - s, y - t), (x - t, y - t)], fill, line)

    def chevron(self, x, y, s, fill, line=3.0):
        self.poly([(x, y - s * .7), (x + s, y + s * .3), (x + s, y + s * .9), (x, y), (x - s, y + s * .9), (x - s, y + s * .3)], fill, line)

    def rays(self, x, y, r, color, count=10, alpha=.55):
        for i in range(count):
            a, d = math.tau * i / count, math.pi / count * .55
            self.c.drawPath(poly([(x, y), (x + math.cos(a - d) * r, y + math.sin(a - d) * r), (x + math.cos(a + d) * r, y + math.sin(a + d) * r)]),
                            skia.Paint(Color=col(color, alpha), AntiAlias=True))


def poly(points, close=True):
    p = skia.Path(); p.moveTo(*points[0])
    for q in points[1:]:
        p.lineTo(*q)
    if close:
        p.close()
    return p


# --- One function per skill -------------------------------------------------------------------

def basic_strike(p):
    p.crescent(-10, 8, 44, 13, -110, 40, "#ffe9a0"); p.sword(-22, 24, -45, 58, "#f2dcae", "#c79d62", "#8a5a38")
    p.star(26, 22, 10, "#fff3c0")

def sprint(p):
    for i, y in enumerate((-20, -2, 16)):
        p.line([(-38 + i * 5, y), (-14 + i * 3, y)], "#e8ffe0", 4)
    p.shape(skia.Path().addRoundRect(skia.Rect(-10, -26, 12, 16), 6, 6), "#b8683c")
    p.shape(skia.Path().addRoundRect(skia.Rect(-10, 0, 34, 20), 10, 10), "#d9864a")
    p.poly([(-12, 18), (36, 18), (36, 26), (-12, 26)], "#5a3826"); p.poly([(-12, -30), (15, -30), (15, -20), (-12, -20)], "#f6e6c4")
    p.poly([(-8, -14), (-30, -26), (-24, -10), (-32, -6), (-8, 0)], "#ffffff")

def recover(p):
    p.glow(0, 0, 44, "#ffc0cc"); p.heart(0, 2, 26, "#ff6f8a"); p.plus(0, 1, 12, "#ffffff", 0)
    p.plus(29, -24, 7, "#ffe0e6"); p.plus(-30, 20, 6, "#ffe0e6")

def slash_burst(p):
    for r, c in ((44, "#ff8a3c"), (31, "#ffb04a"), (18, "#ffe08a")):
        p.crescent(-14, 0, r * 1.15, 11, -75, 75, c)
    p.star(-26, 0, 13, "#fff3cf")

def power_strike(p):
    p.star(4, 24, 34, "#ff6a3c", 8, .5); p.star(4, 24, 21, "#ffe08a", 8, .5, 0)
    p.sword(4, -28, 90, 54, "#f4f0ea", "#c9a9a0", "#8a2f2c", 11)

def iron_body(p):
    p.poly([(-26, -26), (-10, -32), (0, -24), (10, -32), (26, -26), (34, -8), (22, -4), (20, 30), (0, 36), (-20, 30), (-22, -4), (-34, -8)], "#aab6c6")
    p.poly([(0, -24), (10, -32), (26, -26), (34, -8), (22, -4), (20, 30), (0, 36)], "#7f8ca3", 0)
    p.line([(-14, 4), (0, 10), (14, 4)], "#e8eef6", 3, 0); p.line([(-14, 16), (0, 22), (14, 16)], "#e8eef6", 3, 0)

def max_hp_boost(p):
    p.heart(-3, 5, 27, "#e8384a"); p.disc(-15, -7, 5, "#ffb0b8", 0); p.poly([(24, -36), (38, -18), (30, -18), (30, -2), (18, -2), (18, -18), (10, -18)], "#a8f06a")

def hp_recovery(p):
    p.line([(-40, 6), (-22, 6), (-12, -18), (2, 26), (12, -6), (20, 6), (40, 6)], "#7af0a0", 6)
    p.heart(24, -20, 11, "#ff6f7f")

def dash_guard(p):
    for y in (-16, 2, 20):
        p.line([(-42, y), (-24, y)], "#cfe6ff", 5)
    p.shield(8, -2, 30, "#5fa0f0", "#3a70c4"); p.poly([(2, -14), (18, 0), (2, 14)], "#ffffff", 0)

def rising_arc(p):
    p.crescent(-22, -12, 54, 16, 80, -30, "#ffd45e"); p.sword(-12, 34, -72, 60)
    p.poly([(28, -40), (40, -24), (16, -24)], "#fff3c0")

def steel_mastery(p):
    p.poly([(-32, 6), (32, 6), (22, 16), (12, 18), (14, 32), (-14, 32), (-12, 18), (-24, 16)], "#6f7c94")
    p.sword(-30, -2, -14, 58); p.star(16, -24, 12, "#fff3a0"); p.star(30, -6, 6, "#ffd45e")

def rally(p):
    p.rays(4, -10, 60, "#ffd45e"); p.line([(-22, 38), (-22, -34)], "#9a6a3c", 5)
    p.poly([(-20, -34), (32, -28), (20, -12), (32, 6), (-20, 4)], "#f0563c"); p.star(0, -14, 11, "#ffe9a0", 5, .45, 0); p.disc(-22, -37, 5, "#ffd24a")

def lunge(p):
    for x, r in ((-22, 24), (-2, 17)):
        path = skia.Path().addOval(skia.Rect(x - r * .4, -r, x + r * .4, r))
        for c, w in ((OUT, 9), ("#a9dcff", 4)):
            p.c.drawPath(path, skia.Paint(Color=col(c), Style=skia.Paint.kStroke_Style, StrokeWidth=w, AntiAlias=True))
    p.sword(-26, 0, 0, 68)

def sword_storm(p):
    for i in range(3):
        p.crescent(0, 0, 42, 15, i * 120, i * 120 + 105, "#8fd8ff")
    p.sword(-13, 13, -45, 38)

def final_cut(p):
    p.crescent(-20, 12, 50, 11, -95, 15, "#c9d6e8"); p.crescent(4, 24, 50, 14, -100, 15, "#ff7a5c")
    p.star(18, -18, 15, "#ffe9a0")

def quick_blades(p):
    for i, x in enumerate((-26, -8, 10)):
        p.sword(x - 6, 26, -62, 56, *(("#8fb8dc", "#6a90b8"), ("#bcd8ee", "#8fb0cc"), ("#f4faff", "#b9cde0"))[i], width=5)
    p.poly([(24, -8), (40, -8), (31, 4), (40, 4), (22, 28), (27, 10), (18, 10)], "#ffe04a")

def counter_stance(p):
    p.shield(0, 0, 34, "#3f6fae", "#28508a"); p.sword(-26, 28, -45, 74); p.crescent(4, 0, 42, 8, 120, 230, "#ffd45e")

def crescent_wave(p):
    p.glow(4, 0, 48, "#ffd86b", .8)
    for x, c, w in ((-34, "#a8743c", 9), (-20, "#e0a03c", 14), (-2, "#ffd84a", 24)):
        p.crescent(x, 0, 40, w, -76, 76, c)

def saints_focus(p):
    p.rays(0, 0, 60, "#ffd24a", 12)
    eye = skia.Path(); eye.moveTo(-38, 0); eye.quadTo(0, -36, 38, 0); eye.quadTo(0, 36, -38, 0); eye.close()
    p.shape(eye, "#fff9e6"); p.disc(0, 0, 15, "#e0a02c"); p.sword(0, 15, -90, 30, "#fff3c0", "#f0c860", "#7a4a1c", 3.5)

def blade_oath(p):
    p.rays(0, -4, 60, "#ffe28a", 8); p.sword(-24, 26, -112, 48, width=5); p.sword(24, 26, -68, 48, width=5)
    p.sword(0, 26, -90, 66, "#fff6d0", "#f2cc5a"); p.star(0, 26, 11, "#ffd24a", 4, .4)

def perfect_draw(p):
    p.disc(8, -8, 31, "#fff0b8"); p.disc(8, -8, 25, "#ffd45e", 0)
    p.poly([(-46, 24), (46, -26), (46, -21), (-46, 34)], "#ffffff", 4)
    p.line([(-36, 40), (-12, 27)], "#3a2458", 9); p.star(16, -8, 16, "#ffffff")
    for x, y in ((-24, -26), (32, 24), (-32, 0)):
        p.disc(x, y, 4, "#ff9ac0", 2)

def unbroken(p):
    p.sword(0, 30, -90, 66, "#fff3c9", "#e8bc58", "#b8862c", 10)
    for y in (8, -10):
        p.line([(-28, y + 9), (-9, y + 3)], "#c9b0e8", 7); p.line([(9, y - 3), (28, y - 9)], "#c9b0e8", 7)
    p.star(0, -32, 10, "#ffffff", 4, .3, 2)

def sword_garden(p):
    p.shape(skia.Path().addOval(skia.Rect(-44, 16, 44, 42)), "#c78a2c"); p.shape(skia.Path().addOval(skia.Rect(-34, 20, 34, 37)), "#ffe08a", 0)
    for x, y, a, l in ((-26, -14, 98, 42), (26, -14, 82, 42), (0, -26, 90, 58)):
        p.sword(x, y, a, l, "#fff6d8", "#f0c65a", "#a8641c", 6)


# --- Frame ------------------------------------------------------------------------------------

def frame_path(kind, inset):
    k = 46 - inset
    if kind == "passive":
        return skia.Path().addCircle(0, 0, k)
    if kind == "buff":
        return poly([(-k * .55, -k), (k * .55, -k), (k, -k * .45), (k, k * .45), (k * .55, k), (-k * .55, k), (-k, k * .45), (-k, -k * .45)])
    if kind in ("movement", "heal"):
        return poly([(0, -k), (k * .85, -k * .72), (k, 0), (k * .85, k * .72), (0, k), (-k * .85, k * .72), (-k, 0), (-k * .85, -k * .72)])
    return skia.Path().addRoundRect(skia.Rect(-k, -k, k, k), 9, 9)


def draw(skill, job, out):
    big = SIZE * 3
    surface = skia.Surface(big, big)
    c = surface.getCanvas(); c.clear(0); c.translate(big / 2, big / 2); c.scale(big / 100, big / 100)
    rim, light, dark = JOBS[job]
    kind = skill["type"]
    c.drawPath(frame_path(kind, -2), skia.Paint(Color=col(OUT), AntiAlias=True))
    c.drawPath(frame_path(kind, 0), skia.Paint(Color=col(rim), AntiAlias=True))
    inner = frame_path(kind, 5)
    shader = skia.GradientShader.MakeRadial((0, -12), 60, [col(light), col(dark)])
    c.drawPath(inner, skia.Paint(Shader=shader, AntiAlias=True))
    c.save(); c.clipPath(inner, True); c.scale(.86, .86)
    globals()[skill["id"]](Pen(c))
    c.restore()
    c.drawPath(inner, skia.Paint(Color=col(OUT, .8), Style=skia.Paint.kStroke_Style, StrokeWidth=2, AntiAlias=True))
    image = surface.makeImageSnapshot().resize(SIZE, SIZE, skia.SamplingOptions(skia.CubicResampler.Mitchell()))
    image.save(str(out / (skill["id"] + ".png")), skia.kPNG)


if __name__ == "__main__":
    out = Path(sys.argv[1]); out.mkdir(parents=True, exist_ok=True)
    jobs = {}
    for file in sorted((DATA.parent / "classes").glob("*.json")) if (DATA.parent / "classes").is_dir() else [DATA.parent / "classes.json"]:
        for job, entry in json.loads(file.read_text()).items():
            for skill_id in entry.get("skills", []) if isinstance(entry, dict) else []:
                jobs[skill_id if isinstance(skill_id, str) else skill_id["id"]] = job
    for file in sorted(DATA.glob("*.json")):
        for skill_id, skill in json.loads(file.read_text()).items():
            job = skill.get("class", jobs.get(skill_id, ""))
            if job in JOBS and skill_id in globals() and (len(sys.argv) < 3 or skill_id in sys.argv[2:]):
                draw({**skill, "id": skill_id}, job, out)
