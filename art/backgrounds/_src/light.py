"""Round-4 painterly lighting toolkit (used by scenes4.py).

The aim is a painted VN-background value structure instead of an evenly lit vector kit:
  * one dominant light per scene, with saturated warm light shapes (window patches, shafts, pools)
  * cool, darker shadow masses (violet-brown) on the side away from the light, so golden hour
    reads as a temperature contrast and not a beige grade
  * atmospheric haze between depth layers
  * hand-made texture: loose brush strokes, scuffs and stains that break up flat fills

Everything is plain SVG (paths, linear/radial gradients, opacity, clip paths) so ThorVG renders it.
"""
import math
import random

from props import f, mix
from kit import poly

WARM = "#ffc46a"      # saturated golden-hour light
HOT = "#fff1c4"       # core of a light patch / bloom
COOL = "#2a2340"      # violet-brown shadow tint
DEEP = "#1d120c"      # deepest warm shadow


# ---- round 6: light carving. Every light shape drawn through this module (patches, pane patterns, shafts,
# scallops, blooms, lamp pools) is recorded here in screen space; finish() then lays a whole value step of
# cool darkness over the frame EXCEPT inside those shapes (nested single-hole clips = complement of the
# union), feathered over 3 rings, so light is carved out of shadow instead of painted on top of beige.
LIGHTS = []
RECORD = [True]


def reg(pts, k=1.0):
    if RECORD[0] and len(pts) >= 3:
        LIGHTS.append(scale_pts(pts, k) if k != 1.0 else list(pts))


GLOWS = []


def reg_ellipse(x, y, rx, ry, n=16):
    """Round lights are not cut as holes (the rings would band); after the darkness pass they get a soft
    radial lift instead, so their halo reads as light spilling out of shadow."""
    if RECORD[0] and rx * ry > 900:
        GLOWS.append((x, y, rx, ry))


def _area(pts):
    return sum(pts[i][0] * pts[(i + 1) % len(pts)][1] - pts[(i + 1) % len(pts)][0] * pts[i][1] for i in range(len(pts))) / 2


def grow(pts, px):
    """Push every vertex px away from the centroid (a cheap, roughly uniform offset for convex shapes)."""
    c = centroid(pts)
    out = []
    for x, y in pts:
        dx, dy = x - c[0], y - c[1]
        n = math.hypot(dx, dy) or 1.0
        k = max(0.2, (n + px) / n)
        out.append((c[0] + dx * k, c[1] + dy * k))
    return out


