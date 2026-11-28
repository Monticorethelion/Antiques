from lib import *

CARD = "#efe2c4"
SKY = "#b9d1cf"
SEP = "#8a6a4a"


def postcard(d, scene, rot_deg=-6, sky=SKY, card=None, stamp=None, deckle=False):
    CARD_ = card or CARD
    d.shadow(256, 420, 200, 26)
    d.raw('<g transform="rotate(%s 256 280)">' % rot_deg)
    d.fill(rrect(66, 152, 392, 268, 6), INK, 0.25, tf="translate(6 8)")
    def ex(dd):
        dd.fill(rrect(66, 152, 392, 268), lt(CARD_, 0.2))
        dd.fill(rrect(66, 400, 392, 20), dk(CARD_, 0.08))
    if deckle:
        pts = []
        for i in range(40):
            pts.append((66 + i * 392 / 39.0, 152 + (4 if i % 2 else -2)))
        for i in range(28):
            pts.append((458 + (4 if i % 2 else -2), 152 + i * 268 / 27.0))
        for i in range(40):
            pts.append((458 - i * 392 / 39.0, 420 + (4 if i % 2 else -2)))
        for i in range(28):
            pts.append((66 + (4 if i % 2 else -2), 420 - i * 268 / 27.0))
        d.part(poly(pts), CARD_, sw=7)
    else:
        d.part(rrect(66, 152, 392, 268, 6), CARD_, extra=ex, sw=8)
    pic = rrect(86, 170, 352, 200, 3)
    def px(dd):
        dd.fill(pic, sky)
        dd.fill(rrect(86, 170, 352, 60), lt(sky, 0.35))
        scene(dd)
        # vignette / age
        dd.line(rrect(86, 170, 352, 200), 26, "#c9a86a", 0.35)
    d.part(pic, sky, extra=px, sw=5)
    # handwritten caption squiggle
    d.line(smooth([(100, 392), (120, 384), (140, 394), (164, 384), (190, 392), (214, 386), (240, 392)], closed=False), 3.5, "#6b4a6e", 0.8)
    # foxing spots
    for x, y, r in [(420, 400), (430, 188), (76, 300)][:0]:
        pass
    d.fill(ell(410, 396, 6), "#c9a86a", 0.5)
    if stamp:
        # postage stamp with a wavy cancellation, overlapping the corner
        sx, sy = 380, 128
        sp = []
        for i in range(9):
            sp.append((sx + i * 9, sy + (0 if i % 2 else 3)))
        for i in range(11):
            sp.append((sx + 72 + (0 if i % 2 else -3), sy + i * 9))
        for i in range(9):
            sp.append((sx + 72 - i * 9, sy + 90 + (0 if i % 2 else -3)))
        for i in range(11):
            sp.append((sx + (0 if i % 2 else 3), sy + 90 - i * 9))
        d.part(poly(sp), "#fbf6ea", sw=5)
        d.fill(rrect(sx + 10, sy + 10, 52, 70), stamp)
        d.fill(ell(sx + 36, sy + 40, 14, 18), lt(stamp, 0.5))
        for k in range(3):
            d.line(smooth([(sx - 40, sy + 30 + k * 14), (sx - 10, sy + 22 + k * 14), (sx + 20, sy + 34 + k * 14), (sx + 50, sy + 24 + k * 14)], closed=False), 3, INK, 0.6)
    d.fill(ell(96, 182, 4), "#c9a86a", 0.5)
    d.raw("</g>")


def hills(dd, y, col, amp=24, ph=0):
    pts = [(80, 380)] + [(80 + i * 30, y - amp * math.sin(i * 0.7 + ph)) for i in range(13)] + [(444, 380)]
    dd.fill(smooth([p + ('c',) if k in (0, len(pts) - 1) else p for k, p in enumerate(pts)]), col)


