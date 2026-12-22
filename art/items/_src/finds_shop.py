"""The December finds, part 3: tools and signs, toys, clocks and tech, books and paper (docs/DECISIONS.md 2026-12-22)."""
from lib import *
from finds_wear import star, gem

BR = "#c9a24a"
BR_D = "#8f6f28"
IR = "#4a4d52"
IR_D = "#2e3035"
NAVY = "#24406a"      # Crestline Motor Oil's livery, from the enamel sign
CRED = "#c8473a"
CRM = "#f3efe6"
CH = "#c3c9cc"
CHD = "#858f95"


def flame_shield(dd, x, y, s=1.0):
    """The Crestline badge: a flame in a red shield."""
    dd.fill(smooth([(x - 42 * s, y - 50 * s, 'c'), (x + 42 * s, y - 50 * s, 'c'), (x + 38 * s, y + 14 * s), (x, y + 58 * s, 'c'), (x - 38 * s, y + 14 * s)]), CRED)
    dd.fill(smooth([(x - 31 * s, y - 40 * s, 'c'), (x + 31 * s, y - 40 * s, 'c'), (x + 28 * s, y + 10 * s), (x, y + 43 * s, 'c'), (x - 28 * s, y + 10 * s)]), CRM)
    dd.fill(smooth([(x + 2 * s, y - 34 * s, 'c'), (x + 18 * s, y - 4 * s), (x + 12 * s, y + 24 * s), (x - 4 * s, y + 30 * s), (x - 16 * s, y + 14 * s), (x - 12 * s, y - 6 * s), (x - 4 * s, y - 8 * s)]), "#e8b04a")
    dd.fill(smooth([(x, y - 4 * s, 'c'), (x + 9 * s, y + 12 * s), (x, y + 27 * s), (x - 9 * s, y + 14 * s)]), CRED)


# --- Crestline service station ------------------------------------------------------------------
@item("crestline_pump_globe")
def pump_globe(d):
    d.shadow(256, 462, 130, 18)
    # collar and base ring
    d.part(smooth([(186, 398, 'c'), (326, 398, 'c'), (336, 440), (346, 456, 'c'), (166, 456, 'c'), (176, 440)]), CH, mat="chrome", auto=(7, 0), shade_col=CHD)
    d.part(ell(272, 226, 178, 180), dk(CRM, 0.16), mat=None)
    def face(dd):
        dd.fill(ell(250, 226, 160), NAVY)
        dd.fill(ell(250, 226, 146), CRM)
        dd.fill(ell(250, 226, 146), dd.rgrad([(0, "#fff6d6", 0.9), (0.7, "#fff6d6", 0.25), (1, "#fff6d6", 0)]))
        flame_shield(dd, 250, 206, 1.45)
        # wordless name bar, as on the enamel sign
        dd.fill(rrect(138, 292, 224, 34, 8), CRED)
        dd.fill(rrect(164, 304, 172, 10, 5), CRM)
        dd.fill(smooth([(118, 190), (150, 120), (210, 84), (182, 124), (150, 170), (134, 214)]), "#ffffff", 0.75)
    d.part(ell(250, 226, 172, 176), CH, sw=8, mat=None, extra=face)
    for a in (40, 140, 220, 320):
        r = math.radians(a)
        d.part(ell(250 + 166 * math.cos(r), 226 + 169 * math.sin(r), 6), CHD, sw=3, mat=None)


@item("crestline_oil_can")
def crestline_oil_can(d):
    d.shadow(256, 456, 140, 18)
    # long pouring spout, handle, coned shoulder, printed body
    d.part(poly([(270, 176), (292, 180), (414, 60), (400, 48)]), CH, mat="chrome", auto=(4, 4), shade_col=CHD, sw=8)
    d.part(poly([(396, 40), (424, 66), (416, 74), (388, 48)]), BR, sw=6, mat=None)
    d.line(smooth([(170, 226), (96, 232), (84, 320), (148, 384)], closed=False), 26, INK)
    d.line(smooth([(170, 226), (96, 232), (84, 320), (148, 384)], closed=False), 15, NAVY)
    d.part(smooth([(142, 250, 'c'), (196, 214), (226, 172, 'c'), (302, 172, 'c'), (330, 214), (384, 250, 'c')]), NAVY, mat="tin", auto=(8, 0), shade_col=dk(NAVY, 0.3))
    d.part(rrect(232, 144, 62, 32, 6), BR, sw=7, mat="brass", extra=lambda dd: dd.line("".join("M%s 146 V174" % f(x) for x in range(240, 292, 9)), 2.4, BR_D))
    def ex(dd):
        dd.fill(rrect(130, 246, 270, 34), CRED)
        dd.fill(rrect(130, 280, 270, 8), CRM)
        dd.fill(rrect(130, 414, 270, 8), CRM)
        flame_shield(dd, 262, 350, 0.98)
        for x in (172, 352):
            dd.fill(rrect(x - 18, 336, 36, 7, 3), CRM)
            dd.fill(rrect(x - 12, 350, 24, 7, 3), CRM)
        dd.fill(ell(166, 434, 16, 9), "#8a4a28", 0.85)
        dd.fill(ell(370, 296, 10, 13), "#8a4a28", 0.7)
    d.part(rrect(142, 248, 242, 200, 8), NAVY, mat="tin", extra=ex, shade=[rrect(338, 240, 80, 220)], shade_col=dk(NAVY, 0.3))


@item("crestline_thermometer")
def crestline_thermometer(d):
    d.shadow(256, 474, 90, 12)
    def ex(dd):
        dd.fill(rrect(178, 40, 156, 426, 70), CRM)
        dd.fill(rrect(190, 52, 132, 402, 60), NAVY)
        flame_shield(dd, 256, 118, 0.98)
        dd.fill(rrect(204, 190, 104, 206, 10), CRM)
        for k in range(17):
            y = 384 - k * 11.4
            ln = 22 if k % 4 == 0 else 12
            dd.line("M%s h%s M%s h%s" % (P(240, y), f(-ln), P(272, y), f(ln)), 2.6 if k % 4 == 0 else 1.8, "#24303f")
        dd.fill(rrect(212, 408, 88, 22, 6), CRED)
        dd.fill(rrect(224, 416, 64, 6, 3), CRM)
        # enamel chipped to rust round the lower screw and the edge
        dd.fill(ell(190, 330, 13, 18), "#6a3a24")
        dd.fill(ell(188, 330, 7, 11), "#2b2b30")
        dd.fill(ell(300, 446, 16, 9), "#6a3a24")
        dd.fill(poly([(180, 40), (236, 40), (200, 466), (170, 466)]), "#ffffff", 0.16)
    d.part(rrect(172, 34, 168, 438, 78), CRED, extra=ex, mat="enamel")
    # the glass
    d.part(rrect(249, 196, 14, 180, 7), "#eef4f4", sw=4.5, mat=None)
    d.part(ell(256, 380, 14), CRED, sw=5, mat=None)
    d.fill(rrect(253.5, 262, 5, 114, 2), CRED)
    d.fill(ell(252, 376, 3.5), "#ffffff", 0.8)
    for y in (52, 454):
        d.part(ell(256, y, 6.5), CH, sw=3.5, mat=None)


