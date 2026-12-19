#!/usr/bin/env python3
"""Rework step 22 r2: two festival backgrounds, hand-written SVG (ThorVG-safe: paths, rects, circles, ellipses,
linear / radial gradients and opacity only; no text, patterns, filters or masks).
  porch_sale.svg    Porch Sale Saturday: the hill road on a Saturday morning, three porches, card tables with a piece
                    or two on each, bunting strung between the porches, a FREE box (no lettering: a box with a flap).
  candle_boats.svg  Candle Boats: riverbank.svg at dusk (a violet grade over the day scene) with paper boats and tea
                    lights going down the river, their reflections, a lantern string on the landing and people watching.
Run: python3 art/backgrounds/_src/rw22_festivals.py
"""
import math, os, random

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.dirname(HERE)
INK = "#3b2a20"


def f(v):
    return ("%.1f" % v).rstrip("0").rstrip(".")


def poly(pts, fill, stroke=INK, sw=3, extra=""):
    d = "M" + " L".join("%s %s" % (f(x), f(y)) for x, y in pts) + " Z"
    st = ' stroke="%s" stroke-width="%s"' % (stroke, f(sw)) if stroke else ""
    return '<path d="%s" fill="%s"%s%s/>' % (d, fill, st, extra)


def rect(x, y, w, h, fill, stroke=INK, sw=3, rx=0, extra=""):
    st = ' stroke="%s" stroke-width="%s"' % (stroke, f(sw)) if stroke else ""
    r = ' rx="%s"' % f(rx) if rx else ""
    return '<rect x="%s" y="%s" width="%s" height="%s"%s fill="%s"%s%s/>' % (f(x), f(y), f(w), f(h), r, fill, st, extra)


def circ(x, y, r, fill, stroke=None, sw=2, extra=""):
    st = ' stroke="%s" stroke-width="%s"' % (stroke, f(sw)) if stroke else ""
    return '<circle cx="%s" cy="%s" r="%s" fill="%s"%s%s/>' % (f(x), f(y), f(r), fill, st, extra)


def ell(x, y, rx, ry, fill, stroke=None, sw=2, extra=""):
    st = ' stroke="%s" stroke-width="%s"' % (stroke, f(sw)) if stroke else ""
    return '<ellipse cx="%s" cy="%s" rx="%s" ry="%s" fill="%s"%s%s/>' % (f(x), f(y), f(rx), f(ry), fill, st, extra)


def line(x1, y1, x2, y2, stroke=INK, sw=3, extra=""):
    return '<path d="M%s %s L%s %s" fill="none" stroke="%s" stroke-width="%s"%s/>' % (f(x1), f(y1), f(x2), f(y2), stroke, f(sw), extra)


def curve(x1, y1, cx, cy, x2, y2, stroke=INK, sw=2, extra=""):
    return '<path d="M%s %s Q%s %s %s %s" fill="none" stroke="%s" stroke-width="%s"%s/>' % (f(x1), f(y1), f(cx), f(cy), f(x2), f(y2), stroke, f(sw), extra)


def qpt(x1, y1, cx, cy, x2, y2, t):
    a = (1 - t) * (1 - t)
    b = 2 * (1 - t) * t
    c = t * t
    return a * x1 + b * cx + c * x2, a * y1 + b * cy + c * y2


# ------------------------------------------------------------------------------------------------ porch sale
def bunting(x1, y1, x2, y2, sag, n, cols):
    cx, cy = (x1 + x2) / 2, max(y1, y2) + sag
    out = [curve(x1, y1, cx, cy, x2, y2, INK, 2)]
    for i in range(n):
        t0 = (i + 0.15) / n
        t1 = (i + 0.85) / n
        ax, ay = qpt(x1, y1, cx, cy, x2, y2, t0)
        bx, by = qpt(x1, y1, cx, cy, x2, y2, t1)
        mx, my = (ax + bx) / 2, (ay + by) / 2 + 26
        out.append(poly([(ax, ay), (bx, by), (mx, my)], cols[i % len(cols)], INK, 1.6))
    return out


