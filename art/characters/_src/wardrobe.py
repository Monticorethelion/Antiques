"""The wardrobe: every garment, neckline and held object the full figures (figures.py / people.py) are dressed in.

Canvas 900x1400, crown to mid-thigh, facing the viewer's right. A garment is a function drawing onto the Doc; a
colour set is (base, shade, deep, light), see pal(). Outlines come from a body frame (two lists of points running
down each side), so the same jacket fits a slim, a broad or a stout person.
"""
import colorsys
import math
from svglib import smooth, poly, INK, f

CREAM = ("#f6efe2", "#e0d2ba", "#c8b89c", "#fffaf0")
BRASS = "#d9b45a"


# --------------------------------------------------------------------------- colour
def _rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))


def mix(a, b, t):
    A, B = _rgb(a), _rgb(b)
    return "#%02x%02x%02x" % tuple(int(round(x + (y - x) * t)) for x, y in zip(A, B))


def pal(base):
    """base -> (base, shade, deep, light), the shade leaning cool-brown and the light leaning warm."""
    return (base, mix(base, "#2a1a20", 0.24), mix(base, "#1e1216", 0.44), mix(base, "#fff0d0", 0.3))


# --------------------------------------------------------------------------- frames
SLIM = dict(
    L=[(410, 452), (372, 482), (318, 500), (282, 530), (276, 600), (322, 660), (344, 760), (346, 850), (328, 950), (312, 1040), (302, 1140), (294, 1270), (288, 1400)],
    R=[(530, 455), (556, 482), (596, 496), (632, 526), (638, 600), (620, 660), (606, 760), (600, 850), (612, 950), (624, 1040), (634, 1140), (644, 1270), (650, 1400)])
BROAD = dict(
    L=[(400, 462), (352, 486), (290, 504), (248, 536), (244, 620), (296, 690), (310, 790), (306, 900), (300, 992), (298, 1100), (298, 1250), (300, 1400)],
    R=[(540, 466), (582, 486), (630, 502), (668, 534), (674, 620), (652, 690), (646, 790), (648, 900), (652, 992), (650, 1100), (650, 1250), (650, 1400)])
STOUT = dict(
    L=[(400, 462), (352, 484), (290, 502), (246, 536), (242, 620), (284, 690), (286, 790), (274, 890), (272, 980), (282, 1080), (290, 1220), (294, 1400)],
    R=[(540, 466), (582, 484), (632, 500), (670, 534), (676, 620), (658, 690), (660, 790), (672, 890), (676, 980), (666, 1080), (660, 1220), (656, 1400)])
SOFT = dict(    # a fuller slim frame: rounder waist and hip
    L=[(410, 452), (370, 482), (316, 500), (278, 530), (272, 600), (312, 664), (326, 760), (322, 850), (306, 950), (292, 1040), (284, 1140), (280, 1270), (278, 1400)],
    R=[(530, 455), (558, 482), (598, 496), (636, 526), (642, 600), (628, 664), (622, 760), (622, 850), (634, 950), (646, 1040), (654, 1140), (658, 1270), (660, 1400)])
FRAMES = {"slim": SLIM, "broad": BROAD, "stout": STOUT, "soft": SOFT}


def at(side, y):
    for a, b in zip(side, side[1:]):
        if a[1] <= y <= b[1]:
            t = (y - a[1]) / float(b[1] - a[1])
            return a[0] + (b[0] - a[0]) * t
    return side[-1][0]


def cut(side, y0, y1, grow=0.0):
    """The part of an outline between two heights; grow pushes it outward (away from the middle) toward the hem."""
    o = -1 if side[0][0] < 470 else 1
    pts = [(at(side, y0), y0)] + [p for p in side if y0 + 12 < p[1] < y1 - 12] + [(at(side, y1), y1)]
    if grow:
        pts = [(x + o * grow * max(0.0, min(1.0, (y - 640) / (y1 - 640.0))), y) for x, y in pts]
    return pts


def line(d, pts, sw=2.4, op=None, col=INK):
    d.path(smooth(pts, False), "none", col, sw, op)


def corner(p):
    return (p[0], p[1], 'c')


# --------------------------------------------------------------------------- below the waist
def trousers(d, B, c, top=980, crease=False, belt=None, pockets=True):
    L, R = B["L"], B["R"]
    l, r = [(x + 8, y) for x, y in cut(L, top, 1400)], [(x - 6, y) for x, y in cut(R, top, 1400)]
    l[-1], r[-1] = (l[-1][0], 1410), (r[-1][0], 1410)
    m = 478
    s = smooth([corner(l[0])] + l[1:-1] + [corner(l[-1]), (m - 14, 1410, 'c'), (m - 4, 1260), (m, 1210), (m + 8, 1260), (m + 20, 1410, 'c'), corner(r[-1])] + r[1:-1][::-1] + [corner(r[0])])
    lx, rx = l[-1][0], r[-1][0]
    d.shaded(s, c[0], [(smooth([(lx - 40, top), (lx + 66, top), (lx + 60, 1200), (lx + 72, 1420), (lx - 40, 1420)]), c[1]),
                       (smooth([(m + 8, 1100), (m + 42, 1210), (m + 58, 1420), (m + 10, 1420), (m, 1210)]), c[1], 0.85),
                       (smooth([(rx - 58, 1070), (rx - 34, 1200), (rx - 30, 1420), (rx - 54, 1420), (rx - 60, 1240)]), c[3], 0.45)])
    line(d, [(m + 10, top + 70), (m + 12, 1140), (m, 1206)], 2.6, 0.7)
    line(d, [(m, 1206), (m - 38, 1226), (m - 74, 1222)], 2.3, 0.4)
    line(d, [(m, 1206), (m + 52, 1228), (m + 82, 1220)], 2.3, 0.4)
    if pockets:
        line(d, [(l[0][0] + 20, top + 66), (l[0][0] + 44, top + 116), (l[0][0] + 84, top + 66)], 2.6, 0.6)
    if crease:
        line(d, [(lx + 92, top + 130), (lx + 90, 1250), (lx + 94, 1400)], 2.4, 0.45)
        line(d, [(rx - 84, top + 130), (rx - 76, 1250), (rx - 78, 1400)], 2.4, 0.45)
    if belt:
        bl = [(at(L, top) + 5, top - 2, 'c'), (470, top + 12), (at(R, top) - 3, top - 2, 'c'), (at(R, top + 34) - 4, top + 32, 'c'), (470, top + 46), (at(L, top + 34) + 6, top + 32, 'c')]
        d.shaded(smooth(bl), belt, [(smooth([(200, top), (at(L, top) + 60, top), (at(L, top) + 60, top + 60), (200, top + 60)]), mix(belt, "#1e1216", 0.4))], sw=3)
        d.rect(472, top + 4, 42, 44, BRASS, INK, 3, rx=7)
        d.rect(483, top + 15, 20, 22, belt, INK, 2.2, rx=3)


def skirt(d, B, c, top=980, flare=16, pleats=True, pattern=None):
    L, R = B["L"], B["R"]
    def out(o, pts):
        return [(x + o * (flare * max(0.0, min(1.0, (y - 1100) / 300.0)) - 6 * max(0.0, min(1.0, (1130 - y) / 60.0))), y) for x, y in pts]
    l, r = out(-1, cut(L, top, 1400)), out(1, cut(R, top, 1400))
    l[-1], r[-1] = (l[-1][0], 1410), (r[-1][0], 1410)
    s = smooth([corner(l[0])] + l[1:-1] + [corner(l[-1]), corner(r[-1])] + r[1:-1][::-1] + [corner(r[0])])
    lx, rx = l[-1][0], r[-1][0]
    d.path(s, c[0])
    if pattern:
        clipped(d, s, pattern)
    c, op = over_pattern(c) if pattern else (c, 1)
    d.shaded(s, "none", [(smooth([(lx - 30, top), (lx + 84, top), (lx + 80, 1200), (lx + 78, 1420), (lx - 30, 1420)]), c[1], op),
                         (smooth([(476, 1080), (498, 1200), (508, 1420), (468, 1420), (472, 1240)]), c[1], 0.7 * op),
                         (smooth([(rx - 80, 1090), (rx - 50, 1200), (rx - 42, 1420), (rx - 74, 1420), (rx - 76, 1240)]), c[3], 0.5)])
    if pleats:
        for t in (0.28, 0.52, 0.76):
            x0, x1 = l[0][0] + (r[0][0] - l[0][0]) * t, lx + (rx - lx) * t
            line(d, [(x0, max(top + 20, 1090)), ((x0 + x1) / 2, 1240), (x1, 1400)], 2.6, 0.5)