@item("neon_diner_arrow")
def neon_diner_arrow(d):
    d.shadow(256, 462, 190, 14)
    TEAL, TD = "#2f6f73", "#1d4a4e"
    # the arrow sweeps over the top and dives down at the diner's door
    arrow = smooth([(66, 330, 'c'), (74, 190), (150, 92), (270, 72), (376, 120), (420, 214), (420, 262, 'c'), (474, 262, 'c'), (384, 392, 'c'), (294, 262, 'c'), (346, 262, 'c'), (336, 206), (290, 160), (230, 156), (170, 190), (146, 250), (144, 330, 'c')])
    def ex(dd):
        dd.fill(smooth([(80, 300), (90, 200), (160, 112), (270, 90), (260, 104), (170, 130), (106, 210), (98, 300)]), "#7fb8ba", 0.45)
        dd.fill(ell(86, 312, 16, 12), "#8a4a28", 0.8)
    d.part(arrow, CRED, extra=ex, mat="enamel", auto=(7, 7), shade_col="#8a2a22")
    # chaser bulbs along the sweep
    pts = []
    path = [(105, 318), (110, 236), (150, 150), (214, 114), (276, 112), (336, 140), (374, 196), (384, 262), (384, 312), (384, 350)]
    for i in range(len(path) - 1):
        for t in ((0, 0.5) if i < 7 else (0,)):
            pts.append((path[i][0] + (path[i + 1][0] - path[i][0]) * t, path[i][1] + (path[i + 1][1] - path[i][1]) * t))
    for x, y in pts + [(338, 286), (430, 286), (350, 326), (418, 326)]:
        d.fill(ell(x, y, 15), "#ffe9a0", 0.4)
        d.part(ell(x, y, 8.5), "#fff0b0", sw=3.6, mat=None)
        d.fill(ell(x - 2.5, y - 2.5, 2.8), "#ffffff")
    # the sign box: a coffee cup in neon tube
    def box(dd):
        dd.fill(rrect(58, 308, 224, 130, 8), TD)
        glow = ["#ffb0a0", "#a8f0e8"]
        cup = "M112 352 H196 Q194 400 170 406 H138 Q114 400 112 352 M196 362 Q222 358 218 378 Q212 394 190 390 M100 418 H208"
        steam = "M136 340 q-8 -8 0 -15 M156 340 q-8 -8 0 -15 M176 340 q-8 -8 0 -15"
        for p, c, hot in ((cup, "#f2584a", glow[0]), (steam, "#3fc8c0", glow[1])):
            dd.line(p, 13, c, 0.35)
            dd.line(p, 7, c)
            dd.line(p, 2.6, hot)
        dd.line("M240 334 V414 M256 334 V414", 6, "#3fc8c0")
        dd.line("M240 334 V414 M256 334 V414", 2.2, glow[1])
    d.part(rrect(44, 296, 252, 154, 14), TEAL, extra=box, mat="enamel", shade_col=TD)


@item("barber_pole")
def barber_pole(d):
    d.shadow(256, 472, 90, 12)
    d.part(rrect(196, 126, 120, 250, 8), "#fbf6ea", mat=None, extra=lambda dd: (
        [dd.fill(poly([(180, 116 + k * 84), (332, 60 + k * 84), (332, 88 + k * 84), (180, 144 + k * 84)]), CRED) for k in range(5)],
        [dd.fill(poly([(180, 158 + k * 84), (332, 102 + k * 84), (332, 130 + k * 84), (180, 186 + k * 84)]), "#2f5fa0") for k in range(5)],
        dd.fill(rrect(290, 110, 40, 280), "#2a1810", 0.2), dd.fill(rrect(210, 110, 13, 280), "#ffffff", 0.75), dd.fill(rrect(230, 110, 4, 280), "#ffffff", 0.5)))
    for y, h in ((104, 28), (370, 28)):
        d.part(rrect(178, y, 156, h, 8), CH, mat="chrome", auto=(0, 7), shade_col=CHD)
    # lamp globe on top, turned finial below, wall bracket behind
    d.part(ell(256, 62, 46, 42), "#fbf2d2", mat=None, auto=(5, 5), shade_col="#d8c890", extra=lambda dd: dd.fill(ell(238, 46, 13, 9), "#ffffff"))
    d.part(rrect(216, 92, 80, 18, 6), CH, sw=7, mat=None, auto=(0, 5), shade_col=CHD)
    d.part(smooth([(186, 398, 'c'), (326, 398, 'c'), (312, 424), (280, 440), (272, 456), (256, 474, 'c'), (240, 456), (232, 440), (200, 424)]), CH, mat="chrome", auto=(7, 4), shade_col=CHD)


@item("divers_helmet")
def divers_helmet(d):
    B, BD = "#c08a3e", "#80561f"
    d.shadow(256, 462, 200, 18)
    # breastplate with bolts
    d.part(smooth([(178, 348, 'c'), (120, 372), (66, 424), (58, 452, 'c'), (454, 452, 'c'), (446, 424), (392, 372), (334, 348, 'c')]), B, mat="bronze", auto=(9, 6), shade_col=BD)
    for i in range(9):
        t = i / 8.0
        x = 84 + 344 * t
        d.part(ell(x, 436 - 10 * math.sin(math.pi * t), 9), "#e2bd6a", sw=4.5, mat=None)
    d.part(rrect(150, 330, 212, 32, 10), B, mat="bronze", auto=(0, 8), shade_col=BD)
    d.part(ell(256, 200, 156, 156), B, mat="bronze", auto=(12, 10), shade_col=BD, light=[ell(186, 116, 46, 26)])
    # side ports with grilles
    for sx in (-1, 1):
        d.part(ell(256 + sx * 134, 214, 27, 54), "#d9ab58", sw=8, mat=None)
        d.part(ell(256 + sx * 137, 214, 17, 41), "#24404a", sw=5, mat=None)
        d.line("M%s v78 M%s h32 M%s h32" % (P(256 + sx * 137, 175), P(256 + sx * 137 - 16, 200), P(256 + sx * 137 - 16, 228)), 5, "#d9ab58")
    # top port
    d.part(ell(256, 78, 50, 26), "#d9ab58", sw=8, mat=None)
    d.part(ell(256, 76, 35, 16), "#24404a", sw=5, mat=None, extra=lambda dd: dd.fill(ell(244, 71, 12, 4), "#ffffff", 0.6))
    # face port: hinged ring, wing nuts, thick green glass
    d.part(ell(256, 218, 92), "#d9ab58", mat="brass", auto=(6, 6), shade_col=BD)
    for a in range(0, 360, 45):
        r = math.radians(a + 22)
        d.part(ell(256 + 78 * math.cos(r), 218 + 78 * math.sin(r), 6), "#f0d080", sw=3.4, mat=None)
    def gl(dd):
        dd.fill(ell(256, 240, 60, 50), "#0f2a30", 0.5)
        dd.fill(poly([(210, 270), (232, 276), (286, 160), (262, 152)]), "#ffffff", 0.35)
        dd.fill(poly([(244, 280), (252, 282), (304, 172), (296, 168)]), "#ffffff", 0.25)
        dd.fill(ell(222, 186, 13, 8), "#ffffff", 0.75)
    d.part(ell(256, 218, 63), "#3f7a7c", extra=gl, sw=7, mat=None)
    d.part(rrect(338, 204, 26, 28, 5), "#d9ab58", sw=6, mat=None)
    # air elbow at the back, spitcock by the port
    d.part(smooth([(356, 128), (394, 96), (424, 100), (428, 126), (402, 134), (380, 156)]), "#d9ab58", sw=8, mat=None, auto=(4, 5), shade_col=BD)
    d.part(rrect(150, 270, 24, 14, 4), "#d9ab58", sw=5, mat=None)
    d.line("M150 264 V292", 6)


