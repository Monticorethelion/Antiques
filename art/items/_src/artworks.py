from lib import *

GILT = "#c9a24a"
GILT_D = "#8c6b26"
GILT_L = "#ecd07e"


def gilt_frame(d, x, y, w, h, t=34):
    outer = rrect(x, y, w, h, 6)
    d.part(outer, GILT, shade=[poly([(x + w, y), (x + w, y + h), (x, y + h), (x + t, y + h - t), (x + w - t, y + h - t), (x + w - t, y + t)])],
           shade_col=GILT_D, light=[poly([(x, y), (x + w, y), (x + w - t, y + t), (x + t, y + t), (x + t, y + h - t), (x, y + h)])], light_col=GILT_L,
           extra=lambda dd: [dd.line(rrect(x + 10, y + 10, w - 20, h - 20, 4), 3, GILT_D, 0.7),
                             [dd.fill(ell(x + 18 + i * (w - 36) / 11, y + 18, 4), GILT_L) for i in range(12)]])


@item("river_landscape")
def river_landscape(d):
    d.shadow(256, 444, 220, 20)
    gilt_frame(d, 34, 92, 444, 340)
    pic = rrect(70, 128, 372, 268)
    def px(dd):
        dd.fill(pic, "#e8c89a")
        dd.fill(rrect(70, 128, 372, 120), "#f0d8a8")
        dd.fill(ell(350, 190, 40), "#f8e6b8")
        dd.fill(smooth([(70, 260), (140, 210), (220, 236), (300, 196), (380, 220), (442, 200), (442, 300, 'c'), (70, 300, 'c')]), "#8a9a7a")
        dd.fill(smooth([(70, 290), (160, 260), (240, 280), (330, 256), (442, 280), (442, 330, 'c'), (70, 330, 'c')]), "#5f7a52")
        dd.fill(smooth([(200, 396, 'c'), (230, 330), (270, 300), (300, 290), (320, 300), (300, 330), (340, 396, 'c')]), "#9cc0c4")
        dd.fill(smooth([(70, 330), (180, 320), (240, 340), (200, 396, 'c'), (70, 396, 'c')]), "#4f6a44")
        dd.fill(smooth([(340, 396, 'c'), (320, 340), (380, 320), (442, 326), (442, 396, 'c')]), "#4f6a44")
        # trees
        for x, y, r in [(110, 300, 34), (150, 290, 26), (400, 296, 30)]:
            dd.fill(rrect(x - 3, y, 6, 40), "#4a3420")
            dd.fill(ell(x, y - 10, r * 0.8, r), "#3f5a3a")
        # little boat
        dd.fill(poly([(276, 340), (314, 340), (306, 350), (282, 350)]), "#5e3b26")
        dd.line("M294 340 L294 316", 2.5, "#5e3b26")
        dd.fill(poly([(294, 318), (308, 336), (294, 336)]), "#f3efe6")
        # varnish craquelure / age
        dd.fill(pic, "#a07a30", 0.12)
        dd.line(smooth([(90, 170), (130, 200), (120, 240)], closed=False), 1.5, INK, 0.3)
        dd.line(smooth([(380, 360), (410, 330), (430, 350)], closed=False), 1.5, INK, 0.3)
    d.part(pic, "#e8c89a", extra=px, sw=6)
    # brass plaque
    d.part(rrect(220, 404, 72, 18, 4), GILT_L, sw=4)


