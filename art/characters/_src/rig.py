"""Full-figure rig for the redesigned cast: posable hands and sleeved arms with believable anatomy.

Every pose is composed here at build time and written out as ONE flat picture (one SVG); the game never
moves or overlays an arm.

Lengths follow a head-height H of about 250 canvas px: upper arm ~320, forearm ~255, hand ~185.
"""
import math
from svglib import smooth, INK, f


def rot(v, a):
    c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
    return (v[0] * c - v[1] * s, v[0] * s + v[1] * c)


def add(p, q, k=1.0):
    return (p[0] + q[0] * k, p[1] + q[1] * k)


def unit(p, q):
    dx, dy = q[0] - p[0], q[1] - p[1]
    n = math.hypot(dx, dy) or 1.0
    return (dx / n, dy / n)


def lerp(p, q, t):
    return (p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t)


def perp(u):
    return (-u[1], u[0])


# --------------------------------------------------------------------------- digits
def tube(joints, ws, tip=True):
    """Outline (left side, tip, right side) of a soft tube through joints with a width at each joint."""
    n = len(joints)
    L, R = [], []
    for i in range(n):
        if i == 0:
            t = unit(joints[0], joints[1])
        elif i == n - 1:
            t = unit(joints[-2], joints[-1])
        else:
            a, b = unit(joints[i - 1], joints[i]), unit(joints[i], joints[i + 1])
            t = unit((0, 0), (a[0] + b[0], a[1] + b[1]))
        nn = perp(t)
        L.append(add(joints[i], nn, -ws[i] / 2))
        R.append(add(joints[i], nn, ws[i] / 2))
    pts = list(L)
    if tip:
        t = unit(joints[-2], joints[-1])
        nn = perp(t)
        r = ws[-1] / 2
        e = joints[-1]
        pts += [add(add(e, t, r * 0.72), nn, -r * 0.7), add(e, t, r * 1.05), add(add(e, t, r * 0.72), nn, r * 0.7)]
    pts += R[::-1]
    return pts


def digit(d, sk, base, angs, lens, ws, nail=False, crease=(), sw=3.2, side=1, dip=0.5):
    """One finger: joints from absolute angles (deg) and segment lengths. Open at the base."""
    J = [base]
    for a, l in zip(angs, lens):
        J.append(add(J[-1], rot((1, 0), a), l))
    pts = tube(J, ws)
    outline = smooth(pts, False)
    fill = smooth([(p[0], p[1], 'c') if i in (0, len(pts) - 1) else p for i, p in enumerate(pts)])
    d.path(fill, sk[0])
    # form shadow along one side
    cid = d.clip(fill)
    d.begin(clip=cid)
    sh = [add(p, perp(unit(J[max(0, i - 1)], J[min(len(J) - 1, i + 1)])), side * ws[i] * 0.55) for i, p in enumerate(J)]
    d.path(smooth(sh, False), "none", sk[1], ws[1] * 0.62)
    if nail:
        t = unit(J[-2], J[-1])
        c = add(J[-1], t, ws[-1] * 0.08)
        d.ellipse(c[0], c[1], ws[-1] * 0.42, ws[-1] * 0.3, nail if isinstance(nail, str) else sk[2], op=0.95,
                  rot=math.degrees(math.atan2(t[1], t[0])))
    d.end()
    d.path(outline, "none", INK, sw)
    for i in crease:
        t = unit(J[i - 1], J[i + 1] if i + 1 < len(J) else J[i])
        nn = perp(t)
        w = ws[i] * 0.24
        a, b, c = add(J[i], nn, -w), add(J[i], t, 2.5), add(J[i], nn, w)
        d.line("M%s %sQ%s %s %s %s" % tuple(f(round(v, 1)) for v in (*a, *b, *c)), 1.8, op=0.45)
    return J


# --------------------------------------------------------------------------- hands
# Local frame: wrist at (0,0), knuckles toward +x, the thumb on the -y side. ~185 long at s=1.
def _palm(d, sk, pts, shade=None, stroke_from=None, sw=3.2):
    fill = smooth(pts)
    d.path(fill, sk[0])
    if shade:
        cid = d.clip(fill)
        d.begin(clip=cid)
        for s in shade:
            d.path(s[0], sk[s[1]], op=s[2] if len(s) > 2 else None)
        d.end()
    if stroke_from:
        for seg in stroke_from:
            d.path(smooth(seg, False), "none", INK, sw)


