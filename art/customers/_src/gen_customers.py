"""Generate the booth customers' portraits: art/customers/<id>/<expr>.svg (600x900).

Run:  python3 art/customers/_src/gen_customers.py [ids...]

Customers share the cast's head/face/expression/pose system (art/characters/_src, read-only import)
so they stand on the VN stage with the same framing, line weight and golden-hour lighting as the
main cast. Everything that makes a customer *them* (hair, outfit, glasses, hats, props, palette and
face shape) is defined here.
"""
import math
import sys as _sys
_sys.dont_write_bytecode = True
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
CAST_SRC = os.path.normpath(os.path.join(HERE, "..", "..", "characters", "_src"))
sys.path.insert(0, CAST_SRC)

from svglib import smooth, poly, INK, f  # noqa: E402
import face as F  # noqa: E402
import gen as G  # noqa: E402

OUT = os.path.normpath(os.path.join(HERE, ".."))

# ============================================================================ shared garment helpers
L_PANEL = [(238, 498), (188, 522), (134, 548), (100, 590), (88, 646), (90, 770), (102, 900, 'c'),
           (296, 900, 'c'), (280, 760), (262, 640), (250, 560, 'c')]
R_PANEL = [(366, 502, 'c'), (354, 580), (346, 700), (340, 800), (340, 900, 'c'), (510, 900, 'c'),
           (518, 770), (520, 650), (506, 594), (466, 556), (414, 528)]
CLOSED = [(244, 500), (186, 522), (124, 548), (86, 592), (74, 650), (76, 770), (88, 900, 'c'),
          (524, 900, 'c'), (532, 770), (534, 652), (516, 592), (476, 556), (420, 528), (356, 504)]


def panels(d, c, rim="#ffd8a8", left=L_PANEL, right=R_PANEL):
    """Open-front outer garment (cardigan / jacket / blazer): two shaded panels."""
    d.shaded(smooth(left), c[0], [(smooth([(70, 560), (136, 570), (170, 700), (176, 900), (70, 900)]), c[1]),
                                  (smooth([(132, 552), (196, 528), (156, 590)]), c[3], 0.8)])
    d.shaded(smooth(right), c[0], [(smooth([(466, 610), (520, 640), (520, 900), (474, 900)]), c[1]),
                                   (smooth([(404, 536), (466, 556), (504, 602), (466, 598)]), c[3])],
             rim=(rim, 0.5, -6, 3, 8))
    d.line("M140 604C150 690 160 790 174 900", 3)
    d.line("M478 606C472 690 468 790 462 900", 3)


def closed_top(d, c, rim="#ffd8a8"):
    """Closed garment (sweater / dress / shirt) over the whole torso."""
    d.shaded(smooth(CLOSED), c[0], [
        (smooth([(60, 560), (130, 560), (160, 700), (170, 900), (60, 900)]), c[1]),
        (smooth([(470, 610), (530, 640), (540, 900), (480, 900)]), c[1]),
        (smooth([(410, 540), (480, 562), (520, 610), (470, 600)]), c[3]),
    ], rim=(rim, 0.55, -6, 3, 8))
    d.line("M132 610C140 700 150 800 160 900", 3)
    d.line("M486 612C482 700 478 800 470 900", 3)


def inner_v(d, c):
    d.path(poly([(236, 496), (370, 500), (350, 900), (270, 900)]), c[0])
    d.path("M300 560L356 560L350 900L300 900Z", c[1], op=0.7)


def crew(d, col, y=0):
    d.path("M246 %dC272 %d 332 %d 362 %d" % (500 + y, 534 + y, 538 + y, 504 + y), "none", INK, 3)
    if col:
        d.path("M246 %dC272 %d 332 %d 362 %dL366 %dC334 %d 270 %d 242 %dZ" % (
            500 + y, 534 + y, 538 + y, 504 + y, 516 + y, 552 + y, 548 + y, 512 + y), col, INK, 2.6)


def shirt_collar(d, c):
    d.shaded(smooth([(238, 496, 'c'), (220, 540), (236, 584, 'c'), (262, 560), (256, 520, 'c')]), c[0],
             [("M218 550L262 550L240 590Z", c[1])], sw=3)
    d.shaded(smooth([(366, 500, 'c'), (390, 540), (380, 584, 'c'), (356, 560), (358, 520, 'c')]), c[2] if len(c) > 2 else c[0], [], sw=3)


def buttons(d, xs_ys, col="#f4ead7", r=5):
    for (x, y) in xs_ys:
        d.circle(x, y, r, col, INK, 1.8)


def folds(d, lines, op=0.42):
    for s in lines:
        d.line(s, 2.2, op=op)


def round_glasses(d, frame, expr, lens="#eaf4f4", rx=(31, 24), ry=(28, 27), thick=4.0, cat_y=0):
    dy = {"surprised": -4, "laugh": -2}.get(expr, 0) + cat_y
    n = (268, 354 + dy)
    fa = (354, 352 + dy)
    d.ellipse(n[0], n[1], rx[0], ry[0], lens, op=0.16)
    d.ellipse(fa[0], fa[1], rx[1], ry[1], lens, op=0.16)
    for (c, a, b) in ((n, rx[0], ry[0]), (fa, rx[1], ry[1])):
        d.ellipse(c[0], c[1], a, b, "none", INK, thick + 3.2)
        d.ellipse(c[0], c[1], a, b, "none", frame, thick)
    d.line("M%d %sC%d %s %d %s %d %s" % (n[0] + rx[0], n[1] - 4, 312, n[1] - 12, 322, fa[1] - 12, fa[0] - rx[1], fa[1] - 4), 4)
    d.line("M%d %sL%d %s" % (n[0] - rx[0], n[1] - 8, 204, n[1] - 2), 3.6)
    d.line("M%d %sL%d %s" % (n[0] - 18, n[1] + 14, n[0] - 6, n[1] + 2), 3, col="#ffffff", op=0.85)
    d.line("M%d %sL%d %s" % (fa[0] + 6, fa[1] + 14, fa[0] + 14, fa[1] + 4), 2.6, col="#ffffff", op=0.8)


def rect_glasses(d, frame, expr):
    dy = {"surprised": -4, "laugh": -2}.get(expr, 0)
    near = smooth([(232, 334 + dy, 'c'), (300, 332 + dy, 'c'), (302, 372 + dy, 'c'), (238, 376 + dy, 'c')])
    far = smooth([(326, 334 + dy, 'c'), (382, 330 + dy, 'c'), (380, 368 + dy, 'c'), (330, 372 + dy, 'c')])
    for lz in (near, far):
        d.path(lz, "#eef2f6", op=0.14)
        d.path(lz, "none", INK, 8)
        d.path(lz, "none", frame, 4.6)
    d.line("M302 %dC310 %d 318 %d 326 %d" % (344 + dy, 338 + dy, 338 + dy, 344 + dy), 4.4)
    d.line("M232 %dL202 %d" % (340 + dy, 348 + dy), 4)
    d.line("M244 %dL256 %d" % (368 + dy, 356 + dy), 3, col="#ffffff", op=0.85)
    d.line("M364 %dL374 %d" % (364 + dy, 354 + dy), 2.6, col="#ffffff", op=0.8)


def hoop(d, col="#d9b24f", r=17):
    d.path("M214 392C%d %d %d %d 214 %dC%d %d %d %d 220 398" % (214 - r, 396, 214 - r, 392 + 2 * r, 392 + 2 * r, 214 + r, 392 + 2 * r, 214 + r, 404), "none", INK, 6)
    d.path("M214 392C%d %d %d %d 214 %dC%d %d %d %d 220 398" % (214 - r, 396, 214 - r, 392 + 2 * r, 392 + 2 * r, 214 + r, 392 + 2 * r, 214 + r, 404), "none", col, 3.2)


def stud(d, col="#d9b24f"):
    d.circle(214, 394, 5.5, col, INK, 2)
    d.circle(212.5, 392.5, 1.8, "#fff2c0")


