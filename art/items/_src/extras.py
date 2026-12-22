"""Round-2 catalogue additions: more silhouettes for clothing, clocks/tech, art, jewelry, kitchen, tools/signs."""
from lib import *
from tech import clock_face, WAL, WAL_D, WAL_L, BRASS, BRASS_D

GOLD = "#d9b356"
GOLD_D = "#a07e2e"
TEAL = "#2f6f73"


# --- clothing ---------------------------------------------------------------------------------
@item("silk_scarf")
def silk_scarf(d):
    d.shadow(256, 440, 200, 26)
    sq = poly([(256, 70), (450, 250), (256, 430), (62, 250)])
    def ex(dd):
        dd.fill(poly([(256, 100), (420, 250), (256, 400), (92, 250)]), "#f1e0b8")
        dd.fill(poly([(256, 130), (390, 250), (256, 370), (122, 250)]), "#c46a5a")
        # paisley-ish tear drops around a central rosette
        for k in range(8):
            a = math.radians(k * 45)
            cx, cy = 256 + math.cos(a) * 70, 250 + math.sin(a) * 70
            pts = rot([(cx - 14, cy + 10), (cx, cy - 20), (cx + 16, cy + 4), (cx + 4, cy + 18)], k * 45, cx, cy)
            dd.fill(smooth(pts), "#e8b84a")
            dd.fill(ell(cx, cy + 2, 5), TEAL)
        for k in range(12):
            a = math.radians(k * 30)
            dd.fill(ell(256 + math.cos(a) * 24, 250 + math.sin(a) * 24, 12, 12), "#f1e0b8")
        dd.fill(ell(256, 250, 18), TEAL)
        dd.fill(ell(256, 250, 8), "#e8b84a")
        # sheen
        dd.fill(poly([(150, 160), (200, 130), (330, 380), (290, 400)]), "#ffffff", 0.12)
        dd.fill(poly([(256, 250), (450, 250), (256, 430)]), "#2a1810", 0.12)
    d.part(sq, TEAL, extra=ex)
    # the knotted corner tails
    d.part(smooth([(420, 232), (470, 200), (494, 214), (462, 250)]), TEAL, sw=7)
    d.part(smooth([(430, 262), (486, 286), (476, 306), (424, 284)]), "#255a5e", sw=7)
    for x, y in [(462, 196), (488, 300)]:
        for i in range(4):
            d.line("M%s %s l%s %s" % (f(x + i * 5), f(y), f(6), f(14)), 3, "#e8b84a")


@item("leather_satchel")
def leather_satchel(d):
    L = "#8a4a2a"
    LD = "#5e2e18"
    LL = "#b0683e"
    d.shadow(256, 448, 190, 24)
    d.line(smooth([(116, 210), (130, 80), (256, 52), (382, 80), (396, 210)], closed=False), 26, INK)
    d.line(smooth([(116, 210), (130, 80), (256, 52), (382, 80), (396, 210)], closed=False), 16, L)
    body = rrect(76, 190, 360, 246, 30)
    def ex(dd):
        dd.fill(rrect(76, 400, 360, 40), LD)
        dd.line(rrect(92, 206, 328, 216, 22), 3, LL, 0.8)
        dd.fill(ell(140, 330, 30, 10), LD, 0.4)
    d.part(body, L, extra=ex, light=[rrect(96, 220, 14, 150, 7)], light_col=LL)
    flap = smooth([(70, 188, 'c'), (442, 188, 'c'), (436, 290), (256, 318), (76, 290)])
    d.part(flap, L, auto=(0, -10), shade_col=LD, extra=lambda dd: dd.line(smooth([(92, 204), (420, 204), (414, 280), (256, 302), (98, 280)]), 3, LL, 0.8))
    for x in (176, 336):
        d.part(rrect(x - 16, 270, 32, 110, 8), LD, sw=7)
        d.part(rrect(x - 22, 330, 44, 32, 6), GOLD, sw=6, extra=lambda dd, x=x: dd.fill(rrect(x - 12, 338, 24, 16, 4), L))