@item("fire_bucket")
def fire_bucket(d):
    R, RD = "#b8342c", "#7a1e1a"
    d.shadow(256, 456, 130, 18)
    body = smooth([(104, 150, 'c'), (150, 420), (170, 442, 'c'), (342, 442, 'c'), (362, 420), (408, 150, 'c')])
    def ex(dd):
        for y in (206, 392):
            dd.fill(smooth([(90, y, 'c'), (256, y + 24), (422, y, 'c'), (422, y + 14, 'c'), (256, y + 38), (90, y + 14, 'c')]), "#e8b84a")
        # brigade badge: crossed axes and a number
        for s in (-1, 1):
            dd.raw('<g transform="rotate(%d 256 314)">' % (s * 40))
            dd.fill(rrect(252, 254, 8, 112, 3), "#e8b84a")
            dd.fill(smooth([(260, 262, 'c'), (288, 252), (290, 290), (260, 282, 'c')]), "#e8b84a")
            dd.raw("</g>")
        dd.fill(ell(256, 314, 27), "#e8b84a")
        dd.line(glyphs("9", 248, 300, 28), 5, RD)
        dd.fill(ell(170, 366, 16, 11), "#8a4a28", 0.8)
        dd.fill(ell(360, 250, 10, 17), "#8a4a28", 0.7)
    d.part(body, R, extra=ex, mat="iron", shade=[poly([(330, 140), (420, 140), (370, 450), (310, 450)])], light=[poly([(140, 176), (160, 180), (190, 420), (176, 420)])], shade_col=RD)
    d.part(ell(256, 150, 152, 36), "#d9584c", mat=None, extra=lambda dd: [dd.fill(ell(256, 156, 136, 28), IR), dd.fill(ell(262, 164, 106, 18), IR_D)])
    # the bail, folded down against the front
    bail = smooth([(100, 160), (116, 224), (180, 268), (256, 280), (332, 268), (396, 224), (412, 160)], closed=False)
    d.line(bail, 13, INK)
    d.line(bail, 7, CH)
    d.part(rrect(222, 268, 68, 22, 9), "#8a5a3b", sw=6, mat=None, auto=(0, 5), shade_col="#5e3b26")
    for x in (102, 410):
        d.part(ell(x, 160, 11), IR, sw=5, mat=None)


# --- toys: the River Valley Line -----------------------------------------------------------------
GRN, GRN_D = "#2f6a4a", "#1c4530"
TY = "#e8b84a"


def wheel(d, x, y, r, col=CRED):
    d.part(ell(x, y, r), col, sw=7, mat=None)
    for k in range(3):
        a = math.radians(k * 60 + 15)
        d.line("M%s L%s" % (P(x - r * 0.75 * math.cos(a), y - r * 0.75 * math.sin(a)), P(x + r * 0.75 * math.cos(a), y + r * 0.75 * math.sin(a))), 4.5, TY)
    d.line(ell(x, y, r * 0.8), 3, TY)
    d.part(ell(x, y, r * 0.24), TY, sw=3.5, mat=None)


def coupler(d, x, y=392):
    """Hook-and-loop couplings at the same height on every car, so they join up on display."""
    d.line("M%s h20" % P(x - 10, y), 15, INK)
    d.line("M%s h20" % P(x - 10, y), 8, CH)


def crest(dd, x, y, s=1.0):
    dd.fill(ell(x, y, 26 * s, 20 * s), CRM)
    dd.line(ell(x, y, 26 * s, 20 * s), 3, TY)
    dd.line(smooth([(x - 16 * s, y + 4 * s), (x - 8 * s, y - 2 * s), (x, y + 4 * s), (x + 8 * s, y - 2 * s), (x + 16 * s, y + 4 * s)], closed=False), 4 * s, "#2f6f9a")


@item("river_valley_locomotive")
def river_loco(d):
    d.shadow(256, 456, 220, 16)
    coupler(d, 486)
    # facing left: pilot, boiler, stack, dome, cab
    d.part(poly([(74, 372), (118, 372), (118, 438), (34, 438)]), CRED, mat="tin", sw=8, extra=lambda dd: dd.line("M60 438 L88 372 M84 438 L100 372 M106 438 L110 372", 4, TY))
    d.part(rrect(92, 372, 392, 26, 5), IR, sw=8, mat=None, auto=(0, 7), shade_col=IR_D)
    d.part(smooth([(142, 246, 'c'), (150, 190), (122, 160, 'c'), (208, 160, 'c'), (180, 190), (188, 246, 'c')]), IR, mat=None, auto=(6, 0), shade_col=IR_D)
    d.part(rrect(116, 146, 98, 18, 6), CRED, sw=7, mat=None)
    d.part(smooth([(238, 246, 'c'), (240, 204), (266, 186), (292, 204), (294, 246, 'c')]), TY, sw=8, mat=None, auto=(6, 3), shade_col="#a87a22")
    def boiler(dd):
        for x in (166, 226, 290):
            dd.fill(rrect(x, 230, 9, 160), TY)
        crest(dd, 258, 310, 0.0001)
        dd.fill(rrect(90, 252, 260, 11), "#ffffff", 0.5)
        dd.fill(rrect(90, 350, 260, 30), GRN_D, 0.7)
    d.part(rrect(98, 236, 262, 140, 20), GRN, extra=boiler, mat="tin")
    d.part(ell(100, 306, 25, 66), IR, sw=8, mat=None, extra=lambda dd: [dd.fill(ell(98, 306, 13, 40), IR_D), dd.fill(ell(97, 306, 6, 14), TY)])
    d.part(rrect(74, 214, 36, 34, 6), TY, sw=6, mat=None, extra=lambda dd: dd.fill(ell(84, 231, 8, 11), "#fff6d0"))
    def cab(dd):
        dd.fill(rrect(366, 214, 86, 64, 6), "#24303f")
        dd.fill(poly([(378, 278), (396, 278), (420, 214), (402, 214)]), "#ffffff", 0.3)
        dd.line(rrect(366, 214, 86, 64, 6), 5, TY)
        crest(dd, 408, 326, 1.15)
    d.part(rrect(344, 188, 130, 188, 5), GRN, extra=cab, mat="tin", shade=[rrect(452, 180, 40, 200)], shade_col=GRN_D)
    d.part(smooth([(322, 194, 'c'), (330, 168), (408, 154), (486, 168), (494, 194, 'c')]), CRED, mat="tin", auto=(0, 7), shade_col="#8a2a22")
    # clockwork key hole, drivers and rod
    d.part(ell(204, 312, 12), TY, sw=5, mat=None, extra=lambda dd: dd.fill(rrect(200, 308, 8, 8), INK))
    for x in (244, 336, 428):
        wheel(d, x, 410, 41)
    for x in (142, 184 - 2):
        wheel(d, x, 428, 22)
    d.line("M244 420 H428", 17, INK)
    d.line("M244 420 H428", 9, CH)
    for x in (244, 336, 428):
        d.part(ell(x, 420, 8), TY, sw=4, mat=None)


@item("river_valley_tender")
def river_tender(d):
    d.shadow(256, 456, 170, 16)
    for x in (96, 416):
        coupler(d, x)
    # printed tin coal
    coal = smooth([(122, 250, 'c'), (138, 206), (180, 214), (208, 176), (252, 190), (292, 162), (330, 194), (366, 196), (392, 250, 'c')])
    def cx(dd):
        for x, y, r in ((160, 226, 17), (206, 206, 19), (250, 222, 17), (296, 192, 19), (340, 218, 18), (376, 232, 13), (228, 236, 13), (312, 236, 15)):
            dd.fill(blob(dd.rng, x, y, r, 6), "#4a4d58")
            dd.fill(ell(x - 5, y - 6, 5, 3), "#9aa0b0", 0.9)
    d.part(coal, "#26272e", extra=cx, mat=None)
    def ex(dd):
        dd.line(rrect(126, 264, 260, 100, 8), 5, TY)
        crest(dd, 256, 314, 1.6)
    d.part(rrect(108, 246, 296, 132, 6), GRN, extra=ex, mat="tin", shade=[rrect(364, 240, 60, 150)], shade_col=GRN_D)
    d.part(rrect(98, 240, 316, 16, 5), CRED, sw=7, mat=None)
    d.part(rrect(98, 374, 316, 24, 5), IR, sw=8, mat=None, auto=(0, 7), shade_col=IR_D)
    for x in (158, 226, 288, 356):
        wheel(d, x, 422, 28)


