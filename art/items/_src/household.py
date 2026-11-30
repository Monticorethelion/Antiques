"""Round-3 catalogue additions: household appliances, music, lighting, linens, sport and collectables."""
from lib import *

CHROME = "#cdd2d6"
CHROME_D = "#8a9298"
CHROME_L = "#eef2f4"
BRASS = "#d4ac4c"
BRASS_D = "#9c7a2a"
BRASS_L = "#f0d488"
BAKE = "#3a2a24"      # brown-black Bakelite
CREAM = "#f1ead8"
IRON = "#3e3a3a"
IRON_D = "#262222"


def dots(pts):
    """Round dots as tiny stroked segments (zero-length subpaths are dropped by some rasterisers)."""
    return "".join("M%s %sh0.6" % (f(x), f(y)) for x, y in pts)


def ell_rev(cx, cy, rx, ry=None):
    """Ellipse wound the other way, so 'outer + ell_rev' is a ring under the nonzero rule (clip paths)."""
    ry = rx if ry is None else ry
    return "M%s A%s %s 0 1 1 %s A%s %s 0 1 1 %sZ" % (
        P(cx - rx, cy), f(rx), f(ry), P(cx + rx, cy), f(rx), f(ry), P(cx - rx, cy))


def clip_eo(d, path):
    cid = d.uid()
    d.defs.append('<clipPath id="%s"><path d="%s" clip-rule="evenodd"/></clipPath>' % (cid, path))
    d.raw('<g clip-path="url(#%s)">' % cid)


def lerp(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)


def qpt(q, u, v):
    """Bilinear point inside quad q = [top-left, top-right, bottom-right, bottom-left]."""
    return lerp(lerp(q[0], q[1], u), lerp(q[3], q[2], u), v)


def qcell(q, u0, v0, u1, v1):
    return poly([qpt(q, u0, v0), qpt(q, u1, v0), qpt(q, u1, v1), qpt(q, u0, v1)])


def star(cx, cy, r, n=5, inner=0.45, a0=-90):
    pts = []
    for j in range(n * 2):
        rr = r if j % 2 == 0 else r * inner
        a = math.radians(a0 + j * 180.0 / n)
        pts.append((cx + rr * math.cos(a), cy + rr * math.sin(a)))
    return poly(pts)


def scribble(x, y, w, h=8, n=None, seed=0):
    """A handwritten-looking line of loops (titles, names) as one open path."""
    r = random.Random(seed)
    n = n or max(3, int(w / 9))
    pts = []
    for i in range(n + 1):
        t = i / float(n)
        pts.append((x + w * t + r.uniform(-1.5, 1.5), y + (h * (0.5 if i % 2 else -0.5)) * r.uniform(0.5, 1.1)))
    return smooth(pts, closed=False)


def cloth_cord(d, pts, col="#8a6a4a", dark="#5a3e28"):
    c = smooth(pts, closed=False)
    d.line(c, 12)
    d.line(c, 6, col)
    d.dash(c, 5, dark, "2.5 5", 0.75)


# --- kitchen appliances -------------------------------------------------------------------------
@item("stand_mixer")
def stand_mixer(d):
    M = "#a3d4bd"
    MD = "#6a9f88"
    ML = "#d4f0e2"
    d.shadow(256, 448, 210, 22)
    cloth_cord(d, [(418, 172), (452, 196), (466, 262), (444, 330), (462, 398), (494, 432)])
    # base plate
    base = smooth([(66, 440, 'c'), (70, 408), (100, 394), (424, 394), (448, 408), (450, 440, 'c')])
    d.part(base, M, auto=(10, 6), shade_col=MD)
    # pillar at the back
    col = smooth([(340, 400, 'c'), (346, 270), (352, 196, 'c'), (414, 196, 'c'), (422, 270), (428, 400, 'c')])
    d.part(col, M, shade=[rrect(396, 190, 40, 220)], shade_col=MD, light=[rrect(358, 226, 9, 150, 4)], light_col=ML)
    # turntable
    d.part(ell(208, 398, 96, 14), CHROME_D, sw=6, mat=None)
    # bowl interior (rim) then beaters then bowl front
    d.part(ell(208, 288, 120, 22), "#7c858c", sw=6, mat=None,
           extra=lambda dd: dd.fill(ell(214, 296, 108, 16), "#5f676d"))
    for x in (186, 230):
        d.line("M%d 222 L%d 318" % (x, x), 12)
        d.line("M%d 222 L%d 318" % (x, x), 5, CHROME)
        d.part(smooth([(x - 15, 300), (x, 268), (x + 15, 300), (x + 11, 322), (x - 11, 322)]), CHROME, sw=5, mat=None)
    front = [p for p in arc_pts(208, 288, 120, 22, 180, 0, 14)]
    front[0] = front[0] + ('c',)
    front[-1] = front[-1] + ('c',)
    bowl = smooth(front + [(320, 330), (290, 372), (254, 396, 'c'), (162, 396, 'c'), (126, 372), (96, 330)])
    def bx(dd):
        dd.fill(smooth([(150, 312), (190, 318), (178, 380), (150, 368)]), "#f3c27a", 0.35)   # warm window reflection
        dd.fill(rrect(118, 300, 10, 60, 5), "#ffffff", 0.7)
    d.part(bowl, CHROME, auto=(16, 4), shade_col=CHROME_D, mat="chrome", extra=bx)
    # motor head
    head = smooth([(122, 224, 'c'), (104, 182), (124, 132), (196, 106), (330, 100), (408, 116), (436, 158), (430, 214, 'c')])
    def hx(dd):
        dd.fill(rrect(100, 204, 340, 24), MD)
        dd.fill(smooth([(116, 160), (180, 150), (430, 150), (430, 168), (180, 170), (112, 176)]), CHROME)
        dd.fill(smooth([(116, 160), (180, 150), (430, 150), (430, 155), (180, 156), (114, 166)]), "#ffffff", 0.7)
        for y in (180, 192):
            dd.line("M392 %d L418 %d" % (y, y), 4, MD)
    d.part(head, M, extra=hx, light=[smooth([(130, 140), (196, 116), (300, 110), (200, 128), (140, 150)])], light_col=ML)
    d.part(rrect(178, 214, 62, 14, 5), CHROME, sw=5, mat=None)
    # ten-step speed dial on the side of the head
    def dx(dd):
        for i in range(10):
            a = math.radians(-210 + i * 26)
            dd.line("M%s %s L%s %s" % (f(316 + 17 * math.cos(a)), f(132 + 17 * math.sin(a)), f(316 + 23 * math.cos(a)), f(132 + 23 * math.sin(a))), 2.4, INK)
    d.part(ell(316, 132, 27), CREAM, extra=dx, sw=6, mat=None)
    d.part(ell(316, 132, 11), CHROME, sw=4, mat=None)
    d.line("M316 132 L330 118", 5, "#c8473a")


