"""Reusable background props for P2 backgrounds (1280x720). Golden-hour cosy look."""
import math
import os
import random
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "characters", "_src"))
from svglib import Doc, smooth, poly, INK, f  # noqa: E402,F401

PAPER = "#f4ead7"; PAPER_D = "#e6d5b5"; WOOD = "#8a5a3b"; WOOD_D = "#5e3b26"; BRASS = "#c9a24a"
SAGE = "#8fa58a"; TEAL = "#2f6f73"; ROSE = "#c46a5a"; PLUM = "#6b4a6e"; NIGHT = "#24303f"
GLOW = "#ffd98a"


def mix(a, b, t):
    a = a.lstrip("#"); b = b.lstrip("#")
    ca = [int(a[i:i + 2], 16) for i in (0, 2, 4)]
    cb = [int(b[i:i + 2], 16) for i in (0, 2, 4)]
    return "#%02x%02x%02x" % tuple(int(ca[i] + (cb[i] - ca[i]) * t) for i in range(3))


def shade(c, k):
    # round 6: core shadows a full value step deeper and cooler (violet-brown), lit tones warmer, so every
    # prop carries the scene's light in its own form instead of relying on overlays
    return mix(c, "#22162a", min(0.92, k * 1.4)) if k > 0 else mix(c, "#fff0c8", min(0.9, -k * 1.15))


