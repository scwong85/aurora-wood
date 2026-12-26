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
    "lancer": ("#8fc6e8", "#4f8fa8", "#173848"),
    "dragoon": ("#5fb8ff", "#3a5fc0", "#121c50"),
    "crusher": ("#c99a62", "#a87a4a", "#40281c"),
    "earthbreaker": ("#ff9a3c", "#8a4a34", "#2a1410"),
    "spellweaver": ("#a98bff", "#7a68c0", "#2c2458"),
    "pyromancer": ("#ff8a4c", "#b0503a", "#481820"),
    "emberlord": ("#ffc23c", "#c03a2c", "#3a0c1c"),
    "frostcaller": ("#8fd8ff", "#4a90b8", "#163a5a"),
    "stormsage": ("#fff08a", "#5a5ab0", "#1c1a4a"),
    "cleric": ("#ffe9b0", "#a89a68", "#4a4030"),
    "lightbringer": ("#fff6d0", "#d0a050", "#5a3820"),
    "ranger": ("#a8d86a", "#6a9a58", "#28442c"),
    "hunter": ("#7ac05a", "#4a8a50", "#143a2c"),
    "wildwarden": ("#d8f08a", "#2f7a5a", "#0c2c28"),
    "marksman": ("#e0b05a", "#8a7a5a", "#383028"),
    "hawkshot": ("#ffe08a", "#4a6a8a", "#182438"),
    "shade": ("#a98fd8", "#6a5a90", "#28203c"),
    "nightblade": ("#8f6fe0", "#4a3a88", "#181034"),
    "moonshade": ("#d9c9ff", "#3a2f80", "#0c0a28"),
    "duelist": ("#ff8fb0", "#a84a70", "#401830"),
    "windhover": ("#7fe0d0", "#4a7f98", "#1c2f4c"),
    "galewing": ("#c9f5e6", "#3a7a94", "#142846"),
    "fletcher": ("#8ff0c8", "#3f8f9a", "#241f52"),
    "arrowwing": ("#c8f0ff", "#4a6ab8", "#241a5a"),
    "seraph": ("#e6dcff", "#6a5ac8", "#1c1448"),
    "phantom": ("#bfe9ff", "#5a7a9a", "#1c2838"),
    "blade_sovereign": ("#fff0b0", "#c04858", "#3c0c28"),
    "wyrmlord": ("#e0f4ff", "#2f8ab8", "#0c1c48"),
    "titan": ("#ffd08a", "#6a4a8a", "#20122c"),
    "sunheart": ("#fff0a0", "#e06a2c", "#5a0c2c"),
    "stormcrown": ("#e6f0ff", "#4a5ae0", "#10104a"),
    "dawnkeeper": ("#ffffff", "#e8908a", "#6a3058"),
    "wildheart": ("#f0ffc0", "#3a9a4a", "#0c3a3c"),
    "starpiercer": ("#dff0ff", "#3a4ab0", "#0c1040"),
    "nightweaver": ("#f0e0ff", "#6a2f9a", "#160828"),
    "skyreaver": ("#ffe6a8", "#4a78c0", "#141c50"),
    "wraithdancer": ("#ffd9f0", "#5a4aa0", "#201040"),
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

    def shape_oval(self, left, top, right, bottom, fill, line=3.0):
        self.shape(skia.Path().addOval(skia.Rect(left, top, right, bottom)), fill, line)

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

    def path(self, moves, fill, line=3.0):
        """moves: start point, then (control, end) curves or plain points."""
        q = skia.Path(); q.moveTo(*moves[0])
        for m in moves[1:]:
            q.quadTo(*m[0], *m[1]) if isinstance(m[0], tuple) else q.lineTo(*m)
        q.close(); self.shape(q, fill, line)

    def arrow(self, x, y, angle, length=64, head="#e8eef6", shaft="#a8764a", vane="#e8584a", width=4):
        """(x, y) is the tip."""
        self.at(x, y, angle)
        self.line([(-length, 0), (-10, 0)], shaft, width)
        for k in (0, 7):
            self.poly([(-length + k + 8, 0), (-length + k, -8), (-length + k - 7, -8), (-length + k, 0), (-length + k - 7, 8), (-length + k, 8)], vane, 2)
        self.poly([(0, 0), (-18, -9), (-13, 0), (-18, 9)], head)
        self.back()

    def bow(self, x, y, angle, s=34, wood="#b8783c"):
        self.at(x, y, angle)
        self.line([(-s * .28, -s), (-s * .28, s)], "#f4ead0", 2, 2)
        for color, width in ((OUT, 13), (wood, 7)):
            q = skia.Path(); q.moveTo(-s * .3, -s); q.quadTo(s * .2, -s * .85, s * .22, -s * .3); q.quadTo(s * .1, 0, s * .22, s * .3); q.quadTo(s * .2, s * .85, -s * .3, s)
            self.c.drawPath(q, skia.Paint(Color=col(color), Style=skia.Paint.kStroke_Style, StrokeWidth=width, StrokeCap=skia.Paint.kRound_Cap, AntiAlias=True))
        self.line([(s * .15, -5), (s * .15, 5)], "#f2d08a", 7, 1)
        self.back()

    def crossbow(self, x, y, angle, s=1.0, metal="#c8d2e0", wood="#96603a"):
        self.at(x, y, angle, s)
        self.line([(-34, 0), (16, 0)], wood, 9); self.poly([(-34, -4), (-42, 12), (-30, 14), (-20, 4)], wood)
        self.line([(6, -32), (-10, 0), (6, 32)], "#f4ead0", 2, 1.5)
        for color, width in ((OUT, 13), (metal, 7)):
            q = skia.Path(); q.moveTo(6, -32); q.quadTo(26, -14, 16, 0); q.quadTo(26, 14, 6, 32)
            self.c.drawPath(q, skia.Paint(Color=col(color), Style=skia.Paint.kStroke_Style, StrokeWidth=width, StrokeCap=skia.Paint.kRound_Cap, AntiAlias=True))
        self.poly([(40, 0), (26, -6), (-6, -3), (-6, 3), (26, 6)], "#ffe9b0", 2.5)
        self.back()

    def spear(self, x, y, angle, length=88, metal="#eaf4ff", pole="#7a5a8a", trim="#ffd24a"):
        self.at(x, y, angle)
        self.line([(-length, 0), (-22, 0)], pole, 5); self.poly([(0, 0), (-15, -10), (-31, 0), (-15, 10)], metal)
        self.poly([(0, 0), (-15, 10), (-31, 0)], "#a9bcd6", 0); self.poly([(-31, -7), (-26, -4), (-26, 4), (-31, 7)], trim)
        self.back()

    def hammer(self, x, y, angle, s=1.0, head="#aab4c4", trim="#ffb45e", pole="#8a5a3a"):
        """(x, y) is the middle of the head, the handle runs back."""
        self.at(x, y, angle, s)
        self.line([(-56, 0), (0, 0)], pole, 6); self.poly([(-14, -26), (14, -26), (14, 26), (-14, 26)], head)
        for k in (-26, 18):
            self.poly([(-17, k), (17, k), (17, k + 8), (-17, k + 8)], trim)
        self.back()

    def dagger(self, x, y, angle, length=46, blade="#f4eef6", shade="#c0aec8", hilt="#e0608a"):
        self.sword(x, y, angle, length, blade, shade, hilt, 5)

    def flame(self, x, y, s, outer="#ff6a2c", mid="#ffb03c", heart="#fff3b0"):
        """(x, y) is the foot."""
        for k, c, l in ((1, outer, 3), (.68, mid, 0), (.36, heart, 0)):
            a = s * k
            self.path([(x, y), ((x - a * .75, y - a * .05), (x - a * .6, y - a * .6)), ((x - a * .5, y - a * .95), (x - a * .2, y - a * 1.05)),
                       ((x - a * .25, y - a * 1.4), (x + a * .1, y - a * 1.75)), ((x + a * .1, y - a * 1.3), (x + a * .42, y - a * 1.05)),
                       ((x + a * .8, y - a * .6), (x + a * .55, y - a * .2)), ((x + a * .35, y), (x, y))], c, l)

    def flake(self, x, y, s, color="#ffffff", width=3.5):
        for tone, extra in ((OUT, 5), (color, 0)):
            for i in range(3):
                a = math.radians(30 + i * 60)
                for d in (1, -1):
                    ex, ey = x + math.cos(a) * s * d, y + math.sin(a) * s * d
                    self.line([(x, y), (ex, ey)], tone, width + extra, 0)
                    for t in (-.6, .6):
                        bx, by = x + math.cos(a) * s * .6 * d, y + math.sin(a) * s * .6 * d
                        self.line([(bx, by), (bx + math.cos(a + t) * s * .36 * d, by + math.sin(a + t) * s * .36 * d)], tone, width * .8 + extra, 0)

    def bolt(self, x, y, s, color="#ffe04a", angle=0, line=3):
        self.at(x, y, angle)
        self.poly([(s * .25, -s), (-s * .5, s * .15), (-s * .05, s * .12), (-s * .3, s), (s * .5, -s * .2), (s * .08, -s * .16)], color, line)
        self.back()

    def leaf(self, x, y, angle, s=20, fill="#8fd05a", vein="#4a8a3a"):
        self.at(x, y, angle)
        self.path([(-s, 0), ((0, -s * .8), (s, 0)), ((0, s * .8), (-s, 0))], fill); self.line([(-s * 1.3, 0), (s * .6, 0)], vein, 2, 0)
        self.back()

    def feather(self, x, y, angle, s=30, fill="#ffffff", quill="#c9b08a"):
        self.at(x, y, angle)
        self.path([(-s * .7, 0), ((-s * .5, -s * .42), (s * .3, -s * .36)), ((s * .9, -s * .25), (s, 0)), ((s * .5, s * .3), (-s * .7, 0))], fill)
        self.line([(-s * 1.2, 0), (s * .7, -2)], quill, 2.5, 1)
        self.back()

    def drop(self, x, y, s, fill="#5f9cff", shine="#d9eaff"):
        self.path([(x, y - s * 1.3), ((x + s * .9, y - s * .1), (x + s * .8, y + s * .35)), ((x + s * .6, y + s), (x, y + s)),
                   ((x - s * .6, y + s), (x - s * .8, y + s * .35)), ((x - s * .9, y - s * .1), (x, y - s * 1.3))], fill)
        self.disc(x - s * .3, y + s * .3, s * .2, shine, 0)

    def moon(self, x, y, r, fill="#e6dcff", angle=0, line=3):
        self.at(x, y, angle)
        q = skia.Op(skia.Path().addCircle(0, 0, r), skia.Path().addCircle(r * .5, -r * .12, r * .82), skia.kDifference_PathOp)
        self.shape(q, fill, line); self.back()

    def eye(self, x, y, s, iris="#ffb03c", white="#fff9ec", slit=False):
        self.path([(x - s, y), ((x, y - s * .95), (x + s, y)), ((x, y + s * .95), (x - s, y))], white)
        self.disc(x, y, s * .4, iris, 2)
        if slit:
            self.poly([(x, y - s * .36), (x + s * .1, y), (x, y + s * .36), (x - s * .1, y)], OUT, 0)
        else:
            self.disc(x, y, s * .18, OUT, 0)
        self.disc(x - s * .14, y - s * .14, s * .09, "#ffffff", 0)

    def cloud(self, x, y, s, fill="#dfe8f6", shade="#a8b8d8"):
        parts = ((-.62, .1, .42), (-.12, -.22, .52), (.42, -.04, .44), (.8, .18, .28))
        for grow, color in ((3, OUT), (0, shade)):
            for a, b, r in parts:
                self.disc(x + a * s, y + b * s, r * s + grow, color, 0)
            self.c.drawRect(skia.Rect(x - .62 * s, y + .1 * s, x + .8 * s, y + .5 * s + grow), skia.Paint(Color=col(color)))
        for a, b, r in parts:
            self.disc(x + a * s - 1, y + b * s - 3, r * s * .84, fill, 0)

    def smoke(self, x, y, s, fill, shade):
        for a, b, r in ((-.6, .25, .4), (.55, .3, .42), (-.1, -.1, .55), (.35, -.45, .34), (-.45, -.5, .28)):
            self.disc(x + a * s, y + b * s, r * s, shade); self.disc(x + a * s - 2, y + b * s - 3, r * s * .75, fill, 0)

    def boot(self, x, y, s=1.0, leather="#b8683c", cuff="#f6e6c4", sole="#5a3826"):
        self.at(x, y, 0, s)
        self.shape(skia.Path().addRoundRect(skia.Rect(-16, -26, 4, 8), 5, 5), leather); self.shape(skia.Path().addRoundRect(skia.Rect(-16, -2, 26, 18), 9, 9), leather)
        self.poly([(-18, 16), (28, 16), (28, 23), (-18, 23)], sole); self.poly([(-19, -30), (7, -30), (7, -20), (-19, -20)], cuff)
        self.back()

    def coin(self, x, y, r, face="#ffd24a", rim="#c98a2c"):
        self.disc(x, y, r, rim); self.disc(x, y, r * .76, face, 0); self.star(x, y, r * .5, rim, 4, .4, 0)

    def rock(self, x, y, s, fill="#b08a62", light="#d9b88a"):
        self.poly([(x - s, y + s * .5), (x - s * .75, y - s * .35), (x - s * .1, y - s * .8), (x + s * .7, y - s * .5), (x + s, y + s * .3), (x + s * .5, y + s * .75), (x - s * .5, y + s * .8)], fill)
        self.poly([(x - s * .6, y - s * .25), (x - s * .1, y - s * .65), (x + s * .4, y - s * .45), (x - s * .1, y - s * .1)], light, 0)

    def crystal(self, x, y, angle, length=50, w=11, fill="#8fdcff", light="#eafaff"):
        """(x, y) is the foot."""
        self.at(x, y, angle)
        self.poly([(0, -w * .7), (length * .7, -w), (length, 0), (length * .7, w), (0, w * .7)], fill)
        self.poly([(0, -w * .7), (length * .7, -w), (length, 0), (0, 0)], light, 0)
        self.back()

    def wing(self, x, y, s, side=1, fill="#ffffff", shade="#d9d0e8"):
        self.c.save(); self.c.translate(x, y); self.c.scale(side, 1)
        for i in (3, 2, 1, 0):
            a = math.radians(-68 + i * 27); r = s * (1 - i * .13)
            tip = (math.cos(a) * r, math.sin(a) * r); n = (-math.sin(a) * s * .2, math.cos(a) * s * .2)
            self.path([(0, 0), ((tip[0] * .6 - n[0], tip[1] * .6 - n[1]), tip), ((tip[0] * .5 + n[0] * 1.4, tip[1] * .5 + n[1] * 1.4), (0, 0))], fill if i % 2 == 0 else shade)
        self.c.restore()

    def sun(self, x, y, r, outer="#ff8a2c", face="#ffe04a", heart="#fffbe0", points=12):
        self.star(x, y, r * 1.55, outer, points, .68); self.disc(x, y, r, face, 0); self.disc(x, y, r * .62, heart, 0)

    def target(self, x, y, r, a="#e8503c", b="#fff3e0"):
        for i, k in enumerate((1, .7, .4)):
            self.disc(x, y, r * k, a if i % 2 == 0 else b, 3 if i == 0 else 0)

    def reticle(self, x, y, r, color="#ffd24a", width=4):
        q = skia.Path().addCircle(x, y, r)
        for c, w in ((OUT, width + 5), (color, width)):
            self.c.drawPath(q, skia.Paint(Color=col(c), Style=skia.Paint.kStroke_Style, StrokeWidth=w, AntiAlias=True))
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            self.line([(x + dx * r * .6, y + dy * r * .6), (x + dx * r * 1.35, y + dy * r * 1.35)], color, width, 2.5)

    def ghost(self, x, y, s, fill, eyes="#ffffff"):
        """The hero's outline: head and shoulders."""
        self.path([(x - s * .75, y + s), ((x - s * .8, y + s * .1), (x, y + s * .05)), ((x + s * .8, y + s * .1), (x + s * .75, y + s))], fill)
        self.disc(x, y - s * .35, s * .5, fill)
        for d in (-1, 1):
            self.disc(x + d * s * .18, y - s * .32, s * .08, eyes, 0)

    def dragon(self, x, y, s, fill="#5fb0f0", light="#d9f2ff", eye="#ffd24a"):
        k = s / 40
        q = lambda pts: [(x + a * k, y + b * k) for a, b in pts]
        self.poly(q([(-6, -20), (-34, -42), (-16, -12)]), light); self.poly(q([(2, -22), (-14, -46), (-6, -16)]), light)
        self.poly(q([(-36, 34), (-26, -6), (-8, -22), (14, -20), (40, -4), (40, 6), (14, 8), (36, 14), (30, 22), (6, 22), (-4, 34)]), fill)
        for a in (18, 27, 35):
            self.poly(q([(a - 3, 6), (a + 4, 5), (a + 1, 13)]), "#ffffff", 0)
        self.disc(x + 8 * k, y - 8 * k, 4.5 * k, eye, 1.5); self.disc(x + 34 * k, y - 1 * k, 1.8 * k, OUT, 0)

    def wolf(self, x, y, s, fill="#9bc08a", light="#eaf5de"):
        k = s / 40
        q = lambda pts: [(x + a * k, y + b * k) for a, b in pts]
        self.poly(q([(-30, -8), (-28, -40), (-10, -24), (10, -24), (28, -40), (30, -8), (22, 12), (8, 30), (-8, 30), (-22, 12)]), fill)
        self.poly(q([(-12, 2), (0, -8), (12, 2), (8, 26), (-8, 26)]), light, 0)
        for d in (-1, 1):
            self.poly(q([(d * 20, -8), (d * 8, -2), (d * 11, -9)]), "#ffd24a", 1.5)
        self.poly(q([(-6, 14), (6, 14), (0, 21)]), OUT, 0)

    def owl(self, x, y, s, fill="#b8885a", light="#f6e4c4"):
        k = s / 40
        q = lambda pts: [(x + a * k, y + b * k) for a, b in pts]
        self.poly(q([(-28, -12), (-30, -38), (-12, -28), (12, -28), (30, -38), (28, -12), (26, 20), (0, 36), (-26, 20)]), fill)
        self.poly(q([(-14, 12), (14, 12), (12, 26), (0, 32), (-12, 26)]), light, 0)
        for d in (-1, 1):
            self.disc(x + d * 12 * k, y - 8 * k, 12 * k, light, 2); self.disc(x + d * 12 * k, y - 8 * k, 6 * k, "#ffb03c", 1.5); self.disc(x + d * 12 * k, y - 8 * k, 2.8 * k, OUT, 0)
        self.poly(q([(-5, 0), (5, 0), (0, 10)]), "#ffd24a", 2)

    def bubble(self, x, y, r, fill="#a6e05a", shine="#e9ffc0"):
        self.disc(x, y, r, fill); self.disc(x - r * .3, y - r * .3, r * .28, shine, 0)

    def claw(self, x, y, angle, s=1.0, metal="#dcd6ee", base="#5a4a80"):
        self.at(x, y, angle, s)
        for d in (-14, 0, 14):
            self.path([(-4, d - 5), ((24, d - 9), (42, d + 2)), ((22, d + 5), (-4, d + 5))], metal)
        self.shape(skia.Path().addRoundRect(skia.Rect(-24, -22, 2, 22), 6, 6), base)
        self.back()

    def burst(self, x, y, r, outer="#ff7a3c", heart="#fff0b0", points=9):
        self.star(x, y, r, outer, points, .52); self.star(x, y, r * .6, heart, points, .55, 0)

    def cut(self, x1, y1, x2, y2, w=8, color="#ffffff", rim=None):
        dx, dy = x2 - x1, y2 - y1; n = math.hypot(dx, dy); ox, oy = -dy / n * w / 2, dx / n * w / 2
        self.poly([(x1, y1), (x1 + dx * .5 + ox, y1 + dy * .5 + oy), (x2, y2), (x1 + dx * .5 - ox, y1 + dy * .5 - oy)], color, 3)

    def wind(self, points, color="#e8f4ff", width=4):
        for x, y, length in points:
            self.line([(x, y), (x + length, y)], color, width)

    def crack(self, x, y, s, color="#ffb03c"):
        for pts in ([(-1, .1), (-.55, -.12), (-.2, .1), (0, 0)], [(1, .05), (.6, .2), (.25, -.05), (0, 0)], [(-.3, .75), (-.12, .4), (0, 0)], [(.5, .75), (.2, .45), (0, 0)]):
            self.line([(x + a * s, y + b * s) for a, b in pts], color, 5, 3)

    def note(self, x, y, s, fill="#fff3c0"):
        self.line([(x + s * .32, y), (x + s * .32, y - s * 1.3), (x + s * .95, y - s)], fill, s * .2, 2.5); self.disc(x, y, s * .4, fill, 2.5)

    def halo(self, x, y, r, color="#ffe07a", width=5):
        q = skia.Path().addOval(skia.Rect(x - r, y - r * .34, x + r, y + r * .34))
        for c, w in ((OUT, width + 6), (color, width)):
            self.c.drawPath(q, skia.Paint(Color=col(c), Style=skia.Paint.kStroke_Style, StrokeWidth=w, AntiAlias=True))

    def person_dash(self, x, y, s, fills):
        for i, f in enumerate(fills):
            self.ghost(x + i * s * .62, y, s, f)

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
    p.glow(0, 0, 46, "#7fb8ff"); p.shield(0, -4, 36, "#5fa0f0", "#3a70c4")
    p.poly([(-20, 32), (20, 32), (28, 42), (-28, 42)], "#cfe6ff"); p.star(0, -4, 13, "#ffffff")