def house(x, y, w, h, body, trim, roof, porch_col, door, rng):
    """A clapboard house with a gable and a porch across the front; (x, y) = top-left of the walls."""
    o = []
    # gable roof
    o.append(poly([(x - 16, y + 4), (x + w / 2, y - h * 0.42), (x + w + 16, y + 4)], roof, INK, 3.5))
    o.append(poly([(x + w * 0.38, y - h * 0.1), (x + w / 2, y - h * 0.3), (x + w * 0.62, y - h * 0.1), (x + w * 0.62, y + 2), (x + w * 0.38, y + 2)], body, INK, 2.5))
    o.append(circ(x + w / 2, y - h * 0.13, 11, "#f5e6c4", INK, 2.5))
    # walls + clapboard lines
    o.append(rect(x, y, w, h, body, INK, 3.5))
    for i in range(1, int(h / 14)):
        o.append(line(x + 3, y + i * 14, x + w - 3, y + i * 14, "#000000", 1, ' opacity="0.08"'))
    # upstairs windows
    for wx in (x + w * 0.16, x + w * 0.66):
        o.append(rect(wx, y + h * 0.1, w * 0.18, h * 0.26, "#f7e7bf", INK, 3))
        o.append(rect(wx + 3, y + h * 0.1 + 3, w * 0.18 - 6, h * 0.26 - 6, "#9cb6b0", None, 0, extra=' opacity="0.55"'))
        o.append(line(wx + w * 0.09, y + h * 0.1, wx + w * 0.09, y + h * 0.36, trim, 3))
        o.append(line(wx, y + h * 0.23, wx + w * 0.18, y + h * 0.23, trim, 3))
        o.append(rect(wx - 6, y + h * 0.36, w * 0.18 + 12, 7, trim, INK, 2))
    # porch roof + columns + floor
    py = y + h * 0.48
    o.append(poly([(x - 22, py), (x + w + 22, py), (x + w + 10, py - 20), (x - 10, py - 20)], porch_col, INK, 3))
    o.append(rect(x + w * 0.42, py + 14, w * 0.16, y + h - py - 14, door, INK, 3))
    o.append(circ(x + w * 0.55, py + (y + h - py) * 0.6, 3, "#c9a24a"))
    for wx in (x + w * 0.1, x + w * 0.66):
        o.append(rect(wx, py + 20, w * 0.22, (y + h - py) * 0.5, "#f7e7bf", INK, 3))
        o.append(rect(wx + 3, py + 23, w * 0.22 - 6, (y + h - py) * 0.5 - 6, "#9cb6b0", None, 0, extra=' opacity="0.5"'))
    for cxp in (x - 12, x + w * 0.33, x + w * 0.67, x + w + 4):
        o.append(rect(cxp, py, 9, y + h - py, trim, INK, 2.5))
    o.append(rect(x - 26, y + h - 6, w + 52, 14, "#a98e6c", INK, 3))
    # railing
    o.append(rect(x - 12, y + h - 40, w * 0.3, 6, trim, INK, 2))
    o.append(rect(x + w * 0.72, y + h - 40, w * 0.28 + 12, 6, trim, INK, 2))
    for i in range(6):
        o.append(line(x - 6 + i * w * 0.05, y + h - 36, x - 6 + i * w * 0.05, y + h - 6, trim, 2.5))
        o.append(line(x + w * 0.75 + i * w * 0.05, y + h - 36, x + w * 0.75 + i * w * 0.05, y + h - 6, trim, 2.5))
    # steps
    for i in range(3):
        o.append(rect(x + w * 0.38 - i * 6, y + h + 8 + i * 9, w * 0.24 + i * 12, 9, "#bba27e", INK, 2))
    return o