def _tips(C):
    return C.get("nails", True)


def _thumb(d, sk, base, angs, lens, ws, nail):
    """A thumb that grows out of the side of the hand. Always drawn BEFORE the palm, so no line ever runs
    across the palm or the back of the hand."""
    digit(d, sk, base, angs, lens, ws, nail=nail, crease=())


def h_back(d, C, gap=0.35, curl=10, thumb=(-34, -14, -2), tl=1.0, fl=1.0):
    """Back of the hand toward us, fingers together and softly bent, thumb lying along the far edge."""
    sk, nl = C["skin"], _tips(C)
    _thumb(d, sk, (22, -14), thumb, (40 * tl, 34 * tl, 18 * tl), (34, 26, 22, 17), nl)
    rows = [((82, 27), 9, (29, 20, 12), (20, 19, 17, 14)), ((91, 10), 4, (39, 26, 15), (22, 21, 19, 15)),
            ((93, -8), 0, (42, 28, 16), (22.5, 21, 19, 15)), ((89, -25), -4, (37, 26, 15), (22, 21, 19, 15))]
    for b, a, ls, ws in rows:
        a *= gap
        digit(d, sk, add(b, (-10, 0)), (a + curl * 0.3, a + curl, a + curl * 1.7), [v * fl + (10 if i == 0 else 0) for i, v in enumerate(ls)],
              ws, nail=nl, crease=(1,))
    p = [(-12, -23, 'c'), (22, -31), (60, -38), (88, -36), (98, -18), (102, 0), (98, 18), (88, 34), (58, 38), (22, 30), (-12, 24, 'c')]
    _palm(d, sk, p, [(smooth([(-20, 13), (40, 19), (94, 22), (96, 56), (20, 52), (-20, 40)]), 1, 0.9)],
          [[(-10, -23), (22, -31), (60, -38), (80, -37.5)], [(80, 37), (58, 38), (22, 30), (-10, 24)]])
    for x, y in ((88, -24), (94, -7), (92, 10), (84, 25)):
        d.line("M%s %sq5 4 2 8" % (f(x), f(y - 4)), 1.8, op=0.32)


def h_open(d, C, spread=1.0, bend=0.0, thumb=(-58, -40, -26)):
    """Open palm toward us. The thumb and palm are one smooth shape: no line where the thumb joins."""
    sk = C["skin"]
    rows = [((88, -28), -12, (38, 25, 15), (22, 21, 19, 15)), ((94, -8), -3, (43, 28, 16), (22.5, 21, 19, 15)),
            ((92, 13), 6, (39, 26, 15), (22, 20.5, 18.5, 15)), ((83, 32), 17, (29, 20, 12), (20, 18.5, 16.5, 13.5))]
    for b, a, ls, ws in rows:
        a *= spread
        digit(d, sk, add(b, (-8, 0)), (a, a + bend, a + bend * 2.2), (ls[0] + 8, ls[1], ls[2]), ws, crease=(1,))
    _thumb(d, sk, (30, -18), thumb, (40, 30, 18), (42, 27, 22, 17), False)
    p = [(-12, -23, 'c'), (10, -29), (34, -30), (56, -38), (78, -42), (96, -26), (102, 0), (98, 24), (88, 42), (54, 44), (20, 33), (-12, 24, 'c')]
    _palm(d, sk, p, [(smooth([(-20, 16), (40, 24), (92, 26), (92, 60), (20, 56), (-20, 40)]), 1, 0.8)],
          [[(66, -41), (74, -42), (81, -40)], [(82, 44), (54, 44), (20, 33), (-10, 24)], [(-10, -23), (4, -27), (16, -31)]])
    # one soft crease across the palm, nothing near the thumb
    d.path(smooth([(80, 30), (76, 10), (82, -10), (92, -22)], False), "none", INK, 1.8, op=0.22)


