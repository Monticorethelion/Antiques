"""The December finds, part 1: furniture, kitchenware, glass and ceramics (docs/DECISIONS.md 2026-12-22)."""
from lib import *
from furniture import grain, OAK, OAK_D, OAK_L, MAH, MAH_D, MAH_L, WAL, WAL_D

BR = "#c9a24a"
BR_D = "#8f6f28"
STEEL = "#8d979c"


def leg_taper(d, x, y0, y1, w0, w1, col, cold, splay=0, sw=8):
    d.part(poly([(x - w0, y0), (x + w0, y0), (x + splay + w1, y1), (x + splay - w1, y1)]), col, auto=(5, 0), shade_col=cold, sw=sw)


# --- Harrowgate nesting tables: one pattern in three sizes --------------------------------------
def nest_table(d, w, top, inlay):
    x0, x1 = 256 - w / 2, 256 + w / 2
    d.shadow(256, 450, w * 0.56, 20)
    k = w / 420.0
    # back legs (in shade), then the front pair with a turned ankle
    for sx in (-1, 1):
        d.part(rrect(256 + sx * (w / 2 - 50 * k) - 7 * k, top + 40, 14 * k, 446 - top - 62, 3), MAH_D, sw=6)
    d.part(rrect(x0 + 40 * k, 446 - 44, w - 80 * k, 10, 4), MAH_D, sw=6)
    d.part(poly([(x0 + 22 * k, top + 26), (x1 - 22 * k, top + 26), (x1 - 22 * k, top + 66 * k + 14), (x0 + 22 * k, top + 66 * k + 14)]), MAH, shade_col=MAH_D,
           shade=[rrect(x0, top + 24, w, 12)], extra=lambda dd: dd.line("M%s %s H%s" % (f(x0 + 44 * k), f(top + 54 * k + 10), f(x1 - 44 * k)), 3, BR, 0.9))
    for sx in (-1, 1):
        lx = 256 + sx * (w / 2 - 24 * k)
        d.part(smooth([(lx - 11 * k, top + 28, 'c'), (lx + 11 * k, top + 28, 'c'), (lx + 9 * k, 390), (lx + 13 * k, 404), (lx + 8 * k, 418), (lx + 11 * k, 446, 'c'),
                       (lx - 11 * k, 446, 'c'), (lx - 8 * k, 418), (lx - 13 * k, 404), (lx - 9 * k, 390)]), MAH, auto=(4, 0), shade_col=MAH_D, sw=8)
        d.fill(ell(lx, top + 48 * k + 6, 6 * k, 6 * k), BR)
    # the top, seen from a little above: a raised lip and a marquetry shell
    d.part(poly([(x0 + 26 * k, top - 26 * k), (x1 - 26 * k, top - 26 * k), (x1, top + 14), (x1, top + 28), (x0, top + 28), (x0, top + 14)]), MAH_D)
    def tx(dd):
        grain(dd, x0 + 20, top - 24 * k, x1 - 20, top + 12, MAH_D, 4)
        dd.line(poly([(x0 + 44 * k, top - 17 * k), (x1 - 44 * k, top - 17 * k), (x1 - 26 * k, top + 6), (x0 + 26 * k, top + 6)]), 2.6, BR, 0.9)
        inlay(dd, 256, top - 5 * k, k)
        dd.fill(poly([(x0 + 60 * k, top - 24 * k), (x0 + 120 * k, top - 24 * k), (x0 + 80 * k, top + 12), (x0 + 14 * k, top + 12)]), "#ffffff", 0.14)
    d.part(poly([(x0 + 26 * k, top - 26 * k), (x1 - 26 * k, top - 26 * k), (x1, top + 14), (x0, top + 14)]), MAH, extra=tx, mat=None)


def shell(dd, x, y, k):
    dd.fill(ell(x, y, 44 * k, 13 * k), "#e6cf9a")
    for i in range(7):
        a = math.radians(200 + i * 140 / 6.0)
        dd.line("M%s L%s" % (P(x, y + 9 * k), P(x + 42 * k * math.cos(a), y + 9 * k + 20 * k * math.sin(a))), 2.4, WAL_D, 0.8)
    dd.line(ell(x, y, 44 * k, 13 * k), 2.2, WAL_D)


@item("harrowgate_table_large")
def harrowgate_large(d):
    nest_table(d, 420, 174, shell)


@item("harrowgate_table_middle")
def harrowgate_middle(d):
    nest_table(d, 338, 226, shell)


@item("harrowgate_table_small")
def harrowgate_small(d):
    nest_table(d, 262, 272, shell)


# --- Ridley salesman's samples: real furniture at doll size, each on its travelling board with a label
def sample_board(d, w):
    """The green baize sample board with its brass plate: the thing that says 'this is a tiny one'."""
    d.shadow(256, 456, w * 0.62, 18)
    d.part(rrect(256 - w / 2, 416, w, 34, 7), "#3f6a52", mat="felt", auto=(0, -7))
    d.part(rrect(218, 424, 76, 20, 4), BR, sw=5, mat=None, extra=lambda dd: dd.line("M230 431 H282 M238 437 H274", 2.4, WAL_D, 0.8))


