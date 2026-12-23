# Round-4 scenes ("painted" pass). exec'd by gen_bgs.py after scenes3.py; each @scene here replaces
# the older one. Every scene is built around ONE dominant light with a clear value structure:
# bright focal area, warm light shapes, cool/dark shadow masses, haze between depth layers,
# dense set dressing, and a darker, calmer lower third for the dialogue box.
import kit as K
import light as L
from kit import KDoc, sm, P, dots, poly, CREAM, OXBLOOD, FOREST, NAVY, TAN, MUSTARD, DELFT, CELADON, AMBER, BOTTLE


class Cam3:
    """World: X right, Y up (floor Y=0), Z into the screen. Eye at height E."""

    def __init__(self, cx=640, cy=300, F=560, E=1.6):
        self.cx, self.cy, self.F, self.E = cx, cy, F, E

    def p(self, X, Y, Z):
        return (self.cx + self.F * X / Z, self.cy - self.F * (Y - self.E) / Z)

    def s(self, Z, k=3.0):
        """Prop scale (kit props are ~0.3 m tall at s=1 when k=3)."""
        return k * self.F / 560.0 / Z

    def poly(self, pts):
        return poly([self.p(*q) for q in pts])


def hang_sign(d, x, y, w, h, col, emblem, rng, sw=2.0):
    """A small enamel booth sign hanging on two chains, facing the camera (painted emblem, no text)."""
    d.path("M%s %sL%s %sM%s %sL%s %s" % (f(x - w * 0.35), f(y - h * 0.9), f(x - w * 0.35), f(y),
                                          f(x + w * 0.35), f(y - h * 0.9), f(x + w * 0.35), f(y)), "none", INK, max(1, sw * 0.6))
    d.rect(x - w / 2, y, w, h, col, INK, sw, rx=max(1, h * 0.18))
    d.rect(x - w / 2 + w * 0.08, y + h * 0.14, w * 0.84, h * 0.72, "none", CREAM, max(0.8, sw * 0.5), rx=max(1, h * 0.12))
    cx, cy, r = x, y + h / 2, h * 0.26
    if emblem == 0:      # teacup
        d.path("M%s %sh%sq0 %s %s %sz" % (f(cx - r), f(cy - r * 0.4), f(2 * r), f(r * 1.2), f(-r), f(r * 1.2)), CREAM)
    elif emblem == 1:    # star
        d.path("M%s %sl%s %s %s %s %s %s %s %sz" % (f(cx), f(cy - r), f(r * 0.3), f(r * 0.7), f(r * 0.7), f(0), f(-r * 0.55), f(r * 0.45), f(-r * 0.45), f(-r * 1.15)), CREAM)
    elif emblem == 2:    # key
        d.circle(cx - r * 0.6, cy, r * 0.45, "none", CREAM, max(1, sw * 0.7))
        d.path("M%s %sh%s" % (f(cx - r * 0.15), f(cy), f(r * 1.4)), "none", CREAM, max(1, sw * 0.7))
    else:                # leaf
        d.path("M%s %sq%s %s %s 0q%s %s %s 0z" % (f(cx - r), f(cy), f(r), f(-r), f(2 * r), f(-r), f(r), f(-2 * r)), CREAM)


def bunting(d, pts, rng, size=1.0, cols=(ROSE, MUSTARD, TEAL, SAGE, PLUM, CREAM)):
    """A drooping line of pennants through the given anchor points (sagging between them)."""
    out = {}
    line = ""
    for (a, b) in zip(pts[:-1], pts[1:]):
        sag = 18 * size
        mx, my = (a[0] + b[0]) / 2, (a[1] + b[1]) / 2 + sag
        line += "M%s %sQ%s %s %s %s" % (f(a[0]), f(a[1]), f(mx), f(my), f(b[0]), f(b[1]))
        n = max(3, int(abs(b[0] - a[0]) / (26 * size)))
        for i in range(n):
            t = (i + 0.5) / n
            x = (1 - t) ** 2 * a[0] + 2 * (1 - t) * t * mx + t * t * b[0]
            y = (1 - t) ** 2 * a[1] + 2 * (1 - t) * t * my + t * t * b[1]
            w = 9 * size; h = 20 * size
            c = cols[rng.randrange(len(cols))]
            out.setdefault(c, "")
            out[c] += "M%s %sh%sl%s %sz" % (f(x - w), f(y), f(2 * w), f(-w), f(h))
    d.path(line, "none", INK, max(1, 1.6 * size))
    for c, s in out.items():
        d.path(s, c, INK, max(0.8, 1.4 * size))


def filler_row(d, cam, X, Y, z0, z1, rng, cols=None, k=1.0, outline=1.3):
    """Cheap packed stock (spines, jars, tins, boxes, plates) along a receding shelf line on plane X."""
    cols = cols or ["#7a3a32", "#2f4058", "#3f5a45", "#c49a3a", "#efe2c4", "#9fc0c8", "#c46a5a", "#6b4a6e", "#b08a5a"]
    fill = {}
    z = z0
    while z < z1:
        x, y = cam.p(X, Y, z)
        sc = cam.F / z * k
        kind = rng.random()
        c = rng.choice(cols)
        w = rng.uniform(0.04, 0.07) * sc; h = rng.uniform(0.12, 0.26) * sc
        if kind < 0.45:
            s_ = "M%s %sh%sv%sh%sZ" % (f(x), f(y), f(w), f(-h), f(-w))
            dz = 0.06
        elif kind < 0.7:   # jar / bottle with shoulder
            s_ = "M%s %sv%sq0 %s %s %sv%sZ" % (f(x), f(y), f(-h * 0.6), f(-h * 0.35), f(w * 1.6), f(-h * 0.35), f(h * 0.95))
            dz = 0.1
        elif kind < 0.85:  # low box / tin
            s_ = "M%s %sh%sv%sh%sZ" % (f(x), f(y), f(w * 2.4), f(-h * 0.45), f(-w * 2.4))
            dz = 0.16
        else:              # plate standing up
            r = h * 0.42
            s_ = "M%s %sa%s %s 0 1 1 %s 0Z" % (f(x), f(y - r), f(r * 0.5), f(r), f(0.1))
            dz = 0.09
        fill.setdefault(c, []).append(s_)
        z += dz + rng.uniform(0.0, 0.05)
    for c, parts in fill.items():
        d.path("".join(parts), c, INK, outline)


def prop_row(d, cam, X, Y, z0, z1, rng, kinds=None, k=3.0, max_h=None, gap=0.08):
    """Real kit props walking along a receding shelf line on plane X (billboards)."""
    kinds = list(kinds or K.PROP_FNS.keys())
    z = z0
    last = None
    while True:
        s = cam.s(z, k)
        cand = [q for q in kinds if q != last and (max_h is None or K.HEIGHT[q] * s <= max_h)]
        if not cand:
            break
        q = rng.choice(cand)
        wz = K.WIDTH[q] * s / (cam.F / z)          # world width along Z (approx)
        zc = z + wz * 0.5
        if zc + wz * 0.5 > z1:
            break
        x, y = cam.p(X, Y, zc)
        K.PROP_FNS[q](d, x, y, cam.s(zc, k), rng)
        z += wz + gap + rng.uniform(0, 0.08)
        last = q


def stamp_row(d, ids, cam, X, Y, z0, z1, rng, length=0.6):
    """Fill a receding shelf line with cluster stamps: no cluster repeats within three neighbours, and
    each stamp gets its own mirror, scale (0.85-1.15) and the odd gap, so runs never read as copies."""
    z = z0
    recent = []
    while z + length * 0.5 < z1:
        zz = min(z + length, z1)
        q = rng.choice([c for c in ids if c not in recent] or ids)
        L.stamp_plane(d, q, cam, X, Y, z, z + length * ((zz - z) / length), flip=rng.random() < 0.5,
                      sc=rng.uniform(0.85, 1.15))
        recent = (recent + [q])[-3:]
        z = zz + rng.uniform(0.0, 0.05) + (rng.uniform(0.08, 0.2) if rng.random() < 0.15 else 0)


def pendant2(d, x, y, cord, s=1.0, col=BRASS, lit=True):
    d.path("M%s %sV%s" % (f(x), f(y - cord), f(y)), "none", INK, max(1, 2.2 * s))
    d.path("M%s %sC%s %s %s %s %s %sZ" % (f(x - 30 * s), f(y + 26 * s), f(x - 26 * s), f(y - 6 * s), f(x + 26 * s), f(y - 6 * s), f(x + 30 * s), f(y + 26 * s)),
           col, INK, max(1, 3 * s))
    d.path("M%s %sq%s %s %s %s" % (f(x - 18 * s), f(y + 14 * s), f(4 * s), f(-12 * s), f(16 * s), f(-14 * s)), "none", "#fff0c0", max(1, 2.4 * s), 0.6)
    d.ellipse(x, y + 26 * s, 30 * s, 6 * s, "#fff6d8" if lit else "#d8c8a0", INK, max(1, 2.2 * s))
    if lit:
        L.bloom(d, x, y + 30 * s, 60 * s, L.HOT, 0.7, L.WARM, 0.3)


def floor_lamp(d, x, y, s, shade_col="#e9c48a"):
    d.path("M%s %sh%sl%s %sh%sz" % (f(x - 26 * s), f(y), f(52 * s), f(-10 * s), f(-10 * s), f(-32 * s)), "#5e3b26", INK, max(1, 2 * s))
    d.path("M%s %sV%s" % (f(x), f(y - 10 * s), f(y - 300 * s)), "none", INK, max(1, 7 * s))
    d.path("M%s %sV%s" % (f(x), f(y - 10 * s), f(y - 300 * s)), "none", BRASS, max(1, 4 * s))
    shp = "M%s %sL%s %sL%s %sL%s %sZ" % (f(x - 26 * s), f(y - 370 * s), f(x + 26 * s), f(y - 370 * s), f(x + 50 * s), f(y - 300 * s), f(x - 50 * s), f(y - 300 * s))
    d.path(shp, shade_col, INK, max(1, 2.6 * s))
    d.path("M%s %sL%s %sL%s %sL%s %sZ" % (f(x - 10 * s), f(y - 368 * s), f(x + 26 * s), f(y - 370 * s), f(x + 50 * s), f(y - 300 * s), f(x + 14 * s), f(y - 300 * s)), "#fff2c8", op=0.55)
    d.path(shp, "none", INK, max(1, 2.6 * s))
    L.bloom(d, x, y - 335 * s, 80 * s, L.HOT, 0.55, L.WARM, 0.35)


def suitcase_stack(d, x, y, s, rng):
    cols = [TAN, "#7a3a32", "#2f4058", "#5f7a5a", "#c9a070"]
    yy = y
    for i in range(3):
        w = (130 - i * 18) * s; h = (44 - i * 4) * s
        xx = x + rng.uniform(-8, 8) * s
        K.suitcase(d, xx, yy, s, cols[(i + rng.randrange(5)) % 5], w=w / s, h=h / s)
        yy -= h + 2 * s
    K.hatbox(d, x + 10 * s, yy, s * 0.9, "#d98a7a")


def gilt_mirror(d, x, y, w, h, s):
    """Tall gilt mirror leaning; reflects a warm smear of the window light."""
    d.path("M%s %sh%sv%sa%s %s 0 0 0 %s 0z" % (f(x - w / 2), f(y), f(w), f(-h + w / 2), f(w / 2), f(w / 2), f(-w)), BRASS, INK, max(1, 3 * s))
    iw = w - 16 * s
    m = "M%s %sh%sv%sa%s %s 0 0 0 %s 0z" % (f(x - iw / 2), f(y - 8 * s), f(iw), f(-h + w / 2 + 16 * s), f(iw / 2), f(iw / 2), f(-iw))
    d.path(m, d.lingrad([(0, "#c8b8a0"), (0.5, "#8a8478"), (1, "#5a5048")], 0, 0, 1, 1), INK, max(1, 2 * s))
    d.path("M%s %sl%s %sl%s 0l%s %sz" % (f(x - iw / 2 + 4 * s), f(y - 30 * s), f(iw * 0.4), f(-h * 0.6), f(iw * 0.2), f(-iw * 0.4), f(h * 0.6)), "#fff4d8", op=0.35)