def card_table(cx, top, w, cloth, cloth2, items):
    o = []
    # legs
    o.append(line(cx - w / 2 + 8, top + 8, cx - w / 2 + 2, top + 64, INK, 4))
    o.append(line(cx + w / 2 - 8, top + 8, cx + w / 2 - 2, top + 64, INK, 4))
    # cloth: two tones, a hem of stripes (drawn, not a pattern)
    o.append(poly([(cx - w / 2, top), (cx + w / 2, top), (cx + w / 2 + 6, top + 30), (cx - w / 2 - 6, top + 30)], cloth, INK, 3))
    n = 7
    for i in range(n):
        if i % 2 == 0:
            x0 = cx - w / 2 - 6 + i * (w + 12) / n
            o.append(rect(x0, top + 18, (w + 12) / n, 12, cloth2, None, 0))
    o.append(line(cx - w / 2 - 6, top + 30, cx + w / 2 + 6, top + 30, INK, 2.5))
    # items on top
    for kind, dx, col in items:
        x = cx + dx
        if kind == "lamp":
            o.append(poly([(x - 18, top - 52), (x + 18, top - 52), (x + 26, top - 30), (x - 26, top - 30)], col, INK, 2.5))
            o.append(rect(x - 3, top - 30, 6, 22, "#c9a24a", INK, 2))
            o.append(ell(x, top - 6, 14, 6, "#c9a24a", INK, 2))
        elif kind == "vase":
            o.append(poly([(x - 8, top - 46), (x + 8, top - 46), (x + 6, top - 38), (x + 16, top - 20), (x + 10, top - 2), (x - 10, top - 2), (x - 16, top - 20), (x - 6, top - 38)], col, INK, 2.5))
            o.append(line(x - 13, top - 22, x + 13, top - 22, "#f4ead7", 2, ' opacity="0.7"'))
        elif kind == "books":
            for i, c in enumerate(("#8a4a3a", "#2f6f73", "#c9a24a", "#6b4a6e")):
                o.append(rect(x - 22 + (i % 2) * 3, top - 10 - i * 9, 44, 9, c, INK, 2))
        elif kind == "clock":
            o.append(rect(x - 18, top - 46, 36, 44, col, INK, 2.5, rx=8))
            o.append(circ(x, top - 26, 12, "#f4ead7", INK, 2))
            o.append(line(x, top - 26, x, top - 34, INK, 2))
            o.append(line(x, top - 26, x + 6, top - 24, INK, 2))
        elif kind == "teapot":
            o.append(ell(x, top - 16, 18, 14, col, INK, 2.5))
            o.append(curve(x + 16, top - 20, x + 32, top - 30, x + 30, top - 34, INK, 4))
            o.append(curve(x - 16, top - 22, x - 30, top - 18, x - 18, top - 8, INK, 3))
            o.append(rect(x - 7, top - 34, 14, 6, col, INK, 2, rx=3))
        elif kind == "jug":
            o.append(poly([(x - 10, top - 40), (x + 12, top - 40), (x + 14, top - 2), (x - 14, top - 2)], col, INK, 2.5))
            o.append(curve(x + 12, top - 34, x + 26, top - 26, x + 13, top - 12, INK, 3))
        elif kind == "frame":
            o.append(rect(x - 20, top - 50, 40, 48, "#c9a24a", INK, 2.5))
            o.append(rect(x - 13, top - 43, 26, 34, col, INK, 1.5))
            o.append(poly([(x - 13, top - 14), (x - 4, top - 26), (x + 4, top - 18), (x + 13, top - 28), (x + 13, top - 9), (x - 13, top - 9)], "#6f8a6a", None, 0))
        elif kind == "box":
            o.append(rect(x - 16, top - 18, 32, 18, col, INK, 2.5, rx=3))
            o.append(rect(x - 18, top - 24, 36, 8, "#5e3b26", INK, 2, rx=3))
        elif kind == "cashbox":
            o.append(rect(x - 14, top - 14, 28, 14, "#4f6f8a", INK, 2))
            o.append(rect(x - 4, top - 10, 8, 4, "#c9a24a", None, 0))
    return o


def tree(x, y, r, cols):
    o = [rect(x - 7, y, 14, r * 1.4, "#5e3b26", INK, 3)]
    for i, (dx, dy, rr) in enumerate(((-0.55, -0.1, 0.65), (0.5, -0.05, 0.62), (0, -0.55, 0.75), (0, 0.1, 0.7))):
        o.append(circ(x + dx * r, y + dy * r, rr * r, cols[i % len(cols)], INK, 3))
    return o


