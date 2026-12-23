"""The redesigned cast: whole figures from the crown to mid-thigh on a 900x1400 canvas, facing the viewer's
right in 3/4 view. Each (character, pose, face) is composed here and written out as ONE flat SVG.

Heads (hair, face, hats, glasses) come from cast.py / face.py; everything below the chin is drawn here with
the arms, hands and torso designed together per pose (rig.py).
"""
import math
from svglib import Doc, smooth, poly, INK, f
import face as F
import rig as R
from rig import Arm, add, lerp
from cast import CAST, DOT, BENNY, VIVIAN

W, H = 900, 1400
HK = 0.93                      # head scale against the old portraits (body proportions ~6.7 heads)
HX, HY = 452 - 306 * HK, 304 - 352 * HK


def line(d, pts, sw=2.4, op=None, col=INK):
    d.path(smooth(pts, False), "none", col, sw, op)


# --------------------------------------------------------------------------- neck
def neck(d, C, w=0):
    sk = C["skin"]
    p = smooth([(412 - w, 350, 'c'), (411 - w, 420), (398 - w, 470), (372 - w, 505, 'c'), (560, 505, 'c'), (512 + w, 470), (504 + w, 420), (500 + w, 370, 'c')])
    d.path(p, sk[0])
    cid = d.clip(p)
    d.begin(clip=cid)
    d.path(smooth([(390, 340), (520, 350), (512, 400), (478, 432), (440, 440), (424, 470), (380, 520)]), sk[1])
    d.end()
    line(d, [(412 - w, 372), (411 - w, 420), (398 - w, 470), (380 - w, 498)], 4)
    line(d, [(503 + w, 392), (504 + w, 420), (512 + w, 470), (530, 495)], 4)
    line(d, [(424, 440), (446, 470), (468, 492)], 2, 0.3)
    if C.get("age", 0) >= 2:
        line(d, [(430, 428), (456, 436), (486, 432)], 1.7, 0.28)


# --------------------------------------------------------------------------- DOT
CARD = ("#8fa58a", "#6f8a6c", "#4f6a52", "#b3c5aa")
BLOUSE = ("#f4ead7", "#ddcbab")
SKIRT = ("#6b4a5e", "#523647", "#3e2735", "#8a667a")