def car_body(d, col, cold, windows, roof):
    d.shadow(256, 456, 220, 16)
    for x in (24, 488):
        coupler(d, x)
    d.part(rrect(36, 374, 440, 24, 5), IR, sw=8, mat=None, auto=(0, 7), shade_col=IR_D)
    for x0 in (76, 360):
        d.part(rrect(x0 - 14, 392, 108, 20, 6), IR_D, sw=6, mat=None)
        for x in (x0, x0 + 78):
            wheel(d, x, 422, 28)


@item("river_valley_coach")
def river_coach(d):
    car_body(d, GRN, GRN_D, None, None)
    def ex(dd):
        dd.fill(rrect(40, 330, 440, 12), TY)
        dd.fill(rrect(40, 212, 440, 7), TY)
        for k in range(6):
            x = 74 + k * 63
            dd.fill(rrect(x, 238, 48, 66, 6), "#fbe6a8")
            # a printed passenger in every window but one
            if k != 4:
                c = ["#7a4a86", "#2f5f8a", "#c46a5a", "#4a4d52", "", "#8a5a34"][k]
                dd.fill(ell(x + 24, 270, 10, 12), ["#e8b890", "#8a5a3a", "#f0c8a0", "#6a4430", "", "#d9a074"][k])
                dd.fill(smooth([(x + 6, 304, 'c'), (x + 12, 286), (x + 24, 281), (x + 36, 286), (x + 42, 304, 'c')]), c)
                dd.fill(smooth([(x + 12, 266), (x + 16, 255), (x + 32, 255), (x + 36, 266)]), c)
            dd.line(rrect(x, 238, 48, 66, 6), 4.5, INK)
        crest(dd, 256, 357, 0.8)
    d.part(rrect(44, 200, 424, 178, 6), GRN, extra=ex, mat="tin", shade=[rrect(440, 190, 40, 200)], shade_col=GRN_D)
    d.part(smooth([(26, 206, 'c'), (40, 178), (90, 162), (422, 162), (472, 178), (486, 206, 'c')]), IR, sw=9, mat="tin", auto=(0, 8), shade_col=IR_D)
    d.part(rrect(110, 144, 292, 22, 7), IR, sw=7, mat=None, light=[rrect(120, 148, 270, 5)])


@item("river_valley_caboose")
def river_caboose(d):
    R, RD = "#c8473a", "#8a2a22"
    car_body(d, R, RD, None, None)
    for x in (44, 468):
        d.line("M%s V374 M%s h%s" % (P(x, 214), P(x, 300), f(32 if x < 256 else -32)), 8, INK)
        d.line("M%s V374 M%s h%s" % (P(x, 214), P(x, 300), f(32 if x < 256 else -32)), 4, TY)
    def ex(dd):
        dd.fill(rrect(70, 336, 380, 11), TY)
        for x in (104, 356):
            dd.fill(rrect(x, 244, 54, 58, 6), "#fbe6a8")
            dd.line("M%s V302 M%s h54" % (P(x + 27, 244), P(x, 273)), 3.4, INK)
            dd.line(rrect(x, 244, 54, 58, 6), 4.5, INK)
        crest(dd, 256, 284, 1.75)
    d.part(rrect(76, 212, 360, 166, 5), R, extra=ex, mat="tin", shade=[rrect(404, 200, 40, 190)], shade_col=RD)
    # cupola, roof, stovepipe, tail lamp
    def cu(dd):
        for x in (212, 268):
            dd.fill(rrect(x, 134, 36, 32, 4), "#fbe6a8")
            dd.line(rrect(x, 134, 36, 32, 4), 4, INK)
    d.part(rrect(194, 120, 128, 72, 5), R, extra=cu, mat="tin")
    d.part(rrect(178, 104, 160, 20, 8), IR, sw=8, mat=None, auto=(0, 6), shade_col=IR_D)
    d.part(rrect(364, 130, 20, 56, 4), IR, sw=7, mat=None)
    d.part(rrect(354, 122, 40, 13, 5), IR, sw=6, mat=None)
    d.part(smooth([(30, 218, 'c'), (44, 194), (90, 184), (422, 184), (468, 194), (482, 218, 'c')]), IR, sw=9, mat="tin", auto=(0, 8), shade_col=IR_D)
    d.part(ell(482, 246, 13), "#ff8a6a", sw=6, mat=None, extra=lambda dd: dd.fill(ell(479, 242, 5), "#fff0c0"))


@item("nesting_dolls")
def nesting_dolls(d):
    R, RD = "#c8473a", "#8f2c24"
    d.shadow(256, 460, 130, 18)
    body = smooth([(256, 40), (192, 62), (168, 126), (182, 186), (146, 260), (138, 350), (164, 430), (190, 454, 'c'), (322, 454, 'c'), (348, 430), (374, 350), (366, 260), (330, 186), (344, 126), (320, 62)])
    def ex(dd):
        # apron of painted flowers
        dd.fill(smooth([(256, 222), (196, 252), (178, 340), (200, 440), (312, 440), (334, 340), (316, 252)]), "#f4e6c4")
        for x, y, r, c in ((256, 322, 27, "#c46a8a"), (216, 372, 18, "#2f6f9a"), (298, 370, 18, "#e8a83a"), (222, 288, 15, "#e8a83a"), (292, 286, 15, "#2f6f9a"), (256, 408, 18, "#c8473a")):
            for k in range(6):
                a = math.radians(k * 60)
                dd.fill(ell(x + r * 0.62 * math.cos(a), y + r * 0.62 * math.sin(a), r * 0.44), c)
            dd.fill(ell(x, y, r * 0.3), "#fbf4e2")
        for x, y, a in ((238, 356, 60), (276, 354, 120), (236, 398, 20), (282, 398, 160), (246, 278, 90)):
            r = math.radians(a)
            dd.fill(smooth([(x - 13 * math.cos(r), y - 13 * math.sin(r), 'c'), (x - 5 * math.sin(r), y + 5 * math.cos(r)), (x + 13 * math.cos(r), y + 13 * math.sin(r), 'c'), (x + 5 * math.sin(r), y - 5 * math.cos(r))]), "#4f8a4b")
        # shawl dots, knotted scarf
        for x, y in ((186, 236), (170, 290), (168, 346), (326, 236), (342, 290), (344, 346), (188, 90), (324, 90), (256, 58), (222, 66), (290, 66)):
            dd.fill(ell(x, y, 6), TY)
        dd.fill(ell(196, 330, 9, 60), "#ffffff", 0.18)
    d.part(body, R, extra=ex, mat=None, auto=(11, 5), shade_col=RD)
    def face(dd):
        dd.fill(smooth([(200, 128), (206, 92), (256, 80), (306, 92), (312, 128), (284, 104), (256, 98), (228, 104)]), "#5e3a1e")
        for sx in (-1, 1):
            dd.fill(ell(256 + sx * 21, 132, 5.5, 7), INK)
            dd.line(smooth([(256 + sx * 12, 118), (256 + sx * 22, 113), (256 + sx * 32, 118)], closed=False), 3, "#5e3a1e")
            dd.fill(ell(256 + sx * 33, 152, 11, 8), "#e8857a", 0.75)
        dd.line(smooth([(246, 160), (256, 166), (266, 160)], closed=False), 5, "#b8342c")
    d.part(ell(256, 134, 55, 54), "#f6d9b8", extra=face, sw=7, mat=None)
    for sx in (-1, 1):
        d.part(smooth([(256, 198), (256 + sx * 34, 184), (256 + sx * 42, 206), (256 + sx * 20, 216)]), TY, sw=5, mat=None)
    # the seam where she comes apart
    d.line(smooth([(142, 276), (256, 300), (370, 276)], closed=False), 4.5, dk(R, 0.6))
    d.line(smooth([(142, 281), (256, 305), (370, 281)], closed=False), 2, "#ffd8c8", 0.6)


