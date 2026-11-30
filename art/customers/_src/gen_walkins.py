"""Generate the walk-in shoppers and Mr. Ambrose Pell: art/customers/<id>/<expr>.svg (600x900).

Run:  python3 art/customers/_src/gen_walkins.py [ids...]

Walk-ins (walkin_a .. walkin_h) are one-off visitors to the booth. They are assembled from reusable,
colour-parametric pieces (a handful of hair shapes, tops and face accessories) so each one is a short
dict. Ambrose (the envoy of the Order of the Quiet Lantern) is a hand-built story character.
Everything sits on the cast's shared head/face/expression/pose system, like gen_customers.py.
"""
import math
import os
import sys

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import gen_customers as GC  # noqa: E402  (also puts the cast _src on sys.path)
from gen_customers import (panels, closed_top, inner_v, crew, shirt_collar, buttons, folds,  # noqa: E402
                           round_glasses, rect_glasses, hoop, stud, short_beard, CLOSED, L_PANEL, R_PANEL)
from svglib import smooth, poly, INK, f  # noqa: E402
import face as F  # noqa: E402
import gen as G  # noqa: E402

OUT = GC.OUT


# ============================================================================ colour helpers
def _rgb(h):
    h = h.lstrip("#")
    return [int(h[i:i + 2], 16) for i in (0, 2, 4)]


def _hex(c):
    return "#%02x%02x%02x" % tuple(max(0, min(255, int(round(v)))) for v in c)


def mix(a, b, t):
    A, B = _rgb(a), _rgb(b)
    return _hex([A[i] + (B[i] - A[i]) * t for i in range(3)])


def pal(base):
    """One garment colour -> (base, shade, deep shade, light) in the cast's warm golden-hour lighting."""
    return (base, mix(base, "#2a1a24", 0.24), mix(base, "#2a1a24", 0.42), mix(base, "#ffe6c0", 0.28))


def hpal(base):
    """Hair colour -> (base, shade, deep, sheen)."""
    return (base, mix(base, "#120a08", 0.3), mix(base, "#120a08", 0.5), mix(base, "#fff0d8", 0.3))


def arm_of(c, cuff=None, **kw):
    p = pal(c)
    a = dict(sleeve=(p[0], p[1], p[3]), w=(84, 60), hand=1.0)
    if cuff:
        q = pal(cuff)
        a["cuff"] = (q[0], q[1])
    a.update(kw)
    return a


# ============================================================================ hair (parametric)
def _ring(cx, cy, rx, ry, n, amp, a0=0, a1=360, phase=0):
    """Bumpy (cloud) outline: n lobes between angles a0..a1 (deg, 0 = +x, clockwise on screen)."""
    pts = []
    for i in range(n * 2 + 1):
        a = math.radians(a0 + (a1 - a0) * i / (n * 2))
        k = 1 + (amp if (i + phase) % 2 == 0 else -amp * 0.2)
        pts.append((round(cx + math.cos(a) * rx * k, 1), round(cy + math.sin(a) * ry * k, 1)))
    return pts


def _strand(d, s, col, w=5.5):
    d.path(s, "none", INK, w + 2.6)
    d.path(s, "none", col, w)


def hair_afro(col, size=1.0):
    """Rounded natural afro: a cloud behind the head + a soft bumpy hairline in front."""
    h = hpal(col)

    def back(d, C):
        rx, ry = 150 * size, 128 * size
        pts = _ring(306, 250, rx, ry, 13, 0.06)
        d.shaded(smooth(pts), h[0], [(smooth([(140, 250), (230, 300), (250, 400), (150, 380)]), h[1]),
                                     (smooth([(250, 140), (330, 128), (390, 150), (330, 150)]), h[3], 0.7)],
                 sw=4, rim=("#ffcf9a", 0.45, -6, 3, 8))
        for (x, y) in [(200, 200), (232, 160), (288, 140), (350, 146), (404, 176), (430, 230), (176, 260), (440, 300),
                       (180, 320), (420, 350), (260, 180), (380, 210)]:
            d.path("M%d %dc5 -7 14 -7 18 0" % (x - 9, y), "none", h[2], 2, op=0.7)

    def front(d, C):
        # same cloud outline as the back over the crown, closed by a soft scalloped hairline
        rx, ry = 150 * size, 128 * size
        ring = _ring(306, 250, rx, ry, 13, 0.06)[:-1]
        # walk the back's lobes over the crown, near side -> far side
        ang = [(math.degrees(math.atan2(p[1] - 250, p[0] - 306)) + 360) % 360 for p in ring]
        top = [p for (a, p) in sorted(zip([(a - 160) % 360 for a in ang], ring)) if a <= 205]
        edge = [(424, 318), (404, 300), (392, 272), (370, 252), (340, 244), (306, 244), (274, 248), (248, 262), (230, 288),
                (222, 316), (214, 338), (196, 336)]
        sc = []
        for i in range(len(edge) - 1):
            (x0, y0), (x1, y1) = edge[i], edge[i + 1]
            sc.append((x0, y0))
            if 1 <= i <= 8:
                sc.append(((x0 + x1) / 2, (y0 + y1) / 2 + 5))
        sc.append(edge[-1])
        d.shaded(smooth([(170, 316)] + top + sc), h[0], [
            (smooth([(150, 260), (226, 270), (232, 350), (150, 350)]), h[1]),
            (smooth([(250, 140), (330, 128), (390, 150), (330, 156), (270, 160)]), h[3], 0.6)],
            sw=4, rim=("#ffcf9a", 0.45, -6, 3, 8))
        for (x, y) in [(200, 200), (232, 160), (288, 140), (350, 146), (404, 176), (430, 230), (176, 260), (260, 186),
                       (380, 206), (250, 230), (290, 214), (330, 212), (370, 226), (226, 262), (396, 256), (320, 180)]:
            d.path("M%d %dc4 -6 12 -6 15 0" % (x - 7, y), "none", h[2], 1.8, op=0.75)
    return back, front


def hair_swept_back(col, wave=True):
    """Combed straight back off the forehead (older men): cap + a little volume behind."""
    h = hpal(col)

    def back(d, C):
        d.shaded(smooth([(198, 270), (214, 214), (270, 178), (344, 176), (404, 206), (426, 262), (424, 320),
                         (408, 352), (230, 350), (194, 330)]), h[1], [(smooth([(186, 300), (220, 300), (210, 360), (186, 350)]), h[2])], sw=3.4)

    def front(d, C):
        pts = [(204, 318, 'c'), (194, 262), (210, 214), (256, 182), (318, 170), (378, 182), (414, 214), (426, 262),
               (418, 306, 'c'), (402, 286), (390, 262), (366, 240), (332, 230), (296, 230), (262, 238), (236, 256),
               (222, 284), (218, 318, 'c')]
        d.shaded(smooth(pts), h[0], [(smooth([(190, 270), (228, 260), (230, 330), (190, 330)]), h[1]),
                                     (smooth([(390, 250), (430, 260), (420, 316), (398, 300)]), h[1]),
                                     (smooth([(250, 200), (310, 184), (372, 196), (320, 200), (270, 212)]), h[3])],
                 sw=3.6, rim=("#fff0d0", 0.55, -6, 3, 8))
        for s in ["M240 250C262 214 300 200 352 200", "M262 238C296 214 340 206 392 218", "M300 232C336 220 376 222 410 250",
                  "M228 278C238 246 258 226 290 212"]:
            d.line(s, 2.0, op=0.45)
        if wave:
            d.line("M330 232C350 226 372 234 384 248", 2, col=h[3], op=0.8)
    return back, front


