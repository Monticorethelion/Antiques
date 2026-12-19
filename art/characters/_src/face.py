"""3/4-view head construction + expression system for the cast portraits (round 2 rebuild).

Construction (canvas 600x900, character faces the viewer's RIGHT):
  * skull top is shared (so hats/hair line up), the lower face is built per character from
    SHAPES[id]: jaw corners, chin width/position, far-cheek fullness.
  * the 3/4 centre line runs ~60% across the face (x ~ 326-334): nose ridge, philtrum, mouth
    centre and chin all sit on it; the far half of the mouth is foreshortened.
  * eyes are drawn in a local frame where +x is the INNER corner (near eye unmirrored, far eye
    mirrored + narrowed), so lid shapes are authored once per expression.
  * the nose is a closed construction: a bridge line flowing out of the near brow, a ridge
    highlight, a tip/underside wedge, an alar wing + nostril, side-plane shading and a cast
    shadow under the tip.
Expressions change lids, iris size/gaze, brows (with creases), mouth, blush/sweat overlays and
the head pose (tilt + offset) and shoulders; gen.py applies POSE.
"""
import math
from svglib import smooth, poly, INK, f

EYE_WHITE = "#fbf5ec"

# --------------------------------------------------------------------------- expressions
# lid: (upper outer, upper inner, lower) height multipliers; look: gaze in px (world x / y)
EXPR = {
    "neutral":   dict(lid=(1.0, 1.05, 1.0), look=(3, 1), brow=(0, 0, 0), fbrow=None, mouth="neutral", blush=0.22),
    "smile":     dict(lid=(0.8, 0.86, 0.1), look=(2, 0), brow=(-5, -7, -3), fbrow=None, mouth="smile", blush=0.5,
                      cheek_up=True),
    "laugh":     dict(lid="happy", look=(0, 0), brow=(-10, -13, -6), fbrow=None, mouth="laugh", blush=0.7, hatch=True),
    "worried":   dict(lid=(0.7, 1.7, 1.1), inner_up=9, look=(-6, 6), brow=(-32, -11, 13), fbrow=None,
                      mouth="worried", blush=0.12, sweat=True, crease="worry"),
    "annoyed":   dict(lid=(0.4, 0.34, 0.72), look=(8, 2), brow=(16, 5, -6), fbrow=(14, 3, -5), mouth="annoyed",
                      blush=0.36, crease="frown", annoy_tone=True),
    "surprised": dict(lid=(1.6, 1.6, 1.45), look=(0, 0), brow=(-23, -26, -18), fbrow=None, mouth="surprised",
                      blush=0.3, small_iris=True, shock=True),
    "thinking":  dict(lid=(0.6, 0.7, 0.95), look=(13, -12), brow=(10, 6, 2), fbrow=(-22, -25, -14), mouth="thinking",
                      blush=0.18),
}
EXPRESSIONS = list(EXPR.keys())

# head pose per expression: (tilt degrees, dx, dy) about the neck pivot, shoulder raise in px (neg = up)
# round 4: pushed so the poses read at ~300 px tall: laugh throws the head back, surprised recoils,
# annoyed juts the head forward and down, thinking cocks it.
POSE = {
    "neutral": (0, 0, 0, 0),
    "smile": (3, 0, -2, 0),
    "laugh": (-10, -8, -8, -10),
    "worried": (-4, -8, 10, -16),
    "annoyed": (6, 10, 12, 4),
    "surprised": (-9, -10, -14, -12),
    "thinking": (9, 4, 0, 0),
}
# whole-figure lean (deg about a point below the waist): + leans toward the facing side
LEAN = {"smile": 1, "laugh": -3, "worried": -1.5, "annoyed": 2.5, "surprised": -3.5, "thinking": 1.5}
PIVOT = (300, 475)
# per-character head construction scale about the eye line (jaw width / face length vary per person)
HS_ORIGIN = (306, 352)
H_SCALE = {
    "dot": (0.95, 0.98), "benny": (0.97, 1.05), "vivian": (0.92, 1.06), "gus": (1.08, 1.0),
    "marisol": (1.0, 0.97), "ike": (1.06, 1.03), "june": (1.05, 0.95), "hazel": (0.98, 0.99), "pip": (1.0, 1.0),
}

NEAR_EYE = (270, 352)
FAR_EYE = (350, 350)
MOUTH = (325, 432)

