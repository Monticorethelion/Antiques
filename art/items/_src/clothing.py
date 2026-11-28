from lib import *


@item("felt_fedora")
def fedora(d):
    F = "#6a5a48"
    FD = "#4a3e32"
    FL = "#8c7a64"
    d.shadow(256, 420, 210, 28)
    d.part(ell(256, 360, 206, 58), FD)
    d.part(ell(256, 350, 204, 54), F, light=[ell(180, 330, 80, 14)], light_col=FL)
    crown = smooth([(138, 350, 'c'), (146, 250), (176, 176), (216, 164), (256, 186), (296, 164), (336, 176), (366, 250), (374, 350, 'c')])
    def ex(dd):
        dd.fill(smooth([(236, 186), (256, 200), (276, 186), (270, 250), (256, 270), (242, 250)]), FD, 0.7)
        dd.fill(rrect(130, 296, 260, 54), "#3a3030")
        dd.fill(rrect(130, 300, 260, 6), "#6a5a5a")
        dd.fill(smooth([(320, 300), (346, 290), (356, 318), (346, 348), (322, 340)]), "#2a2222")
        # small feather
        dd.fill(smooth([(330, 296), (360, 240), (372, 236), (350, 290)]), "#c46a5a")
        dd.line("M336 300 L366 238", 2, INK)
    d.part(crown, F, extra=ex, shade=[ell(380, 300, 90, 160)], shade_col=FD, light=[ell(190, 240, 18, 50)], light_col=FL)
    d.line(smooth([(52, 352), (100, 380), (256, 404), (412, 380), (460, 352)], closed=False), 6, FD)


@item("beaded_evening_bag")
def beaded_bag(d):
    B = "#3e4a6a"
    d.shadow(256, 446, 160, 22)
    # chain handle
    d.line(smooth([(150, 180), (170, 70), (256, 46), (342, 70), (362, 180)], closed=False), 12)
    d.line(smooth([(150, 180), (170, 70), (256, 46), (342, 70), (362, 180)], closed=False), 5, "#d9b356")
    body = smooth([(130, 196, 'c'), (382, 196, 'c'), (396, 300), (360, 400), (256, 440), (152, 400), (116, 300)])
    def ex(dd):
        for r in range(16):
            for c in range(18):
                x = 124 + c * 15 + (7 if r % 2 else 0)
                y = 206 + r * 15
                col = "#5a6a92" if (r + c) % 3 else "#8a9ac0"
                if (c - 9) ** 2 + (r - 7) ** 2 * 1.6 < 22:
                    col = "#d9b356" if (r + c) % 2 else "#c46a5a"
                dd.fill(ell(x, y, 5), col)
        # fringe
        for i in range(22):
            x = 150 + i * 10
            yb = 400 + 40 * math.sin(math.pi * i / 21)
            dd.line("M%s %s L%s %s" % (f(x), f(yb - 20), f(x), f(yb + 10)), 3, "#d9b356")
        dd.fill(ell(300, 380, 60, 60), "#000000", 0.18)
    d.part(body, B, extra=ex)
    # gilt frame clasp
    d.part(smooth([(120, 206, 'c'), (124, 178), (256, 166), (388, 178), (392, 206, 'c')]), "#d9b356", auto=(0, 5), shade_col="#a07e2e",
           extra=lambda dd: [dd.fill(ell(140 + i * 29, 190, 4), "#f4dc90") for i in range(9)])
    for sx in (-1, 1):
        d.part(ell(256 + sx * 14, 160, 12), "#d9b356", sw=6)


@item("western_boots")
def western_boots(d):
    L = "#9a5a32"
    LD = "#6e3e20"
    LL = "#c07a4a"
    d.shadow(256, 450, 210, 22)
    for k, ox in enumerate((60, -60)):
        x = 256 + ox
        shade = 0.0 if k == 0 else 0.12
        col = dk(L, shade)
        boot = smooth([(x - 60, 70, 'c'), (x + 40, 70, 'c'), (x + 36, 300), (x + 70, 360), (x + 140, 392), (x + 146, 420, 'c'),
                       (x + 140, 440, 'c'), (x - 40, 440, 'c'), (x - 62, 420), (x - 70, 300)])
        def ex(dd, x=x):
            # stitched pattern
            dd.line(smooth([(x - 40, 110), (x - 20, 160), (x - 40, 210), (x - 10, 250), (x - 30, 290)], closed=False), 4, "#f0d8a0", 0.9)
            dd.line(smooth([(x + 10, 110), (x - 6, 170), (x + 14, 220), (x - 6, 270)], closed=False), 4, "#f0d8a0", 0.9)
            dd.fill(ell(x - 14, 190, 16, 22), "#c8473a", 0.8)
            dd.fill(rrect(x - 70, 420, 230, 24), LD)
            dd.fill(poly([(x - 66, 400), (x - 30, 400), (x - 26, 444), (x - 70, 444)]), "#3a2418")
            dd.fill(smooth([(x + 40, 360), (x + 100, 372), (x + 140, 400), (x + 60, 396)]), LL, 0.6)
        d.part(boot, col, extra=ex, shade=[rrect(x + 10, 60, 40, 260)], shade_col=LD, light=[rrect(x - 56, 90, 10, 200, 5)], light_col=LL)
        # pull tabs
        d.part(smooth([(x - 50, 74), (x - 44, 44), (x - 30, 44), (x - 30, 74)]), LD, sw=6)
        d.line("M%d 80 L%d 80" % (x - 60, x + 40), 6)


@item("cloche_hat")
def cloche(d):
    C = "#b05a6a"
    CD = "#82404e"
    CL = "#d68a96"
    d.shadow(256, 430, 190, 24)
    hat = smooth([(76, 380), (90, 300), (120, 200), (180, 130), (256, 110), (332, 130), (392, 200), (422, 300), (436, 380),
                  (420, 410), (256, 396), (92, 410)])
    def ex(dd):
        dd.fill(smooth([(76, 360), (256, 330), (436, 360), (436, 420), (76, 420)]), CD)
        dd.fill(rrect(80, 296, 360, 40), "#3a2a3a")
        dd.fill(rrect(80, 300, 360, 5), "#5a4a5a")
        dd.line(smooth([(120, 230), (190, 160), (256, 146)], closed=False), 4, CL, 0.7)
    d.part(hat, C, extra=ex, shade=[ell(400, 280, 70, 140)], shade_col=CD, light=[ell(170, 200, 30, 50)], light_col=CL)
    # ribbon flower
    for i in range(6):
        a = math.radians(i * 60)
        d.part(ell(330 + 22 * math.cos(a), 314 + 20 * math.sin(a), 18, 14), "#e8c0a0", sw=5)
    d.part(ell(330, 314, 12), "#d9b356", sw=5)