def mustache(d, ex, g, big=1.0):
    lift = {"smile": -4, "laugh": -7, "worried": 3, "annoyed": 2, "surprised": -5, "thinking": 0}.get(ex["mouth"], 0)
    k = big

    def P(x, y):
        return (330 + (x - 330) * k, 404 + (y - 404) * k)
    pts = [P(330, 400), P(358, 398), P(386, 408), P(398, 430 + lift), P(392, 446 + lift), P(374, 436 + lift),
           P(348, 428), P(322, 430), P(294, 440 + lift), P(276, 452 + lift), P(270, 436 + lift), P(286, 414)]
    m = smooth(pts)
    d.shaded(m, g[0], [(smooth([(260, 432), (330, 426), (404, 432), (404, 470), (260, 470)]), g[1])], sw=3.2)
    for s in ["M300 420L292 436", "M316 414L310 430", "M350 414L356 430", "M370 418L378 434"]:
        d.line(s, 1.6, op=0.4)


def short_beard(d, C, ex, b):
    """Close-trimmed beard: a thin band along the jaw + chin, mouth open."""
    outer = [(214, 340, 'c'), (218, 384), (232, 430), (262, 466), (304, 484), (346, 480), (376, 458),
             (392, 420), (396, 380, 'c')]
    inner = [(388, 384, 'c'), (380, 416), (364, 440), (330, 454), (300, 448), (276, 432), (254, 408),
             (238, 376), (228, 340, 'c')]
    d.shaded(smooth(outer + inner), b[0], [(smooth([(200, 380), (250, 420), (300, 480), (230, 470)]), b[1])],
             sw=3, rim=("#ffd8b0", 0.35, -4, 2, 5))
    m = smooth([(318, 406), (342, 400), (370, 404), (384, 416), (370, 420), (344, 416), (322, 420), (300, 424),
                (290, 422), (294, 410)])
    d.shaded(m, b[0], [], sw=2.6)
    for (x, y) in [(232, 400), (250, 430), (276, 456), (306, 470), (338, 468), (366, 450), (384, 420)]:
        d.line("M%d %dl3 6" % (x, y), 1.5, col=b[2], op=0.7)


# ============================================================================ hair
def hair_swept(d, C, h, part_x=300, side_to=420, sheen=True):
    """Hair pulled back off the face (for buns / ponytails): skull cap + hairline."""
    pts = [(198, 332, 'c'), (190, 278), (208, 222), (254, 186), (318, 172), (374, 186), (408, 222), (420, 274),
           (414, 318), (404, side_to - 80, 'c'), (396, 300), (384, 274), (362, 254), (330, 240), (300, 236),
           (268, 242), (240, 262), (222, 292), (214, 330, 'c')]
    d.shaded(smooth(pts), h[0], [
        (smooth([(186, 290), (226, 270), (230, 340), (186, 344)]), h[1]),
        (smooth([(388, 280), (424, 280), (420, 340), (396, 340)]), h[1]),
        (smooth([(232, 214), (280, 190), (340, 186), (380, 204), (330, 204), (270, 214), (240, 236)]), h[3]),
    ], rim=("#ffe2b8", 0.55, -6, 3, 8))
    for s in ["M232 300C240 250 270 220 320 204", "M260 248C290 222 330 210 372 210", "M372 240C392 220 400 210 404 230",
              "M222 280C228 240 252 210 290 196"]:
        d.line(s, 2.0, op=0.45)


def mabel_back(d, C):
    h = MABEL_H
    d.shaded(smooth([(196, 262), (224, 206), (286, 176), (352, 180), (400, 214), (414, 270), (408, 330), (240, 330), (194, 330)]), h[1])
    bun = smooth([(232, 160), (254, 128), (296, 116), (338, 128), (356, 160), (346, 194), (300, 206), (250, 196)])
    d.shaded(bun, h[0], [(smooth([(230, 170), (300, 186), (360, 170), (350, 210), (240, 210)]), h[1]),
                         (smooth([(262, 134), (300, 124), (330, 134), (300, 144)]), h[3])], rim=("#fff6dc", 0.6, -5, 3, 6))
    for s in ["M252 172C270 140 320 130 344 160", "M262 186C286 160 324 158 340 180", "M244 150C264 132 290 126 312 130"]:
        d.line(s, 2.0, op=0.5)
    # hairpin
    d.line("M318 126L350 112", 3.2)
    d.circle(352, 111, 4, "#c9a24a", INK, 1.6)


def mabel_front(d, C):
    hair_swept(d, C, MABEL_H)
    # soft wave escaping at the temple
    d.path("M214 318C206 336 210 356 222 362", "none", INK, 5)
    d.path("M214 318C206 336 210 356 222 362", "none", MABEL_H[0], 2.6)


MABEL_H = ("#d9d4cc", "#aba59e", "#8a847d", "#f6f2ea")


def mabel_body(d, C):
    cd = ("#c46a5a", "#a14f43", "#7f3b33", "#df8b78")
    bl = ("#f4ead7", "#ddcbab")
    inner_v(d, bl)
    panels(d, cd, rim="#ffd2b0")
    # cardigan ribbed plackets + buttons
    d.path(smooth([(250, 506, 'c'), (262, 600), (276, 720), (290, 900, 'c'), (270, 900, 'c'), (258, 740), (244, 620), (236, 512, 'c')], False) + "Z", cd[1], INK, 3)
    d.path(smooth([(362, 506, 'c'), (352, 600), (346, 720), (342, 900, 'c'), (362, 900, 'c'), (366, 740), (372, 620), (378, 512, 'c')], False) + "Z", cd[2], INK, 3)
    buttons(d, [(354, 640), (350, 720), (348, 800)], "#f4ead7", 6)
    # blouse collar (scalloped) + pearls
    d.shaded(smooth([(246, 496), (234, 526), (250, 552), (282, 552), (300, 532), (300, 512)]), bl[0], [("M236 530L300 540L290 560L240 560Z", bl[1])], sw=3)
    d.shaded(smooth([(304, 512), (306, 534), (330, 552), (362, 546), (370, 520), (358, 500)]), bl[0], [], sw=3)
    for i in range(15):
        t = i / 14.0
        x = 256 + t * 100
        y = 560 + math.sin(t * math.pi) * 46
        d.circle(x, y, 6.2, "#fbf6ec", INK, 1.6)
        d.circle(x - 1.6, y - 1.8, 1.6, "#ffffff")
    folds(d, ["M112 700C124 712 136 716 150 712", "M476 720C488 726 500 726 512 720", "M200 640C214 660 220 700 214 740"])
    # embroidered flower on the cardigan
    for i in range(5):
        a = math.radians(i * 72)
        d.circle(440 + math.cos(a) * 9, 690 + math.sin(a) * 9, 6, "#f4ead7", INK, 1.4)
    d.circle(440, 690, 5, "#c9a24a", INK, 1.4)


MABEL = dict(
    dy=24, skin=("#f2d0b5", "#d9a989", "#fde6d2"), iris="#5f8399", iris_dark="#2f4552", iris_lt="#9cc0cf",
    brow="#a9a39a", brow_w=8, lashes=True, age=3, blush="#e08a7a", lips="#c07a72", lips2="#a5605a", rim="#ffe0b8",
    hairshadow=smooth([(222, 296), (240, 262), (300, 244), (370, 266), (392, 300), (380, 300), (330, 266), (270, 262), (226, 312)]),
    hair_back=mabel_back, hair_front=mabel_front, body=mabel_body, earring=lambda d, C: stud(d, "#fbf6ec"),
    extras=lambda d, C, e: round_glasses(d, "#c9a24a", e, thick=3.0),
    arm=dict(sleeve=("#c46a5a", "#a14f43", "#df8b78"), cuff=("#a14f43", "#7f3b33"), ribbed=True, w=(80, 58), hand=0.98),
    poses=dict(laugh="chest", worried="chest", annoyed="cross", surprised="chest", thinking="chin"),
    shape=dict(fj=(380, 432), ch=(322, 468), cw=13, nj=(248, 448), cheek=2, ew=0.95, eh=0.86, tilt=2, ir=12,
               hood=2, bw=7, arch=10, nw=0.95, nt=-1, ny=1, mw=0.92, lf=0.8, age=3),
    hscale=(0.97, 0.97),
)