@item("ventriloquist_owl")
def ventriloquist_owl(d):
    B, BD, CR = "#7a5a86", "#4e3759", "#efe0c0"
    d.shadow(256, 466, 150, 14)
    # dangling legs in little boots
    for sx in (-1, 1):
        d.part(poly([(256 + sx * 34 - 13, 380), (256 + sx * 34 + 13, 380), (256 + sx * 42 + 11, 440), (256 + sx * 42 - 11, 440)]), "#e8a83a", sw=7, mat=None)
        d.part(smooth([(256 + sx * 24, 436, 'c'), (256 + sx * 60, 436, 'c'), (256 + sx * 86, 456), (256 + sx * 82, 468, 'c'), (256 + sx * 22, 468, 'c')]), "#24202a", sw=7, mat=None, light=[ell(256 + sx * 60, 450, 9, 3)])
    # felt wings with a white glove feather or two
    for sx in (-1, 1):
        d.part(smooth([(256 + sx * 74, 232), (256 + sx * 132, 262), (256 + sx * 150, 336), (256 + sx * 134, 384), (256 + sx * 114, 366), (256 + sx * 104, 388), (256 + sx * 88, 360), (256 + sx * 74, 330)]), B, mat="felt", auto=(5, 4), shade_col=BD)
    # evening shirt, bow tie, tailcoat body
    def ex(dd):
        dd.fill(smooth([(222, 214), (290, 214), (276, 330), (256, 372), (236, 330)]), CR)
        for y in (280, 306, 332):
            dd.fill(ell(256, y, 5), INK)
        for sx in (-1, 1):
            dd.line(smooth([(256 + sx * 36, 214), (256 + sx * 24, 320), (256, 376)], closed=False), 7, "#b8342c")
    d.part(smooth([(184, 224), (170, 310), (186, 384), (224, 402, 'c'), (288, 402, 'c'), (326, 384), (342, 310), (328, 224)]), "#24202a", extra=ex, mat="felt")
    # big wooden head
    head = smooth([(256, 236), (182, 222), (138, 160), (142, 96), (128, 30, 'c'), (186, 58), (256, 50), (326, 58), (384, 30, 'c'), (370, 96), (374, 160), (330, 222)])
    d.part(head, B, mat="painted_wood", auto=(9, 6), shade_col=BD)
    for sx in (-1, 1):
        d.part(ell(256 + sx * 54, 126, 53), CR, sw=6, mat=None, extra=lambda dd, sx=sx: [dd.line("M%s L%s" % (P(256 + sx * 54 + 34 * math.cos(math.radians(a)), 126 + 34 * math.sin(math.radians(a))), P(256 + sx * 54 + 50 * math.cos(math.radians(a)), 126 + 50 * math.sin(math.radians(a)))), 3, "#c9b48a") for a in range(0, 360, 24)])
        # glass eyes sliding to one side: it is looking at you
        d.part(ell(256 + sx * 54, 126, 32), "#f0d060", sw=5, mat=None)
        d.fill(ell(256 + sx * 54 - 9, 128, 16, 18), INK)
        d.fill(ell(256 + sx * 54 - 15, 120, 5), "#ffffff")
        d.line("M%s L%s" % (P(256 + sx * 20, 80), P(256 + sx * 86, 60)), 10, BD)
    # hinged beak: upper, and the drop jaw with its slots
    d.part(smooth([(226, 160, 'c'), (256, 146), (286, 160, 'c'), (278, 184), (256, 196), (234, 184)]), "#e8a83a", sw=7, mat=None)
    d.part(smooth([(232, 196, 'c'), (280, 196, 'c'), (274, 218), (256, 226), (238, 218)]), "#c9832a", sw=6, mat=None)
    d.line("M226 190 V224 M286 190 V224", 3.4, INK, 0.9)
    d.part(smooth([(256, 246), (208, 226), (204, 266)]), "#b8342c", sw=7, mat=None)
    d.part(smooth([(256, 246), (304, 226), (308, 266)]), "#b8342c", sw=7, mat=None)
    d.part(ell(256, 246, 11), "#d25a4a", sw=5, mat=None)


@item("alphabet_block")
def alphabet_block(d):
    W, WD = "#ecd2a0", "#c79f66"
    d.shadow(256, 446, 190, 20)
    A, B, C, D, H = (256, 122), (420, 186), (256, 250), (92, 186), 186
    def lf(dd):
        q = lambda u, v: (D[0] + (C[0] - D[0]) * u, D[1] + (C[1] - D[1]) * u + H * v)
        dd.line(poly([q(.12, .12), q(.88, .12), q(.88, .88), q(.12, .88)]), 9, "#2f6f9a")
        # raised letter P
        p = [q(.34, .76), q(.34, .24)]
        dd.line("M%s L%s" % (P(*p[0]), P(*p[1])), 24, CRED)
        dd.line(smooth([q(.34, .26), q(.62, .27), q(.68, .4), q(.6, .53), q(.34, .53)], closed=False), 21, CRED)
    def rf(dd):
        q = lambda u, v: (C[0] + (B[0] - C[0]) * u, C[1] + (B[1] - C[1]) * u + H * v)
        dd.line(poly([q(.12, .12), q(.88, .12), q(.88, .88), q(.12, .88)]), 9, CRED)
        # a printed duck
        x, y = q(.5, .56)
        dd.fill(smooth([(x - 46, y + 4), (x - 24, y - 8), (x + 2, y - 10), (x + 6, y - 36), (x + 28, y - 48), (x + 42, y - 32), (x + 36, y - 12), (x + 40, y + 16), (x + 12, y + 38), (x - 28, y + 40)]), "#2f6f9a")
        dd.fill(poly([(x + 40, y - 36), (x + 58, y - 34), (x + 40, y - 24)]), "#d9782e")
        dd.fill(ell(x + 28, y - 33, 4), CRM)
    d.part(poly([D, C, (C[0], C[1] + H), (D[0], D[1] + H)]), W, extra=lf, mat="wood")
    d.part(poly([C, B, (B[0], B[1] + H), (C[0], C[1] + H)]), WD, extra=rf, mat="wood")
    def tp(dd):
        dd.line(poly([(256, 138), (384, 186), (256, 234), (128, 186)]), 7, "#4f8a4b")
        for k in range(5):
            a = math.radians(k * 72 - 90)
            dd.fill(ell(256 + 30 * math.cos(a), 186 + 14 * math.sin(a), 17, 9), "#4f8a4b")
        dd.fill(ell(256, 186, 11, 6), TY)
    d.part(poly([A, B, C, D]), lt(W, 0.25), extra=tp, mat="wood")