def dot_torso(d, C, pose):
    # skirt first: it carries on past the bottom of the picture
    sk = SKIRT
    s = smooth([(338, 1040, 'c'), (306, 1130), (296, 1260), (288, 1400, 'c'), (650, 1400, 'c'), (638, 1260), (622, 1130), (600, 1040, 'c')])
    d.shaded(s, sk[0], [(smooth([(270, 1040), (370, 1040), (376, 1200), (372, 1420), (270, 1420)]), sk[1]),
                        (smooth([(470, 1080), (492, 1200), (500, 1420), (462, 1420), (466, 1240)]), sk[1], 0.8),
                        (smooth([(560, 1090), (590, 1200), (600, 1420), (570, 1420), (566, 1240)]), sk[3], 0.55)])
    for a, b, c in (((392, 1100), (396, 1240), (386, 1400)), ((470, 1100), (478, 1250), (474, 1400)), ((548, 1100), (562, 1240), (570, 1400))):
        line(d, [a, b, c], 2.6, 0.55)
    # blouse in the opening of the cardigan
    b = smooth([(400, 470, 'c'), (470, 505), (538, 474, 'c'), (560, 640), (556, 900, 'c'), (420, 900, 'c'), (396, 640)])
    d.shaded(b, BLOUSE[0], [(smooth([(392, 500), (446, 540), (470, 700), (474, 920), (392, 920)]), BLOUSE[1], 0.75)], stroke=None)
    line(d, [(482, 520), (488, 700), (488, 880)], 2.2, 0.5)
    for y in (566, 640, 716):
        d.circle(487, y, 5.5, "#fffaf0", INK, 2)
    line(d, [(520, 600), (510, 660), (514, 720)], 2, 0.3)
    c = CARD
    near = smooth([(410, 452, 'c'), (372, 482), (318, 500), (282, 530), (276, 600), (322, 660), (344, 760), (346, 850), (328, 950), (312, 1040),
                   (310, 1096, 'c'), (400, 1108), (489, 1104, 'c'), (488, 960), (484, 860), (466, 740), (436, 600), (414, 500)])
    d.shaded(near, c[0], [
        (smooth([(270, 560), (352, 600), (384, 760), (386, 880), (366, 1000), (364, 1120), (280, 1120), (290, 900)]), c[1]),
        (smooth([(452, 640), (490, 840), (494, 1110), (464, 1110), (462, 900), (440, 700)]), c[1], 0.8),
        (smooth([(330, 508), (392, 484), (396, 520), (352, 548)]), c[3], 0.6)], sw=4)
    far = smooth([(530, 455, 'c'), (556, 482), (596, 496), (632, 526), (638, 600), (620, 660), (606, 760), (600, 850), (612, 950), (624, 1040),
                  (626, 1092, 'c'), (560, 1106), (489, 1104, 'c'), (489, 960), (490, 850), (500, 740), (522, 600), (532, 500)])
    d.shaded(far, c[0], [
        (smooth([(488, 800), (516, 760), (524, 900), (522, 1110), (486, 1110)]), c[1], 0.75),
        (smooth([(590, 660), (640, 640), (640, 1110), (606, 1110), (596, 950), (584, 820)]), c[1], 0.6),
        (smooth([(556, 500), (600, 508), (626, 540), (600, 560), (566, 540)]), c[3], 0.8)], rim=("#e8e3a8", 0.5, -6, 3, 8), sw=4)
    # ribbed button band, both edges of the V and down the front
    band_l = smooth([(410, 456, 'c'), (416, 500), (438, 600), (468, 740), (487, 860), (490, 1104, 'c'), (470, 1106, 'c'), (467, 870), (449, 745), (419, 605), (399, 505), (396, 468, 'c')])
    band_r = smooth([(530, 456, 'c'), (532, 500), (522, 600), (500, 740), (489, 860), (490, 1104, 'c'), (511, 1105, 'c'), (510, 862), (521, 745), (542, 605), (551, 505), (546, 470, 'c')])
    d.path(band_l, c[2], INK, 3)
    d.path(band_r, c[1], INK, 3)
    for y in (884, 958, 1032):
        d.circle(500, y, 8.5, "#c9a24a", INK, 2.6)
        d.circle(498, y - 2, 2.6, "#f3dc9a")
    # hem rib + waist drape
    line(d, [(312, 1068), (400, 1080), (489, 1077)], 2.4, 0.6)
    line(d, [(511, 1078), (570, 1077), (625, 1066)], 2.4, 0.6)
    for x in range(326, 620, 17):
        if 462 < x < 518:
            continue
        d.line("M%d %dL%d %d" % (x, 1074 + (6 if 380 < x < 580 else 0), x, 1096 + (6 if 380 < x < 580 else 0)), 1.5, op=0.35)
    line(d, [(352, 840), (386, 856), (430, 846)], 2.3, 0.4)
    line(d, [(356, 874), (400, 896), (452, 880)], 2.3, 0.35)
    line(d, [(596, 836), (566, 852), (536, 846)], 2.3, 0.4)
    # pocket with a folded hankie
    pk = smooth([(352, 960, 'c'), (432, 968, 'c'), (430, 1046), (396, 1054), (350, 1044)])
    d.path(smooth([(368, 966, 'c'), (376, 938, 'c'), (396, 950, 'c'), (412, 934, 'c'), (418, 970, 'c')]), "#f8f2e6", INK, 2.6)
    d.path(pk, c[0], INK, 2.8)
    line(d, [(352, 974), (392, 982), (432, 981)], 2, 0.45)


def dot_front(d, C, pose):
    # collar, then her loupe on its chain
    b = BLOUSE
    d.shaded(smooth([(404, 446, 'c'), (384, 478), (392, 512), (424, 526), (458, 512), (474, 484, 'c'), (440, 474)]), b[0], [("M380 494L470 502L462 530L380 530Z", b[1])], sw=3.4)
    d.shaded(smooth([(474, 484, 'c'), (482, 512), (512, 526), (546, 512), (552, 480), (528, 450, 'c'), (504, 474)]), b[0], [("M476 508L556 494L552 530L480 530Z", b[1])], sw=3.4)
    if pose == "special":
        return
    for p in ([(424, 524), (438, 620), (462, 690), (478, 722)], [(524, 524), (518, 620), (500, 690), (486, 722)]):
        line(d, p, 5.5, 0.55)
        d.path(smooth(p, False), "none", "#d6b056", 3.2, extra=' stroke-dasharray="3 5"')
    loupe(d, 482, 756, 1.0)


def loupe(d, x, y, s, ang=0):
    d.begin(transform="translate(%s %s) rotate(%s) scale(%s)" % (f(x), f(y), f(ang), s))
    d.rect(-7, -40, 14, 16, "#c9a24a", INK, 2.6, rx=4)
    d.circle(0, 0, 28, "#c9a24a", INK, 3)
    g = d.lingrad([(0, "#eef6f3"), (1, "#8fb7b5")], 0, 0, 1, 1)
    d.circle(0, 0, 20, g, INK, 2.5)
    d.path("M-12 -7C-10 -14 -4 -18 4 -18", "none", "#ffffff", 3.6, op=0.9)
    d.end()