@item("ridley_wardrobe")
def ridley_wardrobe(d):
    sample_board(d, 330)
    for sx in (-1, 1):
        d.part(ell(256 + sx * 98, 408, 17, 13), OAK_D, sw=7)
    d.part(rrect(130, 112, 252, 290, 5), OAK, shade_col=OAK_D, shade=[rrect(352, 100, 60, 320)], mat="wood")
    for x in (146, 262):
        def door(dd, x=x):
            dd.fill(smooth([(x + 14, 220, 'c'), (x + 14, 160), (x + 52, 138), (x + 90, 160), (x + 90, 220, 'c')]), OAK_L)
            dd.line(smooth([(x + 14, 220, 'c'), (x + 14, 160), (x + 52, 138), (x + 90, 160), (x + 90, 220, 'c')]), 3.4, OAK_D)
            dd.fill(rrect(x + 14, 240, 76, 72, 4), OAK_L)
            dd.line(rrect(x + 14, 240, 76, 72, 4), 3.4, OAK_D)
        d.part(rrect(x, 124, 104, 204, 4), OAK, extra=door, sw=7, shade_col=OAK_D)
    d.part(rrect(146, 338, 220, 52, 4), OAK, sw=7, auto=(0, 5), shade_col=OAK_D)
    for x, y in ((238, 232), (274, 232), (206, 364), (306, 364)):
        d.part(ell(x, y, 8), BR, sw=4, mat=None)
    # cornice with a carved crest
    d.part(smooth([(112, 116, 'c'), (112, 96, 'c'), (190, 82), (256, 52), (322, 82), (400, 96, 'c'), (400, 116, 'c')]), OAK, auto=(0, -7), shade_col=OAK_D,
           extra=lambda dd: [dd.fill(ell(256, 86, 26, 12), OAK_L), dd.line(ell(256, 86, 26, 12), 2.4, OAK_D), dd.line("M256 76 V96 M240 80 L272 92 M272 80 L240 92", 2, OAK_D)])


@item("ridley_rolltop")
def ridley_rolltop(d):
    sample_board(d, 392)
    # two pedestals of drawers either side of the kneehole
    d.part(rrect(188, 282, 136, 128, 2), "#3a2416", sw=6, mat=None)
    for x in (84, 312):
        d.part(rrect(x, 276, 116, 140, 4), WAL, shade_col=WAL_D, auto=(7, 0), mat="wood")
        for k in range(3):
            d.part(rrect(x + 11, 288 + k * 41, 94, 34, 3), lt(WAL, 0.12), sw=5, shade_col=WAL_D, auto=(0, 4))
            d.part(ell(x + 58, 305 + k * 41, 8, 6), BR, sw=3.5, mat=None)
    d.part(rrect(66, 252, 380, 28, 6), WAL, shade_col=WAL_D, auto=(0, 6), mat="wood")
    # the tambour roll, half open on its pigeonholes
    side = smooth([(82, 252, 'c'), (82, 214), (112, 150), (172, 112, 'c'), (340, 112, 'c'), (400, 150), (430, 214), (430, 252, 'c')])
    def roll(dd):
        dd.fill(rrect(106, 186, 300, 70), "#3a2416")
        for k in range(7):
            dd.line("M%s 190 V252" % f(118 + k * 46), 4, lt(WAL, 0.18))
        dd.line("M106 220 H406", 4, lt(WAL, 0.18))
        for k in range(6):
            y = 122 + k * 12
            dd.fill(rrect(80, y, 360, 9, 3), lt(WAL, 0.16) if k % 2 else WAL)
            dd.line("M80 %s H440" % f(y + 10), 2.2, WAL_D, 0.9)
        dd.fill(rrect(104, 184, 304, 10, 4), lt(WAL, 0.25))
        dd.fill(ell(196, 189, 9, 4), BR)
        dd.fill(ell(316, 189, 9, 4), BR)
    d.part(side, WAL, extra=roll, mat=None)
    d.part(rrect(156, 98, 200, 18, 5), WAL, shade_col=WAL_D, auto=(0, 5), mat=None)


@item("ridley_ladderback")
def ridley_ladderback(d):
    sample_board(d, 250)
    # back posts with acorn finials
    for sx in (-1, 1):
        x = 256 + sx * 72
        d.part(rrect(x - 9, 78, 18, 334, 6), OAK, auto=(4, 0), shade_col=OAK_D, sw=8, mat="wood")
        d.part(smooth([(x - 9, 82, 'c'), (x - 11, 62), (x, 44), (x + 11, 62), (x + 9, 82, 'c')]), OAK, sw=7, shade_col=OAK_D, auto=(3, 0), mat=None)
    for k in range(4):
        y = 98 + k * 42
        d.part(smooth([(190, y + 10, 'c'), (256, y - 6), (322, y + 10, 'c'), (322, y + 28, 'c'), (256, y + 18), (190, y + 28, 'c')]), OAK, sw=7, auto=(0, 5), shade_col=OAK_D, mat=None)
    # front legs, stretchers, rush seat
    for y in (350, 384):
        d.part(rrect(178, y, 156, 11, 5), OAK_D, sw=6, mat=None)
    for sx in (-1, 1):
        x = 256 + sx * 92
        d.part(rrect(x - 10, 284, 20, 132, 6), OAK, auto=(4, 0), shade_col=OAK_D, sw=8, mat="wood")
    R = "#d9b86a"
    def rush(dd):
        for k in range(8):
            dd.line("M%s 262 L256 288 L%s 262" % (f(150 + k * 14), f(362 - k * 14)), 2.2, "#a07e34", 0.7)
            dd.line("M%s 316 L256 290 L%s 316" % (f(150 + k * 14), f(362 - k * 14)), 2.2, "#a07e34", 0.7)
        dd.line("M172 262 L256 289 L340 262 M150 316 L256 289 L362 316", 3, "#8a6a28", 0.8)
    d.part(smooth([(176, 260, 'c'), (336, 260, 'c'), (368, 312), (358, 320, 'c'), (154, 320, 'c'), (144, 312)]), R, extra=rush, mat=None)