def hair_bob(col, streak=None, length=470):
    """Jaw-length layered bob with a deep side part sweeping across the forehead."""
    h = hpal(col)
    L = length

    def back(d, C):
        pts = [(186, 300), (200, 220), (262, 178), (344, 176), (408, 212), (432, 290), (440, 380), (444, L - 6),
               (414, L + 12), (300, L - 10), (210, L + 10), (176, L - 10), (176, 380)]
        d.shaded(smooth(pts), h[1], [(smooth([(170, 360), (234, 370), (234, L + 20), (170, L + 20)]), h[2])], sw=3.6)

    def front(d, C):
        pts = [(186, L - 4, 'c'), (178, 400), (182, 300), (204, 226), (252, 186), (300, 176), (362, 182), (408, 214),
               (430, 276), (438, 360), (446, L, 'c'), (420, L - 22), (412, 400), (404, 340), (396, 300), (376, 276),
               (344, 262), (306, 252), (282, 246, 'c'), (262, 268), (240, 300), (228, 350), (226, 410), (222, L - 18, 'c')]
        d.shaded(smooth(pts), h[0], [
            (smooth([(176, 300), (226, 300), (232, L + 10), (176, L + 10)]), h[1]),
            (smooth([(400, 300), (446, 300), (446, L + 10), (410, L + 10)]), h[1]),
            (smooth([(270, 196), (330, 186), (390, 206), (420, 250), (380, 228), (330, 208)]), h[3]),
        ], sw=3.6, rim=("#ffcfa0", 0.5, -6, 3, 8))
        d.line("M262 188C268 210 276 232 282 246", 2.4, op=0.6)
        for s in ["M284 244C330 236 380 252 414 300", "M300 226C344 220 392 240 426 290", "M260 210C240 250 222 300 214 360",
                  "M206 380C214 410 202 440 210 466", "M424 340C434 380 428 420 438 456"]:
            d.line(s, 2.0, op=0.45)
        if streak:
            _strand(d, "M286 244C320 226 370 230 404 262C418 278 424 300 426 330", streak, 6)
            _strand(d, "M268 196C300 192 350 196 390 214", streak, 4)
    return back, front


def hair_pixie(col):
    """Short textured pixie with a long side-swept fringe."""
    h = hpal(col)

    def back(d, C):
        d.shaded(smooth([(198, 262), (224, 206), (290, 176), (360, 180), (408, 214), (420, 280), (414, 340), (238, 340), (196, 326)]), h[1], [], sw=3.2)

    def front(d, C):
        pts = [(200, 340, 'c'), (192, 280), (206, 222), (252, 184), (316, 170), (378, 182), (414, 214), (428, 262),
               (420, 312, 'c'), (408, 290), (398, 272), (392, 300, 'c'), (378, 286), (356, 286), (330, 296, 'c'),
               (306, 282), (280, 278), (256, 284), (238, 300), (226, 326), (218, 352, 'c')]
        d.shaded(smooth(pts), h[0], [(smooth([(186, 280), (228, 272), (232, 360), (186, 356)]), h[1]),
                                     (smooth([(250, 202), (310, 184), (376, 196), (322, 204), (272, 218)]), h[3])],
                 sw=3.6, rim=("#fff0d0", 0.55, -6, 3, 8))
        for s in ["M244 238C280 222 340 220 400 250", "M232 270C270 252 330 254 392 284", "M300 196C330 206 360 230 380 262",
                  "M226 300C224 320 222 338 220 352"]:
            d.line(s, 1.9, op=0.42)
        # feathered nape/sideburn wisps
        for s in ["M210 330l-4 22", "M218 334l-2 24"]:
            d.line(s, 2.4, op=0.6)
    return back, front


def hair_shaved(col):
    """Close-shaved head: a soft stubble shadow over the skull, no outline."""
    def front(d, C):
        cap = smooth([(206, 316, 'c'), (200, 262), (218, 218), (262, 192), (318, 186), (370, 198), (402, 230),
                      (412, 276), (408, 300, 'c'), (390, 274), (356, 256), (306, 252), (262, 260), (234, 282), (222, 320, 'c')])
        cid = d.clip(smooth(F.head_points(F.S(C))))
        d.begin(clip=cid)
        d.path(cap, col, op=0.3)
        for (x, y) in [(250, 230), (290, 214), (330, 212), (370, 226), (240, 260), (390, 256)]:
            d.circle(x, y, 1.4, col, op=0.5)
        # head shine
        d.path("M268 214C296 200 330 200 352 208", "none", "#fff4e0", 5, op=0.3)
        d.end()
    return None, front


def hair_wavy_top(col):
    """Faded short sides with a full wavy top falling forward."""
    h = hpal(col)

    def back(d, C):
        d.shaded(smooth([(202, 250), (232, 200), (300, 180), (372, 190), (410, 230), (414, 290), (232, 300), (200, 320)]), h[1], [], sw=3)

    def front(d, C):
        # faded side: lighter, low-opacity cap above the ear
        d.path(smooth([(200, 332, 'c'), (196, 280), (212, 244), (240, 262), (230, 304), (222, 336, 'c')]), h[1], op=0.55)
        top = smooth([(206, 256, 'c'), (204, 206), (236, 168), (290, 148), (350, 150), (402, 172), (428, 214), (430, 262),
                      (416, 300, 'c'), (404, 276), (390, 286, 'c'), (380, 262), (360, 270, 'c'), (346, 250), (318, 262, 'c'),
                      (306, 244), (280, 256, 'c'), (266, 238), (240, 250), (222, 270, 'c')])
        d.shaded(top, h[0], [(smooth([(392, 220), (434, 230), (426, 300), (398, 290)]), h[1]),
                             (smooth([(250, 180), (300, 160), (360, 162), (404, 186), (350, 182), (296, 186)]), h[3])],
                 sw=3.6, rim=("#ffcf9a", 0.45, -6, 3, 8))
        for s in ["M236 214C262 190 300 178 340 178", "M262 236C290 206 340 198 392 214", "M318 250C340 226 380 222 414 248",
                  "M250 240C270 222 300 214 330 216"]:
            d.line(s, 2, col=h[3], op=0.7)
    return back, front


def _scallop(pts, amp, c, skip=()):
    """Insert a bump between consecutive points, pushed away from centre c (curly / cloud edges)."""
    out = []
    for i in range(len(pts) - 1):
        (x0, y0), (x1, y1) = pts[i][:2], pts[i + 1][:2]
        out.append(pts[i])
        if i in skip:
            continue
        mx, my = (x0 + x1) / 2, (y0 + y1) / 2
        dx, dy = mx - c[0], my - c[1]
        L = math.hypot(dx, dy) or 1
        out.append((round(mx + dx / L * amp, 1), round(my + dy / L * amp, 1)))
    out.append(pts[-1])
    return out


