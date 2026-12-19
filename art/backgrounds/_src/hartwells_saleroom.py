"""Rework step 20: the saleroom at Hartwell & Sons, the auction house in the city (art/backgrounds/hartwells_saleroom.svg).

Hand-authored shapes, written out by this little script so the repetitive bits (chairs, frames, panelling)
stay tidy. ThorVG-safe: paths, rects, circles, ellipses, linear and radial gradients and opacity only (no
text, patterns, filters or masks).

The room: a tall old saleroom with deep green walls above dark panelling, a plaster cornice, a brass
chandelier, two tall arched windows on the left onto a grey city afternoon, a salon hang of gilt-framed
pictures on the back wall, rows of bentwood chairs facing the rostrum on the right (a mahogany pulpit with a
boxwood gavel and a lamp), a velvet-draped easel beside it and a porter's table with lot tickets. The lower
third is darker and calmer for the dialogue box; what matters sits between y 90 and y 630.

Run: python3 art/backgrounds/_src/hartwells_saleroom.py
"""
import os
import random

OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "hartwells_saleroom.svg"))
INK = "#3b2a20"
R = random.Random(20)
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
a('<!-- rw20: the saleroom at Hartwell & Sons (art/backgrounds/_src/hartwells_saleroom.py) -->')
a('<defs>')
a('<linearGradient id="wall" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#3f5a4c"/><stop offset="1" stop-color="#34493e"/></linearGradient>')
a('<linearGradient id="panel" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#5a3624"/><stop offset="1" stop-color="#43281a"/></linearGradient>')
a('<linearGradient id="floor" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#8a5a3a"/><stop offset="1" stop-color="#4e3020"/></linearGradient>')
a('<linearGradient id="sky" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#dfe4e2"/><stop offset="1" stop-color="#b9c3c4"/></linearGradient>')
a('<linearGradient id="beam" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#f4f0e0" stop-opacity="0.32"/><stop offset="1" stop-color="#f4f0e0" stop-opacity="0"/></linearGradient>')
a('<linearGradient id="mahog" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#7a3524"/><stop offset="1" stop-color="#4e1f15"/></linearGradient>')
a('<linearGradient id="velvet" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#7a1f2a"/><stop offset="0.5" stop-color="#9c2e3a"/><stop offset="1" stop-color="#6a1822"/></linearGradient>')
a('<linearGradient id="gilt" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#ecd07e"/><stop offset="1" stop-color="#a8822e"/></linearGradient>')
a('<linearGradient id="carpet" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#6a2a2a"/><stop offset="1" stop-color="#4a1c1e"/></linearGradient>')
a('<radialGradient id="lamp" cx="0.5" cy="0.5" r="0.5"><stop offset="0" stop-color="#ffe7a8" stop-opacity="0.7"/><stop offset="1" stop-color="#ffe7a8" stop-opacity="0"/></radialGradient>')
a('<radialGradient id="vig" cx="0.52" cy="0.42" r="0.8"><stop offset="0.58" stop-color="#14100c" stop-opacity="0"/><stop offset="1" stop-color="#14100c" stop-opacity="0.55"/></radialGradient>')
a('<linearGradient id="low" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#1a1210" stop-opacity="0"/><stop offset="1" stop-color="#1a1210" stop-opacity="0.5"/></linearGradient>')
a('</defs>')

# ---- walls: deep green over dark panelling, a plaster cornice with dentils
rect(0, 0, 1280, 720, "url(#wall)")
rect(0, 0, 1280, 60, "#e6dcc6")
rect(0, 56, 1280, 10, "#c9bca0")
for x in range(0, 1280, 18):
    rect(x + 2, 60, 10, 10, "#d8ccb0", "#9e9278", 1)
rect(0, 70, 1280, 6, "#9e9278")
rect(0, 400, 1280, 130, "url(#panel)")
rect(0, 396, 1280, 8, "#6e4430")
for x in range(20, 1280, 160):
    rect(x, 414, 130, 100, "#4e2e1e", "#2e1a10", 2, rx=3)
    path("M%d 416h126" % (x + 2), stroke="#7a5038", sw=2, op=0.8)

