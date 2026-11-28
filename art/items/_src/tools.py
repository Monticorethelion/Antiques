from lib import *

JAP = "#3a4250"     # japanned iron
JAP_L = "#5c6878"
STEEL = "#b9c0c4"
BEECH = "#c08a52"
BEECH_D = "#8f5f34"
RUST = "#a0562e"


def jack_plane_art(d):
    x0, x1, base = 34, 478, 380
    d.shadow(256, 420, 236, 24)
    # body: japanned cheeks with a raised side panel, steel sole
    body = smooth([(x0, base - 40, 'c'), (x0 + 30, base - 66), (x1 - 30, base - 66), (x1, base - 40, 'c'), (x1 - 4, base + 12, 'c'), (x0 + 4, base + 12, 'c')])
    def ex(dd):
        dd.fill(rrect(x0, base, x1 - x0, 14), STEEL)
        dd.fill(rrect(x0 + 40, base - 50, x1 - x0 - 80, 36, 14), JAP_L)
        dd.fill(rrect(x0 + 52, base - 44, x1 - x0 - 104, 8, 4), "#7e8a9a", 0.8)
        dd.fill(ell(x0 + 110, base - 18, 26, 9), RUST, 0.75)
        dd.fill(ell(x1 - 120, base - 30, 14, 6), RUST, 0.6)
    d.part(body, JAP, extra=ex)
    mid = 240
    # iron + cap iron, raked back
    blade = poly([(mid - 36, base - 60), (mid - 6, base - 60), (mid + 52, base - 200), (mid + 22, base - 210)])
    d.part(blade, STEEL, shade=[poly([(mid - 6, base - 60), (mid + 52, base - 200), (mid + 70, base - 190), (mid + 10, base - 50)])], shade_col="#8a9298")
    cap = poly([(mid - 40, base - 62), (mid + 4, base - 62), (mid + 40, base - 160), (mid + 6, base - 168)])
    d.part(cap, JAP, extra=lambda dd: dd.fill(ell(mid - 4, base - 104, 12), "#c9a24a"))
    # brass depth wheel
    d.part(ell(mid + 70, base - 84, 22, 22), "#c9a24a", sw=7, auto=(-4, -3), shade_col="#8c6b26")
    d.fill(ell(mid + 70, base - 84, 7), "#8c6b26")
    # beech tote (rear handle) with hand hole
    tx = mid + 100
    tote = smooth([(tx, base - 64, 'c'), (tx - 10, base - 130), (tx + 10, base - 196), (tx + 50, base - 214), (tx + 80, base - 200),
                   (tx + 72, base - 178), (tx + 60, base - 140), (tx + 88, base - 64, 'c')])
    d.part(tote, BEECH, auto=(-8, 0), shade_col=BEECH_D, light=[ell(tx + 14, base - 150, 6, 34)])
    d.part(smooth([(tx + 20, base - 90), (tx + 16, base - 150), (tx + 36, base - 182), (tx + 52, base - 170), (tx + 44, base - 120), (tx + 50, base - 90)]), "#5a3a22", sw=6)
    d.fill(ell(tx + 40, base - 76, 5), "#c9a24a")
    # beech front knob
    kx = x0 + 74
    d.part(smooth([(kx - 34, base - 64, 'c'), (kx - 38, base - 104), (kx - 16, base - 140), (kx + 16, base - 140), (kx + 38, base - 104), (kx + 34, base - 64, 'c')]),
           BEECH, auto=(-7, 0), shade_col=BEECH_D, light=[ell(kx - 16, base - 106, 6, 20)])
    d.line("M%s %s H%s" % (f(kx - 34), f(base - 82), f(kx + 34)), 5, BEECH_D)


