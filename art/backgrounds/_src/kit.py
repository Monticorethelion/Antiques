"""Round-3 background kit: consistent golden-hour lighting, materials and a varied prop library.

Lighting model: every scene sets kit.SUN = +1 (light from the left, shadows fall right) or -1.
Props are drawn with 3 tones (base, core shadow on the side away from the light, a highlight
stroke) plus a warm rim on the lit edge, and every object gets a cast shadow in the same
direction (cast_wall for things standing against a wall/shelf, cast_floor for floor objects).

All props: bottom-centre anchor (x, y), scale s (1.0 ~ a 50-60 px tall shelf object).
"""
import math
import random

from props import (Doc, smooth, poly, INK, f, PAPER, PAPER_D, WOOD, WOOD_D, BRASS, SAGE, TEAL, ROSE, PLUM,
                   NIGHT, GLOW, mix, shade)

SUN = 1           # +1 light from the left (shadows to the right), -1 from the right
SHADOW = "#2a1408"
RIM = "#ffe2a0"

OXBLOOD = "#7a3a32"; FOREST = "#3f5a45"; NAVY = "#2f4058"; TAN = "#b08a5a"; MUSTARD = "#c49a3a"
CREAM = "#efe2c4"; DELFT = "#3f5f8a"; CELADON = "#9fbfa8"; AMBER = "#d9963a"; BOTTLE = "#5f8a6a"
SPINES = [OXBLOOD, FOREST, NAVY, TAN, MUSTARD, PLUM, TEAL, "#8a4a3a", "#5a6a4a", CREAM, "#9a6a8a", "#4a3a2a"]


def poly(pts, closed=True):
    """Compact polygon path (no separators where a minus sign can do the job)."""
    out = "M" + "L".join("%s %s" % (f(p[0]), f(p[1])) for p in pts) + ("Z" if closed else "")
    return out.replace(" -", "-")


class KDoc(Doc):
    """Doc with round joins/caps set once on the root (smaller files)."""

    def path(self, d, fill="none", stroke=None, sw=4, op=None, extra=""):
        a = '<path d="%s"' % d
        if fill != "#000000":
            a += ' fill="%s"' % fill
        if stroke:
            a += ' stroke="%s" stroke-width="%s"' % (stroke, f(sw))
        if op is not None and op < 1:
            a += ' opacity="%s"' % f(round(op, 2))
        self.add(a + extra + "/>")

    def rect(self, x, y, w, h, fill, stroke=None, sw=3, op=None, rx=0):
        if rx:
            return Doc.rect(self, x, y, w, h, fill, stroke, sw, op, rx)
        self.path(("M%s %sh%sv%sh%sZ" % (f(x), f(y), f(w), f(h), f(-w))).replace(" -", "-"), fill, stroke, sw, op)

    def svg(self):
        from svglib import minify_svg
        self.compact()
        return minify_svg('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d" '
                          'stroke-linejoin="round" stroke-linecap="round">' % (self.w, self.h, self.w, self.h)
                          + ("<defs>" + "".join(self.defs) + "</defs>" if self.defs else "")
                          + "".join(self.body) + "</svg>")


def _r(v):
    return int(round(v))


def sm(pts, closed=True, t=1.0):
    """Compact Catmull-Rom -> relative cubic path (integer coords); straight L between sharp points."""
    n = len(pts)
    Q = [(_r(p[0]), _r(p[1])) for p in pts]
    sharp = [len(p) > 2 and p[2] == 'c' for p in pts]
    out = "M%d %d" % Q[0]
    cx, cy = Q[0]
    rng = range(n) if closed else range(n - 1)
    k = t / 6.0
    for i in rng:
        p0 = Q[(i - 1) % n] if (closed or i > 0) else Q[i]
        p1 = Q[i]; p2 = Q[(i + 1) % n]
        p3 = Q[(i + 2) % n] if (closed or i + 2 < n) else p2
        if p2 == p1:
            continue
        if sharp[i] and sharp[(i + 1) % n]:
            out += "l%d %d" % (p2[0] - cx, p2[1] - cy)
        else:
            c1 = p1 if sharp[i] else (p1[0] + (p2[0] - p0[0]) * k, p1[1] + (p2[1] - p0[1]) * k)
            c2 = p2 if sharp[(i + 1) % n] else (p2[0] - (p3[0] - p1[0]) * k, p2[1] - (p3[1] - p1[1]) * k)
            out += "c%d %d %d %d %d %d" % (_r(c1[0]) - cx, _r(c1[1]) - cy, _r(c2[0]) - cx, _r(c2[1]) - cy, p2[0] - cx, p2[1] - cy)
        cx, cy = p2
    out = out.replace(" -", "-")
    if closed:
        out += "Z"
    return out


def P(x, y, s, pts):
    return [(x + p[0] * s, y + p[1] * s) + tuple(p[2:]) for p in pts]


def define(d, dd):
    """Put a path in <defs> once; draw it many times with use()."""
    i = d.uid("p")
    d.defs.append('<path id="%s" d="%s"/>' % (i, dd))
    return i


def use(d, i, fill="none", stroke=None, sw=3, op=None):
    a = '<use href="#%s" fill="%s"' % (i, fill)
    if stroke:
        a += ' stroke="%s" stroke-width="%s"' % (stroke, f(sw))
    if op is not None and op < 1:
        a += ' opacity="%s"' % f(round(op, 2))
    d.add(a + "/>")


def shaded(d, dd, base, shades=(), sw=2.5, stroke=INK):
    """Like Doc.shaded but stores the silhouette once (fill + outline via <use>)."""
    i = define(d, dd)
    use(d, i, base)
    if shades:
        cid = d.clip(dd)
        d.begin(clip=cid)
        for sh in shades:
            d.path(sh[0], sh[1], op=(sh[2] if len(sh) > 2 else None))
        d.end()
    if stroke:
        use(d, i, "none", stroke, sw)


def dots(d, pts, col, w, op=None):
    """Round dots as zero-length round-capped strokes (very compact)."""
    if pts:
        d.path("".join("M%s %sh.5" % (f(a), f(b)) for a, b in pts), "none", col, w, op)


# ===================================================================== lighting
def cast_wall(d, x, y, w, h, op=0.2, k=0.32):
    """Soft shadow an object of footprint width w / height h throws on the wall behind it."""
    o = SUN * h * k
    pts = [(x - w / 2 + SUN * 3, y, 'c'), (x + w / 2 + SUN * 3, y, 'c'), (x + w / 2 + o, y - h * 0.8),
           (x + o * 0.9, y - h * 0.98), (x - w / 2 + o, y - h * 0.8)]
    d.path(sm(pts), SHADOW, op=op)


def cast_floor(d, x, y, w, L, op=0.24, rise=0.22, grad=False):
    """Long low-sun shadow on the floor from a footprint centred at x (width w) at baseline y.
    Always feathered toward its far end, and never thinner than a tenth of its length (thin hard slivers read
    as rendering glitches across rugs)."""
    if abs(rise) < 0.1:
        rise = 0.1 if rise >= 0 else -0.1
    grad = True
    pts = [(x - w / 2, y), (x + w / 2, y), (x + w / 2 + SUN * L, y - L * rise), (x - w / 2 + SUN * L * 0.82, y - L * rise)]
    if SUN < 0:
        pts = [(x + w / 2, y), (x - w / 2, y), (x - w / 2 - L, y - L * rise), (x + w / 2 - L * 0.82, y - L * rise)]
    if grad:
        g = d.lingrad([(0, SHADOW, op * 1.1), (1, SHADOW, 0)], user=(x, y, x + SUN * L, y - L * rise))
        d.path(poly(pts), g)
    else:
        d.path(poly(pts), SHADOW, op=op)
    d.ellipse(x, y, w * 0.55, max(3, w * 0.07), SHADOW, op=op * 1.4)


def light_pool(d, pts, col="#ffe2a0", op=0.3):
    import light as L
    L.reg(pts)
    g = d.lingrad([(0, col, op), (1, col, op * 0.25)], user=(pts[0][0], pts[0][1], pts[2][0], pts[2][1]))
    d.path(poly(pts), g)


BEAM_K = 0.45   # round 7: volumetric beams were a milky veil over whole rooms; keep them as a whisper


def beam(d, pts, col="#fff0c0", op=0.16):
    op *= BEAM_K
    # fade from the middle of the source edge (pts 0-1) to the middle of the far edge (pts 2-3), so the
    # beam has no hard-edged corner left over where it meets the floor
    a = ((pts[0][0] + pts[1][0]) / 2, (pts[0][1] + pts[1][1]) / 2)
    b = ((pts[2][0] + pts[3][0]) / 2, (pts[2][1] + pts[3][1]) / 2)
    if op >= 0.1:
        import light as L
        L.reg(pts, 0.96)
    g = d.lingrad([(0, col, op), (0.75, col, op * 0.2), (1, col, 0)], user=(a[0], a[1], b[0], b[1]))
    d.path(poly(pts), g)


def glow(d, x, y, r, col=GLOW, op=0.6):
    if op >= 0.3 and r >= 30:
        import light as L
        L.reg_ellipse(x, y, r * 0.6, r * 0.6)
    d.circle(x, y, r, d.radgrad([(0, col, op), (1, col, 0)], x, y, r))