# ---- the floor and the carpet runner down the aisle
rect(0, 530, 1280, 190, "url(#floor)")
for y in (556, 592, 636, 690):
    path("M0 %dH1280" % y, stroke="#3e2416", sw=2.2, op=0.55)
path("M560 530L700 530L840 720L420 720Z", "url(#carpet)")
path("M572 530L688 530L816 720L444 720Z", "none", "#c9a24a", 3, op=0.6)

# ---- two tall arched windows on the left: a grey city afternoon
for wx in (40, 210):
    path("M%d 380V170A70 70 0 0 1 %d 170V380Z" % (wx, wx + 140), "#e6dcc6", INK, 3)
    path("M%d 372V174A60 60 0 0 1 %d 174V372Z" % (wx + 10, wx + 130), "url(#sky)")
    # rooftops and a water tower across the street
    path("M%d 372V300h30v-20h24v30h26v-14h30v76Z" % (wx + 10), "#8e9a9c", op=0.75)
    if wx == 210:
        path("M300 270h30v20h-30Z M304 290v12 M326 290v12", "#7a8486", "#6a7476", 2, op=0.8)
        path("M296 270L315 254L334 270Z", "#7a8486", op=0.8)
    path("M%d 174V372 M%d 250H%d M%d 310H%d" % (wx + 70, wx + 10, wx + 130, wx + 10, wx + 130), stroke="#e6dcc6", sw=5)
    path("M%d 372H%d" % (wx - 6, wx + 146), stroke="#c9bca0", sw=10)
path("M60 180L420 520L520 520L360 180Z", "url(#beam)")

# ---- the salon hang: gilt frames on the back wall (pictures are colour fields, no detail to read)
frames = [(420, 96, 120, 90, "#6a7a5a"), (552, 92, 90, 120, "#7a5a4a"), (656, 100, 150, 100, "#8a9aa0"),
          (820, 92, 96, 80, "#9a7a4a"), (420, 200, 80, 100, "#5a4a3a"), (512, 222, 140, 96, "#a08a5a"),
          (664, 214, 100, 130, "#4a5a6a"), (776, 186, 140, 104, "#7a6a4a"), (928, 110, 80, 110, "#6a4a4a"),
          (776, 300, 70, 70, "#8a7a5a"), (856, 300, 60, 70, "#5a6a5a")]
for (x, y, w, h, c) in frames:
    rect(x, y, w, h, "url(#gilt)", INK, 2.4, rx=2)
    rect(x + 8, y + 8, w - 16, h - 16, c, "#6a4a20", 1.5)
    path("M%d %dL%d %dL%d %dZ" % (x + 8, y + h - 8, x + w * 0.45, y + h * 0.45, x + w - 8, y + h - 8), "#ffffff", op=0.08)
    rect(x + w / 2 - 6, y + h + 4, 12, 6, "#f2ead6", op=0.85)
# a little landscape hint in two of them
path("M524 300L560 262L590 284L626 252L644 300Z", "#6e7a52", op=0.8)
path("M664 236C690 226 740 226 764 236V274H664Z", "#8aa0b0", op=0.5)

# ---- the brass chandelier
path("M640 0V54", stroke="#8c6b26", sw=4)
ellipse(640, 64, 18, 10, "#c9a24a", INK, 2)
path("M560 92C580 110 700 110 720 92", "none", INK, 6)
path("M560 92C580 110 700 110 720 92", "none", "#c9a24a", 3.5)
for x in (560, 600, 640, 680, 720):
    y = 92 if x in (560, 720) else 104 - abs(x - 640) * 0.1
    path("M%d %dV%d" % (x, y, y - 16), stroke=INK, sw=6)
    path("M%d %dV%d" % (x, y, y - 16), stroke="#f6efdf", sw=3.5)
    circle(x, y - 20, 4, "#ffe7a0")
    circle(x, y - 20, 22, "url(#lamp)")
path("M640 64C620 74 590 82 560 92 M640 64C660 74 690 82 720 92", "none", "#c9a24a", 2.5)