# --------------------------------------------------------------------------- per-character faces
BASE = dict(
    # head
    fj=(382, 428), ch=(326, 467), cw=12, nj=(248, 447), cheek=0, nc=(214, 378), sq=False,
    # eyes
    ew=1.0, eh=1.0, tilt=0, ir=13.5, hood=0,
    # brows
    bw=10, arch=6, bstyle="plain",
    # nose
    nw=1.0, nt=0, ny=0, bump=0,
    # mouth
    mw=1.0, lf=1.0, my=0,
)
SHAPES = {
    # 71, soft narrow face, slightly hooded wry eyes, thin lips, fine nose
    "dot": dict(fj=(378, 430), ch=(322, 466), cw=11, nj=(250, 446), cheek=-1,
                ew=0.96, eh=0.82, tilt=3, ir=12, hood=2, bw=7, arch=9,
                nw=0.9, nt=-1, ny=1, mw=0.88, lf=0.6, age=3),
    # 26, youthful defined jaw, round open eyes, thick straight brows, broad nose, full lips
    "benny": dict(fj=(386, 432), ch=(328, 473), cw=14, nj=(244, 449), cheek=-1,
                  ew=1.0, eh=1.08, tilt=0, ir=14, bw=12.5, arch=3, bstyle="thick",
                  nw=1.3, nt=-2, ny=2, mw=1.06, lf=1.35),
    # 40s, sharp narrow chin, high cheekbones, cat eyes, high thin arched brows, narrow pointed nose
    "vivian": dict(fj=(382, 424), ch=(327, 474), cw=6, nj=(256, 446), cheek=-1, nc=(216, 376),
                   ew=1.05, eh=0.86, tilt=-5, ir=12.5, bw=7.5, arch=9, bstyle="sharp",
                   nw=0.85, nt=3, ny=0, bump=1, mw=1.08, lf=1.4, age=1),
    # 60s, broad square jaw, crinkly narrowed eyes, bushy brows, big nose
    "gus": dict(fj=(394, 434, 'c'), ch=(326, 476), cw=24, nj=(234, 452, 'c'), cheek=2,
                ew=0.9, eh=0.72, tilt=3, ir=11, hood=2, bw=15, arch=4, bstyle="bushy",
                nw=1.25, nt=4, ny=3, bump=2, mw=1.0, lf=0.8, age=3),
    # 30s, soft oval, big warm eyes, medium soft brows, small rounded nose
    "marisol": dict(fj=(382, 428), ch=(326, 468), cw=12, nj=(248, 447), cheek=1,
                    ew=1.06, eh=1.1, tilt=-1, ir=14.5, bw=9, arch=6,
                    nw=1.0, nt=-3, ny=0, mw=1.0, lf=1.15),
    # 50s, square under the beard, droopy gruff-soft eyes, heavy low brows, bulbous nose
    "ike": dict(fj=(390, 430, 'c'), ch=(322, 474), cw=20, nj=(236, 449), cheek=1,
                ew=0.92, eh=0.8, tilt=4, ir=12, hood=1, bw=15, arch=2, bstyle="bushy",
                nw=1.3, nt=1, ny=3, mw=0.95, lf=0.9, age=2),
    # 60s, round face with full cheeks, lifted eyes, fine drawn brows, broad short nose, full lips
    # 66, long oval with a firm chin, keen level eyes, straight brows, a long fine nose, a precise mouth
    "hazel": dict(fj=(380, 432), ch=(324, 470), cw=12, nj=(248, 448), cheek=0,
                  ew=0.98, eh=0.9, tilt=1, ir=12.5, hood=1, bw=8, arch=4, bstyle="plain",
                  nw=0.95, nt=2, ny=2, bump=1, mw=0.94, lf=0.85, age=2),
    # 59, a strong oval with good cheekbones, level amused eyes, soft arched brows, broad nose, full mouth
    "pip": dict(fj=(384, 434), ch=(324, 470), cw=13, nj=(244, 448), cheek=2,
                ew=1.0, eh=0.9, tilt=-1, ir=13, hood=1, bw=8, arch=7, bstyle="plain",
                nw=1.3, nt=-2, ny=1, mw=1.04, lf=1.3, age=2),
    "june": dict(fj=(388, 442), ch=(322, 471), cw=17, nj=(240, 450), cheek=7, nc=(211, 384),
                 ew=1.0, eh=0.94, tilt=-3, ir=12.5, hood=1, bw=7, arch=10, bstyle="sharp",
                 nw=1.38, nt=-3, ny=1, mw=1.02, lf=1.3, age=2),
}


def S(C):
    s = dict(BASE)
    s.update(SHAPES.get(C.get("id"), {}))
    if "age" not in s:
        s["age"] = C.get("age", 0)
    return s


def head_points(s):
    fj, ch, cw, nj = s["fj"], s["ch"], s["cw"], s["nj"]
    k = s["cheek"]
    fjp = (fj[0], fj[1], 'c') if s.get("sq") or len(fj) > 2 else (fj[0], fj[1])
    njp = (nj[0], nj[1], 'c') if len(nj) > 2 else (nj[0], nj[1])
    return [
        (298, 200), (352, 206), (386, 240), (393, 292), (388, 326), (395, 356),
        (393 + k, 392), fjp, (ch[0] + cw, ch[1] - 3), (ch[0] - cw, ch[1]), njp,
        s["nc"], (210, 330), (220, 262), (252, 214),
    ]


def ear(d, C):
    sk = C["skin"]
    e = "M224 322C200 306 184 330 188 356C192 382 206 396 226 392Z"
    d.shaded(e, sk[0], [("M188 330C200 336 204 366 214 392L180 400Z", sk[1])], sw=3.5)
    d.line("M216 336C202 338 200 356 208 368", 2.5, op=0.7)
    d.line("M214 350C210 354 212 360 216 362", 2, op=0.5)