@item("chore_jacket")
def chore_jacket(d):
    B = "#3f5f86"
    BD = "#2d4566"
    BL = "#5a7ca4"
    d.shadow(256, 456, 190, 20)
    # sleeves
    for s in (-1, 1):
        sl = [(256 + s * 110, 92), (256 + s * 196, 170), (256 + s * 214, 420), (256 + s * 160, 428), (256 + s * 142, 200)]
        d.part(smooth([p + ('c',) if i in (0, 4) else p for i, p in enumerate(sl)]), B if s < 0 else BD, sw=9)
    body = poly([(146, 92), (226, 70), (256, 120), (286, 70), (366, 92), (380, 440), (132, 440)])
    def ex(dd):
        dd.fill(poly([(256, 120), (366, 92), (380, 440), (256, 440)]), BD, 0.45)
        # pockets with contrast stitching
        for x in (160, 280):
            dd.fill(rrect(x, 300, 72, 80, 6), BD)
            dd.line(rrect(x + 6, 306, 60, 68, 4), 3, "#e8b84a", 0.9)
        dd.fill(rrect(166, 170, 56, 56, 5), BD)
        dd.line(rrect(171, 175, 46, 46, 3), 3, "#e8b84a", 0.9)
        # worn knee... elbow patch: faded paint flecks
        for x, y in [(300, 250), (322, 262), (196, 400)]:
            dd.fill(ell(x, y, 6, 4), "#f1ead8", 0.8)
    d.part(body, B, extra=ex)
    # collar
    d.part(poly([(226, 70), (256, 120), (230, 150), (180, 92)]), BL, sw=7)
    d.part(poly([(286, 70), (256, 120), (282, 150), (332, 92)]), BL, sw=7)
    d.line("M256 120 L256 440", 5)
    for y in (170, 230, 290, 350, 410):
        d.part(ell(272, y, 9), "#c9c2b2", sw=5)


# --- clocks & tech -----------------------------------------------------------------------------
@item("schoolhouse_clock")
def schoolhouse_clock(d):
    d.shadow(256, 466, 120, 16)
    # drop box with pendulum window
    d.part(smooth([(176, 260, 'c'), (336, 260, 'c'), (330, 420), (256, 456), (182, 420)]), WAL, auto=(-10, 0), shade_col=WAL_D,
           extra=lambda dd: dd.fill(rrect(186, 270, 140, 10), WAL_L, 0.5))
    d.part(smooth([(222, 300, 'c'), (290, 300, 'c'), (288, 396), (256, 416), (224, 396)]), "#2a1a10", sw=6,
           extra=lambda dd: [dd.line("M256 300 L256 380", 4, GOLD), dd.fill(ell(256, 386, 16), GOLD), dd.fill(ell(250, 380, 6), "#fff3c0", 0.7)])
    # octagon head
    oct_pts = [(256 + 170 * math.cos(math.radians(22.5 + k * 45)), 176 + 170 * math.sin(math.radians(22.5 + k * 45))) for k in range(8)]
    d.part(poly(oct_pts), WAL, auto=(-12, -6), shade_col=WAL_D, light=[ell(160, 90, 40, 14)], light_col=WAL_L)
    clock_face(d, 256, 176, 118, hh=3, mm=40)


