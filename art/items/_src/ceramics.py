from lib import *

# Larkspur Pottery: celadon-sage glaze, hand-painted violet larkspur spikes, gilt rim lines.
LK = "#a9c3a4"      # glaze
LK_D = "#7e9c7c"
LK_L = "#d6e6cf"
VIO = "#6c5fa8"
VIO_L = "#9b8fd3"
GILT = "#d4ac4c"
# Hollis Bluebird: white body, cobalt transfer
HW = "#f3efe6"
HW_D = "#cfc7b8"
COB = "#2f5fa0"
COB_L = "#5d8bc8"


VIO_D = "#4e4490"


def larkspur_spike(d, x, y, h=70, s=1.0, lean=0):
    """A hand-painted larkspur spike rising from (x, y): tapered brush stem, leaves, shaded florets
    in three violets with little spurs, closed buds at the tip."""
    top = (x + lean, y - h)
    rng = d.rng
    # brush stem (tapered: filled sliver, not a uniform stroke)
    mid = (x + lean * 0.4, y - h * 0.5)
    d.fill(smooth([(x - 2.6 * s, y), (mid[0] - 1.6 * s, mid[1]), (top[0], top[1]), (mid[0] + 1.6 * s, mid[1]), (x + 2.6 * s, y)]), "#4f7a4a")
    # leaves: palmate brush strokes with a lighter mid stroke
    for lx, ly, ang, ln in ((x, y - 6, 200, 26), (x, y - 10, 330, 24), (x + lean * 0.2, y - h * 0.25, 210, 16)):
        a = math.radians(ang)
        tip = (lx + ln * s * math.cos(a), ly + ln * s * math.sin(a))
        nx, ny = -math.sin(a) * 5 * s, math.cos(a) * 5 * s
        mx, my = (lx + tip[0]) / 2, (ly + tip[1]) / 2
        d.fill(smooth([(lx, ly, 'c'), (mx + nx, my + ny), tip + ('c',), (mx - nx, my - ny)]), "#4f7a4a" if ang > 250 else "#5f8a57")
        d.line("M%s L%s" % (P(lx, ly), P(mx + (tip[0] - mx) * 0.6, my + (tip[1] - my) * 0.6)), 1.4 * s, "#8fb07f", 0.7)
    n = 7
    cols = (VIO_D, VIO, VIO_L)
    for i in range(n):
        t = i / (n - 1)
        px = x + lean * (0.3 + 0.7 * t)
        py = y - h * (0.33 + 0.6 * t)
        r = (9.5 - 5.0 * t) * s
        side = -1 if i % 2 else 1
        cx = px + side * r * 0.6
        c = cols[(i + int(x)) % 3]
        if t > 0.8:
            # closed buds at the tip
            d.fill(ell(cx, py, r * 0.6, r * 0.85), VIO_L)
            d.fill(ell(cx + r * 0.15, py + r * 0.2, r * 0.35, r * 0.5), VIO_D, 0.5)
            continue
        # spur: a short tail swept up and back behind the floret
        d.fill(smooth([(cx - r * 0.3, py - r * 0.3), (cx + side * r * 0.7, py - r * 1.25), (cx + r * 0.3, py - r * 0.2)]), dk(c, 0.1))
        # four rounded petals around a dark eye
        for k, (ox, oy) in enumerate(((-0.5, -0.15), (0.5, -0.2), (-0.3, 0.45), (0.35, 0.45))):
            d.fill(ell(cx + ox * r, py + oy * r, r * 0.62, r * 0.52), c if k < 2 else dk(c, 0.12))
        d.fill(ell(cx - r * 0.55, py - r * 0.35, r * 0.28, r * 0.18), "#ffffff", 0.5)       # brush highlight
        d.fill(ell(cx, py + r * 0.1, r * 0.24), "#2e2550", 0.85)                              # dark eye
        d.fill(ell(cx - r * 0.06, py + r * 0.02, r * 0.08), "#e8d890", 0.9)
    d.fill(ell(top[0], top[1] - 2, 2.4 * s, 3.2 * s), VIO_L)


def gilt_band(d, pts_d, sw=5):
    d.line(pts_d, sw, GILT)