@item("postcard_falls")
def postcard_falls(d):
    def sc(dd):
        hills(dd, 230, "#8fa58a", 20)
        dd.fill(poly([(200, 380), (210, 236), (250, 220), (300, 236), (312, 380)]), "#7a6a58")
        dd.fill(rrect(232, 224, 50, 130, 6), "#eef6f6")
        for x in (240, 256, 270):
            dd.line("M%d 230 L%d 350" % (x, x), 2.5, "#9cc4cc")
        dd.fill(ell(256, 354, 80, 18), "#eef6f6")
        dd.fill(rrect(86, 350, 352, 30), "#6fa0b0")
        dd.fill(ell(140, 300, 40, 50), "#5f8a57")
        dd.fill(ell(380, 296, 46, 56), "#4f7a4a")
    postcard(d, sc, -6)


@item("postcard_hotel")
def postcard_hotel(d):
    def sc(dd):
        dd.fill(rrect(86, 340, 352, 40), "#9a8a6a")
        dd.fill(rrect(130, 230, 264, 120), "#e3c9a0")
        dd.fill(poly([(120, 232), (262, 186), (404, 232)]), "#b36450")
        dd.fill(rrect(240, 176, 44, 60), "#e3c9a0")
        dd.fill(poly([(234, 178), (262, 150), (290, 178)]), "#b36450")
        dd.line("M262 150 L262 132", 3, INK)
        dd.fill(poly([(262, 132), (282, 138), (262, 144)]), "#c46a5a")
        for r in range(3):
            for c in range(9):
                dd.fill(rrect(144 + c * 28, 248 + r * 30, 14, 18, 2), "#5a6a7a")
        dd.fill(rrect(244, 318, 36, 32, 4), "#5e3b26")
        for x in (102, 418):
            dd.fill(ell(x, 316, 22, 44), "#5f8a57")
    postcard(d, sc, 5, "#c7d8d6", card="#f7f4ee", stamp="#c8473a")


@item("postcard_riverboat")
def postcard_riverboat(d):
    def sc(dd):
        hills(dd, 250, "#9fb59a", 14, 2)
        dd.fill(rrect(86, 300, 352, 80), "#6fa0b0")
        for y in (318, 342, 362):
            dd.line("M100 %d Q140 %d 180 %d" % (y, y - 6, y), 2, "#e8f4f6", 0.8)
            dd.line("M300 %d Q340 %d 380 %d" % (y + 4, y - 2, y + 4), 2, "#e8f4f6", 0.8)
        dd.fill(poly([(150, 300), (360, 300), (340, 326), (170, 326)]), "#f3efe6")
        dd.fill(rrect(176, 262, 168, 40, 3), "#f3efe6")
        dd.fill(rrect(206, 236, 110, 28, 3), "#f3efe6")
        for x in range(186, 340, 20):
            dd.fill(rrect(x, 272, 10, 12), "#5a6a7a")
        dd.fill(rrect(150, 296, 210, 6), "#c46a5a")
        for x in (226, 290):
            dd.fill(rrect(x, 186, 12, 52), "#3b2a20")
        dd.fill(ell(236, 176, 22, 12), "#d8d0c8", 0.9)
        dd.fill(ell(270, 164, 28, 14), "#d8d0c8", 0.7)
        dd.fill(ell(364, 300, 22, 22), "#c46a5a")
        dd.line(ell(364, 300, 16), 3, "#f3efe6")
    postcard(d, sc, -4, deckle=True)


@item("postcard_mainstreet")
def postcard_mainstreet(d):
    def sc(dd):
        dd.fill(poly([(86, 380), (230, 280), (294, 280), (438, 380)]), "#b8a888")
        cols = ["#c46a5a", "#d8b878", "#8fa58a", "#c9a24a"]
        for i in range(4):
            x0 = 86 + i * 34
            dd.fill(poly([(x0, 380 - i * 22), (x0 + 34, 360 - i * 22 - 10), (x0 + 34, 200 + i * 18), (x0, 190 + i * 18)]), cols[i])
            dd.fill(poly([(438 - i * 34, 380 - i * 22), (438 - i * 34 - 34, 360 - i * 22 - 10), (438 - i * 34 - 34, 200 + i * 18), (438 - i * 34, 190 + i * 18)]), cols[(i + 2) % 4])
        dd.fill(rrect(230, 250, 64, 32), "#e3c9a0")
        dd.fill(rrect(254, 200, 16, 52), "#e3c9a0")
        dd.fill(ell(262, 214, 9), "#f3efe6")
        dd.fill(rrect(240, 330, 46, 20, 6), "#3b4a5a")
        dd.fill(ell(248, 352, 6), INK)
        dd.fill(ell(278, 352, 6), INK)
    postcard(d, sc, 4, card="#2f3a4a", stamp="#4f8a4b")


