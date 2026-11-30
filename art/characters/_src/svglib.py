"""Tiny SVG authoring helpers shared by the P2 art generators (characters + backgrounds).

Only emits features ThorVG (Godot 4.3's SVG importer) handles well: paths, circles,
ellipses, rects, linear/radial gradients, opacity and clip paths. No filters/masks/text.
"""
import math
import re

INK = "#3b2a20"


def f(v):
    """Compact number formatting."""
    if isinstance(v, float):
        if abs(v) >= 20:
            return str(int(round(v)))
        s = "%.1f" % v
        if s.endswith(".0"):
            s = s[:-2]
        if s == "-0":
            s = "0"
        return s
    return str(v)


def smooth(pts, closed=True, t=1.0):
    """Catmull-Rom spline through pts -> cubic bezier path data.
    A point given as (x, y, 'c') is a sharp corner (no smoothing through it)."""
    n = len(pts)
    P = [(p[0], p[1]) for p in pts]
    sharp = [len(p) > 2 and p[2] == 'c' for p in pts]
    d = "M%s %s" % (f(P[0][0]), f(P[0][1]))
    rng = range(n) if closed else range(n - 1)
    for i in rng:
        p0 = P[(i - 1) % n] if (closed or i > 0) else P[i]
        p1 = P[i]
        p2 = P[(i + 1) % n]
        p3 = P[(i + 2) % n] if (closed or i + 2 < n) else p2
        k = t / 6.0
        if sharp[i]:
            c1 = p1
        else:
            c1 = (p1[0] + (p2[0] - p0[0]) * k, p1[1] + (p2[1] - p0[1]) * k)
        if sharp[(i + 1) % n]:
            c2 = p2
        else:
            c2 = (p2[0] - (p3[0] - p1[0]) * k, p2[1] - (p3[1] - p1[1]) * k)
        d += "C%s %s %s %s %s %s" % (f(c1[0]), f(c1[1]), f(c2[0]), f(c2[1]), f(p2[0]), f(p2[1]))
    if closed:
        d += "Z"
    return d


def poly(pts, closed=True):
    d = "M" + " L".join("%s %s" % (f(x), f(y)) for x, y in pts)
    return d + ("Z" if closed else "")


_ATTR = re.compile(r'(\w[\w-]*)="([^"]*)"')


def _geom(el):
    """(path data, attribute key) for a mergeable element, else (None, None)."""
    if el.startswith("<path ") and el.endswith("/>"):
        a = dict(_ATTR.findall(el))
        if a.get("fill") != "none" or "transform" in a or "stroke-dasharray" in a:
            return None, None
        g = a.pop("d")
    elif el.startswith("<circle ") and el.endswith("/>"):
        a = dict(_ATTR.findall(el))
        cx, cy, r = float(a.pop("cx")), float(a.pop("cy")), float(a.pop("r"))
        g = "M%s %sa%s %s 0 1 0 %s 0a%s %s 0 1 0 %s 0z" % (f(cx - r), f(cy), f(r), f(r), f(2 * r), f(r), f(r), f(-2 * r))
    elif el.startswith("<rect ") and el.endswith("/>"):
        a = dict(_ATTR.findall(el))
        if "rx" in a or "transform" in a:
            return None, None
        x, y, w, h = (float(a.pop(k)) for k in ("x", "y", "width", "height"))
        g = "M%s %sh%sv%sh%sz" % (f(x), f(y), f(w), f(h), f(-w))
    else:
        return None, None
    key = "".join(' %s="%s"' % kv for kv in sorted(a.items()))
    return g, key