# --- clocks & tech ------------------------------------------------------------------------------
@item("parlour_stereoscope")
def parlour_stereoscope(d):
    W, WD = "#8a4f2e", "#5a2f1a"
    d.shadow(250, 460, 150, 16)
    # handle, rail, sliding card holder (empty wires), hood
    d.part(smooth([(196, 300, 'c'), (222, 300, 'c'), (220, 360), (230, 420), (220, 454), (196, 454), (186, 420), (198, 360)]), W, mat="wood", auto=(5, 0), shade_col=WD)
    d.part(rrect(150, 276, 318, 24, 6), W, mat="wood", auto=(0, 7), shade_col=WD)
    d.part(rrect(374, 252, 26, 60, 4), WD, sw=7, mat=None)
    for x in (386, 412):
        d.line("M%s V254" % P(x, 118), 9, INK)
        d.line("M%s V254" % P(x, 118), 4.5, BR)
    d.line("M386 122 H412 M386 186 H412", 9, INK)
    d.line("M386 122 H412 M386 186 H412", 4.5, BR)
    hood = smooth([(56, 132, 'c'), (96, 112), (236, 142, 'c'), (236, 268, 'c'), (96, 282), (56, 262, 'c'), (74, 236), (62, 198), (74, 158)])
    def ex(dd):
        # stamped aluminium-and-velvet hood: scrollwork and a velvet edge
        dd.fill(smooth([(50, 120), (84, 116), (84, 280), (50, 274)]), "#7a1e2e")
        dd.line(smooth([(110, 250), (130, 210), (168, 204), (176, 232), (154, 240), (150, 222)], closed=False), 4.5, "#f0d890")
        dd.line(smooth([(214, 164), (196, 196), (160, 188), (152, 162), (176, 158), (176, 174)], closed=False), 4.5, "#f0d890")
    d.part(hood, W, extra=ex, mat="wood", auto=(0, 9), shade_col=WD)
    d.part(poly([(232, 136), (258, 136), (258, 274), (232, 274)]), WD, sw=8, mat=None)
    for y in (172, 238):
        d.part(ell(259, y, 10, 25), "#bfe0e4", sw=5.5, mat=None, extra=lambda dd, y=y: dd.fill(ell(256, y - 9, 3, 8), "#ffffff"))


@item("magic_lantern")
def magic_lantern(d):
    T, TD = "#3a3f4a", "#23262e"
    d.shadow(256, 460, 210, 16)
    d.part(rrect(70, 424, 330, 28, 6), "#7a4a2c", mat="wood", auto=(0, 7), shade_col="#4a2a18")
    # tin lamp house with a fluted chimney
    d.part(rrect(150, 118, 88, 70, 4), T, mat=None, auto=(7, 0), shade_col=TD, extra=lambda dd: dd.line("".join("M%s 118 V190" % f(x) for x in range(162, 236, 13)), 3, TD))
    d.part(smooth([(136, 122, 'c'), (150, 84), (194, 66), (238, 84), (252, 122, 'c')]), T, mat="tin", auto=(6, 4), shade_col=TD)
    d.part(ell(194, 60, 12), BR, sw=6, mat=None)
    def ex(dd):
        # the door ajar with lamplight round it
        dd.fill(rrect(128, 236, 104, 150, 6), "#f6c860")
        dd.fill(ell(180, 316, 44, 60), "#fff0b8")
        dd.line(rrect(114, 206, 176, 206, 6), 3.4, BR, 0.9)
        for y in (218, 400):
            for x in (122, 282):
                dd.fill(ell(x, y, 4), BR)
    d.part(rrect(96, 186, 212, 242, 6), T, extra=ex, mat="tin", shade_col=TD, shade=[rrect(266, 180, 60, 260)])
    d.part(poly([(134, 236), (218, 250), (218, 376), (134, 388)]), lt(T, 0.12), sw=7, mat="tin", extra=lambda dd: [dd.fill(ell(176, 312, 23), "#c8473a"), dd.fill(ell(170, 304, 8), "#ffd8c0")])
    d.part(ell(208, 312, 7), BR, sw=4.5, mat=None)
    # slide carrier, brass lens barrel with its focus knob
    d.part(rrect(302, 212, 30, 186, 4), "#7a4a2c", mat=None, sw=8)
    d.part(poly([(330, 236), (368, 254), (368, 356), (330, 374)]), BR, mat="brass", auto=(0, 9), shade_col=BR_D)
    d.part(rrect(364, 258, 74, 94, 4), BR, mat="brass", auto=(0, 12), shade_col=BR_D)
    d.part(rrect(432, 248, 24, 114, 6), BR, mat="brass", auto=(0, 12), shade_col=BR_D)
    d.part(ell(456, 305, 17, 55), "#d9ecec", sw=7, mat=None, extra=lambda dd: dd.fill(ell(452, 284, 6, 18), "#ffffff"))
    d.part(rrect(390, 350, 12, 22, 3), BR_D, sw=5, mat=None)
    d.part(ell(396, 378, 14, 11), BR, sw=6, mat=None)


@item("cuckoo_clock")
def cuckoo_clock(d):
    W, WD, WL = "#7a4a2a", "#4a2a16", "#a8713f"
    # hung on a wall: a faint shadow under the weights
    d.shadow(256, 490, 90, 9)
    for x, y in ((216, 440), (300, 414)):
        d.dash("M%s V%s" % (P(x, 330), f(y - 26)), 5, INK, "1 8")
        cone = smooth([(x - 13, y - 28, 'c'), (x, y - 36), (x + 13, y - 28, 'c'), (x + 16, y + 20), (x + 6, y + 44), (x, y + 52), (x - 6, y + 44), (x - 16, y + 20)])
        d.part(cone, "#5e4030", sw=6, mat=None, extra=lambda dd, x=x, y=y: dd.line("".join("M%s l16 13 l16 -13" % P(x - 16, y - 24 + k * 14) for k in range(6)), 3, "#a8835a"))
    d.line("M256 330 V396", 6)
    d.part(ell(256, 404, 21), WL, sw=6, mat=None, extra=lambda dd: dd.fill(smooth([(256, 416, 'c'), (246, 402), (250, 392), (256, 398), (262, 392), (266, 402)]), WD))
    # the house
    d.part(poly([(160, 170), (256, 96), (352, 170), (352, 336), (160, 336)]), W, mat="wood", auto=(9, 0), shade_col=WD)
    for sx in (-1, 1):
        d.part(poly([(256, 62), (256 + sx * 134, 172), (256 + sx * 116, 192), (256, 98)]), WL, mat="wood", sw=9, auto=(0, 6), shade_col=W,
               extra=lambda dd, sx=sx: [dd.fill(rrect(256 + sx * (22 + k * 22) - 6, 84 + k * 19, 12, 10, 3), WD, 0.7) for k in range(5)])
    # carved leaves round the edge
    def leaf(x, y, a, s=1.0):
        pts = rot([(x, y, 'c'), (x + 14 * s, y - 15 * s), (x + 32 * s, y - 11 * s), (x + 48 * s, y, 'c'), (x + 32 * s, y + 11 * s), (x + 14 * s, y + 15 * s)], a, x, y)
        d.part(smooth(pts), "#5f7a44", sw=6, mat=None, auto=(3, 3), shade_col="#3f5630")
        t = rot([(x + 6, y), (x + 38 * s, y)], a, x, y)
        d.line("M%s L%s" % (P(*t[0][:2]), P(*t[1][:2])), 2.6, "#2f4224")
    for x, y, a in ((160, 210, 160), (352, 210, 20), (156, 290, 200), (356, 290, -20), (256, 64, -130), (256, 64, -50)):
        leaf(x, y, a)
    d.part(smooth([(150, 332, 'c'), (190, 352), (226, 340), (256, 356), (286, 340), (322, 352), (362, 332, 'c'), (356, 318, 'c'), (156, 318, 'c')]), WL, mat=None, sw=8)
    # dial with roman ticks, four minutes slow
    d.part(ell(256, 250, 61), WD, sw=8, mat=None)
    for k in range(12):
        a = math.radians(k * 30)
        d.line("M%s L%s" % (P(256 + 43 * math.cos(a), 250 + 43 * math.sin(a)), P(256 + 54 * math.cos(a), 250 + 54 * math.sin(a))), 6 if k % 3 == 0 else 3.4, "#f4ead2")
    d.line("M256 250 L249 206", 5.5, "#f4ead2")
    d.line("M256 250 L230 235", 7, "#f4ead2")
    d.fill(ell(256, 250, 6), BR)
    # little door open, the bird out on its perch
    d.part(smooth([(232, 184, 'c'), (232, 150), (256, 132), (280, 150), (280, 184, 'c')]), "#1c120a", sw=6, mat=None)
    d.part(poly([(280, 150), (300, 142), (300, 190), (280, 184)]), WL, sw=5, mat=None)
    d.part(smooth([(238, 176), (228, 162), (236, 150), (252, 150), (262, 164), (276, 170), (262, 184), (246, 186)]), "#4a8fae", sw=5, mat=None)
    d.part(poly([(230, 158), (212, 162), (230, 168)]), "#e8a83a", sw=4, mat=None)
    d.fill(ell(240, 158, 3), INK)


