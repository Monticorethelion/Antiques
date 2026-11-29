"""Round-8 "painted plate" post-pass, applied to every generated background (see gen_bgs.main).

The scenes are built as vector geometry; this pass turns that geometry into something that reads as
a painted VN plate, using the same line language as the character portraits:

1. Line language.  Every dark contour (the shared INK and other near-black strokes) is re-coloured
   from the colour it actually sits on in the lit render (so a line on a sunlit wall is a warm
   burnt-orange brown, a line in shadow a deep violet-brown) and re-weighted by depth: thin and
   colour-tinted on mid/far objects, fading out toward the vanishing point, and only the nearest,
   largest hero props keep a heavy near-black contour.
2. Brush layer.  The plate is rasterised (Godot's own ThorVG, so exactly what the game shows) and
   overlaid with short, slightly curved brush strokes in the locally sampled colour, value-jittered:
   long strokes on flat planes (following the perspective toward the vanishing point, or the local
   edge direction where there is one), short ones near detail, none on the crispest detail. They break
   every flat fill and soften silhouettes a little, like hand-painted gouache.
3. Shadow hatching + value-graded edge darkening.  In the darkest masses, sparse low-opacity hatch
   clusters (one <use>d hatch symbol) and a darker brush rim along strong value edges on their dark
   side, so surfaces turn instead of stopping at a uniform outline.

Everything emitted is plain paths / <use> (ThorVG-safe).
"""
import colorsys
import math
import os
import random
import re
import shutil
import subprocess
import tempfile

import numpy as np
from PIL import Image

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
GODOT = os.environ.get("GODOT", os.path.join(ROOT, ".tools", "godot"))

# scene camera hints: vanishing point (None = exterior: depth from height on screen), how much brush
# work the plate takes (stroke budget), and the deep line colour of the nearest hero contours.
SCENES = {
    "mall_interior": dict(vp=(630, 300), n=140, rims=False, k=16),
    "booth": dict(vp=(640, 330), n=1100),
    "storage_unit": dict(vp=(640, 300), n=1200),
    "storage_facility": dict(vp=None, n=1100),
    "thrift_store": dict(vp=(560, 255), n=130, rims=False, k=16),
    "antique_store": dict(vp=(640, 320), n=900),
    "estate_house": dict(vp=(640, 330), n=600),
    "estate_attic": dict(vp=(640, 320), n=1100),
    "workshop": dict(vp=(640, 330), n=1100),
    "office": dict(vp=(640, 330), n=1100),
    "diner": dict(vp=(600, 290), n=1100),
    "mall_exterior": dict(vp=None, n=1100),
    "night_street": dict(vp=None, n=900),
    "town_map": dict(vp=None, n=900, map=True),
    "online_pickup": dict(vp=(640, 330), n=1100),
}
DEEP_INK = (0x22, 0x13, 0x0c)

RAST_GD = """extends SceneTree
func _init():
\tvar a = OS.get_cmdline_user_args()
\tvar img = Image.new()
\tif img.load_svg_from_string(FileAccess.get_file_as_string(a[0]), 1.0) == OK:
\t\timg.save_png(a[1])
\tquit()
"""
_TMP = []


def rasterize(svg):
    if not _TMP:
        t = tempfile.mkdtemp(prefix="patina-bgpaint-")
        open(os.path.join(t, "project.godot"), "w").write("config_version=5\n")
        open(os.path.join(t, "rast.gd"), "w").write(RAST_GD)
        _TMP.append(t)
    t = _TMP[0]
    src, out = os.path.join(t, "in.svg"), os.path.join(t, "out.png")
    open(src, "w").write(svg)
    if os.path.exists(out):
        os.remove(out)
    subprocess.run([GODOT, "--headless", "--path", t, "-s", "rast.gd", "--", src, out],
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=120)
    im = Image.open(out).convert("RGB")
    return np.asarray(im).astype(np.float32) / 255.0


def cleanup():
    for t in _TMP:
        shutil.rmtree(t, ignore_errors=True)
    del _TMP[:]