def teapot(d, body, shade, light, deco, lid_col=None, knob="round", spout_style="curve"):
    lid_col = lid_col or body
    d.shadow(256, 452, 178, 24)
    # handle (behind body)
    hd = smooth([(352, 230), (412, 214), (436, 262), (420, 330), (374, 372), (362, 352), (398, 318), (408, 268), (392, 246), (352, 258)])
    d.part(hd, body, auto=(6, 6), shade_col=shade)
    # spout: a tapering curved tube from the lower body up to a lipped tip
    sd = smooth([(178, 404), (128, 384), (92, 330), (70, 262), (52, 224, 'c'), (90, 214, 'c'), (100, 252), (120, 306), (150, 336), (180, 344)])
    d.part(sd, body, auto=(-7, 8), shade_col=shade)
    d.part(ell(71, 219, 21, 9), shade, sw=7)
    # body
    bd = lathe([(84, 222), (132, 236), (160, 276), (164, 332), (146, 392), (110, 428), (98, 444)])
    def ex(dd):
        deco(dd)
    d.part(bd, body, shade=[ell(330, 350, 120, 140)], light=[ell(196, 286, 26, 54)], extra=ex, shade_col=shade, light_col=light)
    # foot ring
    d.part(rrect(160, 428, 192, 22, 8), shade)
    # lid
    ld = lathe([(64, 200), (76, 214), (78, 224)])
    d.part(smooth([(176, 226, 'c'), (190, 206), (256, 194), (322, 206), (336, 226, 'c')]), lid_col, auto=(-4, 6), shade_col=shade)
    if knob == "round":
        d.part(ell(256, 184, 20, 18), lid_col, auto=(-5, 5), shade_col=shade)
    else:
        d.part(smooth([(242, 202, 'c'), (238, 180), (256, 160), (274, 180), (270, 202, 'c')]), lid_col, auto=(-4, 4), shade_col=shade)


@item("larkspur_teapot")
def larkspur_teapot(d):
    def deco(dd):
        larkspur_spike(dd, 226, 404, 136, 1.5, -6)
        larkspur_spike(dd, 282, 408, 100, 1.2, 12)
        larkspur_spike(dd, 186, 408, 70, 0.9, -12)
        dd.line(smooth([(110, 250), (256, 268), (402, 250)], closed=False), 6, GILT)
        dd.line(smooth([(100, 408), (256, 420), (412, 408)], closed=False), 6, GILT)
    teapot(d, LK, LK_D, LK_L, deco, knob="bud")
    d.line(smooth([(190, 214), (256, 206), (322, 214)], closed=False), 4, GILT)


@item("larkspur_creamer")
def larkspur_creamer(d):
    d.shadow(256, 450, 150, 22)
    hd = smooth([(322, 218), (378, 210), (396, 262), (372, 330), (330, 362), (322, 340), (352, 310), (368, 262), (354, 238), (326, 246)])
    d.part(hd, LK, auto=(6, 6), shade_col=LK_D)
    bd = smooth([(160, 178, 'c'), (130, 160, 'c'), (184, 176), (256, 184), (330, 176), (350, 200), (332, 236), (344, 300),
                 (340, 380), (312, 430), (300, 444, 'c'), (212, 444, 'c'), (200, 430), (172, 380), (168, 300), (180, 236), (170, 200)])
    def ex(dd):
        larkspur_spike(dd, 236, 410, 120, 1.3, -4)
        larkspur_spike(dd, 290, 414, 84, 1.0, 12)
        dd.line(smooth([(150, 196), (256, 208), (360, 196)], closed=False), 6, GILT)
    d.part(bd, LK, shade=[ell(330, 340, 70, 140)], light=[ell(204, 276, 18, 50)], extra=ex, shade_col=LK_D, light_col=LK_L)
    d.fill(smooth([(150, 172), (200, 184), (256, 190), (320, 184), (340, 190), (256, 200), (180, 196)]), LK_D, 0.7)


