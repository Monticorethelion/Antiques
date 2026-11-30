from lib import *

WAL = "#6e4a30"
WAL_D = "#4a2f1c"
WAL_L = "#9a6a48"
BRASS = "#d4ac4c"
BRASS_D = "#9c7a2a"
FACE = "#f6efdc"


def clock_face(d, cx, cy, r, hh=10, mm=8, roman=True):
    d.part(ell(cx, cy, r + 10), BRASS, auto=(-4, -4), shade_col=BRASS_D, sw=7)
    def ex(dd):
        dd.fill(ell(cx - r * 0.3, cy - r * 0.35, r * 0.5, r * 0.3), "#ffffff", 0.5)
        for i in range(12):
            a = math.radians(i * 30 - 90)
            x1, y1 = cx + r * 0.78 * math.cos(a), cy + r * 0.78 * math.sin(a)
            x2, y2 = cx + r * 0.9 * math.cos(a), cy + r * 0.9 * math.sin(a)
            dd.line("M%s %s L%s %s" % (f(x1), f(y1), f(x2), f(y2)), 5 if i % 3 == 0 else 3, INK)
    d.part(ell(cx, cy, r), FACE, extra=ex, sw=6)
    for val, ln, w in ((hh / 12.0, 0.5, 7), (mm / 60.0, 0.75, 5)):
        a = math.radians(val * 360 - 90)
        d.line("M%s %s L%s %s" % (f(cx), f(cy), f(cx + r * ln * math.cos(a)), f(cy + r * ln * math.sin(a))), w, INK)
    d.fill(ell(cx, cy, 6), INK)


@item("mantel_clock")
def mantel_clock(d):
    d.shadow(256, 452, 200, 22)
    # tambour (napoleon hat) case
    case = smooth([(60, 440, 'c'), (60, 380), (90, 330), (150, 300), (180, 200), (256, 150), (332, 200), (362, 300), (422, 330),
                   (452, 380), (452, 440, 'c')])
    def ex(dd):
        grain_y = [340, 370, 400]
        for y in grain_y:
            dd.line(smooth([(80, y), (256, y - 10), (430, y)], closed=False), 2.5, WAL_D, 0.5)
        dd.fill(rrect(60, 412, 392, 30), WAL_D)
        dd.line(smooth([(120, 336), (180, 240), (256, 190)], closed=False), 6, WAL_L, 0.7)
    d.part(case, WAL, extra=ex, shade=[ell(420, 400, 90, 120)], shade_col=WAL_D)
    clock_face(d, 256, 300, 82)
    for x in (90, 422):
        d.part(ell(x, 446, 26, 10), BRASS, sw=6)


@item("pocket_watch")
def pocket_watch(d):
    d.shadow(256, 444, 150, 20)
    # chain
    d.line(smooth([(256, 70), (200, 40), (120, 60), (70, 120), (80, 190)], closed=False), 12)
    d.line(smooth([(256, 70), (200, 40), (120, 60), (70, 120), (80, 190)], closed=False), 5, BRASS, None)
    d.part(smooth([(66, 190), (94, 190), (100, 230), (80, 246), (60, 230)]), BRASS, sw=6)
    # bow + crown
    d.part(ell(256, 76, 30, 26), "none" if False else BRASS, sw=8)
    d.fill(ell(256, 76, 16, 13), "#e9dcc3")
    d.body.pop()
    d.raw('<path d="%s %s" fill="%s" fill-rule="evenodd" stroke="%s" stroke-width="8"/>' % (ell(256, 76, 34, 28), ell(256, 76, 20, 16), BRASS, INK))
    d.part(rrect(238, 98, 36, 30, 6), BRASS, sw=7, extra=lambda dd: [dd.line("M%d 98 L%d 128" % (x, x), 2, BRASS_D) for x in (246, 254, 262, 270)])
    # case
    d.part(ell(256, 280, 162), BRASS, auto=(-14, -14), shade_col=BRASS_D, light=[ell(186, 200, 40, 26)], light_col="#f4dc90")
    d.part(ell(256, 280, 138), BRASS_D, sw=6)
    # face
    def ex(dd):
        dd.fill(ell(256, 330, 30), "#ece2cc")
        dd.line(ell(256, 330, 30), 3, INK)
        dd.line("M256 330 L256 306", 3, INK)
        dd.fill(ell(200, 220, 60, 30), "#ffffff", 0.45)
        for i in range(60):
            a = math.radians(i * 6 - 90)
            r1 = 112 if i % 5 else 100
            dd.line("M%s %s L%s %s" % (f(256 + r1 * math.cos(a)), f(280 + r1 * math.sin(a)), f(256 + 118 * math.cos(a)), f(280 + 118 * math.sin(a))), 2.5 if i % 5 else 6, INK)
    d.part(ell(256, 280, 126), FACE, extra=ex, sw=6)
    for val, ln, w in ((10.2 / 12.0, 60, 8), (8 / 60.0, 92, 6)):
        a = math.radians(val * 360 - 90)
        d.line("M256 280 L%s %s" % (f(256 + ln * math.cos(a)), f(280 + ln * math.sin(a))), w, INK)
    d.fill(ell(256, 280, 8), INK)


