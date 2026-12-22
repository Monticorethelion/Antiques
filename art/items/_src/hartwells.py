"""rw20: the six rarity-5 house lots that only Hartwell's auction house sells (loot: false)."""
from lib import *

GILT = "#c9a24a"
GILT_D = "#8c6b26"
GILT_L = "#ecd07e"
WAL = "#6b4228"
WAL_D = "#47291a"
WAL_L = "#8e5d3a"
MAH = "#7a3524"
MAH_D = "#4e1f15"
MAH_L = "#9e4c34"
SIL = "#d5d8dc"
SIL_D = "#8e949c"
SIL_L = "#f4f6f8"
BRZ = "#8a6a3a"
BRZ_D = "#5a4222"
BRZ_L = "#b8935a"


@item("bellweather_regulator")
def bellweather_regulator(d):
    d.shadow(256, 486, 110, 14)
    # crest
    d.part(smooth([(176, 70, 'c'), (200, 46), (256, 26), (312, 46), (336, 70, 'c')]), WAL, auto=(-4, -4), shade_col=WAL_D)
    d.part(ell(256, 34, 12), GILT, sw=4)
    # case
    case = rrect(168, 66, 176, 412, 10)
    d.part(case, WAL, auto=(-8, -6), shade_col=WAL_D, light=[rrect(176, 74, 14, 396)], light_col=WAL_L)
    # dial bezel
    d.part(ell(256, 150, 70), GILT, auto=(-6, -6), shade_col=GILT_D, light_col=GILT_L, mat=None)
    def dial(dd):
        for i in range(12):
            a = math.radians(i * 30 - 90)
            dd.line("M%s L%s" % (P(256 + 46 * math.cos(a), 150 + 46 * math.sin(a)), P(256 + 54 * math.cos(a), 150 + 54 * math.sin(a))), 4, INK)
        for i in range(60):
            a = math.radians(i * 6)
            dd.fill(ell(256 + 56 * math.cos(a), 150 + 56 * math.sin(a), 1.2), INK, 0.6)
        dd.line("M256 150 L256 112", 5, INK)
        dd.line("M256 150 L284 164", 6, INK)
        dd.fill(ell(256, 182, 12), "#efe6cf")
        dd.line("M256 182 L256 172", 2, INK)
    d.part(ell(256, 150, 58), "#f4ecd6", extra=dial, sw=4, mat=None)
    # glazed door with pendulum
    win = rrect(196, 232, 120, 218, 8)
    def pend(dd):
        dd.fill(win, "#2e2018")
        dd.fill(rrect(198, 234, 116, 214), "#e8d8b0", 0.12)
        dd.line("M244 236 L244 400", 3, GILT)
        dd.line("M268 236 L268 400", 3, GILT)
        dd.fill(rrect(240, 236, 32, 14, 3), GILT_D)
        dd.line("M256 248 L256 382", 4, GILT_D)
        dd.fill(ell(256, 396, 28), GILT)
        dd.fill(ell(248, 388, 10), GILT_L, 0.8)
        dd.fill(poly([(204, 240), (236, 240), (204, 340)]), "#ffffff", 0.14)
        # little paper label
        dd.fill(rrect(284, 410, 26, 30, 2), "#e9dcb6")
        dd.line("M289 420 L305 420 M289 428 L301 428", 2, INK, 0.6)
    d.part(win, "#2e2018", extra=pend, sw=5, mat=None)
    # finials at the base
    d.part(lathe([(10, 478), (14, 488), (6, 500, 'c')], cx=256), WAL_D, sw=4)
    d.part(ell(312, 340, 5), GILT, sw=3)


