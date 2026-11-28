from lib import *

GOLD = "#d9b356"
GOLD_D = "#a07e2e"
GOLD_L = "#f4dc90"
PEARL = "#f3ece0"
GARNET = "#a8344a"
AMETH = "#8a5aa8"


def gem(d, cx, cy, rx, ry, col):
    d.part(ell(cx, cy, rx, ry), col, auto=(-rx * 0.25, -ry * 0.25), shade_col=dk(col, 0.35), sw=6,
           hi=[(ell(cx - rx * 0.35, cy - ry * 0.35, rx * 0.28, ry * 0.22), "#ffffff", 0.8)])


def daisy(d, cx, cy, r, petal=PEARL, centre=GOLD):
    """Marguerite (daisy) motif: pearl petals around a gold-set garnet."""
    for i in range(8):
        a = i * 45
        pts = rot([(cx, cy), (cx + r * 0.3, cy - r * 0.35), (cx + r, cy), (cx + r * 0.3, cy + r * 0.35)], a, cx, cy)
        d.part(smooth([pts[0] + ('c',), pts[1], pts[2], pts[3]]), petal, sw=5, shade=[ell(pts[2][0], pts[2][1] + r * 0.12, r * 0.4, r * 0.18)], shade_col="#d8cdb8")
    d.part(ell(cx, cy, r * 0.38), GOLD, sw=5, auto=(-2, -2), shade_col=GOLD_D)
    gem(d, cx, cy, r * 0.24, r * 0.24, GARNET)


@item("marguerite_brooch")
def marguerite_brooch(d):
    d.shadow(256, 420, 160, 24)
    # gold leaf spray
    for sx in (-1, 1):
        for k in range(3):
            a = -30 + k * 30
            pts = rot([(256, 270), (256 + sx * 80, 250), (256 + sx * 150, 270), (256 + sx * 80, 290)], sx * a, 256, 270)
            d.part(smooth([pts[0] + ('c',), pts[1], pts[2] + ('c',), pts[3]]), GOLD, sw=6, light=[ell(pts[1][0], pts[1][1], 20, 6)], light_col=GOLD_L)
    daisy(d, 256, 262, 110)
    for x, y in [(150, 190), (362, 190), (170, 350), (344, 350)]:
        d.part(ell(x, y, 13), PEARL, sw=5, hi=[(ell(x - 4, y - 4, 4), "#ffffff")])


@item("marguerite_earrings")
def marguerite_earrings(d):
    d.shadow(256, 440, 170, 20)
    for cx in (166, 346):
        d.line("M%d 90 Q%d 70 %d 100" % (cx - 14, cx, cx + 10), 6, GOLD_D)
        d.part(ell(cx, 112, 12), GOLD, sw=5)
        d.line("M%d 124 L%d 160" % (cx, cx), 6, GOLD_D)
        daisy(d, cx, 210, 58)
        d.line("M%d 262 L%d 316" % (cx, cx), 5, GOLD_D)
        d.part(smooth([(cx, 312), (cx + 26, 360), (cx + 18, 392), (cx, 402), (cx - 18, 392), (cx - 26, 360)]), PEARL, sw=6,
               shade=[ell(cx + 16, 380, 16, 28)], shade_col="#d8cdb8", hi=[(ell(cx - 8, 356, 6, 12), "#ffffff")])


@item("marguerite_necklace")
def marguerite_necklace(d):
    d.shadow(256, 440, 190, 20)
    pts = arc_pts(256, 150, 190, 210, 160, 20, 22)
    # chain of pearls along a U-curve
    path = [(66, 120)] + [(256 + 190 * math.cos(math.radians(a)), 120 + 230 * math.sin(math.radians(a))) for a in range(170, 10, -1)]
    d.line(smooth([(70, 110), (110, 260), (256, 340), (402, 260), (442, 110)], closed=False), 4, GOLD_D)
    for i in range(23):
        t = i / 22
        # sample the U curve
        x = 70 + 372 * t
        y = 110 + 230 * math.sin(math.pi * t) ** 1.2
        if 0.4 < t < 0.6:
            continue
        d.part(ell(x, y, 12), PEARL, sw=4, hi=[(ell(x - 4, y - 4, 4), "#ffffff")], shade=[ell(x + 5, y + 6, 9)], shade_col="#d8cdb8")
    # pendant
    d.line("M256 340 L256 360", 6, GOLD_D)
    daisy(d, 256, 388, 62)
    for sx in (-1, 1):
        daisy(d, 256 + sx * 96, 318, 30)