@item("chrome_toaster")
def chrome_toaster(d):
    d.shadow(256, 446, 210, 22)
    # black Bakelite base with feet
    d.part(rrect(92, 392, 328, 34, 12), BAKE, sw=7, mat=None, light=[rrect(104, 396, 300, 5, 2)], light_col="#6a5448")
    for x in (116, 396):
        d.part(ell(x, 432, 20, 10), BAKE, sw=5, mat=None)
    d.mark("M226 412 L286 412 M234 418 L278 418", 2, 0.6)        # stamped patent plate
    # side handles (Bakelite loops)
    for s in (-1, 1):
        x = 256 + s * 172
        h = smooth([(x - s * 14, 210, 'c'), (x + s * 28, 214), (x + s * 34, 270), (x + s * 28, 326), (x - s * 14, 330, 'c'),
                    (x - s * 14, 308, 'c'), (x + s * 12, 304), (x + s * 14, 270), (x + s * 12, 236), (x - s * 14, 232, 'c')])
        d.part(h, BAKE, sw=7, mat=None, light=[ell(x + s * 22, 250, 4, 18)], light_col="#7a6052")
    body = smooth([(108, 398, 'c'), (100, 220), (118, 150), (176, 120), (336, 120), (394, 150), (412, 220), (404, 398, 'c')])
    def ex(dd):
        # streamline speed bands along the top
        for i, y in enumerate((148, 162, 176)):
            dd.fill(rrect(120 + i * 6, y, 272 - i * 12, 5, 2.5), CHROME_D, 0.8)
        dd.fill(smooth([(150, 126), (200, 116), (230, 118), (180, 140)]), "#ffffff", 0.7)
        # golden-hour reflections + the stretched face of whoever looks in
        dd.fill(poly([(124, 400), (150, 400), (190, 200), (164, 200)]), "#f6c77a", 0.35)
        dd.fill(ell(330, 290, 22, 46), "#e9b08a", 0.35)
    d.part(body, CHROME, extra=ex, shade=[rrect(368, 110, 60, 300)], shade_col=CHROME_D, mat="chrome")
    # fold-down door: hinge at the bottom, deco sunburst, Bakelite pull knob
    door = rrect(150, 204, 212, 176, 22)
    def dx(dd):
        for k in range(9):
            a = math.radians(200 + k * 17.5)
            dd.line("M256 372 L%s %s" % (f(256 + 160 * math.cos(a)), f(372 + 160 * math.sin(a))), 3, CHROME_D, 0.75)
        dd.fill(ell(256, 372, 46, 30), CHROME_L)
        dd.line(ell(256, 372, 46, 30), 3, CHROME_D, 0.8)
        dd.fill(poly([(170, 380), (190, 380), (226, 204), (206, 204)]), "#ffffff", 0.45)
    d.part(door, CHROME, extra=dx, auto=(8, 6), shade_col=CHROME_D, mat="chrome")
    d.line("M160 382 L352 382", 5)
    for x in (176, 336):
        d.part(rrect(x - 12, 374, 24, 14, 5), CHROME_D, sw=4, mat=None)
    d.part(rrect(234, 214, 44, 26, 10), BAKE, sw=6, mat=None, light=[rrect(240, 218, 28, 5, 2)], light_col="#7a6052")


# --- clocks & tech --------------------------------------------------------------------------------
@item("desk_fan")
def desk_fan(d):
    d.shadow(256, 450, 170, 20)
    cx, cy, R = 236, 206, 150
    # cast-iron base and stem
    base = lathe([(36, 368), (70, 384), (124, 420), (130, 446, 'c')], cx=256)
    d.part(base, IRON, auto=(12, 6), shade_col=IRON_D, mat="iron", light=[ell(212, 392, 40, 8)], light_col="#6a6464")
    d.part(rrect(242, 300, 28, 80, 6), IRON, sw=6, shade=[rrect(260, 300, 12, 80)], shade_col=IRON_D)
    # motor + oscillating gear housing behind the cage
    d.part(ell(316, 214, 74, 70), IRON, auto=(12, 8), shade_col=IRON_D, mat="iron")
    d.part(smooth([(330, 150), (372, 118), (412, 128), (424, 166), (400, 196), (352, 192)]), BRASS, auto=(8, 6), shade_col=BRASS_D, mat="brass")
    d.part(ell(392, 150, 10), IRON, sw=4)
    d.line("M392 150 L410 118", 7)
    d.line("M392 150 L410 118", 3, CHROME)
    # yoke
    d.line(smooth([(256, 304), (300, 296), (330, 270)], closed=False), 18)
    d.line(smooth([(256, 304), (300, 296), (330, 270)], closed=False), 9, IRON)
    # four brass blades
    for k in range(4):
        a = 20 + k * 90
        pts = rot([(cx, cy), (cx + 40, cy - 34), (cx + 116, cy - 40), (cx + 128, cy + 4), (cx + 70, cy + 34)], a, cx, cy)
        b = smooth([pts[0] + ('c',)] + pts[1:])
        d.part(b, BRASS, sw=6, shade=[ell(pts[3][0], pts[3][1], 34, 26)], shade_col=BRASS_D,
               light=[ell(pts[1][0], pts[1][1], 16, 8)], light_col=BRASS_L, mat=None)
    # wire cage: rings + spokes
    spokes = "".join("M%s %s L%s %s" % (f(cx + 34 * math.cos(math.radians(a))), f(cy + 34 * math.sin(math.radians(a))),
                                         f(cx + R * math.cos(math.radians(a))), f(cy + R * math.sin(math.radians(a)))) for a in range(0, 360, 20))
    rings = ell(cx, cy, 100) + ell(cx, cy, 56)
    d.line(spokes + rings, 5.5, INK, 0.9)
    d.line(spokes + rings, 2.6, BRASS_L)
    d.line(ell(cx, cy, R), 16)
    d.line(ell(cx, cy, R), 8, BRASS)
    d.line(smooth(arc_pts(cx, cy, R, R, 190, 260, 6), closed=False), 3, "#fff3c0", 0.9)
    # hub badge
    d.part(ell(cx, cy, 32), BRASS, auto=(5, 5), shade_col=BRASS_D, sw=6)
    d.part(ell(cx, cy, 18), IRON, sw=4, extra=lambda dd: dd.fill(ell(cx - 5, cy - 5, 5), "#ffffff", 0.4))


@item("transistor_radio")
def transistor_radio(d):
    T = "#3f9f9a"
    TD = "#2a7470"
    TL = "#72c4bd"
    GOLD = "#d9b356"
    d.shadow(256, 446, 150, 20)
    # leather wrist strap
    strap = smooth([(166, 110), (120, 70), (88, 100), (96, 170), (128, 196)], closed=False)
    d.line(strap, 22)
    d.line(strap, 13, "#8a4a2a")
    d.line(strap, 2.4, "#c07a4a", 0.8)
    # thumbwheel tuning knob on the right edge
    d.part(rrect(362, 136, 36, 84, 14), GOLD, sw=6, mat="brass",
           extra=lambda dd: [dd.line("M362 %d L398 %d" % (y, y), 2.4, "#a07e2e") for y in range(146, 216, 8)])
    case = rrect(130, 92, 252, 344, 34)
    def ex(dd):
        dd.fill(rrect(130, 92, 252, 150), CREAM)                      # two-tone: ivory upper half
        dd.fill(rrect(130, 236, 252, 10), TD)
        dd.fill(rrect(130, 396, 252, 40), TD)
        dd.fill(rrect(146, 108, 14, 120, 7), "#ffffff", 0.7)
    d.part(case, T, extra=ex, shade=[rrect(352, 92, 40, 360)], shade_col=TD, light=[rrect(146, 260, 12, 120, 6)], light_col=TL, mat="plastic")
    # round tuning dial, numbers round the rim, red pointer
    def dw(dd):
        for i in range(12):
            a = math.radians(-90 + i * 30)
            dd.line("M%s %s L%s %s" % (f(306 + 36 * math.cos(a)), f(166 + 36 * math.sin(a)), f(306 + 44 * math.cos(a)), f(166 + 44 * math.sin(a))), 3 if i % 3 else 5, INK)
        dd.fill(ell(296, 154, 18, 10), "#ffffff", 0.6)
    d.part(ell(306, 166, 52), "#f6e7b8", extra=dw, sw=6, mat=None)
    d.part(ell(306, 166, 18), "#c9c2b2", sw=4, mat=None)
    d.line("M306 166 L282 128", 5, "#c8473a")
    # volume wheel + brand badge
    d.part(ell(194, 160, 26), "#d9b356", sw=6, mat=None, extra=lambda dd: dd.line(ell(194, 160, 18), 2, "#a07e2e"))
    d.line(smooth([(168, 214), (190, 206), (210, 216), (236, 204), (254, 212)], closed=False), 4, "#c8473a")
    # gold perforated grille
    def gx(dd):
        pts = [(178 + c * 16 + (8 if r % 2 else 0), 270 + r * 15) for r in range(8) for c in range(10) if 178 + c * 16 + (8 if r % 2 else 0) < 340]
        dd.line(dots(pts), 7, "#6a4e18", 0.9)
        dd.fill(poly([(168, 380), (196, 380), (240, 262), (212, 262)]), "#fff3c0", 0.35)
    d.part(rrect(164, 256, 184, 132, 16), GOLD, extra=gx, sw=6, mat="brass")
    # model-number plate
    d.part(rrect(220, 402, 72, 22, 5), "#c9c2b2", sw=4, mat=None)
    d.mark("M230 413 L248 413 M254 413 L282 413", 2, 0.6)