@item("calloway_falls_oil")
def calloway_falls_oil(d):
    d.shadow(256, 452, 230, 18)
    x, y, w, h, t = 22, 70, 468, 364, 36
    d.part(rrect(x, y, w, h, 6), GILT, shade=[poly([(x + w, y), (x + w, y + h), (x, y + h), (x + t, y + h - t), (x + w - t, y + h - t), (x + w - t, y + t)])],
           shade_col=GILT_D, light=[poly([(x, y), (x + w, y), (x + w - t, y + t), (x + t, y + t), (x + t, y + h - t), (x, y + h)])], light_col=GILT_L,
           extra=lambda dd: [dd.line(rrect(x + 10, y + 10, w - 20, h - 20, 4), 3, GILT_D, 0.7),
                             [dd.fill(ell(x + 20 + i * (w - 40) / 13, y + 18, 4), GILT_L) for i in range(14)],
                             [dd.fill(ell(x + 20 + i * (w - 40) / 13, y + h - 18, 4), GILT_D) for i in range(14)]])
    pic = rrect(x + t, y + t, w - 2 * t, h - 2 * t)
    X0, Y0, X1, Y1 = x + t, y + t, x + w - t, y + h - t
    def px(dd):
        dd.fill(pic, "#cfd6c8")
        dd.fill(rrect(X0, Y0, X1 - X0, 90), "#e6dcc0")
        dd.fill(ell(360, 130, 60, 30), "#f2e8cc", 0.8)
        # cliffs
        dd.fill(smooth([(X0, Y0 + 40, 'c'), (110, 130), (170, 150), (200, 200), (196, 320), (180, Y1, 'c'), (X0, Y1, 'c')]), "#5a5040")
        dd.fill(smooth([(X1, Y0 + 30, 'c'), (400, 130), (330, 150), (310, 200), (316, 320), (330, Y1, 'c'), (X1, Y1, 'c')]), "#625644")
        dd.fill(smooth([(X0, 200, 'c'), (100, 190), (150, 230), (170, Y1, 'c'), (X0, Y1, 'c')]), "#3f4a34")
        dd.fill(smooth([(X1, 210, 'c'), (420, 200), (350, 240), (340, Y1, 'c'), (X1, Y1, 'c')]), "#3a4430")
        # the falls
        dd.fill(smooth([(200, 150, 'c'), (310, 150, 'c'), (316, 330), (196, 330)]), "#eef2ee")
        for i in range(9):
            xx = 206 + i * 12.5
            dd.line("M%s L%s" % (P(xx, 154), P(xx + (i - 4) * 1.5, 326)), 3, "#a9bcc0", 0.7)
        # spray and pool
        dd.fill(ell(256, 336, 96, 30), "#f6f8f4", 0.9)
        dd.fill(smooth([(X0, 350, 'c'), (180, 340), (256, 352), (340, 340), (X1, 350, 'c'), (X1, Y1, 'c'), (X0, Y1, 'c')]), "#5f8088")
        dd.line(smooth([(110, 372), (200, 366), (300, 374), (400, 366)], closed=False), 2.5, "#cfe0e0", 0.7)
        # pines
        for px_, py_, s in [(90, 210, 1.0), (118, 226, 0.8), (412, 220, 0.9), (440, 236, 0.7)]:
            dd.fill(poly([(px_, py_ - 50 * s), (px_ + 18 * s, py_), (px_ - 18 * s, py_)]), "#2f3d2a")
        # varnish + craquelure
        dd.fill(pic, "#b08a3a", 0.14)
        dd.line(smooth([(80, 140), (120, 170), (110, 200)], closed=False), 1.4, INK, 0.25)
        dd.line(smooth([(380, 340), (410, 320), (430, 344)], closed=False), 1.4, INK, 0.25)
        # signature
        dd.line(smooth([(380, 384), (390, 378), (398, 386), (408, 378), (420, 384)], closed=False), 2.2, "#9c2a20")
    d.part(pic, "#cfd6c8", extra=px, sw=6)