def _curl_marks(d, h, spots, r=9):
    for (x, y) in spots:
        d.path("M%s %sc%s %s %s %s %s %s" % (f(x - r), f(y), f(-r * 0.2), f(-r * 1.2), f(r * 1.8), f(-r * 1.3), f(r * 1.6), f(r * 0.1)),
               "none", h[3], 2.2, op=0.75)
        d.path("M%s %sc%s %s %s %s %s %s" % (f(x - r * 0.6), f(y + r * 0.9), f(r * 0.4), f(r * 0.7), f(r * 1.4), f(r * 0.5), f(r * 1.6), f(-r * 0.4)),
               "none", h[2], 2, op=0.7)


def hair_long_curls(col):
    """Big shoulder-length curls with a centre-ish part."""
    h = hpal(col)

    def back(d, C):
        pts = [(178, 300), (196, 214), (262, 170), (350, 172), (420, 214), (446, 300), (458, 400), (470, 500),
               (476, 590), (440, 624), (380, 610), (306, 600), (240, 610), (168, 626), (138, 590), (148, 490), (162, 400), (178, 300)]
        d.shaded(smooth(_scallop(pts, 12, (306, 380))), h[1], [(smooth([(120, 420), (220, 420), (236, 660), (120, 660)]), h[2]),
                                                             (smooth([(420, 420), (490, 430), (490, 660), (430, 660)]), h[2])], sw=3.6)
        _curl_marks(d, h, [(160, 450), (156, 520), (170, 586), (448, 450), (460, 520), (446, 588), (214, 600), (400, 600)], 10)

    def front(d, C):
        outer_l = [(224, 474), (204, 486), (186, 466), (178, 400), (182, 330), (196, 262), (226, 210), (268, 182), (316, 172)]
        outer_r = [(316, 172), (366, 180), (408, 210), (430, 262), (442, 330), (446, 400), (440, 462), (424, 480), (410, 462)]
        inner = [(408, 380), (400, 320), (384, 286), (352, 262), (318, 250, 'c'), (284, 258), (256, 278), (236, 310), (226, 360),
                 (226, 420)]
        pts = _scallop(outer_l, 9, (306, 330)) + _scallop(outer_r, 9, (306, 330))[1:] + inner
        d.shaded(smooth(pts), h[0], [(smooth([(170, 300), (228, 300), (232, 500), (170, 500)]), h[1]),
                                     (smooth([(404, 300), (452, 300), (452, 490), (412, 490)]), h[1]),
                                     (smooth([(252, 204), (310, 186), (370, 196), (330, 204), (280, 214)]), h[3])],
                 sw=3.6, rim=("#ffcf9a", 0.45, -6, 3, 8))
        d.line("M314 180C316 204 318 228 318 250", 2.4, op=0.6)
        _curl_marks(d, h, [(200, 330), (196, 390), (204, 446), (424, 330), (428, 392), (424, 446), (250, 216), (372, 214),
                           (288, 196), (340, 194)], 8)
        for s in ["M318 252C290 258 262 280 246 320", "M320 252C352 260 380 286 396 330"]:
            d.line(s, 2, col=h[3], op=0.8)
    return back, front


def hair_messy_short(col):
    """Short tousled crop with a few flicks over the forehead."""
    h = hpal(col)

    def back(d, C):
        d.shaded(smooth([(200, 260), (226, 204), (296, 178), (366, 186), (408, 222), (416, 290), (236, 300), (198, 320)]), h[1], [], sw=3)

    def front(d, C):
        pts = [(202, 320, 'c'), (194, 262), (204, 214), (238, 182), (280, 162), (330, 160), (378, 172), (412, 204),
               (428, 252), (420, 300, 'c'), (404, 278), (394, 262, 'c'), (380, 270), (366, 250, 'c'), (344, 262), (320, 246, 'c'),
               (298, 262), (276, 248, 'c'), (258, 268), (238, 266, 'c'), (228, 290), (220, 322, 'c')]
        d.shaded(smooth(pts), h[0], [(smooth([(188, 260), (226, 256), (230, 330), (188, 330)]), h[1]),
                                     (smooth([(250, 190), (300, 172), (362, 178), (402, 204), (346, 194), (292, 196)]), h[3])],
                 sw=3.6, rim=("#fff0c8", 0.55, -6, 3, 8))
        for s in ["M240 220C262 200 290 192 320 190", "M300 214C330 196 370 196 400 220", "M262 240C280 224 300 220 320 222",
                  "M360 236C380 232 398 240 410 256"]:
            d.line(s, 2, op=0.42)
    return back, front


# ============================================================================ face accessories
def stubble(col, op=0.32):
    """Even short stubble over jaw, chin and upper lip (no outline)."""
    def beard(d, C, ex):
        sh = smooth([(214, 344, 'c'), (220, 390), (236, 432), (266, 466), (306, 484), (348, 478), (378, 454), (394, 414),
                     (398, 378, 'c'), (386, 392), (370, 430), (340, 452), (300, 448), (270, 430), (248, 400), (232, 362, 'c')])
        d.path(sh, col, op=op)
        d.path(smooth([(298, 412), (330, 402), (372, 404), (388, 416), (360, 418), (320, 418), (298, 424)]), col, op=op * 0.9)
        for (x, y) in [(240, 404), (256, 428), (276, 448), (304, 462), (334, 462), (360, 446), (378, 424), (230, 380)]:
            d.circle(x, y, 1.2, col, op=0.6)
    return beard


def full_beard(col):
    return lambda d, C, ex: short_beard(d, C, ex, hpal(col)[:2] + (hpal(col)[3],))


def cat_eye_glasses(frame):
    def g(d, C, e):
        dy = {"surprised": -4, "laugh": -2}.get(e, 0)
        near = smooth([(232, 340 + dy, 'c'), (262, 334 + dy), (300, 336 + dy, 'c'), (298, 366 + dy), (270, 376 + dy), (240, 366 + dy, 'c'), (226, 330 + dy, 'c')])
        far = smooth([(326, 338 + dy, 'c'), (360, 332 + dy), (392, 322 + dy, 'c'), (380, 362 + dy), (352, 372 + dy), (328, 362 + dy, 'c')])
        for lz in (near, far):
            d.path(lz, "#eef2f6", op=0.14)
            d.path(lz, "none", INK, 8)
            d.path(lz, "none", frame, 4.6)
        d.line("M300 %dC310 %d 318 %d 326 %d" % (344 + dy, 338 + dy, 338 + dy, 344 + dy), 4.2)
        d.line("M228 %dL202 %d" % (338 + dy, 346 + dy), 4)
        d.line("M244 %dL254 %d" % (364 + dy, 352 + dy), 3, col="#ffffff", op=0.85)
    return g


def chunky_glasses(frame):
    def g(d, C, e):
        dy = {"surprised": -4, "laugh": -2}.get(e, 0)
        near = smooth([(230, 330 + dy, 'c'), (302, 330 + dy, 'c'), (300, 376 + dy, 'c'), (236, 378 + dy, 'c')])
        far = smooth([(326, 332 + dy, 'c'), (384, 328 + dy, 'c'), (380, 370 + dy, 'c'), (330, 374 + dy, 'c')])
        for lz in (near, far):
            d.path(lz, "#eef2f6", op=0.14)
            d.path(lz, "none", INK, 11)
            d.path(lz, "none", frame, 7)
        d.line("M302 %dC310 %d 318 %d 326 %d" % (342 + dy, 336 + dy, 336 + dy, 342 + dy), 6)
        d.line("M230 %dL200 %d" % (338 + dy, 346 + dy), 5)
        d.line("M244 %dL256 %d" % (368 + dy, 354 + dy), 3, col="#ffffff", op=0.8)
    return g


