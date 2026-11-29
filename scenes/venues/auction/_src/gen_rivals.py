"""Rival bidders for the storage auction (P5). Built on the shared portrait kit in
art/characters/_src (imported read-only) so they match the cast's style exactly.

Run: python3 scenes/venues/auction/_src/gen_rivals.py
Out: scenes/venues/auction/rivals/<id>_<expr>.svg (600x900, same framing as the cast busts).
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", "..", "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "art", "characters", "_src"))

from svglib import smooth, poly, INK, f  # noqa: E402
import face as F  # noqa: E402
import gen as G  # noqa: E402

OUT = os.path.normpath(os.path.join(HERE, "..", "rivals"))
EXPRS = ["neutral", "smile", "worried", "annoyed", "surprised", "thinking"]


# ------------------------------------------------------------------ shared clothing
def jacket(d, C, c, shirt, collar="open", zip_col=None):
    """Generic work/casual jacket: shirt underneath, two front panels, simple collar."""
    d.path(poly([(236, 500), (370, 506), (350, 900), (270, 900)]), shirt[0])
    d.path("M300 560L360 560L352 900L300 900Z", shirt[1], op=0.8)
    if collar == "crew":
        d.path("M248 508C276 534 330 538 356 512", "none", INK, 3)
    jl = smooth([(238, 500), (186, 522), (130, 550), (96, 592), (80, 648), (84, 770), (96, 900, 'c'),
                 (300, 900, 'c'), (290, 780), (272, 640), (256, 548, 'c')])
    jr = smooth([(362, 504, 'c'), (350, 590), (340, 700), (336, 800), (340, 900, 'c'), (520, 900, 'c'),
                 (528, 770), (530, 652), (514, 594), (472, 556), (416, 528)])
    d.shaded(jl, c[0], [
        (smooth([(66, 560), (136, 566), (168, 700), (176, 900), (66, 900)]), c[1]),
        (smooth([(226, 560), (268, 610), (292, 900), (252, 900), (240, 700)]), c[1], 0.7),
        (smooth([(136, 552), (200, 530), (160, 586)]), c[3], 0.7),
    ])
    d.shaded(jr, c[0], [
        (smooth([(344, 600), (376, 620), (378, 900), (340, 900)]), c[1]),
        (smooth([(470, 612), (522, 640), (526, 900), (480, 900)]), c[1]),
        (smooth([(404, 536), (472, 558), (512, 602), (470, 598), (420, 562)]), c[3]),
    ], rim=("#ffe2a8", 0.6, -6, 3, 8))
    d.line("M138 604C148 690 160 790 172 900", 3)
    d.line("M482 606C476 690 470 790 464 900", 3)
    for s in ["M112 700C124 712 136 716 150 712", "M476 720C488 726 500 726 512 720",
              "M204 650C216 670 222 710 216 750", "M398 650C390 690 390 730 398 770"]:
        d.line(s, 2.2, op=0.42)
    if zip_col:
        d.path("M262 548C272 640 282 780 292 900", "none", zip_col, 2.2, extra=' stroke-dasharray="3 4"')
    if collar == "shirt":
        d.shaded(smooth([(240, 494, 'c'), (222, 530), (234, 574, 'c'), (270, 546), (298, 520, 'c')]), c[0],
                 [("M222 540L270 540L250 580Z", c[1])], sw=3.2)
        d.shaded(smooth([(302, 520, 'c'), (338, 550), (372, 570, 'c'), (378, 528), (358, 500, 'c')]), c[0],
                 [("M330 530L380 530L370 580Z", c[1], 0.7)], sw=3.2)
    elif collar == "fleece":
        col = smooth([(226, 490), (262, 512), (300, 520), (348, 512), (380, 496), (390, 520), (364, 548),
                      (300, 560), (246, 548), (218, 516)])
        d.shaded(col, c[2], [("M220 524L392 524L392 560L220 560Z", c[1], 0.6)], sw=3)


def pocket(d, x, y, w, h, col):
    d.path(poly([(x, y), (x + w, y - 6), (x + w + 4, y + h - 6), (x + 4, y + h)]), col, INK, 2.6)
    d.path(poly([(x, y), (x + w, y - 6), (x + w + 1, y + 12), (x + 1, y + 18)]), col, INK, 2.4)


# ------------------------------------------------------------------ HANK (70s picker, flat cap, tweed)
def hank_hair_back(d, C):
    g = ("#e6e1d8", "#bdb6ab", "#9a9389")
    d.shaded(smooth([(200, 270), (222, 262), (216, 320), (210, 360), (198, 382), (184, 360), (184, 310)]),
             g[1], [(smooth([(180, 330), (214, 330), (206, 390), (180, 390)]), g[2])], sw=3.2)


def hank_cap(d, C):
    t = ("#8c7f6c", "#6e6253", "#55493d", "#ab9e88")
    crown = smooth([(206, 278, 'c'), (200, 236), (220, 200), (262, 180), (320, 174), (376, 184), (412, 214),
                    (430, 248), (436, 276, 'c'), (380, 272), (310, 266), (250, 272)])
    d.shaded(crown, t[0], [
        (smooth([(190, 230), (246, 206), (256, 290), (190, 290)]), t[1]),
        (smooth([(300, 184), (360, 182), (404, 208), (420, 240), (380, 222), (330, 200)]), t[3]),
    ], rim=("#ffd8a0", 0.55, -6, 4, 8))
    # tweed flecks
    for (x, y) in [(240, 230), (270, 210), (300, 230), (330, 200), (360, 222), (390, 240), (282, 252), (346, 250), (226, 258)]:
        d.line("M%d %dl7 3" % (x, y), 1.8, col="#e0d4bc", op=0.6)
        d.line("M%d %dl6 -2" % (x + 6, y + 9), 1.6, col=INK, op=0.3)
    d.line("M232 262C280 212 360 196 420 236", 2.2, op=0.45)
    d.circle(318, 177, 7, t[2], INK, 2.4)
    brim = smooth([(300, 266, 'c'), (360, 262), (420, 266), (460, 278), (470, 292), (444, 298), (390, 294), (320, 290)])
    d.shaded(brim, t[1], [(smooth([(320, 284), (460, 286), (470, 300), (320, 300)]), t[2])], rim=("#ffd8a0", 0.35, -4, 3, 6))


def hank_body(d, C):
    c = ("#5f7f9e", "#4a6680", "#384f64", "#86a3bd")
    jacket(d, C, c, ("#d9cdb4", "#c2b495"), collar="shirt")
    # knitted scarf, rust
    s = ("#b0563e", "#8a3f2d", "#d07a5e")
    sc = smooth([(232, 488), (300, 512), (370, 494), (384, 526), (330, 556), (300, 560), (240, 548), (222, 520)])
    d.shaded(sc, s[0], [("M222 530L390 530L390 560L222 560Z", s[1], 0.6)], sw=3.2)
    tail = smooth([(330, 540), (362, 548), (370, 660), (352, 700), (322, 690), (318, 600)])
    d.shaded(tail, s[0], [(smooth([(340, 560), (372, 560), (372, 700), (346, 700)]), s[1])], sw=3)
    for y in (600, 630, 660):
        d.line("M322 %dl44 4" % y, 1.6, col=s[2], op=0.6)
    d.line("M330 690l-2 16M342 694l0 16M354 692l2 14", 2.2, col=s[1])
    pocket(d, 400, 720, 44, 60, c[1])
    # pencil stub in the pocket
    d.path(poly([(414, 700), (424, 698), (428, 724), (418, 726)]), "#e0b84a", INK, 2)


HANK = dict(
    dy=18, skin=("#e7b796", "#c48c6e", "#f6d5ba"), iris="#6a7e8a", iris_dark="#2e3a42", iris_lt="#a2b6c0",
    brow="#e3ddd2", brow_w=12, age=3, blush="#d47a66", blush_k=1.0, neck_w=4, rim="#ffd8a8",
    hairshadow=smooth([(206, 270), (300, 262), (420, 272), (416, 300), (300, 292), (214, 300)]),
    hair_back=hank_hair_back, body=hank_body,
    extras=lambda d, C, e: (hank_stubble(d, C), hank_cap(d, C)),
)


def hank_stubble(d, C):
    import random
    r = random.Random(7)
    for i in range(60):
        x = r.uniform(250, 390)
        y = r.uniform(420, 470) if x > 280 else r.uniform(390, 450)
        d.circle(round(x, 1), round(y, 1), 1.3, "#9a8e80", op=0.55)


# ------------------------------------------------------------------ RICO (30s flipper, windbreaker, slick hair)
def rico_hair_back(d, C):
    h = ("#1f1714", "#140e0c")
    d.shaded(smooth([(200, 250), (230, 210), (300, 190), (370, 200), (406, 236), (414, 290), (230, 300), (196, 330)]),
             h[0], [], sw=3.5)


def rico_hair_front(d, C):
    h = ("#2a1f1a", "#17110e", "#5a463c")
    # faded sides
    d.path(smooth([(204, 262), (232, 252), (236, 330), (214, 344), (200, 310)]), "#5a4a40", op=0.55)
    pomp = smooth([(214, 262, 'c'), (220, 214), (258, 178), (316, 162), (376, 168), (418, 196), (432, 232),
                   (420, 262, 'c'), (396, 250), (360, 236), (318, 232), (276, 240), (246, 256)])
    d.shaded(pomp, h[0], [
        (smooth([(200, 220), (250, 210), (260, 270), (200, 270)]), h[1]),
        (smooth([(280, 178), (340, 168), (398, 186), (420, 214), (376, 198), (320, 186)]), h[2]),
    ], rim=("#ffd8a0", 0.45, -5, 3, 6))
    for s in ["M246 236C280 196 340 180 404 196", "M262 246C300 214 352 206 410 218", "M232 252C252 222 286 198 330 186"]:
        d.line(s, 2, op=0.5)


def rico_body(d, C):
    c = ("#e0b33e", "#b88d2a", "#8f6a1c", "#f2d27a")
    jacket(d, C, c, ("#2a2c33", "#1c1d22"), collar="crew", zip_col="#3b3f48")
    # gold chain on the tee
    d.path("M262 520C284 556 318 560 344 524", "none", "#e4c25a", 3)
    # contrast stripe on the shoulders
    d.path("M130 556C170 540 210 524 240 508", "none", "#2f6f73", 7)
    d.path("M410 526C440 536 470 552 500 580", "none", "#2f6f73", 7)
    # phone in the chest pocket, screen glowing
    pocket(d, 396, 700, 44, 64, c[1])
    d.path(poly([(402, 654), (434, 646), (440, 704), (406, 712)]), "#2f3a4c", INK, 3)
    d.path(poly([(408, 660), (428, 655), (432, 694), (411, 700)]), "#7fb8c8", op=0.85)


def rico_earring(d, C):
    d.circle(212, 390, 5, "#e4c25a", INK, 2)


RICO = dict(
    dy=-10, skin=("#c48a62", "#a26a46", "#dca880"), iris="#3e2a1c", iris_dark="#1a110a", iris_lt="#7a5636",
    brow="#1a120e", brow_w=11, age=0, blush="#c0644e", blush_k=0.6, rim="#ffcf9a",
    hairshadow=smooth([(212, 262), (300, 240), (420, 258), (416, 280), (300, 262), (220, 290)]),
    hair_back=rico_hair_back, hair_front=rico_hair_front, body=rico_body, earring=rico_earring,
    extras=lambda d, C, e: rico_stubble(d),
)


def rico_stubble(d):
    d.path(smooth([(250, 440), (290, 470), (330, 478), (378, 452), (384, 430), (360, 456), (330, 462), (296, 456), (262, 432)]),
           "#2a1f1a", op=0.22)


# ------------------------------------------------------------------ DOLORES (50s reseller, beanie, glasses)
def dolores_hair_back(d, C):
    h = ("#b0603e", "#8a4630", "#cf8058")
    d.shaded(smooth([(196, 280), (220, 260), (214, 330), (206, 420), (216, 500), (184, 506), (170, 420), (178, 330)]),
             h[0], [(smooth([(170, 380), (210, 380), (210, 510), (170, 510)]), h[1])], sw=3.4)


def dolores_beanie(d, C):
    b = ("#d77f86", "#b25e66", "#8e4650", "#efa6aa")
    dome = smooth([(196, 300, 'c'), (194, 236), (222, 186), (276, 158), (334, 156), (386, 176), (418, 220),
                   (428, 280, 'c'), (310, 270)])
    d.shaded(dome, b[0], [
        (smooth([(180, 220), (240, 196), (250, 300), (180, 300)]), b[1]),
        (smooth([(300, 166), (360, 166), (404, 200), (412, 236), (370, 210)]), b[3]),
    ], rim=("#ffe0b0", 0.5, -6, 4, 8))
    for x in range(230, 420, 22):
        d.line("M%d 270C%d 230 %d 200 %d 170" % (x, x - 2, x + 4, x + 14), 1.8, op=0.3)
    band = smooth([(190, 270, 'c'), (310, 254), (432, 266, 'c'), (434, 306, 'c'), (310, 296), (192, 312, 'c')])
    d.shaded(band, b[1], [("M190 296L440 290L440 320L190 320Z", b[2], 0.6)], sw=3.4)
    for x in range(204, 432, 14):
        d.line("M%d 266L%d 306" % (x, x - 1), 1.6, op=0.35)
    # pom-pom
    d.circle(316, 150, 26, b[3], INK, 3)
    for (x, y) in [(304, 140), (322, 136), (330, 156), (308, 160), (318, 148)]:
        d.line("M%d %dl5 4" % (x, y), 1.6, col=b[1], op=0.8)


def dolores_glasses(d, C):
    fr = "#3b2a20"
    d.circle(272, 352, 30, "#cfe3ea", None, op=0.22)
    d.circle(272, 352, 30, "none", fr, 4)
    d.ellipse(356, 350, 22, 28, "#cfe3ea", None, op=0.18)
    d.ellipse(356, 350, 22, 28, "none", fr, 4)
    d.path("M300 346C314 338 324 338 334 344", "none", fr, 4)
    d.path("M242 344L210 336", "none", fr, 4)
    d.line("M258 336l12 -6", 2, col="#ffffff", op=0.7)


def dolores_body(d, C):
    c = ("#5d8a6a", "#486e54", "#375640", "#82ab8c")
    jacket(d, C, c, ("#efe4cf", "#d8c9ab"), collar="fleece", zip_col="#c9a24a")
    # quilting lines of the parka
    for y in (640, 720, 800):
        d.line("M90 %dC130 %d 170 %d 220 %d" % (y, y + 8, y + 10, y + 6), 2, op=0.35)
        d.line("M380 %dC420 %d 470 %d 520 %d" % (y + 6, y + 10, y + 8, y), 2, op=0.35)
    # coffee cup held near the chest (hand peeking)
    sk = C["skin"]
    d.path(poly([(398, 640), (452, 636), (446, 716), (406, 720)]), "#f4ead7", INK, 3)
    d.path(poly([(400, 656), (450, 652), (448, 676), (402, 680)]), "#c46a5a", INK, 2.4)
    d.rect(394, 626, 62, 16, "#ffffff", INK, 3, rx=4)
    d.shaded(smooth([(380, 676), (420, 668), (440, 690), (430, 716), (390, 722), (372, 700)]), sk[0],
             [(smooth([(370, 700), (440, 700), (440, 730), (370, 730)]), sk[1])], sw=3)
    d.line("M396 690l30 -4M398 702l30 -3", 1.8, op=0.5)
    # steam
    d.path("M416 618C410 604 424 596 418 582", "none", "#ffffff", 3, op=0.6)
    d.path("M432 616C428 604 440 598 436 586", "none", "#ffffff", 2.5, op=0.5)


DOLORES = dict(
    dy=6, skin=("#eec3a0", "#d09878", "#fbdcc2"), iris="#5a7a4a", iris_dark="#24341c", iris_lt="#94b07a",
    brow="#8a4630", brow_w=8, lashes=True, age=2, lips="#b8605a", lips2="#984a46", blush="#e08470", blush_k=0.9,
    freckles=True, rim="#ffd8a8",
    hairshadow=smooth([(200, 300), (300, 290), (420, 296), (414, 320), (300, 310), (206, 330)]),
    hair_back=dolores_hair_back, body=dolores_body,
    extras=lambda d, C, e: (dolores_beanie(d, C), dolores_glasses(d, C)),
)


# ------------------------------------------------------------------ WALT (40s hauler, beard, trucker cap)
def walt_cap(d, C):
    tl = ("#4f7a44", "#3e6136", "#2e4a28", "#73a064")
    crown = smooth([(206, 292, 'c'), (202, 240), (226, 196), (272, 170), (330, 164), (380, 180), (408, 214),
                    (418, 254), (414, 284, 'c'), (360, 272), (300, 266), (250, 274)])
    d.shaded(crown, "#efe6d2", [(smooth([(190, 230), (250, 200), (262, 300), (190, 300)]), "#d6caaf")],
             rim=("#ffe0b0", 0.5, -6, 4, 8))
    # mesh back panel dots
    for (x, y) in [(222, 240), (232, 262), (240, 222), (250, 246), (226, 282), (246, 272)]:
        d.circle(x, y, 2, "#a89a7c", op=0.8)
    front = smooth([(256, 272, 'c'), (262, 210), (300, 172), (330, 166), (380, 180), (408, 214), (418, 254), (414, 284, 'c'), (340, 270)])
    d.shaded(front, tl[0], [
        (smooth([(300, 176), (350, 172), (392, 196), (404, 230), (376, 214), (336, 190)]), tl[3]),
    ], rim=("#c8e0b0", 0.5, -6, 4, 8))
    d.line("M300 268C292 230 296 196 316 168", 2.4, op=0.6)
    # patch: a little cartoon truck (orig)
    d.path(smooth([(322, 212), (376, 206), (388, 236), (330, 246)]), "#f4ead7", INK, 2.6)
    d.rect(332, 220, 26, 14, "#c46a5a", INK, 1.6)
    d.rect(358, 224, 14, 10, "#c46a5a", INK, 1.6)
    d.circle(340, 238, 3.5, INK)
    d.circle(366, 236, 3.5, INK)
    brim = smooth([(250, 276, 'c'), (300, 266), (360, 266), (414, 270), (456, 282), (474, 298), (452, 306),
                   (396, 302), (330, 296), (278, 294, 'c')])
    d.shaded(brim, tl[1], [(smooth([(260, 290), (400, 294), (470, 300), (420, 312), (270, 306)]), tl[2])],
             rim=("#c8e0b0", 0.4, -4, 3, 6))


def walt_beard(d, C, ex):
    b = ("#6b3f26", "#4a2a18", "#8e5a38", "#b07a52")
    outer = [(206, 310, 'c'), (206, 360), (214, 410), (232, 456), (266, 492), (308, 510), (350, 502), (384, 474),
             (400, 432), (402, 390), (398, 346, 'c')]
    inner = [(386, 356, 'c'), (386, 394), (380, 420), (366, 446), (330, 458), (298, 452), (282, 430), (264, 414),
             (246, 392), (234, 360), (226, 316, 'c')]
    d.shaded(smooth(outer + inner), b[0], [
        (smooth([(200, 380), (250, 430), (300, 490), (300, 520), (226, 480)]), b[1]),
        (smooth([(340, 480), (392, 440), (400, 380), (410, 450), (370, 500)]), b[2], 0.7)],
        sw=3.4, rim=("#ffd8a8", 0.4, -5, 3, 6))
    for (x, y, dx, dy) in [(214, 350, 1, 9), (222, 396, 2, 9), (242, 436, 4, 8), (266, 468, 5, 7), (296, 488, 5, 5),
                           (330, 492, 3, 6), (358, 482, -2, 7), (380, 456, -4, 7), (392, 420, -3, 8), (394, 380, -1, 8)]:
        d.line("M%d %dl%d %d" % (x, y, dx, dy), 1.8, col=b[3], op=0.75)
        d.line("M%d %dl%d %d" % (x + 5, y + 3, dx, dy), 1.6, col=INK, op=0.3)
    m = smooth([(318, 404), (342, 398), (370, 402), (386, 416), (372, 424), (344, 418), (322, 424), (300, 430),
                (288, 428), (292, 412)])
    d.shaded(m, b[0], [(smooth([(288, 420), (386, 418), (386, 434), (288, 434)]), b[1])], sw=3)


def walt_body(d, C):
    c = ("#a8463a", "#86352c", "#682820", "#c8665a")
    jacket(d, C, c, ("#3b3a40", "#2a292e"), collar="fleece")
    # sherpa collar in cream
    col = smooth([(222, 488), (262, 514), (300, 522), (350, 514), (384, 494), (396, 524), (366, 552), (300, 564),
                  (244, 552), (212, 518)])
    d.shaded(col, "#efe4cf", [("M210 528L400 528L400 566L210 566Z", "#d8c9ab", 0.8)], sw=3)
    for (x, y) in [(236, 520), (260, 532), (290, 540), (320, 540), (350, 530), (374, 516)]:
        d.circle(x, y, 3, "#ffffff", op=0.7)
    # canvas patch pockets & a tape measure clipped on
    pocket(d, 130, 740, 56, 60, c[1])
    pocket(d, 400, 730, 56, 60, c[1])
    d.rect(150, 700, 34, 34, "#e0b84a", INK, 2.6, rx=6)
    d.circle(167, 717, 6, "#3b2a20")


WALT = dict(
    dy=-4, skin=("#e8b08e", "#c88a6a", "#f6cfb0"), iris="#4a6a7a", iris_dark="#1e2e36", iris_lt="#86a8b8",
    brow="#5a321e", brow_w=14, age=1, blush="#d6745e", blush_k=1.1, neck_w=10, rim="#ffd8a8",
    hairshadow=smooth([(206, 284), (300, 276), (400, 282), (396, 304), (300, 296), (210, 306)]),
    hair_back=lambda d, C: d.shaded(smooth([(204, 276), (230, 282), (238, 330), (226, 372), (206, 360), (196, 316)]),
                                    "#6b3f26", [], sw=3.4),
    body=walt_body, beard=walt_beard, extras=lambda d, C, e: walt_cap(d, C),
)


RIVALS = {"hank": HANK, "rico": RICO, "dolores": DOLORES, "walt": WALT}
F.SHAPES.update({
    "hank": dict(fj=(388, 432, 'c'), ch=(324, 472), cw=18, nj=(240, 450), cheek=0, ew=0.92, eh=0.78, tilt=4,
                 ir=11.5, hood=2, bw=12, arch=5, bstyle="bushy", nw=1.15, nt=3, ny=2, bump=1, mw=0.9, lf=0.7, age=3),
    "rico": dict(fj=(388, 430), ch=(328, 472), cw=13, nj=(244, 448), cheek=-1, ew=1.0, eh=0.95, tilt=-3, ir=13.5,
                 bw=11, arch=7, bstyle="thick", nw=1.1, nt=1, ny=1, mw=1.08, lf=1.1),
    "dolores": dict(fj=(384, 432), ch=(324, 468), cw=13, nj=(246, 448), cheek=2, ew=1.0, eh=0.98, tilt=1, ir=13,
                    bw=7.5, arch=9, nw=1.0, nt=-2, ny=0, mw=0.96, lf=1.0, age=2),
    "walt": dict(fj=(394, 436, 'c'), ch=(326, 476), cw=22, nj=(236, 452, 'c'), cheek=3, ew=0.92, eh=0.84, tilt=2,
                 ir=12, hood=1, bw=14, arch=3, bstyle="bushy", nw=1.3, nt=0, ny=3, mw=1.0, lf=0.9, age=1),
})
F.H_SCALE.update({"hank": (1.02, 0.98), "rico": (0.98, 1.03), "dolores": (1.0, 0.97), "walt": (1.1, 1.02)})


def main():
    os.makedirs(OUT, exist_ok=True)
    for cid, C in RIVALS.items():
        big = 0
        for e in EXPRS:
            s = G.build(cid, C, e)
            p = os.path.join(OUT, "%s_%s.svg" % (cid, e))
            with open(p, "w") as fh:
                fh.write(s)
            big = max(big, len(s))
        print(cid, "ok max", big)


if __name__ == "__main__":
    main()
