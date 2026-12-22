from lib import *

EN = "#f1ead8"     # cream enamel
EN_D = "#cfc4a8"
RED = "#c8473a"
RED_D = "#93302a"
YEL = "#e8b84a"


def meadowlark(dd, x, y, s=1.0):
    dd.fill(smooth([(x - 22 * s, y + 6 * s), (x - 4 * s, y - 12 * s), (x + 18 * s, y - 10 * s), (x + 28 * s, y - 2 * s),
                    (x + 44 * s, y - 6 * s, 'c'), (x + 26 * s, y + 10 * s), (x, y + 14 * s)]), "#8a6a3a")
    dd.fill(smooth([(x - 14 * s, y + 4 * s), (x + 4 * s, y - 2 * s), (x + 10 * s, y + 10 * s), (x - 6 * s, y + 12 * s)]), YEL)
    dd.fill(poly([(x - 9 * s, y + 3 * s), (x - 4 * s, y + 10 * s), (x - 12 * s, y + 9 * s)]), INK)
    dd.fill(poly([(x - 22 * s, y + 2 * s), (x - 34 * s, y + 4 * s), (x - 22 * s, y + 8 * s)]), INK)
    dd.fill(ell(x - 12 * s, y - 1 * s, 2.5 * s), INK)


def canister(d, top, w, icon, band=RED, lid="flat", foot=None):
    """One of the nesting four: same red lid and black knob, big to small; the foot band and the label's
    lettering colour tell them apart."""
    bd = dk(foot or band, 0.3)
    foot = foot or band
    bot = 446
    x0 = 256 - w / 2
    d.shadow(256, 452, w * 0.68, 22)
    def ex(dd):
        dd.fill(rrect(x0, top + 40, w, 16), band)
        dd.fill(rrect(x0, bot - 26, w, 12), foot)
        lw, lh = w * 0.62, min(150, (bot - top) * 0.46)
        ly = top + 70 + ((bot - top - 110) - lh) * 0.5
        dd.fill(rrect(256 - lw / 2, ly, lw, lh, 14), YEL)
        dd.line(rrect(256 - lw / 2 + 8, ly + 8, lw - 16, lh - 16, 10), 3, bd)
        meadowlark(dd, 256, ly + lh * 0.36, lw / 110)
        icon(dd, 256, ly + lh * 0.74, lw / 120, bd)
        # chip in enamel
        dd.fill(ell(x0 + w * 0.9, bot - 60, 10, 7), "#3b3b44")
        dd.fill(ell(x0 + w * 0.9, bot - 60, 5, 3.5), "#6a6a74")
    d.part(rrect(x0, top + 30, w, bot - top - 30, 12), EN, extra=ex, shade=[rrect(256 + w * 0.26, top, w, 500)], light=[rrect(x0 + 14, top + 66, 12, bot - top - 120, 6)], shade_col=EN_D)
    if lid == "flat":
        d.part(rrect(x0 - 8, top + 12, w + 16, 32, 10), band, auto=(0, 6), shade_col=dk(band, 0.3))
        d.part(smooth([(236, top + 14, 'c'), (240, top - 10), (272, top - 10), (276, top + 14, 'c')]), "#2d2d33")
    elif lid == "knob":
        d.part(rrect(x0 - 8, top + 12, w + 16, 32, 10), band, auto=(0, 6), shade_col=bd)
        d.part(rrect(250, top - 14, 12, 28, 4), "#8a5a3b", sw=6)
        d.part(ell(256, top - 26, 22, 18), "#a8754f", auto=(-4, -3), shade_col="#6e4529")
    else:
        d.part(smooth([(x0 - 8, top + 44, 'c'), (x0 - 4, top + 20), (256, top - 26), (x0 + w + 4, top + 20), (x0 + w + 8, top + 44, 'c')]), band, auto=(-8, -4), shade_col=bd, light=[ell(220, top + 6, 26, 8)])
        d.part(ell(256, top - 34, 16, 13), "#c9a24a", sw=7)


def wheat(dd, x, y, s, C=RED_D):
    for k in (-1, 0, 1):
        dd.line("M%s %s L%s %s" % (f(x), f(y + 20 * s), f(x + k * 14 * s), f(y - 14 * s)), 3 * s, C)
        for j in range(3):
            dd.fill(ell(x + k * (10 - j * 3) * s, y - (8 - j * 8) * s, 3.5 * s, 6 * s), C)


def cubes(dd, x, y, s, C=RED_D):
    for ox, oy in [(-14, 4), (6, 4), (-4, -12)]:
        dd.fill(rrect(x + ox * s - 8 * s, y + oy * s - 8 * s, 16 * s, 16 * s, 3), C)


def bean(dd, x, y, s, C=RED_D):
    for ox in (-12, 12):
        dd.fill(ell(x + ox * s, y, 10 * s, 14 * s), C)
        dd.line("M%s %s Q%s %s %s %s" % (f(x + ox * s), f(y - 12 * s), f(x + ox * s + 6 * s), f(y), f(x + ox * s), f(y + 12 * s)), 2.5 * s, YEL)


def leaf(dd, x, y, s, C=RED_D):
    dd.fill(smooth([(x - 22 * s, y + 10 * s), (x - 6 * s, y - 14 * s), (x + 22 * s, y - 16 * s), (x + 6 * s, y + 10 * s)]), C)
    dd.line("M%s %s L%s %s" % (f(x - 20 * s), f(y + 10 * s), f(x + 14 * s), f(y - 10 * s)), 2.5 * s, YEL)


@item("meadowlark_flour")
def m_flour(d):
    canister(d, 80, 236, wheat, foot="#a8642e")


@item("meadowlark_sugar")
def m_sugar(d):
    canister(d, 136, 212, cubes, foot="#2f6f73")


@item("meadowlark_coffee")
def m_coffee(d):
    canister(d, 188, 188, bean, foot="#6b4a2a")


@item("meadowlark_tea")
def m_tea(d):
    canister(d, 236, 164, leaf, foot="#4f7a4a")


@item("cast_iron_skillet")
def skillet(d):
    I = "#3d3a3a"
    ID = "#262424"
    IL = "#5c5856"
    d.shadow(240, 420, 210, 30)
    # handle
    hd = smooth([(340, 300), (470, 248), (490, 262), (480, 282), (356, 336)])
    d.part(hd, I, light=[poly([(350, 304), (472, 254), (476, 262), (354, 312)])], light_col=IL)
    d.fill(ell(468, 264, 7, 6), "#e6d5b5")
    # pan
    d.part(ell(210, 330, 172, 92), ID)
    def ex(dd):
        dd.fill(ell(210, 322, 146, 72), "#2e2b2b")
        dd.fill(ell(196, 314, 100, 44), IL, 0.35)
        # rust patches
        dd.fill(ell(260, 344, 30, 12), "#9a5a32", 0.8)
        dd.fill(ell(150, 300, 16, 8), "#9a5a32", 0.6)
    d.part(ell(210, 318, 172, 88), I, extra=ex)
    d.part(smooth([(52, 300, 'c'), (36, 288), (38, 270), (60, 278)]), I, sw=7)
