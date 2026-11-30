"""The Order of the Quiet Lantern: lodge regalia. One shared palette (black, gold, brass) and one emblem,
a small lantern with an open eye in its flame, usually attended by stars."""
from lib import *
from household import star, scribble, lerp, dots

BLK = "#2b2622"
BLK_L = "#4a4038"
GOLD = "#d9b356"
GOLD_D = "#a07e2e"
GOLD_L = "#f4dc90"
BRASS = "#c9a04a"
BRASS_D = "#8f6e2a"
CREAM = "#f1e6cc"
FLAME = "#f6c85a"
WAL = "#4a2f1c"
WAL_D = "#2e1c10"
WAL_L = "#7a5236"


def lantern_eye(d, cx, cy, h, fg=GOLD, bg=BLK, eye=CREAM, flame=None, outline=True, ink=None):
    """The Order's emblem, h px tall, centred on (cx, cy). Flat fills (inlay / embroidery / tooling)."""
    u = h / 100.0
    ink = ink or dk(bg, 0.3)
    flame = flame or fg
    parts = []
    ring = ell(cx, cy - 44 * u, 8 * u) + ell(cx, cy - 44 * u, 4 * u)
    d.raw('<path d="%s" fill="%s" fill-rule="evenodd"/>' % (ring, fg))
    cap = poly([(cx - 26 * u, cy - 26 * u), (cx - 12 * u, cy - 38 * u), (cx + 12 * u, cy - 38 * u), (cx + 26 * u, cy - 26 * u)])
    body = rrect(cx - 22 * u, cy - 28 * u, 44 * u, 58 * u, 5 * u)
    base = rrect(cx - 28 * u, cy + 28 * u, 56 * u, 10 * u, 3 * u)
    pane = rrect(cx - 16 * u, cy - 22 * u, 32 * u, 46 * u, 3 * u)
    if outline:
        for p in (cap, body, base):
            d.raw('<path d="%s" fill="none" stroke="%s" stroke-width="%s" stroke-linejoin="round"/>' % (p, ink, f(max(2, 5 * u))))
    for p in (cap, body, base):
        d.fill(p, fg)
    d.fill(pane, bg)
    # flame with an open eye
    fl = smooth([(cx, cy + 20 * u), (cx - 12 * u, cy + 8 * u), (cx - 8 * u, cy - 8 * u), (cx, cy - 22 * u, 'c'), (cx + 8 * u, cy - 8 * u), (cx + 12 * u, cy + 8 * u)])
    d.fill(fl, flame)
    eye_d = smooth([(cx - 9 * u, cy + 4 * u, 'c'), (cx, cy - 2 * u), (cx + 9 * u, cy + 4 * u, 'c'), (cx, cy + 10 * u)])
    d.fill(eye_d, eye)
    d.fill(ell(cx, cy + 4 * u, 3.4 * u), bg)
    # mullion bars either side of the flame
    d.fill(rrect(cx - 16 * u, cy - 1 * u, 3 * u, 3 * u), fg)
    d.fill(rrect(cx + 13 * u, cy - 1 * u, 3 * u, 3 * u), fg)


def stars_arc(d, cx, cy, r, n, a0, a1, size, col, op=None):
    out = ""
    for i in range(n):
        a = math.radians(a0 + (a1 - a0) * i / max(1, n - 1))
        out += star(cx + r * math.cos(a), cy + r * math.sin(a), size)
    d.fill(out, col, op)


SEVEN = [[(0, 0), (0.6, 0), (0.22, 1)]]


def glyph7(x, y, h):
    return "M" + " L".join(P(x + px * h, y + py * h) for px, py in SEVEN[0])