@item("dragonfly_lamp")
def dragonfly_lamp(d):
    d.shadow(256, 462, 120, 18)
    # base
    d.part(lathe([(56, 440), (64, 456), (60, 466, 'c')], cx=256), BRZ, auto=(-6, -4), shade_col=BRZ_D, light_col=BRZ_L)
    d.part(lathe([(14, 250), (16, 300), (22, 380), (40, 432), (56, 442, 'c')], cx=256), BRZ, auto=(-6, -4), shade_col=BRZ_D, light_col=BRZ_L,
           light=[rrect(246, 260, 6, 160)])
    # shade
    shade = smooth([(256, 64), (330, 86), (392, 150), (430, 244, 'c'), (82, 244, 'c'), (120, 150), (182, 86)])
    def glass(dd):
        dd.fill(shade, "#7fa38a")
        for r, col in [(60, "#9fc2a0"), (110, "#6e9a7c"), (150, "#5d8a70")]:
            dd.fill(ell(256, 250, r * 1.25, r), col, 0.35)
        # amber dragonflies around the border
        for i in range(5):
            cx = 120 + i * 68
            cy = 214 - (i % 2) * 6
            dd.fill(ell(cx - 18, cy - 6, 18, 7), "#e8b45a", 0.95)
            dd.fill(ell(cx + 18, cy - 6, 18, 7), "#e8b45a", 0.95)
            dd.fill(ell(cx - 16, cy + 6, 15, 6), "#d89a44", 0.95)
            dd.fill(ell(cx + 16, cy + 6, 15, 6), "#d89a44", 0.95)
            dd.fill(rrect(cx - 3, cy - 12, 6, 36, 3), "#4a3420")
            dd.fill(ell(cx, cy - 14, 5), "#3a6aa0")
        # leading
        for i in range(-4, 5):
            dd.line(smooth([(256, 66), (256 + i * 20, 150), (256 + i * 42, 244)], closed=False), 2.2, "#3a3028", 0.7)
        for yy in (110, 160):
            dd.line(smooth([(256 - (yy - 60) * 1.4, yy), (256, yy + 10), (256 + (yy - 60) * 1.4, yy)], closed=False), 2.2, "#3a3028", 0.7)
        dd.fill(smooth([(160, 120), (210, 90), (190, 180), (130, 220)]), "#ffffff", 0.18)
    d.part(shade, "#7fa38a", extra=glass, sw=6, mat=None)
    d.part(rrect(82, 238, 348, 14, 4), BRZ, shade_col=BRZ_D, sw=4, mat=None)
    d.part(ell(256, 60, 14, 10), BRZ, sw=4, mat=None)


@item("pemberton_sideboard")
def pemberton_sideboard(d):
    d.shadow(256, 456, 236, 18)
    # legs
    for x in (40, 130, 372, 462):
        d.part(poly([(x - 9, 360), (x + 9, 360), (x + 5, 448), (x - 5, 448)]), MAH, shade_col=MAH_D, sw=5)
    # body
    d.part(rrect(28, 176, 456, 190, 4), MAH, auto=(-8, -8), shade_col=MAH_D, light_col=MAH_L)
    # top
    d.part(rrect(16, 160, 480, 22, 4), MAH_L, shade_col=MAH, sw=5)
    # gallery rail
    d.part(rrect(40, 120, 432, 14, 4), MAH, sw=4)
    for x in range(52, 470, 30):
        d.part(rrect(x, 132, 6, 28), MAH_D, sw=3, mat=None, rim=False)
    # drawers + doors with satinwood stringing
    def panel(x, y, w, h, knob=True):
        def s(dd):
            dd.line(rrect(x + 8, y + 8, w - 16, h - 16, 3), 2.4, "#e2c58c", 0.9)
            dd.fill(ell(x + w / 2, y + h / 2, w * 0.34, h * 0.28), "#8e4430", 0.35)
        d.part(rrect(x, y, w, h, 3), MAH, extra=s, sw=4, shade_col=MAH_D)
        if knob:
            d.part(ell(x + w / 2, y + (18 if h > 60 else h / 2), 7), GILT, sw=3, mat=None)
    panel(44, 190, 132, 44)
    panel(190, 190, 132, 44)
    panel(336, 190, 132, 44)
    panel(44, 244, 132, 110)
    panel(190, 244, 132, 110, knob=False)
    panel(336, 244, 132, 110)
    # oval patera on the centre door
    d.part(ell(256, 299, 30, 20), "#d8b878", sw=3, mat=None)
    d.line(ell(256, 299, 18, 11), 2, "#9c7a3a")
    d.fill(poly([(30, 168), (200, 168), (180, 176), (30, 176)]), "#ffffff", 0.15)