@item("factory_stool")
def factory_stool(d):
    S = "#5f7f86"
    SD = "#3f5a61"
    d.shadow(256, 456, 160, 18)
    # far legs and the X brace
    for sx in (-1, 1):
        d.part(poly([(256 + sx * 60 - 10, 150), (256 + sx * 60 + 10, 150), (256 + sx * 96 + 9, 430), (256 + sx * 96 - 9, 430)]), SD, sw=7)
    d.line("M150 356 L362 306 M362 356 L150 306", 13, INK)
    d.line("M150 356 L362 306 M362 356 L150 306", 7, STEEL)
    for sx in (-1, 1):
        d.part(poly([(256 + sx * 86 - 15, 146), (256 + sx * 86 + 15, 146), (256 + sx * 146 + 13, 446), (256 + sx * 146 - 13, 446)]), S, auto=(6, 0), shade_col=SD,
               extra=lambda dd, sx=sx: dd.line("M%s L%s" % (P(256 + sx * 86, 160), P(256 + sx * 144, 440)), 3.4, SD, 0.8))
        d.part(rrect(256 + sx * 147 - 18, 434, 36, 16, 6), "#2b2b30", sw=6, mat=None)
    # pressed steel seat, seen from just above, with a hand hole and drain dimples
    d.part(smooth([(132, 120), (256, 160), (380, 120), (372, 158), (256, 182), (140, 158)]), SD)
    def seat(dd):
        dd.fill(ell(256, 116, 104, 24), lt(S, 0.14))
        dd.fill(ell(256, 116, 24, 8), "#24303f")
        for a in range(0, 360, 60):
            r = math.radians(a + 30)
            dd.fill(ell(256 + 66 * math.cos(r), 116 + 15 * math.sin(r), 5, 2.6), "#24303f", 0.8)
        dd.fill(ell(186, 104, 28, 6), "#ffffff", 0.35)
        dd.fill(ell(330, 132, 16, 5), "#9a5a32", 0.8)
    d.part(ell(256, 116, 130, 36), S, extra=seat)


@item("gossip_bench")
def gossip_bench(d):
    G = "#a3b58f"
    GD = "#74885f"
    d.shadow(256, 452, 224, 20)
    for x in (72, 214, 316, 440):
        leg_taper(d, x, 316, 444, 11, 7, WAL, WAL_D, -6 if x < 256 else 6)
    # chair back with three slats
    for x in (62, 218):
        d.part(rrect(x - 9, 120, 18, 200, 6), WAL, auto=(4, 0), shade_col=WAL_D, sw=8)
    for x in (100, 140, 180):
        d.part(rrect(x - 9, 142, 18, 150, 5), lt(WAL, 0.1), sw=6)
    d.part(smooth([(46, 144, 'c'), (52, 112), (140, 94), (228, 112), (234, 144, 'c')]), WAL, auto=(0, 6), shade_col=WAL_D)
    # upholstered seat with piping and buttons
    def seat(dd):
        for x in (90, 146, 202):
            dd.fill(ell(x, 292, 6, 4), GD)
            dd.line("M%s 286 l-8 -8 M%s 286 l8 -8" % (f(x), f(x)), 2, GD, 0.7)
        dd.line("M50 306 H246", 4, "#e9dcb8", 0.9)
    d.part(smooth([(46, 312, 'c'), (44, 284), (70, 268), (226, 268), (250, 284), (248, 312, 'c')]), G, extra=seat, shade_col=GD, auto=(0, 6), mat="fabric")
    d.part(rrect(44, 310, 424, 24, 6), WAL, auto=(0, 6), shade_col=WAL_D)
    # telephone cabinet: a shelf for the phone, a slot for the directory
    d.part(rrect(288, 176, 176, 142, 6), WAL, shade_col=WAL_D, auto=(7, 0))
    d.part(rrect(306, 212, 140, 58, 4), "#3a2416", sw=6, mat=None, extra=lambda dd: dd.fill(rrect(306, 258, 140, 12), lt(WAL, 0.2), 0.7))
    d.part(rrect(306, 280, 140, 28, 4), lt(WAL, 0.12), sw=6, extra=lambda dd: None)
    d.part(ell(376, 294, 8, 6), BR, sw=4, mat=None)
    d.part(poly([(280, 182), (294, 158), (458, 158), (474, 182)]), lt(WAL, 0.1), sw=8, light=[rrect(300, 160, 150, 6)])


