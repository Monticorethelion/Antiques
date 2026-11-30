"""Gesture poses (round 4): arms and props raised into the visible top half of the bust so body
language reads above a VN dialogue box. Every pose is drawn in canvas space AFTER the head, so a
hand can touch the chin or glasses. `Hm(x, y)` maps a head-local point (face.py coordinates) to the
canvas through the expression's head tilt/offset and the character's head scale.

Near arm = viewer's left side of the bust, far arm = viewer's right side.
"""
import math
from svglib import smooth, poly, INK, f
import hands as HN


def _r(v):
    return f(round(v, 1))


def _arm_to(d, C, E, W, kind, rot_extra=0, s=None, mirror=False, cuff=True):
    """Forearm from E to wrist W, then a hand pointing along the forearm (+rot_extra)."""
    A = C["arm"]
    s = s or A.get("hand", 1.0)
    we, ww = A.get("w", (84, 62))
    HN.forearm(d, C, E, W, we, ww, cuff)
    HN.hand(d, C, W[0], W[1], HN.wrist_angle(E, W) + rot_extra, kind, s, mirror)


# --------------------------------------------------------------------------- generic poses
def rest(d, C, Hm):
    pass


def _crossed_sleeve(d, C, E, W, we, ww, front=True):
    """Organic folded forearm (round 5): elbow knob that juts past the torso, a muscle swell on the
    upper contour, a straighter underside, fabric bunching in the elbow crook and a tapered wrist with
    a short cuff. Replaces the old banded straight tube."""
    A = C["arm"]
    sl = A["sleeve"]
    lt = sl[2] if len(sl) > 2 else sl[0]
    ex, ey = E
    wx, wy = W
    L = math.hypot(wx - ex, wy - ey)
    ux, uy = (wx - ex) / L, (wy - ey) / L
    nx, ny = uy, -ux          # normal pointing up/out (top contour)
    if ny > 0:
        nx, ny = -nx, -ny

    def P(t, k):
        return (ex + (wx - ex) * t + nx * k, ey + (wy - ey) * t + ny * k)
    cf = A.get("cuff")
    roll = A.get("roll", 0)
    tw = 0.86 if (cf or roll) else 1.0
    top = [P(0.0, we * 0.5), P(0.3, we * 0.5 + 6), P(0.62, we * 0.42 + 2), P(tw, ww * 0.5)]
    bot = [P(tw, -ww * 0.5), P(0.55, -we * 0.4), P(0.2, -we * 0.5 - 2)]
    knob = [(ex - ux * we * 0.42 - nx * we * 0.18, ey - uy * we * 0.42 - ny * we * 0.18),
            (ex - ux * we * 0.3 + nx * we * 0.3, ey - uy * we * 0.3 + ny * we * 0.3)]
    shape = smooth([top[0], top[1], top[2], (top[3][0], top[3][1], 'c'), (bot[0][0], bot[0][1], 'c'), bot[1], bot[2],
                    knob[0], knob[1]])
    if front:
        # soft cast shadow on whatever lies beneath
        d.begin(transform="translate(4 16)")
        d.path(shape, INK, op=0.2)
        d.end()
    under = smooth([P(0.05, -we * 0.12), P(0.5, -we * 0.1), P(tw, -ww * 0.12), P(tw, -ww * 0.6), P(0.5, -we * 0.6),
                    (knob[0][0], knob[0][1] + 10)])
    ridge = smooth([P(0.12, we * 0.36), P(0.35, we * 0.42), P(0.62, we * 0.32), P(0.62, we * 0.2), P(0.35, we * 0.26),
                    P(0.14, we * 0.22)])
    d.shaded(shape, sl[0], [(under, sl[1]), (ridge, lt, 0.75)], sw=4)
    if A.get("pattern"):
        cid = d.clip(shape)
        d.begin(clip=cid)
        A["pattern"](d, *HN._bbox(shape))
        d.end()
        d.path(shape, "none", INK, 4)
    # fabric bunching in the crook of the elbow: curved folds that fan out from the underside
    for (t0, t1, k1, op) in ((0.1, 0.24, 0.1, 0.5), (0.2, 0.36, 0.22, 0.42), (0.3, 0.44, -0.05, 0.3)):
        a = P(t0, -we * 0.46)
        b = P((t0 + t1) / 2 + 0.03, -we * 0.12)
        c = P(t1, we * k1)
        d.line("M%s %sQ%s %s %s %s" % (_r(a[0]), _r(a[1]), _r(b[0]), _r(b[1]), _r(c[0]), _r(c[1])), 2.4, op=op)
    # elbow point crease + a short lit fold on top
    a, c = P(0.02, -we * 0.2), P(-0.02, we * 0.28)
    d.line("M%s %sQ%s %s %s %s" % (_r(a[0]), _r(a[1]), _r(ex - ux * we * 0.2), _r(ey - uy * we * 0.2), _r(c[0]), _r(c[1])), 2.2, op=0.4)
    a, c = P(0.68, we * 0.4), P(0.78, we * 0.05)
    d.line("M%s %sL%s %s" % (_r(a[0]), _r(a[1]), _r(c[0]), _r(c[1])), 2, op=0.32)
    if roll:
        # rolled sleeve: fat rolled band, then bare forearm to the wrist
        r0, r1 = P(tw - 0.08, 0), P(tw + 0.02, 0)
        band = HN.capsule(r0[0], r0[1], r1[0], r1[1], we * 0.98, ww + 16, 0)
        d.shaded(band, lt, [(smooth([P(tw - 0.1, -we), P(tw + 0.05, -we), P(tw + 0.05, -ww * 0.1), P(tw - 0.1, -we * 0.1)]), sl[1])], sw=4)
    if cf or roll:
        c0 = P(tw - 0.01, 0)
        col = cf[0] if cf else C["skin"][0]
        sh = (cf[1] if len(cf) > 1 else sl[1]) if cf else C["skin"][1]
        cuff = HN.capsule(c0[0], c0[1], wx + ux * 6, wy + uy * 6, ww + 4, ww - 2, 0)
        d.shaded(cuff, col, [(smooth([P(tw - 0.02, -ww), P(1.05, -ww), P(1.05, -ww * 0.05), P(tw - 0.02, -ww * 0.05)]), sh, 0.8)], sw=3.6)


