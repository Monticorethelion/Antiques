#!/usr/bin/env python3
"""Office decor art for Patina (P8). Writes scenes/office/art/<id>.svg.

Each piece is drawn in a viewBox the size it is placed at in the office (px at 1280x720) and exported
at 2x for crispness. Style follows DESIGN.md §3: flat shapes, 2-3 tones per material, warm ink outline
(#3b2a20, 3px), sun from the left (warm rim on the left edge, shade on the right). No shadows in the art:
office.gd draws them on whatever the piece stands on, from "stand" in data/decor.json.
Run:  python3 scenes/office/_src/gen_decor.py
"""
import math, os

INK = "#3b2a20"
OUT = os.path.join(os.path.dirname(__file__), "..", "art")
RIM = "#ffe2a0"


def svg(w, h, body, defs=""):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{w*2}" height="{h*2}" viewBox="0 0 {w} {h}">'
            f'<defs>{defs}</defs>{body}</svg>')


def P(d, fill, sw=3, stroke=INK, op=None, extra=""):
    o = f' opacity="{op}"' if op is not None else ""
    s = f' stroke="{stroke}" stroke-width="{sw}" stroke-linejoin="round" stroke-linecap="round"' if sw else ""
    return f'<path d="{d}" fill="{fill}"{s}{o} {extra}/>'


def R(x, y, w, h, fill, rx=0, sw=3, op=None, stroke=INK):
    o = f' opacity="{op}"' if op is not None else ""
    s = f' stroke="{stroke}" stroke-width="{sw}" stroke-linejoin="round"' if sw else ""
    return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{rx}" fill="{fill}"{s}{o}/>'


def C(x, y, r, fill, sw=3, op=None, stroke=INK):
    o = f' opacity="{op}"' if op is not None else ""
    s = f' stroke="{stroke}" stroke-width="{sw}"' if sw else ""
    return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{fill}"{s}{o}/>'


def E(x, y, rx, ry, fill, sw=3, op=None, stroke=INK):
    o = f' opacity="{op}"' if op is not None else ""
    s = f' stroke="{stroke}" stroke-width="{sw}"' if sw else ""
    return f'<ellipse cx="{x}" cy="{y}" rx="{rx}" ry="{ry}" fill="{fill}"{s}{o}/>'


def L(x1, y1, x2, y2, col=INK, sw=3, op=None):
    o = f' opacity="{op}"' if op is not None else ""
    return f'<line x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}" stroke="{col}" stroke-width="{sw}" stroke-linecap="round"{o}/>'


def lg(id, stops, x1=0, y1=0, x2=0, y2=1):
    s = "".join(f'<stop offset="{o}" stop-color="{c}" stop-opacity="{a}"/>' for o, c, a in stops)
    return f'<linearGradient id="{id}" x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}">{s}</linearGradient>'


def rg(id, stops, cx=0.5, cy=0.5, r=0.5):
    s = "".join(f'<stop offset="{o}" stop-color="{c}" stop-opacity="{a}"/>' for o, c, a in stops)
    return f'<radialGradient id="{id}" cx="{cx}" cy="{cy}" r="{r}">{s}</radialGradient>'


def poly(pts):
    return "M" + " L".join(f"{x:.1f},{y:.1f}" for x, y in pts) + " Z"