# =====================================================================================
@scene
def mall_interior():
    """Looking down the main aisle of the Magpie's Nest at golden hour: the sun pours in through the
    glass doors at the far end and the clerestory above, so the aisle is backlit — long light streaks
    run toward the viewer, the left booths sit in cool shadow, the right booths catch the warm graze."""
    K.SUN = -1
    d = KDoc(1280, 720)
    cam = Cam3(640, 300, 560, 1.6)
    rng = random.Random(41)
    ZB = 17.0          # back wall
    XA = 1.8           # booth faces
    TOP = 2.45         # booth wall height
    CEIL = 4.3
    p = cam.p
    # ---------------------------------------------------------------- back wall (blazing)
    d.rect(0, 0, 1280, 720, "#5a3e2c")
    bw = [p(-9, CEIL, ZB), p(9, CEIL, ZB), p(9, 0, ZB), p(-9, 0, ZB)]
    d.path(poly(bw), "#d8a870")
    # clerestory windows: a long band of panes above the booths
    wy0, wy1 = 2.75, 3.95
    s = ""
    for i in range(-6, 6):
        x0 = i * 1.35 + 0.12; x1 = x0 + 1.11
        s += cam.poly([(x0, wy1, ZB), (x1, wy1, ZB), (x1, wy0, ZB), (x0, wy0, ZB)])
    d.path(s, d.lingrad([(0, "#fff6dc"), (1, "#ffd48a")]))
    # mullions in the clerestory
    s = ""
    for i in range(-6, 6):
        x0 = i * 1.35 + 0.12
        xm = x0 + 0.555
        s += "M%s %sL%s %s" % (f(p(xm, wy1, ZB)[0]), f(p(xm, wy1, ZB)[1]), f(p(xm, wy0, ZB)[0]), f(p(xm, wy0, ZB)[1]))
        ym = (wy0 + wy1) / 2
        s += "M%s %sL%s %s" % (f(p(x0, ym, ZB)[0]), f(p(x0, ym, ZB)[1]), f(p(x0 + 1.11, ym, ZB)[0]), f(p(x0 + 1.11, ym, ZB)[1]))
    d.path(s, "none", "#a77a52", 2.2, 0.8)
    # the glass double doors + arched transom at the end of the aisle
    dx0, dx1, dh = -1.05, 1.05, 2.6
    a0 = p(dx0, 0, ZB); a1 = p(dx1, dh, ZB)
    door = "M%s %sV%sA%s %s 0 0 1 %s %sV%sZ" % (f(a0[0]), f(a0[1]), f(a1[1]), f((a1[0] - a0[0]) / 2), f((a1[0] - a0[0]) / 2 * 0.8), f(a1[0]), f(a1[1]), f(a0[1]))
    d.path(door, "#7a5236", INK, 3)
    di = "M%s %sV%sA%s %s 0 0 1 %s %sV%sZ" % (f(a0[0] + 5), f(a0[1]), f(a1[1]), f((a1[0] - a0[0]) / 2 - 5), f((a1[0] - a0[0]) / 2 * 0.8 - 4), f(a1[0] - 5), f(a1[1]), f(a0[1]))
    d.path(di, d.lingrad([(0, "#fff8e4"), (0.6, "#ffe2a0"), (1, "#ffc878")]))
    # street beyond: hazy facades + a tree, all washed out by the sun
    d.begin(clip=d.clip(di))
    d.path("M%s %sh24v-36h18v-14h20v50h30v-28h26v28Z" % (f(a0[0] + 4), f(a0[1] - 18)), "#f2c890", op=0.8)
    d.circle(a1[0] - 26, a0[1] - 60, 26, "#e9c08a", op=0.7)
    d.end()
    cx = (a0[0] + a1[0]) / 2
    d.path("M%s %sV%sM%s %sH%sM%s %sH%s" % (f(cx), f(a0[1]), f(a1[1] - 30), f(a0[0] + 5), f(a1[1]), f(a1[0] - 5),
                                           f(a0[0] + 5), f((a0[1] + a1[1]) / 2 + 8), f(a1[0] - 5)), "none", "#7a5236", 4)
    d.path(door, "none", INK, 3)
    # sun disc low behind the doors + flare
    L.bloom(d, cx - 14, a0[1] - 44, 70, "#ffffff", 0.95, "#ffd27a", 0.6)
    # back wall shading: darker lower wall, warm wash near the windows
    d.path(poly(bw), d.lingrad([(0, "#3a2418", 0), (0.55, "#3a2418", 0.0), (1, "#3a2418", 0.35)], user=(0, bw[0][1], 0, bw[3][1])))
    # ---------------------------------------------------------------- ceiling (dark timber, backlit)
    ceil = [(-60, -40), (1340, -40), p(9, CEIL, ZB), p(-9, CEIL, ZB)]
    d.path(poly(ceil), d.lingrad([(0, "#2e2018"), (0.7, "#5a3e2a"), (1, "#a07650")], user=(0, 0, 0, bw[0][1])))
    # ceiling boards running along the aisle
    s = ""
    for X in [i * 0.8 for i in range(-11, 12)]:
        q0 = p(X, CEIL, 1.6); q1 = p(X, CEIL, ZB)
        s += "M%s %sL%s %s" % (f(q0[0]), f(q0[1]), f(q1[0]), f(q1[1]))
    d.path(s, "none", "#24160f", 1.6, 0.55)
    # cross beams receding (lit undersides catch the back light: warm rim on the far side)
    beams = [3.0, 4.6, 6.6, 9.0, 11.8, 15.0]
    for z in beams:
        t = 0.18 * 3.0 / z + 0.05
        y0 = p(0, CEIL, z)[1]; y1 = p(0, CEIL - 0.28, z)[1]
        d.rect(0, y0 - 2, 1280, y1 - y0 + 2, "#3a281c")
        d.rect(0, y1 - 2, 1280, 3, "#d09a60", op=0.5 * (3.0 / z) + 0.15)
    # far ceiling haze
    L.haze(d, 0, 0, 1280, 360, "#ffd9a0", 0.45, cx, 300, 460)
    # ---------------------------------------------------------------- floor
    fl = [p(-9, 0, ZB), p(9, 0, ZB), (1600, 900), (-320, 900)]
    d.path(poly(fl), d.lingrad([(0, "#b07a4a"), (0.2, "#7a4c2e"), (0.6, "#4e2e1c"), (1, "#2e1a10")], user=(0, fl[0][1], 0, 720)))
    s = ""
    for X in [i * 0.24 for i in range(-30, 31)]:
        q0 = p(X, 0, 1.5); q1 = p(X, 0, ZB)
        s += "M%s %sL%s %s" % (f(q0[0]), f(q0[1]), f(q1[0]), f(q1[1]))
    d.path(s, "none", "#2a170e", 1.5, 0.5)
    # butt joints + grain flecks
    s = ""
    for i in range(-40, 40):
        X0 = i * 0.24
        z = rng.uniform(2.2, 15)
        while z < ZB:
            q0 = p(X0, 0, z); q1 = p(X0 + 0.24, 0, z)
            if -20 < q0[0] < 1300:
                s += "M%s %sL%s %s" % (f(q0[0]), f(q0[1]), f(q1[0]), f(q1[1]))
            z += rng.uniform(2.5, 5)
    d.path(s, "none", "#2a170e", 1.4, 0.5)
    # ---------------------------------------------------------------- sun on the floor: long streaks
    # door panes projected along the floor toward the viewer (sun low, a touch left -> drifts right)
    drift = 0.055
    for (u0, u1) in ((-0.98, -0.1), (0.1, 0.98)):
        for (v0, v1) in ((0.0, 0.55), (0.62, 1.0)):
            # v along the length: 0 at the door, 1 at the viewer
            za = ZB - 0.05 - v0 * (ZB - 2.0); zb = ZB - 0.05 - v1 * (ZB - 2.0)
            q = [p(u0 + drift * (ZB - za), 0, za), p(u1 + drift * (ZB - za), 0, za),
                 p(u1 + drift * (ZB - zb) + 0.06 * (ZB - zb) * 0.2, 0, zb), p(u0 + drift * (ZB - zb), 0, zb)]
            L.patch(d, q, q[0], q[3], "#ffb852", 0.8 * (1 - v0 * 0.45), "#fff0c0", 0.55 * (1 - v0 * 0.6))
    # ---------------------------------------------------------------- booths
    LEFT_COLS = ["#4e5a4a", "#6a4440", "#5a5238", "#3f4c54", "#5a4050", "#4e5a4a"]
    RIGHT_COLS = ["#a86a4c", "#9a8048", "#7a8a6a", "#a86e62", "#9a8462", "#8a7a94"]
    segs = [(2.0, 4.8), (4.8, 7.4), (7.4, 9.8), (9.8, 12.2), (12.2, 14.6), (14.6, ZB)]
    kinds = ["frames", "shelves", "shelves", "cabinet", "shelves", "shelves"]
    kinds_r = ["hung", "shelves", "frames", "shelves", "cabinet", "shelves"]
    far_first = list(reversed(range(len(segs))))
    CL = L.make_clusters(d, K, random.Random(7), n=5, books=0.3, max_h=96, kinds=[k for k in K.PROP_FNS if k not in ("bird", "trophy", "gramophone", "birdcage", "typewriter", "phone", "truck", "camera", "hatbox", "cake", "urn", "boxradio")])
    PAINT = [L.define_painting(d, K, kd, st, sd, 120, 92) for kd, st, sd in
             (("land", "gilt", 1), ("sea", "dark", 2), ("portrait", "gilt", 3), ("still", "gilt", 4), ("flower", "plain", 5))]
    for side in (-1, 1):
        X = XA * side
        cols = LEFT_COLS if side < 0 else RIGHT_COLS
        kk = kinds if side < 0 else kinds_r
        for i in far_first:
            z0, z1 = segs[i]
            face = [p(X, TOP, z0), p(X, TOP, z1), p(X, 0, z1), p(X, 0, z0)]
            # tops of the stock in the booth behind the face (silhouettes above the wall line)
            r2 = random.Random(100 + i * 7 + side)
            sil = ""
            z = z0 + 0.1
            while z < z1 - 0.2:
                w = r2.uniform(0.25, 0.7); h = r2.uniform(0.1, 0.55)
                Xo = X + side * r2.uniform(0.3, 1.5)
                q = [p(Xo, TOP, z), p(Xo, TOP + h, z), p(Xo, TOP + h, z + w), p(Xo, TOP, z + w)]
                sil += poly(q)
                z += w + r2.uniform(0.05, 0.4)
            d.path(sil, "#3a2a20" if side < 0 else "#6a4a34", op=0.9)
            c = cols[i]
            # booth lighting: left faces sit in cool shadow, right faces catch the warm graze from the doors
            tz = min(1, (z0 - 2) / 13.0)
            if side < 0:
                c = mix(mix(c, L.COOL, 0.5 - 0.25 * tz), "#e0b080", 0.35 * tz)
            else:
                c = mix(mix(c, "#3a2030", 0.3 * (1 - tz)), "#ffc880", 0.45 * tz)
            d.path(poly(face), c)
            fa_ = p(X, 0.9, z0); fb_ = p(X, 0.9, z1)
            d.path(poly([fa_, fb_, face[2], face[3]]), L.DEEP, op=0.25)
            fc = d.clip(poly(face))
            d.begin(clip=fc)
            # vertical board seams on the booth wall
            sv = ""
            for j in range(int((z1 - z0) / 0.3)):
                zz = z0 + j * 0.3
                a_ = p(X, TOP, zz); b_ = p(X, 0, zz)
                sv += "M%s %sL%s %s" % (f(a_[0]), f(a_[1]), f(b_[0]), f(b_[1]))
            d.path(sv, "none", "#000000", 2, 0.12)
            d.end()
            # contents
            if kk[i] == "shelves":
                mid = (z0 + z1) / 2
                for Ys in ((0.08, 0.6, 1.12, 1.64, 2.16) if z0 < 9 else (0.6, 1.12, 1.64, 2.16) if z0 < 12 else (0.6, 1.3)):
                    # shelf top surface (wall -> front edge) and the shadow it throws on the wall below
                    sa = p(X, Ys, z0 + 0.03); sb = p(X, Ys, z1 - 0.03)
                    fa = p(X - side * 0.4, Ys, z0 + 0.03); fb = p(X - side * 0.4, Ys, z1 - 0.03)
                    if Ys > 0.1:
                        ua = p(X, Ys - 0.16, z0 + 0.03); ub = p(X, Ys - 0.16, z1 - 0.03)
                        d.path(poly([sa, sb, ub, ua]), L.DEEP, op=0.3)
                        d.path(poly([sa, sb, fb, fa]), "#8a5a38" if Ys < 1.6 else "#4a2e1e", INK, max(1, 1.6 * 3 / mid))
                    stamp_row(d, CL, cam, X - side * 0.22, Ys, z0 + 0.06, z1 - 0.06, random.Random(i * 31 + int(Ys * 10) + side * 7))
                    if Ys > 0.1:
                        th = max(1.5, 0.035 * cam.F / mid)
                        d.path(poly([fa, fb, (fb[0], fb[1] + th * mid / z1), (fa[0], fa[1] + th * mid / z0)]), "#6a4229", INK, max(1, 1.6 * 3 / mid))
                        d.path("M%s %sL%s %s" % (f(fa[0]), f(fa[1]), f(fb[0]), f(fb[1])), "none", "#ffd08a", max(1, 2 * 3 / mid), 0.5 if side > 0 else 0.2)
            elif kk[i] == "frames":
                r3 = random.Random(300 + i + side)
                # damask-ish wallpaper motif
                pts = []
                for jy in range(2, 12):
                    for jz in range(int((z1 - z0) / 0.2)):
                        pts.append(p(X, jy * 0.2, z0 + 0.1 + jz * 0.2 + (jy % 2) * 0.1))
                dots(d, pts[::2], "#c9b08a", max(1.5, 7 * 3 / ((z0 + z1) / 2)), 0.12)
                for row in range(2):
                  z = z0 + 0.1 + row * 0.2
                  while z < z1 - 0.3:
                    w = r3.uniform(0.28, 0.55); h = w * 0.77
                    yb = (1.0 + r3.uniform(0, 0.12)) if row == 0 else (2.36 - h - r3.uniform(0, 0.1))
                    pid = r3.choice(PAINT)
                    # paintings are 120 x ~92 local units -> world w x (w * 0.77)
                    L.stamp_plane(d, pid, cam, X - side * 0.02, yb, z, z + w, upright=0)
                    z += w + r3.uniform(0.05, 0.2)
                # a low sideboard with stock under the pictures
                tb = [p(X - side * 0.3, 0.8, z0 + 0.1), p(X - side * 0.3, 0.8, z1 - 0.1), p(X - side * 0.3, 0.0, z1 - 0.1), p(X - side * 0.3, 0.0, z0 + 0.1)]
                d.path(poly(tb), "#5a3622", INK, max(1, 2.4 * 3 / z0))
                sv = ""
                for Yd in (0.55, 0.3):
                    a_ = p(X - side * 0.3, Yd, z0 + 0.15); b_ = p(X - side * 0.3, Yd, z1 - 0.15)
                    sv += "M%s %sL%s %s" % (f(a_[0]), f(a_[1]), f(b_[0]), f(b_[1]))
                d.path(sv, "none", INK, max(1, 2 * 3 / z0), 0.7)
                # it is a real piece of furniture: grain, drawer pulls, a worn lit top edge, cupboard doors
                tcl = d.clip(poly(tb))
                d.begin(clip=tcl)
                L.strokes(d, min(q[0] for q in tb), min(q[1] for q in tb), max(q[0] for q in tb), max(q[1] for q in tb),
                          "#2a160c", seed=40 + i, n=7, op=0.3, sw=(2, 4), ang=(-0.45, -0.2), length=(60, 160))
                nz = max(2, int((z1 - z0) / 0.7))
                kn = []
                sv = ""
                for j in range(nz + 1):
                    zz = z0 + 0.1 + (z1 - z0 - 0.2) * j / nz
                    a_ = p(X - side * 0.3, 0.8, zz); b_ = p(X - side * 0.3, 0.0, zz)
                    sv += "M%s %sL%s %s" % (f(a_[0]), f(a_[1]), f(b_[0]), f(b_[1]))
                    if j < nz:
                        zc = zz + (z1 - z0 - 0.2) / nz / 2
                        kn += [p(X - side * 0.3, 0.67, zc), p(X - side * 0.3, 0.42, zc)]
                d.path(sv, "none", INK, max(1, 2 * 3 / z0), 0.6)
                d.path(poly([tb[0], tb[1], p(X - side * 0.3, 0.72, z1 - 0.1), p(X - side * 0.3, 0.72, z0 + 0.1)]), "#ffcf8a", op=0.18)
                d.path(poly([p(X - side * 0.3, 0.2, z0 + 0.1), p(X - side * 0.3, 0.2, z1 - 0.1), tb[2], tb[3]]), L.DEEP, op=0.4)
                d.end()
                dots(d, kn, "#d8b060", max(3, 0.05 * cam.F / ((z0 + z1) / 2)))
                d.path("M%s %sL%s %s" % (f(tb[0][0]), f(tb[0][1]), f(tb[1][0]), f(tb[1][1])), "none", "#ffd08a", max(1.5, 3 * 3 / z0), 0.55)
                # two rows of stock on top (back row taller, slightly darker)
                stamp_row(d, CL, cam, X - side * 0.32, 0.8, z0 + 0.12, z1 - 0.12, random.Random(i + 77))
            elif kk[i] == "hung":
                # round 7: the nearest right booth is dressed with big mixed silhouettes in the portrait
                # language (no repeated bottle rows): a floor lamp, crates with a stoneware crock, a
                # patchwork quilt on a rod, a ladder-back chair hung on a peg, a gilt oval mirror
                import hero as H
                g_lamp = L.define_cluster(d, lambda: H.floor_lamp(d, 60, 0, 1.0, 1, "#c8784a"))
                g_crates = L.define_cluster(d, lambda: (H.crate(d, 0, 0, 130, 90, 1.0, 1, "#9a6e40", 3, "#efe4c8"),
                                                        H.crate(d, 12, -90, 108, 70, 1.0, 1, "#8a6038", 4),
                                                        H.crock(d, 64, -160, 0.85, 1)))
                g_quilt = L.define_cluster(d, lambda: H.quilt_on_rod(d, 0, -420, 0.8, 1, 5))
                g_chair = L.define_cluster(d, lambda: H.hung_chair(d, 55, -420, 1.0, 1, "#7a4a2a"))
                g_mirror = L.define_cluster(d, lambda: H.oval_mirror(d, 60, -290, 120, 180, 1.0, 1))
                L.stamp_plane(d, g_quilt, cam, X - side * 0.02, 0.0, 2.6, 3.4, upright=0)
                L.stamp_plane(d, g_chair, cam, X - side * 0.02, 0.0, 3.55, 4.15, upright=0)
                L.stamp_plane(d, g_mirror, cam, X - side * 0.02, 0.0, 4.15, 4.75, upright=0)
                L.stamp_plane(d, g_crates, cam, X - side * 0.25, 0.0, 2.7, 3.3, upright=0.9, sc=0.95)
                L.stamp_plane(d, g_lamp, cam, X - side * 0.25, 0.0, 2.05, 2.65, upright=0.9)
            elif kk[i] == "cabinet":
                # tall glass display cabinet with lit glass
                ca = [p(X - side * 0.05, 2.1, z0 + 0.2), p(X - side * 0.05, 2.1, z1 - 0.2), p(X - side * 0.05, 0.1, z1 - 0.2), p(X - side * 0.05, 0.1, z0 + 0.2)]
                d.path(poly(ca), "#4a2c1c", INK, 2)
                ci = [lerp2(ca[0], ca[2], 0.06, 0.03), lerp2(ca[1], ca[3], 0.06, 0.03), lerp2(ca[2], ca[0], 0.06, 0.03), lerp2(ca[3], ca[1], 0.06, 0.03)]
                d.path(poly(ci), "#e8d2a8" if side > 0 else "#7a6a5a", op=0.9)
                for Ys in (0.6, 1.1, 1.6):
                    stamp_row(d, CL, cam, X - side * 0.08, Ys, z0 + 0.3, z1 - 0.3, random.Random(i * 5 + int(Ys * 10)))
                    a = p(X - side * 0.05, Ys, z0 + 0.25); b = p(X - side * 0.05, Ys, z1 - 0.25)
                    d.path("M%s %sL%s %s" % (f(a[0]), f(a[1]), f(b[0]), f(b[1])), "none", "#fff4d8", 1.6, 0.8)
                d.path(poly(ci), "#ffffff", op=0.1)
                d.path(poly(ca), "none", INK, 2)
            # booth lighting: left faces sit in cool shadow, right faces catch the warm graze from the doors
            mid = (z0 + z1) / 2
            d.path(poly(face), "none", INK, max(1.2, 2.4 * 3 / mid))
            # top rail
            ra = p(X, TOP, z0); rb = p(X, TOP, z1)
            d.path("M%s %sL%s %s" % (f(ra[0]), f(ra[1]), f(rb[0]), f(rb[1])), "none", "#3a2418", max(2, 9 * 3 / mid))
            d.path("M%s %sL%s %s" % (f(ra[0]), f(ra[1] - 1), f(rb[0]), f(rb[1] - 1)), "none", "#ffd08a", max(1, 2.5 * 3 / mid), 0.55)
            # corner post at z0 with a hanging sign facing the camera
            pa = p(X, TOP + 0.08, z0); pb = p(X, 0, z0)
            pw = max(3, 0.09 * cam.F / z0)
            d.rect(pa[0] - pw / 2, pa[1], pw, pb[1] - pa[1], "#3a2418", INK, max(1, 2 * 3 / z0))
            if side > 0:
                d.path("M%s %sV%s" % (f(pa[0] - pw / 2 + 1.5), f(pa[1] + 2), f(pb[1] - 2)), "none", "#ffcf88", max(1, pw * 0.25), 0.6)
            if z0 > 2.5:
                sp = p(X - side * 0.4, TOP - 0.05, z0)
                sc = cam.F / z0
                hang_sign(d, sp[0], sp[1], 0.46 * sc, 0.24 * sc, [TEAL, OXBLOOD, NAVY, FOREST, PLUM, MUSTARD][(i + (side > 0) * 3) % 6], (i + side) % 4, rng, sw=max(1, 2.4 * 3 / z0))
            # contact shadow along the base
            fa = p(X, 0, z0); fb = p(X, 0, z1)
            d.path(poly([fa, fb, (fb[0] - side * 18 * 3 / z1, fb[1]), (fa[0] - side * 40 * 3 / z0, fa[1])]), L.DEEP, op=0.35)
    # side shadow masses over the booth contents: cool on the left, warm-to-dusk on the right
    L.side_shade(d, 0, 0, 560, 720, L.COOL, 0.5, True)
    L.side_shade(d, 760, 0, 1280, 720, "#3a2030", 0.3, False)
    # ---------------------------------------------------------------- haze over the far half
    L.haze(d, 0, 120, 1280, 470, "#ffdfa6", 0.38, cx, 300, 260)
    L.bloom(d, cx - 14, a0[1] - 44, 46, "#ffffff", 0.9, "#ffd27a", 0.4)
    # ---------------------------------------------------------------- aisle furniture (far -> near)
    def floor_obj(X, Z, draw, w_m=0.6, shadow_len=2.4):
        # long shadow toward the viewer (backlit)
        b = p(X, 0, Z)
        e0 = p(X - w_m / 2 + 0.05 * shadow_len, 0, Z - shadow_len)
        e1 = p(X + w_m / 2 + 0.07 * shadow_len, 0, Z - shadow_len)
        a0_ = p(X - w_m / 2, 0, Z); a1_ = p(X + w_m / 2, 0, Z)
        L.fade_poly(d, [a0_, a1_, e1, e0], L.DEEP, b, ((e0[0] + e1[0]) / 2, e0[1]), 0.5, 0.0)
        draw(b[0], b[1], cam.F / Z)
    # far right: coat stand with a coat; far left: dress form
    floor_obj(-1.2, 14.0, lambda x, y, sc: dress_form(d, x, y, sc * 0.0062, "#7a3a4a"), 0.5, 3.0)
    floor_obj(1.25, 13.0, lambda x, y, sc: coat_stand_mini(d, x, y, sc), 0.4, 3.0)
    floor_obj(-1.25, 10.2, lambda x, y, sc: floor_lamp(d, x, y, sc * 0.0052), 0.5, 2.6)
    floor_obj(1.2, 8.6, lambda x, y, sc: rocking_horse(d, x, y, sc * 0.0055, "#c9a070"), 0.9, 2.6)
    floor_obj(-1.2, 7.2, lambda x, y, sc: suitcase_stack(d, x, y, sc * 0.0055, random.Random(4)), 0.8, 2.4)
    floor_obj(1.15, 5.6, lambda x, y, sc: gilt_mirror(d, x, y, 0.55 * sc, 1.5 * sc, sc / 180), 0.6, 2.4)
    # ---------------------------------------------------------------- hanging things
    # bunting across the aisle at two booth lines
    for z in (6.9, 11.9):
        a = p(-XA, TOP + 0.15, z); b = p(XA, TOP + 0.15, z); m = p(0, TOP + 0.5, z)
        bunting(d, [a, (m[0], a[1] - 4), b], random.Random(int(z * 10)), size=3.0 / z * 1.6)
    # pendants down the aisle (lit tungsten)
    for z in (15.5, 10.5, 5.2):
        q = p(0, CEIL - 0.9, z)
        top_ = p(0, CEIL - 0.28, z)
        pendant2(d, q[0], q[1], q[1] - top_[1], 3.6 / z, BRASS)
    # chandelier for sale, mid aisle
    q = p(-0.2, 3.25, 8.0)
    chandelier2(d, q[0], q[1], 0.55)
    ptag(d, q[0] + 30, q[1] + 34, 14, 0.9)
    # ---------------------------------------------------------------- god rays from the clerestory + doors
    L.shaft(d, [p(-1.0, 1.6, ZB), p(1.0, 1.6, ZB)], [p(-0.9, 0.0, 3.0), p(2.2, 0.0, 3.0)], "#ffe2a0", 0.16)
    L.motes(d, 8, [p(-1.6, 3.0, 16), p(1.6, 3.0, 16), (1050, 560), (300, 560)], 24, "#fff3cf", 0.7)
    # ---------------------------------------------------------------- near foreground (dark, cropped)
    # near end-caps of the first booths (deep shadow, cropped): left carries a framed mirror
    for side in (-1, 1):
        X = XA * side
        cap = [p(X, TOP + 0.1, 1.2), p(X, TOP + 0.1, 2.0), p(X, 0, 2.0), p(X, 0, 1.2)]
        d.path(poly(cap), "#3a2619" if side < 0 else "#6a4630", INK, 3)
        ccl = d.clip(poly(cap))
        d.begin(clip=ccl)
        L.fade_poly(d, cap, L.DEEP, cap[1], cap[0], 0.25, 0.6)
        if side < 0:
            # round 7: ONE readable silhouette on the dark end-cap: a banjo wall clock catching the aisle
            # glow on its inner (right) edge, in the portrait language (heavy contour, cel shading)
            d.path("M60 380h64l10 150h-84Z", "#4a2a18", INK, 5)
            d.path("M92 380h32l10 150h-42Z", "#2a160e")
            d.path("M70 398h44l6 110h-56Z", "#c9a24a", INK, 2)
            d.path("M92 400v100", "none", "#6a4a20", 2)
            d.circle(92, 488, 12, "#e8c060", INK, 2.5)
            d.path("M128 384l8 144", "none", "#ffcf8a", 3, 0.6)
            d.circle(92, 300, 66, "#5a3420", INK, 6)
            d.path("M92 234a66 66 0 0 1 0 132Z", "#2e1a10")
            d.circle(92, 300, 50, "#efe2c4", INK, 2.5)
            d.path("M92 250a50 50 0 0 1 0 100Z", "#c8b48e")
            d.path("".join("M%s %sL%s %s" % (f(92 + 42 * math.cos(k * 0.5236)), f(300 + 42 * math.sin(k * 0.5236)), f(92 + 48 * math.cos(k * 0.5236)), f(300 + 48 * math.sin(k * 0.5236))) for k in range(12)), "none", INK, 2.4)
            d.path("M92 300L92 266M92 300l22 10", "none", INK, 3.4)
            d.circle(92, 300, 4, BRASS, INK, 1.4)
            d.path("M150 262a66 66 0 0 1 0 76", "none", "#ffcf8a", 4, 0.75)
            d.path("M60 252a52 52 0 0 1 30 -16", "none", "#fff0d0", 3, 0.35)
            d.path("M76 236l-8 -18h48l-8 18", "#5a3420", INK, 4)
            ptag(d, 140, 420, 12, 1.4, "#b8a888")
        d.end()
        d.path(poly(cap), "none", INK, 3)
    # right: an out-of-focus fern in a jardiniere on a plant stand, rim-lit
    K.fg_leaves(d, 1250, 760, 1.25, "#1e2616", seed=21, flip=-1, n=8, op=0.95)
    K.fg_leaves(d, 1310, 600, 0.9, "#26301c", seed=24, flip=-1, n=6, op=0.95)
    # ---------------------------------------------------------------- grade
    L.finish(d, 12, light=(cx, 250), r=820, wop=0.22, cop=0.42, vig=0.55, vcy=300, bottom=0.3, rings=((40, 0.45), (0, 0.55)))
    return d


def lerp2(a, b, tx, ty):
    return (a[0] + (b[0] - a[0]) * tx, a[1] + (b[1] - a[1]) * ty)


def coat_stand_mini(d, x, y, sc):
    s = sc * 0.0045
    coat_stand(d, x, y, s, "#5f7a8a")


# =====================================================================================
@scene
def booth():
    K.SUN = -1
    d = KDoc(1280, 720)
    # ---- far plane: the mall beyond our booth (ceiling, skylight glow, neighbour booths, soft & warm)
    d.rect(0, 0, 1280, 720, d.lingrad([(0, "#5a4030"), (1, "#3a281c")]))
    d.path("M0 0H1280V30H0Z", "#4a3426")
    L.bloom(d, 1120, -20, 260, "#fff2cc", 0.8, "#ffc870", 0.5)
    # ---- side partitions in perspective (Rosalind's wallpaper on the left, neighbour's panelling on the right)
    LP = [(0, -10), (240, 40), (240, 570), (0, 700)]
    RP = [(1280, -10), (1040, 40), (1040, 570), (1280, 700)]
    d.path(poly(LP), "#7f9474")
    d.begin(clip=d.clip(poly(LP)))
    d.begin(transform="matrix(1 0.2 0 1 0 0)")
    K.damask(d, 0, -60, 240, 760, "#e8f0dc", pitch=40, op=0.35)
    d.end()
    d.path("".join("M%d 0V720" % x for x in range(20, 240, 30)), "none", "#7a9070", 5, 0.4)
    d.path(poly([(0, 520), (240, 470), (240, 570), (0, 700)]), "#6a4a30")
    d.path(poly(LP), d.lingrad([(0, L.COOL, 0.55), (1, L.COOL, 0.2)], 0, 0, 1, 0))
    d.end()
    d.path(poly(LP), "none", INK, 4)
    d.path(poly(RP), "#c89a72")
    d.begin(clip=d.clip(poly(RP)))
    d.path("".join("M%d 0V720" % x for x in range(1050, 1280, 26)), "none", "#a87a52", 6, 0.6)
    d.path(poly(RP), d.lingrad([(0, L.COOL, 0.2), (1, L.COOL, 0.55)], 0, 0, 1, 0))
    d.end()
    d.path(poly(RP), "none", INK, 4)
    # ---- back wall + pegboard (the hanging area)
    d.rect(240, 40, 800, 530, "#e6d2ac", INK, 4)
    K.board(d, 256, 50, 768, 504, "#b08a60", seed=3, bevel=False, stroke=INK)
    K.dot_grid(d, 274, 70, 740, 470, 22, "#4a3020", 4.5, 0.6)
    # pegboard lighting: three warm spot pools from the track lights, falling off to the corners
    d.rect(256, 50, 768, 504, d.radgrad([(0.3, L.DEEP, 0.05), (1, L.DEEP, 0.5)], 640, 280, 560))
    for x in (400, 640, 880):
        L.scallop(d, x, 50, 150, 420, "#ffd88a", 0.5, L.HOT, 0.35)
    # round 8: the pegboard has a history - sun-faded "ghosts" where things hung for years (a frame, a
    # clock, a skillet, a saw), water and hand marks, a few pencilled prices and spare pegs. All faint, so
    # stock placed on the slots reads first.
    gh = random.Random(8)
    ghosts = ("M312 140h78v70h-78Z", "M468 186a30 30 0 1 0 .1 0Z", "M590 146h44v66h-44Z", "M726 132q30 -8 52 12l40 60l-14 10l-44 -50q-28 4 -34 -32Z",
              "M846 148h96v58h-96Z", "M324 304h120v84h-120Z", "M560 316l70 0l-6 80h-58Z", "M760 300a38 38 0 1 0 .1 0Z", "M872 312h82v70h-82Z",
              "M360 452h70v-16h40v16h40v30h-150Z", "M700 446h110v36h-110Z")
    d.path("".join(ghosts), "#f2dcb0", op=0.11)
    d.path("".join(ghosts), "none", "#5a3a22", 2, 0.12)
    for _ in range(9):
        x, y = gh.uniform(290, 990), gh.uniform(90, 540)
        L.ellipse_glow(d, x, y, gh.uniform(20, 46), gh.uniform(10, 26), "#6a4022", 0.16)
    d.path("".join("M%d %dl6 0l-2 8" % (gh.uniform(300, 980), gh.uniform(140, 540)) for _ in range(14)), "none", "#d8d0c0", 2.6, 0.75)
    d.path("M300 236q8 -6 14 0t14 0M960 392q8 -6 14 0t14 0M612 540q8 -6 14 0t14 0", "none", "#5a3a22", 1.6, 0.5)
    # wooden posts framing the booth
    for x in (240, 1024):
        K.board(d, x - 14, 40, 30, 532, "#7a4c30", seed=x, vertical=True)
    # peg hooks (README: x 360/480/620/760/900 at y~116)
    hk = "".join("M%d 116h14c6 0 8 10 2 12" % x for x in (360, 480, 620, 760, 900))
    d.path(hk, "none", INK, 5)
    d.path(hk, "none", "#d8d4c8", 2.5)
    # postcards & snapshots tucked along the pegboard border (outside the slots)
    for (x, y, a, c, k) in ((268, 66, -8, "#f4ead7", 0), (998, 70, 6, "#e8c8b0", 1), (264, 470, 5, "#f4ead7", 2), (992, 452, -6, "#dce8e0", 0)):
        d.begin(transform="rotate(%d %d %d)" % (a, x, y))
        d.rect(x - 16, y, 34, 26, c, INK, 1.6)
        if k == 0:
            d.path("M%d %dl10 -10l8 6l10 -8v12h-28Z" % (x - 13, y + 22), "#8fa58a")
        elif k == 1:
            d.circle(x, y + 12, 7, "#c46a5a")
        else:
            d.path("M%d %dq8 -10 16 0" % (x - 8, y + 16), "none", DELFT, 2)
        d.end()
    # ---- shelves (top surfaces y 262 / 418, x 286..994) — kept clear for items
    for y in (262, 418):
        d.rect(300, y + 18, 708, 12, SH, op=0.22)
        for bxx in (330, 640, 950):
            d.path("M%d %dh18v6l-14 30h-4Z" % (bxx, y + 18), BRASS, INK, 2.2)
        K.board(d, 286, y, 708, 18, "#9a6a46", seed=y)
        d.path("M288 %dH992" % (y + 1.5), "none", K.RIM, 2.5, 0.7)
    # ---- header beam with the painted magpie sign + bunting + string lights
    K.board(d, 220, 6, 840, 42, "#5e3b26", seed=5)
    d.rect(520, 2, 240, 50, "#2f4a4e", INK, 3, rx=8)
    d.rect(528, 9, 224, 36, "none", BRASS, 2, rx=6)
    magpie(d, 640, 28, 0.55, NIGHT, PAPER)
    d.path("M560 28q20 -10 30 0t30 0M690 28q20 -10 30 0t30 0", "none", BRASS, 2)
    bc = [ROSE, MUSTARD, TEAL, "#8fa58a", PLUM]
    flags = {}
    for i in range(20):
        x = 262 + i * 38
        yy = 50 + 14 * (1 - ((x - 640) / 400.0) ** 2)
        flags[bc[i % 5]] = flags.get(bc[i % 5], "") + "M%d %dl22 0l-11 22Z" % (x - 11, yy)
    d.path("M250 50Q640 78 1030 50", "none", INK, 1.6)
    for c, p_ in flags.items():
        d.path(p_, c, INK, 1.6)
    s_ = "M240 64"
    bulbs = []
    for i in range(11):
        s_ += "Q%d 92 %d 64" % (276 + i * 73, 313 + i * 73)
        bulbs.append((276 + i * 73, 80))
    d.path(s_, "none", INK, 1.8)
    for (x, y) in bulbs:
        K.glow(d, x, y, 22, "#ffe6a0", 0.55)
    dots(d, bulbs, INK, 12)
    dots(d, bulbs, "#fff2c0", 8)
    # ---- skylight light raking across from the upper right
    L.shaft(d, [(1060, 0), (1250, 0)], [(420, 720), (760, 720)], "#ffe6a8", 0.2)
    # ---- left partition: Rosalind's corner (oval portrait, sconce, pressed-flower frame, little shelf)
    d.begin(transform="matrix(1 0.21 0 1 0 0)")
    d.ellipse(110, 250, 40, 52, BRASS, INK, 3)
    d.ellipse(110, 250, 31, 43, "#4a5a48", INK, 1.6)
    d.path("M84 290q26 -40 52 0Z", "#6b4a6e")
    d.ellipse(110, 244, 12, 15, "#e8c0a0")
    d.path("M96 246q0 -22 14 -24q16 0 16 24q-4 -10 -16 -12q-10 2 -14 12Z", "#dedad3")
    d.rect(60, 330, 70, 84, "#f0e6d0", INK, 2.5)
    d.rect(66, 336, 58, 72, "none", "#8a6a48", 1.6)
    d.path("M95 400V350M95 370l-12 -10M95 380l12 -12", "none", "#5a7a4a", 2)
    dots(d, [(83, 358), (107, 366), (95, 346)], ROSE, 7)
    d.path("M150 120v24", "none", INK, 3)
    d.path("M134 144h32l-6 30h-20Z", "#f4ead7", INK, 2.5)
    K.glow(d, 150, 160, 70, GLOW, 0.5)
    d.end()
    # round 8: more of Rosalind's corner - a wall clock, a little hanging shelf of teacups, a hook with a
    # spare tote and a keepsake ribbon, a framed snapshot strip
    d.begin(transform="matrix(1 0.21 0 1 0 0)")
    d.circle(58, 112, 26, "#6a4028", INK, 3)
    d.circle(58, 112, 20, "#f2e8d0", INK, 1.6)
    d.path("M58 112v-13M58 112l9 5", "none", INK, 2.2)
    d.path("M30 452h110", "none", INK, 9)
    d.path("M30 452h110", "none", "#8a5a3a", 5)
    d.path("M44 452l8 18M126 452l-8 18", "none", INK, 3)
    for (x, c) in ((48, "#e8eef0"), (78, ROSE), (106, "#8fa58a")):
        d.path("M%d 448l3 -14h18l3 14Z" % (x - 12), c, INK, 1.6)
        d.path("M%d 438q8 0 6 6" % (x + 10), "none", INK, 1.4)
    d.path("M190 130v170", "none", INK, 2)
    for i in range(3):
        d.rect(178, 300 + i * 34, 26, 30, "#f4ead7", INK, 1.6)
        d.rect(182, 304 + i * 34, 18, 18, ("#8a6a58", "#6a7a8a", "#a88a6a")[i])
    d.path("M150 360v20", "none", INK, 3)
    d.path("M130 380q20 -12 40 0l-4 70h-32Z", "#c8a878", INK, 2.5)
    d.path("M138 384q12 -24 24 0", "none", INK, 2.4)
    d.path("M160 392l14 40l-8 -2l-4 10", "none", ROSE, 4)
    d.end()
    # the neighbour's side of the partition: a run of wall plates, a hung banjo and a pennant
    d.begin(transform="matrix(1 -0.21 0 1 0 218.4)")
    for (x, y, r_, c) in ((1066, 250, 20, "#e8eef0"), (1066, 300, 16, "#d8e4ec"), (1066, 344, 18, "#f2e8d0"), (1104, 290, 14, "#e8eef0")):
        d.circle(x, y, r_, c, INK, 2)
        d.circle(x, y, r_ * 0.6, "none", DELFT, 1.6)
    d.path("M1060 390l60 10l-60 16Z", MUSTARD, INK, 2)
    d.path("M1060 384v40", "none", INK, 3)
    d.end()
    # ---- floor + rug
    K.plank_floor(d, 570, 720, 640, cols=("#8a5a3a", "#946240", "#7e5034"), seed=24, k=0.75, bw=110)
    K.rug(d, [(250, 650), (1030, 650), (1110, 720), (170, 720)], "#7a3a32", MUSTARD, NAVY, seed=4)
    # ---- display table (top surface y 600, front edge 618) — top kept clear
    K.cast_floor(d, 640, 700, 900, 60, op=0.3, rise=0.12)
    d.path(poly([(196, 586), (1084, 586), (1110, 618), (170, 618)]), "#b07c52", INK, 3)
    K.grain_lines(d, 210, 589, 860, 26, "#8a5a3b", 9, n=3, op=0.35)
    d.path("M200 589H1080", "none", K.RIM, 2.5, 0.8)
    d.rect(170, 618, 940, 82, "#8a5a3b", INK, 3)
    K.grain_lines(d, 174, 622, 932, 74, "#6a4229", 10, n=6, op=0.3)
    for x in (360, 920):
        d.rect(x - 70, 634, 140, 48, "#7a4c30", INK, 2.5)
        d.path("M%d %dh136" % (x - 68, 637), "none", K.RIM, 1.6, 0.5)
        d.path("M%d 656q14 8 28 0" % (x - 14), "none", INK, 5)
        d.path("M%d 656q14 8 28 0" % (x - 14), "none", BRASS, 3)
    # lace runner hanging over the front edge, with a scalloped hem
    d.path("M540 618H740V676" + "".join("q-10 12 -20 0" for _ in range(10)) + "Z", "#f4f0e4", INK, 2.5)
    dots(d, [(550 + i * 20, 664) for i in range(10)], "#c8bca0", 5)
    d.path("M548 630h184", "none", "#c8bca0", 2, 0.8)
    d.rect(170, 618, 940, 82, d.lingrad([(0, SH, 0.0), (1, SH, 0.35)]))
    # ---- right side: coat stand with Rosalind's cardigan + umbrella, side table with tea + guest book
    coat_stand(d, 1180, 690, 1.0, "#8fa58a")
    d.path("M1238 690l-6 -150c0 -14 18 -14 18 0l-4 150Z", ROSE, INK, 2.5)
    d.path("M1239 540c0 -12 -14 -12 -14 -2", "none", INK, 3)
    # hanging birdcage (empty) in the upper right corner, outside every slot
    d.path("M1100 50V96", "none", INK, 2)
    K.birdcage(d, 1100, 200, 0.95)
    # ---- left: big fern in a pot + basket of rolled maps
    K.cast_floor(d, 100, 680, 90, 60, op=0.25, rise=0.1)
    K.lathe(d, 100, 680, 1.6, [(18, 0), (20, 3), (24, 34), (27, 36), (27, 42)], "#b86a3a", gloss=False)
    fr = ""
    for a in range(-70, 80, 14):
        x2 = 100 + 110 * math.sin(math.radians(a)); y2 = 610 - 110 * math.cos(math.radians(a)) + abs(a) * 0.6
        fr += "M100 612Q%s %s %s %s" % (f(100 + 40 * math.sin(math.radians(a))), f(540), f(x2), f(y2))
    d.path(fr, "none", INK, 9)
    d.path(fr, "none", "#6f8a5c", 5.5)
    d.path(fr, "none", "#9ab88a", 1.5, 0.7)
    # ---- foreground: soft out-of-focus fern fronds bottom-left corner
    K.fg_leaves(d, -20, 760, 0.9, "#2a3420", seed=5, flip=1, n=6)
    # ---- track-light cans on the header beam (the source of the scallops)
    d.path("M300 47H980", "none", "#1e1612", 5)
    for x in (400, 640, 880):
        d.path("M%d 47v6" % x, "none", INK, 4)
        d.path("M%d 52l22 0l4 14l-30 0Z" % (x - 11), "#2a2420", INK, 2)
        d.path("M%d 66h26" % (x - 13), "none", "#fff6d8", 3)
        L.bloom(d, x, 68, 22, "#fffbe8", 0.9, "#ffd88a", 0.4)
    # sunlight lands on Rosalind's portrait (skewed with the partition)
    d.begin(transform="matrix(1 0.21 0 1 0 0)")
    L.window_patches(d, [(70, 160), (200, 190), (170, 350), (40, 320)], 2, 2, (70, 160), (170, 350), "#ffb84a", 0.42, 0.13, 0.3)
    d.end()
    # ---- sun through the skylight: a slanting window patch across the right partition and the floor
    L.window_patches(d, [(1080, 300), (1200, 250), (1210, 520), (1090, 560)], 2, 2, (1150, 270), (1150, 560), "#ffc46a", 0.32, 0.1, 0.2)
    # dust in the skylight shaft
    L.motes(d, 17, [(1060, 0), (1250, 0), (760, 720), (420, 720)], 24, "#fff2c8", 0.8)
    # ---- grade: the booth is the lit stage, the partitions and floor fall into shadow
    L.side_shade(d, 0, 0, 300, 720, L.COOL, 0.35, True)
    L.side_shade(d, 1000, 0, 1280, 720, L.COOL, 0.3, False)
    L.finish(d, 13, light=(640, 260), r=760, wop=0.14, cop=0.38, vig=0.5, vcy=320, bottom=0.28)
    return d




