"""The December finds, part 2: jewelry, clothing, art and trinkets (docs/DECISIONS.md 2026-12-22)."""
from lib import *

GOLD = "#d9b356"
GOLD_D = "#a07e2e"
GOLD_L = "#f4dc92"
SIL = "#ccd2d6"
SIL_D = "#8b959c"
NIGHT = "#27355c"
NIGHT_D = "#182244"
BR = "#c9a24a"
BR_D = "#8f6f28"


def star(x, y, r, r2=None, n=5, a0=-90):
    r2 = r * 0.42 if r2 is None else r2
    pts = []
    for i in range(n * 2):
        a = math.radians(a0 + i * 180.0 / n)
        rr = r2 if i % 2 else r
        pts.append((x + rr * math.cos(a), y + rr * math.sin(a)))
    return poly(pts)


def gem(d, x, y, r, col, sw=5):
    """A round-cut stone: facets, table, glint."""
    def ex(dd):
        for i in range(8):
            a = math.radians(i * 45 + 22)
            dd.line("M%s L%s" % (P(x + r * 0.5 * math.cos(a), y + r * 0.5 * math.sin(a)), P(x + r * math.cos(a), y + r * math.sin(a))), max(1.2, r * 0.07), lt(col, 0.5), 0.8)
        dd.fill(ell(x, y, r * 0.52), lt(col, 0.22))
        dd.fill(ell(x - r * 0.3, y - r * 0.34, r * 0.24, r * 0.15), "#ffffff", 0.85)
    d.part(ell(x, y, r), col, auto=(-r * 0.12, -r * 0.14), extra=ex, sw=sw, mat=None)


# --- Nightjar Evening Suite: midnight enamel, silver and moonstones ------------------------------
@item("nightjar_moon_brooch")
def moon_brooch(d):
    d.shadow(256, 444, 150, 20)
    # crescent: outer arc and inner arc
    outer = arc_pts(246, 256, 168, 168, 58, 302, 24)
    inner = arc_pts(306, 256, 128, 128, 292, 68, 24)
    cres = smooth([outer[0] + ('c',)] + outer[1:-1] + [outer[-1] + ('c',)] + inner[1:-1])
    d.part(cres, SIL, mat="silver", auto=(7, 6), shade_col=SIL_D)
    o2 = arc_pts(246, 256, 150, 150, 74, 286, 24)
    i2 = arc_pts(298, 256, 138, 138, 276, 84, 24)
    def en(dd):
        for x, y, r in ((126, 190, 9), (108, 262, 12), (134, 336, 9), (188, 142, 6), (184, 382, 6), (142, 228, 4), (138, 296, 4)):
            dd.fill(star(x, y, r), GOLD_L)
        dd.fill(smooth([(108, 200), (150, 140), (190, 116), (160, 160), (128, 220)]), "#ffffff", 0.22)
    d.part(smooth([o2[0] + ('c',)] + o2[1:-1] + [o2[-1] + ('c',)] + i2[1:-1]), NIGHT, extra=en, sw=6, mat=None, auto=(5, 5), shade_col=NIGHT_D)
    # the nightjar in flight across the horns, a moonstone hung below
    bird = smooth([(172, 262, 'c'), (222, 236), (262, 244), (300, 176), (352, 128, 'c'), (338, 206), (316, 252), (374, 236), (430, 244, 'c'), (376, 276), (322, 292), (276, 300), (236, 288)])
    d.part(bird, SIL, mat="silver", auto=(3, 5), shade_col=SIL_D, sw=8, extra=lambda dd: [
        dd.line(smooth([(276, 250), (310, 208), (344, 150)], closed=False), 3, SIL_D), dd.line(smooth([(292, 256), (322, 222), (338, 190)], closed=False), 3, SIL_D),
        dd.line(smooth([(330, 264), (372, 254), (412, 248)], closed=False), 3, SIL_D)])
    gem(d, 208, 258, 7, "#c94a4a", 3)
    d.line("M300 300 V330", 5, SIL_D)
    gem(d, 300, 352, 23, "#b9cfe6")


@item("nightjar_star_hairpin")
def star_hairpin(d):
    d.shadow(256, 446, 150, 18)
    d.raw('<g transform="rotate(28 256 256)">')
    for x in (238, 274):
        d.part(poly([(x - 6, 214), (x + 6, 214), (x + 3, 478), (x, 490), (x - 3, 478)]), SIL, sw=6, mat=None, auto=(3, 0), shade_col=SIL_D)
    d.part(star(256, 140, 122, 52), SIL, mat="silver", auto=(5, 5), shade_col=SIL_D)
    d.part(star(256, 140, 96, 42), NIGHT, sw=5, mat=None, extra=lambda dd: [dd.line("M256 140 L%s" % P(256 + 90 * math.cos(math.radians(-90 + i * 72)), 140 + 90 * math.sin(math.radians(-90 + i * 72))), 3, "#5a70a8") for i in range(5)])
    for i in range(5):
        a = math.radians(-90 + i * 72)
        d.part(ell(256 + 118 * math.cos(a), 140 + 118 * math.sin(a), 9), "#f4f1ea", sw=4, mat=None)
    gem(d, 256, 140, 27, "#b9cfe6")
    d.raw("</g>")


@item("nightjar_comet_earrings")
def comet_earrings(d):
    d.shadow(256, 450, 170, 18)
    for flip in (False, True):
        cx, s = 156, 1
        if flip:
            d.raw('<g transform="translate(512 0) scale(-1 1)">')
        d.line(smooth([(cx, 112), (cx - 4 * s, 64), (cx + 22 * s, 52), (cx + 30 * s, 84)], closed=False), 5.5, INK)
        d.line(smooth([(cx, 112), (cx - 4 * s, 64), (cx + 22 * s, 52), (cx + 30 * s, 84)], closed=False), 2.6, SIL)
        d.part(ell(cx, 120, 10), SIL, sw=5, mat=None)
        # comet: three tails streaming up from the head, enamel between silver ribs
        tail = smooth([(cx - 40, 330), (cx - 34 - 4 * s, 236), (cx - 30 * s, 146, 'c'), (cx - 4 * s, 212, 'c'), (cx + 6 * s, 134, 'c'), (cx + 20 * s, 214, 'c'), (cx + 44 * s, 172, 'c'), (cx + 40, 270), (cx + 40, 330)])
        def tx(dd, cx=cx, s=s):
            for k, c in ((-26, "#5a70a8"), (0, GOLD), (24, "#5a70a8")):
                dd.line(smooth([(cx + k * 0.8, 320), (cx + k * s * 0.8, 240), (cx + k * s * 0.9 + 2, 170)], closed=False), 5, c, 0.95)
        d.part(tail, NIGHT, extra=tx, sw=8, mat=None, auto=(4, 0), shade_col=NIGHT_D)
        d.part(ell(cx, 344, 52), SIL, mat="silver", auto=(5, 5), shade_col=SIL_D)
        for i in range(12):
            a = math.radians(i * 30)
            d.fill(ell(cx + 43 * math.cos(a), 344 + 43 * math.sin(a), 4.5), "#ffffff", 0.85)
        gem(d, cx, 344, 32, "#b9cfe6")
        if flip:
            d.raw("</g>")


@item("nightjar_sun_locket")
def sun_locket(d):
    d.shadow(256, 456, 130, 18)
    ch = [(110 + 292 * k / 24.0, 122 - 92 * ((k - 12) / 12.0) ** 2) for k in range(25)]
    d.line(smooth(ch[::3], closed=False), 9, INK)
    d.line(smooth(ch[::3], closed=False), 5, SIL)
    d.dash(smooth(ch[::3], closed=False), 2, SIL_D, "2 9")
    # rays
    rays = []
    for i in range(32):
        a = math.radians(-90 + i * 11.25)
        r = 168 if i % 4 == 0 else (150 if i % 2 == 0 else 118)
        rays.append((256 + r * math.cos(a), 292 + r * math.sin(a)))
    d.part(ell(256, 124, 18), GOLD, sw=6, mat=None)
    d.part(poly(rays), GOLD, mat="gold", auto=(6, 6), shade_col=GOLD_D)
    d.part(ell(256, 292, 112), NIGHT, sw=8, mat=None, auto=(7, 7), shade_col=NIGHT_D, extra=lambda dd: [dd.fill(star(256 + 92 * math.cos(math.radians(a)), 292 + 92 * math.sin(math.radians(a)), 8), GOLD_L) for a in range(0, 360, 30)])
    # sleepy sun face
    def face(dd):
        for sx in (-1, 1):
            dd.line(smooth([(256 + sx * 14, 282), (256 + sx * 28, 292), (256 + sx * 42, 282)], closed=False), 4.5, "#7a5a1e")
            dd.line(smooth([(256 + sx * 12, 262), (256 + sx * 28, 254), (256 + sx * 44, 262)], closed=False), 3.4, "#7a5a1e", 0.8)
            dd.fill(ell(256 + sx * 42, 308, 10, 7), "#e08a5a", 0.6)
        dd.line(smooth([(256, 280), (249, 306), (260, 310)], closed=False), 3.6, "#7a5a1e")
        dd.line(smooth([(236, 326), (256, 336), (276, 326)], closed=False), 4.5, "#7a5a1e")
    d.part(ell(256, 292, 74), GOLD, extra=face, mat="gold", auto=(6, 6), shade_col=GOLD_D, sw=8)
    # hinge and thumb catch: it opens
    d.part(rrect(132, 276, 16, 32, 4), GOLD_D, sw=5, mat=None)
    d.part(ell(372, 292, 9), GOLD_L, sw=5, mat=None)


def ring_band(d, cx, cy, r, col, cold, w=26):
    ring = ell(cx, cy, r, r) + " " + ell(cx, cy, r - w, r - w)
    d.raw('<path d="%s" fill="%s" fill-rule="evenodd" stroke="%s" stroke-width="7"/>' % (ring, col, INK))
    d.line(smooth(arc_pts(cx, cy, r - 7, r - 7, 10, 110, 10), closed=False), 8, cold, 0.9)
    d.line(smooth(arc_pts(cx, cy, r - w + 7, r - w + 7, 190, 290, 10), closed=False), 6, cold, 0.7)
    d.line(smooth(arc_pts(cx, cy, r - 9, r - 9, 150, 215, 8), closed=False), 6, "#fffbe8", 0.75)


