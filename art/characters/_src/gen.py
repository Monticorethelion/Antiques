"""Generate every cast portrait: art/characters/<id>/<expr>.svg (600x900).

Run:  python3 art/characters/_src/gen.py [ids...]
Layering: [head pose] hair_back | [shoulders] neck, body | [head pose] ear, earring, head, face(expr),
hair_front, extras (all extras are head-attached: hats, glasses, scarves).
The expression's POSE (face.py) tilts/offsets the head about the neck and raises/lowers the shoulders.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from svglib import Doc, f  # noqa: E402
import face as F  # noqa: E402
from cast import CAST  # noqa: E402
from poses import POSES  # noqa: E402
import math  # noqa: E402

FRAME_S = 1.1
FRAME_DY = -100
OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))


def head_map(tilt, hx, hy, hs):
    """Head-local point -> canvas (inside the dy/lean group): scale about HS_ORIGIN, rotate about PIVOT, offset."""
    px, py = F.PIVOT
    ox, oy = F.HS_ORIGIN
    a = math.radians(tilt)
    ca, sa = math.cos(a), math.sin(a)

    def m(x, y):
        x, y = ox + (x - ox) * hs[0], oy + (y - oy) * hs[1]
        x, y = x - px, y - py
        return (px + x * ca - y * sa + hx, py + x * sa + y * ca + hy)
    return m


def build(cid, C, expr):
    C = dict(C, id=cid)
    pose = C.get("poses", {}).get(expr, "rest")
    C["_pose"], C["_expr"] = pose, expr
    d = Doc(600, 900)
    dy = C.get("dy", 0)
    # round 5 VN framing: the whole figure is enlarged and lifted so the crown sits at y~110-125 and the
    # chin at y~400-420, leaving the collarbone/gesture zone above a dialogue box that covers the
    # bottom ~28% of the screen. Shared by every character so head size and baseline stay consistent.
    d.begin(transform="matrix(%s 0 0 %s %s %s)" % (FRAME_S, FRAME_S, f(round(300 * (1 - FRAME_S), 2)), f(FRAME_DY)))
    d.begin(transform="translate(0 %s)" % f(dy)) if dy else d.begin()
    lean = F.LEAN.get(expr, 0)
    if lean:
        d.begin(transform="rotate(%s 300 1150)" % f(lean))
    tilt, hx, hy, sh = F.POSE[expr]
    hx += C.get("pose_dx", {}).get(expr, 0)
    px, py = F.PIVOT
    hs = F.H_SCALE.get(cid, (1.0, 1.0))
    ox, oy = F.HS_ORIGIN
    head_tr = "translate(%s %s) rotate(%s %d %d)" % (f(hx), f(hy), f(tilt), px, py)
    if hs != (1.0, 1.0):
        head_tr += " matrix(%s 0 0 %s %s %s)" % (hs[0], hs[1], f(round(ox * (1 - hs[0]), 2)), f(round(oy * (1 - hs[1]), 2)))
    # body: raise/lower the shoulder line (y~530) by sh and make sure the waist crop always
    # reaches past the canvas bottom whatever the character's vertical offset (dy) and lean
    T = (900 - FRAME_DY) / FRAME_S + max(0, -dy) + 34
    a = (T - (530 + sh)) / (900.0 - 530)
    b = 530 + sh - a * 530
    body_tr = "matrix(1 0 0 %s 0 %s)" % (round(a, 4), round(b, 2))
    if C.get("hair_back"):
        d.begin(transform=head_tr)
        C["hair_back"](d, C)
        d.end()
    d.begin(transform=body_tr)
    F.neck(d, C)
    C["body"](d, C)
    sleeve_folds(d)
    if C.get("body_extras"):
        C["body_extras"](d, C, expr)
    d.end()
    d.begin(transform=head_tr)
    if C.get("show_ear", True):
        F.ear(d, C)
        if C.get("earring"):
            C["earring"](d, C)
    F.head(d, C)
    F.face(d, C, expr)
    if C.get("hair_front"):
        C["hair_front"](d, C)
    if C.get("extras"):
        C["extras"](d, C, expr)
    d.end()
    if pose != "rest":
        POSES[pose](d, C, head_map(tilt, hx, hy, hs))
    if lean:
        d.end()
    d.end()
    d.end()
    return d.svg()


def sleeve_folds(d):
    """Shared cloth design on the sleeves for every torso: inner-elbow creases (ink) with a lit ridge beside each,
    and a gather at the cuff line. Kept on the outer arms so they never cross props or lapels."""
    for (ink, lit) in [("M92 742c14 8 30 10 44 4", "M94 752c12 6 26 7 38 3"),
                       ("M86 790c16 12 34 14 52 6", "M88 800c14 9 30 10 46 4"),
                       ("M104 664c10 10 22 14 34 12", None),
                       ("M520 744c-14 8 -30 10 -44 4", "M518 754c-12 6 -26 7 -38 3"),
                       ("M526 792c-16 12 -34 14 -52 6", None),
                       ("M508 664c-10 10 -22 14 -34 12", None)]:
        d.line(ink, 2.4, op=0.42)
        if lit:
            d.line(lit, 1.8, col="#ffffff", op=0.22)


def main(only=None):
    for cid, C in CAST.items():
        if only and cid not in only:
            continue
        os.makedirs(os.path.join(OUT, cid), exist_ok=True)
        big = 0
        for e in F.EXPRESSIONS:
            s = build(cid, C, e)
            p = os.path.join(OUT, cid, e + ".svg")
            with open(p, "w") as fh:
                fh.write(s)
            big = max(big, len(s))
            if len(s) > 60000:
                print("WARNING too big", p, len(s))
        print(cid, "ok max", big)


if __name__ == "__main__":
    main(sys.argv[1:] or None)