# =====================================================================================
@scene
def storage_unit():
    """Inside a freshly opened unit at golden hour. The sun comes in low from behind-left of the viewer:
    the left wall stays in cool shadow, the right wall and the lower back wall catch hot orange light
    under the hard shadow line of the half-raised door. The floor stage (README rect) is clean concrete
    with only the soft sun patch on it; leftovers live on the walls and at the outer floor corners."""
    K.SUN = 1
    d = KDoc(1280, 720)
    bx0, by0, bx1, by1 = 300, 140, 980, 470
    rng = random.Random(5)
    # ---- back wall
    K.corrugated(d, bx0, by0, bx1 - bx0, by1 - by0, "#8f8a80", pitch=17, op=0.55)
    d.rect(bx0, by0, bx1 - bx0, by1 - by0, d.lingrad([(0, "#1a1420", 0.55), (1, "#1a1420", 0.25)]))
    # rusty kick plate + grime where wall meets floor (no pasted-on hazard band)
    d.rect(bx0, by1 - 22, bx1 - bx0, 22, "#5a3a2a", op=0.55)
    L.strokes(d, bx0, by1 - 30, bx1, by1 - 2, "#3a1e10", seed=31, n=30, op=0.3, sw=(2, 5), ang=(-1.7, -1.4), length=(8, 26))
    d.rect(bx0, by1 - 60, bx1 - bx0, 60, d.lingrad([(0, "#1a1210", 0), (1, "#1a1210", 0.45)]))
    # rust bloom + drips, a stencilled unit number plate (blank), old tape scars
    d.path("M372 190c2 40 -2 80 2 120M376 196c1 20 -1 40 1 60M880 160c-2 60 2 110 -1 170M884 170c1 30 -1 50 1 80M700 150c1 30 -1 50 1 70",
           "none", "#7a3a1a", 3, 0.45)
    d.path("M430 300h70M436 318h50M780 250l60 6", "none", "#c8b894", 8, 0.25)
    d.rect(600, 158, 80, 30, "#d8cfb8", INK, 2, rx=3)
    d.rect(606, 164, 68, 18, "none", "#8a8070", 1.4, rx=2)
    # ---- side walls (corrugated, perspective)
    for side in (-1, 1):
        if side < 0:
            quad = [(bx0, by0), (bx0, by1), (0, 720), (0, 98)]
            cols = ["#8a867c", "#6e6a62", "#7c786e"]
        else:
            quad = [(bx1, by0), (bx1, by1), (1280, 720), (1280, 98)]
            cols = ["#a8a092", "#8a8478", "#9a9386"]
        persp_strips(d, quad, 44, cols, power=1.6)
        d.path(poly([quad[1], (quad[1][0], quad[1][1] - 26), (quad[2][0], quad[2][1] - 70), quad[2]]), "#4a3022", op=0.55)
        d.path(poly(quad), "none", INK, 4)
    L.mark(d, "walls")
    # ---- ceiling deck + joists
    ceil = [(0, 0), (1280, 0), (1280, 98), (bx1, by0), (bx0, by0), (0, 98)]
    d.path(poly(ceil), "#4a443e")
    s = ""
    for t in (0.0, 0.25, 0.5, 0.75, 1.0):
        s += "M%d %dL%d %d" % (1280 * t, 60, bx0 + (bx1 - bx0) * t, by0)
    d.path(s, "none", "#2e2a26", 10)
    d.path(s, "none", "#6a625a", 3, 0.6)
    d.path(poly(ceil), "none", INK, 4)
    # bare bulb (on, but the sun wins) + conduit
    d.path("M640 %dV196M%d %dH600" % (by0, bx0, by0 + 6), "none", INK, 2.5)
    d.path("M632 196h16v8h-16Z", "#6a6258", INK, 1.6)
    d.circle(640, 214, 10, "#fff6d0", INK, 2)
    L.bloom(d, 640, 214, 40, "#ffffff", 0.85, "#ffe0a0", 0.35)
    # leftovers hung on the back wall (above the item stage): an enamel sign, a dart board, a coat on a nail
    d.rect(330, 176, 118, 62, "#2f5a6a", INK, 3, rx=6)
    d.rect(338, 184, 102, 46, "none", "#e8dcc0", 2, rx=4)
    d.path("M350 214q20 -16 38 0t40 0", "none", "#e8dcc0", 4)
    d.path("M368 230l10 6M420 182l8 -4", "none", "#5a2a14", 6, 0.7)
    d.circle(820, 214, 30, "#2a2420", INK, 3)
    d.circle(820, 214, 20, "#c4b490", INK, 1.5)
    d.circle(820, 214, 9, "#8a2a20", INK, 1.5)
    d.path("M820 184V244M790 214H850", "none", "#1a1410", 1.5, 0.6)
    d.path("M902 170c-14 10 -20 40 -16 120c10 6 34 6 44 0c4 -60 0 -100 -14 -120Z", "#5a4a3a", INK, 3)
    d.path("M900 176l8 18l8 -18", "none", "#3a2e24", 3)
    # cobwebs in the back corners
    d.path("M300 140l60 0M300 140l0 50M300 140l46 40M314 140c4 10 4 16 -14 18M330 140c6 18 -2 30 -30 30M346 140c6 26 -4 44 -46 44",
           "none", "#e8e0d0", 1.4, 0.6)
    d.path("M980 140l-60 0M980 140l0 50M980 140l-46 40M966 140c-4 10 -4 16 14 18M950 140c-6 18 2 30 30 30", "none", "#e8e0d0", 1.4, 0.6)
    # ---- leftovers on the walls: hooks with a coiled hose, a bicycle wheel, an old enamel sign, a ladder
    # left wall (in shadow)
    d.path("M120 250l50 8", "none", INK, 5)
    d.ellipse(150, 300, 44, 50, "none", INK, 9)
    d.ellipse(150, 300, 44, 50, "none", "#3f5a45", 6)
    d.ellipse(146, 306, 32, 38, "none", INK, 7)
    d.ellipse(146, 306, 32, 38, "none", "#4f6a52", 4)
    d.circle(230, 240, 46, "none", INK, 6)
    d.circle(230, 240, 46, "none", "#3a3a3a", 3)
    d.path("".join("M230 240l%d %d" % (44 * math.cos(a), 44 * math.sin(a)) for a in [i * 0.52 for i in range(12)]), "none", "#9a9a94", 1.2)
    d.circle(230, 240, 6, "#7a7a74", INK, 2)
    # shelf bracket high on the left wall with jars and a paint can
    d.path("M40 168L250 196", "none", INK, 9)
    d.path("M40 168L250 196", "none", "#6a5040", 5)
    for (x, c, h) in ((70, "#c9a24a", 30), (110, "#8fa58a", 24), (150, "#b84a3a", 34), (200, "#d8cfb8", 22)):
        yb = 168 + (x - 40) * 0.133
        d.path("M%d %dv%dh%dv%dZ" % (x - 12, yb, -h, 24, h), c, INK, 2)
        d.path("M%d %dh24" % (x - 12, yb - h + 4), "none", INK, 2)
    # right wall (sunlit): a leaning wooden step ladder + a hanging tarp
    tarp = "M1150 214L1250 202L1250 452Q1226 470 1206 452Q1186 474 1166 446Q1150 420 1150 214Z"
    d.path(tarp, "#3f5a6a", INK, 3)
    d.path("M1170 222q8 100 -2 214M1200 218q10 120 4 230M1228 214q-6 120 2 236", "none", "#24343e", 4, 0.5)
    d.path("M1160 222q6 100 0 200", "none", "#8ab0c0", 2, 0.5)
    d.path("M1140 216L1260 200", "none", INK, 6)
    d.path("M1140 216L1260 200", "none", "#8a8a84", 3)
    lad = "M1084 560L1100 250M1150 600L1150 270"
    d.path(lad, "none", INK, 12)
    d.path(lad, "none", "#a07850", 7)
    d.path("".join("M%d %dL%d %d" % (1084 + 16 * t, 560 - 310 * t, 1150, 600 - 330 * t) for t in (0.15, 0.35, 0.55, 0.75, 0.92)), "none", INK, 7)
    d.path("".join("M%d %dL%d %d" % (1084 + 16 * t, 560 - 310 * t, 1150, 600 - 330 * t) for t in (0.15, 0.35, 0.55, 0.75, 0.92)), "none", "#b88a5a", 4)
    # ---- floor: sealed concrete
    fl = [(0, 720), (bx0, by1), (bx1, by1), (1280, 720)]
    d.path(poly(fl), d.lingrad([(0, "#3a3436"), (0.5, "#443c3a"), (1, "#3a3230")], user=(0, by1, 0, 720)))
    L.mark(d, "floor")
    # oil stains, drag marks, a ghost rectangle where a crate stood for years
    for (x, y, rx, ry) in ((520, 600, 70, 16), (820, 650, 50, 12), (700, 520, 40, 8), (380, 690, 60, 12)):
        d.ellipse(x, y, rx, ry, "#1e1814", op=0.25)
        d.ellipse(x + 8, y - 2, rx * 0.5, ry * 0.5, "#1e1814", op=0.2)
    d.path("M600 500L560 700M640 500L612 700", "none", "#2a2420", 6, 0.12)
    d.path("M760 540h150l30 60h-170Z", "none", "#2a2420", 4, 0.18)
    L.strokes(d, 60, 480, 1220, 715, "#a89a86", seed=9, n=22, op=0.08, sw=(10, 20), ang=(-0.05, 0.05), length=(120, 300))
    s = "M640 %dL640 720M%d %dL%d %d" % (by1, (bx0 + 640) / 2, by1, 320, 720)
    s += "M%d %dL%d %d" % ((bx1 + 640) / 2, by1, 960, 720)
    s += "M%d %dH%dM%d %dH%d" % (bx0 - 70, 528, bx1 + 70, bx0 - 180, 610, bx1 + 180)
    d.path(s, "none", "#3e3832", 2.2, 0.55)
    d.path(sm([(bx0 - 20, by1 + 14), (bx0 + 120, by1 + 8), (bx0 + 300, by1 + 18), (bx1 - 200, by1 + 10), (bx1 + 20, by1 + 16),
               (bx1 + 40, by1 + 28), (bx0 - 40, by1 + 28)]), "#1a1410", op=0.35)
    dots(d, [(rng.uniform(60, 1220), rng.uniform(480, 715)) for _ in range(60)], "#3a3430", 2.2, 0.4)
    # leftovers at the outer floor corners (outside x 220..1060): flattened box + tape roll, paint tin
    d.path("M1070 600l120 -10l90 40l-130 14Z", "#b8905e", INK, 3)
    d.path("M1110 596l100 32", "none", "#7a5a3a", 2)
    d.ellipse(1236, 680, 22, 10, "#d9c49a", INK, 2.5)
    d.ellipse(1236, 680, 10, 4, "#8a7a5a", INK, 1.5)
    d.path("M150 640l24 -30h40l-4 50h-50Z", "#8a8a84", INK, 2.5)
    d.ellipse(194, 610, 20, 6, "#a8a8a0", INK, 2)
    d.path("M160 628l50 4", "none", "#c46a5a", 8, 0.8)
    # left corner: a stack of old tyres and a broken chair; right: more flattened boxes + a rolled rug
    for i in range(3):
        y = 560 - i * 30
        d.ellipse(110, y, 70, 22, "#24201e", INK, 3)
        d.ellipse(110, y - 4, 34, 9, "#0e0c0a")
        d.path("M48 %dq62 14 124 0" % (y + 4), "none", "#4a4440", 3, 0.6)
    d.path("M174 640l-8 -90M204 650l2 -80M160 580l56 4M166 560l46 -30", "none", INK, 9)
    d.path("M174 640l-8 -90M204 650l2 -80M160 580l56 4M166 560l46 -30", "none", "#7a5236", 5)
    # left: a stack of taped cartons against the left wall, a push broom leaning on them
    for (x, y, w, h, c) in ((22, 470, 120, 70, "#9a7650"), (34, 404, 100, 66, "#a8845a"), (52, 350, 78, 54, "#8e6c48")):
        d.path(poly([(x, y + h), (x + w, y + h - 6), (x + w, y - 6), (x, y)]), c, INK, 3)
        d.path(poly([(x, y), (x + w, y - 6), (x + w - 14, y - 18), (x - 10, y - 12)]), shade(c, 0.2), INK, 2.5)
        d.path("M%d %dl%d %d" % (x + w * 0.45, y - 1, 0, h - 2), "none", "#c8b088", 6, 0.7)
        d.path("M%d %dh%d" % (x + 12, y + h * 0.55, w * 0.3), "none", "#3a2a1a", 2, 0.5)
    d.path("M214 452L170 650", "none", INK, 7)
    d.path("M214 452L170 650", "none", "#b88a5a", 4)
    d.path("M140 650h70l-4 14h-62Z", "#6a4a2a", INK, 2.5)
    d.path("".join("M%d 664v8" % x for x in range(148, 206, 6)), "none", "#2a1e14", 2)
    # right: paint tins, a crate of jars and a mop bucket by the right wall
    for (x, y, c) in ((1092, 690, "#7a8a8a"), (1130, 702, "#b8584a"), (1112, 660, "#c9a24a")):
        d.path("M%d %dv-30h36v30Z" % (x, y), c, INK, 2.5)
        d.ellipse(x + 18, y - 30, 18, 5, shade(c, 0.25), INK, 2)
        d.path("M%d %dq18 -18 36 0" % (x, y - 30), "none", "#3a3430", 1.6)
    d.path(poly([(1166, 640), (1240, 632), (1244, 690), (1170, 700)]), "#8a6a44", INK, 3)
    d.path("M1170 662l72 -8M1170 682l74 -8", "none", "#5a4028", 2)
    for x in (1182, 1202, 1222):
        d.path("M%d 640v-16h12v16" % x, "#c8d8c8", INK, 1.6)
    d.path("M1180 470l36 150h26l-30 -150Z", "#6a2a2a", INK, 3)
    d.path("M1188 500l30 -6M1196 540l30 -6M1204 580l30 -6", "none", "#c9a24a", 3, 0.7)
    d.ellipse(1194, 470, 12, 5, "#8a3a32", INK, 2)
    # ======== LIGHT (round 7: built into the surfaces, drawn UNDER everything that stands on them) ========
    # Low sun from behind-left of the viewer pours through the open door: a long bright trapezoid runs across
    # the FLOOR from under the item stage to the back wall, climbs the back wall only up to the shadow line of
    # the door lip, and floods the right wall; the left jamb's shadow keeps the left wall + left floor cool.
    VPX, VPY = 820, 300                       # where the sun's floor-direction converges (on the horizon)

    def toward(x0, y0, y):
        t = (y0 - y) / (y0 - VPY)
        return (x0 + (VPX - x0) * t, y)
    jl = toward(130, 720, by1)                # left jamb shadow edge meets the back wall base
    lipy = 392                                # door-lip shadow edge on the back wall (high on the right)

    def floor_light():
        flp = [(130, 720), jl, (bx1, by1), (1280, 640), (1280, 720)]
        d.path(poly(flp), d.lingrad([(0, "#a8683a"), (0.45, "#d8904a"), (1, "#ffc46a")], user=(0, 720, 0, by1)))
        # hot core of the patch, a soft penumbra on the jamb edge (cool side) and a warm bounce beyond it
        d.path(poly([(260, 720), toward(260, 720, by1 + 30), (bx1 - 30, by1 + 30), (1180, 680), (1180, 720)]),
               d.lingrad([(0, "#ffd890", 0.1), (1, "#ffe6a8", 0.55)], user=(0, 720, 0, by1)))
        L.fade_poly(d, [(130, 720), jl, (jl[0] + 26, by1), (190, 720)], "#5a3020", (130, 600), (190, 600), 0.45, 0.0)
        L.fade_poly(d, [(0, 720), (bx0, by1), jl, (130, 720)], "#c8783a", (130, 620), (0, 620), 0.16, 0.0)
        # concrete texture catching the light: trowel swirls + saw joints read brighter/darker inside the patch
        L.strokes(d, 260, 490, 1180, 715, "#fff0c8", seed=19, n=18, op=0.12, sw=(8, 16), ang=(-0.05, 0.05), length=(80, 220))
        # dolly / hand-truck tracks: two pairs of faint wheel lines curving in from the door to the back
        tr = ""
        for (xa, xb, bend) in ((430, 560, -40), (468, 596, -40), (860, 760, 30), (896, 792, 30)):
            tr += "M%d 720Q%d %d %d %d" % (xa, (xa + xb) / 2 + bend, 600, xb, by1 + 6)
        d.path(tr, "none", "#5a3418", 3, 0.22)
        d.path(tr, "none", "#ffe4a8", 1.2, 0.25)
        # dust drifted against the wall bases (paler, soft), and scuffs where things were dragged
        for (pts, op) in (([(bx0 - 10, by1 + 2), (bx0 + 200, by1 + 6), (bx0 + 420, by1 + 4), (bx0 + 380, by1 + 16), (bx0 + 60, by1 + 18), (bx0 - 40, by1 + 22)], 0.35),
                          ([(bx1 - 260, by1 + 3), (bx1 + 10, by1 + 2), (bx1 + 60, by1 + 40), (bx1 - 60, by1 + 22), (bx1 - 240, by1 + 14)], 0.4),
                          ([(1000, 520), (1120, 600), (1200, 660), (1160, 666), (1060, 600), (980, 540)], 0.3)):
            d.path(sm(pts), "#e8c898", op=op)
        sc = random.Random(23)
        scuff = ""
        for _ in range(26):
            x, y = sc.uniform(280, 1040), sc.uniform(500, 700)
            ln = sc.uniform(14, 46) * (0.6 + (y - 480) / 400)
            scuff += "M%d %dq%d %d %d %d" % (x, y, ln / 2, sc.uniform(-5, 5), ln, sc.uniform(-3, 3))
        d.path(scuff, "none", "#6a3c1c", 2.2, 0.3)
        # the front of the floor sits under the dialogue box: muted, cooler, darker
        d.rect(0, 600, 1280, 120, d.lingrad([(0, "#3a2030", 0), (1, "#3a2030", 0.5)]))
    L.under(d, "floor", floor_light)

    def wall_light():
        # back wall: light from its base up to the door-lip shadow. The lip edge is a soft, slightly irregular
        # line (feathered over three bands); the door handle and the bottom-bar bolts notch it; inside the lit
        # part the corrugation shows as vertical stripes of hot light and warm shade.
        wr = random.Random(41)
        x0 = jl[0] + 6
        edge = []
        x = x0
        while x <= bx1 + 1:
            y = lipy - (x - jl[0]) * 0.03 + wr.uniform(-1.5, 1.5)
            if 702 <= x <= 722:          # handle shadow hangs below the lip
                y += 14
            edge.append((x, y))
            x += 46 if not (650 <= x <= 760) else 10
        edge[-1] = (bx1, edge[-1][1])

        def lit_path(dy):
            e = sm([(ex, ey + dy) for ex, ey in edge], closed=False)
            return "M%s %sL%s %sL%s" % (f(jl[0]), f(by1), f(x0), f(edge[0][1] + 30 + dy), e[1:]) + "L%d %dZ" % (bx1, by1)
        # penumbra: three feathered bands, the outermost faintest
        for dy, op in ((-9, 0.18), (-4, 0.3), (0, 0.55)):
            d.path(lit_path(dy), d.lingrad([(0, "#ffd890", op), (0.75, "#ffb04a", op * 0.9), (1, "#ff9a3a", op * 0.5)],
                                                user=(0, by1, 0, lipy)))
        # light falls off as it climbs: strongest at the base
        d.path(lit_path(0), d.lingrad([(0, "#fff0c0", 0.45), (1, "#fff0c0", 0)], user=(0, by1, 0, lipy - 10)))
        cid = d.clip(lit_path(-3))
        d.begin(clip=cid)
        sx = bx0
        hi = lo = ""
        while sx < bx1:
            hi += "M%s %sV%d" % (f(sx + 17 * 0.25 + 1), f(lipy - 30), by1)
            lo += "M%s %sV%d" % (f(sx + 17 * 0.72), f(lipy - 30), by1)
            sx += 17
        d.path(hi, "none", "#fff4d0", 4.5, 0.4)
        d.path(lo, "none", "#9a4a1a", 4.5, 0.3)
        d.end()
        # scattered dust specks + a few rust runs catching the light
        d.path("M612 %dv30M846 %dv22M486 %dv26" % (lipy + 14, lipy + 10, lipy + 22), "none", "#8a3a14", 2.4, 0.45)
        # right wall: flooded, strongest near the door; the lip shadow is a band along its top
        rw = [(bx1, lipy - 18), (bx1, by1), (1280, 720), (1280, 236)]
        d.path(poly(rw), d.lingrad([(0, "#ffb85a", 0.8), (1, "#ffcf80", 0.55)], user=(bx1, 0, 1280, 0)))
        d.path("".join("M%d %dL%d %d" % (bx1 + k * 7, lipy - 18 - k * 3.4, bx1 + k * 7, by1 + k * 5.6) for k in range(2, 42, 3)),
               "none", "#fff0c8", 2, 0.3)
        # ladder + tarp shadows on the sunlit right wall (thrown to the right / back)
        d.path("M1104 520L1126 260M1170 560L1182 290", "none", "#6a2a10", 10, 0.35)
        d.path(poly([(1180, 220), (1262, 212), (1262, 470), (1186, 470)]), "#6a2a10", op=0.25)
    L.under(d, "walls", wall_light)
    # left wall + ceiling in the cool shadow of the jamb and roof (dark framing shapes)
    lw = [(bx0, by0), (bx0, by1), (0, 720), (0, 98)]
    L.fade_poly(d, lw, "#140e1a", (0, 400), (bx0, 300), 0.72, 0.45)
    # back wall above the lip line stays in the roof's shadow, so the lit base is the brightest shape
    L.fade_poly(d, [(bx0, by0), (bx1, by0), (bx1, lipy - 24), (jl[0] + 40, lipy - 4), (bx0, lipy + 40)], "#140e1a", (0, by0), (0, lipy), 0.55, 0.15)
    # the floor nearest us darkens (calm lower third under the dialogue box)
    d.rect(0, 560, 1280, 160, d.lingrad([(0, "#1a0e08", 0), (1, "#1a0e08", 0.45)]))
    # cast shadows of the corner leftovers, thrown toward the back-right
    d.path("M40 590L300 540L330 560L180 610Z", "#2a140c", op=0.35)
    d.path("M1150 650l60 -40l70 4v40Z", "#5a2a10", op=0.35)
    # dust lit inside the sun volume only
    L.motes(d, 77, [(140, 690), jl, (bx1, lipy), (1240, 300)], 80, "#fff2c8", 0.85)
