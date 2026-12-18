"""Rework step 19: the Larkspur Falls Historical Society's reading room (art/backgrounds/society_room.svg).

Hand-authored shapes, written out by this little script so the repetitive bits (archive boxes, window panes,
floorboards) stay tidy. ThorVG-safe: paths, rects, circles, ellipses, linear and radial gradients and
opacity only (no text, patterns, filters or masks).

The room: the old Number Two schoolhouse on the hill road, one big classroom with tall sash windows on the
right (afternoon sun), the school blackboard still on the back wall (wiped, a ghost of chalk), the bell rope
in the corner, steel-and-oak shelving of grey archive boxes on the left, a framed photograph of the pottery
works' waterwheel, a long oak reading table with a green-shaded lamp, an open ledger, a box of index cards
and white gloves, and the Society's glass case on legs in the right foreground. The lower third is darker
and calmer for the dialogue box; everything that matters sits between y 90 and y 630 (a 1560-wide screen
crops ~80 px top and bottom).

Run: python3 art/backgrounds/_src/society_room.py
"""
import os
import random

OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "society_room.svg"))
INK = "#3b2a20"
R = random.Random(19)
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


def circle(cx, cy, r, fill, stroke=None, sw=0, op=None):
    s = '<circle cx="%g" cy="%g" r="%g" fill="%s"' % (cx, cy, r, fill)
    if stroke:
        s += ' stroke="%s" stroke-width="%g"' % (stroke, sw)
    if op is not None:
        s += ' opacity="%g"' % op
    a(s + "/>")


def ellipse(cx, cy, rx, ry, fill, stroke=None, sw=0, op=None):
    s = '<ellipse cx="%g" cy="%g" rx="%g" ry="%g" fill="%s"' % (cx, cy, rx, ry, fill)
    if stroke:
        s += ' stroke="%s" stroke-width="%g"' % (stroke, sw)
    if op is not None:
        s += ' opacity="%g"' % op
    a(s + "/>")


a('<svg xmlns="http://www.w3.org/2000/svg" width="1280" height="720" viewBox="0 0 1280 720" stroke-linejoin="round" stroke-linecap="round">')
a('<!-- rw19: the Historical Society reading room, the old Number Two schoolhouse (art/backgrounds/_src/society_room.py) -->')
a('<defs>')
a('<linearGradient id="wall" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#e9dcc0"/><stop offset="1" stop-color="#dcc9a4"/></linearGradient>')
a('<linearGradient id="bead" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#9fae94"/><stop offset="1" stop-color="#7f8f78"/></linearGradient>')
a('<linearGradient id="floor" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#b48a5e"/><stop offset="1" stop-color="#6e4a30"/></linearGradient>')
a('<linearGradient id="glass" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff6dc"/><stop offset="1" stop-color="#f6dca6"/></linearGradient>')
a('<linearGradient id="beam" x1="1" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff0c4" stop-opacity="0.42"/><stop offset="1" stop-color="#fff0c4" stop-opacity="0"/></linearGradient>')
a('<linearGradient id="oak" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#a86f43"/><stop offset="1" stop-color="#7c4d2e"/></linearGradient>')
a('<linearGradient id="oakfront" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#7a4a2c"/><stop offset="1" stop-color="#5a3520"/></linearGradient>')
a('<linearGradient id="board" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#46524c"/><stop offset="1" stop-color="#323c38"/></linearGradient>')
a('<linearGradient id="box" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#b7b3a6"/><stop offset="1" stop-color="#9a968a"/></linearGradient>')
a('<linearGradient id="case" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#eaf4f2" stop-opacity="0.42"/><stop offset="1" stop-color="#cfe2e0" stop-opacity="0.18"/></linearGradient>')
a('<linearGradient id="sepia" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#d9c39a"/><stop offset="1" stop-color="#a88a5e"/></linearGradient>')
a('<radialGradient id="lamp" cx="0.5" cy="0.5" r="0.5"><stop offset="0" stop-color="#ffe7a8" stop-opacity="0.75"/><stop offset="1" stop-color="#ffe7a8" stop-opacity="0"/></radialGradient>')
a('<radialGradient id="vig" cx="0.55" cy="0.42" r="0.78"><stop offset="0.58" stop-color="#2a1a12" stop-opacity="0"/><stop offset="1" stop-color="#2a1a12" stop-opacity="0.5"/></radialGradient>')
a('<linearGradient id="low" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#2a1a12" stop-opacity="0"/><stop offset="1" stop-color="#2a1a12" stop-opacity="0.45"/></linearGradient>')
a('</defs>')