@item("poison_ring")
def poison_ring(d):
    d.shadow(256, 456, 130, 18)
    ring_band(d, 256, 330, 118, GOLD, GOLD_D)
    # the box bezel with its lid thrown back, a pinch of something in the well
    d.part(smooth([(170, 206, 'c'), (180, 244), (222, 258), (290, 258), (332, 244), (342, 206, 'c')]), GOLD, mat="gold", auto=(5, 5), shade_col=GOLD_D)
    d.part(ell(256, 204, 88, 26), GOLD, sw=8, mat=None, extra=lambda dd: [dd.fill(ell(256, 208, 74, 19), "#2a1810"), dd.fill(ell(262, 214, 48, 9), "#9ac85a"), dd.fill(ell(250, 211, 22, 4), "#d2f0a0")])
    d.part(rrect(334, 184, 18, 24, 4), GOLD_D, sw=5, mat=None)
    d.raw('<g transform="rotate(24 348 190)">')
    d.part(ell(348, 104, 36, 84), GOLD, mat="gold", sw=8, auto=(4, 4), shade_col=GOLD_D)
    def st(dd):
        dd.fill(poly([(332, 60), (350, 36), (366, 60), (366, 146), (350, 172), (332, 146)]), "#d25a6a", 0.8)
        dd.line("M328 60 L350 78 L370 60 M328 148 L350 130 L370 148 M350 78 V130", 2.4, "#f0a0a8", 0.9)
        dd.fill(ell(340, 66, 6, 14), "#ffffff", 0.7)
    d.part(ell(350, 104, 24, 68), "#a02c44", sw=5, mat=None, extra=st)
    d.raw("</g>")


@item("mood_ring")
def mood_ring(d):
    d.shadow(256, 456, 130, 18)
    ring_band(d, 256, 316, 134, SIL, SIL_D, 28)
    d.part(ell(256, 168, 118, 76), SIL, mat="silver", auto=(6, 6), shade_col=SIL_D)
    def st(dd):
        dd.fill(ell(256, 168, 98, 60), "#2f5f9a")
        dd.fill(smooth([(150, 180), (190, 140), (250, 150), (300, 120), (370, 140), (370, 100), (150, 100)]), "#3f9a7a")
        dd.fill(smooth([(150, 150), (200, 116), (270, 122), (340, 96), (330, 80), (150, 80)]), "#c9b23e", 0.9)
        dd.fill(smooth([(180, 210), (240, 186), (300, 200), (360, 176), (380, 240), (170, 240)]), "#5a3f86")
        dd.fill(ell(216, 140, 34, 13), "#ffffff", 0.7)
        dd.fill(ell(300, 206, 20, 6), "#ffffff", 0.25)
    d.part(ell(256, 168, 98, 60), "#2f5f9a", extra=st, sw=7, mat=None)


@item("scarab_brooch")
def scarab_brooch(d):
    G, GD, GL = "#2f8a6a", "#1c5a48", "#7fd2a8"
    d.shadow(256, 456, 190, 18)
    # spread wings behind, enamel cells in gold wire
    for sx in (-1, 1):
        w = smooth([(256 + sx * 30, 236), (256 + sx * 110, 150), (256 + sx * 206, 126, 'c'), (256 + sx * 214, 196), (256 + sx * 168, 270), (256 + sx * 60, 304)])
        def cells(dd, sx=sx):
            for k, c in enumerate(("#4a9ac0", "#e08a4a", "#4a9ac0", "#c94a4a")):
                a0 = math.radians(-52 + k * 21)
                a1 = math.radians(-52 + (k + 1) * 21)
                dd.fill(poly([(256 + sx * 40, 268), (256 + sx * (40 + 240 * math.cos(a0)), 268 + 240 * math.sin(a0)), (256 + sx * (40 + 240 * math.cos(a1)), 268 + 240 * math.sin(a1))]), c)
                dd.line("M%s L%s" % (P(256 + sx * 40, 268), P(256 + sx * (40 + 240 * math.cos(a1)), 268 + 240 * math.sin(a1))), 4, GOLD)
            for r in (90, 140):
                dd.line(smooth([(256 + sx * (40 + r * math.cos(math.radians(a))), 268 + r * math.sin(math.radians(a))) for a in range(-60, 50, 15)], closed=False), 3.4, GOLD)
        d.part(w, "#4a9ac0", extra=cells, mat=None)
    # legs
    for sx in (-1, 1):
        for pts in ([(256 + sx * 60, 340), (256 + sx * 108, 352), (256 + sx * 128, 396)], [(256 + sx * 50, 386), (256 + sx * 84, 412), (256 + sx * 82, 446)], [(256 + sx * 44, 176), (256 + sx * 72, 142), (256 + sx * 56, 108)]):
            d.line(smooth(pts, closed=False), 14, INK)
            d.line(smooth(pts, closed=False), 7, GOLD)
    d.part(smooth([(210, 188), (222, 146), (256, 130), (290, 146), (302, 188)]), G, mat=None, auto=(5, 4), shade_col=GD)
    gem(d, 256, 100, 24, "#d25a3a")
    d.part(smooth([(182, 236), (194, 190), (256, 172), (318, 190), (330, 236), (256, 250)]), G, mat=None, auto=(5, 5), shade_col=GD, extra=lambda dd: dd.fill(ell(222, 204, 22, 8), "#ffffff", 0.5))
    def shell_(dd):
        for sx in (-1, 1):
            for k in range(3):
                dd.line(smooth([(256 + sx * (20 + k * 22), 250), (256 + sx * (24 + k * 24), 330), (256 + sx * (12 + k * 16), 410)], closed=False), 3, GD, 0.9)
        dd.fill(smooth([(196, 270), (214, 260), (212, 330), (200, 350), (188, 310)]), GL, 0.7)
        dd.line("M256 240 V430", 6, GOLD)
    d.part(smooth([(178, 252, 'c'), (256, 240), (334, 252, 'c'), (342, 320), (314, 396), (256, 428), (198, 396), (170, 320)]), G, mat=None, auto=(8, 6), shade_col=GD, extra=shell_)


@item("dice_cufflinks")
def dice_cufflinks(d):
    d.shadow(256, 430, 190, 22)
    def die(cx, cy, top, left, right):
        # bar and toggle behind
        d.line("M%s L%s" % (P(cx + 20, cy + 40), P(cx + 84, cy + 104)), 18, INK)
        d.line("M%s L%s" % (P(cx + 20, cy + 40), P(cx + 84, cy + 104)), 10, GOLD)
        d.raw('<g transform="rotate(45 %s %s)">' % (f(cx + 90), f(cy + 110)))
        d.part(rrect(cx + 78, cy + 68, 24, 84, 11), GOLD, sw=7, mat=None, auto=(5, 0), shade_col=GOLD_D)
        d.raw("</g>")
        w, h = 92, 46
        A, B, C, D = (cx, cy - 92), (cx + w, cy - 92 + h), (cx, cy), (cx - w, cy - 92 + h)
        H = 100
        IV = "#f6efdc"
        d.part(poly([D, C, (cx, cy + H), (cx - w, cy - h + H)]), dk(IV, 0.1), sw=8, mat=None)
        d.part(poly([C, B, (cx + w, cy - h + H), (cx, cy + H)]), dk(IV, 0.24), sw=8, mat=None)
        d.part(poly([A, B, C, D]), IV, sw=8, mat=None)
        def pips(n, o, u, v):
            L = {1: [(.5, .5)], 2: [(.25, .25), (.75, .75)], 3: [(.22, .22), (.5, .5), (.78, .78)], 4: [(.25, .25), (.75, .25), (.25, .75), (.75, .75)],
                 5: [(.25, .25), (.75, .25), (.5, .5), (.25, .75), (.75, .75)], 6: [(.27, .2), (.27, .5), (.27, .8), (.73, .2), (.73, .5), (.73, .8)]}[n]
            for a, b in L:
                x, y = o[0] + u[0] * a + v[0] * b, o[1] + u[1] * a + v[1] * b
                k = 10
                ux, uy = u[0] / 100.0 * k, u[1] / 100.0 * k
                vx, vy = v[0] / 100.0 * k, v[1] / 100.0 * k
                pts = [(x + ux * math.cos(t * math.pi / 4) + vx * math.sin(t * math.pi / 4), y + uy * math.cos(t * math.pi / 4) + vy * math.sin(t * math.pi / 4)) for t in range(8)]
                d.fill(smooth(pts), "#b8342c" if n == 1 else INK)
        pips(top, D, (w, -h), (w, h))
        pips(left, D, (w, h), (0, H))
        pips(right, C, (w, -h), (0, H))
        # gilt mount round the foot
        d.line("M%s L%s L%s" % (P(cx - w, cy - h + H), P(cx, cy + H), P(cx + w, cy - h + H)), 9, GOLD)
    die(146, 256, 3, 5, 1)
    die(338, 226, 4, 2, 6)


@item("peacock_hatpin")
def peacock_hatpin(d):
    d.shadow(256, 456, 170, 16)
    d.raw('<g transform="rotate(38 256 256)">')
    d.part(poly([(251, 190), (261, 190), (259, 500), (256, 522), (253, 500)]), SIL, sw=5, mat=None, auto=(3, 0), shade_col=SIL_D)
    d.part(rrect(238, 176, 36, 26, 6), GOLD, sw=6, mat=None, auto=(5, 0), shade_col=GOLD_D)
    eye = smooth([(256, 180, 'c'), (184, 126), (172, 56), (212, 4), (256, -14, 'c'), (300, 4), (340, 56), (328, 126)])
    def ex(dd):
        for i in range(17):
            a = math.radians(-172 + i * 10.2)
            dd.line("M256 150 L%s" % P(256 + 130 * math.cos(a), 104 + 130 * math.sin(a)), 3, "#8fd08a", 0.8)
        dd.fill(ell(256, 72, 54, 62), GOLD)
        dd.fill(ell(256, 78, 42, 48), "#2f9aa8")
        dd.fill(smooth([(256, 60), (280, 50), (286, 84), (256, 116), (226, 84), (232, 50)]), "#22306a")
        dd.fill(ell(238, 58, 12, 8), "#ffffff", 0.6)
    d.part(eye, "#3f8a5a", extra=ex, mat=None, auto=(5, 4), shade_col="#25603c")
    d.raw("</g>")


@item("enamel_bangle")
def enamel_bangle(d):
    T, TD = "#2f7f83", "#1d5559"
    d.shadow(256, 402, 200, 34)
    # a wide bangle lying flat: far inside wall, then the near outside wall
    d.part(ell(256, 262, 204, 96), GOLD, mat=None)
    d.part(ell(256, 260, 190, 84), GOLD_D, mat=None, sw=7, extra=lambda dd: [dd.fill(ell(256, 306, 200, 86), "#6e5118", 0.55), dd.fill(ell(180, 196, 60, 8), GOLD_L, 0.6)])
    front = "M52 262 A204 96 0 0 0 460 262 L460 316 A204 96 0 0 1 52 316 Z"
    def ex(dd):
        for i in range(9):
            t = math.radians(168 - i * 19.5)
            x, y = 256 + 204 * math.cos(t), 289 + 96 * math.sin(t)
            k = 0.45 + 0.55 * math.sin(t)
            for j in range(5):
                a = math.radians(j * 72 - 90)
                dd.fill(ell(x + 9 * k * math.cos(a), y + 9 * math.sin(a), 6.5 * k, 6.5), "#f1ead8")
            dd.fill(ell(x, y, 4.5 * k, 4.5), "#e8b84a")
            t2 = t - math.radians(9.7)
            dd.fill(ell(256 + 204 * math.cos(t2), 289 + 96 * math.sin(t2), 6 * k + 1, 4), "#7fc0a0")
        dd.line("M52 270 A204 96 0 0 0 460 270", 7, GOLD)
        dd.line("M52 310 A204 96 0 0 0 460 310", 7, GOLD)
        dd.fill(poly([(120, 300), (150, 310), (150, 400), (120, 400)]), "#ffffff", 0.3)
    d.part(front, T, extra=ex, mat=None, shade=[rrect(390, 250, 90, 160)], shade_col=TD)