@item("postcard_mill")
def postcard_mill(d):
    def sc(dd):
        hills(dd, 240, "#8fa58a", 18, 1)
        dd.fill(rrect(86, 330, 352, 50), "#6fa0b0")
        dd.fill(rrect(190, 220, 150, 120), "#a89880")
        for r in range(4):
            for c in range(5):
                dd.fill(rrect(196 + c * 30, 224 + r * 28, 26, 24), "#b8a890" if (r + c) % 2 else "#988870")
        dd.fill(poly([(180, 224), (265, 176), (350, 224)]), "#5e3b26")
        dd.fill(rrect(250, 290, 28, 50), "#5e3b26")
        dd.fill(rrect(210, 250, 20, 24), "#3b4a5a")
        dd.fill(rrect(300, 250, 20, 24), "#3b4a5a")
        dd.fill(ell(160, 300, 52), "#6a4a30")
        dd.fill(ell(160, 300, 40), "#a89880")
        dd.fill(ell(160, 300, 14), "#6a4a30")
        for a in range(0, 360, 30):
            r = math.radians(a)
            dd.line("M160 300 L%s %s" % (f(160 + 52 * math.cos(r)), f(300 + 52 * math.sin(r))), 5, "#6a4a30")
        dd.fill(ell(400, 290, 34, 52), "#5f8a57")
    postcard(d, sc, -5, sky="#e3d2a8", card="#efe0c0", stamp="#2f6f73")


def book(d, cover, spine_dark, deco, x=146, y=86, w=220, h=340):
    """Hardback seen face-on with a little depth (page block on the right)."""
    # page block
    d.part(poly([(x + w, y + 14), (x + w + 26, y + 30), (x + w + 26, y + h + 6), (x + w, y + h)]), "#efe2c4",
           extra=lambda dd: [dd.line("M%d %d L%d %d" % (x + w + 4, y + 30 + i * 30, x + w + 24, y + 42 + i * 30), 2, "#c9b48a") for i in range(10)], sw=7)
    d.part(poly([(x + w, y), (x + w + 26, y + 16), (x + w + 26, y + 36), (x + w, y + 20)]), cover, sw=6)
    def ex(dd):
        dd.fill(rrect(x, y, 34, h), spine_dark)
        dd.fill(rrect(x + w - 16, y, 16, h), dk(cover, 0.15))
        deco(dd)
    d.part(rrect(x, y, w, h, 6), cover, extra=ex)


def title_lines(dd, x, y, w, col, n=2):
    for i in range(n):
        dd.fill(rrect(x + (i * 10), y + i * 22, w - i * 20, 9, 4), col)


@item("merriweather_vol1")
def merriweather_1(d):
    d.shadow(272, 438, 160, 22)
    C = "#2f6f73"
    def deco(dd):
        dd.fill(rrect(186, 110, 150, 290, 4), "#e9d6a8")
        dd.fill(rrect(196, 186, 130, 150), "#24303f")
        # moon + key silhouette
        dd.fill(ell(296, 216, 18), "#f0d880")
        dd.fill(ell(286, 212, 16), "#24303f")
        dd.fill(ell(236, 270, 20), "#c9a24a")
        dd.fill(ell(236, 270, 9), "#24303f")
        dd.fill(rrect(252, 266, 56, 9), "#c9a24a")
        dd.fill(rrect(290, 274, 8, 16), "#c9a24a")
        dd.fill(rrect(302, 274, 6, 12), "#c9a24a")
        title_lines(dd, 206, 130, 110, "#2f6f73")
        title_lines(dd, 226, 352, 70, "#7a5a3a", 1)
        dd.fill(ell(260, 376, 10), "#c46a5a")
    book(d, C, dk(C, 0.3), deco)


