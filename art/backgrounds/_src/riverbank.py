"""Rework step 21: the riverbank below the falls, where the Larkspur Pottery Works stood
(art/backgrounds/riverbank.svg).

Hand-authored shapes, written out by this little script so the repetitive bits (stones, shards, windows, reeds)
stay tidy. ThorVG-safe: paths, rects, circles, ellipses, linear gradients and opacity only (no text, patterns,
filters or masks).

The scene: a soft autumn morning. On the left the falls come over a rock ledge between wooded banks into a pool
of spray; the river runs low and brown across the middle of the picture. On the right, the works' ruin: a long
stone wall standing two storeys high with a row of empty arched windows (the painting room's), a broken gable
and a stub of chimney, ivy over its end; a flight of stone steps runs down from its foot into the water. In the
foreground, the grey silt bank, scattered with shards (cream, brown, the works' soft green), a bucket and a
trowel. The lower third is darker and calmer for the dialogue box; everything that matters sits between y 90
and y 630 (a 1560-wide screen crops ~80 px top and bottom).

Round 2: the painting room is the ground floor (six low windows on the river side, a door at the left end, a
tide-mark across the sills: the flood came in through them); the upper row is the works' offices, all dark. The
"lit" picture (riverbank_lit.svg, the venue and the scenes from the charger trail's third stage) lights the third
window from the door and lays a pale wash on the bank and the steps below it.

Run: python3 art/backgrounds/_src/riverbank.py && python3 art/backgrounds/_src/riverbank.py lit
"""
import os
import random
import sys

LIT = len(sys.argv) > 1 and sys.argv[1] == "lit"
OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "riverbank_lit.svg" if LIT else "riverbank.svg"))
INK = "#3b2a20"
R = random.Random(21)
parts = []


def a(s):
    parts.append(s)


def rect(x, y, w, h, fill, stroke=None, sw=0, rx=0, op=None):
    s = '<rect x="%g" y="%g" width="%g" height="%g" fill="%s"' % (x, y, w, h, fill)
    if rx:
        s += ' rx="%g"' % rx
    if stroke:
        s += ' stroke="%s" stroke-width="%g"' % (stroke, sw)
    if op is not None:
        s += ' opacity="%g"' % op
    a(s + "/>")


def path(d, fill="none", stroke=None, sw=0, op=None):
    s = '<path d="%s" fill="%s"' % (d, fill)
    if stroke:
        s += ' stroke="%s" stroke-width="%g"' % (stroke, sw)
    if op is not None:
        s += ' opacity="%g"' % op
    a(s + "/>")


def ell(cx, cy, rx, ry, fill, stroke=None, sw=0, op=None):
    s = '<ellipse cx="%g" cy="%g" rx="%g" ry="%g" fill="%s"' % (cx, cy, rx, ry, fill)
    if stroke:
        s += ' stroke="%s" stroke-width="%g"' % (stroke, sw)
    if op is not None:
        s += ' opacity="%g"' % op
    a(s + "/>")


def poly(pts, fill, stroke=None, sw=0, op=None):
    d = "M" + " L".join("%g %g" % p for p in pts) + " Z"
    path(d, fill, stroke, sw, op)


a('<svg xmlns="http://www.w3.org/2000/svg" width="1280" height="720" viewBox="0 0 1280 720" stroke-linejoin="round" stroke-linecap="round">')
a('<!-- rw21: the riverbank below the falls, the Larkspur Pottery Works ruin (art/backgrounds/_src/riverbank.py) -->')
a('<defs>')
a('<linearGradient id="sky" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#c9dbe0"/><stop offset="1" stop-color="#f1e6cc"/></linearGradient>')
a('<linearGradient id="river" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#8a9a86"/><stop offset="1" stop-color="#5f6b56"/></linearGradient>')
a('<linearGradient id="silt" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#b3a68c"/><stop offset="1" stop-color="#6c604c"/></linearGradient>')
a('<linearGradient id="stone" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#b7a68a"/><stop offset="1" stop-color="#8e7c62"/></linearGradient>')
a('<linearGradient id="falls" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#e8eef0"/><stop offset="1" stop-color="#c3d3d6"/></linearGradient>')
a('<linearGradient id="dark" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#2a2118" stop-opacity="0"/><stop offset="1" stop-color="#2a2118" stop-opacity="0.45"/></linearGradient>')
a('</defs>')