# --- clothing ---------------------------------------------------------------------------------
def hatbox(d, w, h, col, trim):
    """Dovecote Millinery's round boxes: candy stripes, a cream lid with a cord, a dove on the label."""
    x0 = 256 - w / 2.0
    ry = w * 0.13
    top = 446 - h - ry
    cream = "#f4ead2"
    d.shadow(256, 446, w * 0.62, 20)
    body = "M%s V%s A%s %s 0 0 0 %s V%s Z" % (P(x0 + 6, top + 20), f(446 - ry), f(w / 2.0 - 6), f(ry), P(x0 + w - 6, 446 - ry), f(top + 20))
    def ex(dd):
        n = 9
        for i in range(n):
            a0, a1 = math.pi * i / n, math.pi * (i + 0.5) / n
            xa, xb = 256 - w / 2.0 * math.cos(a0), 256 - w / 2.0 * math.cos(a1)
            dd.fill(poly([(xa, top), (xb, top), (xb, 460), (xa, 460)]), cream)
        dd.fill(rrect(x0 + w * 0.8, top, w * 0.3, 400), "#2a1810", 0.2)
        dd.fill(rrect(x0 + w * 0.1, top, w * 0.05, 400), "#ffffff", 0.3)
    d.part(body, col, extra=ex, mat=None)
    ly = top + 20 + (h) * 0.56
    lw = w * 0.21
    d.part(ell(256, ly + ry * 0.5, lw, lw * 0.62), cream, sw=6, mat=None, extra=lambda dd: [
        dd.line(ell(256, ly + ry * 0.5, lw * 0.86, lw * 0.5), 2.4, trim),
        dd.fill(ell(256, ly + ry * 0.5 + lw * 0.18, lw * 0.6, lw * 0.13), trim),
        dd.fill(smooth([(256 - lw * 0.33, ly + ry * 0.5 + lw * 0.16, 'c'), (256 - lw * 0.3, ly + ry * 0.5 - lw * 0.2), (256, ly + ry * 0.5 - lw * 0.33), (256 + lw * 0.3, ly + ry * 0.5 - lw * 0.2), (256 + lw * 0.33, ly + ry * 0.5 + lw * 0.16, 'c')]), trim),
        dd.line("M%s H%s" % (P(256 - lw * 0.31, ly + ry * 0.5 + lw * 0.05), f(256 + lw * 0.31)), 3, col)])
    lid = "M%s V%s A%s %s 0 0 0 %s V%s Z" % (P(x0 - 6, top), f(top + 30), f(w / 2.0 + 6), f(ry), P(x0 + w + 6, top + 30), f(top))
    d.part(lid, cream, mat=None, shade=[rrect(x0 + w * 0.8, top - 10, w * 0.3, 120)], extra=lambda dd: dd.line("M%s A%s %s 0 0 0 %s" % (P(x0 - 6, top + 24), f(w / 2.0 + 6), f(ry), P(x0 + w + 6, top + 24)), 6, trim))
    d.part(ell(256, top, w / 2.0 + 6, ry), lt(cream, 0.3), mat=None, extra=lambda dd: dd.line(ell(256, top, w / 2.0 - 8, ry * 0.82), 3, trim, 0.7))
    # silk cord handle lying across the lid
    c = smooth([(256 - w * 0.36, top + 2), (256 - w * 0.12, top - ry * 0.55), (256 + w * 0.12, top + ry * 0.35), (256 + w * 0.36, top)], closed=False)
    d.line(c, 11, INK)
    d.line(c, 6, trim)


@item("dovecote_hatbox_large")
def hatbox_large(d):
    hatbox(d, 384, 190, "#c9788a", "#7a3f56")


@item("dovecote_hatbox_medium")
def hatbox_medium(d):
    hatbox(d, 314, 154, "#7fa59a", "#2f5f5a")


@item("dovecote_hatbox_small")
def hatbox_small(d):
    hatbox(d, 250, 122, "#d9a94e", "#8a5a24")


@item("ringmaster_tailcoat")
def ringmaster_tailcoat(d):
    R, RD, RL = "#b5302c", "#7a1c1c", "#d65a4c"
    d.shadow(256, 474, 170, 12)
    for sx in (-1, 1):
        sl = smooth([(256 + sx * 92, 78, 'c'), (256 + sx * 150, 98), (256 + sx * 190, 190), (256 + sx * 200, 330, 'c'), (256 + sx * 142, 338, 'c'), (256 + sx * 124, 210), (256 + sx * 100, 160, 'c')])
        d.part(sl, R if sx < 0 else dk(R, 0.12), mat="fabric", auto=(6, 4), shade_col=RD)
        d.part(poly([(256 + sx * 138, 306), (256 + sx * 202, 298), (256 + sx * 204, 342), (256 + sx * 142, 348)]), "#24202a", sw=7, mat=None, extra=lambda dd, sx=sx: dd.line("M%s L%s" % (P(256 + sx * 138, 314), P(256 + sx * 204, 306)), 5, GOLD))
    # tails behind, swallow-cut
    for sx in (-1, 1):
        d.part(smooth([(256 - sx * 4, 270, 'c'), (256 + sx * 98, 270, 'c'), (256 + sx * 92, 350), (256 + sx * 70, 430), (256 + sx * 52, 470, 'c'), (256 + sx * 22, 462, 'c'), (256 + sx * 3, 340, 'c')]), dk(R, 0.14), mat="fabric", auto=(5, 0), shade_col=RD,
               extra=lambda dd, sx=sx: dd.line(smooth([(256 + sx * 90, 280), (256 + sx * 84, 350), (256 + sx * 62, 430), (256 + sx * 46, 468)], closed=False), 4, GOLD))
    # cream waistcoat glimpsed inside, then the fronts
    d.part(poly([(206, 84), (306, 84), (300, 296), (256, 320), (212, 296)]), "#f1e6cb", sw=6, mat=None, extra=lambda dd: [dd.line("M256 150 V310", 3, "#b8a478")] + [dd.fill(ell(264, y, 5), GOLD_D) for y in (180, 214, 248, 282)])
    for sx in (-1, 1):
        fr = smooth([(256 + sx * 40, 66, 'c'), (256 + sx * 100, 76, 'c'), (256 + sx * 112, 180), (256 + sx * 100, 296, 'c'), (256 + sx * 30, 304, 'c'), (256 + sx * 20, 240), (256 + sx * 62, 130)])
        def braid(dd, sx=sx):
            for k in range(4):
                y = 186 + k * 28
                dd.line(smooth([(256 + sx * 34, y), (256 + sx * 66, y - 5), (256 + sx * 96, y)], closed=False), 6, GOLD)
                dd.fill(ell(256 + sx * 96, y, 7), GOLD_L)
                dd.fill(ell(256 + sx * 38, y, 6), GOLD_L)
        d.part(fr, R if sx < 0 else dk(R, 0.08), extra=braid, mat="fabric", auto=(5, 4), shade_col=RD)
        # black satin lapels edged in gold
        d.part(poly([(256 + sx * 40, 66), (256 + sx * 84, 72), (256 + sx * 76, 128), (256 + sx * 94, 138), (256 + sx * 30, 214), (256 + sx * 44, 130)]), "#24202a", sw=6, mat=None, extra=lambda dd, sx=sx: dd.line("M%s L%s L%s" % (P(256 + sx * 82, 74), P(256 + sx * 74, 128), P(256 + sx * 92, 138)), 4, GOLD))
        # epaulettes with fringe
        d.dash("M%s L%s" % (P(256 + sx * 96, 116), P(256 + sx * 152, 134)), 20, GOLD_D, "2 8")
        d.part(ell(256 + sx * 118, 94, 42, 17), GOLD, sw=7, mat=None, auto=(0, 5), shade_col=GOLD_D)


@item("bowling_shirt")
def bowling_shirt(d):
    T, TD = "#5fa8a0", "#3a7871"
    CR = "#f4ead2"
    d.shadow(256, 456, 190, 16)
    for sx in (-1, 1):
        d.part(poly([(256 + sx * 96, 92), (256 + sx * 160, 116), (256 + sx * 226, 226), (256 + sx * 160, 262), (256 + sx * 112, 200)]), CR, mat="fabric",
               extra=lambda dd, sx=sx: dd.line("M%s L%s" % (P(256 + sx * 218, 214), P(256 + sx * 150, 250)), 5, "#c8473a"))
    body = poly([(160, 88), (218, 72), (256, 112), (294, 72), (352, 88), (366, 200), (366, 440), (146, 440), (146, 200)])
    def ex(dd):
        dd.fill(rrect(140, 60, 46, 400), CR)
        dd.fill(rrect(326, 60, 46, 400), CR)
        dd.line("M186 70 V446 M326 70 V446", 4, "#c8473a")
        dd.fill(rrect(256, 100, 120, 350), "#1a3a3a", 0.12)
        # chest pocket with 'Earl' stitched in chain stitch
        dd.fill(rrect(272, 188, 52, 56, 5), TD, 0.5)
        dd.line(rrect(272, 188, 52, 56, 5), 2.6, TD)
        dd.line("M212 190 h-16 v14 h12 M196 204 v14 h18", 0.1, T)
        nm = "M208 176 q-14 -6 -14 6 q0 8 10 8 q-13 0 -13 11 q0 12 19 5 M226 192 q-12 -4 -12 8 q0 11 11 6 M226 190 v18 M234 208 v-17 q4 -4 9 -1 M249 172 v36"
        dd.line(nm, 4.6, "#c8473a")
        # crossed pins below
        for sx in (-1, 1):
            dd.raw('<g transform="rotate(%d 222 330)">' % (sx * 24))
            dd.fill(smooth([(222, 286), (230, 296), (227, 316), (236, 346), (230, 372, 'c'), (214, 372, 'c'), (208, 346), (217, 316), (214, 296)]), CR)
            dd.line("M216 312 H228", 4, "#c8473a")
            dd.raw("</g>")
        dd.fill(ell(222, 376, 20), "#24303f")
        for x, y in ((217, 370), (226, 369), (222, 378)):
            dd.fill(ell(x, y, 2.6), CR)
    d.part(body, T, extra=ex, mat="fabric", shade_col=TD)
    d.line("M256 112 V440", 4)
    for y in (160, 226, 292, 358, 418):
        d.part(ell(264, y, 7), CR, sw=4, mat=None)
    # notched camp collar
    for sx in (-1, 1):
        d.part(poly([(256 + sx * 38, 72), (256, 112), (256 + sx * 26, 156), (256 + sx * 78, 122), (256 + sx * 66, 80)]), CR, sw=7, mat=None)