# ======== FOREGROUND: the rolled-up door, rails, handle ========
    d.rect(0, 0, 1280, 70, "#9a4a3c")
    d.path("".join("M0 %dH1280" % y for y in range(8, 70, 12)), "none", "#6a2a20", 4, 0.8)
    d.path("".join("M0 %dH1280" % y for y in range(12, 70, 12)), "none", "#e0846a", 2, 0.5)
    d.rect(0, 0, 1280, 70, d.lingrad([(0, "#1a0e0a", 0.6), (1, "#1a0e0a", 0.1)]))
    d.rect(0, 62, 1280, 14, "#4a443e", INK, 3)
    d.path("M0 66H1280", "none", "#ffcf88", 2, 0.6)
    d.rect(0, 76, 1280, 40, d.lingrad([(0, L.DEEP, 0.55), (1, L.DEEP, 0)]))
    for x in (380, 900):
        d.path("M%d 76v22h40v-22" % x, "none", INK, 9)
        d.path("M%d 76v22h40v-22" % x, "none", "#9aa0a2", 5)
    d.path("M636 76h8v16h-8Z", "#c9a24a", INK, 2)
    for x, w in ((0, 34), (1246, 34)):
        d.rect(x, 0, w, 720, "#2e2a26")
        d.rect(x + (w - 10 if x == 0 else 0), 0, 10, 720, "#6a645c" if x == 0 else "#ffb050", op=None if x == 0 else 0.7)
        d.path("M%d 0V720" % (x + (w if x == 0 else 0)), "none", INK, 3)
        dots(d, [(x + 17, y) for y in range(40, 720, 90)], "#14100c", 6)
    L.finish(d, 101, light=(760, 560), r=900, wop=0.1, cop=0.35, vig=0.45, vcx=700, vcy=500, bottom=0.12, dark=0.3)
    return d


# =====================================================================================
@scene
def storage_facility():
    K.SUN = -1
    d = KDoc(1280, 720)
    HZ = 374
    # ---- sky + far plane
    d.rect(0, 0, 1280, HZ + 10, d.lingrad([(0, "#6a4a6a"), (0.3, "#b8687a"), (0.62, "#ec9a6a"), (0.85, "#fcc880"), (1, "#ffe6aa")]))
    L.bloom(d, 1120, 300, 300, "#fff6d8", 0.95, "#ffb860", 0.55)
    d.circle(1120, 300, 34, "#fffbea")
    # long painted cloud bands, dark violet bellies with hot orange undersides toward the sun
    rr = random.Random(3)
    for (cx, cy, w, h) in ((260, 70, 520, 34), (720, 40, 420, 26), (980, 150, 360, 22), (480, 170, 300, 18), (120, 210, 260, 16), (860, 230, 240, 12)):
        body = "M%d %dq%d %d %d %dq%d %d %d %dq%d %d %d %dz" % (cx - w / 2, cy, w * 0.2, -h * 1.4, w * 0.5, -h * 0.9, w * 0.25, -h * 0.4, w * 0.5, h * 0.4, -w * 0.5, h * 0.9, -w, h * 0.5)
        d.path(body, "#8a5a78", op=0.75)
        d.path("M%d %dq%d %d %d %d" % (cx - w / 2 + 10, cy + 4, w * 0.5, h * 0.6, w - 20, -h * 0.35), "none", "#ffc078", 4, 0.85)
        d.path("M%d %dq%d %d %d %d" % (cx - w / 2 + 40, cy - 2, w * 0.45, h * 0.4, w - 80, -h * 0.5), "none", "#ffe8b0", 2, 0.7)
    # distant ridge + town + water tower (atmospheric fade)
    hills(d, 352, "#e0ae94", 26, 8, 190, bottom=HZ + 20)
    hills(d, 366, "#cf9c84", 18, 9, 120, bottom=HZ + 20)
    d.path("M1180 %dv-74M1210 %dv-74M1176 300h40" % (HZ, HZ), "none", "#b88a78", 4)
    d.path("M1170 300q25 -30 50 0v-16q-25 -24 -50 0Z", "#b88a78")
    # tree line beyond the fence (two value layers, clustered canopies)
    r = random.Random(12)
    for layer, (col, y0, sc) in enumerate((("#b49a80", HZ + 4, 0.8), ("#8e8a6a", HZ + 14, 1.0))):
        s = ""
        x = 640
        while x < 1300:
            w = r.uniform(40, 80) * sc; h = r.uniform(50, 90) * sc
            s += "M%d %dc%d %d %d %d %d 0c%d %d %d %d %d 0Z" % (x, y0, -4, -h * 0.9, w * 0.5, -h * 1.2, w * 0.55, w * 0.3, -h * 0.9, w * 0.55, -h * 0.4, w * 0.45)
            x += w * 0.85
        d.path(s, col)
        if layer:
            d.path(s, "none", "#fff0c0", 2, 0.35)
    # power line poles
    d.path("M760 %dV230M1060 %dV214M746 240h28M1046 224h28" % (HZ + 10, HZ + 10), "none", "#6a5a50", 4)
    d.path("M600 262Q680 270 760 240Q910 262 1060 224Q1180 250 1300 230", "none", "#5a4a40", 1.5, 0.7)
    # chain-link fence across the back
    FY0, FY1 = 300, HZ + 46
    fx0 = 700
    cl = ""
    for x in range(fx0, 1290, 12):
        cl += "M%d %dl50 %dM%d %dl-50 %d" % (x, FY0, FY1 - FY0, x + 50, FY0, FY1 - FY0)
    cid = d.clip("M%d %dH1280V%dH%dZ" % (fx0, FY0, FY1, fx0))
    d.begin(clip=cid)
    d.path(cl, "none", "#6a6460", 1.3, 0.5)
    d.end()
    d.path("M%d %dH1280M%d %dH1280" % (fx0, FY0, fx0, FY1 - 6), "none", "#5a5450", 4)
    d.path("".join("M%d %dc6 -8 12 -8 18 0" % (x, FY0 - 2) for x in range(fx0, 1280, 18)), "none", "#6a6460", 1.6, 0.7)
    for x in range(fx0, 1290, 110):
        d.rect(x - 4, FY0 - 12, 8, FY1 - FY0 + 14, "#7a7470", INK, 2)
        d.path("M%d %dV%d" % (x + 2, FY0 - 10, FY1), "none", K.RIM, 2, 0.6)
    L.haze(d, 0, 0, 1280, HZ + 40, "#ffd8a0", 0.55, 1120, 320, 520)
    L.bloom(d, 1120, 318, 90, "#fffbea", 0.9, "#ffd890", 0.4)
    d.circle(1120, 318, 26, "#fffdf0", op=0.85)
    # ---- ground: asphalt lot with patches, cracks, painted lines, weeds
    g = d.lingrad([(0, "#c8a088"), (0.3, "#8a7266"), (1, "#3e3236")], user=(0, HZ, 0, 720))
    d.rect(0, HZ, 1280, 720 - HZ, g)
    d.path("M0 %dH1280" % HZ, "none", INK, 2, 0.6)
    d.path(sm([(700, 520), (840, 506), (980, 530), (920, 560), (760, 556)]), "#7e6c5e", op=0.6)
    d.path(sm([(80, 640), (260, 620), (420, 650), (300, 690), (120, 680)]), "#7a685a", op=0.5)
    cr = "M560 700l30 -40l-6 -20l24 -30M1000 640l40 -24l30 6l40 -30M200 560l40 -10l14 -20M860 470l26 -10l20 4"
    d.path(cr, "none", "#3a2e26", 2.2, 0.6)
    d.path("M1140 720L860 420M1280 640L1010 420", "none", "#f0e2b8", 7, 0.55)
    tufts = "".join("M%d %dl-4 -12M%d %dl2 -14M%d %dl6 -10" % (x, y, x + 3, y, x + 6, y) for x, y in ((612, 640), (1060, 616), (254, 542), (930, 470)))
    d.path(tufts, "none", "#6a7a4a", 2.4)
    L.ellipse_glow(d, 1080, HZ + 30, 420, 140, "#ffc070", 0.5)
    # puddle reflecting the sky
    d.path(sm([(860, 640), (960, 628), (1060, 640), (1000, 656), (900, 656)]), "#f0c49a", op=0.75)
    d.path("M890 642h60M980 648h40", "none", "#fff2d0", 2, 0.8)
    # ---- the row of units (perspective facade receding toward VP)
    VX, VY = 988, 374
    def fy(x, y0):
        return y0 + (VY - y0) * x / VX
    top0, bot0 = 110, 610
    d.path(poly([(0, fy(0, top0) - 30), (720, fy(720, top0) - 18), (720, fy(720, bot0)), (0, bot0)]), "#d8c6aa", INK, 3)
    # roof fascia
    d.path(poly([(0, top0 - 34), (730, fy(730, top0 - 34)), (730, fy(730, top0)), (0, top0)]), "#9e4c3f", INK, 3)
    d.path(poly([(0, top0 - 34), (730, fy(730, top0 - 34)), (730, fy(730, top0 - 26)), (0, top0 - 22)]), "#c06a58")
    xs = [0, 196, 352, 470, 556, 622, 672, 712]
    cols = ["#b8584a", TEAL, "#c9a24a", "#b8584a", "#3f7f74", "#c9a24a", "#b8584a"]
    OPEN = 1
    for i in range(len(xs) - 1):
        xa, xb = xs[i] + 18 * (1 - xs[i] / 800), xs[i + 1] - 6
        ya0, yb0 = fy(xa, top0 + 34), fy(xb, top0 + 34)
        ya1, yb1 = fy(xa, bot0), fy(xb, bot0)
        q = [(xa, ya0), (xb, yb0), (xb, yb1), (xa, ya1)]
        if i == OPEN:
            d.path(poly(q), "#24180f", INK, 3)
            # glimpse of contents in the dark: rolled rug, lamp, bike wheel, boxes, chair
            gx, gy = xa, ya1
            d.path(poly([(gx + 10, gy - 4), (gx + 70, gy - 6), (gx + 70, gy - 60), (gx + 10, gy - 58)]), "#6a4a32", INK, 2)
            d.path(poly([(gx + 20, gy - 58), (gx + 64, gy - 60), (gx + 60, gy - 96), (gx + 24, gy - 94)]), "#8a6a44", INK, 2)
            d.circle(gx + 118, gy - 40, 34, "none", "#8a8a8a", 3)
            d.path("M%d %dl0 -68M%d %dl34 0" % (gx + 118, gy - 6, gx + 84, gy - 40), "none", "#8a8a8a", 1.5)
            d.path("M%d %dl10 -90l40 0l10 90" % (gx + 76, gy - 120), "#c98a6a", INK, 2)
            d.path(poly([(gx + 82, gy - 210), (gx + 128, gy - 210), (gx + 138, gy - 176), (gx + 72, gy - 176)]), "#d9b88a", INK, 2)
            d.path("M%d %dv-50" % (gx + 104, gy - 120), "none", INK, 3)
            d.path("M%d %dl70 -30" % (gx + 20, gy - 110), "none", "#a05a4a", 14)
            d.path(poly(q), d.lingrad([(0, "#24180f", 0.0), (1, "#24180f", 0.55)], user=(0, ya0, 0, ya1)))
            # rolled-up door bundle at the top
            d.path(poly([(xa, ya0), (xb, yb0), (xb, yb0 + 30), (xa, ya0 + 34)]), cols[i], INK, 3)
            d.path("M%d %dL%d %dM%d %dL%d %d" % (xa, ya0 + 12, xb, yb0 + 10, xa, ya0 + 24, xb, yb0 + 21), "none", INK, 1.5, 0.4)
            # the sun reaches in: warm wedge on the floor of the open unit
            d.path(poly([(xa + 60, ya1), (xb, yb1), (xb - 30, yb1 - 20), (xa + 90, ya1 - 24)]), "#ffd890", op=0.35)
            continue
        c = cols[i]
        n = max(8, int((ya1 - ya0) / 11))
        paths = ["", ""]
        for k in range(n):
            t0 = k / n; t1 = (k + 0.5) / n
            paths[0] += poly([(xa, ya0 + (ya1 - ya0) * t0), (xb, yb0 + (yb1 - yb0) * t0), (xb, yb0 + (yb1 - yb0) * t1), (xa, ya0 + (ya1 - ya0) * t1)])
        d.path(poly(q), c)
        d.path(paths[0], shade(c, 0.18), op=0.8)
        # dents, rust at the bottom, handle + padlock hasp
        d.path(poly([(xa, ya1 - 18), (xb, yb1 - 14), (xb, yb1), (xa, ya1)]), "#7a3a24", op=0.35)
        mx = (xa + xb) / 2; my = (ya1 + yb1) / 2
        hsz = max(4, (xb - xa) / 14)
        d.rect(mx - hsz * 1.5, my - hsz * 3.2, hsz * 3, hsz * 1.1, "#9aa0a2", INK, 1.5)
        d.path("M%s %sa%s %s 0 0 1 %s 0" % (f(mx - hsz * 0.6), f(my - hsz * 1.6), f(hsz * 0.6), f(hsz * 0.6), f(hsz * 1.2)), "none", INK, 1.6)
        d.rect(mx - hsz * 0.8, my - hsz * 1.6, hsz * 1.6, hsz * 1.4, BRASS, INK, 1.2)
        d.path(poly(q), "none", INK, 3)
        # unit number plate (blank enamel)
        pw = (xb - xa) * 0.22
        d.rect(mx - pw / 2, (ya0 + yb0) / 2 - 22 * (1 - xa / 1000), pw, 10 * (1 - xa / 1000), CREAM, INK, 1.4)
    # pilasters between units with lit edges (sun is behind/right so faces are in shade)
    for xx in xs[1:-1]:
        d.path("M%d %dL%d %d" % (xx, fy(xx, top0 + 30), xx, fy(xx, bot0)), "none", "#b8a688", 6)
    d.path(poly([(0, fy(0, top0) - 30), (720, fy(720, top0) - 18), (720, fy(720, bot0)), (0, bot0)]),
           d.lingrad([(0, SH, 0.3), (1, SH, 0.05)], 0, 0, 1, 0))
    # the facade is in shadow (sun behind, to the right): cool it down, keep a hot rim on the far corner
    d.path(poly([(0, fy(0, top0) - 30), (720, fy(720, top0) - 18), (720, fy(720, bot0)), (0, bot0)]),
           d.lingrad([(0, L.COOL, 0.45), (1, L.COOL, 0.15)], 0, 0, 1, 0))
    d.path(poly([(0, top0 - 34), (730, fy(730, top0 - 34)), (730, fy(730, top0 - 26)), (0, top0 - 22)]), "#ffb870", op=0.6)
    d.path("M720 %dV%d" % (fy(720, top0) - 18, fy(720, bot0)), "none", "#ffd890", 5, 0.9)
    # concrete apron + building's long shadow cast left/forward onto the lot
    d.path(poly([(0, bot0), (720, fy(720, bot0)), (740, fy(720, bot0) + 6), (0, bot0 + 22)]), "#b8a690", INK, 2)
    # ---- Gus's podium: lectern on a pallet, bell, bullhorn, clipboard
    L.fade_poly(d, [(350, 588), (480, 588), (300, 720), (120, 720)], L.DEEP, (420, 588), (220, 720), 0.45, 0.1)
    d.path(poly([(340, 588), (488, 588), (500, 568), (352, 568)]), "#b99060", INK, 2.5)
    d.path("M348 578H492", "none", "#8a6440", 4)
    K.box3(d, 372, 470, 84, 98, 18, "#8a5a3b", seed=7, side=1)
    d.path(poly([(360, 470), (468, 470), (476, 446), (352, 446)]), "#9a6a44", INK, 2.5)
    d.path("M362 452H466", "none", K.RIM, 2.4, 0.8)
    d.rect(392, 490, 44, 52, "#6a4229", INK, 2)
    d.path("M398 496h32v40h-32Z", "none", BRASS, 1.6)
    d.path("M380 446c0 -16 24 -16 24 0Z", BRASS, INK, 2)
    d.path("M392 430v-4", "none", INK, 3)
    d.path(poly([(424, 446), (468, 438), (480, 422), (430, 432)]), "#e8e2d0", INK, 2)
    d.path(poly([(426, 442), (438, 422), (476, 416), (470, 436)]), "#c9a24a", INK, 2)
    # bullhorn leaning on the pallet
    d.path(poly([(488, 566), (520, 548), (536, 586), (494, 584)]), "#e8e2da", INK, 2.4)
    d.ellipse(528, 568, 9, 20, "#f4efe6", INK, 2.4, rot=-25)
    d.path("M496 576l-10 4", "none", INK, 5)
    # ---- the crowd of bidders (midground, varied, recognisable silhouettes)
    crowd = [
        # x, y, s, kwargs
        (620, 520, 0.86, dict(coat="#6f8fb0", hem=-60, legs="#4a4038", skin="#e8b896", hair="#c9c2b8", style="bald", hat="flat", hat_col="#7a6a5a", prop="cane", facing=-1)),
        (705, 512, 0.82, dict(coat="#8a5a8a", hem=-74, legs="#2f3a4a", skin="#7b4b32", hair="#21150f", style="curly", prop="coffee", facing=-1)),
        (780, 528, 0.9, dict(coat="#c39a68", hem=-36, sw=19, hw=28, legs="#2a2430", skin="#f0c7a7", hair="#4a2418", style="bun", prop="bag", facing=-1, collar="#2a3443", shoes="#7a2a24")),
        (872, 522, 0.98, dict(coat="#d1a84c", hem=-80, sw=22, legs="#3a4a5a", skin="#8d5b3e", hair="#21150f", style="short", hat="cap", hat_col=TEAL, prop="phone", facing=-1)),
        (958, 530, 1.04, dict(coat="#7a4a3a", hem=-72, sw=27, hw=30, legs="#4a5a6a", skin="#e2b48e", hair="#6e4a2a", style="short", hat="cap", hat_col="#4f8a4b", facing=-1, arm_col="#a04a3a")),
        (1040, 516, 0.84, dict(coat="#5a7a6a", hem=-66, legs="#3a3030", skin="#c88c63", hair="#2b1e18", style="pony", hat="beanie", hat_col="#c46a5a", facing=-1)),
        (1130, 530, 0.92, dict(coat="#4a5a7a", hem=-76, sw=21, legs="#5a4a3a", skin="#f0c7a7", hair="#8e3a24", style="short", facing=-1, prop="coffee")),
    ]
    for x, y, sc, kw in crowd:
        # backlit: long shadows run toward the viewer and to the left
        L.fade_poly(d, [(x - 16 * sc, y), (x + 18 * sc, y), (x - 160 * sc, y + 170 * sc), (x - 220 * sc, y + 160 * sc)], L.DEEP, (x, y), (x - 190 * sc, y + 165 * sc), 0.5, 0.05)
    # round 7: the crowd stands between us and the sun, so their fronts are a value darker (contre-jour),
    # saturated rather than hazed, and the sun carves a hot rim down their sun-side edges
    BACK = "#3a1e2a"
    for x, y, sc, kw in sorted(crowd, key=lambda c: c[1]):
        kw2 = {k: (mix(v, BACK, 0.38) if isinstance(v, str) and v.startswith("#") else v) for k, v in kw.items()}
        person(d, x, y, sc, **kw2)
    # rope line in front of the crowd
    for x in (580, 760, 940, 1120):
        L.fade_poly(d, [(x - 5, 600), (x + 5, 600), (x - 70, 670), (x - 84, 664)], L.DEEP, (x, 600), (x - 78, 668), 0.45, 0.05)
        d.path(poly([(x - 14, 600), (x + 14, 600), (x + 10, 592), (x - 10, 592)]), BRASS, INK, 2)
        d.rect(x - 4, 532, 8, 62, "#c9a24a", INK, 2)
        d.circle(x, 530, 7, BRASS, INK, 2)
        d.path("M%d 528a6 6 0 0 1 4 6" % (x + 2), "none", "#fff4d0", 2, 0.8)
    # rim light on the crowd's sun side + a warm haze veil in front of them (backlit)
    for x, y, sc, kw in crowd:
        d.path("M%d %dq%d %d %d %d" % (x + 20 * sc, y - 180 * sc, 6 * sc, 60 * sc, 2 * sc, 116 * sc), "none", "#ffe2a0", 2.6, 0.75)
    rope = "M580 540Q670 572 760 540Q850 572 940 540Q1030 572 1120 540"
    d.path(rope, "none", INK, 8)
    d.path(rope, "none", "#8e2f3a", 5)
    d.path(rope, "none", "#c85a5a", 1.5, 0.7)
    # ---- foreground: tailgate of Gus's pickup cropped bottom-right, traffic cone + weeds bottom-left
    d.path(sm([(1080, 720, 'c'), (1096, 660), (1120, 640, 'c'), (1280, 630, 'c'), (1280, 720, 'c')]), "#2a5a5e", INK, 4)
    d.path("M1120 650H1280M1110 676H1280", "none", "#1e4447", 5, 0.8)
    d.path("M1124 644H1280", "none", K.RIM, 3, 0.7)
    d.rect(1140, 690, 60, 16, "#c9a24a", INK, 2.5, rx=3)
    d.rect(1220, 660, 40, 14, "#b84a3a", INK, 2, rx=3)
    d.path(poly([(60, 720), (140, 720), (112, 590), (92, 590)]), "#e0773a", INK, 4)
    d.path(poly([(78, 660), (124, 660), (119, 636), (84, 636)]), "#f4ead7")
    d.path(poly([(40, 720), (160, 720), (160, 706), (40, 706)]), "#c85a2a", INK, 3)
    d.path("M98 596L76 712", "none", K.RIM, 3, 0.4)
    d.path("M0 720c10 -40 20 -60 14 -90M20 720c4 -30 20 -50 30 -60M180 720c-4 -20 6 -40 16 -46M200 720c0 -20 -10 -34 -20 -40", "none", "#4a5a30", 5, 0.9)
    # foreground in shadow: the lot near the viewer, the pickup and the cone go dark
    d.rect(0, 560, 1280, 160, d.lingrad([(0, L.DEEP, 0), (1, L.DEEP, 0.45)]))
    L.motes(d, 31, [(700, 200), (1280, 200), (1280, 560), (700, 560)], 40, "#fff2c8", 0.7)
    L.finish(d, 91, light=(1120, 300), r=1000, wop=0.2, cop=0.35, vig=0.5, vcx=760, vcy=330, bottom=0.18)
    return d




