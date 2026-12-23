"""P6 Swapline sellers: one illustrated bust per seller personality, built on the cast portrait pipeline
(art/characters/_src: shared 3/4 head construction, expressions, poses) so they sit in the same style as
Ike and June. Read-only use of P2's generator modules; output goes to scenes/venues/online/art/sellers/.

Run:  python3 scenes/venues/online/_src/sellers.py
Personas (see swap_data.gd):
  clueless     "Kenny"  garage clear-out guy: backwards cap, shaggy hair, dusty grey hoodie, work glove in pocket
  savvy        "Rhonda" dealer: cropped natural hair, readers on the nose, denim shirt, quilted vest, tape measure
  flaky        "Skye"   just woke up: messy two-tone bun, oversized lilac sweatshirt, one earbud in, freckles
  scammer      "Dex"    slick: combed-back hair, sunglasses up on the head, black puffer vest, gold chain
  sentimental  "Marjorie" 70s: soft white curls, round glasses, knitted shawl over a floral blouse, pearls
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", "..", "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "art", "characters", "_src"))
from svglib import smooth, poly, INK, f  # noqa: E402
import face as F  # noqa: E402
import gen as G  # noqa: E402
from cast import body_outline  # noqa: E402

OUT = os.path.normpath(os.path.join(HERE, "..", "art", "sellers"))
EXPRS = ["neutral", "smile", "worried", "annoyed", "surprised"]


def sleeve_lines(d):
    d.line("M134 606C144 680 154 780 168 900", 3)
    d.line("M478 602C472 680 466 780 456 900", 3)


# ============================================================== CLUELESS (Kenny)
KH = ("#6e4a2a", "#4e3320", "#8f6a44", "#a8845a")


def kenny_hair_back(d, C):
    # shaggy hair spilling out under the backwards cap at the nape and over the ear
    d.shaded(smooth([(196, 250), (230, 222), (300, 214), (380, 222), (412, 262), (414, 320), (396, 336), (300, 326),
                     (226, 334), (200, 380), (186, 340)]), KH[1], [], sw=3.5)
    tufts = smooth([(184, 330), (192, 300), (214, 320), (210, 352), (224, 372), (204, 392), (190, 380), (182, 360)])
    d.shaded(tufts, KH[0], [(smooth([(180, 350), (210, 350), (210, 400), (180, 400)]), KH[1])], sw=3.2)


def kenny_cap(d, C):
    cp = ("#b8483c", "#953a30", "#742c25", "#d8705e")
    crown = smooth([(204, 300, 'c'), (198, 244), (222, 200), (270, 174), (330, 168), (382, 184), (408, 220),
                    (416, 262), (410, 292, 'c'), (360, 280), (300, 274), (248, 282)])
    d.shaded(crown, cp[0], [
        (smooth([(186, 230), (244, 200), (262, 304), (186, 306)]), cp[1]),
        (smooth([(298, 180), (352, 176), (394, 200), (404, 232), (372, 214), (334, 192)]), cp[3]),
    ], rim=("#ffc0a0", 0.5, -6, 4, 8))
    d.line("M300 276C294 236 298 200 318 172", 2.6, op=0.6)
    d.line("M372 272C380 236 376 204 360 180", 2.2, op=0.5)
    d.ellipse(320, 171, 11, 5, cp[2], INK, 2.5)
    # backwards: the strap + snap gap sits over the forehead, the brim sticks out the back (left)
    d.path(smooth([(262, 284, 'c'), (284, 254), (318, 250), (340, 280, 'c'), (316, 270), (286, 270)]), "#f0e2c8", INK, 2.6)
    d.path("M270 280L334 278", "none", cp[2], 6)
    for x in (282, 296, 310, 324):
        d.circle(x, 279, 2.2, "#efe2c4")
    brim = smooth([(212, 262, 'c'), (178, 254), (140, 262), (122, 280), (140, 290), (190, 286), (214, 284, 'c')])
    d.shaded(brim, cp[1], [(smooth([(120, 282), (214, 278), (214, 292), (130, 294)]), cp[2])], sw=3.2)
    # hair poking out over the forehead under the strap gap
    d.shaded(smooth([(266, 284), (280, 300), (296, 290), (308, 306), (322, 292), (336, 300), (344, 284), (304, 278)]),
             KH[0], [], sw=2.6)


def kenny_body(d, C):
    hd = ("#9a9a94", "#7c7c78", "#62625e", "#bdbdb6")
    sil = body_outline(sh=6, w=6)
    d.shaded(sil, hd[0], [
        (smooth([(60, 560), (140, 560), (168, 700), (176, 900), (60, 900)]), hd[1]),
        (smooth([(470, 610), (530, 640), (536, 900), (480, 900)]), hd[1]),
        (smooth([(404, 540), (474, 560), (512, 604), (468, 598)]), hd[3]),
    ], rim=("#ffe6c0", 0.55, -6, 3, 8))
    sleeve_lines(d)
    # hood bunched round the neck
    hood = smooth([(206, 494), (244, 470), (300, 480), (360, 474), (404, 500), (392, 540), (350, 528), (300, 540),
                   (250, 530), (214, 536)])
    d.shaded(hood, hd[1], [(smooth([(200, 520), (300, 540), (400, 520), (400, 560), (200, 560)]), hd[2], 0.6)], sw=3.4)
    d.line("M232 510C262 528 330 530 380 508", 2.4, op=0.5)
    # drawstrings with metal tips
    for (x0, x1) in ((272, 262), (334, 344)):
        d.path("M%d 536C%d 580 %d 620 %d 660" % (x0, x0 - 4, x1, x1), "none", "#efe7d8", 5)
        d.path("M%d 536C%d 580 %d 620 %d 660" % (x0, x0 - 4, x1, x1), "none", INK, 1.4, op=0.5)
        d.rect(x1 - 4, 656, 8, 16, "#c9c4bb", INK, 1.8, rx=2)
    # kangaroo pocket with a work glove hanging out
    pk = smooth([(206, 790, 'c'), (230, 740), (390, 740), (414, 790, 'c'), (420, 900, 'c'), (200, 900, 'c')])
    d.shaded(pk, hd[0], [(smooth([(200, 840), (420, 840), (420, 900), (200, 900)]), hd[1], 0.6)], sw=3)
    glove = smooth([(370, 760), (404, 748), (420, 790), (414, 840), (398, 836), (396, 800), (384, 806), (380, 780)])
    d.shaded(glove, "#d9b45a", [(smooth([(380, 790), (420, 790), (414, 840), (396, 836)]), "#b8923a")], sw=2.6)
    d.line("M392 772L406 766M396 786L410 780", 1.6, op=0.5)
    # dust smudges from the garage
    for (x, y, rx, ry) in ((170, 700, 22, 12), (440, 650, 16, 9), (250, 860, 26, 10)):
        d.ellipse(x, y, rx, ry, "#6a5a48", op=0.22, rot=-14)
    # chest print: a faded little fishing lure (original)
    d.path(smooth([(286, 620), (330, 610), (346, 628), (328, 642), (290, 640)]), "#b8483c", INK, 2.2, op=0.8)
    d.circle(334, 624, 3, INK, op=0.8)
    d.line("M286 630L268 630M268 630c-6 0 -8 10 -2 12", 2, op=0.7)


KENNY = dict(
    dy=-8, skin=("#efc19e", "#d39b78", "#fcdcc0"), iris="#6a7a52", iris_dark="#2a3420", iris_lt="#9aab7a",
    brow="#4e3320", brow_w=12, jaw=1.0, age=0, blush="#d9806a", blush_k=0.9, neck_w=6, rim="#ffd8a8",
    hairshadow=smooth([(206, 300), (300, 288), (404, 296), (400, 320), (300, 310), (210, 326)]),
    hair_back=kenny_hair_back, body=kenny_body, extras=lambda d, C, e: kenny_cap(d, C),
)


# ============================================================== SAVVY (Rhonda)
RH = ("#2a1c16", "#1a110d", "#4a362c", "#6a5244")


def rhonda_hair_back(d, C):
    d.shaded(smooth([(188, 270), (212, 206), (270, 170), (340, 166), (400, 196), (428, 256), (424, 320), (400, 340),
                     (300, 330), (214, 340), (186, 320)]), RH[1], [], sw=3.6)


def rhonda_hair_front(d, C):
    # cropped natural curls: a rounded mass with a crisp shaped hairline and small coil texture
    outer = [(196, 330, 'c'), (184, 280), (196, 222), (240, 180), (300, 160), (364, 166), (414, 200), (432, 258),
             (424, 312, 'c'), (402, 300), (394, 270), (370, 250), (330, 242), (290, 244), (254, 252), (232, 272),
             (220, 304), (214, 334, 'c')]
    dd = smooth(outer)
    d.shaded(dd, RH[0], [(smooth([(180, 260), (230, 250), (226, 340), (186, 340)]), RH[1]),
                         (smooth([(236, 196), (300, 172), (360, 176), (400, 200), (350, 196), (290, 196), (250, 214)]), RH[3], 0.8)],
             rim=("#e8b088", 0.5, -6, 3, 8))
    coils = ""
    for (x, y) in [(222, 220), (250, 196), (282, 182), (316, 178), (350, 184), (382, 198), (406, 222), (214, 256),
                   (414, 256), (240, 226), (272, 210), (306, 204), (340, 208), (372, 222), (396, 246), (204, 290)]:
        coils += "M%d %dc4 -6 10 -6 12 0c2 6 -6 8 -8 4" % (x, y)
    d.path(coils, "none", RH[3], 2.2, op=0.8)
    d.line("M232 272C250 256 280 248 300 246", 1.8, op=0.5)


def rhonda_glasses(d, C):
    # half-moon readers perched low on the nose, beaded chain to the ear
    fr = "#8a2e3a"
    near = "M236 362C240 384 290 388 300 364Z"
    far = "M334 360C338 380 370 382 378 360Z"
    for p in (near, far):
        d.path(p, "#e8f2f0", INK, 3.4, op=0.55)
        d.path(p, "none", fr, 2.2)
    d.line("M300 364C310 358 324 358 334 360", 3.2)
    d.line("M236 362L214 352", 3.2)
    d.line("M248 372L262 368", 2, col="#ffffff", op=0.8)
    chain = "M214 352C196 400 204 456 250 512" if C.get("full") else "M214 352C200 390 206 430 222 470"
    d.path(chain, "none", "#c9a24a", 2, extra=' stroke-dasharray="2 4"')


def rhonda_earring(d, C):
    d.circle(214, 394, 7, "none", "#d9b45a", 3)


def rhonda_body(d, C):
    dn = ("#6f8fb0", "#56789a", "#41607e", "#9ab4cc")
    vs = ("#3f5a45", "#30483a", "#243a2e", "#5f7a62")
    sil = body_outline(sh=2, w=2)
    d.shaded(sil, dn[0], [(smooth([(60, 560), (140, 560), (168, 700), (176, 900), (60, 900)]), dn[1]),
                          (smooth([(470, 610), (530, 640), (536, 900), (480, 900)]), dn[1])], rim=("#e0f0ff", 0.4, -6, 3, 8))
    sleeve_lines(d)
    # shirt collar points + placket
    d.shaded(smooth([(244, 494, 'c'), (226, 534), (240, 566, 'c'), (276, 548), (298, 520, 'c')]), dn[3], [], sw=3)
    d.shaded(smooth([(298, 520, 'c'), (330, 546), (366, 560, 'c'), (376, 524), (356, 498, 'c')]), dn[3], [], sw=3)
    d.line("M300 524L304 900", 2.4, op=0.6)
    for y in (600, 680, 760, 840):
        d.circle(304, y, 4, "#f0ece4", INK, 1.6)
    # quilted vest panels
    vl = smooth([(236, 520, 'c'), (190, 536), (150, 560), (140, 620), (150, 760), (160, 900, 'c'), (282, 900, 'c'),
                 (276, 760), (268, 640), (254, 566, 'c')])
    vr = smooth([(366, 520, 'c'), (346, 600), (336, 700), (334, 800), (336, 900, 'c'), (462, 900, 'c'), (470, 760),
                 (474, 640), (462, 576), (420, 544)])
    for v in (vl, vr):
        d.shaded(v, vs[0], [(smooth([(130, 560), (190, 560), (200, 900), (130, 900)]), vs[1]),
                            (smooth([(420, 560), (480, 580), (480, 900), (440, 900)]), vs[1])], sw=3.4,
                 rim=("#d0e8c8", 0.4, -5, 3, 6))
    q = ""
    for y in range(600, 900, 46):
        q += "M150 %dC190 %d 240 %d 278 %d" % (y, y + 6, y + 6, y)
        q += "M338 %dC380 %d 430 %d 470 %d" % (y, y + 6, y + 6, y)
    d.path(q, "none", INK, 2, op=0.45)
    d.path(q.replace("C", "C").replace("M150", "M152").replace("M338", "M340"), "none", vs[3], 1.4, op=0.35)
    # yellow tape measure draped round the neck (signature)
    tape_l = "M248 498C232 560 226 640 232 720"
    tape_r = "M354 500C372 560 380 640 376 716"
    for t in (tape_l, tape_r):
        d.path(t, "none", INK, 17)
        d.path(t, "none", "#e8c04a", 12)
        d.path(t, "none", INK, 1.4, op=0.6, extra=' stroke-dasharray="1 7"')
    d.rect(222, 714, 20, 22, "#c9c4bb", INK, 2.2, rx=2)
    d.rect(366, 710, 20, 22, "#c9c4bb", INK, 2.2, rx=2)
    # a pencil in the vest pocket
    d.path(poly([(410, 640), (418, 640), (420, 700), (412, 700)]), "#e0a33f", INK, 2)
    d.path(poly([(410, 640), (418, 640), (414, 626)]), "#f0d8b0", INK, 1.6)
    d.path(poly([(392, 676), (448, 670), (452, 720), (396, 726)]), vs[1], INK, 2.4)


RHONDA = dict(
    dy=-4, skin=("#9a6142", "#7a462e", "#bf8462"), iris="#4a2e1e", iris_dark="#1c100a", iris_lt="#7a5a40",
    brow="#1a110d", brow_w=9, jaw=0.9, age=2, blush="#b5574a", blush_k=0.6, rim="#ffc48a", lips="#7a3a32",
    lips2="#5a2a24",
    hairshadow=smooth([(214, 300), (250, 260), (300, 246), (370, 254), (400, 292), (380, 286), (330, 262), (270, 266), (226, 318)]),
    hair_back=rhonda_hair_back, hair_front=rhonda_hair_front, body=rhonda_body, earring=rhonda_earring,
    extras=lambda d, C, e: rhonda_glasses(d, C),
)


# ============================================================== FLAKY (Skye)
SH = ("#5a3a2c", "#3e271d", "#7a5442", "#d98aa8")


def skye_hair_back(d, C):
    d.shaded(smooth([(196, 262), (226, 206), (290, 184), (356, 188), (404, 222), (418, 280), (410, 330), (300, 320),
                     (220, 330), (194, 320)]), SH[1], [], sw=3.5)
    # loose strands down the nape
    d.path("M210 330C200 370 206 410 196 440M222 336C220 380 228 420 220 452", "none", SH[1], 8)
    d.path("M210 330C200 370 206 410 196 440M222 336C220 380 228 420 220 452", "none", INK, 1.6, op=0.6)


def skye_hair_front(d, C):
    # pulled-back hair, curtain fringe, and a big messy top bun with faded pink ends
    pts = [(198, 334, 'c'), (190, 280), (210, 222), (256, 192), (310, 182), (364, 192), (402, 222), (416, 270),
           (408, 314, 'c'), (390, 290), (360, 266), (330, 258), (300, 270), (282, 290), (262, 268), (236, 276),
           (222, 304), (214, 336, 'c')]
    d.shaded(smooth(pts), SH[0], [(smooth([(188, 280), (228, 270), (228, 340), (190, 344)]), SH[1]),
                                  (smooth([(250, 206), (310, 192), (360, 200), (330, 214), (276, 214)]), SH[2])],
             rim=("#ffd0b0", 0.5, -6, 3, 8))
    d.line("M300 270C290 240 300 210 320 192M300 270C318 240 350 226 380 222", 2.2, op=0.5)
    bun = smooth([(250, 186), (240, 140), (262, 104), (304, 90), (348, 100), (370, 132), (364, 172), (330, 190), (290, 194)])
    d.shaded(bun, SH[0], [(smooth([(300, 90), (360, 96), (376, 140), (340, 120), (300, 110)]), SH[3]),
                          (smooth([(240, 150), (280, 170), (300, 200), (240, 196)]), SH[1])], sw=3.6)
    d.path("M262 150C280 120 320 112 344 134M272 170C300 150 330 150 352 166M300 96C292 110 290 130 300 146",
           "none", INK, 2, op=0.55)
    # stray wisps
    if not C.get("full"):
        d.path("M346 104C364 84 384 90 386 72M262 110C248 92 236 96 226 84M370 160C392 160 400 176 412 172", "none", INK, 2.2)
    # scrunchie
    d.path(smooth([(252, 180), (290, 194), (336, 188), (360, 172), (352, 196), (300, 208), (256, 198)]), "#8fa58a", INK, 2.6)


def skye_earbud(d, C):
    d.ellipse(214, 384, 9, 11, "#f6f4ef", INK, 2.4)
    d.path("M214 395C212 420 222 450 236 470", "none", "#f6f4ef", 3)
    d.circle(216, 380, 3, "#c8c4bc")


def skye_body(d, C):
    sw = ("#a99ac8", "#8a7aae", "#6f5f94", "#c8bce0")
    sil = smooth([(242, 500), (176, 524), (108, 556), (66, 604), (52, 670), (58, 780), (70, 900, 'c'), (542, 900, 'c'),
                  (552, 780), (550, 670), (530, 606), (486, 560), (424, 530), (360, 502)])
    d.shaded(sil, sw[0], [(smooth([(40, 560), (130, 560), (160, 700), (170, 900), (40, 900)]), sw[1]),
                          (smooth([(470, 610), (550, 640), (556, 900), (480, 900)]), sw[1]),
                          (smooth([(404, 536), (480, 556), (520, 604), (470, 598)]), sw[3])],
             rim=("#fff0e0", 0.5, -6, 3, 8))
    d.line("M122 610C134 690 146 790 158 900", 3)
    d.line("M490 610C484 690 478 790 470 900", 3)
    # slouchy wide neckline slipping off one shoulder, tank strap underneath
    nk = smooth([(222, 500), (300, 540), (380, 506), (392, 520), (300, 566), (210, 520)])
    d.shaded(nk, sw[2], [], sw=3.2)
    d.path("M372 520L380 560", "none", "#2a2a2e", 7)
    # big faded varsity-ish print (original: a crescent moon + 'zzz')
    d.path("M282 650C262 680 280 724 320 724C300 714 292 686 306 660C298 652 290 650 282 650Z", "#f4ead7", INK, 2.6, op=0.85)
    d.path("M330 652h16l-16 18h16M350 628h12l-12 14h12", "none", "#f4ead7", 3.2, op=0.85)
    # crumpled sleeve folds
    for s in ("M90 700C106 712 124 714 140 708", "M86 780C104 792 124 794 144 786", "M520 700C504 712 486 714 470 708"):
        d.line(s, 2.2, op=0.45)
    d.path("M236 470C242 520 250 560 256 600", "none", "#f6f4ef", 3)   # earbud wire continuing down
    d.path("M256 600C262 640 270 660 268 700", "none", "#f6f4ef", 3)


SKYE = dict(
    dy=-10, skin=("#f3cdb0", "#dba98a", "#ffe6d2"), iris="#5a7a8e", iris_dark="#22323e", iris_lt="#9ab8c8",
    brow="#4a3024", brow_w=8, jaw=0.4, age=0, blush="#e08a7a", blush_k=1.0, rim="#ffd8b0", freckles=True,
    lashes=True,
    hairshadow=smooth([(216, 300), (260, 272), (300, 276), (360, 264), (398, 300), (380, 296), (330, 276), (270, 286), (226, 318)]),
    hair_back=skye_hair_back, hair_front=skye_hair_front, body=skye_body, earring=skye_earbud,
    expr_override={"neutral": dict(lid=(0.72, 0.78, 1.0), look=(5, 3))},
)


# ============================================================== SCAMMER (Dex)
DH = ("#1e1612", "#120c09", "#3a2c24", "#5a4a40")


def dex_hair_back(d, C):
    d.shaded(smooth([(196, 252), (230, 204), (300, 184), (370, 192), (410, 230), (418, 290), (404, 320), (300, 312),
                     (220, 330), (194, 310)]), DH[1], [], sw=3.5)


def dex_hair_front(d, C):
    # combed straight back with product: glossy streaks, sharp fade at the temple
    pts = [(204, 320, 'c'), (196, 270), (214, 220), (258, 186), (316, 174), (372, 184), (408, 216), (418, 262),
           (410, 300, 'c'), (396, 282), (380, 262), (352, 250), (316, 246), (282, 250), (254, 262), (236, 282),
           (226, 310, 'c')]
    d.shaded(smooth(pts), DH[0], [(smooth([(190, 260), (234, 250), (232, 330), (196, 330)]), DH[2], 0.8)],
             rim=("#ffd0a0", 0.4, -6, 3, 8))
    d.path("M250 256C280 220 330 200 396 214M262 244C300 214 340 204 384 206M240 270C268 236 310 222 360 226",
           "none", DH[3], 3, op=0.9)
    d.path("M276 232C310 210 350 204 380 210", "none", "#ffffff", 2, op=0.35)


def dex_shades(d, C):
    # sunglasses pushed up on the head (mirrored lenses)
    for p in ("M238 214C240 196 286 190 294 208C298 226 252 236 238 214Z", "M318 202C320 186 362 182 368 198C370 214 330 222 318 202Z"):
        d.path(p, "#2a3440", INK, 3.4)
        d.path(p, d.lingrad([(0, "#7fb2d9", 0.8), (1, "#2a3440", 0)]), op=0.8)
    d.line("M294 206C302 198 312 198 318 202", 3.4)
    d.line("M238 214C222 226 210 244 204 262", 3.4)
    d.line("M248 210L262 204M326 198L338 194", 2.2, col="#ffffff", op=0.8)


def dex_body(d, C):
    pl = ("#e08a78", "#c06e5e", "#a05a4c", "#f4ac98")
    pv = ("#2a2a30", "#1c1c22", "#121216", "#4a4a54")
    sil = body_outline(sh=-2, w=8)
    d.shaded(sil, pl[0], [(smooth([(60, 560), (140, 560), (168, 700), (176, 900), (60, 900)]), pl[1]),
                          (smooth([(470, 610), (530, 640), (536, 900), (480, 900)]), pl[1])], rim=("#ffe0c8", 0.5, -6, 3, 8))
    sleeve_lines(d)
    # popped polo collar
    d.shaded(smooth([(240, 492, 'c'), (214, 524), (226, 572, 'c'), (270, 544), (296, 516, 'c')]), pl[3], [], sw=3)
    d.shaded(smooth([(300, 516, 'c'), (336, 546), (380, 566, 'c'), (390, 520), (362, 494, 'c')]), pl[3], [], sw=3)
    # gold chain + pendant
    d.path("M252 506C266 560 336 566 352 508", "none", INK, 6)
    d.path("M252 506C266 560 336 566 352 508", "none", "#e8c04a", 3.6)
    d.path("M252 506C266 560 336 566 352 508", "none", "#fff2b0", 1.2, extra=' stroke-dasharray="3 3"')
    # puffer vest
    vl = smooth([(232, 520, 'c'), (186, 540), (140, 566), (126, 630), (136, 760), (146, 900, 'c'), (290, 900, 'c'),
                 (284, 760), (276, 650), (256, 570, 'c')])
    vr = smooth([(362, 520, 'c'), (346, 600), (334, 700), (330, 800), (330, 900, 'c'), (474, 900, 'c'), (484, 760),
                 (486, 640), (470, 576), (424, 544)])
    for v in (vl, vr):
        d.shaded(v, pv[0], [(smooth([(120, 560), (180, 560), (190, 900), (120, 900)]), pv[1]),
                            (smooth([(430, 560), (490, 580), (490, 900), (450, 900)]), pv[1])], sw=3.6,
                 rim=("#a8b4c8", 0.45, -5, 3, 6))
    q = ""
    hl = ""
    for y in range(596, 900, 52):
        q += "M136 %dC180 %d 240 %d 284 %d" % (y, y + 10, y + 10, y)
        q += "M332 %dC380 %d 440 %d 484 %d" % (y, y + 10, y + 10, y)
        hl += "M150 %dC190 %d 240 %d 276 %d" % (y + 26, y + 18, y + 18, y + 26)
        hl += "M344 %dC390 %d 440 %d 474 %d" % (y + 26, y + 18, y + 18, y + 26)
    d.path(q, "none", INK, 2.6, op=0.7)
    d.path(hl, "none", pv[3], 5, op=0.6)
    d.path("M286 560L290 900M334 560L332 900", "none", "#9a9aa4", 2.2, extra=' stroke-dasharray="3 3"')
    # phone face-down in hand? -> car key fob clipped on the vest
    d.circle(452, 640, 9, "none", "#c9c4bb", 3)
    d.path(poly([(444, 650), (462, 650), (466, 690), (440, 690)]), "#2a2a30", INK, 2.4)
    d.circle(453, 664, 4, "#b84a3a")


DEX = dict(
    dy=-12, skin=("#d9a37a", "#b9805a", "#efc29c"), iris="#3a2a1c", iris_dark="#140c06", iris_lt="#6a5040",
    brow="#1e1612", brow_w=10, jaw=1.1, age=1, blush="#c8705e", blush_k=0.5, rim="#ffcc98",
    hairshadow=smooth([(210, 290), (260, 262), (316, 250), (380, 262), (408, 296), (390, 290), (340, 270), (270, 274), (222, 306)]),
    hair_back=dex_hair_back, hair_front=dex_hair_front, body=dex_body, extras=lambda d, C, e: dex_shades(d, C),
    expr_override={"neutral": dict(brow=(4, -6, -2), mouth="smile", lid=(0.8, 0.9, 0.5), blush=0.2)},
)


# ============================================================== SENTIMENTAL (Marjorie)
MH = ("#efebe6", "#c8c2bc", "#a8a29c", "#ffffff")


def marj_hair_back(d, C):
    d.shaded(smooth([(188, 270), (214, 210), (280, 176), (350, 180), (408, 214), (428, 280), (424, 350), (400, 380),
                     (300, 360), (214, 370), (186, 330)]), MH[1], [], sw=3.6)


def marj_hair_front(d, C):
    # soft set curls: scalloped outline, little ring curls
    bumps = [(190, 340), (186, 300), (192, 262), (210, 228), (238, 200), (272, 182), (310, 174), (348, 178), (384, 192),
             (412, 220), (428, 256), (432, 296), (428, 334)]
    for (x, y) in bumps:
        d.circle(x, y, 15, MH[0], INK, 3.4)
    outer = [(196, 360, 'c'), (180, 320), (184, 270), (204, 226), (240, 192), (290, 172), (346, 174), (394, 196),
             (424, 238), (432, 292), (426, 344, 'c'), (410, 330), (402, 300), (388, 276), (360, 262), (332, 252),
             (300, 252), (270, 260), (246, 274), (230, 300), (222, 336), (216, 366, 'c')]
    d.shaded(smooth(outer), MH[0], [(smooth([(176, 300), (226, 290), (226, 370), (186, 370)]), MH[1]),
                                    (smooth([(396, 260), (432, 270), (430, 350), (404, 330)]), MH[1]),
                                    (smooth([(240, 200), (300, 178), (360, 184), (330, 200), (270, 210)]), MH[3])],
             rim=("#fff0d8", 0.6, -6, 3, 8))
    rings = ""
    for (x, y, r) in [(214, 244, 13), (244, 214, 14), (280, 196, 14), (318, 190, 14), (356, 196, 14), (390, 216, 14),
                      (410, 250, 13), (198, 286, 12), (420, 290, 12), (262, 248, 12), (300, 236, 12), (340, 236, 12),
                      (376, 248, 12), (200, 330, 11), (418, 326, 11), (232, 270, 10)]:
        rings += "M%d %da%d %d 0 0 1 %d 0" % (x - r * 0.6, y, r * 0.6, r * 0.6, r * 1.2)
    d.path(rings.replace("a", "a").replace(" 0 1 1 ", " 0 1 1 "), "none", MH[2], 2.2, op=0.6)


def marj_glasses(d, C):
    fr = "#b0907a"
    d.circle(268, 352, 30, "#f0f6f4", INK, 3.4, op=0.35)
    d.ellipse(352, 350, 22, 27, "#f0f6f4", INK, 3.4, op=0.35)
    d.circle(268, 352, 30, "none", fr, 2.2)
    d.ellipse(352, 350, 22, 27, "none", fr, 2.2)
    d.line("M298 348C310 340 322 340 330 346", 3.2)
    d.line("M238 348L214 340", 3.2)
    d.line("M250 336L262 328M340 334L348 330", 2.2, col="#ffffff", op=0.85)


def marj_earring(d, C):
    d.circle(214, 396, 6, "#f6f1ea", INK, 2)
    d.circle(212, 394, 2, "#ffffff")


def marj_body(d, C):
    bl = ("#f2e6d8", "#dccab4")
    sl = ("#9a8ab8", "#7e6ea0", "#64578a", "#b8aad0")
    sil = body_outline(sh=10, w=-2)
    d.shaded(sil, bl[0], [(smooth([(60, 560), (140, 560), (168, 700), (176, 900), (60, 900)]), bl[1])], rim=("#fff4e0", 0.4, -6, 3, 8))
    # floral print on the blouse
    cid = d.clip(sil)
    d.begin(clip=cid)
    fl = ""
    lv = ""
    for (x, y) in [(260, 600), (330, 640), (290, 700), (250, 780), (340, 760), (300, 850), (230, 660), (360, 820)]:
        for k in range(5):
            import math
            a = k * 1.2566
            fl += "M%d %dh.5" % (x + 7 * math.cos(a), y + 7 * math.sin(a))
        lv += "M%d %dq8 -10 16 -4" % (x + 6, y + 10)
    d.path(fl, "none", "#d9808a", 8, op=0.85)
    d.path(lv, "none", "#8fa58a", 3, op=0.9)
    d.end()
    # rounded Peter Pan collar
    d.shaded(smooth([(236, 496), (268, 520), (300, 530), (282, 556), (240, 548), (222, 520)]), "#ffffff", [], sw=3)
    d.shaded(smooth([(300, 530), (336, 520), (366, 498), (382, 520), (360, 548), (318, 556)]), "#ffffff", [], sw=3)
    # pearls
    for i in range(13):
        t = i / 12.0
        x = 246 + 108 * t
        y = 540 + 34 * (1 - (2 * t - 1) ** 2)
        d.circle(x, y, 6, "#f8f4ee", INK, 1.6)
        d.circle(x - 2, y - 2, 1.8, "#ffffff")
    # knitted shawl over the shoulders, ends crossing at the front
    shawl_l = smooth([(232, 504), (176, 520), (110, 552), (78, 610), (74, 700), (96, 760), (180, 780), (250, 740),
                      (300, 700), (270, 640), (250, 580)])
    shawl_r = smooth([(368, 506), (430, 524), (494, 558), (526, 614), (530, 700), (510, 770), (430, 790), (360, 760),
                      (320, 700), (350, 640), (362, 580)])
    for s in (shawl_l, shawl_r):
        d.shaded(s, sl[0], [(smooth([(60, 600), (140, 600), (160, 790), (60, 790)]), sl[1]),
                            (smooth([(470, 600), (540, 620), (540, 790), (470, 790)]), sl[1]),
                            (smooth([(130, 548), (200, 530), (170, 580)]), sl[3])], sw=3.6, rim=("#f0e8ff", 0.5, -5, 3, 6))
    knit = ""
    for x in range(90, 520, 22):
        if 260 < x < 340:
            continue
        for y in range(580, 770, 26):
            knit += "M%d %dl6 8l6 -8" % (x, y)
    cid2 = d.clip(shawl_l + shawl_r)
    d.begin(clip=cid2)
    d.path(knit, "none", sl[2], 2, op=0.55)
    d.end()
    # fringe
    fr = "".join("M%d %dl-2 22" % (x, 760 + (x - 100) * 0.1) for x in range(110, 250, 12))
    fr += "".join("M%d %dl2 22" % (x, 790 - (x - 360) * 0.12) for x in range(370, 500, 12))
    d.path(fr, "none", sl[2], 3)


MARJ = dict(
    dy=-2, skin=("#f0c8aa", "#d6a488", "#fde0cc"), iris="#5a7a9a", iris_dark="#22323e", iris_lt="#9ab8d0",
    brow="#a8a29c", brow_w=7, jaw=0.8, age=3, blush="#e0807a", blush_k=1.2, rim="#ffe0c0", lips="#c06a6a",
    lips2="#a05050",
    hairshadow=smooth([(220, 320), (250, 276), (300, 256), (370, 266), (404, 310), (386, 300), (330, 272), (270, 280), (230, 336)]),
    hair_back=marj_hair_back, hair_front=marj_hair_front, body=marj_body, earring=marj_earring,
    extras=lambda d, C, e: marj_glasses(d, C),
)

SELLERS = {
    "clueless": ("kenny", KENNY, dict(fj=(388, 432), ch=(328, 472), cw=16, nj=(242, 450), cheek=0, ew=1.0, eh=1.0, tilt=2,
                                     ir=13.5, bw=11, arch=4, bstyle="thick", nw=1.15, nt=-1, ny=2, mw=1.05, lf=1.0), (1.0, 1.02)),
    "savvy": ("rhonda", RHONDA, dict(fj=(384, 430), ch=(326, 468), cw=12, nj=(246, 448), cheek=1, ew=1.0, eh=0.9, tilt=-2,
                                    ir=13, hood=1, bw=8, arch=8, bstyle="sharp", nw=1.25, nt=-2, ny=1, mw=1.04, lf=1.3,
                                    age=2), (0.98, 1.02)),
    "flaky": ("skye", SKYE, dict(fj=(380, 426), ch=(324, 464), cw=11, nj=(250, 446), cheek=-1, ew=1.04, eh=1.0, tilt=-1,
                                 ir=14, bw=7.5, arch=5, nw=0.95, nt=-3, ny=0, mw=0.96, lf=1.15), (0.95, 0.98)),
    "scammer": ("dex", DEX, dict(fj=(392, 432, 'c'), ch=(326, 474), cw=18, nj=(238, 450, 'c'), cheek=0, ew=0.96, eh=0.86,
                                 tilt=3, ir=12.5, bw=10, arch=7, bstyle="sharp", nw=1.1, nt=3, ny=1, bump=1, mw=1.0, lf=0.95,
                                 age=1), (1.04, 1.02)),
    "sentimental": ("marjorie", MARJ, dict(fj=(386, 438), ch=(322, 468), cw=15, nj=(242, 448), cheek=5, ew=0.98, eh=0.9,
                                           tilt=-3, ir=12.5, hood=2, bw=6, arch=10, nw=1.0, nt=-2, ny=2, mw=0.92,
                                           lf=1.0, age=3), (0.98, 0.98)),
}


def main(only=None):
    for persona, (cid, C, shape, hs) in SELLERS.items():
        if only and persona not in only:
            continue
        F.SHAPES[cid] = shape
        F.H_SCALE[cid] = hs
        os.makedirs(os.path.join(OUT, persona), exist_ok=True)
        for e in EXPRS:
            s = G.build(cid, C, e)
            with open(os.path.join(OUT, persona, e + ".svg"), "w") as fh:
                fh.write(s)
            if len(s) > 60000:
                print("WARNING too big", persona, e, len(s))
        print(persona, "ok", len(s))


if __name__ == "__main__":
    main(sys.argv[1:] or None)