# ---------------------------------------------------------------------------- PRIYA
PRIYA_H = ("#2b1d16", "#1c120d", "#120b08", "#4a3428")


def priya_back(d, C):
    h = PRIYA_H
    pts = [(196, 270), (220, 206), (280, 176), (350, 180), (404, 216), (424, 280), (430, 380), (440, 500),
           (452, 610), (420, 640), (360, 620), (240, 620), (176, 640), (150, 610), (166, 500), (176, 380)]
    d.shaded(smooth(pts), h[0], [(smooth([(150, 420), (230, 420), (250, 650), (150, 650)]), h[1]),
                                 (smooth([(400, 420), (450, 430), (460, 640), (410, 640)]), h[1]),
                                 (smooth([(170, 480), (200, 470), (200, 600), (170, 600)]), h[3], 0.6)], sw=3.6)
    for s in ["M190 420C186 480 180 540 176 600", "M432 420C438 480 444 540 446 600", "M206 470C204 520 204 570 210 610"]:
        d.line(s, 2, col=h[3], op=0.7)


def priya_front(d, C):
    h = PRIYA_H
    pts = [(196, 360, 'c'), (188, 290), (206, 226), (254, 188), (306, 176), (362, 186), (404, 220), (420, 276),
           (420, 340), (414, 420), (406, 470, 'c'), (398, 420), (398, 350), (392, 300), (372, 262, 'c'),
           (340, 240), (306, 232, 'c'), (276, 246), (246, 268), (228, 300), (220, 340), (216, 380, 'c')]
    d.shaded(smooth(pts), h[0], [
        (smooth([(186, 300), (226, 280), (230, 390), (186, 390)]), h[1]),
        (smooth([(392, 300), (426, 300), (420, 480), (396, 470)]), h[1]),
        (smooth([(240, 220), (290, 194), (300, 206), (260, 232)]), h[3]),
        (smooth([(318, 196), (370, 200), (396, 226), (360, 214)]), h[3]),
    ], rim=("#ffcf9a", 0.5, -6, 3, 8))
    d.line("M306 180C306 200 306 218 306 234", 2.6, op=0.7)   # centre part
    for s in ["M300 236C270 250 240 280 226 330", "M312 236C350 252 380 280 396 330", "M402 360C404 400 404 440 402 470"]:
        d.line(s, 2.0, col=h[3], op=0.8)


def priya_body(d, C):
    sh = ("#d1a84c", "#a8822f", "#866424", "#ebcd7c")
    tee = ("#2f3a4c", "#1f2838")
    inner_v(d, tee)
    panels(d, sh, rim="#fff0b8")
    shirt_collar(d, (sh[0], sh[1], sh[3]))
    buttons(d, [(352, 640), (348, 730), (346, 820)], "#f4ead7", 5)
    # chest pocket with a pencil and the little brass tape measure
    d.path(poly([(398, 640), (450, 634), (452, 694), (402, 700)]), sh[1], INK, 2.4)
    d.rect(410, 600, 9, 52, "#c9a24a", INK, 2)
    d.path("M410 600L414.5 588L419 600Z", "#f4d6a8", INK, 1.6)
    d.circle(436, 656, 14, "#c9a24a", INK, 2.4)
    d.circle(436, 656, 6, "#8a6a2a", INK, 1.6)
    d.rect(446, 652, 12, 8, "#e8d07a", INK, 1.4)
    folds(d, ["M112 700C124 712 136 716 150 712", "M476 720C488 726 500 726 512 720"])
    # thin necklace
    d.path("M262 520C280 556 324 562 346 524", "none", "#d9b45a", 2.2)
    d.circle(304, 552, 5, "#2f6f73", INK, 1.4)


PRIYA = dict(
    dy=4, skin=("#c98d63", "#a96d48", "#e3ac84"), iris="#4a2e1c", iris_dark="#1e120a", iris_lt="#7a5034",
    brow="#1c120d", brow_w=9, lashes=True, lips="#a55a4e", lips2="#8a463d", blush="#c8684e", blush_k=0.7, rim="#ffd0a0",
    hairshadow=smooth([(212, 300), (250, 258), (306, 236), (370, 262), (398, 300), (380, 300), (330, 260), (270, 262), (226, 320)]),
    hair_back=priya_back, hair_front=priya_front, body=priya_body, earring=lambda d, C: stud(d),
    extras=lambda d, C, e: rect_glasses(d, "#24303f", e),
    arm=dict(sleeve=("#d1a84c", "#a8822f", "#ebcd7c"), roll=92, w=(84, 58), hand=0.98),
    poses=dict(smile="rest", laugh="chest", worried="nape", annoyed="cross", surprised="open", thinking="temple"),
    shape=dict(fj=(382, 428), ch=(326, 470), cw=10, nj=(250, 446), cheek=0, ew=1.04, eh=1.0, tilt=-2, ir=13.5,
               bw=9, arch=8, nw=1.0, nt=1, ny=0, bump=1, mw=1.0, lf=1.2),
    hscale=(0.96, 1.03),
)


# ---------------------------------------------------------------------------- THEO
def theo_back(d, C):
    c = ("#1e1410", "#120c09", "#3a2a22")
    for (x, y, r) in [(196, 330, 22), (204, 368, 20), (214, 300, 20), (410, 300, 18), (404, 336, 16)]:
        d.circle(x, y, r, c[0], INK, 3)
        d.path("M%d %dc4 -6 12 -6 14 0" % (x - 8, y - 2), "none", c[2], 2.2)


def theo_beanie(d, C):
    tl = ("#2f6f73", "#24565a", "#1b4245", "#4a8d8f")
    # curls peeking under the cuff at the forehead
    for (x, y) in [(232, 286), (256, 276), (382, 278)]:
        d.circle(x, y, 14, "#1e1410", INK, 2.8)
        d.path("M%d %dc4 -6 12 -6 14 0" % (x - 8, y), "none", "#3a2a22", 2)
    crown = smooth([(202, 280, 'c'), (200, 226), (226, 184), (276, 160), (336, 156), (388, 172), (414, 212),
                    (420, 270, 'c'), (360, 254), (300, 250), (246, 258)])
    d.shaded(crown, tl[0], [(smooth([(190, 200), (250, 180), (262, 290), (190, 290)]), tl[1]),
                            (smooth([(310, 166), (360, 166), (400, 190), (410, 220), (380, 206), (340, 184)]), tl[3])],
             rim=("#9fd0c2", 0.55, -6, 4, 8))
    for i in range(9):
        x = 230 + i * 22
        d.line("M%d %dC%d %d %d %d %d %d" % (x, 250, x - 4, 220, x + 2, 196, x + 10, 170), 2, op=0.35)
    cuff = smooth([(198, 284, 'c'), (250, 262), (310, 256), (372, 262), (424, 278, 'c'), (420, 312, 'c'), (360, 296),
                   (300, 292), (240, 298), (204, 318, 'c')])
    d.shaded(cuff, tl[1], [(smooth([(198, 300), (420, 296), (420, 320), (198, 320)]), tl[2])], rim=("#9fd0c2", 0.4, -4, 3, 6))
    for i in range(14):
        x = 214 + i * 15
        d.line("M%d %dL%d %d" % (x, 272 - (6 if 6 < i < 10 else 0), x, 304 - (8 if 4 < i < 11 else 0)), 1.6, op=0.4)
    # little brass pin on the cuff
    d.circle(372, 284, 8, "#c9a24a", INK, 2)
    d.circle(370, 282, 2.5, "#f3dc9a")


