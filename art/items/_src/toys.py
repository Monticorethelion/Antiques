from lib import *

TR = "#c8473a"   # tin red
TY = "#e8b84a"   # tin yellow
TB = "#3f6f9a"   # tin blue
TS = "#b9c0c4"   # tin silver
TS_D = "#808a91"


def key(d, x, y, s=1.0):
    d.part(rrect(x, y - 6 * s, 30 * s, 12 * s, 4), TS, auto=(0, 3))
    d.part(smooth([(x + 30 * s, y), (x + 44 * s, y - 22 * s), (x + 62 * s, y - 12 * s), (x + 56 * s, y), (x + 62 * s, y + 12 * s),
                   (x + 44 * s, y + 22 * s)]), TS, auto=(-3, 4), sw=7)


def whirl(d, x, y, r):
    """Whirligig Works logo: a little four-blade pinwheel in a circle."""
    d.fill(ell(x, y, r), TY)
    for i in range(4):
        a = i * 90
        pts = rot([(x, y), (x + r * 0.85, y - r * 0.2), (x + r * 0.6, y + r * 0.45)], a, x, y)
        d.fill(poly(pts), TR)
    d.line(ell(x, y, r), 2.5, INK)


@item("tin_robot")
def tin_robot(d):
    d.shadow(256, 452, 150, 22)
    # legs + feet
    for sx in (-1, 1):
        d.part(rrect(256 + sx * 44 - 26, 350, 52, 78, 6), TS, auto=(sx * 6, 0), shade_col=TS_D)
        d.part(rrect(256 + sx * 48 - 40, 418, 80, 30, 10), TR, auto=(0, 6))
    # arms, hung from a shoulder axle that runs into the body
    for sx in (-1, 1):
        d.part(rrect(256 + sx * 100 - 22, 230, 44, 18, 6), TS_D, sw=7)
        arm = rot([(256 + sx * 104, 236), (256 + sx * 136, 236), (256 + sx * 136, 330), (256 + sx * 104, 330)], -sx * 12, 256 + sx * 120, 240)
        d.part(poly(arm), TS, auto=(sx * 6, 0), shade_col=TS_D)
        d.part(ell(256 + sx * 117, 246, 9), TY, sw=5)
        cx = (arm[2][0] + arm[3][0]) / 2
        cy = (arm[2][1] + arm[3][1]) / 2
        d.part(smooth([(cx - 20, cy), (cx - 24, cy + 26), (cx - 6, cy + 40), (cx, cy + 22), (cx + 6, cy + 40), (cx + 24, cy + 26), (cx + 20, cy)]), TS_D, sw=7)
    # torso
    def tex(dd):
        dd.fill(rrect(178, 252, 156, 22, 4), TY)
        dd.fill(rrect(196, 282, 120, 62, 8), "#2d3d4a")
        for i, c in enumerate(["#e85b4a", "#f0d060", "#7fd27a", "#5fb0e8"]):
            dd.fill(ell(214 + i * 28, 300, 9), c)
        for i in range(5):
            dd.fill(rrect(206 + i * 20, 322, 12, 12, 2), TS)
        dd.fill(rrect(178, 354, 156, 14, 3), TY)
        whirl(dd, 302, 226, 13)
    d.part(rrect(168, 210, 176, 156, 18), TR, extra=tex, shade=[rrect(300, 200, 60, 180)], light=[rrect(180, 220, 10, 120, 5)])
    # neck + head
    d.part(rrect(234, 192, 44, 22, 4), TS_D)
    def hx(dd):
        dd.fill(rrect(190, 116, 132, 30, 6), "#2d3d4a")
        for sx in (-1, 1):
            dd.fill(ell(256 + sx * 30, 131, 13), "#f0d060")
            dd.fill(ell(256 + sx * 30, 131, 6), "#e85b4a")
        for i in range(6):
            dd.fill(rrect(212 + i * 16, 164, 8, 14, 2), "#2d3d4a")
    d.part(rrect(178, 92, 156, 104, 22), TS, extra=hx, shade=[rrect(300, 80, 60, 130)], light=[rrect(190, 102, 10, 80, 5)], shade_col=TS_D)
    # ear bolts + antenna
    for sx in (-1, 1):
        d.part(rrect(256 + sx * 86 - 10, 120, 20, 44, 6), TR)
    d.line("M256 92 L256 54", 7)
    d.part(ell(256, 50, 14), TY, auto=(-3, 3))