@item("oval_portrait")
def oval_portrait(d):
    d.shadow(256, 450, 140, 18)
    # velvet backing + gilt oval frame
    d.part(rrect(116, 66, 280, 370, 20), "#4a2c3e", auto=(-8, -8), shade_col="#2e1a26")
    d.part(ell(256, 250, 118, 156), GILT, auto=(-8, -8), shade_col=GILT_D, light=[ell(200, 170, 30, 50)], light_col=GILT_L)
    pic = ell(256, 250, 94, 130)
    def px(dd):
        dd.fill(pic, "#7a8a8a")
        dd.fill(ell(230, 210, 80, 100), "#a0b0aa", 0.6)
        # shoulders/dress
        dd.fill(smooth([(160, 400), (180, 330), (226, 310), (286, 310), (332, 330), (352, 400)]), "#2f3a5a")
        dd.fill(smooth([(234, 314), (256, 340), (278, 314)]), "#f3efe6")
        # neck & face
        dd.fill(rrect(242, 270, 28, 44, 10), "#e6c0a0")
        dd.fill(ell(256, 236, 40, 50), "#eccaa8")
        dd.fill(ell(270, 250, 22, 30), "#e0b090", 0.5)
        # hair (centre parted, ringlets)
        dd.fill(smooth([(212, 230), (216, 190), (256, 178), (296, 190), (300, 230), (290, 214), (256, 196), (222, 214)]), "#5a3a26")
        for sx in (-1, 1):
            for k in range(3):
                dd.fill(ell(256 + sx * 46, 236 + k * 16, 10, 9), "#5a3a26")
        dd.fill(ell(242, 236, 4, 3), INK)
        dd.fill(ell(270, 236, 4, 3), INK)
        dd.line("M248 262 Q256 266 264 262", 3, "#a05a4a")
        # cameo at collar
        dd.fill(ell(256, 330, 8, 10), "#d9b356")
    d.part(pic, "#7a8a8a", extra=px, sw=6)
    # ribbon hanger
    d.part(smooth([(256, 70), (226, 40), (216, 64), (256, 76), (296, 64), (286, 40)]), "#a84f42", sw=6)


@item("bronze_heron")
def bronze_heron(d):
    BR = "#8a6a3a"
    BRD = "#5a4220"
    BRL = "#c09a5a"
    VG = "#5f9a86"
    d.shadow(256, 452, 150, 22)
    # marble plinth
    d.part(rrect(150, 404, 212, 46, 6), "#e6e0d4", shade=[rrect(150, 432, 212, 20)], shade_col="#c4bcae",
           extra=lambda dd: dd.line(smooth([(170, 414), (220, 430), (260, 418), (330, 440)], closed=False), 2.5, "#9a9488", 0.7))
    # reeds
    for x, h in [(186, 150), (204, 200), (322, 170)]:
        d.line("M%d 404 Q%d %d %d %d" % (x, x - 6, 404 - h / 2, x + 4, 404 - h), 8)
        d.line("M%d 404 Q%d %d %d %d" % (x, x - 6, 404 - h / 2, x + 4, 404 - h), 3.5, BRL)
        d.part(ell(x + 4, 404 - h + 6, 7, 20), BRD, sw=5)
    # legs
    d.line("M258 330 L250 404 M276 330 L290 404", 9)
    d.line("M258 330 L250 404 M276 330 L290 404", 4, BR)
    # body
    body = smooth([(196, 300), (240, 262), (300, 262), (330, 290), (318, 330), (270, 344), (200, 326), (156, 336, 'c')])
    d.part(body, BR, auto=(-8, -8), shade_col=BRD, light=[ell(250, 280, 40, 10)], light_col=BRL,
           extra=lambda dd: [dd.fill(ell(230, 320, 26, 8), VG, 0.7), dd.line(smooth([(220, 296), (270, 290), (310, 306)], closed=False), 3, BRD, 0.7)])
    # neck S-curve + head
    neck = smooth([(292, 270), (286, 220), (306, 180), (296, 140), (308, 112), (330, 110), (330, 130), (318, 146), (326, 186), (310, 226), (312, 276)])
    d.part(neck, BR, auto=(-5, 0), shade_col=BRD, light=[ell(300, 200, 4, 30)], light_col=BRL)
    d.part(poly([(326, 112), (396, 126), (328, 128)]), BRD, sw=6)
    d.fill(ell(316, 118, 3.5), INK)
    d.line("M304 112 Q284 104 276 116", 4, BRD)