def theo_body(d, C):
    dn = ("#456a8a", "#34536e", "#253c52", "#6b8faa")
    tee = ("#e9dcc4", "#d3c2a4")
    inner_v(d, tee)
    crew(d, None)
    # stripe on tee
    d.path("M262 600L352 600L352 614L262 614Z", "#c46a5a", op=0.9)
    panels(d, dn, rim="#d8ecff")
    shirt_collar(d, (dn[0], dn[1], dn[3]))
    # chest pockets with flaps, copper buttons, stitched seams
    for (x0, s) in ((150, 1), (398, 1)):
        d.path(poly([(x0, 640), (x0 + 54, 634), (x0 + 56, 694), (x0 + 4, 700)]), dn[1], INK, 2.4)
        d.path(poly([(x0 - 2, 634), (x0 + 56, 628), (x0 + 56, 650), (x0, 656)]), dn[0], INK, 2.4)
        d.circle(x0 + 28, 646, 4, "#b8743a", INK, 1.5)
    for p in ["M262 640C268 720 276 800 282 900", "M352 600C350 700 350 800 354 900", "M110 760C150 770 200 770 240 760"]:
        d.path(p, "none", "#e9c27a", 1.6, op=0.7, extra=' stroke-dasharray="5 4"')
    # enamel pins: a coffee cup and a star
    d.circle(470, 600, 11, "#f4ead7", INK, 2)
    d.path("M464 596h11v8a5 5 0 0 1 -11 0Z", "#8a5a3b", INK, 1.4)
    d.path(poly([(200, 590), (205, 600), (216, 601), (208, 608), (211, 619), (200, 613), (190, 619), (193, 608), (185, 601), (196, 600)]), "#c9a24a", INK, 1.6)
    folds(d, ["M112 700C124 712 136 716 150 712", "M476 720C488 726 500 726 512 720"])


THEO = dict(
    dy=-10, skin=("#80502f", "#633b22", "#a56e46"), iris="#3a2414", iris_dark="#150c06", iris_lt="#6a4428",
    brow="#1a100b", brow_w=10, blush="#9e4a3a", blush_k=0.6, rim="#ffc890", freckles=False,
    hairshadow=smooth([(206, 294), (300, 282), (410, 290), (402, 312), (300, 304), (210, 320)]),
    hair_back=theo_back, body=theo_body, extras=lambda d, C, e: theo_beanie(d, C), earring=lambda d, C: stud(d, "#e8e8ea"),
    arm=dict(sleeve=("#456a8a", "#34536e", "#6b8faa"), cuff=("#34536e", "#253c52"), w=(88, 62), hand=1.04),
    poses=dict(smile="rest", laugh="point", worried="nape", annoyed="cross", surprised="open", thinking="chin"),
    shape=dict(fj=(386, 430), ch=(326, 472), cw=13, nj=(244, 448), cheek=0, ew=1.02, eh=1.08, tilt=0, ir=14,
               bw=11, arch=4, bstyle="thick", nw=1.25, nt=-2, ny=2, mw=1.05, lf=1.3),
    hscale=(0.98, 1.02),
)


# ---------------------------------------------------------------------------- HANK
def hank_back(d, C):
    g = ("#d8d2c8", "#aaa298", "#8a8278")
    d.shaded(smooth([(200, 268), (220, 262), (218, 300), (214, 344), (204, 380), (186, 364), (184, 310), (190, 280)]),
             g[1], [(smooth([(180, 330), (214, 330), (206, 380), (180, 380)]), g[2])], sw=3)


def hank_cap(d, C):
    tw = ("#7a6a50", "#5e5038", "#45392a", "#9a8a6a")
    crown = smooth([(200, 290, 'c'), (198, 232), (222, 196), (280, 176), (350, 176), (404, 196), (430, 226),
                    (440, 256, 'c'), (400, 262), (330, 270), (260, 282)])
    d.shaded(crown, tw[0], [(smooth([(186, 220), (250, 200), (256, 300), (186, 300)]), tw[1]),
                            (smooth([(300, 184), (360, 182), (410, 204), (370, 206), (320, 196)]), tw[3])],
             rim=("#ffe0a8", 0.55, -6, 4, 8))
    cid = d.clip(crown)
    d.begin(clip=cid)
    for i in range(12):
        x = 200 + i * 22
        d.line("M%d 170L%d 300" % (x, x - 30), 1.4, col=tw[2], op=0.35)
    for i in range(6):
        y = 186 + i * 20
        d.line("M190 %dL440 %d" % (y, y - 10), 1.2, col=tw[3], op=0.35)
    d.end()
    d.line("M224 250C280 230 360 220 432 236", 2.4, op=0.55)
    d.circle(318, 182, 6, tw[1], INK, 2)
    brim = smooth([(262, 282, 'c'), (330, 268), (400, 262), (446, 254), (478, 266), (470, 286), (420, 296), (340, 298), (280, 298, 'c')])
    d.shaded(brim, tw[1], [(smooth([(280, 292), (470, 280), (470, 300), (280, 306)]), tw[2])], rim=("#ffe0a8", 0.4, -4, 3, 6))


def hank_body(d, C):
    nv = ("#3f5a78", "#2f455e", "#223346", "#5d7a98")
    hn = ("#d8c8a8", "#bfae8c")
    inner_v(d, hn)
    # henley placket
    d.path("M296 520L312 520L312 600L296 600Z", hn[1], INK, 2)
    buttons(d, [(304, 540), (304, 570)], "#f4ead7", 4)
    crew(d, None, -6)
    panels(d, nv, rim="#cfe0f0")
    # corduroy collar (brown)
    cord = ("#8a5a3b", "#6a4229")
    d.shaded(smooth([(238, 494, 'c'), (212, 536), (226, 590, 'c'), (262, 560), (262, 516, 'c')]), cord[0], [("M212 556L262 556L240 600Z", cord[1])], sw=3)
    d.shaded(smooth([(366, 498, 'c'), (396, 540), (384, 592, 'c'), (352, 562), (352, 520, 'c')]), cord[0], [], sw=3)
    for i in range(5):
        d.line("M%d %dL%d %d" % (222 + i * 7, 530 + i * 10, 240 + i * 4, 528 + i * 8), 1.2, op=0.35)
    # patch pockets + carpenter's pencil + folding rule
    d.path(poly([(392, 680), (462, 672), (466, 760), (396, 768)]), nv[1], INK, 2.6)
    d.path(poly([(160, 690), (228, 694), (226, 780), (160, 776)]), nv[1], INK, 2.6)
    d.begin(transform="rotate(-12 420 660)")
    d.rect(408, 620, 14, 70, "#e0b040", INK, 2.2)
    d.rect(426, 640, 16, 56, "#f0e2b8", INK, 2)
    for k in range(5):
        d.line("M426 %dL434 %d" % (646 + k * 10, 646 + k * 10), 1.4)
    d.end()
    buttons(d, [(350, 640), (346, 740), (344, 840)], "#c9a24a", 6)
    d.path("M150 800C190 806 230 806 262 800", "none", "#e9c27a", 1.6, op=0.6, extra=' stroke-dasharray="5 4"')
    folds(d, ["M112 700C124 712 136 716 150 712", "M476 720C488 726 500 726 512 720", "M200 640C214 660 220 700 214 740"])


HANK = dict(
    dy=6, skin=("#e8b995", "#c79170", "#f8d6b8"), iris="#6a8794", iris_dark="#2a3c44", iris_lt="#a4c0c8",
    brow="#d8d2c8", brow_w=14, jaw=1.0, chin=3, age=2, blush="#d6745e", blush_k=1.2, neck_w=7, rim="#ffd8a8",
    hairshadow=smooth([(206, 290), (300, 290), (420, 280), (416, 310), (300, 312), (212, 320)]),
    hair_back=hank_back, body=hank_body, mustache=lambda d, C, ex: mustache(d, ex, ("#ece6dc", "#b8b0a4"), 1.12),
    extras=lambda d, C, e: hank_cap(d, C),
    arm=dict(sleeve=("#3f5a78", "#2f455e", "#5d7a98"), cuff=("#2f455e", "#223346"), w=(94, 70), hand=1.12),
    poses=dict(smile="rest", laugh="point", worried="nape", annoyed="cross", surprised="open", thinking="chin"),
    shape=dict(fj=(392, 434, 'c'), ch=(324, 476), cw=22, nj=(236, 452, 'c'), cheek=2, ew=0.9, eh=0.76, tilt=3,
               ir=11.5, hood=2, bw=15, arch=3, bstyle="bushy", nw=1.3, nt=3, ny=3, bump=1, mw=0.98, lf=0.8, age=3),
    hscale=(1.06, 1.0),
)