# ----------------------------------------------------------------------------------------- helpers
def hexrgb(h):
    h = h.lstrip("#")
    if len(h) == 3:
        h = "".join(c * 2 for c in h)
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def rgbhex(c, short=False):
    c = [max(0, min(255, int(round(v)))) for v in c]
    if short:
        return "#%x%x%x" % tuple(min(15, int(v / 17 + 0.5)) for v in c)
    return "#%02x%02x%02x" % tuple(c)


def lum(c):
    return (0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]) / 255.0


def fmt(v):
    if abs(v) >= 10:
        return str(int(round(v)))
    s = "%.1f" % v
    return s[:-2] if s.endswith(".0") else s


def box_blur(a, r):
    """Separable box blur (edge-clamped) on an HxW or HxWxC array."""
    if r <= 0:
        return a
    out = a
    for axis in (0, 1):
        pad = [(0, 0)] * out.ndim
        pad[axis] = (r + 1, r)
        p = np.pad(out, pad, mode="edge")
        c = np.cumsum(p, axis=axis)
        n = out.shape[axis]
        hi = np.take(c, range(2 * r + 1, 2 * r + 1 + n), axis=axis)
        lo = np.take(c, range(0, n), axis=axis)
        out = (hi - lo) / (2 * r + 1)
    return out


# ------------------------------------------------------------------------------- transforms / geometry
NUM = re.compile(r"-?\d*\.?\d+(?:e-?\d+)?")


def mat_mul(m, n):
    a, b, c, d, e, f = m
    a2, b2, c2, d2, e2, f2 = n
    return (a * a2 + c * b2, b * a2 + d * b2, a * c2 + c * d2, b * c2 + d * d2, a * e2 + c * f2 + e, b * e2 + d * f2 + f)


def parse_transform(t):
    m = (1, 0, 0, 1, 0, 0)
    for name, args in re.findall(r"(\w+)\s*\(([^)]*)\)", t or ""):
        v = [float(x) for x in NUM.findall(args)]
        if name == "matrix" and len(v) == 6:
            n = tuple(v)
        elif name == "translate":
            n = (1, 0, 0, 1, v[0], v[1] if len(v) > 1 else 0)
        elif name == "scale":
            n = (v[0], 0, 0, v[1] if len(v) > 1 else v[0], 0, 0)
        elif name == "rotate":
            a = math.radians(v[0])
            ca, sa = math.cos(a), math.sin(a)
            cx, cy = (v[1], v[2]) if len(v) > 2 else (0, 0)
            n = (ca, sa, -sa, ca, cx - ca * cx + sa * cy, cy - sa * cx - ca * cy)
        else:
            continue
        m = mat_mul(m, n)
    return m


def apply(m, x, y):
    return (m[0] * x + m[2] * y + m[4], m[1] * x + m[3] * y + m[5])


def attr(s, name):
    mm = re.search(r'\s%s="([^"]*)"' % re.escape(name), s)
    return mm.group(1) if mm else None


def local_bbox(tag, a):
    """Rough local bbox of an element (x0, y0, x1, y1) or None."""
    try:
        if tag == "rect":
            x, y = float(attr(a, "x") or 0), float(attr(a, "y") or 0)
            return (x, y, x + float(attr(a, "width")), y + float(attr(a, "height")))
        if tag == "circle":
            x, y, r = float(attr(a, "cx")), float(attr(a, "cy")), float(attr(a, "r"))
            return (x - r, y - r, x + r, y + r)
        if tag == "ellipse":
            x, y, rx, ry = float(attr(a, "cx")), float(attr(a, "cy")), float(attr(a, "rx")), float(attr(a, "ry"))
            return (x - rx, y - ry, x + rx, y + ry)
        if tag == "path":
            dd = attr(a, "d") or ""
            # walk the path properly enough for a bbox (absolute + relative M/L/H/V/C/S/Q/T, arcs skipped)
            xs, ys = [], []
            cx = cy = sx = sy = 0.0
            for cmd, args in re.findall(r"([MmLlHhVvCcSsQqTtAaZz])([^MmLlHhVvCcSsQqTtAaZz]*)", dd):
                v = [float(x) for x in NUM.findall(args)]
                up = cmd.upper()
                rel = cmd.islower()
                if up == "Z":
                    cx, cy = sx, sy
                    continue
                if up == "H":
                    for x in v:
                        cx = cx + x if rel else x
                        xs.append(cx); ys.append(cy)
                    continue
                if up == "V":
                    for y in v:
                        cy = cy + y if rel else y
                        xs.append(cx); ys.append(cy)
                    continue
                step = {"M": 2, "L": 2, "T": 2, "C": 6, "S": 4, "Q": 4, "A": 7}[up]
                for i in range(0, len(v) - step + 1, step):
                    seg = v[i:i + step]
                    if up == "A":
                        ex, ey = seg[5], seg[6]
                        pts = [(ex, ey)]
                    else:
                        pts = [(seg[j], seg[j + 1]) for j in range(0, step, 2)]
                    bx, by = cx, cy
                    for px, py in pts:
                        X, Y = (bx + px, by + py) if rel else (px, py)
                        xs.append(X); ys.append(Y)
                    cx, cy = xs[-1], ys[-1]
                    if up == "M" and i == 0:
                        sx, sy = cx, cy
            if xs:
                return (min(xs), min(ys), max(xs), max(ys))
    except (TypeError, ValueError):
        return None
    return None