def glass(d):
    """Dot's loupe held up by its handle (grip frame: the handle runs along local y)."""
    d.rect(55, -64, 15, 104, "#8a5a34", INK, 3, rx=7)
    d.rect(53, -74, 19, 16, "#c9a24a", INK, 2.8, rx=4)
    d.circle(62.5, -116, 45, "#c9a24a", INK, 3.4)
    g = d.lingrad([(0, "#eef6f3", 0.95), (1, "#8fb7b5", 0.95)], 0, 0, 1, 1)
    d.circle(62.5, -116, 35, g, INK, 2.6)
    d.path("M40 -128C44 -142 56 -148 70 -146", "none", "#ffffff", 5, op=0.9)


# --------------------------------------------------------------------------- BENNY
BJ = ("#d1a84c", "#a8822f", "#7f5f22", "#ebcd7c")
NAVY = ("#2b3a4c", "#1d2836")
JEAN = ("#4a627c", "#364a61", "#26364a", "#6f8aa5")


def benny_torso(d, C, pose):
    j = JEAN
    s = smooth([(318, 980, 'c'), (300, 1100), (296, 1250), (300, 1400, 'c'), (462, 1400, 'c'), (474, 1230), (478, 1190), (486, 1230), (500, 1400, 'c'),
                (652, 1400, 'c'), (650, 1250), (642, 1100), (630, 980, 'c')])
    d.shaded(s, j[0], [(smooth([(280, 980), (366, 980), (360, 1200), (372, 1420), (280, 1420)]), j[1]),
                       (smooth([(486, 1090), (520, 1200), (536, 1420), (490, 1420), (478, 1200)]), j[1], 0.85),
                       (smooth([(590, 1060), (616, 1200), (620, 1420), (596, 1420), (590, 1240)]), j[3], 0.5)])
    line(d, [(488, 1050), (490, 1130), (478, 1192)], 2.6, 0.7)
    line(d, [(330, 1050), (356, 1092), (400, 1050)], 2.6, 0.7)
    line(d, [(478, 1192), (440, 1210), (404, 1206)], 2.3, 0.45)
    line(d, [(478, 1192), (530, 1212), (560, 1204)], 2.3, 0.45)
    # tee
    t = smooth([(396, 470, 'c'), (470, 512), (545, 474, 'c'), (572, 700), (566, 1030, 'c'), (410, 1030, 'c'), (396, 700)])
    d.shaded(t, "#f6efe2", [(smooth([(380, 500), (440, 540), (462, 720), (456, 1040), (380, 1040)]), "#e0d2ba", 0.9)], stroke=None)
    d.circle(500, 668, 26, "#e0a64a", INK, 2.8)
    d.path("M456 706C478 684 498 694 516 682C532 674 544 684 550 704Z", "#2f6f73", INK, 2.8)
    line(d, [(470, 800), (500, 812), (540, 802)], 2.2, 0.3)
    line(d, [(462, 900), (500, 920), (546, 906)], 2.2, 0.3)
    c = BJ
    near = smooth([(400, 462, 'c'), (352, 486), (290, 504), (248, 536), (244, 620), (296, 690), (310, 790), (304, 900), (296, 992, 'c'),
                   (380, 1004), (446, 1002, 'c'), (448, 860), (440, 720), (424, 580), (404, 500)])
    d.shaded(near, c[0], [
        (smooth([(230, 560), (322, 620), (352, 780), (350, 1010), (280, 1010), (290, 800)]), c[1]),
        (smooth([(420, 620), (456, 760), (456, 1010), (426, 1010), (428, 820), (410, 680)]), c[1], 0.85),
        (smooth([(300, 512), (384, 484), (394, 520), (330, 552)]), c[3], 0.65)], sw=4)
    far = smooth([(540, 466, 'c'), (582, 486), (630, 502), (668, 534), (674, 620), (652, 690), (646, 790), (650, 900), (656, 990, 'c'),
                  (600, 1002), (548, 1003, 'c'), (550, 860), (554, 720), (552, 580), (546, 500)])
    d.shaded(far, c[0], [
        (smooth([(546, 640), (574, 700), (578, 1010), (544, 1010)]), c[1], 0.8),
        (smooth([(622, 690), (680, 660), (670, 1010), (634, 1010), (628, 850)]), c[1], 0.7),
        (smooth([(586, 500), (636, 512), (664, 548), (630, 566), (596, 540)]), c[3], 0.8)], rim=("#fff0b8", 0.6, -6, 3, 8), sw=4)
    # waist rib
    wl = smooth([(296, 984, 'c'), (380, 996), (448, 994, 'c'), (447, 1046, 'c'), (380, 1050), (304, 1036, 'c')])
    wr = smooth([(546, 995, 'c'), (600, 994), (656, 982, 'c'), (648, 1034, 'c'), (600, 1046), (547, 1047, 'c')])
    for w_, x0, x1 in ((wl, 306, 446), (wr, 550, 650)):
        d.path(w_, NAVY[0], INK, 3.6)
        cid = d.clip(w_)
        d.begin(clip=cid)
        d.rect(280, 1010, 400, 9, "#c46a5a", op=0.95)
        for x in range(x0, x1, 11):
            d.line("M%d 976L%d 1052" % (x, x), 1.5, op=0.45)
        d.end()
    # zips
    for p in ([(406, 506), (428, 590), (443, 730), (450, 860), (448, 994)], [(544, 506), (549, 590), (551, 730), (548, 860), (547, 996)]):
        d.path(smooth(p, False), "none", "#d6b056", 3, extra=' stroke-dasharray="4 4"')
    # welt pockets
    line(d, [(338, 850), (372, 930)], 6, 0.9)
    line(d, [(612, 846), (586, 926)], 6, 0.9)
    line(d, [(338, 850), (372, 930)], 2, None, c[3])
    line(d, [(612, 846), (586, 926)], 2, None, c[3])
    line(d, [(322, 760), (352, 778), (396, 770)], 2.3, 0.4)
    line(d, [(320, 958), (350, 940), (384, 956)], 2.3, 0.4)
    line(d, [(640, 762), (612, 776), (582, 770)], 2.3, 0.4)


