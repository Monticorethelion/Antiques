"""Hands and sleeved forearms for the cast's gesture poses (round 4).

Hands are authored in a local frame: wrist at (0, 0), fingers toward -y, ~150 px long at scale 1,
the thumb on the +x side. Every hand is drawn with the 'ink union' trick (wide ink strokes for every
part first, flat fills on top, detail lines last) so the silhouette has one clean outline and the
fingers read as separate shapes inside it.
"""
import math
from svglib import smooth, INK, f


def _r(v):
    return f(round(v, 1))


def capsule(x0, y0, x1, y1, w0, w1, bend=0.0):
    """Finger/limb segment from base (x0,y0) to a rounded tip at (x1,y1). bend curves it sideways."""
    dx, dy = x1 - x0, y1 - y0
    L = math.hypot(dx, dy) or 1.0
    ux, uy = dx / L, dy / L
    nx, ny = -uy, ux
    mx, my = x0 + dx * 0.5 + nx * bend, y0 + dy * 0.5 + ny * bend
    a, b = w0 / 2.0, w1 / 2.0
    m = (a + b) / 2.0
    pts = [(x0 + nx * a, y0 + ny * a), (mx + nx * m, my + ny * m), (x1 + nx * b, y1 + ny * b),
           (x1 + ux * b * 0.95 + nx * b * 0.55, y1 + uy * b * 0.95 + ny * b * 0.55),
           (x1 + ux * b * 1.1, y1 + uy * b * 1.1),
           (x1 + ux * b * 0.95 - nx * b * 0.55, y1 + uy * b * 0.95 - ny * b * 0.55),
           (x1 - nx * b, y1 - ny * b), (mx - nx * m, my - ny * m), (x0 - nx * a, y0 - ny * a)]
    return smooth(pts, True, 0.9)


def _bbox(path):
    import re
    v = [float(x) for x in re.findall(r"-?\d+\.?\d*", path)]
    xs, ys = v[0::2], v[1::2]
    return (min(xs) - 4, min(ys) - 4, max(xs) + 4, max(ys) + 4)


def _union(d, parts, sk, sw=7.0):
    """parts: list of (path, fill-tone-index). Ink ring under everything, fills on top."""
    for p, _ in parts:
        d.path(p, "none", INK, sw)
    for p, t in parts:
        d.path(p, sk[t])


def _nail(d, x, y, ang, w, sk):
    d.ellipse(x, y, w * 0.32, w * 0.42, sk[2], op=0.85, rot=ang)


# --------------------------------------------------------------------------- hand shapes
def hand(d, C, x, y, rot=0, kind="back", s=1.0, mirror=False, behind=None):
    """Draw a hand with its wrist at canvas (x, y), rotated rot degrees (0 = fingers up)."""
    sk = C["skin"]
    sx = -s if mirror else s
    d.begin(transform="translate(%s %s) rotate(%s) scale(%s %s)" % (_r(x), _r(y), _r(rot), _r(sx), _r(s)))
    HANDS[kind](d, sk)
    d.end()


def _back(d, sk):
    """Back of the hand, fingers together and gently curved (rests on chest / arm / glasses)."""
    palm = smooth([(-24, 4), (-28, -30), (-30, -60), (-14, -72), (6, -74), (24, -68), (34, -50), (30, -24), (24, 4)])
    thumb = capsule(22, -16, 46, -58, 22, 15, bend=-4)
    fingers = [capsule(-22, -56, -30, -104, 15, 12, 2), capsule(-8, -64, -12, -122, 17, 14, 1),
               capsule(8, -66, 9, -128, 17, 14, -1), capsule(22, -60, 28, -116, 16, 13, -3)]
    parts = [(thumb, 1)] + [(p, 0) for p in fingers] + [(palm, 0)]
    _union(d, parts, sk)
    # separations: finger gaps continue a little into the back of the hand
    for (x0, y0, x1, y1) in ((-15, -66, -21, -100), (0, -70, -1, -118), (16, -66, 19, -114)):
        d.line("M%s %sL%s %s" % (x0, y0, x1, y1), 2.2, op=0.8)
    # shade the far side of the back + knuckle bumps + tendon lights
    d.path(smooth([(-28, -10), (-30, -40), (-26, -66), (-14, -60), (-18, -30), (-18, -4)]), sk[1], op=0.5)
    for (kx, ky) in ((-20, -60), (-6, -66), (9, -67), (23, -62)):
        d.line("M%s %sc3 -3 7 -3 10 0" % (kx - 5, ky + 2), 1.6, op=0.35)
    d.line("M-2 -14L-6 -54M10 -14L10 -56", 2.2, col=sk[2], op=0.45)
    d.line("M30 -30C38 -36 42 -44 44 -52", 2, op=0.35)
    for (fx, fy, a) in ((-30, -100, -10), (-12, -118, -3), (9, -124, 2), (28, -112, 10)):
        _nail(d, fx, fy, a, 13, sk)