def bbox_screen(m, b):
    pts = [apply(m, x, y) for x, y in ((b[0], b[1]), (b[2], b[1]), (b[0], b[3]), (b[2], b[3]))]
    xs, ys = [p[0] for p in pts], [p[1] for p in pts]
    return (min(xs), min(ys), max(xs), max(ys))


def mscale(m):
    return math.sqrt(abs(m[0] * m[3] - m[1] * m[2])) or 1.0


# ------------------------------------------------------------------------------------- 1. line language
INKISH = None


def is_ink(col):
    if not col or not col.startswith("#"):
        return False
    try:
        c = hexrgb(col)
    except ValueError:
        return False
    return lum(c) < 0.24 and max(c) - min(c) < 70


def sample_ground(img, x, y, r=9):
    """Colour an outline sits on: the 65th-percentile-luminance pixel of a window (skips the line)."""
    H, W, _ = img.shape
    x0, x1 = int(max(0, x - r)), int(min(W, x + r + 1))
    y0, y1 = int(max(0, y - r)), int(min(H, y + r + 1))
    if x1 <= x0 or y1 <= y0:
        return (0.5, 0.4, 0.3)
    win = img[y0:y1, x0:x1].reshape(-1, 3)
    L = win @ np.array([0.299, 0.587, 0.114], np.float32)
    i = np.argsort(L)[int(len(L) * 0.65)]
    return tuple(win[i])


def line_colour(ground, t):
    """Portrait-style tinted line: the ground colour, much darker and a touch more saturated; the nearer
    (t -> 1), the closer to the deep warm ink."""
    h, s, v = colorsys.rgb_to_hsv(*ground)
    v2 = max(0.07, v * 0.46)
    s2 = min(1.0, s * 1.2 + 0.12)
    r, g, b = colorsys.hsv_to_rgb(h, s2, v2)
    k = min(1.0, max(0.0, (t - 0.35) / 0.65)) * 0.85
    return tuple(255 * ((1 - k) * c) + k * dc for c, dc in zip((r, g, b), DEEP_INK))


def depth(cfg, bb, scale):
    """0 = far / small / near the vanishing point, 1 = nearest big hero shape."""
    cx, cy = (bb[0] + bb[2]) / 2, (bb[1] + bb[3]) / 2
    diag = math.hypot(bb[2] - bb[0], bb[3] - bb[1])
    vp = cfg.get("vp")
    if cfg.get("map"):
        dn = 0.45
    elif vp:
        dn = min(1.0, math.hypot(cx - vp[0], (cy - vp[1]) * 1.5) / 720.0)
    else:
        dn = min(1.0, max(0.0, (cy - 230) / 470.0))
    big = min(1.0, diag / 420.0)
    t = 0.72 * dn + 0.38 * big + (0.12 if cy > 560 else 0) - 0.1
    return max(0.0, min(1.0, t))


TAG = re.compile(r"<(/?)([a-zA-Z]+)([^>]*?)(/?)>")