# ---------------------------------------------------------------------------- CELESTE
CEL_H = ("#6b3a5e", "#4e2846", "#381c32", "#9a5a88")


def celeste_back(d, C):
    h = CEL_H
    pts = [(190, 300), (204, 220), (262, 180), (340, 178), (404, 214), (428, 290), (432, 400), (430, 470),
           (396, 482), (300, 470), (224, 476), (186, 470), (180, 400)]
    d.shaded(smooth(pts), h[1], [(smooth([(180, 360), (240, 370), (240, 490), (180, 490)]), h[2])], sw=3.6)


def celeste_front(d, C):
    h = CEL_H
    # blunt bob with a straight fringe
    pts = [(188, 468, 'c'), (184, 380), (188, 290), (210, 226), (258, 190), (316, 180), (374, 192), (412, 226),
           (428, 290), (432, 380), (430, 470, 'c'), (404, 470, 'c'), (402, 380), (396, 318), (388, 300, 'c'),
           (330, 296), (270, 300), (232, 304, 'c'), (226, 360), (226, 420), (232, 468, 'c')]
    d.shaded(smooth(pts), h[0], [
        (smooth([(180, 300), (226, 300), (236, 480), (180, 480)]), h[1]),
        (smooth([(396, 300), (436, 300), (436, 480), (400, 480)]), h[1]),
        (smooth([(236, 214), (290, 192), (350, 192), (392, 214), (340, 210), (280, 216)]), h[3]),
        (smooth([(232, 280), (390, 276), (390, 302), (232, 306)]), h[1], 0.5),
    ], rim=("#ffc4d8", 0.5, -6, 3, 8))
    for x in range(244, 390, 20):
        d.line("M%d 232L%d 298" % (x + 8, x), 1.8, op=0.4)
    for s in ["M206 320C202 380 204 430 210 466", "M418 320C422 380 422 430 418 466"]:
        d.line(s, 2, col=h[3], op=0.8)


def celeste_beret(d, C):
    m = ("#d1a84c", "#a8822f", "#866424", "#ebcd7c")
    b = smooth([(226, 222), (250, 172), (310, 150), (380, 158), (440, 186), (452, 218), (420, 236), (350, 238), (280, 238), (232, 240)])
    d.shaded(b, m[0], [(smooth([(220, 210), (440, 210), (452, 240), (220, 246)]), m[1]),
                       (smooth([(300, 160), (380, 162), (430, 186), (380, 180)]), m[3])], rim=("#fff0b8", 0.55, -6, 4, 8))
    d.path("M336 152C338 140 344 134 352 132", "none", INK, 4)


def celeste_body(d, C):
    st = ("#f4ead7", "#ddcbab", "#c9b896", "#ffffff")
    navy = "#24303f"
    closed_top(d, st, rim="#fff4dc")
    cid = d.clip(smooth(CLOSED))
    d.begin(clip=cid)
    for i in range(10):
        y = 560 + i * 36
        d.path("M40 %dC200 %d 400 %d 560 %dL560 %dC400 %d 200 %d 40 %dZ" % (y, y + 10, y + 10, y, y + 14, y + 24, y + 24, y + 14), navy, op=0.92)
    d.end()
    # boat neck
    d.path("M224 504C270 524 340 526 390 506L392 516C340 538 270 536 222 516Z", st[0], INK, 3)
    # silk neck scarf, knotted on the side
    sc = ("#c46a5a", "#a14f43", "#df8b78")
    d.shaded(smooth([(244, 492), (300, 512), (360, 498), (364, 520), (300, 540), (240, 516)]), sc[0], [("M240 520L366 520L366 540L240 540Z", sc[1])], sw=3)
    d.shaded(smooth([(352, 508), (392, 530), (404, 590), (380, 600), (370, 548)]), sc[0], [(smooth([(370, 560), (404, 580), (380, 600)]), sc[1])], sw=3)
    d.shaded(smooth([(360, 510), (400, 520), (430, 560), (414, 570), (380, 540)]), sc[2], [], sw=3)
    d.circle(356, 512, 11, sc[0], INK, 3)
    for (x, y) in [(270, 516), (300, 524), (330, 518), (388, 560)]:
        d.circle(x, y, 3, "#f4ead7")
    d.path("M134 606C144 680 154 780 168 900", "none", INK, 3)


CELESTE = dict(
    dy=8, skin=("#f5dcc8", "#e0b8a0", "#fff0e2"), iris="#3a2a22", iris_dark="#150c08", iris_lt="#6a5040",
    brow="#4e2846", brow_w=8, lashes=True, lips="#b8323a", lips2="#97222c", blush="#e48a80", blush_k=0.9, rim="#ffe0c8",
    hairshadow=smooth([(226, 300), (330, 300), (396, 304), (396, 324), (300, 320), (230, 326)]),
    hair_back=celeste_back, hair_front=celeste_front, body=celeste_body, earring=lambda d, C: hoop(d),
    extras=lambda d, C, e: celeste_beret(d, C),
    arm=dict(sleeve=("#f4ead7", "#ddcbab", "#ffffff"), cuff=("#24303f", "#1a222e"), w=(80, 56), hand=0.96),
    poses=dict(neutral="earring", smile="rest", laugh="chest", worried="chest", annoyed="cross", surprised="open", thinking="chin"),
    shape=dict(fj=(380, 426), ch=(326, 466), cw=9, nj=(250, 444), cheek=0, ew=1.08, eh=0.96, tilt=-4, ir=13.5,
               bw=7, arch=8, bstyle="sharp", nw=0.88, nt=-2, ny=0, mw=1.0, lf=1.35),
    hscale=(0.95, 1.0),
)


# ---------------------------------------------------------------------------- WALT
def walt_back(d, C):
    g = ("#ece8e2", "#c4beb6", "#a29c94")
    d.shaded(smooth([(196, 262), (214, 246), (220, 290), (214, 340), (204, 384), (186, 370), (182, 310), (188, 280)]),
             g[1], [(smooth([(180, 330), (214, 330), (206, 384), (180, 384)]), g[2])], sw=3)
    d.shaded(smooth([(400, 240), (420, 262), (424, 310), (410, 330), (398, 300)]), g[1], [], sw=3)


def walt_front(d, C):
    g = ("#f2eee8", "#c8c2ba")
    # a few wispy combed-over strands over the bald crown
    for s in ["M226 268C250 220 300 196 360 204", "M232 252C270 214 330 202 390 222", "M242 242C290 206 352 200 404 240",
              "M222 286C230 250 260 226 296 216"]:
        d.path(s, "none", INK, 5.5, op=0.85)
        d.path(s, "none", g[0], 3.2)
    # ear tufts
    d.shaded(smooth([(212, 268), (226, 262), (232, 300), (222, 330), (210, 316)]), g[0], [], sw=2.6)