def h_pinch(d, C, held=None):
    """Holding something small between finger and thumb, palm toward us, the other fingers easy.
    `held(d)` is drawn between them; the pinch point is at local (128, -50)."""
    sk, nl = C["skin"], _tips(C)
    for b, a, ls, ws in (((80, 34), (18, 6, -8), (30, 20, 12), (20, 18.5, 16.5, 13.5)), ((88, 18), (8, -4, -20), (38, 25, 15), (22, 20.5, 18.5, 15)),
                         ((92, 0), (0, -14, -32), (40, 27, 16), (22.5, 21, 19, 15))):
        digit(d, sk, add(b, (-8, 0)), a, (ls[0] + 8, ls[1], ls[2]), ws, crease=(1,))
    if held:
        held(d)
    digit(d, sk, (78, -20), (4, -52, -112), (46, 32, 17), (24, 22, 19, 16), crease=(1,))
    digit(d, sk, (30, -16), (-40, -14, 6), (44, 38, 20), (42, 28, 23, 18), nail=nl, crease=(2,), side=1)
    p = [(-12, -23, 'c'), (10, -29), (34, -31), (60, -30), (84, -30), (98, -16), (100, 4), (96, 26), (84, 42), (54, 44), (20, 33), (-12, 24, 'c')]
    _palm(d, sk, p, [(smooth([(-20, 16), (40, 24), (92, 26), (92, 60), (20, 56), (-20, 40)]), 1, 0.8)],
          [[(82, 43), (54, 44), (20, 33), (-10, 24)], [(-10, -23), (4, -27), (16, -31)]])


def h_grip(d, C, held=None, thumb=(-18, 22), n=4, fw=1.0):
    """A closed hand seen from the finger side, wrapped round something: `held(d)` is drawn between
    the palm and the fingers. The held thing runs along the local y axis at x ~ 62."""
    sk, nl = C["skin"], _tips(C)
    p = [(-12, -24, 'c'), (20, -34), (54, -48), (84, -46), (98, -26), (100, 6), (94, 36), (74, 50), (44, 46), (16, 32), (-12, 24, 'c')]
    _palm(d, sk, p, [(smooth([(-20, 6), (30, 8), (60, 20), (70, 60), (10, 56), (-20, 40)]), 1, 0.8)],
          [[(-10, -24), (20, -34), (54, -48), (84, -46), (98, -26), (100, 6), (94, 36), (74, 50), (44, 46), (16, 32), (-10, 24)]])
    if held:
        held(d)
    for i, (y, l, w) in enumerate(((36, 40, 20), (17, 47, 22), (-5, 49, 23), (-27, 46, 23))[4 - n:]):
        digit(d, sk, (99, y), (180, 184, 188), (l * 0.42 * fw, l * 0.38 * fw, l * 0.2 * fw), (w, w, w * 0.92, w * 0.76), nail=nl, crease=(1,))
        # rounded knuckle end
        d.path("M99 %sC108 %s 108 %s 99 %s" % (f(y - w / 2), f(y - w / 2 + 2), f(y + w / 2 - 2), f(y + w / 2)), sk[0], INK, 3.2)
        d.path("M99 %sL99 %s" % (f(y - w / 2 + 2), f(y + w / 2 - 2)), "none", sk[0], 5)
    if thumb is not None:
        digit(d, sk, (16, -24), (thumb[0] - 14, thumb[0], thumb[1]), (30, 32, 18), (32, 26, 23, 18), nail=nl, crease=(2,))


def h_chin(d, C, index=(-6, -3), ilen=1.0):
    """Thinking hand, back toward us: the index finger lies up the cheek, the other three are folded away
    from us, so only their first joints show as a row of knuckles for the chin to rest on."""
    sk, nl = C["skin"], _tips(C)
    if index:
        digit(d, sk, (70, -25), (index[0], index[1], index[1] + 3), (54 * ilen, 30 * ilen, 17 * ilen), (24, 22, 19.5, 15.5), nail=nl, crease=(1,))
    rows = [((74, 29), 5, 26, 20), ((80, 13), 2, 32, 22), ((80, -6), -1, 34, 23)] + ([] if index else [((76, -25), -4, 32, 23)])
    for b, a, l, w in rows:
        digit(d, sk, b, (a, a + 6), (l * 0.6, l * 0.4), (w, w, w * 0.94))
    p = [(-12, -23, 'c'), (20, -31), (54, -37), (80, -36), (90, -18), (93, 2), (90, 22), (78, 38), (46, 39), (16, 30), (-12, 24, 'c')]
    _palm(d, sk, p, [(smooth([(-20, 14), (40, 20), (86, 21), (90, 60), (20, 56), (-20, 40)]), 1, 0.9)],
          [[(-10, -23), (20, -31), (54, -37), (72, -36.5)], [(72, 39), (46, 39), (16, 30), (-10, 24)]])