def restyle_lines(svg, img, cfg):
    ids = {}
    for mm in re.finditer(r"<(path|rect|circle|ellipse|g)\s[^>]*?id=\"([^\"]+)\"[^>]*?>", svg):
        b = local_bbox(mm.group(1), mm.group(0))
        if b:
            ids[mm.group(2)] = b
    out = []
    pos = 0
    stack = [((1, 0, 0, 1, 0, 0), False)]
    in_defs = 0
    for mm in TAG.finditer(svg):
        close, tag, a, selfc = mm.group(1), mm.group(2), mm.group(3), mm.group(4)
        out.append(svg[pos:mm.start()])
        pos = mm.end()
        text = mm.group(0)
        if tag == "defs":
            in_defs += -1 if close else (0 if selfc else 1)
            out.append(text)
            continue
        if tag in ("g", "clipPath", "linearGradient", "radialGradient", "pattern", "symbol"):
            if close:
                if len(stack) > 1:
                    stack.pop()
            elif not selfc:
                m = stack[-1][0]
                tr = attr(text, "transform")
                if tr:
                    m = mat_mul(m, parse_transform(tr))
                stack.append((m, stack[-1][1] or tag != "g"))
            out.append(text)
            continue
        stroke = attr(text, "stroke")
        if close or tag not in ("path", "rect", "circle", "ellipse", "use", "line", "polyline", "polygon") \
                or not is_ink(stroke) or stack[-1][1]:
            out.append(text)
            continue
        sw = float(attr(text, "stroke-width") or 1)
        m = stack[-1][0]
        tr = attr(text, "transform")
        if tr:
            m = mat_mul(m, parse_transform(tr))
        if tag == "use":
            ref = (attr(text, "href") or attr(text, "xlink:href") or "").lstrip("#")
            b = ids.get(ref)
        else:
            b = local_bbox(tag, text)
        if in_defs or b is None:
            # shared definitions (stamped shelf stock) sit in the mid/far ground
            bb = None
            t = 0.25
            ground = (0.55, 0.42, 0.32)
        else:
            bb = bbox_screen(m, b)
            sc = mscale(m)
            t = depth(cfg, bb, sc)
            cx, cy = (bb[0] + bb[2]) / 2, (bb[1] + bb[3]) / 2
            # sample where the line actually is: the centre for small shapes, a few points for big ones
            if bb[2] - bb[0] > 80 or bb[3] - bb[1] > 80:
                pts = [(cx, cy), (bb[0] + 4, cy), (bb[2] - 4, cy), (cx, bb[1] + 4), (cx, bb[3] - 4)]
            else:
                pts = [(cx, cy)]
            pts = [(min(1279, max(0, x)), min(719, max(0, y))) for x, y in pts]
            gs = [sample_ground(img, x, y) for x, y in pts]
            ground = tuple(sum(g[i] for g in gs) / len(gs) for i in range(3))
        col = rgbhex(line_colour(ground, t))
        wk = 0.42 + 0.78 * t
        if sw < 2.0:
            wk = 0.55 + 0.45 * t       # inner detail lines are already thin
        new = text.replace('stroke="%s"' % stroke, 'stroke="%s"' % col, 1)
        new = re.sub(r'stroke-width="[^"]*"', 'stroke-width="%s"' % fmt(max(0.6, sw * wk)), new, count=1)
        out.append(new)
    out.append(svg[pos:])
    return "".join(out)