@item("flying_helmet")
def flying_helmet(d):
    L, LD, LL = "#8a5630", "#5e3619", "#b98350"
    d.shadow(256, 456, 150, 18)
    # chin straps
    for sx in (-1, 1):
        d.part(smooth([(256 + sx * 86, 372, 'c'), (256 + sx * 74, 420), (256 + sx * 34, 446), (256 + sx * 26, 430), (256 + sx * 56, 404), (256 + sx * 58, 366, 'c')]), LD, sw=7)
    d.part(rrect(238, 426, 36, 26, 5), BR, sw=6, mat=None, extra=lambda dd: dd.fill(rrect(247, 433, 18, 12, 2), LD))
    # sheepskin lining round the face opening
    helm = smooth([(256, 52), (150, 78), (98, 170), (98, 280), (120, 368), (166, 392), (192, 360), (188, 296), (256, 280), (324, 296), (320, 360), (346, 392), (392, 368), (414, 280), (414, 170), (362, 78)])
    def ex(dd):
        for sx in (-1, 1):
            dd.line(smooth([(256 + sx * 26, 54), (256 + sx * 40, 130), (256 + sx * 40, 200)], closed=False), 3.4, LD, 0.9)
            dd.dash(smooth([(256 + sx * 34, 56), (256 + sx * 48, 130), (256 + sx * 48, 200)], closed=False), 2.4, LL, "7 7", 0.9)
        dd.fill(ell(180, 110, 40, 18), LL, 0.6)
    d.part(helm, L, extra=ex, mat="leather", auto=(8, 6), shade_col=LD)
    fl = []
    for i in range(22):
        t = i / 21.0
        a = math.radians(178 + 184 * t)
        fl.append((256 + 76 * math.cos(a), 306 + 40 * math.sin(a)))
    for x, y in [(180, 360), (180, 340), (180, 322)] + fl + [(332, 322), (332, 340), (332, 360)]:
        d.fill(ell(x, y, 12), "#e2d3b2")
        d.fill(ell(x - 2, y - 3, 8), "#f4ead2")
    # ear cups
    for sx in (-1, 1):
        d.part(ell(256 + sx * 128, 296, 32, 42), LD, sw=7, mat="leather")
        d.part(ell(256 + sx * 128, 296, 17, 23), L, sw=5, mat=None, extra=lambda dd, sx=sx: [dd.fill(ell(256 + sx * 128 + o, 296 + p, 2.6), INK) for o, p in ((0, 0), (-7, -7), (7, -7), (-7, 7), (7, 7))])
    # goggles pushed up on the brow
    d.part(smooth([(98, 176), (130, 150), (256, 142), (382, 150), (414, 176), (414, 206), (382, 200), (256, 196), (130, 200), (98, 206)]), "#4a3a2e", sw=7, mat=None)
    for sx in (-1, 1):
        g = smooth([(256 + sx * 14, 158), (256 + sx * 60, 130), (256 + sx * 116, 144), (256 + sx * 118, 196), (256 + sx * 70, 226), (256 + sx * 20, 206)])
        d.part(g, BR, sw=8, mat="brass", auto=(4, 4), shade_col=BR_D)
        g2_ = smooth([(256 + sx * 28, 166), (256 + sx * 62, 146), (256 + sx * 102, 156), (256 + sx * 104, 190), (256 + sx * 68, 210), (256 + sx * 32, 198)])
        d.part(g2_, "#9fc3c8", sw=5, mat=None, extra=lambda dd, sx=sx: dd.fill(poly([(256 + sx * 66 - 30, 220), (256 + sx * 66 - 8, 220), (256 + sx * 66 + 24, 130), (256 + sx * 66 + 2, 130)]), "#ffffff", 0.5))
    d.part(rrect(244, 166, 24, 20, 6), BR_D, sw=5, mat=None)


@item("dragon_jacket")
def dragon_jacket(d):
    K, KD = "#28304e", "#181d34"
    G = "#d9a441"
    d.shadow(256, 456, 200, 16)
    for sx in (-1, 1):
        sl = smooth([(256 + sx * 86, 80, 'c'), (256 + sx * 150, 100), (256 + sx * 204, 210), (256 + sx * 224, 372, 'c'), (256 + sx * 158, 392, 'c'), (256 + sx * 128, 240)])
        d.part(sl, G if sx < 0 else dk(G, 0.12), mat="fabric", auto=(7, 4), shade_col=dk(G, 0.3), light=[smooth([(256 + sx * 140, 130), (256 + sx * 176, 230), (256 + sx * 190, 340), (256 + sx * 164, 240)])], light_col=lt(G, 0.45))
        d.part(poly([(256 + sx * 156, 372), (256 + sx * 224, 352), (256 + sx * 228, 388), (256 + sx * 162, 410)]), "#c8473a", sw=7, mat=None, extra=lambda dd, sx=sx: dd.line("M%s L%s" % (P(256 + sx * 158, 390), P(256 + sx * 228, 370)), 5, "#f4ead2"))
    body = smooth([(166, 78, 'c'), (220, 62, 'c'), (256, 74), (292, 62, 'c'), (346, 78, 'c'), (374, 180), (378, 400, 'c'), (134, 400, 'c'), (138, 180)])
    def ex(dd):
        # satin sheen
        dd.fill(smooth([(160, 100), (186, 100), (176, 390), (146, 390)]), "#5a6a9a", 0.5)
        # the dragon, coiled across the back in gold and red thread
        coil = [(186, 338), (152, 280), (196, 234), (262, 262), (322, 306), (352, 258), (320, 204), (262, 196), (216, 176), (222, 136)]
        w = [4, 9, 13, 16, 17, 16, 15, 14, 12, 9]
        L, R = [], []
        for i, (x, y) in enumerate(coil):
            a, b = coil[max(0, i - 1)], coil[min(len(coil) - 1, i + 1)]
            ln = math.hypot(b[0] - a[0], b[1] - a[1])
            nx, ny = -(b[1] - a[1]) / ln, (b[0] - a[0]) / ln
            L.append((x + nx * w[i], y + ny * w[i]))
            R.append((x - nx * w[i], y - ny * w[i]))
            if 0 < i < 9:
                s = 1
                dd.fill(poly([(x + nx * w[i] * s - 9, y + ny * w[i] * s), (x + nx * (w[i] + 13) * s, y + ny * (w[i] + 13) * s), (x + nx * w[i] * s + 9, y + ny * w[i] * s)]), "#c8473a")
        dd.fill(smooth(L + R[::-1]), "#e8b84a")
        dd.dash(smooth(coil[1:-1], closed=False), 8, "#c98a2a", "1 13", 0.95)
        # claws
        for x, y, s in ((206, 272, -1), (318, 330, 1), (346, 214, 1)):
            for k in range(3):
                dd.line("M%s l%s %s" % (P(x, y), f(s * (6 + k * 8)), f(20 - k * 7)), 4.5, "#e8b84a")
        # head: open jaws, horn, whiskers, eye, chasing a pearl
        dd.fill(smooth([(204, 150), (212, 118), (244, 104), (274, 112), (304, 122, 'c'), (276, 134), (296, 146, 'c'), (262, 152), (232, 160)]), "#e8b84a")
        dd.line(smooth([(228, 112), (214, 96), (196, 94)], closed=False), 5.5, "#c8473a")
        dd.line(smooth([(292, 122), (312, 108), (326, 116)], closed=False), 3, "#f4ead2")
        dd.line(smooth([(286, 146), (306, 160), (322, 152)], closed=False), 3, "#f4ead2")
        dd.fill(ell(246, 120, 5), "#f4ead2")
        dd.fill(ell(247, 120, 2.6), INK)
        dd.fill(ell(338, 140, 12), "#f4ead2")
        dd.fill(ell(334, 136, 4), "#ffffff")
        # little cloud scrolls
        for x, y in ((176, 366), (300, 368), (160, 200)):
            dd.line(smooth([(x - 20, y), (x - 8, y - 11), (x + 4, y), (x + 14, y - 9), (x + 24, y)], closed=False), 4, "#7fb2c4")
    d.part(body, K, extra=ex, mat=None, auto=(8, 0), shade_col=KD)
    d.part(rrect(132, 392, 248, 34, 9), "#c8473a", sw=8, mat=None, extra=lambda dd: [dd.fill(rrect(130, 404, 252, 8), "#f4ead2"), dd.line("".join("M%s 394 V424" % f(x) for x in range(146, 378, 13)), 2, "#7a2a20", 0.5)])
    d.part(smooth([(210, 74, 'c'), (216, 48), (256, 42), (296, 48), (302, 74, 'c'), (256, 88)]), "#c8473a", sw=8, mat=None, extra=lambda dd: dd.line(smooth([(212, 64), (256, 74), (300, 64)], closed=False), 5, "#f4ead2"))


# --- art ----------------------------------------------------------------------------------------
def season_print(d, sky, tree, ground, extra, frame="#3a2a20"):
    """Four Seasons on Main Street: one corner, four woodblock impressions. Same keyblock, new colours."""
    d.shadow(256, 470, 160, 14)
    KEY = "#24303f"
    d.part(rrect(92, 36, 328, 428, 4), frame, mat="wood", auto=(-6, -6), shade_col=dk(frame, 0.3))
    d.part(rrect(112, 56, 288, 388), "#f3e9d2", sw=5, mat=None)
    pic = rrect(136, 78, 240, 316)
    def ex(dd):
        # bokashi sky: a graded band at the top
        dd.fill(rrect(136, 78, 240, 200), dd.grad([(0, dk(sky, 0.35)), (0.5, sky), (1, lt(sky, 0.5))]))
        # distant falls and bluff
        dd.fill(poly([(136, 226), (180, 196), (214, 206), (250, 232), (136, 250)]), lt(KEY, 0.45))
        dd.fill(rrect(186, 203, 11, 44), "#f3e9d2")
        # shops on the right, the corner store with its awning
        dd.fill(poly([(252, 178), (376, 142), (376, 338), (252, 316)]), "#b8705a")
        dd.fill(poly([(252, 178), (376, 142), (376, 154), (252, 188)]), "#7a4636")
        for x, y in ((272, 200), (306, 192), (342, 184)):
            dd.fill(poly([(x, y), (x + 18, y - 5), (x + 18, y + 27), (x, y + 30)]), "#f0d890")
            dd.line(poly([(x, y), (x + 18, y - 5), (x + 18, y + 27), (x, y + 30)]), 2, KEY)
        dd.fill(poly([(246, 252), (376, 240), (376, 262), (240, 270)]), "#2f6f73")
        for k in range(5):
            dd.fill(poly([(256 + k * 26, 251 - k * 2.4), (268 + k * 26, 250 - k * 2.4), (264 + k * 26, 268 - k * 1.4), (250 + k * 26, 269 - k * 1.4)]), "#f3e9d2")
        dd.fill(poly([(270, 276), (364, 268), (364, 324), (270, 314)]), KEY, 0.75)
        dd.fill(poly([(278, 284), (312, 281), (312, 312), (278, 308)]), "#f0d890")
        # street
        dd.fill(poly([(136, 262), (252, 262), (252, 312), (376, 334), (376, 400), (136, 400)]), ground)
        dd.line("M136 262 L250 262 M252 312 L376 335", 2.6, KEY, 0.8)
        # lamp post
        dd.line("M236 346 V232", 5, KEY)
        dd.fill(rrect(227, 214, 18, 22, 4), "#f0d890")
        dd.line(rrect(227, 214, 18, 22, 4), 2.4, KEY)
        # the elm: trunk, limbs
        dd.fill(smooth([(160, 380, 'c'), (168, 300), (164, 230), (172, 180), (182, 180), (180, 236), (188, 304), (194, 380, 'c')]), "#4a3428")
        dd.line(smooth([(174, 230), (156, 196), (146, 160)], closed=False), 7, "#4a3428")
        dd.line(smooth([(178, 214), (202, 176), (228, 156)], closed=False), 7, "#4a3428")
        dd.line(smooth([(176, 186), (178, 150), (188, 120)], closed=False), 6, "#4a3428")
        tree(dd)
        extra(dd)
    d.part(pic, sky, extra=ex, sw=4.5, mat=None)
    # margin: pencil title, red seal, edition
    d.line(smooth([(142, 420), (156, 414), (170, 421), (186, 414), (204, 420)], closed=False), 2.6, "#6a5a4a", 0.8)
    d.line("M286 420 h18 M310 412 l-6 14 M314 420 h16", 2.4, "#6a5a4a", 0.8)
    d.fill(rrect(350, 404, 24, 26, 3), "#b8342c")
    d.line("M356 411 h12 M362 411 v13 M356 424 h12", 2.6, "#f3e9d2")