@item("tabletop_jukebox")
def tabletop_jukebox(d):
    d.shadow(256, 458, 180, 18)
    case = smooth([(98, 446, 'c'), (98, 190), (128, 104), (200, 66), (256, 60), (312, 66), (384, 104), (414, 190), (414, 446, 'c')])
    d.part(case, CH, mat="chrome", auto=(9, 5), shade_col=CHD)
    # glowing plastic arch: red into amber
    arch = smooth([(120, 300, 'c'), (120, 196), (146, 122), (206, 88), (256, 84), (306, 88), (366, 122), (392, 196), (392, 300, 'c'), (360, 300, 'c'), (358, 206), (338, 150), (296, 124), (256, 120), (216, 124), (174, 150), (154, 206), (152, 300, 'c')])
    d.part(arch, "#e8873a", sw=7, mat=None, extra=lambda dd: [dd.fill(rrect(110, 220, 300, 90), "#c8473a", 0.8), dd.fill(rrect(110, 176, 300, 50), "#d9663a", 0.8),
           dd.line(smooth([(134, 296), (136, 204), (158, 136), (210, 104), (256, 100)], closed=False), 6, "#ffe9a8", 0.9), dd.line("".join("M%s l40 0" % P(x, y) for x in (114, 356) for y in (196, 232, 268)), 3, "#8a2a22", 0.6)])
    # flip pages of song titles
    def win(dd):
        for px in (172, 260):
            dd.fill(rrect(px, 148, 80, 134, 3), "#fbf4e2")
            for r in range(6):
                y = 154 + r * 21
                dd.fill(rrect(px + 5, y, 70, 17, 2), "#e88a7a" if r % 2 == 0 else "#8fc0c8")
                dd.fill(rrect(px + 10, y + 3.5, 46 - (r * 7) % 18, 3.4, 1), INK, 0.75)
                dd.fill(rrect(px + 10, y + 10, 36 + (r * 5) % 16, 3, 1), INK, 0.5)
        dd.fill(poly([(176, 290), (206, 290), (270, 130), (240, 130)]), "#ffffff", 0.3)
    d.part(smooth([(164, 288, 'c'), (164, 190), (190, 150), (256, 136), (322, 150), (348, 190), (348, 288, 'c')]), "#24303f", extra=win, sw=7, mat=None)
    # selector buttons, coin slot, speaker grille
    for r in range(2):
        for k in range(8):
            d.part(rrect(128 + k * 25, 312 + r * 25, 19, 18, 4), "#fbf4e2" if r == 0 else "#c8473a", sw=4, mat=None)
    d.part(rrect(338, 312, 50, 44, 6), BR, sw=6, mat=None, extra=lambda dd: dd.fill(rrect(359, 319, 7, 29, 2), INK))
    d.part(rrect(124, 374, 264, 56, 10), "#3a3f4a", sw=7, mat=None, extra=lambda dd: [dd.line("".join("M%s V428" % P(x, 376) for x in range(134, 386, 12)), 4.5, CH), dd.fill(star(256, 402, 25), "#c8473a"), dd.line(star(256, 402, 25), 3, INK)])
    d.part(rrect(84, 438, 344, 18, 6), CH, mat=None, sw=8, auto=(0, 5), shade_col=CHD)


@item("flip_clock")
def flip_clock(d):
    O, OD = "#e07a36", "#a34f1c"
    d.shadow(256, 420, 210, 20)
    d.part(smooth([(196, 380, 'c'), (180, 412, 'c'), (332, 412, 'c'), (316, 380, 'c')]), OD, sw=8, mat=None)
    d.part(rrect(42, 164, 428, 224, 62), O, mat="plastic", auto=(8, 9), shade_col=OD)
    d.part(rrect(74, 194, 364, 164, 34), "#1e2026", sw=8, mat=None)
    SEG = {"1": ["M%(m)s %(t)s V%(b)s"], "0": ["M%(l)s %(t)s H%(r)s V%(b)s H%(l)s Z"], "5": ["M%(r)s %(t)s H%(l)s V%(c)s H%(r)s V%(b)s H%(l)s"], "9": ["M%(r)s %(c)s H%(l)s V%(t)s H%(r)s V%(b)s H%(l)s"]}
    for x, s in ((92, "10"), (232, "59")):
        w = 126
        def leaf(dd, x=x, s=s):
            for i, ch in enumerate(s):
                l = x + 20 + i * 50
                q = {"l": f(l), "r": f(l + 34), "m": f(l + 17), "t": f(230), "b": f(322), "c": f(276)}
                dd.line(SEG[ch][0] % q, 14, "#f4ead2")
            dd.fill(rrect(x, 276, w, 70), "#000000", 0.18)
        d.part(rrect(x, 212, w, 128, 9), "#363a44", sw=6, mat=None, extra=leaf)
        d.line("M%s H%s" % (P(x, 276), f(x + w)), 5)
        for xx in (x - 2, x + w - 6):
            d.part(rrect(xx, 266, 8, 20, 2), "#8a9298", sw=3, mat=None)
    # a sliver of the day wheel, and the shine across the window
    d.part(rrect(372, 242, 48, 68, 6), "#f4ead2", sw=5, mat=None, extra=lambda dd: [dd.fill(rrect(372, 264, 48, 24), "#c8473a"), dd.line("M380 253 h30 M382 276 h28 M380 299 h30", 5, INK, 0.7)])
    d.fill(poly([(112, 200), (154, 200), (98, 352), (80, 340)]), "#ffffff", 0.12)
    d.part(rrect(462, 250, 20, 46, 6), CH, sw=6, mat=None)