def _open(d, sk):
    """Open palm toward the viewer, fingers spread ('whoa' / explaining)."""
    palm = smooth([(-24, 4), (-30, -26), (-32, -60), (-16, -76), (6, -78), (26, -72), (36, -48), (32, -18), (24, 4)])
    thumb = capsule(24, -18, 60, -52, 24, 16, bend=-6)
    fingers = [capsule(-24, -60, -46, -100, 15, 12, 3), capsule(-10, -70, -20, -128, 17, 14, 2),
               capsule(8, -72, 10, -134, 17, 14, 0), capsule(24, -66, 38, -120, 16, 13, -3)]
    parts = [(thumb, 0)] + [(p, 0) for p in fingers] + [(palm, 0)]
    _union(d, parts, sk)
    # palm creases + mound shading
    d.path(smooth([(-26, -6), (-30, -40), (-18, -50), (-14, -20), (-8, 0)]), sk[1], op=0.35)
    d.line("M-26 -50C-10 -48 8 -54 22 -62", 2, op=0.5)
    d.line("M-22 -36C-6 -40 6 -38 14 -46", 1.8, op=0.4)
    d.line("M22 -14C10 -26 6 -40 8 -58", 1.8, op=0.4)
    # finger joints
    for (x0, y0, x1, y1) in ((-38, -84, -30, -88), (-18, -102, -8, -104), (4, -106, 14, -106), (26, -96, 34, -92)):
        d.line("M%s %sL%s %s" % (x0, y0, x1, y1), 1.5, op=0.45)
    d.ellipse(48, -40, 9, 5, sk[2], op=0.5, rot=-40)


def _point(d, sk, index_len=58):
    """Loose fist with the index finger extended (pointing / finger to cheek). Curled fingers stack as
    rounded knuckle rolls on the -x edge, the thumb lies across them."""
    palm = smooth([(-20, 4), (-24, -30), (-22, -60), (-6, -76), (16, -78), (30, -66), (34, -40), (30, -14), (22, 4)])
    index = capsule(20, -66, 26, -66 - index_len, 18, 14, -3)
    rolls = [capsule(10, -62, -34, -58, 19, 17), capsule(8, -46, -36, -40, 19, 17), capsule(6, -30, -32, -22, 18, 16)]
    thumb = capsule(28, -20, -6, -52, 21, 16, bend=-5)
    parts = [(index, 0), (palm, 0)] + [(r, 0) for r in rolls] + [(thumb, 2)]
    _union(d, parts, sk)
    for (x0, y0, x1, y1) in ((-30, -50, -8, -53), (-30, -32, -8, -37)):
        d.line("M%s %sL%s %s" % (x0, y0, x1, y1), 2.2, op=0.75)
    d.path(smooth([(-38, -54), (-40, -24), (-30, -12), (-26, -40)]), sk[1], op=0.5)
    d.path(smooth([(24, -14), (32, -40), (30, -62), (20, -40)]), sk[1], op=0.35)
    d.line("M-6 -52C2 -48 10 -40 18 -30", 1.6, col=sk[2], op=0.7)
    _nail(d, 26, -66 - index_len + 4, 6, 13, sk)
    d.line("M18 -%sL31 -%s" % (_r(66 + index_len * 0.5), _r(66 + index_len * 0.5)), 1.5, op=0.45)


def _fist(d, sk):
    """Closed grip: four knuckle rolls on the -x edge, thumb wrapped across the front."""
    palm = smooth([(-20, 4), (-24, -30), (-22, -66), (-6, -82), (16, -82), (30, -66), (34, -40), (30, -14), (22, 4)])
    rolls = [capsule(12, -76, -32, -76, 19, 17), capsule(10, -60, -36, -58, 19, 17),
             capsule(8, -44, -36, -40, 19, 17), capsule(6, -28, -30, -22, 17, 15)]
    thumb = capsule(28, -18, -8, -70, 22, 17, bend=-6)
    parts = [(palm, 0)] + [(r, 0) for r in rolls] + [(thumb, 2)]
    _union(d, parts, sk)
    for (x0, y0, x1, y1) in ((-30, -68, -8, -69), (-32, -50, -8, -52), (-30, -32, -8, -36)):
        d.line("M%s %sL%s %s" % (x0, y0, x1, y1), 2.2, op=0.75)
    d.path(smooth([(-38, -70), (-40, -24), (-30, -12), (-28, -50)]), sk[1], op=0.5)
    d.line("M-8 -68C2 -60 12 -46 20 -30", 1.6, col=sk[2], op=0.7)
    _nail(d, -6, -68, -40, 13, sk)