# ---- walls: cream plaster over a sage beadboard wainscot, a picture rail
rect(0, 0, 1280, 720, "url(#wall)")
rect(0, 0, 1280, 26, "#c9b48c")
rect(0, 92, 1280, 8, "#b49a70")
rect(0, 372, 1280, 150, "url(#bead)")
for x in range(0, 1280, 22):
    path("M%d 376V520" % x, stroke="#6e7d66", sw=2, op=0.55)
rect(0, 366, 1280, 12, "#8a6a48")
rect(0, 366, 1280, 3, "#b08c62")

# ---- the floor: wide pine boards
rect(0, 520, 1280, 200, "url(#floor)")
for y in (548, 584, 628, 680):
    path("M0 %dH1280" % y, stroke="#5a3a24", sw=2.4, op=0.6)
for row, y0 in enumerate((520, 548, 584, 628, 680)):
    x = R.randint(40, 200)
    while x < 1280:
        path("M%d %dv%d" % (x, y0, {520: 28, 548: 36, 584: 44, 628: 52, 680: 40}[y0]), stroke="#5a3a24", sw=2, op=0.5)
        x += R.randint(220, 380)

# ---- the tall sash windows on the right (the light comes in from here)
for wx in (900, 1090):
    rect(wx - 10, 108, 160, 268, "#8a6a48", INK, 3)
    rect(wx, 118, 140, 248, "url(#glass)")
    # the hill outside: a soft line of trees through the lower panes
    path("M%d 300C%d 280 %d 292 %d 276C%d 268 %d 282 %d 272V366H%dZ" % (wx, wx + 30, wx + 50, wx + 70, wx + 96, wx + 120, wx + 140, wx), "#9fb08a", op=0.55)
    path("M%d 330C%d 318 %d 326 %d 314V366H%dZ" % (wx, wx + 50, wx + 90, wx + 140, wx), "#7f9470", op=0.45)
    for k in (1, 2):
        path("M%d 118V366" % (wx + k * 140 / 3), stroke="#8a6a48", sw=5)
    path("M%d 242H%d" % (wx, wx + 140), stroke="#8a6a48", sw=9)
    path("M%d 180H%d M%d 304H%d" % (wx, wx + 140, wx, wx + 140), stroke="#8a6a48", sw=4)
    rect(wx - 18, 370, 176, 12, "#a07a52", INK, 2.5)
# sunbeams down across the room to the left and the panes printed on the floor
path("M900 118H1040L700 700H420Z", "url(#beam)")
path("M1090 118H1230L980 700H700Z", "url(#beam)")
for (x, y, w) in ((520, 600, 120), (660, 600, 120), (800, 600, 110), (930, 600, 110), (560, 652, 130), (720, 652, 130), (880, 652, 120)):
    path("M%d %dh%dl-16 %dh-%dz" % (x, y, w, 40, w), "#ffe8b0", op=0.16)

# ---- the bell rope in the corner by the windows
path("M872 26C874 150 868 260 872 330", stroke=INK, sw=6)
path("M872 26C874 150 868 260 872 330", stroke="#d8c08a", sw=3.5)
ellipse(872, 340, 9, 16, "#c46a5a", INK, 3)

# ---- the blackboard (wiped: a ghost of old chalk, no writing) and the school clock over it
rect(380, 132, 380, 200, "#6a4a32", INK, 3)
rect(392, 144, 356, 176, "url(#board)")
for (d, op) in (("M420 200C480 190 560 210 640 196", 0.12), ("M430 250C520 240 600 262 700 244", 0.1), ("M470 290C540 284 610 296 680 286", 0.08)):
    path(d, stroke="#e8e8e0", sw=14, op=op)
rect(386, 320, 368, 10, "#8a6a48", INK, 2)
rect(430, 314, 20, 6, "#f4f2ea")
rect(470, 315, 12, 5, "#f4f2ea", op=0.8)
circle(570, 62, 30, "#f6efe0", INK, 4)
circle(570, 62, 3.5, INK)
path("M570 62V42M570 62L584 70", stroke=INK, sw=3)
for k in range(12):
    import math
    ang = k * math.pi / 6
    path("M%.1f %.1fL%.1f %.1f" % (570 + 24 * math.sin(ang), 62 - 24 * math.cos(ang), 570 + 27 * math.sin(ang), 62 - 27 * math.cos(ang)), stroke=INK, sw=2)