# =====================================================================================
@scene
def thrift_store():
    K.SUN = 1
    d = KDoc(1280, 720)
    C = Cam(660, 320, 520)
    FY, CY, XL, XR, ZB = -1.6, 1.8, -4.2, 4.0, 8.0
    rr = random.Random(77)
    # ---- shell: drop ceiling with fluorescent panels, pegboard back wall, painted side walls
    C.quad(d, [(XL, CY, 1), (XR, CY, 1), (XR, CY, ZB), (XL, CY, ZB)], "#b8ac98", None)
    grid = ""
    for k in range(9):
        x = XL + (XR - XL) * k / 8
        grid += "M%d %dL%d %d" % (C.p(x, CY, 1.2) + C.p(x, CY, ZB))
    for z in (1.4, 2.0, 2.8, 4.0, 5.6):
        grid += "M%d %dL%d %d" % (C.p(XL, CY, z) + C.p(XR, CY, z))
    d.path(grid, "none", "#b8b0a0", 2)
    for z in (2.0, 4.0):
        for x in (-2.1, 1.05):
            q = [(x, CY, z), (x + 1.0, CY, z), (x + 1.0, CY, z + 0.8 * z / 2), (x, CY, z + 0.8 * z / 2)]
            C.quad(d, q, "#fffbe8", "#b8b0a0", 2)
    C.quad(d, [(XL, CY, ZB), (XR, CY, ZB), (XR, FY, ZB), (XL, FY, ZB)], "#c4925c", None)
    a = C.p(XL, CY, ZB); b = C.p(XR, FY, ZB)
    K.dot_grid(d, a[0] + 6, a[1] + 6, b[0] - a[0] - 6, b[1] - a[1] - 8, 11, "#a07848", 2.4, 0.7)
    C.quad(d, [(XL, CY, 0.6), (XL, CY, ZB), (XL, FY, ZB), (XL, FY, 0.6)], "#6f908a", None)
    C.quad(d, [(XR, CY, 0.6), (XR, CY, ZB), (XR, FY, ZB), (XR, FY, 0.6)], "#c4a058", None)
    # the far half of the shop is warmer and hazier; ceiling and right wall fall into shade
    C.quad(d, [(XL, CY, 1), (XR, CY, 1), (XR, CY, ZB), (XL, CY, ZB)], d.lingrad([(0, L.DEEP, 0.45), (1, L.DEEP, 0.0)], user=(0, 0, 0, C.p(0, CY, ZB)[1])), None)
    C.quad(d, [(XR, CY, 0.6), (XR, CY, ZB), (XR, FY, ZB), (XR, FY, 0.6)], d.lingrad([(0, L.COOL, 0.55), (1, L.COOL, 0.15)], user=(1280, 0, C.p(XR, 0, ZB)[0], 0)), None)
    # bunting across the back
    bpts = [C.p(XL + i * (XR - XL) / 16, 1.45 - 0.12 * ((i % 2)), ZB - 0.1) for i in range(17)]
    d.path(poly(bpts, False), "none", INK, 1.6)
    flags = {}
    for i in range(16):
        p0, p1 = bpts[i], bpts[i + 1]
        c = [ROSE, MUSTARD, TEAL, "#8fa58a", PLUM][i % 5]
        flags[c] = flags.get(c, "") + poly([p0, p1, ((p0[0] + p1[0]) / 2, max(p0[1], p1[1]) + 16)])
    for c, pth in flags.items():
        d.path(pth, c, INK, 1.4)
    # pegboard hangers: guitar, frying pans, handbags, tennis racket, framed print
    hx = lambda x: C.p(x, 1.0, ZB)
    g = hx(-3.3)
    d.path(sm([(g[0], g[1] - 10), (g[0] + 5, g[1] + 40), (g[0] - 18, g[1] + 70), (g[0] - 10, g[1] + 104), (g[0] + 22, g[1] + 108), (g[0] + 26, g[1] + 72), (g[0] + 8, g[1] + 44), (g[0] + 12, g[1] - 10)]), "#c07a3a", INK, 2.4)
    d.circle(g[0] + 4, g[1] + 78, 7, "#3a2418")
    d.path("M%d %dV%d" % (g[0] + 6, g[1] - 50, g[1] + 100), "none", "#5e3b26", 5)
    K.painting(d, hx(-1.6)[0], hx(-1.6)[1] - 10, 70, 52, "sea", "plain", seed=3)
    K.painting(d, hx(1.2)[0], hx(1.2)[1] - 16, 52, 66, "flower", "gilt", seed=4)
    # ---- left wall: big shop windows w/ decals (light source)
    for z0 in (2.6, 4.6, 6.4):
        q = [(XL, 1.2, z0), (XL, 1.2, z0 + 1.3), (XL, -0.6, z0 + 1.3), (XL, -0.6, z0)]
        C.quad(d, q, "#fde6b0", None)
        cid = d.clip(C.poly(q))
        d.begin(clip=cid)
        a = C.p(XL, 1.2, z0); b = C.p(XL, -0.6, z0 + 1.3)
        d.rect(0, 0, 640, 720, d.lingrad([(0, "#ffd89a"), (1, "#fffaf0")]))
        d.path("M%d 400q40 -60 90 -30q30 -70 90 -40q20 -40 70 -10V460H%dZ" % (a[0] - 60, a[0] - 60), "#a8b088", op=0.7)
        d.path("M%d 460V330h60v-24h50v154Z" % (a[0] - 10), "#d8a088", op=0.7)
        d.end()
        zm = z0 + 0.65
        d.path("M%d %dL%d %dM%d %dL%d %d" % (C.p(XL, 1.2, zm) + C.p(XL, -0.6, zm) + C.p(XL, 0.35, z0) + C.p(XL, 0.35, z0 + 1.3)), "none", "#f4ead7", 6)
        d.path(C.poly(q), "none", "#f4ead7", 10)
        d.path(C.poly(q), "none", INK, 2.5)
        st = C.p(XL, 0.9, z0 + 0.5)
        d.path("M%d %dl4 10h11l-9 7l3 11l-9 -7l-9 7l3 -11l-9 -7h11Z" % (st[0], st[1] - 14), "#f4ead7", op=0.8)

    # ---- floor: speckled linoleum tiles
    C.quad(d, [(XL, FY, 0.6), (XR, FY, 0.6), (XR, FY, ZB), (XL, FY, ZB)], "#d8cdb4", None)
    tl = ""
    T = 0.7
    z = 0.6; row = 0
    while z < ZB:
        x = XL; col = row
        while x < XR:
            if col % 3 == 0:
                tl += C.poly([(x, FY, z), (x + T, FY, z), (x + T, FY, z + T), (x, FY, z + T)])
            x += T; col += 1
        z += T; row += 1
    d.path(tl, "#b8c0a8")
    lines = ""
    for k in range(13):
        x = XL + k * T
        lines += "M%d %dL%d %d" % (C.p(x, FY, 0.6) + C.p(x, FY, ZB))
    z = 0.6
    while z < ZB:
        lines += "M%d %dL%d %d" % (C.p(XL, FY, z) + C.p(XR, FY, z)); z += T
    d.path(lines, "none", "#a89c84", 1.4, 0.8)
    dots(d, [(rr.uniform(0, 1280), rr.uniform(470, 720)) for _ in range(50)], "#8a7a64", 2.4, 0.5)
    C.quad(d, [(XL, FY, 0.6), (XR, FY, 0.6), (XR, FY, ZB), (XL, FY, ZB)], d.lingrad([(0, SH, 0.2), (0.5, SH, 0), (1, "#fff0d0", 0.15)]), None)
    # ---- the low sun through the shop windows: bright pane patches thrown across the tiles
    def sunfloor(Y, z):
        t = (Y - FY) / 0.62
        return C.p(XL + t, FY, z - 0.28 * t)
    for z0 in (2.6, 4.6, 6.4):
        q = [sunfloor(1.2, z0 + 1.3), sunfloor(1.2, z0), sunfloor(-0.6, z0), sunfloor(-0.6, z0 + 1.3)]
        L.window_patches(d, [q[1], q[0], q[3], q[2]], 2, 2, q[2], q[0], "#ffb850", 0.62, 0.1, 0.4)
        src_ = [C.p(XL, 1.2, z0), C.p(XL, 1.2, z0 + 1.3)]
        L.shaft(d, [src_[0], src_[1]], [q[1], q[0]], "#ffe6a8", 0.12)
        L.shaft(d, [C.p(XL, -0.6, z0), C.p(XL, -0.6, z0 + 1.3)], [q[2], q[3]], "#ffe6a8", 0.1)
    # ---- right wall shelving run (affine-mapped) full of smalls
    d.begin(transform=wall_tf(C, XR, 1.2, FY, 3.6, ZB - 0.1, 600, 300))
    d.rect(0, 0, 600, 300, "#6a4a3a", INK, 4)
    rr2 = random.Random(5)
    for k in range(2):
        sy = 140 + k * 148
        d.rect(6, sy - 134, 588, 134, "#4a3428")
        d.rect(6, sy - 134, 588, 20, SH, op=0.4)
        if k == 0:
            K.dress_shelf(d, 10, 590, sy, 1.4, rr2, kinds=["gramophone", "lamp", "birdcage", "radio", "globe", "hatbox", "plant"], books=0.2, gap=(6, 16), shadow=False)
        else:
            K.dress_shelf(d, 10, 590, sy, 1.4, rr2, kinds=["crock", "jug", "teapot", "urn", "plates", "cake", "ginger"], books=0.3, gap=(6, 16), shadow=False)
        d.rect(0, sy, 600, 12, "#8a6a4a", INK, 2)
    d.end()
    # ---- gondolas
    gondola(d, C, -2.6, -0.7, 5.0, FY, 2, random.Random(11), kinds=["jug", "teapot", "plates", "bowl", "vase", "crock", "decanter", "bottles", "gourd"], col="#c8d0c8")
    gondola(d, C, 0.9, 2.8, 4.4, FY, 2, random.Random(12), kinds=["radio", "boxradio", "phone", "camera", "lamp", "clock", "truck", "globe", "typewriter", "hatbox"], col="#d8c8b0")
    # ---- rolling clothes rack, midground left
    rk0 = C.p(-3.4, 0.2, 3.0); rk1 = C.p(-1.2, 0.2, 3.0); rb = C.p(-3.4, FY, 3.0)
    K.cast_floor(d, (rk0[0] + rk1[0]) / 2, rb[1], rk1[0] - rk0[0], 120, op=0.25, rise=-0.04)
    gs = rk1[0] - rk0[0]
    gar = [(ROSE, 2, None), ("#6f8fb0", 0, "stripe"), (MUSTARD, 3, "buttons"), ("#8a5a8a", 1, "dots"), (TEAL, 0, None), ("#c08a5a", 2, "buttons"), ("#a8b890", 3, None)]
    for i, (c, kd, pt) in enumerate(gar):
        garment2(d, rk0[0] + 30 + i * (gs - 60) / (len(gar) - 1), rk0[1] + 4, 1.0, c, kd, pt)
    d.path("M%d %dH%d" % (rk0[0] - 10, rk0[1], rk1[0] + 10), "none", INK, 8)
    d.path("M%d %dH%d" % (rk0[0] - 10, rk0[1], rk1[0] + 10), "none", "#c8ccd0", 4)
    for xx in (rk0[0] - 6, rk1[0] + 6):
        d.path("M%d %dV%d" % (xx, rk0[1], rb[1] - 10), "none", INK, 7)
        d.path("M%d %dV%d" % (xx, rk0[1], rb[1] - 10), "none", "#c8ccd0", 3)
        d.circle(xx, rb[1] - 6, 7, "#3a3a3a", INK, 2)
    # ---- dig bin (front right): cardboard gaylord full of jumble
    bp = C.p(2.6, FY, 2.3)
    bx, by = bp
    K.cast_floor(d, bx, by, 300, 160, op=0.28, rise=-0.05)
    d.path(poly([(bx - 160, by - 150), (bx + 150, by - 150), (bx + 166, by), (bx - 170, by)]), "#c49a64", INK, 3)
    d.path(poly([(bx - 160, by - 150), (bx - 120, by - 182), (bx + 120, by - 182), (bx + 150, by - 150)]), "#7a5a3a", INK, 3)
    jr = random.Random(8)
    for i in range(10):
        jx = bx + jr.uniform(-120, 110); jy = by - 160 + jr.uniform(-20, 8)
        c = jr.choice([ROSE, TEAL, MUSTARD, CREAM, "#8fa58a", PLUM, "#6f8fb0"])
        d.ellipse(jx, jy, jr.uniform(14, 26), jr.uniform(8, 14), c, INK, 2, rot=jr.uniform(-30, 30))
    K.teapot(d, bx - 40, by - 168, 0.7, ROSE)
    K.tin_truck(d, bx + 60, by - 166, 0.7, TEAL)
    d.circle(bx - 100, by - 178, 14, "#c8a060", INK, 2)                 # teddy head
    d.circle(bx - 112, by - 190, 6, "#c8a060", INK, 2)
    d.circle(bx - 88, by - 190, 6, "#c8a060", INK, 2)
    dots(d, [(bx - 104, by - 180), (bx - 96, by - 180)], INK, 3)
    K.board(d, bx - 166, by - 140, 330, 26, "#b48a58", seed=3, vertical=False, bevel=False, stroke=None)
    d.path("M%d %dL%d %d" % (bx - 160, by - 120, bx + 156, by - 120), "none", "#8a6a44", 2)
    d.path(poly([(bx - 40, by - 110), (bx + 40, by - 110), (bx + 40, by - 70), (bx - 40, by - 70)]), "#f4ead7", INK, 2)
    d.path("M%d %dl12 -16l12 16l12 -16l12 16" % (bx - 30, by - 82), "none", ROSE, 3)   # hand-drawn sign, no words
    # ---- foreground: shopping basket handle + basket edge cropped bottom-left
    d.path("M-20 640q140 -140 300 -20", "none", INK, 18)
    d.path("M-20 640q140 -140 300 -20", "none", "#c84a3a", 11)
    d.path(poly([(-30, 650), (310, 640), (290, 730), (-30, 730)]), "#c84a3a", INK, 4)
    d.path("".join("M%d 660v70" % x for x in range(10, 300, 26)), "none", "#9e3a32", 8)
    d.path("M-30 652L308 642", "none", "#e8806a", 4)
    L.motes(d, 81, [C.p(XL, 1.2, 2.6), C.p(XL, 1.2, 7.7), (700, 560), (150, 700)], 60, "#fff3cf", 0.8)
    L.side_shade(d, 820, 0, 1280, 720, L.COOL, 0.32, False)
    L.finish(d, 81, light=(240, 380), r=1000, wop=0.2, cop=0.35, vig=0.5, vcx=560, vcy=380, bottom=0.25)
    return d