class Doc:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.defs = []
        self.body = []
        self._id = 0

    def uid(self, p="c"):
        self._id += 1
        return "%s%d" % (p, self._id)

    def add(self, s):
        self.body.append(s)

    def path(self, d, fill="none", stroke=None, sw=4, op=None, extra=""):
        a = '<path d="%s" fill="%s"' % (d, fill)
        if stroke:
            a += ' stroke="%s" stroke-width="%s" stroke-linejoin="round" stroke-linecap="round"' % (stroke, f(sw))
        if op is not None and op < 1:
            a += ' opacity="%s"' % f(round(op, 2))
        a += extra + "/>"
        self.add(a)

    def line(self, d, sw=3, col=INK, op=None):
        self.path(d, "none", col, sw, op)

    def circle(self, cx, cy, r, fill, stroke=None, sw=3, op=None):
        a = '<circle cx="%s" cy="%s" r="%s" fill="%s"' % (f(cx), f(cy), f(r), fill)
        if stroke:
            a += ' stroke="%s" stroke-width="%s"' % (stroke, f(sw))
        if op is not None and op < 1:
            a += ' opacity="%s"' % f(round(op, 2))
        self.add(a + "/>")

    def ellipse(self, cx, cy, rx, ry, fill, stroke=None, sw=3, op=None, rot=None):
        a = '<ellipse cx="%s" cy="%s" rx="%s" ry="%s" fill="%s"' % (f(cx), f(cy), f(rx), f(ry), fill)
        if stroke:
            a += ' stroke="%s" stroke-width="%s"' % (stroke, f(sw))
        if op is not None and op < 1:
            a += ' opacity="%s"' % f(round(op, 2))
        if rot:
            a += ' transform="rotate(%s %s %s)"' % (f(rot), f(cx), f(cy))
        self.add(a + "/>")

    def rect(self, x, y, w, h, fill, stroke=None, sw=3, op=None, rx=0):
        a = '<rect x="%s" y="%s" width="%s" height="%s" fill="%s"' % (f(x), f(y), f(w), f(h), fill)
        if rx:
            a += ' rx="%s"' % f(rx)
        if stroke:
            a += ' stroke="%s" stroke-width="%s" stroke-linejoin="round"' % (stroke, f(sw))
        if op is not None and op < 1:
            a += ' opacity="%s"' % f(round(op, 2))
        self.add(a + "/>")

    def _grad(self, body, gid):
        """Reuse an identical gradient already defined (same stops/geometry) instead of a duplicate."""
        key = body.replace('id="%s"' % gid, "")
        cache = self.__dict__.setdefault("_gcache", {})
        if key in cache:
            return "url(#%s)" % cache[key]
        cache[key] = gid
        self.defs.append(body)
        return "url(#%s)" % gid

    def clip(self, d):
        cid = self.uid("k")
        self.defs.append('<clipPath id="%s"><path d="%s"/></clipPath>' % (cid, d))
        return cid

    def begin(self, clip=None, transform=None, op=None):
        a = "<g"
        if clip:
            a += ' clip-path="url(#%s)"' % clip
        if transform:
            a += ' transform="%s"' % transform
        if op is not None and op < 1:
            a += ' opacity="%s"' % f(round(op, 2))
        self.add(a + ">")

    def end(self):
        self.add("</g>")

    def lingrad(self, stops, x1=0, y1=0, x2=0, y2=1, user=None):
        gid = self.uid("g")
        if user:
            a = '<linearGradient id="%s" gradientUnits="userSpaceOnUse" x1="%s" y1="%s" x2="%s" y2="%s">' % (
                gid, f(user[0]), f(user[1]), f(user[2]), f(user[3]))
        else:
            a = '<linearGradient id="%s" x1="%s" y1="%s" x2="%s" y2="%s">' % (gid, f(x1), f(y1), f(x2), f(y2))
        for s in stops:
            o, c = s[0], s[1]
            op = s[2] if len(s) > 2 else 1
            a += '<stop offset="%s" stop-color="%s"%s/>' % (f(o), c, (' stop-opacity="%s"' % f(op)) if op != 1 else "")
        return self._grad(a + "</linearGradient>", gid)

    def radgrad(self, stops, cx, cy, r, bbox=False):
        gid = self.uid("g")
        if bbox or (cx, cy, r) == (0, 0, 1):
            a = '<radialGradient id="%s" cx="0.5" cy="0.5" r="0.5">' % gid
        else:
            a = '<radialGradient id="%s" gradientUnits="userSpaceOnUse" cx="%s" cy="%s" r="%s">' % (gid, f(cx), f(cy), f(r))
        for s in stops:
            o, c = s[0], s[1]
            op = s[2] if len(s) > 2 else 1
            a += '<stop offset="%s" stop-color="%s"%s/>' % (f(o), c, (' stop-opacity="%s"' % f(op)) if op != 1 else "")
        return self._grad(a + "</radialGradient>", gid)

    def shaded(self, d, base, shades=(), stroke=INK, sw=4, op=None, rim=None):
        """Fill d with base, then paint each (d2, color[, opacity]) clipped to d, then outline.
        rim=(color, opacity, dx, dy, width): warm golden-hour rim light hugging the lit edge."""
        if op is not None:
            self.begin(op=op)
        self.path(d, base)
        if shades or rim:
            cid = self.clip(d)
            self.begin(clip=cid)
            for s in shades:
                self.path(s[0], s[1], op=(s[2] if len(s) > 2 else None))
            if rim:
                col, rop, dx, dy, w = rim
                self.begin(transform="translate(%s %s)" % (f(dx), f(dy)), op=rop)
                self.path(d, "none", col, w)
                self.end()
            self.end()
        if stroke:
            self.path(d, "none", stroke, sw)
        if op is not None:
            self.end()

    def compact(self):
        """Merge runs of consecutive elements that share every presentation attribute into one <path>:
        stroke-only paths, plain rects and circles (all emitted with the same winding, so nonzero fill
        never punches holes). Keeps files well under the 60 KB budget."""
        out = []
        run_key, run_d = None, []

        def flush():
            if run_key is not None:
                if len(run_d) == 1 and run_d[0][1] is not None:
                    out.append(run_d[0][1])
                else:
                    out.append('<path d="%s"%s/>' % ("".join(x[0] for x in run_d), run_key))
        for el in self.body:
            geo, key = _geom(el)
            if geo is None:
                flush()
                run_key, run_d = None, []
                out.append(el)
                continue
            if key != run_key:
                flush()
                run_key, run_d = key, []
            run_d.append((geo, el))
        flush()
        self.body = out

    def svg(self):
        self.compact()
        return minify_svg('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">'
                % (self.w, self.h, self.w, self.h)
                + ("<defs>" + "".join(self.defs) + "</defs>" if self.defs else "")
                + "".join(self.body) + "</svg>")