# ---- a framed photograph of the pottery works (the waterwheel turning), sepia, over the shelves' end
rect(780, 150, 92, 70, "#5e3b26", INK, 3)
rect(788, 158, 76, 54, "url(#sepia)")
path("M788 196C806 188 826 194 846 186L864 190V212H788Z", "#8a6c46", op=0.8)
rect(796, 168, 30, 24, "#7a5c3a", op=0.8)
path("M796 168L811 160L826 168", "#6a4c30", op=0.8)
circle(842, 188, 12, "none", "#5a3e26", 3)
path("M842 176V200M830 188H854", stroke="#5a3e26", sw=2)

# ---- the shelving on the left: steel-and-oak uprights, grey archive boxes, rolled maps on top
rect(20, 104, 330, 418, "#5e3b26", INK, 3)
for sy in (112, 196, 280, 364, 448):
    rect(28, sy, 314, 76, "#3e2a1e")
    rect(24, sy + 76, 322, 8, "#8a6a48", INK, 2)
for (sy, n) in ((112, 7), (196, 6), (280, 7), (364, 5)):
    x = 34
    for i in range(n):
        w = R.choice([38, 40, 42])
        h = R.choice([62, 66, 70])
        lean = R.choice([0, 0, 0, -4]) if i == n - 1 else 0
        rect(x, sy + 76 - h, w, h, "url(#box)", INK, 2.5)
        rect(x + 8, sy + 76 - h + 12, w - 16, 12, "#f4ead7", INK, 1.2)
        circle(x + w / 2, sy + 76 - 16, 3.5, "#6e6a60")
        x += w + 4
    if sy == 364:
        # a gap, then a stack of bound newspapers (the Gazette's back numbers)
        for k in range(5):
            rect(x + 8, sy + 70 - k * 11, 86, 10, ["#d9cdb0", "#cbbd9c", "#e2d6ba"][k % 3], INK, 1.6)
# bottom shelf: ledgers on their sides
x = 36
for k in range(6):
    w = R.choice([22, 26, 30])
    rect(x, 456, w, 66, ["#6b4a6e", "#2f6f73", "#7a3a2c", "#5e3b26"][k % 4], INK, 2)
    rect(x + 3, 470, w - 6, 4, "#c9a24a", op=0.8)
    x += w + 3
# maps rolled on top of the shelves
for (x, w, col) in ((40, 120, "#efe4c8"), (150, 140, "#e4d6b4"), (230, 104, "#f1e8d2")):
    rect(x, 86, w, 18, col, INK, 2, rx=9)
    ellipse(x + w, 95, 6, 9, "#d6c6a2", INK, 1.6)

# ---- a worn runner under the table (faded madder red, a darker border, the pile walked thin down the middle)
path("M200 560H1060L1110 650H150Z", "#8a3e32", INK, 3)
path("M222 568H1040L1080 642H180Z", "none", "#c9a24a", 3, op=0.6)
path("M240 576H1024L1060 634H200Z", "#a5503f")
path("M300 590H980L1000 620H280Z", "#b8664f", op=0.7)
for x in range(170, 1100, 30):
    path("M%d 650v8" % x, stroke="#d9c39a", sw=2, op=0.7)

# ---- the long oak reading table, the lamp, the ledger, index cards, gloves
ellipse(640, 470, 160, 48, "url(#lamp)")
path("M250 450H1010L1040 478H220Z", "url(#oak)", INK, 3)
rect(220, 478, 820, 26, "url(#oakfront)", INK, 3)
for x in (250, 990):
    rect(x, 504, 22, 120, "#5a3520", INK, 3)