def over_pattern(c):
    """Shade for patterned cloth: a thin dark wash, so stripes and checks stay crisp in the shadow."""
    return (c[0], "#2a1a20", c[2], c[3]), 0.22


def clipped(d, path, fn):
    d.begin(clip=d.clip(path))
    fn(d)
    d.end()


# --------------------------------------------------------------------------- patterns: torso(d) and sleeve(d, L, w)
def plaid(a, b, step=52, w=15, op=0.5):
    def torso(d):
        for x in range(200, 720, step):
            d.rect(x, 430, w, 990, a, op=op)
            d.rect(x + step / 2.0 + 5, 430, 3.5, 990, b, op=op + 0.1)
        for y in range(470, 1420, step):
            d.rect(180, y, 540, w, a, op=op)
            d.rect(180, y + step / 2.0 + 5, 540, 3.5, b, op=op + 0.1)

    def sleeve(d, L, wd):
        for i in range(-1, 3):
            y = -wd * 0.5 + 6 + i * step
            d.rect(-150, y, L + 250, w, a, op=op)
            d.rect(-150, y + step / 2.0 + 5, L + 250, 3.5, b, op=op + 0.1)
        for x in range(-40 - 2 * step, int(L) + 80, step):
            d.rect(x, -120, w, 240, a, op=op)
            d.rect(x + step / 2.0 + 5, -120, 3.5, 240, b, op=op + 0.1)
    return torso, sleeve


def stripes(col, step=36, w=13, op=1):
    def torso(d):
        for y in range(508, 1200, step):
            d.path("M200 %dC320 %d 400 %d 470 %dC560 %d 640 %d 720 %d" % (y - 8, y + 4, y + 9, y + 9, y + 9, y + 4, y - 8), "none", col, w, op)

    def sleeve(d, L, wd):
        for x in range(-34 - 3 * step, int(L) + 60, step):
            d.path("M%d -110Q%d 0 %d 110" % (x, x + 9, x), "none", col, w, op)
    return torso, sleeve


def pinstripe(col, step=20, op=0.4):
    def torso(d):
        for x in range(236, 690, step):
            d.line("M%d 440L%d 1420" % (x, x), 1.8, col=col, op=op)

    def sleeve(d, L, wd):
        for i in range(-3, 4):
            d.line("M-60 %dL%d %d" % (i * step * 0.85, L + 80, i * step * 0.85), 1.8, col=col, op=op)
    return torso, sleeve