def hand_drill_art(d):
    d.shadow(256, 456, 150, 18)
    # crank wheel (gear) on the side
    gx, gy = 300, 200
    d.part(ell(gx, gy, 92), "#c8473a", extra=lambda dd: [dd.fill(ell(gx, gy, 66), "#a8382e"), dd.fill(ell(gx - 30, gy - 30, 30, 18), "#e06a5a", 0.6)])
    for k in range(24):
        a = math.radians(k * 15)
        d.fill(ell(gx + math.cos(a) * 92, gy + math.sin(a) * 92, 7, 7), "#c8473a")
    d.line(ell(gx, gy, 98), 7)
    for k in range(5):
        a = math.radians(k * 72 + 18)
        d.part(ell(gx + math.cos(a) * 42, gy + math.sin(a) * 42, 13, 13), "#fbf3dc", sw=5)
    d.part(ell(gx, gy, 16), "#c9a24a", sw=6)
    # crank arm + handle
    d.part(rrect(gx - 8, gy - 8, 120, 16, 8), STEEL, sw=7)
    d.part(smooth([(gx + 100, gy - 4, 'c'), (gx + 96, gy - 30), (gx + 112, gy - 76), (gx + 140, gy - 70), (gx + 134, gy - 28), (gx + 128, gy - 4, 'c')]),
           BEECH, auto=(-6, 0), shade_col=BEECH_D)
    # main frame / spindle down the middle
    d.part(rrect(226, 40, 28, 330, 10), STEEL, shade=[rrect(244, 30, 20, 360)], shade_col="#8a9298")
    # top handle
    d.part(smooth([(200, 70, 'c'), (196, 30), (240, 10), (284, 30), (280, 70, 'c')]), BEECH, auto=(-7, 0), shade_col=BEECH_D, light=[ell(220, 36, 6, 14)])
    # side handle
    d.part(smooth([(226, 250, 'c'), (180, 244), (110, 252), (100, 262), (110, 274), (180, 280), (226, 276, 'c')]), BEECH, auto=(0, -6), shade_col=BEECH_D)
    # pinion
    d.part(ell(240, gy, 20, 26), "#c9a24a", sw=6)
    # chuck + bit
    d.part(smooth([(222, 370, 'c'), (258, 370, 'c'), (254, 410), (240, 418), (226, 410)]), "#9aa2a8", sw=7)
    d.line("M240 418 L240 454", 8, "#6c7478")
    d.line("M234 428 L246 436 M234 442 L246 450", 3, "#3e4448")


def spirit_level_art(d):
    d.shadow(256, 396, 230, 22)
    x0, x1, y0, y1 = 32, 480, 300, 372
    def ex(dd):
        # grain
        for k, y in enumerate((316, 334, 352)):
            dd.line("M%s %s Q%s %s %s %s" % (f(x0), f(y), f(256), f(y + (8 if k % 2 else -8)), f(x1), f(y)), 3, "#8a5a30", 0.6)
        dd.fill(rrect(x0, y0, x1 - x0, 10), "#e0b07a", 0.6)
    d.part(rrect(x0, y0, x1 - x0, y1 - y0, 8), "#c48a50", extra=ex, shade=[rrect(x0, y1 - 18, x1 - x0, 30)], shade_col="#94602f")
    # brass end caps
    for x in (x0, x1 - 46):
        d.part(rrect(x, y0 - 4, 46, y1 - y0 + 8, 6), "#c9a24a", auto=(0, -6), shade_col="#8c6b26",
               extra=lambda dd, x=x: [dd.fill(ell(x + 23, y0 + 18, 4), "#8c6b26"), dd.fill(ell(x + 23, y1 - 18, 4), "#8c6b26")])
    # brass top plate with the vial window
    d.part(rrect(166, y0 - 18, 180, 26, 10), "#c9a24a", auto=(0, -5), shade_col="#8c6b26")
    d.part(rrect(186, y0 - 10, 140, 18, 9), "#cfe8c2", sw=5, extra=lambda dd: [dd.fill(rrect(186, y0 - 10, 140, 6), "#ffffff", 0.5)])
    d.part(ell(262, y0 - 1, 16, 6), "#f4fbe8", sw=3)
    d.line("M238 %s V%s M286 %s V%s" % (f(y0 - 10), f(y0 + 8), f(y0 - 10), f(y0 + 8)), 3)
    # side vial (round window)
    d.part(ell(110, 336, 22), "#c9a24a", sw=6)
    d.part(ell(110, 336, 13), "#cfe8c2", sw=4)
    d.fill(ell(106, 332, 5, 3), "#ffffff", 0.8)


@item("ridgeway_hand_drill")
def hand_drill(d):
    hand_drill_art(d)


@item("ridgeway_spirit_level")
def spirit_level(d):
    spirit_level_art(d)


@item("ridgeway_jack_plane")
def jack_plane(d):
    jack_plane_art(d)