@item("barbers_chair")
def barbers_chair(d):
    R = "#a8382e"
    RD = "#74221c"
    CH = "#c3c9cc"
    CHD = "#858f95"
    d.shadow(256, 466, 170, 18)
    # chrome base, hydraulic column, pump lever
    d.part(smooth([(140, 460, 'c'), (150, 436), (220, 420), (292, 420), (362, 436), (372, 460, 'c')]), CH, shade_col=CHD, auto=(-6, 6), mat="chrome")
    d.part(rrect(232, 338, 48, 86, 5), CH, shade_col=CHD, auto=(8, 0), mat="chrome")
    d.line("M280 404 L404 366", 14, INK)
    d.line("M280 404 L404 366", 8, CH)
    d.part(ell(410, 364, 13), "#2b2b30", sw=5, mat=None)
    # footrest on its bracket (to the left)
    d.line(smooth([(196, 330), (138, 356), (112, 404)], closed=False), 18, INK)
    d.line(smooth([(196, 330), (138, 356), (112, 404)], closed=False), 11, CH)
    d.part(poly([(66, 396), (146, 384), (152, 402), (72, 416)]), CH, shade_col=CHD, auto=(0, 5), sw=8, mat="chrome", extra=lambda dd: [dd.line("M%s 398 l4 14" % f(x), 2.4, CHD) for x in range(82, 146, 12)])
    # headrest and back
    d.part(rrect(300, 88, 16, 40, 4), CH, sw=6, mat=None)
    d.part(rrect(256, 42, 104, 56, 20), R, auto=(6, 6), shade_col=RD, extra=lambda dd: dd.line("M308 42 V98", 3, RD))
    back = smooth([(240, 128), (300, 112), (372, 124), (384, 200), (364, 300), (238, 300), (226, 210)])
    def tuft(dd):
        for k in range(4):
            x = 262 + k * 30
            dd.line(smooth([(x, 120), (x - 4, 210), (x - 8, 300)], closed=False), 3.2, RD, 0.9)
        for yy in (160, 206, 252):
            for k in range(3):
                dd.fill(ell(276 + k * 30, yy, 5), "#e9d6a8")
    d.part(back, R, extra=tuft, auto=(8, 6), shade_col=RD)
    # seat cushion, enamel seat pan, arm with a chrome post
    d.part(smooth([(150, 292, 'c'), (146, 272), (170, 260), (356, 262), (372, 280), (366, 304, 'c')]), R, auto=(0, 7), shade_col=RD)
    d.part(smooth([(148, 300, 'c'), (374, 300, 'c'), (350, 340), (180, 340)]), "#f1ead8", mat="enamel", shade_col="#cfc4a8", auto=(0, -7))
    for x in (188, 344):
        d.part(rrect(x - 7, 218, 14, 52, 3), CH, sw=6, mat=None, shade_col=CHD, auto=(3, 0))
    d.part(smooth([(150, 214), (170, 198), (364, 198), (376, 212), (364, 226), (166, 228)]), RD, sw=8, light=[rrect(172, 202, 180, 6, 3)], light_col=R)


@item("revolving_bookcase")
def revolving_bookcase(d):
    d.shadow(256, 462, 160, 18)
    # cruciform foot on castors, spindle
    for x in (142, 370):
        d.part(ell(x, 450, 12), BR, sw=5, mat=None)
    d.part(smooth([(120, 442, 'c'), (128, 420), (220, 398), (292, 398), (384, 420), (392, 442, 'c')]), OAK, auto=(0, 6), shade_col=OAK_D)
    d.part(rrect(236, 384, 40, 20, 4), OAK_D, sw=7)
    # three empty tiers: slatted ends, the pillar behind, one shelf in light and shade
    for k in range(3):
        y = 96 + k * 98
        d.part(rrect(116, y, 280, 82), "#4a3220", sw=6, mat=None,
               extra=lambda dd, y=y: [dd.fill(rrect(222, y, 68, 82), OAK_D), dd.line("M256 %s v82" % f(y), 3, WAL_D, 0.8), dd.fill(rrect(116, y + 68, 280, 16), OAK, 0.85), dd.fill(rrect(116, y, 280, 16), "#1e1209", 0.45)])
        for x in (116, 146, 352, 382):
            d.part(rrect(x - 2, y, 16, 84, 2), OAK, sw=5, auto=(4, 0), shade_col=OAK_D, mat=None)
    for k in range(4):
        y = 78 + k * 98
        d.part(rrect(98, y, 316, 20, 5), OAK, auto=(0, 6), shade_col=OAK_D, sw=8)
    # the round-cornered top, and a turn-me arrow worn by fingers: a brass index plate
    d.part(smooth([(94, 82, 'c'), (120, 62), (392, 62), (418, 82, 'c')]), OAK_L, sw=8, mat=None, light=[rrect(140, 66, 160, 5)])
    d.part(rrect(226, 80, 60, 15, 4), BR, sw=4, mat=None, extra=lambda dd: dd.line("M238 87 H274 M268 83 L275 87 L268 91", 2.4, WAL_D))