@item("box_camera")
def box_camera(d):
    d.shadow(256, 440, 170, 22)
    # leatherette box
    body = rrect(110, 130, 292, 296, 18)
    def ex(dd):
        for y in range(140, 420, 12):
            dd.line("M110 %s H402" % f(y), 2, "#000000", 0.12)
        dd.fill(rrect(370, 130, 40, 300), "#000000", 0.25)
    d.part(body, "#2f2b2a", extra=ex)
    # faceplate
    d.part(rrect(146, 168, 220, 220, 14), "#a8642e", auto=(-6, -6), shade_col="#7a4520",
           extra=lambda dd: [dd.line(rrect(158, 180, 196, 196, 10), 3, "#e0a060", 0.8)])
    # lens
    d.part(ell(256, 290, 70), "#c9c2b2", sw=8)
    d.part(ell(256, 290, 50), "#2a3240", sw=6, extra=lambda dd: [dd.fill(ell(256, 290, 30), "#1a2030"), dd.fill(ell(240, 272, 16, 10), "#ffffff", 0.55)])
    # viewfinders
    d.part(rrect(160, 192, 56, 40, 8), "#c9c2b2", sw=6, extra=lambda dd: dd.fill(rrect(170, 200, 36, 24, 4), "#5a6a80"))
    d.part(rrect(296, 192, 56, 40, 8), "#c9c2b2", sw=6, extra=lambda dd: dd.fill(rrect(306, 200, 36, 24, 4), "#5a6a80"))
    # strap
    d.line(smooth([(170, 132), (190, 80), (256, 66), (322, 80), (342, 132)], closed=False), 22, INK)
    d.line(smooth([(170, 132), (190, 80), (256, 66), (322, 80), (342, 132)], closed=False), 12, "#5a3a22")
    # shutter lever
    d.part(rrect(370, 330, 56, 16, 6), "#c9c2b2", sw=6)


@item("typewriter")
def typewriter(d):
    G = "#3c4a44"
    GD = "#28322e"
    GL = "#5c6c64"
    d.shadow(256, 446, 220, 22)
    # carriage + platen
    d.part(rrect(70, 120, 372, 40, 18), "#2a2a2a", sw=8, extra=lambda dd: dd.fill(rrect(80, 126, 352, 8), "#5a5a5a"))
    for x in (54, 442):
        d.part(ell(x, 140, 22), "#c9c2b2", sw=7)
    d.part(rrect(400, 96, 64, 16, 8), "#c9c2b2", sw=6)
    # paper sheet
    d.part(poly([(170, 40), (342, 40), (346, 136), (166, 136)]), "#fbf6ea", sw=6,
           extra=lambda dd: [dd.line("M190 %s H%s" % (f(y), f(320 - (y % 3) * 10)), 4, "#9a8a7a", 0.8) for y in (70, 88, 106)])
    # body
    body = smooth([(80, 160, 'c'), (432, 160, 'c'), (470, 330), (460, 420, 'c'), (52, 420, 'c'), (42, 330)])
    def ex(dd):
        dd.fill(rrect(40, 380, 440, 50), GD)
        dd.fill(smooth([(130, 170), (382, 170), (370, 230), (142, 230)]), "#1e2522")
        # typebars fan
        for k in range(15):
            a = math.radians(200 + k * 140 / 14)
            dd.line("M256 236 L%s %s" % (f(256 + 100 * math.cos(a)), f(236 + 52 * math.sin(a) + 26)), 3, "#9aa2a0", 0.8)
    d.part(body, G, extra=ex, light=[ell(150, 200, 60, 14)], light_col=GL)
    # keys in three rows
    for r, n in enumerate((10, 9, 8)):
        y = 280 + r * 34
        x0 = 256 - (n - 1) * 34 / 2 + r * 6
        for k in range(n):
            d.part(ell(x0 + k * 34, y, 13, 11), "#f1ead8", sw=4)
    d.part(rrect(166, 382, 180, 20, 10), "#f1ead8", sw=5)