def rising_arc(p):
    p.crescent(-22, -12, 54, 16, 80, -30, "#ffd45e"); p.sword(-12, 34, -72, 60)
    p.poly([(28, -40), (40, -24), (16, -24)], "#fff3c0")

def steel_mastery(p):
    p.poly([(-32, 6), (32, 6), (22, 16), (12, 18), (14, 32), (-14, 32), (-12, 18), (-24, 16)], "#6f7c94")
    p.sword(-30, -2, -14, 58); p.star(16, -24, 12, "#fff3a0"); p.star(30, -6, 6, "#ffd45e")

def rally(p):
    p.rays(4, -10, 60, "#ffd45e"); p.line([(-22, 38), (-22, -34)], "#9a6a3c", 5)
    p.poly([(-20, -34), (32, -28), (20, -12), (32, 6), (-20, 4)], "#f0563c"); p.star(0, -14, 11, "#ffe9a0", 5, .45, 0); p.disc(-22, -37, 5, "#ffd24a")

def edge_cut(p):
    p.crescent(-26, 26, 72, 24, -88, 4, "#ffd24a"); p.sword(-32, 34, -45, 66, "#fff6d8", "#f0c65a", "#a8641c", 7)
    for x, y in ((-30, -26), (-14, -36), (4, -40)):
        p.poly([(x, y - 8), (x + 4, y), (x, y + 8), (x - 4, y)], "#ffffff", 2.5)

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