HANDS = {"back": h_back, "pinch": h_pinch, "open": h_open, "grip": h_grip, "chin": h_chin}


def hand(d, C, W, ang, kind="back", s=1.0, flip=False, **kw):
    """Hand with its wrist at W pointing along ang (deg, 0 = right, 90 = down). flip puts the thumb below."""
    s *= C.get("hand_s", 1.0)
    d.begin(transform="translate(%s %s) rotate(%s) scale(%s %s)" % (f(round(W[0], 1)), f(round(W[1], 1)), f(round(ang, 1)),
                                                                   round(s, 3), round(-s if flip else s, 3)))
    HANDS[kind](d, C, **kw)
    d.end()


# --------------------------------------------------------------------------- arms
def poly_(pts):
    return "M" + "L".join(_p(p) for p in pts) + "Z"


def _p(pt):
    return "%s %s" % (f(round(pt[0], 1)), f(round(pt[1], 1)))


class Arm:
    """One sleeved arm, shoulder S -> elbow E -> wrist W, drawn as a single continuous shape.
    w = widths at (shoulder, mid upper arm, elbow, mid forearm, wrist)."""

    def __init__(self, S, E, W, w, sag=0.0, side=1, cap=None):
        self.S, self.E, self.W, self.w, self.cap3 = S, E, W, w, cap
        a, b, c, e, g = w
        u1, u2 = unit(S, E), unit(E, W)
        n1, n2 = perp(u1), perp(u2)
        cr = u1[0] * u2[1] - u1[1] * u2[0]
        dot = u1[0] * u2[0] + u1[1] * u2[1]
        o = -1 if cr > 0 else 1
        self.o, self.u1, self.u2, self.n1, self.n2 = o, u1, u2, n1, n2
        self.bend = math.degrees(math.acos(max(-1, min(1, dot))))
        # outside of the elbow: a rounded point; inside: a crease where the two halves meet
        k = max(0.0, min(1.0, (self.bend - 15) / 75.0))
        om = add((0, 0), unit((0, 0), (n1[0] + n2[0], n1[1] + n2[1])), o)
        tip = add(E, om, c * (0.5 + 0.12 * k))
        self.outer = [add(S, n1, o * a * 0.5), add(lerp(S, E, 0.5), n1, o * b * 0.5),
                      add(add(E, u1, -c * 0.5), n1, o * c * 0.52), tip,
                      add(add(E, u2, c * 0.5), n2, o * c * 0.52), add(lerp(E, W, 0.55), n2, o * (e * 0.5 + sag)),
                      add(W, n2, o * g * 0.5)]
        if self.bend < 28:
            crease = [add(E, om, -c * 0.5)]
        else:
            half = math.radians(180 - self.bend) / 2
            t = min(c * 0.5 / max(0.2, math.tan(half)), 0.62 * math.hypot(W[0] - E[0], W[1] - E[1]), 0.62 * math.hypot(S[0] - E[0], S[1] - E[1]))
            q1, q2 = add(add(E, u1, -t), n1, -o * c * 0.5), add(add(E, u2, t), n2, -o * c * 0.5)
            m = lerp(q1, q2, 0.5)
            crease = [(m[0], m[1], 'c')]
        self.crease = crease[0]
        lf, lu = math.hypot(W[0] - E[0], W[1] - E[1]), math.hypot(S[0] - E[0], S[1] - E[1])
        tc = 0.0 if self.bend < 28 else t
        fm, um = max(0.62, (tc / lf + 1) / 2 + 0.02), max(0.55, (tc / lu + 1) / 2 + 0.02)
        self.inner = [add(W, n2, -o * g * 0.5), add(lerp(E, W, fm), n2, -o * e * 0.48)] + crease + \
                     [add(lerp(E, S, um), n1, -o * b * 0.5), add(S, n1, -o * a * 0.3)]
        # shoulder cap: built in body space (always sits on the shoulder, whatever the arm is doing)
        self.side = side
        cap_ = cap or [(S[0] - side * a * 0.42, S[1] - a * 0.44), (S[0] - side * a * 0.02, S[1] - a * 0.42), (S[0] + side * a * 0.3, S[1] - a * 0.24)]
        out_first = (self.outer[0][0] - S[0]) * side > 0
        if out_first:
            cap = cap_
        else:
            cap = cap_[::-1]
        # the inner end is a sharp corner so the fill never swells past the shoulder line
        i = 0 if out_first else len(cap) - 1
        cap = [(p[0], p[1], 'c') if j == i else p for j, p in enumerate(cap)]
        self.cap, self.outfirst = cap, out_first
        ow = self.outer[-1]
        iw = self.inner[0]
        if out_first:
            self.outer[0] = add(add(S, n1, o * a * 0.5), u1, a * 0.22)
        else:
            self.inner[-1] = add(add(S, n1, -o * a * 0.5), u1, a * 0.22)
        self.fill = smooth(self.outer[:-1] + [(ow[0], ow[1], 'c'), (iw[0], iw[1], 'c')] + self.inner[1:] + cap)

    def upper_region(self):
        """Clip area covering the upper arm and elbow only (used to pass another arm underneath)."""
        s, e, n, o = self.S, self.E, self.n1, self.o
        c = self.crease
        a = self.w[0]
        return "M%sL%sL%sL%sL%sZ" % (_p(add(s, n, -o * a * 0.6)), _p((c[0], c[1])), _p(self.low_point()),
                                    _p(add(add(e, self.u1, 140), n, o * 160)), _p(add(s, n, o * 200)))

    def low_point(self):
        """Where the underside of the elbow turns into the forearm."""
        return add(add(self.E, self.u2, self.w[2] * 0.42), self.n2, self.o * self.w[2] * 0.54)

    def draw(self, d, st, under=False):
        """st: sleeve=(base, shadow, deep, light), pattern(d), cuff=dict(col, len, rib), roll."""
        base, sh, deep, lt = st["sleeve"]
        a, b, c, e, g = self.w
        o, n1, n2, u1, u2, S, E, W = self.o, self.n1, self.n2, self.u1, self.u2, self.S, self.E, self.W
        if st.get("roll"):
            return self.draw_rolled(d, st)
        if self.bend > 112 and not st.get("flat"):
            return self.draw_folded(d, st)
        d.path(self.fill, base)
        cid = d.clip(self.fill)
        d.begin(clip=cid)
        self.cloth(d, st, (0, 1))
        self.form(d, st, (0, 1))
        # cloth gathers fanning out of the crook of the elbow
        if self.bend > 28:
            cx = (self.crease[0], self.crease[1])
            tip = self.outer[3]
            d.path("M%sQ%s %sQ%s %sZ" % (_p(cx), _p(add(lerp(cx, tip, 0.5), u1, -c * 0.22)), _p(add(tip, u1, -c * 0.1)),
                                        _p(add(lerp(cx, tip, 0.5), u2, c * 0.16)), _p(cx)), deep, op=0.35)
            for (k1, k2, r, op) in ((-0.5, 0.0, 0.42, 0.5), (-0.1, 0.05, 0.58, 0.5), (0.0, 0.5, 0.4, 0.5)):
                q = add(add(lerp(cx, tip, r), u1, k1 * c), u2, k2 * c)
                mid = add(lerp(cx, q, 0.55), u1, -c * 0.08)
                d.line("M%sQ%s %s" % (_p(cx), _p(mid), _p(q)), 2.6, op=op)
        else:
            q = add(E, n1, -o * c * 0.45)
            for t in (-0.2, 0.12):
                p0 = add(q, u1, c * t)
                d.line("M%sQ%s %s" % (_p(p0), _p(add(add(p0, n1, o * c * 0.3), u1, c * 0.1)), _p(add(add(p0, n1, o * c * 0.55), u1, -c * 0.04))), 2.3, op=0.45)
        # a drape line down the upper arm and a couple of soft wrinkles by the cuff
        d.line("M%sQ%s %s" % (_p(add(add(S, u1, a * 0.55), n1, -o * a * 0.16)), _p(add(lerp(S, E, 0.5), n1, -o * b * 0.02)),
                              _p(add(lerp(S, E, 0.68), n1, -o * b * 0.2))), 2, op=0.28)
        for t, s1 in ((0.86, 1), (0.74, -1)):
            p0 = add(lerp(E, W, t), n2, s1 * e * 0.5)
            d.line("M%sQ%s %s" % (_p(p0), _p(add(add(p0, n2, -s1 * e * 0.2), u2, 7)), _p(add(add(p0, n2, -s1 * e * 0.42), u2, 3))), 2.1, op=0.4)
        d.end()
        # one outline: shoulder round the elbow to the wrist, and armpit to wrist
        pit = st.get("pit", 0.6)
        if self.outfirst:
            d.path(smooth(self.cap + self.outer, False), "none", INK, 4)
            d.path(smooth(self.inner[:-1] + [lerp(self.inner[-2], self.inner[-1], pit)], False), "none", INK, 4)
        else:
            # the forearm comes round in front: the outer contour runs up from the wrist to the armpit
            d.path(smooth(self.inner + self.cap, False), "none", INK, 4)
            d.path(smooth([lerp(self.outer[1], self.outer[0], pit)] + self.outer[1:], False), "none", INK, 4)
        if st.get("over"):
            st["over"](d, self)
        cf = st.get("cuff")
        if cf:
            self.cuff(d, cf)

    def pit_point(self, pit=0.6):
        """Where the line between the arm and the chest starts, just below the armpit."""
        return lerp(self.inner[-2], self.inner[-1], pit) if self.outfirst else lerp(self.outer[1], self.outer[0], pit)

    def cloth(self, d, st, halves):
        """Woven or knitted pattern, turned to run along each half of the sleeve: pattern(d, length, width) draws
        in a frame with x down the arm and y across it."""
        pat = st.get("pattern")
        if not pat:
            return
        a, b, c, e, g = self.w
        om = unit((0, 0), (self.n1[0] + self.n2[0], self.n1[1] + self.n2[1]))
        ln = lerp((0, 0), om, 1)
        for h in halves:
            p, q, u, wd = ((self.S, self.E, self.u1, a), (self.E, self.W, self.u2, c))[h]
            if len(halves) > 1:
                # split at the bisector of the elbow
                k = -1 if h == 0 else 1
                bi = unit((0, 0), (self.u1[0] + self.u2[0], self.u1[1] + self.u2[1])) if self.bend < 170 else self.u2
                m1, m2 = add(self.E, ln, 600), add(self.E, ln, -600)
                d.begin(clip=d.clip(poly_([m1, m2, add(m2, bi, k * 900), add(m1, bi, k * 900)])))
            L = math.hypot(q[0] - p[0], q[1] - p[1])
            d.begin(transform="translate(%s %s) rotate(%s)" % (f(round(p[0], 1)), f(round(p[1], 1)), f(round(math.degrees(math.atan2(u[1], u[0])), 1))))
            pat(d, L, wd)
            d.end()
            if len(halves) > 1:
                d.end()

    def draw_rolled(self, d, st):
        """Sleeve pushed or rolled up the forearm (st["roll"] = how far down it reaches), bare arm below."""
        t = st["roll"]
        a, b, c, e, g = self.w
        W1 = lerp(self.E, self.W, t)
        up = Arm(self.S, self.E, W1, (a, b, c, c * 0.98, c * 0.94), side=self.side, cap=self.cap3)
        up.draw(d, dict(st, roll=None, cuff=None))
        sk, hs = st["skin"], st.get("hs", 1.0)
        A0 = lerp(self.E, self.W, t - 0.04)
        n, u, W = self.n2, self.u2, self.W
        w0, w1, w2 = c * 0.76, c * 0.7, 47 * hs
        L = [add(A0, n, -w0 / 2), add(lerp(A0, W, 0.4), n, -w1 / 2), add(W, n, -w2 / 2), add(add(W, u, 5), n, -w2 / 2)]
        Rr = [add(A0, n, w0 / 2), add(lerp(A0, W, 0.4), n, w1 / 2), add(W, n, w2 / 2), add(add(W, u, 5), n, w2 / 2)]
        fill = smooth([(p[0], p[1], 'c') if i in (0, 3, 4, 7) else p for i, p in enumerate(L + Rr[::-1])])
        d.path(fill, sk[0])
        cid = d.clip(fill)
        d.begin(clip=cid)
        side = 1 if n[0] * -0.62 + n[1] * 0.78 > 0 else -1
        d.path(smooth([add(A0, n, side * w0), add(A0, n, side * w0 * 0.12), add(lerp(A0, W, 0.5), n, side * w1 * 0.2), add(add(W, u, 8), n, side * w2 * 0.14),
                       add(add(W, u, 8), n, side * w2)]), sk[1], op=0.9)
        d.path(poly_([add(A0, n, -w0), add(A0, n, w0), add(add(A0, u, 26), n, w0), add(add(A0, u, 18), n, -w0)]), sk[1], op=0.8)
        if st.get("hairy"):
            for i in range(7):
                q = add(lerp(A0, W, 0.3 + 0.085 * i), n, (-0.24 + 0.12 * (i % 5)) * w1)
                d.line("M%sl%s %s" % (_p(q), f(round(u[0] * 9 + n[0] * 3, 1)), f(round(u[1] * 9 + n[1] * 3, 1))), 1.5, op=0.35)
        d.end()
        d.path(smooth(L, False), "none", INK, 3.4)
        d.path(smooth(Rr, False), "none", INK, 3.4)
        up.cuff(d, dict(st["rollcuff"]))


    def form(self, d, st, halves):
        """Form shadow on the side of each half that turns away from the light (up and right), plus a soft sheen."""
        base, sh, deep, lt = st["sleeve"]
        a, b, c, e, g = self.w
        lop = 0.5
        if st.get("pattern"):       # a woven pattern has to stay visible in the shade: darken it instead of painting over
            sh, lop = "#2a1a20", 0.22
            st = dict(st, shop=0.2)
        for h in halves:
            p, q, n, wd = ((add(self.S, self.u1, -a * 0.1), self.E, self.n1, (a + b) / 2), (self.E, self.W, self.n2, e))[h]
            side = 1 if n[0] * -0.62 + n[1] * 0.78 > 0 else -1
            pts = [add(p, n, side * wd * 0.8), add(p, n, side * wd * 0.3), add(lerp(p, q, 0.35), n, side * wd * 0.2),
                   add(lerp(p, q, 0.75), n, side * wd * 0.25), add(q, n, side * wd * 0.2), add(q, n, side * wd * 0.9)]
            d.path(smooth(pts), sh, op=st.get("shop", 0.9))
            ls = [add(lerp(p, q, 0.16), n, -side * wd * 0.3), add(lerp(p, q, 0.45), n, -side * wd * 0.33), add(lerp(p, q, 0.72), n, -side * wd * 0.3)]
            d.path(smooth(ls, False), "none", lt, wd * 0.13, op=lop)

    def draw_folded(self, d, st):
        """Arm folded back on itself: the forearm passes in front of the upper arm with its own clean edge."""
        base, sh, deep, lt = st["sleeve"]
        a, b, c, e, g = self.w
        o, n1, n2, u1, u2, S, E, W = self.o, self.n1, self.n2, self.u1, self.u2, self.S, self.E, self.W
        tip = self.outer[3]
        near_in = self.inner[-1]
        up_in = [add(add(E, u1, -c * 0.1), n1, -o * c * 0.46), add(lerp(E, S, 0.5), n1, -o * b * 0.5), near_in]
        U = smooth(self.outer[:3] + [tip] + up_in + self.cap)
        d.path(U, base)
        cid = d.clip(U)
        d.begin(clip=cid)
        self.cloth(d, st, (0,))
        self.form(d, st, (0,))
        # the forearm's own shadow on the sleeve behind it
        q = [add(add(E, u2, c * 0.1), n2, -o * c * 0.72), add(lerp(E, W, 0.6), n2, -o * e * 0.72), add(W, n2, -o * g * 0.8), W, E]
        d.path(poly_(q), deep, op=0.38)
        d.end()
        pit = st.get("pit", 0.6)
        if self.outfirst:
            d.path(smooth([up_in[0], up_in[1], lerp(up_in[1], near_in, pit)], False), "none", INK, 4)
        else:
            d.path(smooth(up_in + self.cap, False), "none", INK, 4)
        contour = smooth(self.cap + self.outer, False)
        if st.get("over"):
            if self.outfirst:
                d.path(contour, "none", INK, 4)     # whatever sits on the shoulder covers this part
            st["over"](d, self)
        el = add(add(E, u2, c * 0.05), n2, -o * c * 0.36)
        fin = [add(W, n2, -o * g * 0.5), add(lerp(E, W, 0.55), n2, -o * e * 0.5), add(add(E, u2, c * 0.55), n2, -o * c * 0.47), el]
        o6, f0 = self.outer[-1], fin[0]
        V = smooth([tip, self.outer[4], self.outer[5], (o6[0], o6[1], 'c'), (f0[0], f0[1], 'c')] + fin[1:])
        d.path(V, base)
        cid = d.clip(V)
        d.begin(clip=cid)
        self.cloth(d, st, (1,))
        self.form(d, st, (1,))
        for k, op in ((0.5, 0.5), (0.85, 0.4)):
            p0 = add(add(E, u2, c * k), n2, -o * c * 0.47)
            d.line("M%sQ%s %s" % (_p(p0), _p(add(add(p0, n2, o * c * 0.22), u2, -c * 0.02)), _p(add(add(p0, n2, o * c * 0.42), u2, -c * 0.16))), 2.4, op=op)
        for t in (0.86,):
            p0 = add(lerp(E, W, t), n2, o * e * 0.5)
            d.line("M%sQ%s %s" % (_p(p0), _p(add(add(p0, n2, -o * e * 0.2), u2, 7)), _p(add(add(p0, n2, -o * e * 0.42), u2, 3))), 2.1, op=0.4)
        d.end()
        d.path(smooth(fin, False), "none", INK, 4)
        if self.outfirst:
            p = lerp(S, E, 0.62 if st.get("over") else -1)
            d.begin(clip=d.clip(poly_([add(p, n1, -900), add(p, n1, 900), add(add(p, u1, 900), n1, 900), add(add(p, u1, 900), n1, -900)])))
            d.path(contour, "none", INK, 4)
            d.end()
        else:
            d.path(smooth([lerp(self.outer[1], self.outer[0], pit)] + self.outer[1:], False), "none", INK, 4)
        if st.get("cuff"):
            self.cuff(d, st["cuff"])

    def cuff(self, d, cf):
        g = self.w[4]
        L = cf.get("len", 26)
        n, u, W = self.n2, self.u2, self.W
        w1, w2 = g + cf.get("puff", 4), g + cf.get("puff", 4) - 6
        p = [add(add(W, u, -L), n, -w1 / 2), add(add(W, u, 5), n, -w2 / 2), add(add(W, u, 5), n, w2 / 2), add(add(W, u, -L), n, w1 / 2)]
        path = smooth([(p[0][0], p[0][1], 'c'), (p[1][0], p[1][1], 'c'), add(lerp(p[1], p[2], 0.5), u, 5), (p[2][0], p[2][1], 'c'),
                       (p[3][0], p[3][1], 'c'), add(lerp(p[3], p[0], 0.5), u, 5)])
        side = 1 if n[0] * -0.62 + n[1] * 0.78 > 0 else -1
        sh = smooth([add(add(W, u, -L - 4), n, side * w1), add(add(W, u, -L - 4), n, side * w1 * 0.18), add(add(W, u, 14), n, side * w1 * 0.18),
                     add(add(W, u, 14), n, side * w1)])
        d.shaded(path, cf["col"][0], [(sh, cf["col"][1])], sw=3.6)
        if cf.get("rib"):
            for i in range(1, 6):
                k = -w1 / 2 + w1 * i / 6.0
                d.line("M%sL%s" % (_p(add(add(W, u, -L + 5), n, k)), _p(add(add(W, u, 3), n, k * 0.93))), 1.6, op=0.4)
        if cf.get("button"):
            q = add(add(W, u, -L * 0.45), n, -side * w1 * 0.22)
            d.circle(q[0], q[1], 4.5, cf["button"], INK, 2)