# --- art ----------------------------------------------------------------------------------------
@item("duck_decoy")
def duck_decoy(d):
    d.shadow(256, 430, 200, 26)
    body = smooth([(70, 330), (90, 270), (170, 240), (300, 246), (420, 270), (466, 300), (440, 350), (300, 380), (140, 378)])
    def ex(dd):
        dd.fill(smooth([(190, 270), (300, 258), (420, 280), (430, 316), (300, 330), (200, 320)]), "#8a8478")
        for k in range(5):
            dd.line(smooth([(230 + k * 36, 276), (250 + k * 36, 300), (240 + k * 36, 322)], closed=False), 4, "#5e5a50", 0.8)
        dd.fill(smooth([(420, 280), (468, 298), (444, 336), (410, 320)]), "#2a2a2a")
        dd.fill(rrect(60, 350, 420, 40), "#3a2a1a", 0.5)
        # worn paint showing wood
        for x, y, r in [(150, 300, 16), (330, 350, 12), (110, 340, 10)]:
            dd.fill(ell(x, y, r, r * 0.7), "#c9a070", 0.85)
    d.part(body, "#8a5a30", extra=ex)
    head = smooth([(80, 286), (60, 230), (90, 170), (150, 158), (186, 190), (186, 250), (160, 274)])
    def hx(dd):
        dd.fill(ell(130, 200, 60, 50), "#2f6a4a")
        dd.fill(ell(110, 180, 20, 10), "#5a9a70", 0.8)
        dd.fill(rrect(80, 250, 120, 20), "#f1ead8")
    d.part(head, "#2f6a4a", extra=hx)
    d.part(smooth([(64, 214), (20, 226, 'c'), (26, 240), (66, 238)]), "#d9a040", sw=7)
    d.fill(ell(110, 200, 9), "#e8b84a")
    d.fill(ell(110, 200, 4.5), INK)


@item("stained_glass_panel")
def stained_glass_panel(d):
    d.shadow(256, 470, 150, 14)
    frame = smooth([(120, 470, 'c'), (120, 140), (256, 40), (392, 140), (392, 470, 'c')])
    d.part(frame, "#6e4a30", sw=9)
    win = smooth([(140, 452, 'c'), (140, 150), (256, 62), (372, 150), (372, 452, 'c')])
    def ex(dd):
        dd.fill(rrect(130, 40, 260, 420), "#cfe3e0")
        dd.fill(poly([(130, 40), (390, 40), (390, 220), (130, 220)]), "#a8c8d8")
        # big lily / larkspur spike
        dd.fill(poly([(130, 360), (390, 330), (390, 460), (130, 460)]), "#6f9a5e")
        dd.fill(rrect(250, 180, 12, 200), "#4f7a4a")
        for k in range(6):
            y = 150 + k * 34
            dd.fill(ell(236, y, 24, 16), "#7a5ab0" if k % 2 else "#9a7ac8")
            dd.fill(ell(278, y + 16, 24, 16), "#9a7ac8" if k % 2 else "#7a5ab0")
        dd.fill(ell(256, 120, 30, 26), "#e8b84a")
        for x, y in [(190, 300), (320, 290)]:
            dd.fill(smooth([(256, y + 40), (x, y), (x + (20 if x < 256 else -20), y + 40)]), "#4f7a4a")
        # lead came lines
        for pth in ["M140 220 H372", "M140 360 L372 330", "M200 220 L200 452", "M312 220 L312 452", "M256 62 L256 220",
                    "M160 130 L256 220 L352 130"]:
            dd.line(pth, 7, "#3a3a40")
        dd.fill(poly([(140, 62), (220, 62), (160, 452), (140, 452)]), "#ffffff", 0.2)
    d.part(win, "#cfe3e0", extra=ex, sw=8)