def benny_front(d, C, pose):
    d.path(smooth([(410, 486), (466, 520), (536, 488)], False), "none", INK, 3)
    col = smooth([(396, 440, 'c'), (410, 478), (464, 500), (520, 484), (536, 444, 'c'), (560, 474), (550, 512), (510, 528, 'c'), (464, 528), (424, 520, 'c'), (384, 508), (374, 474)])
    d.shaded(col, NAVY[0], [(smooth([(370, 470), (420, 486), (430, 530), (370, 520)]), NAVY[1])], sw=3.6)
    line(d, [(382, 484), (420, 506), (466, 514), (514, 506), (554, 486)], 6, None, "#c46a5a")
    for a, b in (((392, 462), (382, 498)), ((412, 484), (406, 512)), ((434, 494), (430, 522)), ((456, 500), (455, 526)), ((480, 499), (482, 526)), ((504, 492), (510, 522)), ((528, 476), (540, 506))):
        line(d, [a, b], 1.6, 0.45)


# --------------------------------------------------------------------------- VIVIAN
CAMEL = ("#c39a68", "#9d774c", "#775534", "#dfbd8a")
KNIT = ("#2a3443", "#1c2431", "#3c4a5e")


def vivian_torso(d, C, pose):
    k, c = KNIT, CAMEL
    # knit dress in the opening of the coat
    s = smooth([(396, 470, 'c'), (540, 470, 'c'), (572, 640), (560, 840), (590, 1040), (600, 1400, 'c'), (410, 1400, 'c'), (420, 1040), (424, 840), (396, 640)])
    d.shaded(s, k[0], [(smooth([(380, 560), (452, 600), (474, 840), (460, 1420), (380, 1420)]), k[1]),
                       (smooth([(520, 600), (548, 690), (520, 760), (508, 680)]), k[2], 0.8)], stroke=None)
    line(d, [(440, 850), (490, 864), (548, 852)], 2, 0.6, "#0f141c")
    line(d, [(436, 1130), (500, 1150), (580, 1120)], 2, 0.6, "#0f141c")
    # belt
    d.path(smooth([(410, 836, 'c'), (490, 850), (580, 834, 'c'), (582, 866, 'c'), (490, 882), (410, 868, 'c')]), "#7a2f2c", INK, 3)
    d.rect(486, 842, 34, 42, "#d9b45a", INK, 3, rx=6)
    d.rect(495, 851, 16, 24, "#7a2f2c", INK, 2.2, rx=3)
    near = smooth([(402, 458, 'c'), (362, 482), (312, 498), (272, 528), (268, 610), (318, 670), (336, 770), (340, 850), (316, 980), (300, 1120), (286, 1260), (274, 1400, 'c'),
                   (440, 1400, 'c'), (442, 1240), (450, 1060), (452, 900), (446, 800), (428, 640), (404, 520)])
    d.shaded(near, c[0], [
        (smooth([(256, 560), (344, 610), (376, 780), (374, 900), (350, 1100), (340, 1420), (256, 1420), (280, 1000)]), c[1]),
        (smooth([(428, 800), (460, 900), (456, 1420), (420, 1420), (430, 1100)]), c[1], 0.8),
        (smooth([(320, 506), (380, 486), (388, 516), (340, 546)]), c[3], 0.65)], sw=4)
    far = smooth([(536, 462, 'c'), (566, 484), (606, 498), (642, 528), (646, 610), (626, 670), (610, 770), (604, 850), (622, 980), (638, 1120), (652, 1260), (662, 1400, 'c'),
                  (566, 1400, 'c'), (562, 1240), (552, 1060), (544, 900), (546, 800), (552, 640), (546, 520)])
    d.shaded(far, c[0], [
        (smooth([(540, 830), (568, 900), (590, 1420), (556, 1420), (548, 1060)]), c[1], 0.8),
        (smooth([(598, 700), (650, 660), (640, 900), (610, 900)]), c[1], 0.55),
        (smooth([(612, 940), (646, 1100), (670, 1420), (644, 1420), (626, 1120)]), c[3], 0.6),
        (smooth([(566, 498), (612, 510), (636, 544), (604, 560), (574, 536)]), c[3], 0.8)], rim=("#ffe2a8", 0.6, -6, 3, 8), sw=4)
    # wide notched lapels
    ll = smooth([(398, 460, 'c'), (378, 520), (358, 572, 'c'), (388, 586, 'c'), (374, 620, 'c'), (412, 720), (448, 806, 'c'), (438, 690), (420, 580), (412, 500)])
    d.shaded(ll, c[0], [(smooth([(340, 560), (392, 600), (452, 810), (390, 740)]), c[1])], sw=3.6)
    lr = smooth([(538, 462, 'c'), (554, 516), (562, 580), (560, 650), (554, 720), (546, 806, 'c'), (546, 690), (544, 580), (540, 500)])
    d.shaded(lr, c[3], [(smooth([(544, 690), (570, 650), (548, 810)]), c[0])], sw=3.6)
    # pocket flap + seams
    d.path(smooth([(338, 1004, 'c'), (420, 1020, 'c'), (418, 1050), (376, 1052), (334, 1036, 'c')]), c[0], INK, 3)
    line(d, [(372, 700), (384, 860), (370, 1000)], 2.4, 0.4)
    line(d, [(594, 700), (582, 860), (596, 1010), (606, 1180)], 2.4, 0.4)
    line(d, [(350, 852), (384, 866), (426, 856)], 2.3, 0.4)
    d.circle(434, 850, 10, c[2], INK, 2.8)
    d.circle(431, 847, 3.2, "#a07a52")
    d.circle(430, 950, 10, c[2], INK, 2.8)
    d.circle(427, 947, 3.2, "#a07a52")


