"""Round 7: hero props in the portrait language.

Every piece here is drawn the way the character portraits are: a thick outer contour with thinner inner
lines, three cel tones (base, a cool core shadow on the side away from the light, a warm lit plane) plus
one warm reflected-light sliver in the shadow, and texture strokes (grain, chips, dust) on the surface.
The light direction is a parameter (lx = -1: light from the left, +1: from the right).

Coordinates are plain (x, y) with y down; `s` scales everything (1.0 ~ 1 px per unit at the drawing's
native size). Used directly in screen space or inside light.define_cluster() symbols.
"""
import random

from props import f, mix, shade
from kit import poly, sm
from svglib import INK

OUT = INK            # outer contour colour
INNER = "#3a2418"    # inner line colour (warm, lighter than the contour)
REFL = "#ffb070"     # warm reflected light in the shadows
LIT = "#ffe2a8"      # lit-plane tint


def tones(base):
    """(shadow, base, lit) cel tones for a material: the shadow goes cooler + darker, the lit warmer."""
    return (mix(shade(base, -0.38), "#2a1a3a", 0.22), base, mix(shade(base, 0.22), "#ffd890", 0.25))


def T(pts, x, y, s, flip=1):
    return [(x + flip * px * s, y + py * s) for px, py in pts]


def piece(d, outline, base, x, y, s, lx=-1, shadow=None, lit=None, refl=None, inner="", ow=4.5, iw=1.6, smooth_=False):
    """One cel-shaded shape: base fill, shadow + lit planes clipped to it, a warm reflected sliver, inner
    lines and a heavy outer contour. Shapes are local point lists, transformed by (x, y, s)."""
    sh, bs, lt = tones(base)
    o = T(outline, x, y, s)
    od = sm(o) if smooth_ else poly(o)
    d.path(od, bs)
    cid = d.clip(od)
    d.begin(clip=cid)
    if shadow:
        d.path(poly(T(shadow, x, y, s)), sh)
    if lit:
        d.path(poly(T(lit, x, y, s)), lt)
    if refl:
        d.path(poly(T(refl, x, y, s)), REFL, op=0.45)
    d.end()
    if inner:
        d.path(inner, "none", INNER, max(0.8, iw * s), 0.85)
    d.path(od, "none", OUT, max(1.2, ow * s))


def grain(d, x0, y0, x1, y1, col, seed, n=8, op=0.35, sw=1.2, vertical=True):
    r = random.Random(seed)
    s = ""
    for _ in range(n):
        if vertical:
            xx = r.uniform(x0, x1)
            s += "M%s %sq%s %s %s %s" % (f(xx), f(y0), f(r.uniform(-4, 4)), f((y1 - y0) / 2), f(r.uniform(-3, 3)), f(y1 - y0))
        else:
            yy = r.uniform(y0, y1)
            s += "M%s %sq%s %s %s %s" % (f(x0), f(yy), f((x1 - x0) / 2), f(r.uniform(-3, 3)), f(x1 - x0), f(r.uniform(-2, 2)))
    d.path(s, "none", col, sw, op)


def chips(d, pts, col="#e8d4b0", r=1.6, op=0.7):
    s = "".join("M%s %sh%s" % (f(px - r), f(py), f(2 * r)) for px, py in pts)
    d.path(s, "none", col, r * 1.4, op)