@item("lantern_gavel")
def lantern_gavel(d):
    d.shadow(256, 430, 200, 24)
    d.raw('<g transform="rotate(-30 256 250)">')
    # turned handle, worn pale where the thumb rested
    handle = lathe([(15, 196), (20, 224), (13, 270), (14, 380), (21, 440), (24, 462), (16, 480, 'c')], cx=256)
    def hx(dd):
        dd.fill(ell(254, 300, 9, 30), "#b88a5a", 0.75)
        dd.fill(ell(252, 296, 4, 16), "#d8b080", 0.6)
        dd.fill(rrect(240, 436, 40, 6), WAL_L, 0.6)
    d.part(handle, WAL, extra=hx, shade=[rrect(262, 190, 30, 300)], shade_col=WAL_D, mat="wood")
    # barrel head with brass ferrules
    head = smooth([(110, 116, 'c'), (402, 116, 'c'), (418, 150), (418, 190), (402, 224, 'c'), (110, 224, 'c')])
    def ex(dd):
        for x in (150, 362):
            dd.fill(rrect(x - 9, 110, 18, 120), BRASS)
            dd.fill(rrect(x - 9, 110, 5, 120), GOLD_L, 0.8)
            dd.fill(rrect(x + 3, 110, 6, 120), BRASS_D)
        dd.fill(rrect(100, 196, 330, 30), WAL_D, 0.6)
    d.part(head, WAL, extra=ex, light=[rrect(130, 128, 260, 10, 5)], light_col=WAL_L, mat="wood")
    # brass inlay: the lantern with the eye, flanked by stars
    lantern_eye(d, 256, 168, 92, fg=BRASS, bg=WAL_D, eye=GOLD_L, flame=GOLD_L)
    d.fill(star(206, 168, 9) + star(306, 168, 9), BRASS)
    # end grain, with its number 7
    def gx(dd):
        dd.line(ell(110, 170, 20, 40) + ell(110, 170, 11, 24), 1.6, WAL_D, 0.8)
    d.part(ell(110, 170, 30, 54), "#8a5c3a", extra=gx, sw=6, mat=None)
    d.mark(glyph7(102, 154, 30), 3.4, 0.85)
    d.raw("</g>")


@item("lantern_apron")
def lantern_apron(d):
    LAMB = "#f1e8d4"
    LAMB_D = "#d6c8a8"
    d.shadow(256, 450, 200, 18)
    d.raw('<g transform="translate(256 290) scale(1.1) translate(-256 -290)">')
    # linen ties, one with inked initials
    for s in (-1, 1):
        t = smooth([(256 + s * 140, 154), (256 + s * 180, 148), (256 + s * 204, 186), (256 + s * 192, 262), (256 + s * 204, 300)], closed=False)
        d.line(t, 16)
        d.line(t, 9, CREAM)
        d.part(rrect(256 + s * 204 - 14, 290, 28, 40, 4), CREAM, sw=4, mat=None)
    d.mark(glyphs("WL", 449, 304, 10, 0.25), 1.6, 0.85)
    # lambskin body with black silk border
    body = rrect(110, 150, 292, 290, 8)
    def bx(dd):
        dd.line(rrect(118, 158, 276, 274, 4), 16, BLK)
        dd.line(rrect(128, 168, 256, 254, 2), 2.4, GOLD)
        dd.fill(rrect(110, 400, 292, 40), LAMB_D, 0.35)
    d.part(body, LAMB, extra=bx, mat="paper", shade=[rrect(360, 150, 50, 300)], shade_col=LAMB_D)
    # gold-thread emblem: lantern with the eye, ringed by seven stars
    lantern_eye(d, 256, 336, 120, fg=GOLD, bg=BLK, eye=CREAM, flame=FLAME)
    stars_arc(d, 256, 336, 78, 7, 200, 340, 9, GOLD)
    d.dash(rrect(224, 284, 64, 82, 6), 1.2, GOLD_L, "2 3", 0.9)
    # triangular flap
    flap = poly([(110, 150), (402, 150), (256, 254)])
    def fx(dd):
        dd.line(poly([(118, 156), (394, 156), (256, 244)]), 14, BLK)
        dd.line(poly([(136, 166), (376, 166), (256, 232)]), 2.2, GOLD)
        dd.fill(star(256, 186, 13), GOLD)
    d.part(flap, LAMB, extra=fx, mat=None, shade=[poly([(256, 150), (402, 150), (256, 254)])], shade_col="#e6dbc0")
    # tassels
    for x in (138, 374):
        d.line("M%d 432 L%d 448" % (x, x), 5, GOLD_D)
        d.part(smooth([(x - 9, 446, 'c'), (x + 9, 446, 'c'), (x + 12, 466), (x - 12, 466)]), GOLD, sw=4, mat=None)
    d.raw("</g>")