def porch_sale():
    rng = random.Random(22)
    o = ['<svg xmlns="http://www.w3.org/2000/svg" width="1280" height="720" viewBox="0 0 1280 720" stroke-linejoin="round" stroke-linecap="round">',
         '<!-- rw22 r2: Porch Sale Saturday on the hill road (art/backgrounds/_src/rw22_festivals.py) -->',
         '<defs>',
         '<linearGradient id="sky" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#bfd6d8"/><stop offset="0.7" stop-color="#f3e4c2"/><stop offset="1" stop-color="#f6dcae"/></linearGradient>',
         '<linearGradient id="road" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#cdb88f"/><stop offset="1" stop-color="#a88f68"/></linearGradient>',
         '<linearGradient id="lawn" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#9fb27e"/><stop offset="1" stop-color="#6f8456"/></linearGradient>',
         '<linearGradient id="dark" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#2a1f18" stop-opacity="0"/><stop offset="1" stop-color="#2a1f18" stop-opacity="0.55"/></linearGradient>',
         '<radialGradient id="sun" cx="0.5" cy="0.5" r="0.5"><stop offset="0" stop-color="#fff6d8" stop-opacity="0.9"/><stop offset="1" stop-color="#fff6d8" stop-opacity="0"/></radialGradient>',
         '</defs>',
         rect(0, 0, 1280, 720, "url(#sky)", None, 0),
         circ(1060, 120, 260, "url(#sun)"),
         ]
    # clouds
    for cx, cy, s in ((220, 90, 1.0), (640, 60, 0.8), (980, 150, 0.7)):
        for dx, dy, r in ((-40, 6, 26), (-10, -8, 34), (26, 0, 28), (54, 8, 20)):
            o.append(circ(cx + dx * s, cy + dy * s, r * s, "#fbf3df", None, 0, ' opacity="0.85"'))
    # far hills and trees
    o.append(poly([(0, 330), (180, 270), (380, 300), (560, 250), (820, 280), (1050, 230), (1280, 270), (1280, 420), (0, 420)], "#a9bd96", None, 0))
    o.append(poly([(0, 370), (240, 330), (520, 352), (780, 318), (1040, 340), (1280, 312), (1280, 440), (0, 440)], "#8fa58a", None, 0, ' opacity="0.9"'))
    for i in range(16):
        x = 30 + i * 82 + rng.uniform(-14, 14)
        y = 330 + rng.uniform(-14, 12)
        o.append(circ(x, y, rng.uniform(16, 26), rng.choice(("#7d9670", "#6f8a6a", "#b99a4e", "#a7834a")), None, 0, ' opacity="0.9"'))
    # lawn and the hill road (rising to the right)
    o.append(rect(0, 400, 1280, 320, "url(#lawn)", None, 0))
    o.append(poly([(0, 640), (1280, 470), (1280, 540), (0, 720)], "url(#road)", INK, 3))
    o.append(poly([(0, 612), (1280, 452), (1280, 470), (0, 640)], "#d9c9a6", INK, 2))  # kerb / pavement
    # three houses up the hill (back to front)
    o += house(930, 196, 250, 212, "#e7c97f", "#f4ead7", "#8a5a3b", "#b84a3a", "#2f6f73", rng)
    o += house(520, 214, 270, 232, "#c3d3c0", "#f4ead7", "#5e3b26", "#6b4a6e", "#8a4a3a", rng)
    o += house(80, 232, 290, 252, "#e3b2a6", "#f4ead7", "#6e4c34", "#2f6f73", "#3f5f8f", rng)
    # trees between
    o += tree(455, 330, 46, ("#6f8a6a", "#7d9670", "#8fa58a", "#6f8a6a"))
    o += tree(870, 300, 40, ("#b99a4e", "#a7834a", "#c9a24a", "#b99a4e"))
    # bunting strung porch to porch
    cols = ("#b84a3a", "#c9a24a", "#2f6f73", "#f4ead7", "#6b4a6e", "#8fa58a")
    o += bunting(70, 350, 440, 330, 54, 9, cols)
    o += bunting(470, 330, 900, 316, 50, 10, cols[2:] + cols[:2])
    o += bunting(920, 316, 1280, 300, 44, 8, cols[1:] + cols[:1])
    # card tables on the lawns, a piece or two on each
    o += card_table(250, 540, 170, "#f4ead7", "#b84a3a", [("lamp", -40, "#e7c97f"), ("books", 38, None), ("cashbox", 70, None)])
    o += card_table(650, 498, 160, "#e8d9b0", "#2f6f73", [("vase", -42, "#4f6f8a"), ("clock", 6, "#8a5a3b"), ("teapot", 52, "#8fa58a")])
    o += card_table(1060, 452, 150, "#f4ead7", "#6b4a6e", [("frame", -36, "#cfe0de"), ("jug", 22, "#c46a5a"), ("box", 58, "#8a5a3b")])
    # the FREE box by the kerb (a cardboard box with its flaps open, a lamp shade poking out)
    o.append(poly([(430, 604), (500, 594), (506, 640), (436, 652)], "#c9a46e", INK, 3))
    o.append(poly([(430, 604), (414, 584), (480, 574), (500, 594)], "#d8b886", INK, 2.5))
    o.append(poly([(500, 594), (520, 576), (526, 620), (506, 640)], "#b38e5a", INK, 2.5))
    o.append(poly([(448, 598), (458, 576), (484, 574), (490, 594)], "#6f8a6a", INK, 2))
    # a hand-painted arrow sign on a stake (no lettering: an arrow and a brushed band)
    o.append(rect(560, 560, 8, 90, "#5e3b26", INK, 2.5))
    o.append(poly([(520, 540), (610, 540), (632, 560), (610, 580), (520, 580)], "#f4ead7", INK, 3))
    o.append(poly([(532, 556), (590, 556), (590, 550), (606, 560), (590, 570), (590, 564), (532, 564)], "#b84a3a", None, 0))
    # flower beds and shrubs along the front
    for i in range(14):
        x = 20 + i * 95 + rng.uniform(-20, 20)
        y = 690 - i * 12 + rng.uniform(-6, 6)
        o.append(circ(x, y, rng.uniform(22, 34), rng.choice(("#6f8456", "#7d9670", "#5f7448")), INK, 2.5))
        for j in range(3):
            o.append(circ(x + rng.uniform(-16, 16), y - rng.uniform(4, 18), 5, rng.choice(("#c46a5a", "#e7c97f", "#f4ead7", "#6b4a6e")), INK, 1.5))
    # a darker lower third for the dialogue box
    o.append(rect(0, 470, 1280, 250, "url(#dark)", None, 0))
    o.append('</svg>')
    return "\n".join(o)