@item("larkspur_sugar_bowl")
def larkspur_sugar_bowl(d):
    d.shadow(256, 450, 170, 24)
    # side handles
    for sx in (1, -1):
        hd = smooth([(256 + sx * 128, 270), (256 + sx * 176, 262), (256 + sx * 184, 300), (256 + sx * 150, 336), (256 + sx * 126, 330),
                     (256 + sx * 154, 304), (256 + sx * 152, 286), (256 + sx * 128, 292)])
        d.part(hd, LK, auto=(sx * 5, 5), shade_col=LK_D)
    bd = lathe([(128, 250), (146, 290), (138, 360), (108, 412), (84, 430), (80, 446)])
    def ex(dd):
        larkspur_spike(dd, 236, 410, 104, 1.15, -6)
        larkspur_spike(dd, 282, 412, 72, 0.9, 8)
        dd.line(smooth([(110, 268), (256, 280), (402, 268)], closed=False), 6, GILT)
    d.part(bd, LK, shade=[ell(330, 360, 100, 120)], light=[ell(184, 300, 18, 40)], extra=ex, shade_col=LK_D, light_col=LK_L)
    d.part(rrect(172, 430, 168, 20, 8), LK_D)
    d.part(smooth([(118, 254, 'c'), (140, 222), (256, 206), (372, 222), (394, 254, 'c')]), LK, auto=(-4, 6), shade_col=LK_D)
    d.line(smooth([(150, 232), (256, 220), (362, 232)], closed=False), 4, GILT)
    d.part(smooth([(240, 214, 'c'), (236, 188), (256, 166), (276, 188), (272, 214, 'c')]), LK, auto=(-4, 4), shade_col=LK_D)


@item("larkspur_cake_stand")
def larkspur_cake_stand(d):
    d.shadow(256, 452, 150, 22)
    # pedestal
    d.part(lathe([(34, 300), (26, 340), (40, 400), (96, 432), (110, 446)]), LK, auto=(-8, 0), shade_col=LK_D)
    d.line(smooth([(170, 430), (256, 440), (342, 430)], closed=False), 5, GILT)
    # plate (seen from slightly above)
    d.part(ell(256, 268, 214, 70), LK_D)
    pd = ell(256, 258, 214, 66)
    def ex(dd):
        dd.fill(ell(256, 262, 176, 50), LK_L, 0.55)
        dd.line(ell(256, 258, 196, 58), 5, GILT)
        # ring of tiny painted larkspur flowers around the rim
        for i in range(14):
            a = math.radians(i * 360 / 14 + 8)
            x, y = 256 + 186 * math.cos(a), 258 + 54 * math.sin(a)
            dd.fill(ell(x, y, 8, 6), VIO if i % 2 else VIO_L)
            dd.fill(ell(x + 6, y + 4, 4, 3), "#5f8a57")
        # central sprig
        for k, (ox, oy, rr) in enumerate([(-30, 0, 10), (-12, -8, 9), (6, -4, 9), (22, 4, 8), (38, -2, 7)]):
            dd.fill(ell(256 + ox, 256 + oy, rr, rr * 0.7), VIO_L if k % 2 else VIO)
        dd.line(smooth([(214, 270), (256, 262), (300, 258)], closed=False), 3.5, "#4f7a4a")
    d.part(pd, LK, extra=ex)


@item("larkspur_vase")
def larkspur_vase(d):
    d.shadow(256, 452, 130, 22)
    bd = lathe([(52, 78), (40, 96), (34, 140), (60, 200), (108, 270), (118, 330), (98, 396), (70, 430), (68, 446)])
    def ex(dd):
        larkspur_spike(dd, 244, 420, 230, 1.6, -10)
        larkspur_spike(dd, 286, 424, 160, 1.2, 14)
        larkspur_spike(dd, 206, 424, 120, 1.0, -16)
        dd.line(smooth([(196, 100), (256, 108), (316, 100)], closed=False), 6, GILT)
        dd.line(smooth([(180, 420), (256, 430), (332, 420)], closed=False), 6, GILT)
    d.part(bd, LK, shade=[ell(330, 320, 70, 200)], light=[ell(204, 290, 14, 70), ell(232, 130, 6, 22)], extra=ex, shade_col=LK_D, light_col=LK_L)
    d.part(ell(256, 80, 54, 14), LK_D)
    d.fill(ell(256, 82, 40, 9), dk(LK_D, 0.4))


# --- Hollis & Wren "Bluebird" ------------------------------------------------
def bluebird(d, x, y, s=1.0, flip=False):
    k = -1 if flip else 1
    body = smooth([(x - 26 * s * k, y + 4 * s), (x - 6 * s * k, y - 14 * s), (x + 16 * s * k, y - 12 * s), (x + 26 * s * k, y - 2 * s),
                   (x + 44 * s * k, y - 4 * s, 'c'), (x + 26 * s * k, y + 8 * s), (x + 4 * s * k, y + 14 * s)])
    d.fill(body, COB)
    d.fill(smooth([(x - 4 * s * k, y - 4 * s), (x + 16 * s * k, y - 22 * s), (x + 22 * s * k, y - 2 * s)]), COB_L)
    d.fill(poly([(x - 26 * s * k, y + 2 * s), (x - 38 * s * k, y - 2 * s), (x - 28 * s * k, y + 8 * s)]), "#d8a24a")
    d.fill(ell(x - 14 * s * k, y - 2 * s, 2.6 * s), "#f3efe6")