# --- jewelry ------------------------------------------------------------------------------------
@item("cameo_pendant")
def cameo_pendant(d):
    d.shadow(256, 450, 110, 16)
    # a fine bead chain: every bead threaded on the line
    chain = [(110 + 292 * k / 40.0, 168 - 128 * ((k - 20) / 20.0) ** 2) for k in range(41)]
    d.line(smooth(chain[::4], closed=False), 7, INK)
    d.line(smooth(chain[::4], closed=False), 3.5, GOLD_D)
    last = None
    for px, py in chain:
        if last is None or math.hypot(px - last[0], py - last[1]) >= 17:
            d.part(ell(px, py, 7, 6.5), GOLD, sw=3)
            last = (px, py)
    d.part(ell(256, 190, 20), GOLD, sw=6)
    # gilt frame with beading
    d.part(ell(256, 320, 116, 138), GOLD, auto=(-6, -6), shade_col=GOLD_D)
    for k in range(32):
        a = math.radians(k * 360 / 32)
        d.fill(ell(256 + 106 * math.cos(a), 320 + 128 * math.sin(a), 5), "#f0d680")
    def ex(dd):
        # carved profile in shell, looking left: brow, nose, lips, chin, throat, shoulder
        SH, SHD = "#fbf3e6", "#e0cdb4"
        dd.fill(smooth([(300, 330), (306, 372), (334, 404), (352, 440, 'c'), (190, 440, 'c'), (206, 414), (244, 396), (250, 372)]), SH)
        prof = smooth([(232, 246), (217, 268), (214, 286), (210, 296), (196, 318), (199, 323), (209, 325), (205, 333), (210, 338), (206, 345),
                       (212, 352), (210, 364), (222, 374), (246, 370), (262, 380), (296, 366), (300, 300), (280, 250)])
        dd.fill(prof, SH)
        # jaw and throat shadow, eye, nostril, mouth
        dd.fill(smooth([(222, 374), (246, 368), (268, 352), (262, 382), (252, 396), (248, 380)]), SHD)
        dd.line(smooth([(216, 295), (225, 292), (234, 296)], closed=False), 2.8, "#a87860")
        dd.line(smooth([(219, 301), (226, 303), (231, 300)], closed=False), 2.2, "#a87860")
        dd.line(smooth([(207, 338), (215, 337)], closed=False), 2, "#a87860")
        # swept-up hair, a coiled bun and a ribbon
        hair = smooth([(220, 262), (226, 238), (258, 222), (296, 232), (318, 262), (314, 300), (300, 334), (284, 330), (276, 300), (258, 276)])
        dd.fill(hair, "#f1e2cb")
        dd.fill(ell(316, 290, 24, 27), "#f1e2cb")
        for pts in ([(226, 254), (258, 246), (290, 268), (300, 312)], [(232, 244), (268, 234), (300, 256), (308, 288)],
                    [(244, 266), (268, 278), (284, 310)], [(300, 280), (318, 270), (332, 288), (320, 306), (308, 296)]):
            dd.line(smooth(pts, closed=False), 2.4, "#c9aa8c")
        dd.line(smooth([(224, 262), (262, 258), (298, 296)], closed=False), 4.5, "#c87a62")
        # drapery at the shoulder
        for k in range(3):
            dd.line(smooth([(216 + k * 18, 432), (262 + k * 14, 410), (318 + k * 6, 414)], closed=False), 2.2, "#c9aa8c")
    d.part(ell(256, 320, 92, 112), "#c87a62", extra=ex, sw=7)


@item("bakelite_bangles")
def bakelite_bangles(d):
    d.shadow(256, 440, 200, 24)
    cols = [("#e8a33a", "#b8761e"), ("#c8473a", "#93302a"), ("#4f8a6a", "#2f6a4a")]
    for k, (c, cd) in enumerate(cols):
        cx = 170 + k * 86
        cy = 280 + (k % 2) * 24
        ring = ell(cx, cy, 104, 120) + " " + ell(cx, cy, 70, 86)
        d.raw('<path d="%s" fill="%s" fill-rule="evenodd" stroke="%s" stroke-width="10"/>' % (ring, c, INK))
        # carved grooves + highlight
        for a0 in range(0, 360, 30):
            a = math.radians(a0)
            d.line("M%s %s L%s %s" % (f(cx + 74 * math.cos(a)), f(cy + 90 * math.sin(a)), f(cx + 100 * math.cos(a)), f(cy + 116 * math.sin(a))), 4, cd)
        d.line(smooth([(cx - 86, cy - 40), (cx - 60, cy - 92), (cx - 10, cy - 108)], closed=False), 7, "#ffffff", 0.45)