def vivian_front(d, C, pose):
    k = KNIT
    t = smooth([(408, 402, 'c'), (456, 418), (508, 404, 'c'), (514, 450), (530, 486), (468, 512), (400, 486), (406, 450)])
    d.shaded(t, k[0], [(smooth([(390, 390), (438, 410), (446, 520), (390, 510)]), k[1])], rim=("#6f7f98", 0.6, -5, 0, 6), sw=3.8)
    for x in (424, 442, 460, 478, 496):
        line(d, [(x, 414), (x + (x - 460) * 0.1, 498)], 1.6, 0.6, "#0f141c")
    d.path(smooth([(410, 498), (430, 560), (478, 600), (522, 556), (536, 500)], False), "none", "#d9b45a", 3)
    d.circle(478, 606, 8, "#f6f1ea", INK, 2.2)


# --------------------------------------------------------------------------- poses
# (S, E, W) for the near arm (viewer's left) and the far arm (viewer's right), base build.
NS, FS = (324, 548), (594, 546)


def P(C, name):
    b = C["build"]
    ns, fs = (NS[0] - b["sh"], NS[1] + b.get("dy", 0)), (FS[0] + b["sh"] * 0.8, FS[1] + b.get("dy", 0))
    return ns, fs


def pose_rest(d, C, A):
    """Easy standing: hands loosely folded in front (or in the pockets for Benny)."""
    ns, fs = P(C, "rest")
    b = C["build"]["sh"]
    if C["id"] == "benny":
        # both hands pushed into the jacket pockets: the sleeves vanish at the welts
        for (a, region, w0, w1) in (
                (A(fs, (700, 822), (586, 900)), [(900, 0), (0, 0), (520, 760), (612, 838), (578, 944), (578, 1400), (900, 1400)], (612, 838), (578, 944)),
                (A(ns, (238, 822), (366, 900)), [(0, 0), (900, 0), (432, 760), (340, 838), (376, 944), (376, 1400), (0, 1400)], (340, 838), (376, 944))):
            cid = d.clip(poly(region))
            d.begin(clip=cid)
            a.draw(d, dict(C["arm"], cuff=None))
            d.end()
            line(d, [w0, w1], 9)
            line(d, [w0, w1], 3, None, BJ[3])
        return
    if C["id"] == "vivian":
        # one hand low on the lapel edge, the other arm easy at her side
        fa = A(fs, (650, 846), (636, 1086))
        R.hand(d, C, (636, 1080), 96, "relax", curl=15, flip=True)
        fa.draw(d, C["arm"])
        na = A(ns, (262, 842), (420, 926))
        na.draw(d, C["arm"])
        return R.hand(d, C, (426, 930), 6, "relax", curl=18)
    fa = A(fs, (644, 838), (548, 948))
    fa.draw(d, C["arm"])
    R.hand(d, C, (546, 950), 156, "relax", curl=8, flip=True)
    na = A(ns, (272, 838), (412, 950))
    na.draw(d, C["arm"])
    R.hand(d, C, (416, 952), 10, "relax", curl=16)