def neck(d, C):
    sk = C["skin"]
    w = C.get("neck_w", 0)
    nd = poly([(250 - w, 400), (244 - w, 600), (352 + w, 600), (342 + w, 420)])
    d.shaded(nd, sk[0], [
        ("M230 400L360 420L352 476C320 506 280 504 240 492Z", sk[1]),
        ("M230 400L264 410L264 600L230 600Z", sk[1], 0.6),
        ("M330 420L360 420L360 600L336 600Z", sk[2], 0.35),
    ], stroke=None)
    d.line("M249 410 L245 600", 4)
    d.line("M%d 430 L%d 600" % (342 + w, 352 + w), 4)
    a = S(C)["age"]
    if a >= 2:
        d.line("M268 512C282 520 300 522 318 516", 1.8, op=0.3)
        d.line("M262 540C280 548 304 548 322 542", 1.6, op=0.22)
    if a >= 1:
        d.line("M300 478C304 500 306 520 302 540", 1.6, op=0.18)


def head(d, C):
    sk = C["skin"]
    s = S(C)
    hd = smooth(head_points(s))
    ch = s["ch"]
    shades = [
        # near-side form shadow following the cheek and jaw
        (smooth([(196, 280), (226, 300), (234, 350), (244, 398), (270, 440), (ch[0] - 6, ch[1] + 4),
                 (300, 496), (226, 474), (194, 400)]), sk[1]),
        # under-chin / jaw shadow
        (smooth([(ch[0] - 30, ch[1] - 4), (ch[0], ch[1] - 8), (ch[0] + 30, ch[1] - 14), (ch[0] + 30, ch[1] + 14),
                 (ch[0] - 30, ch[1] + 14)]), sk[1], 0.4),
        # eye sockets
        (smooth([(240, 336), (270, 326), (302, 338), (300, 348), (270, 340), (242, 346)]), sk[1], 0.38),
        (smooth([(332, 338), (352, 330), (378, 336), (378, 346), (352, 340), (334, 346)]), sk[1], 0.3),
        # temple turning away on the far side
        (smooth([(384, 250), (400, 280), (400, 330), (386, 328), (380, 290)]), sk[1], 0.35),
    ]
    if C.get("hairshadow"):
        shades.append((C["hairshadow"], sk[1], 0.85))
    d.shaded(hd, sk[0], shades, sw=4, rim=(C.get('rim', '#ffe2b0'), 0.6, -7, 2, 9))
    cid = d.clip(hd)
    d.begin(clip=cid)
    # cheekbone + forehead + chin light planes
    d.ellipse(374, 378, 13, 8, sk[2], op=0.5, rot=-25)
    d.ellipse(290, 270, 40, 14, sk[2], op=0.14, rot=-8)
    d.ellipse(ch[0] + 4, ch[1] - 12, 9, 5, sk[2], op=0.4)
    d.end()
    d.path(hd, "none", INK, 4)


# --------------------------------------------------------------------------- eyes
def _bez(p0, c1, c2, p1):
    return "M%s %sC%s %s %s %s %s %s" % tuple(f(round(v, 1)) for v in (*p0, *c1, *c2, *p1))