# =====================================================================================
@scene
def thrift_store():
    """Second Chances, late afternoon: the low sun pours through the shop windows on the left and lays
    hot pane-shaped patches across the checker lino, against the cool green-white of the fluorescent
    panels. Clothes rails run down the window side, a crammed housewares gondola runs down the right,
    the back wall is a pegboard of oddments; a dig bin and a shopping basket sit in the foreground."""
    K.SUN = 1
    d = KDoc(1280, 720)
    cam = Cam3(560, 300, 560, 1.6)
    p = cam.p
    rng = random.Random(77)
    XL, XR, ZB, CY = -3.4, 3.8, 15.0, 3.0
    # ---------------------------------------------------------------- shell
    d.rect(0, 0, 1280, 720, "#6a5a48")
    # ceiling: drop tiles + fluorescent panels (cool light)
    ceil = [p(XL, CY, 1.0), p(XR, CY, 1.0), p(XR, CY, ZB), p(XL, CY, ZB)]
    d.path(poly(ceil), d.lingrad([(0, "#8a8274"), (1, "#c8bea8")], user=(0, 0, 0, ceil[2][1])))
    s = ""
    for X in [XL + i * 0.6 for i in range(13)]:
        a, b = p(X, CY, 1.0), p(X, CY, ZB)
        s += "M%s %sL%s %s" % (f(a[0]), f(a[1]), f(b[0]), f(b[1]))
    z = 1.4
    while z < ZB:
        a, b = p(XL, CY, z), p(XR, CY, z)
        s += "M%s %sL%s %s" % (f(a[0]), f(a[1]), f(b[0]), f(b[1]))
        z += 0.6
    d.path(s, "none", "#6a6252", 1.6, 0.6)
    cr = random.Random(17)
    for _ in range(16):
        Xi = XL + 0.6 * cr.randrange(12); zi = 1.4 + 0.6 * cr.randrange(14)
        q = [p(Xi, CY, zi), p(Xi + 0.6, CY, zi), p(Xi + 0.6, CY, zi + 0.6), p(Xi, CY, zi + 0.6)]
        d.path(poly(q), cr.choice(("#8a7a5a", "#b8a070", "#6a6050", "#d8cca8")), op=cr.uniform(0.25, 0.5))
    q = [p(0.6, CY, 2.0), p(1.2, CY, 2.0), p(1.2, CY, 2.6), p(0.6, CY, 2.6)]
    d.path(poly(q), "#2a221c")                                     # a missing tile, dark void above
    d.path("M%s %sl%s %s" % (f(q[0][0] + 20), f(q[0][1] + 4), f(30), f(40)), "none", "#e8e0d0", 1.4, 0.6)
    L.ellipse_glow(d, p(-1.5, CY, 3.2)[0], p(-1.5, CY, 3.2)[1], 120, 34, "#8a6a30", 0.35)   # water stain
    for zz in (2.2, 4.6, 7.6, 11.2):
        for X in (-1.8, 1.2):
            q = [p(X, CY, zz), p(X + 1.2, CY, zz), p(X + 1.2, CY, zz + 0.6), p(X, CY, zz + 0.6)]
            d.path(poly(q), "#f2fbf4", INK, 1.6)
            c = L.centroid(q)
            L.bloom(d, c[0], c[1] + 6, 90 * 3 / zz, "#f4fff8", 0.5, "#d8f0e8", 0.18)
    # back wall: pegboard, door to the back room, bunting
    bw = [p(XL, CY, ZB), p(XR, CY, ZB), p(XR, 0, ZB), p(XL, 0, ZB)]
    d.path(poly(bw), "#b88a58")
    a = p(XL, CY - 0.4, ZB); b = p(XR, 0.1, ZB)
    K.dot_grid(d, a[0] + 4, a[1], b[0] - a[0] - 8, b[1] - a[1], 8, "#6a4a30", 2, 0.5)
    dq = [p(1.6, 2.2, ZB), p(2.6, 2.2, ZB), p(2.6, 0, ZB), p(1.6, 0, ZB)]
    d.path(poly(dq), "#3a2a20", INK, 2)
    d.path(poly([dq[0], (dq[0][0] + 14, dq[0][1] + 6), (dq[3][0] + 14, dq[3][1]), dq[3]]), "#8a6a4a", INK, 1.5)
    # hanging oddments on the pegboard: guitar, frying pans, a mirror, hats, framed prints
    g = p(-2.6, 1.9, ZB)
    gs = 3 / ZB * 2.2
    d.path(sm([(g[0], g[1]), (g[0] + 5 * gs, g[1] + 40 * gs), (g[0] - 18 * gs, g[1] + 70 * gs), (g[0] - 10 * gs, g[1] + 104 * gs), (g[0] + 22 * gs, g[1] + 108 * gs),
               (g[0] + 26 * gs, g[1] + 72 * gs), (g[0] + 8 * gs, g[1] + 44 * gs), (g[0] + 12 * gs, g[1])]), "#c07a3a", INK, 1.6)
    for (X, Y, w, h, k) in ((-1.5, 2.3, 0.7, 0.5, "sea"), (-0.5, 1.9, 0.5, 0.6, "flower"), (0.4, 2.4, 0.6, 0.45, "land")):
        q = p(X, Y, ZB)
        K.painting(d, q[0], q[1], w * cam.F / ZB, h * cam.F / ZB, k, "plain" if k == "sea" else "gilt", seed=int(X * 10) + 9)
    for X in (-2.0, -1.8):
        q = p(X, 1.3, ZB)
        d.circle(q[0], q[1], 9, "#3a3a3a", INK, 1.5)
        d.path("M%s %sl10 -2" % (f(q[0] + 8), f(q[1])), "none", INK, 3)
    q = p(0.9, 1.5, ZB)
    d.ellipse(q[0], q[1], 10, 14, BRASS, INK, 1.5)
    d.ellipse(q[0], q[1], 7, 10, "#a8b8c0")
    bpts = [p(XL + i * (XR - XL) / 18, CY - 0.25 - 0.18 * (i % 2), ZB - 0.05) for i in range(19)]
    bunting(d, bpts, random.Random(3), size=0.55)
    # left wall: the shop windows (the light source)
    lw = [p(XL, CY, 1.0), p(XL, CY, ZB), p(XL, 0, ZB), p(XL, 0, 1.0)]
    d.path(poly(lw), "#5f7f78")
    wins = [(3.0, 5.6), (6.4, 8.8), (9.6, 11.8), (12.4, 14.4)]
    for (z0, z1) in wins:
        q = [p(XL, 2.6, z0), p(XL, 2.6, z1), p(XL, 0.7, z1), p(XL, 0.7, z0)]
        d.path(poly(q), d.lingrad([(0, "#ffe6b0"), (0.55, "#ffd090"), (1, "#f6b070")], user=(0, q[0][1], 0, q[3][1])))
        L.reg(q)
        cid = d.clip(poly(q))
        d.begin(clip=cid)
        # the street outside at golden hour: shopfronts opposite (backlit, warm silhouettes), an awning,
        # a lamp post and a parked car roof, all hazed by the low sun
        wr = random.Random(int(z0 * 10))
        xa, xb = min(q[0][0], q[1][0]) - 10, max(q[0][0], q[1][0]) + 10
        ytop, ybot = min(q[0][1], q[1][1]), max(q[2][1], q[3][1])
        H = ybot - ytop
        x = xa
        while x < xb:
            w = wr.uniform(0.25, 0.45) * H
            h = wr.uniform(0.35, 0.7) * H
            d.path("M%s %sv-%sh%sv%sZ" % (f(x), f(ybot), f(h), f(w), f(h)), wr.choice(("#d8946a", "#c88a6a", "#e0a070")), op=0.85)
            d.path("M%s %sh%s" % (f(x + w * 0.2), f(ybot - h * 0.55), f(w * 0.25)), "none", "#ffe8b8", max(2, H * 0.06), 0.8)
            x += w + 2
        d.path("M%s %sh%s" % (f(xa), f(ybot - H * 0.2), f(xb - xa)), "none", "#b86a5a", max(3, H * 0.08), 0.8)
        d.path("M%s %sh%s" % (f(xa), f(ybot - H * 0.05), f(xb - xa)), "none", "#8a5a54", max(3, H * 0.12), 0.7)
        d.path("M%s %sv-%s" % (f(xa + (xb - xa) * 0.7), f(ybot), f(H * 0.85)), "none", "#7a5048", max(2, H * 0.03))
        d.rect(xa, ytop, xb - xa, H, d.lingrad([(0, "#fff4d8", 0.5), (1, "#fff4d8", 0.1)]))
        d.end()
        zm = (z0 + z1) / 2
        m = [p(XL, 2.6, zm), p(XL, 0.7, zm), p(XL, 1.75, z0), p(XL, 1.75, z1)]
        d.path("M%s %sL%s %sM%s %sL%s %s" % (f(m[0][0]), f(m[0][1]), f(m[1][0]), f(m[1][1]), f(m[2][0]), f(m[2][1]), f(m[3][0]), f(m[3][1])), "none", "#e8e0d0", max(2, 14 * 3 / z0))
        d.path(poly(q), "none", "#e8e0d0", max(3, 22 * 3 / z0))
        d.path(poly(q), "none", INK, 2)
        # painted star decal
        st = p(XL, 2.15, z0 + 0.45)
        k = 3 / z0 * 14
        d.path("M%s %sl%s %sh%sl%s %sl%s %sl%s %sl%s %sl%s %sl%s %sh%sZ" % (f(st[0]), f(st[1] - k), f(k * 0.3), f(k * 0.7), f(k * 0.8), f(-k * 0.65), f(k * 0.5), f(k * 0.25), f(k * 0.8),
                                                                       f(-k * 0.7), f(-k * 0.5), f(-k * 0.7), f(k * 0.5), f(k * 0.25), f(-k * 0.8), f(-k * 0.65), f(-k * 0.5), f(k * 0.8)), "#ffffff", op=0.55)
    L.fade_poly(d, lw, L.COOL, lw[3], lw[2], 0.25, 0.05)
    # ---------------------------------------------------------------- floor: checker lino
    fl = [p(XL, 0, 1.0), p(XR, 0, 1.0), p(XR, 0, ZB), p(XL, 0, ZB)]
    d.path(poly(fl), "#c8bea2")
    T = 0.5
    chk = ""
    z = 1.5; row = 0
    while z < ZB:
        X = XL; col = row
        while X < XR - 0.01:
            if col % 2 == 0:
                chk += cam.poly([(X, 0, z), (X + T, 0, z), (X + T, 0, z + T), (X, 0, z + T)])
            X += T; col += 1
        z += T; row += 1
    d.path(chk, "#8fa088")
    d.path(poly(fl), d.lingrad([(0, "#ffe8c0", 0.2), (0.4, "#000000", 0), (1, L.DEEP, 0.55)], user=(0, fl[2][1], 0, 720)))
    L.specks(d, 0, 400, 1280, 720, "#3a3428", seed=4, n=30, op=0.3)
    # ---------------------------------------------------------------- sun patches on the floor
    def sunfloor(Y, z):
        t = Y / 0.55
        return p(XL + t, 0, z - 0.35 * t)
    for (z0, z1) in wins:
        q = [sunfloor(2.6, z0), sunfloor(2.6, z1), sunfloor(0.7, z1), sunfloor(0.7, z0)]
        L.window_patches(d, q, 2, 2, q[3], q[0], "#ffb44a", 0.7, 0.09, 0.45)
    # ---------------------------------------------------------------- right: housewares gondola run
    GX = 1.0
    CL = L.make_clusters(d, K, random.Random(12), n=5, books=0.25, max_h=80,
                         kinds=["jug", "teapot", "plates", "bowl", "vase", "crock", "decanter", "bottles", "gourd", "radio", "boxradio",
                                "phone", "camera", "lamp", "clock", "truck", "globe", "hatbox", "candles", "jewel"])
    face = [p(GX, 1.75, 2.4), p(GX, 1.75, 12.5), p(GX, 0, 12.5), p(GX, 0, 2.4)]
    # the right wall's high shelf + stock silhouettes, seen above the gondola
    rw = [p(XR, CY, 1.0), p(XR, CY, ZB), p(XR, 0, ZB), p(XR, 0, 1.0)]
    d.path(poly(rw), "#a88a58")
    stamp_row(d, CL, cam, XR - 0.25, 2.1, 4.5, 14.5, random.Random(9), length=0.7)
    a_, b_ = p(XR - 0.45, 2.1, 1.5), p(XR - 0.45, 2.1, ZB)
    d.path("M%s %sL%s %s" % (f(a_[0]), f(a_[1]), f(b_[0]), f(b_[1])), "none", "#5a3a26", 8)
    L.fade_poly(d, rw, L.COOL, (1280, 300), (p(XR, 0, ZB)[0], 300), 0.6, 0.25)
    # round 7: the right wall is a wall of hung stock (portrait-language hero props), in shadow with a warm
    # kiss of window light on their left edges: a quilt on a rod, two chairs on pegs, an oval mirror
    import hero as H
    g_q = L.define_cluster(d, lambda: H.quilt_on_rod(d, 0, -430, 0.9, -1, 11, ("#3a6a7a", "#e8d8b0", "#b8584a", "#c9a24a", "#6a7a4a", "#8a5a7a")))
    g_c = L.define_cluster(d, lambda: H.hung_chair(d, 55, -440, 1.0, -1, "#8a5a34"))
    g_m = L.define_cluster(d, lambda: H.oval_mirror(d, 60, -95, 110, 170, 1.0, -1))
    L.stamp_plane(d, g_c, cam, XR, 0.0, 2.25, 2.85, upright=0)
    L.stamp_plane(d, g_q, cam, XR, 0.0, 3.05, 3.75, upright=0)
    L.stamp_plane(d, g_m, cam, XR - 0.15, 0.0, 3.1, 3.7, upright=0)
    # gondola long side
    d.path(poly(face), "#8a9a90")
    for Y in (0.08, 0.5, 0.92, 1.34):
        sa, sb = p(GX, Y, 2.45), p(GX, Y, 12.45)
        fa, fb = p(GX - 0.35, Y, 2.45), p(GX - 0.35, Y, 12.45)
        if Y > 0.1:
            d.path(poly([sa, sb, fb, fa]), "#d8d4c4", INK, 1.2)
        stamp_row(d, CL, cam, GX - 0.18, Y, 2.5, 12.4, random.Random(int(Y * 100)), length=0.55)
        if Y > 0.1:
            d.path("M%s %sL%s %s" % (f(fa[0]), f(fa[1]), f(fb[0]), f(fb[1])), "none", "#ece6d6", 4)
            d.path("M%s %sL%s %s" % (f(fa[0]), f(fa[1] + 3), f(fb[0]), f(fb[1] + 1)), "none", INK, 1.2)
    # top of the gondola + a few big pieces on top
    t0, t1 = p(GX, 1.75, 2.4), p(GX, 1.75, 12.5)
    d.path("M%s %sL%s %s" % (f(t0[0]), f(t0[1]), f(t1[0]), f(t1[1])), "none", "#ece6d6", 6)
    for (z, k) in ((3.2, "lamp"), (4.6, "globe"), (6.4, "birdcage"), (8.8, "gramophone"), (11.0, "lamp")):
        q = p(GX - 0.15, 1.75, z)
        K.PROP_FNS[k](d, q[0], q[1], cam.s(z, 3.4), rng)
    # end cap: a real open box in the room's one-point perspective - recessed pegboard back, the right
    # inner side panel receding toward the vanishing point, shelf tops seen from above, front uprights
    ZF, ZK, GW = 2.4, 2.85, 1.3
    ec = [p(GX, 1.75, ZF), p(GX + GW, 1.75, ZF), p(GX + GW, 0, ZF), p(GX, 0, ZF)]
    ecb = [p(GX, 1.75, ZK), p(GX + GW, 1.75, ZK), p(GX + GW, 0, ZK), p(GX, 0, ZK)]
    d.path(poly(ecb), "#5e6e66")
    K.dot_grid(d, ecb[0][0] + 8, ecb[0][1] + 8, ecb[1][0] - ecb[0][0] - 16, ecb[3][1] - ecb[0][1] - 16, 12, "#3a4642", 1.8, 0.55)
    L.fade_poly(d, ecb, "#1a2230", (ecb[0][0], 0), (ecb[1][0], 0), 0.15, 0.45)
    side = [ec[1], ecb[1], ecb[2], ec[2]]
    d.path(poly(side), d.lingrad([(0, "#4e5c56"), (1, "#34403c")], user=(ec[1][0], 0, ecb[1][0], 0)))
    K.dot_grid(d, ecb[1][0] + 6, ecb[1][1] + 14, ec[1][0] - ecb[1][0] - 12, ecb[2][1] - ecb[1][1] - 24, 11, "#26302c", 1.6, 0.4)
    d.path(poly(side), "none", INK, 2)
    er = random.Random(31)
    import hero as H
    ROWS = {0.05: [("crate", 0.0), ("crock", 0.42), ("hatbox", 0.7), ("gourd", 0.9)],
            0.47: [("typewriter", 0.12), ("jug", 0.47), ("boxradio", 0.75)],
            0.89: [("plates", 0.1), ("teapot", 0.3), ("clock", 0.55), ("decanter", 0.78), ("bowl", 0.92)],
            1.31: [("camera", 0.12), ("oillamp", 0.32), ("trophy", 0.52), ("ginger", 0.72), ("bird", 0.9)]}
    ZI = 2.62
    for Y in (0.05, 0.47, 0.89, 1.31):
        # shelf board: top surface receding to the back panel + front lip
        top = [p(GX, Y, ZF), p(GX + GW, Y, ZF), p(GX + GW, Y, ZK), p(GX, Y, ZK)]
        d.path(poly(top), d.lingrad([(0, "#e8e2d0"), (1, "#a8a698")], user=(0, top[0][1], 0, top[3][1])), INK, 1.4)
        d.path(poly([p(GX, Y, ZK), p(GX + GW, Y, ZK), p(GX + GW, Y + 0.12, ZK), p(GX, Y + 0.12, ZK)]), "#14181a", op=0.25)
        a_, b_ = p(GX + 0.04, Y, ZI), p(GX + GW - 0.04, Y, ZI)
        sc = cam.F / ZI / 560.0 * 2.3
        for k_, u in ROWS[Y]:
            x = a_[0] + 10 + u * (b_[0] - a_[0] - 36)
            if k_ == "crate":
                H.crate(d, x, a_[1], 120, 62, sc, -1, "#a07848", 8, "#efe4c8")
                for j in range(8):
                    d.path("M%s %sl%s -%s" % (f(x + (10 + j * 13) * sc), f(a_[1] - 60 * sc), f(er.uniform(-3, 3)), f(er.uniform(14, 24) * sc)), "none",
                           er.choice(("#2a2a3a", "#7a3a2a", "#3a5a5a", "#c9a24a", "#e0d0b0")), 9 * sc)
            elif k_ == "crock":
                H.crock(d, x + 30 * sc, a_[1], 0.9 * sc, -1)
            else:
                K.PROP_FNS[k_](d, x + 20 * sc, a_[1], sc * 1.05, er)
        fa, fb = p(GX, Y, ZF), p(GX + GW, Y - 0.05, ZF)
        d.rect(fa[0], fa[1], fb[0] - fa[0], fb[1] - fa[1], "#ece6d6", INK, 1.8)
        d.path("M%s %sh%s" % (f(fa[0]), f(fb[1] + 3), f(fb[0] - fa[0])), "none", "#1a1a20", 5, 0.3)
        if Y > 0.1:
            for j in range(3):
                ptag(d, fa[0] + 40 + j * (fb[0] - fa[0] - 80) / 2 + er.uniform(-20, 20), fb[1] + 10, er.uniform(-12, 12), 0.7)
    # under-side of the top canopy (it sits just above eye level) + front uprights
    can = [p(GX, 1.75, ZF), p(GX + GW, 1.75, ZF), p(GX + GW, 1.75, ZK), p(GX, 1.75, ZK)]
    d.path(poly(can), "#3a4440", INK, 1.6)
    hd = [p(GX - 0.02, 1.95, ZF), p(GX + GW + 0.02, 1.95, ZF), p(GX + GW + 0.02, 1.75, ZF), p(GX - 0.02, 1.75, ZF)]
    d.path(poly(hd), "#7a8a82", INK, 3)
    for X0 in (GX, GX + GW - 0.06):
        up = [p(X0, 1.95, ZF), p(X0 + 0.06, 1.95, ZF), p(X0 + 0.06, 0, ZF), p(X0, 0, ZF)]
        d.path(poly(up), "#6a7a72", INK, 2.6)
    up = [p(GX, 1.95, ZF), p(GX + 0.06, 1.95, ZF), p(GX + 0.06, 0, ZF), p(GX, 0, ZF)]
    d.path("M%s %sV%s" % (f(up[0][0] + 3), f(up[0][1] + 4), f(up[3][1] - 4)), "none", "#ffd890", 3, 0.6)
    # kick plate + contact shadow on the lino
    kp = [p(GX, 0.05, ZF), p(GX + GW, 0.05, ZF), p(GX + GW, 0, ZF), p(GX, 0, ZF)]
    d.path(poly(kp), "#2e3632", INK, 2)
    L.fade_poly(d, [p(GX, 0, ZF), p(GX + GW + 0.1, 0, ZF), p(GX + GW + 0.5, 0, ZF - 0.5), p(GX + 0.2, 0, ZF - 0.5)], L.DEEP,
                p(GX, 0, ZF), p(GX, 0, ZF - 0.5), 0.5, 0.0)
    # hand-lettered sale card (squiggle, no words) on the end-cap header
    q = p(GX + 0.35, 2.3, ZF)
    hy = hd[0][1]
    d.path("M%s %sL%s %sM%s %sL%s %s" % (f(q[0] + 4), f(hy), f(q[0] + 4), f(q[1]), f(q[0] + 64), f(hy), f(q[0] + 64), f(q[1])), "none", INK, 2)
    d.rect(q[0] - 10, q[1] - 46, 90, 50, "#fff4d8", INK, 2.4, rx=3)
    d.path("M%s %sl12 -16l12 16l12 -16l12 16l12 -16" % (f(q[0] + 4), f(q[1] - 14)), "none", ROSE, 4)
    # gondola faces are in fluorescent light only: cool & slightly dim, warm sun kiss on the near end
    L.fade_poly(d, face, L.COOL, face[0], face[1], 0.35, 0.15)
    L.fade_poly(d, side, "#1a2230", (ec[1][0], 0), (ecb[1][0], 0), 0.1, 0.4)
    # ---------------------------------------------------------------- left: clothes rails along the windows
    GAR = []
    gcols = [(ROSE, 2, None), ("#6f8fb0", 0, "stripe"), (MUSTARD, 3, "buttons"), ("#8a5a8a", 1, "dots"), (TEAL, 0, None),
             ("#c08a5a", 2, "buttons"), ("#a8b890", 3, None), ("#b84a3a", 1, None), ("#2f4058", 2, None)]
    for i in range(4):
        def dr(i=i):
            for j in range(3):
                c, kd, pt = gcols[(i * 3 + j * 2) % len(gcols)]
                garment2(d, 18 + j * 42, 0, 1.25, c, kd, pt)
        GAR.append(L.define_cluster(d, dr))
    for (z0, z1) in ((3.0, 7.0), (8.0, 12.0)):
        RX = -2.3
        z = z0
        k = 0
        gr = random.Random(int(z0 * 7))
        last = None
        while z < z1:
            g_ = gr.choice([q_ for q_ in GAR if q_ != last])
            last = g_
            L.stamp_plane(d, g_, cam, RX, 1.6, z, z + 0.65, flip=gr.random() < 0.5, upright=0.55, sc=gr.uniform(0.88, 1.08))
            z += gr.uniform(0.42, 0.62); k += 1
        a_, b_ = p(RX, 1.62, z0 - 0.1), p(RX, 1.62, z1)
        d.path("M%s %sL%s %s" % (f(a_[0]), f(a_[1]), f(b_[0]), f(b_[1])), "none", INK, max(3, 9 * 3 / z0))
        d.path("M%s %sL%s %s" % (f(a_[0]), f(a_[1]), f(b_[0]), f(b_[1])), "none", "#d8dcd8", max(2, 5 * 3 / z0))
        for zz in (z0 - 0.1, z1):
            a_, b_ = p(RX, 1.62, zz), p(RX, 0.05, zz)
            d.path("M%s %sL%s %s" % (f(a_[0]), f(a_[1]), f(b_[0]), f(b_[1])), "none", INK, max(2, 7 * 3 / zz))
            d.path("M%s %sL%s %s" % (f(a_[0]), f(a_[1]), f(b_[0]), f(b_[1])), "none", "#c8ccd0", max(1, 3 * 3 / zz))
            d.circle(b_[0], b_[1], max(2, 8 * 3 / zz), "#3a3a3a", INK, 1.5)
        # sunlit side of the clothes + their shadow onto the floor (toward the right)
        sa, sb = p(RX, 0.6, z0), p(RX, 0.6, z1)
        L.fade_poly(d, [p(RX, 0, z0), p(RX, 0, z1), p(RX + 1.3, 0, z1 - 0.4), p(RX + 1.3, 0, z0 - 0.4)], L.DEEP, p(RX, 0, z0), p(RX + 1.3, 0, z0), 0.35, 0.0)
    # ---------------------------------------------------------------- volumetric light from the windows
    for (z0, z1) in wins[1:]:
        L.shaft(d, [p(XL, 2.6, z0), p(XL, 2.6, z1)], [sunfloor(2.6, z0), sunfloor(2.6, z1)], "#ffe6a8", 0.07)
    L.motes(d, 81, [p(XL, 2.6, 1.6), p(XL, 2.6, 14), p(0.5, 0, 12), (500, 720), (0, 720)], 40, "#fff3cf", 0.8)
    # ---------------------------------------------------------------- foreground
    # dig bin (front, between the rails and the gondola end): cardboard gaylord full of jumble
    bx, by = p(-0.9, 0, 2.6)
    s2 = 0.95
    d.path(poly([(bx - 150 * s2, by - 120 * s2), (bx + 140 * s2, by - 120 * s2), (bx + 156 * s2, by), (bx - 160 * s2, by)]), "#b88a54", INK, 3)
    d.path(poly([(bx - 150 * s2, by - 120 * s2), (bx - 112 * s2, by - 150 * s2), (bx + 112 * s2, by - 150 * s2), (bx + 140 * s2, by - 120 * s2)]), "#5a4028", INK, 3)
    jr = random.Random(8)
    for i in range(14):
        jx = bx + jr.uniform(-120, 110) * s2; jy = by - 132 * s2 + jr.uniform(-18, 6)
        c = jr.choice([ROSE, TEAL, MUSTARD, CREAM, "#8fa58a", PLUM, "#6f8fb0"])
        d.ellipse(jx, jy, jr.uniform(14, 26) * s2, jr.uniform(8, 14) * s2, c, INK, 2, rot=jr.uniform(-30, 30))
    K.teapot(d, bx - 40, by - 138 * s2, 0.7, ROSE)
    K.tin_truck(d, bx + 60, by - 136 * s2, 0.7, TEAL)
    d.circle(bx - 96, by - 150 * s2, 14, "#c8a060", INK, 2)
    d.circle(bx - 108, by - 162 * s2, 6, "#c8a060", INK, 2)
    d.circle(bx - 84, by - 162 * s2, 6, "#c8a060", INK, 2)
    dots(d, [(bx - 100, by - 152 * s2), (bx - 92, by - 152 * s2)], INK, 3)
    d.path("M%s %sL%s %s" % (f(bx - 150 * s2), f(by - 96 * s2), f(bx + 146 * s2), f(by - 96 * s2)), "none", "#8a6a44", 2)
    d.path(poly([(bx - 40, by - 86 * s2), (bx + 40, by - 86 * s2), (bx + 40, by - 50 * s2), (bx - 40, by - 50 * s2)]), "#f4ead7", INK, 2)
    d.path("M%s %sl12 -14l12 14l12 -14l12 14" % (f(bx - 30), f(by - 60 * s2)), "none", ROSE, 3)
    L.fade_poly(d, [(bx - 160, by), (bx + 156, by), (bx + 300, by + 60), (bx - 20, by + 60)], L.DEEP, (bx, by), (bx + 100, by + 60), 0.45, 0.0)
    L.fade_poly(d, poly_pts := [(bx - 160 * s2, by - 120 * s2), (bx + 140 * s2, by - 120 * s2), (bx + 156 * s2, by), (bx - 160 * s2, by)], "#ffb850", (bx - 160, 0), (bx + 40, 0), 0.4, 0.0)
    # shopping basket cropped bottom-left (in shadow)
    d.path("M-20 650q140 -140 300 -20", "none", INK, 18)
    d.path("M-20 650q140 -140 300 -20", "none", "#a83a30", 11)
    d.path(poly([(-30, 660), (310, 650), (290, 730), (-30, 730)]), "#a83a30", INK, 4)
    d.path("".join("M%d 670v70" % x for x in range(10, 300, 26)), "none", "#7e2a24", 8)
    d.path("M-30 662L308 652", "none", "#ffb07a", 4, 0.8)
    d.path(poly([(-30, 650), (310, 640), (290, 730), (-30, 730)]), L.DEEP, op=0.45)
    # lower third under the dialogue box: the dig bin and basket sink into a soft, cool, darker foreground
    d.rect(0, 500, 1280, 220, d.lingrad([(0, "#1c1426", 0), (0.45, "#1c1426", 0.28), (1, "#1c1426", 0.5)]))
    d.rect(0, 0, 1280, 260, d.lingrad([(0, L.DEEP, 0.35), (1, L.DEEP, 0)]))
    L.finish(d, 81, light=(160, 420), r=1000, wop=0.24, cop=0.45, vig=0.55, vcx=520, vcy=380, bottom=0.28)
    return d


# =====================================================================================
# Lighting passes for the round-3 compositions that keep their layout (drawn just before the finish).
PRE = {}
POST = {}


def _pre(fn):
    PRE[fn.__name__[4:]] = fn
    return fn


def _post(fn):
    POST[fn.__name__[5:]] = fn
    return fn


@_pre
def pre_antique_store(d):
    """Albright's: the big arched window (left) throws a long pane pattern across the rug and up the
    vitrine; the far right of the shop (pictures, counter) sinks into plum shadow; chandelier glows."""
    # ---- extra stock: hanging lamps for sale, wall plates, umbrella stand, palm, a stool of books
    for (x, y, cord, sc, col) in ((330, 120, 120, 0.8, "#c9a24a"), (930, 90, 90, 0.9, "#6a8a6a"), (1100, 150, 150, 0.7, "#c46a5a"), (480, 70, 70, 0.6, "#c9a24a")):
        d.path("M%d %dV%d" % (x, y - cord, y), "none", INK, 2)
        shd = "M%s %sC%s %s %s %s %s %sZ" % (f(x - 34 * sc), f(y + 30 * sc), f(x - 30 * sc), f(y - 8 * sc), f(x + 30 * sc), f(y - 8 * sc), f(x + 34 * sc), f(y + 30 * sc))
        d.path(shd, col, INK, 2.5)
        d.path("M%s %sQ%s %s %s %s" % (f(x - 20 * sc), f(y + 22 * sc), f(x - 16 * sc), f(y + 2 * sc), f(x + 4 * sc), f(y - 2 * sc)), "none", "#fff2c8", 2.4, 0.5)
        d.path("M%s %sh%s" % (f(x - 34 * sc), f(y + 30 * sc), f(68 * sc)), "none", BRASS, 4 * sc)
        dots(d, [(x - 26 * sc + i * 13 * sc, y + 36 * sc) for i in range(5)], BRASS, 4 * sc)
    for (x, y, r, c) in ((318, 262, 22, "#e8eef0"), (352, 300, 16, CREAM), (316, 336, 18, "#e8eef0")):
        d.circle(x, y, r, c, INK, 2)
        d.circle(x, y, r * 0.65, "none", DELFT, 2)
        d.circle(x, y, r * 0.25, DELFT)
    # umbrella / cane stand between the vitrine and the door
    d.path("M560 452l4 -46h28l4 46Z", "#6a8a7a", INK, 2.5)
    d.path("M568 406l-6 -60M578 406l4 -66M588 406l12 -54", "none", INK, 5)
    d.path("M568 406l-6 -60M578 406l4 -66M588 406l12 -54", "none", "#7a4a2a", 3)
    d.path("M562 346q-8 -10 2 -14M600 352q8 -12 -2 -16", "none", INK, 4)
    # potted palm between the door and the clock
    K.plant(d, 718, 452, 1.1, "#b86a3a", "#5f7a4a", 7, False)
    # ---- round 6: dress the dead floor + the empty jewellery case (mid-scale, dark, low contrast)
    rr = random.Random(66)
    # wear on the big rug: pale, desaturated worn patches + a frayed fringe edge + darkened field
    d.path("M330 720L560 455H770L940 720Z", "#1e1222", op=0.28)
    for (x, y, rx, ry) in ((640, 600, 60, 20), (520, 680, 50, 14), (760, 650, 40, 12), (610, 520, 36, 10)):
        d.ellipse(x, y, rx, ry, "#c8a888", op=0.16, rot=-6)
        d.path("M%d %dq%d -6 %d 2" % (x - rx * 0.6, y, rx * 0.6, rx * 1.2), "none", "#e8d0a8", 2, 0.2)
    # a pile of rolled rugs lying on the floor (left), tied with string, tags
    for i, (x0, y0, L_, r, col, band) in enumerate(((210, 668, 250, 24, "#5a2a2a", MUSTARD), (236, 628, 220, 21, "#2f3a52", "#c9a070"),
                                                   (262, 594, 190, 18, "#6a5a2a", OXBLOOD))):
        d.path("M%d %dh%dv%dh-%da%d %d 0 0 1 0 -%dZ" % (x0, y0 - r, L_, 2 * r, L_, r * 0.42, r, 2 * r), col, INK, 3)
        d.path("M%d %dh%d" % (x0, y0 - r * 0.45, L_), "none", band, r * 0.35, 0.55)
        d.path("M%d %dh%d" % (x0, y0 + r * 0.55, L_), "none", "#140a10", r * 0.5, 0.35)
        d.path("M%d %dh%d" % (x0 + 6, y0 - r + 3, L_ - 12), "none", "#ffd890", 2, 0.35)
        d.ellipse(x0 + L_, y0, r * 0.42, r, shade(col, -0.25), INK, 2.5)
        d.path("M%d %da%d %d 0 1 0 %d 0" % (x0 + L_ - r * 0.2, y0, r * 0.2, r * 0.45, 1), "none", shade(col, 0.4), 2)
        d.path("M%d %dv%dM%d %dv%d" % (x0 + L_ * 0.25, y0 - r, 2 * r, x0 + L_ * 0.7, y0 - r, 2 * r), "none", "#d8c8a0", 2.5)
    ptag(d, 444, 600, 14, 1.0)
    # crate of records on the rug, sleeves fanned
    K.box3(d, 586, 612, 112, 62, 16, "#6a4a2e", seed=21, sw=2.5)
    for i in range(10):
        x = 592 + i * 10.5
        c = rr.choice(("#2a2a3a", "#7a3a2a", "#3a5a5a", "#c9a24a", "#5a3a5a", "#e0d0b0"))
        d.path("M%d 614l%d -%d" % (x, rr.choice((-3, 0, 2)), rr.randint(16, 30)), "none", c, 9)
    d.path("M590 640h104", "none", "#c8a070", 3, 0.5)
    ptag(d, 690, 600, -12, 0.9)
    # a pair of brass andirons waiting by the case
    for x in (760, 812):
        d.path("M%d 618c0 -30 4 -48 0 -66" % x, "none", INK, 9)
        d.path("M%d 618c0 -30 4 -48 0 -66" % x, "none", "#9a7a3a", 5)
        d.circle(x, 548, 9, BRASS, INK, 2.5)
        d.circle(x - 2, 545, 3, "#fff0c0", op=0.7)
        d.path("M%d 618l-14 10M%d 618l14 10M%d 600l40 -8" % (x, x, x), "none", INK, 6)
        d.path("M%d 600l40 -8" % x, "none", "#3a2a1a", 3)
    # the jewellery case: velvet trays, a ledger and a ring tray on the glass top, stock inside
    for (x, w, col) in ((830, 120, "#2a2a4a"), (962, 120, "#4a1e2a"), (1094, 120, "#1e3a34")):
        d.path("M%d 528l12 -26h%dl12 26Z" % (x, w - 24), col, INK, 2)
        for j in range(6):
            cx = x + 18 + j * (w - 36) / 5.0
            k = rr.random()
            if k < 0.4:
                d.circle(cx, 516, 5, "none", BRASS, 2.2)
                d.circle(cx, 511, 2.2, rr.choice(("#e05a5a", "#5ab0e0", "#e8f0f8", "#5ae08a")))
            elif k < 0.7:
                d.path("M%d 508q8 14 16 0" % (cx - 8), "none", "#f0ead8", 2.5)
            else:
                d.circle(cx, 515, 5, rr.choice((BRASS, "#c0c8d0", "#d8b0a0")), INK, 1.4)
    # glass top: ring tray, open ledger, magnifier
    d.path("M880 432l8 -12h66l8 12Z", "#3a1e2a", INK, 2)
    dots(d, [(896 + j * 11, 427) for j in range(6)], BRASS, 5)
    d.path("M1104 434l10 -14h40l2 4h4l2 -4h40l10 14Z", "#efe4c8", INK, 2)
    d.path("M1120 426h26M1118 430h28M1166 426h26M1168 430h26", "none", "#7a6a5a", 1.2)
    d.path("M1160 420v14", "none", "#a89070", 1.5)
    d.circle(1210, 416, 9, "#d8e8f0", INK, 2)
    d.path("M1216 422l12 10", "none", INK, 4)
    # round 7: the window's pane pattern lies ON the parquet and rug - inserted beneath every piece of
    # furniture, so the settee, the case, the crate and the rolled rugs all stand in it and cut it.
    L.under(d, "floor", lambda: L.window_patches(d, [(300, 470), (430, 455), (1050, 640), (700, 715)], 2, 3, (360, 465), (880, 680),
                                                  "#ffb648", 0.62, 0.1, 0.42))
    # lit faces from the same window (upper left): settee back + seat top, left arm, cabinet's left stile,
    # the case's top edge and left end; bounce on the settee's shadowed front
    d.path("M118 500C128 470 190 452 262 456C300 444 350 442 376 452", "none", "#ffe2a0", 5, 0.7)
    d.path("M112 520C108 500 118 486 134 488", "none", "#ffe2a0", 4, 0.7)
    d.path("M140 532H360", "none", "#ffd890", 4, 0.55)
    d.path("M140 566H380", "none", "#d89a6a", 3, 0.35)
    d.path("M421 236V444", "none", "#ffe2a0", 4, 0.75)
    d.path("M780 416L1236 418", "none", "#fff0c8", 3, 0.6)
    d.path("M782 420V640", "none", "#ffc878", 4, 0.5)
    # the right of the room in shadow
    L.side_shade(d, 640, 0, 1280, 720, "#2a1a30", 0.55, False)
    d.rect(0, 0, 1280, 210, d.lingrad([(0, "#2a1a24", 0.6), (1, "#2a1a24", 0.05)]))
    # round 7 value design: three big dark framing shapes (ceiling, the far right salon wall + case end,
    # the near floor) around ONE focal light - the window and its pane pattern on the rug
    L.frame(d, [(0, 0), (1280, 0), (1280, 200), (0, 200)], "#1c0e14", 0.72, (0, 0), (0, 200), 0.0)
    L.frame(d, [(760, 0), (1280, 0), (1280, 720), (760, 720)], "#1c0e14", 0.0, (760, 0), (1280, 0), 0.62)
    L.frame(d, [(0, 590), (1280, 590), (1280, 720), (0, 720)], "#1a0c0a", 0.0, (0, 590), (0, 720), 0.5)
    L.frame(d, [(0, 0), (60, 0), (60, 720), (0, 720)], "#1a0c0a", 0.4, (0, 0), (60, 0), 0.0)
    L.focal(d, 180, 330, 300, "#fff2cc", 0.3)
    # chandelier + window bloom
    L.bloom(d, 640, 150, 90, "#fff6dc", 0.55, "#ffd890", 0.25)
    L.bloom(d, 160, 280, 170, "#fff8e4", 0.55, "#ffd080", 0.35)
    L.motes(d, 61, [(60, 120), (270, 160), (1040, 560), (520, 640)], 70, "#fff3cf", 0.8)
    return dict(light=(180, 300), r=1100, wop=0.2, cop=0.42, vig=0.55, vcx=520, vcy=360, bottom=0.3, dark=0.42, dark_col="#1e1226")