def _tips(d, sk):
    """Just four fingertips curling over an edge (the rest of the hand hidden behind a prop)."""
    for i, (x, y) in enumerate(((-24, -6), (-8, -12), (8, -12), (23, -6))):
        p = capsule(x, y + 18, x, y - 8, 16, 14)
        d.path(p, "none", INK, 6)
    for i, (x, y) in enumerate(((-24, -6), (-8, -12), (8, -12), (23, -6))):
        d.path(capsule(x, y + 18, x, y - 8, 16, 14), sk[0])
        _nail(d, x, y - 4, 0, 13, sk)
    d.path("M-34 14L34 14L34 30L-34 30Z", sk[1], op=0.0)


def _chin(d, sk):
    """Thinking hand: loose fist under the chin, index finger laid along the cheek."""
    _point(d, sk, index_len=64)


def _pointup(d, sk):
    _point(d, sk, index_len=78)


HANDS = {"pointup": _pointup, "back": _back, "open": _open, "point": _point, "fist": _fist, "tips": _tips, "chin": _chin}


# --------------------------------------------------------------------------- forearms
def forearm(d, C, E, W, we=78, ww=58, cuff=True):
    """Sleeved forearm from E (usually below the canvas) to the wrist W.
    C['arm'] = dict(sleeve=(base, shade, light[, dark]), cuff=(col, ink?), roll=skin-forearm length or 0,
    pattern=callable(d, clip_path) optional)."""
    A = C["arm"]
    sl = A["sleeve"]
    sk = C["skin"]
    ex, ey = E
    wx, wy = W
    L = math.hypot(wx - ex, wy - ey)
    ux, uy = (wx - ex) / L, (wy - ey) / L
    nx, ny = -uy, ux
    roll = A.get("roll", 0)

    def tube(p0, p1, w0, w1, bulge=4):
        (ax, ay), (bx, by) = p0, p1
        mx, my = (ax + bx) / 2, (ay + by) / 2
        wm = (w0 + w1) / 2 + bulge
        return smooth([(ax + nx * w0 / 2, ay + ny * w0 / 2), (mx + nx * wm / 2, my + ny * wm / 2),
                       (bx + nx * w1 / 2, by + ny * w1 / 2, 'c'), (bx - nx * w1 / 2, by - ny * w1 / 2, 'c'),
                       (mx - nx * wm / 2, my - ny * wm / 2), (ax - nx * w0 / 2, ay - ny * w0 / 2, 'c')])

    def limb(p0, p1, w0, w1):
        """Sleeve from a rounded elbow at p0 to a flat (cuffed) end at p1."""
        q = (p0[0] + ux * w0 * 0.42, p0[1] + uy * w0 * 0.42)
        return capsule(p1[0], p1[1], q[0], q[1], w1, w0, bend=-5)

    def side_shade(p0, p1, w0, w1, frac=0.38):
        (ax, ay), (bx, by) = p0, p1
        ax, ay = ax - ux * w0, ay - uy * w0
        return smooth([(ax - nx * w0, ay - ny * w0), (ax - nx * w0 * (0.5 - frac), ay - ny * w0 * (0.5 - frac)),
                       (bx - nx * w1 * (0.5 - frac), by - ny * w1 * (0.5 - frac)), (bx - nx * w1, by - ny * w1)])

    if roll:
        # skin forearm from the rolled cuff to the wrist, rolled sleeve band, sleeve below
        R = (wx - ux * roll, wy - uy * roll)
        arm = tube(R, W, ww + 8, ww - 6, 6)
        d.shaded(arm, sk[0], [(side_shade(R, W, ww + 8, ww - 6, 0.3), sk[1]),
                              (smooth([(R[0] + nx * ww * 0.3, R[1] + ny * ww * 0.3), (W[0] + nx * ww * 0.3, W[1] + ny * ww * 0.3),
                                       (W[0] + nx * ww * 0.1, W[1] + ny * ww * 0.1), (R[0] + nx * ww * 0.1, R[1] + ny * ww * 0.1)]), sk[2], 0.5)],
                 sw=4)
        # a few forearm hairs for the men
        if A.get("hairy"):
            for t in (0.3, 0.5, 0.7):
                px, py = R[0] + (W[0] - R[0]) * t, R[1] + (W[1] - R[1]) * t
                d.line("M%s %sl%s %s" % (_r(px - nx * 8), _r(py - ny * 8), _r(ux * 6 - nx * 3), _r(uy * 6 - ny * 3)), 1.4, op=0.35)
        sleeve_end = (R[0] - ux * 10, R[1] - uy * 10)
        sv = limb(E, sleeve_end, we, we - 4)
        d.shaded(sv, sl[0], [(side_shade(E, sleeve_end, we, we - 4), sl[1])], sw=4)
        if A.get("pattern"):
            cid = d.clip(sv)
            d.begin(clip=cid)
            A["pattern"](d, *_bbox(sv))
            d.end()
            d.path(sv, "none", INK, 4)
        # rolled band
        r0 = (R[0] - ux * 26, R[1] - uy * 26)
        band = tube(r0, R, we + 10, ww + 18, 2)
        d.shaded(band, sl[2] if len(sl) > 2 else sl[0], [(side_shade(r0, R, we + 10, ww + 18), sl[1])], sw=4)
        mx, my = (r0[0] + R[0]) / 2, (r0[1] + R[1]) / 2
        d.line("M%s %sL%s %s" % (_r(mx + nx * (we / 2)), _r(my + ny * (we / 2)), _r(mx - nx * (we / 2)), _r(my - ny * (we / 2))), 2, op=0.5)
        return
    cf = A.get("cuff")
    clen = 22 if cf else 0
    C0 = (wx - ux * clen, wy - uy * clen)
    sv = limb(E, C0, we, ww + 4)
    shades = [(side_shade(E, C0, we, ww + 4), sl[1])]
    if len(sl) > 2:
        shades.append((smooth([(E[0] + nx * we * 0.42, E[1] + ny * we * 0.42), (C0[0] + nx * ww * 0.4, C0[1] + ny * ww * 0.4),
                               (C0[0] + nx * ww * 0.22, C0[1] + ny * ww * 0.22), (E[0] + nx * we * 0.2, E[1] + ny * we * 0.2)]), sl[2], 0.7))
    d.shaded(sv, sl[0], shades, sw=4)
    if A.get("pattern"):
        cid = d.clip(sv)
        d.begin(clip=cid)
        A["pattern"](d)
        d.end()
        d.path(sv, "none", INK, 4)
    # drape folds: shallow V creases running across the sleeve
    for t in (0.35, 0.6):
        px, py = E[0] + (C0[0] - E[0]) * t, E[1] + (C0[1] - E[1]) * t
        a = (px + nx * we * 0.36, py + ny * we * 0.36)
        b = (px - nx * we * 0.1 + ux * 12, py - ny * we * 0.1 + uy * 12)
        c = (px - nx * we * 0.36 + ux * 2, py - ny * we * 0.36 + uy * 2)
        d.line("M%s %sQ%s %s %s %s" % (_r(a[0]), _r(a[1]), _r(b[0]), _r(b[1]), _r(c[0]), _r(c[1])), 2.2, op=0.4)
    if cf:
        cuff = tube(C0, W, ww + 6, ww + 2, 0)
        d.shaded(cuff, cf[0], [(side_shade(C0, W, ww + 6, ww + 2), cf[1] if len(cf) > 1 else sl[1], 0.7)], sw=3.6)
        if A.get("ribbed"):
            for k in range(-3, 4):
                ox, oy = nx * k * ww / 8.0, ny * k * ww / 8.0
                d.line("M%s %sL%s %s" % (_r(C0[0] + ox + ux * 3), _r(C0[1] + oy + uy * 3), _r(W[0] + ox - ux * 3), _r(W[1] + oy - uy * 3)), 1.3, op=0.4)


def sleeve_end_point(E, W, back=10):
    L = math.hypot(W[0] - E[0], W[1] - E[1])
    return (W[0] - (W[0] - E[0]) / L * back, W[1] - (W[1] - E[1]) / L * back)


def wrist_angle(E, W):
    """Rotation (deg) that points a hand's fingers along E->W."""
    return math.degrees(math.atan2(W[1] - E[1], W[0] - E[0])) + 90