# ------------------------------------------------------------------ atmosphere
def grain(d, seed=1, n=500, col=INK, op=0.07, area=(0, 0, 1280, 720)):
    r = random.Random(seed)
    x0, y0, x1, y1 = area
    s = ""
    for _ in range(n):
        x = r.uniform(x0, x1); y = r.uniform(y0, y1)
        s += "M%d %dh%d" % (x, y, r.choice((1, 2, 3)))
    d.path(s, "none", col, 1.6, op=op)
    s = ""
    for _ in range(n // 2):
        x = r.uniform(x0, x1); y = r.uniform(y0, y1)
        s += "M%d %dh2" % (x, y)
    d.path(s, "none", "#fff6e0", 1.6, op=op * 1.2)


def vignette(d, col="#2a1810", op=0.45, cx=640, cy=330, r=820):
    g = d.radgrad([(0.55, col, 0), (1, col, op)], cx, cy, r)
    d.rect(0, 0, 1280, 720, g)


def glow(d, x, y, r, col=GLOW, op=0.6):
    g = d.radgrad([(0, col, op), (1, col, 0)], x, y, r)
    d.circle(x, y, r, g)


def shaft(d, pts, col="#ffe3a0", op=0.22):
    g = d.lingrad([(0, col, op), (1, col, 0)], user=(pts[0][0], pts[0][1], pts[-1][0], pts[-1][1]))
    d.path(poly(pts), g)


def dust(d, seed, area, n=30, col="#fff1c8", op=0.7):
    r = random.Random(seed)
    x0, y0, x1, y1 = area
    for _ in range(n):
        d.circle(r.uniform(x0, x1), r.uniform(y0, y1), r.uniform(1, 2.6), col, op=r.uniform(0.3, op))


def sky(d, stops, y1=720):
    d.rect(0, 0, 1280, y1, d.lingrad(stops))


def hills(d, y, col, amp=30, seed=1, step=110, outline=False, x0=-40, x1=1320, bottom=720):
    r = random.Random(seed)
    pts = []
    x = x0
    while x <= x1:
        pts.append((x, y - r.uniform(0, amp)))
        x += step * r.uniform(0.7, 1.3)
    pts.append((x1, y))
    dd = smooth(pts, False) + "L%d %dL%d %dZ" % (x1, bottom, x0, bottom)
    d.path(dd, col, INK if outline else None, 3)


def cloud(d, x, y, s, col="#fff1d6", op=0.85, shadow="#f2c29a"):
    pts = [(x - 90 * s, y + 10 * s), (x - 70 * s, y - 14 * s), (x - 30 * s, y - 30 * s), (x + 10 * s, y - 40 * s),
           (x + 50 * s, y - 26 * s), (x + 90 * s, y - 6 * s), (x + 100 * s, y + 12 * s)]
    dd = smooth(pts, False) + "Z"
    d.begin(op=op)
    d.path(dd, col)
    d.path(smooth([(x - 80 * s, y + 10 * s), (x, y - 4 * s), (x + 96 * s, y + 10 * s)], False) + "Z", shadow, op=0.6)
    d.end()


def tree(d, x, y, s=1.0, col=SAGE, seed=1, outline=True, trunk=WOOD_D):
    r = random.Random(seed)
    d.path(poly([(x - 7 * s, y), (x - 4 * s, y - 70 * s), (x + 4 * s, y - 70 * s), (x + 8 * s, y)]), trunk,
           INK if outline else None, 2.5)
    pts = []
    n = 11
    for i in range(n):
        a = math.pi * 2 * i / n
        rr = (52 + r.uniform(-6, 10)) * s
        pts.append((x + math.cos(a) * rr * 0.9, y - 110 * s + math.sin(a) * rr))
    dd = smooth(pts)
    d.shaded(dd, col, [(smooth([(x - 70 * s, y - 100 * s), (x + 10 * s, y - 80 * s), (x + 60 * s, y - 70 * s),
                                (x, y - 40 * s), (x - 60 * s, y - 60 * s)]), shade(col, 0.25)),
                       (smooth([(x + 10 * s, y - 160 * s), (x + 40 * s, y - 150 * s), (x + 46 * s, y - 120 * s),
                                (x + 20 * s, y - 136 * s)]), shade(col, -0.35))],
             stroke=INK if outline else None, sw=2.5)


# ------------------------------------------------------------------ architecture bits
def window(d, x, y, w, h, frame=PAPER, glass=("#ffe7a8", "#f3b26a"), arch=False, panes=(2, 3), sw=3.5):
    g = d.lingrad([(0, glass[0]), (1, glass[1])])
    if arch:
        dd = "M%s %sL%s %sA%s %s 0 0 1 %s %sL%s %sZ" % (f(x), f(y + h), f(x), f(y + w / 2), f(w / 2), f(w / 2),
                                                        f(x + w), f(y + w / 2), f(x + w), f(y + h))
    else:
        dd = poly([(x, y), (x + w, y), (x + w, y + h), (x, y + h)])
    d.path(dd, frame, INK, sw + 8)
    d.path(dd, frame)
    d.path(dd, g)
    cols, rows = panes
    for i in range(1, cols):
        xx = x + w * i / cols
        d.path("M%s %sL%s %s" % (f(xx), f(y + (w / 2 if arch else 0) * 0.3), f(xx), f(y + h)), "none", frame, 6)
    for j in range(1, rows):
        yy = y + h * j / rows
        d.path("M%s %sL%s %s" % (f(x), f(yy), f(x + w), f(yy)), "none", frame, 6)
    d.path(dd, "none", INK, sw)
    # glare
    d.path(poly([(x + w * 0.15, y + h), (x + w * 0.45, y + h * 0.2 + (w * 0.3 if arch else 0)),
                 (x + w * 0.58, y + h * 0.2 + (w * 0.3 if arch else 0)), (x + w * 0.28, y + h)]), "#ffffff", op=0.18)


def planks(d, y0, y1, vpx, col=WOOD, n=22, x0=-200, x1=1480, seed=3, lines_op=0.35):
    d.rect(0, y0, 1280, y1 - y0, d.lingrad([(0, shade(col, 0.15)), (1, shade(col, -0.05))]))
    s = ""
    for i in range(n + 1):
        xb = x0 + (x1 - x0) * i / n
        xt = vpx + (xb - vpx) * 0.18
        s += "M%s %sL%s %s" % (f(xt), f(y0), f(xb), f(y1 + 200))
    d.path(s, "none", INK, 2, op=lines_op)
    r = random.Random(seed)
    s = ""
    for i in range(n):
        t = r.uniform(0.15, 0.95)
        yy = y0 + (y1 - y0) * t * t
        xb = x0 + (x1 - x0) * (i + 0.5) / n
        xc = vpx + (xb - vpx) * (0.18 + 0.82 * ((yy - y0) / (y1 - y0 + 200)))
        s += "M%s %sl%s 0" % (f(xc - 8), f(yy), f(14 + 20 * t))
    d.path(s, "none", INK, 1.6, op=lines_op * 0.8)


def rug(d, pts, col=ROSE, border=BRASS, op=1):
    dd = poly(pts)
    d.path(dd, col, INK, 3, op=op)
    cx = sum(p[0] for p in pts) / 4; cy = sum(p[1] for p in pts) / 4
    inner = [(cx + (p[0] - cx) * 0.82, cy + (p[1] - cy) * 0.72) for p in pts]
    d.path(poly(inner), "none", border, 5, op=op)
    inner2 = [(cx + (p[0] - cx) * 0.4, cy + (p[1] - cy) * 0.36) for p in pts]
    d.path(poly(inner2), shade(col, 0.2), border, 3, op=op)


def pendant(d, x, y, cord=80, col=BRASS, glow_r=140):
    d.line("M%s %sL%s %s" % (f(x), f(y - cord), f(x), f(y)), 2.5)
    glow(d, x, y + 30, glow_r, GLOW, 0.5)
    d.path("M%s %sC%s %s %s %s %s %sZ" % (f(x - 30), f(y + 26), f(x - 26), f(y - 6), f(x + 26), f(y - 6), f(x + 30), f(y + 26)),
           col, INK, 3)
    d.ellipse(x, y + 26, 30, 6, "#fff2c0", INK, 2.5)


# ------------------------------------------------------------------ antiques (small, generic, original)
def vase(d, x, y, s, col):
    h = 70 * s
    dd = smooth([(x - 8 * s, y - h, 'c'), (x - 9 * s, y - h * 0.8), (x - 26 * s, y - h * 0.45), (x - 20 * s, y - 4 * s),
                 (x - 12 * s, y, 'c'), (x + 12 * s, y, 'c'), (x + 20 * s, y - 4 * s), (x + 26 * s, y - h * 0.45),
                 (x + 9 * s, y - h * 0.8), (x + 8 * s, y - h, 'c')])
    d.shaded(dd, col, [("M%s %sL%s %sL%s %sL%s %sZ" % (f(x + 6 * s), f(y - h), f(x + 40 * s), f(y - h), f(x + 40 * s), f(y), f(x + 4 * s), f(y)), shade(col, 0.22))], sw=2.5)
    d.line("M%s %sC%s %s %s %s %s %s" % (f(x - 18 * s), f(y - h * 0.5), f(x - 20 * s), f(y - h * 0.3), f(x - 16 * s), f(y - h * 0.2), f(x - 14 * s), f(y - h * 0.15)), 2.5, "#ffffff", 0.5)


def jug(d, x, y, s, col):
    vase(d, x, y, s * 0.8, col)
    d.path("M%s %sC%s %s %s %s %s %s" % (f(x + 16 * s), f(y - 44 * s), f(x + 34 * s), f(y - 44 * s), f(x + 34 * s), f(y - 20 * s), f(x + 16 * s), f(y - 18 * s)), "none", INK, 3)


def books(d, x, y, s, seed):
    r = random.Random(seed)
    cx = x
    for i in range(r.randint(3, 6)):
        w = r.uniform(10, 18) * s; h = r.uniform(44, 66) * s
        c = r.choice([ROSE, TEAL, PLUM, SAGE, WOOD, "#b88a4a", NIGHT])
        d.rect(cx, y - h, w, h, c, INK, 2)
        d.line("M%s %sh%s" % (f(cx + 2), f(y - h + 8 * s), f(w - 4)), 1.5, BRASS, 0.9)
        cx += w
    return cx - x


def frame(d, x, y, w, h, art="land", col=BRASS):
    d.rect(x, y, w, h, col, INK, 2.5)
    d.rect(x + w * 0.12, y + h * 0.12, w * 0.76, h * 0.76, "#f0dcae", INK, 1.8)
    ix, iy, iw, ih = x + w * 0.12, y + h * 0.12, w * 0.76, h * 0.76
    if art == "land":
        d.rect(ix, iy, iw, ih * 0.6, "#f2c28a")
        d.path(poly([(ix, iy + ih * 0.7), (ix + iw * 0.4, iy + ih * 0.4), (ix + iw * 0.7, iy + ih * 0.6), (ix + iw, iy + ih * 0.45), (ix + iw, iy + ih), (ix, iy + ih)]), SAGE)
    elif art == "portrait":
        d.rect(ix, iy, iw, ih, "#4a3a4a")
        d.ellipse(ix + iw / 2, iy + ih * 0.42, iw * 0.2, ih * 0.22, "#e0b896")
        d.ellipse(ix + iw / 2, iy + ih * 0.95, iw * 0.38, ih * 0.3, PLUM)
    else:
        d.rect(ix, iy, iw, ih, "#e8d8b8")
        d.circle(ix + iw / 2, iy + ih / 2, min(iw, ih) * 0.28, ROSE, INK, 1.5)
    d.rect(ix, iy, iw, ih, "none", INK, 1.8)


def clock(d, x, y, s):
    d.circle(x, y, 26 * s, WOOD, INK, 2.5)
    d.circle(x, y, 19 * s, PAPER, INK, 2)
    d.line("M%s %sL%s %sM%s %sL%s %s" % (f(x), f(y), f(x), f(y - 13 * s), f(x), f(y), f(x + 9 * s), f(y + 3 * s)), 2)


def lamp(d, x, y, s, shade_col=ROSE):
    d.rect(x - 14 * s, y - 6 * s, 28 * s, 6 * s, BRASS, INK, 2)
    d.line("M%s %sL%s %s" % (f(x), f(y - 6 * s), f(x), f(y - 50 * s)), 4 * s)
    d.path(poly([(x - 16 * s, y - 50 * s), (x + 16 * s, y - 50 * s), (x + 26 * s, y - 80 * s), (x - 26 * s, y - 80 * s)][::-1]), shade_col, INK, 2.5)
    glow(d, x, y - 56 * s, 50 * s, GLOW, 0.35)


def teapot(d, x, y, s, col):
    body = smooth([(x - 24 * s, y - 6 * s), (x - 26 * s, y - 26 * s), (x - 12 * s, y - 40 * s), (x + 12 * s, y - 40 * s),
                   (x + 26 * s, y - 26 * s), (x + 24 * s, y - 6 * s), (x + 14 * s, y, 'c'), (x - 14 * s, y, 'c')])
    d.path("M%s %sC%s %s %s %s %s %s" % (f(x + 22 * s), f(y - 20 * s), f(x + 36 * s), f(y - 26 * s), f(x + 40 * s), f(y - 34 * s), f(x + 44 * s), f(y - 40 * s)), "none", INK, 6 * s)
    d.path("M%s %sC%s %s %s %s %s %s" % (f(x + 22 * s), f(y - 20 * s), f(x + 36 * s), f(y - 26 * s), f(x + 40 * s), f(y - 34 * s), f(x + 44 * s), f(y - 40 * s)), "none", col, 3 * s)
    d.path("M%s %sC%s %s %s %s %s %s" % (f(x - 24 * s), f(y - 30 * s), f(x - 40 * s), f(y - 30 * s), f(x - 40 * s), f(y - 10 * s), f(x - 22 * s), f(y - 12 * s)), "none", INK, 3)
    d.shaded(body, col, [("M%s %sh60v50h-60Z" % (f(x + 4 * s), f(y - 50 * s)), shade(col, 0.2))], sw=2.5)
    d.ellipse(x, y - 42 * s, 8 * s, 4 * s, col, INK, 2)


def chair(d, x, y, s, col=WOOD):
    d.path(poly([(x - 30 * s, y - 60 * s), (x + 30 * s, y - 60 * s), (x + 30 * s, y - 52 * s), (x - 30 * s, y - 52 * s)]), col, INK, 2.5)
    for xx in (x - 28 * s, x + 24 * s):
        d.rect(xx, y - 60 * s, 5 * s, 60 * s, col, INK, 2)
    d.rect(x - 28 * s, y - 130 * s, 5 * s, 72 * s, col, INK, 2)
    d.rect(x - 28 * s, y - 130 * s, 50 * s, 10 * s, col, INK, 2)
    d.rect(x - 28 * s, y - 104 * s, 50 * s, 6 * s, col, INK, 2)
    d.rect(x + 17 * s, y - 130 * s, 5 * s, 72 * s, col, INK, 2)


def globe(d, x, y, s):
    d.rect(x - 14 * s, y - 6 * s, 28 * s, 6 * s, WOOD_D, INK, 2)
    d.line("M%s %sL%s %s" % (f(x), f(y - 6 * s), f(x), f(y - 16 * s)), 3)
    d.circle(x, y - 40 * s, 24 * s, "#7fb0a6", INK, 2.5)
    d.path("M%s %sc8 -6 18 -2 16 8c-4 6 -14 4 -16 -8Z" % (f(x - 12 * s), f(y - 50 * s)), "#d9c48a", INK, 1.5)
    d.path("M%s %sA%s %s 0 0 1 %s %s" % (f(x - 28 * s), f(y - 40 * s), f(28 * s), f(28 * s), f(x + 28 * s), f(y - 40 * s)), "none", BRASS, 3)


def radio(d, x, y, s):
    dd = "M%s %sL%s %sC%s %s %s %s %s %sL%s %sZ" % (f(x - 30 * s), f(y), f(x - 30 * s), f(y - 40 * s), f(x - 30 * s), f(y - 70 * s), f(x + 30 * s), f(y - 70 * s), f(x + 30 * s), f(y - 40 * s), f(x + 30 * s), f(y))
    d.path(dd, WOOD, INK, 2.5)
    d.path("M%s %sC%s %s %s %s %s %sZ" % (f(x - 20 * s), f(y - 36 * s), f(x - 20 * s), f(y - 58 * s), f(x + 20 * s), f(y - 58 * s), f(x + 20 * s), f(y - 36 * s)), "#e6c98a", INK, 2)
    d.circle(x - 12 * s, y - 16 * s, 5 * s, BRASS, INK, 1.5)
    d.circle(x + 12 * s, y - 16 * s, 5 * s, BRASS, INK, 1.5)


def crate(d, x, y, w, h, col="#b98a58"):
    d.rect(x, y - h, w, h, col, INK, 2.5)
    for i in range(1, 3):
        d.line("M%s %sh%s" % (f(x), f(y - h * i / 3), f(w)), 2, op=0.6)
    d.rect(x + w * 0.55, y - h, w * 0.45, h, shade(col, 0.2), op=0.5)


PROPS = ["vase", "jug", "books", "clock", "lamp", "teapot", "globe", "radio", "frame"]
COLS = [ROSE, TEAL, SAGE, PLUM, "#d9b25a", "#6f8fb0", PAPER, "#b86a3a"]


def clutter(d, x0, x1, y, s=1.0, seed=1, kinds=None):
    """Fill a shelf surface with assorted small antiques (left->right)."""
    r = random.Random(seed)
    kinds = kinds or PROPS
    x = x0 + 10 * s
    while x < x1 - 40 * s:
        k = r.choice(kinds)
        c = r.choice(COLS)
        if k == "vase":
            vase(d, x + 22 * s, y, s * r.uniform(0.7, 1.1), c); x += 54 * s
        elif k == "jug":
            jug(d, x + 22 * s, y, s, c); x += 60 * s
        elif k == "books":
            x += books(d, x, y, s, r.randint(0, 999)) + 8 * s
        elif k == "clock":
            d.rect(x + 2 * s, y - 8 * s, 50 * s, 8 * s, WOOD_D, INK, 2); clock(d, x + 27 * s, y - 34 * s, s); x += 60 * s
        elif k == "lamp":
            lamp(d, x + 26 * s, y, s, r.choice([ROSE, PAPER, SAGE])); x += 60 * s
        elif k == "teapot":
            teapot(d, x + 30 * s, y, s, c); x += 76 * s
        elif k == "globe":
            globe(d, x + 28 * s, y, s); x += 62 * s
        elif k == "radio":
            radio(d, x + 32 * s, y, s); x += 70 * s
        elif k == "frame":
            w = 56 * s; h = 70 * s
            d.begin(transform="rotate(-6 %s %s)" % (f(x + w / 2), f(y)))
            frame(d, x, y - h, w, h, r.choice(["land", "portrait", "x"]))
            d.end(); x += 64 * s
        x += r.uniform(2, 14) * s


def shelf(d, x, y, w, t=14, col=WOOD):
    d.rect(x, y, w, t, col, INK, 3)
    d.rect(x, y + t, w, 6, "#2a1810", op=0.25)
    d.line("M%s %sh%s" % (f(x + 4), f(y + 3), f(w - 8)), 2, "#ffe0b0", 0.5)