def cross(d, C, Hm):
    """Arms folded high across the chest (round 5 redesign). Elbows drop and jut past the torso, the
    forearms angle up across the chest so the fold reads above the dialogue box. The far forearm lies
    behind (its hand grips the near upper arm), the near forearm lies in front, gripping the far arm."""
    A = C["arm"]
    we, ww = A.get("w", (84, 62))
    we, ww = we + 6, ww - 2
    y0 = C.get("cross_y", -50)
    hs = A.get("hand", 1.0)
    E2, W2 = (504, 668 + y0), (196, 600 + y0)
    _crossed_sleeve(d, C, E2, W2, we * 0.96, ww * 0.96, front=False)
    HN.hand(d, C, W2[0] - 4, W2[1] + 4, -150, "back", hs * 0.86, mirror=True)
    E, W = (96, 716 + y0), (404, 622 + y0)
    _crossed_sleeve(d, C, E, W, we, ww, front=True)
    HN.hand(d, C, W[0] + 2, W[1] + 6, 146, "back", hs * 0.86)


def chin(d, C, Hm):
    """Thinking: near hand raised, loose fist under the chin with the index finger along the jaw."""
    W = Hm(256, 574)
    E = (150, 830)
    _arm_to(d, C, E, W, "chin", rot_extra=8)


def chest(d, C, Hm):
    """Hand pressed flat to the chest (worried / taken aback)."""
    E, W = (132, 770), (266, 566)
    _arm_to(d, C, E, W, "back", rot_extra=34, s=C["arm"].get("hand", 1.0) * 0.95)


def open_hand(d, C, Hm):
    """Far hand thrown up beside the face, palm out ('whoa!')."""
    E, W = (536, 818), (492, 566)
    _arm_to(d, C, E, W, "open", rot_extra=12, mirror=True)


def point(d, C, Hm):
    """Far hand raised, index finger up: making a point / 'sold!'."""
    E, W = (548, 822), (506, 576)
    _arm_to(d, C, E, W, "pointup", rot_extra=8, mirror=True)


def jab(d, C, Hm):
    """Far hand jabbing a finger out at the listener ('now see here')."""
    E, W = (482, 832), (462, 622)
    _arm_to(d, C, E, W, "pointup", rot_extra=40, mirror=True)


