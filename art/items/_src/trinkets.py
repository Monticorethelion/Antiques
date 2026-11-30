from lib import *

JADE = "#3f8f84"
JADE_D = "#2a6a62"
JADE_L = "#7fc0b2"
GOLD = "#d4ac4c"
GOLD_D = "#9c7a2a"
GLASS = "#dcebea"


def fan(d, x, y, r, col=GOLD, n=5, ang0=200, ang1=340):
    """Art Deco sunburst fan motif."""
    for i in range(n):
        a0 = ang0 + (ang1 - ang0) * i / n
        a1 = ang0 + (ang1 - ang0) * (i + 0.6) / n
        pts = [(x, y)] + arc_pts(x, y, r, r, a0, a1, 4)
        d.fill(poly(pts), col)
    d.fill(ell(x, y, r * 0.18), col)


@item("odette_hand_mirror")
def odette_hand_mirror(d):
    d.shadow(256, 456, 120, 18)
    h = poly(rot([(236, 300), (276, 300), (282, 450), (230, 450)], 0, 256, 300))
    d.part(rrect(232, 290, 48, 160, 16), JADE, auto=(-6, 0), shade_col=JADE_D,
           extra=lambda dd: [dd.fill(rrect(232, 330 + i * 34, 48, 8), GOLD) for i in range(3)])
    d.part(rrect(222, 430, 68, 24, 10), GOLD, auto=(0, 4), shade_col=GOLD_D)
    d.part(ell(256, 186, 138, 142), JADE, auto=(-10, -10), shade_col=JADE_D)
    def gx(dd):
        dd.fill(ell(256, 186, 108), "#bcd6dc")
        dd.fill(poly([(170, 140), (230, 80), (262, 96), (196, 196)]), "#eaf6f8", 0.85)
        dd.fill(poly([(250, 268), (330, 150), (346, 170), (276, 286)]), "#eaf6f8", 0.6)
    d.part(ell(256, 186, 112), "#a9c7cf", extra=gx, sw=7)
    d.line(ell(256, 186, 124, 128), 5, GOLD)
    fan(d, 256, 324, 34)
    d.part(ell(256, 316, 10), GOLD, sw=5)


@item("odette_hairbrush")
def odette_hairbrush(d):
    d.shadow(256, 444, 200, 22)
    # bristles below
    def bx(dd):
        for i in range(26):
            x = 92 + i * 9.5
            dd.line("M%s 352 L%s 392" % (f(x), f(x + 2)), 4, "#4a3a30")
    d.part(rrect(84, 348, 248, 44, 10), "#d8c8a8", extra=bx, sw=7)
    body = smooth([(60, 340, 'c'), (70, 290), (130, 268), (330, 268), (360, 290, 'c'), (480, 300), (490, 330), (480, 350, 'c'), (360, 350), (330, 360, 'c'), (80, 362)])
    def ex(dd):
        dd.fill(rrect(60, 266, 304, 18), JADE_L, 0.6)
        fan(dd, 214, 346, 60, GOLD, 7, 190, 350)
        dd.fill(rrect(366, 306, 120, 12, 6), JADE_L, 0.7)
        for x in (110, 318):
            dd.fill(poly([(x - 12, 312), (x, 298), (x + 12, 312), (x, 326)]), GOLD)
    d.part(body, JADE, extra=ex, shade=[rrect(40, 330, 460, 40)], shade_col=JADE_D)
    d.line(smooth([(80, 286), (130, 278), (330, 278)], closed=False), 4, GOLD)


@item("odette_powder_jar")
def odette_powder_jar(d):
    d.shadow(256, 452, 160, 24)
    jar = smooth([(120, 300, 'c'), (392, 300, 'c'), (380, 410), (340, 444, 'c'), (172, 444, 'c'), (132, 410)])
    def ex(dd):
        dd.fill(rrect(100, 300, 320, 30), JADE_D, 0.5)
        for i in range(9):
            x = 140 + i * 29
            dd.fill(poly([(x, 340), (x + 14, 330), (x + 28, 340), (x + 14, 350)]), GOLD)
        dd.fill(ell(190, 390, 16, 30), "#eef8f6", 0.5)
    d.part(jar, GLASS, extra=ex, shade=[rrect(330, 300, 80, 150)], shade_col="#b7cfcf")
    # powder inside line
    d.line(smooth([(140, 380), (256, 388), (372, 380)], closed=False), 4, "#f2c8c0", 0.8)
    # lid
    d.part(smooth([(110, 304, 'c'), (126, 262), (256, 244), (386, 262), (402, 304, 'c')]), JADE, auto=(-6, 6), shade_col=JADE_D,
           extra=lambda dd: dd.line(smooth([(124, 286), (256, 270), (388, 286)], closed=False), 6, GOLD))
    d.part(rrect(106, 296, 300, 16, 6), GOLD, sw=7)
    # fan finial
    fp = [(256, 250)] + arc_pts(256, 250, 70, 80, 200, 340, 10)
    d.part(poly(fp), JADE, extra=lambda dd: fan(dd, 256, 250, 66, GOLD, 5), sw=8)