# sky
rect(0, 0, 1280, 420, "url(#sky)")
# far hills
path("M0 250 C120 200 220 215 330 190 C450 165 560 205 680 185 C800 165 900 190 1010 170 C1120 150 1200 175 1280 160 L1280 330 L0 330 Z", "#a7b59a", op=0.8)
path("M0 280 C140 240 260 260 380 235 C520 210 640 250 760 232 C900 212 1020 240 1280 214 L1280 340 L0 340 Z", "#8fa27f")
# woods each side of the falls
for i in range(26):
    x = R.uniform(-20, 520)
    y = R.uniform(205, 275)
    r = R.uniform(26, 48)
    ell(x, y, r, r * 0.9, R.choice(["#6f8a5c", "#7c9564", "#5f7a50", "#a07a3e", "#b48a46"]), op=0.95)
# the rock ledge and the falls
poly([(150, 262), (420, 250), (440, 300), (400, 330), (180, 336), (130, 300)], "#7c7466", INK, 2)
path("M190 262 C200 300 196 340 204 392 L372 392 C380 340 384 300 396 254 Z", "url(#falls)", INK, 2)
for k in range(9):
    x = 206 + k * 20
    path("M%g 262 C%g 300 %g 340 %g 390" % (x, x + 3, x - 2, x + 2), stroke="#ffffff", sw=3, op=0.7)
# the spray
for k in range(14):
    ell(R.uniform(180, 400), R.uniform(380, 404), R.uniform(18, 34), R.uniform(9, 15), "#f4f6f4", op=0.75)

# the river, low and brown-green
path("M0 380 C200 372 420 398 640 390 C860 382 1060 400 1280 392 L1280 520 C1060 512 860 530 640 522 C420 514 200 530 0 522 Z", "url(#river)")
for k in range(18):
    x = R.uniform(20, 1240)
    y = R.uniform(400, 510)
    w = R.uniform(30, 90)
    path("M%g %g C%g %g %g %g %g %g" % (x, y, x + w * 0.3, y - 4, x + w * 0.7, y + 4, x + w, y), stroke="#d9dfd2", sw=2, op=0.5)

# the works' ruin on the right: a long stone wall with arched windows
WX, WY, WW, WH = 600, 118, 620, 290
poly([(WX, WY + 40), (WX + 70, WY + 4), (WX + 160, WY + 22), (WX + 250, WY), (WX + 330, WY + 18),
      (WX + 430, WY + 2), (WX + 520, WY + 26), (WX + WW, WY + 14), (WX + WW, WY + WH), (WX, WY + WH)], "url(#stone)", INK, 2.5)
# coursing
for row in range(1, 11):
    y = WY + 30 + row * 24
    if y > WY + WH - 6:
        break
    path("M%g %g L%g %g" % (WX + 4, y, WX + WW - 4, y), stroke=INK, sw=1, op=0.18)
    off = 0 if row % 2 else 22
    for x in range(int(WX + 20 + off), WX + WW - 10, 44):
        path("M%g %g L%g %g" % (x, y, x, y + 24), stroke=INK, sw=1, op=0.12)
# the upper floor's windows (the works' offices): empty, dark
for i in range(6):
    x = WX + 40 + i * 96
    y = WY + 70
    w, h = 56, 84
    path("M%g %g L%g %g A%g %g 0 0 1 %g %g L%g %g Z" % (x, y + h, x, y + w / 2, w / 2, w / 2, x + w, y + w / 2, x + w, y + h), "#3c4a44", INK, 2.2)
    rect(x - 6, y + h, w + 12, 9, "#cbbb9c", INK, 1.6)
# the ground floor: the painting room (a door at the left end, six low windows down the river side, a tide-mark
# across every sill where the flood came in through them)
rect(WX + 22, WY + 214, 44, 76, "#2f3a35", INK, 2)
path("M%g %g A22 22 0 0 1 %g %g" % (WX + 22, WY + 214, WX + 66, WY + 214), "#2f3a35", INK, 2)
for i in range(6):
    x = WX + 96 + i * 84
    lit = LIT and i == 2
    rect(x, WY + 220, 52, 58, "#f3d79a" if lit else "#2f3a35", INK, 2)
    if lit:
        path("M%g %g L%g %g" % (x + 8, WY + 270, x + 40, WY + 230), stroke="#ffffff", sw=3, op=0.55)
    else:
        poly([(x, WY + 278), (x + 14, WY + 262), (x + 34, WY + 270), (x + 52, WY + 258), (x + 52, WY + 278)], "#8e7c62", INK, 1.2)
    rect(x - 5, WY + 278, 62, 7, "#cbbb9c", INK, 1.4)