@item("apothecary_chest")
def apothecary_chest(d):
    PT = "#5c7f78"
    PTD = "#3d5b56"
    d.shadow(256, 464, 226, 18)
    for x in (62, 418):
        d.part(poly([(x, 428), (x + 32, 428), (x + 26, 458), (x + 6, 458)]), PTD, sw=7)
    d.part(rrect(44, 90, 424, 346, 5), PT, shade_col=PTD, auto=(8, 0), mat="painted_wood")
    n = 0
    for r in range(4):
        for c in range(6):
            x, y = 60 + c * 66, 106 + r * 80
            col = OAK if (r * 5 + c * 3) % 4 else lt(OAK, 0.12)
            locked = (r == 2 and c == 4)
            d.shape(rrect(x, y, 60, 72, 3), col, 3.6)
            d.fill(poly([(x + 3, y + 64), (x + 57, y + 64), (x + 57, y + 69), (x + 3, y + 69)]), OAK_D, 0.6)
            d.fill(rrect(x + 3, y + 3, 54, 3), "#fff4dc", 0.45)
            # paper label with a scribbled name, a little china knob; one drawer has an iron lock instead
            d.fill(rrect(x + 9, y + 10, 42, 22, 2), "#f1e6cb")
            d.line("M%s %s h%s M%s %s h%s" % (f(x + 14), f(y + 18), f(20 + (n * 7) % 13), f(x + 14), f(y + 25), f(14 + (n * 5) % 15)), 2.2, "#6b4a6e", 0.75)
            if locked:
                d.part(rrect(x + 19, y + 38, 22, 24, 4), "#3a3a40", sw=4, mat=None)
                d.fill(ell(x + 30, y + 46, 3.6), "#e8b84a")
                d.fill(rrect(x + 28.5, y + 47, 3, 9), "#e8b84a")
            else:
                d.shape(ell(x + 30, y + 50, 8.5), "#f7f1e2", 3)
            n += 1
    d.part(poly([(30, 92), (52, 62), (460, 62), (482, 92)]), PT, shade_col=PTD, auto=(0, 7), mat="painted_wood")
    d.part(rrect(28, 86, 456, 14, 4), PTD, sw=7, mat=None)


# --- kitchenware --------------------------------------------------------------------------------
def harvest_bowl(d, k, col, motif):
    """One of the nesting four. k: size (1 = the big yellow one). Opal glass outside colour, white inside."""
    rx, ry = 214 * k, 46 * k
    top = 446 - 226 * k
    d.shadow(256, 448, rx * 0.62, 18)
    body = smooth([(256 - rx, top, 'c'), (256 - rx * 0.94, top + 82 * k), (256 - rx * 0.66, top + 178 * k), (256 - rx * 0.4, 446, 'c'),
                   (256 + rx * 0.4, 446, 'c'), (256 + rx * 0.66, top + 178 * k), (256 + rx * 0.94, top + 82 * k), (256 + rx, top, 'c')])
    def ex(dd):
        motif(dd, 256, top + 118 * k, k)
        dd.fill(smooth([(256 - rx * 0.8, top + 50 * k), (256 - rx * 0.72, top + 50 * k), (256 - rx * 0.5, top + 160 * k), (256 - rx * 0.58, top + 150 * k)]), "#ffffff", 0.5)
    d.part(body, col, extra=ex, shade=[ell(256 + rx * 0.75, top + 120 * k, rx * 0.42, 150 * k)], mat=None)
    d.part(ell(256, top, rx, ry), "#f7f3e8", mat=None, extra=lambda dd: [dd.fill(ell(256, top + 7 * k, rx * 0.9, ry * 0.82), "#e6dfcd"), dd.fill(ell(256 + 10 * k, top + 15 * k, rx * 0.72, ry * 0.6), "#d6ccb6")])
    d.line(smooth([(256 - rx * 0.9, top + 10 * k), (256 - rx * 0.5, top + 34 * k), (256, top + 41 * k), (256 + rx * 0.4, top + 37 * k)], closed=False), 3, "#ffffff", 0.7)


def m_wheat(dd, x, y, k):
    for c in range(-2, 3):
        cx = x + c * 62 * k
        dd.line(smooth([(cx, y + 34 * k), (cx + 3 * k, y), (cx, y - 34 * k)], closed=False), 3.2 * k + 0.6, "#fdf6e0", 0.95)
        for j in range(4):
            for s in (-1, 1):
                dd.fill(ell(cx + s * 7 * k, y - 30 * k + j * 12 * k, 4.4 * k, 7 * k), "#fdf6e0")


def m_leaves(dd, x, y, k):
    for c in range(-2, 3):
        cx = x + c * 62 * k
        dd.fill(smooth([(cx, y + 28 * k, 'c'), (cx - 20 * k, y), (cx, y - 32 * k, 'c'), (cx + 20 * k, y)]), "#fdf6e0")
        dd.line("M%s L%s" % (P(cx, y + 30 * k), P(cx, y - 18 * k)), 2.6, "#5d8a4e")


def m_apples(dd, x, y, k):
    for c in range(-2, 3):
        cx = x + c * 62 * k
        dd.fill(smooth([(cx, y - 14 * k), (cx - 16 * k, y - 20 * k), (cx - 24 * k, y), (cx - 10 * k, y + 24 * k), (cx, y + 20 * k), (cx + 10 * k, y + 24 * k), (cx + 24 * k, y), (cx + 16 * k, y - 20 * k)]), "#fdf6e0")
        dd.line(smooth([(cx, y - 12 * k), (cx + 3 * k, y - 26 * k), (cx + 10 * k, y - 30 * k)], closed=False), 3, "#fdf6e0")


def m_birds(dd, x, y, k):
    for c in range(-2, 3):
        cx = x + c * 62 * k
        dd.fill(smooth([(cx - 24 * k, y + 2 * k, 'c'), (cx - 8 * k, y - 14 * k), (cx + 10 * k, y - 8 * k), (cx + 28 * k, y - 20 * k, 'c'), (cx + 14 * k, y + 14 * k), (cx - 8 * k, y + 14 * k)]), "#fdf6e0")
        dd.fill(ell(cx - 10 * k, y - 2 * k, 2.6 * k), "#3f6f9a")


@item("harvest_bowl_yellow")
def harvest_yellow(d):
    harvest_bowl(d, 1.0, "#e6b23e", m_wheat)


