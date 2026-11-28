"""SVG helpers for the P3 item art (512x512, transparent, centred, contact shadow).

Style (DESIGN.md §3): flat shapes, 2-3 tones per material, dark warm brown outline (#3b2a20),
soft contact shadow. Only paths/ellipses/gradients/clipPaths/opacity -- no filters, masks or text.
"""
import math
import random
import re
import zlib

INK = "#3b2a20"
SW = 6           # silhouette outline width on the 512 canvas (inner detail lines are thinner)
OSCALE = 0.62    # explicit sw= values in the item code were tuned for the old 10 px outline
REG = {}
POST = {}   # item id -> [fn(doc)] hero-detail passes drawn on top (see heroes.py)


def post(item_id):
    def deco(fn):
        POST.setdefault(item_id, []).append(fn)
        return fn
    return deco


def item(item_id):
    def deco(fn):
        REG[item_id] = fn
        return fn
    return deco


# --- colour ---------------------------------------------------------------
def _rgb(h):
    h = h.lstrip("#")
    return [int(h[i:i + 2], 16) for i in (0, 2, 4)]


def mix(a, b, t):
    A, B = _rgb(a), _rgb(b)
    return "#%02x%02x%02x" % tuple(int(round(A[i] + (B[i] - A[i]) * t)) for i in range(3))


def lum(c):
    r, g, b = _rgb(c)
    return (0.299 * r + 0.587 * g + 0.114 * b) / 255.0


def dk(c, t=0.22):
    return mix(c, "#2a1810", t)


def lt(c, t=0.3):
    return mix(c, "#fff8e8", t)


# --- numbers / paths ------------------------------------------------------
def f(v):
    v = round(v * 2) / 2.0   # half-pixel precision on the 512 canvas keeps files small
    if v == int(v):
        return str(int(v))
    return ("%.1f" % v)


def g2(v):
    return ("%.2f" % v).rstrip("0").rstrip(".") or "0"


def P(x, y):
    return "%s %s" % (f(x), f(y))


def smooth(pts, closed=True, t=1.0):
    """Catmull-Rom through pts. A point (x, y, 'c') is a sharp corner."""
    n = len(pts)
    Q = [(p[0], p[1]) for p in pts]
    sharp = [len(p) > 2 and p[2] == 'c' for p in pts]
    d = "M" + P(*Q[0])
    rng = range(n) if closed else range(n - 1)
    for i in rng:
        p0 = Q[(i - 1) % n] if (closed or i > 0) else Q[i]
        p1 = Q[i]
        p2 = Q[(i + 1) % n]
        p3 = Q[(i + 2) % n] if (closed or i + 2 < n) else p2
        k = t / 6.0
        c1 = p1 if sharp[i] else (p1[0] + (p2[0] - p0[0]) * k, p1[1] + (p2[1] - p0[1]) * k)
        c2 = p2 if sharp[(i + 1) % n] else (p2[0] - (p3[0] - p1[0]) * k, p2[1] - (p3[1] - p1[1]) * k)
        d += "C%s %s %s" % (P(*c1), P(*c2), P(*p2))
    return d + ("Z" if closed else "")


def poly(pts, closed=True):
    d = "M" + " L".join(P(x, y) for x, y in pts)
    return d + ("Z" if closed else "")


def ell(cx, cy, rx, ry=None):
    ry = rx if ry is None else ry
    return "M%s A%s %s 0 1 0 %s A%s %s 0 1 0 %sZ" % (
        P(cx - rx, cy), f(rx), f(ry), P(cx + rx, cy), f(rx), f(ry), P(cx - rx, cy))


def rrect(x, y, w, h, r=0):
    if r <= 0:
        return poly([(x, y), (x + w, y), (x + w, y + h), (x, y + h)])
    r = min(r, w / 2, h / 2)
    return ("M%s H%s A%s %s 0 0 1 %s V%s A%s %s 0 0 1 %s H%s A%s %s 0 0 1 %s V%s A%s %s 0 0 1 %sZ" % (
        P(x + r, y), f(x + w - r), f(r), f(r), P(x + w, y + r), f(y + h - r), f(r), f(r), P(x + w - r, y + h),
        f(x + r), f(r), f(r), P(x, y + h - r), f(y + r), f(r), f(r), P(x + r, y)))


def lathe(profile, cx=256, sharp_ends=True):
    """Symmetric silhouette from a right-hand profile [(dx, y), ...] listed top -> bottom.
    Items may carry a third element 'c' for a sharp corner."""
    right = [(cx + p[0], p[1]) + tuple(p[2:]) for p in profile]
    left = [(cx - p[0], p[1]) + tuple(p[2:]) for p in reversed(profile)]
    pts = right + left
    if sharp_ends:
        pts[0] = pts[0][:2] + ('c',)
        pts[len(right) - 1] = pts[len(right) - 1][:2] + ('c',)
        pts[len(right)] = pts[len(right)][:2] + ('c',)
        pts[-1] = pts[-1][:2] + ('c',)
    return smooth(pts)