def eye(d, C, cx, cy, sx, ex, s, far=False):
    """Local frame: +x = inner corner. sx<0 mirrors (far eye)."""
    # round 5: larger, rounder eyes so expressions read at phone size (older/narrow-eyed faces are
    # pulled half-way back toward the base height)
    W = 27 * s["ew"] * 1.16
    H = 16 * (0.5 * (s["eh"] + 1.0)) * 1.16
    tilt = s["tilt"]
    lx, ly = ex["look"]
    age = s["age"]
    lash = C.get("lashes", False)
    tr = "translate(%s %s) scale(%s 1.08)" % (f(cx), f(cy), f(round(sx * 1.08, 3)))
    d.begin(transform=tr)
    O = (-W, 3 + tilt)
    I = (W * 0.92, 1 - ex.get("inner_up", 0) * 0.5)
    if ex["lid"] == "closed":
        # relaxed closed lid ('hmm...'): a heavy downward arc with a lash flick + a soft crease above
        d.path("M%s %sC%s %s %s %s %s %sC%s %s %s %s %s %sZ" % tuple(f(round(v, 1)) for v in (
            O[0] - 1, O[1], -W * 0.45, H * 0.55, W * 0.4, H * 0.5, I[0] + 1, I[1],
            W * 0.4, H * 0.5 - 4.5, -W * 0.45, H * 0.55 - 4.5, O[0] - 1, O[1] - 3)), INK)
        d.line("M%s %sL%s %s" % (f(O[0] + 2), f(O[1] + 1), f(O[0] - 6), f(O[1] + 5)), 3)
        d.line(_bez((O[0] + 4, O[1] - 10), (-W * 0.5, -H * 0.7), (W * 0.4, -H * 0.7), (I[0] - 4, I[1] - 8)), 2, op=0.45)
        d.end()
        return
    if ex["lid"] == "happy":
        # closed, upturned crescents + pushed-up cheek line
        d.path("M%s %sC%s %s %s %s %s %sC%s %s %s %s %s %sZ" % tuple(f(round(v, 1)) for v in (
            O[0] - 1, O[1] + 4, -W * 0.5, -H * 0.9, W * 0.4, -H * 0.9, I[0] + 1, I[1] + 3,
            W * 0.4, -H * 0.55, -W * 0.5, -H * 0.55, O[0] - 1, O[1] + 4)), INK)
        if lash:
            d.path("M%s %sC%s %s %s %s %s %sZ" % tuple(f(v) for v in (O[0] + 2, O[1] - 2, O[0] - 6, O[1] - 4,
                                                                      O[0] - 10, O[1] - 8, O[0] - 2, O[1] + 3)), INK)
        d.line("M%s 15C%s 21 %s 21 %s 14" % (f(-W * 0.7), f(-W * 0.2), f(W * 0.3), f(W * 0.7)), 2, op=0.45)
        if age >= 2:
            d.line("M%s 2L%s -3M%s 8L%s 9M%s 14L%s 18" % (f(-W - 6), f(-W - 15), f(-W - 6), f(-W - 16),
                                                        f(-W - 4), f(-W - 12)), 1.8, op=0.5)
        d.end()
        return
    uo, ui, lo = ex["lid"]
    c1 = (-W * 0.55, -H * uo + tilt * 0.4)
    c2 = (W * 0.38, -H * ui)
    c3 = (W * 0.5, H * lo * 0.72)
    c4 = (-W * 0.45, H * lo * 0.86 + tilt * 0.3)
    upper = _bez(O, c1, c2, I)
    white = upper + "C%s %s %s %s %s %sZ" % tuple(f(round(v, 1)) for v in (*c3, *c4, *O))
    cid = d.clip(white)
    d.path(white, EYE_WHITE)
    d.begin(clip=cid)
    r = s["ir"] * 1.22 * (0.66 if ex.get("small_iris") else 1.0)
    ix, iy = (2 + lx) / sx, ly + 1
    g = d.lingrad([(0, C.get("iris_dark", INK)), (0.5, C["iris"]), (1, C.get("iris_lt", C["iris"]))])
    d.circle(ix, iy, r, g)
    d.circle(ix, iy, r, "none", C.get("iris_dark", INK), 2.2)
    d.circle(ix, iy + 0.5, r * 0.45, "#22170f")
    d.ellipse(ix + 1, iy + r * 0.55, r * 0.55, r * 0.26, "#ffffff", op=0.2)
    # lid shadow on the eyeball
    d.path(upper + "L%s %sL%s %sZ" % (f(I[0]), f(I[1] + 7), f(O[0]), f(O[1] + 7)), INK, op=0.22)
    d.circle(ix + r * 0.34, iy - r * 0.36, max(3.2, r * 0.3), "#ffffff")
    d.circle(ix - r * 0.32, iy + r * 0.36, max(1.8, r * 0.14), "#ffffff", op=0.9)
    d.end()
    # upper lid: thick tapered ink band
    t = 4.2 if lash else 3.6
    back = "C%s %s %s %s %s %s" % tuple(f(round(v, 1)) for v in (c2[0], c2[1] - t, c1[0], c1[1] - t, O[0] - 2, O[1] - 1))
    d.path(upper + back + "Z", INK)
    if lash:
        d.path("M%s %sC%s %s %s %s %s %sC%s %s %s %s %s %sZ" % tuple(f(round(v, 1)) for v in (
            O[0] + 3, O[1] - 3, O[0] - 4, O[1] - 5, O[0] - 9, O[1] - 9, O[0] - 12, O[1] - 15,
            O[0] - 4, O[1] - 11, O[0] + 2, O[1] - 7, O[0] + 8, O[1] - 7)), INK)
    else:
        d.line("M%s %sL%s %s" % (f(O[0] + 2), f(O[1]), f(O[0] - 4), f(O[1] - 2)), 3.4)
    # crease (hooded for older faces: droops over the outer corner)
    hood = s["hood"]
    cr = (O[0] + 4 - hood * 2, O[1] - 8 + hood * 2)
    d.line(_bez(cr, (c1[0], c1[1] - 9 + hood * 1.5), (c2[0], c2[1] - 8), (I[0] - 4, I[1] - 8)), 2.2, op=0.5)
    # lower lid
    d.line(_bez((I[0] - 5, I[1] + 4), (c3[0] - 2, c3[1] + 1), (c4[0], c4[1] + 1), (O[0] + 6, O[1] + 2)), 1.9, op=0.45)
    if ex.get("cheek_up"):
        d.line("M%s %sC%s %s %s %s %s %s" % tuple(f(round(v, 1)) for v in (
            -W * 0.7, H * 0.95, -W * 0.25, H * 1.25, W * 0.25, H * 1.25, W * 0.6, H * 0.9)), 2, op=0.4)
    if age >= 1:
        d.line(_bez((-W * 0.6, H * lo * 0.86 + 7), (-W * 0.2, H * lo + 10), (W * 0.2, H * lo + 9),
                    (W * 0.55, H * lo * 0.7 + 6)), 1.4, op=0.22 + 0.06 * age)
    if age >= 2:
        d.line("M%s %sL%s %sM%s %sL%s %s" % (f(O[0] - 5), f(O[1] - 1), f(O[0] - 14), f(O[1] - 5),
                                           f(O[0] - 5), f(O[1] + 5), f(O[0] - 14), f(O[1] + 7)), 1.8, op=0.45)
    if age >= 3:
        d.line("M%s %sL%s %s" % (f(O[0] - 2), f(O[1] + 10), f(O[0] - 10), f(O[1] + 16)), 1.6, op=0.4)
    d.end()