@item("lantern_ring")
def lantern_ring(d):
    d.shadow(256, 432, 150, 24)
    outer = ell(256, 316, 138, 112)
    inner = ell(256, 330, 98, 78)
    d.raw('<path d="%s %s" fill="%s" fill-rule="evenodd"/>' % (outer, inner, GOLD))
    d.clip_open(outer + " " + inner)
    d.raw('<path d="%s %s" fill="%s" fill-rule="evenodd"/>' % (ell(276, 334, 138, 112), inner, GOLD_D))
    d.line(smooth([(140, 300), (170, 250), (214, 222)], closed=False), 10, GOLD_L)
    d.clip_close()
    d.raw('<path d="%s %s" fill="none" stroke="%s" stroke-width="10" stroke-linejoin="round"/>' % (outer, inner, INK))
    # hallmarks inside the shank
    d.mark("M236 398 L248 398 L248 406 L236 406Z M256 398 L268 398 M262 398 L262 408", 1.6, 0.7)
    # bezel: gold seal underneath, cut with the lantern
    def fx(dd):
        dd.fill(ell(256, 184, 84, 46), GOLD_D)
        lantern_eye(dd, 222, 186, 88, fg=dk(GOLD_D, 0.5), bg=lt(GOLD_D, 0.15), eye=dk(GOLD_D, 0.6), flame=dk(GOLD_D, 0.5), outline=False)
        dd.fill(star(178, 184, 8), dk(GOLD_D, 0.5))
    d.part(ell(256, 184, 100, 60), GOLD, extra=fx, light=[ell(196, 150, 30, 10)], light_col=GOLD_L)
    # black enamel slide, pushed aside on its rails, worn gold at the edges
    d.line("M250 148 L396 148 M250 220 L396 220", 5, GOLD_D)
    slide = rrect(276, 140, 128, 88, 26)
    def sx(dd):
        dd.fill(rrect(286, 150, 108, 68, 20), "#1a1614")
        dd.fill(smooth([(296, 160), (344, 154), (314, 166), (300, 180)]), "#ffffff", 0.3)
        dd.fill(star(340, 186, 12), GOLD)
    d.part(slide, GOLD, extra=sx, sw=6, mat=None)
    d.dash(rrect(280, 144, 120, 80, 24), 3, GOLD, "10 6 3 9", 0.9)


CIPHER = [
    [[(0, 1), (0.35, 0), (0.7, 1)], [(0.15, 0.6), (0.55, 0.6)]],
    [[(0, 0), (0, 1), (0.5, 1)]],
    [[(0, 1), (0, 0), (0.55, 1), (0.55, 0)]],
    [[(0.6, 0), (0, 0), (0, 1), (0.6, 1)], [(0, 0.5), (0.45, 0.5)]],
    [[(0, 0), (0.6, 0)], [(0.3, 0), (0.3, 1)]],
    [[(0, 0), (0.3, 1), (0.6, 0)]],
    [[(0, 1), (0, 0), (0.45, 0), (0.6, 0.25), (0.45, 0.5), (0, 0.5)], [(0.3, 0.5), (0.6, 1)]],
    [[(0, 0), (0, 1)], [(0.55, 0), (0.55, 1)], [(0, 0.5), (0.55, 0.5)]],
    [[(0.3, 0), (0.3, 1)]],
    [[(0, 0), (0.25, 1), (0.4, 0.4), (0.55, 1), (0.8, 0)]],
]


def ring_letters(cx, cy, r, n, h, skip=(), shift=0):
    out = ""
    for i in range(n):
        if i in skip:
            continue
        a = math.radians(-90 + shift + i * 360.0 / n)
        px, py = cx + r * math.cos(a), cy + r * math.sin(a)
        g = CIPHER[(i * 7) % len(CIPHER)]
        for st in g:
            pts = [(px + (gx - 0.3) * h, py + (gy - 0.5) * h) for gx, gy in st]
            pts = rot(pts, math.degrees(a) + 90, px, py)
            out += "M" + " L".join(P(x, y) for x, y in pts)
    return out