# ------------------------------------------------------------------------------------- 2./3. brush layer
def brush_layer(img, cfg, seed, calm_y=480):
    rng = random.Random(seed)
    H, W, _ = img.shape
    L = img @ np.array([0.299, 0.587, 0.114], np.float32)
    Lb = box_blur(L, 2)
    gy, gx = np.gradient(Lb)
    # structure tensor for edge direction + a detail map
    jxx, jyy, jxy = box_blur(gx * gx, 6), box_blur(gy * gy, 6), box_blur(gx * gy, 6)
    detail = np.sqrt(jxx + jyy)
    soft = box_blur(img, 3)
    vp = cfg.get("vp")
    n = cfg.get("n", 1000)
    groups = {}
    hatch = []
    rims = {}
    area = W * H
    spacing = math.sqrt(area / max(1, n))
    y = rng.uniform(0, spacing)
    while y < H:
        x = rng.uniform(0, spacing)
        while x < W:
            px, py = x + rng.uniform(-spacing * 0.45, spacing * 0.45), y + rng.uniform(-spacing * 0.45, spacing * 0.45)
            ix, iy = int(min(W - 1, max(0, px))), int(min(H - 1, max(0, py)))
            x += spacing * rng.uniform(0.8, 1.2)
            det = float(detail[iy, ix])
            if det > 0.05 and rng.random() < min(0.9, det * 9):
                continue                       # keep the crispest detail crisp
            # direction: along a nearby edge if there is one, else receding toward the vanishing point
            a, b, c = float(jxx[iy, ix]), float(jyy[iy, ix]), float(jxy[iy, ix])
            coh = math.sqrt((a - b) ** 2 + 4 * c * c) / (a + b + 1e-6)
            ang_edge = 0.5 * math.atan2(2 * c, a - b) + math.pi / 2
            if vp:
                ang_flat = math.atan2(py - vp[1], px - vp[0])
                if abs(py - vp[1]) < 40 and abs(px - vp[0]) < 220:
                    ang_flat = rng.uniform(-0.3, 0.3)
            else:
                ang_flat = rng.uniform(-0.25, 0.25)
            ang = ang_edge if (coh > 0.55 and a + b > 2e-5) else ang_flat
            ang += rng.uniform(-0.18, 0.18)
            flat = max(0.0, 1.0 - det * 14)
            ln = spacing * (0.3 + 1.25 * flat) * rng.uniform(0.7, 1.3)
            if py > calm_y:
                ln *= 1.25
            # never drag a stroke across detail: shorten it until its whole length lies on a flat patch
            ca, sa = math.cos(ang), math.sin(ang)
            for _ in range(4):
                bad = False
                for tt in (-0.5, -0.25, 0.25, 0.5):
                    qx = int(min(W - 1, max(0, px + ca * ln * tt)))
                    qy = int(min(H - 1, max(0, py + sa * ln * tt)))
                    if detail[qy, qx] > 0.03 + det:
                        bad = True
                        break
                if not bad:
                    break
                ln *= 0.6
            col = soft[iy, ix] * 255
            l0 = float(Lb[iy, ix])
            # value jitter: lit areas get warmer light dabs, shadows cooler darker ones
            j = rng.uniform(-0.07, 0.07)
            if j > 0:
                col = col + (np.array([255, 236, 190]) - col) * j * (0.15 + 1.2 * l0 * l0)
            else:
                col = col + (np.array([40, 26, 44]) - col) * (-j) * (1.3 - l0 * 0.6)
            w = 0 if ln < spacing * 0.5 else (1 if ln < spacing else 2)
            key = (tuple(float(v) for v in col), w)
            dx, dy = math.cos(ang) * ln / 2, math.sin(ang) * ln / 2
            bend = rng.uniform(-0.25, 0.25) * ln
            nx, ny = -math.sin(ang), math.cos(ang)
            seg = "M%d %dq%d %d %d %d" % (round(px - dx), round(py - dy), round(dx + nx * bend), round(dy + ny * bend),
                                         round(2 * dx), round(2 * dy))
            seg = seg.replace(" -", "-")
            groups.setdefault(key, []).append(seg)
            # deep-shadow hatching (sparse, above the calm lower third only)
            if l0 < 0.2 and py < calm_y and rng.random() < 0.22 and len(hatch) < 140:
                hc = rgbhex(np.array(soft[iy, ix]) * 255 * 0.55, short=True)
                hatch.append((px, py, hc, rng.choice((-1, 1))))
            # value-graded edge darkening: a darker dab hugging strong value edges on their dark side
            g2 = math.hypot(float(gx[iy, ix]), float(gy[iy, ix]))
            if cfg.get("rims", True) and g2 > 0.012 and rng.random() < 0.5:
                sx, sy = -gx[iy, ix] / g2, -gy[iy, ix] / g2          # toward the darker side
                ex, ey = px + sx * 5, py + sy * 5
                ix2, iy2 = int(min(W - 1, max(0, ex))), int(min(H - 1, max(0, ey)))
                dc = soft[iy2, ix2] * 255 * 0.72
                ea = math.atan2(sy, sx) + math.pi / 2
                el = rng.uniform(12, 26)
                kx, ky = math.cos(ea) * el / 2, math.sin(ea) * el / 2
                rims.setdefault(rgbhex(dc, short=True), []).append(
                    ("M%d %dl%d %d" % (round(ex - kx), round(ey - ky), round(2 * kx), round(2 * ky))).replace(" -", "-"))
        y += spacing * rng.uniform(0.85, 1.15)
    groups = quantize(groups, cfg.get("k", 48))
    s = ['<g fill="none" stroke-linecap="round" opacity=".36">']
    for w in (2, 1, 0):
        s.append('<g stroke-width="%d">' % max(3, min(16, round(spacing * (0.1, 0.17, 0.26)[w]))))
        for (col, ww), segs in sorted(groups.items()):
            if ww == w:
                s.append('<path stroke="%s" d="%s"/>' % (col, "".join(segs)))
        s.append("</g>")
    s.append("</g>")
    if rims:
        s.append('<g fill="none" stroke-linecap="round" stroke-width="4" opacity=".3">')
        for col, segs in sorted(rims.items()):
            s.append('<path stroke="%s" d="%s"/>' % (col, "".join(segs)))
        s.append("</g>")
    defs = ""
    if hatch:
        defs = '<path id="pH" d="M0 0l14-14M5 3l14-14M10 6l14-14M15 9l12-12" fill="none" stroke-width="1.3" stroke-linecap="round"/>'
        s.append('<g opacity=".32">')
        for px, py, hc, fl in hatch:
            tr = "translate(%s %s)" % (fmt(px), fmt(py)) + (" scale(-1 1)" if fl < 0 else "")
            s.append('<use href="#pH" stroke="%s" transform="%s"/>' % (hc, tr))
        s.append("</g>")
    return defs, "".join(s)