# ------------------------------------------------------------------------------------------ wall
def travel_poster():
    w, h = 150, 200
    d = lg("sky", [(0, "#f2b36a", 1), (0.55, "#f6d79a", 1), (1, "#f4ead7", 1)])
    b = ""
    b += R(2, 2, 140, 188, "#5e3b26", rx=3)
    b += R(6, 6, 132, 180, "#8a5a3b", rx=2, sw=0)
    b += L(6, 7, 6, 184, "#b07a52", 2)
    b += R(13, 13, 118, 166, "#f4ead7", rx=1, sw=2)  # mat
    # poster art window
    b += R(21, 21, 102, 150, "url(#sky)", sw=2)
    b += C(72, 70, 20, "#fbe3a6", sw=0)
    b += C(72, 70, 13, "#f7c96b", sw=0)
    # far hills
    b += P("M22,96 Q45,74 66,90 Q86,70 122,88 L122,120 L22,120 Z", "#a6b58c", sw=0)
    b += P("M22,108 Q50,92 80,108 Q100,98 122,104 L122,130 L22,130 Z", "#7f9a74", sw=0)
    # falls: cliff and water
    b += P("M60,96 L84,96 L88,130 L56,130 Z", "#8a6a55", sw=0)
    b += R(66, 96, 12, 34, "#cfe6ea", sw=0)
    b += L(69, 99, 69, 128, "#ffffff", 1.5, 0.8)
    b += L(74, 100, 74, 127, "#ffffff", 1.2, 0.7)
    # river
    b += P("M22,130 L122,130 L122,171 L22,171 Z", "#6f9a8c", sw=0)
    b += P("M56,130 Q72,145 60,171 L92,171 Q86,148 88,130 Z", "#9cc6c4", sw=0)
    b += P("M48,150 q8,-3 16,0", "none", sw=1.5, stroke="#ffffff", op=0.8)
    # larkspur spike in foreground
    b += L(36, 171, 40, 118, "#4f7a4a", 2.5)
    for i, (x, y) in enumerate([(40, 120), (39, 128), (40, 136), (38, 144), (39, 152), (37, 160)]):
        b += C(x + (3 if i % 2 else -3), y, 4.2 - i * 0.2, "#7b6ec4" if i % 2 else "#9b8fd3", sw=0)
    # banner bands for lettering (stylised)
    b += R(21, 21, 102, 18, "#c46a5a", sw=0)
    for i in range(7):
        b += R(29 + i * 13, 26, 9, 8, "#f4ead7", rx=1, sw=0, op=0.9)
    b += R(21, 156, 102, 15, "#2f6f73", sw=0)
    for i in range(5):
        b += R(36 + i * 15, 160, 10, 6, "#f4ead7", rx=1, sw=0, op=0.85)
    b += R(21, 21, 102, 150, "none", sw=2)
    # glass glare
    b += P("M28,24 L52,24 L26,72 Z", "#ffffff", sw=0, op=0.18)
    b += L(3, 4, 3, 188, RIM, 2, 0.8)
    return w, h, svg(w, h, b, d)


def cuckoo_clock():
    w, h = 124, 196
    b = ""
    # chains & weights
    b += L(52, 120, 52, 168, "#8a7a5a", 2)
    b += L(72, 120, 72, 180, "#8a7a5a", 2)
    for x, y in [(52, 168), (72, 180)]:
        b += P(f"M{x-6},{y} Q{x},{y-6} {x+6},{y} L{x+5},{y+12} Q{x},{y+16} {x-5},{y+12} Z", "#8a5a3b")
        for k in range(3):
            b += L(x - 4, y + 3 + k * 4, x + 4, y + 3 + k * 4, "#5e3b26", 1.5)
    # pendulum
    b += L(62, 118, 62, 150, "#5e3b26", 2.5)
    b += P("M62,146 L70,156 L62,166 L54,156 Z", "#c9a24a")
    b += P("M62,146 L58,151 L58,161 L62,166 Z", "#e2c379", sw=0)
    # house body
    b += P("M24,52 L100,52 L100,120 L24,120 Z", "#8a5a3b")
    b += P("M82,52 L100,52 L100,120 L82,120 Z", "#5e3b26", sw=0, op=0.6)
    b += L(26, 54, 26, 118, RIM, 2, 0.7)
    # roof
    b += P("M10,58 L62,14 L114,58 L104,62 L62,26 L20,62 Z", "#5e3b26")
    b += P("M62,14 L10,58 L20,62 L62,26 Z", "#7a4c32", sw=0)
    # roof shingles
    for i in range(4):
        y = 30 + i * 7
        b += P(f"M{62 - (y - 14) * 0.95},{y + 4} L62,{y - 8}", "none", sw=1.5, stroke="#3b2a20", op=0.35)
    # carved leaves on gable
    b += P("M62,30 q-10,6 -6,16 q8,-2 6,-16 Z", "#6f8a4a")
    b += P("M62,30 q10,6 6,16 q-8,-2 -6,-16 Z", "#5d7840")
    b += C(62, 44, 4, "#a8443a", sw=2)
    # bird door
    b += R(53, 34, 18, 14, "#3b2a20", rx=2, sw=2)
    b += P("M58,44 q4,-8 10,-4 l4,2 -5,1 q-3,4 -9,1 Z", "#f4ead7", sw=1.5)
    # dial
    b += C(62, 84, 22, "#f4ead7")
    b += C(62, 84, 22, "none", sw=4, stroke="#c9a24a")
    for i in range(12):
        a = i * math.pi / 6
        b += L(62 + math.cos(a) * 17, 84 + math.sin(a) * 17, 62 + math.cos(a) * 20, 84 + math.sin(a) * 20, INK, 1.5)
    b += L(62, 84, 62, 70, INK, 2.5)
    b += L(62, 84, 72, 88, INK, 2.5)
    b += C(62, 84, 2.5, INK, sw=0)
    # carved base trim
    b += P("M20,118 L104,118 L98,128 L26,128 Z", "#5e3b26")
    for i in range(6):
        b += C(32 + i * 12, 123, 2.5, "#c9a24a", sw=0)
    return w, h, svg(w, h, b)