# the tide-mark, a brown line across the wall just over the sills
path("M%g %g L%g %g" % (WX + 4, WY + 244, WX + WW - 4, WY + 246), stroke="#5a4630", sw=3, op=0.45)
# chimney stub and broken gable
rect(WX + 470, WY - 66, 44, 72, "#9a6a4e", INK, 2.2)
rect(WX + 466, WY - 72, 52, 10, "#86593f", INK, 2)
# ivy over the wall's end
for k in range(40):
    ell(WX + WW - R.uniform(0, 90), WY + R.uniform(10, 260), R.uniform(8, 16), R.uniform(6, 12), R.choice(["#4f6e40", "#5f7d4c", "#6f8c55"]), op=0.95)
# the plaque by the door (a small bronze rectangle)
rect(WX + 26, WY + 182, 36, 22, "#a07a3e", INK, 1.6, rx=3)
rect(WX + 31, WY + 187, 26, 3, "#6e4f28")
rect(WX + 31, WY + 194, 18, 3, "#6e4f28")

# the stone steps down from the wall's foot into the river
for k in range(7):
    y = WY + WH + k * 16
    x0 = WX + 250 - k * 10
    w = 120 + k * 20
    rect(x0, y, w, 16, "#a8977b" if k % 2 else "#9c8b70", INK, 1.6)
if LIT:
    # the third window's light down the steps and onto the bank below it
    path("M%g %g L%g %g L%g %g L%g %g Z" % (WX + 258, WY + 286, WX + 322, WY + 286, WX + 372, WY + WH + 112, WX + 208, WY + WH + 112), "#f7e2a8", op=0.42)
# the bank's lip under the wall
path("M560 408 C700 400 900 410 1280 404 L1280 432 C1000 440 760 430 560 436 Z", "#8b7d64", op=0.9)

# the foreground silt bank
path("M0 500 C180 476 420 494 640 486 C860 478 1060 498 1280 482 L1280 720 L0 720 Z", "url(#silt)")
# ripples of silt
for k in range(16):
    x = R.uniform(-40, 1240)
    y = R.uniform(520, 690)
    w = R.uniform(80, 200)
    path("M%g %g C%g %g %g %g %g %g" % (x, y, x + w * 0.3, y - 6, x + w * 0.7, y + 6, x + w, y), stroke="#5a4f3e", sw=2, op=0.35)
# stones
for k in range(30):
    x = R.uniform(0, 1280)
    y = R.uniform(510, 700)
    r = R.uniform(6, 18)
    ell(x, y, r, r * 0.62, R.choice(["#8e8576", "#7a7264", "#9d9483"]), INK, 1.2)
# shards: cream, brown, the works' soft green, with a violet or two
SH = ["#efe6cf", "#b07a4a", "#9bbf9a", "#86ad88", "#efe6cf", "#d9c7a0"]
for k in range(60):
    x = R.uniform(10, 1270)
    y = R.uniform(505, 700)
    s = R.uniform(5, 13)
    pts = [(x, y), (x + s, y - s * 0.4), (x + s * 1.3, y + s * 0.3), (x + s * 0.4, y + s * 0.6)]
    poly(pts, R.choice(SH), INK, 1.1)
    if R.random() < 0.1:
        ell(x + s * 0.6, y + s * 0.1, 2.2, 2.2, "#7a5a9a")
# a bucket and a trowel on the bank (left foreground)
poly([(96, 560), (156, 560), (148, 624), (104, 624)], "#7a8a8c", INK, 2.2)
ell(126, 560, 30, 8, "#5d6b6d", INK, 2)
path("M98 560 C104 528 148 528 154 560", stroke=INK, sw=2)
for k in range(5):
    poly([(110 + k * 7, 556), (116 + k * 7, 552), (120 + k * 7, 557)], R.choice(SH), INK, 1)
path("M180 612 L232 590", stroke="#6a4229", sw=6)
poly([(228, 586), (262, 574), (270, 584), (238, 598)], "#9aa4a8", INK, 1.8)
# reeds at the water's edge
for k in range(26):
    x = R.uniform(0, 560) if k < 14 else R.uniform(980, 1280)
    y = R.uniform(490, 512)
    h = R.uniform(30, 64)
    path("M%g %g C%g %g %g %g %g %g" % (x, y, x + 2, y - h * 0.5, x + R.uniform(-8, 8), y - h * 0.8, x + R.uniform(-10, 10), y - h), stroke="#6a7a48", sw=2.4)

# the dialogue-box third: a little darker and calmer
rect(0, 480, 1280, 240, "url(#dark)")
a('</svg>')

with open(OUT, "w") as f:
    f.write("\n".join(parts) + "\n")
print("wrote", OUT)