# ------------------------------------------------------------------------------------------------ candle boats
def boat(x, y, s, col, rng):
    o = []
    # reflection of the tea light on the water first
    o.append(ell(x, y + 16 * s, 18 * s, 5 * s, "#ffcf7a", None, 0, ' opacity="0.35"'))
    o.append(ell(x, y + 26 * s, 10 * s, 3 * s, "#ffcf7a", None, 0, ' opacity="0.22"'))
    # glow
    o.append(circ(x, y - 8 * s, 34 * s, "url(#glow)"))
    # paper hull and sail
    o.append(poly([(x - 26 * s, y - 4 * s), (x + 26 * s, y - 4 * s), (x + 16 * s, y + 8 * s), (x - 16 * s, y + 8 * s)], col, INK, 2 * s))
    o.append(poly([(x - 14 * s, y - 4 * s), (x, y - 26 * s), (x + 14 * s, y - 4 * s)], "#f4ead7", INK, 1.8 * s))
    o.append(line(x, y - 26 * s, x, y - 4 * s, INK, 1.2 * s, ' opacity="0.6"'))
    # the tea light
    o.append(rect(x - 6 * s, y - 9 * s, 12 * s, 5 * s, "#e6d5b5", INK, 1.2 * s))
    o.append(poly([(x, y - 18 * s), (x + 3 * s, y - 12 * s), (x, y - 9 * s), (x - 3 * s, y - 12 * s)], "#ffd27a", None, 0))
    return o