@item("merriweather_vol2")
def merriweather_2(d):
    """Lying open at the frontispiece: the clocktower plate on the right, text on the left."""
    d.shadow(256, 430, 214, 26)
    C = "#a84f42"
    # cover boards peeking out under the pages
    d.part(smooth([(52, 196, 'c'), (150, 176), (256, 196, 'c'), (362, 176), (460, 196, 'c'), (466, 396, 'c'),
                   (362, 380), (256, 404, 'c'), (150, 380), (46, 396, 'c')]), C, sw=7, mat=None)
    # page block edges (thickness) along the bottom
    for i, off in enumerate((18, 12, 6)):
        col = "#e6d5b5" if i % 2 == 0 else "#efe2c4"
        d.fill(smooth([(64, 380 - off, 'c'), (150, 364 - off), (256, 392 - off, 'c'), (362, 364 - off), (448, 380 - off, 'c'),
                       (448, 386 - off, 'c'), (362, 370 - off), (256, 398 - off, 'c'), (150, 370 - off), (64, 386 - off, 'c')]), col)
    left = smooth([(70, 172, 'c'), (160, 150), (256, 178, 'c'), (256, 376, 'c'), (160, 352), (70, 366, 'c')])
    right = smooth([(256, 178, 'c'), (352, 150), (442, 172, 'c'), (442, 366, 'c'), (352, 352), (256, 376, 'c')])
    def lpage(dd):
        dd.fill(smooth([(210, 160), (256, 178, 'c'), (256, 376, 'c'), (214, 360)]), "#e3d2b0")
        for i in range(9):
            y = 196 + i * 18
            w = 118 if i not in (3, 8) else 70
            dd.fill(rrect(98, y + (6 if i > 4 else 0) - (i * 0.6), w, 5, 2), "#8a7a6a", 0.7)
        dd.fill(ell(118, 196, 9), "#a84f42", 0.8)
    d.part(left, "#f4ead7", extra=lpage, sw=6, mat="paper")
    def rpage(dd):
        dd.fill(smooth([(256, 178, 'c'), (300, 160), (298, 362), (256, 376, 'c')]), "#e3d2b0")
        # the frontispiece plate: night sky, clocktower, moon
        dd.fill(rrect(296, 190, 116, 150, 3), "#6b4a6e")
        dd.fill(rrect(296, 300, 116, 40), "#4a3450")
        dd.fill(rrect(338, 232, 32, 108), "#24303f")
        dd.fill(poly([(332, 234), (354, 204), (376, 234)]), "#24303f")
        dd.fill(ell(354, 258, 11), "#f0d880")
        dd.line("M354 258 L354 251 M354 258 L360 260", 2.5, "#24303f")
        dd.fill(ell(390, 212, 8), "#f0d880")
        dd.fill(ell(386, 209, 7), "#6b4a6e")
        for x, y in ((310, 208), (322, 270), (398, 250), (306, 240)):
            dd.fill(ell(x, y, 2.2), "#f0d880")
        dd.line(rrect(296, 190, 116, 150, 3), 3, "#3b2a20", 0.8)
        dd.fill(rrect(318, 350, 72, 5, 2), "#8a7a6a", 0.7)
    d.part(right, "#f4ead7", extra=rpage, sw=6, mat="paper")
    # ribbon bookmark down the gutter
    d.part(poly([(250, 300), (262, 300), (270, 430), (256, 418), (244, 434)]), "#c46a5a", sw=4, mat=None)
    d.line("M256 178 L256 376", 3, "#3b2a20", 0.6)