@item("odette_atomiser")
def odette_atomiser(d):
    d.shadow(240, 452, 140, 22)
    # tube + bulb
    d.line(smooth([(330, 170), (380, 170), (410, 200), (420, 250)], closed=False), 14)
    d.line(smooth([(330, 170), (380, 170), (410, 200), (420, 250)], closed=False), 7, "#6b4a6e")
    d.part(ell(420, 300, 46, 58), "#c46a5a", auto=(6, 6), light=[ell(404, 280, 12, 18)], mat="fabric")
    # tassel
    d.line("M420 358 L420 380", 5)
    d.part(smooth([(408, 380, 'c'), (432, 380, 'c'), (442, 440), (398, 440)]), GOLD, extra=lambda dd: [dd.line("M%d 386 L%d 440" % (x, x), 2.5, GOLD_D) for x in (408, 418, 428)])
    # bottle
    bot = smooth([(170, 210, 'c'), (310, 210, 'c'), (330, 260), (346, 380), (310, 446, 'c'), (170, 446, 'c'), (134, 380), (150, 260)])
    def ex(dd):
        dd.fill(smooth([(170, 260), (310, 260), (320, 360), (300, 440), (180, 440), (160, 360)]), "#e8a8b8", 0.75)
        for i in range(-3, 4):
            dd.line("M240 446 L%d 220" % (240 + i * 40), 5, JADE_D, 0.5)
        dd.fill(ell(186, 330, 10, 60), "#ffffff", 0.6)
    d.part(bot, GLASS, extra=ex, shade=[rrect(290, 200, 80, 260)], shade_col="#bccfd0")
    d.part(rrect(206, 166, 70, 50, 8), GOLD, auto=(-6, 0), shade_col=GOLD_D)
    d.part(rrect(224, 140, 34, 30, 6), JADE)
    d.part(rrect(270, 172, 64, 16, 6), GOLD, sw=7)


@item("music_box")
def music_box(d):
    W = "#8a5a3b"
    WD = "#5e3b26"
    WL = "#b07a52"
    d.shadow(256, 452, 200, 24)
    # open lid
    lid = poly([(92, 248), (420, 248), (446, 110), (118, 110)])
    def lx(dd):
        dd.fill(poly([(112, 236), (400, 236), (420, 126), (132, 126)]), "#a8414a")
        dd.fill(poly([(140, 210), (380, 210), (396, 146), (156, 146)]), "#c9a2a0", 0.4)
        # little mirror
        dd.fill(poly([(200, 214), (310, 214), (322, 150), (212, 150)]), "#bcd6dc")
        dd.fill(poly([(222, 214), (250, 214), (290, 150), (262, 150)]), "#eaf6f8", 0.7)
    d.part(lid, W, extra=lx, shade_col=WD)
    # box body
    def bx(dd):
        dd.fill(rrect(70, 250, 372, 24), WL)
        # inlay
        dd.line(rrect(110, 300, 292, 110, 8), 5, "#e6d5b5")
        dd.fill(poly([(256, 320), (300, 355), (256, 390), (212, 355)]), "#e6d5b5")
        dd.fill(ell(256, 355, 10), "#c9a24a")
    d.part(rrect(70, 250, 372, 196, 10), W, extra=bx, shade=[rrect(360, 250, 90, 200)], shade_col=WD)
    # dancer on spindle
    d.line("M256 248 L256 196", 5)
    D = "#f4ead7"
    d.part(smooth([(214, 196, 'c'), (298, 196, 'c'), (276, 168), (256, 158), (236, 168)]), "#e8a8b8", sw=6)
    d.part(smooth([(244, 166), (250, 120), (262, 120), (268, 166)]), D, sw=6)
    d.part(ell(256, 108, 14), D, sw=6)
    d.line("M250 128 Q226 100 236 84 M262 128 Q286 100 276 84", 6)
    d.line("M250 128 Q226 100 236 84 M262 128 Q286 100 276 84", 3, D)
    d.part(ell(256, 98, 14, 7), "#5e3b26", sw=4)
    # winding key on side
    d.part(rrect(440, 340, 22, 16, 4), "#c9a24a", sw=6)
    d.part(smooth([(460, 320), (486, 320), (486, 376), (460, 376)]), "#c9a24a", sw=6)
    # brass feet
    for x in (90, 422):
        d.part(ell(x, 446, 18, 10), "#c9a24a", sw=6)


@item("ceramic_poodle")
def ceramic_poodle(d):
    PK = "#eaa3b3"
    PD = "#c97a8c"
    d.shadow(256, 452, 140, 20)
    d.part(rrect(150, 410, 220, 40, 12), "#f4ead7", auto=(0, 6))
    # legs
    for x in (186, 220, 300, 334):
        d.part(rrect(x - 9, 330, 18, 86, 6), PK, auto=(3, 0), shade_col=PD)
        d.part(ell(x, 408, 22, 16), PK, auto=(2, 2), shade_col=PD)
    # body puffs
    d.part(ell(210, 300, 56, 50), PK, auto=(-6, -6), shade_col=PD)
    d.part(rrect(220, 296, 100, 40, 18), PK, shade_col=PD)
    d.part(ell(320, 320, 26, 22), PK, auto=(-3, -3), shade_col=PD)
    # tail
    d.line("M340 310 L376 252", 9)
    d.line("M340 310 L376 252", 3, PK)
    d.part(ell(380, 244, 20), PK, auto=(-3, -3), shade_col=PD)
    # neck + head
    d.part(poly([(180, 280), (200, 200), (236, 200), (240, 290)]), PK, shade_col=PD)
    d.part(ell(210, 178, 44, 40), PK, auto=(-5, -5), shade_col=PD)
    d.part(ell(208, 132, 26), PK, auto=(-3, -3), shade_col=PD)
    d.part(smooth([(176, 184), (126, 196), (118, 214), (170, 212)]), PK, shade_col=PD)
    d.fill(ell(120, 204, 8), INK)
    d.part(ell(238, 196, 18, 34), PD, sw=7)
    d.fill(ell(196, 172, 5), INK)
    # gold collar + chip
    d.line("M190 228 Q214 240 238 226", 7, "#d4ac4c")
    d.fill(ell(370, 420, 12, 8), "#d8c7a8")