def parry(p):
    p.star(6, -8, 42, "#ff8a3c", 8, .42, 3, 12); p.star(6, -8, 28, "#ffe9a0", 8, .42, 0, 12)
    p.sword(-34, 34, -48, 82, "#f4faff", "#b0c4e0"); p.sword(40, 26, -148, 74, "#8a94ac", "#5f6a84", "#5a3a4a", 6)
    p.star(6, -8, 15, "#ffffff", 4, .3, 0)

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

def steel_mirror(p):
    p.disc(0, 0, 40, "#a8641c"); p.disc(0, 0, 34, "#8fb8e0", 2); p.disc(-3, -3, 27, "#dff0ff", 0)
    p.poly([(-26, 6), (8, -32), (16, -28), (-20, 14)], "#ffffff", 0); p.poly([(-12, 20), (24, -20), (28, -14), (-4, 26)], "#ffffff", 0)
    p.sword(0, -34, 90, 66, "#fff6d8", "#f0c65a", "#a8641c", 7)


# --- Frame ------------------------------------------------------------------------------------

def frame_path(kind, inset):
    k = 46 - inset
    if kind == "passive":
        return skia.Path().addCircle(0, 0, k)
    if kind in ("buff", "order"):
        return poly([(-k * .55, -k), (k * .55, -k), (k, -k * .45), (k, k * .45), (k * .55, k), (-k * .55, k), (-k, k * .45), (-k, -k * .45)])
    if kind == "guard":
        return poly([(-k * .8, -k), (k * .8, -k), (k, -k * .7), (k, k * .35), (0, k), (-k, k * .35), (-k, -k * .7)])
    if kind in ("movement", "heal", "shadow", "vanish", "stance"):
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
    from skill_icons_jobs import ICONS
    globals().update(ICONS)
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