@item("needlework_sampler")
def sampler(d):
    d.shadow(256, 446, 200, 18)
    # simple wooden frame
    d.part(rrect(70, 60, 372, 380, 4), "#5e3b26", auto=(-6, -6), shade_col="#3e2614")
    LIN = "#ead9b4"
    def px(dd):
        dd.fill(rrect(96, 86, 320, 328), LIN)
        # linen weave
        dd.line(" ".join("M%d 86 L%d 414" % (96 + i, 96 + i) for i in range(0, 330, 8)), 1, "#c9b48a", 0.4)
        cols = ["#a8344a", "#2f6f73", "#4f6a44", "#6b4a6e"]
        # "alphabet" rows rendered as abstract cross-stitch glyph blocks (no actual text)
        for r in range(4):
            segs = []
            for c in range(13):
                x = 116 + c * 22
                y = 104 + r * 30
                col = cols[r]
                pattern = (c * 7 + r * 3) % 5
                for px_, py_ in [(0, 0), (6, 0), (12, 0), (0, 6), (12, 6), (0, 12), (6, 12), (12, 12)][: 4 + pattern]:
                    segs.append("M%d %d l5 5 M%d %d l-5 5" % (x + px_, y + py_, x + px_ + 5, y + py_))
            dd.line(" ".join(segs), 1.8, cols[r])
        # border of little zigzag
        dd.line(" ".join("M%s 230 l6 -6 l6 6" % f(104 + i * 12.5) for i in range(25)), 3, "#a8344a")
        # house + trees + birds
        dd.fill(rrect(206, 300, 100, 80), "#a8344a")
        dd.fill(poly([(196, 302), (256, 256), (316, 302)]), "#5e3b26")
        dd.fill(rrect(244, 340, 22, 40), "#2f3a5a")
        for x in (218, 280):
            dd.fill(rrect(x, 316, 16, 16), "#e8b84a")
        for x in (140, 372):
            dd.fill(rrect(x - 4, 340, 8, 40), "#5e3b26")
            dd.fill(ell(x, 320, 26, 32), "#4f6a44")
            for k in range(4):
                dd.fill(ell(x - 12 + (k % 2) * 22, 306 + k * 10, 4), "#a8344a")
        dd.fill(rrect(110, 380, 292, 6), "#4f6a44")
        for x, y in [(170, 260), (336, 266)]:
            dd.fill(smooth([(x - 12, y), (x, y - 6), (x + 14, y - 2), (x, y + 6)]), "#2f6f73")
        # stain (foxing)
        dd.fill(ell(370, 140, 30, 22), "#b08a4a", 0.25)
    d.part(rrect(96, 86, 320, 328), LIN, extra=px, sw=6)


@item("paint_by_number")
def paint_by_number(d):
    d.shadow(256, 446, 210, 18)
    d.part(rrect(54, 96, 404, 330, 4), "#e6d5b5", auto=(-5, -5), shade_col="#b8a888")
    pic = rrect(74, 116, 364, 290)
    def px(dd):
        dd.fill(pic, "#f0e2a8")
        dd.fill(rrect(74, 116, 364, 130), "#f5b07a")
        dd.fill(ell(170, 200, 40), "#f8d870")
        dd.fill(smooth([(74, 260, 'c'), (180, 230), (300, 250), (438, 230, 'c'), (438, 280, 'c'), (74, 280, 'c')]), "#6a4a7a")
        dd.fill(rrect(74, 280, 364, 126), "#4a8aa8")
        for y in (300, 330, 360, 390):
            dd.line("M90 %d L200 %d M240 %d L420 %d" % (y, y, y + 6, y + 6), 3, "#6fb0c8")
        dd.fill(smooth([(74, 406, 'c'), (90, 320), (120, 300), (140, 330), (150, 406, 'c')]), "#3f6a3a")
        # flat ducks with numbered-region look (hard edged)
        for x, y, s in [(250, 330, 1.0), (330, 360, 0.8)]:
            dd.fill(ell(x, y, 40 * s, 16 * s), "#6a4a30")
            dd.fill(ell(x + 30 * s, y - 20 * s, 14 * s, 13 * s), "#2f7a4a")
            dd.fill(poly([(x + 42 * s, y - 20 * s), (x + 58 * s, y - 16 * s), (x + 42 * s, y - 13 * s)]), "#e8b84a")
            dd.fill(rrect(x + 16 * s, y - 10 * s, 18 * s, 5 * s), "#f3efe6")
        # unpainted region with faint number-outline
        dd.fill(ell(380, 180, 30, 14), "#f3efe6")
        dd.line(ell(380, 180, 30, 14), 1.5, "#8a8a8a")
        dd.fill(ell(380, 180, 3), "#8a8a8a")
    d.part(pic, "#f0e2a8", extra=px, sw=6)