def tweed(col, lt, op=0.5):
    def flecks(d, x0, y0, x1, y1, sx, sy):
        a, b = "", ""
        for j, y in enumerate(range(int(y0), int(y1), sy)):
            for i, x in enumerate(range(int(x0), int(x1), sx)):
                s = "M%d %dl6 7l6 -7" % (x + (j % 2) * sx // 2, y)
                if (i + j) % 3:
                    a += s
                else:
                    b += s
        d.path(a, "none", col, 1.9, op)
        d.path(b, "none", lt, 1.9, op)
    return (lambda d: flecks(d, 230, 480, 690, 1410, 34, 28)), (lambda d, L, wd: flecks(d, -50, -66, L + 60, 66, 34, 28))


def cable(dk, lt, xs=(330, 412, 530, 604), y0=580, y1=1090):
    def rope(d, x, a, b, w=13, step=40):
        p, q = "", ""
        y = a
        while y < b:
            p += "M%s %sC%s %s %s %s %s %s" % tuple(f(v) for v in (x - w, y, x - w, y + step * .5, x + w, y + step * .5, x + w, y + step))
            q += "M%s %sC%s %s %s %s %s %s" % tuple(f(v) for v in (x + w, y, x + w, y + step * .5, x - w, y + step * .5, x - w, y + step))
            y += step
        d.path(p, "none", dk, 2.8, 0.6)
        d.path(q, "none", lt, 2.8, 0.7)

    def torso(d):
        for x in xs:
            rope(d, x, y0, y1)

    def sleeve(d, L, wd):
        d.begin(transform="rotate(-90)")
        rope(d, 0, 30, L + 50, 11)
        d.end()
    return torso, sleeve


def floral(col, leaf):
    def torso(d):
        fl, lv = "", ""
        for j, y in enumerate(range(560, 1420, 66)):
            for x in range(300 + (j % 2) * 34, 680, 70):
                for k in range(5):
                    a = k * 1.2566
                    fl += "M%s %sh.5" % (f(x + 7 * math.cos(a)), f(y + 7 * math.sin(a)))
                lv += "M%d %dq8 -10 16 -4" % (x + 8, y + 10)
        d.path(fl, "none", col, 8, 0.85)
        d.path(lv, "none", leaf, 3, 0.9)

    def sleeve(d, L, wd):
        fl, lv = "", ""
        for i, x in enumerate(range(20, int(L) + 40, 48)):
            y = -18 if i % 2 else 18
            for k in range(5):
                a = k * 1.2566
                fl += "M%s %sh.5" % (f(x + 7 * math.cos(a)), f(y + 7 * math.sin(a)))
            lv += "M%d %dq8 -10 16 -4" % (x + 8, y + 10)
        d.path(fl, "none", col, 8, 0.85)
        d.path(lv, "none", leaf, 3, 0.9)
    return torso, sleeve


# --------------------------------------------------------------------------- tops
SCOOP = [(398, 474, 'c'), (426, 508), (468, 520), (512, 508), (541, 474, 'c')]


def lit_side(d, s, col, op):
    """Rim light down the far side of the body, from below the shoulder (a scrap of it by the collar looks like a tear)."""
    d.begin(clip=d.clip(s))
    d.begin(transform="translate(-6 3)", op=op, clip=d.clip("M470 640H900V1500H470Z"))
    d.path(s, "none", col, 8)
    d.end()
    d.end()
    d.path(s, "none", INK, 4)


def top(d, B, c, hem=1040, pattern=None, rib=None, grow=0, rim="#fff0c8", tail=False, folds=True):
    """A closed top (sweater, shirt, dress bodice). rib = colours of a ribbed hem band."""
    L, R = B["L"], B["R"]
    l, r = cut(L[1:], L[1][1], hem, grow), cut(R[1:], R[1][1], hem, grow)
    bot = [(470, hem + (26 if tail else 14))]
    out = SCOOP + r[:-1] + [corner(r[-1])] + bot + [corner(l[-1])] + l[:-1][::-1]
    s = smooth(out)
    d.path(s, c[0])
    if pattern:
        clipped(d, s, pattern)
    c, k = over_pattern(c) if pattern else (c, 1)
    lx, rx = at(L, 850), at(R, 850)
    d.shaded(s, "none", [
        (smooth([(220, 560), (at(L, 640) + 34, 610), (lx + 44, 760), (lx + 46, 900), (lx + 40, hem + 40), (220, hem + 40)]), c[1], k),
        (smooth([(rx - 14, 660), (rx + 60, 640), (rx + 60, hem + 40), (rx - 6, hem + 40), (rx - 22, 850)]), c[1], 0.7 * k)])
    lit_side(d, s, rim, 0.5)
    if rib:
        band = smooth([(l[-1][0], hem - 26, 'c'), (470, hem - 12), (r[-1][0], hem - 26, 'c'), (r[-1][0] - 6, hem + 6, 'c'), (470, hem + 20), (l[-1][0] + 6, hem + 6, 'c')])
        d.path(band, rib[1], INK, 3.4)
        clipped(d, band, lambda d: d.line("".join("M%d %dL%d %d" % (x, hem - 40, x, hem + 30) for x in range(270, 690, 13)), 1.6, op=0.4))
    if folds:
        for p in ([(lx + 6, 836), (lx + 42, 852), (lx + 92, 842)], [(lx + 10, 872), (lx + 56, 894), (lx + 112, 878)], [(rx - 6, 832), (rx - 36, 848), (rx - 70, 842)]):
            line(d, p, 2.3, 0.36)
    return s


def inner(d, c, hem=1030, pattern=None, placket=False, buttons="#fffaf0"):
    """What shows between the two fronts of an open jacket."""
    t = smooth([(396, 470, 'c'), (426, 506), (468, 518), (512, 506), (545, 470, 'c'), (574, 700), (572, hem, 'c'), (400, hem, 'c'), (392, 700)])
    d.path(t, c[0])
    if pattern:
        clipped(d, t, pattern)
    clipped(d, t, lambda d: d.path(smooth([(380, 500), (438, 540), (460, 720), (456, hem + 10), (380, hem + 10)]), c[1], op=0.55 if pattern else 0.85))
    if placket:
        line(d, [(478, 520), (484, 700), (486, hem - 4)], 2.3, 0.55)
        for y in range(570, hem - 20, 76):
            d.circle(484, y, 5.5, buttons, INK, 2)
    else:
        line(d, [(462, 806), (496, 818), (536, 808)], 2.2, 0.28)
        line(d, [(456, 900), (496, 918), (540, 906)], 2.2, 0.28)


# opening edges (near, far) of an open garment, collarbone to the hem
def edges(kind, hem):
    if kind == "open":
        return [(404, 500), (424, 580), (440, 720), (446, 860), (446, hem)], [(546, 500), (552, 580), (556, 720), (552, 860), (550, hem)]
    if kind == "wide":
        return [(396, 500), (410, 600), (418, 720), (418, 860), (412, hem)], [(548, 500), (562, 600), (568, 720), (570, 860), (576, hem)]
    if kind == "v":
        return [(414, 500), (438, 600), (468, 740), (488, 850), (488, hem)], [(532, 500), (522, 600), (500, 740), (488, 850), (488, hem)]
    if kind == "blazer":
        return [(412, 500), (434, 600), (464, 730), (490, 826), (496, 940), (478, hem)], [(534, 500), (526, 600), (508, 730), (490, 826), (500, 940), (524, hem)]
    if kind == "zip":
        return [(412, 520), (462, 560), (470, 700), (472, 860), (472, hem)], [(530, 520), (478, 560), (472, 700), (472, 860), (472, hem)]
    raise KeyError(kind)


def layer(d, B, c, hem=1100, kind="open", pattern=None, rib=None, grow=0, rim="#fff0c8", sleeveless=False, quilt=False, stitch=None):
    """The two fronts of a jacket, cardigan, coat or vest."""
    L, R = B["L"], B["R"]
    eN, eF = edges(kind, hem)
    y0 = L[1][1]
    out = []
    for side, e, near in ((L, eN, True), (R, eF, False)):
        o = cut(side[1:] if side[0][1] < side[1][1] else side, y0, hem, grow)
        neckp = (side[0][0] - (4 if near else -4), side[0][1] + 2, 'c')
        pts = [neckp] + o[:-1] + [corner(o[-1])] + [corner(e[-1])] + e[:-1][::-1]
        s = smooth(pts)
        d.path(s, c[0])
        if pattern:
            clipped(d, s, pattern)
        c0 = c
        if pattern:
            c, k = over_pattern(c)
        else:
            k = 1
        if near:
            lx = at(L, 850)
            sh = [(smooth([(220, 560), (at(L, 640) + 34, 610), (lx + 38, 760), (lx + 40, 900), (lx + 36, hem + 40), (220, hem + 40)]), c[1], k),
                  (smooth([(e[1][0] - 10, 640), (e[2][0] + 6, 760), (e[3][0] + 10, hem + 20), (e[3][0] - 26, hem + 20), (e[3][0] - 24, 830), (e[1][0] - 22, 690)]), c[1], 0.8 * k)]
            d.shaded(s, "none", sh, sw=4)
        else:
            rx = at(R, 850)
            sh = [(smooth([(e[2][0] - 6, 660), (e[2][0] + 20, 720), (e[3][0] + 26, hem + 20), (e[3][0] - 8, hem + 20)]), c[1], 0.75 * k),
                  (smooth([(rx - 14, 680), (rx + 60, 650), (rx + 60, hem + 40), (rx - 6, hem + 40), (rx - 22, 850)]), c[1], 0.65 * k)]
            d.shaded(s, "none", sh, sw=4)
            lit_side(d, s, rim, 0.55)
        c = c0
        if quilt:
            def q(d, near=near, o=o, e=e):
                for y in range(560, hem, 58):
                    xo, xi = at(L if near else R, y), at(e, y)
                    d.path("M%s %sQ%s %s %s %s" % tuple(f(v) for v in (xo - 6 if near else xo + 6, y, (xo + xi) / 2, y + 13, xi, y + 2)), "none", c[2], 4, 0.9)
                    d.path("M%s %sQ%s %s %s %s" % tuple(f(v) for v in (xo - 6 if near else xo + 6, y + 7, (xo + xi) / 2, y + 20, xi, y + 9)), "none", c[3], 2.4, 0.55)
            clipped(d, s, q)
            d.path(s, "none", INK, 4)
        if stitch:
            q = [(x + (-9 if near else 9), y) for x, y in e]
            d.path(smooth(q, False), "none", stitch, 2.2, 0.85, ' stroke-dasharray="6 5"')
        if rib:
            a, b = o[-1][0], e[-1][0]
            lo, hi = min(a, b), max(a, b)
            band = smooth([(a, hem - 14, 'c'), ((a + b) / 2, hem - 4), (b, hem - 6, 'c'), (b, hem + 40, 'c'), ((a + b) / 2, hem + 44), (a + (7 if near else -7), hem + 32, 'c')])
            d.path(band, rib[0], INK, 3.6)
            clipped(d, band, lambda d, lo=lo, hi=hi: d.line("".join("M%d %dL%d %d" % (x, hem - 24, x, hem + 54) for x in range(int(lo), int(hi) + 8, 12)), 1.6, op=0.45))
        out.append(s)
    lx, rx = at(L, 800), at(R, 800)
    if not quilt:
        for p in ([(lx + 8, 838), (lx + 40, 854), (lx + 80, 844)], [(lx + 12, 874), (lx + 50, 892), (lx + 94, 878)], [(rx - 8, 834), (rx - 32, 848), (rx - 54, 842)]):
            line(d, p, 2.3, 0.36)
    return out


# --------------------------------------------------------------------------- lapels, collars, necklines
def lapels(d, c, kind="notch", lt=None):
    """Turned-back lapels of a blazer or coat, meeting at the top button (490, 826)."""
    lt = lt or c
    if kind == "notch":
        a = [(402, 450), (384, 470), (374, 518), (354, 568, 'c'), (388, 580, 'c'), (374, 612, 'c'), (420, 724), (490, 828, 'c'), (464, 736), (434, 604), (412, 500)]
        b = [(530, 450), (550, 470), (562, 516), (584, 562, 'c'), (556, 576, 'c'), (570, 604, 'c'), (544, 716), (490, 828, 'c'), (508, 736), (526, 604), (534, 500)]
    elif kind == "peak":
        a = [(402, 450), (386, 470), (380, 516), (376, 566, 'c'), (340, 548, 'c'), (356, 612), (414, 730), (490, 828, 'c'), (464, 736), (434, 604), (412, 500)]
        b = [(530, 450), (548, 470), (556, 516), (560, 560, 'c'), (594, 544, 'c'), (582, 610), (548, 722), (490, 828, 'c'), (508, 736), (526, 604), (534, 500)]
    else:     # shawl
        a = [(402, 450), (380, 476), (366, 540), (364, 620), (396, 726), (490, 828, 'c'), (464, 736), (434, 604), (412, 500)]
        b = [(530, 450), (554, 476), (570, 540), (574, 620), (552, 720), (490, 828, 'c'), (508, 736), (526, 604), (534, 500)]
    d.shaded(smooth(a), lt[0], [(smooth([(330, 570), (392, 606), (490, 834), (400, 760)]), lt[1], 0.9)], sw=3.6)
    d.shaded(smooth(b), lt[3] if kind != "shawl" else lt[0], [(smooth([(520, 700), (580, 640), (500, 834)]), lt[0] if kind != "shawl" else lt[1], 0.8)], sw=3.6)


def button_row(d, xs, col="#c9a24a", r=8.5):
    for x, y in xs:
        d.circle(x, y, r, col, INK, 2.6)
        d.circle(x - 2, y - 2, r * 0.3, mix(col, "#ffffff", 0.55))


def band(d, c, hem=1100, kind="v"):
    """Knitted button band round the opening of a cardigan."""
    eN, eF = edges(kind, hem)
    for e, o, col in ((eN, -1, c[2]), (eF, 1, c[1])):
        out = [(x + o * (20 if y < 830 else 21), y + (4 if y < 600 else 0)) for x, y in e]
        d.path(smooth([(e[0][0] + (-4 if o < 0 else -2), 456, 'c')] + e[:-1] + [corner(e[-1])] + [corner(out[-1])] + out[:-1][::-1] + [(e[0][0] + o * 17, 468, 'c')]), col, INK, 3)


def collar_back(d, col, w=0, h=0):
    """The part of any collar that stands behind the neck."""
    d.path(smooth([(388 - w, 484, 'c'), (392 - w, 458 - h), (420, 441 - h), (464, 435 - h), (510, 441 - h), (542 + w, 458 - h), (550 + w, 484, 'c'), (500, 502), (430, 502)]), col, INK, 3.6)


def crew(d, c, w=18):
    """Round ribbed neckband."""
    q = smooth([(398, 474, 'c'), (426, 507), (468, 519), (512, 507), (541, 474, 'c'), (550, 488, 'c'), (520, 507 + w), (468, 520 + w), (418, 507 + w), (389, 488, 'c')])
    d.shaded(q, c[0], [("M380 470L432 500L438 560L380 540Z", c[1])], sw=3.2)
    for i in range(1, 12):
        t = i / 12.0
        x = 396 + 146 * t
        y = 480 + 38 * (1 - (2 * t - 1) ** 2)
        d.line("M%s %sL%s %s" % (f(x), f(y + 2), f(x + (t - 0.5) * 8), f(y + w - 2)), 1.5, op=0.35)


def wide_neck(d, c):
    """Loose, slouchy ribbed neck of an oversized jumper."""
    q = smooth([(388, 462, 'c'), (420, 502), (468, 516), (516, 502), (548, 462, 'c'), (570, 484, 'c'), (534, 528), (468, 546), (402, 528), (366, 484, 'c')])
    d.shaded(q, c[0], [("M360 470L426 500L434 560L360 540Z", c[1])], sw=3.4)
    for i in range(1, 14):
        t = i / 14.0
        x = 384 + 170 * t
        y = 472 + 42 * (1 - (2 * t - 1) ** 2)
        d.line("M%s %sL%s %s" % (f(x), f(y + 4), f(x + (t - 0.5) * 16), f(y + 26)), 1.6, op=0.35)


def turtle(d, c, follow, w=0):
    """Rolled turtleneck; follow() makes it lean with the head."""
    t = smooth(follow([(408 - w, 400, 'c'), (456, 416), (508 + w, 402, 'c'), (514 + w, 450), (532, 486), (468, 514), (400, 486), (406 - w, 450)]))
    d.shaded(t, c[0], [(smooth(follow([(390 - w, 390), (438, 410), (446, 522), (384, 512)])), c[1])], rim=(c[3], 0.6, -5, 0, 6), sw=3.8)
    for x in (424, 442, 460, 478, 496):
        line(d, follow([(x, 424), (x + (x - 460) * 0.05, 458), (x + (x - 460) * 0.1, 498)]), 1.6, 0.5, c[2])
    line(d, follow([(408 - w, 436), (458, 452), (512 + w, 438)]), 2.6, 0.55)


def shirt_collar(d, c, open_=False, w=0):
    """Two pointed collar leaves. Closed: the points meet at the top button. Open: they lie apart."""
    if open_:
        a = [(400 - w, 444), (382 - w, 464), (372 - w, 516, 'c'), (404, 548, 'c'), (430, 512), (418, 486), (408, 462)]
        b = [(531 + w, 446), (549 + w, 466), (560 + w, 514, 'c'), (532, 546, 'c'), (510, 510), (520, 484), (526, 462)]
    else:
        a = [(402 - w, 446), (386 - w, 468), (384 - w, 510), (404, 556, 'c'), (438, 530), (468, 506, 'c'), (436, 490), (414, 468)]
        b = [(530 + w, 448), (546 + w, 470), (548 + w, 510), (534, 554, 'c'), (500, 530), (468, 506, 'c'), (502, 488), (522, 468)]
    d.shaded(smooth(a), c[0], [(poly([(350, 510), (420, 520), (440, 560), (360, 570)]), c[1], 0.9)], sw=3.4)
    d.shaded(smooth(b), c[0], [(poly([(484, 520), (560, 516), (556, 570), (500, 566)]), c[1], 0.55)], sw=3.4)


def peterpan(d, c):
    d.shaded(smooth([(402, 446), (381, 476), (390, 512), (422, 528), (456, 516), (472, 494, 'c'), (438, 484), (414, 466)]), c[0], [("M376 500C410 512 440 512 474 500L462 534L380 534Z", c[1])], sw=3.4)
    d.shaded(smooth([(472, 494, 'c'), (484, 516), (516, 528), (548, 512), (556, 480), (534, 448), (522, 466), (502, 484)]), c[0], [("M474 502C506 514 534 510 560 498L552 534L480 534Z", c[1])], sw=3.4)


def jacket_collar(d, c, w=0, side=0):
    """Turned-down collar of a denim or chore jacket, lying open on the shoulders."""
    a = smooth([(398 - w, 446), (376 - w, 466), (356 - w, 510), (356 - w, 552, 'c'), (398, 566, 'c'), (412, 540), (410, 500), (404, 466)])
    b = smooth([(534 + w, 446), (556 + w, 466), (576 + w, 508), (578 + w, 548, 'c'), (546, 564, 'c'), (536, 538), (538, 500), (535, 466)])
    base = mix(c[0], c[3], 0.45)
    if side <= 0:
        d.shaded(a, base, [(smooth([(340, 500), (372, 536), (416, 548), (420, 590), (340, 590)]), c[0]), (smooth([(394, 450), (404, 500), (404, 580), (424, 580), (424, 450)]), c[1], 0.7)], sw=3.6)
    if side >= 0:
        d.shaded(b, c[3], [(smooth([(530, 520), (560, 536), (590, 520), (600, 580), (530, 580)]), base)], sw=3.6)


def rib_collar(d, c, side=0):
    """Low knitted stand collar of a bomber."""
    for sd, pts, col in ((-1, [(398, 444), (380, 458), (372, 484), (382, 512), (410, 534, 'c'), (428, 512, 'c'), (412, 494), (405, 472), (408, 452)], c[1]),
                     (1, [(530, 444), (550, 458), (562, 484), (555, 512), (541, 534, 'c'), (524, 512, 'c'), (524, 494), (518, 472), (516, 452)], c[0])):
        if side and side != sd:
            continue
        q = smooth(pts)
        d.path(q, col)
        clipped(d, q, lambda d: d.line("M374 470L406 470M374 487L406 482M380 505L411 494M392 519L419 504M519 470L558 470M522 484L562 487M524 497L558 505M525 508L551 519", 1.8, op=0.5))
        d.path(q, "none", INK, 3.6)


def hood_back(d, c):
    d.shaded(smooth([(366, 500, 'c'), (360, 458), (388, 428), (430, 414), (490, 414), (540, 428), (572, 460), (570, 500, 'c'), (500, 516), (430, 516)]), c[1],
             [(smooth([(392, 470), (420, 446), (470, 438), (520, 446), (546, 470), (540, 520), (396, 520)]), c[2], 0.8)], sw=3.8)


def hood_front(d, c, strings="#f4ead7", side=0):
    a = smooth([(374, 446), (354, 474), (358, 516), (398, 552), (452, 572, 'c'), (466, 540, 'c'), (430, 514), (404, 484), (396, 456)])
    b = smooth([(556, 446), (580, 474), (576, 514), (534, 550), (474, 572, 'c'), (466, 540, 'c'), (504, 514), (530, 484), (538, 456)])
    if side <= 0:
        d.shaded(a, c[0], [(smooth([(350, 480), (400, 520), (456, 576), (360, 560)]), c[1])], sw=3.8)
    if side >= 0:
        d.shaded(b, c[0], [(smooth([(470, 550), (540, 520), (560, 560), (476, 580)]), c[1], 0.8), (smooth([(548, 456), (574, 478), (562, 500), (546, 480)]), c[3], 0.7)], sw=3.8)
    if side:
        return
    for p, e in (([(438, 556), (434, 610), (440, 664)], (440, 664)), ([(494, 556), (500, 604), (496, 646)], (496, 646))):
        line(d, p, 6.5)
        line(d, p, 3.4, None, strings)
        d.rect(e[0] - 4, e[1] - 2, 8, 17, "#b9b4ab", INK, 2, rx=2)


def necktie(d, c, end=880, loose=0, stripe=None):
    y = 520 + loose
    blade = smooth([(462, y + 26, 'c'), (478, y + 26, 'c'), (492, y + 160), (500, end - 60), (478, end, 'c'), (450, end - 50), (454, y + 160)])
    d.shaded(blade, c[0], [(smooth([(446, y + 20), (468, y + 20), (468, end), (440, end)]), c[1], 0.8)], sw=3.2)
    if stripe:
        clipped(d, blade, lambda d: [d.line("M440 %dL506 %d" % (q + 22, q - 16), 3.4, col=stripe, op=0.85) for q in range(y + 50, end - 10, 34)])
        d.path(blade, "none", INK, 3.2)
    d.shaded(smooth([(454, y - 8), (470, y - 14), (486, y - 8), (482, y + 24, 'c'), (460, y + 24, 'c')]), c[0], [], sw=3.2)


def bowtie(d, c):
    d.shaded(smooth([(466, 526), (424, 500), (408, 512), (410, 548), (426, 558)]), c[0], [(poly([(400, 532), (466, 530), (430, 570)]), c[1])], sw=3.2)
    d.shaded(smooth([(472, 526), (514, 500), (530, 512), (528, 548), (512, 558)]), c[0], [(poly([(472, 532), (536, 536), (510, 570)]), c[1], 0.7)], sw=3.2)
    d.shaded(smooth([(458, 512), (470, 508), (482, 512), (484, 540), (470, 545), (456, 540)]), c[0], [], sw=3.2)


def neck_scarf(d, c, dots=None, tails=True, side=0):
    """Silk scarf round the neck with a soft knot; side shifts the knot toward the far shoulder."""
    x = 470 + side
    d.shaded(smooth([(392, 456), (380, 486), (412, 520), (468, 536), (524, 520), (552, 486), (540, 456), (506, 496), (468, 506), (428, 496)]), c[0],
             [(smooth([(380, 490), (468, 520), (556, 490), (540, 540), (400, 540)]), c[1])], sw=3.4)
    line(d, [(398, 474), (430, 504), (468, 516)], 2.2, 0.45)
    line(d, [(538, 474), (512, 502), (478, 516)], 2.2, 0.45)
    if tails:
        d.shaded(smooth([(x - 8, 540, 'c'), (x - 28, 592), (x - 42, 650, 'c'), (x - 8, 644), (x + 6, 590)]), c[1], [], sw=3.2)
        d.shaded(smooth([(x + 8, 540, 'c'), (x + 30, 588), (x + 48, 636, 'c'), (x + 20, 640), (x + 2, 588)]), c[0], [], sw=3.2)
    d.shaded(smooth([(x - 18, 512), (x + 2, 506), (x + 20, 514), (x + 20, 538), (x, 548), (x - 20, 538)]), c[0], [], sw=3.4)
    if dots:
        for px, py in ((406, 492), (432, 510), (510, 508), (534, 490), (x - 18, 600), (x - 24, 630), (x + 22, 596), (x + 30, 624), (x, 526)):
            d.circle(px, py, 3.4, dots)


def pussybow(d, c):
    neck_scarf(d, c, tails=False)
    d.shaded(smooth([(470, 530), (420, 506), (394, 526), (404, 566), (456, 552)]), c[0], [(poly([(390, 548), (470, 540), (430, 580)]), c[1])], sw=3.2)
    d.shaded(smooth([(474, 530), (524, 506), (550, 526), (538, 566), (484, 552)]), c[3], [(poly([(480, 548), (550, 546), (520, 580)]), c[0])], sw=3.2)
    d.shaded(smooth([(462, 546, 'c'), (446, 610), (430, 690, 'c'), (464, 678), (474, 610)]), c[1], [], sw=3.2)
    d.shaded(smooth([(480, 546, 'c'), (500, 606), (518, 676, 'c'), (490, 674), (474, 610)]), c[0], [], sw=3.2)
    d.circle(471, 540, 14, c[0], INK, 3.2)


def pearls(d, y=528, drop=40, col="#f8f4ee"):
    for i in range(15):
        t = i / 14.0
        x, yy = 402 + 134 * t, y - 14 + drop * (1 - (2 * t - 1) ** 2)
        d.circle(x, yy, 7, col, INK, 1.8)
        d.circle(x - 2, yy - 2, 2, "#ffffff")


def chain(d, y=690, x=474, col=BRASS):
    p = [(410, 500), (428, 590), (x, y), (520, 590), (532, 500)]
    line(d, p, 4.6, 0.5)
    line(d, p, 2.6, None, col)


def headphones(d, c):
    line(d, [(388, 520), (410, 566), (468, 584), (526, 566), (548, 520)], 13)
    line(d, [(388, 520), (410, 566), (468, 584), (526, 566), (548, 520)], 7.5, None, c[0])
    d.shaded(smooth([(352, 502), (386, 486), (408, 516), (400, 558), (368, 566), (346, 544)]), c[0], [(poly([(340, 536), (410, 536), (400, 580), (350, 580)]), c[1])], sw=3.6)
    d.shaded(smooth([(536, 512), (556, 488), (586, 502), (594, 540), (574, 566), (542, 556)]), c[0], [], sw=3.6)
    d.circle(377, 526, 14, "#f4ead7", INK, 2.4)
    d.circle(566, 527, 13, "#f4ead7", INK, 2.4)


# --------------------------------------------------------------------------- pockets, pins, aprons
def patch_pocket(d, c, x, y, w=76, h=84, flap=False, button=None, stitch=None):
    d.path(smooth([(x, y, 'c'), (x + w, y, 'c'), (x + w - 2, y + h - 12), (x + w / 2.0, y + h), (x + 2, y + h - 12)]), c[0], INK, 3)
    if flap:
        d.path(smooth([(x - 3, y - 4, 'c'), (x + w + 3, y - 4, 'c'), (x + w + 1, y + 18), (x + w / 2.0, y + 30), (x - 1, y + 18)]), c[1], INK, 3)
        if button:
            d.circle(x + w / 2.0, y + 17, 5, button, INK, 2)
    else:
        line(d, [(x + 2, y + 13), (x + w - 2, y + 13)], 2, 0.45)
    if stitch:
        d.path("M%s %sL%s %sL%s %sL%s %s" % tuple(f(v) for v in (x + 7, y + 22, x + 8, y + h - 16, x + w - 8, y + h - 16, x + w - 7, y + 22)), "none", stitch, 1.8, 0.7, ' stroke-dasharray="5 4"')


def welt(d, c, x, y, w=70, square=None):
    """Breast pocket, with a folded handkerchief if square is a colour."""
    if square:
        d.path(poly([(x + 10, y + 4), (x + 18, y - 22), (x + 30, y - 8), (x + 42, y - 26), (x + 54, y - 8), (x + 58, y + 2)]), square, INK, 2.6)
    d.path(poly([(x, y), (x + w, y - 6), (x + w + 1, y + 11), (x + 1, y + 17)]), c[1], INK, 2.8)


def flap(d, c, x, y, w=80, right=False):
    k = -1 if right else 1
    d.path(smooth([(x, y, 'c'), (x + w, y + 8 * k, 'c'), (x + w - 1, y + 28 + 8 * k), (x + w / 2.0, y + 34 + 4 * k), (x - 2, y + 26, 'c')]), c[0], INK, 3)


def apron_bib(d, B, c, top=640, hem=1410, w=92, pocket=True, strap=True, trim=None, waist=900, bib=True):
    """Bib apron: straps up over the shoulders, tied at the waist."""
    L, R = B["L"], B["R"]
    cx = 474
    if strap and bib:
        for p in ([(cx - w + 8, top + 8), (402, 560), (392, 480), (404, 446)], [(cx + w - 6, top + 6), (542, 560), (549, 480), (532, 448)]):
            line(d, p, 21)
            line(d, p, 14, None, c[1])
    lo = [(at(L, waist) + 22, waist), (at(L, 1000) + 26, 1000), (at(L, 1200) + 26, 1200), (at(L, 1400) + 30, hem, 'c')]
    hi = [(at(R, 1400) - 26, hem, 'c'), (at(R, 1200) - 22, 1200), (at(R, 1000) - 22, 1000), (at(R, waist) - 18, waist)]
    if bib:
        pts = [(cx - w, top, 'c'), (cx - w - 4, top + 120), (cx - w - 14, waist - 70)] + lo + hi + [(cx + w + 14, waist - 70), (cx + w + 4, top + 120), (cx + w, top - 4, 'c')]
    else:
        pts = [(at(L, waist) + 10, waist, 'c')] + lo[1:] + hi[:-1] + [(at(R, waist) - 8, waist, 'c'), (470, waist + 14)]
    s = smooth(pts)
    d.shaded(s, c[0], [(smooth([(260, top), (cx - w + 34, top), (cx - w + 26, waist), (at(L, 1200) + 88, 1200), (at(L, 1400) + 84, 1420), (240, 1420)]), c[1]),
                       (smooth([(cx + 10, waist), (cx + 34, 1100), (cx + 42, 1420), (cx + 4, 1420), (cx, 1120)]), c[1], 0.6),
                       (smooth([(cx + w - 24, top), (cx + w + 4, top), (cx + w + 8, waist - 60), (cx + w - 14, waist - 90)]), c[3], 0.7)],
             rim=(c[3], 0.6, -6, 2, 7), sw=4)
    # tie at the waist
    ty = waist
    if bib:
        for p in ([(at(L, ty) + 2, ty - 6), (at(L, ty) + 16, ty), (at(L, ty) + 28, ty + 2)], [(at(R, ty) - 2, ty - 8), (at(R, ty) - 14, ty - 2), (at(R, ty) - 24, ty)]):
            line(d, p, 17)
            line(d, p, 10, None, c[1])
        line(d, [(at(L, ty) + 30, ty), (470, ty + 16), (at(R, ty) - 26, ty)], 2.6, 0.4)
    if trim:
        d.path("M%d %dL%d %d" % (cx - w + 8, top + 11, cx + w - 8, top + 7), "none", trim, 2, 0.8, ' stroke-dasharray="7 5"')
    if pocket:
        y = waist + 84
        q = [(cx - 100, y, 'c'), (cx + 104, y - 4, 'c'), (cx + 104, y + 116), (cx + 80, y + 130), (cx - 78, y + 134), (cx - 102, y + 118)]
        d.shaded(smooth(q), c[0], [(poly([(cx - 110, y), (cx - 60, y), (cx - 60, y + 140), (cx - 110, y + 140)]), c[1])], sw=3.2)
        line(d, [(cx - 98, y + 14), (cx + 102, y + 10)], 2, 0.45)
        line(d, [(cx + 2, y), (cx + 4, y + 132)], 2.6, 0.7)


def badge(d, x, y, col="#c46a5a", w=66, h=32):
    d.rect(x, y, w, h, "#f4ead7", INK, 2.8, rx=5)
    d.rect(x, y, w, 10, col, INK, 2.2, rx=4)
    d.line("M%d %dL%d %d" % (x + 12, y + 21, x + w - 12, y + 21), 2.6, op=0.45)


def lanyard(d, col, x=476, y=770):
    for p in ([(404, 500), (430, 600), (x - 4, y - 14)], [(538, 500), (524, 600), (x + 4, y - 14)]):
        line(d, p, 8)
        line(d, p, 4.6, None, col)
    d.rect(x - 7, y - 22, 14, 20, "#b9b4ab", INK, 2.4, rx=3)
    d.begin(transform="rotate(4 %d %d)" % (x, y))
    d.rect(x - 40, y - 4, 80, 106, "#f6efe1", INK, 3.4, rx=7)
    d.rect(x - 40, y - 4, 80, 24, col, INK, 2.6, rx=6)
    d.rect(x - 28, y + 32, 28, 34, "#cfae8c", INK, 2.2)
    d.circle(x - 14, y + 45, 7, "#7a4a3a")
    d.path("M%d %dC%d %d %d %d %d %dZ" % (x - 26, y + 65, x - 24, y + 52, x - 4, y + 52, x - 2, y + 65), "#7a4a3a")
    d.line("M%d %dL%d %dM%d %dL%d %dM%d %dL%d %d" % (x + 8, y + 40, x + 30, y + 40, x + 8, y + 54, x + 28, y + 54, x - 28, y + 82, x + 28, y + 82), 2.6, op=0.45)
    d.end()


def tape_round_neck(d, col="#e6bc4a"):
    for p, o in (([(396, 452), (384, 520), (392, 640), (396, 770)], -1), ([(538, 452), (552, 520), (548, 620), (544, 720)], 1)):
        line(d, p, 21)
        line(d, p, 15, None, col)
        for t in range(12):
            y = 490 + t * (24 if o < 0 else 20)
            x = 386 + (y - 520) * 0.05 if o < 0 else 551 - (y - 520) * 0.03
            d.line("M%s %dL%s %d" % (f(x - 6), y, f(x + (6 if t % 2 else 1)), y), 1.6, op=0.6)
        ex, ey = p[-1]
        d.rect(ex - 12, ey - 4, 24, 17, "#c9c4bb", INK, 2.8, rx=2)


# --------------------------------------------------------------------------- things that sit on the shoulder, over the arm
def vest_shoulder(c, B, quilt=False, pattern=None, col=None):
    """The strap of a sleeveless layer: drawn over the top of each sleeve so the armhole reads."""
    def over(d, arm):
        near = arm.side < 0
        p = arm.pit_point()
        S = arm.S
        i = min(arm.cap, key=lambda q: abs(q[0] - 470))
        o = arm.side
        sx, sy = S[0] - o * 6, S[1] - arm.w[0] * 0.43
        hole = [(sx, sy + 2, 'c'), (S[0] - o * 20, S[1] - 10), (p[0] * 0.7 + (S[0] - o * 24) * 0.3, S[1] + 40), (p[0], p[1] + 8, 'c')]
        shoulder = [(i[0] - o * 2, i[1] - 1, 'c'), ((i[0] + sx) / 2, (i[1] + sy) / 2 - 1), (sx, sy + 2, 'c')]
        s = smooth(shoulder + hole[1:] + [(p[0] - o * 12, p[1] - 6, 'c'), ((min(i[0], p[0]) - 16) if o > 0 else (max(i[0], p[0]) + 16), S[1] + 20), (i[0] - o * 12, i[1] + 16), (i[0] - o * 2, i[1] + 1, 'c')])
        d.path(s, c[0])

        def deco(d):
            if quilt:
                for y in (502, 560, 618):
                    d.path("M%s %sQ%s %s %s %s" % tuple(f(v) for v in (S[0], y, S[0] - o * 40, y + 10, S[0] - o * 90, y + 4)), "none", c[2], 4, 0.9)
                    d.path("M%s %sQ%s %s %s %s" % tuple(f(v) for v in (S[0], y + 7, S[0] - o * 40, y + 17, S[0] - o * 90, y + 11)), "none", c[3], 2.4, 0.5)
            if near:
                d.path(smooth([(S[0] - 10, 480), (S[0] + 40, 500), (S[0] + 34, 640), (S[0], 660)]), c[1], op=0.55)
        clipped(d, s, deco)
        line(d, shoulder, 4)
        line(d, hole, 4)
    return over


def over_all(*fns):
    """Several "over" steps of an arm, one after the other."""
    return lambda d, arm: [fn(d, arm) for fn in fns if fn]


def collar_over(draw):
    """Lay the collar back over the top of each sleeve: draw(d, side), side -1 near, 1 far."""
    return lambda d, arm: draw(d, arm.side)


def shawl(c):
    """Knitted shawl over the shoulders and the tops of the arms."""
    def over(d, arm):
        o = arm.side
        S, E, u, n = arm.S, arm.E, arm.u1, arm.n1
        a = arm.w[0]
        out = 1 if n[0] * o > 0 else -1
        L = 0.56 * math.hypot(E[0] - S[0], E[1] - S[1])
        end = (S[0] + u[0] * L, S[1] + u[1] * L)
        w = a * 0.62
        i = min(arm.cap, key=lambda q: abs(q[0] - 470))
        e1 = (end[0] + n[0] * out * w, end[1] + n[1] * out * w)
        e2 = (end[0] - n[0] * out * w * 1.05, end[1] - n[1] * out * w * 1.05 + 12)
        pts = [(i[0] - o * 26, i[1] - 24, 'c'), (S[0] - o * a * 0.02, S[1] - a * 0.54), (S[0] + o * a * 0.48, S[1] - a * 0.3), (S[0] + n[0] * out * a * 0.62 + u[0] * 40, S[1] + n[1] * out * a * 0.62 + u[1] * 40),
               (e1[0], e1[1], 'c'), (end[0], end[1] + 14), (e2[0], e2[1], 'c'), (i[0] - o * 34, S[1] + 60, 'c')]
        s = smooth(pts)
        fr = ""
        for k in range(9):
            t = k / 8.0
            x, y = e1[0] + (e2[0] - e1[0]) * t, e1[1] + (e2[1] - e1[1]) * t + 14 * (1 - (2 * t - 1) ** 2)
            fr += "M%s %sl%s %s" % (f(x), f(y), f(u[0] * 26), f(26))
        d.path(fr, "none", INK, 5.5)
        d.path(fr, "none", c[1], 3)
        d.path(s, c[0])

        def deco(d):
            k = ""
            for yy in range(int(S[1]) - 60, int(end[1]) + 40, 24):
                for xx in range(int(min(p[0] for p in pts)) - 10, int(max(p[0] for p in pts)) + 20, 20):
                    k += "M%d %dl6 8l6 -8" % (xx, yy)
            d.path(k, "none", c[2], 2, 0.45)
            if o < 0:
                d.path(smooth([(S[0] - 90, S[1] - 30), (S[0] - 14, S[1] - 10), (S[0] - 20, end[1] + 30), (S[0] - 110, end[1] + 30)]), c[1], op=0.7)
            else:
                d.path(smooth([(S[0] - 20, S[1] - 54), (S[0] + 34, S[1] - 40), (S[0] + 40, S[1] + 4), (S[0] + 8, S[1] - 14)]), c[3], op=0.8)
        clipped(d, s, deco)
        d.path(smooth(pts[:-1], False), "none", INK, 4)
    return over


def shawl_front(d, c):
    """The two ends of the shawl crossing low on the chest."""
    a = smooth([(396, 452), (360, 476), (320, 520), (320, 620), (352, 700), (420, 744), (486, 760, 'c'), (478, 690), (440, 620), (416, 540)])
    b = smooth([(534, 452), (566, 476), (610, 520), (612, 620), (584, 700), (530, 744), (470, 772, 'c'), (478, 690), (512, 620), (532, 540)])
    for s, k in ((b, 1), (a, 0)):
        d.shaded(s, c[0], [(smooth([(330, 640), (440, 690), (490, 770), (380, 760)]) if not k else smooth([(540, 640), (610, 600), (590, 720), (480, 780), (500, 700)]), c[1], 0.8)], sw=4, rim=(c[3], 0.6, -5, 3, 7))
        clipped(d, s, lambda d: d.path("".join("M%d %dl6 8l6 -8" % (x, y) for y in range(470, 780, 24) for x in range(320, 620, 20)), "none", c[2], 2, 0.42))
        d.path(s, "none", INK, 4)
    d.circle(480, 752, 15, BRASS, INK, 3)
    d.circle(480, 752, 7, "#7aa0a8", INK, 2)


# --------------------------------------------------------------------------- things people hold
# Drawn upright: (0, 0) is where the hand closes round it (grip) or the tip of finger and thumb (pinch).
def held_by_handle(cup, x, y):
    """A cup whose handle sits at the pinch point: finger and thumb go through the handle."""
    def draw(d):
        d.begin(transform="translate(%d %d) scale(1.12)" % (x, y))
        cup(d)
        d.end()
    return draw


def mug(col="#f4ead7", band_=None, steam=True):
    def draw(d):
        c = pal(col)
        d.path("M46 -26C84 -34 86 30 44 26", "none", INK, 17)
        d.path("M46 -26C84 -34 86 30 44 26", "none", c[0], 9.5)
        d.shaded(smooth([(-46, -52, 'c'), (48, -52, 'c'), (46, 30), (32, 50), (-30, 50), (-44, 30)]), c[0], [(poly([(-60, -60), (-22, -60), (-20, 60), (-60, 60)]), c[1])], sw=3.6)
        if band_:
            d.rect(-46, -30, 93, 9, band_)
        d.path(smooth([(-46, -52, 'c'), (-20, -44), (20, -44), (48, -52, 'c'), (20, -60), (-20, -60)]), "#6a4630", INK, 3)
        if steam:
            d.line("M-14 -72C-24 -86 -4 -94 -14 -110M14 -72C4 -86 24 -94 14 -110", 3, col="#ffffff", op=0.7)
    return draw


def teacup(col="#fbf4ea", deco="#b0584a"):
    def draw(d):
        c = pal(col)
        d.path("M40 -34C74 -40 72 4 34 0", "none", INK, 13)
        d.path("M40 -34C74 -40 72 4 34 0", "none", c[0], 7)
        d.shaded(smooth([(-48, -50, 'c'), (50, -50, 'c'), (44, -8), (22, 26), (-18, 26), (-42, -8)]), c[0], [(poly([(-60, -60), (-24, -60), (-12, 40), (-60, 40)]), c[1])], sw=3.4)
        d.path("M-46 -36C-20 -28 24 -28 48 -36", "none", deco, 5)
        d.circle(4, -10, 7, deco)
        d.circle(-10, -8, 4.5, "#6f8a6c")
        d.circle(18, -10, 4.5, "#6f8a6c")
        d.path(smooth([(-48, -50, 'c'), (-20, -43), (22, -43), (50, -50, 'c'), (22, -57), (-20, -57)]), "#fffdf6", INK, 2.8)
    return draw


def paper_cup(sleeve="#8a5a3b"):
    def draw(d):
        d.shaded(poly([(-36, -76), (38, -76), (28, 62), (-26, 62)]), "#f6efe2", [(poly([(-50, -80), (-14, -80), (-12, 70), (-50, 70)]), "#ddd0b8")], sw=3.6)
        d.shaded(poly([(-34, -38), (35, -38), (30, 26), (-29, 26)]), sleeve, [(poly([(-50, -40), (-14, -40), (-12, 30), (-50, 30)]), mix(sleeve, "#1e1216", 0.3))], sw=2.8)
        d.rect(-42, -92, 86, 18, "#3b3a40", INK, 3.4, rx=6)
    return draw


def gavel(d):
    d.rect(-8, -92, 17, 190, "#8a5a34", INK, 3.4, rx=7)
    d.shaded("M-62 -138H64V-86H-62Z", "#a8703f", [(poly([(-70, -112), (70, -112), (70, -80), (-70, -80)]), "#7c4c28")], sw=3.8)
    d.rect(-50, -140, 12, 56, BRASS, INK, 2.8)
    d.rect(40, -140, 12, 56, BRASS, INK, 2.8)


def duster(d):
    d.rect(-7, -60, 14, 170, "#8a5a3b", INK, 3.2, rx=6)
    d.rect(-13, -76, 26, 28, "#c9a24a", INK, 3, rx=4)
    P = [(-26, -100, 28, "#b0584a"), (26, -98, 27, "#9a4a3e"), (-34, -138, 28, "#c46a5a"), (34, -136, 27, "#c9a24a"), (0, -118, 32, "#d0835e"), (-14, -170, 28, "#e0a36e"), (18, -168, 27, "#c46a5a")]
    for x, y, r, c in P:
        d.circle(x, y, r + 2.4, INK)
    for x, y, r, c in P:
        d.circle(x, y, r, c)
        d.path("M%s %sQ%s %s %s %s" % tuple(f(v) for v in (x - r * .6, y, x - r * .1, y - r * .8, x + r * .55, y - r * .35)), "none", "#f6d2a8", 3, 0.7)


def wrench(d):
    d.rect(-10, -80, 20, 170, "#9aa0a6", INK, 3.4, rx=7)
    d.line("M-3 -66L-3 70", 3, col="#d8dce0", op=0.8)
    d.path(smooth([(-14, -78), (-34, -104), (-30, -138), (-12, -148, 'c'), (-12, -114, 'c'), (12, -114, 'c'), (12, -148, 'c'), (30, -138), (34, -104), (14, -78)]), "#9aa0a6", INK, 3.6)


def lens(rim_="#c9a24a", handle="#5a3524"):
    def draw(d):
        d.rect(-9, -56, 18, 150, handle, INK, 3.4, rx=8)
        d.rect(-11, -72, 22, 22, "#c9a24a", INK, 3, rx=3)
        d.circle(0, -122, 52, rim_, INK, 3.6)
        g = d.lingrad([(0, "#eef6f3", 0.95), (1, "#8fb7b5", 0.95)], 1, 0, 0, 1)
        d.circle(0, -122, 41, g, INK, 2.8)
        d.path("M14 -150C26 -144 32 -132 31 -118", "none", "#ffffff", 5.5, 0.9)
    return draw


def brush(tip="#c0494a"):
    def draw(d):
        d.rect(-6, -70, 12, 190, "#c99a5a", INK, 3, rx=5)
        d.rect(-9, -100, 18, 34, "#b9b4ab", INK, 3, rx=2)
        d.path(smooth([(-9, -100, 'c'), (-14, -124), (0, -158, 'c'), (13, -124), (9, -100, 'c')]), "#6a4a30", INK, 3)
        d.path(smooth([(-11, -126, 'c'), (0, -158, 'c'), (11, -126, 'c'), (0, -120)]), tip)
    return draw


def drop_watch(face="#fdf8ea"):
    """Pocket watch hanging from its chain."""
    def draw(d):
        d.path("M0 -6C2 20 -4 34 0 56", "none", INK, 6)
        d.path("M0 -6C2 20 -4 34 0 56", "none", BRASS, 3.4, None, ' stroke-dasharray="4 3"')
        d.circle(0, 62, 9, "none", INK, 7)
        d.circle(0, 62, 9, "none", BRASS, 3.6)
        d.circle(0, 110, 41, BRASS, INK, 3.6)
        d.circle(0, 110, 31, face, INK, 2.6)
        for k in range(12):
            a = k * math.pi / 6
            d.line("M%s %sL%s %s" % tuple(f(v) for v in (25 * math.cos(a), 110 + 25 * math.sin(a), 28 * math.cos(a), 110 + 28 * math.sin(a))), 2)
        d.line("M0 110L0 91M0 110L13 117", 3)
    return draw


def drop_keys(fob="#c0494a"):
    def draw(d):
        d.circle(0, 20, 20, "none", INK, 7.5)
        d.circle(0, 20, 20, "none", "#c9c4bb", 3.8)
        for ang, l in ((24, 1), (-6, 1.08)):
            d.begin(transform="translate(0 36) rotate(%d)" % ang)
            d.circle(0, 14, 15, "#d9b45a" if ang > 0 else "#b9bcc0", INK, 3.2)
            d.circle(0, 11, 4.5, "#3b2a20")
            d.path("M-5 28H6V%dH14V%dH6V%dH14V%dH-5Z" % (66 * l, 74 * l, 80 * l, 88 * l), "#d9b45a" if ang > 0 else "#b9bcc0", INK, 3)
            d.end()
        d.begin(transform="translate(-8 34) rotate(34)")
        d.path("M0 0L0 22", "none", INK, 5)
        d.rect(-16, 20, 32, 54, fob, INK, 3.4, rx=9)
        d.circle(0, 34, 4.5, "#f4ead7", INK, 1.8)
        d.end()
    return draw


def pencil(col="#e0b43a"):
    def draw(d):
        d.begin(transform="rotate(28)")
        d.rect(-7, -92, 14, 124, col, INK, 3)
        d.line("M-1 -88L-1 28", 2.4, col="#fff0c0", op=0.8)
        d.path("M-7 -92L0 -116L7 -92Z", "#f0d6a8", INK, 3)
        d.path("M-2.6 -107L0 -116L2.6 -107Z", INK, INK, 1.5)
        d.rect(-7, 32, 14, 10, "#c9c4bb", INK, 2.6)
        d.rect(-7, 42, 14, 14, "#e08a8a", INK, 2.8, rx=4)
        d.end()
    return draw


def photo(d):
    """An old snapshot held by its lower corner."""
    d.begin(transform="translate(0 0) rotate(-10)")
    d.rect(-40, -104, 96, 116, "#fbf6ea", INK, 3.4, rx=3)
    d.rect(-30, -94, 76, 82, "#c9b08c", INK, 2.4)
    d.circle(-4, -58, 11, "#6a4a38")
    d.circle(22, -54, 10, "#7a5a46")
    d.path("M-24 -13C-22 -40 14 -42 14 -13Z", "#5a4030")
    d.path("M6 -13C8 -36 38 -38 40 -13Z", "#8a6a54")
    d.end()


def swatch(col, dots="#f4ead7", pattern=None):
    """A square of cloth hanging from finger and thumb."""
    def draw(d):
        c = pal(col)
        s = smooth([(-6, -12, 'c'), (10, -10, 'c'), (26, 40), (54, 104), (60, 128, 'c'), (28, 120), (0, 136), (-26, 120), (-56, 132, 'c'), (-50, 96), (-22, 40)])
        d.shaded(s, c[0], [(smooth([(-4, -8), (-6, 60), (-20, 140), (-64, 140), (-40, 60)]), c[1]), (smooth([(8, 20), (22, 80), (20, 130), (8, 130)]), c[1], 0.7)], sw=3.4)
        clipped(d, s, lambda d: d.path("".join("M%d %dh.5" % (x + (j % 2) * 11, y) for j, y in enumerate(range(16, 130, 20)) for x in range(-54, 60, 22)), "none", dots, 6))
        line(d, [(0, 0), (-4, 60), (-18, 116)], 2.2, 0.5)
        line(d, [(4, 0), (14, 60), (24, 112)], 2.2, 0.5)
    return draw


def brass_tape(d):
    """A round pocket tape measure with a little of the tape pulled out."""
    d.path("M4 34L4 118", "none", INK, 18)
    d.path("M4 34L4 118", "none", "#f0d878", 11.5)
    for y in range(66, 116, 9):
        d.line("M0 %dL%d %d" % (y, 7 if y % 2 else 4, y), 1.8, op=0.7)
    d.rect(-7, 114, 22, 9, "#c9c4bb", INK, 2.6)
    d.circle(0, 22, 36, BRASS, INK, 3.6)
    d.circle(0, 22, 25, "#e8cc7c", INK, 2.4)
    d.circle(0, 22, 6, "#8a6a2a", INK, 2)


def robot(d):
    """A wind-up tin robot."""
    d.rect(-6, -108, 12, 14, "#c9a24a", INK, 2.8)
    d.rect(-24, -96, 48, 38, "#5f9aa0", INK, 3.4, rx=5)
    d.circle(-10, -78, 6.5, "#f6e08a", INK, 2.4)
    d.circle(11, -78, 6.5, "#f6e08a", INK, 2.4)
    d.shaded("M-36 -56H36V20H-36Z", "#c0494a", [("M-40 -56H-14V22H-40Z", "#96343a")], sw=3.6)
    d.rect(-20, -44, 40, 26, "#f4ead7", INK, 2.6, rx=3)
    d.line("M-12 -26L-12 -36M0 -26L0 -38M12 -26L12 -32", 4, col="#5f9aa0")
    d.rect(-52, -50, 15, 46, "#5f9aa0", INK, 3, rx=6)
    d.rect(37, -50, 15, 46, "#5f9aa0", INK, 3, rx=6)
    d.rect(-28, 20, 20, 40, "#5f9aa0", INK, 3.2, rx=3)
    d.rect(8, 20, 20, 40, "#5f9aa0", INK, 3.2, rx=3)


# flat things held against the body (pose "clip"): local box -95..95 x -150..130
def clipboard(col="#a87a4e", clip="#b9b4ab"):
    def draw(d):
        c = pal(col)
        d.shaded("M-96 -138H96V136H-96Z", c[0], [("M-100 -140H-70V140H-100Z", c[1])], sw=3.8)
        d.rect(-82, -118, 164, 240, "#f6efe1", INK, 2.6)
        d.line("".join("M-66 %dL%d %d" % (y, 62 - (i % 3) * 22, y) for i, y in enumerate(range(-72, 110, 26))), 2.8, op=0.4)
        d.rect(-34, -152, 68, 32, clip, INK, 3.4, rx=6)
        d.circle(0, -146, 6, "#f4ead7", INK, 2.2)
    return draw


def book(col="#7a2f2c", gold="#d9b45a"):
    def draw(d):
        c = pal(col)
        d.shaded("M-86 -120H88V122H-86Z", c[0], [("M-90 -122H-58V126H-90Z", c[2]), ("M-58 -122H-20V126H-58Z", c[1], 0.7)], sw=3.8)
        d.line("M-58 -118L-58 120", 2.8, op=0.7)
        d.path("M-38 -96H66V98H-38Z", "none", gold, 3)
        d.path(smooth([(14, -40), (32, -14), (14, 14), (-4, -14)]), "none", gold, 3)
        d.line("M-12 -66L42 -66M-6 50L34 50M0 64L28 64", 3.4, col=gold)
    return draw


def paperback(d):
    d.begin(transform="scale(0.8)")
    d.shaded("M-80 -118H82V120H-80Z", "#e0a64a", [("M-84 -120H-60V124H-84Z", "#a8742a")], sw=4)
    d.rect(-52, -98, 118, 40, "#f4ead7", INK, 2.8)
    d.line("M-38 -84L50 -84M-28 -70L40 -70", 4.4, op=0.6)
    d.circle(8, 20, 44, "#2f6f73", INK, 3)
    d.path("M8 -14L22 44L8 34L-6 44Z", "#f4ead7", INK, 2.6)
    d.end()


def tote(d):
    d.path("M-46 -92C-44 -250 34 -250 46 -92", "none", INK, 14)
    d.path("M-46 -92C-44 -250 34 -250 46 -92", "none", "#d8c49a", 8)
    d.shaded(poly([(-86, -96), (88, -96), (98, 120), (-94, 120)]), "#ecdcb8", [(poly([(-96, -100), (-44, -100), (-46, 126), (-100, 126)]), "#d0bb90")], sw=3.8)