def canopy(dd, cols, seed, n=26, r=(9, 17), spread=(74, 56)):
    rng = random.Random(seed)
    for i in range(n):
        a = rng.uniform(0, 6.28)
        q = math.sqrt(rng.random())
        dd.fill(blob(rng, 184 + spread[0] * q * math.cos(a), 146 + spread[1] * q * math.sin(a), rng.uniform(*r)), cols[i % len(cols)])


def fall_dots(dd, cols, seed, n, y0, y1, r=4):
    rng = random.Random(seed)
    for i in range(n):
        dd.fill(ell(rng.uniform(140, 372), rng.uniform(y0, y1), r, r * 0.65), cols[i % len(cols)])


@item("main_street_spring")
def main_street_spring(d):
    def ex(dd):
        fall_dots(dd, ["#f3b8c4", "#fbe0e4"], 3, 26, 240, 392)
        # someone under a green umbrella
        dd.fill(smooth([(286, 340, 'c'), (292, 318), (312, 308), (332, 318), (338, 340, 'c'), (312, 334)]), "#4f8a5a")
        dd.fill(smooth([(302, 338), (322, 338), (328, 384, 'c'), (296, 384, 'c')]), "#24303f")
    season_print(d, "#a9cfd4", lambda dd: canopy(dd, ["#f3b8c4", "#e893a8", "#fbe0e4"], 11), "#cfc29a", ex)


@item("main_street_summer")
def main_street_summer(d):
    def ex(dd):
        dd.fill(ell(326, 112, 20), "#e85b3a")
        # a dog asleep in the tree's shade
        dd.fill(ell(214, 382, 74, 12), "#24303f", 0.3)
        dd.fill(smooth([(204, 378), (212, 362), (246, 360), (262, 368), (276, 366), (280, 376), (262, 382)]), "#8a5a34")
        dd.line(smooth([(206, 374), (196, 368), (194, 358)], closed=False), 4.5, "#8a5a34")
    season_print(d, "#7fc0cf", lambda dd: canopy(dd, ["#4f8a4b", "#3a6e40", "#7aa856"], 12, 34, (12, 20)), "#e0c882", ex)


@item("main_street_fall")
def main_street_fall(d):
    def ex(dd):
        fall_dots(dd, ["#d9782e", "#b8432a", "#e8a83a"], 5, 40, 300, 392, 5)
        # a bicycle against the lamp post
        for x in (258, 304):
            dd.line(ell(x, 366, 18), 3.4, "#24303f")
        dd.line("M258 366 L274 340 L296 340 L304 366 M274 340 L284 366 L296 340 M270 334 H280 M296 340 L294 330 H304", 3.4, "#b8342c")
    season_print(d, "#e6c48a", lambda dd: canopy(dd, ["#d9782e", "#b8432a", "#e8a83a"], 13, 28), "#c9a878", ex)


@item("main_street_winter")
def main_street_winter(d):
    def ex(dd):
        # snow on every ledge, footprints going one way, flakes over the lot
        dd.fill(poly([(252, 176), (376, 140), (376, 149), (252, 185)]), "#ffffff")
        dd.fill(smooth([(242, 252), (300, 243), (376, 236), (376, 245), (300, 252), (244, 262)]), "#ffffff")
        dd.fill(ell(236, 212, 12, 4), "#ffffff")
        for k in range(7):
            dd.fill(ell(214 + k * 15 + (4 if k % 2 else -4), 386 - k * 7, 4, 2.4), "#8fa8bc")
        for p in ([(146, 160), (152, 178)], [(204, 170), (224, 154)], [(180, 132), (187, 118)]):
            dd.line("M%s L%s" % (P(*p[0]), P(*p[1])), 4, "#ffffff")
        fall_dots(dd, ["#ffffff"], 9, 60, 84, 390, 3)
    season_print(d, "#8fa8bc", lambda dd: dd.line("M146 160 l-10 -18 M146 160 l8 -22 M228 156 l22 -8 M214 164 l6 -24 M188 120 l-10 -20 M188 122 l14 -16", 4, "#4a3428"), "#eef2f2", ex)


@item("ship_in_bottle")
def ship_in_bottle(d):
    GL = "#bfe0d8"
    d.shadow(256, 432, 214, 20)
    # cradle
    for x in (142, 322):
        d.part(smooth([(x - 26, 430, 'c'), (x - 22, 384), (x - 34, 352, 'c'), (x + 34, 352, 'c'), (x + 22, 384), (x + 26, 430, 'c')]), "#7a4a2c", mat="wood", sw=8)
    d.part(rrect(120, 398, 226, 16, 5), "#7a4a2c", mat="wood", sw=7)
    # bottle on its side, cork to the right
    bottle = smooth([(56, 270), (62, 196), (112, 168), (300, 168), (356, 186), (392, 234), (446, 242, 'c'), (446, 298, 'c'), (392, 306), (356, 354), (300, 372), (112, 372), (62, 344)])
    def ex(dd):
        dd.fill(rrect(40, 150, 420, 130), "#d9ece4")
        # putty sea
        dd.fill(smooth([(40, 316, 'c'), (90, 306), (140, 316), (190, 304), (240, 316), (290, 304), (340, 316), (400, 308, 'c'), (400, 400, 'c'), (40, 400, 'c')]), "#3f7a92")
        for k in range(5):
            dd.line(smooth([(76 + k * 56, 332 + (k % 2) * 12), (96 + k * 56, 324 + (k % 2) * 12), (116 + k * 56, 332 + (k % 2) * 12)], closed=False), 4, "#d9f0f0", 0.9)
        # the ship: hull, three masts of sails, pennants
        dd.fill(smooth([(116, 288, 'c'), (146, 294), (280, 294), (322, 278, 'c'), (300, 318), (270, 326), (150, 326)]), "#6a3a24")
        dd.line(smooth([(126, 302), (210, 308), (306, 298)], closed=False), 4, "#e8b84a")
        for mx, h in ((160, 84), (214, 104), (264, 86)):
            dd.line("M%s 294 V%s" % (f(mx), f(292 - h)), 4, "#3b2a20")
            for j in range(3):
                y1 = 284 - j * h * 0.28
                hh = h * 0.25
                w = 22 - j * 4
                dd.fill(smooth([(mx - w, y1, 'c'), (mx - w + 3, y1 - hh, 'c'), (mx + w - 3, y1 - hh, 'c'), (mx + w, y1, 'c'), (mx + w * 0.4 + 6, y1 - hh * 0.4)]), "#fbf4e2")
                dd.line("M%s L%s" % (P(mx - w, y1), P(mx + w, y1)), 2.4, "#8a6a44")
            dd.fill(poly([(mx, 292 - h), (mx + 18, 296 - h), (mx, 301 - h)]), "#c8473a")
        dd.line("M322 280 L350 262 M350 262 L268 208 M118 288 L160 212", 2.2, "#3b2a20", 0.8)
        dd.fill(smooth([(322, 280), (348, 264), (300, 232)]), "#fbf4e2", 0.95)
        # glass over everything
        dd.fill(smooth([(96, 192), (240, 182), (300, 188), (240, 198), (110, 212)]), "#ffffff", 0.75)
        dd.fill(smooth([(74, 236), (86, 214), (90, 300), (78, 316)]), "#ffffff", 0.5)
        dd.fill(rrect(40, 346, 380, 40), "#1a4a50", 0.18)
    d.part(bottle, GL, extra=ex, mat=None)
    d.part(rrect(436, 232, 20, 76, 7), lt(GL, 0.3), sw=7, mat=None)
    d.part(poly([(456, 244), (486, 248), (486, 292), (456, 296)]), "#c99a62", sw=7, mat=None, extra=lambda dd: dd.line(dots_path([(464, 262), (474, 274), (470, 284), (478, 256)]), 4, "#8a5a34"))
    # Turk's head knot at the neck
    d.line("M398 232 V308", 11, INK)
    d.line("M398 233 V307", 6, "#e2cfa0")
    d.dash("M398 234 V306", 2, "#8a6a3a", "3 6")