def walt_body(d, C):
    tw = ("#7a7a4a", "#5e5e36", "#46462a", "#9a9a66")
    vest = ("#8a5a3b", "#6a4229")
    shirt = ("#f6efe2", "#e0d2ba")
    inner_v(d, shirt)
    # knitted vest
    d.path(smooth([(250, 520, 'c'), (272, 620), (300, 700, 'c'), (330, 620), (356, 520, 'c'), (380, 900, 'c'), (230, 900, 'c')]), vest[0], INK, 3)
    d.path("M300 700L300 900", "none", INK, 2)
    buttons(d, [(304, 740), (306, 800), (308, 860)], "#e9dcc4", 5)
    for i in range(7):
        d.line("M%d %dl10 10" % (258 + i * 5, 720 + i * 20), 1.2, op=0.3)
    panels(d, tw, rim="#ffefc0")
    # tweed flecks
    cid = d.clip(smooth(L_PANEL))
    d.begin(clip=cid)
    for i in range(40):
        x = 90 + (i * 37) % 200
        y = 520 + (i * 53) % 380
        d.line("M%d %dl6 2" % (x, y), 1.6, col=tw[3] if i % 2 else tw[2], op=0.7)
    d.end()
    # notched lapels
    d.shaded(smooth([(238, 504, 'c'), (226, 560), (198, 606, 'c'), (226, 616, 'c'), (230, 650), (262, 700), (280, 740, 'c'), (262, 660), (252, 590), (250, 540, 'c')]), tw[0], [(smooth([(180, 600), (230, 620), (280, 740), (240, 700)]), tw[1])], sw=3.2)
    d.shaded(smooth([(366, 508, 'c'), (390, 556), (418, 600, 'c'), (394, 612, 'c'), (394, 640), (366, 690), (342, 740, 'c'), (352, 670), (358, 600), (360, 540, 'c')]), tw[3], [], sw=3.2)
    shirt_collar(d, (shirt[0], shirt[1], shirt[0]))
    # bow tie
    bt = ("#8e3a3a", "#6e2828")
    d.shaded(smooth([(300, 532), (262, 512), (254, 546), (262, 568), (300, 548)]), bt[0], [("M254 548L300 548L262 570Z", bt[1])], sw=3)
    d.shaded(smooth([(310, 532), (348, 514), (356, 548), (346, 568), (310, 548)]), bt[0], [], sw=3)
    d.circle(305, 540, 10, bt[1], INK, 3)
    for (x, y) in [(268, 530), (276, 552), (340, 530), (334, 552)]:
        d.circle(x, y, 2.4, "#f4ead7")
    # handkerchief + pocket
    d.path(poly([(400, 650), (460, 644), (462, 660), (402, 666)]), tw[1], INK, 2.4)
    d.path(poly([(410, 650), (420, 630), (432, 646), (444, 628), (452, 646)]), "#f4ead7", INK, 2)
    folds(d, ["M112 700C124 712 136 716 150 712", "M476 720C488 726 500 726 512 720"])


WALT = dict(
    dy=20, skin=("#f2d0b5", "#d6a688", "#fde6d2"), iris="#6a7a8a", iris_dark="#2a3440", iris_lt="#a8b8c8",
    brow="#e8e4de", brow_w=13, age=3, blush="#e08a7a", blush_k=1.1, rim="#ffe0b8", neck_w=2,
    hairshadow=None,
    hair_back=walt_back, hair_front=walt_front, body=walt_body,
    extras=lambda d, C, e: round_glasses(d, "#7a4a2a", e, thick=4.6),
    arm=dict(sleeve=("#7a7a4a", "#5e5e36", "#9a9a66"), cuff=("#f6efe2", "#e0d2ba"), w=(82, 58), hand=1.0),
    poses=dict(smile="rest", laugh="chest", worried="chest", annoyed="cross", surprised="chest", thinking="chin"),
    shape=dict(fj=(380, 434), ch=(322, 470), cw=14, nj=(246, 450), cheek=0, ew=0.92, eh=0.8, tilt=4, ir=11.5,
               hood=2, bw=13, arch=6, bstyle="bushy", nw=1.15, nt=2, ny=3, bump=2, mw=0.9, lf=0.7, age=3),
    hscale=(0.98, 1.02),
)


# ---------------------------------------------------------------------------- DEZ
def dez_front(d, C):
    h = ("#1a120e", "#0f0a08", "#3a2a22")
    pts = [(200, 318, 'c'), (194, 262), (214, 216), (256, 190), (306, 182), (356, 188), (394, 214), (408, 252),
           (404, 296, 'c'), (396, 280), (384, 258), (360, 244), (330, 240), (300, 240), (270, 244), (246, 258),
           (232, 282), (222, 312, 'c')]
    d.shaded(smooth(pts), h[0], [(smooth([(190, 260), (230, 250), (230, 330), (190, 330)]), h[1])], sw=3.4,
             rim=("#ffcf9a", 0.45, -5, 3, 6))
    for (x, y) in [(240, 216), (262, 204), (290, 198), (320, 198), (350, 204), (374, 220), (226, 240), (388, 246)]:
        d.circle(x, y, 2.2, h[2])


def dez_body(d, C):
    bz = ("#3a3e46", "#2a2d34", "#1e2026", "#565b66")
    tn = ("#c08a3a", "#9e6e28", "#d8a858")
    tneck = smooth([(240, 452), (300, 468), (350, 454), (360, 520), (300, 540), (236, 524)])
    d.shaded(tneck, tn[0], [("M236 430L276 430L276 540L236 540Z", tn[1])], rim=("#ffe0a0", 0.6, -5, 0, 6))
    for x in (262, 282, 302, 322, 338):
        d.line("M%d 456L%d 524" % (x, x - 2), 1.4, col="#6a4a18", op=0.45)
    d.path(poly([(236, 500), (370, 506), (350, 900), (270, 900)]), tn[0])
    d.path("M300 560L350 560L344 900L300 900Z", tn[1], op=0.8)
    panels(d, bz, rim="#c8d0e0")
    d.shaded(smooth([(238, 504, 'c'), (226, 560), (196, 610, 'c'), (226, 618, 'c'), (226, 650), (276, 680), (304, 730, 'c'), (276, 660), (254, 590), (250, 540, 'c')]), bz[0], [(smooth([(180, 600), (230, 620), (300, 730), (240, 700)]), bz[1])], sw=3.4)
    d.shaded(smooth([(366, 508, 'c'), (390, 556), (420, 600, 'c'), (396, 612, 'c'), (398, 630), (360, 700), (322, 750, 'c'), (340, 680), (356, 600), (360, 540, 'c')]), bz[3], [], sw=3.4)
    # pocket square + lapel pin
    d.path(poly([(400, 660), (462, 652), (464, 668), (402, 676)]), bz[1], INK, 2.4)
    d.path(poly([(412, 662), (420, 640), (432, 656), (440, 636), (452, 654)]), "#c46a5a", INK, 2)
    d.circle(214, 640, 7, "#c9a24a", INK, 2)
    for y in (790, 860):
        d.circle(330, y, 8, bz[2], INK, 2.4)
    folds(d, ["M112 700C124 712 136 716 150 712", "M476 720C488 726 500 726 512 720"])


DEZ = dict(
    dy=-8, skin=("#6e4632", "#53321f", "#93624a"), iris="#2e1c10", iris_dark="#0e0804", iris_lt="#5a3c26",
    brow="#120a06", brow_w=11, blush="#8e4436", blush_k=0.5, rim="#ffc08a", age=1,
    hairshadow=smooth([(214, 290), (300, 250), (400, 290), (396, 304), (300, 270), (220, 312)]),
    hair_front=dez_front, body=dez_body, beard=lambda d, C, ex: short_beard(d, C, ex, ("#1a120e", "#0f0a08", "#4a3a30")),
    earring=None, extras=lambda d, C, e: round_glasses(d, "#c9a24a", e, thick=3.0, rx=(28, 22), ry=(26, 25)),
    arm=dict(sleeve=("#3a3e46", "#2a2d34", "#565b66"), cuff=("#c08a3a", "#9e6e28"), w=(86, 60), hand=1.04),
    poses=dict(smile="rest", laugh="chest", worried="chest", annoyed="cross", surprised="open", thinking="chin"),
    shape=dict(fj=(388, 432), ch=(326, 474), cw=16, nj=(242, 450), cheek=0, ew=0.98, eh=0.9, tilt=1, ir=12.5,
               bw=10, arch=4, nw=1.3, nt=0, ny=2, mw=1.04, lf=1.3, age=1),
    hscale=(1.0, 1.04),
)


# ---------------------------------------------------------------------------- LOU
LOU_H = ("#b4532e", "#8e3c1f", "#6e2c14", "#d87a4a")


def _curl(d, x, y, r, h):
    d.circle(x, y, r, h[0], INK, 3)
    d.path("M%s %sc%s %s %s %s %s 0" % (f(x - r * 0.5), f(y), f(r * 0.3), f(-r * 0.6), f(r * 0.9), f(-r * 0.6), f(r)), "none", h[3], 2.2)


def lou_back(d, C):
    h = LOU_H
    d.shaded(smooth([(194, 270), (220, 200), (290, 168), (360, 174), (410, 214), (424, 290), (414, 360), (230, 360), (190, 340)]), h[1])
    for (x, y, r) in [(250, 150, 26), (290, 132, 28), (334, 136, 26), (372, 158, 22), (220, 180, 20), (312, 112, 20)]:
        _curl(d, x, y, r, h)