@_pre
def pre_estate_house(d):
    """Estate sale living room, round 6. One story beat: the late sun through the far sash window lands
    on the fireplace wall, where a dust sheet has been half pulled off the mantel mirror and another still
    shrouds an armchair - the brightest, warmest shapes in the frame. Ceiling and far corners sink into
    cool violet shadow; the right half is packed with sale stock (crowded table, leaning frames, taped
    cartons) and the hall glows with a lamp left on upstairs."""
    del L.GLOWS[:]
    del L.LIGHTS[:]          # the round-3 wide beams lit the whole room evenly: re-light it on purpose
    rr = random.Random(77)
    INKW = INK

    def carton(x, y, w, h, dep, col="#b88e5a", flaps=True, seed=1, label=True):
        K.box3(d, x, y - h, w, h, dep, col, seed=seed, sw=2.5, grain=False)
        d.path("M%s %sv%s" % (f(x + w / 2), f(y - h), f(h * 0.4)), "none", "#e0cc98", 6, 0.75)
        if label:
            d.rect(x + w * 0.15, y - h * 0.55, w * 0.42, h * 0.22, "#efe4c8", INK, 1.4)
            d.path("M%s %sq6 -5 12 0t12 0" % (f(x + w * 0.19), f(y - h * 0.44)), "none", "#3a2a2a", 1.6)
        if flaps:
            d.path(poly([(x, y - h), (x - 10, y - h - 16), (x + w * 0.45, y - h - 11), (x + w * 0.5, y - h)]), shade(col, -0.1), INK, 2)
    # ---- round 7: no veils over the props; the ceiling plane alone is pushed down (warm dark, saturated)
    d.path("M0 0H1280V70L900 172H330L0 60Z", d.lingrad([(0, "#2a1418", 0.6), (1, "#3a1e1a", 0.3)]))
    # wallpaper fade + grime along the skirting (painted texture)
    d.path("M330 444H900", "none", "#1a0e08", 10, 0.35)
    # ---- the hall: a lamp left on upstairs
    d.begin(clip=d.clip("M1080 175L1225 190V585L1080 560Z"))
    L.bloom(d, 1150, 236, 34, "#fff0c8", 0.8, "#ffb860", 0.4)
    d.path("M1128 226h44l-8 -18h-28Z", "#e8c070", INK, 2)
    d.path("M1150 300L1236 560H1090Z", d.lingrad([(0, "#ffc060", 0.3), (1, "#ffc060", 0)]))
    d.end()
    # ---- leaning frames against the right bookcase, taped cartons by the hall door
    for i, (x, w, h, ang, kind, sty) in enumerate(((768, 80, 100, -8, "land", "gilt"), (786, 64, 82, -5, "portrait", "dark"), (802, 54, 62, -2, "still", "plain"))):
        d.begin(transform="rotate(%d %d 470)" % (ang, x))
        K.painting(d, x - w / 2, 470 - h, w, h, kind, sty, 30 + i)
        d.end()
    d.path("M728 472h110", "none", "#140a06", 8, 0.5)
    carton(1040, 600, 86, 62, 16, "#8a6a44", seed=7)
    carton(1052, 538, 64, 44, 12, "#7a5a3a", seed=8)
    carton(1132, 612, 70, 50, 14, "#8a6844", seed=9, flaps=False)
    K.suitcase(d, 1105, 492, 0.62, "#6a4a3a")
    # ---- the sale table: crowded, with cartons and a hatbox underneath
    carton(836, 628, 88, 58, 14, "#6a5034", seed=10)
    carton(930, 628, 70, 46, 12, "#755838", seed=11, flaps=False)
    K.hatbox(d, 1040, 628, 0.9, "#7a5a6a")
    tx0, ty = 815, 496
    d.path("M%d %dh270" % (tx0 + 10, ty + 2), "none", "#140a06", 6, 0.3)
    K.table_lamp(d, 838, ty, 0.62, "#d8b880", "#6a8a7a")
    K.plate_stack(d, 878, ty, 0.6, "#e8e2d0")
    K.gramophone(d, 1080, ty, 0.55)
    K.painting(d, 1016, ty - 40, 34, 40, "flower", "gilt", 44)
    # ---- the focal wall: sash-window light lands on the fireplace, the half-pulled sheet and the chair
    L.shaft(d, [(292, 176), (292, 398)], [(470, 452), (470, 226)], "#ffe0a0", 0.2)
    # round 7: the pane patterns lie on the fireplace wall and on the boards (inserted beneath the mantel
    # dressing and beneath every chair, table and sheet), so furniture stands IN the light and cuts it
    L.under(d, "fire", lambda: L.window_patches(d, [(506, 234), (712, 246), (716, 452), (492, 452)], 2, 2, (506, 234), (712, 452),
                                                 "#ffb84e", 0.6, 0.1, 0.4))
    L.under(d, "floor", lambda: L.window_patches(d, [(300, 470), (430, 452), (600, 520), (420, 560)], 2, 2, (300, 470), (600, 520),
                                                  "#ffb84e", 0.55, 0.1, 0.32))
    L.reg([(0, 70), (150, 128), (150, 418), (0, 452)])
    L.reg([(195, 155), (296, 188), (296, 388), (195, 408)])
    # dust sheet half pulled off the mantel mirror, hanging to the mantel shelf
    sheet = "#f2e8d4"
    sheet_drape(d, [(632, 226, 'c'), (686, 222, 'c'), (700, 268), (706, 330), (692, 342), (676, 328), (660, 340), (646, 322), (636, 290), (626, 256)],
                [[(632, 226), (660, 250), (664, 336), (640, 300)], [(686, 222), (702, 280), (692, 340), (676, 300)],
                 [(650, 232), (656, 316)], [(672, 228), (680, 320)]], sheet)
    d.path("M630 232q-4 30 8 62", "none", "#fff8e8", 3, 0.8)
    # a shrouded armchair in front of the left built-in, struck by the window light
    cx, by = 404, 506
    sheet_drape(d, [(cx - 70, by + 2, 'c'), (cx - 74, by - 50), (cx - 62, by - 112), (cx - 30, by - 140), (cx + 18, by - 142),
                    (cx + 48, by - 116), (cx + 52, by - 72), (cx + 76, by - 64), (cx + 80, by - 20), (cx + 74, by + 4, 'c')],
                [[(cx - 10, by - 140), (cx + 50, by - 110), (cx + 80, by), (cx + 10, by)],
                 [(cx + 30, by - 70), (cx + 80, by - 60), (cx + 76, by + 4), (cx + 34, by + 4)],
                 [(cx - 40, by - 120), (cx - 30, by - 40), (cx - 36, by)], [(cx + 4, by - 136), (cx + 8, by - 60), (cx + 2, by)],
                 [(cx + 54, by - 66), (cx + 50, by)]], sheet)
    d.path("M%d %dq-8 -60 10 -110" % (cx - 66, by - 10), "none", "#fff8e8", 4, 0.85)
    K.cast_floor(d, cx + 10, by + 2, 150, 150, op=0.32, rise=-0.05)
    # hot rims on the lit (window) side of the focal pieces
    d.path("M626 258q-2 30 10 36M%d %dq-14 -50 -2 -100" % (cx - 72, by - 6), "none", "#ffe2a0", 3, 0.9)
    # ---- floor: dark, characterful stock kept low-contrast under the dialogue box
    rb = "M760 700l200 -40c18 -4 30 6 30 20s-10 22 -26 26l-200 40Z"
    d.path(rb, "#5a2a28", INK, 3)
    d.path("M790 694l180 -36M800 712l176 -34", "none", "#8a6a3a", 4, 0.6)
    d.ellipse(978, 676, 14, 22, "#6a3430", INK, 2.5, rot=-12)
    d.path("M972 670q8 -4 10 6", "none", "#3a1a18", 2)
    # crate of records, bottom right
    K.box3(d, 1080, 650, 150, 80, 18, "#6a4a30", seed=12, sw=2.5)
    for i in range(12):
        x = 1088 + i * 11
        d.path("M%d 652l%d -%d" % (x, rr.choice((-2, 0, 2)), rr.randint(14, 26)), "none", rr.choice(("#3a2a2a", "#4a3a5a", "#5a3a2a", "#2a3a3a")), 9)
    d.path("M1080 660h150", "none", "#ffd890", 2, 0.25)
    # ---- the old window light on the floor (smaller, now secondary) + motes in the shaft
    L.under(d, "floor", lambda: L.window_patches(d, [(170, 560), (330, 520), (760, 640), (480, 700)], 2, 2, (250, 540), (620, 670),
                                                  "#ffb648", 0.5, 0.1, 0.3))
    L.ellipse_glow(d, 600, 360, 150, 110, "#ffcf80", 0.3)
    # ---- the ceiling is no longer a dead plane: plaster rose + cord of a removed light, hairline cracks,
    # a tea-coloured water stain, cobweb in the corner - all sinking into shadow away from the window
    d.ellipse(600, 92, 54, 14, "#e8dcc0", INK, 2)
    d.ellipse(600, 92, 36, 9, "none", "#b8a888", 2)
    d.path("".join("M%d 92l%d %d" % (600 + 30 * math.cos(a), 12 * math.cos(a), 4 * math.sin(a)) for a in [i * 0.785 for i in range(8)]), "none", "#a89878", 2)
    d.path("M600 92v34", "none", INK, 2)
    d.path("M594 126h12l-2 8h-8Z", "#6a5a4a", INK, 1.5)
    d.path("M300 40l40 18l26 -6l38 22M820 30l-30 24l10 20l-40 26M930 120l-50 10l-20 -8", "none", "#8a7a62", 1.6, 0.6)
    L.ellipse_glow(d, 900, 70, 120, 40, "#9a7040", 0.35)
    d.ellipse(900, 70, 90, 28, "none", "#8a6030", 2, 0.3)
    d.path("M1060 0l40 60M1060 0l60 30M1060 0l20 70M1072 18q20 6 34 6M1080 36q14 10 30 12", "none", "#efe6d4", 1.3, 0.5)
    # ---- local value design: dark ceiling + right half + near floor frame the one focal (window on the mantel)
    L.frame(d, [(0, 0), (1280, 0), (1280, 200), (0, 200)], "#24101c", 0.62, (0, 0), (0, 200), 0.0)
    # the window wall itself is contre-jour: dark around the bright sashes (drawn beneath the windows)
    L.under(d, "walls", lambda: L.frame(d, [(0, 0), (340, 172), (340, 452), (0, 720)], "#2a1410", 0.62, (0, 0), (340, 0), 0.25))
    L.frame(d, [(800, 0), (1280, 0), (1280, 720), (800, 720)], "#24101c", 0.0, (800, 0), (1280, 0), 0.5)
    L.frame(d, [(0, 600), (1280, 600), (1280, 720), (0, 720)], "#1e0e0a", 0.0, (0, 600), (0, 720), 0.4)
    L.focal(d, 600, 330, 260, "#fff0c8", 0.3)
    L.motes(d, 71, [(292, 176), (470, 226), (470, 452), (292, 398)], 50, "#fff3cf", 0.85)
    return dict(light=(560, 330), r=900, wop=0.2, cop=0.5, vig=0.6, vcx=600, vcy=360, bottom=0.34, dark=0.48, dark_col="#3a1a2e")


@_pre
def pre_workshop(d):
    """Workshop at sunset: the grid window throws its panes across the tool board and bench; the right
    end of the room drops into deep shadow; the clamp lamp makes a hot pool on the bench."""
    # ---- more workshop clutter on the walls and under the bench (bench top x 300..880 stays clear)
    # bar clamps hanging under the right-hand shelves
    for i, x in enumerate((1022, 1046, 1070, 1094)):
        L_ = 100 - i * 12
        d.path("M%d 392V%d" % (x, 392 + L_), "none", INK, 7)
        d.path("M%d 392V%d" % (x, 392 + L_), "none", "#9aa0a2", 4)
        d.path("M%d 400h18M%d %dh18" % (x - 4, x - 4, 392 + L_ - 14), "none", INK, 8)
        d.path("M%d 400h18M%d %dh18" % (x - 4, x - 4, 392 + L_ - 14), "none", ["#c84a3a", "#2f6f73", "#c9a24a", "#c84a3a"][i], 5)
    # coiled rope + a hand plane on a little ledge
    d.ellipse(1160, 440, 36, 42, "none", INK, 10)
    d.ellipse(1160, 440, 36, 42, "none", "#c8a870", 7)
    d.ellipse(1160, 444, 25, 30, "none", INK, 8)
    d.ellipse(1160, 444, 25, 30, "none", "#b8945a", 5)
    d.path("M1160 398v-10", "none", INK, 4)
    d.path("M1180 470q20 40 -4 60", "none", "#c8a870", 5)
    d.rect(1196, 410, 60, 8, "#7a4c30", INK, 2)
    d.path("M1204 410l6 -16h34l6 16Z", "#a06a40", INK, 2)
    d.path("M1222 394q4 -14 14 -10", "none", INK, 4)
    # shop apron + dustpan on hooks under the window
    d.path("M120 322l-28 18l6 150h66l6 -150l-28 -18", "#5f6a7a", INK, 3)
    d.path("M120 322v-8M100 360h44", "none", INK, 3)
    d.path("M98 410h46v34h-46Z", "none", "#4a5464", 2.5)
    d.path("M180 330h30l6 40h-42Z", "#c84a3a", INK, 2.5)
    d.path("M195 330v-20", "none", INK, 4)
    # paint tins + a jar of brushes under the bench
    for (x, c) in ((620, "#c9a24a"), (668, "#8fa58a"), (840, "#b84a3a")):
        d.path("M%d 600v-40h40v40Z" % (x - 20), c, INK, 2.5)
        d.ellipse(x, 560, 20, 5, "#9aa0a2", INK, 2)
        d.path("M%d 580h40" % (x - 20), "none", "#f4ead7", 6, 0.6)
    d.path("M880 600v-36h28v36Z", "#9fc0c8", INK, 2, op=0.9)
    d.path("M886 564l-6 -30M894 564l2 -34M902 564l8 -28", "none", "#7a4a2a", 3)
    L.shaft(d, [(70, 60), (370, 60)], [(560, 470), (980, 470)], "#ffd890", 0.14)
    # round 7: the window grid lands on the pegboard UNDER the hanging tools (they cast into it) and on the
    # bench top UNDER the lamp and vise
    L.under(d, "peg", lambda: L.window_patches(d, [(450, 120), (700, 150), (720, 330), (460, 320)], 4, 3, (450, 120), (720, 330),
                                                "#ffb040", 0.42, 0.12, 0.26))
    L.under(d, "bench", lambda: L.window_patches(d, [(500, 438), (820, 438), (900, 470), (540, 470)], 4, 1, (500, 438), (900, 470),
                                                  "#ffb040", 0.55, 0.12, 0.32))
    L.ellipse_glow(d, 380, 450, 220, 60, "#ffd890", 0.4)
    L.side_shade(d, 820, 0, 1280, 720, "#1e1626", 0.55, False)
    d.rect(0, 0, 1280, 120, d.lingrad([(0, L.DEEP, 0.4), (1, L.DEEP, 0)]))
    d.rect(0, 500, 1280, 220, d.lingrad([(0, L.DEEP, 0.1), (1, L.DEEP, 0.45)]))
    L.bloom(d, 220, 170, 200, "#fff0c8", 0.45, "#ffb060", 0.35)
    L.motes(d, 21, [(70, 60), (370, 60), (980, 470), (560, 470)], 60, "#fff3cf", 0.8)
    return dict(light=(240, 220), r=1050, wop=0.22, cop=0.45, vig=0.55, vcx=520, vcy=330, bottom=0.25)