@item("harvest_bowl_green")
def harvest_green(d):
    harvest_bowl(d, 0.84, "#6f9c5c", m_leaves)


@item("harvest_bowl_red")
def harvest_red(d):
    harvest_bowl(d, 0.69, "#c8473a", m_apples)


@item("harvest_bowl_blue")
def harvest_blue(d):
    harvest_bowl(d, 0.55, "#4a7fae", m_birds)


@item("pie_bird")
def pie_bird(d):
    B = "#2f3138"
    d.shadow(256, 450, 110, 18)
    # flared base with the steam arches
    d.part(smooth([(206, 330), (186, 400), (166, 444, 'c'), (346, 444, 'c'), (326, 400), (306, 330)]), "#f1ead8", mat="glaze", auto=(8, 0), shade_col="#cfc4a8")
    for x in (212, 256, 300):
        d.part(smooth([(x - 13, 446, 'c'), (x - 12, 424), (x, 410), (x + 12, 424), (x + 13, 446, 'c')]), "#3b2a20", sw=5, mat=None)
    # stubby blackbird, head thrown back, beak open to the sky
    body = smooth([(196, 344), (172, 290), (180, 226), (206, 186), (212, 142), (246, 116), (290, 126), (304, 166), (306, 210), (336, 262), (338, 314), (314, 346), (256, 356)])
    def ex(dd):
        dd.fill(smooth([(286, 230), (332, 262), (334, 322), (300, 338), (276, 296)]), "#454955")
        for k in range(3):
            dd.line(smooth([(290 + k * 4, 262 + k * 22), (312, 274 + k * 22), (330, 270 + k * 22)], closed=False), 2.6, "#1c1d22")
        dd.fill(ell(214, 262, 12, 46), "#ffffff", 0.35)
        dd.fill(ell(244, 136, 14, 6), "#ffffff", 0.3)
    d.part(body, B, extra=ex, mat="glaze", auto=(7, 5), shade_col="#1c1d22")
    d.part(smooth([(218, 136, 'c'), (190, 74, 'c'), (216, 92), (236, 116, 'c')]), "#e8a83a", sw=7, mat=None)
    d.part(smooth([(236, 118, 'c'), (246, 60, 'c'), (262, 96), (264, 120, 'c')]), "#e8a83a", sw=7, mat=None)
    d.fill(smooth([(220, 116), (232, 96), (244, 100), (246, 118)]), "#7a2a20")
    d.fill(ell(268, 152, 11), "#f7f1e2")
    d.fill(ell(269, 151, 6), INK)
    d.fill(ell(267, 148, 2), "#ffffff")


@item("owl_cookie_jar")
def owl_cookie_jar(d):
    O = "#b9793e"
    OD = "#84502a"
    CR = "#f3e6c8"
    d.shadow(256, 456, 160, 20)
    body = smooth([(138, 218, 'c'), (120, 290), (122, 370), (160, 432), (200, 448, 'c'), (312, 448, 'c'), (352, 432), (390, 370), (392, 290), (374, 218, 'c')])
    def ex(dd):
        dd.fill(smooth([(184, 236), (328, 236), (342, 330), (318, 418), (194, 418), (170, 330)]), CR)
        for r in range(5):
            for c in range(5 - r % 2):
                x = 200 + c * 28 + (14 if r % 2 else 0)
                y = 262 + r * 32
                dd.line(smooth([(x - 11, y - 6), (x, y + 8), (x + 11, y - 6)], closed=False), 3.4, OD, 0.9)
    d.part(body, O, extra=ex, mat="glaze", auto=(9, 6), shade_col=OD)
    for sx in (-1, 1):
        d.part(smooth([(256 + sx * 122, 250), (256 + sx * 146, 300), (256 + sx * 138, 370), (256 + sx * 108, 408), (256 + sx * 102, 330)]), OD, mat="glaze",
               extra=lambda dd, sx=sx: [dd.line(smooth([(256 + sx * 106, 300 + k * 30), (256 + sx * 122, 312 + k * 30), (256 + sx * 142, 300 + k * 30)], closed=False), 3, dk(OD, 0.4)) for k in range(3)])
        d.part(smooth([(256 + sx * 24, 452, 'c'), (256 + sx * 26, 434), (256 + sx * 50, 428), (256 + sx * 72, 436), (256 + sx * 76, 452, 'c')]), "#e8a83a", sw=7, mat=None)
    # the lid is the head: the seam shows, and the tufts are the handle
    head = smooth([(136, 222, 'c'), (126, 170), (134, 120), (120, 62, 'c'), (186, 92), (256, 84), (326, 92), (392, 62, 'c'), (378, 120), (386, 170), (376, 222, 'c'), (256, 240)])
    d.part(head, O, mat="glaze", auto=(8, 6), shade_col=OD)
    for sx in (-1, 1):
        d.part(ell(256 + sx * 52, 150, 50, 48), CR, sw=6, mat=None)
        d.part(ell(256 + sx * 48, 152, 28), "#e8b84a", sw=5, mat=None)
        d.fill(ell(256 + sx * 46, 153, 16), INK)
        d.fill(ell(256 + sx * 46 - 6, 146, 5), "#ffffff")
    d.part(smooth([(238, 172, 'c'), (256, 164), (274, 172, 'c'), (256, 206, 'c')]), "#e8a83a", sw=6, mat=None)
    d.line(smooth([(140, 226), (256, 246), (372, 226)], closed=False), 4, dk(OD, 0.35))