def candle_boats():
    rng = random.Random(70)
    src = open(os.path.join(OUT, "riverbank.svg")).read()
    head, body = src.split("<defs>", 1)
    defs, rest = body.split("</defs>", 1)
    rest = rest.replace("</svg>", "")
    head = head.replace("<!-- rw21: the riverbank below the falls, the Larkspur Pottery Works ruin (art/backgrounds/_src/riverbank.py) -->",
                        "<!-- rw22 r2: Candle Boats at dusk: riverbank.svg graded to evening, paper boats with tea lights (art/backgrounds/_src/rw22_festivals.py) -->")
    extra_defs = [
        '<linearGradient id="dusk" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#2b2a4a" stop-opacity="0.78"/><stop offset="0.45" stop-color="#5a3f5e" stop-opacity="0.55"/><stop offset="1" stop-color="#1d1a2a" stop-opacity="0.62"/></linearGradient>',
        '<linearGradient id="afterglow" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#e98a5a" stop-opacity="0"/><stop offset="1" stop-color="#e98a5a" stop-opacity="0.45"/></linearGradient>',
        '<radialGradient id="glow" cx="0.5" cy="0.5" r="0.5"><stop offset="0" stop-color="#ffd27a" stop-opacity="0.75"/><stop offset="0.4" stop-color="#ffb35a" stop-opacity="0.25"/><stop offset="1" stop-color="#ffb35a" stop-opacity="0"/></radialGradient>',
        '<radialGradient id="lamp" cx="0.5" cy="0.5" r="0.5"><stop offset="0" stop-color="#ffe1a0" stop-opacity="0.9"/><stop offset="1" stop-color="#ffe1a0" stop-opacity="0"/></radialGradient>',
    ]
    o = [head + "<defs>" + defs + "\n".join(extra_defs) + "</defs>", rest]
    # the evening: a violet grade over the day scene, a band of afterglow at the horizon
    o.append(rect(0, 0, 1280, 720, "url(#dusk)", None, 0))
    o.append(rect(0, 230, 1280, 140, "url(#afterglow)", None, 0))
    # a first star or two
    for x, y in ((180, 60), (420, 34), (760, 80), (1010, 40), (1180, 96)):
        o.append(circ(x, y, 2.2, "#fff4d6", None, 0, ' opacity="0.85"'))
    # lanterns strung along the works' steps
    lx = [(820, 400), (900, 414), (980, 420), (1060, 418), (1140, 410), (1220, 398)]
    o.append('<path d="M800 392 Q1010 440 1240 390" fill="none" stroke="#1d1a2a" stroke-width="2"/>')
    for x, y in lx:
        o.append(circ(x, y + 8, 22, "url(#lamp)"))
        o.append(rect(x - 6, y, 12, 16, "#ffcf7a", INK, 2, rx=4))
    # boats going down the river (bigger nearer)
    spots = [(90, 470, 1.0, "#f4ead7"), (230, 448, 0.8, "#e7c97f"), (330, 478, 1.05, "#f4ead7"), (470, 432, 0.7, "#c46a5a"),
             (560, 462, 0.9, "#f4ead7"), (690, 470, 0.95, "#8fa58a"), (210, 418, 0.6, "#f4ead7"), (400, 408, 0.55, "#e7c97f"),
             (640, 440, 0.65, "#f4ead7"), (760, 452, 0.75, "#e7c97f"), (60, 430, 0.62, "#c46a5a"), (520, 486, 1.1, "#e7c97f")]
    for x, y, s, c in spots:
        o += boat(x, y, s, c, rng)
    # people on the near bank, backs to us, watching (simple silhouettes)
    for x, h, col in ((372, 1.0, "#2a2436"), (428, 0.86, "#33293f"), (930, 1.05, "#2a2436"), (996, 0.8, "#33293f"), (1050, 0.95, "#2a2436")):
        y = 640
        o.append(poly([(x - 26 * h, y), (x - 20 * h, y - 70 * h), (x + 20 * h, y - 70 * h), (x + 26 * h, y)], col, None, 0))
        o.append(circ(x, y - 86 * h, 16 * h, col))
    o.append(rect(0, 560, 1280, 160, "#120f1a", None, 0, extra=' opacity="0.35"'))
    o.append("</svg>")
    return "\n".join(o)


if __name__ == "__main__":
    for name, fn in (("porch_sale", porch_sale), ("candle_boats", candle_boats)):
        svg = fn()
        for bad in ("<text", "<pattern", "<filter", "<mask", "<image"):
            assert bad not in svg, (name, bad)
        p = os.path.join(OUT, name + ".svg")
        open(p, "w").write(svg)
        print(name, len(svg), "bytes")