# ------------------------------------------------------------------------------------------------ props
def quilt_on_rod(d, x, y, s=1.0, lx=-1, seed=3, cols=("#b8584a", "#e8d8b0", "#5a7a8a", "#c9a24a", "#7a8a5a", "#8a5a7a")):
    """A patchwork quilt folded over a wooden rod (rod at y, hangs ~250 units)."""
    r = random.Random(seed)
    w, h = 170, 250
    out = [(0, 0), (w, 0), (w + 6, h * 0.5), (w - 4, h), (w * 0.7, h - 8), (w * 0.45, h + 6), (w * 0.2, h - 6), (-6, h + 2), (-4, h * 0.5)]
    o = T(out, x, y, s)
    od = sm(o)
    d.path(od, cols[1])
    d.begin(clip=d.clip(od))
    n = 5
    for i in range(n):
        for j in range(9):
            c = cols[r.randrange(len(cols))]
            d.rect(x + i * w / n * s, y + j * 30 * s, w / n * s + 0.5, 30 * s + 0.5, c)
    # stitch lines (thin) + fold shading: shadow valleys and lit ridges hanging straight down
    st = "".join("M%s %sV%s" % (f(x + i * w / n * s), f(y), f(y + h * s)) for i in range(1, n))
    st += "".join("M%s %sH%s" % (f(x), f(y + j * 30 * s), f(x + w * s)) for j in range(1, 9))
    st = st  # stitches
    d.path(st, "none", "#f4ead7", 1.1 * s, 0.55)
    for k, fx in enumerate((0.18, 0.46, 0.74)):
        d.path(poly(T([(fx * w - 10, 10), (fx * w + 12, 10), (fx * w + 16, h), (fx * w - 14, h)], x, y, s)), "#2a1a3a", op=0.32)
        d.path(poly(T([(fx * w + 14, 10), (fx * w + 22, 10), (fx * w + 26, h), (fx * w + 18, h)], x, y, s)), "#fff0c8", op=0.28)
    side = [(w * (0.55 if lx < 0 else 0), 0), (w * (1 if lx < 0 else 0.45), 0), (w * (1 if lx < 0 else 0.45), h + 10), (w * (0.55 if lx < 0 else 0), h + 10)]
    d.path(poly(T(side, x, y, s)), "#2a1a3a", op=0.3)
    d.path(poly(T([(w * (0.02 if lx < 0 else 0.9), 0), (w * (0.1 if lx < 0 else 0.98), 0), (w * (0.1 if lx < 0 else 0.98), h), (w * (0.02 if lx < 0 else 0.9), h)], x, y, s)), "#ffe2a8", op=0.45)
    d.end()
    d.path(od, "none", OUT, 4 * s)
    # the rod and its brackets
    d.path("M%s %sH%s" % (f(x - 20 * s), f(y + 2 * s), f(x + (w + 20) * s)), "none", OUT, 11 * s)
    d.path("M%s %sH%s" % (f(x - 18 * s), f(y + 1 * s), f(x + (w + 18) * s)), "none", "#8a5a34", 6 * s)
    d.path("M%s %sH%s" % (f(x - 16 * s), f(y - 1 * s), f(x + (w + 16) * s)), "none", "#e8b878", 1.6 * s, 0.8)


def hung_chair(d, x, y, s=1.0, lx=-1, base="#8a5a34"):
    """A ladder-back chair hung on a wall peg by its top rail (Shaker style): x, y = peg."""
    sh, bs, lt = tones(base)
    # back posts + slats
    for px in (-38, 38):
        piece(d, [(px - 5, 0), (px + 5, 0), (px + 5, 150), (px - 5, 150)], base, x, y, s, lx,
              shadow=[(px + (0 if lx < 0 else -5), 0), (px + (5 if lx < 0 else 0), 0), (px + (5 if lx < 0 else 0), 150), (px + (0 if lx < 0 else -5), 150)])
    for k, sy in enumerate((14, 46, 78)):
        piece(d, [(-34, sy), (34, sy - 2), (34, sy + 12), (-34, sy + 14)], base, x, y, s, lx,
              shadow=[(-34, sy + 9), (34, sy + 7), (34, sy + 12), (-34, sy + 14)], lit=[(-34, sy), (34, sy - 2), (34, sy + 2), (-34, sy + 4)])
    # seat seen edge-on (rush weave) + the legs sticking out toward us (foreshortened)
    piece(d, [(-46, 150), (46, 150), (52, 172), (-52, 172)], "#c9a24a", x, y, s, lx,
          shadow=[(-52, 164), (52, 164), (52, 172), (-52, 172)],
          inner="".join("M%s %sl6 22" % (f(x + (-44 + i * 10) * s), f(y + 150 * s)) for i in range(10)), ow=4)
    for px in (-44, 44):
        piece(d, [(px - 5, 172), (px + 5, 172), (px + 4, 230), (px - 4, 230)], base, x, y, s, lx,
              shadow=[(px, 172), (px + 5, 172), (px + 4, 230), (px, 230)])
    d.path("M%s %sH%s" % (f(x - 42 * s), f(y + 210 * s), f(x + 42 * s)), "none", OUT, 6 * s)
    d.path("M%s %sH%s" % (f(x - 42 * s), f(y + 210 * s), f(x + 42 * s)), "none", bs, 3 * s)
    # peg
    d.circle(x, y - 4 * s, 6 * s, "#5a3a22", OUT, 2.4 * s)
    grain(d, x - 40 * s, y + 4 * s, x + 40 * s, y + 140 * s, shade(base, -0.4), 5, n=5, op=0.3, sw=1.0 * s)
    chips(d, [(x - 38 * s, y + 60 * s), (x + 30 * s, y + 20 * s), (x + 40 * s, y + 120 * s)], "#e8c898", 1.6 * s)