# --------------------------------------------------------------------------- prop poses
def phone(d, C, Hm):
    """Benny holds his phone up beside his face, screen to the viewer (a Swapline listing)."""
    E, W = (534, 820), (486, 604)
    A = C["arm"]
    we, ww = A.get("w", (84, 62))
    HN.forearm(d, C, E, W, we, ww, True)
    # hand behind the phone: palm + fingers
    HN.hand(d, C, W[0], W[1], HN.wrist_angle(E, W) - 4, "back", A.get("hand", 1.0), mirror=True)
    cx, cy, rot = 470, 470, 10
    d.begin(transform="rotate(%s %s %s)" % (rot, cx, cy))
    d.rect(cx - 52, cy - 96, 104, 192, "#2a3040", INK, 4, rx=16)
    g = d.lingrad([(0, "#bfe6e8"), (1, "#5f9fae")])
    d.rect(cx - 44, cy - 84, 88, 168, g, rx=9)
    # listing UI: header bar, photo of an item (a tiny vase), price pill, buttons
    d.rect(cx - 44, cy - 84, 88, 20, "#2f6f73", rx=6)
    d.circle(cx - 32, cy - 74, 5, "#f4ead7")
    d.rect(cx - 36, cy - 56, 72, 64, "#f4ead7", INK, 2, rx=4)
    d.path("M%s %sC%s %s %s %s %s %sL%s %sC%s %s %s %s %s %sZ" % tuple(_r(v) for v in (
        cx - 8, cy - 46, cx - 22, cy - 30, cx - 16, cy - 2, cx - 6, cy, cx + 6, cy, cx + 16, cy - 2, cx + 22, cy - 30, cx + 8, cy - 46)),
        "#2f6f73", INK, 2)
    d.rect(cx - 10, cy - 50, 20, 6, "#2f6f73", INK, 1.6)
    d.rect(cx - 36, cy + 16, 46, 16, "#4f8a4b", rx=8)
    d.rect(cx - 36, cy + 40, 72, 7, "#ffffff", op=0.7, rx=3)
    d.rect(cx - 36, cy + 54, 52, 7, "#ffffff", op=0.5, rx=3)
    d.circle(cx + 24, cy + 24, 9, "#c46a5a")
    d.path("M%s %sL%s %s" % (cx - 40, cy + 70, cx + 20, cy - 84), "none", "#ffffff", 10, op=0.18)
    d.end()
    # thumb over the screen edge, fingertips round the far edge
    HN.hand(d, C, cx + 50, cy + 48, -100, "tips", A.get("hand", 1.0) * 0.85)
    d.begin(transform="rotate(%s %s %s)" % (rot, cx, cy))
    th = HN.capsule(cx - 20, cy + 112, cx - 40, cy + 64, 24, 18, 4)
    d.path(th, C["skin"][0], INK, 3.6)
    d.ellipse(cx - 40, cy + 68, 5, 7, C["skin"][2], op=0.8, rot=-20)
    d.end()


def clip_up(d, C, Hm):
    """Gus: clipboard held up in front of the chest in the near hand, far hand pointing up."""
    point(d, C, Hm)
    E, W = (104, 836), (210, 704)
    A = C["arm"]
    we, ww = A.get("w", (84, 62))
    HN.forearm(d, C, E, W, we, ww, True)
    clipboard(d, 250, 640, -14, 150, 196, C.get("clip_col", "#a87a4e"))
    HN.hand(d, C, 214, 722, -64, "tips", A.get("hand", 1.0) * 0.95)


def clip_hug(d, C, Hm):
    """Marisol: clipboard clutched flat to the chest with both arms, hands spread over the board."""
    A = C["arm"]
    we, ww = A.get("w", (84, 62))
    hs = A.get("hand", 1.0)
    clipboard(d, 318, 606, -8, 168, 216, C.get("clip_col", "#8a5a3b"))
    # far forearm rising from the far elbow, hand laid over the board's far edge
    E2, W2 = (528, 790), (444, 612)
    HN.forearm(d, C, E2, W2, we, ww, True)
    HN.hand(d, C, W2[0] + 2, W2[1] + 2, -58, "back", hs * 0.95, mirror=True)
    # near forearm across the bottom of the board, hand flat on it
    E, W = (80, 790), (262, 676)
    HN.forearm(d, C, E, W, we, ww, True)
    HN.hand(d, C, W[0], W[1], HN.wrist_angle(E, W) - 30, "back", hs * 0.95)


def clipboard(d, cx, cy, rot, w, h, wood):
    d.begin(transform="rotate(%s %s %s)" % (rot, cx, cy))
    x, y = cx - w / 2, cy - h / 2
    d.rect(x, y, w, h, wood, INK, 4, rx=8)
    d.rect(x + 4, y + h - 16, w - 8, 10, INK, op=0.18, rx=4)
    d.rect(x + 12, y + 18, w - 24, h - 30, "#f6efe1", INK, 2.4)
    d.path(poly([(x + w - 34, y + 18), (x + w - 12, y + 18), (x + w - 12, y + 40)]), "#e0d4bc", INK, 1.6)
    for i in range(6):
        yy = y + 52 + i * 22
        d.line("M%s %sL%s %s" % (_r(x + 24), _r(yy), _r(x + w - 30 - (i % 3) * 18), _r(yy)), 2.2, op=0.35)
    d.rect(x + 22, y + 46, 10, 10, "none", INK, 1.8)
    d.line("M%s %sl4 5 9 -11" % (_r(x + 22), _r(y + 50)), 2.2, col="#b84a3a")
    d.rect(cx - 30, y - 12, 60, 28, "#c9a24a", INK, 3, rx=6)
    d.rect(cx - 22, y - 6, 44, 8, "#f3dc9a", op=0.7, rx=3)
    d.end()


