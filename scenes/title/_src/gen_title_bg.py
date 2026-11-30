#!/usr/bin/env python3
"""Generates scenes/title/title_bg.svg (golden-hour exterior of The Magpie's Nest) and title_clouds.svg.
Original art for Patina. Run: python3 scenes/title/_src/gen_title_bg.py"""
import math, random, os
OUT = os.path.join(os.path.dirname(__file__), "..")
random.seed(7)
INK = "#3b2a20"
W, H = 1280, 720
o = []
def add(s): o.append(s)
def rect(x, y, w, h, fill, extra=""):
    add(f'<rect x="{x:.1f}" y="{y:.1f}" width="{w:.1f}" height="{h:.1f}" fill="{fill}" {extra}/>')
def path(d, fill, extra=""):
    add(f'<path d="{d}" fill="{fill}" {extra}/>')
def poly(pts, fill, extra=""):
    add('<polygon points="' + " ".join(f"{x:.1f},{y:.1f}" for x, y in pts) + f'" fill="{fill}" {extra}/>')
STROKE = f'stroke="{INK}" stroke-width="3" stroke-linejoin="round"'

add(f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">')
add('''<defs>
<linearGradient id="sky" x1="0" y1="0" x2="0" y2="1">
 <stop offset="0" stop-color="#3f4a72"/><stop offset="0.28" stop-color="#7d5f86"/>
 <stop offset="0.52" stop-color="#d98a7e"/><stop offset="0.72" stop-color="#f4b47a"/><stop offset="0.86" stop-color="#ffd99a"/>
</linearGradient>
<radialGradient id="sun" cx="0.5" cy="0.5" r="0.5">
 <stop offset="0" stop-color="#fff6d8" stop-opacity="1"/><stop offset="0.25" stop-color="#ffe2a0" stop-opacity="0.7"/>
 <stop offset="1" stop-color="#ffc77a" stop-opacity="0"/>
</radialGradient>
<linearGradient id="brick" x1="0" y1="0" x2="1" y2="0">
 <stop offset="0" stop-color="#d9784f"/><stop offset="0.12" stop-color="#b8634b"/><stop offset="1" stop-color="#8f4a3e"/>
</linearGradient>
<linearGradient id="glass" x1="0" y1="0" x2="0" y2="1">
 <stop offset="0" stop-color="#ffe7a8"/><stop offset="1" stop-color="#f09a52"/>
</linearGradient>
<linearGradient id="glass2" x1="0" y1="0" x2="0" y2="1">
 <stop offset="0" stop-color="#ffd98a"/><stop offset="1" stop-color="#d8783f"/>
</linearGradient>
<linearGradient id="road" x1="0" y1="0" x2="0" y2="1">
 <stop offset="0" stop-color="#7a5a50"/><stop offset="1" stop-color="#4e3832"/>
</linearGradient>
<linearGradient id="walk" x1="0" y1="0" x2="1" y2="0">
 <stop offset="0" stop-color="#f0c08a"/><stop offset="0.5" stop-color="#d9a476"/><stop offset="1" stop-color="#b98762"/>
</linearGradient>
<linearGradient id="river" x1="0" y1="0" x2="1" y2="0">
 <stop offset="0" stop-color="#ffe0a6"/><stop offset="0.6" stop-color="#e7a07e"/><stop offset="1" stop-color="#a77482"/>
</linearGradient>
<linearGradient id="teal" x1="0" y1="0" x2="0" y2="1">
 <stop offset="0" stop-color="#2f6f73"/><stop offset="1" stop-color="#21504f"/>
</linearGradient>
</defs>''')
rect(0, 0, W, H, "url(#sky)")
# sun
add('<circle cx="330" cy="470" r="430" fill="url(#sun)"/>')
add('<circle cx="330" cy="462" r="44" fill="#fff4d2"/>')
SKY_END = len(o)
# far hills
path("M0 470 C120 430 220 445 330 452 C460 460 520 420 640 425 C760 430 840 470 980 455 C1100 442 1200 440 1280 450 L1280 560 L0 560 Z", "#a27896", 'opacity="0.85"')
path("M0 500 C90 480 180 488 280 492 C400 497 470 470 600 478 C720 486 800 500 920 494 L1280 488 L1280 570 L0 570 Z", "#8a6582")
# distant town silhouettes
tx = 0
town = []
while tx < 640:
    w = random.randint(26, 58); h = random.randint(22, 70)
    town.append((tx, w, h)); tx += w + random.randint(-4, 6)
for x, w, h in town:
    y = 512 - h
    rect(x, y, w, h + 30, "#71557a")
    if random.random() < 0.5:
        poly([(x - 3, y), (x + w / 2, y - random.randint(10, 22)), (x + w + 3, y)], "#71557a")
    for k in range(random.randint(0, 3)):
        add(f'<rect x="{x + 6 + random.random() * (w - 14):.1f}" y="{y + 8 + random.random() * max(4, h - 16):.1f}" width="4" height="6" fill="#ffd98a" opacity="0.85"/>')
# steeple + water tower
poly([(452, 512), (452, 432), (466, 400), (480, 432), (480, 512)], "#6a4f73")
rect(463, 380, 6, 22, "#6a4f73")
rect(150, 446, 52, 30, "#6a4f73"); poly([(146, 446), (176, 426), (206, 446)], "#6a4f73")
for lx in (156, 194): rect(lx, 476, 4, 40, "#6a4f73")
# river with glints
path("M0 528 C200 522 420 530 640 524 L640 548 C420 556 200 548 0 552 Z", "url(#river)")
for i in range(26):
    x = random.uniform(10, 620); y = random.uniform(530, 548)
    add(f'<rect x="{x:.1f}" y="{y:.1f}" width="{random.uniform(8, 30):.1f}" height="1.6" fill="#fff4d2" opacity="{random.uniform(0.4, 0.9):.2f}"/>')
# near bank/grass
path("M0 548 C180 542 380 552 640 546 L640 610 L0 610 Z", "#7c6a4a")
path("M0 560 C160 556 360 566 600 560 L600 610 L0 610 Z", "#6f6a46")
# trees (round, cosy)
def tree(cx, base, r, col, dark):
    rect(cx - 6, base - r * 0.9, 12, r * 0.9, "#5a3e2e")
    for dx, dy, rr in ((-r * 0.5, -r * 1.1, r * 0.7), (r * 0.45, -r * 1.15, r * 0.72), (0, -r * 1.6, r * 0.78)):
        add(f'<circle cx="{cx + dx:.1f}" cy="{base + dy:.1f}" r="{rr:.1f}" fill="{dark}"/>')
    for dx, dy, rr in ((-r * 0.55, -r * 1.2, r * 0.5), (r * 0.25, -r * 1.75, r * 0.5)):
        add(f'<circle cx="{cx + dx - 6:.1f}" cy="{base + dy - 4:.1f}" r="{rr:.1f}" fill="{col}" opacity="0.9"/>')
tree(1250, 600, 70, "#8c8a50", "#5e5f3e")
tree(590, 600, 48, "#9a9455", "#66663f")
# ---------------- the building ----------------
BX0, BX1, BY0, BY1 = 640, 1215, 250, 606
# side wall (shadow side) hint
poly([(BX1, BY0 + 8), (BX1 + 22, BY0 + 20), (BX1 + 22, BY1), (BX1, BY1)], "#6e3a33", STROKE)
# parapet & pediment
path(f"M{BX0 - 8} {BY0} L{BX0 - 8} 228 L860 228 L860 214 C880 176 1000 176 1020 214 L1020 228 L{BX1 + 8} 228 L{BX1 + 8} {BY0} Z", "#e9d6b0", STROKE)
add('<circle cx="940" cy="214" r="24" fill="#2f6f73" stroke="#3b2a20" stroke-width="3"/>')
# magpie emblem in medallion
path("M926 220 C930 206 944 202 952 208 L960 204 L956 212 C958 222 948 228 938 226 L926 232 Z", "#24303f")
path("M934 220 C938 214 946 214 950 218 C946 222 940 224 934 220 Z", "#f4ead7")
add('<circle cx="952" cy="210" r="1.6" fill="#f4ead7"/>')
# facade
rect(BX0, BY0, BX1 - BX0, BY1 - BY0, "url(#brick)", STROKE)
for i, y in enumerate(range(BY0 + 64, BY1 - 8, 15)):
    off = 0 if i % 2 == 0 else 13
    add(f'<line x1="{BX0 + 4}" y1="{y}" x2="{BX1 - 4}" y2="{y}" stroke="#8e4537" stroke-opacity="0.35" stroke-width="1.5" stroke-dasharray="24 3" stroke-dashoffset="{off}"/>')
# rim light on the sun side
rect(BX0 + 2, BY0 + 2, 9, BY1 - BY0 - 4, "#ffc78a", 'opacity="0.75"')
# cornice
rect(BX0 - 10, BY0 - 4, BX1 - BX0 + 20, 22, "#efe0c0", STROKE)
for x in range(BX0, BX1 + 1, 18):
    rect(x, BY0 + 18, 9, 8, "#d9c49e", 'stroke="#3b2a20" stroke-width="1.5"')
rect(BX0 - 10, BY0 + 26, BX1 - BX0 + 20, 6, "#000", 'opacity="0.18"')
# sign board (lettering is drawn by the title scene)
rect(690, 278, 470, 60, "#c9a24a", STROKE + ' rx="6"')
rect(698, 284, 454, 48, "url(#teal)", 'rx="4"')
rect(702, 288, 446, 4, "#ffffff", 'opacity="0.12"')
for x in (700, 1150):
    add(f'<circle cx="{x}" cy="308" r="3" fill="#ecd07e"/>')
# upper windows (arched)
for i in range(6):
    x = 676 + i * 88; y = 364; w = 54; h = 78
    path(f"M{x - 6} {y + h + 6} L{x - 6} {y + 14} C{x - 6} {y - 18} {x + w + 6} {y - 18} {x + w + 6} {y + 14} L{x + w + 6} {y + h + 6} Z", "#efe0c0", STROKE)
    path(f"M{x} {y + h} L{x} {y + 16} C{x} {y - 8} {x + w} {y - 8} {x + w} {y + 16} L{x + w} {y + h} Z", "url(#glass2)", f'stroke="{INK}" stroke-width="2"')
    add(f'<line x1="{x + w / 2}" y1="{y - 4}" x2="{x + w / 2}" y2="{y + h}" stroke="{INK}" stroke-width="3"/>')
    add(f'<line x1="{x}" y1="{y + 40}" x2="{x + w}" y2="{y + 40}" stroke="{INK}" stroke-width="3"/>')
    if i in (1, 4):  # a lamp in the window
        poly([(x + 10, y + 34), (x + 24, y + 22), (x + 34, y + 22), (x + 44, y + 34)], "#7a3f33")
        rect(x + 25, y + 34, 4, 26, "#5a3a2e")
    if i == 2:  # someone's cat on the sill
        path(f"M{x + 8} {y + h} C{x + 8} {y + h - 18} {x + 26} {y + h - 22} {x + 28} {y + h - 12} L{x + 32} {y + h - 22} L{x + 34} {y + h - 10} C{x + 40} {y + h - 6} {x + 44} {y + h} {x + 44} {y + h} Z", "#3d2c2a")
    rect(x - 10, y + h + 6, w + 20, 7, "#e2cfa8", STROKE)
# string of festoon bulbs between cornice and awnings
pts = []
for k in range(41):
    t = k / 40
    x = BX0 + 14 + (BX1 - BX0 - 28) * t
    y = 462 + 10 * abs(math.sin(t * math.pi * 4))
    pts.append((x, y))
add('<polyline points="' + " ".join(f"{x:.1f},{y:.1f}" for x, y in pts) + f'" fill="none" stroke="{INK}" stroke-width="1.5"/>')
# ground floor: shop windows
def shopwin(x0, x1):
    y0, y1 = 492, 590
    rect(x0 - 8, y0 - 8, x1 - x0 + 16, y1 - y0 + 16, "#5e3b26", STROKE)
    rect(x0, y0, x1 - x0, y1 - y0, "url(#glass)")
    rect(x0, y0, x1 - x0, 18, "#ffffff", 'opacity="0.18"')
    n = 2
    for k in range(1, n):
        xx = x0 + (x1 - x0) * k / n
        add(f'<line x1="{xx:.1f}" y1="{y0}" x2="{xx:.1f}" y2="{y1}" stroke="#5e3b26" stroke-width="5"/>')
    rect(x0 - 10, y1 + 2, x1 - x0 + 20, 12, "#8a5a3b", STROKE)
shopwin(668, 852)
shopwin(988, 1186)
# window displays (warm silhouettes)
D = "#7a4436"
# left window: armchair, floor lamp, vase
path("M690 588 L690 552 C690 536 712 534 716 548 L740 548 C744 534 766 536 766 552 L766 588 Z", D)
rect(694, 574, 6, 14, D); rect(756, 574, 6, 14, D)
poly([(788, 520), (812, 520), (818, 534), (782, 534)], D); rect(798, 534, 4, 54, D); rect(790, 584, 20, 4, D)
path("M832 588 C822 572 826 556 834 552 L834 544 L842 544 L842 552 C850 556 852 572 842 588 Z", D)
# right window: grandfather clock, gramophone, stacked books
path("M1010 588 L1010 512 C1010 498 1040 498 1040 512 L1040 588 Z", D)
add('<circle cx="1025" cy="522" r="9" fill="#ffd98a" opacity="0.9"/>')
rect(1060, 560, 40, 28, D)
path("M1078 560 L1084 540 C1094 520 1126 516 1132 530 C1118 532 1100 540 1090 560 Z", D)
for k in range(4):
    rect(1140 + (k % 2) * 4, 576 - k * 9, 34, 8, D)
# door (double, teal) with fanlight
rect(872, 470, 96, 136, "#5e3b26", STROKE)
path("M878 480 C890 452 950 452 962 480 Z", "url(#glass)", f'stroke="{INK}" stroke-width="2"')
for a in range(5):
    ang = math.pi * (0.15 + 0.7 * a / 4)
    add(f'<line x1="920" y1="480" x2="{920 - math.cos(ang) * 40:.1f}" y2="{480 - math.sin(ang) * 26:.1f}" stroke="{INK}" stroke-width="1.5"/>')
rect(878, 484, 41, 120, "url(#teal)", f'stroke="{INK}" stroke-width="2"')
rect(921, 484, 41, 120, "url(#teal)", f'stroke="{INK}" stroke-width="2"')
for dx in (884, 927):
    rect(dx, 492, 29, 56, "url(#glass)", f'stroke="{INK}" stroke-width="1.5"')
    rect(dx, 556, 29, 40, "#2a5f62", f'stroke="{INK}" stroke-width="1.5"')
add('<circle cx="914" cy="560" r="3" fill="#ecd07e"/><circle cx="926" cy="560" r="3" fill="#ecd07e"/>')
# awnings (scalloped, striped)
def awning(x0, x1, y0=448, y1=486):
    n = int((x1 - x0) / 22)
    sw = (x1 - x0) / n
    poly([(x0 - 6, y0), (x1 + 6, y0), (x1 + 14, y1), (x0 - 14, y1)], "#f1e3c2", STROKE)
    for k in range(n):
        if k % 2 == 0:
            a = x0 - 6 + (x1 - x0 + 12) * k / n
            b = x0 - 6 + (x1 - x0 + 12) * (k + 1) / n
            c = x0 - 14 + (x1 - x0 + 28) * (k + 1) / n
            d = x0 - 14 + (x1 - x0 + 28) * k / n
            poly([(a, y0), (b, y0), (c, y1), (d, y1)], "#2f6f73")
    d = f"M{x0 - 14} {y1}"
    for k in range(n):
        xa = x0 - 14 + (x1 - x0 + 28) * k / n
        xb = x0 - 14 + (x1 - x0 + 28) * (k + 1) / n
        col = "#2f6f73" if k % 2 == 0 else "#f1e3c2"
        add(f'<path d="M{xa:.1f} {y1} Q{(xa + xb) / 2:.1f} {y1 + 16} {xb:.1f} {y1} Z" fill="{col}" stroke="{INK}" stroke-width="2"/>')
    rect(x0 - 14, y1 - 6, x1 - x0 + 28, 6, "#000", 'opacity="0.12"')
    add(f'<line x1="{x0 - 6}" y1="{y0}" x2="{x1 + 6}" y2="{y0}" stroke="{INK}" stroke-width="4"/>')
awning(668, 852)
awning(988, 1186)
# festoon bulbs (drawn after awnings so they glow on top)
for x, y in pts[::3]:
    add(f'<circle cx="{x:.1f}" cy="{y + 4:.1f}" r="3.6" fill="#fff0b8" stroke="{INK}" stroke-width="1"/>')
# hanging blade sign with teapot icon
rect(1196, 372, 46, 5, INK)
add(f'<line x1="1206" y1="377" x2="1206" y2="392" stroke="{INK}" stroke-width="2"/><line x1="1236" y1="377" x2="1236" y2="392" stroke="{INK}" stroke-width="2"/>')
rect(1192, 392, 58, 70, "#f4ead7", STROKE + ' rx="6"')
path("M1206 440 C1204 420 1214 414 1221 414 C1230 414 1238 420 1236 440 Z", "#c46a5a", f'stroke="{INK}" stroke-width="2"')
path("M1236 426 C1246 422 1246 434 1238 436", "none", f'stroke="{INK}" stroke-width="2.5"')
path("M1206 428 L1196 420", "none", f'stroke="{INK}" stroke-width="3"')
rect(1216, 409, 10, 5, "#c46a5a", f'stroke="{INK}" stroke-width="1.5"')
# sidewalk & road
rect(0, 604, W, 44, "url(#walk)")
for x in range(-20, W, 96):
    add(f'<line x1="{x}" y1="604" x2="{x - 14}" y2="648" stroke="#a37a58" stroke-width="1.5" opacity="0.6"/>')
rect(0, 646, W, 8, "#8d6a55")
rect(0, 654, W, 66, "url(#road)")
for x in range(30, W, 140):
    rect(x, 688, 70, 5, "#e8c07a", 'opacity="0.55"')
# long golden-hour shadows cast to the right
poly([(640, 606), (1215, 606), (1280, 640), (700, 650)], "#3b2a20", 'opacity="0.18"')
# sandwich board + planters
poly([(800, 604), (812, 556), (842, 556), (854, 604)], "#5e3b26", STROKE)
rect(814, 562, 26, 30, "#2e3a36")
for k in range(3):
    add(f'<path d="M818 {570 + k * 8} q5 -4 9 0 t9 0" stroke="#f4ead7" stroke-width="1.6" fill="none"/>')
for px in (860, 970):
    poly([(px - 4, 604), (px + 26, 604), (px + 22, 580), (px, 580)], "#c46a5a", STROKE)
    for dx, dy, r in ((4, 572, 10), (16, 566, 12), (24, 574, 9)):
        add(f'<circle cx="{px + dx}" cy="{dy}" r="{r}" fill="#6f8a5a" stroke="{INK}" stroke-width="2"/>')
    add(f'<circle cx="{px + 10}" cy="564" r="3" fill="#ffd0d8"/><circle cx="{px + 20}" cy="572" r="3" fill="#ffe08a"/>')
# street lamp
rect(586, 470, 8, 136, "#24303f")
rect(578, 598, 24, 8, "#24303f")
path("M572 470 L608 470 L600 446 L580 446 Z", "#24303f")
rect(582, 448, 16, 20, "#fff0b8")
path("M576 446 L604 446 L590 432 Z", "#24303f")
# bench on the left
rect(470, 576, 92, 8, "#8a5a3b", STROKE)
rect(470, 560, 92, 8, "#8a5a3b", STROKE)
for bx in (478, 548):
    rect(bx, 584, 6, 20, "#24303f")
add("</svg>")

open(os.path.join(OUT, "title_sky.svg"), "w").write("\n".join(o[:SKY_END] + ["</svg>"]))
open(os.path.join(OUT, "title_fg.svg"), "w").write("\n".join(o[:2] + o[SKY_END:]))

# --------- drifting cloud strip (tileable horizontally, 1600 wide) ----------
c = ['<svg xmlns="http://www.w3.org/2000/svg" width="1600" height="420" viewBox="0 0 1600 420">']
random.seed(11)
for cx, cy, sc in ((180, 150, 1.2), (620, 80, 0.9), (1000, 190, 1.4), (1380, 110, 1.0), (1560, 230, 0.8), (380, 280, 0.7)):
    puffs = []
    for k in range(7):
        puffs.append((cx + (k - 3) * 38 * sc + random.uniform(-10, 10), cy + random.uniform(-14, 8) * sc - (abs(3 - k) < 2) * 14 * sc, random.uniform(26, 44) * sc))
    for x, y, r in puffs:
        c.append(f'<ellipse cx="{x:.1f}" cy="{y + 8:.1f}" rx="{r * 1.5:.1f}" ry="{r * 0.75:.1f}" fill="#c9787e" opacity="0.55"/>')
    for x, y, r in puffs:
        c.append(f'<ellipse cx="{x:.1f}" cy="{y:.1f}" rx="{r * 1.4:.1f}" ry="{r * 0.66:.1f}" fill="#f7c39a" opacity="0.7"/>')
    for x, y, r in puffs[2:5]:
        c.append(f'<ellipse cx="{x - 8:.1f}" cy="{y - 6:.1f}" rx="{r * 0.9:.1f}" ry="{r * 0.35:.1f}" fill="#ffe6be" opacity="0.6"/>')
c.append("</svg>")
open(os.path.join(OUT, "title_clouds.svg"), "w").write("\n".join(c))
print("ok", os.path.getsize(os.path.join(OUT, "title_fg.svg")))