@item("merriweather_vol3")
def merriweather_3(d):
    """Lying flat on its back, a little teacup set on the cover (the title's poisoned cuppa)."""
    d.shadow(262, 412, 196, 30)
    C = "#6b4a6e"
    A, B, Cc, D = (82, 300), (306, 238), (432, 308), (208, 376)
    T = 34
    # page block (right-front face) and spine (left-front face)
    def pages(dd):
        for i in range(1, 6):
            y = i * T / 6.0
            dd.line("M%s %s L%s %s" % (f(D[0] + 4), f(D[1] + y), f(Cc[0] - 4), f(Cc[1] + y)), 1.6, "#c9b48a")
    d.part(poly([D, Cc, (Cc[0], Cc[1] + T), (D[0], D[1] + T)]), "#efe2c4", extra=pages, sw=6, mat=None)
    def spine(dd):
        for t in (0.18, 0.82):
            x0 = A[0] + (D[0] - A[0]) * t
            y0 = A[1] + (D[1] - A[1]) * t
            dd.line("M%s %s L%s %s" % (f(x0), f(y0 + 3), f(x0), f(y0 + T - 3)), 4, "#c9a24a")
    d.part(poly([A, D, (D[0], D[1] + T), (A[0], A[1] + T)]), dk(C, 0.3), extra=spine, sw=6, mat=None)
    def cover(dd):
        # inset title panel
        q = lambda u, v: (A[0] + (B[0] - A[0]) * u + (D[0] - A[0]) * v, A[1] + (B[1] - A[1]) * u + (D[1] - A[1]) * v)
        dd.fill(poly([q(0.16, 0.14), q(0.9, 0.14), q(0.9, 0.86), q(0.16, 0.86)]), "#e9d6a8")
        dd.fill(poly([q(0.22, 0.22), q(0.84, 0.22), q(0.84, 0.78), q(0.22, 0.78)]), "#2f5f5a")
        dd.line("M%s %s L%s %s" % (f(q(0.06, 0.5)[0]), f(q(0.06, 0.5)[1]), f(q(0.06, 0.5)[0] + 2), f(q(0.06, 0.5)[1] + 1)), 1, C)
    d.part(poly([A, B, Cc, D]), C, extra=cover, sw=7, mat="leather")
    # gilt corner tips
    for p0 in (A, B, Cc, D):
        d.fill(ell(p0[0], p0[1], 7, 5), "#c9a24a")
    # saucer + teacup with a wisp of green steam
    d.part(ell(262, 312, 74, 22), "#f3efe6", sw=5, mat=None)
    d.fill(ell(262, 312, 40, 10), "#d9d2c2")
    cup = smooth([(210, 250, 'c'), (314, 250, 'c'), (306, 290), (282, 312), (242, 312), (218, 290)])
    def cupx(dd):
        dd.fill(smooth([(286, 252), (314, 252, 'c'), (306, 290), (284, 312), (272, 312), (292, 286)]), "#ddd6c8")
        dd.fill(ell(252, 282, 10), "#6b4a6e")
        dd.fill(ell(252, 282, 5), "#c9e05a")
    d.part(cup, "#f8f4ea", extra=cupx, sw=6, mat=None)
    d.line(smooth([(314, 262), (338, 258), (340, 282), (310, 292)], closed=False), 9, "#3b2a20")
    d.line(smooth([(314, 262), (336, 260), (337, 281), (310, 290)], closed=False), 4, "#f8f4ea")
    d.part(ell(262, 250, 52, 11), "#e8e0d0", sw=5, mat=None)
    d.fill(ell(262, 251, 44, 7), "#9bb84a")
    d.fill(ell(250, 249, 14, 3), "#c9e05a")
    d.line("M248 234 Q236 212 254 194 Q270 176 258 156 M276 232 Q288 210 272 194", 5, "#9bb84a", 0.85)


@item("paperback_bundle")
def paperback_bundle(d):
    d.shadow(256, 444, 190, 24)
    cols = [("#d8b04a", 408), ("#5a8a9a", 370), ("#c46a5a", 332), ("#8fa58a", 296), ("#e8d0a8", 262)]
    for i, (c, y) in enumerate(cols):
        ox = [0, 14, -10, 8, -4][i]
        def ex(dd, y=y, c=c, ox=ox):
            dd.fill(rrect(100 + ox, y, 312, 10), "#f3ead8")
            dd.fill(rrect(130 + ox, y + 16, 90, 8, 4), dk(c, 0.35))
            dd.fill(rrect(330 + ox, y + 16, 50, 8, 4), dk(c, 0.35))
        d.part(rrect(100 + ox, y, 312, 36, 4), c, extra=ex, sw=7)
    # twine
    d.line("M236 254 L232 446 M286 254 L290 446", 7, "#b89a64")
    d.line("M236 254 L232 446 M286 254 L290 446", 2, "#8a6a40")
    d.part(smooth([(260, 254), (226, 228), (218, 250), (260, 258), (302, 250), (294, 228)]), "#b89a64", sw=5)
    # price sticker
    d.part(rrect(330, 268, 60, 26, 4), "#f4ead7", sw=4)
    d.line("M340 282 L380 282", 4, "#c46a5a")