@item("lantern_cipher")
def lantern_cipher(d):
    cx, cy = 256, 250
    d.shadow(256, 444, 180, 22)
    # the start-mark tab with its tiny lantern
    d.part(smooth([(222, 76, 'c'), (230, 40), (256, 30), (282, 40), (290, 76, 'c')]), BRASS, sw=6, mat=None)
    lantern_eye(d, 256, 56, 34, fg=BLK, bg=BRASS, eye=GOLD_L, flame=BLK, outline=False)
    # outer brass ring with engraved letters
    def ox(dd):
        dd.fill(ell(cx + 10, cy + 10, 186), BRASS_D, 0.5)
        dd.fill(ell(cx - 4, cy - 4, 184), BRASS)
        dd.line(ell(cx, cy, 168) + ell(cx, cy, 144), 2, BRASS_D, 0.8)
    d.part(ell(cx, cy, 188), BRASS, extra=ox, mat="brass", light=[ell(160, 150, 50, 22)], light_col=GOLD_L)
    d.mark(ring_letters(cx, cy, 156, 26, 15), 2.2, 0.75)
    ticks = "".join("M%s L%s" % (P(cx + 144 * math.cos(math.radians(-90 + (i + 0.5) * 360 / 26.0)), cy + 144 * math.sin(math.radians(-90 + (i + 0.5) * 360 / 26.0))),
                                   P(cx + 168 * math.cos(math.radians(-90 + (i + 0.5) * 360 / 26.0)), cy + 168 * math.sin(math.radians(-90 + (i + 0.5) * 360 / 26.0)))) for i in range(26))
    d.mark(ticks, 1.4, 0.45)
    # inner black-enamel disc, turned a little against the outer ring: gold letters, and stars in place of some
    inner = ell(cx, cy, 140)
    d.part(inner, BLK, sw=6, mat=None, shade=[ell(cx + 60, cy + 60, 120)], shade_col="#1a1614", light=[ell(196, 180, 40, 18)], light_col=BLK_L)
    skips = (2, 5, 9, 13, 17, 21, 24)
    d.line(ring_letters(cx, cy, 116, 26, 14, skip=skips, shift=5), 2.4, GOLD)
    st = ""
    for i in skips:
        a = math.radians(-90 + 5 + i * 360.0 / 26)
        st += star(cx + 116 * math.cos(a), cy + 116 * math.sin(a), 8)
    d.fill(st, GOLD_L)
    d.line(ell(cx, cy, 100), 2.4, GOLD_D)
    # pointer on the inner disc + central emblem
    d.fill(poly([(cx - 7, cy - 98), (cx + 7, cy - 98), (cx, cy - 86)]), GOLD)
    lantern_eye(d, cx, cy + 4, 120, fg=GOLD, bg=BLK, eye=CREAM, flame=FLAME)
    d.part(ell(cx, cy + 54, 9), BRASS, sw=4, mat=None, hi=[(ell(cx - 3, cy + 51, 3), "#ffffff", 0.8)])


@item("lantern_lamp")
def lantern_lamp(d):
    T = "#3a3432"
    TD = "#221e1c"
    TL = "#5e5650"
    GLOW = "#ffd27a"
    d.shadow(256, 452, 150, 20)
    # ring handle
    d.line(ell(256, 50, 24, 22), 14)
    d.line(ell(256, 50, 24, 22), 6, BRASS)
    # conical top, sooty
    cone = smooth([(150, 176, 'c'), (226, 92), (244, 74, 'c'), (268, 74, 'c'), (286, 92), (362, 176, 'c')])
    def cx_(dd):
        dd.fill(ell(256, 110, 60, 40), "#141010", 0.6)
        holes = []
        for k in range(7):
            a = 0.15 + k * 0.7 / 6
            for t in (0.45, 0.75):
                top, bot = (244 + 24 * a, 80), (150 + 212 * a, 172)
                holes.append(lerp(top, bot, t))
        dd.line(dots(holes), 9, GLOW, 0.35)
        dd.line(dots(holes), 4, "#fff3c0")
    d.part(cone, T, extra=cx_, mat="iron", shade=[poly([(256, 70), (370, 180), (300, 180)])], shade_col=TD)
    # brass bands
    d.part(rrect(140, 170, 232, 18, 6), BRASS, sw=6, mat=None, light=[rrect(146, 173, 120, 4, 2)], light_col=GOLD_L)
    # pierced cylinder: stars and one eye picked out in light
    body = rrect(152, 186, 208, 218, 6)
    def bx(dd):
        pts = []
        def cyl(u, y):
            return (256 + 98 * math.sin(u * math.pi / 2 * 0.95), y)
        for (u, v, r) in [(-0.62, 236, 22), (0.6, 244, 18), (-0.5, 352, 18), (0.58, 350, 22), (0.0, 218, 12)]:
            x, y = cyl(u, v)
            for j in range(10):
                a = math.radians(-90 + j * 36)
                rr = r if j % 2 == 0 else r * 0.45
                pts.append((x + rr * math.cos(a) * math.cos(u * 1.3), y + rr * math.sin(a)))
            pts.append((x, y))
        # the eye: an almond of holes with a cluster for the pupil
        for k in range(14):
            t = k / 14.0 * 2 * math.pi
            pts.append((256 + 46 * math.cos(t), 300 + 22 * math.sin(t) * (1 if math.sin(t) > 0 else 1.0)))
        for k in range(6):
            t = k / 6.0 * 2 * math.pi
            pts.append((256 + 9 * math.cos(t), 300 + 9 * math.sin(t)))
        pts.append((256, 300))
        dd.line(dots(pts), 10, GLOW, 0.3)
        dd.line(dots(pts), 4.6, "#fff0b8")
        dd.fill(rrect(152, 186, 208, 30), "#141010", 0.45)
    d.part(body, T, extra=bx, mat="iron", shade=[rrect(320, 180, 50, 230)], shade_col=TD, light=[rrect(164, 200, 8, 190, 4)], light_col=TL)
    # shutter door, hinged on the right, open a crack with light spilling out
    d.fill(poly([(330, 214), (340, 214), (340, 380), (330, 380)]), GLOW, 0.9)
    d.part(poly([(340, 210), (378, 220), (378, 374), (340, 384)]), "#4a4240", sw=6, mat=None, light=[poly([(344, 216), (350, 218), (350, 378), (344, 380)])], light_col=TL)
    for y in (232, 360):
        d.part(rrect(334, y - 7, 12, 14, 3), BRASS, sw=3, mat=None)
    d.part(ell(372, 296, 6, 10), BRASS, sw=4, mat=None)
    # base band + foot
    d.part(rrect(140, 400, 232, 20, 6), BRASS, sw=6, mat=None, light=[rrect(146, 403, 120, 4, 2)], light_col=GOLD_L)
    d.part(rrect(150, 418, 212, 24, 6), T, sw=6, mat=None, shade=[rrect(320, 418, 50, 24)], shade_col=TD)