@item("shop_counter_fox")
def shop_counter_fox(d):
    F, FD, CR = "#b5632c", "#7e3f1a", "#ecd9b4"
    d.shadow(256, 466, 160, 16)
    d.part(rrect(124, 430, 264, 32, 6), "#4a3222", mat="wood", auto=(0, 7), shade_col="#2e1d12")
    # brush curling round behind
    d.part(smooth([(330, 420), (392, 390), (418, 320), (402, 250), (372, 226), (380, 290), (352, 350), (312, 380)]), F, mat="painted_wood", auto=(6, 4), shade_col=FD)
    d.part(smooth([(418, 300), (414, 256), (386, 218), (362, 214), (372, 250), (392, 280), (404, 306)]), CR, sw=7, mat=None)
    # standing upright in a green shopkeeper's waistcoat, one paw out with a tray for calling cards
    body = smooth([(190, 200), (172, 290), (168, 380), (180, 432, 'c'), (332, 432, 'c'), (342, 380), (336, 290), (318, 200)])
    def ex(dd):
        dd.fill(smooth([(232, 200), (280, 200), (268, 300), (256, 330), (244, 300)]), CR)
        for sx in (-1, 1):
            dd.fill(poly([(256 + sx * 26, 190), (256 + sx * 90, 190), (256 + sx * 84, 352), (256 + sx * 20, 366), (256, 322)]), "#3f6a4a")
            dd.line("M%s L%s L%s" % (P(256 + sx * 26, 190), P(256, 322), P(256 + sx * 20, 366)), 4, "#22402c")
        for y in (332, 350):
            dd.fill(ell(256, y, 4.5), "#e8b84a")
        dd.line(smooth([(212, 316), (232, 330), (252, 318)], closed=False), 3.4, "#e8b84a")
        for k in range(5):
            dd.line("M%s 384 l5 30" % f(196 + k * 28), 2.4, FD, 0.7)
    d.part(body, F, extra=ex, mat="painted_wood", auto=(8, 0), shade_col=FD)
    for sx in (-1, 1):
        d.part(smooth([(256 + sx * 20, 436, 'c'), (256 + sx * 22, 420), (256 + sx * 56, 414), (256 + sx * 82, 424), (256 + sx * 84, 436, 'c')]), "#3a261a", sw=7, mat=None)
    # arms
    d.part(smooth([(330, 214), (352, 262), (338, 312), (300, 322), (294, 302), (318, 290), (320, 254), (308, 226)]), F, mat="painted_wood", sw=8)
    d.part(smooth([(196, 218), (168, 262), (120, 276), (112, 292), (136, 302), (188, 290), (218, 244)]), F, mat="painted_wood", sw=8, auto=(3, 4), shade_col=FD)
    d.part(ell(104, 276, 56, 13), BR, sw=7, mat=None, extra=lambda dd: dd.fill(ell(104, 274, 42, 8), "#f0d890"))
    # head
    head = smooth([(256, 206, 'c'), (214, 184), (180, 134), (174, 48, 'c'), (222, 84), (256, 78), (290, 84), (338, 48, 'c'), (332, 134), (298, 184)])
    def hx(dd):
        for sx in (-1, 1):
            dd.fill(smooth([(256, 212, 'c'), (256 + sx * 12, 150), (256 + sx * 46, 134), (256 + sx * 86, 124, 'c'), (256 + sx * 60, 180)]), CR)
            dd.fill(poly([(256 + sx * 74, 66), (256 + sx * 66, 106), (256 + sx * 46, 92)]), "#3a261a")
    d.part(head, F, extra=hx, mat="painted_wood", auto=(6, 4), shade_col=FD)
    for sx in (-1, 1):
        d.fill(smooth([(256 + sx * 22, 134, 'c'), (256 + sx * 36, 122), (256 + sx * 52, 128, 'c'), (256 + sx * 38, 138)]), INK)
        d.fill(ell(256 + sx * 37, 129, 4), "#e8b84a")
    d.part(ell(256, 200, 14, 11), INK, sw=3, mat=None)
    d.line("M%s l5 -14 M%s l-6 -12" % (P(216, 252), P(306, 384)), 2.6, "#5a2c12", 0.8)


@item("velvet_tiger")
def velvet_tiger(d):
    O, CR, K = "#e07a2a", "#f8e8c8", "#14101c"
    d.shadow(256, 470, 190, 14)
    d.part(rrect(66, 44, 380, 416, 8), "#d9b356", mat="gold", auto=(-7, -7), shade_col="#8f6f28")
    d.line(rrect(82, 60, 348, 384, 6), 5, "#8f6f28")
    def ex(dd):
        dd.fill(rrect(90, 68, 332, 368), dd.rgrad([(0, "#2c2350"), (0.7, "#1a1430"), (1, K)]))
        # moon and jungle fronds in blacklight colours
        dd.fill(ell(364, 120, 28), "#f6f0c0")
        for x, y, a in ((90, 440, -60), (128, 450, -78), (422, 440, -120), (386, 450, -102)):
            r = math.radians(a)
            tip = (x + 190 * math.cos(r), y + 190 * math.sin(r))
            dd.line("M%s L%s" % (P(x, y), P(*tip)), 5, "#2fa07a")
            for k in range(1, 7):
                t = k / 7.0
                px, py = x + (tip[0] - x) * t, y + (tip[1] - y) * t
                for s in (-1, 1):
                    b = r + s * 0.9
                    dd.line("M%s L%s" % (P(px, py), P(px + 34 * (1 - t * 0.6) * math.cos(b), py + 34 * (1 - t * 0.6) * math.sin(b))), 5, "#2fa07a", 0.85)
        # the big sad face
        dd.fill(smooth([(256, 158), (190, 168), (146, 226), (150, 316), (196, 392), (256, 418), (316, 392), (362, 316), (366, 226), (322, 168)]), O)
        for sx in (-1, 1):
            dd.fill(ell(256 + sx * 92, 180, 34, 32), O)
            dd.fill(ell(256 + sx * 92, 182, 18, 17), K)
            dd.fill(ell(256 + sx * 46, 256, 38, 32), CR)
            dd.fill(ell(256 + sx * 36, 356, 44, 34), CR)
            # eyes brimming, brows up in the middle
            dd.fill(ell(256 + sx * 44, 264, 23, 20), K)
            dd.fill(ell(256 + sx * 44, 266, 18, 15), "#7fc8d8")
            dd.fill(ell(256 + sx * 42, 268, 9, 10), K)
            dd.fill(ell(256 + sx * 42 - 5, 261, 5), "#ffffff")
            dd.line(smooth([(256 + sx * 22, 222), (256 + sx * 44, 226), (256 + sx * 76, 246)], closed=False), 8, K)
            # stripes
            for pts in ([(256 + sx * 112, 236), (256 + sx * 84, 250), (256 + sx * 80, 262)], [(256 + sx * 110, 290), (256 + sx * 84, 296), (256 + sx * 72, 306)],
                        [(256 + sx * 100, 334), (256 + sx * 84, 330), (256 + sx * 76, 334)], [(256 + sx * 30, 170), (256 + sx * 24, 186), (256 + sx * 14, 194)]):
                dd.line(smooth(pts, closed=False), 10, K)
            dd.line("M%s L%s M%s L%s" % (P(256 + sx * 54, 352), P(256 + sx * 124, 340), P(256 + sx * 54, 362), P(256 + sx * 122, 366)), 2.6, "#ffffff", 0.9)
        dd.line("M256 162 V204", 10, K)
        dd.fill(smooth([(232, 312), (256, 304), (280, 312), (256, 338)]), "#d2607a")
        dd.line(smooth([(222, 372), (240, 360), (256, 338, 'c'), (272, 360), (290, 372)], closed=False), 5, K)
        # the single tear
        dd.fill(smooth([(204, 286, 'c'), (194, 312), (204, 324), (214, 312)]), "#bfeaf6")
        dd.fill(ell(201, 312, 3, 5), "#ffffff")
    d.part(rrect(90, 68, 332, 368, 3), "#1a1430", extra=ex, sw=6, mat=None)


@item("lovers_eye")
def lovers_eye(d):
    d.shadow(256, 452, 150, 18)
    d.raw('<path d="%s" fill="%s" fill-rule="evenodd" stroke="%s" stroke-width="5"/>' % (ell(256, 92, 24) + " " + ell(256, 92, 11), GOLD, INK))
    # seed-pearl border on a navette frame
    fr = smooth([(66, 262, 'c'), (130, 158), (256, 108), (382, 158), (446, 262, 'c'), (382, 366), (256, 416), (130, 366)])
    d.part(fr, GOLD, mat="gold", auto=(6, 6), shade_col=GOLD_D)
    n = 34
    for i in range(n):
        a = 2 * math.pi * i / n
        c, s = math.cos(a), math.sin(a)
        r = 1.0 / (abs(c) ** 1.55 + abs(s) ** 1.55) ** (1 / 1.55)
        d.part(ell(256 + 164 * r * c, 262 + 130 * r * s, 12), "#fbf7ee", sw=3, mat=None)
        d.fill(ell(252 + 164 * r * c, 258 + 130 * r * s, 3.4), "#ffffff")
    win = smooth([(120, 262, 'c'), (172, 194), (256, 164), (340, 194), (392, 262, 'c'), (340, 330), (256, 360), (172, 330)])
    def ex(dd):
        dd.fill(rrect(110, 150, 300, 230), dd.rgrad([(0, "#f3cdb0"), (0.6, "#e6b494"), (1, "#a9a6b8")]))
        # brow, lid, the eye itself, a curl of hair
        dd.line(smooth([(160, 226), (214, 194), (290, 194), (346, 218)], closed=False), 11, "#6e4a30", 0.85)
        eye = smooth([(172, 276, 'c'), (208, 246), (258, 234), (308, 248), (338, 274, 'c'), (300, 298), (252, 304), (206, 296)])
        dd.fill(eye, "#fbf4ea")
        dd.clip_open(eye)
        dd.fill(ell(256, 266, 37), "#3f6a8a")
        dd.fill(ell(256, 266, 29), "#6f9ab8")
        for k in range(12):
            a = math.radians(k * 30)
            dd.line("M%s L%s" % (P(256 + 16 * math.cos(a), 266 + 16 * math.sin(a)), P(256 + 30 * math.cos(a), 266 + 30 * math.sin(a))), 2.4, "#3f6a8a", 0.8)
        dd.fill(ell(256, 266, 15), "#1c1a24")
        dd.fill(ell(246, 254, 8, 7), "#ffffff")
        dd.fill(ell(256, 238, 90, 12), "#8a6a5a", 0.35)
        dd.clip_close()
        dd.line(smooth([(170, 277), (208, 246), (258, 234), (308, 248), (340, 275)], closed=False), 6.5, "#3b2a20")
        dd.line(smooth([(182, 250), (216, 226), (262, 218), (314, 232)], closed=False), 3, "#a87a5e", 0.9)
        dd.line(smooth([(178, 280), (206, 298), (252, 306), (302, 300), (336, 277)], closed=False), 3, "#a8705a")
        for x, y, dx, dy in ((196, 254, -10, -10), (220, 243, -6, -13), (246, 236, -2, -14), (274, 237, 4, -14), (300, 245, 8, -12), (322, 258, 12, -9)):
            dd.line("M%s l%s %s" % (P(x, y), f(dx), f(dy)), 3, "#3b2a20")
        dd.line(smooth([(350, 176), (372, 220), (352, 252), (374, 288)], closed=False), 8, "#6e4a30", 0.8)
        dd.fill(smooth([(136, 252), (180, 200), (240, 178), (190, 218), (150, 262)]), "#ffffff", 0.35)
    d.part(win, "#e6b494", extra=ex, sw=7, mat=None)