@_pre
def pre_office(d):
    """Office late in the day, looking toward the window: the sun is behind the desk, so the desk front
    is backlit and dark, the blinds slice the light into bars across the desk top, the floor beside the
    desk and the side door; the window wall glows; the banker's lamp adds a small warm pool."""
    # ---- set dressing outside the decor slots: boxes + rolled maps on the bookcase, hat on the door hook,
    # a waste-paper basket by the desk
    K.box3(d, 168, 4, 70, 26, 10, "#c49a64", seed=3, sw=2, grain=False)
    K.box3(d, 182, -18, 50, 22, 8, "#b88a58", seed=4, sw=2, grain=False)
    for (x, c) in ((254, "#e8dcc0"), (270, "#d8c8a0"), (284, "#efe2c4")):
        d.path("M%d 30l26 -60" % x, "none", INK, 12)
        d.path("M%d 30l26 -60" % x, "none", c, 8)
    # desk front in its own shadow (backlit)
    d.rect(320, 476, 720, 226, L.DEEP, op=0.32)
    # bars across the desk top (falling toward the viewer, drifting left)
    # round 7: the blind bars lie on the desk top UNDER the typewriter, lamp and phone (which cast into them),
    # and on the floor under the desk/plant, instead of being stamped over the finished props
    def desk_bars():
        bars = ""
        for i in range(6):
            x0 = 380 + i * 105
            bars += poly([(x0, 446), (x0 + 56, 446), (x0 + 26, 474), (x0 - 30, 474)])
        d.path(bars, d.lingrad([(0, "#ffb848", 0.25), (1, "#ffc870", 0.6)], user=(380, 0, 1000, 0)))

    def floor_bars():
        bars = ""
        for i in range(5):
            y0 = 560 + i * 34
            bars += poly([(1040, y0), (1280, y0 - 20), (1280, y0 - 4), (1040, y0 + 18)])
        d.path(bars, d.lingrad([(0, "#ffb848", 0.0), (0.15, "#ffb848", 0.32), (1, "#ffb848", 0.1)], user=(1040, 0, 1280, 0)))
    L.under(d, "desktop", desk_bars)
    L.under(d, "floor", floor_bars)

    # window glow + bounce on the window wall, lamp pool
    L.bloom(d, 935, 230, 200, "#fff6dc", 0.5, "#ffc070", 0.4)
    L.ellipse_glow(d, 948, 460, 110, 30, "#ffd890", 0.5)
    L.bloom(d, 948, 404, 40, "#fff4d0", 0.6, "#ffd890", 0.3)
    L.side_shade(d, 0, 0, 330, 720, "#24140e", 0.6, True)
    # the side door, drawn properly after the shade: raised panels, worn edge, brass knob, and a coat + hat
    # hanging solid on the hook, with the blind bars falling across them
    pan = "M34 176L106 158V318L34 330ZM34 362L106 352V512L34 528Z"
    d.path(pan, "#3a2418", INK, 2.5)
    d.path("M36 178L104 161M36 364L104 354", "none", "#8a5a3a", 2, 0.7)
    d.path("M106 160V318M106 354V512", "none", "#1a0e08", 3, 0.6)
    d.circle(112, 346, 6, BRASS, INK, 2)
    d.circle(110, 344, 2, "#fff0c0")
    L.strokes(d, 22, 130, 120, 560, "#1a0e08", seed=5, n=10, op=0.3, sw=(2, 3), ang=(1.5, 1.6), length=(80, 200))
    bars = ""
    for i in range(6):
        y0 = 200 + i * 48
        bars += poly([(24, y0), (118, y0 - 26), (118, y0 - 8), (24, y0 + 20)])
    d.path(bars, d.lingrad([(0, "#ffb848", 0.1), (1, "#ffb848", 0.4)], user=(24, 0, 118, 0)))
    d.path("M96 228h14", "none", INK, 5)
    coat = "M102 232c-18 6 -30 30 -32 80l-6 150c14 8 44 8 60 0l-4 -150c0 -50 -6 -74 -18 -80Z"
    d.path(coat, "#a8804a", INK, 3.5)
    d.path("M102 236l-6 60M104 236l8 50M90 300c4 60 2 110 -4 162", "none", "#5a3e22", 3, 0.8)
    d.path("M108 238c4 40 8 120 6 224", "none", "#ffd890", 3, 0.6)
    d.path("M72 352q20 -8 46 -18M70 400q22 -8 48 -20M68 448q24 -8 50 -20", "none", "#ffc868", 9, 0.35)
    d.ellipse(100, 230, 38, 8, "#5a3e30", INK, 2.5)
    d.path("M76 230q4 -32 24 -32t24 32z", "#8a5a3e", INK, 3)
    d.path("M78 224q22 6 44 0", "none", "#a84a3a", 4)
    # wall_left slot (kept free for decor): a paler patch where a frame hung for years + its brass hook
    # (round 7: no pale "empty" rectangle in the wall_left slot - the wallpaper just runs on)
    # the back wall falls off away from the window (painted into the wall, beneath bookcase/corkboard/desk)
    L.under(d, "wall", lambda: d.rect(0, 0, 1280, 560, d.radgrad([(0, "#1a1008", 0), (0.35, "#1a1008", 0.12), (1, "#1a1008", 0.55)], 935, 230, 900)))
    d.rect(0, 0, 1280, 120, d.lingrad([(0, L.DEEP, 0.35), (1, L.DEEP, 0)]))
    d.rect(0, 540, 1280, 180, d.lingrad([(0, L.DEEP, 0.05), (1, L.DEEP, 0.4)]))
    L.motes(d, 31, [(830, 120), (1050, 120), (1000, 470), (560, 460)], 40, "#fff3cf", 0.7)
    # round 8: more lived-in dressing OUTSIDE the decor slots - picture rail + crown shadow, a light switch and
    # thermostat by the corkboard, a wall calendar under it (clear of the shelf and the corner), a stack of files and a
    # waste-paper basket on the floor at the left
    d.path("M300 82H1280", "none", "#3a2416", 6)
    d.path("M300 79H1280", "none", "#a8784a", 2, 0.8)
    d.rect(534, 300, 16, 26, "#e8dcc0", INK, 1.6, rx=2)
    d.path("M542 306v12", "none", INK, 2.4)
    d.circle(542, 352, 11, "#d8ccb0", INK, 1.6)
    d.circle(542, 352, 4, "#a84a3a")
    d.path("M606 296h64v74h-64Z", "#f2ead6", INK, 2)
    d.path("M606 308h64", "none", "#b8584a", 10)
    d.path("".join("M%d %dh8" % (612 + (i % 6) * 10, 328 + (i // 6) * 10) for i in range(24)), "none", "#7a6a58", 2.4)
    d.path("M638 296v-10", "none", INK, 2)
    for i, (w, c) in enumerate(((84, "#c8a878"), (78, "#8a5a3a"), (88, "#d8c8a0"), (80, "#5a6a7a"))):
        d.rect(176 - w / 2 + i * 3, 674 - i * 14, w, 14, c, INK, 2)
    d.path("M250 690l8 -56h44l8 56Z", "#5a4a3a", INK, 2.5)
    d.path("M262 640q18 -14 36 0", "none", "#e8dcc0", 8)
    d.path("M266 634l10 -10l6 8", "none", "#f4ecd8", 4)
    # the window is THE light: hot core, a volumetric fall toward the desk, everything else drops off
    L.bloom(d, 935, 225, 150, "#fffbea", 0.7, "#ffd080", 0.45)
    L.fade_poly(d, [(830, 340), (1040, 340), (1060, 470), (640, 470)], "#ffe6b0", (935, 340), (800, 470), 0.28, 0.04)
    d.rect(0, 0, 1280, 720, d.radgrad([(0.25, "#1a0c08", 0), (0.65, "#1a0c08", 0.25), (1, "#1a0c08", 0.6)], 935, 240, 950))
    L.frame(d, [(0, 0), (560, 0), (560, 720), (0, 720)], "#1a1018", 0.4, (0, 0), (560, 0), 0.0)
    return dict(light=(900, 240), r=1050, wop=0.2, cop=0.42, vig=0.55, vcx=680, vcy=330, bottom=0.2)


@_pre
def pre_estate_attic(d):
    """Attic: one hot fan window, a solid slab of sun down to the boards, everything else in deep
    brown-violet gloom with warm bounce on the rafters near the window."""
    # more stored things in the gloom: crates with a lampshade, a stack of chairs' legs, a suitcase pile
    K.box3(d, 30, 560, 120, 80, 18, "#9a7a50", seed=5, sw=2.5)
    K.box3(d, 50, 500, 90, 60, 14, "#a8885a", seed=6, sw=2.5)
    d.path("M70 486l10 -40h50l10 40Z", "#d8b0a0", INK, 2.5)
    d.path("M92 446v-10h16v10", "none", INK, 2)
    K.suitcase(d, 520, 470, 0.9, TAN, w=110, h=44)
    K.suitcase(d, 528, 428, 0.8, OXBLOOD, w=96, h=40)
    K.hatbox(d, 540, 392, 0.7, "#8fa58a")
    d.path("M790 470l20 -120M840 470l-6 -120M800 410h40M796 440h44", "none", INK, 7)
    d.path("M790 470l20 -120M840 470l-6 -120M800 410h40M796 440h44", "none", "#8a5a3b", 4)
    L.side_shade(d, 0, 0, 470, 720, "#1c1424", 0.55, True)
    L.side_shade(d, 810, 0, 1280, 720, "#1c1424", 0.5, False)
    d.rect(0, 0, 1280, 160, d.lingrad([(0, L.DEEP, 0.5), (1, L.DEEP, 0)]))
    # round 7: the fan window is projected onto the boards as a crisp, stretched half-sunburst (spokes and
    # hub ring in shadow), laid UNDER the trunk, horse and dress form, which stand in it and cut it
    import math as _m

    def fan_pt(a, r):          # window angle a (0..pi), radius r (0..1) -> floor point (low sun: stretched)
        return (640 + 140 * r * _m.cos(a) * (1 + 0.45 * r), 492 + 165 * r * _m.sin(a))

    def fan():
        d.path("M0 720L470 470H810L1280 720Z", "#140a10", op=0.4)       # boards outside the light sink
        arc = [fan_pt(_m.pi * k / 24, 1.0) for k in range(25)]
        sh = [(fan_pt(0, 0)[0] + 155, 492)] + arc + [(fan_pt(0, 0)[0] - 155, 492)]
        d.path(poly(sh), d.lingrad([(0, "#ffd890", 0.9), (1, "#ffa848", 0.75)], user=(0, 492, 0, 700)))
        L.reg(sh)
        inner = [fan_pt(_m.pi * k / 24, 0.82) for k in range(25)]
        d.path(poly([(640 + 120, 492)] + inner + [(640 - 120, 492)]), "#fff2c8", op=0.35)
        # spokes + hub of the window in shadow on the floor
        sp = ""
        for a in (0.0, _m.pi / 4, _m.pi / 2, 3 * _m.pi / 4, _m.pi):
            p0 = fan_pt(a, 0.36); p1 = fan_pt(a, 1.02)
            sp += "M%s %sL%s %s" % (f(p0[0]), f(p0[1]), f(p1[0]), f(p1[1]))
        d.path(sp, "none", "#3a1e14", 9, 0.55)
        hub = [fan_pt(_m.pi * k / 12, 0.38) for k in range(13)]
        d.path(poly(hub, closed=False), "none", "#3a1e14", 9, 0.55)
        d.path("M%s 494H%s" % (f(640 - 160), f(640 + 160)), "none", "#3a1e14", 10, 0.5)
    L.under(d, "floor", fan)
    # contact shadows so the stored things sit ON the boards
    for (x, y, rx) in ((300, 640, 118), (560, 612, 80), (740, 594, 36), (900, 548, 96), (1031, 600, 46), (88, 560, 66), (575, 470, 62)):
        d.ellipse(x, y + 2, rx, 7, "#140a08", op=0.55)
    # a slab of sunlit air from the window to its floor shape (faint, edges match the floor sunburst)
    L.fade_poly(d, [(562, 352), (718, 352), (845, 620), (435, 620)], "#ffe6b0", (640, 352), (640, 650), 0.16, 0.0)
    L.bloom(d, 640, 320, 160, "#fffaf0", 0.65, "#ffcc70", 0.45)
    L.motes(d, 33, [(560, 300), (720, 300), (700, 640), (360, 640)], 90, "#fff3cf", 0.9)
    return dict(light=(640, 330), r=820, wop=0.22, cop=0.45, vig=0.6, vcx=640, vcy=380, bottom=0.2)


@_pre
def pre_diner(d):
    """Diner at golden hour: sun through the booth windows on the right lays long bright panes over the
    checker floor and the counter front; the counter side and ceiling are cooler and darker."""
    rr = random.Random(5)
    # ---- round 6: a darker ceiling so the pendants glow; a lived-in counter and booths
    d.path("M0 0H1280V60L1100 120L960 200H500L0 110Z", d.lingrad([(0, "#140e12", 0.72), (1, "#1a1418", 0.35)]))
    d.path("M0 110L500 200H960L1280 60", "none", "#140e12", 8, 0.25)

    def cup(x, y, s=1.0, col="#f4efe4"):
        d.path("M%s %sl%s %sh%sl%s -%sZ" % (f(x - 9 * s), f(y - 14 * s), f(2 * s), f(14 * s), f(14 * s), f(2 * s), f(14 * s)), col, INK, 1.6)
        d.path("M%s %sq%s 0 %s %s" % (f(x + 9 * s), f(y - 11 * s), f(7 * s), f(2 * s), f(8 * s)), "none", INK, 1.6)
        d.ellipse(x, y - 14 * s, 9 * s, 2.5 * s, "#4a2a18")
        d.ellipse(x, y + 1, 14 * s, 3 * s, col, INK, 1.4)

    def plate(x, y, s=1.0, food=None):
        d.ellipse(x, y, 22 * s, 6 * s, "#f4efe4", INK, 1.6)
        d.ellipse(x, y, 14 * s, 3.5 * s, "none", "#c8c0b0", 1.2)
        if food == "pie":
            d.path("M%s %sl%s -%sl%s %sZ" % (f(x - 10 * s), f(y), f(14 * s), f(10 * s), f(6 * s), f(10 * s)), "#e8b860", INK, 1.4)
        elif food == "crumbs":
            dots(d, [(x - 6 * s, y - 1), (x + 4 * s, y), (x, y - 2)], "#b08040", 3 * s)
        elif food == "fries":
            d.path("".join("M%s %sl%s -%s" % (f(x - 8 * s + i * 4 * s), f(y - 1), f(rr.uniform(-2, 2) * s), f(rr.uniform(6, 11) * s)) for i in range(5)), "none", "#e8b040", 2.6 * s)

    def napkins(x, y, s=1.0):
        d.path("M%s %sh%sv-%sh-%sZ" % (f(x - 10 * s), f(y), f(20 * s), f(18 * s), f(20 * s)), "#b8c0c8", INK, 1.6)
        d.path("M%s %sh%s" % (f(x - 6 * s), f(y - 18 * s), f(12 * s)), "none", "#ffffff", 3 * s)
        d.path("M%s %sv-%s" % (f(x - 7 * s), f(y - 2), f(14 * s)), "none", "#ffffff", 2, 0.6)
    # counter (left, receding): patrons' leftovers + a folded paper
    plate(250, 470, 1.2, "pie"); cup(300, 455, 1.15)
    cup(420, 412, 0.9); plate(380, 425, 0.95, "crumbs")
    napkins(470, 398, 0.8); plate(505, 390, 0.75, "fries")
    d.path("M180 498l58 -12l22 10l-58 12Z", "#e8e0cc", INK, 1.6)
    d.path("M190 500l40 -8M196 504l40 -8", "none", "#8a8070", 1.4)
    # booth tables (right): dishes, cups, napkin dispensers
    napkins(912, 392, 0.75); cup(930, 394, 0.7)
    napkins(1026, 428, 0.9); plate(1062, 432, 0.9, "fries"); cup(1090, 426, 0.85)
    d.path("M996 432l26 -4", "none", "#c8c0b0", 2)
    # floor: scuffed checker settles darker toward the viewer
    d.path("M300 460H960L1280 720H200Z", d.lingrad([(0, "#1a1014", 0), (1, "#1a1014", 0.35)]))
    L.strokes(d, 300, 470, 1000, 710, "#2a1a14", seed=9, n=24, op=0.12, sw=(3, 7), ang=(-0.2, 0.2), length=(40, 120))
    # round 7: each window's pane pattern projected onto the checker floor along the sun direction, laid
    # UNDER the booths, stools and counter (they stand in it and cut it); the floor around stays dark
    C = Cam(700, 330, 487)
    FY, XR = -1.6, 3.2

    def floor_sun():
        # the checker settles a full value darker first (the floor is not lit by anything but the panes)
        C.quad(d, [(-3.7, FY, 0.55), (XR, FY, 0.55), (XR, FY, 6.2), (-3.7, FY, 6.2)], "#1a0e10", None, op=0.42)
        for (z0, z1) in ((1.0, 2.4), (2.6, 3.9), (4.1, 5.8)):
            def proj(y, z):
                t = (y - FY)
                return C.p(XR - t * 1.45, FY, z - t * 0.25)
            q = [proj(1.2, z1), proj(1.2, z0), proj(-0.35, z0), proj(-0.35, z1)]
            q = [(max(-40, min(1320, x)), min(760, y)) for x, y in q]
            a = ((q[2][0] + q[3][0]) / 2, (q[2][1] + q[3][1]) / 2)
            b = ((q[0][0] + q[1][0]) / 2, (q[0][1] + q[1][1]) / 2)
            L.window_patches(d, q, 2, 2, a, b, "#ffb04a", 0.62, 0.1, 0.38)
    L.under(d, "floor", floor_sun)
    L.bloom(d, 1150, 280, 200, "#fff4dc", 0.45, "#ffb060", 0.35)
    L.reg([(966, 205), (1052, 182), (1052, 330), (966, 330)])
    L.reg([(1098, 150), (1280, 100), (1280, 330), (1098, 330)])
    L.reg([(604, 282), (812, 282), (812, 344), (604, 344)])
    # ---- ceiling set-dressing: exposed duct with grilles, a slow ceiling fan, acoustic tile seams
    d.path("M0 40L520 150", "none", "#1a1214", 34, 0.5)
    d.path("M0 40L520 150", "none", "#8a9a9a", 26)
    d.path("M0 32L520 142", "none", "#c8d4d0", 3, 0.6)
    d.path("".join("M%d %dl0 26" % (x, 40 + x * 0.21 - 12) for x in range(40, 520, 60)), "none", "#4a5a5a", 2)
    for (x, y) in ((180, 78), (380, 120)):
        d.rect(x - 22, y + 10, 44, 12, "#3a4646", INK, 1.6)
    fx, fy = 820, 92
    d.path("M%d 0V%d" % (fx, fy), "none", INK, 4)
    d.ellipse(fx, fy + 6, 16, 8, "#7a6a5a", INK, 2)
    for (dx, dy) in ((-120, -8), (110, 14), (-30, 22), (36, -12)):
        d.path("M%d %dL%d %dL%d %dZ" % (fx, fy + 6, fx + dx, fy + 6 + dy - 6, fx + dx, fy + 6 + dy + 6), "#5a4636", INK, 2)
    d.path("M560 120L1280 0M600 160L1280 50M700 180L1280 100", "none", "#0e1a1c", 2, 0.35)
    # ---- value design: counter side (left) in shadow, ceiling dark, near floor dark; ONE focal = the sun
    # in the booth windows and their pane pattern on the floor
    L.frame(d, [(0, 0), (780, 0), (780, 720), (0, 720)], "#1a0c10", 0.72, (0, 0), (780, 0), 0.0)
    d.rect(0, 0, 1280, 230, d.lingrad([(0, L.DEEP, 0.6), (1, L.DEEP, 0)]))
    L.frame(d, [(0, 600), (1280, 600), (1280, 720), (0, 720)], "#1a0c0a", 0.0, (0, 600), (0, 720), 0.45)
    L.focal(d, 1120, 300, 280, "#fff0c8", 0.3)
    for (x, y) in ((578, 215), (626, 262), (952, 272), (1095, 245)):
        L.bloom(d, x, y, 60, "#fff4d0", 0.45, "#ffd890", 0.25)
    # round 8: one strong local focal light. The ceiling is a warm dark (no teal void, the soffit beam sinks
    # into it), the counter side falls a full step into shadow, and the low sun through the booth windows
    # pours a hot shaft onto the near booth table and down onto the floor panes it projects.
    d.path("M0 0H1280V60L1100 120L960 200H500L0 110Z", "#24140e", op=0.6)
    L.frame(d, [(0, 0), (720, 0), (720, 720), (0, 720)], "#160a0e", 0.55, (0, 0), (720, 0), 0.0)
    L.shaft(d, [(1098, 150), (1280, 100)], [(930, 460), (1280, 520)], "#ffe0a0", 0.12)
    L.bloom(d, 1050, 410, 170, "#fff6dc", 0.6, "#ffb860", 0.4)
    d.path("M996 424L1120 416M970 470L1118 450", "none", "#fff2c8", 3, 0.75)
    d.path("M1118 320V560M948 330V520", "none", "#ffd890", 4, 0.55)
    return dict(light=(1100, 300), r=1100, wop=0.2, cop=0.4, vig=0.5, vcx=700, vcy=360, bottom=0.28, dark=0.36, dark_col="#20141e")


@_post
def post_mall_exterior(d):
    """Golden hour on the Magpie's Nest: low sun from the right rakes across the brick, the old oak on
    the left throws a dappled shadow over the west end of the facade, and every post, planter and the
    sandwich board stretches a long shadow to the left along the sidewalk."""
    # facade: warm raking light from the right, cool shadow on the left (clipped to the building)
    bld = "M135 73H400L505 5L610 73H875V115H860V530H150V115H135Z"
    d.begin(clip=d.clip(bld))
    d.rect(135, 0, 740, 530, d.lingrad([(0, L.COOL, 0.5), (0.5, L.COOL, 0.1), (1, "#ffb050", 0.25)], 0, 0, 1, 0))
    # soft shadow of the oak's canopy over the west end (feathered blobs)
    r = random.Random(5)
    for _ in range(9):
        x = r.uniform(140, 420); y = r.uniform(60, 420)
        L.ellipse_glow(d, x, y, r.uniform(70, 120), r.uniform(40, 70), L.COOL, 0.32)
    d.end()
    # long shadows on the sidewalk (to the left)
    for (x, y, w, L_) in ((1000, 600, 16, 520), (652, 598, 90, 260), (930, 534, 40, 200), (145, 534, 40, 160)):
        L.fade_poly(d, [(x - w / 2, y), (x + w / 2, y), (x - L_, y + 12), (x - L_ - w * 0.6, y + 4)], L.DEEP, (x, y), (x - L_, y), 0.5, 0.05)
    # the sage building catches the sun on its right edge; sun bloom behind it
    L.bloom(d, 1140, 320, 160, "#fff4d8", 0.7, "#ffb860", 0.45)
    d.path("M1088 250V530", "none", "#ffd890", 6, 0.7)
    d.path("M872 120V530", "none", "#ffd890", 4, 0.5)
    # warm glow spilling from the shop windows onto the pavement
    L.ellipse_glow(d, 300, 545, 170, 26, "#ffd080", 0.45)
    L.ellipse_glow(d, 715, 545, 170, 26, "#ffd080", 0.45)
    # street + lower third darker and calmer
    d.rect(0, 600, 1280, 120, d.lingrad([(0, L.DEEP, 0.15), (1, L.DEEP, 0.5)]))
    L.side_shade(d, 0, 0, 220, 720, L.DEEP, 0.4, True)
    # round 7 local value design: the building's shadow side (the low sun is behind the right) and the
    # street in the shade of the facade form the big darks around the sunlit gap on the right
    L.frame(d, [(0, 0), (900, 0), (900, 720), (0, 720)], "#2a1208", 0.45, (0, 0), (900, 0), 0.0)
    L.frame(d, [(0, 560), (1280, 560), (1280, 720), (0, 720)], "#1a0c08", 0.15, (0, 560), (0, 720), 0.6)
    L.focal(d, 1130, 300, 260, "#fff2cc", 0.25)
    d.rect(0, 0, 1280, 720, d.radgrad([(0.5, L.DEEP, 0), (1, L.DEEP, 0.4)], 760, 340, 820))
    # round 8: ONE strong local focal - the shop's display windows and open door, lamps already lit inside,
    # glowing hot in the shade of the facade and spilling long warm light over the sidewalk toward us.
    # The upper facade, cornice and sky corner sink a value step so the eye drops to the shopfront.
    d.begin(clip=d.clip(bld))
    d.rect(135, 0, 740, 432, d.lingrad([(0, "#2a1010", 0.5), (0.7, "#2a1010", 0.2), (1, "#1a0a08", 0.45)], 0, 0, 0, 1))
    d.end()
    for (x, y, r_) in ((296, 490, 130), (506, 486, 90), (716, 490, 130)):
        L.bloom(d, x, y, r_, "#fff2c8", 0.32, "#ffb860", 0.22)
    for (x, rx) in ((296, 190), (506, 110), (716, 190)):
        L.ellipse_glow(d, x, 560, rx, 34, "#ffc870", 0.4)
    d.path("M182 436H410M602 436H830", "none", "#fff0c0", 3, 0.7)


@_post
def post_night_street(d):
    """Night street, round 7: its own composition - a closer, eye-level framing on the lamp-lit corner (the
    mall's lit shop window, the clapboard shop and the street lamp), not the daytime frame relit. The lamp
    is a halo + a pool on the wet pavement + light on the nearby clapboard, and the wet pavement carries
    broken vertical reflections of the lit windows and the lamp instead of flat trapezoids."""
    S, TX, TY = 1.35, -448, -120
    d.body = ['<g transform="matrix(%s 0 0 %s %s %s)">' % (S, S, TX, TY)] + d.body + ['</g>']

    def T(x, y):
        return (x * S + TX, y * S + TY)
    d.rect(0, 0, 1280, 720, "#0e1428", op=0.28)
    lx, ly = T(1160, 244)
    # lamp: hot head, a soft round halo in the damp air, light raking the clapboard beside it
    L.ellipse_glow(d, lx - 120, ly + 160, 170, 220, "#ffdca0", 0.22)
    d.circle(lx, ly, 260, d.radgrad([(0, "#ffe6b0", 0.35), (0.25, "#ffd890", 0.14), (1, "#ffd890", 0)], lx, ly, 260))
    L.bloom(d, lx, ly, 70, "#fff6dc", 0.85, "#ffd890", 0.45)
    # the pool on the pavement around the lamp foot (squashed ellipse, hot core)
    px, py = lx, 690
    L.ellipse_glow(d, px, py, 300, 46, "#ffe0a0", 0.5)
    L.ellipse_glow(d, px, py, 150, 22, "#fff0c8", 0.5)
    # lit windows: warm spill on the pavement right under them
    for (x0, w) in ((600, 230), (900, 160)):
        cx, cy = T(x0 + w / 2, 540)
        L.ellipse_glow(d, cx, cy + 30, w * S * 0.55, 30, "#ffcf7a", 0.45)
    # wet-pavement reflections: broken vertical streaks under every light source
    rr = random.Random(5)
    for (cx, col, wd, top) in ((T(715, 0)[0], "#ffcf7a", 120, 655), (T(980, 0)[0], "#ffcf7a", 80, 655), (lx, "#fff0c8", 30, 700),
                               (T(632, 0)[0], "#ffe0a8", 24, 660)):
        st = ""
        y = top
        while y < 724:
            for _ in range(2):
                x = cx + rr.uniform(-wd / 2, wd / 2)
                st += "M%s %sh%s" % (f(x), f(y), f(rr.uniform(4, 18)))
            y += rr.uniform(5, 11)
        d.path(st, "none", col, 2, 0.35)
    # foreground: a dark cast-iron bench silhouette (lower left, calm under the dialogue box) rim-lit by the moon
    d.path("M-10 652L330 646L334 664L-10 672Z", "#0c0e18", INK, 4)
    d.path("M-10 684L350 678L352 694L-10 702Z", "#0c0e18", INK, 4)
    d.path("M30 700V730M300 690V730M40 672V690M290 664V684", "none", "#0c0e18", 12)
    d.path("M-10 651L330 645M-10 683L350 677", "none", "#9ab0e0", 2, 0.5)
    d.path("M330 646C352 640 360 660 352 678", "none", "#0c0e18", 10)
    # round 8: the reflections are proper wet-street streaks - a soft vertical glow under each light, then
    # the broken highlights on top
    for (cx, w, h, col) in ((T(715, 0)[0], 90, 70, "#ffcf7a"), (T(980, 0)[0], 60, 60, "#ffcf7a"), (lx, 26, 40, "#fff0c8")):
        L.ellipse_glow(d, cx, 690, w, h, col, 0.35)
    rr2 = random.Random(9)
    for (cx, wd) in ((T(715, 0)[0], 110), (T(980, 0)[0], 70), (lx, 22)):
        st = ""
        y = 652
        while y < 724:
            x = cx + rr2.uniform(-wd / 2, wd / 2)
            st += "M%s %sh%s" % (f(x), f(y), f(rr2.uniform(8, 26)))
            y += rr2.uniform(3, 7)
        d.path(st, "none", "#fff2cc", 3, 0.55)
    # the flower planter under the lamp: a designed dark silhouette with lamp-lit blooms, not a hazy smear
    d.path("M1000 720L1016 668H1290V720Z", "#0c0e18", INK, 4)
    d.path("M1016 668H1290", "none", "#ffd890", 3, 0.7)
    fr = random.Random(4)
    mass = ""
    for i in range(15):
        x = 1024 + i * 18 + fr.uniform(-6, 6)
        r_ = fr.uniform(16, 26)
        y = 662 - fr.uniform(0, 26)
        mass += "M%s %sa%s %s 0 1 0 %s 0a%s %s 0 1 0 %s 0Z" % (f(x - r_), f(y), f(r_), f(r_), f(2 * r_), f(r_), f(r_), f(-2 * r_))
    d.path(mass, "#121a1a")
    d.path(mass, "none", "#5a6a4a", 2, 0.35)
    for i in range(22):
        x = 1030 + fr.uniform(0, 250)
        y = 640 - fr.uniform(0, 40) + abs(x - 1117) * 0.05
        c = fr.choice(("#e8a0a8", "#f0c860", "#f2ece0", "#e0788a"))
        rr_ = fr.uniform(3.5, 6)
        d.circle(x, y, rr_, c, op=0.85 - abs(x - 1117) / 600)
        d.circle(x - 1, y - 1.5, rr_ * 0.45, "#fff6dc", op=0.6)
    # the moon: shaded sphere (terminator, maria), a cool halo, not a flat disc
    mx, my, mr = T(1080, 110)[0], T(1080, 110)[1], 34 * S
    d.rect(0, 0, 1280, 720, d.radgrad([(0, "#c8d4ff", 0.22), (0.3, "#8a9ad8", 0.08), (1, "#8a9ad8", 0)], mx, my, mr * 5))
    d.begin(clip=d.clip("M%s %sa%s %s 0 1 0 %s 0a%s %s 0 1 0 %s 0Z" % (f(mx - mr), f(my), f(mr), f(mr), f(2 * mr), f(mr), f(mr), f(-2 * mr))))
    for (dx, dy, rx, ry) in ((-12, -10, 12, 9), (8, 4, 14, 10), (-4, 16, 9, 6), (16, -14, 6, 5)):
        d.ellipse(mx + dx, my + dy, rx, ry, "#a8a090", op=0.45)
    d.circle(mx - mr * 0.55, my + mr * 0.35, mr * 1.05, "#1e2a52", op=0.38)
    d.end()
    d.rect(0, 470, 1280, 250, d.lingrad([(0, "#05070f", 0), (1, "#05070f", 0.4)]))
    d.rect(0, 0, 1280, 720, d.radgrad([(0.5, "#05070f", 0), (1, "#05070f", 0.5)], 760, 330, 820))


@_post
def post_town_map(d):
    """Hand-made aging on the parchment: fold creases, tea and coffee stains, foxing, light hatching on
    the hills, and a warm desk-lamp falloff (bright upper left, darker lower right)."""
    # loose watercolour washes over the land (breaks up the flat parchment fills)
    r = random.Random(21)
    for _ in range(14):
        x = r.uniform(80, 1200); y = r.uniform(170, 660)
        L.ellipse_glow(d, x, y, r.uniform(80, 180), r.uniform(50, 110), r.choice(["#8fa58a", "#c9a24a", "#a8b880", "#c08a5a"]), 0.16)
    # hatched shade on the lee side of the ridge line at the top
    hs = ""
    for x in range(40, 1240, 14):
        y0 = 100 + 18 * math.sin(x / 70.0) + 10 * math.sin(x / 23.0)
        hs += "M%d %dl10 22" % (x, y0)
    d.path(hs, "none", "#6a4a30", 1.4, 0.3)
    # fold creases (light ridge + dark valley)
    d.path("M427 30V690M853 30V690M30 360H1250", "none", "#5a3a20", 3, 0.16)
    d.path("M430 30V690M856 30V690M30 363H1250", "none", "#fff6e0", 2, 0.3)
    # stains: a coffee ring + tea blooms + foxing specks
    d.ellipse(205, 610, 62, 54, "none", "#8a5a30", 5, 0.16)
    d.ellipse(205, 610, 58, 50, "none", "#6a4020", 1.6, 0.25)
    d.path("M150 590q20 -30 60 -20", "none", "#8a5a30", 3, 0.12)
    for (x, y, rx, ry) in ((1150, 250, 70, 46), (560, 640, 90, 40), (90, 160, 50, 70)):
        L.ellipse_glow(d, x, y, rx, ry, "#a8783e", 0.22)
    L.specks(d, 40, 40, 1240, 680, "#7a5030", seed=12, n=120, op=0.25, sw=2.4)
    # desk lamp: warm from upper left, falloff to the lower right
    d.rect(0, 0, 1280, 720, d.radgrad([(0, "#ffe6a8", 0.25), (0.5, "#ffe6a8", 0.05), (1, "#ffe6a8", 0)], 300, 120, 700))
    d.rect(0, 0, 1280, 720, d.radgrad([(0.4, "#2a1408", 0), (1, "#2a1408", 0.4)], 360, 200, 1200))
