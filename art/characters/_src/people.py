"""Everyone but Dot, Benny and Vivian: the rest of the cast, the booth's customers and the Swapline sellers, dressed
from wardrobe.py and posed by figures.py. Heads (hair, face, hats, glasses) stay with their original designs.
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", "..", ".."))
for p in ("art/customers/_src", "scenes/venues/online/_src", "scenes/venues/auction/_src", "scenes/hub/_src"):
    sys.path.append(os.path.join(ROOT, p))
sys.dont_write_bytecode = True

from svglib import smooth, poly, INK, f  # noqa: E402
import face as F  # noqa: E402
import figures as G  # noqa: E402
import wardrobe as W  # noqa: E402
from wardrobe import pal, mix, CREAM, BRASS, line  # noqa: E402
import cast as K  # noqa: E402

FIT = {   # frame -> shoulder build, arm widths, shoulder line points (near, far), hand size, neck width
    "slim": (dict(sh=0), (100, 88, 82, 74, 56), ([(372, 482), (318, 500), (290, 517)], [(556, 482), (596, 496), (625, 515)]), 0.95, 0),
    "soft": (dict(sh=5), (106, 94, 86, 78, 58), ([(370, 482), (314, 499), (283, 518)], [(558, 482), (600, 496), (632, 516)]), 0.96, 1),
    "broad": (dict(sh=26, dy=4), (116, 108, 100, 90, 66), ([(352, 486), (290, 504), (259, 523)], [(582, 486), (630, 502), (658, 521)]), 1.06, 5),
    "stout": (dict(sh=27, dy=4), (120, 112, 104, 94, 68), ([(352, 484), (289, 502), (257, 523)], [(582, 484), (632, 500), (661, 521)]), 1.08, 7),
}


def person(src, frame, wear, sleeve, back=None, k=1.0, **kw):
    """wear(d, B, C, pose) draws everything below the neck; neck pieces go in kw["front"]."""
    B = W.FRAMES[frame]
    build, aw, caps, hs, nw = FIT[frame]
    src = {a: b for a, b in src.items() if b is not None}
    over = kw.pop("face", None)
    if over:
        src.update(over)
    s = dict(src=src, build=dict(build), aw=kw.pop("aw", aw), caps=caps, hand_s=kw.pop("hand_s", hs), neckw=kw.pop("neckw", nw), k=k,
             back=lambda d, C: back(d, C) if back else None,
             torso=lambda d, C, pose: wear(d, B, C, pose),
             front=kw.pop("front", lambda d, C, pose: None), arm=sleeve)
    s.update(kw)
    return s


def back_of(col, w=0, h=0):
    return lambda d, C: W.collar_back(d, col, w, h)


SP = G.SPEC

# ---------------------------------------------------------------- GUS: storage auctioneer
GSH, GV = ("#c46a5a", "#9e4c3f", "#7d3a30", "#e08e7a"), ("#5e3b26", "#45291a", "#33200f", "#7d5236")


def gus_wear(d, B, C, pose):
    W.trousers(d, B, ("#4d5f78", "#394a61", "#28374a", "#71869f"), top=960, belt="#6a4229")
    W.inner(d, GSH, 972, placket=True)
    W.top(d, B, GSH, 966, rim="#ffd8a8", folds=False)
    line(d, [(478, 530), (484, 700), (486, 960)], 2.4, 0.6)
    for y in (610, 690, 770, 850, 926):
        d.circle(484, y, 6, "#f8f2e6", INK, 2)
    W.layer(d, B, GV, 940, "wide", rim="#ffd8a8")
    for x, y, r in ((360, 830, 0), (590, 826, 1)):
        W.welt(d, GV, x - 24, y, 62)
    W.button_row(d, [(408, 800), (406, 880)], BRASS, 7)


def gus_front(d, C, pose):
    W.shirt_collar(d, GSH, w=6)
    # bolo tie
    for x0, x1, y1 in ((462, 456, 744), (474, 480, 760)):
        line(d, [(x0, 560), (x0 - 1, 660), (x1, y1)], 5.5)
        line(d, [(x0, 560), (x0 - 1, 660), (x1, y1)], 2.6, None, "#5e3b26")
        d.path("M%d %dL%d %dL%d %dZ" % (x1 - 6, y1, x1, y1 + 26, x1 + 6, y1), "#c9a24a", INK, 2.4)
    d.path(smooth([(468, 520), (492, 528), (498, 550), (486, 574), (468, 582), (449, 574), (437, 550), (444, 528)]), "#c9a24a", INK, 3.2)
    d.path(smooth([(468, 534), (484, 542), (482, 560), (468, 568), (453, 560), (452, 542)]), "#3f9a98", INK, 2.4)
    d.circle(462, 546, 3.5, "#bff0e8")


def gus_head(d, C, e):
    """Short trimmed hair in front of the ear, all of it tucked up under the hat."""
    g = ("#e0dad0", "#b4aca2")
    d.shaded(smooth([(208, 270, 'c'), (238, 274, 'c'), (236, 306), (229, 332, 'c'), (219, 330, 'c'), (213, 302)]), g[0], [(smooth([(206, 306), (240, 304), (232, 340), (208, 340)]), g[1])], sw=2.6)
    K.gus_hat(d, C, e)


SP["gus"] = person(dict(K.GUS, extras=gus_head), "stout", gus_wear, dict(sleeve=GSH, cuff=dict(col=GSH[1:], len=32, button="#f8f2e6"), over=W.vest_shoulder(GV, W.STOUT)),
                   back_of(GSH[1], 6), front=gus_front, rest="carry", talk="one", near="carry", carried=(W.clipboard("#a87a4e"), 0.86), prop=("pinch", W.pencil("#c0494a")), k=0.96)

# ---------------------------------------------------------------- MARISOL: estate sales
MCH, MTE = ("#7fa2b4", "#5f8396", "#486676", "#a8c6d3"), pal("#6b4a6e")


def marisol_wear(d, B, C, pose):
    W.trousers(d, B, ("#3f4c62", "#2f3a4d", "#212a39", "#5f6f88"), top=980)
    W.inner(d, MTE, 1010)
    W.layer(d, B, MCH, 1070, "open", stitch="#e8dcc0")
    W.patch_pocket(d, MCH, 368, 640, 52, 62, flap=True, button="#f4ead7")


def marisol_front(d, C, pose):
    W.crew(d, MTE, 15)
    W.jacket_collar(d, MCH)
    W.lanyard(d, "#2f6f73", 480, 720)


SP["marisol"] = person(K.MARISOL, "slim", marisol_wear, dict(sleeve=MCH, roll=0.42, rollcuff=dict(col=(MCH[3], MCH[0]), len=30, puff=8), over=W.collar_over(lambda d, s: W.jacket_collar(d, MCH, side=s))),
                       back_of(MCH[1]), front=marisol_front, rest="carry", near="carry", carried=(W.clipboard("#8a5a3b", "#c9a24a"), 0.8),
                       talk="one", prop=("drop", W.drop_keys("#2f6f73")), k=0.97)

# ---------------------------------------------------------------- IKE: thrift store manager
IFL, IAP = ("#a8483c", "#86362d", "#6a2a23", "#c86454"), ("#2f6f73", "#245659", "#1b4244", "#4a8d8f")
IPL = W.plaid("#6a2a23", "#f0c8a0")


def ike_wear(d, B, C, pose):
    W.trousers(d, B, pal("#6b5a48"), top=960)
    W.top(d, B, IFL, 1010, pattern=IPL[0], rim="#ffd0a0")
    W.apron_bib(d, B, IAP, top=620, waist=880, trim="#f4ead7", w=96)
    W.patch_pocket(d, IAP, 502, 664, 52, 62)
    line(d, [(516, 640), (516, 672)], 7, None, "#c46a5a")
    line(d, [(532, 634), (532, 672)], 7, None, "#24303f")
    d.path("M502 664H554V678H502Z", IAP[1], INK, 2.6)
    W.badge(d, 398, 654)


def ike_front(d, C, pose):
    W.shirt_collar(d, IFL, open_=True, w=7)
    d.path(smooth([(430, 512, 'c'), (468, 522), (510, 510, 'c'), (490, 560), (470, 600, 'c'), (446, 560)]), C["skin"][1], INK, 3)


SP["ike"] = person(K.IKE, "stout", ike_wear, dict(sleeve=IFL, pattern=IPL[1], shop=0.45, roll=0.4, hairy=True, rollcuff=dict(col=(IFL[3], IFL[0]), len=34, puff=10)),
                   back_of(IFL[1], 7), front=lambda d, C, p: W.shirt_collar(d, IFL, w=7), rest="hip", talk="one", near="hip", prop=("grip", W.duster), k=1.0)

# ---------------------------------------------------------------- JUNE: Albright's Antiques
JJ, JB = ("#6b4a6e", "#523654", "#3e2840", "#8b6a8f"), ("#d9826e", "#b5614f", "#93493a", "#ec9f88")


def brooch(d, x, y):
    import math
    for i in range(8):
        a = math.radians(i * 45)
        d.ellipse(x + math.cos(a) * 17, y + math.sin(a) * 17, 10, 7, "#c9a24a", INK, 2.4, rot=i * 45)
    d.circle(x, y, 15, "#e2c272", INK, 2.6)
    d.circle(x, y, 10, "#2f8f8a", INK, 2.2)
    d.circle(x - 3, y - 3, 3, "#c8f4ea")


def june_wear(d, B, C, pose):
    W.skirt(d, B, pal("#4a3450"), top=960, flare=6)
    W.inner(d, JB, 975)
    W.layer(d, B, JJ, 1090, "blazer", rim="#ffd0b0")
    W.lapels(d, JJ, "shawl", ("#8b6a8f", "#6b4a6e", "#523654", "#a98aad"))
    W.button_row(d, [(494, 846)], "#c9a24a", 10)
    W.flap(d, JJ, 340, 960, 82)
    W.flap(d, JJ, 536, 966, 70, True)


def june_front(d, C, pose):
    W.pussybow(d, JB)
    brooch(d, 386, 612)


SP["june"] = person(K.JUNE, "soft", june_wear, dict(sleeve=JJ, cuff=dict(col=JB, len=26, puff=2)), back_of(JB[1]), front=june_front,
                    rest="folded", talk="belt", prop=("drop", W.held_by_handle(W.teacup("#fbf4ea", "#2f6f73"), -66, 24)), k=0.95)

# ---------------------------------------------------------------- HAZEL: the Society's archivist
HC = ("#b0573f", "#8e4332", "#6e3226", "#cf7a5e")
HTW = W.tweed("#3e4a3a", "#a8b08a")


def hazel_wear(d, B, C, pose):
    W.skirt(d, B, pal("#66735a"), top=1050, flare=12, pattern=HTW[0])
    W.inner(d, CREAM, 1000, placket=True)
    W.layer(d, B, HC, 1096, "v", rim="#ffd8b0")
    W.band(d, HC, 1096)
    W.button_row(d, [(498, 880), (498, 956), (498, 1032)], "#8a5a3b")
    d.shaded(smooth([(352, 930), (376, 912), (424, 920), (434, 960), (350, 960)]), "#ffffff", [("M348 940L440 944L440 966L348 966Z", "#e6e0d6")], sw=3)
    line(d, [(388, 918), (386, 950)], 2, 0.4)
    W.patch_pocket(d, HC, 346, 948, 92, 88)
    d.path("M572 612C572 594 594 594 594 612L599 626L567 626Z", "#c9a24a", INK, 2.6)
    d.circle(583, 630, 4, "#c9a24a", INK, 1.8)


SP["hazel"] = person(K.HAZEL, "slim", hazel_wear, dict(sleeve=HC, cuff=dict(col=HC[1:], len=28, rib=True)), back_of(CREAM[1]),
                     front=lambda d, C, p: W.peterpan(d, CREAM), rest="carry", near="carry", carried=(W.book("#39506a"), 0.84), talk="one",
                     prop=("pinch", W.pencil()), k=0.95)

# ---------------------------------------------------------------- PIP: auctioneer at Hartwell & Sons
PN, PS = ("#2c3a5c", "#212c46", "#182033", "#44557c"), ("#b5532f", "#8e3e22", "#6e2e18", "#d4744c")


def pip_wear(d, B, C, pose):
    W.trousers(d, B, PN, top=950, crease=True, pockets=False)
    W.inner(d, CREAM, 965)
    W.layer(d, B, PN, 1096, "blazer", rim="#c8d4f0")
    W.lapels(d, PN, "peak", (PN[3], PN[0], PN[1], "#51638c"))
    W.button_row(d, [(494, 846), (502, 930)], "#c9a24a", 9)
    W.welt(d, PN, 560, 664, 56, "#e0a640")
    W.flap(d, PN, 336, 966, 82)
    W.flap(d, PN, 530, 972, 68, True)
    d.begin(transform="rotate(-24 380 640)")
    d.rect(364, 626, 34, 16, "#d4ac4c", INK, 2.4, rx=3)
    d.rect(377, 642, 7, 26, "#d4ac4c", INK, 2.2, rx=2)
    d.end()


SP["pip"] = person(K.PIP, "slim", pip_wear, dict(sleeve=PN, cuff=dict(col=CREAM, len=20, puff=0)), back_of(CREAM[1]),
                   front=lambda d, C, p: W.neck_scarf(d, PS, "#e0a640"), rest="sides", talk="one", near="hip", prop=("grip", W.gavel), k=0.98)


# ============================================================================ the booth's customers
import gen_rivals as GR  # noqa: E402  (first: it names two of its shapes like customers)
import gen_panama as GP  # noqa: E402

RIVAL_SHAPES = {k: (F.SHAPES[k], F.H_SCALE[k]) for k in ("hank", "rico", "dolores", "walt", "panama")}
import gen_customers as GC  # noqa: E402
import gen_walkins as GW  # noqa: E402

TCOL = ("#2f6f73", "#24565a", "#1b4245", "#4a8d8f")


def beanie(d, C, e=None, t=TCOL, hair="#1e1410", rim="#9fd0c2", pin=True):
    """Knitted cap pulled down evenly all round, close-cut hair in front of the ear."""
    d.path(smooth([(206, 280, 'c'), (240, 276, 'c'), (237, 312), (231, 344, 'c'), (223, 342, 'c'), (217, 318), (206, 308, 'c')]), hair)
    crown = smooth([(198, 284, 'c'), (194, 236), (212, 190), (252, 158), (304, 148), (354, 156), (392, 188), (410, 234), (410, 278, 'c'), (300, 262)])
    d.shaded(crown, t[0], [(smooth([(180, 220), (224, 180), (236, 240), (244, 300), (180, 300)]), t[1]),
                           (smooth([(326, 158), (366, 170), (396, 206), (402, 244), (382, 222), (354, 188)]), t[3], 0.9)], rim=(rim, 0.55, -6, 4, 8))
    d.begin(clip=d.clip(crown))
    for i in range(-5, 6):
        x = 304 + i * 20
        d.path("M%d 276Q%s 210 %s 146" % (x, f(304 + i * 21.0), f(304 + i * 5.0)), "none", INK, 2, 0.32)
    d.end()
    cuff = smooth([(192, 262, 'c'), (246, 246), (304, 241), (364, 246), (414, 258, 'c'), (417, 280), (412, 298, 'c'), (364, 288), (304, 284), (246, 290), (198, 306, 'c'), (191, 284)])
    d.shaded(cuff, t[1], [(smooth([(190, 292), (304, 270), (420, 284), (420, 310), (190, 316)]), t[2], 0.8)], rim=(rim, 0.4, -4, 3, 6))
    for i in range(15):
        x = 206 + i * 14.4
        y = 242 + ((x - 304) / 110.0) ** 2 * 18
        d.line("M%s %sL%s %s" % (f(x), f(y + 6), f(x), f(y + 37)), 1.7, op=0.4)
    if pin:
        d.circle(364, 268, 8.5, "#c9a24a", INK, 2.2)
        d.circle(362, 266, 2.6, "#f3dc9a")


def rail_cap(d, C, e=None):
    def cord(d):
        for i in range(13):
            d.line("M%d 160Q%d 230 %d 300" % (206 + i * 17, 200 + i * 17, 204 + i * 17), 1.7, col="#45392a", op=0.4)
    G.ball_cap(d, C, ("#7a6a50", "#5e5038", "#45392a", "#9a8a6a"), hair="#c4bcb0", rim="#ffe0a8", patch=False, cloth=cord)


def beret(d, C, e=None):
    """A soft beret pulled down to the hairline and slouched over the near side."""
    y = ("#d2a83e", "#ab822a", "#82611c", "#edcb70")
    d.path(smooth([(208, 232), (300, 214), (402, 224), (408, 240), (300, 232), (212, 252)]), "#381c32", op=0.55)
    s = smooth([(206, 238, 'c'), (172, 236), (146, 214), (148, 178), (186, 144), (252, 126), (322, 128), (380, 148), (412, 184), (412, 224, 'c'), (356, 210), (300, 207), (246, 216)])
    d.shaded(s, y[0], [(smooth([(130, 200), (190, 190), (230, 214), (300, 200), (420, 216), (420, 250), (150, 256)]), y[1]),
                       (smooth([(200, 156), (262, 136), (326, 138), (372, 156), (320, 154), (250, 158)]), y[3], 0.9)], rim=("#fff0b8", 0.5, -5, 4, 7))
    line(d, [(166, 220), (196, 206), (240, 208)], 2.4, 0.5)
    line(d, [(178, 196), (216, 184), (262, 190)], 2.2, 0.4)
    line(d, [(392, 196), (360, 186), (328, 188)], 2.2, 0.4)
    b = smooth([(204, 232, 'c'), (250, 212), (300, 204), (356, 206), (412, 218, 'c'), (413, 232, 'c'), (356, 220), (300, 218), (250, 227), (208, 247, 'c')])
    d.shaded(b, y[2], [], sw=3)
    d.path("M286 128C284 116 290 108 296 102", "none", INK, 8)
    d.path("M286 128C284 116 290 108 296 102", "none", y[1], 3.4)


GC.CUSTOMERS["celeste"].update(extras=beret)
for _k, _v in (("theo", dict(hair_back=None, extras=beanie, hairshadow=None)), ("hank", dict(extras=rail_cap, hairshadow=None))):
    (GC.CUSTOMERS[_k]).update(_v)
CUST = dict(GC.CUSTOMERS, **GW.ALL)
for _id, _C in CUST.items():
    F.SHAPES[_id] = _C["shape"]
    F.H_SCALE[_id] = _C["hscale"]


def cust(cid, *a, **kw):
    SP[cid] = person({k: v for k, v in CUST[cid].items() if k not in ("shape", "hscale", "poses", "arm")}, *a, **kw)


JEAN = ("#4a627c", "#364a61", "#26364a", "#6f8aa5")
WHITE = ("#fbf6ec", "#e6dcc8", "#cdbfa4", "#ffffff")

# ---------------------------------------------------------------- MABEL
MB = ("#c4685c", "#a14e45", "#7e3a34", "#e08e7c")


def mabel_wear(d, B, C, pose):
    W.skirt(d, B, pal("#6d6a7c"), top=1050, flare=12)
    W.inner(d, CREAM, 1000)
    W.layer(d, B, MB, 1090, "v", rim="#ffe0c8")
    W.band(d, MB, 1090)
    W.button_row(d, [(498, 880), (498, 954), (498, 1028)], "#f4ead7", 8)
    W.patch_pocket(d, MB, 350, 948, 84, 82)
    for i in range(6):
        import math
        d.circle(384 + 11 * math.cos(i * 1.047), 636 + 11 * math.sin(i * 1.047), 6, "#fbf6ec", INK, 1.8)
    d.circle(384, 636, 5.5, "#e0b648", INK, 1.8)


def mabel_front(d, C, pose):
    W.pearls(d, 556, 46)
    W.peterpan(d, CREAM)


cust("mabel", "soft", mabel_wear, dict(sleeve=MB, cuff=dict(col=MB[1:], len=26, rib=True)), back_of(CREAM[1]), front=mabel_front, rest="folded",
     talk="belt", prop=("drop", W.held_by_handle(W.teacup("#fbf4ea", "#b0584a"), -66, 24)), k=0.93)

# ---------------------------------------------------------------- PRIYA
PJ, PT = ("#d0a63e", "#a8802c", "#7f5f20", "#ecc974"), pal("#2c3850")


def priya_wear(d, B, C, pose):
    W.trousers(d, B, pal("#5b5148"), top=960)
    W.inner(d, PT, 1000)
    W.layer(d, B, PJ, 1090, "open")
    W.button_row(d, [(556, 620), (560, 730), (557, 840), (554, 950)], "#f4ead7", 6)
    W.patch_pocket(d, PJ, 352, 940, 78, 92)
    line(d, [(384, 652), (386, 700)], 8)
    line(d, [(384, 652), (386, 700)], 4.5, None, "#e8c060")
    W.patch_pocket(d, PJ, 362, 668, 56, 62)


def priya_front(d, C, pose):
    W.crew(d, PT, 14)
    W.chain(d, 600, 472)
    d.circle(472, 604, 6.5, "#3f9a98", INK, 2)
    W.jacket_collar(d, PJ)


cust("priya", "slim", priya_wear, dict(sleeve=PJ, roll=0.44, rollcuff=dict(col=(PJ[3], PJ[0]), len=30, puff=8), over=W.collar_over(lambda d, s: W.jacket_collar(d, PJ, side=s))), back_of(PJ[1]), front=priya_front,
     rest="hip", talk="one", near="hip", prop=("drop", W.brass_tape), k=0.97)

# ---------------------------------------------------------------- THEO
TJ, TT = ("#4a6d92", "#365474", "#263d57", "#7496b8"), pal("#ece0c8")


def theo_wear(d, B, C, pose):
    W.trousers(d, B, pal("#3a3a42"), top=940)
    W.inner(d, TT, 1000)
    d.path(smooth([(436, 640, 'c'), (496, 648), (556, 640, 'c'), (556, 664, 'c'), (496, 672), (437, 664, 'c')]), "#c86a5c")
    W.layer(d, B, TJ, 1010, "open", stitch="#e0b060", rib=(TJ[1], TJ[2]))
    W.patch_pocket(d, TJ, 338, 660, 72, 74, flap=True, button="#d9b45a", stitch="#e0b060")
    W.patch_pocket(d, TJ, 572, 660, 66, 74, flap=True, button="#d9b45a", stitch="#e0b060")
    d.path("M372 604L377 616L390 617L380 625L383 638L372 631L361 638L364 625L354 617L367 616Z", "#d9b45a", INK, 2.2)


def theo_front(d, C, pose):
    W.crew(d, TT, 14)
    W.jacket_collar(d, TJ)


cust("theo", "broad", theo_wear, dict(sleeve=TJ, cuff=dict(col=TJ[1:], len=30, button="#d9b45a"), over=W.collar_over(lambda d, s: W.jacket_collar(d, TJ, side=s))), back_of(TJ[1], 6), front=theo_front, rest="pockets",
     talk="both", prop=("grip", lambda d: (d.begin(transform="translate(0 -52) scale(1.12)"), W.robot(d), d.end())), aw=(108, 98, 92, 82, 62), k=0.99)

# ---------------------------------------------------------------- HANK
HJ, HT = ("#3f5c80", "#2f4664", "#21334b", "#6684a8"), pal("#c4b28c")
CORD = ("#7a4e30", "#5a3821", "#402616", "#9c6c48")


def hank_wear(d, B, C, pose):
    W.trousers(d, B, pal("#6d604c"), top=980)
    W.inner(d, HT, 1010, placket=True, buttons="#f4ead7")
    W.layer(d, B, HJ, 1090, "open", stitch="#c8a868")
    W.button_row(d, [(562, 640), (566, 760), (560, 880), (558, 1000)], BRASS, 7)
    W.patch_pocket(d, HJ, 340, 930, 88, 100, stitch="#c8a868")
    line(d, [(366, 632), (372, 696)], 15)
    line(d, [(366, 632), (372, 696)], 10, None, "#e8c060")
    d.line("M362 642L368 641M364 654L372 653M365 666L371 665", 1.8)
    W.patch_pocket(d, HJ, 344, 668, 70, 76)


def hank_front(d, C, pose):
    W.crew(d, HT, 16)
    W.jacket_collar(d, CORD, 4)


cust("hank", "stout", hank_wear, dict(sleeve=HJ, cuff=dict(col=HJ[1:], len=30, button=BRASS), over=W.collar_over(lambda d, s: W.jacket_collar(d, CORD, 4, s))), back_of(CORD[1], 7), front=hank_front, rest="pockets",
     talk="one", near="side", prop=("grip", W.wrench), k=0.98)

# ---------------------------------------------------------------- CELESTE
CB = ("#f6ecd6", "#dccdae", "#c0ae8c", "#fffaf0")
CST = W.stripes("#27364c")


def celeste_wear(d, B, C, pose):
    W.trousers(d, B, pal("#2b3a52"), top=860, pockets=False, crease=True)
    W.top(d, B, CB, 884, pattern=CST[0], folds=False)
    band_ = smooth([(W.at(B["L"], 872) - 2, 872, 'c'), (470, 886), (W.at(B["R"], 872) + 2, 872, 'c'), (W.at(B["R"], 922) + 2, 922, 'c'), (470, 938), (W.at(B["L"], 922) - 2, 922, 'c')])
    d.shaded(band_, "#2b3a52", [], sw=3.4)
    for x, y in ((436, 962), (436, 1010), (520, 962), (520, 1010)):
        d.circle(x, y, 7.5, BRASS, INK, 2.4)


cust("celeste", "slim", celeste_wear, dict(sleeve=CB, pattern=CST[1], shop=0.5, cuff=dict(col=("#27364c", "#1a2636"), len=14, puff=2)), back_of(CB[1]),
     front=lambda d, C, p: (W.crew(d, CB, 10), W.neck_scarf(d, ("#c4584a", "#9e4238", "#7a302a", "#e08474"), "#f4ead7", side=20)), rest="hip", talk="both", near="hip",
     prop=("drop", W.swatch("#6b4a6e", "#e8c060")), k=0.95)

# ---------------------------------------------------------------- WALT
WJ, WV = ("#7a7a4a", "#5e5e36", "#46462a", "#9a9a66"), ("#8a5636", "#683e26", "#4c2c1a", "#a8745094"[:7])
WTW = W.tweed("#5a5a34", "#b4b480")


def walt_wear(d, B, C, pose):
    W.trousers(d, B, pal("#5f5446"), top=950, crease=True)
    W.inner(d, WHITE, 960, placket=True)
    v = smooth([(404, 500, 'c'), (438, 610), (482, 716, 'c'), (520, 610), (542, 500, 'c'), (566, 700), (566, 960, 'c'), (520, 984, 'c'), (486, 956, 'c'), (450, 984, 'c'), (404, 960, 'c'), (396, 700)])
    d.shaded(v, WV[0], [(smooth([(380, 500), (440, 600), (470, 760), (456, 1000), (380, 1000)]), WV[1])], sw=3.4)
    line(d, [(482, 716), (485, 840), (486, 956)], 2.6, 0.7)
    W.button_row(d, [(478, 748), (479, 806), (480, 864), (480, 920)], "#e8d8b0", 6)
    W.layer(d, B, WJ, 1100, "open", pattern=WTW[0])
    L = (WJ[3], WJ[0], WJ[1], "#aeae7c")
    d.shaded(smooth([(400, 450), (382, 470), (370, 520), (352, 576, 'c'), (388, 588, 'c'), (374, 620, 'c'), (412, 730), (444, 830, 'c'), (440, 700), (424, 590), (406, 500)]), L[0], [(smooth([(340, 580), (396, 610), (446, 834), (390, 740)]), L[1])], sw=3.6)
    d.shaded(smooth([(538, 450), (556, 470), (570, 520), (590, 570, 'c'), (560, 584, 'c'), (576, 612, 'c'), (570, 720), (554, 830, 'c'), (556, 700), (552, 590), (546, 500)]), L[3], [(smooth([(550, 700), (590, 640), (552, 834)]), L[0])], sw=3.6)
    W.flap(d, WJ, 334, 966, 82)
    W.flap(d, WJ, 566, 970, 60, True)
    d.path("M428 820C452 850 474 846 482 812", "none", INK, 5, 0.6)
    d.path("M428 820C452 850 474 846 482 812", "none", BRASS, 2.8, None, ' stroke-dasharray="4 3"')


def walt_front(d, C, pose):
    W.shirt_collar(d, WHITE)
    W.bowtie(d, ("#8e2f34", "#6c2228", "#4e181c", "#b04c50"))
    for x, y in ((424, 520), (420, 540), (518, 520), (520, 540)):
        d.circle(x, y, 3, "#f4ead7")


cust("walt", "soft", walt_wear, dict(sleeve=WJ, pattern=WTW[1], shop=0.6, cuff=dict(col=WHITE, len=18, puff=0)), back_of(WHITE[1]), front=walt_front,
     rest="folded", talk="one", prop=("pinch", W.photo), k=0.96)

# ---------------------------------------------------------------- DEZ
DJ, DT = ("#3a3e46", "#2a2d34", "#1e2026", "#565b66"), ("#c08a3a", "#9e6e28", "#7a5218", "#d8a858")


def dez_wear(d, B, C, pose):
    W.trousers(d, B, pal("#4c4a50"), top=950, crease=True, pockets=False)
    W.inner(d, DT, 965)
    W.layer(d, B, DJ, 1096, "blazer", rim="#c8d0e0")
    W.lapels(d, DJ, "notch", (DJ[3], DJ[0], DJ[1], "#666c78"))
    W.button_row(d, [(494, 846), (502, 930)], "#8a7a60", 8.5)
    W.welt(d, DJ, 566, 668, 64, "#c46a5a")
    W.flap(d, DJ, 326, 966, 86)
    W.flap(d, DJ, 548, 972, 78, True)
    d.circle(384, 640, 8, BRASS, INK, 2.4)


cust("dez", "broad", dez_wear, dict(sleeve=DJ, cuff=dict(col=DT, len=14, puff=0)), back_of(DJ[2], 6),
     front=lambda d, C, p: W.turtle(d, DT, lambda q: G.follow(C, q), 6), rest="carry", talk="one", near="carry", carried=(W.book("#6b2f3a"), 0.8),
     prop=("pinch", W.pencil("#2f6f73")), aw=(108, 98, 92, 82, 60), k=1.0)

# ---------------------------------------------------------------- LOU
LD = ("#e39aa6", "#c47884", "#a45e6a", "#f4bcc4")


def lou_wear(d, B, C, pose):
    W.skirt(d, B, LD, top=880, flare=20)
    W.top(d, B, LD, 900, rim="#ffe0e8", folds=False)
    line(d, [(478, 526), (482, 640), (482, 700)], 2.4, 0.6)
    for y in (570, 626):
        d.circle(482, y, 6, "#fbf6ec", INK, 2)
    W.apron_bib(d, B, WHITE, top=676, waist=876, w=82)
    W.badge(d, 496, 616, "#c9a24a", 46, 25)


cust("lou", "soft", lou_wear, dict(sleeve=LD, roll=0.34, rollcuff=dict(col=WHITE, len=30, puff=8)), back_of(WHITE[1]), front=lambda d, C, p: W.peterpan(d, WHITE),
     rest="hip", talk="one", near="hip", prop=("drop", W.held_by_handle(W.mug("#fbf6ec", "#2f6f73"), -72, 20)), k=0.94)

# ---------------------------------------------------------------- KENJI
KV, KS = ("#5c6470", "#464d58", "#343a44", "#7a8290"), CREAM
KTIE = ("#6b2f3a", "#4e202a", "#38161e", "#8a4854")


def waistcoat(d, B, c, hem=950, buttons=BRASS):
    """Fitted waistcoat, closed down the front under a deep V."""
    W.layer(d, B, c, hem - 30, "v", rim="#d0d8e8")
    d.path(smooth([(W.at(B["L"], hem - 30) + 1, hem - 32, 'c'), (489, hem - 32, 'c'), (489, hem - 10, 'c'), (448, hem + 26, 'c'), (W.at(B["L"], hem) + 4, hem - 14, 'c')]), c[1], INK, 4)
    d.path(smooth([(489, hem - 32, 'c'), (W.at(B["R"], hem - 30) - 1, hem - 32, 'c'), (W.at(B["R"], hem) - 4, hem - 14, 'c'), (530, hem + 26, 'c'), (489, hem - 10, 'c')]), c[0], INK, 4)
    d.path("M%d %dL487 %dM491 %dL%d %d" % (W.at(B["L"], hem - 30) + 3, hem - 33, hem - 33, hem - 33, W.at(B["R"], hem - 30) - 3, hem - 33), "none", c[0], 8)
    W.button_row(d, [(478, y) for y in (846, 884, 922) if y < hem - 20], buttons, 6.5)


def kenji_wear(d, B, C, pose):
    W.trousers(d, B, pal("#3c3a40"), top=930, crease=True, belt="#2a2020")
    W.top(d, B, KS, 940, folds=False)
    W.inner(d, KS, 930)
    W.necktie(d, KTIE, 880)
    waistcoat(d, B, KV, 940)
    W.welt(d, KV, 366, 800, 56)
    d.path("M478 850C450 880 420 868 398 812", "none", INK, 5, 0.6)
    d.path("M478 850C450 880 420 868 398 812", "none", BRASS, 2.8, None, ' stroke-dasharray="4 3"')


cust("kenji", "slim", kenji_wear, dict(sleeve=KS, roll=0.4, rollcuff=dict(col=(KS[3], KS[0]), len=30, puff=8), over=W.over_all(W.vest_shoulder(KV, W.SLIM), W.collar_over(lambda d, s: W.shirt_collar(d, KS)))), back_of(KS[1]),
     front=lambda d, C, p: W.shirt_collar(d, KS), rest="sides", talk="one", near="hip", prop=("drop", W.drop_watch()), aw=(106, 96, 88, 78, 58), hand_s=1.0, k=1.0)

# ---------------------------------------------------------------- BIRDIE
BS = ("#a493cc", "#8574b0", "#68588f", "#c4b6e4")
BCB = W.cable("#68588f", "#d4c8f0")


def birdie_wear(d, B, C, pose):
    W.trousers(d, B, JEAN, top=1010)
    W.top(d, B, BS, 1070, pattern=BCB[0], rib=(BS[1], BS[1]), rim="#f0e4ff", grow=14, folds=False)
    d.circle(560, 860, 10, "#2f6f73", op=0.8)
    d.circle(576, 876, 5.5, "#e0a64a", op=0.9)
    d.circle(372, 930, 7, "#c46a5a", op=0.85)


cust("birdie", "soft", birdie_wear, dict(sleeve=BS, pattern=BCB[1], shop=0.6, cuff=dict(col=BS[1:], len=30, rib=True, puff=8)), back_of(BS[1], 8),
     front=lambda d, C, p: W.wide_neck(d, BS), last=lambda d, C, p: W.headphones(d, ("#2f6f73", "#24565a")), rest="folded", talk="both",
     prop=("pinch", lambda d: (d.begin(transform="translate(8 44) rotate(24)"), W.brush("#2f6f73")(d), d.end())), aw=(118, 110, 104, 96, 74), k=0.93)

# ---------------------------------------------------------------- AMBROSE
AC = ("#3a3c42", "#2c2e33", "#202226", "#565a62")
AP = W.pinstripe("#8a8e98")


def ambrose_wear(d, B, C, pose):
    W.trousers(d, B, AC, top=950, crease=True, pockets=False)
    W.inner(d, WHITE, 965)
    W.necktie(d, ("#2f5a44", "#224433", "#183024", "#4a7a60"), 870, stripe="#c9a24a")
    W.layer(d, B, AC, 1100, "blazer", pattern=AP[0], rim="#d8dcec")
    W.lapels(d, AC, "peak", (AC[3], AC[0], AC[1], "#666a74"))
    W.button_row(d, [(494, 846), (502, 930)], "#202226", 8.5)
    W.welt(d, AC, 556, 664, 58, "#f6f1e6")
    W.flap(d, AC, 338, 966, 82)
    W.flap(d, AC, 530, 972, 68, True)
    d.begin(transform="translate(384 640) scale(1.15)")
    GW.lantern_pin(d, 0, 0)
    d.end()


cust("ambrose", "slim", ambrose_wear, dict(sleeve=AC, pattern=AP[1], cuff=dict(col=WHITE, len=18, puff=0)), back_of(WHITE[1]),
     front=lambda d, C, p: W.shirt_collar(d, WHITE), rest="folded", talk="one", prop=("drop", W.drop_watch()), aw=(104, 92, 86, 76, 58), hand_s=0.98, k=1.0)

# ---------------------------------------------------------------- walk-ins
HD = pal("#8fa678")


def hoodie_wear(c, legs, pocket=True, art=None):
    def wear(d, B, C, pose):
        W.trousers(d, B, legs, top=1000)
        W.top(d, B, c, 1070, rib=(c[1], c[1]), grow=8)
        if pocket:
            q = smooth([(404, 880, 'c'), (548, 880, 'c'), (596, 1000, 'c'), (590, 1048, 'c'), (360, 1048, 'c'), (356, 1000, 'c')])
            d.shaded(q, c[0], [(poly([(350, 1010), (600, 1010), (600, 1050), (350, 1050)]), c[1], 0.6)], sw=3.4)
            line(d, [(412, 888), (368, 1002)], 2, 0.45)
            line(d, [(540, 888), (588, 1002)], 2, 0.45)
        if art:
            art(d, B, C)
    return wear


cust("walkin_a", "soft", hoodie_wear(HD, JEAN), dict(sleeve=HD, cuff=dict(col=HD[1:], len=30, rib=True), over=W.collar_over(lambda d, s: W.hood_front(d, HD, side=s))), lambda d, C: W.hood_back(d, HD),
     front=lambda d, C, p: W.hood_front(d, HD), rest="folded", talk="both", prop=("phone", None), aw=(112, 102, 96, 86, 64), k=0.95)

BSH = ("#ecdcc4", "#cdb796", "#a8906c", "#fbf0de")
BPL = W.plaid("#b8524a", "#7a2a24", 48, 13, 0.6)
BVE = pal("#2e3f5c")


def wb_wear(d, B, C, pose):
    W.trousers(d, B, pal("#8c7a58"), top=960)
    W.top(d, B, BSH, 1010, pattern=BPL[0], folds=False)
    line(d, [(478, 520), (484, 700), (486, 1010)], 2.4, 0.6)
    for y in (610, 700, 790, 880, 970):
        d.circle(484, y, 6, "#f8f2e6", INK, 2)
    W.layer(d, B, BVE, 1000, "open", quilt=True)


cust("walkin_b", "stout", wb_wear, dict(sleeve=BSH, pattern=BPL[1], shop=0.45, cuff=dict(col=(BSH[0], BSH[1]), len=30, button="#f8f2e6"), over=W.vest_shoulder(BVE, W.STOUT, quilt=True)),
     back_of(BVE[1], 8), front=lambda d, C, p: W.shirt_collar(d, BSH, w=7), rest="pockets", talk="one", prop=("grip", W.paper_cup()), k=0.97)

CT = pal("#b5562e")


def wc_wear(d, B, C, pose):
    W.skirt(d, B, pal("#40382f"), top=1000, flare=8)
    W.top(d, B, CT, 1040, rib=(CT[1], CT[1]))
    W.chain(d, 730, 474)
    d.path(smooth([(474, 730, 'c'), (490, 754), (474, 786, 'c'), (458, 754)]), "#2f7f80", INK, 3)
    d.circle(470, 752, 3.4, "#c8f4ea")


cust("walkin_c", "soft", wc_wear, dict(sleeve=CT, cuff=dict(col=CT[1:], len=30, rib=True)), None, front=lambda d, C, p: W.turtle(d, CT, lambda q: G.follow(C, q)),
     rest="belt", talk="belt", prop=("phone", None), k=0.96)

DH, DO = pal("#b8b6b0"), pal("#8a6a44")


def wd_wear(d, B, C, pose):
    W.trousers(d, B, DO, top=900)
    W.top(d, B, DH, 940, folds=False)
    line(d, [(470, 540), (473, 620)], 2.4, 0.6)
    s = smooth([(388, 660, 'c'), (560, 656, 'c'), (566, 780), (W.at(B["R"], 880) - 4, 890), (W.at(B["R"], 1010) - 4, 1010, 'c'), (W.at(B["L"], 1010) + 6, 1010, 'c'), (W.at(B["L"], 880) + 6, 890), (380, 780)])
    for p in ([(396, 676), (386, 580), (376, 494)], [(552, 672), (566, 580), (574, 498)]):
        line(d, p, 33)
        line(d, p, 25, None, DO[1])
        d.path(smooth([(x - 8, y) for x, y in p], False), "none", "#d8b060", 1.8, 0.8, ' stroke-dasharray="6 4"')
        d.path(smooth([(x + 8, y) for x, y in p], False), "none", "#d8b060", 1.8, 0.8, ' stroke-dasharray="6 4"')
    d.shaded(s, DO[0], [(smooth([(260, 640), (424, 640), (420, 800), (366, 1020), (260, 1020)]), DO[1]), (smooth([(530, 660), (566, 660), (570, 790), (540, 760)]), DO[3], 0.7)], sw=4)
    d.path("M%d 1006L%d 1006" % (W.at(B["L"], 1006) + 9, W.at(B["R"], 1006) - 7), "none", DO[0], 7)
    d.path("M%d 1006L%d 1006" % (W.at(B["L"], 1006) + 9, W.at(B["L"], 1006) + 66), "none", DO[1], 7)
    d.path("M394 674L556 670", "none", "#d8b060", 2, 0.8, ' stroke-dasharray="7 5"')
    line(d, [(W.at(B["L"], 940) + 8, 936), (470, 948), (W.at(B["R"], 940) - 6, 936)], 2.6, 0.5)
    for x, y in ((396, 672), (552, 668)):
        d.rect(x - 13, y - 14, 26, 28, BRASS, INK, 3, rx=5)
        d.circle(x, y, 4, "#8a6a2a", INK, 1.6)
    line(d, [(462, 690), (462, 740)], 9)
    line(d, [(462, 690), (462, 740)], 5.5, None, "#c0494a")
    W.patch_pocket(d, DO, 430, 714, 88, 88, stitch="#d8b060")
    d.circle(W.at(B["L"], 940) + 18, 960, 7, BRASS, INK, 2.4)


cust("walkin_d", "broad", wd_wear, dict(sleeve=DH, roll=0.4, hairy=True, rollcuff=dict(col=(DH[3], DH[0]), len=26, puff=2)), None, front=lambda d, C, p: W.crew(d, DH, 18),
     rest="hip", talk="one", near="hip", prop=("grip", W.wrench), k=1.01)

EJ, ET = pal("#b89c70"), pal("#2a2a2e")
ERIB = ("#7a6244", "#5a4a3a")


def we_wear(d, B, C, pose):
    W.trousers(d, B, pal("#3e4656"), top=960)
    W.inner(d, ET, 1010)
    W.layer(d, B, EJ, 1000, "open", rib=ERIB)
    for e in W.edges("open", 994):
        d.path(smooth(e, False), "none", "#d8d2c4", 3, None, ' stroke-dasharray="4 4"')
    for a, b in (((338, 850), (372, 930)), ((612, 846), (586, 926))):
        line(d, [a, b], 6, 0.9)
        line(d, [a, b], 2, None, EJ[3])


cust("walkin_e", "broad", we_wear, dict(sleeve=EJ, cuff=dict(col=ERIB, len=32, rib=True), over=W.collar_over(lambda d, s: W.rib_collar(d, ERIB, s))), back_of(ERIB[1], 8),
     front=lambda d, C, p: (W.crew(d, ET, 14), W.rib_collar(d, ERIB)), rest="pockets", talk="one", prop=("phone", None), k=1.0)

FS_, FCB = pal("#3657a0"), W.cable("#22386c", "#6a88cc", xs=(338, 420, 540, 598))


def wf_wear(d, B, C, pose):
    W.trousers(d, B, pal("#5a5660"), top=1000, crease=True, pockets=False)
    W.top(d, B, FS_, 1050, pattern=FCB[0], rib=(FS_[1], FS_[1]), folds=False)


cust("walkin_f", "slim", wf_wear, dict(sleeve=FS_, pattern=FCB[1], shop=0.6, cuff=dict(col=FS_[1:], len=28, rib=True)), back_of(WHITE[1]),
     front=lambda d, C, p: (W.crew(d, (FS_[1], FS_[2]), 14), W.shirt_collar(d, WHITE, open_=True)), rest="folded", talk="belt", prop=("drop", W.swatch("#d9826e")), k=0.94)

GS, GT = pal("#3e6a4e"), pal("#3a3a40")
GPL = W.plaid("#24402e", "#c8d8b0", 50, 14, 0.55)


def wg_wear(d, B, C, pose):
    W.trousers(d, B, JEAN, top=970)
    W.inner(d, GT, 1010)
    W.layer(d, B, GS, 1070, "open", pattern=GPL[0])
    W.button_row(d, [(558, 640), (562, 760), (558, 880), (555, 1000)], "#f4ead7", 6)
    W.patch_pocket(d, GS, 346, 664, 70, 76)


cust("walkin_g", "slim", wg_wear, dict(sleeve=GS, pattern=GPL[1], shop=0.45, roll=0.42, rollcuff=dict(col=(GS[3], GS[0]), len=32, puff=8), over=W.collar_over(lambda d, s: W.jacket_collar(d, GS, side=s))), back_of(GS[1]),
     front=lambda d, C, p: (W.crew(d, GT, 14), W.jacket_collar(d, GS)), rest="pockets", talk="both", prop=("grip", W.paper_cup("#3e6a4e")), aw=(108, 98, 90, 80, 60), hand_s=1.02, k=1.0)

VP = pal("#7a2e4a")


def wh_wear(d, B, C, pose):
    W.trousers(d, B, pal("#40506a"), top=1000)
    W.top(d, B, VP, 1050, rib=(VP[1], VP[1]))
    v = smooth([(402, 470, 'c'), (426, 507), (468, 519), (512, 507), (538, 470, 'c'), (520, 560), (474, 666, 'c'), (424, 560)])
    d.shaded(v, CREAM[0], [(smooth([(396, 470), (440, 530), (474, 670), (400, 580)]), CREAM[1])], stroke=None)
    line(d, [(426, 507), (468, 519), (512, 507)], 2.6, 0.7)
    for p, c in (([(398, 468, 'c'), (384, 484, 'c'), (412, 580), (470, 692, 'c'), (474, 662, 'c'), (430, 570)], VP[2]), ([(540, 468, 'c'), (555, 484, 'c'), (532, 580), (474, 694, 'c'), (474, 662, 'c'), (516, 570)], VP[1])):
        d.path(smooth(p), c, INK, 3.2)


cust("walkin_h", "soft", wh_wear, dict(sleeve=VP, cuff=dict(col=VP[1:], len=30, rib=True)), back_of(VP[1]), rest="belt", talk="one", prop=("phone", None), k=0.97)


# ============================================================================ Swapline sellers
import sellers as SE  # noqa: E402



def kenny_back(d, C):
    """The peak of a cap worn backwards, behind the head."""
    cp = ("#b8483c", "#953a30", "#742c25", "#d8705e")
    d.shaded(smooth([(226, 252, 'c'), (190, 256), (154, 272), (134, 298), (138, 314), (168, 308), (204, 300), (232, 300, 'c')]), cp[1],
             [(smooth([(130, 300), (180, 286), (236, 284), (236, 310), (130, 322)]), cp[2])], sw=3.6)


def kenny_cap(d, C, e=None):
    cp, h = ("#b8483c", "#953a30", "#742c25", "#d8705e"), SE.KH
    d.path(smooth([(206, 280, 'c'), (240, 276, 'c'), (238, 314), (231, 348, 'c'), (222, 346, 'c'), (216, 318), (206, 308, 'c')]), h[0], INK, 2.4)
    d.begin(transform="translate(0 -5)")
    crown = smooth([(200, 304, 'c'), (192, 262), (202, 218), (232, 184), (278, 166), (328, 165), (372, 181), (398, 215), (408, 254), (408, 288, 'c'), (356, 276), (304, 273), (250, 282)])
    d.shaded(crown, cp[0], [(smooth([(180, 230), (226, 196), (236, 250), (246, 304), (190, 330)]), cp[1]), (smooth([(330, 172), (368, 184), (392, 214), (400, 250), (380, 226), (356, 200)]), cp[3], 0.9)],
             rim=("#ffc0a0", 0.5, -6, 4, 8))
    for p in ([(304, 166), (270, 192), (252, 234), (252, 280)], [(310, 167), (356, 186), (384, 222), (390, 280)]):
        line(d, p, 2.2, 0.5)
    d.ellipse(306, 165, 10, 4.5, cp[2], INK, 2.6)
    # the gap over the forehead with the strap across it
    d.path(smooth([(282, 276, 'c'), (290, 248), (326, 236), (360, 249), (368, 278, 'c'), (326, 273)]), h[1], INK, 3)
    line(d, [(300, 262), (318, 248), (346, 250)], 3, 0.8, h[2])
    d.shaded(smooth([(272, 268, 'c'), (326, 262), (376, 270, 'c'), (376, 284, 'c'), (326, 277), (272, 283, 'c')]), cp[1], [], sw=2.8)
    for x in (300, 318, 336, 354):
        d.circle(x, 270, 2.6, "#f0d8c0")
    d.end()


def skye_back(d, C):
    d.shaded(smooth([(196, 262), (226, 206), (290, 184), (356, 188), (404, 222), (418, 280), (410, 330), (300, 320), (220, 330), (194, 320)]), SE.SH[1], [], sw=3.5)


SE.KENNY.update(hair_back=kenny_back, extras=kenny_cap, hairshadow=None)
SE.KENNY.pop("hair_front", None)
SE.SKYE.update(hair_back=skye_back, earring=lambda d, C: (d.ellipse(214, 386, 9, 11, "#f6f4ef", INK, 2.4), d.circle(216, 382, 3, "#c8c4bc")))


def seller(persona, *a, **kw):
    cid, C, shape, hs = SE.SELLERS[persona]
    F.SHAPES[persona] = shape
    F.H_SCALE[persona] = hs
    SP[persona] = person({k: v for k, v in C.items() if k not in ("poses", "arm")}, *a, **kw)


KG = pal("#9a9a94")


def kenny_art(d, B, C):
    for x, y, rx, o in ((398, 700, 22, 0.35), (556, 800, 20, 0.3), (430, 820, 14, 0.25)):
        d.ellipse(x, y, rx, rx * 0.6, KG[2], op=o)
    # a work glove hanging out of the pocket
    d.shaded(smooth([(560, 900, 'c'), (590, 892, 'c'), (606, 940), (604, 990), (592, 1010), (582, 984), (576, 1006), (566, 976), (560, 940)]), "#d8a848", [(smooth([(556, 940), (580, 950), (576, 1012), (556, 1000)]), "#a87c2c")], sw=3)


seller("clueless", "soft", hoodie_wear(KG, JEAN, art=kenny_art), dict(sleeve=KG, cuff=dict(col=KG[1:], len=30, rib=True), over=W.collar_over(lambda d, s: W.hood_front(d, KG, side=s))), lambda d, C: W.hood_back(d, KG),
       front=lambda d, C, p: W.hood_front(d, KG), rest="folded", talk="both", prop=("phone", None), aw=(112, 102, 96, 86, 64), hand_s=1.0, k=0.98)

RS, RV = ("#7a9cc0", "#5c7ea4", "#446386", "#a4bfda"), pal("#3d5a45")


def rhonda_wear(d, B, C, pose):
    W.trousers(d, B, pal("#5a4f44"), top=970)
    W.top(d, B, RS, 1010, folds=False)
    line(d, [(478, 520), (484, 700), (486, 1010)], 2.4, 0.6)
    for y in (600, 690, 780, 870, 960):
        d.circle(484, y, 6, "#f8f2e6", INK, 2)
    W.layer(d, B, RV, 1040, "open")
    line(d, [(374, 660), (376, 700)], 8)
    line(d, [(374, 660), (376, 700)], 4.5, None, "#e8b040")
    W.patch_pocket(d, RV, 352, 676, 60, 66)
    W.patch_pocket(d, RV, 344, 930, 84, 88, flap=True, button="#d9b45a")


seller("savvy", "soft", rhonda_wear, dict(sleeve=RS, cuff=dict(col=RS[1:], len=30, button="#f8f2e6"), over=W.vest_shoulder(RV, W.SOFT)), back_of(RS[1]),
       front=lambda d, C, p: (W.shirt_collar(d, RS), W.tape_round_neck(d)), rest="hip", talk="one", near="hip", prop=("grip", W.lens()), k=0.96)

YS = pal("#ab9bca")


def skye_wear(d, B, C, pose):
    W.trousers(d, B, pal("#4a4652"), top=1010)
    W.top(d, B, YS, 1080, rib=(YS[1], YS[1]), grow=16, rim="#f0e4ff")
    d.path(smooth([(470, 664, 'c'), (444, 690), (440, 740), (464, 784), (500, 796, 'c'), (478, 760), (468, 716)]), "#f0e8d8", INK, 3)
    for x, y, k in ((510, 700, 1.0), (536, 668, 0.75)):
        d.path("M%s %sh%sl%s %sh%s" % tuple(f(round(v, 1)) for v in (x, y, 26 * k, -26 * k, 28 * k, 26 * k)), "none", "#f0e8d8", 5.5)


seller("flaky", "soft", skye_wear, dict(sleeve=YS, cuff=dict(col=YS[1:], len=30, rib=True, puff=8)), back_of(YS[1], 8), front=lambda d, C, p: W.wide_neck(d, YS),
       rest="belt", talk="one", prop=("phone", None), aw=(116, 108, 102, 94, 72), k=0.94)

XS, XV = ("#e08a76", "#bf6c5a", "#98503f", "#f4b09c"), pal("#2e2d33")


def dex_wear(d, B, C, pose):
    W.trousers(d, B, pal("#33394a"), top=960, belt="#2a2020")
    W.top(d, B, XS, 1000, folds=False)
    line(d, [(478, 520), (482, 640)], 2.4, 0.6)
    for y in (590, 636):
        d.circle(480, y, 5.5, "#f8f2e6", INK, 2)
    W.layer(d, B, XV, 1010, "open", quilt=True)


seller("scammer", "broad", dex_wear, dict(sleeve=XS, cuff=dict(col=XS[1:], len=26, puff=2), over=W.vest_shoulder(XV, W.BROAD, quilt=True)), back_of(XV[1], 8),
       front=lambda d, C, p: (W.shirt_collar(d, XS, w=6), line(d, [(424, 540), (446, 590), (472, 604), (500, 588), (516, 540)], 5.5), line(d, [(424, 540), (446, 590), (472, 604), (500, 588), (516, 540)], 3, None, BRASS)),
       rest="pockets", talk="both", prop=("drop", W.drop_keys("#26303d")), k=1.0)

MD, MS = ("#f2e6d8", "#dccab4", "#c0aa90", "#fdf6ea"), ("#9a8ab8", "#7e6ea0", "#64578a", "#b8aad0")
MFL = W.floral("#d9808a", "#8fa58a")


def marj_wear(d, B, C, pose):
    W.skirt(d, B, MD, top=900, flare=20, pattern=MFL[0])
    W.top(d, B, MD, 910, pattern=MFL[0], folds=False)
    b = smooth([(W.at(B["L"], 890) - 2, 886, 'c'), (470, 900), (W.at(B["R"], 890) + 2, 886, 'c'), (W.at(B["R"], 920) + 2, 918, 'c'), (470, 932), (W.at(B["L"], 920) - 2, 918, 'c')])
    d.shaded(b, MS[1], [], sw=3.2)


seller("sentimental", "soft", marj_wear, dict(sleeve=MD, pattern=MFL[1], shop=0.6, cuff=dict(col=(MD[3], MD[1]), len=24, puff=4), over=W.shawl(MS)), back_of("#e8e2d8"),
       front=lambda d, C, p: (W.shawl_front(d, MS), W.pearls(d, 556, 46), W.peterpan(d, ("#fbf8f0", "#e0dacd"))), rest="folded", talk="belt", prop=("pinch", W.photo), k=0.93)


# ============================================================================ the storage auction's rival bidders
def flat_cap(d, C, e=None):
    """Tweed flat cap: the crown slopes forward and is stitched down onto a short stiff brim."""
    t = ("#8c7f6c", "#6e6253", "#55493d", "#ab9e88")
    d.path(smooth([(206, 280, 'c'), (240, 276, 'c'), (237, 310), (231, 342, 'c'), (223, 340, 'c'), (217, 316), (206, 308, 'c')]), "#cfc8bc")
    d.path(smooth([(236, 286), (300, 278), (392, 274), (394, 300), (330, 306), (262, 304), (232, 304)]), C["skin"][1], op=0.75)
    crown = smooth([(200, 300, 'c'), (188, 262), (194, 222), (226, 190), (276, 174), (330, 174), (378, 192), (412, 226), (428, 262, 'c'), (376, 262), (326, 264), (276, 272), (236, 286)])
    d.shaded(crown, t[0], [(smooth([(180, 230), (222, 200), (236, 250), (244, 300), (184, 320)]), t[1]), (smooth([(316, 182), (366, 194), (400, 224), (410, 250), (380, 234), (344, 208)]), t[3], 0.8),
                           (smooth([(230, 286), (280, 264), (330, 254), (430, 252), (430, 280), (236, 300)]), t[2], 0.4)], rim=("#ffd8a0", 0.5, -6, 4, 8))
    d.begin(clip=d.clip(crown))
    for i in range(-3, 14):
        d.line("M%d 160L%d 310" % (190 + i * 20, 170 + i * 20), 1.6, col="#e0d4bc", op=0.4)
        d.line("M%d 160L%d 310" % (176 + i * 20, 216 + i * 20), 1.6, col="#3f352b", op=0.35)
    d.end()
    d.path(crown, "none", INK, 4)
    line(d, [(284, 174), (262, 204), (250, 240), (252, 280)], 2.2, 0.5)
    line(d, [(296, 174), (344, 196), (376, 228), (388, 262)], 2.2, 0.5)
    d.ellipse(290, 174, 10, 4.5, t[2], INK, 2.6)
    brim = smooth([(268, 276, 'c'), (322, 262), (376, 258), (428, 260, 'c'), (452, 270), (462, 284), (448, 294), (410, 294), (360, 290), (308, 290)])
    d.shaded(brim, t[1], [(smooth([(276, 284), (360, 284), (464, 282), (450, 302), (300, 300)]), t[2])], rim=("#ffd8a0", 0.35, -3, 3, 5))


def pompom_hat(d, C, e=None):
    b = ("#d77f86", "#b25e66", "#8e4650", "#efa6aa")
    d.circle(300, 134, 27, b[3], INK, 3.4)
    for x, y in ((286, 124), (304, 118), (316, 134), (292, 142), (306, 136)):
        d.line("M%d %dl6 5" % (x, y), 2, col=b[1], op=0.9)
    beanie(d, C, t=b, hair="#b0603e", rim="#ffe0b0", pin=False)


def mesh_cap(d, C, e=None):
    """Walt's trucker cap: green front, cream mesh behind it, a little truck on the patch."""
    def mesh(d):
        back = smooth([(180, 330), (180, 160), (306, 160), (268, 194), (250, 236), (256, 292)])
        d.path(back, "#e4dac4")
        d.path(smooth([(180, 330), (180, 230), (222, 200), (232, 250), (240, 310)]), "#c4b896")
        for y in range(180, 300, 13):
            for x in range(196, 296, 13):
                if x < 262 + max(0, (200 - y)):
                    d.circle(x + (y // 13 % 2) * 6, y, 2, "#9a8c6c", op=0.8)
    G.ball_cap(d, C, ("#4f7a44", "#3e6136", "#2e4a28", "#73a064"), hair="#6b3f26", rim="#c8e0b0", patch=False, cloth=mesh)
    d.path(smooth([(306, 196), (338, 192), (366, 197), (373, 218), (366, 240), (338, 244), (308, 241), (300, 218)]), "#f4ead7", INK, 3)
    d.rect(311, 208, 31, 17, "#c46a5a", INK, 1.8)
    d.path("M342 213L356 213L363 221L363 225L342 225Z", "#c46a5a", INK, 1.8)
    d.circle(322, 227, 4.4, INK)
    d.circle(352, 227, 4.4, INK)


def bidder(cid, src, shape, *a, **kw):
    F.SHAPES[cid], F.H_SCALE[cid] = RIVAL_SHAPES[shape]
    SP[cid] = person({k: v for k, v in src.items() if k not in ("poses", "arm")}, *a, **kw)


RJ, RT = ("#5f7f9e", "#4a6680", "#384f64", "#86a3bd"), pal("#d9cdb4")
RUST = ("#b0563e", "#8a3f2d", "#6c3022", "#d07a5e")


def rv_hank_wear(d, B, C, pose):
    W.trousers(d, B, pal("#6a5c4a"), top=970)
    W.inner(d, RT, 1010, placket=True)
    W.layer(d, B, RJ, 1080, "open", stitch="#d8c8a0")
    W.patch_pocket(d, RJ, 342, 930, 86, 96, stitch="#d8c8a0")
    line(d, [(598, 636), (600, 700)], 13)
    line(d, [(598, 636), (600, 700)], 8, None, "#e8c060")
    W.patch_pocket(d, RJ, 570, 668, 64, 72)


def rv_hank_neck(d, side=0):
    W.jacket_collar(d, RJ, 4, side)
    d.begin(clip=d.clip("M200 400H%dV620H200Z" % (421 if side < 0 else 740) if side <= 0 else "M508 400H740V620H508Z"))
    d.shaded(smooth([(388, 452), (374, 490), (404, 528), (468, 546), (530, 528), (560, 490), (544, 452), (506, 480), (468, 488), (426, 480)]), RUST[0], [(smooth([(372, 494), (468, 520), (564, 494), (540, 552), (396, 552)]), RUST[1])], sw=3.8)
    for x0, y0, x1, y1 in ((404, 474, 398, 516), (430, 490, 426, 532), (458, 497, 456, 540), (486, 497, 490, 540), (514, 488, 522, 528), (536, 472, 548, 508)):
        d.line("M%d %dL%d %d" % (x0, y0, x1, y1), 2, op=0.35)
    d.end()


def rv_hank_front(d, C, p):
    # knitted scarf, wound once, one end hanging
    d.shaded(smooth([(506, 520, 'c'), (546, 520, 'c'), (562, 640), (560, 752, 'c'), (512, 756, 'c'), (508, 640)]), RUST[0], [(smooth([(540, 520), (570, 520), (570, 760), (544, 760)]), RUST[1])], sw=3.6)
    for y in (610, 650, 690, 726):
        line(d, [(512, y), (536, y + 5), (558, y)], 2.4, 0.8, RUST[3])
    for x in (516, 526, 536, 546, 556):
        line(d, [(x, 752), (x - 1, 776)], 3.2, None, RUST[1])
    rv_hank_neck(d)


bidder("rv_hank", dict(GR.HANK, extras=lambda d, C, e: (GR.hank_stubble(d, C), flat_cap(d, C)), hairshadow=None, hair_back=None), "hank", "broad", rv_hank_wear, dict(sleeve=RJ, cuff=dict(col=RJ[1:], len=30, button=BRASS), over=W.collar_over(lambda d, s: rv_hank_neck(d, s))),
       back_of(RJ[1], 8), front=rv_hank_front, rest="pockets", talk="one", prop=("pinch", W.pencil()), k=0.96)

def rico_hair(d, C):
    """Short faded sides and a combed-back quiff, rounded off over the far temple."""
    h = ("#2a1f1a", "#17110e", "#5a463c")
    d.path(smooth([(203, 268, 'c'), (232, 250, 'c'), (238, 290), (232, 326), (224, 346, 'c'), (215, 342, 'c'), (208, 312)]), "#4a382e", INK, 2.6)
    q = smooth([(206, 280, 'c'), (198, 236), (216, 188), (262, 154), (322, 144), (376, 156), (405, 186), (410, 230), (393, 284, 'c'), (386, 258), (362, 238), (322, 238), (276, 238), (242, 250), (222, 276, 'c')])
    d.shaded(q, h[0], [(smooth([(190, 230), (226, 206), (240, 246), (226, 290), (196, 290)]), h[1]), (smooth([(262, 176), (322, 158), (378, 172), (400, 200), (350, 186), (296, 188)]), h[2], 0.9)],
             rim=("#ffd8a0", 0.45, -5, 3, 6))
    for p in ([(224, 246), (254, 206), (312, 188), (374, 196)], [(250, 244), (286, 216), (342, 208), (396, 226)], [(292, 236), (326, 222), (364, 222), (396, 240)]):
        line(d, p, 2, 0.8, h[2])


YJ, YT = ("#e0b33e", "#b88d2a", "#8f6a1c", "#f2d27a"), pal("#2f3138")


def rico_wear(d, B, C, pose):
    W.trousers(d, B, pal("#3e4250"), top=960)
    W.inner(d, YT, 1010)
    W.layer(d, B, YJ, 1000, "open", rib=("#2f6f73", "#24565a"))
    for e in W.edges("open", 994):
        d.path(smooth(e, False), "none", "#e8e4da", 3, None, ' stroke-dasharray="4 4"')
    # contrast band across the chest
    for side, e, n in ((B["L"], W.edges("open", 994)[0], 1), (B["R"], W.edges("open", 994)[1], 0)):
        a, b = W.at(side, 690), W.at(e, 690)
        d.path("M%s 668L%s 676L%s 712L%s 704Z" % (f(a + (3 if n else -3)), f(b + (-3 if n else 3)), f(b + (-3 if n else 3)), f(a + (3 if n else -3))), "#2f6f73", INK, 2.6)


bidder("rv_rico", dict(GR.RICO, hair_back=None, hair_front=rico_hair), "rico", "slim", rico_wear, dict(sleeve=YJ, cuff=dict(col=("#2f6f73", "#24565a", "#1b4245"), len=30, rib=True), over=W.collar_over(lambda d, s: W.rib_collar(d, ("#2f6f73", "#24565a"), s))), back_of("#24565a", 6),
       front=lambda d, C, p: (W.crew(d, YT, 14), [d.path("M424 540C436 584 456 602 472 602C492 602 508 582 518 540", "none", c, w) for c, w in ((INK, 6), ("#e4c25a", 3.2))], W.rib_collar(d, ("#2f6f73", "#24565a"))), rest="hip", talk="both", near="hip", prop=("phone", None), aw=(110, 100, 94, 84, 62), hand_s=1.02, k=1.0)

PK, PKT = ("#5d8a6a", "#486e54", "#375640", "#82ab8c"), pal("#efe4cf")


def dolores_wear(d, B, C, pose):
    W.trousers(d, B, pal("#5c5060"), top=1010)
    W.inner(d, PKT, 1040)
    W.layer(d, B, PK, 1090, "open", quilt=True)
    for e in W.edges("open", 1086):
        d.path(smooth(e, False), "none", "#c9a24a", 3, None, ' stroke-dasharray="4 4"')


bidder("rv_dolores", dict(GR.DOLORES, extras=lambda d, C, e: (pompom_hat(d, C), GR.dolores_glasses(d, C)), hairshadow=None), "dolores", "soft", dolores_wear, dict(sleeve=PK, cuff=dict(col=PK[1:], len=28, rib=True), over=W.collar_over(lambda d, s: W.jacket_collar(d, ("#486e54", "#375640", "#2a4432", "#5d8a6a"), 6, s))), back_of(PK[2], 8),
       front=lambda d, C, p: (W.crew(d, PKT, 18), W.jacket_collar(d, ("#486e54", "#375640", "#2a4432", "#5d8a6a"), 6)), rest="folded", talk="one", prop=("grip", W.paper_cup("#c46a5a")), aw=(114, 104, 98, 88, 64), k=0.95)

VJ, SHERPA = ("#a8463a", "#86352c", "#682820", "#c8665a"), ("#efe4cf", "#d8c9ab", "#b8a884", "#fbf4e4")


def rv_walt_wear(d, B, C, pose):
    W.trousers(d, B, pal("#5a5348"), top=980)
    W.inner(d, pal("#3b3a40"), 1010)
    W.layer(d, B, VJ, 1060, "open")
    W.button_row(d, [(560, 640), (563, 760), (558, 880), (556, 1000)], "#3b2a20", 8)
    W.patch_pocket(d, VJ, 330, 910, 90, 100)
    d.rect(352, 876, 46, 46, "#e0b84a", INK, 3.4, rx=8)
    d.circle(375, 899, 11, "#3b2a20")
    d.circle(375, 899, 4, "#e0b84a")
    W.patch_pocket(d, VJ, 336, 664, 74, 78, flap=True, button="#3b2a20")


def sherpa(d, side=0):
    W.jacket_collar(d, SHERPA, 7, side)
    for x, y in ((372, 480), (364, 506), (384, 500), (366, 532), (390, 530), (392, 474), (560, 480), (566, 506), (548, 500), (564, 530), (550, 536)):
        if side == 0 or (x > 470) == (side > 0):
            d.circle(x, y, 4, "#ffffff", op=0.85)


bidder("rv_walt", dict(GR.WALT, extras=lambda d, C, e: mesh_cap(d, C), hairshadow=None, hair_back=None), "walt", "stout", rv_walt_wear, dict(sleeve=VJ, cuff=dict(col=SHERPA, len=26, puff=10), over=W.collar_over(lambda d, s: sherpa(d, s))), back_of(SHERPA[1], 12),
       front=lambda d, C, p: (W.crew(d, pal("#3b3a40"), 16), sherpa(d)), rest="hip", talk="one", near="hip", prop=("drop", W.brass_tape), k=0.99)

LN, LS = ("#e6d6b4", "#cdb98e", "#a8946a", "#f6ead0"), pal("#9fc0cc")


def panama_wear(d, B, C, pose):
    W.trousers(d, B, LN, top=950, crease=True, pockets=False)
    W.inner(d, LS, 965)
    W.necktie(d, pal("#2d3e5c"), 880)
    W.layer(d, B, LN, 1098, "blazer")
    W.lapels(d, LN, "notch", (LN[3], LN[0], LN[1], "#fdf6e4"))
    W.button_row(d, [(494, 846), (502, 930)], "#8a6a44", 8.5)
    W.welt(d, LN, 564, 666, 60, "#c46a5a")
    W.flap(d, LN, 330, 966, 84)
    W.flap(d, LN, 542, 972, 74, True)


bidder("rv_panama", dict(GP.PANAMA), "panama", "broad", panama_wear, dict(sleeve=LN, cuff=dict(col=LS, len=18, puff=0)), back_of(LS[1], 4), front=lambda d, C, p: W.shirt_collar(d, LS, w=4),
       rest="carry", talk="one", near="carry", carried=(W.book("#2d3e5c"), 0.8), prop=("grip", W.lens()), aw=(110, 100, 94, 84, 62), k=0.98)


# plain, clean brows for everyone who had the loose-haired "thick" ones (Monti: hair poking through looks wrong)
for _id, _s in F.SHAPES.items():
    if _s.get("bstyle") == "thick":
        F.SHAPES[_id] = dict(_s, bstyle="plain")

F.SHAPES["ike"] = dict(F.SHAPES["ike"], bstyle="plain")


CROPPED = ("ike", "pip", "ambrose", "kenji", "walkin_b", "walkin_d", "walkin_f", "walkin_g", "savvy", "scammer")


def trim_far(back, cropped=False):
    """Short hair: nothing sticks out behind the far temple (nor behind the crown, on a cropped head)."""
    def draw(d, C):
        d.begin(clip=d.clip("M-150 -250H380V750H-150Z" if cropped else "M-150 -250H750V244L390 262V750H-150Z"))
        back(d, C)
        d.end()
    return draw


for _id in ("hazel", "lou", "mabel", "birdie", "flaky") + CROPPED:
    _s = SP[_id]["src"]
    if _s.get("hair_back"):
        SP[_id]["src"] = dict(_s, hair_back=trim_far(_s["hair_back"], _id in CROPPED))

# ---------------------------------------------------------------- the two extra looks of each seller persona
import inspect  # noqa: E402
import re  # noqa: E402
import seller_variants as SV  # noqa: E402

HEX = re.compile(r"#[0-9a-fA-F]{6}")
HEADWEAR = {"clueless": ("#b8483c", "#953a30", "#742c25", "#d8705e", "#ffc0a0"), "flaky": ("#8fa58a",)}
VARIANTS = {}
for _p, _plan in SV.PLAN.items():
    for _i, _v in enumerate(_plan):
        VARIANTS["%s_%s" % (_p, "bc"[_i])] = (_p,) + _v
# each look stands a little differently too
STANCE = {"clueless_b": dict(rest="pockets"), "clueless_c": dict(rest="hip", near="hip"), "savvy_b": dict(rest="folded", near="side"), "savvy_c": dict(rest="belt", talk="belt"),
          "flaky_b": dict(rest="folded", talk="both"), "flaky_c": dict(rest="sides"), "scammer_b": dict(rest="hip", near="hip"), "scammer_c": dict(rest="folded", talk="one"),
          "sentimental_b": dict(rest="belt", prop=("drop", W.held_by_handle(W.teacup(), -66, 24))), "sentimental_c": dict(rest="sides", talk="one", prop=("drop", W.swatch("#fbf4ea", "#d9808a")))}


def build(cid, pose, expr):
    """One finished drawing. The extra seller looks are the same design in other colours: skin, hair and clothes."""
    if cid not in VARIANTS:
        return G.build(cid, pose, expr)
    persona, skin_i, hair_i, shift = VARIANTS[cid]
    S = SP[persona]
    SP[cid] = dict(S, **STANCE[cid])
    F.SHAPES[cid], F.H_SCALE[cid] = F.SHAPES[persona], F.H_SCALE[persona]
    try:
        svg = G.build(cid, pose, expr)
        body = set(h.lower() for h in HEX.findall(G.build(cid, pose, expr, head=False)))
        full = set(h.lower() for h in HEX.findall(G.build(cid, pose, expr, body=False)))
    finally:
        del SP[cid]
    m = {}
    for a, b in zip(S["src"]["skin"], SV.SKINS[skin_i]):
        m[a.lower()] = b
    for a, b in zip(SV.HAIR_OF[persona], SV.HAIRS[hair_i]):
        m.setdefault(a.lower(), b)
    m.setdefault(S["src"]["brow"].lower(), SV.HAIRS[hair_i][1])
    keep = (full | {INK.lower(), "#ffffff", "#000000"}) - set(HEADWEAR.get(persona, ()))
    for h in (body - keep) | set(HEADWEAR.get(persona, ())):
        m.setdefault(h, SV.hue_shift(h, shift))
    return HEX.sub(lambda mo: m.get(mo.group(0).lower(), mo.group(0)), svg)


# ============================================================================ into the game
MOODS = dict(neutral="rest", smile="special", laugh="talk", worried="worry", annoyed="fold", surprised="worry", thinking="think")
MOOD_OF = {"dot": dict(smile="rest", thinking="special"), "benny": dict(surprised="talk")}


def pose_for(cid, mood):
    S = SP[VARIANTS[cid][0]] if cid in VARIANTS else SP[cid]
    talk = STANCE.get(cid, {}).get("talk", S.get("talk", "one"))
    if cid not in MOOD_OF and mood == "surprised" and talk == "both":
        return "talk"
    return MOOD_OF.get(cid, {}).get(mood, MOODS[mood])


def folder(cid):
    """Where the game keeps this person: a folder, or (the rivals) a file name to start from."""
    if cid == "rv_panama":
        return "scenes/hub/art/panama_"
    if cid.startswith("rv_"):
        return "scenes/venues/auction/rivals/" + cid[3:] + "_"
    base = cid.split("_")[0]
    if base in SE.SELLERS:
        return "scenes/venues/online/art/sellers/" + cid + "/"
    return ("art/customers/" if cid in CUST else "art/characters/") + cid + "/"


def moods_of(cid):
    if cid.startswith("rv_"):
        return GR.EXPRS
    return SE.EXPRS if cid.split("_")[0] in SE.SELLERS else F.EXPRESSIONS


EVERYONE = list(SP) + list(VARIANTS)


# The square round each head that small pictures (medallions, notes, the log) cut out, in head-local coordinates: from
# just above the hair or hat (by hand, each is different) to just below the lowest chin of any mood.
FACE_TOP = dict(flaky=85, lou=85, celeste=90, gus=95, june=105, mabel=105, rv_dolores=105, walkin_a=110, birdie=120, rv_rico=125,
                walkin_g=125, theo=130, benny=135, clueless=140, hank=140, rv_walt=140, kenji=145, rv_panama=145, savvy=145,
                walkin_d=145, vivian=150, walkin_b=150, walkin_h=150)
FACE_BOTTOM, FACE_MID = 497, 303


def face_box(cid):
    """The same square on the finished 900x1400 drawing."""
    cid = VARIANTS[cid][0] if cid in VARIANTS else cid
    y = FACE_TOP.get(cid, 155)
    w = FACE_BOTTOM - y
    x = FACE_MID - w / 2
    k = SP[cid]["k"]
    dy = 1400 * (1 - k) if k < 1 else 440 * (1 - k) + 2
    return [round(460 * (1 - k) + k * (G.HX + G.HK * x)), round(dy + k * (G.HY + G.HK * y)), round(w * k * G.HK), round(w * k * G.HK)]


def main(root, only=None):
    """python3 people.py <game folder> [ids]: writes every mood of everyone, one flat 900x1400 SVG each, and
    data/faces.json (where each face is on its drawing)."""
    with open(os.path.join(root, "data", "faces.json"), "w") as fh:
        fh.write("{\n" + ",\n".join(' "%s": %s' % (c, face_box(c)) for c in EVERYONE) + "\n}\n")
    for cid in only or EVERYONE:
        out = os.path.join(root, folder(cid))
        os.makedirs(os.path.dirname(out), exist_ok=True)
        big = 0
        for mood in moods_of(cid):
            s = build(cid, pose_for(cid, mood), mood)
            with open(out + mood + ".svg", "w") as fh:
                fh.write(s)
            big = max(big, len(s))
        print(cid, big)


if __name__ == "__main__":
    import people
    people.main(sys.argv[1], sys.argv[2:])