@item("moon_mask")
def moon_mask(d):
    M, MD = "#efe3c2", "#c2ae82"
    d.shadow(256, 466, 130, 14)
    # ribbons
    for sx, c in ((-1, "#c8473a"), (1, "#2f5f8a")):
        d.part(smooth([(256 + sx * 150, 214, 'c'), (256 + sx * 196, 290), (256 + sx * 176, 370), (256 + sx * 204, 440, 'c'), (256 + sx * 176, 448, 'c'), (256 + sx * 150, 372), (256 + sx * 168, 292), (256 + sx * 138, 240, 'c')]), c, sw=7, mat=None)
    face = ell(256, 254, 186, 192)
    def ex(dd):
        # half in shadow: a crescent of night blue with paper stars
        dd.fill(smooth([(300, 56, 'c'), (246, 130), (262, 214), (240, 262), (270, 330), (262, 400), (300, 450, 'c'), (460, 440), (460, 60)]), "#33456e")
        for x, y, r in ((330, 120, 15), (398, 190, 10), (392, 310, 13), (340, 392, 9), (312, 196, 6)):
            dd.fill(star(x, y, r), "#f0d880")
        # papier-mache: torn newsprint edges and scraps of type
        for pts in ([(96, 180), (140, 172), (176, 184)], [(110, 330), (150, 340), (180, 330)], [(180, 96), (206, 112), (232, 104)]):
            dd.line(smooth(pts, closed=False), 2.4, MD, 0.9)
        for x, y in ((104, 200), (116, 346), (190, 118)):
            for k in range(3):
                dd.line("M%s h%s" % (P(x, y + k * 8), f(34 - k * 6)), 2, "#8a7a5a", 0.5)
        # rosy cheek, brow, closed smile
        dd.fill(ell(168, 298, 32, 25), "#e08a7a", 0.65)
        dd.fill(ell(342, 298, 32, 25), "#8a5a86", 0.6)
        dd.line(smooth([(132, 188), (172, 164), (216, 184)], closed=False), 9, "#8a6a3a")
        dd.line(smooth([(296, 184), (340, 164), (380, 188)], closed=False), 9, "#f0d880")
        dd.line(smooth([(184, 338), (220, 372), (256, 378), (300, 370), (330, 336)], closed=False), 9, "#b8342c")
        dd.fill(ell(170, 118, 36, 16), "#ffffff", 0.4)
        dd.line("M356 84 L340 116 L352 134 L338 158", 2.6, "#1a2444", 0.8)
    d.part(face, M, extra=ex, mat=None, auto=(9, 7), shade_col=MD)
    # nose stands proud of the face; the eye holes go right through
    d.part(smooth([(250, 196, 'c'), (232, 292), (246, 316), (276, 312), (280, 290), (266, 196, 'c')]), M, sw=7, mat=None, auto=(9, 0), shade_col="#5a6a94")
    for sx in (-1, 1):
        d.part(smooth([(256 + sx * 48, 234, 'c'), (256 + sx * 84, 214), (256 + sx * 122, 236, 'c'), (256 + sx * 84, 252)]), "#2a1c14", sw=6, mat=None)


# --- trinkets -----------------------------------------------------------------------------------
def thimble(d, col, cold, band, metal=None):
    """A thimble standing mouth down: dimpled crown, a painted china band."""
    d.shadow(256, 450, 130, 18)
    b = smooth([(152, 440, 'c'), (170, 300), (184, 180), (204, 116), (256, 94), (308, 116), (328, 180), (342, 300), (360, 440, 'c'), (256, 462)])
    def ex(dd):
        dots = []
        for r in range(9):
            y = 114 + r * 17
            w = 40 + r * 5.4
            n = 5 + r // 2
            for c in range(n):
                t = (c + 0.5) / n * 2 - 1
                dots.append((256 + w * math.sin(t * 1.35) * 1.02, y + 5 * (1 - t * t)))
        dd.line(dots_path(dots), 7, cold, 0.9)
        dd.line(dots_path([(x + 1.4, y + 2) for x, y in dots]), 3, "#ffffff", 0.7)
        dd.fill(smooth([(156, 280, 'c'), (256, 300), (356, 280, 'c'), (364, 416, 'c'), (256, 438), (148, 416, 'c')]), "#fbf6ea")
        band(dd)
        dd.line(smooth([(160, 280), (256, 300), (352, 280)], closed=False), 6, GOLD)
        dd.line(smooth([(148, 416), (256, 438), (364, 416)], closed=False), 6, GOLD)
        dd.fill(smooth([(190, 150), (204, 130), (196, 260), (182, 270)]), "#ffffff", 0.5)
        dd.fill(smooth([(318, 100), (380, 100), (380, 470), (330, 470), (322, 300)]), "#2a1810", 0.16)
    d.part(b, col, extra=ex, mat=None)
    d.part(smooth([(146, 432), (256, 456), (366, 432), (368, 446), (256, 472), (144, 446)]), GOLD, sw=7, mat=None, auto=(0, 5), shade_col=GOLD_D)


@item("thimble_wren")
def thimble_wren(d):
    def b(dd):
        dd.fill(smooth([(206, 372), (214, 338), (244, 322), (268, 334), (300, 316), (318, 300, 'c'), (308, 342), (284, 380), (240, 390)]), "#8a5a34")
        dd.fill(ell(236, 366, 22, 17), "#d9b88a")
        dd.fill(poly([(210, 346), (190, 342), (210, 354)]), "#e8a83a")
        dd.fill(ell(222, 344, 3.6), INK)
        dd.line(smooth([(256, 342), (276, 352), (294, 340)], closed=False), 3.4, "#5e3a1e")
        dd.line("M240 388 v16 M254 388 v16", 3.4, "#5e3a1e")
    thimble(d, "#c3d3d8", "#8199a2", b)


@item("thimble_acorn")
def thimble_acorn(d):
    def b(dd):
        for x, y, s in ((224, 352, 1), (292, 360, 0.85)):
            dd.fill(smooth([(x - 20 * s, y - 4), (x + 20 * s, y - 4), (x + 15 * s, y + 24 * s), (x, y + 38 * s, 'c'), (x - 15 * s, y + 24 * s)]), "#b9793e")
            dd.fill(smooth([(x - 26 * s, y, 'c'), (x - 20 * s, y - 18 * s), (x, y - 24 * s), (x + 20 * s, y - 18 * s), (x + 26 * s, y, 'c'), (x, y + 6 * s)]), "#6e4a2a")
            dd.line("M%s l3 -14" % P(x, y - 22 * s), 4, "#6e4a2a")
        dd.fill(smooth([(256, 330, 'c'), (268, 314), (292, 312), (318, 318, 'c'), (296, 334), (272, 338)]), "#6f9a4e")
    thimble(d, "#d6c09a", "#a08658", b)


@item("thimble_river")
def thimble_river(d):
    def b(dd):
        dd.fill(smooth([(150, 344, 'c'), (190, 322), (226, 340), (270, 318), (320, 338), (360, 326, 'c'), (364, 380, 'c'), (150, 380, 'c')]), "#8fb08a")
        dd.fill(smooth([(150, 372, 'c'), (200, 360), (250, 374), (310, 360), (364, 370, 'c'), (364, 440, 'c'), (150, 440, 'c')]), "#5f9ab8")
        for y in (386, 402):
            dd.line(smooth([(190, y), (216, y + 6), (244, y), (272, y + 6), (304, y)], closed=False), 3.4, "#e8f4f6")
        dd.fill(poly([(238, 372), (292, 372), (282, 386), (246, 386)]), "#8a3e2a")
        dd.fill(poly([(264, 326), (264, 368), (292, 368)]), "#fbf4e2")
        dd.line("M264 322 V374", 3, "#3b2a20")
    thimble(d, "#a9c6cf", "#6b8e9c", b)


@item("thimble_bell")
def thimble_bell(d):
    def b(dd):
        dd.fill(smooth([(222, 388, 'c'), (234, 368), (236, 338), (256, 322), (276, 338), (278, 368), (290, 388, 'c'), (256, 396)]), GOLD)
        dd.line(smooth([(224, 386), (256, 394), (288, 386)], closed=False), 3.4, GOLD_D)
        dd.fill(ell(256, 398, 8), GOLD_D)
        dd.line(smooth([(256, 324), (228, 312), (214, 326), (240, 330), (256, 324), (284, 312), (298, 326), (272, 330), (256, 324)], closed=False), 5, "#b8342c")
        for sx in (-1, 1):
            dd.line(smooth([(256 + sx * 48, 350), (256 + sx * 58, 364), (256 + sx * 54, 382)], closed=False), 3.4, "#8a9298")
    thimble(d, GOLD, GOLD_D, b)


@item("falls_snow_globe")
def falls_snow_globe(d):
    d.shadow(256, 460, 160, 18)
    def ex(dd):
        dd.fill(rrect(90, 60, 340, 340), "#a9cfe0")
        dd.fill(poly([(100, 330), (140, 220), (196, 170), (224, 176), (224, 380), (100, 380)]), "#5a7a5e")
        dd.fill(poly([(412, 330), (372, 210), (318, 166), (288, 176), (288, 380), (412, 380)]), "#4a6a52")
        dd.fill(smooth([(222, 178, 'c'), (256, 170), (290, 178, 'c'), (296, 350, 'c'), (216, 350, 'c')]), "#eef8fb")
        dd.line("M236 180 V340 M252 178 V344 M270 180 V340", 3.4, "#8fc0d4", 0.9)
        dd.fill(ell(256, 352, 74, 18), "#eef8fb")
        for x, y, s in ((146, 296, 1), (356, 292, 1.1), (176, 322, 0.7)):
            for k in range(3):
                dd.fill(poly([(x - (22 - k * 5) * s, y + (30 - k * 18) * s), (x, y - (6 + k * 18) * s), (x + (22 - k * 5) * s, y + (30 - k * 18) * s)]), "#2f5a44")
            dd.fill(poly([(x - 9 * s, y - 28 * s), (x, y - 44 * s), (x + 9 * s, y - 28 * s)]), "#ffffff")
        dd.fill(smooth([(90, 362, 'c'), (170, 348), (256, 362), (340, 346), (430, 362, 'c'), (430, 400, 'c'), (90, 400, 'c')]), "#ffffff")
        rng = random.Random(4)
        for i in range(46):
            dd.fill(ell(rng.uniform(110, 402), rng.uniform(80, 350), rng.uniform(2.4, 5)), "#ffffff", 0.95)
        dd.fill(smooth([(134, 210), (160, 130), (216, 92), (196, 128), (166, 170), (150, 226)]), "#ffffff", 0.55)
        dd.fill(ell(370, 290, 9, 26), "#ffffff", 0.3)
    d.part(ell(256, 226, 164), "#a9cfe0", extra=ex, mat=None)
    # cheerful plastic base with a banner
    d.part(smooth([(150, 356, 'c'), (362, 356, 'c'), (392, 420), (400, 452, 'c'), (112, 452, 'c'), (120, 420)]), "#c8473a", mat="plastic", auto=(9, 0), shade_col="#93302a")
    d.part(smooth([(146, 402, 'c'), (256, 392), (366, 402, 'c'), (366, 434, 'c'), (256, 424), (146, 434, 'c')]), "#f4ead2", sw=6, mat=None,
           extra=lambda dd: dd.line("M170 416 q8 -8 16 0 t16 0 t16 -1 M228 412 h26 M262 412 q8 -8 16 0 t16 1 t16 1 M320 415 h20", 4, "#2f5f8a"))