@item("record_player")
def record_player(d):
    TW = "#c7b08a"
    TWD = "#97805e"
    LTH = "#6a3e2a"
    LTH_D = "#4a2a1c"
    d.shadow(256, 448, 220, 22)
    # lid standing open behind, speaker in the lid
    d.part(rrect(202, 22, 108, 26, 12), LTH, sw=7, mat=None)
    def lx(dd):
        dd.fill(rrect(84, 40, 344, 16), LTH)
        dd.fill(rrect(84, 214, 344, 30), LTH)
        dd.fill(rrect(84, 40, 18, 210), LTH)
        dd.fill(rrect(410, 40, 18, 210), LTH)
    d.part(rrect(84, 40, 344, 210, 18), TW, extra=lx, mat="fabric", shade=[rrect(380, 40, 60, 210)], shade_col=TWD)
    def sx(dd):
        pts = [(186 + c * 12 + (6 if r % 2 else 0), 72 + r * 11) for r in range(14) for c in range(13)
               if (186 + c * 12 + (6 if r % 2 else 0) - 256) ** 2 + (72 + r * 11 - 140) ** 2 < 66 ** 2]
        dd.line(dots(pts), 3, "#c9a04a", 0.7)
    d.part(ell(256, 140, 74), "#4a3a30", extra=sx, sw=6, mat=None)
    d.line(ell(256, 140, 80), 6, "#d4ac4c")
    # case base: deck seen from above, tweed front
    deck = poly([(86, 248), (426, 248), (452, 318), (60, 318)])
    d.part(deck, LTH, sw=7, mat=None)
    d.part(poly([(100, 254), (412, 254), (434, 312), (78, 312)]), "#d8cfbe", sw=5, mat=None)
    d.part(ell(214, 284, 116, 26), "#8a9298", sw=5, mat=None)
    def rx(dd):
        dd.line(ell(212, 282, 84, 18) + ell(212, 282, 62, 13), 1.6, "#5a5a5a", 0.9)
        dd.fill(smooth([(130, 280), (170, 268), (200, 266), (160, 276)]), "#ffffff", 0.35)
        dd.fill(ell(212, 282, 30, 7), "#c8473a")
        dd.fill(ell(212, 281, 3, 2), CHROME_L)
    d.part(ell(212, 282, 104, 22), "#1e1a1a", extra=rx, sw=5, mat=None)
    # tonearm + speed selector (33 / 45 / 78)
    d.part(ell(372, 270, 16, 8), CHROME, sw=4, mat=None)
    d.line(smooth([(372, 268), (340, 266), (292, 276)], closed=False), 11)
    d.line(smooth([(372, 268), (340, 266), (292, 276)], closed=False), 5, CHROME)
    d.part(rrect(276, 270, 24, 12, 3), "#2a2a2a", sw=4, mat=None)
    d.part(ell(396, 298, 18, 9), "#2a2a2a", sw=4, mat=None)
    for k, a in enumerate((200, 250, 300)):
        d.fill(ell(396 + 28 * math.cos(math.radians(a)), 298 + 14 * math.sin(math.radians(a)), 3), INK)
    d.line("M396 298 L382 290", 3, CHROME_L)
    # tweed front with leatherette piping and two luggage latches
    def fx(dd):
        dd.fill(rrect(60, 316, 392, 14), LTH)
        dd.fill(rrect(60, 412, 392, 24), LTH)
        dd.line(rrect(70, 334, 372, 72, 6), 2, LTH_D, 0.6)
    d.part(rrect(60, 316, 392, 120, 14), TW, extra=fx, mat="fabric", shade=[rrect(400, 310, 60, 130)], shade_col=TWD)
    for x in (140, 372):
        d.part(rrect(x - 20, 316, 40, 34, 6), "#d4ac4c", sw=5, mat="brass",
               extra=lambda dd, x=x: dd.fill(rrect(x - 8, 330, 16, 8, 3), "#9c7a2a"))


# --- paper / music ---------------------------------------------------------------------------------
@item("jazz_records")
def jazz_records(d):
    K = "#c49a62"
    KD = "#93703e"
    d.shadow(256, 450, 210, 22)
    # back flap of the box
    d.part(poly([(96, 250), (416, 250), (432, 200), (110, 196)]), KD, sw=6, mat=None)
    # sleeve tops standing in the box (back to front) + one record half out
    sleeves = [(128, 120, -4, "#e9dcc0"), (150, 104, 3, "#f3ecda"), (118, 140, -2, "#d8c2a0"), (160, 150, 5, "#efe2c2")]
    for i, (x, y, a, col) in enumerate(sleeves):
        if i == 2:
            def rex(dd):
                dd.line(ell(300, 210, 70) + ell(300, 210, 52), 1.6, "#5a5a5a", 0.9)
                dd.fill(smooth([(250, 160), (290, 146), (320, 150), (270, 170)]), "#ffffff", 0.35)
                dd.fill(ell(300, 210, 26), "#2f5f8a")
                dd.fill(ell(300, 210, 3), "#d8cfbe")
            d.part(ell(300, 210, 100), "#1e1a1a", extra=rex, sw=6, mat=None)
        pts = rot([(x, y), (x + 260, y), (x + 260, 430), (x, 430)], a, x + 130, 430)
        def sx(dd, x=x, y=y, i=i):
            dd.line(scribble(x + 24, y + 22, 120, 9, seed=i), 3, "#3a3a6a", 0.85)
            dd.fill(ell(x + 130, y + 136, 34), dk(col, 0.25))
        d.part(poly(pts), col, extra=sx, sw=6, mat=None)
    # the front sleeve, pulled up and leaning forward: hole shows the label, title in ink
    fq = rot([(150, 168), (380, 168), (388, 420), (142, 420)], -6, 266, 300)
    def fx(dd):
        c = qpt(fq, 0.5, 0.52)
        dd.fill(ell(c[0], c[1], 44), "#1e1a1a")
        dd.fill(ell(c[0], c[1], 22), "#c8473a")
        dd.fill(ell(c[0], c[1], 3), "#d8cfbe")
        t = qpt(fq, 0.12, 0.13)
        dd.line(scribble(t[0], t[1], 132, 12, seed=9), 3.5, "#3a3a6a", 0.9)
        t = qpt(fq, 0.15, 0.22)
        dd.line(scribble(t[0], t[1], 80, 8, seed=4), 2.6, "#3a3a6a", 0.75)
        dd.fill(poly([qpt(fq, 0.6, 0), qpt(fq, 1, 0), qpt(fq, 1, 0.4)]), "#ffffff", 0.18)
    d.part(poly(fq), "#f6efdc", extra=fx, sw=6, mat="paper")
    # cardboard box front
    box = poly([(84, 330), (428, 330), (420, 440), (92, 440)])
    def bx(dd):
        dd.fill(rrect(84, 330, 344, 14), lt(K, 0.25))
        dd.fill(rrect(200, 360, 112, 46, 4), "#efe2c2")
        dd.line(scribble(214, 382, 84, 10, seed=7), 3, INK, 0.8)
        dd.fill(rrect(84, 420, 344, 20), KD, 0.6)
    d.part(box, K, extra=bx, shade=[rrect(380, 320, 60, 130)], shade_col=KD, mat="paper")
    d.part(poly([(84, 330), (110, 330), (60, 262), (40, 272)]), lt(K, 0.1), sw=6, mat=None)
    d.part(poly([(428, 330), (402, 330), (452, 266), (474, 278)]), KD, sw=6, mat=None)