def lou_front(d, C):
    h = LOU_H
    hair_swept(d, C, h)
    for (x, y, r) in [(216, 300, 14), (208, 334, 12), (404, 296, 12)]:
        _curl(d, x, y, r, h)
    # polka-dot headband
    band = smooth([(198, 290, 'c'), (220, 232), (272, 200), (336, 196), (392, 214), (420, 250, 'c'), (412, 266, 'c'),
                   (386, 232), (334, 216), (276, 220), (230, 248), (214, 296, 'c')])
    d.shaded(band, "#2f6f73", [], sw=3)
    cid = d.clip(band)
    d.begin(clip=cid)
    for i in range(14):
        a = i / 13.0
        x = 206 + a * 210
        y = 270 - math.sin(a * math.pi) * 50
        d.circle(x, y, 3.2, "#f4ead7")
    d.end()
    # bow on top
    d.shaded(smooth([(268, 206), (240, 178), (232, 200), (252, 218)]), "#2f6f73", [], sw=2.6)
    d.shaded(smooth([(272, 204), (296, 172), (306, 196), (284, 214)]), "#2f6f73", [], sw=2.6)
    # pencil behind the ear
    d.begin(transform="rotate(-38 212 300)")
    d.rect(170, 292, 86, 12, "#e0b040", INK, 2.2)
    d.path("M256 292L272 298L256 304Z", "#f4d6a8", INK, 1.8)
    d.rect(162, 292, 10, 12, "#c46a5a", INK, 2)
    d.end()


def lou_body(d, C):
    dr = ("#e39aa6", "#c47884", "#a45e6a", "#f4bcc4")
    closed_top(d, dr, rim="#ffe0e8")
    # white peter-pan collar + placket
    wh = ("#fbf6ec", "#e6dcc8")
    d.path("M300 540L300 900", "none", INK, 2.4)
    buttons(d, [(310, 620), (310, 700), (310, 780), (310, 860)], "#fbf6ec", 5)
    d.shaded(smooth([(248, 498), (232, 530), (244, 562), (278, 568), (304, 548), (306, 524, 'c'), (298, 512)]), wh[0], [("M232 540L306 548L300 570L240 570Z", wh[1])], sw=3.2)
    d.shaded(smooth([(306, 524, 'c'), (316, 552), (344, 566), (374, 556), (380, 528), (360, 504)]), wh[0], [], sw=3.2)
    # name pin (blank) + apron bib
    d.path(smooth([(220, 700, 'c'), (390, 700, 'c'), (400, 900, 'c'), (210, 900, 'c')]), "#fbf6ec", INK, 3)
    d.path("M220 704L160 560M390 704L440 560", "none", INK, 7)
    d.path("M220 704L160 560M390 704L440 560", "none", "#fbf6ec", 4)
    d.path(poly([(254, 790), (356, 790), (356, 850), (254, 850)]), "#f0e6d4", INK, 2.4)
    d.rect(400, 610, 64, 26, "#c9a24a", INK, 2.4, rx=5)
    d.line("M410 623L452 623", 2, op=0.45)
    folds(d, ["M112 700C124 712 136 716 150 712", "M476 720C488 726 500 726 512 720"])


LOU = dict(
    dy=14, skin=("#e9b48c", "#c98e68", "#f8d2b0"), iris="#4f7a4a", iris_dark="#1f3a1e", iris_lt="#8ab27a",
    brow="#8e3c1f", brow_w=9, lashes=True, lips="#c0505a", lips2="#a03a44", blush="#e07a68", blush_k=1.1,
    freckles=True, rim="#ffd8b0", age=1,
    hairshadow=smooth([(222, 296), (240, 262), (300, 244), (370, 266), (392, 300), (380, 300), (330, 266), (270, 262), (226, 312)]),
    hair_back=lou_back, hair_front=lou_front, body=lou_body, earring=lambda d, C: stud(d, "#2f6f73"),
    arm=dict(sleeve=("#e39aa6", "#c47884", "#f4bcc4"), cuff=("#fbf6ec", "#e6dcc8"), w=(84, 60), hand=1.0),
    poses=dict(smile="rest", laugh="point", worried="chest", annoyed="cross", surprised="open", thinking="temple"),
    shape=dict(fj=(388, 436), ch=(324, 470), cw=16, nj=(242, 450), cheek=4, ew=1.0, eh=0.96, tilt=-1, ir=13,
               bw=8, arch=9, nw=1.05, nt=-2, ny=1, mw=1.06, lf=1.25, age=1),
    hscale=(1.02, 0.98),
)


# ---------------------------------------------------------------------------- KENJI
def kenji_back(d, C):
    d.shaded(smooth([(200, 250), (230, 206), (300, 186), (370, 196), (408, 236), (414, 290), (230, 300), (198, 320)]), "#0f0c0c", [], sw=3)


def kenji_front(d, C):
    h = ("#1c1616", "#0f0c0c", "#3a3030", "#5a4a4a")
    # undercut sides (short, lighter) + long swept top falling to the far side
    d.shaded(smooth([(198, 330, 'c'), (194, 270), (210, 236), (234, 260), (226, 300), (218, 336, 'c')]), "#3a3232", [], sw=3)
    top = smooth([(204, 248, 'c'), (214, 200), (262, 170), (320, 160), (378, 172), (414, 206), (428, 250), (422, 296),
                  (410, 312, 'c'), (402, 284), (386, 262), (356, 252), (320, 254), (290, 246), (262, 238), (236, 246), (218, 262, 'c')])
    d.shaded(top, h[0], [(smooth([(390, 230), (430, 240), (424, 312), (396, 300)]), h[1]),
                         (smooth([(246, 192), (300, 172), (356, 176), (396, 200), (350, 192), (296, 190)]), h[3])],
             rim=("#ffcf9a", 0.45, -6, 3, 8))
    for s in ["M224 236C260 200 330 190 400 222", "M250 226C300 206 360 210 410 248", "M290 246C340 236 390 250 414 290"]:
        d.line(s, 2, op=0.45)


def kenji_body(d, C):
    wc = ("#5c6470", "#464d58", "#343a44", "#7a8290")
    shirt = ("#f6efe2", "#e0d2ba", "#c8b89c", "#ffffff")
    closed_top(d, shirt, rim="#fff4dc")
    # loosened dark tie
    d.path(smooth([(296, 540), (318, 540), (330, 700), (308, 740), (288, 700)]), "#6b2f3a", INK, 3)
    d.path(smooth([(292, 520), (322, 520), (318, 548), (296, 548)]), "#6b2f3a", INK, 3)
    shirt_collar(d, (shirt[0], shirt[1], shirt[0]))
    # waistcoat
    vl = smooth([(176, 560, 'c'), (230, 560), (268, 640), (290, 760), (300, 900, 'c'), (164, 900, 'c'), (162, 760), (160, 640)])
    vr = smooth([(434, 560, 'c'), (372, 570), (340, 660), (326, 780), (322, 900, 'c'), (460, 900, 'c'), (462, 760), (460, 640)])
    d.shaded(vl, wc[0], [(smooth([(150, 600), (200, 620), (210, 900), (150, 900)]), wc[1])])
    d.shaded(vr, wc[0], [(smooth([(440, 620), (470, 640), (470, 900), (430, 900)]), wc[1]), (smooth([(380, 580), (420, 570), (380, 640)]), wc[3])],
             rim=("#d0d8e8", 0.45, -5, 2, 6))
    buttons(d, [(296, 790), (300, 850)], "#c9a24a", 5)
    # watch chain into the pocket
    d.path("M300 780C340 800 380 800 412 770", "none", INK, 4.5, op=0.6)
    d.path("M300 780C340 800 380 800 412 770", "none", "#d9b45a", 2.6, extra=' stroke-dasharray="3 4"')
    d.path(poly([(400, 760), (440, 754), (442, 772), (402, 778)]), wc[1], INK, 2.2)
    d.line("M150 640C190 660 220 700 240 760", 2, op=0.3)