@item("lantern_minutes")
def lantern_minutes(d):
    L = "#2e2826"
    LD = "#1a1614"
    LL = "#544a44"
    d.shadow(270, 446, 200, 22)
    # cipher slip sticking out of the pages
    slip = poly([(318, 40), (378, 50), (370, 120), (312, 112)])
    def slx(dd):
        for i in range(4):
            y = 58 + i * 13
            out = ""
            for k in range(5):
                out += star(326 + k * 10 + i * 0.8, y + k * 1.4, 3.2)
            dd.fill(out, "#3a3a6a", 0.85)
    d.part(slip, "#f1e6cc", extra=slx, sw=5, mat=None)
    # page block (thickness), back board
    d.part(poly([(116, 86), (396, 86), (426, 108), (426, 432), (146, 432), (116, 410)]), L, sw=6, mat=None)
    pages = poly([(394, 94), (416, 114), (416, 424), (394, 406)])
    d.part(pages, "#efe2c4", sw=4, mat=None, extra=lambda dd: dd.line("".join("M394 %d L416 %d" % (y, y + 18) for y in range(110, 400, 7)), 1, "#b8a07a", 0.8))
    d.part(poly([(126, 406), (394, 406), (416, 424), (148, 424)]), "#e6d6b4", sw=4, mat=None)
    # front cover
    cover = rrect(96, 74, 302, 336, 10)
    def cx_(dd):
        dd.fill(rrect(96, 74, 40, 336), LD)                  # spine hinge
        for y in (130, 220, 310):
            dd.fill(rrect(96, y, 40, 10), LL)
        dd.line(rrect(152, 92, 228, 300, 4), 2.6, GOLD)        # tooled fillets
        dd.line(rrect(162, 102, 208, 280, 3), 1.4, GOLD_D)
    d.part(cover, L, extra=cx_, mat="leather", shade=[rrect(360, 74, 40, 340)], shade_col=LD, light=[rrect(146, 84, 8, 300, 4)], light_col=LL)
    # gilt emblem and stars
    lantern_eye(d, 266, 236, 150, fg=GOLD, bg=L, eye=CREAM, flame=FLAME, ink=LD)
    stars_arc(d, 266, 236, 104, 7, 205, 335, 10, GOLD)
    d.fill(star(266, 348, 12), GOLD)
    # brass corners
    for (x, y, sx, sy) in [(398, 74, -1, 1), (398, 410, -1, -1)]:
        d.part(poly([(x, y), (x + sx * 46, y), (x, y + sy * 46)]), BRASS, sw=5, mat=None)
    # brass clasp wrapping the fore-edge, with its tiny lock
    d.part(rrect(330, 210, 104, 50, 8), L, sw=6, mat="leather")
    d.part(rrect(318, 206, 62, 58, 10), BRASS, sw=6, mat="brass", light=[rrect(324, 212, 40, 6, 3)], light_col=GOLD_L)
    d.fill(ell(349, 228, 6), LD)
    d.fill(poly([(345, 230), (353, 230), (356, 248), (342, 248)]), LD)
    for x, y in ((326, 214), (372, 214), (326, 256), (372, 256)):
        d.fill(ell(x, y, 3), BRASS_D)