def tool_rack():
    w, h = 212, 140
    b = ""
    b += R(4, 4, 200, 124, "#c9a77a", rx=4)
    b += R(4, 4, 200, 124, "none", rx=4, sw=0)
    for i in range(10):
        for j in range(6):
            b += C(16 + i * 20, 16 + j * 20, 1.8, "#8a6a4a", sw=0, op=0.7)
    b += P("M4,108 L204,108 L204,128 L4,128 Z", "#8a5a3b")
    b += L(6, 6, 6, 126, RIM, 2, 0.7)
    # hammer
    b += R(24, 30, 6, 62, "#a9754b", rx=2, sw=2.5)
    b += P("M14,24 L42,24 L44,34 L14,36 Q10,30 14,24 Z", "#6f6a66")
    b += P("M16,26 L40,26 L41,29 L16,30 Z", "#a9a39c", sw=0)
    # handsaw
    b += P("M52,22 L104,30 L104,46 L52,66 Z", "#b8b4ae")
    b += P("M52,22 L104,30 L104,34 L52,28 Z", "#e3e0da", sw=0)
    zig = "M52,66 " + " ".join(f"L{52 + k * 4 + 2},{66 - k * 1.55 + 3} L{52 + (k + 1) * 4},{66 - (k + 1) * 1.55}" for k in range(13))
    b += P(zig, "none", sw=1.5)
    b += P("M38,22 L56,18 L60,70 L42,74 Q34,48 38,22 Z", "#8a5a3b")
    b += E(48, 40, 4, 9, "#c9a77a", sw=2)
    # wrench
    b += P("M120,20 L128,20 L128,88 L120,88 Z", "#8f9aa0")
    b += P("M114,16 a10,10 0 1,1 20,0 l-5,6 -10,0 Z", "#8f9aa0")
    b += P("M116,92 a8,8 0 1,0 16,0 a8,8 0 1,0 -16,0 Z", "#8f9aa0")
    b += L(122, 24, 122, 86, "#d7dfe2", 1.5, 0.8)
    # pliers
    b += P("M146,20 L152,52 L158,20 Z", "#6f6a66")
    b += P("M150,52 L140,96 L146,98 L154,56 Z", "#c46a5a")
    b += P("M154,52 L164,96 L158,98 L150,56 Z", "#a8443a")
    b += C(152, 52, 3, "#c9a24a", sw=1.5)
    # chisels
    for k, col in enumerate(["#c9a24a", "#2f6f73", "#c46a5a"]):
        x = 176 + k * 10
        b += R(x, 20, 7, 40, col, rx=2, sw=2)
        b += P(f"M{x + 1},{60} L{x + 6},{60} L{x + 5},{92} L{x + 2},{92} Z", "#b8b4ae", sw=2)
    # twine spool on the shelf
    b += R(26, 92, 26, 16, "#d9b47a", rx=4, sw=2.5)
    for k in range(3):
        b += L(28, 96 + k * 4, 50, 96 + k * 4, "#a8844a", 1.2)
    b += R(70, 96, 40, 12, "#2f6f73", rx=2, sw=2.5)  # little tin
    b += R(120, 90, 30, 18, "#c46a5a", rx=3, sw=2.5)  # tin 2
    b += R(120, 90, 30, 5, "#e08a7a", rx=2, sw=0)
    return w, h, svg(w, h, b)