@item("parlor_violin")
def parlor_violin(d):
    V = "#c0682a"
    VD = "#7e3c14"
    VL = "#e8a050"
    EB = "#221c1a"
    d.shadow(256, 450, 220, 24)
    d.raw('<g transform="translate(256 250) rotate(-40) scale(0.8) translate(-256 -256)">')
    # shaped case with green plush lining
    case = lathe([(40, 0), (74, 30), (84, 150), (148, 250), (160, 360), (146, 476), (100, 512, 'c')], cx=256)
    d.part(case, "#2e2420", sw=8, mat="leather")
    lining = lathe([(30, 16), (60, 40), (70, 150), (134, 252), (144, 360), (132, 466), (92, 496, 'c')], cx=256)
    d.part(lining, "#3c6a52", sw=5, mat="felt", auto=(14, 0), shade_col="#2a4c3a")
    # accessory pocket with a cake of rosin
    d.part(rrect(158, 150, 60, 52, 8), "#2f5844", sw=4, mat=None)
    d.part(ell(188, 176, 18, 14), "#d08a2a", sw=4, mat=None, hi=[(ell(182, 170, 6, 4), "#ffe0a0", 0.8)])
    # bow (hair long gone): bare stick, frog with pearl eye, ivory tip
    d.line("M330 40 L344 480", 9)
    d.line("M330 40 L344 480", 4, "#7a3a1c")
    d.part(rrect(328, 400, 26, 46, 4), EB, sw=4, mat=None, hi=[(ell(341, 418, 5), "#e8e0d0")])
    d.part(poly([(326, 34), (340, 34), (338, 56), (330, 56)]), CREAM, sw=4, mat=None)
    # violin: scroll, pegbox, neck
    d.part(ell(256, 54, 20, 22), V, sw=5, mat=None, auto=(4, 3), shade_col=VD,
           extra=lambda dd: dd.line(smooth([(256, 54), (262, 48), (266, 56), (256, 66), (246, 54), (256, 38)], closed=False), 2.4, VD))
    d.part(rrect(244, 70, 24, 66, 8), V, sw=5, mat=None, shade=[rrect(258, 70, 12, 66)], shade_col=VD)
    for y in (84, 112):
        d.part(rrect(224, y - 5, 64, 10, 5), EB, sw=4, mat=None)
    d.part(rrect(244, 134, 24, 80, 4), V, sw=5, mat=None, extra=lambda dd: [dd.line("M%d 134 L%d 214" % (x, x), 1.6, VD, 0.7) for x in (250, 256, 262)])
    body = lathe([(30, 196), (78, 214), (86, 254), (60, 300), (58, 320), (98, 368), (104, 420), (70, 462), (30, 470, 'c')], cx=256)
    def vx(dd):
        dd.line(lathe([(26, 206), (68, 222), (76, 256), (50, 302), (48, 320), (88, 368), (94, 418), (64, 452), (26, 460, 'c')], cx=256), 2, VD, 0.7)
        dd.fill(ell(206, 240, 20, 30), VL, 0.55)
        dd.fill(ell(196, 400, 26, 44), VL, 0.45)
    d.part(body, V, extra=vx, shade=[ell(350, 380, 70, 140)], shade_col=VD, mat="wood")
    # f-holes, with the maker's label glimpsed in one
    for s in (-1, 1):
        x = 256 + s * 34
        fh = smooth([(x - s * 6, 330), (x - s * 2, 352), (x + s * 2, 380), (x + s * 8, 402)], closed=False)
        d.line(fh, 6, EB)
        d.fill(ell(x - s * 6, 330, 4.5), EB)
        d.fill(ell(x + s * 8, 402, 4.5), EB)
    d.fill(rrect(216, 352, 12, 18, 2), CREAM)
    d.line("M219 358 L225 358 M219 363 L224 363", 1.2, INK, 0.7)
    # fingerboard, bridge, tailpiece, strings, chinrest
    d.part(smooth([(246, 134, 'c'), (266, 134, 'c'), (274, 300, 'c'), (238, 300, 'c')]), EB, sw=5, mat=None,
           light=[rrect(248, 140, 4, 150, 2)], light_col="#5a504a")
    d.part(smooth([(226, 444, 'c'), (240, 386), (256, 380), (272, 386), (286, 444, 'c'), (256, 450)]), EB, sw=5, mat=None)
    d.part(rrect(228, 354, 56, 10, 3), "#e8d8b0", sw=4, mat=None)
    for x0, x1 in ((250, 240), (254, 250), (258, 262), (262, 272)):
        d.line("M%d 128 L%d 392" % (x0, x1), 1.4, "#f4ead0")
    d.part(ell(312, 452, 22, 12), EB, sw=4, mat=None)
    d.raw("</g>")


@item("bankers_lamp")
def bankers_lamp(d):
    G = "#2f7a4a"
    GD = "#1f5534"
    GL = "#6cb889"
    d.shadow(256, 448, 170, 20)
    # stepped brass base
    d.part(lathe([(70, 392), (120, 412), (154, 432), (156, 446, 'c')], cx=256), BRASS, auto=(10, 6), shade_col=BRASS_D, mat="brass",
           light=[ell(200, 410, 40, 6)], light_col=BRASS_L)
    d.part(ell(256, 392, 70, 12), BRASS, sw=6, mat=None, light=[ell(236, 388, 34, 4)], light_col=BRASS_L)
    # stem and knuckle
    d.part(rrect(244, 226, 24, 168, 8), BRASS, sw=6, shade=[rrect(258, 226, 12, 170)], shade_col=BRASS_D,
           light=[rrect(248, 232, 4, 150, 2)], light_col=BRASS_L, mat=None)
    d.part(ell(256, 300, 18, 10), BRASS, sw=5, mat=None)
    # pull chain hanging from under the shade
    d.dash("M320 236 L320 318", 8, INK, "0.1 9")
    d.dash("M320 236 L320 318", 4.5, BRASS_L, "0.1 9")
    d.part(ell(320, 330, 10, 13), BRASS, sw=5, mat=None, hi=[(ell(316, 325, 3), "#ffffff", 0.8)])
    # cased-glass shade (green over white)
    shade = smooth([(86, 232, 'c'), (100, 172), (150, 124), (362, 124), (412, 172), (426, 232, 'c')])
    def sx(dd):
        dd.fill(smooth([(110, 180), (150, 138), (300, 132), (180, 150), (124, 196)]), GL, 0.7)
        dd.fill(smooth([(130, 168), (160, 144), (220, 138), (160, 154)]), "#ffffff", 0.6)
        dd.fill(rrect(80, 214, 360, 22), GD)
    d.part(shade, G, extra=sx, shade=[ell(400, 210, 80, 70)], shade_col=GD, mat="glass")
    # white inner casing showing at the rim, the maker's stamp on it
    d.part(smooth([(86, 230, 'c'), (426, 230, 'c'), (414, 246), (256, 254), (98, 246)]), "#f4efe2", sw=6, mat=None,
           shade=[rrect(256, 240, 170, 20)], shade_col="#ddd5c0")
    d.mark("M380 239 L396 241 M384 236 L392 244", 1.6, 0.6)
    for x in (100, 412):
        d.part(rrect(x - 8, 220, 16, 22, 3), BRASS, sw=4, mat=None)