@item("vale_tea_service")
def vale_tea_service(d):
    d.shadow(256, 450, 230, 20)
    # tray
    d.part(ell(256, 404, 236, 46), SIL, auto=(-8, -8), shade_col=SIL_D, light_col=SIL_L, mat=None)
    d.part(ell(256, 398, 206, 34), "#c4c8ce", sw=3, mat=None, rim=False)
    def piece(cx, base, h, w, spout=False, handle=True, lid=True):
        body = lathe([(w * 0.4, base - h), (w * 0.55, base - h * 0.85), (w * 0.68, base - h * 0.45), (w * 0.62, base - h * 0.15), (w * 0.36, base - 8), (w * 0.42, base, 'c')], cx=cx)
        if handle:
            d.part(smooth([(cx + w * 0.6, base - h * 0.78), (cx + w * 0.95, base - h * 0.75), (cx + w * 0.92, base - h * 0.3), (cx + w * 0.6, base - h * 0.22),
                           (cx + w * 0.62, base - h * 0.3), (cx + w * 0.8, base - h * 0.36), (cx + w * 0.8, base - h * 0.66), (cx + w * 0.62, base - h * 0.68)]), SIL_D, sw=4, mat=None)
            d.part(rrect(cx + w * 0.84, base - h * 0.62, 10, 14, 4), "#efe4c8", sw=3, mat=None)
        if spout:
            d.part(smooth([(cx - w * 0.6, base - h * 0.4), (cx - w * 0.95, base - h * 0.8), (cx - w * 1.05, base - h * 0.86), (cx - w * 0.92, base - h * 0.66), (cx - w * 0.56, base - h * 0.2)]), SIL, shade_col=SIL_D, sw=4, mat=None)
        def chase(dd):
            for i in range(-2, 3):
                dd.line(smooth([(cx + i * w * 0.2, base - h * 0.2), (cx + i * w * 0.24 + 6, base - h * 0.45), (cx + i * w * 0.2, base - h * 0.7)], closed=False), 2, SIL_D, 0.6)
            dd.fill(rrect(cx - w * 0.5, base - h * 0.8, 10, h * 0.5, 5), "#ffffff", 0.55)
        d.part(body, SIL, auto=(-6, -4), shade_col=SIL_D, light_col=SIL_L, extra=chase, mat=None)
        if lid:
            d.part(lathe([(w * 0.12, base - h - 18), (w * 0.2, base - h - 8), (w * 0.42, base - h, 'c')], cx=cx), SIL, shade_col=SIL_D, sw=4, mat=None)
            d.part(ell(cx, base - h - 22, 7), "#efe4c8", sw=3, mat=None)
    piece(130, 396, 120, 96, spout=True)       # coffee pot
    piece(268, 400, 92, 110, spout=True)       # teapot
    piece(372, 404, 58, 62, lid=False)          # cream jug
    piece(440, 410, 46, 58, handle=False)       # sugar basin
    # tiny fox hallmark on the tray rim
    d.fill(poly([(240, 436), (250, 430), (262, 436), (250, 442)]), SIL_D, 0.8)