# ------------------------------------------------------------------------------------------ shelf
def magpie_figure():
    w, h = 92, 100
    d = lg("teal", [(0, "#2f6f73", 1), (1, "#1c3e45", 1)])
    b = ""
    # base
    b += P("M16,84 L76,84 L80,96 L12,96 Z", "#8a5a3b")
    b += L(18, 86, 74, 86, "#b07a52", 2)
    # tail
    b += P("M24,62 L2,30 L10,28 L36,58 Z", "url(#teal)")
    b += L(8, 32, 30, 58, "#6fb0b0", 1.5, 0.7)
    # body
    b += P("M22,66 Q24,40 48,34 Q66,30 70,46 Q74,66 58,78 Q40,86 22,66 Z", "#2a2522")
    # white belly
    b += P("M40,76 Q34,62 44,50 Q60,48 64,60 Q62,74 50,80 Q44,80 40,76 Z", "#f4ead7", sw=2)
    # wing
    b += P("M28,56 Q40,42 56,46 Q50,62 30,66 Z", "url(#teal)", sw=2.5)
    b += P("M32,58 Q42,50 52,50", "none", sw=1.5, stroke="#f4ead7", op=0.9)
    # head
    b += C(66, 30, 13, "#2a2522")
    b += P("M76,28 L90,32 L76,35 Z", "#3b2a20", sw=2)
    b += C(69, 27, 2.6, "#f4ead7", sw=0)
    b += C(69.5, 27, 1.3, INK, sw=0)
    # legs
    b += L(46, 80, 44, 86, "#3b2a20", 2.5)
    b += L(54, 78, 56, 86, "#3b2a20", 2.5)
    # glaze highlights
    b += P("M58,22 q6,-4 12,0", "none", sw=2, stroke="#ffffff", op=0.6)
    b += P("M26,60 q2,-10 10,-16", "none", sw=2, stroke=RIM, op=0.6)
    return w, h, svg(w, h, b, d)


def ship_bottle():
    w, h = 134, 84
    d = lg("glass", [(0, "#d8efe8", 0.55), (0.5, "#a6d1c8", 0.35), (1, "#6fa69a", 0.55)])
    b = ""
    # stand
    b += P("M22,64 L40,64 L36,80 L26,80 Z", "#8a5a3b")
    b += P("M94,64 L112,64 L108,80 L98,80 Z", "#8a5a3b")
    b += R(16, 76, 102, 6, "#5e3b26", rx=2, sw=2.5)
    # sea
    b += P("M14,52 Q60,46 104,52 L104,66 Q60,70 14,66 Z", "#2f6f73", sw=0, op=0.9)
    b += P("M22,56 q6,-3 12,0 q6,3 12,0 q6,-3 12,0 q6,3 12,0", "none", sw=1.5, stroke="#9cc6c4")
    # ship
    b += P("M34,52 L84,52 L78,60 L40,60 Z", "#8a5a3b", sw=2)
    b += L(48, 52, 48, 18, INK, 2)
    b += L(66, 52, 66, 22, INK, 2)
    b += P("M50,20 L62,26 L50,44 Z", "#f4ead7", sw=1.5)
    b += P("M68,24 L80,30 L68,46 Z", "#f4ead7", sw=1.5)
    b += P("M36,48 L46,30 L46,48 Z", "#f4ead7", sw=1.5)
    b += P("M48,18 L56,20 L48,22 Z", "#c46a5a", sw=0)
    # bottle
    b += P("M8,40 Q8,22 30,22 L100,22 Q110,22 112,32 L124,34 L124,56 L112,58 Q110,68 100,68 L30,68 Q8,68 8,50 Z", "url(#glass)")
    b += R(124, 36, 8, 18, "#a9754b", rx=2, sw=2.5)  # cork
    b += P("M18,30 Q40,26 90,27", "none", sw=3, stroke="#ffffff", op=0.7)
    b += P("M16,60 Q30,64 50,64", "none", sw=2, stroke="#ffffff", op=0.35)
    return w, h, svg(w, h, b, d)


def brass_bell():
    w, h = 74, 80
    d = lg("brass", [(0, "#f0d58a", 1), (0.45, "#c9a24a", 1), (1, "#8a6a2a", 1)], 0, 0, 1, 0)
    b = ""
    b += P("M6,64 L68,64 L66,74 L8,74 Z", "#5e3b26")
    b += L(8, 66, 66, 66, "#8a5a3b", 2)
    b += R(33, 12, 8, 14, "#9a958e", rx=2, sw=2.5)
    b += E(37, 10, 9, 4, "#c9c4bc", sw=2.5)
    b += P("M10,62 Q10,26 37,24 Q64,26 64,62 Z", "url(#brass)")
    b += E(37, 62, 28, 4, "#8a6a2a", sw=2.5)
    b += P("M18,54 Q18,34 32,29", "none", sw=3, stroke="#fff6d8", op=0.8)
    b += C(26, 40, 2.5, "#ffffff", sw=0, op=0.8)
    return w, h, svg(w, h, b, d)


