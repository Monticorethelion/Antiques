from lib import *

OAK = "#b98550"
OAK_D = "#8a5e34"
OAK_L = "#d8a870"
MAH = "#8a3e2a"
MAH_D = "#5e2618"
MAH_L = "#b45a3e"
WAL = "#6e4a30"
WAL_D = "#4a2f1c"


def grain(dd, x0, y0, x1, y1, col, n=5, vertical=False, op=0.45):
    for i in range(n):
        if vertical:
            x = x0 + (x1 - x0) * (i + 0.5) / n
            dd.line(smooth([(x, y0), (x + 6, (y0 + y1) / 2), (x - 4, y1)], closed=False), 2.5, col, op)
        else:
            y = y0 + (y1 - y0) * (i + 0.5) / n
            dd.line(smooth([(x0, y), ((x0 + x1) / 2, y + 5), (x1, y - 3)], closed=False), 2.5, col, op)


@item("rocking_chair")
def rocking_chair(d):
    d.shadow(256, 452, 200, 22)
    # back legs/stiles
    d.part(poly([(300, 70), (322, 70), (346, 420), (324, 420)]), OAK, shade_col=OAK_D, auto=(5, 0))
    # rails (spindles)
    for i in range(5):
        x = 312 + i * 0
    for k in range(4):
        y = 96 + k * 46
        d.part(poly([(214 + k * 2, y), (316 + k * 3, y), (318 + k * 3, y + 16), (216 + k * 2, y + 16)]), OAK, sw=7, shade=[rrect(200, y + 10, 140, 8)], shade_col=OAK_D)
    d.part(poly([(206, 70), (228, 70), (240, 300), (218, 300)]), OAK, shade_col=OAK_D, auto=(5, 0))
    # seat
    d.part(poly([(150, 290), (346, 290), (352, 318), (146, 318)]), OAK, light=[rrect(150, 290, 200, 8)], light_col=OAK_L, shade_col=OAK_D)
    d.part(rrect(160, 270, 176, 26, 12), "#8fa58a", extra=lambda dd: dd.line("M172 282 L326 282", 3, "#6f8a6a", 0.8))
    # front legs
    d.part(poly([(158, 316), (178, 316), (176, 420), (156, 420)]), OAK, auto=(4, 0), shade_col=OAK_D)
    d.part(poly([(300, 316), (320, 316), (326, 420), (306, 420)]), OAK, auto=(4, 0), shade_col=OAK_D)
    # arm
    d.part(smooth([(150, 216, 'c'), (300, 206), (312, 222), (156, 236, 'c')]), OAK, sw=8)
    d.part(poly([(158, 230), (172, 230), (170, 290), (156, 290)]), OAK, sw=7)
    d.part(poly([(150, 360), (330, 360), (330, 372), (150, 372)]), OAK, sw=6)
    # rocker
    rk = smooth([(90, 392), (180, 420), (300, 424), (420, 404), (440, 396, 'c'), (436, 412), (306, 444), (176, 440), (84, 406, 'c')])
    d.part(rk, OAK, shade=[rrect(60, 424, 400, 40)], shade_col=OAK_D, light=[ell(250, 422, 120, 3)], light_col=OAK_L)
    # crest rail
    d.part(smooth([(196, 58, 'c'), (256, 44), (332, 58, 'c'), (332, 82, 'c'), (196, 82, 'c')]), OAK, shade_col=OAK_D, auto=(0, -6),
           extra=lambda dd: dd.fill(ell(264, 66, 22, 7), OAK_D, 0.6))


@item("piecrust_table")
def piecrust_table(d):
    d.shadow(256, 452, 170, 22)
    # tripod legs
    for sx, (fx, fy) in [(-1, (96, 440)), (1, (416, 440)), (0, (256, 450))]:
        if sx == 0:
            leg = smooth([(240, 360), (232, 410), (246, 444), (266, 444), (280, 410), (272, 360)])
        else:
            leg = smooth([(256 - sx * 6, 352), (256 + sx * 60, 380), (256 + sx * 120, 420), (fx, fy - 6), (fx - sx * 6, fy + 6),
                          (256 + sx * 110, 438), (256 + sx * 50, 400), (256 - sx * 4, 382)])
        d.part(leg, MAH, auto=(sx * 4 or -4, -4), shade_col=MAH_D)
    # baluster column
    col = lathe([(22, 214), (16, 236), (30, 262), (40, 300), (28, 330), (18, 350), (34, 372)])
    d.part(col, MAH, shade=[rrect(264, 200, 60, 200)], shade_col=MAH_D, light=[rrect(240, 240, 6, 80, 3)], light_col=MAH_L)
    # top with scalloped "piecrust" rim
    rim = []
    for i in range(36):
        a = math.radians(i * 10)
        r = 1.0 if i % 3 else 0.96
        rim.append((256 + 210 * r * math.cos(a), 196 + 52 * r * math.sin(a)))
    d.part(ell(256, 212, 210, 54), MAH_D)
    def tx(dd):
        dd.fill(ell(256, 192, 186, 42), MAH_L, 0.6)
        dd.fill(ell(256, 190, 172, 38), MAH)
        for k in range(4):
            dd.line(smooth([(120 + k * 20, 180 + k * 6), (256, 172 + k * 10), (390 - k * 20, 186 + k * 4)], closed=False), 2.5, MAH_D, 0.5)
        dd.fill(ell(196, 178, 60, 10), "#ffffff", 0.15)
    d.part(smooth(rim), MAH, extra=tx)