# --------------------------------------------------------------------------- brows
def brow(d, C, pts, thick, style, far=False):
    col = C.get("brow", INK)
    t = [thick, thick * 0.9, thick * 0.32]
    if style == "sharp":
        t = [thick * 0.9, thick * 0.85, thick * 0.2]
    top = [(p[0], p[1] - t[i] / 2) for i, p in enumerate(pts)]
    bot = [(p[0], p[1] + t[i] / 2) for i, p in enumerate(pts)][::-1]
    if style == "sharp":
        top[1] = (top[1][0], top[1][1], 'c')
    dd = smooth(top + bot, True, 0.8)
    d.path(dd, col, INK, 1.8)
    if style in ("bushy", "thick"):
        # hair flicks along the top edge
        n = 5 if style == "bushy" else 3
        for i in range(n):
            u = (i + 0.5) / n
            x = pts[0][0] + (pts[2][0] - pts[0][0]) * u
            y = pts[0][1] + (pts[2][1] - pts[0][1]) * u - (thick * 0.4 if u < 0.6 else thick * 0.2)
            y += (pts[1][1] - (pts[0][1] + pts[2][1]) / 2) * (1 - abs(u - 0.5) * 2)
            dx = -6 if not far else 6
            if pts[2][0] > pts[0][0]:
                dx = 6
            d.line("M%s %sl%s -5" % (f(round(x, 1)), f(round(y, 1)), f(dx)), 2.2, col=col)
            d.line("M%s %sl%s -5" % (f(round(x, 1)), f(round(y, 1)), f(dx)), 1.2, op=0.6)


def brows(d, C, ex, s):
    th = s["bw"]
    a, b, c = ex["brow"]
    ar = s["arch"]
    a, b, c = a - 4, b - 4, c - 4
    near = [(301, 318 + a), (274, 312 - ar + b), (243, 318 - ar * 0.3 + c)]
    fa, fb, fc = ex["fbrow"] if ex["fbrow"] else ex["brow"]
    fa, fb, fc = fa - 4, fb - 4, fc - 4
    far = [(327, 316 + fa), (352, 310 - ar * 0.85 + fb), (375, 317 - ar * 0.3 + fc)]
    brow(d, C, near, th, s["bstyle"])
    brow(d, C, far, th * 0.85, s["bstyle"], far=True)
    cr = ex.get("crease")
    if cr == "worry":
        d.line("M306 %dC310 %d 312 %d 312 %d" % (318 + a - 6, 314 + a - 4, 310 + a, 304 + a), 2, op=0.45)
        d.line("M296 %dC304 %d 314 %d 322 %d" % (300 + a, 296 + a, 296 + a, 300 + a), 1.8, op=0.3)
    elif cr == "frown":
        d.line("M308 %dL311 %d" % (312 + a, 326 + a), 2.2, op=0.5)
        d.line("M316 %dL317 %d" % (314 + a, 326 + a), 1.8, op=0.35)


# --------------------------------------------------------------------------- nose
def nose(d, C, s):
    sk = C["skin"]
    nw, nt, ny, bump = s["nw"], s["nt"], s["ny"], s["bump"]
    Tx, Ty = 341 + nt, 395 + ny
    # side plane (the visible near side of the nose), shaded
    side = ("M304 326C314 342 318 360 320 %s" % f(378 + ny) +
            "C%s %s %s %s %s %s" % tuple(f(round(v, 1)) for v in (Tx - 30 * nw, Ty + 2, Tx - 26 * nw, Ty + 12, Tx - 12, Ty + 11)) +
            "C%s %s %s %s %s %s" % tuple(f(round(v, 1)) for v in (Tx - 4, Ty + 9, Tx + 2, Ty + 4, Tx, Ty - 2)) +
            "C%s %s %s %s 330 344Z" % (f(Tx - 4 + bump * 2), f(Ty - 22), f(334 + bump * 3), f(368)))
    d.path(side, sk[1], op=0.5)
    # ridge highlight
    d.line("M331 350C%s %s %s %s %s %s" % (f(334 + bump * 3), f(366), f(Tx - 5 + bump), f(Ty - 22), f(Tx - 3), f(Ty - 9)),
           4, col=sk[2], op=0.55)
    d.ellipse(Tx - 4, Ty - 4, 4.5, 3, sk[2], op=0.8)
    # bridge line continuing out of the near brow
    d.line("M302 324C313 340 318 358 319 %s" % f(376 + ny), 2.4, op=0.42)
    # cast shadow under the tip onto the philtrum
    d.ellipse(Tx - 12, Ty + 16, 12 * nw, 3.6, sk[1], op=0.55)
    # tip: small rounded wedge, then the underside running back toward the near cheek
    d.line("M%s %sC%s %s %s %s %s %s" % tuple(f(round(v, 1)) for v in (
        Tx - 3, Ty - 10, Tx + 2, Ty - 6, Tx + 3, Ty + 2, Tx - 3, Ty + 6)), 3)
    d.line("M%s %sC%s %s %s %s %s %s" % tuple(f(round(v, 1)) for v in (
        Tx - 3, Ty + 6, Tx - 8, Ty + 9, Tx - 14 * nw, Ty + 9, Tx - 19 * nw, Ty + 8)), 2.6, op=0.75)
    # alar wing on the near side (short, soft)
    d.line("M%s %sC%s %s %s %s %s %s" % tuple(f(round(v, 1)) for v in (
        Tx - 21 * nw, Ty - 3, Tx - 27 * nw, Ty, Tx - 27 * nw, Ty + 6, Tx - 22 * nw, Ty + 8)), 2.4, op=0.55)
    # nostril
    d.ellipse(Tx - 12 * nw, Ty + 5.5, 3.6 * nw, 1.8, INK, op=0.7, rot=-10)