def pose_talk(d, C, A):
    """Explaining, hand open and turned up toward the listener. Each of them does it their own way."""
    ns, fs = P(C, "talk")
    x = C["build"]["sh"]
    if C["id"] == "vivian":
        fa = A(fs, (650, 824), (752, 654))
        R.hand(d, C, (755, 648), -40, "open", bend=-9, spread=0.8, thumb=(-58, -34))
        fa.draw(d, C["arm"])
        na = A(ns, (262, 838), (424, 880))
        na.draw(d, C["arm"])
        return R.hand(d, C, (430, 882), -2, "relax", curl=20)
    if C["id"] == "benny":
        na = A(ns, (238, 836), (178, 668))
        R.hand(d, C, (176, 662), -122, "open", bend=9, spread=0.9, flip=True, thumb=(-58, -34))
        na.draw(d, C["arm"])
    else:
        near_side(d, C, A)
    fa = A(fs, (650 + x, 822), (742 - x * 0.6, 620 + x))
    R.hand(d, C, (745 - x * 0.6, 614 + x), -52 - x * 0.3, "open", bend=-7, spread=0.9, thumb=(-58, -34))
    fa.draw(d, C["arm"])


def near_side(d, C, A):
    ns, fs = P(C, "")
    x = C["build"]["sh"]
    R.hand(d, C, (276 - x, 1086), 84, "relax", curl=15)
    A(ns, (268 - x, 846), (276 - x, 1090)).draw(d, C["arm"])


def pose_fold(d, C, A):
    """Arms folded: the far hand rests on the near arm, the near hand is tucked away under the far arm."""
    ns, fs = P(C, "fold")
    x = C["build"]["sh"]
    st = dict(C["arm"], flat=True)
    fa = A(fs, (652 + x, 800), (430, 738))
    na = A(ns, (262 - x, 806), (632 + x, 786))
    fa.draw(d, st)
    shadow(d, na, 0, 12)
    na.draw(d, dict(st, cuff=None))
    cid = d.clip(fa.upper_region())
    d.begin(clip=cid)
    fa.draw(d, st)
    c = fa.crease
    q = fa.low_point()
    d.end()
    m = lerp(c, q, 0.5)
    line(d, [(c[0], c[1] + 4), (m[0] + 4, m[1]), (q[0] + 1, q[1] - 2)], 4)
    R.hand(d, C, (434, 734), 187, "relax", curl=14, flip=True, s=0.96)
    fa.cuff(d, st["cuff"]) if st.get("cuff") else None


def shadow(d, a, dx, dy, op=0.2):
    d.begin(transform="translate(%s %s)" % (dx, dy), op=op)
    d.path(a.fill, INK)
    d.end()


def pose_worry(d, C, A):
    """Taken aback or troubled: a hand laid flat on the chest."""
    ns, fs = P(C, "worry")
    x = C["build"]["sh"]
    R.hand(d, C, (630 + x, 1080), 96, "relax", curl=15, flip=True)
    A(fs, (648 + x, 846), (630 + x, 1086)).draw(d, C["arm"])
    na = A(ns, (276 - x, 826), (408, 676))
    shadow(d, na, 5, 10, 0.16)
    na.draw(d, dict(C["arm"], flat=True))
    R.hand(d, C, (412, 671), -30, "relax", curl=13)