def oval_mirror(d, x, y, w, h, s=1.0, lx=-1, glass=("#f2e2c0", "#8a7a6a")):
    """Gilt oval mirror (centre x, y): carved frame with a lit rim, glass reflecting the warm aisle."""
    frame = "M%s %sa%s %s 0 1 0 0.1 0Z" % (f(x), f(y - h / 2), f(w / 2), f(h / 2))
    d.ellipse(x, y, w / 2, h / 2, "#a8803a", OUT, 4.5 * s)
    d.ellipse(x + lx * -2 * s, y + 2 * s, w / 2 - 3 * s, h / 2 - 3 * s, "none", "#5a3a1a", 4 * s, 0.6)
    d.ellipse(x - lx * -3 * s, y - 3 * s, w / 2 - 4 * s, h / 2 - 4 * s, "none", "#ffe2a0", 2.2 * s, 0.7)
    gw, gh = w / 2 - 10 * s, h / 2 - 10 * s
    d.ellipse(x, y, gw, gh, d.lingrad([(0, glass[0]), (1, glass[1])], 0, 0, 0.3, 1), OUT, 1.6 * s)
    d.begin(clip=d.clip("M%s %sa%s %s 0 1 0 0.1 0Z" % (f(x), f(y - gh), f(gw), f(gh))))
    d.path("M%s %sl%s %sl%s 0l%s %sZ" % (f(x - gw), f(y + gh * 0.3), f(gw * 1.2), f(-gh * 1.6), f(gw * 0.3), f(-gw * 1.2), f(gh * 1.6)), "#ffffff", op=0.4)
    d.end()
    # crest + chipped gilt
    d.path(sm([(x - 16 * s, y - h / 2 + 4 * s), (x, y - h / 2 - 18 * s), (x + 16 * s, y - h / 2 + 4 * s)]), "#c9a24a", OUT, 3 * s)
    chips(d, [(x - w / 2 + 3 * s, y + 10 * s), (x + w / 2 - 4 * s, y - 20 * s)], "#5a3a1a", 1.8 * s)


def crate(d, x, y, w, h, s=1.0, lx=-1, base="#a07848", seed=1, label=None):
    """Slatted wooden crate seen from the front (bottom-left at x, y), with a little depth on the lit side."""
    dep = 12
    top = [(0, -h), (w, -h), (w + dep * -lx * 0, -h), (w, -h)]
    piece(d, [(0, 0), (w, 0), (w, -h), (0, -h)], base, x, y, s, lx,
          shadow=[(w * 0.62, 0), (w, 0), (w, -h), (w * 0.62, -h)] if lx < 0 else [(0, 0), (w * 0.38, 0), (w * 0.38, -h), (0, -h)],
          lit=[(0, -h), (w, -h), (w, -h + 6), (0, -h + 6)],
          inner="".join("M%s %sH%s" % (f(x + 2 * s), f(y - k * h / 3 * s), f(x + (w - 2) * s)) for k in (1, 2)) +
          "M%s %sV%sM%s %sV%s" % (f(x + 8 * s), f(y), f(y - h * s), f(x + (w - 8) * s), f(y), f(y - h * s)), ow=4)
    grain(d, x + 2 * s, y - h * s + 2, x + (w - 2) * s, y - 2, shade(base, -0.45), seed, n=6, op=0.35, sw=1 * s, vertical=False)
    if label:
        d.rect(x + w * 0.3 * s, y - h * 0.62 * s, w * 0.4 * s, h * 0.24 * s, label, OUT, 1.4 * s)
    chips(d, [(x + 4 * s, y - h * s + 3), (x + (w - 6) * s, y - h * 0.4 * s)], "#ecd6ae", 1.5 * s)