@item("tin_rocket")
def tin_rocket(d):
    d.shadow(256, 452, 160, 22)
    cx = 256
    # fins
    for sx in (-1, 1):
        fin = [(cx + sx * 50, 300), (cx + sx * 118, 380), (cx + sx * 122, 440), (cx + sx * 60, 420)]
        d.part(smooth([fin[0] + ('c',), fin[1], fin[2] + ('c',), fin[3] + ('c',)]), TR, auto=(sx * 6, 0))
    d.part(rrect(cx - 10, 330, 20, 116, 6), TR)
    # flame stub
    d.part(smooth([(cx - 34, 420, 'c'), (cx + 34, 420, 'c'), (cx + 20, 446), (cx, 452), (cx - 20, 446)]), TY)
    body = lathe([(4, 46), (34, 96), (62, 180), (70, 260), (64, 350), (44, 424)])
    def ex(dd):
        dd.fill(rrect(150, 300, 220, 20), TB)
        dd.fill(rrect(150, 150, 220, 18), TR)
        dd.fill(ell(256, 220, 30), "#2d3d4a")
        dd.fill(ell(256, 220, 22), "#7fc4e0")
        dd.fill(ell(248, 212, 8), "#d8f2fa")
        dd.line(ell(256, 220, 30), 6, TY)
        for y in (180, 270, 340, 380):
            for x in (210, 300):
                dd.fill(ell(x, y, 3.5), TS_D)
        whirl(dd, 256, 360, 16)
    d.part(body, TS, extra=ex, shade=[rrect(282, 30, 80, 420)], light=[rrect(214, 120, 10, 240, 5)], shade_col=TS_D)
    d.part(smooth([(cx - 30, 110, 'c'), (cx, 40), (cx + 30, 110, 'c')]), TR, auto=(-5, 0))


@item("tin_mouse")
def tin_mouse(d):
    d.shadow(250, 440, 170, 22)
    M = "#9aa3a8"
    # tail
    d.line(smooth([(370, 380), (420, 370), (448, 330), (430, 300), (410, 318)], closed=False), 7)
    body = smooth([(88, 380), (130, 300), (210, 250), (300, 250), (370, 300), (384, 380, 'c'), (370, 410), (110, 410)])
    def ex(dd):
        dd.fill(smooth([(150, 330), (220, 290), (320, 296), (360, 350), (350, 400), (160, 400)]), lt(M, 0.15))
        for i in range(6):
            dd.line(smooth([(180 + i * 28, 270 + abs(i - 2.5) * 6), (176 + i * 28, 320)], closed=False), 4, dk(M, 0.3), 0.6)
        dd.fill(rrect(80, 392, 320, 24), TR)
    d.part(body, M, extra=ex, shade=[ell(300, 410, 140, 50)], shade_col=dk(M, 0.25))
    # ear
    d.part(ell(176, 262, 34, 38), M, extra=lambda dd: dd.fill(ell(178, 266, 20, 24), "#e7a4a0"))
    d.fill(ell(118, 324, 6.5), INK)
    d.fill(ell(116, 322, 2), "#ffffff")
    d.part(ell(86, 370, 10), "#d8726a", sw=6)
    for sx in (0, 1):
        d.line(smooth([(100, 372 + sx * 10), (60, 360 + sx * 22)], closed=False), 3)
    # wheels
    for x in (150, 320):
        d.part(ell(x, 420, 22), TS_D, extra=lambda dd, x=x: dd.fill(ell(x, 420, 8), TY))
    key(d, 360, 300, 1.0)


@item("tin_carousel")
def tin_carousel(d):
    d.shadow(256, 452, 170, 24)
    # base drum
    def bx(dd):
        for i in range(10):
            dd.fill(rrect(96 + i * 34, 380, 17, 60), TY)
    d.part(smooth([(96, 380, 'c'), (416, 380, 'c'), (416, 432), (256, 448), (96, 432)]), TR, extra=bx, shade=[rrect(340, 370, 90, 90)])
    d.part(ell(256, 380, 160, 26), TB)
    # pole
    d.part(rrect(246, 146, 20, 240, 6), TY, auto=(-4, 0))
    # horses
    for x, y, c in [(160, 300, "#f3efe6"), (352, 290, "#f3efe6"), (256, 318, "#e8b84a")]:
        d.line("M%d %d L%d %d" % (x, 170, x, 372), 6, "#c9a24a")
        hb = smooth([(x - 40, y), (x - 20, y - 22), (x + 18, y - 22), (x + 30, y - 46), (x + 50, y - 40), (x + 46, y - 14),
                     (x + 36, y + 6), (x + 30, y + 30, 'c'), (x + 20, y + 30, 'c'), (x + 14, y + 8), (x - 20, y + 10),
                     (x - 28, y + 32, 'c'), (x - 38, y + 32, 'c'), (x - 36, y + 8)])
        d.part(hb, c, auto=(4, 5), extra=lambda dd, x=x, y=y: dd.fill(rrect(x - 12, y - 24, 24, 14, 4), TR))
        d.fill(ell(x + 38, y - 36, 3), INK)
    # canopy
    canopy = smooth([(100, 180, 'c'), (256, 80), (412, 180, 'c')])
    def cx_(dd):
        for i in range(8):
            a = 100 + i * 39
            dd.fill(poly([(256, 80), (a, 190), (a + 19.5, 190)]), TY)
    d.part(canopy, TR, extra=cx_, shade=[poly([(256, 70), (420, 190), (330, 190)])])
    sc = []
    for i in range(9):
        x = 100 + i * 39
        sc += [(x, 178, 'c'), (x + 19.5, 204)]
    sc.append((412, 178, 'c'))
    d.part(smooth(sc + [(412, 172, 'c'), (100, 172, 'c')]), TB)
    d.part(ell(256, 70, 16), TY, auto=(-3, 3))
    whirl(d, 256, 134, 18)