# --------------------------------------------------------------------------- path data minifier
_TOK = re.compile(r"[MmLlCcSsQqTtHhVvAaZz]|-?(?:\d+\.?\d*|\.\d+)(?:e-?\d+)?")
_NARGS = {"m": 2, "l": 2, "c": 6, "s": 4, "q": 4, "t": 2, "h": 1, "v": 1, "a": 7, "z": 0}


def _num(v):
    v = round(v, 1)
    if v == int(v):
        return str(int(v))
    s = "%.1f" % v
    if s.startswith("0."):
        s = s[1:]
    elif s.startswith("-0."):
        s = "-" + s[2:]
    return s


def _join(nums):
    out = ""
    for n in nums:
        if out and not n.startswith("-"):
            out += " "
        out += n
    return out


def minify_d(d):
    try:
        return _minify_d(d)
    except (ValueError, KeyError, IndexError, TypeError):
        return d


def _minify_d(d):
    """Re-emit path data with relative commands and minimal separators (absolute points are rounded to
    0.1 first and relative steps taken between rounded points, so nothing drifts)."""
    toks = _TOK.findall(d)
    out = []
    cx = cy = sx = sy = 0.0
    i = 0
    cmd = None
    first = True
    while i < len(toks):
        t = toks[i]
        if t.isalpha():
            cmd = t
            i += 1
            if cmd in "Zz":
                out.append("z")
                cx, cy = sx, sy
                continue
        n = _NARGS[cmd.lower()]
        args = [float(x) for x in toks[i:i + n]]
        i += n
        rel = cmd.islower()
        c = cmd.lower()
        R = lambda v: round(v, 1)
        if c == "h":
            x = R(args[0] + (cx if rel else 0))
            out.append(("h", [_num(x - cx)]))
            cx = x
            continue
        if c == "v":
            y = R(args[0] + (cy if rel else 0))
            out.append(("v", [_num(y - cy)]))
            cy = y
            continue
        if c == "a":
            x, y = R(args[5] + (cx if rel else 0)), R(args[6] + (cy if rel else 0))
            nums = [_num(args[0]), _num(args[1]), _num(args[2]), str(int(args[3])), str(int(args[4])), _num(x - cx), _num(y - cy)]
            out.append(("a", nums))
            cx, cy = x, y
            continue
        pts = []
        for k in range(0, n, 2):
            px, py = args[k], args[k + 1]
            if rel:
                px, py = px + cx, py + cy
            pts.append((R(px), R(py)))
        if c == "m":
            if first:
                out.append(("M", [_num(pts[0][0]), _num(pts[0][1])]))
                first = False
            else:
                out.append(("m", [_num(pts[0][0] - cx), _num(pts[0][1] - cy)]))
            cx, cy = pts[0]
            sx, sy = cx, cy
            cmd = "l" if rel else "L"
            continue
        out.append((c, [_num(v) for p in pts for v in (p[0] - cx, p[1] - cy)]))
        cx, cy = pts[-1]
    s = ""
    prev = None
    for o in out:
        if o == "z":
            s += "z"
            prev = "z"
            continue
        c, nums = o
        body = _join(nums)
        if c == prev and c not in "mMa":
            s += ("" if body.startswith("-") else " ") + body
        else:
            s += c + body
        prev = c
    return s


_DATTR = re.compile(r' d="([^"]*)"')


def minify_svg(svg):
    return _DATTR.sub(lambda m: ' d="%s"' % minify_d(m.group(1)), svg)