def floor_lamp(d, x, y, s=1.0, lx=-1, shade_col="#d89a5a", lit=True):
    """Tall brass floor lamp with a fringed bell shade (foot at x, y)."""
    d.path("M%s %sV%s" % (f(x), f(y - 6 * s), f(y - 300 * s)), "none", OUT, 8 * s)
    d.path("M%s %sV%s" % (f(x), f(y - 6 * s), f(y - 300 * s)), "none", "#b8903a", 4 * s)
    d.path("M%s %sV%s" % (f(x + lx * -1 * s), f(y - 10 * s), f(y - 296 * s)), "none", "#ffe2a0", 1.2 * s, 0.8)
    piece(d, [(-30, 0), (30, 0), (20, -10), (-20, -10)], "#9a7a3a", x, y, s, lx, shadow=[(5, 0), (30, 0), (20, -10), (5, -10)])
    sh = [(-46, -300), (46, -300), (30, -370), (-30, -370)]
    piece(d, sh, shade_col, x, y, s, lx, shadow=[(10, -300), (46, -300), (30, -370), (8, -370)] if lx < 0 else [(-46, -300), (-10, -300), (-8, -370), (-30, -370)],
          lit=[(-46, -300), (-30, -300), (-22, -370), (-30, -370)] if lx < 0 else [(30, -300), (46, -300), (30, -370), (22, -370)])
    d.path("".join("M%s %sv%s" % (f(x + (-44 + i * 8) * s), f(y - 300 * s), f(10 * s)) for i in range(12)), "none", "#7a4a2a", 2 * s)
    if lit:
        d.path(poly(T([(-44, -298), (44, -298), (80, -200), (-80, -200)], x, y, s)), d.lingrad([(0, "#ffe6a8", 0.45), (1, "#ffe6a8", 0)]))


def crock(d, x, y, s=1.0, lx=-1, base="#d8c8a8", band="#3a5a8a"):
    """Salt-glazed stoneware crock (foot at x, y) with a cobalt band."""
    out = [(-30, 0), (30, 0), (34, -20), (34, -70), (28, -80), (-28, -80), (-34, -70), (-34, -20)]
    piece(d, out, base, x, y, s, lx,
          shadow=[(8, 0), (30, 0), (34, -20), (34, -70), (28, -80), (10, -80)] if lx < 0 else [(-30, 0), (-8, 0), (-10, -80), (-28, -80), (-34, -70), (-34, -20)],
          lit=[(-26, -6), (-16, -6), (-16, -74), (-24, -74)] if lx < 0 else [(16, -6), (26, -6), (24, -74), (16, -74)],
          refl=[(26, -10), (32, -20), (32, -66), (26, -70)] if lx < 0 else [(-26, -10), (-32, -20), (-32, -66), (-26, -70)])
    d.path("M%s %sq%s %s %s 0" % (f(x - 20 * s), f(y - 46 * s), f(10 * s), f(-12 * s), f(20 * s)) + "M%s %sq%s %s %s 0" % (f(x), f(y - 46 * s), f(10 * s), f(12 * s), f(20 * s)), "none", band, 3.4 * s)
    d.ellipse(x, y - 80 * s, 28 * s, 6 * s, "#4a3a2a", OUT, 2.4 * s)