@item("signet_ring")
def signet_ring(d):
    d.shadow(256, 432, 150, 24)
    outer = ell(256, 316, 138, 112)
    inner = ell(256, 330, 98, 78)
    d.raw('<path d="%s %s" fill="%s" fill-rule="evenodd"/>' % (outer, inner, GOLD))
    d.clip_open(outer + " " + inner)
    d.raw('<path d="%s %s" fill="%s" fill-rule="evenodd"/>' % (ell(276, 334, 138, 112), inner, GOLD_D))
    d.line(smooth([(140, 300), (170, 250), (214, 222)], closed=False), 10, GOLD_L)
    d.clip_close()
    d.raw('<path d="%s %s" fill="none" stroke="%s" stroke-width="10" stroke-linejoin="round"/>' % (outer, inner, INK))
    # bezel face sitting on top of the band
    d.part(rrect(166, 168, 180, 70, 30), GOLD_D)
    def fx(dd):
        dd.fill(ell(256, 182, 70, 38), "#2c3a4a")
        dd.fill(smooth([(222, 188), (246, 168), (278, 170), (300, 160, 'c'), (290, 182), (262, 196), (236, 198)]), GOLD_L)
        dd.fill(ell(228, 178, 6), GOLD_L)
        dd.fill(ell(212, 166, 14, 8), "#ffffff", 0.25)
    d.part(ell(256, 184, 96, 58), GOLD, extra=fx, light=[ell(200, 160, 30, 12)], light_col=GOLD_L)
    d.line(ell(256, 182, 70, 38), 4)


@item("charm_bracelet")
def charm_bracelet(d):
    d.shadow(256, 430, 200, 24)
    S = "#c8ccd0"
    SD = "#8a9298"
    for i in range(24):
        a = math.radians(180 + i * 360 / 24)
        x, y = 256 + 170 * math.cos(a), 250 + 74 * math.sin(a)
        rr = rot([(x - 22, y), (x + 22, y)], math.degrees(a) + 90, x, y)
        d.line("M%s %s L%s %s" % (f(rr[0][0]), f(rr[0][1]), f(rr[1][0]), f(rr[1][1])), 18, INK)
        d.line("M%s %s L%s %s" % (f(rr[0][0]), f(rr[0][1]), f(rr[1][0]), f(rr[1][1])), 9, S if i % 2 else lt(S, 0.3))
    charms = [(130, 320, "heart"), (210, 350, "horse"), (300, 350, "star"), (380, 320, "bell")]
    for x, y, k in charms:
        d.line("M%d %d L%d %d" % (x, y - 34, x, y - 18), 5, SD)
        if k == "heart":
            d.part(smooth([(x, y + 30, 'c'), (x - 30, y), (x - 24, y - 20), (x, y - 12, 'c'), (x + 24, y - 20), (x + 30, y)]), "#c46a5a", sw=6, light=[ell(x - 12, y - 8, 6)])
        elif k == "star":
            pts = []
            for j in range(10):
                r = 30 if j % 2 == 0 else 13
                aa = math.radians(-90 + j * 36)
                pts.append((x + r * math.cos(aa), y + 8 + r * math.sin(aa), 'c'))
            d.part(smooth(pts), "#d9b356", sw=6)
        elif k == "bell":
            d.part(smooth([(x - 26, y + 24, 'c'), (x - 18, y - 10), (x, y - 18), (x + 18, y - 10), (x + 26, y + 24, 'c')]), S, sw=6, auto=(-4, 0), shade_col=SD)
            d.part(ell(x, y + 28, 7), SD, sw=4)
        else:
            d.part(smooth([(x - 26, y + 26), (x - 20, y - 6), (x, y - 16), (x + 20, y - 18), (x + 26, y - 4), (x + 12, y + 2), (x + 14, y + 28)]), S, sw=6, auto=(-4, 0), shade_col=SD)
    # clasp
    d.part(ell(86, 250, 18), S, sw=6)