# ------------------------------------------------------------------------------------------ window sill
def geranium():
    w, h = 112, 112
    b = ""
    # leaves
    leaves = [(28, 52, 18), (80, 50, 18), (54, 44, 16), (38, 66, 15), (72, 66, 15), (20, 64, 12), (92, 62, 12)]
    for x, y, r in leaves:
        b += C(x, y, r, "#5d8a4e")
        b += C(x - r * 0.25, y - r * 0.25, r * 0.55, "#7aa865", sw=0)
        b += P(f"M{x - r * 0.6},{y} q{r * 0.6},{-r * 0.3} {r * 1.2},0", "none", sw=1.2, stroke="#3f6a3a", op=0.7)
    # stems
    for x2, y2 in [(36, 24), (62, 14), (84, 26)]:
        b += P(f"M56,70 Q{(56 + x2) / 2},{50} {x2},{y2}", "none", sw=2.5, stroke="#4f7a4a")
    # bloom clusters
    for cx, cy in [(36, 24), (62, 14), (84, 26)]:
        for k in range(7):
            a = k * 2 * math.pi / 7
            b += C(cx + math.cos(a) * 8, cy + math.sin(a) * 7, 6, "#d8473f", sw=2)
        b += C(cx, cy, 6, "#e86a5a", sw=2)
        b += C(cx - 3, cy - 3, 2.5, "#ffb0a0", sw=0)
    # pot
    b += P("M30,76 L86,76 L80,108 L36,108 Z", "#c46a4a")
    b += P("M64,76 L86,76 L80,108 L64,108 Z", "#9c4f36", sw=0, op=0.7)
    b += R(26, 72, 64, 12, "#d47a5a", rx=2)
    b += L(32, 86, 38, 104, RIM, 2, 0.5)
    return w, h, svg(w, h, b)


def sun_bottles():
    w, h = 150, 92
    b = ""
    specs = [(36, "#2f5fa8", "#6f96d8", 30, 62), (78, "#3f8a4e", "#7ac08a", 26, 80), (118, "#c9862a", "#f0b85a", 28, 52)]
    for cx, c1, c2, bw, bh in specs:
        top = 88 - bh
        neck = bw * 0.28
        d = (f"M{cx - bw / 2},{86} L{cx - bw / 2},{top + bh * 0.42} Q{cx - bw / 2},{top + bh * 0.28} {cx - neck},{top + bh * 0.2} "
             f"L{cx - neck},{top + 4} L{cx + neck},{top + 4} L{cx + neck},{top + bh * 0.2} Q{cx + bw / 2},{top + bh * 0.28} {cx + bw / 2},{top + bh * 0.42} L{cx + bw / 2},{86} Z")
        b += P(d, c1, op=None)
        b += P(d, c2, sw=0, op=0.0)
        b += R(cx - neck - 2, top, neck * 2 + 4, 6, c1, rx=2, sw=2.5)
        b += P(f"M{cx - bw / 2 + 5},{84} L{cx - bw / 2 + 5},{top + bh * 0.45}", "none", sw=3.5, stroke=c2, op=0.9)
        b += P(f"M{cx - bw / 2 + 6},{top + bh * 0.5} L{cx - bw / 2 + 6},{top + bh * 0.5 + 10}", "none", sw=3, stroke="#ffffff", op=0.75)
        b += R(cx + bw / 2 - 9, top + bh * 0.45, 4, bh * 0.45, "#000000", sw=0, op=0.18)
    return w, h, svg(w, h, b)


# ------------------------------------------------------------------------------------------ desk
def radio():
    w, h = 150, 116
    d = lg("wal", [(0, "#a8704a", 1), (1, "#6a4028", 1)], 0, 0, 1, 0)
    b = ""
    b += P("M12,110 L12,52 Q12,6 75,6 Q138,6 138,52 L138,110 Z", "url(#wal)")
    b += P("M24,106 L24,54 Q24,20 75,20 Q126,20 126,54 L126,106 Z", "#5e3b26", sw=2.5)
    # grille cloth
    b += P("M34,80 L34,56 Q34,30 75,30 Q116,30 116,56 L116,80 Z", "#d9c08a", sw=2.5)
    for k in range(6):
        x = 44 + k * 12.4
        b += P(f"M{x},80 L{x},{56 - 16 * math.sin(math.pi * (k + 0.5) / 6)}", "none", sw=3, stroke="#5e3b26")
    # dial window
    b += R(46, 86, 58, 12, "#f6e2a8", rx=6, sw=2.5)
    b += L(75, 88, 79, 96, "#a8443a", 2)
    for k in range(7):
        b += L(52 + k * 8, 88, 52 + k * 8, 91, INK, 1)
    # knobs
    for x in (36, 114):
        b += C(x, 96, 7, "#3b2a20", sw=2)
        b += C(x - 2, 94, 2.5, "#8a7a6a", sw=0)
    b += P("M14,108 Q14,50 30,26", "none", sw=3, stroke=RIM, op=0.55)
    b += R(10, 106, 130, 6, "#4a2e1d", rx=2, sw=2.5)
    return w, h, svg(w, h, b, d)