@item("hurricane_lamp")
def hurricane_lamp(d):
    MG = "#f3e2c6"
    MGD = "#cfae86"
    d.shadow(256, 450, 140, 18)

    def roses(dd, pts):
        for x, y, r in pts:
            for a in (-40, 200):
                lp = rot([(x, y), (x + r * 1.1, y - r * 0.4), (x + r * 2, y), (x + r * 1.1, y + r * 0.4)], a, x, y)
                dd.fill(smooth([lp[0] + ('c',), lp[1], lp[2] + ('c',), lp[3]]), "#5e8a4a")
            dd.fill(ell(x, y, r), "#c4474a")
            dd.fill(ell(x - r * 0.15, y - r * 0.15, r * 0.65), "#e0707a")
            dd.line(smooth([(x - r * 0.3, y), (x, y - r * 0.3), (x + r * 0.3, y), (x, y + r * 0.2)], closed=False), 2, "#9a2a3a", 0.8)
    # brass foot
    d.part(lathe([(56, 424), (80, 436), (82, 446, 'c')], cx=256), BRASS, sw=6, mat="brass", auto=(6, 3), shade_col=BRASS_D)
    # painted font (base ball)
    base = lathe([(52, 296), (104, 324), (118, 366), (100, 408), (56, 428, 'c')], cx=256)
    d.part(base, MG, extra=lambda dd: roses(dd, [(220, 360, 18), (300, 376, 14), (176, 384, 10)]),
           auto=(16, 8), shade_col=MGD, mat="glaze", hi=[(ell(196, 330, 10, 16), "#ffffff", 0.6)])
    # brass collar + burner with wick wheel
    d.part(rrect(192, 272, 128, 28, 8), BRASS, sw=6, mat=None, shade=[rrect(290, 270, 34, 32)], shade_col=BRASS_D,
           light=[rrect(200, 276, 50, 5, 2)], light_col=BRASS_L)
    d.line("M320 286 L346 286", 8)
    d.part(ell(352, 286, 9, 16), BRASS, sw=5, mat=None,
           extra=lambda dd: [dd.line("M%d 272 L%d 300" % (x, x), 1.6, BRASS_D) for x in (346, 352, 358)])
    # chimney showing at the top of the globe
    d.part(lathe([(20, 34), (24, 50), (30, 84, 'c')], cx=256), "#e8eef0", sw=5, mat="glass",
           hi=[(rrect(240, 36, 5, 40, 2), "#ffffff", 0.8)])
    # painted globe, lit from within
    globe = lathe([(40, 70), (78, 92), (114, 160), (108, 226), (66, 274, 'c')], cx=256)
    def gx(dd):
        dd.fill(ell(256, 190, 70, 72), "#ffd890", 0.55)
        dd.fill(ell(256, 200, 36, 40), "#fff0c0", 0.5)
        roses(dd, [(196, 176, 26), (310, 152, 20), (282, 232, 16), (214, 112, 12)])
        dd.fill(ell(180, 130, 12, 30), "#ffffff", 0.55)
    d.part(globe, MG, extra=gx, auto=(18, 8), shade_col=MGD, mat="glaze")


# --- linens ---------------------------------------------------------------------------------------
QUILT = ["#d77a6a", "#e8c45a", "#7aa8c8", "#8ab87a", "#e8a0b0", "#b8a8dc", "#f0e4c8", "#e89a5a", "#6aa8a0"]