@item("crestline_oil_sign")
def oil_sign(d):
    BL = "#24406a"
    d.shadow(256, 458, 170, 20)
    def ex(dd):
        dd.fill(ell(256, 236, 188), "#f3efe6")
        dd.fill(ell(256, 236, 174), BL)
        # crest: shield with flame
        dd.fill(smooth([(184, 150, 'c'), (328, 150, 'c'), (322, 250), (256, 320), (190, 250)]), "#c8473a")
        dd.fill(smooth([(200, 164, 'c'), (312, 164, 'c'), (308, 244), (256, 302), (204, 244)]), "#f3efe6")
        dd.fill(smooth([(256, 286), (228, 254), (238, 214), (252, 226), (258, 182), (282, 226), (290, 210), (286, 260)]), "#e8b84a")
        dd.fill(smooth([(256, 284), (244, 262), (252, 240), (262, 256), (270, 246), (268, 270)]), "#c8473a")
        # wordless banner bars
        dd.fill(rrect(120, 330, 272, 36, 6), "#c8473a")
        dd.fill(rrect(150, 342, 212, 10, 5), "#f3efe6")
        dd.fill(rrect(170, 110, 172, 14, 7), "#f3efe6")
        # chips exposing iron
        for x, y, r in [(110, 150, 14), (390, 330, 18), (300, 410, 10), (130, 330, 8)]:
            dd.fill(ell(x, y, r, r * 0.8), "#2b2b30")
            dd.fill(ell(x + 2, y + 2, r * 0.5, r * 0.4), RUST)
        dd.fill(ell(196, 120, 60, 22), "#ffffff", 0.18)
    d.part(ell(256, 236, 200), "#f3efe6", extra=ex)
    for y in (48, 424):
        d.part(ell(256, y, 9), "#2b2b30", sw=5)


@item("rooster_weathervane")
def weathervane(d):
    CU = "#b8743e"
    VG = "#6fa892"
    d.shadow(256, 456, 110, 18)
    d.part(rrect(246, 300, 20, 150, 4), "#3b3a3a")
    d.part(rrect(206, 432, 100, 20, 6), "#3b3a3a")
    # arrow
    d.part(poly([(70, 300), (430, 300), (430, 312), (70, 312)]), "#3b3a3a", sw=6)
    d.part(poly([(430, 282), (474, 306), (430, 330)]), CU, sw=7, shade=[ell(460, 320, 20, 10)], shade_col=VG)
    d.part(poly([(40, 280), (100, 280), (110, 306), (100, 332), (40, 332), (60, 306)]), CU, sw=7, shade=[rrect(40, 312, 80, 30)], shade_col=VG)
    # rooster
    rb = smooth([(150, 250), (176, 200), (236, 184), (300, 180), (330, 140), (322, 100), (346, 80), (372, 96), (386, 120),
                 (370, 132), (372, 176), (350, 236), (300, 270), (220, 276)])
    def ex(dd):
        dd.fill(ell(250, 250, 90, 30), VG, 0.8)
        dd.fill(ell(330, 200, 20, 40), VG, 0.6)
        dd.line(smooth([(220, 210), (260, 232), (300, 214)], closed=False), 5, dk(CU, 0.35))
        dd.line(smooth([(210, 232), (250, 252), (296, 236)], closed=False), 5, dk(CU, 0.35))
    d.part(rb, CU, extra=ex)
    # tail feathers
    for k, ang in enumerate((-40, -20, 0)):
        pts = rot([(170, 230), (90, 170), (70, 110), (120, 150), (180, 210)], ang * 0.5, 170, 230)
        d.part(smooth(pts), CU if k != 1 else dk(CU, 0.12), sw=7, shade=[ell(100, 170, 30, 20)], shade_col=VG)
    # comb & wattle & beak
    d.part(smooth([(340, 86), (344, 62), (358, 70), (366, 56), (378, 72), (386, 66), (380, 96)]), "#c8473a", sw=6)
    d.part(smooth([(372, 128), (380, 150), (366, 154), (364, 134)]), "#c8473a", sw=6)
    d.part(poly([(384, 108), (410, 116), (384, 124)]), "#e8b84a", sw=6)
    d.fill(ell(364, 104, 5), INK)
    # legs
    d.line("M260 272 L256 300 M290 266 L276 300", 9, "#3b3a3a")