rect(610, 504, 22, 100, "#4a2c1a", INK, 2.5, op=0.85)
# the green-shaded banker's lamp
rect(616, 440, 36, 10, "#c9a24a", INK, 2.5)
path("M634 440V412", stroke="#c9a24a", sw=5)
path("M594 414C600 392 668 392 674 414Z", "#2f6f4a", INK, 3)
path("M602 410C612 400 656 400 666 410", stroke="#8fc4a2", sw=2.5, op=0.7)
# the open ledger (the wage book): two pages, ruled, no writing
path("M430 444L520 436L610 444L604 456L520 452L436 456Z", "#f6efdf", INK, 2.5)
path("M520 436V452", stroke=INK, sw=2)
for k in range(4):
    path("M%d %dL%d %d" % (440, 446 + k * 2.4, 512, 442 + k * 2.4), stroke="#9a8a6a", sw=1, op=0.7)
    path("M%d %dL%d %d" % (528, 442 + k * 2.4, 600, 446 + k * 2.4), stroke="#9a8a6a", sw=1, op=0.7)
# a magnifier on the ledger
circle(582, 448, 10, "#e8f2f0", INK, 2.5, op=0.9)
path("M590 455L604 464", stroke=INK, sw=4)
# the index-card box
rect(720, 430, 64, 22, "#8a5a3b", INK, 2.5)
for k in range(6):
    rect(726 + k * 9, 422 - (k % 2) * 3, 8, 14, "#f8f3e6", INK, 1)
# white cotton gloves
path("M812 444C820 436 842 436 852 442L858 452L816 454Z", "#ffffff", INK, 2)
path("M826 438L828 430M834 437L837 429M842 438L846 431", stroke=INK, sw=1.6)
# a cardboard archive box open on the near end
rect(300, 412, 76, 40, "#b7b3a6", INK, 2.5)
path("M300 412L288 398H364L376 412", "#a8a498", INK, 2)
for k in range(5):
    rect(310 + k * 11, 402 + (k % 2) * 2, 9, 16, "#efe6d2", INK, 1)
# chairs pushed in under the table (backs only)
for x in (340, 470, 780, 900):
    rect(x, 486, 54, 10, "#6a4130", INK, 2.5)
    rect(x + 4, 496, 8, 36, "#5a3520", INK, 2)
    rect(x + 42, 496, 8, 36, "#5a3520", INK, 2)

# ---- the Society's glass case on legs, right foreground
path("M1000 404H1238L1250 420H988Z", "#7a4a2c", INK, 3)
rect(992, 420, 254, 150, "#efe4cc", INK, 3)
rect(1000, 428, 238, 134, "url(#case)", INK, 2)
# what's in it: a stoneware jug, a railway lantern, a postcard on a stand, a little flag of card
path("M1028 548C1022 510 1030 492 1040 486H1058C1068 492 1074 510 1068 548Z", "#c8b48e", INK, 2.5)
path("M1068 500C1084 500 1084 528 1068 530", stroke=INK, sw=3)
path("M1034 498H1064", stroke="#3f6a9a", sw=4)
rect(1104, 500, 44, 48, "#a8382c", INK, 2.5, rx=4)
circle(1126, 520, 12, "#ffe7a0", INK, 2)
path("M1110 500C1112 484 1140 484 1142 500", stroke=INK, sw=3)
path("M1172 548L1182 500H1222L1212 548Z", "#d9c7a0", INK, 2)
rect(1188, 508, 26, 20, "#a8c4c8", op=0.8)
for x in (1030, 1100, 1178):
    rect(x, 552, 30, 8, "#f6efdf", INK, 1.2)
# glass highlights
path("M1010 436L1050 436L1010 500Z", "#ffffff", op=0.18)
path("M1150 432L1196 432L1120 556Z", "#ffffff", op=0.1)
# legs and a stretcher
for x in (1000, 1232):
    rect(x, 570, 14, 76, "#5a3520", INK, 2.5)
rect(1000, 616, 246, 8, "#5a3520", INK, 2)

# ---- a coat stand by the door (far left foreground) with Hazel's scarf
path("M372 524V640", stroke=INK, sw=8)
path("M372 524V640", stroke="#6a4130", sw=5)
path("M352 646H392", stroke=INK, sw=7)
path("M372 530C356 534 352 560 360 590C366 574 368 556 372 548Z", "#2f6f73", INK, 2.5)

# ---- light and finish: lamp glow, a vignette, a calmer lower third
circle(634, 420, 70, "url(#lamp)")
rect(0, 0, 1280, 720, "url(#vig)")
rect(0, 520, 1280, 200, "url(#low)")
a('</svg>')

svg = "\n".join(parts)
with open(OUT, "w") as fh:
    fh.write(svg)
print(OUT, len(svg))