@item("patchwork_quilt")
def patchwork_quilt(d):
    rng = random.Random(7)
    d.shadow(256, 444, 220, 22)
    # three folded layers seen from the front, each a strip of patches
    for k, y in enumerate((388, 340, 292)):
        lay = smooth([(56, y - 6, 'c'), (456, y - 6, 'c'), (466, y + 20), (452, y + 48, 'c'), (60, y + 48, 'c'), (46, y + 20)])
        def lx(dd, y=y, k=k):
            for i in range(10):
                c = QUILT[(i * 4 + k * 3) % len(QUILT)]
                dd.fill(rrect(46 + i * 42, y - 8, 42, 60), c)
                if (i + k) % 2:
                    dd.line(dots([(52 + i * 42 + (j % 4) * 10, y + 2 + (j // 4) * 12) for j in range(16)]), 3, "#ffffff", 0.6)
            dd.dash("M46 %s L466 %s" % (f(y + 2), f(y + 2)), 1.6, INK, "3 4", 0.5)
            dd.fill(rrect(40, y + 30, 440, 30), "#2a1810", 0.25)
        d.part(lay, QUILT[k], extra=lx, mat="fabric")
    # top face: the patchwork grid in perspective
    q = [(96, 120), (416, 120), (456, 292), (56, 292)]
    def tx(dd):
        cols, rows = 7, 4
        for r in range(rows):
            for c in range(cols):
                col = QUILT[(r * 5 + c * 2) % len(QUILT)]
                dd.fill(qcell(q, c / cols, r / rows, (c + 1) / cols, (r + 1) / rows), col)
                if (r + c) % 3 == 0:     # feedsack prints: tiny florets
                    for j in range(3):
                        p = qpt(q, (c + rng.uniform(0.2, 0.8)) / cols, (r + rng.uniform(0.2, 0.8)) / rows)
                        dd.fill(ell(p[0], p[1], 4), "#ffffff", 0.7)
                        dd.fill(ell(p[0], p[1], 1.6), "#c8473a", 0.8)
                elif (r + c) % 3 == 1:
                    pts = [qpt(q, (c + (j % 4 + 0.5) / 4) / cols, (r + (j // 4 + 0.5) / 3) / rows) for j in range(12)]
                    dd.line(dots(pts), 3, dk(col, 0.4), 0.6)
        seams = ""
        for c in range(1, cols):
            seams += "M%s L%s" % (P(*qpt(q, c / cols, 0)), P(*qpt(q, c / cols, 1)))
        for r in range(1, rows):
            seams += "M%s L%s" % (P(*qpt(q, 0, r / rows)), P(*qpt(q, 1, r / rows)))
        dd.line(seams, 2.2, dk("#a88a6a", 0.3), 0.7)
        dd.dash(seams, 1.4, "#fff8e8", "3 4", 0.8)
        # a name stitched in red thread in the corner
        a = qpt(q, 0.76, 0.86)
        dd.line(scribble(a[0], a[1], 64, 9, seed=3), 2.4, "#b02a2a", 0.95)
        dd.fill(poly([q[0], q[1], qpt(q, 1, 0.25), qpt(q, 0, 0.25)]), "#fff4dc", 0.12)
    d.part(smooth([q[0] + ('c',), (256, 114), q[1] + ('c',), q[2] + ('c',), q[3] + ('c',)]), QUILT[6], extra=tx, mat="fabric")
    # binding along the folded edge
    d.line("M56 292 L456 292", 7, "#c8473a")


def scallops(A, B, n, depth, out_sign=1):
    """Points along A->B with n round scallops bulging to one side (junctions are sharp)."""
    dx, dy = B[0] - A[0], B[1] - A[1]
    ln = math.hypot(dx, dy)
    nx, ny = -dy / ln * out_sign, dx / ln * out_sign
    pts = []
    for i in range(n):
        for k, t in enumerate((0.0, 0.2, 0.5, 0.8)):
            tt = (i + t) / n
            h = depth * math.sin(math.pi * t)
            p = (A[0] + dx * tt + nx * h, A[1] + dy * tt + ny * h)
            pts.append(p + (('c',) if k == 0 else ()))
    return pts


@item("lace_tablecloth")
def lace_tablecloth(d):
    L = "#f4eedc"
    LD = "#d9ccae"
    LT = "#fffaf0"
    d.shadow(256, 446, 220, 22)
    # folded layers
    for k, y in enumerate((338, 298)):
        lay = smooth([(58, y - 4, 'c'), (454, y - 4, 'c'), (466, y + 18), (452, y + 42, 'c'), (60, y + 42, 'c'), (46, y + 18)])
        d.part(lay, L, sw=6, mat="fabric", shade=[rrect(40, y + 26, 440, 24)], shade_col=LD,
               extra=lambda dd, y=y: dd.dash("M60 %s L452 %s" % (f(y + 14), f(y + 14)), 4, "#bfb090", "1.4 4", 0.9))
    q = [(100, 110), (412, 110), (456, 298), (56, 298)]
    def tx(dd):
        # drawn-thread border: a band of fine pulled-thread bars, framed by hem lines
        band = poly([qpt(q, 0.08, 0.12), qpt(q, 0.92, 0.12), qpt(q, 0.92, 0.88), qpt(q, 0.08, 0.88)])
        dd.line(band, 12, "#ebe3cc")
        dd.dash(band, 10, "#c9b994", "1.6 3.2", 0.8)
        dd.line(poly([qpt(q, 0.05, 0.06), qpt(q, 0.95, 0.06), qpt(q, 0.95, 0.94), qpt(q, 0.05, 0.94)]), 1.6, "#bfae8a", 0.9)
        # embroidered sprays: forget-me-nots with leaves
        for u, v, s in ((0.3, 0.42, 1.0), (0.5, 0.56, 1.25), (0.7, 0.42, 1.0)):
            x, y = qpt(q, u, v)
            dd.line(smooth([(x - 34 * s, y + 12 * s), (x - 18 * s, y + 2 * s), (x - 6 * s, y + 8 * s)], closed=False)
                    + smooth([(x + 34 * s, y + 12 * s), (x + 18 * s, y + 2 * s), (x + 6 * s, y + 8 * s)], closed=False), 3, "#7aa86a")
            for a in range(0, 360, 60):
                dd.fill(ell(x + 10 * s * math.cos(math.radians(a)), y + 7 * s * math.sin(math.radians(a)), 6 * s, 5 * s), "#9ab8dc")
            dd.fill(ell(x, y, 4.5 * s), "#e8c45a")
        # faint tea stain near a corner
        x, y = qpt(q, 0.84, 0.74)
        dd.line(ell(x, y, 22, 13), 4, "#b88a50", 0.35)
        dd.fill(ell(x - 2, y + 1, 19, 11), "#c8a070", 0.18)
    d.part(poly(q), L, extra=tx, mat="fabric", light=[poly([q[0], q[1], qpt(q, 1, 0.2), qpt(q, 0, 0.2)])], light_col=LT)
    # a lace corner falling over the front: round scallops and openwork
    A, B, C = (164, 296), (348, 296), (256, 452)
    shape = smooth([A + ('c',), B + ('c',)] + scallops(B, C, 5, 12, -1)[1:] + scallops(C, A, 5, 12, -1))
    def fx(dd):
        holes = []
        for r in range(5):
            for c in range(5 - r):
                holes.append((256 + (c - (4 - r) / 2.0) * 28, 326 + r * 24))
        dd.line(dots(holes), 13, "#d8cba8")
        dd.line(dots(holes), 6, "#a8987a")
        dd.dash(smooth([(176, 312), (336, 312)], closed=False), 4, "#b8a884", "1.6 3.2")
        dd.fill(poly([A, B, (340, 318), (172, 318)]), "#2a1810", 0.14)
    d.part(shape, LT, extra=fx, sw=6, mat=None, shade=[poly([(256, 296), (360, 296), (256, 460)])], shade_col="#ece2c8")


# --- sport & games ------------------------------------------------------------------------------
@item("baseball_glove")
def baseball_glove(d):
    L = "#b8783e"
    LD = "#7e4a22"
    LL = "#dca06a"
    LACE = "#d9b07a"
    d.shadow(256, 450, 170, 22)
    # four split fingers
    fingers = [(184, 96, -16, 32), (232, 64, -5, 33), (282, 70, 6, 32), (328, 104, 17, 29)]
    for i, (x, y, a, w) in enumerate(fingers):
        pts = rot([(x - w, 280, 'c'), (x - w, y + w), (x, y), (x + w, y + w), (x + w, 280, 'c')], a, x, 280)
        def fx(dd, x=x, y=y, a=a):
            seam = rot([(x, y + 26), (x, 250)], a, x, 280)
            dd.dash("M%s L%s" % (P(*seam[0]), P(*seam[1])), 2.4, LD, "4 5", 0.9)
        d.part(smooth(pts), L if i % 2 else lt(L, 0.06), extra=fx, shade=[ell(x + w, 200, w * 0.6, 120)], shade_col=LD, mat="leather")
        tip = rot([(x - 12, y + 14), (x + 12, y + 14)], a, x, 280)
        d.line("M%s L%s" % (P(*tip[0]), P(*tip[1])), 6, LACE)
    # web lacing between thumb and index
    for k in range(4):
        y = 200 + k * 26
        d.line("M%d %d L%d %d" % (118, y, 168, y + 10), 9)
        d.line("M%d %d L%d %d" % (118, y, 168, y + 10), 4.5, LACE)
    # thumb
    th = smooth([(150, 360, 'c'), (96, 300), (74, 216), (84, 176), (112, 172), (140, 230), (176, 290)])
    d.part(th, L, auto=(8, 4), shade_col=LD, mat="leather", extra=lambda dd: dd.dash(smooth([(102, 196), (118, 250), (150, 310)], closed=False), 2.4, LD, "4 5", 0.9))
    # palm with a darker pocket and a thin heel roll
    palm = smooth([(140, 260), (256, 244), (372, 262), (380, 340), (352, 400), (256, 420), (162, 404), (130, 340)])
    def px(dd):
        dd.fill(ell(262, 318, 78, 56), LD, 0.5)
        dd.fill(ell(250, 306, 50, 34), LL, 0.25)
        dd.line(smooth([(160, 376), (256, 392), (352, 376)], closed=False), 2.4, LD, 0.8)
    d.part(palm, L, extra=px, shade=[ell(380, 360, 60, 90)], shade_col=LD, mat="leather")
    # wrist strap with the player's name burned in, snap button
    strap = smooth([(150, 386, 'c'), (362, 386, 'c'), (368, 440, 'c'), (144, 440, 'c')])
    d.part(strap, LD, sw=6, mat="leather", light=[rrect(156, 392, 200, 5, 2)], light_col=L,
           extra=lambda dd: dd.line(scribble(186, 414, 110, 10, seed=5), 3, "#2a1810", 0.85))
    d.part(ell(334, 413, 12), CHROME, sw=4, mat=None, hi=[(ell(330, 409, 4), "#ffffff", 0.9)])


@item("tennis_racket")
def tennis_racket(d):
    ASH = "#e2c48c"
    ASH_D = "#b08a52"
    PR = "#a86a36"
    PR_D = "#744420"
    d.shadow(256, 450, 200, 22)
    d.raw('<g transform="translate(256 262) rotate(-30) scale(0.84) translate(-256 -262)">')
    cx, cy = 256, 168
    # handle: leather grip and butt cap
    d.part(smooth([(232, 300, 'c'), (280, 300, 'c'), (276, 360), (222, 360)]), ASH, sw=6, mat="wood")
    def gx(dd):
        dd.line("".join("M228 %d L284 %d" % (y, y - 10) for y in range(372, 486, 12)), 2.4, "#3a1e10", 0.7)
    d.part(rrect(228, 350, 56, 136, 12), "#6a3a22", extra=gx, sw=6, mat="leather", shade=[rrect(268, 350, 20, 140)], shade_col="#4a2414")
    d.part(rrect(224, 478, 64, 18, 8), "#2a1a12", sw=5, mat=None)
    # throat arms
    for s in (-1, 1):
        d.line(smooth([(256 + s * 60, 276), (256 + s * 24, 310), (256 + s * 18, 330)], closed=False), 20)
        d.line(smooth([(256 + s * 60, 276), (256 + s * 24, 310), (256 + s * 18, 330)], closed=False), 11, ASH)
    # strings (gut), a few snapped
    inner = ell(cx, cy, 86, 114)
    d.fill(inner, "#2a1810", 0.12)
    d.clip_open(inner)
    vs = "".join("M%d 40 L%d 300" % (x, x) for x in range(172, 346, 17) if x != 240)
    hs = "".join("M150 %d L362 %d" % (y, y) for y in range(60, 290, 17) if y not in (145, 162))
    d.line(vs + hs, 3.4, "#9a7a44")
    d.line(vs + hs, 1.6, "#f4e6c0")
    d.line("M240 40 L240 132 M240 178 L240 300 M150 145 L226 145 M266 145 L362 145", 3.4, "#9a7a44")
    d.line("M240 40 L240 132 M240 178 L240 300 M150 145 L226 145 M266 145 L362 145", 1.6, "#f4e6c0")
    d.clip_close()
    d.line(smooth([(240, 132), (234, 142), (244, 150), (238, 160)], closed=False), 2.4, "#9a7a44")
    d.line(smooth([(226, 145), (234, 138), (230, 128)], closed=False), 2.4, "#9a7a44")
    # laminated frame
    ring = ell(cx, cy, 108, 136) + " " + ell_rev(cx, cy, 86, 114)
    d.raw('<path d="%s" fill="%s" fill-rule="evenodd"/>' % (ring, ASH))
    clip_eo(d, ring)
    d.raw('<path d="%s" fill="none" stroke="%s" stroke-width="2.4" opacity="0.8"/>' % (ell(cx, cy, 101, 129) + ell(cx, cy, 94, 122), ASH_D))
    d.raw('<path d="%s" fill="%s" opacity="0.6"/>' % (ell(cx + 10, cy + 8, 108, 136), ASH_D))
    d.raw('<path d="%s" fill="%s"/>' % (ell(cx - 3, cy - 3, 108, 136), ASH))
    d.raw('<path d="%s" fill="none" stroke="%s" stroke-width="2" opacity="0.8"/>' % (ell(cx, cy, 101, 129) + ell(cx, cy, 94, 122), ASH_D))
    d.clip_close()
    d.raw('<path d="%s" fill="none" stroke="%s" stroke-width="6" stroke-linejoin="round"/>' % (ring, INK))
    # trapezoid press with wing nuts at the corners
    outer = [(128, 22), (384, 22), (334, 318), (178, 318)]
    inner_p = [(156, 48), (356, 48), (314, 292), (198, 292)]
    pr = poly(outer) + poly(inner_p[::-1])
    d.raw('<path d="%s" fill="%s" fill-rule="evenodd"/>' % (pr, PR))
    clip_eo(d, pr)
    d.raw('<path d="%s" fill="%s" fill-rule="evenodd" transform="translate(-6 -6)" opacity="0.5"/>' % (pr, lt(PR, 0.3)))
    d.raw('<path d="%s" fill="%s" fill-rule="evenodd" opacity="0.6" transform="translate(8 6)"/>' % (pr, PR_D))
    d.line("M140 34 L370 34 M200 306 L314 306", 2, PR_D, 0.7)
    d.clip_close()
    d.raw('<path d="%s" fill="none" stroke="%s" stroke-width="6" stroke-linejoin="round" fill-rule="evenodd"/>' % (pr, INK))
    for x, y in [(142, 35), (370, 35), (190, 305), (322, 305)]:
        for s in (-1, 1):
            d.part(smooth([(x, y - 3), (x + s * 22, y - 12), (x + s * 26, y + 2), (x, y + 4)]), CHROME, sw=4, mat=None)
        d.part(ell(x, y, 8), CHROME_D, sw=4, mat=None)
    d.raw("</g>")


@item("board_game")
def board_game(d):
    GR = "#2f5a3e"
    d.shadow(256, 450, 220, 22)
    # box lid, slightly propped
    lid = poly([(62, 86), (450, 70), (456, 344), (56, 352)])
    def lx(dd):
        q = [(80, 104), (432, 90), (436, 326), (76, 334)]
        dd.fill(poly(q), "#f0e2c0")
        sky = [qpt(q, 0.04, 0.2), qpt(q, 0.96, 0.2), qpt(q, 0.96, 0.95), qpt(q, 0.04, 0.95)]
        dd.fill(poly(sky), "#a8c8d8")
        dd.fill(poly([qpt(q, 0.04, 0.62), qpt(q, 0.96, 0.58), qpt(q, 0.96, 0.95), qpt(q, 0.04, 0.95)]), "#6a9a4a")
        # white rail and a hedge jump
        dd.line(smooth([qpt(q, 0.04, 0.66), qpt(q, 0.5, 0.62), qpt(q, 0.96, 0.62)], closed=False), 4, "#ffffff")
        dd.fill(smooth([qpt(q, 0.3, 0.86), qpt(q, 0.35, 0.72), qpt(q, 0.5, 0.7), qpt(q, 0.65, 0.72), qpt(q, 0.7, 0.86)]), "#3a6a32")
        # three jumping horses with jockeys in coloured silks
        for (u, v, s, hc, silk) in [(0.28, 0.58, 1.0, "#6a3a22", "#c8473a"), (0.55, 0.52, 1.1, "#3a2418", "#e8c45a"), (0.78, 0.6, 0.9, "#a0623a", "#3a6ab0")]:
            x, y = qpt(q, u, v)
            body = [(x - 30 * s, y), (x - 10 * s, y - 12 * s), (x + 20 * s, y - 12 * s), (x + 34 * s, y - 30 * s), (x + 46 * s, y - 26 * s),
                    (x + 34 * s, y - 8 * s), (x + 26 * s, y + 6 * s), (x - 24 * s, y + 8 * s)]
            dd.fill(smooth(body), hc)
            dd.line("M%s L%s M%s L%s M%s L%s M%s L%s" % (P(x + 20 * s, y + 4 * s), P(x + 40 * s, y + 14 * s), P(x + 14 * s, y + 6 * s), P(x + 30 * s, y + 22 * s),
                                                          P(x - 20 * s, y + 4 * s), P(x - 40 * s, y + 16 * s), P(x - 24 * s, y + 2 * s), P(x - 44 * s, y + 6 * s)), 4 * s, hc)
            dd.line("M%s L%s" % (P(x - 30 * s, y - 2 * s), P(x - 46 * s, y + 8 * s)), 3 * s, dk(hc, 0.3))
            dd.fill(ell(x + 4 * s, y - 20 * s, 9 * s, 8 * s), silk)
            dd.fill(ell(x + 8 * s, y - 32 * s, 5 * s), silk)
        # banner title + border
        ban = [qpt(q, 0.12, 0.03), qpt(q, 0.88, 0.03), qpt(q, 0.88, 0.17), qpt(q, 0.12, 0.17)]
        dd.fill(poly(ban), "#c8473a")
        a = qpt(q, 0.2, 0.1)
        dd.line(scribble(a[0], a[1], 200, 10, n=14, seed=2), 4, "#f6e7b8")
        dd.line(poly(q), 4, "#c9a04a")
        # taped corner
        dd.fill(poly([(398, 66), (460, 108), (444, 128), (382, 86)]), "#e8cf90", 0.75)
        dd.line("M398 66 L460 108", 2, "#a8884a", 0.6)
    d.part(lid, GR, extra=lx, mat="paper", shade=[poly([(56, 330), (456, 322), (456, 352), (56, 360)])], shade_col=dk(GR, 0.3))
    # six lead horse tokens
    for i in range(6):
        x = 96 + i * 64
        y = 440
        d.part(ell(x, y - 6, 22, 8), "#7e8286", sw=5, mat=None)
        tok = smooth([(x - 16, y - 8, 'c'), (x - 12, y - 30), (x - 16, y - 52), (x - 6, y - 70), (x + 10, y - 72), (x + 22, y - 56),
                      (x + 20, y - 48), (x + 6, y - 50), (x + 10, y - 32), (x + 16, y - 8, 'c')])
        d.part(tok, "#9a9ea2", sw=5, mat=None, auto=(4, 2), shade_col="#6a6e72", hi=[(ell(x - 6, y - 56, 3, 6), "#ffffff", 0.6)])
        d.fill(ell(x + 4, y - 60, 2.5), INK)


# --- paper & collectables --------------------------------------------------------------------------
def stamp(d, x, y, w, h, col, kind=0, tilt=0, mount=False):
    pts = rot([(x, y), (x + w, y), (x + w, y + h), (x, y + h)], tilt, x + w / 2, y + h / 2)
    sq = poly(pts)
    if mount:
        mp = rot([(x - 5, y - 5), (x + w + 5, y - 5), (x + w + 5, y + h + 5), (x - 5, y + h + 5)], tilt, x + w / 2, y + h / 2)
        d.fill(poly(mp), "#2a2a2a", 0.85)
    d.fill(sq, "#fbf6ea")
    d.raw('<path d="%s" fill="none" stroke="#efe4c8" stroke-width="3.5" stroke-dasharray="2 2.4"/>' % sq)
    ip = rot([(x + 4, y + 4), (x + w - 4, y + 4), (x + w - 4, y + h - 4), (x + 4, y + h - 4)], tilt, x + w / 2, y + h / 2)
    d.fill(poly(ip), col)
    cx, cy = x + w / 2, y + h / 2
    if kind == 0:     # portrait in an oval
        d.fill(ell(cx, cy - 2, w * 0.26, h * 0.3), lt(col, 0.55))
        d.fill(smooth([(cx - 6, cy + 10), (cx - 6, cy - 6), (cx + 2, cy - 10), (cx + 6, cy - 2), (cx + 4, cy + 10)]), dk(col, 0.35))
    elif kind == 1:   # landscape
        d.fill(poly([(x + 4, cy + 6), (cx - 4, cy - 8), (cx + 4, cy + 2), (x + w - 8, cy - 6), (x + w - 4, cy + 6), (x + w - 4, y + h - 4), (x + 4, y + h - 4)]), dk(col, 0.35))
    else:             # numeral tablet
        d.fill(ell(cx, cy, w * 0.22), lt(col, 0.6))
        d.fill(rrect(cx - 2, cy - 6, 4, 12), dk(col, 0.4))
    if mount:
        d.fill(poly([pts[0], lerp(pts[0], pts[1], 0.5), lerp(pts[3], pts[2], 0.2)]), "#ffffff", 0.3)


@item("stamp_album")
def stamp_album(d):
    C = "#6a2a2e"
    d.shadow(256, 438, 220, 22)
    # cover boards and page edges
    d.part(rrect(34, 104, 444, 320, 14), C, sw=7, mat="leather")
    for i in (14, 8):
        d.fill(rrect(48, 112 + i, 416, 300), "#e2d3b2" if i == 14 else "#ecdfc2")
    pages = [rrect(50, 108, 204, 298, 4), rrect(258, 108, 204, 298, 4)]
    for p in pages:
        d.part(p, "#f6efdc", sw=5, mat=None, extra=lambda dd: dd.line(p, 18, "#a87a44", 0.14))
    d.fill(rrect(234, 108, 44, 298), "#c8b48a", 0.35)
    d.fill(rrect(250, 108, 12, 298), "#a8946a", 0.35)
    d.line("M256 112 L256 402", 3)
    # printed frames + stamps (left page)
    cols = ["#c8473a", "#2f5f8a", "#4f8a4b", "#8a5aa8", "#c98a2a", "#3a6a7a", "#a84f62", "#5a6a2a"]
    k = 0
    for r in range(3):
        for c in range(3):
            x, y = 68 + c * 60, 130 + r * 88
            d.line(rrect(x - 4, y - 4, 52, 66, 2), 1.4, "#b8a888", 0.9)
            d.fill(rrect(x + 8, y + 70, 28, 4, 2), "#a89878", 0.8)
            if (r, c) == (2, 2):
                continue
            stamp(d, x, y, 44, 58, cols[k % len(cols)], kind=k % 3, tilt=(-4 if k % 4 == 1 else 0), mount=(k % 3 == 2))
            k += 1
    # right page: a block of four with its sheet margins, plus singles
    d.fill(rrect(284, 128, 116, 136), "#fbf6ea")
    d.line(rrect(284, 128, 116, 136), 1.4, "#c8b890")
    d.mark("M290 136 L300 136", 1.4, 0.5)
    for r in range(2):
        for c in range(2):
            stamp(d, 300 + c * 48, 144 + r * 58, 46, 56, "#2f5f8a", kind=0)
    for i, (x, y) in enumerate([(412, 140), (300, 290), (360, 290), (412, 290), (412, 214)]):
        stamp(d, x, y, 38, 50, cols[(i + 3) % len(cols)], kind=(i + 1) % 3, mount=(i == 1), tilt=(5 if i == 2 else 0))
    for x in (300, 360, 412):
        d.fill(rrect(x + 4, 350, 28, 4, 2), "#a89878", 0.8)


@item("silver_dollar_set")
def silver_dollar_set(d):
    NAVY = "#24305a"
    VEL = "#2e3f78"
    d.shadow(256, 444, 220, 22)
    for x0 in (36, 262):
        d.part(rrect(x0, 104, 214, 326, 12), NAVY, sw=7, mat="leather")
        d.part(rrect(x0 + 12, 116, 190, 302, 8), VEL, sw=4, mat="felt", shade=[rrect(x0 + 150, 116, 60, 310)], shade_col=dk(VEL, 0.25))
    d.fill(rrect(244, 104, 24, 326), "#141c38")
    tone = d.rgrad([(0, "#e4e7ea"), (0.62, "#c8ccd0"), (0.8, "#d8b070"), (0.9, "#b07aa8"), (1, "#5a6ab0")], 0.42, 0.4, 0.62)
    slots = [(x0 + 60 + c * 94, 170 + r * 100) for x0 in (36, 262) for r in range(3) for c in range(2)]
    for i, (x, y) in enumerate(slots):
        d.fill(ell(x, y, 40), "#141c38")
        d.fill(rrect(x - 22, y + 46, 44, 9, 2), "#d9c8a0", 0.9)
        d.line("M%s %s L%s %s" % (f(x - 14), f(y + 50.5), f(x + 14), f(y + 50.5)), 1.6, INK, 0.6)
        if i == 9:
            continue
        d.raw('<path d="%s" fill="%s" stroke="%s" stroke-width="5"/>' % (ell(x, y, 36), tone, INK))
        d.dash(ell(x, y, 31), 3, "#8a9298", "1.2 2.6", 0.9)
        if i % 2 == 0:   # obverse: Liberty head
            d.fill(smooth([(x - 14, y + 20), (x - 18, y), (x - 10, y - 18), (x + 6, y - 20), (x + 16, y - 8), (x + 12, y + 6), (x + 16, y + 20)]), "#a8aeb4")
            d.fill(smooth([(x - 12, y - 14), (x + 2, y - 26), (x + 18, y - 12), (x + 4, y - 14)]), "#9aa0a6")
        else:            # reverse: eagle, mint mark below
            d.fill(smooth([(x - 24, y - 12), (x - 6, y - 2), (x, y - 12), (x + 6, y - 2), (x + 24, y - 12), (x + 14, y + 6), (x + 4, y + 8),
                           (x, y + 16), (x - 4, y + 8), (x - 14, y + 6)]), "#a8aeb4")
            d.fill(ell(x, y + 24, 3), "#6a7076")
        d.fill(ell(x - 14, y - 14, 8, 5), "#ffffff", 0.6)


@item("pocket_knife")
def pocket_knife(d):
    STAG = "#8a6a4a"
    STAG_D = "#5a4230"
    STAG_L = "#d8c4a0"
    NI = "#c8ccd0"
    d.shadow(256, 400, 220, 22)
    d.raw('<g transform="translate(256 270) rotate(-16) scale(1.08) translate(-281 -292)">')
    # open blade with the maker's tang stamp and etching
    blade = smooth([(318, 278, 'c'), (360, 270), (470, 272), (496, 280, 'c'), (470, 306), (410, 322), (330, 320, 'c')])
    def bx(dd):
        dd.fill(smooth([(340, 300), (470, 290), (496, 280), (470, 306), (410, 322), (340, 320)]), "#e8ecef", 0.8)
        dd.line("M356 288 L474 282", 2, "#6a7076", 0.6)
        dd.line(smooth([(380, 300), (396, 292), (412, 300), (428, 292), (444, 298)], closed=False), 1.4, "#6a7076", 0.6)
    d.part(blade, NI, extra=bx, mat="chrome", shade=[rrect(318, 268, 180, 10)], shade_col="#9aa2a8")
    d.mark(glyphs("R", 336, 284, 12, 0.3) + "M346 290 L352 290", 1.6, 0.75)
    # handle: bolsters + stag scales
    d.part(smooth([(70, 270, 'c'), (84, 258), (300, 256), (320, 264, 'c'), (326, 316, 'c'), (300, 326), (90, 326), (66, 312, 'c')]), NI, sw=6, mat="chrome")
    scale = smooth([(104, 262, 'c'), (282, 260, 'c'), (282, 322, 'c'), (104, 322, 'c')])
    rng = random.Random(11)
    def sx(dd):
        for i in range(20):
            x, y = rng.uniform(110, 280), rng.uniform(266, 318)
            dd.fill(blob(rng, x, y, rng.uniform(4, 9), 6), STAG_L, 0.75)
        segs = [walk(rng, rng.uniform(110, 280), rng.uniform(266, 318), 3, 10, rng.uniform(-0.4, 0.4), 0.6) for _ in range(10)]
        dd.line(multi_line(segs), 2.4, STAG_D, 0.8)
    d.part(scale, STAG, extra=sx, mat=None, shade=[rrect(100, 306, 190, 20)], shade_col=STAG_D)
    # nickel shield, pins, spring along the back
    d.part(smooth([(178, 280), (206, 276), (214, 290), (206, 302), (178, 300)]), NI, sw=4, mat=None)
    for x in (122, 262):
        d.part(ell(x, 291, 6), NI, sw=3, mat=None)
    d.line("M84 327 L310 327", 4, "#8a9298")
    # nail nick of the closed second blade
    d.line("M88 262 L96 258", 3)
    d.raw("</g>")