def paper_grain(d, seed=7, n=380, op=0.08):
    """Low-opacity paper grain + fibres over the whole frame (DESIGN.md §3), as a 320x240 tile reused via <use>."""
    r = random.Random(seed)
    tw, th = 320, 240
    m = n // 12
    g1 = "".join("M%d %dh%d" % (r.uniform(0, tw), r.uniform(0, th), r.choice((1, 2, 3))) for _ in range(m))
    g2 = "".join("M%d %dh.5" % (r.uniform(0, tw), r.uniform(0, th)) for _ in range(m // 2))
    g3 = ""
    for _ in range(5):
        x = r.uniform(0, tw); y = r.uniform(0, th); a = r.uniform(0, 6.28); L = r.uniform(8, 22)
        g3 += "M%d %dq%d %d %d %d" % (x, y, L * 0.5 * math.cos(a) + 3, L * 0.5 * math.sin(a) - 3, L * math.cos(a), L * math.sin(a))
    tid = d.uid("t")
    d.defs.append('<g id="%s"><path d="%s" stroke="%s" stroke-width="1.5" opacity="%s" fill="none"/><path d="%s" stroke="#fff4dc" stroke-width="2" opacity="%s" fill="none"/>'
                  '<path d="%s" stroke="%s" stroke-width="1" opacity="%s" fill="none"/></g>' % (tid, g1, INK, f(op), g2, f(min(1, op * 1.6)), g3, INK, f(op * 0.8)))
    out = ""
    for j in range(3):
        for i in range(4):
            # alternate tile flips so the repeat is not visible
            if (i + j) % 2:
                out += '<use href="#%s" transform="translate(%d %d) scale(-1 1)"/>' % (tid, (i + 1) * tw, j * th)
            else:
                out += '<use href="#%s" x="%d" y="%d"/>' % (tid, i * tw, j * th)
    d.add(out)


def corners(d, op=0.5, col="#24120a"):
    """Darker vignette pulled into the corners (elliptical, keeps centre clean)."""
    d.rect(0, 0, 1280, 720, d.radgrad([(0.5, col, 0), (0.82, col, op * 0.45), (1, col, op)], 640, 380, 760))


def warm_grade(d, op=0.18, top="#ffb070", bottom="#7a3a20"):
    d.rect(0, 0, 1280, 720, d.lingrad([(0, top, op), (0.55, top, 0), (1, bottom, op * 0.8)]))


HOOK = None      # round 4: per-scene lighting pass (set by gen_bgs.py); returns kwargs for light.finish


def finish(d, seed=3, vig=0.5, grain_op=0.07, grade=0.16):
    if HOOK is not None:
        import light as L
        kw = HOOK(d) or {}
        L.finish(d, seed, **kw)
        return
    if grade:
        warm_grade(d, grade)
    paper_grain(d, seed, op=grain_op)
    corners(d, vig)


# ===================================================================== materials
def grain_lines(d, x, y, w, h, col, seed=1, n=None, op=0.35, sw=1.4, vertical=False):
    """Wavy wood grain inside a rect, plus the odd knot."""
    r = random.Random(seed)
    n = n or max(2, int((w if vertical else h) / 9))
    s = ""
    for i in range(n):
        if vertical:
            xx = x + (i + r.uniform(0.2, 0.8)) * w / n
            y0 = y + r.uniform(0, h * 0.3); y1 = y + h - r.uniform(0, h * 0.3)
            a = r.uniform(-3, 3)
            s += "M%s %sC%s %s %s %s %s %s" % (f(xx), f(y0), f(xx + a), f(y0 + (y1 - y0) * 0.33), f(xx - a), f(y0 + (y1 - y0) * 0.66), f(xx + a * 0.5), f(y1))
        else:
            yy = y + (i + r.uniform(0.2, 0.8)) * h / n
            x0 = x + r.uniform(0, w * 0.25); x1 = x + w - r.uniform(0, w * 0.25)
            a = r.uniform(-2.5, 2.5)
            s += "M%s %sC%s %s %s %s %s %s" % (f(x0), f(yy), f(x0 + (x1 - x0) * 0.33), f(yy + a), f(x0 + (x1 - x0) * 0.66), f(yy - a), f(x1), f(yy + a * 0.5))
    if w * h > 6000 and r.random() < 0.7:
        kx = x + r.uniform(0.2, 0.8) * w; ky = y + r.uniform(0.2, 0.8) * h
        s += "M%s %sa5 2.5 0 1 0 0.1 0" % (f(kx - 5), f(ky))
    d.path(s, "none", col, sw, op)


def board(d, x, y, w, h, col, seed=1, sw=2.5, vertical=False, bevel=True, stroke=INK):
    """A wooden board/panel: 3 tones, grain, bevel highlight on the lit edge."""
    d.rect(x, y, w, h, col)
    grain_lines(d, x + 2, y + 2, w - 4, h - 4, shade(col, 0.35), seed, vertical=vertical, op=0.4)
    if bevel:
        d.rect(x, y + h - min(5, h * 0.25), w, min(5, h * 0.25), shade(col, 0.3), op=0.7)
        d.path("M%s %sh%s" % (f(x + 3), f(y + 2.5), f(w - 6)), "none", shade(col, -0.45), 2, op=0.8)
        if SUN > 0:
            d.path("M%s %sv%s" % (f(x + 2.5), f(y + 3), f(h - 6)), "none", shade(col, -0.4), 2, op=0.6)
        else:
            d.path("M%s %sv%s" % (f(x + w - 2.5), f(y + 3), f(h - 6)), "none", shade(col, -0.4), 2, op=0.6)
    if stroke:
        d.rect(x, y, w, h, "none", stroke, sw)


def box3(d, x, y, w, h, depth, col, seed=1, sw=3, side=None, grain=True, top_col=None):
    """Front face (x,y,w,h) + top face receding by depth + a side face on the shadow side."""
    side = SUN if side is None else side
    dx = -side * depth * 0.5
    top = [(x, y), (x + w, y), (x + w + dx, y - depth), (x + dx, y - depth)]
    d.path(poly(top), top_col or shade(col, -0.25), INK, sw)
    if grain:
        grain_lines(d, min(x, x + dx) + 4, y - depth + 2, w - 8, depth - 3, shade(col, 0.1), seed + 5, n=max(1, int(depth / 8)), op=0.3)
    if side > 0:
        sp = [(x + w, y), (x + w + dx, y - depth), (x + w + dx, y + h - depth), (x + w, y + h)]
    else:
        sp = [(x, y), (x + dx, y - depth), (x + dx, y + h - depth), (x, y + h)]
    if dx:
        d.path(poly(sp), shade(col, 0.3), INK, sw)
    if grain:
        board(d, x, y, w, h, col, seed, sw)
    else:
        d.rect(x, y, w, h, col, INK, sw)
    d.path("M%s %sh%s" % (f(x + 3), f(y + 1.5), f(w - 6)), "none", RIM, 2.5, op=0.7)


def plank_floor(d, y0, y1, vpx, cols=(WOOD, "#93623f", "#7f5235"), n=None, seed=3, x0=None, x1=None, join=True, k=0.16, bw=105):
    """Perspective floorboards with per-board tone, joints, grain and nail dots.
    k = far-edge width / near-edge width (smaller = deeper room). Boards cover the full frame width."""
    r = random.Random(seed)
    H = y1 - y0
    if x0 is None:
        x0 = vpx - (vpx + 40) / k
    if x1 is None:
        x1 = vpx + (1320 - vpx) / k
    if n is None:
        n = max(8, int((x1 - x0) / bw))
    def vis(i):
        xa = x0 + (x1 - x0) * i / n; xb = x0 + (x1 - x0) * (i + 1) / n
        ta = vpx + (xa - vpx) * k; tb = vpx + (xb - vpx) * k
        return not (max(xb, tb) < -10 or min(xa, ta) > 1290)
    for i in range(n):
        xa = x0 + (x1 - x0) * i / n; xb = x0 + (x1 - x0) * (i + 1) / n
        ta = vpx + (xa - vpx) * k; tb = vpx + (xb - vpx) * k
        c = cols[r.randrange(len(cols))]
        if vis(i):
            d.path(poly([(ta, y0), (tb, y0), (xb, y1), (xa, y1)]), c)
    # seams
    s = ""
    for i in range(n + 1):
        xb = x0 + (x1 - x0) * i / n
        if vis(min(i, n - 1)) or (i > 0 and vis(i - 1)):
            s += "M%s %sL%s %s" % (f(vpx + (xb - vpx) * k), f(y0), f(xb), f(y1))
    d.path(s, "none", INK, 1.8, op=0.55)
    # grain + butt joints
    s = ""; sj = ""; nails = []
    for i in range(n):
        if not vis(i):
            r.random(); continue
        for _ in range(2):
            t = r.uniform(0.05, 1)
            u = r.uniform(0.25, 0.75)
            yy = y0 + H * t
            kk = k + (1 - k) * t
            xa = x0 + (x1 - x0) * (i + u) / n
            xc = vpx + (xa - vpx) * kk
            L = 8 + 40 * t
            s += "M%s %sl%s %s" % (f(xc), f(yy), f((xa - vpx) * 0.05 * t), f(L))
        if join:
            t = r.uniform(0.15, 0.95)
            yy = y0 + H * t; kk = k + (1 - k) * t
            xa = vpx + (x0 + (x1 - x0) * i / n - vpx) * kk; xb2 = vpx + (x0 + (x1 - x0) * (i + 1) / n - vpx) * kk
            sj += "M%s %sL%s %s" % (f(xa), f(yy), f(xb2), f(yy))
            nails += [(xa + (xb2 - xa) * 0.3, yy + 3 + 4 * t), (xa + (xb2 - xa) * 0.7, yy + 3 + 4 * t)]
    d.path(s, "none", shade(cols[0], 0.4), 1.4, op=0.45)
    d.path(sj, "none", INK, 1.8, op=0.5)
    if n < 40:
        dots(d, nails, INK, 3, 0.45)
    d.rect(0, y0, 1280, H, d.lingrad([(0, SHADOW, 0.35), (0.3, SHADOW, 0), (1, "#ffd9a0", 0.08)]))


def brick_wall(d, x, y, w, h, col, seed=1, bw=38, bh=15, mortar=None, op=1):
    r = random.Random(seed)
    d.rect(x, y, w, h, mortar or mix(col, PAPER_D, 0.45))
    tones = [col, shade(col, 0.12), shade(col, -0.12), shade(col, 0.22)]
    paths = ["", "", "", ""]
    yy = y; row = 0
    while yy < y + h:
        xx = x - (bw / 2 if row % 2 else 0)
        while xx < x + w:
            a = max(x, xx + 1.5); b = min(x + w, xx + bw - 1.5)
            if b > a:
                paths[r.randrange(4)] += "M%s %sH%sv%sH%sZ" % (f(a), f(yy + 1.5), f(b), f(bh - 3), f(a))
            xx += bw
        yy += bh; row += 1
    for p, c in zip(paths, tones):
        d.path(p, c, op=op if op < 1 else None)


def corrugated(d, x, y, w, h, col, pitch=14, op=0.5):
    d.rect(x, y, w, h, col)
    s = ""; s2 = ""
    xx = x
    while xx < x + w:
        s += "M%s %sv%s" % (f(xx + pitch * 0.25), f(y), f(h))
        s2 += "M%s %sv%s" % (f(xx + pitch * 0.7), f(y), f(h))
        xx += pitch
    d.path(s, "none", shade(col, -0.35), pitch * 0.28, op)
    d.path(s2, "none", shade(col, 0.28), pitch * 0.3, op)


def stripes_wall(d, x, y, w, h, base, col, pitch=46, width=14, op=0.3):
    d.rect(x, y, w, h, base)
    s = "".join("M%s %sv%s" % (f(xx), f(y), f(h)) for xx in range(int(x) + 10, int(x + w), pitch))
    d.path(s, "none", col, width, op)


def dot_grid(d, x, y, w, h, pitch, col, r=2.2, op=0.7):
    """Pegboard-style hole grid via a reused row (cheap)."""
    rid = d.uid("r")
    n = int(w / pitch)
    d.defs.append('<path id="%s" d="%s"/>' % (rid, "".join("M%d 0h.5" % (i * pitch) for i in range(n))))
    out = '<g fill="none" stroke="%s" stroke-width="%s" opacity="%s">' % (col, f(r), f(op))
    yy = y
    while yy < y + h:
        out += '<use href="#%s" x="%d" y="%d"/>' % (rid, x, yy)
        yy += pitch
    d.add(out + "</g>")


def damask(d, x, y, w, h, col, pitch=64, op=0.22):
    """Repeating lily-diamond motif via nested <use> (motif -> row -> rows): tiny file cost."""
    mid = d.uid("m")
    d.defs.append('<path id="%s" d="M0 -12c6 8 6 14 0 20c-6 -6 -6 -12 0 -20zm-12 16c6 0 10 2 12 6c-6 0 -10 -2 -12 -6zm24 0c-6 0 -10 2 -12 6c6 0 10 -2 12 -6z"/>' % mid)
    rid = d.uid("r")
    n = int(w / pitch) + 2
    d.defs.append('<g id="%s">%s</g>' % (rid, "".join('<use href="#%s" x="%d"/>' % (mid, i * pitch) for i in range(n))))
    out = '<g fill="%s" opacity="%s">' % (col, f(op))
    row = 0
    yy = y + pitch / 2
    while yy < y + h:
        out += '<use href="#%s" x="%d" y="%d"/>' % (rid, x + (pitch / 2 if row % 2 else 0), yy)
        yy += pitch * 0.6; row += 1
    d.add(out + "</g>")


def rug(d, pts, col=OXBLOOD, border=MUSTARD, field2=NAVY, seed=1):
    """Perspective oriental rug: field, border bands, medallion, fringe. pts = far-left, far-right, near-right, near-left."""
    def lerp(a, b, t):
        return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)

    def inset(t):
        fl, fr, nr, nl = pts
        a = lerp(lerp(fl, fr, t), lerp(nl, nr, t), t)
        b = lerp(lerp(fl, fr, 1 - t), lerp(nl, nr, 1 - t), t)
        c = lerp(lerp(fl, fr, 1 - t), lerp(nl, nr, 1 - t), 1 - t)
        e = lerp(lerp(fl, fr, t), lerp(nl, nr, t), 1 - t)
        return [a, b, c, e]
    d.path(poly(pts), border, INK, 3)
    d.path(poly(inset(0.05)), field2)
    d.path(poly(inset(0.09)), col)
    q = inset(0.09)
    # border zig-zag dots
    pp = []
    for i in range(1, 24):
        pp.append(lerp(lerp(pts[0], pts[3], 0.07), lerp(pts[1], pts[2], 0.07), i / 24))
        pp.append(lerp(lerp(pts[0], pts[3], 0.93), lerp(pts[1], pts[2], 0.93), i / 24))
    dots(d, pp, border, 4, 0.9)
    c = lerp(lerp(q[0], q[2], 0.5), lerp(q[1], q[3], 0.5), 0.5)
    mx = (q[1][0] - q[0][0] + q[2][0] - q[3][0]) / 4 * 0.42
    my = (q[3][1] - q[0][1]) * 0.36
    d.path(poly([(c[0] - mx, c[1]), (c[0], c[1] - my), (c[0] + mx, c[1]), (c[0], c[1] + my)]), field2, border, 2.5)
    d.path(poly([(c[0] - mx * 0.5, c[1]), (c[0], c[1] - my * 0.5), (c[0] + mx * 0.5, c[1]), (c[0], c[1] + my * 0.5)]), border, op=0.85)
    for cc in (q[0], q[1], q[2], q[3]):
        e = lerp(cc, c, 0.12)
        d.ellipse(e[0], e[1], mx * 0.22, my * 0.2, field2, op=0.9)
    d.path(poly(pts), "none", INK, 3)
    # fringe on the near edge
    s = ""
    for i in range(0, 41):
        a = lerp(pts[3], pts[2], i / 40)
        s += "M%s %sv6" % (f(a[0]), f(a[1]))
    d.path(s, "none", CREAM, 2, 0.9)


# ===================================================================== lathe vessels
def lathe(d, x, y, s, prof, col, sw=2.4, op=None, gloss=True, band=None):
    """Turned vessel from a profile [(radius, height), ...] bottom->top. 3 tones + rim + gloss."""
    R = [(x + r * s, y - h * s) for r, h in prof]
    L = [(x - r * s, y - h * s) for r, h in prof]
    pts = [R[0] + ('c',)] + R[1:-1] + [R[-1] + ('c',), L[-1] + ('c',)] + L[-2:0:-1] + [L[0] + ('c',)]
    if s < 0.6:
        # distant/mini: one outlined silhouette + one shadow band, no defs
        sd = SUN
        outer = [(x + sd * r * s, y - h * s) for r, h in prof]
        inner = [(x + sd * r * s * 0.3, y - h * s) for r, h in prof]
        d.path(sm(pts), col, INK, sw * 0.8, op)
        d.path(sm([outer[0] + ('c',)] + outer[1:-1] + [outer[-1] + ('c',), inner[-1] + ('c',)] + inner[-2:0:-1] + [inner[0] + ('c',)]), shade(col, 0.25), op=0.8)
        return
    sil = define(d, sm(pts))
    if op:
        d.begin(op=op)
    use(d, sil, col)
    sd = SUN
    outer = [(x + sd * r * s, y - h * s) for r, h in prof]
    inner = [(x + sd * r * s * 0.3, y - h * s) for r, h in prof]
    sp = [outer[0] + ('c',)] + outer[1:-1] + [outer[-1] + ('c',), inner[-1] + ('c',)] + inner[-2:0:-1] + [inner[0] + ('c',)]
    d.path(sm(sp), shade(col, 0.2))
    lite = s < 0.75
    core = [(x + sd * r * s * 0.72, y - h * s) for r, h in prof]
    cp = [outer[0] + ('c',)] + outer[1:-1] + [outer[-1] + ('c',), core[-1] + ('c',)] + core[-2:0:-1] + [core[0] + ('c',)]
    if not lite:
        d.path(sm(cp), shade(col, 0.34), op=0.75)
    if band:
        bh, bc, bw = band
        rr = None
        for i in range(len(prof) - 1):
            if prof[i][1] <= bh <= prof[i + 1][1]:
                t = (bh - prof[i][1]) / max(0.01, prof[i + 1][1] - prof[i][1])
                rr = prof[i][0] + (prof[i + 1][0] - prof[i][0]) * t
        if rr:
            d.path("M%s %sQ%s %s %s %s" % (f(x - rr * s * 0.97), f(y - bh * s), f(x), f(y - bh * s + rr * s * 0.35), f(x + rr * s * 0.97), f(y - bh * s)), "none", bc, bw * s)
    if gloss and not lite:
        lit = [(x - sd * r * s * 0.58, y - h * s) for r, h in prof]
        n = len(lit)
        seg = lit[max(1, n // 4): max(2, n * 3 // 4)]
        if len(seg) >= 2:
            d.path(sm(seg, False), "none", "#fffbe8", 3 * s, 0.7)
    rim_side = [(x - sd * (r * s - 1.6), y - h * s) for r, h in prof]
    if not lite:
        d.path(sm(rim_side[1:], False), "none", RIM, 2.6, 0.75)
    use(d, sil, "none", INK, sw)
    if op:
        d.end()
    top_r = prof[-1][0] * s
    if top_r > 3:
        d.ellipse(x, y - prof[-1][1] * s, top_r, top_r * 0.28, shade(col, 0.45), INK, sw * 0.8)


VESSELS = {
    "crock": [(15, 0), (18, 3), (21, 18), (21, 36), (18, 50), (16, 54)],
    "jug": [(12, 0), (15, 5), (19, 20), (16, 34), (9, 44), (9, 50), (10, 52)],
    "decanter": [(12, 0), (16, 4), (18, 14), (15, 26), (5, 36), (4, 50), (6, 53)],
    "bottle": [(8, 0), (9, 3), (9, 34), (5, 42), (3, 52), (4, 56)],
    "flask": [(14, 0), (16, 3), (16, 14), (11, 22), (3, 28), (3, 38), (4, 40)],
    "vase_tall": [(9, 0), (11, 4), (15, 24), (12, 46), (7, 58), (9, 66), (10, 68)],
    "urn": [(9, 0), (9, 3), (5, 7), (8, 12), (19, 26), (18, 38), (11, 46), (13, 50)],
    "gourd": [(10, 0), (15, 6), (16, 14), (10, 24), (11, 32), (6, 40), (4, 46)],
    "bowl": [(9, 0), (10, 2), (22, 10), (27, 18)],
    "ginger": [(12, 0), (15, 4), (20, 18), (19, 30), (13, 38), (12, 40)],
    "candle": [(9, 0), (9, 3), (4, 6), (3, 13), (6, 16), (3, 19), (3, 34), (7, 36), (6, 38)],
    "trophy": [(12, 0), (12, 4), (5, 7), (4, 14), (3, 20), (14, 28), (16, 42), (17, 46)],
}


def vessel(d, x, y, s, kind, col, pattern=None, rng=None):
    prof = VESSELS[kind]
    band = None
    if kind == "crock":
        band = (36, DELFT, 3)
    if kind in ("ginger", "urn") and pattern is None:
        pattern = "flowers"
    glass = kind in ("decanter", "bottle", "flask")
    lathe(d, x, y, s, prof, col, op=0.88 if glass else None, band=band)
    H = prof[-1][1] * s
    if glass and kind == "decanter":
        lathe(d, x, y - 53 * s, s, [(3, 0), (6, 3), (6, 8), (2, 11)], col)
    if kind == "crock":
        # cobalt slip squiggle + side lugs
        d.path("M%s %sc4 -8 8 8 12 0s8 8 12 0" % (f(x - 12 * s), f(y - 22 * s)), "none", DELFT, 2.4 * s)
        d.path("M%s %sh-5v6h5M%s %sh5v6h-5" % (f(x - 20 * s), f(y - 48 * s), f(x + 20 * s), f(y - 48 * s)), shade(col, 0.1), INK, 2)
    if kind == "jug":
        hs = "M%s %sC%s %s %s %s %s %s" % (f(x + SUN * -1 * 0 + 13 * s), f(y - 42 * s), f(x + 30 * s), f(y - 42 * s), f(x + 30 * s), f(y - 18 * s), f(x + 17 * s), f(y - 14 * s))
        d.path(hs, "none", INK, 7 * s)
        d.path(hs, "none", shade(col, 0.15), 3.5 * s)
        d.path("M%s %sl-8 -3l2 6Z" % (f(x - 8 * s), f(y - 50 * s)), col, INK, 2)
    if kind == "trophy":
        for sg in (-1, 1):
            d.path("M%s %sc%s 0 %s 14 %s 16" % (f(x + sg * 15 * s), f(y - 40 * s), f(sg * 12 * s), f(sg * 10 * s), f(-sg * 2 * s)), "none", INK, 5 * s)
            d.path("M%s %sc%s 0 %s 14 %s 16" % (f(x + sg * 15 * s), f(y - 40 * s), f(sg * 12 * s), f(sg * 10 * s), f(-sg * 2 * s)), "none", BRASS, 2.5 * s)
    if kind == "candle":
        d.rect(x - 2.6 * s, y - 56 * s, 5.2 * s, 18 * s, CREAM, INK, 1.6)
        d.path("M%s %sl0 -3" % (f(x), f(y - 56 * s)), "none", INK, 1.5)
    if kind == "ginger":
        lathe(d, x, y - 40 * s, s, [(13, 0), (14, 2), (11, 8), (3, 12), (3, 15)], col, gloss=False)
    if pattern == "flowers":
        pc = DELFT if col in (CREAM, "#e8eef0", PAPER) else CREAM
        cy = y - H * 0.5
        d.path("M%s %sc6 -6 12 -6 18 0c-6 6 -12 6 -18 0zM%s %sc4 4 4 10 0 14" % (f(x - 9 * s), f(cy), f(x - 3 * s), f(cy - 9 * s)), "none", pc, 1.8 * s)
        dots(d, [(x - 12 * s, cy - 8 * s), (x + 8 * s, cy + 6 * s), (x + 2 * s, cy - 12 * s), (x - 6 * s, cy + 10 * s)], pc, 4 * s)
    w = max(r for r, _ in prof) * 2 * s
    return w, H


# ===================================================================== hand-drawn props
def mantel_clock(d, x, y, s, col=WOOD):
    body = sm(P(x, y, s, [(-36, 0, 'c'), (36, 0, 'c'), (36, -26, 'c'), (28, -30), (16, -44), (0, -50), (-16, -44), (-28, -30), (-36, -26, 'c')]))
    shaded(d, body, col, [(poly(P(x, y, s, [(SUN * 10, 0), (SUN * 40, 0), (SUN * 40, -60), (SUN * 10, -60)])), shade(col, 0.22))], sw=2.6)
    d.path(poly(P(x, y, s, [(-40, 0), (40, 0), (40, -6), (-40, -6)])), shade(col, 0.2), INK, 2.2)
    dots(d, P(x, y, s, [(-32, 2), (32, 2)]), INK, 6 * s)
    d.circle(x, y - 28 * s, 15 * s, BRASS, INK, 2.2)
    d.circle(x, y - 28 * s, 11.5 * s, CREAM, INK, 1.4)
    tk = [(x + math.cos(a * math.pi / 6) * 9 * s, y - 28 * s + math.sin(a * math.pi / 6) * 9 * s) for a in range(12)]
    dots(d, tk, INK, 1.6 * s)
    d.path("M%s %sl0 -7M%s %sl5 3" % (f(x), f(y - 28 * s), f(x), f(y - 28 * s)), "none", INK, 1.6)
    d.path(sm(P(x, y, s, [(-26, -32), (-14, -42), (0, -47)]), False), "none", RIM, 2.4, 0.8)
    return 80 * s, 50 * s


def tombstone_radio(d, x, y, s, col="#9a6438"):
    body = sm(P(x, y, s, [(-30, 0, 'c'), (30, 0, 'c'), (30, -44), (22, -66), (0, -74), (-22, -66), (-30, -44)]))
    shaded(d, body, col, [(poly(P(x, y, s, [(SUN * 14, 0), (SUN * 40, 0), (SUN * 40, -80), (SUN * 14, -80)])), shade(col, 0.22))], sw=2.6)
    d.path(sm(P(x, y, s, [(-20, -36, 'c'), (20, -36, 'c'), (20, -50), (0, -64), (-20, -50)])), "#d8b878", INK, 2)
    d.path("M%s %sv-18M%s %sv-24M%s %sv-18" % (f(x - 9 * s), f(y - 38 * s), f(x), f(y - 38 * s), f(x + 9 * s), f(y - 38 * s)), "none", shade(col, 0.4), 3.5 * s)
    d.path("M%s %sa12 12 0 0 1 24 0Z" % (f(x - 12 * s), f(y - 16 * s)), "#f4e2b0", INK, 1.6)
    d.path("M%s %sl4 -9" % (f(x), f(y - 16 * s)), "none", ROSE, 1.5)
    dots(d, P(x, y, s, [(-20, -10), (20, -10)]), INK, 9 * s)
    dots(d, P(x, y, s, [(-20, -10), (20, -10)]), BRASS, 6 * s)
    d.path(sm(P(x, y, s, [(-28, -40), (-20, -64), (0, -72)]), False), "none", RIM, 2.4, 0.8)
    return 64 * s, 74 * s


def box_radio(d, x, y, s, col=TEAL):
    d.rect(x - 38 * s, y - 40 * s, 76 * s, 40 * s, col, INK, 2.6, rx=10 * s)
    d.rect(x + (SUN * 10 - 10) * s + (0 if SUN > 0 else -18 * s), y - 40 * s, 28 * s, 40 * s, shade(col, 0.2), op=0.6)
    d.rect(x - 30 * s, y - 32 * s, 34 * s, 24 * s, CREAM, INK, 1.8, rx=4 * s)
    d.path("".join("M%s %sh28" % (f(x - 27 * s), f(y - (28 - i * 5) * s)) for i in range(4)), "none", shade(CREAM, 0.3), 1.6)
    d.rect(x + 10 * s, y - 32 * s, 22 * s, 10 * s, "#f4d890", INK, 1.6)
    dots(d, P(x, y, s, [(15, -12), (27, -12)]), INK, 7 * s)
    d.path("M%s %sh%s" % (f(x - 30 * s), f(y - 38 * s), f(60 * s)), "none", RIM, 2.4, 0.8)
    return 76 * s, 40 * s


def typewriter(d, x, y, s, col="#2f3a3a"):
    d.rect(x - 4 * s, y - 70 * s, 34 * s, 30 * s, CREAM, INK, 1.6)
    d.path("M%s %sh24M%s %sh20M%s %sh22" % (f(x + 1 * s), f(y - 62 * s), f(x + 1 * s), f(y - 56 * s), f(x + 1 * s), f(y - 50 * s)), "none", "#a89878", 1.4)
    d.rect(x - 40 * s, y - 46 * s, 80 * s, 9 * s, "#1e2424", INK, 2, rx=4 * s)
    dots(d, P(x, y, s, [(-44, -41), (44, -41)]), INK, 8 * s)
    body = poly(P(x, y, s, [(-44, 0), (44, 0), (36, -36), (-36, -36)]))
    shaded(d, body, col, [(poly(P(x, y, s, [(-40, -12), (40, -12), (44, 0), (-44, 0)])), shade(col, 0.25))], sw=2.4)
    keys = []
    for row, (yy, n) in enumerate(((-24, 9), (-17, 10), (-10, 9))):
        for i in range(n):
            keys.append((x + (-32 + i * 64 / (n - 1) + row % 2 * 2) * s, y + yy * s))
    dots(d, keys, INK, 6 * s)
    dots(d, keys, CREAM, 3.6 * s)
    d.path("M%s %sh%s" % (f(x - 34 * s), f(y - 34 * s), f(68 * s)), "none", RIM, 2.2, 0.6)
    return 88 * s, 70 * s


def book_row(d, x, y, s, rng, maxw=120, lean=True):
    """Varied spines: heights, widths, bands, title plates; maybe a horizontal stack or a leaning book.
    Paths are batched per colour so a whole shelf of books costs only a few elements."""
    cx = x
    end = x + maxw * s
    spines = {}
    shade_p = ""; brass = ""; dark = ""; plates = ""
    if rng.random() < 0.35:
        hy = y
        for i in range(rng.randint(2, 3)):
            bw = rng.uniform(44, 60) * s; bh = rng.uniform(8, 12) * s
            c = rng.choice(SPINES)
            ox = cx + rng.uniform(-3, 3) * s
            spines[c] = spines.get(c, "") + "M%s %sh%sv%sh%sZ" % (f(ox), f(hy), f(bw), f(-bh), f(-bw))
            brass += "M%s %sh%s" % (f(ox + 4 * s), f(hy - bh / 2), f(bw - 8 * s))
            hy -= bh
        cx += 64 * s
    while cx < end - 10 * s:
        bw = rng.uniform(8, 17) * s; bh = rng.uniform(40, 64) * s
        c = rng.choice(SPINES)
        top = y - bh
        spines[c] = spines.get(c, "") + "M%s %sV%sQ%s %s %s %sV%sZ" % (f(cx), f(y), f(top + 2), f(cx + bw / 2), f(top - 2), f(cx + bw), f(top + 2), f(y))
        sx = cx + bw * (0.55 if SUN > 0 else 0)
        shade_p += "M%s %sh%sV%sh%sZ" % (f(sx), f(top + 3), f(bw * 0.45), f(y), f(-bw * 0.45))
        style = rng.randrange(4)
        if style == 0:
            brass += "M%s %sh%sM%s %sh%s" % (f(cx + 1), f(top + 7 * s), f(bw - 2), f(cx + 1), f(y - 7 * s), f(bw - 2))
        elif style == 1:
            plates += "M%s %sh%sv%sh%sZ" % (f(cx + bw * 0.2), f(top + bh * 0.25), f(bw * 0.6), f(bh * 0.22), f(-bw * 0.6))
        elif style == 2:
            dark += "M%s %sh%sM%s %sh%sM%s %sh%s" % (f(cx + 1), f(top + 6 * s), f(bw - 2), f(cx + 1), f(top + 10 * s), f(bw - 2), f(cx + 1), f(y - 8 * s), f(bw - 2))
        else:
            brass += "M%s %sh.5" % (f(cx + bw / 2), f(top + bh * 0.35))
        cx += bw + 0.5
    for c, pth in spines.items():
        d.path(pth.replace(" -", "-"), c, INK, 1.8)
    if shade_p:
        d.path(shade_p, SHADOW, op=0.22)
    if plates:
        d.path(plates, "#2a1c14", INK, 1, op=0.55)
    if brass:
        d.path(brass, "none", BRASS, 1.8)
    if dark:
        d.path(dark, "none", "#2a1c14", 1.3, 0.5)
    if lean and rng.random() < 0.6:
        bh = rng.uniform(44, 58) * s; bw = rng.uniform(10, 15) * s
        c = rng.choice(SPINES)
        ang = 16
        d.begin(transform="rotate(%d %s %s)" % (ang, f(cx + bw), f(y)))
        d.rect(cx, y - bh, bw, bh, c, INK, 1.8)
        d.path("M%s %sh%s" % (f(cx + 1), f(y - bh + 6 * s), f(bw - 2)), "none", BRASS, 1.6)
        d.end()
        cx += bh * math.sin(math.radians(ang)) + bw
    return cx - x


def painting(d, x, y, w, h, kind="land", style="gilt", seed=1):
    """Framed painting with real painted content. (x, y) = top-left."""
    r = random.Random(seed)
    fw = max(6, min(w, h) * 0.1)
    if style == "gilt":
        fc = BRASS
    elif style == "dark":
        fc = "#4a2e1e"
    else:
        fc = "#c08a5a"
    # wall shadow
    d.rect(x + SUN * 7, y + 8, w, h, SHADOW, op=0.22, rx=2)
    d.rect(x, y, w, h, fc, INK, 2.5)
    d.path(poly([(x, y + h), (x + w, y + h), (x + w - fw, y + h - fw), (x + fw, y + h - fw)]), shade(fc, 0.25))
    d.path(poly([(x + w, y), (x + w, y + h), (x + w - fw, y + h - fw), (x + w - fw, y + fw)]) if SUN > 0 else
           poly([(x, y), (x, y + h), (x + fw, y + h - fw), (x + fw, y + fw)]), shade(fc, 0.15))
    d.path("M%s %sH%s" % (f(x + 3), f(y + 3), f(x + w - 3)), "none", shade(fc, -0.5), 2, 0.8)
    if style == "gilt":
        d.rect(x + fw * 0.45, y + fw * 0.45, w - fw * 0.9, h - fw * 0.9, "none", shade(fc, 0.3), 1.2)
    ix, iy, iw, ih = x + fw, y + fw, w - 2 * fw, h - 2 * fw
    if kind == "land":
        d.rect(ix, iy, iw, ih, d.lingrad([(0, "#f0c890"), (0.6, "#f6dcae")]))
        d.path(sm([(ix, iy + ih * 0.55), (ix + iw * 0.3, iy + ih * 0.38), (ix + iw * 0.6, iy + ih * 0.5), (ix + iw, iy + ih * 0.42)], False) + "V%sH%sZ" % (f(iy + ih), f(ix)), "#a8b0a0")
        d.path(sm([(ix, iy + ih * 0.72), (ix + iw * 0.45, iy + ih * 0.6), (ix + iw, iy + ih * 0.7)], False) + "V%sH%sZ" % (f(iy + ih), f(ix)), "#6f8a5a")
        d.path("M%s %sQ%s %s %s %s" % (f(ix + iw * 0.2), f(iy + ih), f(ix + iw * 0.5), f(iy + ih * 0.75), f(ix + iw * 0.6), f(iy + ih * 0.66)), "none", "#cfe0e0", max(2, iw * 0.05))
        d.circle(ix + iw * 0.75, iy + ih * 0.25, max(2, iw * 0.07), "#fff0c8")
        d.ellipse(ix + iw * 0.22, iy + ih * 0.6, iw * 0.1, ih * 0.14, "#4f6a45")
    elif kind == "sea":
        d.rect(ix, iy, iw, ih, d.lingrad([(0, "#e8b890"), (0.55, "#f2d8b0"), (0.56, "#6a8a98"), (1, "#3f5a6a")]))
        d.path("M%s %sl%s %s%s0Z" % (f(ix + iw * 0.4), f(iy + ih * 0.56), f(iw * 0.1), f(-ih * 0.3), f(iw * 0.08)), CREAM)
        d.path("M%s %sh%sl-%s %sh-%sZ" % (f(ix + iw * 0.34), f(iy + ih * 0.56), f(iw * 0.26), f(iw * 0.04), f(ih * 0.06), f(iw * 0.18)), "#5a3a2a")
        s2 = "".join("M%s %sq4 -3 8 0" % (f(ix + iw * r.uniform(0.05, 0.85)), f(iy + ih * r.uniform(0.66, 0.92))) for _ in range(5))
        d.path(s2, "none", "#cfe0e8", 1.4, 0.8)
    elif kind == "still":
        d.rect(ix, iy, iw, ih, "#3a2e2a")
        d.rect(ix, iy + ih * 0.72, iw, ih * 0.28, "#6a4a32")
        cx, cy = ix + iw * 0.5, iy + ih * 0.72
        for (dx, dy, rr, c) in ((-0.16, -0.08, 0.13, "#c85a3a"), (0.05, -0.12, 0.14, "#d9a23a"), (0.2, -0.05, 0.11, "#7a8a3a"), (-0.02, -0.02, 0.12, "#a83a3a")):
            d.circle(cx + dx * iw, cy + dy * ih, rr * min(iw, ih), c)
        d.path("M%s %sh%sl-%s %sh-%sZ" % (f(cx - iw * 0.3), f(cy), f(iw * 0.6), f(iw * 0.08), f(ih * 0.1), f(iw * 0.44)), "#c8c0a8")
        d.ellipse(cx - iw * 0.1, cy - ih * 0.14, iw * 0.04, ih * 0.03, "#fff4d0", op=0.8)
    elif kind == "portrait":
        d.rect(ix, iy, iw, ih, d.lingrad([(0, "#4a5a48"), (1, "#2a3428")]))
        d.path("M%s %sQ%s %s %s %s" % (f(ix + iw * 0.1), f(iy + ih), f(ix + iw * 0.5), f(iy + ih * 0.5), f(ix + iw * 0.9), f(iy + ih)), "#2a2430")
        d.path("M%s %sl%s %sl%s %sZ" % (f(ix + iw * 0.42), f(iy + ih * 0.66), f(iw * 0.08), f(ih * 0.14), f(iw * 0.08), f(-ih * 0.14)), CREAM)
        d.ellipse(ix + iw * 0.5, iy + ih * 0.44, iw * 0.15, ih * 0.17, "#e2b898")
        d.path("M%s %sQ%s %s %s %sQ%s %s %s %s" % (f(ix + iw * 0.34), f(iy + ih * 0.48), f(ix + iw * 0.36), f(iy + ih * 0.2), f(ix + iw * 0.5), f(iy + ih * 0.24), f(ix + iw * 0.66), f(iy + ih * 0.22), f(ix + iw * 0.66), f(iy + ih * 0.5)), "#4a3020")
    elif kind == "flower":
        d.rect(ix, iy, iw, ih, "#e8d8b0")
        cx, by = ix + iw * 0.5, iy + ih * 0.95
        d.path("M%s %sQ%s %s %s %sH%sQ%s %s %s %sZ" % (f(cx - iw * 0.12), f(by), f(cx - iw * 0.2), f(by - ih * 0.2), f(cx - iw * 0.06), f(by - ih * 0.3), f(cx + iw * 0.06), f(cx + iw * 0.2), f(by - ih * 0.2), f(cx + iw * 0.12), f(by)), DELFT)
        pts = [(cx + iw * r.uniform(-0.3, 0.3), iy + ih * r.uniform(0.15, 0.55)) for _ in range(7)]
        d.path("".join("M%s %sL%s %s" % (f(cx), f(by - ih * 0.3), f(a), f(b)) for a, b in pts), "none", "#5a7a4a", 1.6)
        dots(d, pts, r.choice(["#c85a5a", "#d9a23a", "#b86a9a"]), max(5, iw * 0.14))
        dots(d, pts[::2], "#f4d8a0", max(2, iw * 0.05))
    else:  # botanical / abstract colour field
        d.rect(ix, iy, iw, ih, "#f0e2c0")
        d.path("M%s %sC%s %s %s %s %s %s" % (f(ix + iw * 0.5), f(iy + ih * 0.9), f(ix + iw * 0.3), f(iy + ih * 0.6), f(ix + iw * 0.7), f(iy + ih * 0.4), f(ix + iw * 0.5), f(iy + ih * 0.1)), "none", "#5a7a4a", 2)
        for t in (0.3, 0.5, 0.7):
            d.ellipse(ix + iw * (0.38 + t * 0.2), iy + ih * (1 - t) * 0.9, iw * 0.12, ih * 0.05, "#7a9a5a", rot=-30)
    d.rect(ix, iy, iw, ih, "none", INK, 1.6)
    d.path("M%s %sL%s %s" % (f(ix + iw * 0.1), f(iy + ih * 0.9), f(ix + iw * 0.6), f(iy + ih * 0.05)), "none", "#ffffff", max(2, iw * 0.06), 0.08)


def suitcase(d, x, y, s, col=TAN, w=110, h=64):
    w *= s; h *= s
    d.rect(x - w / 2, y - h, w, h, col, INK, 2.6, rx=7 * s)
    d.rect(x + (0 if SUN > 0 else -w / 2), y - h, w / 2, h, shade(col, 0.15), op=0.6, rx=7 * s)
    d.rect(x - w / 2 + 4 * s, y - h + 4 * s, w - 8 * s, h - 8 * s, "none", shade(col, 0.35), 1.6, rx=5 * s)
    for sx in (-0.28, 0.28):
        d.rect(x + sx * w - 5 * s, y - h, 10 * s, h, "#6a3e24", INK, 1.6)
        d.rect(x + sx * w - 6 * s, y - h * 0.62, 12 * s, 7 * s, BRASS, INK, 1.4)
    d.path("M%s %sv-8h24v8" % (f(x - 12 * s), f(y - h)), "none", INK, 5 * s)
    d.path("M%s %sv-8h24v8" % (f(x - 12 * s), f(y - h)), "none", "#6a3e24", 2.5 * s)
    d.circle(x - w * 0.05, y - h * 0.4, 9 * s, ROSE, INK, 1.4)
    d.path("M%s %sl6 -4l5 5" % (f(x - w * 0.05 - 5 * s), f(y - h * 0.38)), "none", CREAM, 1.6)
    d.path("M%s %sh%s" % (f(x - w / 2 + 6 * s), f(y - h + 2.5), f(w - 12 * s)), "none", RIM, 2.2, 0.8)
    return w, h


def hatbox(d, x, y, s, col="#d98a7a", stripe=CREAM):
    rx, h = 30 * s, 40 * s
    d.path("M%s %sV%sA%s %s 0 0 0 %s %sV%sA%s %s 0 0 1 %s %sZ" % (f(x - rx), f(y - h), f(y - 6 * s), f(rx), f(6 * s), f(x + rx), f(y - 6 * s), f(y - h), f(rx), f(6 * s), f(x - rx), f(y - h)), col, INK, 2.4)
    d.path("".join("M%s %sv%s" % (f(x + i * 10 * s), f(y - h + 12 * s), f(h - 22 * s + 4 * s * math.cos(i / 2.2))) for i in range(-2, 3)), "none", stripe, 4 * s, 0.8)
    d.rect(x + (8 if SUN > 0 else -30) * s, y - h, 22 * s, h - 2, shade(col, 0.2), op=0.5)
    d.path("M%s %sh%s" % (f(x - rx), f(y - h + 10 * s), f(2 * rx)), "none", INK, 2)
    d.ellipse(x, y - h, rx, 7 * s, shade(col, -0.2), INK, 2.4)
    return 2 * rx, h + 6 * s


def birdcage(d, x, y, s, col=BRASS):
    d.path("M%s %sv-6" % (f(x), f(y - 92 * s)), "none", INK, 2.4)
    d.circle(x, y - 100 * s, 5 * s, "none", INK, 2.4)
    dome = "M%s %sV%sC%s %s %s %s %s %sV%s" % (f(x - 26 * s), f(y - 8 * s), f(y - 52 * s), f(x - 26 * s), f(y - 96 * s), f(x + 26 * s), f(y - 96 * s), f(x + 26 * s), f(y - 52 * s), f(y - 8 * s))
    bars = ""
    for i in range(-2, 3):
        xx = x + i * 10 * s
        bars += "M%s %sV%sQ%s %s %s %s" % (f(xx), f(y - 8 * s), f(y - 52 * s), f(xx * 0.6 + x * 0.4), f(y - 88 * s), f(x), f(y - 86 * s))
    d.path(bars, "none", INK, 1.6)
    d.path(dome, "none", INK, 2.4)
    d.path("M%s %sh%s" % (f(x - 26 * s), f(y - 52 * s), f(52 * s)), "none", col, 2.5)
    d.path(poly(P(x, y, s, [(-30, 0), (30, 0), (27, -9), (-27, -9)])), col, INK, 2.2)
    d.path("M%s %sh%s" % (f(x - 16 * s), f(y - 30 * s), f(32 * s)), "none", WOOD_D, 2.5)
    return 60 * s, 100 * s


def globe_stand(d, x, y, s):
    d.path(poly(P(x, y, s, [(-16, 0), (16, 0), (10, -6), (-10, -6)])), WOOD_D, INK, 2.2)
    d.path("M%s %sv-12" % (f(x), f(y - 6 * s)), "none", INK, 4 * s)
    cx, cy, r = x, y - 44 * s, 25 * s
    d.circle(cx, cy, r, "#9cc0b0", INK, 2.4)
    d.path("M%s %sc6 -8 18 -6 16 4c-2 8 -10 6 -12 14c-6 -4 -8 -10 -4 -18zM%s %sc6 0 10 6 6 12c-4 -2 -8 -6 -6 -12z" % (f(cx - 14 * s), f(cy - 12 * s), f(cx + 6 * s), f(cy + 2 * s)), "#d9c48a", INK, 1.2)
    d.path("M%s %sa%s %s 0 0 1 %s 0" % (f(cx - r), f(cy + 10 * s), f(r), f(r * 0.4), f(2 * r)), "none", "#7aa090", 1.2)
    d.path("M%s %sA%s %s 0 0 1 %s %s" % (f(cx + SUN * r * 0.2), f(cy - r * 0.98), f(r), f(r), f(cx + SUN * r * 0.2), f(cy + r * 0.98)), shade("#9cc0b0", 0.3), op=0.45)
    d.path("M%s %sA%s %s 0 1 1 %s %s" % (f(cx - r - 4 * s), f(cy + 6 * s), f(r + 4 * s), f(r + 4 * s), f(cx + 4 * s), f(cy + r + 4 * s)), "none", BRASS, 3 * s)
    d.path("M%s %sa%s %s 0 0 1 %s %s" % (f(cx - r * 0.7), f(cy - r * 0.2), f(r * 0.7), f(r * 0.7), f(r * 0.5), f(-r * 0.6)), "none", RIM, 2.4, 0.8)
    return 56 * s, 75 * s


def gramophone(d, x, y, s, col="#8a4a2a"):
    d.rect(x - 32 * s, y - 30 * s, 64 * s, 30 * s, col, INK, 2.4)
    d.rect(x + (2 if SUN > 0 else -32) * s, y - 30 * s, 30 * s, 30 * s, shade(col, 0.22), op=0.6)
    d.rect(x - 26 * s, y - 24 * s, 52 * s, 18 * s, "none", shade(col, -0.3), 1.4)
    d.ellipse(x, y - 32 * s, 26 * s, 5 * s, "#2a2020", INK, 1.8)
    d.path("M%s %sC%s %s %s %s %s %s" % (f(x + 20 * s), f(y - 32 * s), f(x + 24 * s), f(y - 60 * s), f(x + 10 * s), f(y - 70 * s), f(x - 4 * s), f(y - 78 * s)), "none", INK, 5 * s)
    d.path("M%s %sC%s %s %s %s %s %s" % (f(x + 20 * s), f(y - 32 * s), f(x + 24 * s), f(y - 60 * s), f(x + 10 * s), f(y - 70 * s), f(x - 4 * s), f(y - 78 * s)), "none", BRASS, 2.5 * s)
    horn = sm(P(x, y, s, [(-4, -76, 'c'), (-24, -88), (-46, -112), (-52, -126), (-30, -132), (-14, -118), (0, -82, 'c')]))
    shaded(d, horn, BRASS, [(sm(P(x, y, s, [(-4, -78), (-30, -100), (-48, -122), (-20, -112)])), shade(BRASS, -0.35))], sw=2.4)
    d.path(sm(P(x, y, s, [(-52, -126), (-40, -124), (-30, -132)]), False) + sm(P(x, y, s, [(-46, -112), (-32, -116), (-16, -118)]), False).replace("M", "M", 1), "none", shade(BRASS, 0.35), 1.6)
    return 70 * s, 130 * s


def rotary_phone(d, x, y, s, col="#2a2a2a"):
    body = sm(P(x, y, s, [(-30, 0, 'c'), (30, 0, 'c'), (24, -22), (14, -32), (-14, -32), (-24, -22)]))
    shaded(d, body, col, [(poly(P(x, y, s, [(SUN * 8, 0), (SUN * 34, 0), (SUN * 34, -40), (SUN * 8, -40)])), shade(col, -0.15))], sw=2.4)
    d.path(sm(P(x, y, s, [(-34, -30), (-28, -42), (0, -40), (28, -42), (34, -30), (24, -32), (0, -34), (-24, -32)])), shade(col, -0.1), INK, 2.2)
    d.circle(x, y - 14 * s, 11 * s, CREAM, INK, 1.6)
    dots(d, [(x + math.cos(a / 10 * 6.0 - 1) * 8 * s, y - 14 * s + math.sin(a / 10 * 6.0 - 1) * 8 * s) for a in range(9)], INK, 2.6 * s)
    d.path("M%s %sQ%s %s %s %s" % (f(x - 22 * s), f(y - 34 * s), f(x), f(y - 42 * s), f(x + 22 * s), f(y - 36 * s)), "none", "#8a8a8a", 2, 0.6)
    return 68 * s, 42 * s


def camera(d, x, y, s, col="#2f2a26"):
    d.rect(x - 26 * s, y - 34 * s, 52 * s, 34 * s, col, INK, 2.4, rx=4 * s)
    d.rect(x - 26 * s, y - 26 * s, 52 * s, 18 * s, "#6a4a32", op=0.9)
    d.path("".join("M%s %sv18" % (f(x + i * 6 * s), f(y - 26 * s)) for i in range(-3, 5)), "none", "#3a2818", 1.2)
    d.circle(x + 4 * s, y - 17 * s, 11 * s, "#4a4a4a", INK, 2)
    d.circle(x + 4 * s, y - 17 * s, 6 * s, "#3a5a6a", INK, 1.4)
    dots(d, [(x + 1 * s, y - 20 * s)], "#ffffff", 3 * s, 0.8)
    d.rect(x - 18 * s, y - 40 * s, 12 * s, 6 * s, "#888078", INK, 1.4)
    return 52 * s, 40 * s


def tin_truck(d, x, y, s, col="#b84a3a"):
    d.path(poly(P(x, y, s, [(-40, -8), (40, -8), (40, -26), (6, -26), (6, -40), (-16, -40), (-26, -26), (-40, -26)])), col, INK, 2.2)
    d.rect(x - 12 * s, y - 36 * s, 14 * s, 9 * s, "#cfe0e0", INK, 1.4)
    d.path("M%s %sh%s" % (f(x + 8 * s), f(y - 18 * s), f(30 * s)), "none", CREAM, 3 * s)
    for wx in (-26, 26):
        d.circle(x + wx * s, y - 7 * s, 8 * s, "#2a2a2a", INK, 2)
        d.circle(x + wx * s, y - 7 * s, 3 * s, "#c8c8c8")
    d.path("M%s %sh%s" % (f(x - 38 * s), f(y - 25 * s), f(44 * s)), "none", RIM, 2, 0.7)
    return 80 * s, 40 * s


def teapot(d, x, y, s, col=CREAM):
    sp = "M%s %sC%s %s %s %s %s %s" % (f(x + 20 * s), f(y - 16 * s), f(x + 34 * s), f(y - 20 * s), f(x + 36 * s), f(y - 32 * s), f(x + 42 * s), f(y - 38 * s))
    d.path(sp, "none", INK, 8 * s)
    d.path(sp, "none", col, 4.5 * s)
    hd = "M%s %sC%s %s %s %s %s %s" % (f(x - 20 * s), f(y - 30 * s), f(x - 38 * s), f(y - 32 * s), f(x - 38 * s), f(y - 8 * s), f(x - 20 * s), f(y - 10 * s))
    d.path(hd, "none", INK, 7 * s)
    d.path(hd, "none", col, 3.5 * s)
    lathe(d, x, y, s, [(14, 0), (20, 4), (24, 16), (20, 30), (12, 36)], col)
    lathe(d, x, y - 36 * s, s, [(10, 0), (8, 4), (3, 6), (4, 10)], col, gloss=False)
    if col in (CREAM, PAPER, "#e8eef0"):
        d.path("M%s %sc4 -5 9 -5 12 0c3 -5 8 -5 12 0" % (f(x - 12 * s), f(y - 18 * s)), "none", DELFT, 2 * s)
    return 76 * s, 46 * s


def plant(d, x, y, s, pot=ROSE, leaf=SAGE, seed=1, trailing=False):
    r = random.Random(seed)
    lathe(d, x, y, s, [(12, 0), (14, 2), (17, 24), (19, 26), (19, 30)], pot, gloss=False)
    leaves = ""
    leaves2 = ""
    for i in range(9 if not trailing else 7):
        a = math.radians(-90 + r.uniform(-75, 75))
        L = r.uniform(26, 44) * s
        bx, by = x, y - 30 * s
        ex, ey = bx + math.cos(a) * L, by + math.sin(a) * L
        nx, ny = -math.sin(a) * L * 0.22, math.cos(a) * L * 0.22
        p = "M%s %sQ%s %s %s %sQ%s %s %s %sZ" % (f(bx), f(by), f((bx + ex) / 2 + nx), f((by + ey) / 2 + ny), f(ex), f(ey), f((bx + ex) / 2 - nx), f((by + ey) / 2 - ny), f(bx), f(by))
        if i % 2:
            leaves2 += p
        else:
            leaves += p
    if trailing:
        for sg in (-1, 1):
            vx = x + sg * 18 * s
            t = "M%s %sC%s %s %s %s %s %s" % (f(vx), f(y - 28 * s), f(vx + sg * 14 * s), f(y - 10 * s), f(vx + sg * 6 * s), f(y + 20 * s), f(vx + sg * 16 * s), f(y + 50 * s))
            d.path(t, "none", shade(leaf, 0.3), 2)
            dots(d, [(vx + sg * 10 * s, y - 6 * s), (vx + sg * 9 * s, y + 14 * s), (vx + sg * 13 * s, y + 34 * s), (vx + sg * 16 * s, y + 50 * s)], leaf, 9 * s)
    d.path(leaves, leaf, INK, 1.8)
    d.path(leaves2, shade(leaf, 0.2), INK, 1.8)
    return 40 * s, 70 * s


def cake_stand(d, x, y, s):
    lathe(d, x, y, s, [(10, 0), (11, 2), (4, 5), (3, 14), (5, 16)], "#e8eef0", gloss=False)
    d.ellipse(x, y - 17 * s, 30 * s, 5 * s, "#e8eef0", INK, 2)
    d.path("M%s %sC%s %s %s %s %s %s" % (f(x - 26 * s), f(y - 18 * s), f(x - 28 * s), f(y - 64 * s), f(x + 28 * s), f(y - 64 * s), f(x + 26 * s), f(y - 18 * s)), "#e8f4f4", INK, 2, 0.55)
    d.path("M%s %sC%s %s %s %s %s %s" % (f(x - 26 * s), f(y - 18 * s), f(x - 28 * s), f(y - 64 * s), f(x + 28 * s), f(y - 64 * s), f(x + 26 * s), f(y - 18 * s)), "none", INK, 2)
    d.circle(x, y - 54 * s, 4 * s, "#e8f4f4", INK, 1.6)
    d.path("M%s %sQ%s %s %s %s" % (f(x - 16 * s), f(y - 26 * s), f(x - 18 * s), f(y - 44 * s), f(x - 6 * s), f(y - 50 * s)), "none", "#ffffff", 3 * s, 0.8)
    return 60 * s, 58 * s


def bird_figure(d, x, y, s, col="#6f9ab0"):
    d.ellipse(x, y - 3 * s, 14 * s, 3 * s, CREAM, INK, 1.6)
    body = sm(P(x, y, s, [(-16, -6), (-6, -18), (6, -24), (14, -30), (20, -26), (16, -20), (10, -10), (0, -5)]))
    shaded(d, body, col, [(sm(P(x, y, s, [(-14, -6), (-2, -16), (8, -12), (2, -5)])), shade(col, 0.25))], sw=2)
    d.path(poly(P(x, y, s, [(20, -27), (27, -25), (19, -23)])), MUSTARD, INK, 1.2)
    dots(d, [(x + 15 * s, y - 27 * s)], INK, 2.4 * s)
    return 40 * s, 30 * s


def plate_stack(d, x, y, s, col="#e8eef0"):
    for i in range(4):
        d.ellipse(x, y - 4 * s - i * 5 * s, 30 * s, 6 * s, col, INK, 1.8)
        d.path("M%s %sa26 4 0 0 0 52 0" % (f(x - 26 * s), f(y - 4 * s - i * 5 * s)), "none", DELFT, 1.4, 0.7)
    d.begin(transform="rotate(-8 %s %s)" % (f(x), f(y)))
    d.ellipse(x + 8 * s, y - 52 * s, 28 * s, 28 * s, col, INK, 2)
    d.ellipse(x + 8 * s, y - 52 * s, 20 * s, 20 * s, "none", DELFT, 2)
    d.path("M%s %sc6 -8 14 -8 20 0c-6 8 -14 8 -20 0z" % (f(x - 2 * s), f(y - 52 * s)), DELFT, op=0.85)
    d.end()
    return 64 * s, 80 * s


def jewel_box(d, x, y, s, col="#6b3a4a"):
    box3(d, x - 26 * s, y - 22 * s, 52 * s, 22 * s, 10 * s, col, grain=False)
    d.path("M%s %sh%s" % (f(x - 26 * s), f(y - 12 * s), f(52 * s)), "none", BRASS, 2)
    d.rect(x - 4 * s, y - 16 * s, 8 * s, 8 * s, BRASS, INK, 1.2)
    return 56 * s, 32 * s


def oil_lamp(d, x, y, s, col="#9fc0a8"):
    lathe(d, x, y, s, [(12, 0), (12, 3), (5, 7), (6, 12), (15, 22), (14, 30), (8, 34)], col)
    d.rect(x - 9 * s, y - 40 * s, 18 * s, 6 * s, BRASS, INK, 1.6)
    lathe(d, x, y - 40 * s, s, [(7, 0), (10, 8), (11, 14), (6, 24), (6, 36)], "#f4f0e0", op=0.6, gloss=True)
    return 30 * s, 76 * s


def table_lamp(d, x, y, s, shade_col="#e8c890", base=CELADON, lit=False):
    lathe(d, x, y, s, [(12, 0), (13, 3), (7, 6), (12, 20), (12, 30), (5, 40), (2.5, 50)], base)
    if lit:
        glow(d, x, y - 62 * s, 80 * s, GLOW, 0.5)
    sh = poly(P(x, y, s, [(-30, -50), (30, -50), (20, -80), (-20, -80)]))
    shaded(d, sh, shade_col, [(poly(P(x, y, s, [(SUN * 8, -50), (SUN * 30, -50), (SUN * 20, -80), (SUN * 6, -80)])), shade(shade_col, 0.2))], sw=2.4)
    d.path("".join("M%s %sL%s %s" % (f(x + i * 6 * s), f(y - 51 * s), f(x + i * 4 * s), f(y - 79 * s)) for i in range(-4, 5)), "none", shade(shade_col, 0.3), 1.2, 0.7)
    d.path("M%s %sh%s" % (f(x - 30 * s), f(y - 50 * s), f(60 * s)), "none", shade(shade_col, 0.35), 3 * s)
    if lit:
        d.path(sh, "#fff0c0", op=0.35)
    return 60 * s, 82 * s


PROP_FNS = {
    "crock": lambda d, x, y, s, r: vessel(d, x, y, s, "crock", r.choice([CREAM, "#d8c8a0", "#c9a878"])),
    "jug": lambda d, x, y, s, r: vessel(d, x, y, s, "jug", r.choice([ROSE, CREAM, "#8a6a4a", CELADON])),
    "decanter": lambda d, x, y, s, r: vessel(d, x, y, s, "decanter", r.choice([AMBER, "#9fc0c8", "#c07a8a"])),
    "bottles": lambda d, x, y, s, r: (vessel(d, x - 8 * s, y, s * 0.9, r.choice(["bottle", "flask"]), r.choice([BOTTLE, "#6f8fb0", AMBER])),
                                       vessel(d, x + 10 * s, y, s * 0.7, "bottle", r.choice([BOTTLE, "#8ab0a0", "#6a5aa0"])))[0],
    "vase": lambda d, x, y, s, r: vessel(d, x, y, s, "vase_tall", r.choice([TEAL, "#c06a4a", MUSTARD, CELADON])),
    "urn": lambda d, x, y, s, r: vessel(d, x, y, s, "urn", r.choice([NAVY, "#7a8a6a", OXBLOOD])),
    "gourd": lambda d, x, y, s, r: vessel(d, x, y, s, "gourd", r.choice(["#b86a3a", CELADON, "#8a5a8a"])),
    "ginger": lambda d, x, y, s, r: vessel(d, x, y, s, "ginger", r.choice([CREAM, "#e8eef0", DELFT])),
    "bowl": lambda d, x, y, s, r: vessel(d, x, y, s, "bowl", r.choice(["#e8eef0", MUSTARD, CELADON])),
    "candles": lambda d, x, y, s, r: (vessel(d, x - 10 * s, y, s, "candle", BRASS), vessel(d, x + 10 * s, y, s * 0.85, "candle", BRASS))[0],
    "trophy": lambda d, x, y, s, r: vessel(d, x, y, s, "trophy", BRASS),
    "clock": lambda d, x, y, s, r: mantel_clock(d, x, y, s, r.choice([WOOD, "#6a3e28", "#9a6a3a"])),
    "radio": lambda d, x, y, s, r: tombstone_radio(d, x, y, s),
    "boxradio": lambda d, x, y, s, r: box_radio(d, x, y, s, r.choice([TEAL, ROSE, "#c9a24a"])),
    "typewriter": lambda d, x, y, s, r: typewriter(d, x, y, s, r.choice(["#2f3a3a", "#3a4a5a", "#5a3030"])),
    "hatbox": lambda d, x, y, s, r: hatbox(d, x, y, s, r.choice(["#d98a7a", "#8fa58a", "#6f8fb0"])),
    "birdcage": lambda d, x, y, s, r: birdcage(d, x, y, s),
    "globe": lambda d, x, y, s, r: globe_stand(d, x, y, s),
    "gramophone": lambda d, x, y, s, r: gramophone(d, x, y, s),
    "phone": lambda d, x, y, s, r: rotary_phone(d, x, y, s, r.choice(["#2a2a2a", "#8a3a3a", "#3a5a5a"])),
    "camera": lambda d, x, y, s, r: camera(d, x, y, s),
    "truck": lambda d, x, y, s, r: tin_truck(d, x, y, s, r.choice(["#b84a3a", TEAL, MUSTARD])),
    "teapot": lambda d, x, y, s, r: teapot(d, x, y, s, r.choice([CREAM, ROSE, CELADON, "#4a3a2a"])),
    "plant": lambda d, x, y, s, r: plant(d, x, y, s, r.choice([ROSE, "#b86a3a", CREAM]), SAGE, r.randint(0, 99), r.random() < 0.5),
    "cake": lambda d, x, y, s, r: cake_stand(d, x, y, s),
    "bird": lambda d, x, y, s, r: bird_figure(d, x, y, s, r.choice(["#6f9ab0", ROSE, MUSTARD])),
    "plates": lambda d, x, y, s, r: plate_stack(d, x, y, s),
    "jewel": lambda d, x, y, s, r: jewel_box(d, x, y, s, r.choice(["#6b3a4a", NAVY, FOREST])),
    "oillamp": lambda d, x, y, s, r: oil_lamp(d, x, y, s, r.choice([CELADON, AMBER, "#c08a9a"])),
    "lamp": lambda d, x, y, s, r: table_lamp(d, x, y, s, r.choice(["#e8c890", "#d98a7a", "#9fbfa8"]), r.choice([CELADON, BRASS, CREAM])),
}
WIDTH = {"crock": 46, "jug": 50, "decanter": 38, "bottles": 40, "vase": 32, "urn": 40, "gourd": 34, "ginger": 42, "bowl": 56,
         "candles": 44, "trophy": 44, "clock": 82, "radio": 64, "boxradio": 78, "typewriter": 90, "hatbox": 62, "birdcage": 62,
         "globe": 58, "gramophone": 76, "phone": 70, "camera": 54, "truck": 82, "teapot": 84, "plant": 50, "cake": 62,
         "bird": 46, "plates": 66, "jewel": 60, "oillamp": 32, "lamp": 62}
HEIGHT = {"crock": 56, "jug": 52, "decanter": 64, "bottles": 56, "vase": 68, "urn": 50, "gourd": 46, "ginger": 56, "bowl": 18,
          "candles": 56, "trophy": 46, "clock": 50, "radio": 74, "boxradio": 40, "typewriter": 70, "hatbox": 46, "birdcage": 100,
          "globe": 75, "gramophone": 130, "phone": 42, "camera": 40, "truck": 40, "teapot": 46, "plant": 70, "cake": 58,
          "bird": 30, "plates": 80, "jewel": 32, "oillamp": 76, "lamp": 82}


def dress_shelf(d, x0, x1, y, s, rng, kinds=None, max_h=None, books=0.25, gap=(6, 18), shadow=True):
    """Fill a shelf/table surface (x0..x1 at surface y) with varied props, no two neighbours alike."""
    kinds = list(kinds or PROP_FNS.keys())
    if max_h:
        kinds = [k for k in kinds if HEIGHT[k] * s <= max_h] or kinds
    x = x0 + rng.uniform(2, 10) * s
    last = None
    while True:
        if rng.random() < books:
            w = rng.uniform(50, 90)
            if x + w * s > x1:
                break
            bw = book_row(d, x, y, s, rng, maxw=w, lean=True)
            x += bw + rng.uniform(*gap) * s
            last = "books"
            continue
        k = rng.choice(kinds)
        tries = 0
        while k == last and tries < 5:
            k = rng.choice(kinds); tries += 1
        w = WIDTH[k] * s
        if x + w > x1:
            # try something narrower
            narrow = [q for q in kinds if WIDTH[q] * s <= x1 - x]
            if not narrow:
                break
            k = rng.choice(narrow); w = WIDTH[k] * s
        cx = x + w / 2
        if shadow:
            cast_wall(d, cx, y, w * 0.8, HEIGHT[k] * s, op=0.16)
        PROP_FNS[k](d, cx, y, s, rng)
        x += w + rng.uniform(*gap) * s
        last = k
    return x


# ===================================================================== furniture & big bits
def dresser(d, x, y, w, h, col=WOOD, seed=1, drawers=3, legs=True, depth=18):
    """Chest of drawers standing on floor y (bottom), front width w, height h."""
    top = y - h
    lh = 14 if legs else 0
    if legs:
        for lx in (x + 8, x + w - 20):
            d.path("M%s %sh12l-2 %sh-8Z" % (f(lx), f(y - lh), f(lh)), shade(col, 0.35), INK, 2)
    box3(d, x, top, w, h - lh, depth, col, seed)
    dh = (h - lh - 14) / drawers
    for i in range(drawers):
        yy = top + 8 + i * dh
        d.rect(x + 8, yy, w - 16, dh - 6, shade(col, 0.08), INK, 2, rx=2)
        d.path("M%s %sh%s" % (f(x + 10), f(yy + 2.5), f(w - 20)), "none", RIM, 1.8, 0.55)
        d.path("M%s %sh%s" % (f(x + 10), f(yy + dh - 8.5), f(w - 20)), "none", shade(col, 0.4), 2, 0.6)
        for hx in (x + w * 0.3, x + w * 0.7):
            d.path("M%s %sq8 6 16 0" % (f(hx - 8), f(yy + dh / 2 - 4)), "none", INK, 4)
            d.path("M%s %sq8 6 16 0" % (f(hx - 8), f(yy + dh / 2 - 4)), "none", BRASS, 2.2)
    return top - depth


def fg_leaves(d, x, y, s=1.0, col="#3a2a1c", seed=1, flip=1, n=7, op=0.92):
    """Out-of-focus foreground foliage (low-contrast, no fine detail) cropped by the frame edge."""
    r = random.Random(seed)
    sh = ""
    hi = ""
    for i in range(n):
        a = math.radians(r.uniform(-150, -20) if flip > 0 else r.uniform(-160, -30))
        L = r.uniform(150, 260) * s
        bx, by = x + r.uniform(-30, 30) * s, y
        ex, ey = bx + math.cos(a) * L * flip, by + math.sin(a) * L
        nx, ny = -math.sin(a) * L * 0.28 * flip, math.cos(a) * L * 0.28
        p = "M%s %sQ%s %s %s %sQ%s %s %s %sZ" % (f(bx), f(by), f((bx + ex) / 2 + nx), f((by + ey) / 2 + ny), f(ex), f(ey), f((bx + ex) / 2 - nx), f((by + ey) / 2 - ny), f(bx), f(by))
        sh += p
        hi += "M%s %sQ%s %s %s %s" % (f(bx), f(by), f((bx + ex) / 2 + nx * 0.3), f((by + ey) / 2 + ny * 0.3), f(ex), f(ey))
    d.path(sh, col, op=op)
    d.path(hi, "none", shade(col, -0.25), 3, op * 0.6)


def fg_post(d, x, w, col=WOOD_D, side=1, y0=0, y1=720, seed=1):
    """Cropped foreground door/window jamb with moulding and grain, very dark & warm."""
    d.rect(x, y0, w, y1 - y0, col)
    grain_lines(d, x + 4, y0, w - 8, y1 - y0, shade(col, 0.3), seed, vertical=True, op=0.5)
    ex = x + w if side > 0 else x
    d.path("M%s %sV%s" % (f(ex - side * 10), f(y0), f(y1)), "none", shade(col, -0.25), 6, 0.7)
    d.path("M%s %sV%s" % (f(ex - side * 2), f(y0), f(y1)), "none", RIM, 3, 0.55)
    d.path("M%s %sV%s" % (f(ex), f(y0), f(y1)), "none", INK, 3)


def wall_shelf(d, x, y, w, col=WOOD, t=14, brackets=True, seed=1):
    """Shelf board whose TOP surface is at y."""
    d.rect(x + SUN * 10, y + t, w, 14, SHADOW, op=0.22)
    if brackets:
        for bx in (x + 30, x + w - 46):
            d.path("M%s %sh16v4l-12 26h-4Z" % (f(bx), f(y + t)), BRASS, INK, 2)
    d.rect(x - 2, y - 4, w + 4, 5, shade(col, -0.2), INK, 2)
    board(d, x, y, w, t, col, seed)