def blue_bands(d, y1, y2, xl, xr):
    d.line(smooth([(xl, y1), (256, y1 + 10), (xr, y1)], closed=False), 7, COB)
    d.line(smooth([(xl, y2), (256, y2 + 10), (xr, y2)], closed=False), 4, COB)


def hollis_cup_saucer(d):
    """The Bluebird saucer seen from the side, as it looks under a cup (stack art)."""
    d.part(ell(256, 420, 204, 36), HW_D)
    d.part(ell(256, 412, 200, 32), HW, extra=lambda dd: [dd.line(ell(256, 412, 176, 26), 5, COB), dd.fill(ell(256, 414, 96, 13), HW_D, 0.7)])


@item("hollis_bluebird_teacup")
def hollis_teacup(d):
    """The cup alone and empty: its saucer is a separate item (and only joins it in a stack)."""
    d.shadow(250, 446, 130, 20)
    d.raw('<g transform="translate(-54 -42) scale(1.2)">')
    hd = smooth([(330, 266), (386, 252), (402, 286), (380, 326), (338, 338), (336, 318), (370, 306), (382, 286), (370, 272), (338, 284)])
    d.part(hd, HW, auto=(5, 5), shade_col=HW_D)
    d.part(rrect(208, 384, 96, 20, 7), HW_D)
    cup = smooth([(140, 212, 'c'), (372, 212, 'c'), (362, 290), (326, 356), (290, 390, 'c'), (222, 390, 'c'), (186, 356), (150, 290)])
    def ex(dd):
        bluebird(dd, 248, 306, 1.3)
        dd.line(smooth([(146, 238), (256, 250), (366, 238)], closed=False), 7, COB)
        dd.line(smooth([(190, 366), (256, 376), (322, 366)], closed=False), 4, COB)
    d.part(cup, HW, shade=[ell(350, 290, 70, 110)], light=[ell(184, 264, 12, 32)], extra=ex, shade_col=HW_D)
    d.part(ell(256, 212, 116, 24), HW)
    # the empty inside: pale bowl, deeper on the near side, a blue line round the lip
    d.fill(ell(256, 215, 103, 18), HW_D)
    d.fill(ell(262, 219, 84, 12), dk(HW_D, 0.16))
    d.line(ell(256, 213, 106, 20), 2.4, COB, 0.75)
    d.raw("</g>")


@item("hollis_bluebird_saucer")
def hollis_saucer(d):
    d.shadow(256, 420, 200, 36)
    d.part(ell(256, 296, 212, 120), HW_D)
    def ex(dd):
        dd.fill(ell(256, 290, 120, 64), HW_D, 0.45)
        dd.line(ell(256, 288, 186, 100), 8, COB)
        dd.line(ell(256, 288, 172, 90), 3, COB)
        dd.line(ell(256, 290, 72, 38), 4, COB)
        bluebird(dd, 210, 220, 0.9)
        bluebird(dd, 312, 364, 0.9, True)
        for a in range(0, 360, 30):
            r = math.radians(a)
            dd.fill(ell(256 + 154 * math.cos(r), 288 + 82 * math.sin(r), 5), COB_L)
    d.part(ell(256, 288, 206, 114), HW, extra=ex, light=[ell(150, 240, 30, 14)])


@item("hollis_bluebird_teapot")
def hollis_teapot(d):
    def deco(dd):
        bluebird(dd, 250, 334, 1.9)
        blue_bands(dd, 256, 404, 100, 412)
    teapot(d, HW, HW_D, "#ffffff", deco)
    d.line(smooth([(190, 214), (256, 206), (322, 214)], closed=False), 5, COB)