@item("carousel_horse")
def carousel_horse(d):
    d.shadow(256, 470, 150, 16)
    # brass pole
    d.part(rrect(246, 20, 20, 452, 8), GILT, shade_col=GILT_D, light=[rrect(250, 20, 5, 452)], light_col=GILT_L, sw=5, mat=None)
    for yy in range(40, 470, 26):
        d.line("M248 %d L264 %d" % (yy, yy + 12), 2.2, GILT_D, 0.7)
    WH = "#f2eadb"
    WH_D = "#c9b99c"
    # legs: a jumper mid-leap, forelegs folded under, hind legs driving back; far pair in shade
    def leg(pts, w, far=False):
        base = dk(WH, 0.16) if far else WH
        L, R = [], []
        for i, (x, y) in enumerate(pts):
            a0, a1 = pts[max(0, i - 1)], pts[min(len(pts) - 1, i + 1)]
            ln = max(1.0, math.hypot(a1[0] - a0[0], a1[1] - a0[1]))
            nx, ny = -(a1[1] - a0[1]) / ln, (a1[0] - a0[0]) / ln
            L.append((x + nx * w[i], y + ny * w[i]))
            R.append((x - nx * w[i], y - ny * w[i]))
        # hoof: a dark flared block along the last bone, with a gilt shoe
        (px, py), (qx, qy) = pts[-2], pts[-1]
        ln = math.hypot(qx - px, qy - py)
        ux, uy = (qx - px) / ln, (qy - py) / ln
        nx, ny = -uy, ux
        r = w[-1]
        hoof = poly([(qx + nx * r, qy + ny * r), (qx - nx * r, qy - ny * r), (qx - nx * r * 1.5 + ux * 18, qy - ny * r * 1.5 + uy * 18),
                     (qx + nx * r * 1.5 + ux * 18, qy + ny * r * 1.5 + uy * 18)])
        d.part(hoof, "#4a3626", sw=6, mat=None)
        d.part(smooth(L + R[::-1]), base, shade_col=WH_D, auto=(-3, -4), sw=7, mat=None)
        d.line("M%s L%s" % (P(qx - nx * r * 1.4 + ux * 17, qy - ny * r * 1.4 + uy * 17), P(qx + nx * r * 1.4 + ux * 17, qy + ny * r * 1.4 + uy * 17)), 3, GILT)
    leg([(214, 286), (196, 326), (168, 350), (182, 378), (196, 394)], [20, 15, 10, 7, 8], True)
    leg([(322, 280), (336, 326), (350, 350), (376, 378), (384, 420)], [28, 20, 13, 9, 9], True)
    leg([(176, 276), (150, 312), (112, 318), (116, 350), (132, 368)], [22, 16, 11, 7, 8])
    leg([(350, 268), (376, 312), (390, 334), (426, 354), (442, 394)], [32, 22, 14, 9, 9])
    # tail (real horsehair)
    d.part(smooth([(372, 210), (420, 230), (436, 290), (426, 340), (408, 300), (396, 250), (370, 232)]), "#5a3c28", shade_col="#3a2618", sw=5)
    # body
    body = smooth([(150, 200), (220, 186), (320, 190), (380, 210), (384, 260), (350, 300), (260, 312), (180, 300), (150, 260)])
    def saddle(dd):
        dd.fill(smooth([(232, 186), (300, 186), (316, 240), (300, 290), (240, 296), (222, 240)]), "#a8323a")
        dd.fill(smooth([(236, 196), (296, 196), (304, 236), (292, 276), (244, 280), (232, 236)]), "#c94a4a")
        for i in range(5):
            dd.fill(ell(240 + i * 14, 292, 5), GILT)
        dd.fill(rrect(150, 236, 236, 10), "#2f5a8a")
        dd.fill(smooth([(170, 206), (190, 196), (210, 210), (190, 226)]), "#e0b85a", 0.9)
    d.part(body, WH, auto=(-8, -8), shade_col=WH_D, extra=saddle, mat=None)
    # neck + head
    d.part(smooth([(150, 236), (130, 170), (112, 120), (96, 96), (70, 110), (60, 132), (82, 150), (104, 150), (124, 200), (140, 250)]), WH, shade_col=WH_D, auto=(-4, -6), mat=None)
    # mane
    d.part(smooth([(104, 92), (140, 110), (164, 160), (170, 210), (150, 200), (128, 150), (112, 120)]), "#5a3c28", shade_col="#3a2618", sw=5)
    # ears back, eye, bridle
    d.part(poly([(100, 92), (120, 78), (114, 100)]), WH, sw=4, mat=None)
    d.fill(ell(90, 112, 5, 4), INK)
    d.line(smooth([(66, 124), (96, 136), (124, 132)], closed=False), 4, "#2f5a8a")
    d.fill(ell(96, 136, 5), GILT)
    d.fill(ell(66, 128, 3), INK)