# --------------------------------------------------------------------------- mouth
MOUTH_SCALE = {"laugh": (1.22, 1.3), "surprised": (1.3, 1.4), "worried": (1.25, 1.2)}


def mouth(d, C, ex, s):
    k = MOUTH_SCALE.get(ex["mouth"])
    if k:
        mx, my = MOUTH[0], MOUTH[1] + s["my"]
        d.begin(transform="matrix(%s 0 0 %s %s %s)" % (k[0], k[1], f(round(mx * (1 - k[0]), 1)), f(round(my * (1 - k[1]), 1))))
    _mouth(d, C, ex, s)
    if k:
        d.end()


def _mouth(d, C, ex, s):
    m = ex["mouth"]
    mw, lf = s["mw"], s["lf"]
    mx, my = MOUTH
    my += s["my"]
    sk = C["skin"]
    lips = C.get("lips")
    wn, wf = 24 * mw, 14 * mw
    # (near corner dy, centre dy, far corner dy, dx shift, width scale)
    LINE = {"neutral": (0, 2, -1, 0, 1.0), "smile": (-10, 6, -11, 0, 1.14), "annoyed": (7, -2, 10, 1, 0.82),
            "thinking": (4, 2, -8, 10, 0.66)}

    def corners(spec):
        a, c, b, dx, k = spec
        return (mx + dx - wn * k, my + a), (mx + dx, my + c), (mx + dx + wf * k, my + b)

    if m in LINE:
        n, c, fc = corners(LINE[m])
        line = _bez(n, (n[0] + (c[0] - n[0]) * 0.55, c[1] + (c[1] - n[1]) * 0.1), (c[0] + (fc[0] - c[0]) * 0.4, c[1]), fc)
        if lips:
            # styled lips: cupid's bow upper lip + fuller lower lip (foreshortened to the far side)
            up = (_bez(n, (n[0] + 8, n[1] - 3 * lf), (c[0] - 8, c[1] - 7 * lf), (c[0] - 3, c[1] - 6.5 * lf)) +
                  "C%s %s %s %s %s %s" % tuple(f(round(v, 1)) for v in (c[0] - 1, c[1] - 5 * lf, c[0] + 1, c[1] - 5 * lf, c[0] + 3, c[1] - 6.5 * lf)) +
                  "C%s %s %s %s %s %s" % tuple(f(round(v, 1)) for v in (c[0] + 7, c[1] - 6 * lf, fc[0] - 3, fc[1] - 2, *fc)) +
                  "C%s %s %s %s %s %s" % tuple(f(round(v, 1)) for v in (c[0] + (fc[0] - c[0]) * 0.4, c[1], n[0] + (c[0] - n[0]) * 0.55, c[1] + (c[1] - n[1]) * 0.1, *n)) + "Z")
            lo = (_bez(n, (n[0] + (c[0] - n[0]) * 0.55, c[1] + (c[1] - n[1]) * 0.1), (c[0] + (fc[0] - c[0]) * 0.4, c[1]), fc) +
                  "C%s %s %s %s %s %s" % tuple(f(round(v, 1)) for v in (fc[0] - 2, fc[1] + 6 * lf, c[0] + 6, c[1] + 10 * lf, c[0] - 2, c[1] + 10 * lf)) +
                  "C%s %s %s %s %s %sZ" % tuple(f(round(v, 1)) for v in (c[0] - 12, c[1] + 10 * lf, n[0] + 4, n[1] + 5 * lf, *n)))
            d.path(lo, lips, INK, 1.4)
            d.path(up, C.get("lips2", lips), INK, 1.4)
            d.ellipse(c[0] - 2, c[1] + 6 * lf, 5, 1.6, "#ffffff", op=0.45)
            d.line(line, 2.6)
        else:
            d.line(line, 3.2)
            # lower-lip shadow + upper lip hint
            d.line("M%s %sC%s %s %s %s %s %s" % tuple(f(round(v, 1)) for v in (
                c[0] - 9 * lf, c[1] + 9, c[0] - 3, c[1] + 12 * lf + 1, c[0] + 4, c[1] + 12 * lf + 1, c[0] + 7, c[1] + 9)),
                2.2, col=sk[1] if lf > 1 else INK, op=0.9 if lf > 1 else 0.3)
            if lf > 1.1:
                d.path("M%s %sC%s %s %s %s %s %sZ" % tuple(f(round(v, 1)) for v in (
                    c[0] - 10, c[1] + 3, c[0] - 4, c[1] + 10, c[0] + 5, c[1] + 10, c[0] + 8, c[1] + 2)), sk[1], op=0.35)
        if m == "smile":
            d.line("M%s %sC%s %s %s %s %s %s" % tuple(f(round(v, 1)) for v in (n[0] - 2, n[1] - 6, n[0] - 6, n[1] - 2, n[0] - 6, n[1] + 2, n[0] - 3, n[1] + 5)), 2.2, op=0.55)
            d.line("M%s %sC%s %s %s %s %s %s" % tuple(f(round(v, 1)) for v in (fc[0] + 1, fc[1] - 5, fc[0] + 4, fc[1] - 2, fc[0] + 4, fc[1] + 2, fc[0] + 2, fc[1] + 4)), 2, op=0.5)
        elif m == "annoyed":
            d.line("M%s %sC%s %s %s %s %s %s" % tuple(f(round(v, 1)) for v in (fc[0] - 2, fc[1], fc[0] + 2, fc[1] + 2, fc[0] + 3, fc[1] + 5, fc[0] + 2, fc[1] + 8)), 2.2, op=0.6)
            d.line("M%s %sC%s %s %s %s %s %s" % (f(mx - 6), f(my + 20), f(mx - 1), f(my + 18), f(mx + 4), f(my + 18), f(mx + 9), f(my + 20)), 1.8, op=0.35)
        elif m == "thinking":
            d.line("M%s %sC%s %s %s %s %s %s" % tuple(f(round(v, 1)) for v in (fc[0] - 1, fc[1] - 2, fc[0] + 3, fc[1] - 2, fc[0] + 4, fc[1] + 1, fc[0] + 3, fc[1] + 4)), 2.2, op=0.6)
        return
    if m == "laugh":
        n, c, fc = (mx - wn * 1.15, my - 7), (mx, my - 2), (mx + wf * 1.2, my - 9)
        o = (_bez(n, (n[0] + 12, c[1] + 2), (c[0] + 4, c[1] + 1), fc) +
             "C%s %s %s %s %s %s" % tuple(f(round(v, 1)) for v in (fc[0] - 1, fc[1] + 18, c[0] + 8, my + 25, c[0] - 3, my + 25)) +
             "C%s %s %s %s %s %sZ" % tuple(f(round(v, 1)) for v in (c[0] - 16, my + 25, n[0] - 1, n[1] + 14, *n)))
        cid = d.clip(o)
        d.path(o, "#6b2a24")
        d.begin(clip=cid)
        d.ellipse(c[0] - 2, my + 26, 18 * mw, 11, "#c9665c")
        d.path("M%s %sL%s %sL%s %sC%s %s %s %s %s %sZ" % tuple(f(round(v, 1)) for v in (
            n[0] - 4, n[1] - 4, fc[0] + 4, fc[1] - 4, fc[0] + 4, fc[1] + 6, c[0] + 6, c[1] + 8, c[0] - 10, c[1] + 8, n[0] - 4, n[1] + 6)), "#fffaf2")
        d.end()
        d.path(o, "none", lips or INK, 4.5 if lips else 3.4)
        if lips:
            d.path(o, "none", INK, 1.6)
        d.line("M%s %sC%s %s %s %s %s %s" % tuple(f(round(v, 1)) for v in (n[0] - 3, n[1] - 6, n[0] - 7, n[1] - 1, n[0] - 7, n[1] + 4, n[0] - 4, n[1] + 8)), 2.2, op=0.55)
        d.line("M%s %sC%s %s %s %s %s %s" % (f(mx - 8), f(my + 33), f(mx - 2), f(my + 35), f(mx + 4), f(my + 35), f(mx + 9), f(my + 33)), 2, op=0.3)
        return
    if m == "worried":
        # small, tight, slightly open wobble
        n, fc = (mx - wn * 0.75, my + 5), (mx + wf * 0.75, my + 4)
        o = ("M%s %sC%s %s %s %s %s %s" % tuple(f(round(v, 1)) for v in (*n, mx - 8, my - 2, mx - 2, my + 2, mx + 2, my - 1)) +
             "C%s %s %s %s %s %s" % tuple(f(round(v, 1)) for v in (mx + 6, my - 3, fc[0] - 3, fc[1] - 2, *fc)) +
             "C%s %s %s %s %s %sZ" % tuple(f(round(v, 1)) for v in (fc[0] - 4, my + 9, n[0] + 6, my + 10, *n)))
        d.path(o, "#6b2a24", lips or INK, 3 if lips else 2.8)
        if lips:
            d.path(o, "none", INK, 1.4)
        d.line("M%s %sC%s %s %s %s %s %s" % (f(mx - 6), f(my + 17), f(mx - 1), f(my + 15), f(mx + 4), f(my + 15), f(mx + 8), f(my + 17)), 1.8, op=0.35)
        return
    if m == "surprised":
        cx = mx - 2
        o = ("M%s %sC%s %s %s %s %s %s" % tuple(f(round(v, 1)) for v in (cx, my - 7, cx + 9 * mw, my - 7, cx + 11 * mw, my + 6, cx + 9 * mw, my + 14)) +
             "C%s %s %s %s %s %s" % tuple(f(round(v, 1)) for v in (cx + 6, my + 21, cx - 8, my + 22, cx - 12 * mw, my + 14)) +
             "C%s %s %s %s %s %sZ" % tuple(f(round(v, 1)) for v in (cx - 15 * mw, my + 6, cx - 11 * mw, my - 7, cx, my - 7)))
        cid = d.clip(o)
        d.path(o, "#6b2a24")
        d.begin(clip=cid)
        d.ellipse(cx, my + 18, 9, 5, "#c9665c")
        d.end()
        d.path(o, "none", lips or INK, 4.5 if lips else 3.2)
        if lips:
            d.path(o, "none", INK, 1.5)
        return