@item("steamer_trunk")
def steamer_trunk(d):
    C = "#3f6f6a"   # canvas
    CD = "#2c514d"
    d.shadow(256, 452, 220, 22)
    body = rrect(60, 170, 392, 276, 16)
    def ex(dd):
        # wooden slats
        for x in (130, 382):
            dd.fill(rrect(x - 14, 170, 28, 280), OAK)
            dd.line(rrect(x - 14, 170, 28, 280), 5, OAK_D)
        dd.fill(rrect(60, 300, 392, 26), OAK)
        dd.line(rrect(60, 300, 392, 26), 5, OAK_D)
        # brass corners
        for cx, cy, sx, sy in [(60, 170, 1, 1), (452, 170, -1, 1), (60, 446, 1, -1), (452, 446, -1, -1)]:
            dd.fill(poly([(cx, cy), (cx + sx * 54, cy), (cx, cy + sy * 54)]), "#c9a24a")
            dd.line(poly([(cx, cy), (cx + sx * 54, cy), (cx, cy + sy * 54)]), 4, INK)
        # travel labels
        dd.fill(rrect(170, 350, 86, 60, 6), "#e8d0a8")
        dd.fill(rrect(178, 360, 70, 16), "#c46a5a")
        dd.fill(ell(316, 380, 34, 26), "#e8b84a")
        dd.fill(ell(316, 380, 20, 14), "#2f6f73")
        dd.fill(rrect(240, 200, 60, 50, 4), "#d8c098")
        dd.line("M248 216 L292 216 M248 230 L280 230", 4, "#6b4a6e")
    d.part(body, C, extra=ex, shade=[rrect(400, 160, 60, 300)], shade_col=CD)
    # lid seam + lock
    d.line("M60 210 L452 210", 6)
    d.part(rrect(234, 196, 44, 50, 8), "#c9a24a", extra=lambda dd: dd.fill(rrect(252, 216, 8, 16, 3), INK))
    # handle on top
    d.part(smooth([(206, 172, 'c'), (216, 140), (296, 140), (306, 172, 'c'), (290, 172, 'c'), (284, 156), (228, 156), (222, 172, 'c')]), "#5e3b26", sw=7)


@item("club_armchair")
def club_armchair(d):
    L = "#8a4a30"
    LD = "#5e2f1c"
    LL = "#b06a48"
    d.shadow(256, 456, 220, 22)
    # back
    d.part(smooth([(110, 300), (120, 120), (256, 96), (392, 120), (402, 300)]), L, shade_col=LD, light=[ell(200, 150, 50, 30)], light_col=LL,
           extra=lambda dd: [dd.fill(ell(160 + i * 48, 170 + (abs(i - 2) * 6), 5), LD) for i in range(5)])
    # seat cushion
    d.part(rrect(140, 288, 232, 64, 24), L, light=[rrect(160, 292, 190, 16, 8)], light_col=LL, shade_col=LD)
    # front base
    d.part(rrect(100, 340, 312, 92, 16), L, shade=[rrect(100, 400, 312, 40)], shade_col=LD,
           extra=lambda dd: [dd.fill(ell(118 + i * 23, 352, 3.5), "#c9a24a") for i in range(13)])
    # rolled arms
    for sx in (-1, 1):
        x = 256 + sx * 150
        arm = smooth([(x - 52, 210), (x + 52, 210), (x + 58, 260), (x + 50, 432, 'c'), (x - 50, 432, 'c'), (x - 54, 260)])
        d.part(arm, L, shade=[rrect(x + sx * 20 - 40, 200, 80, 240)] if True else None, shade_col=LD, light=[ell(x - 10, 236, 30, 14)], light_col=LL)
        d.part(ell(x, 232, 40, 30), L, auto=(-sx * 6, -6), shade_col=LD,
               extra=lambda dd, x=x: [dd.line(ell(x, 232, 28 - k * 9, 20 - k * 6), 3, LD, 0.7) for k in range(3)])
    # feet
    for x in (130, 382):
        d.part(rrect(x - 14, 430, 28, 22, 6), WAL_D, sw=6)