def quantize(groups, k):
    """Snap the stroke colours to a k-colour palette (tiny k-means) so the layer is a few dozen paths."""
    items = [(c, w, seg) for (c, w), segs in groups.items() for seg in segs]
    if not items:
        return {}
    X = np.array([c for c, _, _ in items], np.float32)
    rng = np.random.default_rng(3)
    k = min(k, len(X))
    C = X[rng.choice(len(X), k, replace=False)]
    for _ in range(12):
        lab = np.argmin(((X[:, None, :] - C[None, :, :]) ** 2).sum(-1), axis=1)
        for i in range(k):
            sel = X[lab == i]
            if len(sel):
                C[i] = sel.mean(0)
    out = {}
    for (c, w, seg), li in zip(items, lab):
        out.setdefault((rgbhex(C[li]), w), []).append(seg)
    return out


def paint(svg, k, seed=11):
    cfg = SCENES.get(k, dict(vp=(640, 330), n=1000))
    img0 = rasterize(svg)
    svg1 = restyle_lines(svg, img0, cfg)
    img1 = rasterize(svg1)
    defs, layer = brush_layer(img1, cfg, seed + sum(map(ord, k)), calm_y=cfg.get("calm", 480))
    if defs:
        svg1 = svg1.replace("<defs>", "<defs>" + defs, 1) if "<defs>" in svg1 else \
            svg1.replace(">", "><defs>%s</defs>" % defs, 1)
    i = svg1.rindex("</svg>")
    return minify(svg1[:i] + layer + svg1[i:])


def minify(svg):
    """Hoist the round line caps/joins every Doc.path repeats onto one wrapping group (body only; <defs>
    keep theirs so <use> clones stay exact)."""
    j = svg.index("</defs>") + len("</defs>") if "</defs>" in svg else svg.index(">", svg.index("<svg")) + 1
    body = svg[j:svg.rindex("</svg>")]
    body = body.replace(' stroke-linejoin="round" stroke-linecap="round"', "").replace(' stroke-linejoin="round"', "")
    out = svg[:j] + '<g stroke-linejoin="round" stroke-linecap="round">' + body + "</g></svg>"
    out = re.sub(r"(?<![\d.])0\.(\d)", r".\1", out)
    # inside path data: "l13 0" -> "h13", "l0 13" -> "v13"
    out = re.sub(r'(<path d="[^"]*")', lambda m: re.sub(r"l(-?[\d.]+) 0(?=[A-Za-z\"])", r"h\1",
                                                         re.sub(r"l0 (-?[\d.]+)(?=[A-Za-z\"])", r"v\1", m.group(1))), out)
    return re.sub(r'="#([0-9a-f])\1([0-9a-f])\2([0-9a-f])\3"', r'="#\1\2\3"', out)