KENJI = dict(
    dy=-4, skin=("#f0c8a0", "#d6a47e", "#fde0c4"), iris="#3a2a22", iris_dark="#140c08", iris_lt="#6a5040",
    brow="#1c1616", brow_w=10, blush="#d88a70", blush_k=0.7, rim="#ffe0b8",
    hairshadow=smooth([(212, 280), (300, 256), (400, 270), (404, 300), (300, 280), (220, 300)]),
    hair_back=kenji_back, hair_front=kenji_front, body=kenji_body, earring=None,
    arm=dict(sleeve=("#f6efe2", "#e0d2ba", "#ffffff"), roll=88, w=(82, 58), hand=1.0),
    poses=dict(smile="rest", laugh="chest", worried="nape", annoyed="cross", surprised="open", thinking="chin"),
    shape=dict(fj=(384, 428), ch=(326, 470), cw=11, nj=(248, 446), cheek=-1, ew=1.02, eh=0.84, tilt=-3, ir=12.5,
               bw=10, arch=4, bstyle="thick", nw=0.95, nt=0, ny=0, mw=0.98, lf=1.0),
    hscale=(0.97, 1.03),
)


# ---------------------------------------------------------------------------- BIRDIE
BIR_H = ("#3a2418", "#24160e", "#160c08", "#5e3c28")


def birdie_back(d, C):
    h = BIR_H
    d.shaded(smooth([(196, 262), (224, 206), (286, 178), (352, 182), (400, 214), (414, 270), (408, 340), (240, 340), (194, 340)]), h[1])
    for (cx, cy) in ((226, 176), (384, 168)):
        b = smooth([(cx - 36, cy + 8), (cx - 30, cy - 26), (cx, cy - 40), (cx + 30, cy - 26), (cx + 36, cy + 8), (cx + 16, cy + 30), (cx - 16, cy + 30)])
        d.shaded(b, h[0], [(smooth([(cx - 40, cy + 4), (cx + 40, cy + 4), (cx + 30, cy + 40), (cx - 30, cy + 40)]), h[1])], rim=("#ffc890", 0.5, -4, 3, 6))
        d.line("M%d %dC%d %d %d %d %d %d" % (cx - 24, cy, cx - 10, cy - 24, cx + 14, cy - 24, cx + 24, cy - 2), 2.2, col=h[3], op=0.8)
        # pink tips
        d.path("M%d %dC%d %d %d %d %d %d" % (cx - 8, cy - 38, cx, cy - 46, cx + 10, cy - 44, cx + 14, cy - 34), "none", "#e48aa0", 4)


def birdie_front(d, C):
    h = BIR_H
    hair_swept(d, C, h)
    # wispy fringe pieces
    for s in ["M250 252C246 280 250 300 262 318", "M286 240C278 270 282 292 292 306", "M370 252C384 270 390 292 388 316"]:
        d.path(s, "none", INK, 6)
        d.path(s, "none", h[0], 3.4)


def birdie_body(d, C):
    sw = ("#a493cc", "#8574b0", "#68588f", "#c4b6e4")
    big = [(236, 498), (170, 520), (96, 548), (58, 600), (46, 660), (50, 780), (60, 900, 'c'),
           (548, 900, 'c'), (556, 780), (556, 660), (540, 600), (496, 556), (428, 528), (362, 502)]
    d.shaded(smooth(big), sw[0], [
        (smooth([(40, 560), (120, 560), (150, 700), (160, 900), (40, 900)]), sw[1]),
        (smooth([(480, 610), (560, 640), (560, 900), (490, 900)]), sw[1]),
        (smooth([(410, 540), (490, 562), (530, 610), (480, 600)]), sw[3]),
    ], rim=("#f0e4ff", 0.55, -6, 3, 8))
    # chunky cable knit
    for x in (180, 300, 420):
        for k in range(7):
            y = 600 + k * 44
            d.path("M%d %dC%d %d %d %d %d %d" % (x - 18, y, x - 18, y + 22, x + 18, y + 22, x + 18, y + 44), "none", sw[2], 2.4, op=0.55)
            d.path("M%d %dC%d %d %d %d %d %d" % (x + 18, y, x + 18, y + 22, x - 18, y + 22, x - 18, y + 44), "none", sw[3], 2.4, op=0.6)
    # wide ribbed neckline
    nk = smooth([(222, 494), (262, 516), (300, 522), (346, 516), (384, 496), (394, 516), (366, 540), (300, 552), (240, 542), (212, 514)])
    d.shaded(nk, sw[1], [], sw=3)
    for i in range(16):
        d.line("M%d %dl0 22" % (228 + i * 10, 506 + int(math.sin(i / 15 * math.pi) * 18)), 1.4, op=0.35)
    # paint smudges
    d.circle(430, 760, 9, "#2f6f73", op=0.8)
    d.circle(444, 772, 5, "#e0a64a", op=0.85)
    d.circle(176, 820, 6, "#c46a5a", op=0.8)
    # headphones around the neck
    hp = ("#2f6f73", "#24565a")
    d.path("M224 530C230 590 380 594 388 532", "none", INK, 12)
    d.path("M224 530C230 590 380 594 388 532", "none", hp[0], 7)
    d.shaded(smooth([(190, 520), (230, 500), (254, 534), (240, 574), (204, 576), (186, 552)]), hp[0], [("M186 556L254 556L240 580L200 580Z", hp[1])], sw=3.2)
    d.shaded(smooth([(372, 512), (410, 500), (428, 532), (418, 570), (384, 574), (366, 546)]), hp[0], [], sw=3.2)
    d.circle(220, 540, 12, "#f4ead7", INK, 2)
    d.circle(398, 536, 11, "#f4ead7", INK, 2)


BIRDIE = dict(
    dy=16, skin=("#9a6440", "#7a4a2c", "#b88058"), iris="#3a2414", iris_dark="#140a04", iris_lt="#6a4428",
    brow="#24160e", brow_w=9, lashes=True, lips="#9a4a48", lips2="#7e3838", blush="#b8564a", blush_k=0.9,
    freckles=True, rim="#ffc890",
    hairshadow=smooth([(222, 296), (240, 262), (300, 244), (370, 266), (392, 300), (380, 300), (330, 266), (270, 262), (226, 312)]),
    hair_back=birdie_back, hair_front=birdie_front, body=birdie_body, earring=lambda d, C: hoop(d, "#e8e8ea", 11),
    arm=dict(sleeve=("#a493cc", "#8574b0", "#c4b6e4"), cuff=("#8574b0", "#68588f"), ribbed=True, w=(98, 72), hand=0.96),
    poses=dict(smile="rest", laugh="point", worried="nape", annoyed="cross", surprised="open", thinking="temple"),
    shape=dict(fj=(382, 430), ch=(326, 468), cw=12, nj=(248, 446), cheek=2, ew=1.08, eh=1.12, tilt=-2, ir=15,
               bw=8, arch=7, nw=1.1, nt=-3, ny=0, mw=0.98, lf=1.3),
    hscale=(0.98, 0.98),
)


CUSTOMERS = {"mabel": MABEL, "priya": PRIYA, "theo": THEO, "hank": HANK, "celeste": CELESTE, "walt": WALT,
             "dez": DEZ, "lou": LOU, "kenji": KENJI, "birdie": BIRDIE}


def main(only=None):
    for cid, C in CUSTOMERS.items():
        if only and cid not in only:
            continue
        C = dict(C)
        F.SHAPES[cid] = C.pop("shape")
        F.H_SCALE[cid] = C.pop("hscale")
        if C.get("hairshadow") is None:
            C.pop("hairshadow", None)
        if C.get("earring") is None:
            C.pop("earring", None)
        os.makedirs(os.path.join(OUT, cid), exist_ok=True)
        big = 0
        for e in F.EXPRESSIONS:
            s = G.build(cid, C, e)
            p = os.path.join(OUT, cid, e + ".svg")
            with open(p, "w") as fh:
                fh.write(s)
            big = max(big, len(s))
            if len(s) > 60000:
                print("WARNING too big", p, len(s))
        print(cid, "ok max", big)


if __name__ == "__main__":
    main(sys.argv[1:] or None)