# ---- the rostrum on the right: mahogany pulpit, lamp, gavel, block
path("M1010 330H1210L1196 530H1024Z", "url(#mahog)", INK, 3)
rect(996, 316, 228, 20, "#8e4430", INK, 3, rx=3)
rect(1050, 380, 120, 110, "none", "#c9a24a", 2.5, rx=4)
ellipse(1110, 434, 26, 18, "#c9a24a", INK, 2)
ellipse(1110, 434, 12, 8, "#8c6b26")
# the green-shaded rostrum lamp
path("M1046 316V280", stroke=INK, sw=6)
path("M1046 316V280", stroke="#c9a24a", sw=3)
path("M1018 282C1020 262 1072 262 1074 282Z", "#2f6a4a", INK, 2.5)
circle(1046, 290, 60, "url(#lamp)")
# the gavel and its block
ellipse(1170, 312, 22, 6, "#c8a070", INK, 2)
path("M1150 300L1196 292", stroke=INK, sw=6)
path("M1150 300L1196 292", stroke="#e2c08a", sw=3)
rect(1136, 288, 22, 20, "#e2c08a", INK, 2.2, rx=4)
# a sale ledger on the ledge
path("M1084 316L1090 304H1130L1124 316Z", "#f2ead6", INK, 1.6)
# a lot board behind: a brass frame with a green felt panel (no numbers to read)
rect(1040, 120, 180, 120, "#c9a24a", INK, 3, rx=4)
rect(1052, 132, 156, 96, "#2e4a3a")
for i, w in enumerate((90, 60, 110)):
    rect(1066, 148 + i * 26, w, 12, "#f2ead6", op=0.7, rx=3)

# ---- velvet-draped easel by the rostrum with tonight's star lot under a cloth
path("M900 520L940 300 M980 300L1020 520 M960 300V540", stroke=INK, sw=7)
path("M900 520L940 300 M980 300L1020 520 M960 300V540", stroke="#7a4a2c", sw=4)
path("M920 300C940 280 980 280 1000 300L1012 420C990 432 930 432 908 420Z", "url(#velvet)", INK, 3)
path("M934 304C944 340 942 380 930 416 M960 296V424 M986 304C976 340 978 380 990 416", stroke="#5a1018", sw=2, op=0.6)
rect(916, 422, 88, 10, "#7a4a2c", INK, 2)

# ---- the rows of bentwood chairs facing the rostrum
def chair(x, y, s=1.0, back=True):
    c = "#3a2216"
    if back:
        path("M%g %gC%g %g %g %g %g %g" % (x, y - 54 * s, x + 4 * s, y - 70 * s, x + 30 * s, y - 70 * s, x + 34 * s, y - 54 * s), "none", c, 6 * s)
        path("M%g %gV%g M%g %gV%g" % (x, y - 54 * s, y, x + 34 * s, y - 54 * s, y), stroke=c, sw=5 * s)
    ellipse(x + 17 * s, y, 22 * s, 6 * s, "#6a3a24", INK, 2 * s)
    path("M%g %gL%g %g M%g %gL%g %g" % (x - 2 * s, y + 4 * s, x - 4 * s, y + 46 * s, x + 36 * s, y + 4 * s, x + 38 * s, y + 46 * s), stroke=c, sw=4 * s)
for row, (y, s) in enumerate(((500, 0.8), (548, 0.9), (604, 1.0))):
    for i in range(6):
        x = 70 + i * 74 * s + row * 6
        if x < 520:
            chair(x, y, s)
    for i in range(3):
        x = 760 + i * 74 * s + row * 30
        chair(x, y, s)
# a paddle left on one chair seat
path("M260 594L268 560", stroke=INK, sw=5)
ellipse(270, 552, 14, 11, "#f2ead6", INK, 2.4)

# ---- the porter's table with lot tickets (front left of the rostrum)
rect(1060, 540, 180, 12, "#6a3a24", INK, 2.5)
for x in (1070, 1220):
    rect(x, 552, 10, 70, "#4e2a1a", INK, 2)
for i in range(6):
    rect(1076 + i * 26, 526, 18, 14, "#f2ead6", INK, 1.2)
    circle(1085 + i * 26, 530, 1.8, "#9c2a20")

# ---- light and finish: a vignette and a calmer lower third
rect(0, 0, 1280, 720, "url(#vig)")
rect(0, 520, 1280, 200, "url(#low)")
a('</svg>')

svg = "\n".join(parts)
with open(OUT, "w") as fh:
    fh.write(svg)
print(OUT, len(svg))