# --------------------------------------------------------------------------- overlays
def blush(d, C, amt):
    col = C.get("blush", "#e0806e")
    g = d.radgrad([(0, col, min(1, amt * 2.0)), (1, col, 0)], 0, 0, 1)
    d.ellipse(266, 400, 32, 17, g)
    d.ellipse(376, 396, 15, 12, g)


def hatch(d, C):
    for x in (252, 264, 276):
        d.line("M%d 404l7 -10" % x, 2.2, col=C.get("blush", "#e0806e"), op=0.8)
    for x in (370, 380):
        d.line("M%d 400l5 -9" % x, 2, col=C.get("blush", "#e0806e"), op=0.7)


def age_lines(d, C, s):
    a = s["age"]
    Tx, Ty = 341 + s["nt"], 395 + s["ny"]
    mx, my = MOUTH
    if a >= 1:
        # nasolabial folds: near (long) and far (short, foreshortened)
        d.line("M%s %sC%s %s %s %s %s %s" % tuple(f(round(v, 1)) for v in (
            Tx - 30 * s["nw"], Ty + 8, Tx - 40, Ty + 20, mx - 32, my - 4, mx - 30, my + 8)), 2.2, op=0.02 + 0.1 * a)
        d.line("M%s %sC%s %s %s %s %s %s" % tuple(f(round(v, 1)) for v in (
            Tx + 4, Ty + 14, Tx + 10, Ty + 24, mx + 22, my - 4, mx + 22, my + 4)), 1.8, op=0.02 + 0.08 * a)
    if a >= 2:
        # forehead lines (mostly under fringes; visible on bald foreheads)
        d.line("M268 272C290 266 318 266 342 272", 1.8, op=0.22)
        d.line("M278 284C296 280 314 280 334 284", 1.6, op=0.18)
        # marionette lines + chin pad
        d.line("M%s %sC%s %s %s %s %s %s" % (f(mx - 26), f(my + 10), f(mx - 30), f(my + 18), f(mx - 30), f(my + 24), f(mx - 26), f(my + 30)), 1.8, op=0.25)
    if a >= 3:
        # soft jowl at the near jaw
        nj = s["nj"]
        d.line("M%s %sC%s %s %s %s %s %s" % tuple(f(round(v, 1)) for v in (
            nj[0] + 16, nj[1] - 26, nj[0] + 22, nj[1] - 12, nj[0] + 30, nj[1] - 4, nj[0] + 40, nj[1])), 1.8, op=0.3)
        d.line("M%s %sL%s %s" % (f(mx + 24), f(my + 10), f(mx + 26), f(my + 22)), 1.6, op=0.22)