def pose_think(d, C, A):
    """Thinking: chin on the near hand, its elbow propped on the other arm."""
    ns, fs = P(C, "think")
    x = C["build"]["sh"]
    fa = A(fs, (648 + x, 826), (420, 868))
    fa.draw(d, C["arm"])
    R.hand(d, C, (416, 870), 178, "relax", curl=16, flip=True)
    fa.cuff(d, C["arm"]["cuff"]) if C["arm"].get("cuff") else None
    na = A(ns, (336 - x, 840), (408, 566))
    shadow(d, na, 6, 10, 0.16)
    na.draw(d, C["arm"])
    R.hand(d, C, (409, 560), -72, "chin", index=(-22, -14), thumb=(-4, 20), ilen=0.9, s=1.0)


def pose_special(d, C, A):
    ns, fs = P(C, "special")
    x = C["build"]["sh"]
    if C["id"] == "vivian":
        # hand on hip, the other raised with a price tag between her fingers
        na = A(ns, (184, 796), (316, 914))
        R.hand(d, C, (312, 910), 28, "relax", curl=20)
        na.draw(d, C["arm"])
        fa = A(fs, (656, 822), (706, 588))
        fa.draw(d, C["arm"])
        R.hand(d, C, (708, 582), -76, "chin", index=(12, 26), thumb=(-22, 14), ilen=0.86)
        # an antique tag swinging from her fingertip
        d.path("M752 446C770 452 800 462 812 486", "none", INK, 5)
        d.path("M752 446C770 452 800 462 812 486", "none", "#c0494a", 2.6)
        d.begin(transform="rotate(-7 814 480)")
        d.path("M786 500L814 476L842 500L842 594L786 594Z", "#f6ead0", INK, 3.6)
        d.circle(814, 497, 5.5, "#b98a5a", INK, 2.2)
        d.line("M798 528L830 528M798 546L830 546M798 564L820 564", 2.6, op=0.55)
        d.end()
        return
    near_side(d, C, A)
    if C["id"] == "dot":
        fa = A(fs, (684, 768), (652, 516))
        fa.draw(d, C["arm"])
        for p in ([(424, 524), (446, 610), (530, 650), (640, 590), (712, 480)], [(524, 524), (546, 572), (600, 580), (660, 540), (712, 476)]):
            line(d, p, 5.5, 0.55)
            d.path(smooth(p, False), "none", "#d6b056", 3.2, extra=' stroke-dasharray="3 5"')
        R.hand(d, C, (650, 508), -42, "grip", held=lambda dd: glass(dd), thumb=(-34, -6), s=0.96, fw=1.0)
        return
    fa = A(fs, (676, 830), (716, 616))
    # phone: palm behind it, fingertips over one edge, thumb over the other
    d.begin()
    fa.draw(d, C["arm"])
    phone_hand(d, C, (718, 606))
    d.end()


def phone_hand(d, C, W0):
    sk = C["skin"]
    d.begin(transform="translate(%s %s) rotate(-78)" % (f(W0[0]), f(W0[1])))
    p = [(-12, -24, 'c'), (18, -36), (56, -50), (96, -44), (110, 0), (98, 40), (56, 50), (18, 34), (-12, 24, 'c')]
    R._palm(d, sk, p, [(smooth([(-20, 8), (40, 14), (110, 10), (110, 70), (-20, 60)]), 1, 0.85)], [[(-10, -24), (18, -36), (56, -50), (96, -44)], [(98, 40), (56, 50), (18, 34), (-10, 24)]])
    # the phone itself (local x runs up the forearm)
    d.rect(34, -48, 196, 100, "#26303d", INK, 3.8, rx=14)
    g = d.lingrad([(0, "#7fb3bd"), (1, "#3f7f88")], 0, 0, 1, 1)
    d.rect(46, -39, 172, 82, g, INK, 2.2, rx=6)
    d.rect(118, -26, 78, 56, "#f6ead0", INK, 2.2, rx=4)
    d.path(smooth([(130, -6), (138, 12), (160, 14), (176, 6), (188, 8), (188, -4), (176, -4), (160, -12), (138, -12)]), "#2f6f73", INK, 2)
    d.rect(94, -26, 13, 38, "#5f9a5a", INK, 2, rx=5)
    d.line("M80 -26L80 26M66 -26L66 10", 3, col="#e6f1ee", op=0.8)
    for x, l in ((74, 26), (98, 30), (122, 29), (145, 24)):
        R.digit(d, sk, (x, 60), (-94, -92), (l * 0.6, l * 0.5), (23, 22, 17), nail=True, crease=())
    R.digit(d, sk, (30, -46), (-12, 16, 32), (40, 34, 18), (34, 27, 23, 18), nail=True, crease=(2,))
    d.end()