# --- kitchen -----------------------------------------------------------------------------------
@item("enamel_coffee_pot")
def enamel_coffee_pot(d):
    E = "#3f6fa0"
    ED = "#2a4e78"
    d.shadow(256, 456, 150, 20)
    body = lathe([(70, 120), (86, 170), (110, 300), (126, 420), (120, 446, 'c')])
    def ex(dd):
        for y in range(150, 446, 40):
            for x in range(120, 400, 40):
                dd.fill(ell(x + (20 if (y // 40) % 2 else 0), y, 9), "#f1ead8", 0.85)
        dd.fill(rrect(130, 400, 260, 46), "#1e2a3a", 0.4)
        # chips showing black iron
        dd.fill(ell(330, 260, 14, 10), "#1e1e22")
        dd.fill(ell(180, 420, 10, 7), "#1e1e22")
    d.part(body, E, extra=ex, shade=[ell(372, 300, 50, 190)], shade_col=ED, light=[ell(186, 260, 14, 80)])
    # spout
    d.part(smooth([(150, 330, 'c'), (110, 300), (66, 190), (54, 170), (80, 166), (124, 240), (160, 270, 'c')]), E, sw=9, shade=[ell(120, 280, 30, 40)], shade_col=ED)
    # handle
    d.part(smooth([(356, 170, 'c'), (430, 170), (452, 260), (400, 340), (376, 330, 'c'), (418, 260), (404, 200), (366, 200, 'c')]), E, sw=9)
    # lid + knob
    d.part(lathe([(66, 110), (84, 130), (86, 140, 'c')]), ED, sw=8)
    d.part(lathe([(18, 70), (22, 96), (14, 112, 'c')]), "#2a2a2a", sw=7)


@item("copper_jelly_mould")
def copper_jelly_mould(d):
    C = "#c8743a"
    CD = "#8e4a20"
    CL = "#eaa46a"
    d.shadow(256, 438, 190, 24)
    # stepped, fluted dome (seen from the side)
    tiers = [(186, 422, 376), (156, 376, 300), (118, 300, 222), (78, 222, 150)]
    for k, (w, yb, yt) in enumerate(tiers):
        shp = smooth([(256 - w, yb, 'c'), (256 - w + 12, yt + 14), (256 - w + 26, yt, 'c'), (256 + w - 26, yt, 'c'), (256 + w - 12, yt + 14), (256 + w, yb, 'c')])
        def ex(dd, w=w, yb=yb, yt=yt):
            n = 9
            for i in range(n):
                x = 256 - w + 30 + i * (2 * w - 60) / (n - 1)
                dd.fill(ell(x, (yb + yt) / 2, (2 * w - 60) / (n - 1) * 0.28, (yb - yt) * 0.46), CL, 0.55)
            dd.fill(rrect(256 + w * 0.45, yt - 10, w, yb - yt + 20), CD, 0.5)
        d.part(shp, C, extra=ex)
    d.part(rrect(66, 416, 380, 22, 8), "#b8862a", sw=8, auto=(0, -4), shade_col=CD)
    d.part(ell(256, 140, 36, 18), C, sw=7, light=[ell(246, 134, 14, 6)], light_col=CL)
    d.fill(ell(200, 260, 16, 40), "#ffffff", 0.35)


# --- tools & signs -----------------------------------------------------------------------------
@item("cobbler_boot_sign")
def cobbler_boot_sign(d):
    d.shadow(260, 470, 140, 14)
    # iron bracket
    d.line("M60 50 H420", 12, "#2b2b30")
    d.line("M80 50 Q80 130 160 130", 8, "#2b2b30")
    for x in (190, 350):
        d.line("M%s 50 L%s 110" % (f(x), f(x)), 6, "#2b2b30")
        d.part(ell(x, 116, 9), "#2b2b30", sw=4)
    boot = smooth([(150, 124, 'c'), (350, 124, 'c'), (350, 300), (360, 340), (440, 360), (474, 400), (470, 440, 'c'), (110, 440, 'c'),
                   (124, 380), (150, 300)])
    def ex(dd):
        dd.fill(rrect(100, 420, 380, 30), "#2a1a10")
        dd.fill(rrect(140, 124, 220, 40), "#c9a24a")
        dd.fill(rrect(140, 170, 220, 12), "#c9a24a", 0.8)
        for y in range(200, 330, 30):
            dd.fill(ell(196, y, 7), "#c9a24a")
            dd.fill(ell(300, y, 7), "#c9a24a")
            dd.line("M196 %s L300 %s" % (f(y), f(y + 30)), 3, "#e8d8a8", 0.9)
        # weathered paint
        for x, y, r in [(400, 400, 20), (180, 380, 14), (320, 150, 10)]:
            dd.fill(ell(x, y, r, r * 0.6), "#c9a070", 0.9)
        dd.fill(smooth([(350, 140), (380, 300), (470, 400), (470, 440), (340, 440)]), "#000000", 0.18)
    d.part(boot, "#a8382e", extra=ex)


@item("railway_lantern")
def railway_lantern(d):
    R = "#c8473a"
    RD = "#93302a"
    d.shadow(256, 460, 120, 16)
    # bail handle
    d.line(smooth([(150, 150), (160, 50), (256, 26), (352, 50), (362, 150)], closed=False), 14)
    d.line(smooth([(150, 150), (160, 50), (256, 26), (352, 50), (362, 150)], closed=False), 6, "#6a7074")
    # top cap
    d.part(lathe([(30, 70), (50, 90), (108, 130), (120, 150, 'c')]), R, auto=(-8, 0), shade_col=RD)
    for x in (226, 256, 286):
        d.part(ell(x, 116, 7), "#2b2b30", sw=3)
    # glass globe (red) with wire guards
    def ex(dd):
        dd.fill(ell(256, 260, 70, 90), "#ffd27a", 0.75)
        dd.fill(ell(256, 290, 26, 40), "#fff3c0")
        dd.fill(ell(206, 230, 14, 50), "#ffffff", 0.45)
    d.part(lathe([(96, 150), (110, 200), (112, 300), (96, 360, 'c')]), "#e06a4a", extra=ex)
    for x in (180, 256, 332):
        d.line("M%s 150 Q%s 260 %s 360" % (f(x), f(256 + (x - 256) * 1.5), f(x)), 7, "#2b2b30")
    d.line("M150 255 Q256 290 362 255", 7, "#2b2b30")
    # fount
    d.part(lathe([(110, 360), (122, 400), (118, 440), (100, 452, 'c')]), R, auto=(-10, 0), shade_col=RD,
           extra=lambda dd: dd.fill(rrect(130, 398, 252, 10), "#f1ead8", 0.8))


@item("dairy_enamel_sign")
def dairy_enamel_sign(d):
    BL = "#2f5f8a"
    d.shadow(256, 420, 210, 18)
    def ex(dd):
        dd.fill(rrect(56, 120, 400, 270, 24), "#f3efe6")
        dd.fill(rrect(70, 134, 372, 242, 16), BL)
        # wordless banner + a milk churn and cow pictogram
        dd.fill(rrect(90, 150, 332, 40, 10), "#f3efe6")
        dd.fill(rrect(120, 164, 270, 12, 6), "#c8473a")
        cow = smooth([(150, 330), (156, 260), (190, 236), (290, 236), (316, 210), (346, 212), (360, 240), (340, 262), (330, 300), (320, 330),
                      (300, 330), (296, 300), (200, 300), (196, 330)])
        dd.fill(cow, "#f3efe6")
        dd.fill(ell(220, 266, 22, 16), "#24303f")
        dd.fill(ell(280, 280, 16, 12), "#24303f")
        dd.fill(ell(340, 250, 6), "#24303f")
        dd.fill(ell(316, 214, 6, 10), "#e8b84a")
        churn = lathe([(18, 214), (22, 236), (34, 260), (36, 330, 'c')], cx=400)
        dd.fill(churn, "#c9c2b2")
        dd.fill(rrect(366, 280, 68, 10), "#8a9298")
        # chips
        for x, y, r in [(70, 380, 16), (440, 130, 14), (250, 382, 9)]:
            dd.fill(ell(x, y, r, r * 0.8), "#2b2b30")
        dd.fill(poly([(56, 120), (220, 120), (120, 390), (56, 390)]), "#ffffff", 0.12)
    d.part(rrect(40, 104, 432, 302, 30), "#f3efe6", extra=ex)
    for x, y in [(64, 128), (448, 128), (64, 382), (448, 382)]:
        d.part(ell(x, y, 8), "#2b2b30", sw=4)