def percolator():
    w, h = 92, 124
    d = lg("chrome", [(0, "#f4f2ee", 1), (0.25, "#c9cdd0", 1), (0.6, "#8f979c", 1), (1, "#5f666a", 1)], 0, 0, 1, 0)
    b = ""
    # handle
    b += P("M66,40 Q90,42 86,72 Q84,92 66,96 L66,86 Q76,82 76,70 Q78,52 66,50 Z", "#2a2522")
    # spout
    b += P("M24,48 L4,26 L10,22 L30,40 Z", "url(#chrome)")
    # body
    b += P("M22,30 L70,30 L76,112 L16,112 Z", "url(#chrome)")
    b += R(14, 108, 64, 10, "#5f666a", rx=3, sw=2.5)
    # lid & glass knob
    b += P("M20,30 Q46,16 72,30 Z", "url(#chrome)")
    b += P("M38,22 L38,10 Q46,2 54,10 L54,22 Z", "#c98a3a", op=0.95)
    b += P("M41,20 L41,12 Q44,8 47,10", "none", sw=2, stroke="#ffe2a0", op=0.9)
    # reflections
    b += L(28, 38, 24, 104, "#ffffff", 4, 0.75)
    b += L(36, 40, 34, 100, "#ffffff", 1.5, 0.5)
    b += L(62, 36, 66, 106, "#3b2a20", 2, 0.18)
    # bakelite band
    b += P("M18,74 L74,74 L75,82 L17,82 Z", "#2a2522", sw=2)
    return w, h, svg(w, h, b, d)


def magnifier_lamp():
    w, h = 134, 150
    d = rg("lens", [(0, "#ffffff", 0.75), (0.6, "#cfe6ea", 0.45), (1, "#8fb7bf", 0.6)], 0.4, 0.35, 0.6)
    b = ""
    # weighted base
    b += P("M10,146 L70,146 L64,132 L16,132 Z", "#2f6f73")
    b += R(14, 128, 52, 6, "#25585b", rx=2, sw=2.5)
    # arm (two segments with springs)
    b += L(40, 130, 30, 70, INK, 7)
    b += L(40, 130, 30, 70, "#c9cdd0", 3.5)
    b += L(30, 70, 84, 40, INK, 7)
    b += L(30, 70, 84, 40, "#c9cdd0", 3.5)
    for t in range(5):
        x = 34 + t * 3 - 3
        b += P(f"M{x},{116 - t * 10} q4,-3 0,-6", "none", sw=1.5, stroke="#8a7a6a")
    b += C(30, 70, 5, "#c9a24a", sw=2.5)
    b += C(40, 130, 5, "#c9a24a", sw=2.5)
    # lens head
    b += C(100, 38, 30, "#2f6f73", sw=3)
    b += C(100, 38, 23, "url(#lens)", sw=2.5)
    b += P("M86,30 Q90,20 100,18", "none", sw=3, stroke="#ffffff", op=0.85)
    b += C(84, 40, 4, "#c9a24a", sw=2)
    return w, h, svg(w, h, b, d)