def thin_wire_glasses(frame="#b8b0a4"):
    return lambda d, C, e: round_glasses(d, frame, e, rx=(27, 21), ry=(22, 21), thick=2.4)


def pendant_earring(col):
    def e(d, C):
        d.line("M214 396L214 414", 2.2)
        d.path("M214 412L222 428L214 446L206 428Z", col, INK, 2)
        d.circle(214, 396, 3.6, "#d9b24f", INK, 1.4)
    return e


# ============================================================================ tops (parametric)
def _rib_band(d, path, col, n, x0, x1, y0, y1, op=0.35):
    d.shaded(path, col, [], sw=3)
    for i in range(n):
        x = x0 + (x1 - x0) * i / (n - 1)
        d.line("M%s %sl0 %s" % (f(x), f(y0 + math.sin(i / (n - 1) * math.pi) * 14), f(y1 - y0)), 1.3, op=op)


def check(d, clip_path, a, b, step=34, op=0.55):
    cid = d.clip(clip_path)
    d.begin(clip=cid)
    for x in range(40, 580, step):
        d.path("M%d 480L%d 480L%d 920L%d 920Z" % (x, x + step // 3, x + step // 3 - 6, x - 6), a, op=op)
    for y in range(500, 920, step):
        d.path("M40 %dL580 %dL580 %dL40 %dZ" % (y, y + 4, y + 4 + step // 3, y + step // 3), a, op=op * 0.8)
    for x in range(40, 580, step):
        d.line("M%d 480L%d 920" % (x + step // 2, x + step // 2 - 6), 1.4, col=b, op=0.6)
    d.end()


def top_crew_sweater(c, collar=None, cable=False):
    p = pal(c)

    def body(d, C):
        closed_top(d, p, rim=mix(c, "#fff0d0", 0.6))
        if cable:
            for x in (200, 410):
                for k in range(6):
                    y = 620 + k * 44
                    d.path("M%d %dC%d %d %d %d %d %d" % (x - 14, y, x - 14, y + 22, x + 14, y + 22, x + 14, y + 44), "none", p[2], 2.2, op=0.5)
                    d.path("M%d %dC%d %d %d %d %d %d" % (x + 14, y, x + 14, y + 22, x - 14, y + 22, x - 14, y + 44), "none", p[3], 2.2, op=0.55)
        if collar:
            q = pal(collar)
            shirt_collar(d, (q[0], q[1], q[0]))
        band = smooth([(236, 494), (270, 524), (304, 530), (340, 524), (372, 498), (386, 512), (350, 546), (304, 554), (258, 546), (222, 510)])
        _rib_band(d, band, p[1], 14, 236, 372, 504, 526)
        if collar:
            q = pal(collar)
            # collar points sit over the band
            d.shaded(smooth([(244, 506), (232, 540), (258, 556), (276, 530)]), q[0], [], sw=2.8)
            d.shaded(smooth([(364, 508), (378, 540), (354, 556), (336, 530)]), q[0], [], sw=2.8)
        folds(d, ["M112 700C124 712 136 716 150 712", "M476 720C488 726 500 726 512 720", "M220 660C236 690 240 730 232 770"])
    return body


def top_turtleneck(c, pendant=None):
    p = pal(c)

    def body(d, C):
        closed_top(d, p, rim=mix(c, "#fff0d0", 0.6))
        # rolled neck
        tn = smooth([(238, 446), (300, 462), (352, 450), (364, 500), (370, 526), (300, 548), (232, 528), (234, 490)])
        d.shaded(tn, p[0], [("M228 430L272 430L272 560L228 560Z", p[1]), ("M232 508L370 508L370 560L232 560Z", p[1], 0.6)],
                 rim=(mix(c, "#fff0d0", 0.6), 0.55, -5, 0, 6))
        d.line("M234 506C270 520 334 522 366 504", 2.4, op=0.55)
        for x in (252, 270, 290, 310, 330, 348):
            d.line("M%d 458L%d 534" % (x, x - 2), 1.3, op=0.32)
        if pendant:
            d.path("M262 548C266 620 290 680 304 700", "none", "#d9b45a", 2.2)
            d.path("M350 548C344 620 316 680 304 700", "none", "#d9b45a", 2.2)
            d.path(smooth([(304, 696), (322, 714), (304, 744), (286, 714)]), pendant, INK, 2.4)
            d.circle(300, 712, 3, "#ffffff", op=0.8)
        folds(d, ["M112 700C124 712 136 716 150 712", "M476 720C488 726 500 726 512 720", "M400 640C390 680 392 720 404 760"])
    return body


def top_vneck(c, inner="#f4ead7"):
    p = pal(c)
    q = pal(inner)

    def body(d, C):
        closed_top(d, p, rim=mix(c, "#fff0d0", 0.6))
        v = poly([(240, 498), (366, 502), (306, 640)])
        d.shaded(v, q[0], [("M300 500L366 502L310 640Z", q[1], 0.6)], sw=3)
        crew(d, None)
        # ribbed V band
        band = smooth([(234, 494, 'c'), (306, 646, 'c'), (374, 498, 'c'), (386, 508, 'c'), (308, 668, 'c'), (222, 504, 'c')])
        d.shaded(band, p[1], [], sw=3)
        folds(d, ["M112 700C124 712 136 716 150 712", "M476 720C488 726 500 726 512 720", "M200 640C214 660 220 700 214 740"])
    return body


def top_hoodie(c, strings="#f4ead7"):
    p = pal(c)

    def body(d, C):
        closed_top(d, p, rim=mix(c, "#fff0d0", 0.6))
        # hood lying round the neck: a thick roll that opens into a crossover V (sits low, the neck shows)
        d.begin(transform="translate(0 20)")
        hood = smooth([(206, 480, 'c'), (226, 450), (262, 440), (300, 452), (344, 444), (384, 452), (414, 486, 'c'),
                       (412, 530), (386, 560), (350, 590, 'c'), (330, 560), (360, 520), (360, 496), (300, 490), (250, 500),
                       (256, 530), (284, 576, 'c'), (240, 560), (210, 530)])
        d.shaded(hood, p[0], [(smooth([(200, 480), (250, 470), (250, 560), (200, 540)]), p[1]),
                              (smooth([(250, 492), (360, 488), (364, 504), (250, 508)]), p[1], 0.8),
                              (smooth([(370, 470), (410, 486), (400, 520), (376, 500)]), p[3])], sw=3.4,
                 rim=(mix(c, "#fff0d0", 0.6), 0.45, -4, 2, 6))
        d.path("M284 576C300 590 320 592 350 590", "none", INK, 3)
        d.end()
        # drawstrings
        for (x0, x1, y1) in ((286, 280, 680), (332, 340, 664)):
            d.path("M%d 592C%d 620 %d 650 %d %d" % (x0, x0 - 4, x1 + 2, x1, y1), "none", INK, 6)
            d.path("M%d 592C%d 620 %d 650 %d %d" % (x0, x0 - 4, x1 + 2, x1, y1), "none", strings, 3.4)
            d.rect(x1 - 3.5, y1, 7, 14, "#c9c2b6", INK, 1.6, rx=2)
        # kangaroo pocket top edge + seam
        d.line("M180 820C230 790 380 790 440 820", 3)
        d.line("M300 600L300 900", 2, op=0.3)
        folds(d, ["M112 700C124 712 136 716 150 712", "M476 720C488 726 500 726 512 720"])
    return body


def top_open_jacket(c, inner="#f4ead7", collar="notch", inner_stripe=None, zip_=False, pattern=None):
    """Open outer layer (blazer / bomber / overshirt) over a tee."""
    p = pal(c)
    q = pal(inner)

    def body(d, C):
        inner_v(d, q)
        crew(d, None)
        if inner_stripe:
            d.path("M262 640L352 640L352 652L262 652Z", inner_stripe, op=0.9)
        panels(d, p, rim=mix(c, "#fff0d0", 0.6))
        if pattern:
            for pnl in (L_PANEL, R_PANEL):
                check(d, smooth(pnl), pattern[0], pattern[1])
            d.path(smooth(L_PANEL), "none", INK, 4)
            d.path(smooth(R_PANEL), "none", INK, 4)
        if collar == "notch":
            d.shaded(smooth([(238, 504, 'c'), (226, 560), (198, 606, 'c'), (226, 616, 'c'), (230, 650), (262, 700), (280, 740, 'c'),
                             (262, 660), (252, 590), (250, 540, 'c')]), p[0], [(smooth([(180, 600), (230, 620), (280, 740), (240, 700)]), p[1])], sw=3.2)
            d.shaded(smooth([(366, 508, 'c'), (390, 556), (418, 600, 'c'), (394, 612, 'c'), (394, 640), (366, 690), (342, 740, 'c'),
                             (352, 670), (358, 600), (360, 540, 'c')]), p[3], [], sw=3.2)
        elif collar == "rib":   # bomber: knit band round the neck, split at the zip
            k = pal(mix(c, "#1a1a1a", 0.45))
            for band, xs in ((smooth([(232, 492), (258, 518), (290, 528), (292, 552), (254, 542), (218, 508)]), (236, 288)),
                             (smooth([(318, 528), (346, 522), (374, 498), (390, 512), (356, 544), (316, 554)]), (322, 372))):
                d.shaded(band, k[0], [], sw=3)
                for i in range(6):
                    x = xs[0] + (xs[1] - xs[0]) * i / 5
                    d.line("M%s %sl0 14" % (f(x), f(512 + math.sin(i / 5 * math.pi) * 10)), 1.3, op=0.4)
            d.line("M226 506C258 532 288 540 292 540", 2, col="#e07a30", op=0.9)
            d.line("M318 540C350 534 372 516 384 506", 2, col="#e07a30", op=0.9)
        elif collar == "shirt":
            shirt_collar(d, (p[0], p[1], p[3]))
            buttons(d, [(352, 640), (348, 730), (346, 820)], "#f4ead7", 5)
        if zip_:
            d.line("M262 560C270 680 280 800 290 900", 2.6, op=0.6)
            d.line("M354 560C350 680 348 800 346 900", 2.6, op=0.6)
            d.rect(348, 620, 8, 18, "#c9c2b6", INK, 1.6, rx=2)
        folds(d, ["M112 700C124 712 136 716 150 712", "M476 720C488 726 500 726 512 720", "M200 640C214 660 220 700 214 740"])
    return body


def top_overalls(c, shirt, shirt_pattern=None):
    """Work overalls/dungarees: bib + straps over a closed long-sleeve shirt."""
    p = pal(c)
    s = pal(shirt)

    def body(d, C):
        closed_top(d, s, rim=mix(shirt, "#fff0d0", 0.6))
        if shirt_pattern:
            check(d, smooth(CLOSED), shirt_pattern[0], shirt_pattern[1])
            d.path(smooth(CLOSED), "none", INK, 4)
        d.shaded(smooth([(236, 496), (256, 520), (304, 528), (352, 520), (372, 500), (378, 512), (350, 538), (304, 546), (256, 538), (226, 510)]),
                 s[1], [], sw=3)
        # straps
        for (x0, y0, x1, y1) in ((186, 528, 236, 660), (420, 532, 380, 660)):
            d.path("M%d %dL%d %d" % (x0, y0, x1, y1), "none", INK, 36)
            d.path("M%d %dL%d %d" % (x0, y0, x1, y1), "none", p[0], 30)
            d.path("M%d %dL%d %d" % (x0 + 8, y0, x1 + 8, y1), "none", "#f0c870", 1.4, extra=' stroke-dasharray="4 4"')
        # bib
        bib = smooth([(214, 650, 'c'), (402, 650, 'c'), (410, 900, 'c'), (204, 900, 'c')])
        d.shaded(bib, p[0], [(smooth([(200, 650), (250, 650), (250, 900), (200, 900)]), p[1]),
                             (smooth([(360, 660), (404, 660), (404, 760), (370, 740)]), p[3], 0.6)], sw=3.4,
                 rim=(mix(c, "#fff0d0", 0.6), 0.4, -5, 2, 6))
        d.path(poly([(262, 700), (350, 700), (348, 780), (264, 780)]), p[1], INK, 2.4)
        d.path("M226 662L392 662", "none", "#f0c870", 1.4, extra=' stroke-dasharray="4 4"')
        # brass buckles
        for (x, y) in ((236, 660), (380, 660)):
            d.rect(x - 14, y - 12, 28, 24, "#c9a24a", INK, 2.4, rx=4)
            d.circle(x, y, 4, "#8a6a2a", INK, 1.4)
        # pencil in the bib pocket
        d.rect(318, 676, 9, 34, "#c46a5a", INK, 1.8)
    return body


def top_puffer_vest(c, shirt, shirt_pattern=None):
    """Quilted zip vest over a collared (optionally checked) shirt."""
    p = pal(c)
    s = pal(shirt)

    def body(d, C):
        closed_top(d, s, rim=mix(shirt, "#fff0d0", 0.6))
        if shirt_pattern:
            check(d, smooth(CLOSED), shirt_pattern[0], shirt_pattern[1])
            d.path(smooth(CLOSED), "none", INK, 4)
        shirt_collar(d, (s[0], s[1], s[3]))
        vl = smooth([(240, 520, 'c'), (190, 540), (164, 600), (160, 760), (166, 900, 'c'), (296, 900, 'c'), (290, 700), (270, 580)])
        vr = smooth([(368, 520, 'c'), (420, 540), (448, 600), (452, 760), (446, 900, 'c'), (318, 900, 'c'), (322, 700), (340, 580)])
        for v, sh in ((vl, (smooth([(150, 560), (200, 560), (210, 900), (150, 900)]), p[1])),
                      (vr, (smooth([(420, 600), (460, 620), (460, 900), (430, 900)]), p[1]))):
            d.shaded(v, p[0], [sh], sw=3.6, rim=(mix(c, "#fff0d0", 0.6), 0.45, -5, 2, 6))
            cid = d.clip(v)
            d.begin(clip=cid)
            for k in range(6):
                y = 600 + k * 56
                d.path("M140 %dC220 %d 380 %d 470 %d" % (y, y + 10, y + 10, y - 2), "none", INK, 2.4, op=0.55)
                d.path("M140 %dC220 %d 380 %d 470 %d" % (y + 20, y + 28, y + 28, y + 16), "none", p[3], 5, op=0.35)
            d.end()
        # stand collar
        d.shaded(smooth([(238, 514), (206, 530), (190, 568), (236, 572), (262, 540)]), p[0], [], sw=3)
        d.shaded(smooth([(368, 516), (404, 530), (418, 570), (374, 574), (348, 540)]), p[3], [], sw=3)
        d.line("M296 600L300 900", 2.4, op=0.6)
        d.rect(286, 612, 9, 20, "#c9c2b6", INK, 1.6, rx=2)
        buttons(d, [(310, 560)], "#f4ead7", 4)
    return body


# ============================================================================ walk-ins
SKIN = {  # base, shade, light: an even spread from very fair to very deep
    1: ("#f7dfcf", "#deb6a0", "#fff2e8"),
    2: ("#efc6a2", "#d29f7c", "#fde0c6"),
    3: ("#d8ad84", "#b78a62", "#ecc8a2"),
    4: ("#c08c62", "#9f6c46", "#d8a87e"),
    5: ("#a06c46", "#7f5030", "#bc8862"),
    6: ("#84553a", "#653d26", "#a2704e"),
    7: ("#62412e", "#48301f", "#7e5840"),
    8: ("#4c3229", "#33211b", "#6c4a3c"),
}
HS_STD = smooth([(222, 296), (240, 262), (300, 244), (370, 266), (392, 300), (380, 300), (330, 266), (270, 262), (226, 312)])
HS_CAP = smooth([(212, 290), (300, 262), (402, 290), (398, 306), (300, 280), (218, 312)])


def walkin(skin, iris, brow, hair, top, arm, shape, hscale=(1.0, 1.0), poses=None, **kw):
    hb, hf = hair
    C = dict(skin=SKIN[skin], iris=iris, iris_dark=mix(iris, "#0a0604", 0.6), iris_lt=mix(iris, "#ffffff", 0.35),
             brow=brow, rim="#ffd0a0" if skin >= 4 else "#ffe0b8",
             blush=mix(SKIN[skin][1], "#e0604e", 0.45), blush_k=0.7 if skin >= 5 else 1.0,
             hairshadow=HS_STD, hair_back=hb, hair_front=hf, body=top, arm=arm, shape=shape, hscale=hscale,
             poses=poses or dict(smile="rest", laugh="chest", worried="chest", annoyed="cross", surprised="open", thinking="chin"))
    C.update(kw)
    return C


WALKINS = {
    # ~22, very deep skin, rounded afro, sage hoodie, big gold hoops
    "walkin_a": walkin(8, "#3a2416", "#140c08", hair_afro("#1c1410", 1.0), top_hoodie("#8fa678"), arm_of("#8fa678", "#8fa678", ribbed=True, w=(90, 64)),
                       dict(fj=(384, 430), ch=(326, 470), cw=12, nj=(248, 448), cheek=2, ew=1.08, eh=1.1, tilt=-2, ir=14.5,
                            bw=8, arch=7, nw=1.25, nt=-3, ny=1, mw=1.05, lf=1.45), (0.98, 0.98),
                       dy=18, lashes=True, lips="#7a3a36", lips2="#5e2a28", earring=lambda d, C: hoop(d, "#e0b648", 22),
                       hairshadow=HS_CAP, poses=dict(smile="rest", laugh="point", worried="nape", annoyed="cross", surprised="open", thinking="chin")),
    # ~74, olive skin, white swept-back hair, wire glasses, navy quilted vest over red check shirt
    "walkin_b": walkin(3, "#5a6a4a", "#e6e0d6", hair_swept_back("#e8e4dc"), top_puffer_vest("#2e3f5c", "#e9dcc4", ("#b0443a", "#7a2a24")),
                       arm_of("#c9746a", "#c9746a", w=(86, 60), hand=1.06),
                       dict(fj=(388, 436), ch=(324, 474), cw=16, nj=(242, 452), cheek=1, ew=0.9, eh=0.76, tilt=3, ir=11.5, hood=2,
                            bw=13, arch=4, bstyle="bushy", nw=1.35, nt=4, ny=3, bump=2, mw=0.95, lf=0.75, age=3), (1.02, 1.04),
                       dy=14, extras=lambda d, C, e: thin_wire_glasses("#9a9286")(d, C, e), neck_w=5,
                       hairshadow=None, blush_k=1.1, mustache=None),
    # ~52, warm tan skin, dark bob with a grey streak, rust turtleneck + pendant
    "walkin_c": walkin(4, "#3e2818", "#2a1a12", hair_bob("#2e1f18", streak="#b8b0a6"), top_turtleneck("#b5562e", pendant="#2f6f73"),
                       arm_of("#b5562e", "#b5562e", ribbed=True),
                       dict(fj=(380, 430), ch=(324, 468), cw=12, nj=(250, 446), cheek=1, ew=1.0, eh=0.9, tilt=-3, ir=13,
                            hood=1, bw=8, arch=10, bstyle="sharp", nw=1.05, nt=1, ny=1, bump=1, mw=1.02, lf=1.2, age=2), (0.97, 1.02),
                       dy=6, lashes=True, lips="#9a4a42", lips2="#7e3832", earring=pendant_earring("#2f6f73"),
                       poses=dict(neutral="rest", smile="rest", laugh="chest", worried="nape", annoyed="cross", surprised="chest", thinking="chin")),
    # ~30, fair skin, sandy messy crop + stubble, brown canvas overalls over a grey henley
    "walkin_d": walkin(1, "#4f7a96", "#a07a48", hair_messy_short("#c8a064"), top_overalls("#8a6a44", "#b8b6b0"),
                       arm_of("#b8b6b0", roll=86, w=(88, 62), hand=1.08, hairy=True),
                       dict(fj=(390, 432), ch=(328, 476), cw=16, nj=(242, 450), cheek=-1, ew=0.98, eh=0.92, tilt=1, ir=13,
                            bw=10, arch=3, bstyle="thick", nw=1.1, nt=1, ny=1, mw=1.0, lf=1.0), (1.03, 1.03),
                       dy=-6, beard=stubble("#8a6438", 0.38), blush="#e8907e", freckles=False,
                       hairshadow=smooth([(214, 286), (300, 258), (402, 280), (398, 300), (300, 276), (220, 308)])),
    # ~45, deep brown skin, shaved head, chunky black glasses, olive bomber over a white tee
    "walkin_e": walkin(7, "#2e1c10", "#120a06", hair_shaved("#0e0806"), top_open_jacket("#b89c70", "#2a2a2e", collar="rib", zip_=True),
                       arm_of("#b89c70", "#5a4a3a", ribbed=True, w=(92, 66), hand=1.08),
                       dict(fj=(392, 434, 'c'), ch=(326, 476), cw=18, nj=(240, 452), cheek=0, ew=0.96, eh=0.86, tilt=1, ir=12.5,
                            bw=11, arch=3, bstyle="thick", nw=1.3, nt=0, ny=2, mw=1.06, lf=1.3, age=1), (1.04, 1.02),
                       dy=-14, extras=chunky_glasses("#1c1614"), hairshadow=None, neck_w=6, earring=None),
    # ~64, warm fair skin, silver pixie, red cat-eye glasses, cobalt sweater with a white collar
    "walkin_f": walkin(2, "#6a8a5a", "#9a948c", hair_pixie("#c9c6c2"), top_crew_sweater("#3657a0", collar="#f6efe2", cable=True),
                       arm_of("#3657a0", "#3657a0", ribbed=True, w=(82, 58), hand=0.96),
                       dict(fj=(378, 428), ch=(322, 466), cw=11, nj=(250, 446), cheek=0, ew=1.0, eh=0.86, tilt=-2, ir=12.5, hood=1,
                            bw=7, arch=9, bstyle="sharp", nw=0.92, nt=-1, ny=0, mw=0.94, lf=0.9, age=2), (0.95, 1.0),
                       dy=20, lashes=True, lips="#b8505a", lips2="#963c46", extras=cat_eye_glasses("#b8323a"),
                       earring=lambda d, C: stud(d, "#f4ead7"),
                       poses=dict(smile="rest", laugh="chest", worried="chest", annoyed="cross", surprised="chest", thinking="chin")),
    # ~25, brown skin, wavy black top with faded sides, green check overshirt over a charcoal tee
    "walkin_g": walkin(6, "#2e1a0e", "#120a06", hair_wavy_top("#16100c"), top_open_jacket("#3e6a4e", "#3a3a40", collar="shirt", pattern=("#24402e", "#c8d8b0")),
                       arm_of("#3e6a4e", roll=80, w=(84, 60), hand=1.02, pattern=None),
                       dict(fj=(384, 430), ch=(328, 472), cw=12, nj=(246, 448), cheek=-1, ew=1.04, eh=1.0, tilt=-1, ir=14,
                            bw=11, arch=5, bstyle="thick", nw=1.15, nt=2, ny=1, bump=1, mw=1.0, lf=1.1), (0.97, 1.04),
                       dy=-16, earring=lambda d, C: stud(d, "#e8e8ea"),
                       hairshadow=smooth([(212, 280), (300, 256), (404, 270), (404, 296), (300, 278), (220, 300)]),
                       poses=dict(smile="rest", laugh="point", worried="nape", annoyed="cross", surprised="open", thinking="chin")),
    # ~40, medium brown skin, big dark curls, deep plum V-neck over a cream tee
    "walkin_h": walkin(5, "#3a2212", "#1e120a", hair_long_curls("#2a1810"), top_vneck("#7a2e4a", "#f4ead7"),
                       arm_of("#7a2e4a", "#7a2e4a", ribbed=True, w=(82, 58), hand=0.97),
                       dict(fj=(384, 432), ch=(324, 470), cw=13, nj=(248, 448), cheek=3, ew=1.04, eh=1.0, tilt=-3, ir=13.5,
                            bw=8, arch=8, nw=1.12, nt=-2, ny=1, mw=1.06, lf=1.35, age=1), (0.98, 1.0),
                       dy=8, lashes=True, lips="#8e3e3e", lips2="#722e30", earring=lambda d, C: hoop(d, "#d9b24f", 12),
                       poses=dict(neutral="rest", smile="rest", laugh="chest", worried="nape", annoyed="cross", surprised="open", thinking="chin")),
}


# ============================================================================ AMBROSE PELL
AMB_H = ("#cfccc8", "#a6a29c", "#86827c", "#f2f0ec")
CHAR = ("#3a3c42", "#2c2e33", "#202226", "#565a62")


def ambrose_back(d, C):
    h = AMB_H
    d.shaded(smooth([(200, 262), (222, 214), (280, 184), (350, 186), (402, 216), (418, 270), (414, 330), (238, 330), (198, 330)]), h[1], [], sw=3)


def ambrose_front(d, C):
    h = AMB_H
    # precise side part (near side), combed smooth across to the far side; neat tapered temple
    pts = [(206, 318, 'c'), (198, 266), (212, 222), (250, 192), (304, 178), (364, 182), (406, 208), (424, 252),
           (420, 300, 'c'), (406, 278), (392, 256), (364, 240), (330, 234), (296, 236), (268, 244, 'c'), (250, 258),
           (236, 282), (226, 312), (220, 334, 'c')]
    d.shaded(smooth(pts), h[0], [(smooth([(190, 270), (230, 262), (232, 340), (190, 340)]), h[1]),
                                 (smooth([(394, 240), (428, 250), (420, 306), (402, 290)]), h[1]),
                                 (smooth([(270, 206), (320, 190), (376, 198), (404, 222), (360, 212), (310, 210)]), h[3])],
             sw=3.6, rim=("#fff6e6", 0.6, -6, 3, 8))
    # the part line and fine comb furrows
    d.line("M248 196C256 222 262 240 268 244", 2.8, op=0.7)
    for k in range(6):
        y = 0 + k * 9
        d.line("M%d %dC%d %d %d %d %d %d" % (268, 222 + y, 300, 200 + y, 360, 200 + y, 408, 232 + y), 1.5, op=0.32)
    for s in ["M246 220C236 246 226 280 222 312", "M236 230C228 256 222 284 216 314"]:
        d.line(s, 1.5, op=0.35)


def ambrose_mustache(d, C, ex):
    """Small, precisely clipped mustache over the (foreshortened) upper lip, parted at the philtrum."""
    lift = {"smile": -4, "laugh": -7, "worried": 2, "annoyed": 1, "surprised": -5, "thinking": 0}.get(ex["mouth"], 0)
    for wing in ([(329, 409), (316, 410), (302, 416), (294, 426 + lift), (304, 424 + lift), (318, 421), (329, 420)],
                 [(331, 409), (342, 410), (352, 414), (358, 422 + lift), (350, 421 + lift), (340, 420), (331, 420)]):
        d.shaded(smooth(wing), AMB_H[0], [(smooth([(290, 418), (362, 416), (362, 430), (290, 430)]), AMB_H[1])], sw=2.4)


def lantern_pin(d, x, y, s=1.0):
    """The Order of the Quiet Lantern: a lantern (cap, ring, glass panes, base) with an open eye inside
    its flame, on a small round enamel badge with a gilt rim."""
    def P(px, py):
        return (x + px * s, y + py * s)

    def pts(lst):
        return [P(t[0], t[1]) + tuple(t[2:]) for t in lst]
    d.circle(x, y, 17 * s, "#1e2a3e", INK, 2.4)                                  # deep night-blue enamel
    d.circle(x, y, 17 * s, "none", "#d9b45a", 1.8)
    d.circle(x, y, 13.8 * s, "none", "#d9b45a", 0.9)
    # lantern body (gilt)
    d.path(poly(pts([(-6, -9), (6, -9), (8, 9), (-8, 9)])), "#e8d390", INK, 1.2)   # glass
    d.path(poly(pts([(-8, -11), (8, -11), (5, -14), (-5, -14)])), "#d9b45a", INK, 1.1)   # cap
    d.circle(x, y - 16 * s, 2.0 * s, "none", "#d9b45a", 1.2)                      # hanging ring
    d.path(poly(pts([(-10, 9), (10, 9), (8, 12.5), (-8, 12.5)])), "#d9b45a", INK, 1.1)  # base
    # flame with an open eye
    d.path(smooth(pts([(0, -8, 'c'), (3.8, -2), (3.6, 3), (0, 6.5, 'c'), (-3.6, 3), (-3.8, -2)])), "#f0a040", None)
    d.path(smooth(pts([(-3.2, 1.2, 'c'), (0, -1.6), (3.2, 1.2, 'c'), (0, 3.6)])), "#fbf3de", INK, 0.8)
    d.circle(x, y + 1.1 * s, 1.15 * s, "#1e2a3e")


def ambrose_body(d, C):
    shirt = ("#f6f1e6", "#ddd3c0")
    vest = ("#34363c", "#26282c", "#1c1d21", "#4a4d55")
    # shirt front + high stiff collar
    inner_v(d, shirt)
    # tie: deep claret silk with a faint diagonal stripe, knotted tight
    tie = smooth([(296, 540), (318, 540), (328, 680), (308, 708), (290, 680)])
    d.path(tie, "#2f4a3e", INK, 3)
    cid = d.clip(tie)
    d.begin(clip=cid)
    for k in range(8):
        d.line("M280 %dL340 %d" % (540 + k * 22, 520 + k * 22), 2.2, col="#b89a50", op=0.7)
    d.end()
    d.path(smooth([(292, 518), (322, 518), (318, 546), (296, 546)]), "#2f4a3e", INK, 3)
    d.shaded(smooth([(244, 494, 'c'), (230, 530), (238, 568, 'c'), (268, 548), (296, 522, 'c')]), shirt[0], [("M226 540L280 540L246 572Z", shirt[1])], sw=3)
    d.shaded(smooth([(362, 498, 'c'), (382, 534), (376, 570, 'c'), (346, 548), (322, 522, 'c')]), shirt[0], [], sw=3)
    # waistcoat (double row of covered buttons, high cut)
    vl = smooth([(206, 560, 'c'), (250, 560), (284, 640), (298, 760), (304, 900, 'c'), (180, 900, 'c'), (178, 760), (180, 640)])
    vr = smooth([(410, 562, 'c'), (360, 572), (334, 650), (320, 780), (318, 900, 'c'), (440, 900, 'c'), (442, 760), (440, 640)])
    d.shaded(vl, vest[0], [(smooth([(170, 600), (220, 620), (230, 900), (170, 900)]), vest[1])])
    d.shaded(vr, vest[0], [(smooth([(420, 620), (450, 640), (450, 900), (414, 900)]), vest[1]), (smooth([(372, 580), (406, 572), (372, 640)]), vest[3])],
             rim=("#d0d8e8", 0.4, -5, 2, 6))
    buttons(d, [(304, 700), (306, 756), (308, 812), (310, 868)], vest[2], 5)
    # watch chain: from a button across to the waistcoat pocket, a small fob hanging
    d.path("M306 756C340 790 384 792 414 766", "none", INK, 4.6, op=0.6)
    d.path("M306 756C340 790 384 792 414 766", "none", "#e0c070", 2.6, extra=' stroke-dasharray="3 3"')
    d.path("M330 778L328 806", "none", "#e0c070", 2)
    d.circle(328, 812, 6, "#e0c070", INK, 1.6)
    d.path(poly([(400, 756), (440, 750), (442, 768), (402, 774)]), vest[1], INK, 2.2)
    # jacket: charcoal with a faint chalk pinstripe
    panels(d, CHAR, rim="#c8d0e0")
    for pnl in (L_PANEL, R_PANEL):
        cid = d.clip(smooth(pnl))
        d.begin(clip=cid)
        for x in range(60, 560, 22):
            d.line("M%d 480L%d 900" % (x, x - 18), 1.2, col="#8a8e98", op=0.45)
        d.end()
        d.path(smooth(pnl), "none", INK, 4)
    # peaked lapels (old-fashioned, wide), satin-sheened
    d.shaded(smooth([(238, 504, 'c'), (224, 560), (184, 592, 'c'), (200, 620, 'c'), (220, 660), (258, 712), (280, 750, 'c'),
                     (262, 660), (252, 590), (250, 540, 'c')]), CHAR[0], [(smooth([(170, 600), (230, 620), (280, 750), (240, 700)]), CHAR[1])], sw=3.4)
    d.shaded(smooth([(366, 508, 'c'), (392, 560), (434, 590, 'c'), (412, 620, 'c'), (398, 650), (368, 700), (342, 750, 'c'),
                     (352, 670), (358, 600), (360, 540, 'c')]), CHAR[3], [], sw=3.4)
    d.line("M204 606L226 600", 2.2, op=0.6)
    d.line("M412 612L392 598", 2.2, op=0.6)
    # lapel pin of the Order, high on the near lapel
    lantern_pin(d, 394, 604, 1.2)
    # crisp white pocket square, squared fold
    d.path(poly([(398, 670), (462, 662), (464, 678), (400, 686)]), CHAR[1], INK, 2.4)
    d.path(poly([(410, 672), (412, 656), (450, 652), (452, 668)]), "#f6f1e6", INK, 2)
    folds(d, ["M112 700C124 712 136 716 150 712", "M476 720C488 726 500 726 512 720"])


AMBROSE = dict(
    dy=10, skin=("#ecc9ae", "#cfa286", "#fbe0ca"), iris="#6f8a8c", iris_dark="#2c3a3c", iris_lt="#b4cccc",
    brow="#bcb8b2", brow_w=10, blush="#d8877a", blush_k=0.7, rim="#e8e4f4", age=3, neck_w=1,
    hairshadow=smooth([(214, 290), (250, 254), (300, 240), (380, 252), (404, 290), (380, 286), (330, 254), (270, 262), (222, 312)]),
    hair_back=ambrose_back, hair_front=ambrose_front, body=ambrose_body, mustache=ambrose_mustache,
    arm=dict(sleeve=CHAR[:2] + (CHAR[3],), cuff=("#f6f1e6", "#ddd3c0"), w=(82, 58), hand=0.98),
    poses=dict(smile="rest", laugh="chest", worried="chest", annoyed="cross", surprised="open", thinking="chin"),
    shape=dict(fj=(380, 434), ch=(324, 474), cw=11, nj=(248, 450), cheek=-1, ew=0.94, eh=0.86, tilt=4, ir=12.5,
               hood=1, bw=9, arch=7, bstyle="sharp", nw=1.0, nt=3, ny=2, bump=1, mw=0.9, lf=0.75, age=3),
    hscale=(0.96, 1.05),
)

ALL = dict(WALKINS, ambrose=AMBROSE)


def main(only=None):
    for cid, C in ALL.items():
        if only and cid not in only:
            continue
        C = dict(C)
        F.SHAPES[cid] = C.pop("shape")
        F.H_SCALE[cid] = C.pop("hscale")
        for k in ("hairshadow", "earring", "hair_back", "mustache", "beard", "extras"):
            if C.get(k) is None:
                C.pop(k, None)
        os.makedirs(os.path.join(OUT, cid), exist_ok=True)
        big = 0
        for e in F.EXPRESSIONS:
            s = G.build(cid, C, e)
            p = os.path.join(OUT, cid, e + ".svg")
            with open(p, "w") as fh:
                fh.write(s)
            big = max(big, len(s))
            if len(s) > 60000:
                print("WARNING too big", p, len(s))
        print(cid, "ok max", big)


if __name__ == "__main__":
    main(sys.argv[1:] or None)