@item("brass_kaleidoscope")
def brass_kaleidoscope(d):
    d.shadow(256, 456, 180, 16)
    # stand
    d.part(smooth([(170, 452, 'c'), (184, 432), (236, 424), (244, 330, 'c'), (268, 330, 'c'), (276, 424), (328, 432), (342, 452, 'c')]), BR, mat="brass", auto=(6, 0), shade_col=BR_D)
    d.raw('<g transform="rotate(-22 256 230)">')
    d.part(rrect(84, 186, 300, 88, 6), "#5a3426", mat="leather", auto=(0, 10), shade_col="#361c12",
           extra=lambda dd: [dd.fill(star(x, 230, 11), "#d9b356") for x in (150, 210, 270, 330)])
    for x, w in ((64, 30), (122 - 20, 12), (352, 14)):
        d.part(rrect(x, 178, w, 104, 6), BR, sw=7, mat="brass", auto=(0, 9), shade_col=BR_D)
    d.part(rrect(38, 200, 30, 60, 8), "#2a1c14", sw=7, mat=None)
    # the turning object box: its end, toward us, shows a six-fold pattern
    d.part(rrect(370, 166, 46, 128, 8), BR, mat="brass", auto=(0, 10), shade_col=BR_D, extra=lambda dd: dd.line("".join("M%s 170 V292" % f(x) for x in range(378, 414, 7)), 2.4, BR_D, 0.8))
    d.part(ell(418, 230, 34, 66), BR, sw=8, mat=None)
    def pat(dd):
        cols = ["#c8473a", "#2f7f9a", "#e8b84a", "#4f8a5a", "#7a4a86", "#e08a4a"]
        for i in range(12):
            a0, a1 = math.radians(i * 30), math.radians(i * 30 + 30)
            q = lambda r, a: (420 + r * 26 * math.cos(a), 230 + r * 54 * math.sin(a))
            dd.fill(poly([(420, 230), q(1.1, a0), q(1.1, a1)]), cols[(i // 2) % 2])
            dd.fill(poly([(420, 230), q(0.75, a0), q(0.4, a1)] if i % 2 else [(420, 230), q(0.4, a0), q(0.75, a1)]), cols[2 + (i // 2) % 2])
        dd.fill(ell(420, 230, 6, 12), "#ffffff", 0.9)
        dd.fill(ell(410, 200, 6, 14), "#ffffff", 0.5)
    d.part(ell(420, 230, 26, 54), "#2f7f9a", extra=pat, sw=5, mat=None)
    d.raw("</g>")
    d.part(ell(256, 318, 21), BR, sw=7, mat="brass", extra=lambda dd: dd.line("M246 318 H266", 4, BR_D))


@item("crystal_ball")
def crystal_ball(d):
    d.shadow(256, 460, 160, 18)
    # three claw feet under a dished brass ring
    for sx in (-1, 0, 1):
        x = 256 + sx * 104
        d.part(smooth([(x - 18 + sx * -12, 366, 'c'), (x + 18 + sx * -12, 366, 'c'), (x + 18, 410), (x + 30, 446), (x + 24, 456, 'c'), (x - 24, 456, 'c'), (x - 30, 446), (x - 18, 410)]), BR, mat="brass", auto=(5, 0), shade_col=BR_D,
               extra=lambda dd, x=x: dd.line("M%s 434 V456 M%s 434 V456" % (f(x - 9), f(x + 9)), 4, BR_D))
    def ex(dd):
        dd.fill(rrect(80, 40, 360, 360), dd.rgrad([(0, "#e8dcf4"), (0.55, "#a99acb"), (1, "#5c4c86")]))
        # something swirling: mist, a tiny lamplit window, stars
        for pts, c, op in (([(130, 270), (190, 230), (260, 262), (330, 220), (390, 250)], "#ffffff", 0.4), ([(124, 310), (200, 280), (270, 316), (340, 276), (386, 300)], "#cfe0f4", 0.5), ([(170, 180), (230, 160), (286, 190), (340, 170)], "#ffffff", 0.3)):
            dd.line(smooth(pts, closed=False), 22, c, op)
        for x, y, r in ((286, 150, 9), (336, 200, 6), (222, 206, 7), (300, 246, 5)):
            dd.fill(star(x, y, r, r * 0.35, 4), "#fff6c8")
        dd.fill(smooth([(140, 200), (166, 120), (222, 86), (200, 122), (172, 162), (156, 214)]), "#ffffff", 0.75)
        dd.fill(ell(236, 88, 12, 7), "#ffffff", 0.8)
        dd.fill(smooth([(300, 344), (350, 310), (382, 250), (376, 306), (344, 344)]), "#f4e2ff", 0.5)
    d.part(ell(256, 214, 162), "#a99acb", extra=ex, mat=None)
    d.part(smooth([(126, 332, 'c'), (180, 362), (256, 374), (332, 362), (386, 332, 'c'), (376, 372), (320, 394), (256, 400), (192, 394), (136, 372)]), BR, mat="brass", auto=(0, 7), shade_col=BR_D,
           extra=lambda dd: [dd.fill(star(256 + k * 44, 384 - abs(k) * 5, 8), "#fff0b8") for k in (-2, -1, 0, 1, 2)])


@item("lucky_cat_bank")
def lucky_cat_bank(d):
    W, WD = "#fbf4e6", "#d6c9ae"
    d.shadow(256, 458, 140, 18)
    # raised paw behind the ear
    d.part(smooth([(330, 270), (362, 210), (356, 130), (372, 92), (410, 92), (424, 130), (412, 220), (384, 300)]), W, mat=None, auto=(7, 0), shade_col=WD,
           extra=lambda dd: [dd.line("M%s 96 V118" % f(x), 4, WD) for x in (384, 398)])
    d.part(smooth([(164, 262), (136, 340), (146, 430), (170, 452, 'c'), (342, 452, 'c'), (366, 430), (376, 340), (348, 262)]), W, mat=None, auto=(9, 5), shade_col=WD,
           extra=lambda dd: [dd.fill(ell(172, 400, 30, 24), "#e0903a", 0.95), dd.fill(ell(350, 352, 22, 30), "#3a3030", 0.95)])
    # gold coin held on the belly
    d.part(ell(248, 372, 50, 64), GOLD, sw=8, mat=None, auto=(5, 5), shade_col=GOLD_D, extra=lambda dd: [dd.line(ell(248, 372, 38, 51), 3, GOLD_D), dd.part(rrect(238, 352, 20, 40, 3), "#7a5a1e", sw=0.1, mat=None) if False else dd.fill(rrect(241, 350, 14, 44, 3), "#7a5a1e")])
    d.part(smooth([(158, 316), (150, 370), (176, 402), (206, 396), (210, 372), (196, 330)]), W, mat=None, sw=8, auto=(4, 3), shade_col=WD, extra=lambda dd: dd.line("M186 398 v-14 M198 396 v-14", 3.4, WD))
    head = smooth([(256, 290), (180, 278), (142, 220), (146, 150), (140, 78, 'c'), (194, 108), (256, 100), (318, 108), (372, 78, 'c'), (366, 150), (370, 220), (332, 278)])
    def ex(dd):
        dd.fill(smooth([(300, 96), (380, 70), (376, 170), (330, 160)]), "#e0903a")
        for sx in (-1, 1):
            dd.fill(poly([(256 + sx * 104, 96), (256 + sx * 100, 134), (256 + sx * 72, 116)]), "#e8a0a0")
            dd.line(smooth([(256 + sx * 34, 196), (256 + sx * 54, 178), (256 + sx * 76, 196)], closed=False), 7, INK)
            dd.fill(ell(256 + sx * 76, 226, 17, 11), "#e8a0a0", 0.7)
            dd.line("M%s l%s -5 M%s l%s 4" % (P(256 + sx * 72, 236), f(sx * 38), P(256 + sx * 72, 246), f(sx * 38)), 3, "#8a7a6a")
        dd.fill(smooth([(246, 216), (266, 216), (256, 228)]), "#d2607a")
        dd.line(smooth([(232, 240), (244, 246), (256, 230, 'c'), (268, 246), (280, 240)], closed=False), 4.5, INK)
        # coin slot between the ears
        dd.fill(rrect(228, 116, 56, 11, 5), INK)
    d.part(head, W, extra=ex, mat=None, auto=(8, 6), shade_col=WD)
    d.part(smooth([(172, 276), (256, 298), (340, 276), (344, 298), (256, 322), (168, 298)]), "#c8473a", sw=7, mat=None)
    d.part(ell(256, 316, 17), GOLD, sw=6, mat=None, extra=lambda dd: dd.line("M246 316 H266 M256 318 V330", 3.4, "#7a5a1e"))


@item("pocket_sundial")
def pocket_sundial(d):
    d.shadow(256, 452, 180, 18)
    # open hinged case: compass and dial below, engraved lid standing up behind
    d.part(ell(256, 160, 136, 120), BR, mat="brass", auto=(7, 6), shade_col=BR_D)
    def lid(dd):
        for k in range(16):
            a = math.radians(k * 22.5)
            dd.fill(poly([(256, 160), (256 + 92 * math.cos(a - 0.09), 160 + 80 * math.sin(a - 0.09)), (256 + (100 if k % 2 == 0 else 76) * math.cos(a), 160 + (88 if k % 2 == 0 else 66) * math.sin(a)), (256 + 92 * math.cos(a + 0.09), 160 + 80 * math.sin(a + 0.09))]), BR_D, 0.55)
        dd.fill(ell(256, 160, 34, 30), GOLD_L)
        for sx in (-1, 1):
            dd.fill(ell(256 + sx * 11, 154, 3.4), "#7a5a1e")
        dd.line(smooth([(242, 168), (256, 175), (270, 168)], closed=False), 3.4, "#7a5a1e")
    d.part(ell(256, 160, 114, 100), dk(BR, 0.08), sw=5, mat=None, extra=lid)
    d.part(rrect(214, 268, 84, 24, 6), BR_D, sw=7, mat=None)
    d.part(ell(256, 372, 192, 80), BR_D, mat=None)
    d.part(ell(256, 356, 192, 80), BR, mat="brass")
    def dial(dd):
        for k in range(13):
            a = math.radians(180 + k * 15)
            dd.line("M%s L%s" % (P(256 + 132 * math.cos(a), 362 + 52 * math.sin(a)), P(256 + 158 * math.cos(a), 362 + 62 * math.sin(a))), 4 if k % 3 == 0 else 2.6, "#5a4a30")
        # inset compass
        dd.fill(ell(256, 386, 58, 24), "#f4ead2")
        dd.line(ell(256, 386, 58, 24), 4, BR_D)
        dd.fill(poly([(214, 392), (256, 380), (256, 392)]), "#b8342c")
        dd.fill(poly([(298, 380), (256, 380), (256, 392)]), "#24303f")
        dd.fill(ell(256, 386, 5, 3), BR)
        # the shadow it was made for
        dd.fill(poly([(256, 360), (352, 338), (340, 326)]), "#2a1810", 0.4)
    d.part(ell(256, 354, 168, 67), "#e9dcb8", extra=dial, sw=6, mat=None)
    # gnomon
    d.part(poly([(256, 366), (256, 258), (184, 360)]), BR, sw=7, mat=None, light=[poly([(256, 366), (256, 258), (236, 286), (244, 362)])], light_col=GOLD_L)