def glasses(d, C, Hm):
    """June: far hand up, fingertip settling the wing of her cat-eye frames."""
    tip = Hm(386, 334)
    W = (tip[0] + 50, tip[1] + 118)
    E = (548, 820)
    A = C["arm"]
    we, ww = A.get("w", (84, 62))
    HN.forearm(d, C, E, W, we, ww, True)
    HN.hand(d, C, W[0], W[1], -18, "point", A.get("hand", 1.0) * 0.92, mirror=True)


def loupe(d, C, Hm):
    """Dot lifts the loupe on its chain up beside her face to squint through it."""
    A = C["arm"]
    we, ww = A.get("w", (84, 62))
    E, W = (532, 830), (470, 612)
    HN.forearm(d, C, E, W, we, ww, True)
    lx, ly = 452, 456
    # chain from the collar up to the loupe
    for (a, b) in (("M262 510C270 600 330 600 ", "%s %s" % (lx - 20, ly + 40)), ("M352 512C360 560 400 560 ", "%s %s" % (lx - 10, ly + 46))):
        d.path(a + b, "none", INK, 5.5, op=0.5)
        d.path(a + b, "none", "#c9a24a", 3.2, extra=' stroke-dasharray="3 5"')
    d.rect(lx - 18, ly + 34, 14, 16, "#c9a24a", INK, 2.5, rx=4)
    HN.hand(d, C, W[0], W[1], HN.wrist_angle(E, W) - 18, "fist", A.get("hand", 1.0) * 0.92, mirror=True)
    d.circle(lx, ly, 40, "#c9a24a", INK, 4)
    g = d.lingrad([(0, "#eef6f3"), (1, "#86b2b0")], 0, 0, 1, 1)
    d.circle(lx, ly, 30, g, INK, 2.5)
    d.ellipse(lx, ly, 22, 22, "#ffffff", op=0.15)
    d.path("M%s %sC%s %s %s %s %s %s" % (lx - 20, ly - 6, lx - 18, ly - 18, lx - 8, ly - 24, lx + 4, ly - 24), "none", "#ffffff", 4, op=0.9)
    d.circle(lx + 14, ly + 14, 4, "#ffffff", op=0.6)
    d.line("M%s %sC%s %s %s %s %s %s" % (lx - 26, ly + 20, lx - 14, ly + 36, lx + 10, ly + 38, lx + 26, ly + 22), 2.4, col="#f3dc9a", op=0.8)


# --------------------------------------------------------------------------- round 5: personal gestures
def nape(d, C, Hm):
    """Sheepish/worried: near hand scratching the back of the head, elbow lifted out to the side."""
    W = Hm(158, 398)
    E = (46, 690)
    _arm_to(d, C, E, W, "back", rot_extra=2, s=C["arm"].get("hand", 1.0) * 0.92)


def temple(d, C, Hm):
    """Thinking: near index finger tapping the temple, elbow tucked in."""
    tip = Hm(224, 318)
    W = (tip[0] - 4, tip[1] + 104)
    E = (120, 760)
    _arm_to(d, C, E, W, "pointup", rot_extra=4)


def hat(d, C, Hm):
    """Gus: far hand shoving his hat brim up off his brow ('well I'll be')."""
    tip = Hm(424, 258)
    W = (tip[0] + 40, tip[1] + 84)
    E = (556, 790)
    A = C["arm"]
    we, ww = A.get("w", (84, 62))
    HN.forearm(d, C, E, W, we, ww, True)
    HN.hand(d, C, W[0], W[1], -28, "back", A.get("hand", 1.0) * 0.9, mirror=True)


def earring(d, C, Hm):
    """Vivian: near fingertips idly settling her collar under the pearl earring - poised, unbothered."""
    tip = Hm(214, 436)
    W = (tip[0] + 4, tip[1] + 62)
    E = (112, 770)
    A = C["arm"]
    we, ww = A.get("w", (84, 62))
    HN.forearm(d, C, E, W, we, ww, True)
    HN.hand(d, C, W[0], W[1], 4, "tips", A.get("hand", 1.0) * 0.9)


POSES = {"rest": rest, "cross": cross, "chin": chin, "chest": chest, "open": open_hand, "point": point, "jab": jab,
         "phone": phone, "clip_up": clip_up, "clip_hug": clip_hug, "glasses": glasses, "loupe": loupe,
         "nape": nape, "temple": temple, "hat": hat, "earring": earring}