@item("tube_radio")
def tube_radio(d):
    B = "#c8473a"
    BD = "#93302a"
    BL = "#e47a68"
    CRM = "#f1e6cf"
    d.shadow(256, 450, 210, 22)
    case = smooth([(70, 446, 'c'), (70, 220), (100, 130), (180, 90), (332, 90), (412, 130), (442, 220), (442, 446, 'c')])
    def ex(dd):
        dd.fill(rrect(60, 420, 400, 30), BD)
        dd.line(smooth([(96, 200), (120, 130), (180, 104)], closed=False), 8, BL, 0.8)
    d.part(case, B, extra=ex, shade=[rrect(400, 80, 60, 380)], shade_col=BD)
    # speaker grille
    def gx(dd):
        for i in range(9):
            dd.fill(rrect(108, 146 + i * 18, 160, 8, 4), INK)
    d.part(rrect(100, 136, 176, 170, 20), CRM, extra=gx)
    # dial window
    def dx(dd):
        dd.fill(rrect(300, 140, 112, 160), "#f6e7b8")
        for i in range(8):
            dd.line("M%d %d L%d %d" % (310, 160 + i * 18, 324 + (i % 2) * 10, 160 + i * 18), 3, INK)
        dd.line("M366 150 L366 290", 4, "#c8473a")
    d.part(rrect(296, 136, 120, 170, 16), "#f6e7b8", extra=dx, sw=7)
    # knobs
    for x in (150, 256, 362):
        d.part(ell(x, 370, 30), CRM, auto=(-5, -5), shade_col="#c8bca0",
               extra=lambda dd, x=x: [dd.line("M%d %d L%d %d" % (x + 18 * math.cos(math.radians(a)), 370 + 18 * math.sin(math.radians(a)), x + 28 * math.cos(math.radians(a)), 370 + 28 * math.sin(math.radians(a))), 3, "#a89c80") for a in range(0, 360, 30)])
        d.line("M%d 370 L%d 350" % (x, x), 5)


@item("rotary_phone")
def rotary_phone(d):
    G = "#4f8a6b"
    GD = "#356450"
    GL = "#7fb89a"
    d.shadow(256, 450, 200, 24)
    # cord
    d.line(smooth([(420, 380), (460, 400), (470, 440), (430, 456)], closed=False), 8)
    body = smooth([(80, 440, 'c'), (110, 260), (160, 210), (352, 210), (402, 260), (432, 440, 'c')])
    d.part(body, G, shade=[rrect(360, 200, 80, 260)], shade_col=GD, light=[ell(150, 300, 14, 60)], light_col=GL,
           extra=lambda dd: dd.fill(rrect(70, 420, 380, 24), GD))
    # dial
    def dx(dd):
        for i in range(10):
            a = math.radians(-60 - i * 28)
            dd.fill(ell(256 + 66 * math.cos(a), 336 + 56 * math.sin(a), 15, 13), FACE)
            dd.line(ell(256 + 66 * math.cos(a), 336 + 56 * math.sin(a), 15, 13), 3.5, INK)
        dd.fill(ell(256, 336, 34, 28), FACE)
        dd.line(ell(256, 336, 34, 28), 4, INK)
        dd.fill(ell(256, 336, 12, 10), "#c46a5a")
    d.part(ell(256, 336, 100, 86), "#c8ccd0", extra=dx)
    d.line("M330 290 L354 312", 6, "#8a9298")
    # handset cradle + handset
    hs = smooth([(70, 196), (90, 150), (150, 140), (200, 150), (312, 150), (362, 140), (422, 150), (442, 196), (410, 214),
                 (370, 190), (340, 186), (172, 186), (142, 190), (102, 214)])
    d.part(hs, G, shade=[rrect(60, 186, 400, 40)], shade_col=GD, light=[rrect(160, 154, 190, 10, 5)], light_col=GL)