@item("hollis_bluebird_creamer")
def hollis_creamer(d):
    d.shadow(256, 450, 140, 22)
    hd = smooth([(318, 236), (370, 228), (388, 276), (366, 336), (326, 360), (318, 340), (346, 314), (360, 276), (348, 254), (322, 262)])
    d.part(hd, HW, auto=(6, 6), shade_col=HW_D)
    bd = smooth([(164, 222, 'c'), (134, 204, 'c'), (186, 216), (256, 224), (326, 216), (342, 236), (330, 270), (340, 330),
                 (330, 396), (306, 434), (296, 446, 'c'), (216, 446, 'c'), (206, 434), (182, 396), (172, 330), (182, 270), (172, 240)])
    def ex(dd):
        bluebird(dd, 250, 340, 1.15)
        dd.line(smooth([(150, 244), (256, 256), (360, 244)], closed=False), 7, COB)
        dd.line(smooth([(170, 420), (256, 430), (342, 420)], closed=False), 4, COB)
    d.part(bd, HW, shade=[ell(330, 340, 60, 130)], light=[ell(200, 300, 12, 36)], extra=ex, shade_col=HW_D)


@item("uranium_candy_dish")
def uranium_dish(d):
    G = "#c9e05a"
    GD = "#93ad2e"
    d.shadow(256, 446, 176, 26)
    d.part(lathe([(40, 360), (34, 392), (66, 424), (92, 444)]), G, auto=(-8, 0), shade_col=GD)
    # scalloped bowl
    pts = []
    for i in range(16):
        t = i / 15
        x = 76 + t * 360
        pts.append((x, 244 + (10 if i % 2 else 0)))
    bowl = smooth([(76, 244, 'c')] + [(436 - 360 * i / 15, 250 + (12 if i % 2 else 0) - 2) for i in range(0)] +
                  [(436, 244, 'c'), (420, 300), (360, 350), (300, 368), (212, 368), (152, 350), (92, 300)])
    def ex(dd):
        for k in range(9):
            x = 110 + k * 37
            dd.line(smooth([(x, 250), (x + (256 - x) * 0.25, 330), (x + (256 - x) * 0.4, 368)], closed=False), 7, GD, 0.55)
        dd.fill(ell(190, 290, 22, 46), "#f2ffb0", 0.6)
    d.part(bowl, G, extra=ex, shade=[ell(380, 330, 120, 60)], shade_col=GD)
    # rim ellipse with scallops
    rim = []
    for i in range(24):
        a = math.radians(i * 15)
        r = 1.0 if i % 2 else 0.94
        rim.append((256 + 182 * r * math.cos(a), 244 + 46 * r * math.sin(a)))
    d.part(smooth(rim), lt(G, 0.25), extra=lambda dd: dd.fill(ell(256, 250, 150, 32), GD, 0.65))
    # glow hint
    d.fill(ell(256, 250, 110, 20), "#eaff6a", 0.35)


@item("souvenir_mug")
def souvenir_mug(d):
    d.shadow(250, 446, 140, 22)
    M = "#f1e6cf"
    hd = smooth([(328, 220), (392, 214), (410, 272), (390, 340), (330, 368), (326, 340), (372, 318), (382, 274), (370, 244), (330, 252)])
    d.part(hd, M, auto=(6, 6))
    bd = smooth([(146, 170, 'c'), (346, 170, 'c'), (338, 300), (334, 420), (316, 444, 'c'), (176, 444, 'c'), (158, 420), (154, 300)])
    def ex(dd):
        # printed waterfall cartoon (faded)
        dd.fill(rrect(178, 232, 136, 120, 18), "#7fb2c4", 0.9)
        dd.fill(poly([(178, 300), (220, 250), (250, 280), (284, 236), (314, 290), (314, 352), (178, 352)]), "#6a8f5a")
        dd.fill(rrect(236, 246, 22, 106, 6), "#e8f4f6")
        dd.fill(ell(247, 352, 34, 9), "#e8f4f6")
        dd.line(rrect(178, 232, 136, 120, 18), 4, "#3b6f7f")
        dd.line(smooth([(190, 380), (246, 372), (302, 380)], closed=False), 7, "#c46a5a")
        # chips / crazing
        dd.line(smooth([(166, 200), (182, 214), (176, 236)], closed=False), 2.5, INK, 0.5)
        dd.fill(ell(178, 172, 14, 8), "#d8c7a8")
    d.part(bd, M, shade=[rrect(290, 160, 80, 300)], light=[rrect(168, 190, 12, 220, 6)], extra=ex)
    # empty, with the old coffee ring stained inside
    d.part(ell(246, 172, 100, 20), dk(M, 0.1))
    d.fill(ell(246, 175, 88, 15), dk(M, 0.24))
    d.fill(ell(250, 178, 72, 11), dk(M, 0.36))
    d.line(smooth([(166, 178), (200, 187), (246, 190), (292, 187), (326, 178)], closed=False), 3.4, "#8a5a34", 0.7)