def arc_pts(cx, cy, rx, ry, a0, a1, n=12):
    return [(cx + rx * math.cos(math.radians(a0 + (a1 - a0) * i / n)),
             cy + ry * math.sin(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n + 1)]


def rot(pts, ang, cx, cy):
    a = math.radians(ang)
    c, s = math.cos(a), math.sin(a)
    return [(cx + (p[0] - cx) * c - (p[1] - cy) * s, cy + (p[0] - cx) * s + (p[1] - cy) * c) + tuple(p[2:]) for p in pts]


# --- document -------------------------------------------------------------
class Doc:
    def __init__(self):
        self.defs = []
        self.body = []
        self.n = 0
        self.item_id = "x"
        self.mat = None
        self.rng = random.Random(1)

    def start(self, item_id, mat=None):
        self.item_id = item_id
        self.mat = mat
        self.rng = random.Random(zlib.crc32(item_id.encode()))

    def uid(self, p="k"):
        self.n += 1
        return "%s%d" % (p, self.n)

    def raw(self, s):
        self.body.append(s)

    def ref(self, d):
        """Long paths that a part repeats (fills, shading copies, rim, outline) go into <defs> once."""
        if len(d) < 70:
            return None
        if not hasattr(self, "_refs"):
            self._refs = {}
        if d not in self._refs:
            pid = self.uid("p")
            self.defs.append('<path id="%s" d="%s"/>' % (pid, d))
            self._refs[d] = pid
        return self._refs[d]

    def emit(self, d, attrs):
        pid = self.ref(d)
        if pid:
            self.raw('<use xlink:href="#%s" %s/>' % (pid, attrs))
        else:
            self.raw('<path d="%s" %s/>' % (d, attrs))

    # basic marks
    def fill(self, d, col, op=None, tf=None):
        a = 'fill="%s"' % col
        if op is not None and op < 1:
            a += ' opacity="%.2f"' % op
        if tf:
            a += ' transform="%s"' % tf
        self.emit(d, a)

    def line(self, d, sw=6, col=INK, op=None, cap="round"):
        if col == INK and sw > 3:
            sw = max(2.4, sw * 0.7)   # inner ink detail lines stay finer than the silhouette
        a = 'fill="none" stroke="%s" stroke-width="%s" stroke-linecap="%s" stroke-linejoin="round"' % (col, f(sw), cap)
        if op is not None and op < 1:
            a += ' opacity="%.2f"' % op
        self.emit(d, a)

    def outline(self, d, sw=SW):
        self.emit(d, 'fill="none" stroke="%s" stroke-width="%s" stroke-linecap="round" stroke-linejoin="round"' % (INK, f(sw)))

    def shape(self, d, col, sw=SW):
        """filled + outlined shape"""
        self.emit(d, 'fill="%s" stroke="%s" stroke-width="%s" stroke-linejoin="round"' % (col, INK, f(sw)))

    def grad(self, stops, x1=0, y1=0, x2=0, y2=1):
        key = ("L", tuple(stops), x1, y1, x2, y2)
        if not hasattr(self, "_grads"):
            self._grads = {}
        if key in self._grads:
            return self._grads[key]
        gid = self.uid("g")
        self._grads[key] = "url(#%s)" % gid
        s = "".join('<stop offset="%s" stop-color="%s"%s/>' % (
            g2(o), c, (' stop-opacity="%.2f"' % a) if a < 1 else "") for o, c, a in
            [(st + (1,))[:3] if len(st) == 2 else st for st in stops])
        self.defs.append('<linearGradient id="%s" x1="%s" y1="%s" x2="%s" y2="%s">%s</linearGradient>' % (
            gid, g2(x1), g2(y1), g2(x2), g2(y2), s))
        return "url(#%s)" % gid

    def rgrad(self, stops, cx=0.5, cy=0.5, r=0.5):
        gid = self.uid("g")
        s = "".join('<stop offset="%s" stop-color="%s"%s/>' % (
            g2(o), c, (' stop-opacity="%.2f"' % a) if a < 1 else "") for o, c, a in
            [(st + (1,))[:3] if len(st) == 2 else st for st in stops])
        self.defs.append('<radialGradient id="%s" cx="%s" cy="%s" r="%s">%s</radialGradient>' % (
            gid, g2(cx), g2(cy), g2(r), s))
        return "url(#%s)" % gid

    def clip_open(self, d):
        cid = self.uid()
        self.defs.append('<clipPath id="%s"><path d="%s"/></clipPath>' % (cid, d))
        self.raw('<g clip-path="url(#%s)">' % cid)

    def clip_close(self):
        self.raw("</g>")

    def part(self, d, base, shade=None, light=None, sw=None, auto=None, shade_col=None, light_col=None,
             extra=None, hi=None, mat="default", rim=True):
        """A material piece: base fill, clipped 3-tone shading, material texture, rim light, outline.
        shade / light: lists of path d's in the darker / lighter tone.  auto=(dx, dy): automatic
        crescent shade (bounce-light edge, deep core, half tone) on the +dx,+dy side.  extra(doc) draws
        more details inside the clip.  hi: list of (d, colour, opacity).  mat: material texture name
        (see MATERIALS), "default" = the item's default material, None = plain."""
        sc = shade_col or dk(base, 0.24)
        lc = light_col or lt(base, 0.32)
        deep = mix(sc, "#2a1810", 0.28)
        bb = bbox(d)
        area = (bb[2] - bb[0]) * (bb[3] - bb[1])
        if mat == "default":
            mat = self.mat if area > 2600 else None
            if mat in ("wood", "painted_wood", "leather", "iron", "felt", "enamel") and lum(base) > 0.8:
                mat = "paper"   # dials, labels, paper sheets on otherwise wooden/metal objects
            elif mat in ("bronze", "brass", "tin", "canvas") and lum(base) > 0.8:
                mat = None      # marble plinths, white tin paint, mounts
        if sw is None:
            sw = SW
        else:
            sw = max(2.6, sw * OSCALE)
        self.fill(d, base)
        self.clip_open(d)
        if auto:
            ax, ay = auto
            self.fill(d, sc)
            self.fill(d, deep, tf="translate(%s %s)" % (f(-ax * 0.22), f(-ay * 0.22)))
            self.fill(d, sc, tf="translate(%s %s)" % (f(-ax * 0.6), f(-ay * 0.6)))
            self.fill(d, base, tf="translate(%s %s)" % (f(-ax), f(-ay)))
        for s in (shade or []):
            self.fill(s, sc)
        if shade and area > 2600:
            # a thin deep core inside the first shade shape for a third tone
            self.emit(shade[0], 'fill="%s" opacity="0.45" transform="translate(5 3)"' % deep)
            self.fill(shade[0], sc, tf="translate(9 6)")
        for s in (light or []):
            self.fill(s, lc)
        for h in (hi or []):
            self.fill(h[0], h[1], h[2] if len(h) > 2 else None)
        if mat and mat in MATERIALS:
            MATERIALS[mat](self, d, bb, base, sc, lc)
        if extra:
            extra(self)
        if rim and area > 900:
            # rim light: a light stroke inset along the lit (upper-left / -auto) edge
            rx, ry = (auto if auto else (4, 5))
            k = 5.0 / max(1.0, math.hypot(rx, ry))
            self.emit(d, 'fill="none" stroke="%s" stroke-width="%s" opacity="0.55" transform="translate(%s %s)"' % (
                lt(base, 0.55), f(min(5, max(2.5, math.sqrt(area) * 0.02))), f(rx * k * 1.1), f(ry * k * 1.1)))
        self.clip_close()
        if sw:
            if area > 5000:
                # weighted line: a little heavier on the shadow side
                self.emit(d, 'fill="none" stroke="%s" stroke-width="%s" stroke-linejoin="round" transform="translate(1.4 1.8)"' % (
                    INK, f(sw * 0.9)))
            self.outline(d, sw)

    def dash(self, d, sw, col, dash, op=None):
        a = 'fill="none" stroke="%s" stroke-width="%s" stroke-linecap="round" stroke-dasharray="%s"' % (col, f(sw), dash)
        if op is not None and op < 1:
            a += ' opacity="%.2f"' % op
        self.raw('<path d="%s" %s/>' % (d, a))

    def mark(self, d, sw=2.2, op=0.6):
        """An impressed/stamped mark: dark groove with a light lip below-right."""
        self.raw('<path d="%s" fill="none" stroke="#fff8e8" stroke-width="%s" stroke-linecap="round" stroke-linejoin="round" opacity="%.2f" transform="translate(0.9 1.1)"/>' % (d, f(sw), op * 0.8))
        self.raw('<path d="%s" fill="none" stroke="%s" stroke-width="%s" stroke-linecap="round" stroke-linejoin="round" opacity="%.2f"/>' % (d, INK, f(sw), op))

    def shadow(self, cx=256, cy=452, rx=170, ry=26):
        g = self.rgrad([(0, INK, 0.36), (0.6, INK, 0.2), (1, INK, 0)])
        self.raw('<ellipse cx="%s" cy="%s" rx="%s" ry="%s" fill="%s"/>' % (f(cx), f(cy), f(rx), f(ry), g))

    def svg(self, scale=1.0):
        if scale != 1.0:
            self.body.insert(0, '<g transform="translate(256 452) scale(%s) translate(-256 -452)">' % f(scale))
            self.body.append("</g>")
        return ('<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="512" height="512" viewBox="0 0 512 512">'
                + ("<defs>" + "".join(self.defs) + "</defs>" if self.defs else "")
                + "".join(self.body) + "</svg>")


# --- geometry helpers for textures ----------------------------------------
def bbox(d):
    """Approximate bounding box (x0, y0, x1, y1) of an absolute path."""
    toks = re.findall(r"[MLCHVAZQSTmlchvazqst]|-?\d*\.?\d+(?:e-?\d+)?", d)
    xs, ys = [], []
    cmd = "M"
    i = 0
    x = y = 0.0
    while i < len(toks):
        t = toks[i]
        if t.isalpha():
            cmd = t.upper()
            i += 1
            continue
        try:
            if cmd in "MLT":
                x, y = float(toks[i]), float(toks[i + 1]); i += 2
                xs.append(x); ys.append(y)
            elif cmd in "CSQ":
                n = {"C": 3, "S": 2, "Q": 2}[cmd]
                for k in range(n):
                    x, y = float(toks[i]), float(toks[i + 1]); i += 2
                    xs.append(x); ys.append(y)
            elif cmd == "H":
                x = float(toks[i]); i += 1; xs.append(x); ys.append(y)
            elif cmd == "V":
                y = float(toks[i]); i += 1; xs.append(x); ys.append(y)
            elif cmd == "A":
                rx, ry = float(toks[i]), float(toks[i + 1])
                x, y = float(toks[i + 5]), float(toks[i + 6]); i += 7
                xs += [x - rx, x + rx]; ys += [y - ry, y + ry]
            else:
                i += 1
        except (IndexError, ValueError):
            break
    if not xs:
        return (0, 0, 0, 0)
    return (min(xs), min(ys), max(xs), max(ys))


def walk(rng, x, y, steps, seg, ang, wob):
    pts = [(x, y)]
    for _ in range(steps):
        ang += rng.uniform(-wob, wob)
        x += seg * math.cos(ang) * rng.uniform(0.6, 1.2)
        y += seg * math.sin(ang) * rng.uniform(0.6, 1.2)
        pts.append((x, y))
    return pts


def multi_line(segs):
    return "".join("M" + " L".join(P(*q) for q in s) for s in segs if len(s) > 1)


def dots_path(pts):
    return "".join("M%d %dh0" % (round(x), round(y)) for x, y in pts)


def blob(rng, cx, cy, r, n=7):
    pts = []
    for i in range(n):
        a = i * 2 * math.pi / n
        rr = r * rng.uniform(0.65, 1.2)
        pts.append((cx + rr * math.cos(a), cy + rr * math.sin(a) * 0.85))
    return smooth(pts)


# --- material textures (drawn inside a part's clip) ------------------------
def _box(bb):
    x0, y0, x1, y1 = bb
    return x0, y0, x1, y1, max(1.0, x1 - x0), max(1.0, y1 - y0)


def m_wood(doc, d, bb, base, sc, lc, horizontal=None):
    x0, y0, x1, y1, w, h = _box(bb)
    rng = doc.rng
    hor = (w >= h) if horizontal is None else horizontal
    span, across = (w, h) if hor else (h, w)
    n = int(max(3, min(16, across / 11)))
    dark, darker, light = dk(base, 0.38), dk(base, 0.55), lt(base, 0.28)
    segs_d, segs_l = [], []
    for i in range(n):
        o = (i + rng.uniform(0.2, 0.8)) / n * across
        pts = []
        steps = 6
        ph = rng.uniform(0, 6.28)
        amp = rng.uniform(1.5, 5.5)
        for k in range(steps + 1):
            t = k / steps
            a = -8 + (span + 16) * t
            b = o + amp * math.sin(ph + t * rng.uniform(2.5, 5.0))
            pts.append((x0 + a, y0 + b) if hor else (x0 + b, y0 + a))
        if rng.random() < 0.25:
            segs_l.append(pts)
        else:
            segs_d.append(pts)
    doc.line(smooth(segs_d[0], closed=False) if len(segs_d) == 1 else "".join(smooth(s, closed=False) for s in segs_d), 1.8, dark, 0.42)
    if segs_l:
        doc.line("".join(smooth(s, closed=False) for s in segs_l), 2.4, light, 0.3)
    # cathedral figure on bigger boards (nested arches in the grain)
    if w * h > 12000:
        cx, cy = x0 + w * rng.uniform(0.35, 0.65), y0 + h * rng.uniform(0.35, 0.65)
        segs = []
        for r in range(3):
            a = across * (0.1 + 0.09 * r)
            ln = span * (0.12 + 0.07 * r)
            if hor:
                segs.append(smooth([(cx + ln, cy - a), (cx - ln * 0.6, cy - a * 0.3), (cx - ln * 0.75, cy), (cx - ln * 0.6, cy + a * 0.3), (cx + ln, cy + a)], closed=False))
            else:
                segs.append(smooth([(cx - a, cy + ln), (cx - a * 0.3, cy - ln * 0.6), (cx, cy - ln * 0.75), (cx + a * 0.3, cy - ln * 0.6), (cx + a, cy + ln)], closed=False))
        doc.line("".join(segs), 1.6, darker, 0.38)
    # long soft sheen band
    if hor:
        doc.fill(rrect(x0, y0 + h * 0.18, w, max(3, h * 0.08)), "#fff4dc", 0.12)
    else:
        doc.fill(rrect(x0 + w * 0.18, y0, max(3, w * 0.08), h), "#fff4dc", 0.12)
    doc.line(d, 12, darker, 0.14)


def m_glaze(doc, d, bb, base, sc, lc, craze=True):
    x0, y0, x1, y1, w, h = _box(bb)
    rng = doc.rng
    # glaze pools darker toward the foot and in the crevices
    g = doc.grad([(0, sc, 0), (0.55, sc, 0), (1, dk(sc, 0.35), 0.75)])
    doc.fill(rrect(x0, y0, w, h), g)
    # runs/drips of thicker glaze
    for i in range(int(max(2, w / 60))):
        dx = x0 + w * rng.uniform(0.12, 0.88)
        dy = y1 - h * rng.uniform(0.12, 0.22)
        dl = h * rng.uniform(0.06, 0.12)
        dw = rng.uniform(4, 8)
        doc.fill(smooth([(dx - dw, dy, 'c'), (dx - dw * 0.6, dy + dl * 0.7), (dx, dy + dl), (dx + dw * 0.6, dy + dl * 0.7), (dx + dw, dy, 'c')]),
                 dk(sc, 0.25), 0.4)
    if craze and w * h > 5000:
        segs = []
        for i in range(int(min(22, w * h / 2600))):
            sx, sy = x0 + w * rng.random(), y0 + h * rng.random()
            segs.append(walk(rng, sx, sy, rng.randint(2, 4), rng.uniform(12, 24), rng.uniform(0, 6.28), 1.2))
        doc.line(multi_line(segs), 1.1, dk(base, 0.5), 0.32)
    # wet gloss: a curved window highlight and a tiny specular dot
    gx = x0 + w * 0.24
    doc.line(smooth([(gx + w * 0.05, y0 + h * 0.2), (gx - w * 0.02, y0 + h * 0.4), (gx + w * 0.01, y0 + h * 0.62)], closed=False),
             max(3, w * 0.03), "#ffffff", 0.5)
    doc.fill(ell(gx + w * 0.06, y0 + h * 0.14, max(2.5, w * 0.018)), "#ffffff", 0.85)
    doc.line(d, 10, dk(sc, 0.3), 0.18)


def m_enamel(doc, d, bb, base, sc, lc):
    m_glaze(doc, d, bb, base, sc, lc, craze=False)


def m_metal(doc, d, bb, base, sc, lc, tarnish=0.0, warm=True):
    x0, y0, x1, y1, w, h = _box(bb)
    rng = doc.rng
    vert = h >= w * 0.5
    # reflection bands: dark core band + bright specular streaks
    if vert:
        doc.fill(poly([(x0 + w * 0.58, y0), (x0 + w * 0.76, y0), (x0 + w * 0.72, y1), (x0 + w * 0.54, y1)]), dk(base, 0.4), 0.35)
        doc.fill(poly([(x0 + w * 0.2, y0), (x0 + w * 0.27, y0), (x0 + w * 0.24, y1), (x0 + w * 0.17, y1)]), "#fffbe8", 0.55)
        doc.fill(poly([(x0 + w * 0.31, y0), (x0 + w * 0.33, y0), (x0 + w * 0.3, y1), (x0 + w * 0.28, y1)]), "#fffbe8", 0.4)
        doc.fill(poly([(x0 + w * 0.84, y0), (x0 + w * 0.88, y0), (x0 + w * 0.86, y1), (x0 + w * 0.82, y1)]), lt(base, 0.4), 0.4)
    else:
        doc.fill(rrect(x0, y0 + h * 0.55, w, h * 0.2), dk(base, 0.4), 0.3)
        doc.fill(rrect(x0, y0 + h * 0.2, w, max(2, h * 0.07)), "#fffbe8", 0.55)
        doc.fill(rrect(x0, y0 + h * 0.32, w, max(1.5, h * 0.025)), "#fffbe8", 0.35)
    # fine brushed lines
    segs = []
    for i in range(int(min(10, max(w, h) / 22))):
        if vert:
            xx = x0 + w * rng.random()
            segs.append([(xx, y0 + h * rng.uniform(0, 0.4)), (xx + rng.uniform(-3, 3), y0 + h * rng.uniform(0.5, 1))])
        else:
            yy = y0 + h * rng.random()
            segs.append([(x0 + w * rng.uniform(0, 0.4), yy), (x0 + w * rng.uniform(0.5, 1), yy + rng.uniform(-2, 2))])
    doc.line(multi_line(segs), 1, "#ffffff", 0.25)
    if tarnish > 0:
        tc = mix(base, "#4b5a36" if warm else "#3a3a40", 0.65)
        for i in range(int(3 + tarnish * 6)):
            bx = x0 + w * rng.uniform(0, 1)
            by = y0 + h * (rng.uniform(0.55, 1.0) if rng.random() < 0.7 else rng.uniform(0, 1))
            doc.fill(blob(rng, bx, by, max(4, min(w, h) * rng.uniform(0.05, 0.12))), tc, 0.18 + tarnish * 0.15)
        doc.line(d, 14, tc, 0.18 * tarnish + 0.06)


def m_brass(doc, d, bb, base, sc, lc):
    m_metal(doc, d, bb, base, sc, lc, tarnish=0.8)


def m_silver(doc, d, bb, base, sc, lc):
    m_metal(doc, d, bb, base, sc, lc, tarnish=0.45, warm=False)


def m_chrome(doc, d, bb, base, sc, lc):
    m_metal(doc, d, bb, base, sc, lc, tarnish=0.0, warm=False)


def m_bronze(doc, d, bb, base, sc, lc):
    x0, y0, x1, y1, w, h = _box(bb)
    rng = doc.rng
    m_metal(doc, d, bb, base, sc, lc, tarnish=0.0)
    # verdigris in the recesses
    for i in range(int(4 + w * h / 4000)):
        bx = x0 + w * rng.random()
        by = y0 + h * rng.uniform(0.3, 1)
        doc.fill(blob(rng, bx, by, rng.uniform(4, 11)), "#6f9c83", 0.45)
    doc.line(d, 12, "#5f8f7a", 0.4)


def m_iron(doc, d, bb, base, sc, lc):
    x0, y0, x1, y1, w, h = _box(bb)
    rng = doc.rng
    n = int(min(160, w * h / 160))
    doc.line(dots_path([(x0 + w * rng.random(), y0 + h * rng.random()) for _ in range(n)]), 2.2, dk(base, 0.5), 0.35)
    doc.line(dots_path([(x0 + w * rng.random(), y0 + h * rng.random()) for _ in range(n // 2)]), 1.8, lt(base, 0.35), 0.3)
    doc.fill(rrect(x0, y0 + h * 0.15, w, max(2, h * 0.06)), "#ffffff", 0.12)
    for i in range(3):
        doc.fill(blob(rng, x0 + w * rng.random(), y0 + h * rng.uniform(0.5, 1), rng.uniform(5, 12)), "#8a4a28", 0.22)


def m_tin(doc, d, bb, base, sc, lc):
    """Lithographed tin: printed halftone dots + a cool metallic sheen."""
    x0, y0, x1, y1, w, h = _box(bb)
    step = 9.0 if w * h > 8000 else 12.0
    pts = []
    yy = y0 + 4
    row = 0
    while yy < y1 and len(pts) < 420:
        xx = x0 + 4 + (step / 2 if row % 2 else 0)
        while xx < x1:
            pts.append((xx, yy))
            xx += step
        yy += step * 0.87
        row += 1
    doc.line(dots_path(pts), 2.6, dk(base, 0.4), 0.42)
    doc.fill(poly([(x0 + w * 0.12, y0), (x0 + w * 0.2, y0), (x0 + w * 0.14, y1), (x0 + w * 0.06, y1)]), "#ffffff", 0.32)
    doc.fill(poly([(x0 + w * 0.24, y0), (x0 + w * 0.26, y0), (x0 + w * 0.2, y1), (x0 + w * 0.18, y1)]), "#ffffff", 0.25)


def m_paper(doc, d, bb, base, sc, lc):
    x0, y0, x1, y1, w, h = _box(bb)
    rng = doc.rng
    # toned edges, foxing spots, faint fibre hatching
    doc.line(d, 22, "#a87a44", 0.16)
    doc.line(d, 8, "#8a5e30", 0.14)
    segs = []
    k = -h
    while k < w:
        segs.append([(x0 + k, y1), (x0 + k + h, y0)])
        k += 11
    doc.line(multi_line(segs), 0.9, dk(base, 0.3), 0.12)
    for i in range(int(5 + w * h / 3500)):
        r = rng.uniform(1.5, 5.5)
        doc.fill(blob(rng, x0 + w * rng.random(), y0 + h * rng.random(), r, 6), "#9a6a3a", rng.uniform(0.18, 0.4))


def m_fabric(doc, d, bb, base, sc, lc):
    x0, y0, x1, y1, w, h = _box(bb)
    segs1, segs2 = [], []
    k = -h
    while k < w:
        segs1.append([(x0 + k, y1), (x0 + k + h, y0)])
        segs2.append([(x0 + k, y0), (x0 + k + h, y1)])
        k += 8
    doc.line(multi_line(segs1), 1.1, dk(base, 0.35), 0.16)
    doc.line(multi_line(segs2), 1.1, lt(base, 0.35), 0.13)
    # heavier hatching in the shadow side
    segs3 = []
    k = w * 0.55 - h
    while k < w:
        segs3.append([(x0 + k, y1), (x0 + k + h * 0.7, y0 + h * 0.3)])
        k += 6
    doc.line(multi_line(segs3), 1.3, dk(base, 0.45), 0.18)
    doc.line(d, 12, dk(base, 0.4), 0.14)


def m_leather(doc, d, bb, base, sc, lc):
    x0, y0, x1, y1, w, h = _box(bb)
    rng = doc.rng
    for i in range(int(4 + w * h / 5000)):
        doc.fill(blob(rng, x0 + w * rng.random(), y0 + h * rng.random(), rng.uniform(8, 20)), dk(base, 0.3), 0.15)
    segs = []
    for i in range(int(min(10, w * h / 3000))):
        segs.append(walk(rng, x0 + w * rng.random(), y0 + h * rng.random(), 3, rng.uniform(8, 14), rng.uniform(0, 6.28), 1.4))
    doc.line(multi_line(segs), 1.1, lt(base, 0.35), 0.35)
    doc.fill(rrect(x0, y0 + h * 0.12, w, max(2, h * 0.08), 3), "#fff2da", 0.13)
    doc.line(d, 16, dk(base, 0.45), 0.2)


def m_glass(doc, d, bb, base, sc, lc):
    x0, y0, x1, y1, w, h = _box(bb)
    doc.fill(poly([(x0 + w * 0.15, y1), (x0 + w * 0.3, y1), (x0 + w * 0.7, y0), (x0 + w * 0.55, y0)]), "#ffffff", 0.22)
    doc.fill(poly([(x0 + w * 0.36, y1), (x0 + w * 0.4, y1), (x0 + w * 0.8, y0), (x0 + w * 0.76, y0)]), "#ffffff", 0.18)
    doc.line(d, 7, "#ffffff", 0.22)


def m_canvas(doc, d, bb, base, sc, lc):
    x0, y0, x1, y1, w, h = _box(bb)
    rng = doc.rng
    segs = []
    for i in range(int(min(26, w * h / 1800))):
        segs.append(walk(rng, x0 + w * rng.random(), y0 + h * rng.random(), rng.randint(2, 4), rng.uniform(10, 20), rng.uniform(0, 6.28), 1.5))
    doc.line(multi_line(segs), 1.0, "#2a1a10", 0.14)
    doc.fill(rrect(x0, y0, w, h), doc.grad([(0, "#fff0c0", 0.0), (1, "#8a6a20", 0.22)], 0, 0, 1, 1))


def m_painted_wood(doc, d, bb, base, sc, lc):
    """Old paint over wood: worn-through patches showing the bare grain + edge wear."""
    x0, y0, x1, y1, w, h = _box(bb)
    rng = doc.rng
    m_wood(doc, d, bb, base, sc, lc)
    for i in range(int(2 + w * h / 9000)):
        doc.fill(blob(rng, x0 + w * rng.random(), y0 + h * rng.random(), rng.uniform(5, 12)), "#c89a6a", 0.35)


def m_plastic(doc, d, bb, base, sc, lc):
    x0, y0, x1, y1, w, h = _box(bb)
    doc.fill(ell(x0 + w * 0.3, y0 + h * 0.22, w * 0.2, h * 0.07), "#ffffff", 0.35)
    doc.fill(ell(x0 + w * 0.22, y0 + h * 0.2, max(2, w * 0.03), max(2, h * 0.025)), "#ffffff", 0.8)
    doc.line(d, 9, dk(base, 0.35), 0.2)


def m_felt(doc, d, bb, base, sc, lc):
    x0, y0, x1, y1, w, h = _box(bb)
    rng = doc.rng
    n = int(min(150, w * h / 150))
    doc.line(dots_path([(x0 + w * rng.random(), y0 + h * rng.random()) for _ in range(n)]), 1.8, dk(base, 0.3), 0.3)
    doc.line(dots_path([(x0 + w * rng.random(), y0 + h * rng.random()) for _ in range(n // 2)]), 1.6, lt(base, 0.35), 0.3)
    doc.line(d, 14, dk(base, 0.4), 0.16)


def m_gold(doc, d, bb, base, sc, lc):
    m_metal(doc, d, bb, base, sc, lc, tarnish=0.0)


MATERIALS = {
    "gold": m_gold,
    "wood": m_wood, "painted_wood": m_painted_wood, "glaze": m_glaze, "enamel": m_enamel, "brass": m_brass,
    "silver": m_silver, "chrome": m_chrome, "bronze": m_bronze, "iron": m_iron, "tin": m_tin,
    "paper": m_paper, "fabric": m_fabric, "leather": m_leather, "glass": m_glass, "canvas": m_canvas,
    "plastic": m_plastic, "felt": m_felt,
}


# --- tiny stroked glyphs for maker's marks (paths, not <text>) --------------
GLYPHS = {
    "L": [[(0, 0), (0, 1), (0.6, 1)]],
    "P": [[(0, 1), (0, 0), (0.45, 0), (0.62, 0.12), (0.62, 0.36), (0.45, 0.5), (0, 0.5)]],
    "W": [[(0, 0), (0.2, 1), (0.4, 0.35), (0.6, 1), (0.8, 0)]],
    "F": [[(0.6, 0), (0, 0), (0, 1)], [(0, 0.48), (0.45, 0.48)]],
    "V": [[(0, 0), (0.35, 1), (0.7, 0)]],
    "E": [[(0.6, 0), (0, 0), (0, 1), (0.6, 1)], [(0, 0.5), (0.45, 0.5)]],
    "C": [[(0.65, 0.12), (0.45, 0), (0.18, 0.05), (0, 0.35), (0, 0.65), (0.18, 0.95), (0.45, 1), (0.65, 0.88)]],
    "R": [[(0, 1), (0, 0), (0.45, 0), (0.62, 0.12), (0.62, 0.36), (0.45, 0.5), (0, 0.5)], [(0.3, 0.5), (0.65, 1)]],
    "&": [[(0.7, 1), (0.1, 0.35), (0.15, 0.05), (0.35, 0), (0.48, 0.15), (0.05, 0.7), (0.15, 0.95), (0.45, 0.95), (0.7, 0.6)]],
    "S": [[(0.6, 0.1), (0.4, 0), (0.12, 0.05), (0.05, 0.25), (0.6, 0.7), (0.55, 0.92), (0.3, 1), (0, 0.9)]],
    ".": [[(0.1, 0.95), (0.1, 0.96)]],
    "1": [[(0.1, 0.2), (0.35, 0), (0.35, 1)]],
    "9": [[(0.55, 0.45), (0.3, 0.5), (0.05, 0.35), (0.1, 0.05), (0.4, 0), (0.6, 0.2), (0.55, 0.7), (0.3, 1), (0.05, 0.92)]],
    "2": [[(0.05, 0.2), (0.25, 0), (0.5, 0.05), (0.55, 0.3), (0, 1), (0.6, 1)]],
}


def glyphs(s, x, y, h, gap=0.25):
    """Path d for a short string drawn with stroked glyphs, top-left at (x, y), height h."""
    out = ""
    cx = x
    for ch in s:
        if ch == " ":
            cx += h * 0.5
            continue
        strokes = GLYPHS.get(ch, [])
        wmax = 0.0
        for st in strokes:
            out += "M" + " L".join(P(cx + px * h, y + py * h) for px, py in st)
            wmax = max(wmax, max(px for px, py in st))
        cx += (wmax + gap) * h
    return out


def spur_mark(d, x, y, s=1.0, op=0.65):
    """Larkspur Pottery Works: a three-petal spur over 'LPW', impressed."""
    pet = ""
    for ang in (-35, 0, 35):
        pts = rot([(x, y), (x - 3.2 * s, y - 7 * s), (x, y - 12 * s), (x + 3.2 * s, y - 7 * s)], ang, x, y)
        pet += smooth(pts)
    pet += smooth([(x, y), (x + 5 * s, y + 3 * s), (x + 11 * s, y + 1 * s)], closed=False)
    d.mark(pet, 1.6 * s, op)
    d.mark(glyphs("LPW", x - 10 * s, y + 5 * s, 8 * s, 0.3), 1.6 * s, op)