POSES = {"rest": pose_rest, "talk": pose_talk, "fold": pose_fold, "worry": pose_worry, "think": pose_think, "special": pose_special}

SPEC = {
    "dot": dict(src=DOT, torso=dot_torso, front=dot_front, build=dict(sh=0), hand_s=0.94, caps=([(372, 482), (318, 500), (290, 517)], [(556, 482), (596, 496), (625, 515)]), k=0.95,
                aw=(100, 88, 82, 74, 56), arm=dict(sleeve=CARD, cuff=dict(col=(CARD[1], CARD[2]), len=28, rib=True))),
    "benny": dict(src=BENNY, torso=benny_torso, front=benny_front, build=dict(sh=26, dy=4), hand_s=1.08, caps=([(352, 486), (290, 504), (259, 523)], [(582, 486), (630, 502), (658, 521)]), k=1.03, neckw=6,
                  aw=(116, 108, 100, 92, 66), arm=dict(sleeve=BJ, cuff=dict(col=NAVY, len=32, rib=True))),
    "vivian": dict(src=VIVIAN, torso=vivian_torso, front=vivian_front, build=dict(sh=8), hand_s=0.96, caps=([(362, 482), (312, 498), (282, 515)], [(566, 484), (606, 498), (633, 515)]), k=1.0, neckw=-2,
                   aw=(100, 88, 84, 80, 68), arm=dict(sleeve=CAMEL, cuff=dict(col=(CAMEL[3], CAMEL[0]), len=34, puff=8, button=CAMEL[2]))),
}


def build(cid, pose, expr):
    S = SPEC[cid]
    C = dict(S["src"], id=cid, build=S["build"], hand_s=S["hand_s"], arm=S["arm"], _pose=pose, _expr=expr)
    d = Doc(W, H)
    k = S["k"]
    d.begin(transform="translate(%s %s) scale(%s)" % (f(round(460 * (1 - k), 1)), f(round(1400 * (1 - k), 1)), k)) if k < 1 else \
        d.begin(transform="translate(%s %s) scale(%s)" % (f(round(460 * (1 - k), 1)), f(round(440 * (1 - k) + 2, 1)), k))
    tilt, hx, hy, _ = F.POSE[expr]
    hs = F.H_SCALE.get(cid, (1, 1))
    ox, oy = F.HS_ORIGIN
    head = "translate(%s %s) scale(%s) translate(%s %s) rotate(%s %d %d) translate(%s %s) scale(%s %s)" % (
        f(round(HX, 1)), f(round(HY, 1)), HK, f(hx * 0.6), f(hy * 0.6), f(tilt * 0.7), *F.PIVOT,
        f(round(ox * (1 - hs[0]), 2)), f(round(oy * (1 - hs[1]), 2)), hs[0], hs[1])

    def A(s, e, w):
        near = s[0] < 460
        return Arm(s, e, w, S["aw"], side=-1 if near else 1, cap=S["caps"][0 if near else 1])
    if C.get("hair_back"):
        d.begin(transform=head)
        C["hair_back"](d, C)
        d.end()
    neck(d, C, S.get("neckw", 0))
    S["torso"](d, C, pose)
    S["front"](d, C, pose)
    late = pose in ("think",)
    if not late:
        POSES[pose](d, C, A)
    d.begin(transform=head)
    if C.get("show_ear", True):
        F.ear(d, C)
        if C.get("earring"):
            C["earring"](d, C)
    F.head(d, C)
    F.face(d, C, expr)
    if C.get("hair_front"):
        C["hair_front"](d, C)
    if C.get("extras"):
        C["extras"](d, C, expr)
    d.end()
    if late:
        POSES[pose](d, C, A)
    d.end()
    return d.svg()


if __name__ == "__main__":
    import sys
    out = sys.argv[1]
    for cid in sys.argv[2:] or SPEC:
        for p, e in (("rest", "neutral"), ("talk", "smile"), ("fold", "annoyed"), ("worry", "worried"), ("think", "thinking"), ("special", "smile")):
            s = build(cid, p, e)
            open("%s/%s_%s.svg" % (out, cid, p), "w").write(s)
            print(cid, p, len(s))