# ------------------------------------------------------------------------------------------ floor
def fern():
    w, h = 200, 290
    b = ""
    # plant stand
    b += R(64, 150, 76, 12, "#8a5a3b", rx=3)
    for x1, x2 in [(70, 58), (134, 146), (102, 102)]:
        b += L(x1, 160, x2, 284, INK, 8)
        b += L(x1, 160, x2, 284, "#8a5a3b", 4.5)
    b += P("M64,230 L140,230 L140,238 L64,238 Z", "#6a4028")
    # pot
    b += P("M66,112 L138,112 L130,152 L74,152 Z", "#c46a4a")
    b += P("M108,112 L138,112 L130,152 L108,152 Z", "#9c4f36", sw=0, op=0.6)
    b += R(60, 104, 84, 14, "#d47a5a", rx=3)
    # fronds: every one springs from the pot, arches up and out, and droops over the rim; back ones first
    base = (102, 106)
    fronds = [(-26, 80), (30, 76), (-6, 90), (12, 84), (-54, 62), (58, 58), (-80, 40), (82, 36),
              (-96, 4), (96, 0), (-78, -26), (80, -30), (-56, -30), (58, -24), (-40, 30), (44, 34), (-18, 54), (22, 50)]
    for i, (rx, ry) in enumerate(fronds):      # tip = rx across, ry above the rim (outer ones hang lower)
        ex, ey = base[0] + rx, base[1] - ry + (18 if abs(rx) > 60 else 0)
        cx, cy = base[0] + rx * 0.55, base[1] - max(ry, 44) * 1.12 - 14
        col = "#4f8a4b" if i % 2 else "#5f9a55"
        for k in range(1, 12):
            t = k / 12
            px = (1 - t) ** 2 * base[0] + 2 * (1 - t) * t * cx + t * t * ex
            py = (1 - t) ** 2 * base[1] + 2 * (1 - t) * t * cy + t * t * ey
            tx = 2 * (1 - t) * (cx - base[0]) + 2 * t * (ex - cx)
            ty = 2 * (1 - t) * (cy - base[1]) + 2 * t * (ey - cy)
            deg = math.degrees(math.atan2(ty, tx))
            s = 10.5 * (1 - t * 0.6)
            for side in (-1, 1):
                a = math.radians(deg + side * 62)
                qx, qy = px + math.cos(a) * s * 0.8, py + math.sin(a) * s * 0.8
                b += (f'<ellipse cx="{qx:.1f}" cy="{qy:.1f}" rx="{s:.1f}" ry="{s * 0.36:.1f}" fill="{col}" stroke="#2f5a30" '
                      f'stroke-width="1" transform="rotate({deg + side * 62:.0f} {qx:.1f} {qy:.1f})"/>')
        b += P(f"M{base[0]},{base[1]} Q{cx:.1f},{cy:.1f} {ex:.1f},{ey:.1f}", "none", sw=2, stroke="#3f6a3a")
    b += P("M62,108 Q70,96 90,100", "none", sw=2, stroke=RIM, op=0.4)
    return w, h, svg(w, h, b)


def floor_lamp():
    w, h = 150, 300
    d = lg("shade", [(0, "#f6d8a0", 1), (1, "#e2a560", 1)], 0, 0, 1, 0)
    b = ""
    # tripod
    b += P("M75,250 L44,292 L50,294 L75,262 L100,294 L106,292 Z", "#8a6a2a")
    b += L(75, 70, 75, 280, INK, 8)
    b += L(75, 70, 75, 280, "#c9a24a", 4.5)
    b += L(73, 72, 73, 278, "#f0d58a", 1.5, 0.9)
    for y in (150, 220):
        b += E(75, y, 7, 4, "#c9a24a", sw=2.5)
    # shade
    b += P("M40,26 L110,26 L136,92 L14,92 Z", "url(#shade)")
    b += P("M96,26 L110,26 L136,92 L112,92 Z", "#c97a40", sw=0, op=0.45)
    b += L(42, 30, 20, 88, "#fff3d0", 2.5, 0.8)
    b += R(36, 20, 78, 8, "#c46a5a", rx=3, sw=2.5)
    b += R(10, 90, 130, 7, "#c46a5a", rx=3, sw=2.5)
    # fringe
    for k in range(17):
        x = 14 + k * 7.6
        b += L(x, 97, x, 108 + (k % 2) * 3, "#a8443a", 2)
        b += C(x, 110 + (k % 2) * 3, 2, "#f0b85a", sw=0)
    return w, h, svg(w, h, b, d)