@item("teddy_bear")
def teddy_bear(d):
    F = "#b98a55"
    FD = "#8f6438"
    FL = "#d9b07a"
    PAD = "#e8cfa0"
    d.shadow(256, 452, 160, 22)
    # legs
    for sx in (-1, 1):
        lg = smooth([(256 + sx * 30, 360), (256 + sx * 100, 360), (256 + sx * 132, 420), (256 + sx * 110, 448), (256 + sx * 60, 446)])
        d.part(lg, F, auto=(sx * 6, 4), shade_col=FD)
        d.part(ell(256 + sx * 112, 422, 22, 26), PAD, sw=7)
    # body
    d.part(ell(256, 330, 92, 100), F, auto=(-10, -8), shade_col=FD, light=[ell(240, 330, 46, 60)], light_col=FL)
    # arms
    for sx in (-1, 1):
        arm = smooth([(256 + sx * 70, 262), (256 + sx * 128, 290), (256 + sx * 146, 342), (256 + sx * 126, 362), (256 + sx * 96, 330), (256 + sx * 70, 304)])
        d.part(arm, F, auto=(sx * 5, 6), shade_col=FD)
    # head
    for sx in (-1, 1):
        d.part(ell(256 + sx * 76, 128, 34), F, shade_col=FD, auto=(sx * 4, 4), extra=lambda dd, sx=sx: dd.fill(ell(256 + sx * 76, 132, 18), PAD))
    d.part(ell(256, 186, 98, 86), F, auto=(-8, -8), shade_col=FD, light=[ell(220, 160, 30, 26)], light_col=FL)
    d.part(ell(256, 216, 44, 34), PAD, sw=7)
    d.fill(smooth([(240, 200), (272, 200), (264, 216), (248, 216)]), INK)
    d.line("M256 216 L256 232 M240 238 Q256 248 272 238", 4)
    for sx in (-1, 1):
        d.fill(ell(256 + sx * 36, 176, 9), INK)
        d.fill(ell(256 + sx * 36 - 3, 173, 3), "#ffffff")
    # ribbon bow
    d.part(smooth([(256, 268), (210, 246), (202, 286), (256, 276), (310, 286), (302, 246)]), "#c46a5a", sw=7)
    d.part(ell(256, 272, 12, 11), "#a84f42", sw=6)
    # patch
    d.part(rrect(284, 340, 40, 36, 6), "#8fa58a", sw=5)
    d.line("M290 346 L300 350 M318 368 L308 364", 2.5, INK, 0.7)


@item("whirligig_spinning_top")
def spinning_top(d):
    d.shadow(256, 452, 130, 20)
    # plunger
    d.part(rrect(244, 50, 24, 130, 6), TS, auto=(-4, 0), shade_col=TS_D,
           extra=lambda dd: [dd.line("M244 %d L268 %d" % (y, y + 8), 3, TS_D) for y in range(60, 170, 14)])
    d.part(ell(256, 54, 30, 16), "#c08a52", auto=(0, -4), shade_col="#8f5f34")
    top = smooth([(256, 446, 'c'), (380, 330), (402, 268), (380, 220), (256, 190), (132, 220), (110, 268), (132, 330)])
    def ex(dd):
        cols = [TR, TY, TB, TY, TR, TY, TB, TY]
        for i, c in enumerate(cols):
            x0 = 100 + i * 40
            dd.fill(poly([(x0, 180), (x0 + 40, 180), (256 + (x0 + 40 - 256) * 0.1, 450), (256 + (x0 - 256) * 0.1, 450)]), c)
        dd.fill(rrect(100, 258, 312, 22), TS)
        for x in range(116, 400, 24):
            dd.fill(ell(x, 269, 5), "#ffffff", 0.7)
        whirl(dd, 256, 330, 20)
    d.part(top, TR, extra=ex, shade=[ell(380, 320, 80, 140)], shade_col=None)
    d.part(ell(256, 206, 124, 26), TY, auto=(0, -5), extra=lambda dd: dd.fill(ell(256, 206, 30, 8), TS_D))
    d.part(poly([(244, 440), (268, 440), (256, 462)]), TS_D, sw=6)