def carve(d, op=0.3, col="#1c1426", rings=((70, 0.22), (34, 0.26), (0, 0.26), (-22, 0.26)), area=(0, 0, 1280, 720)):
    """Darken everything outside the recorded light shapes (see LIGHTS)."""
    x0, y0, x1, y1 = area
    frame = [(x0 - 4, y0 - 4), (x1 + 4, y0 - 4), (x1 + 4, y1 + 4), (x0 - 4, y1 + 4)]
    fa = _area(frame)
    shapes, seen = [], set()
    for p in LIGHTS:
        key = tuple((int(a) // 6, int(b) // 6) for a, b in p)
        if abs(_area(p)) > 3000 and key not in seen:
            seen.add(key)
            shapes.append(p)
    for k, w in rings:
        n = 0
        for pts in shapes:
            h = grow(pts, k)
            if (_area(h) > 0) == (fa > 0):
                h = h[::-1]
            d.begin(clip=d.clip(poly(frame) + poly(h)))
            n += 1
        d.rect(x0, y0, x1 - x0, y1 - y0, col, op=op * w)
        for _ in range(n):
            d.end()
    seen = set()
    for (x, y, rx, ry) in GLOWS:
        key = (int(x) // 8, int(y) // 8, int(rx) // 8)
        if key in seen:
            continue
        seen.add(key)
        R = max(rx, ry) * 1.25
        g = d.radgrad([(0, "#ffe2b0", min(0.5, op * 1.1)), (0.3, "#ffcf90", op * 0.45), (1, "#ffcf90", 0)], x, y, R)
        d.circle(x, y, R, g)


def lerp(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)


def centroid(pts):
    return (sum(p[0] for p in pts) / len(pts), sum(p[1] for p in pts) / len(pts))


def scale_pts(pts, k, c=None):
    c = c or centroid(pts)
    return [(c[0] + (p[0] - c[0]) * k, c[1] + (p[1] - c[1]) * k) for p in pts]


def soft(d, pts, col, op, k=(1.06, 1.0, 0.92), weights=(0.3, 0.35, 0.35)):
    """Feathered shape: the polygon drawn at a few scales so its edge falls off instead of cutting."""
    for kk, w in zip(k, weights):
        d.path(poly(scale_pts(pts, kk)), col, op=op * w)


def fade_poly(d, pts, col, a, b, op0, op1=0.0, mid=None):
    """Polygon filled with col whose opacity runs op0 at point a to op1 at point b."""
    stops = [(0, col, op0)]
    if mid:
        stops.append((mid[0], col, mid[1]))
    stops.append((1, col, op1))
    d.path(poly(pts), d.lingrad(stops, user=(a[0], a[1], b[0], b[1])))


def patch(d, pts, a, b, col=WARM, op=0.55, core=HOT, core_op=0.35):
    """A sun patch on a surface (floor or wall): warm fill that fades from a to b, with a hot core."""
    reg(pts)
    fade_poly(d, pts, col, a, b, op, op * 0.25, mid=(0.55, op * 0.7))
    if core_op:
        inner = scale_pts(pts, 0.82)
        fade_poly(d, inner, core, a, b, core_op, 0.0)


def window_patches(d, quad, cols, rows, a, b, col=WARM, op=0.5, bar=0.12, core_op=0.3):
    """Projected window light: the quad (p0 p1 p2 p3 = top-left, top-right, bottom-right, bottom-left
    in window space) split into cols x rows panes with a gap (bar) for the mullions."""
    p0, p1, p2, p3 = quad
    reg(list(quad))

    def at(u, v):
        top = lerp(p0, p1, u); bot = lerp(p3, p2, u)
        return lerp(top, bot, v)
    out = ""
    inner = ""
    for i in range(cols):
        for j in range(rows):
            u0 = (i + bar / 2) / cols; u1 = (i + 1 - bar / 2) / cols
            v0 = (j + bar / 2) / rows; v1 = (j + 1 - bar / 2) / rows
            out += poly([at(u0, v0), at(u1, v0), at(u1, v1), at(u0, v1)])
            m = 0.18
            inner += poly([at(u0 + m / cols, v0 + m / rows), at(u1 - m / cols, v0 + m / rows),
                           at(u1 - m / cols, v1 - m / rows), at(u0 + m / cols, v1 - m / rows)])
    g = d.lingrad([(0, col, op), (0.6, col, op * 0.75), (1, col, op * 0.35)], user=(a[0], a[1], b[0], b[1]))
    d.path(out, g)
    if core_op:
        g2 = d.lingrad([(0, HOT, core_op), (1, HOT, 0)], user=(a[0], a[1], b[0], b[1]))
        d.path(inner, g2)


def shaft(d, src, dst, col="#ffe6a8", op=0.22):
    op *= 0.5   # round 7: air shafts are a whisper, the light lives on the surfaces
    """Volumetric light shaft: src is the light opening edge (2 pts), dst the far edge (2 pts)."""
    pts = [src[0], src[1], dst[1], dst[0]]
    if op >= 0.1:
        reg(pts, 0.96)
    a = lerp(src[0], src[1], 0.5); b = lerp(dst[0], dst[1], 0.5)
    d.path(poly(pts), d.lingrad([(0, col, op), (0.5, col, op * 0.55), (1, col, 0)], user=(a[0], a[1], b[0], b[1])))


def bloom(d, x, y, r, col=HOT, op=0.7, warm=WARM, wop=0.35):
    """Glow around a light source: hot core + wide warm halo."""
    reg_ellipse(x, y, r * 0.8, r * 0.8)
    d.circle(x, y, r * 2.2, d.radgrad([(0, warm, wop), (0.4, warm, wop * 0.35), (1, warm, 0)], x, y, r * 2.2))
    d.circle(x, y, r, d.radgrad([(0, col, op), (0.5, col, op * 0.4), (1, col, 0)], x, y, r))


def ellipse_glow(d, x, y, rx, ry, col=WARM, op=0.4):
    """Elliptical glow (lamp pool on a floor/table) via a scaled radial gradient."""
    reg_ellipse(x, y, rx * 0.8, ry * 0.8)
    g = d.radgrad([(0, col, op), (0.55, col, op * 0.45), (1, col, 0)], 0, 0, 1)
    d.add('<ellipse cx="%s" cy="%s" rx="%s" ry="%s" fill="%s"/>' % (f(x), f(y), f(rx), f(ry), g))


def mass(d, pts, col=COOL, op=0.4, a=None, b=None, op1=None):
    """A big shadow mass. With a/b the opacity ramps (soft terminator)."""
    if a is None:
        d.path(poly(pts), col, op=op)
    else:
        fade_poly(d, pts, col, a, b, op, op if op1 is None else op1)


def side_shade(d, x0, x1, y0, y1, col=COOL, op=0.4, from_left=True):
    """Shadow tint fading horizontally (the side of the frame away from the light)."""
    pts = [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]
    if from_left:
        fade_poly(d, pts, col, (x0, 0), (x1, 0), op, 0)
    else:
        fade_poly(d, pts, col, (x1, 0), (x0, 0), op, 0)


def haze(d, x0, y0, x1, y1, col="#ffdca0", op=0.3, cx=None, cy=None, r=None):
    """Atmospheric perspective: a radial warm veil centred on the light, over the far layers."""
    cx = (x0 + x1) / 2 if cx is None else cx
    cy = (y0 + y1) / 2 if cy is None else cy
    r = r or max(x1 - x0, y1 - y0) * 0.7
    d.rect(x0, y0, x1 - x0, y1 - y0, d.radgrad([(0, col, op), (0.6, col, op * 0.45), (1, col, 0)], cx, cy, r))


def strokes(d, x0, y0, x1, y1, col, seed=1, n=40, op=0.12, sw=(6, 16), ang=(-0.25, 0.25), length=(40, 140), clip=None):
    """Loose dry-brush strokes: breaks up flat fills so walls and floors read hand painted."""
    r = random.Random(seed)
    s = ""
    for _ in range(n):
        x = r.uniform(x0, x1); y = r.uniform(y0, y1)
        a = r.uniform(*ang); L = r.uniform(*length)
        dx = math.cos(a) * L; dy = math.sin(a) * L
        bend = r.uniform(-0.15, 0.15) * L
        s += "M%d %dq%d %d %d %d" % (x, y, dx / 2 - math.sin(a) * bend, dy / 2 + math.cos(a) * bend, dx, dy)
    w = (sw[0] + sw[1]) / 2
    if clip:
        d.begin(clip=clip)
    d.path(s, "none", col, w, op)
    if clip:
        d.end()


def specks(d, x0, y0, x1, y1, col, seed=1, n=60, op=0.35, sw=2.0):
    r = random.Random(seed)
    s = "".join("M%d %dh%d" % (r.uniform(x0, x1), r.uniform(y0, y1), r.choice((1, 2, 3))) for _ in range(n))
    d.path(s, "none", col, sw, op)


def motes(d, seed, pts_area, n=30, col="#fff3cf", op=0.8):
    """Dust motes inside a polygon-ish area (bounding box sampled, kept inside via clip)."""
    r = random.Random(seed)
    x0 = min(p[0] for p in pts_area); x1 = max(p[0] for p in pts_area)
    y0 = min(p[1] for p in pts_area); y1 = max(p[1] for p in pts_area)
    cid = d.clip(poly(pts_area))
    d.begin(clip=cid)
    big = "".join("M%d %dh.5" % (r.uniform(x0, x1), r.uniform(y0, y1)) for _ in range(n // 3))
    small = "".join("M%d %dh.5" % (r.uniform(x0, x1), r.uniform(y0, y1)) for _ in range(n))
    d.path(small, "none", col, 2.2, op * 0.6)
    d.path(big, "none", col, 3.6, op)
    d.end()


FORCE_VEIL = [False]
COOL_K = [0.55]


# ---- round 7: build light INTO the scene instead of stamping it on top.
def mark(d, name):
    """Remember the current body position: later under(d, name, ...) draws are inserted here, i.e. beneath
    every prop drawn after the mark (so floor/wall light lands on the surface, never across furniture)."""
    if not hasattr(d, "marks"):
        d.marks = {}
    d.marks[name] = len(d.body)


def under(d, name, draw):
    i = d.marks[name]
    saved = d.body
    d.body = []
    draw()
    new = d.body
    d.body = saved
    d.body[i:i] = new
    n = len(new)
    for k, v in list(d.marks.items()):
        if v > i or (v == i and k != name):
            d.marks[k] = v + n
    d.marks[name] = i + n


def frame(d, pts, col="#1a0d08", op=0.6, a=None, b=None, op1=None):
    """A big dark framing shape (near wall, ceiling, foreground mass), warm-black so it stays saturated."""
    if a is not None:
        fade_poly(d, pts, col, a, b, op, op if op1 is None else op1)
    else:
        d.path(poly(pts), col, op=op)


def focal(d, x, y, r, col="#fff0c8", op=0.35):
    """One value-1 lift on the focal spot (additive-looking warm radial)."""
    d.circle(x, y, r, d.radgrad([(0, col, op), (0.45, col, op * 0.45), (1, col, 0)], x, y, r))


def vignette(d, cx, cy, r, op=0.55, col=DEEP, inner=0.45):
    d.rect(0, 0, 1280, 720, d.radgrad([(inner, col, 0), (0.8, col, op * 0.5), (1, col, op)], cx, cy, r))


def grade(d, light=(640, 300), r=900, warm=WARM, wop=0.16, cool="#2a1208", cop=0.3, bottom=0.25):
    """Final colour grade: warm wash from the light position, cool falloff away from it, and a
    slightly darker, calmer lower third under the dialogue box."""
    lx, ly = light
    d.rect(0, 0, 1280, 720, d.radgrad([(0, warm, wop), (0.5, warm, wop * 0.4), (1, warm, 0)], lx, ly, r))
    d.rect(0, 0, 1280, 720, d.radgrad([(0.35, cool, 0), (1, cool, cop)], lx, ly, r * 1.25))
    if bottom:
        d.rect(0, 470, 1280, 250, d.lingrad([(0, DEEP, 0), (1, DEEP, bottom)]))


def finish(d, seed, light=(640, 300), r=900, wop=0.16, cop=0.3, vig=0.5, vcx=None, vcy=None, bottom=0.22,
           grain_op=0.06, dark=0.34, dark_col="#1c1426", rings=None):
    import kit as K
    # round 7: no global darkening veil any more (it greyed every frame); value structure is designed
    # locally per scene (framing darks + one focal light), see frame()/focal().
    dark = 0 if not FORCE_VEIL[0] else dark
    cop = cop * COOL_K[0]
    wop = wop * 0.5
    if dark and (LIGHTS or GLOWS):
        if rings:
            carve(d, dark, dark_col, rings)
        else:
            carve(d, dark, dark_col)
    grade(d, light, r, wop=wop, cop=cop, bottom=bottom)
    K.paper_grain(d, seed, op=grain_op)
    vignette(d, vcx if vcx is not None else 640, vcy if vcy is not None else 360, 820, vig)


# ===================================================================== reusable stock "clusters"
# A cluster is a short run of shelf stock (about 0.6 m) drawn ONCE into <defs> in local units
# (200 units = 1 m, baseline y = 0, x from 0 to 120), then stamped many times with <use> and an affine
# matrix. Placed cluster by cluster along a receding shelf, the affine error stays tiny, so dense,
# detailed shelves cost ~70 bytes per stamp.
UNIT = 200.0
CW = 120.0


def capture(d, draw):
    """Run draw() and return the SVG of what it added (compacted), without adding it to the body."""
    saved = d.body
    d.body = []
    RECORD[0] = False
    draw()
    RECORD[0] = True
    d.compact()
    out = "".join(d.body)
    d.body = saved
    return out


def define_cluster(d, draw):
    gid = d.uid("u")
    body = capture(d, draw)
    d.defs.append('<g id="%s">%s</g>' % (gid, body))
    return gid


def stamp(d, gid, m, op=None):
    """<use> with matrix m = (a, b, c, d, e, f)."""
    a = '<use href="#%s" transform="matrix(%s)"' % (gid, " ".join(f(round(v, 3 if i < 4 and abs(v) < 0.5 else 2 if i < 4 else 1)) for i, v in enumerate(m)))
    if op is not None and op < 1:
        a += ' opacity="%s"' % f(op)
    d.add(a + "/>")


def stamp_flat(d, gid, x, y, s, flip=False):
    """Front-facing stamp: baseline-left at (x, y), scale s (1 unit -> s px)."""
    if flip:
        stamp(d, gid, (-s, 0, 0, s, x + CW * s, y))
    else:
        stamp(d, gid, (s, 0, 0, s, x, y))


def stamp_plane(d, gid, cam, X, Y, z0, z1, flip=False, upright=0.5, sc=1.0):
    """Stamp a cluster on the receding plane X (perpendicular to the view), baseline at height Y,
    stretched from depth z0 to z1 (local x 0..CW maps to z0..z1)."""
    p0 = cam.p(X, Y, z0)
    p1 = cam.p(X, Y, z1)
    zm = (z0 + z1) / 2
    pm = cam.p(X, Y, zm); pu = cam.p(X, Y + 0.1, zm)
    # vertical: 0.1 m world = 20 units
    cx = (pu[0] - pm[0]) / -20.0; cy = (pu[1] - pm[1]) / -20.0
    if upright <= 0:      # flat on the plane (paintings, posters): full perspective shear
        ax = (p1[0] - p0[0]) / CW; ay = (p1[1] - p0[1]) / CW
        if flip:
            stamp(d, gid, (-ax, -ay, cx, cy, p1[0], p1[1]))
        else:
            stamp(d, gid, (ax, ay, cx, cy, p0[0], p0[1]))
        return
    # pieces stay upright (no shear) and are only partly foreshortened, so they read as objects
    # standing on the shelf rather than decals on the wall
    ax = (p1[0] - p0[0]) / CW
    sgn = 1 if ax >= 0 else -1
    ax = sgn * max(abs(ax), abs(cy) * upright)
    ax *= sc; cy *= sc
    w = ax * CW
    xs = (p0[0] + p1[0]) / 2 - w / 2
    if flip:
        stamp(d, gid, (-ax, 0, 0, cy, xs + w, pm[1]))
    else:
        stamp(d, gid, (ax, 0, 0, cy, xs, pm[1]))


FRONT = ["teapot", "jug", "clock", "camera", "crock", "ginger", "truck", "decanter", "phone", "gourd", "oillamp", "boxradio", "urn"]


def make_clusters(d, K, rng, n=6, kinds=None, books=0.3, max_h=110, s=1.2, front=1.0):
    """n packed shelf clusters in local cluster units: a back row (books / tall pieces) filling the
    whole width, then a front row of smaller pieces overlapping it, so shelves read crammed."""
    ids = []
    allk = list(kinds or K.PROP_FNS.keys())
    used_front = []        # each front-row "hero" piece appears in at most one cluster where possible
    for i in range(n):
        r = random.Random(rng.random())

        def draw(r=r):
            # back row
            x = r.uniform(-4, 4)
            last = None
            while x < CW - 10:
                if r.random() < books and last != "books":
                    w = min(r.uniform(30, 55), CW - x)
                    K.book_row(d, x, 0, s * 0.85, r, maxw=w / (s * 0.85), lean=True)
                    x += w + r.uniform(0, 4)
                    last = "books"
                    continue
                ks = [k for k in allk if k != last and K.HEIGHT[k] * s <= max_h and K.WIDTH[k] * s * 0.7 <= CW - x + 6]
                if not ks:
                    break
                k = r.choice(ks)
                w = K.WIDTH[k] * s
                K.PROP_FNS[k](d, x + w / 2, 0, s, r)
                x += w * 0.85 + r.uniform(-4, 3)
                last = k
            # darken the back row a touch (it sits deeper in the shelf)
            d.rect(-10, -max_h - 10, CW + 20, max_h + 10, "#2a1408", op=0.12)
            # front row: one or two small, colourful pieces (rotated across clusters for variety)
            ks = [k for k in FRONT if k in allk or kinds is None]
            x = r.uniform(6, 40)
            for j in range(r.choice((1, 1, 2))):
                k = r.choice([q for q in ks if q not in used_front] or ks)
                used_front.append(k)
                w = K.WIDTH[k] * s * front
                if x + w > CW + 6:
                    break
                K.PROP_FNS[k](d, x + w / 2, 4, s * front, r)
                x += w + r.uniform(10, 30)
        ids.append(define_cluster(d, draw))
    return ids


def define_painting(d, K, kind, style, seed, w=60, h=46):
    """A framed painting as a reusable symbol (local units, bottom-left at 0,0)."""
    return define_cluster(d, lambda: K.painting(d, 0, -h, w, h, kind, style, seed))


def scallop(d, x, y, w=150, h=380, col="#ffd590", op=0.45, hot=HOT, hop=0.4):
    """Classic spotlight scallop thrown on a wall by a light just above it (x, y = fixture)."""
    def shape(k):
        return ("M%s %sC%s %s %s %s %s %sQ%s %s %s %sC%s %s %s %s %s %sZ" % (
            f(x - 14 * k), f(y), f(x - w * 0.45 * k), f(y + h * 0.18), f(x - w * 1.05 * k), f(y + h * 0.6), f(x - w * 0.85 * k), f(y + h * k),
            f(x), f(y + h * (1 + 0.16 * k)), f(x + w * 0.85 * k), f(y + h * k),
            f(x + w * 1.05 * k), f(y + h * 0.6), f(x + w * 0.45 * k), f(y + h * 0.18), f(x + 14 * k), f(y)))
    reg([(x - 14, y), (x + 14, y), (x + w * 0.9, y + h * 0.6), (x + w * 0.5, y + h * 0.95), (x, y + h * 1.05),
         (x - w * 0.5, y + h * 0.95), (x - w * 0.9, y + h * 0.6)])
    g = d.lingrad([(0, col, op), (0.55, col, op * 0.6), (1, col, 0)], user=(x, y, x, y + h * 1.1))
    d.path(shape(1.08), g, op=0.5)
    d.path(shape(0.94), g)
    ellipse_glow(d, x, y + h * 0.14, w * 0.32, h * 0.16, hot, hop)