@item("enamel_pie_tin")
def enamel_pie_tin(d):
    E, ED = "#f3efe2", "#cdc6b2"
    d.shadow(256, 420, 206, 34)
    d.part(smooth([(52, 286, 'c'), (110, 376), (180, 416), (332, 416), (402, 376), (460, 286, 'c')]), ED, mat=None, shade=[ell(400, 370, 90, 70)])
    def ex(dd):
        dd.fill(ell(256, 296, 176, 92), ED)
        dd.fill(ell(256, 312, 142, 66), E)
        dd.line(ell(256, 312, 142, 66), 3, dk(ED, 0.15))
        dd.fill(ell(196, 292, 48, 12), "#ffffff", 0.8)
        dd.line("M200 330 L286 300 M226 344 L300 322 M214 310 L256 296", 2, "#9aa0a4", 0.7)
    d.part(ell(256, 286, 212, 112), E, extra=ex, mat=None)
    d.line(ell(256, 286, 206, 107), 9, "#2f5fa0")
    for x, y in ((92, 342), (420, 238), (300, 390)):
        d.fill(ell(x, y, 10, 7), "#26262c")
        d.fill(ell(x - 2, y - 1, 4, 2.6), "#7a4a30")


# --- glass & ceramics ---------------------------------------------------------------------------
KS = "#b8a88e"     # Kiln Street: oatmeal stoneware under an iron-blue glaze
KS_D = "#8a7a64"
KB = "#48697a"
KB_D = "#2f4856"


def speck(dd, x0, y0, x1, y1, n):
    dd.line(dots_path([(dd.rng.uniform(x0, x1), dd.rng.uniform(y0, y1)) for _ in range(n)]), 3, "#5a4634", 0.6)


@item("kiln_street_tea_bowl")
def kiln_tea_bowl(d):
    d.shadow(256, 448, 130, 20)
    d.part(rrect(196, 416, 120, 30, 6), KS_D, mat=None)
    body = smooth([(96, 208, 'c'), (100, 290), (134, 366), (190, 420, 'c'), (322, 420, 'c'), (378, 366), (412, 290), (416, 208, 'c')])
    def ex(dd):
        speck(dd, 100, 330, 410, 418, 34)
        # dipped glaze: an uneven tide line with thick drips
        dd.fill(smooth([(80, 200, 'c'), (430, 200, 'c'), (430, 316), (396, 330), (366, 316), (338, 352), (314, 322), (264, 334), (226, 318), (196, 362), (172, 324), (130, 336), (80, 312)]), KB)
        dd.line(smooth([(100, 318), (130, 336), (172, 324), (196, 362), (226, 318), (264, 334), (314, 322), (338, 352), (366, 316), (396, 330), (412, 320)], closed=False), 4, "#8fb0b8", 0.8)
        dd.fill(ell(142, 268, 12, 36), "#ffffff", 0.35)
        dd.fill(poly([(350, 200), (430, 200), (430, 420), (330, 420)]), "#1a2830", 0.22)
        # throwing rings
        for y in (250, 282):
            dd.line(smooth([(98, y), (256, y + 16), (414, y)], closed=False), 2, KB_D, 0.6)
    d.part(body, KS, extra=ex, mat=None)
    d.part(ell(256, 208, 160, 36), KB, mat=None, extra=lambda dd: [dd.fill(ell(256, 214, 142, 28), KB_D), dd.fill(ell(262, 222, 104, 17), dk(KB_D, 0.3)), dd.line(ell(256, 210, 152, 32), 3, "#8fb0b8", 0.6)])


@item("kiln_street_plate")
def kiln_plate(d):
    d.shadow(256, 414, 204, 34)
    d.part(ell(256, 300, 214, 116), KS_D, mat=None)
    def ex(dd):
        dd.fill(ell(256, 296, 164, 84), KB)
        dd.fill(ell(256, 304, 150, 74), KB_D, 0.6)
        dd.fill(ell(256, 308, 138, 66), KB)
        speck(dd, 60, 190, 450, 400, 40)
        # the potter's one loose brushstroke
        dd.line(smooth([(186, 334), (226, 296), (274, 306), (318, 278)], closed=False), 9, "#d9e4dc", 0.85)
        dd.line(smooth([(262, 330), (290, 318), (322, 320)], closed=False), 6, "#d9e4dc", 0.7)
        dd.line(ell(256, 296, 164, 84), 4, "#8fb0b8", 0.8)
        dd.fill(ell(150, 238, 34, 12), "#ffffff", 0.35)
    d.part(ell(256, 290, 208, 110), KS, extra=ex, mat=None)