def sweat(d):
    d.path("M402 270C394 284 390 296 395 303C401 310 414 305 412 295C411 287 407 279 402 270Z", "#cfe6ee", INK, 2.6)
    d.ellipse(399, 297, 2.4, 4, "#ffffff")
    d.path("M206 300C202 308 200 314 203 318C206 322 213 320 212 314C211 310 209 305 206 300Z", "#cfe6ee", INK, 2.2)


def shock(d):
    for (x1, y1, x2, y2) in ((420, 236, 440, 222), (428, 262, 452, 258), (414, 210, 426, 192)):
        d.line("M%d %dL%d %d" % (x1, y1, x2, y2), 4)


def annoy_tone(d, C):
    # darker band across the upper face (sulky shadow)
    d.path(smooth([(236, 300), (300, 296), (390, 300), (392, 330), (300, 326), (238, 334)]), INK, op=0.08)


def face(d, C, expr):
    ex = EXPR[expr]
    if C.get("expr_override", {}).get(expr):
        ex = dict(ex, **C["expr_override"][expr])
    s = S(C)
    age_lines(d, C, s)
    if ex.get("annoy_tone"):
        annoy_tone(d, C)
    blush(d, C, ex["blush"] * C.get("blush_k", 1))
    if C.get("freckles"):
        for (x, y) in [(250, 388), (260, 382), (272, 390), (258, 396), (284, 384), (364, 384), (374, 380), (370, 391)]:
            d.circle(x, y, 1.9, C["skin"][1])
    eye(d, C, NEAR_EYE[0], NEAR_EYE[1], 1, ex, s)
    eye(d, C, FAR_EYE[0], FAR_EYE[1], -0.8, ex, s, far=True)
    brows(d, C, ex, s)
    nose(d, C, s)
    if C.get("beard"):
        C["beard"](d, C, ex)
    mouth(d, C, ex, s)
    if C.get("mustache"):
        C["mustache"](d, C, ex)
    if ex.get("hatch"):
        hatch(d, C)
    if ex.get("sweat"):
        sweat(d)
    if ex.get("shock"):
        shock(d)