# --- books & paper -------------------------------------------------------------------------------
@item("stereo_cards")
def stereo_cards(d):
    d.shadow(256, 446, 200, 20)
    # one box, its cards standing on edge
    CARD = "#c9a878"
    for k, (dx, dy, c) in enumerate(((-6, 0, "#a8835a"), (4, 10, "#d9bd8c"), (-2, 20, "#c09a68"))):
        d.part(rrect(96 + dx, 128 + dy, 320, 190, 8), c, sw=7, mat="paper")
    def view(dd):
        for x in (110, 262):
            pic = smooth([(x, 312, 'c'), (x, 196), (x + 20, 176), (x + 69, 170), (x + 118, 176), (x + 138, 196), (x + 138, 312, 'c')])
            dd.fill(pic, "#e6d6b4")
            dd.clip_open(pic)
            off = 5 if x < 200 else 0
            dd.fill(poly([(x, 262), (x + 42 + off, 208), (x + 80 + off, 246), (x + 112 + off, 218), (x + 150, 250), (x + 150, 320), (x, 320)]), "#a08a68")
            dd.fill(poly([(x + 54 + off, 236), (x + 80 + off, 236), (x + 90 + off, 320), (x + 44 + off, 320)]), "#f7efda")
            dd.fill(rrect(x - 4, 284, 160, 40), "#7a6648")
            dd.fill(poly([(x + 20 + off * 1.6, 290), (x + 24 + off * 1.6, 262), (x + 32 + off * 1.6, 262), (x + 36 + off * 1.6, 290)]), "#3b2e20")
            dd.fill(ell(x + 28 + off * 1.6, 255, 6.5), "#3b2e20")
            dd.clip_close()
            dd.line(pic, 3.4, "#5e4a30")
    d.part(rrect(92, 156, 328, 200, 8), CARD, extra=view, mat="paper")
    # the box front, lettered plate, corner bindings
    def box(dd):
        dd.fill(rrect(70, 290, 34, 160), "#4a2a1c")
        dd.fill(rrect(408, 290, 34, 160), "#4a2a1c")
        dd.line(rrect(114, 316, 284, 106, 6), 3.4, BR)
    d.part(rrect(72, 300, 368, 138, 6), "#7a3430", extra=box, mat="leather", shade_col="#4e1e1c", auto=(0, -9))
    d.part(rrect(172, 336, 168, 66, 5), "#f1e6cb", sw=6, mat=None, extra=lambda dd: [dd.line("M192 356 h64 M266 356 h54 M208 372 h96 M230 387 h52", 5, "#5e4a30", 0.8)])


@item("popup_circus_book")
def popup_circus_book(d):
    d.shadow(256, 450, 180, 20)
    # shut, but never quite: the big top's peak and a pennant poke out above the pages
    d.part(poly([(232, 96), (270, 30), (320, 96)]), "#f4ead2", sw=6, mat=None, extra=lambda dd: [dd.fill(poly([(252, 96), (270, 30), (272, 96)]), CRED), dd.fill(poly([(292, 96), (270, 30), (312, 96)]), CRED)])
    d.line("M270 32 V10", 5)
    d.part(poly([(270, 10), (300, 17), (270, 25)]), "#2f6f9a", sw=4.5, mat=None)
    # pages swollen with folded paper
    d.part(poly([(116, 100), (400, 84), (432, 106), (432, 430), (400, 442)]), "#efe2c4", sw=8, mat=None, extra=lambda dd: [dd.line("M%s L%s" % (P(404 + k * 6, 92 + k * 4), P(404 + k * 6, 438 - k * 2)), 3, ["#c8473a", "#2f6f9a", "#c9b48a", "#e8b84a"][k]) for k in range(4)])
    def ex(dd):
        dd.fill(rrect(92, 90, 26, 360), "#8a2a22")
        dd.line(rrect(130, 112, 254, 314, 8), 5, TY)
        # the ring, a tent, a seal with a ball
        dd.fill(ell(258, 392, 104, 22), "#e8b84a")
        for i in range(8):
            c = "#f4ead2" if i % 2 else "#2f6f9a"
            dd.fill(poly([(258, 146), (158 + i * 25, 244), (183 + i * 25, 244)]), c)
        for i in range(8):
            dd.fill(ell(170.5 + i * 25, 246, 12.5, 9), "#2f6f9a" if i % 2 == 0 else "#f4ead2")
        dd.fill(smooth([(196, 386), (204, 352), (234, 330), (244, 296), (262, 280), (282, 290), (276, 312), (274, 344), (288, 376), (316, 388), (260, 396)]), "#3a3f4a")
        dd.fill(ell(270, 292, 3), "#ffffff")
        dd.line("M280 300 l16 -3 M280 304 l15 4", 2.4, "#f4ead2")
        dd.fill(ell(284, 262, 19), CRM)
        dd.fill(smooth([(284, 243), (296, 262), (284, 281), (274, 262)]), CRED)
        for x, y in ((156, 140), (360, 140), (150, 300), (364, 300)):
            dd.fill(star(x, y, 12), TY)
    d.part(rrect(92, 88, 306, 360, 8), CRED, extra=ex, mat="paper", shade_col="#8a2a22")


@item("river_treasure_map")
def river_treasure_map(d):
    M = "#e9d3a0"
    d.shadow(256, 446, 200, 18)
    sheet = smooth([(66, 116, 'c'), (110, 104), (160, 116), (210, 102), (270, 114), (330, 100), (390, 112), (446, 102, 'c'), (438, 160), (450, 220), (436, 280), (448, 340), (440, 412, 'c'), (380, 420), (330, 410), (260, 424), (190, 410), (130, 424), (72, 412, 'c'), (80, 350), (64, 290), (78, 230), (62, 170)])
    def ex(dd):
        # crayon river from the falls to the bend
        r = smooth([(118, 118), (130, 178), (196, 208), (212, 268), (296, 288), (330, 338), (420, 356), (452, 372)], closed=False)
        dd.line(r, 32, "#6fa8c4", 0.85)
        dd.line(r, 3, "#3f7a9a", 0.8)
        dd.line("M104 116 v40 M116 112 v44 M128 114 v40", 4, "#3f7a9a", 0.8)
        # wobbly trees, a house, a sea serpent (in a river)
        for x, y in ((196, 150), (230, 162), (100, 260), (124, 288), (100, 316)):
            dd.line("M%s v18" % P(x, y), 4.5, "#7a4a2c")
            dd.fill(smooth([(x - 15, y + 2), (x, y - 26), (x + 15, y + 2)]), "#5f8f4e")
        dd.line("M346 192 v-28 l22 -19 l22 19 v28 Z M362 192 v-15 h12 v15", 4.5, "#7a3a2a")
        dd.line(smooth([(214, 312), (226, 290), (238, 312), (250, 290), (262, 312), (276, 280), (292, 284)], closed=False), 7, "#4f8a4b")
        dd.fill(ell(286, 280, 2.6), INK)
        # dotted trail to the X
        dd.dash(smooth([(366, 206), (340, 232), (356, 262), (396, 272), (398, 306)], closed=False), 5, "#7a3a2a", "2 13")
        dd.line("M160 344 l34 34 M194 344 l-34 34", 11, "#b8342c")
        dd.dash(smooth([(398, 312), (350, 384), (270, 372), (204, 364)], closed=False), 5, "#7a3a2a", "2 13")
        # compass with N the wrong way round
        dd.line(ell(396, 146, 0.1), 1, INK)
        dd.line("M410 210 v44 M392 232 h36 M410 210 l-6 9 M410 210 l6 9", 4, "#4a3a5a")
        dd.line("M403 200 v-15 l13 15 v-15", 0.1, INK)
        dd.line("M417 200 v-16 l-13 16 v-16", 3.4, "#4a3a5a")
        # folds, a jam thumbprint, a singed corner
        dd.line("M190 104 V420 M318 104 V420 M66 264 H446", 3, dk(M, 0.35), 0.5)
        dd.line("M193 104 V420 M321 104 V420 M66 267 H446", 2, "#fff8e0", 0.7)
        dd.fill(ell(110, 390, 15, 19), "#8a3a4a", 0.35)
        dd.line(ell(110, 390, 9, 12), 2, "#8a3a4a", 0.4)
        dd.fill(ell(448, 100, 32, 26), "#5a3a1e", 0.6)
    d.part(sheet, M, extra=ex, mat="paper", shade_col=dk(M, 0.2))