@item("mahogany_secretary")
def secretary(d):
    d.shadow(256, 456, 180, 20)
    # bookcase top with glazed doors
    def tx(dd):
        for x in (150, 262):
            dd.fill(rrect(x, 74, 100, 134, 4), "#b9d1cf")
            dd.fill(rrect(x + 6, 86, 88, 10), MAH_D)
            # empty shelves behind the glass: back boards, the shelf's lit edge and its shadow
            dd.fill(rrect(x + 6, 96, 88, 108), dk("#b9d1cf", 0.3), 0.55)
            dd.fill(rrect(x + 6, 144, 88, 12), "#2a1810", 0.25)
            dd.line("M%d 104 V136 M%d 104 V136 M%d 160 V200 M%d 160 V200" % (x + 28, x + 72, x + 28, x + 72), 1.8, MAH_D, 0.35)
            dd.fill(rrect(x + 6, 196, 88, 8), MAH_L, 0.6)
            dd.line("M%d 74 L%d 208 M%d 140 L%d 140" % (x + 50, x + 50, x, x + 100), 5, MAH_D)
            dd.line(rrect(x, 74, 100, 134, 4), 6, MAH_D)
            dd.fill(poly([(x + 10, 200), (x + 40, 80), (x + 54, 80), (x + 24, 200)]), "#ffffff", 0.25)
    d.part(rrect(136, 66, 240, 154, 4), MAH, extra=tx, shade_col=MAH_D)
    # broken-arch pediment
    d.part(smooth([(124, 70, 'c'), (124, 52, 'c'), (200, 30), (236, 40, 'c'), (236, 52, 'c'), (276, 52, 'c'), (276, 40, 'c'), (312, 30), (388, 52, 'c'), (388, 70, 'c')]), MAH, shade_col=MAH_D)
    d.part(smooth([(246, 52, 'c'), (250, 26), (262, 26), (266, 52, 'c')]), "#c9a24a", sw=6)
    # slant-front desk section
    d.part(poly([(120, 220), (392, 220), (392, 230), (120, 230)]), MAH_D, sw=7)
    d.part(poly([(126, 230), (386, 230), (392, 296), (120, 296)]), MAH, shade_col=MAH_D, light=[poly([(130, 236), (380, 236), (382, 246), (128, 246)])], light_col=MAH_L,
           extra=lambda dd: grain(dd, 130, 236, 380, 292, MAH_D, 4))
    # drawers
    for k in range(3):
        y = 300 + k * 46
        d.part(rrect(120, y, 272, 42, 4), MAH, shade_col=MAH_D, extra=lambda dd, y=y: grain(dd, 124, y + 4, 388, y + 38, MAH_D, 2))
        for x in (186, 326):
            d.part(smooth([(x - 18, y + 16), (x, y + 10), (x + 18, y + 16), (x + 14, y + 28), (x - 14, y + 28)]), "#c9a24a", sw=5)
    # bracket feet
    for x, sx in ((126, 1), (386, -1)):
        d.part(poly([(x - sx * 6, 438), (x + sx * 40, 438), (x + sx * 30, 452), (x - sx * 6, 456)]), MAH_D, sw=7)


@item("milking_stool")
def milking_stool(d):
    d.raw('<g transform="translate(256 300) scale(1.35) translate(-256 -330)">')
    _stool(d)
    d.raw('</g>')


def _stool(d):
    P = "#5f8a8a"
    PD = "#43686a"
    d.shadow(256, 452, 150, 22)
    for (x0, x1, sx) in [(200, 120, -1), (312, 392, 1), (262, 270, 0)]:
        leg = poly([(x0 - 10, 290), (x0 + 10, 290), (x1 + 10, 444), (x1 - 10, 444)])
        d.part(leg, OAK, auto=(4, 0), shade_col=OAK_D)
    d.part(ell(256, 284, 140, 40), dk(P, 0.25))
    def tx(dd):
        dd.fill(ell(256, 274, 126, 30), lt(P, 0.12))
        # worn-through paint showing wood
        dd.fill(ell(220, 272, 50, 12), OAK, 0.9)
        dd.fill(ell(300, 280, 24, 7), OAK, 0.8)
        # painted folk flower
        for i in range(5):
            a = math.radians(i * 72)
            dd.fill(ell(290 + 14 * math.cos(a), 266 + 6 * math.sin(a), 8, 5), "#c46a5a")
        dd.fill(ell(290, 266, 5, 3), "#e8b84a")
    d.part(ell(256, 274, 140, 36), P, extra=tx)