@item("kiln_street_bottle")
def kiln_bottle(d):
    d.shadow(256, 452, 120, 18)
    body = lathe([(42, 82), (30, 104), (28, 146), (54, 196), (98, 256), (112, 330), (100, 402), (80, 446)])
    def ex(dd):
        speck(dd, 150, 350, 370, 444, 26)
        dd.fill(smooth([(130, 60, 'c'), (390, 60, 'c'), (390, 340), (340, 356), (316, 338), (292, 384), (268, 344), (228, 356), (204, 340), (184, 372), (160, 340), (130, 348)]), KB)
        dd.line(smooth([(150, 342), (160, 340), (184, 372), (204, 340), (228, 356), (268, 344), (292, 384), (316, 338), (340, 356), (366, 344)], closed=False), 4, "#8fb0b8", 0.8)
        dd.line(smooth([(222, 306), (246, 270), (276, 282), (304, 252)], closed=False), 8, "#d9e4dc", 0.85)
        dd.fill(ell(188, 270, 10, 44), "#ffffff", 0.35)
        dd.fill(ell(238, 134, 5, 26), "#ffffff", 0.35)
        dd.fill(rrect(312, 60, 80, 400), "#1a2830", 0.22)
    d.part(body, KS, extra=ex, mat=None)
    # pinched pouring lip
    d.part(smooth([(206, 84), (216, 66), (256, 62), (304, 58), (322, 70), (300, 88), (256, 96)]), KB, mat=None, extra=lambda dd: dd.fill(smooth([(220, 80), (256, 72), (304, 68), (292, 82), (256, 88)]), dk(KB_D, 0.35)))


@item("fishing_float")
def fishing_float(d):
    G = "#7fbfae"
    GD = "#3f7f74"
    d.shadow(256, 446, 150, 22)
    ball = ell(256, 278, 164)
    def ex(dd):
        dd.fill(ell(280, 306, 140), GD, 0.35)
        dd.fill(ell(256, 278, 150), G, 0.4)
        dd.fill(smooth([(128, 250), (150, 180), (210, 138), (196, 176), (160, 220), (146, 264)]), "#ffffff", 0.6)
        dd.fill(ell(330, 372, 40, 16), "#d8f4ea", 0.5)
        for x, y, r in ((300, 230, 8), (316, 252, 5), (210, 330, 6), (282, 340, 4), (232, 216, 4)):
            dd.line(ell(x, y, r), 2, "#e8fbf4", 0.8)
    d.part(ball, G, extra=ex, mat=None)
    # rope net: two families of curves, knotted where they cross
    rope = "#b48a52"
    fam = []
    for k in (-1.5, -0.5, 0.5, 1.5):
        fam.append(smooth([(256 + k * 12, 116), (256 + k * 104 + 34, 220), (256 + k * 100, 330), (256 + k * 12, 440)], closed=False))
        fam.append(smooth([(256 + k * 12, 116), (256 + k * 104 - 34, 220), (256 + k * 100 , 330), (256 + k * 12, 440)], closed=False))
    d.clip_open(ell(256, 278, 167))
    for p in fam:
        d.line(p, 13, INK)
    for p in fam:
        d.line(p, 7.5, rope)
        d.dash(p, 2.2, "#7a5a30", "3 8", 0.8)
    for y in (196, 276, 356):
        w = math.sqrt(max(0, 166 ** 2 - (y - 278) ** 2))
        p = smooth([(256 - w, y - 8), (256, y + 16), (256 + w, y - 8)], closed=False)
        d.line(p, 13, INK)
        d.line(p, 7.5, rope)
        d.dash(p, 2.2, "#7a5a30", "3 8", 0.8)
    d.clip_close()
    # the becket on top
    d.line(smooth([(236, 116), (222, 66), (256, 40), (290, 66), (276, 116)], closed=False), 17, INK)
    d.line(smooth([(236, 116), (222, 66), (256, 40), (290, 66), (276, 116)], closed=False), 10, rope)
    d.part(rrect(230, 104, 52, 24, 9), rope, sw=7, mat=None, extra=lambda dd: dd.line("M242 104 V128 M254 104 V128 M266 104 V128", 2.4, "#7a5a30"))


@item("rose_glass_plate")
def rose_glass_plate(d):
    R = "#eda9a6"
    RD = "#c97a7c"
    RL = "#fbd8d2"
    d.shadow(256, 414, 200, 34)
    rim = []
    for i in range(48):
        a = math.radians(i * 7.5)
        r = 1.0 if i % 2 else 0.965
        rim.append((256 + 212 * r * math.cos(a), 292 + 114 * r * math.sin(a)))
    d.fill(smooth([(x, y + 12) for x, y in rim]), RD)
    d.outline(smooth([(x, y + 12) for x, y in rim]))
    def ex(dd):
        for i in range(24):
            a = math.radians(i * 15 + 7)
            c, s = math.cos(a), math.sin(a)
            dd.line("M%s L%s" % (P(256 + 146 * c, 292 + 76 * s), P(256 + 198 * c, 292 + 105 * s)), 4, RL, 0.8)
        dd.fill(ell(256, 296, 140, 72), RD, 0.35)
        dd.fill(ell(256, 300, 130, 65), RL, 0.55)
        dd.line(ell(256, 296, 140, 72), 3.4, RD)
        # pressed rose in the well
        for i in range(8):
            a = math.radians(i * 45)
            dd.fill(ell(256 + 36 * math.cos(a), 300 + 18 * math.sin(a), 19, 11), R if i % 2 else RD, 0.75)
        dd.fill(ell(256, 300, 20, 11), RL)
        dd.line(smooth([(246, 300), (256, 293), (266, 300), (256, 307)]), 2.4, RD)
        for sx in (-1, 1):
            dd.fill(smooth([(256 + sx * 58, 302, 'c'), (256 + sx * 80, 286), (256 + sx * 108, 298, 'c'), (256 + sx * 82, 314)]), RD, 0.6)
        dd.fill(poly([(120, 200), (180, 180), (250, 410), (190, 410)]), "#ffffff", 0.2)
        dd.fill(ell(140, 236, 30, 9), "#ffffff", 0.7)
    d.part(smooth(rim), R, extra=ex, mat=None)