def armchair():
    w, h = 214, 206
    d = lg("vel", [(0, "#d27a6a", 1), (1, "#a8443a", 1)], 0, 0, 1, 0)
    b = ""
    # legs
    for x in (36, 176):
        b += P(f"M{x},{182} L{x + 6},{182} L{x + 4},{200} L{x + 2},{200} Z", "#5e3b26")
    # back
    b += P("M40,108 Q36,18 108,14 Q180,18 176,108 Z", "url(#vel)")
    b += P("M108,14 Q180,18 176,108 L150,108 Q156,40 108,30 Z", "#8a3530", sw=0, op=0.4)
    # tufting buttons
    for x, y in [(80, 50), (108, 44), (136, 50), (94, 76), (122, 76)]:
        b += C(x, y, 3, "#7a2e2a", sw=0)
        b += P(f"M{x - 8},{y - 6} L{x},{y} L{x + 8},{y - 6}", "none", sw=1.2, stroke="#7a2e2a", op=0.6)
    # seat
    b += P("M30,130 Q108,112 186,130 L186,160 Q108,170 30,160 Z", "#c45e50")
    # cushion
    b += P("M60,122 Q70,96 104,100 Q130,104 128,124 Q100,132 60,122 Z", "#2f6f73", sw=2.5)
    b += P("M70,116 Q84,104 108,108", "none", sw=2, stroke="#6fb0b0", op=0.8)
    # arms
    b += P("M10,108 Q8,84 32,84 Q52,84 52,108 L50,182 L14,182 Z", "url(#vel)")
    b += P("M164,108 Q164,84 184,84 Q208,84 206,108 L202,182 L166,182 Z", "url(#vel)")
    b += P("M184,84 Q208,84 206,108 L202,182 L186,182 Z", "#7a2e2a", sw=0, op=0.35)
    b += E(31, 100, 16, 10, "#d88a7a", sw=2.5)
    b += E(185, 100, 16, 10, "#c46a5a", sw=2.5)
    b += P("M14,112 Q16,150 18,176", "none", sw=3, stroke=RIM, op=0.45)
    # skirt
    b += P("M14,170 L202,170 L200,186 L16,186 Z", "#8a3530")
    for k in range(12):
        b += L(24 + k * 15.5, 172, 24 + k * 15.5, 184, "#6a2622", 1.5, 0.7)
    return w, h, svg(w, h, b, d)


def gramophone():
    w, h = 194, 270
    d = lg("horn", [(0, "#f6dc8e", 1), (0.5, "#c9a24a", 1), (1, "#8a6a2a", 1)], 0, 0, 1, 1)
    d += lg("mah", [(0, "#8a4a32", 1), (1, "#5a2c1c", 1)], 0, 0, 1, 0)
    b = ""
    # cabinet table
    b += R(30, 150, 132, 70, "url(#mah)")
    b += R(40, 160, 112, 50, "#4a2418", rx=2, sw=2)
    b += P("M48,166 L144,166 L144,204 L48,204 Z", "#6a3424", sw=0)
    for k in range(5):
        b += L(56 + k * 20, 170, 56 + k * 20, 200, "#3a1a10", 2, 0.6)
    for x in (36, 152):
        b += P(f"M{x},{220} L{x + 6},{220} L{x + 5},{262} L{x + 1},{262} Z", "#5a2c1c")
    b += R(26, 144, 140, 10, "#8a4a32", rx=2)
    b += L(28, 146, 164, 146, "#c07a5a", 2, 0.8)
    # turntable
    b += E(96, 140, 54, 8, "#3b2a20", sw=2.5)
    b += E(96, 138, 46, 6, "#2a2522", sw=0)
    b += E(96, 138, 12, 2, "#c46a5a", sw=0)
    # crank
    b += P("M162,170 L180,170 L180,188", "none", sw=8)
    b += P("M162,170 L180,170 L180,188", "none", sw=4, stroke="#c9a24a")
    b += R(175, 186, 10, 14, "#8a4a32", rx=3, sw=2.5)
    # tone arm & neck
    b += P("M130,134 Q136,112 120,104", "none", sw=6, stroke=INK)
    b += P("M130,134 Q136,112 120,104", "none", sw=3, stroke="#c9a24a")
    # horn: morning glory
    b += P("M118,108 Q104,96 92,76 Q60,40 14,22 Q30,4 70,8 Q120,14 150,56 Q160,74 128,104 Z", "url(#horn)")
    # horn petals seams
    for t in [(30, 14, 108, 104), (60, 8, 118, 104), (100, 14, 124, 104), (140, 46, 126, 104)]:
        b += P(f"M{t[0]},{t[1]} Q{(t[0] + t[2]) / 2 + 6},{(t[1] + t[3]) / 2 - 8} {t[2]},{t[3]}", "none", sw=1.5, stroke="#8a6a2a", op=0.7)
    b += P("M22,22 Q60,16 98,40", "none", sw=3, stroke="#fff6d8", op=0.75)
    b += E(82, 34, 58, 20, "#3b2a20", sw=0, op=0.0)
    return w, h, svg(w, h, b, d)


ALL = [travel_poster, cuckoo_clock, tool_rack, magpie_figure, ship_bottle, brass_bell, geranium, sun_bottles,
       radio, percolator, magnifier_lamp, fern, floor_lamp, armchair, gramophone]

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for fn in ALL:
        w, h, s = fn()
        p = os.path.join(OUT, fn.__name__ + ".svg")
        with open(p, "w") as f:
            f.write(s)
        print(fn.__name__, len(s), "bytes")
