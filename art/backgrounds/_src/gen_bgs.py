"""Generate every background: art/backgrounds/<id>.svg (1280x720).

Run:  python3 art/backgrounds/_src/gen_bgs.py [id ...]
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from props import *  # noqa: F401,F403
import props as P

OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
SCENES = {}


def scene(fn):
    SCENES[fn.__name__] = fn
    return fn


def magpie(d, x, y, s=1.0, col=NIGHT, belly=PAPER, outline=True):
    """Little magpie emblem (the mall's mascot)."""
    st = INK if outline else None
    d.path("M%s %sL%s %sL%s %sZ" % (f(x - 20 * s), f(y + 4 * s), f(x - 70 * s), f(y + 26 * s), f(x - 64 * s), f(y + 14 * s)), col, st, 2)
    d.ellipse(x, y, 26 * s, 15 * s, col, st, 2, rot=-12)
    d.ellipse(x + 4 * s, y + 5 * s, 15 * s, 8 * s, belly, rot=-12)
    d.circle(x + 26 * s, y - 12 * s, 11 * s, col, st, 2)
    d.path("M%s %sL%s %sL%s %sZ" % (f(x + 35 * s), f(y - 15 * s), f(x + 48 * s), f(y - 11 * s), f(x + 35 * s), f(y - 8 * s)), BRASS, st, 1.5)
    d.circle(x + 29 * s, y - 14 * s, 2.2 * s, "#ffffff")
    d.path("M%s %sC%s %s %s %s %s %s" % (f(x - 14 * s), f(y - 6 * s), f(x - 2 * s), f(y - 12 * s), f(x + 8 * s), f(y - 6 * s), f(x + 12 * s), f(y + 2 * s)), "none", TEAL, 4 * s)


def brick_texture(d, x, y, w, h, col, seed=1, op=0.35, bw=34, bh=14):
    r = random.Random(seed)
    s = ""
    yy = y
    row = 0
    while yy < y + h:
        off = (bw / 2) if row % 2 else 0
        xx = x - off
        while xx < x + w:
            if r.random() < 0.45:
                s += "M%s %sh%s" % (f(max(x, xx + 3)), f(yy + bh / 2), f(min(bw - 8, x + w - max(x, xx + 3))))
            xx += bw
        yy += bh
        row += 1
    d.path(s, "none", col, bh - 5, op=op)


def finish(d, seed, vig=0.4, gn=450):
    grain(d, seed, gn)
    vignette(d, op=vig)


# =====================================================================================
@scene
def mall_exterior(night=False):
    d = Doc(1280, 720)
    if night:
        sky(d, [(0, "#3a4a6a"), (0.6, "#8a7a9a"), (1, "#d8a890")], 520)
    else:
        sky(d, [(0, "#e49a7a"), (0.35, "#f2bd88"), (0.6, "#fbdca6"), (1, "#fbe7bd")], 520)
        glow(d, 1060, 300, 420, "#fff0c0", 0.85)
        d.circle(1060, 300, 46, "#fff4d2")
        cloud(d, 260, 90, 1.2, "#fbe0c0", 0.8, "#eaa98a")
        cloud(d, 760, 60, 0.9, "#fbe0c0", 0.7, "#eaa98a")
        cloud(d, 1180, 150, 0.7, "#fff0d6", 0.7, "#f0b890")
    hills(d, 360, "#d6a48c", 40, 3, 160)
    hills(d, 392, "#c08f78", 30, 5, 120)
    # distant town silhouettes: roofs, steeple, water tower
    town = "#b48270"
    r = random.Random(4)
    x = 880
    while x < 1300:
        w = r.uniform(40, 70); h = r.uniform(30, 70)
        d.path(poly([(x, 420), (x, 420 - h), (x + w / 2, 420 - h - 22), (x + w, 420 - h), (x + w, 420)]), town)
        d.rect(x + w * 0.3, 420 - h + 14, 8, 10, "#ffe4a8", op=0.8)
        x += w + r.uniform(4, 16)
    d.path(poly([(960, 420), (960, 300), (972, 250), (984, 300), (984, 420)]), town)
    d.rect(1150, 300, 46, 32, town, rx=8)
    d.path("M1156 332L1150 420M1190 332L1196 420M1173 332V420", "none", town, 5)
    # river + bridge glimpse on the right
    d.path("M860 430C980 424 1120 428 1300 422L1300 470C1120 468 980 462 860 468Z", "#e8b98a")
    d.path("M880 446h80M1000 440h120M1150 452h90", "none", "#fff2cf", 3, op=0.8)
    d.path("M860 430L1300 420L1300 404L860 414Z", "#a87a66")
    for bx in (930, 1050, 1170):
        d.path("M%d 432A50 26 0 0 1 %d 430" % (bx - 50, bx + 50), "none", "#8a6250", 5)
    # ---------- the mall building (The Magpie's Nest)
    bx0, bx1, top = 150, 860, 150
    brick = "#b86450"
    d.rect(bx0, top - 50, bx1 - bx0, 430, brick, INK, 4)
    brick_texture(d, bx0 + 4, top - 10, bx1 - bx0 - 8, 380, "#9c4e3e", 2, 0.45)
    # warm light wash from the right + shadow on left part
    d.rect(bx0, top - 50, bx1 - bx0, 430, d.lingrad([(0, "#5a2a20", 0.35), (0.5, "#5a2a20", 0), (1, "#ffd090", 0.25)], 0, 0, 1, 0))
    d.begin(transform="translate(0 -50)")
    # cornice + parapet with pediment
    d.rect(bx0 - 14, top - 26, bx1 - bx0 + 28, 30, PAPER_D, INK, 4)
    d.rect(bx0 - 14, top + 4, bx1 - bx0 + 28, 10, "#c9b38c", INK, 3)
    for i in range(30):
        d.rect(bx0 + 4 + i * 23.5, top + 14, 10, 10, "#c9b38c", INK, 2)
    d.path(poly([(400, top - 26), (505, top - 96), (610, top - 26)]), PAPER_D, INK, 4)
    d.circle(505, top - 52, 30, "#f6ecd6", INK, 3)
    magpie(d, 500, top - 50, 0.5)
    # upper arched windows (glowing)
    for i, wx in enumerate((200, 320, 440, 590, 710)):
        window(d, wx, 210, 86, 120, PAPER, ("#ffe9b0", "#f0a860"), arch=True, panes=(2, 3))
        d.rect(wx - 8, 332, 102, 10, PAPER_D, INK, 3)
    # sign board
    d.rect(300, 360, 410, 64, WOOD_D, INK, 4, rx=6)
    d.rect(310, 368, 390, 48, "#24303f", BRASS, 3, rx=4)
    magpie(d, 512, 394, 0.5, "#f4ead7", "#24303f", False)
    d.path("M330 392C360 372 400 410 440 392M690 392C660 372 620 410 580 392", "none", BRASS, 3)
    for x in (330, 690):
        d.circle(x, 392, 5, BRASS)
    for x in (360, 650):
        d.path("M%d 380l4 9 9 3 -9 3 -4 9 -4 -9 -9 -3 9 -3Z" % x, "#f3dc9a")
    glow(d, 505, 392, 230, "#ffd48a", 0.25)
    # awning
    aw = poly([(160, 430), (850, 430), (880, 478), (130, 478)])
    d.path(aw, PAPER, INK, 4)
    cid = d.clip(aw)
    d.begin(clip=cid)
    for i in range(0, 26, 2):
        x0 = 130 + i * 29
        d.path(poly([(x0 + 30 * (i / 26), 430), (x0 + 30 * (i / 26) + 27, 430), (x0 + 29, 478), (x0, 478)]), TEAL)
    d.rect(130, 466, 760, 12, "#1b3f42", op=0.35)
    d.end()
    d.path(aw, "none", INK, 4)
    s = ""
    for i in range(26):
        s += "M%d 478a14 12 0 0 0 29 0" % (130 + i * 29)
    d.path(s, PAPER, INK, 3)
    d.end()
    # storefront
    d.rect(170, 428, 670, 102, "#6b3a2e", INK, 3)
    for wx in (182, 600):
        d.rect(wx, 440, 230, 90, "#ffd890", INK, 3)
        d.rect(wx, 440, 230, 90, d.lingrad([(0, "#fff2c8"), (1, "#f0a050")]))
        P.clutter(d, wx + 4, wx + 226, 530, 0.75, wx)
        d.path(poly([(wx + 30, 530), (wx + 90, 440), (wx + 120, 440), (wx + 60, 530)]), "#ffffff", op=0.2)
        d.rect(wx, 440, 230, 90, "none", INK, 3)
        d.rect(wx, 436, 230, 8, PAPER_D, INK, 2)
    d.rect(440, 422, 130, 108, "#4a2a20", INK, 3)
    d.rect(450, 432, 52, 98, "#ffdb94", INK, 2.5)
    d.rect(508, 432, 52, 98, "#ffdb94", INK, 2.5)
    d.circle(496, 486, 4, BRASS, INK, 1.5); d.circle(514, 486, 4, BRASS, INK, 1.5)
    glow(d, 505, 480, 140, "#ffd890", 0.5)
    # side building (sage clapboard shop)
    d.rect(860, 250, 230, 280, "#9fb193", INK, 4)
    s = ""
    for y in range(262, 530, 14):
        s += "M862 %dh226" % y
    d.path(s, "none", "#6f8a6c", 2, op=0.6)
    d.path(poly([(846, 252), (975, 196), (1104, 252)]), "#6b4a6e", INK, 4)
    window(d, 900, 300, 64, 80, PAPER, ("#ffe7a8", "#e7a36a"), panes=(2, 2))
    window(d, 1000, 300, 64, 80, PAPER, ("#ffe7a8", "#e7a36a"), panes=(2, 2))
    d.rect(900, 420, 160, 110, "#5e3b26", INK, 3)
    d.rect(912, 432, 136, 70, "#ffd890", INK, 2.5)
    d.rect(860, 250, 230, 280, d.lingrad([(0, "#5a2a20", 0.0), (1, "#ffd090", 0.2)], 0, 0, 1, 0))
    # sidewalk + street
    d.rect(0, 530, 1280, 70, "#d9bf98", INK, 3)
    s = ""
    for x in range(-40, 1300, 110):
        s += "M%d 530L%d 600" % (x, x - 30)
    d.path(s, "none", "#a88a6a", 2.5, op=0.6)
    d.rect(0, 600, 1280, 14, "#c4a888", INK, 3)
    d.rect(0, 614, 1280, 106, d.lingrad([(0, "#8e766a"), (1, "#6e5a52")]))
    d.path("M0 668h120M220 668h140M460 668h140M700 668h140M940 668h140M1180 668h120", "none", "#f0d8a0", 6, op=0.7)
    # long golden-hour shadows (sun on the right -> shadows stretch left)
    d.path(poly([(990, 600), (1010, 600), (760, 720), (700, 720)]), "#3b2a20", op=0.25)
    d.path(poly([(150, 530), (860, 530), (700, 600), (0, 600), (0, 560)]), "#5a3020", op=0.18)
    # planters + chalk A-board
    for px in (120, 890):
        d.rect(px, 500, 50, 34, WOOD, INK, 3)
        for k, c in enumerate((ROSE, "#e9b44c", "#f4ead7")):
            d.circle(px + 10 + k * 15, 496 - (k % 2) * 6, 9, c, INK, 2)
        d.path("M%d 500c4 -14 10 -18 16 -20M%d 500c-2 -10 0 -18 6 -22" % (px + 6, px + 40), "none", "#5f7a56", 3)
    d.path(poly([(600, 600), (628, 520), (676, 520), (704, 600)]), WOOD_D, INK, 3)
    d.path(poly([(612, 590), (634, 530), (670, 530), (692, 590)]), "#2c3a36", INK, 2)
    d.path("M640 548c10 -8 20 -8 26 0M630 566h46M636 578h30", "none", "#f4ead7", 2.5, op=0.85)
    # street lamp (foreground right)
    # (at night the lamp stands further right, clear of the clapboard shop, so it lights the street)
    lx = 159 if night else 0
    d.begin(transform="translate(%d 0)" % lx) if lx else None
    d.rect(994, 280, 14, 320, "#2c3a36", INK, 3)
    d.path("M984 600h34l-6 -24h-22Z", "#2c3a36", INK, 3)
    d.path("M980 280h42l-8 -30h-26Z", "#2c3a36", INK, 3)
    d.rect(988, 236, 26, 18, "#ffe6a6", INK, 2.5)
    d.path("M984 236h34l-17 -16Z", "#2c3a36", INK, 3)
    glow(d, 1001, 244, 70, "#ffe6a6", 0.5)
    d.end() if lx else None
    # foreground tree framing top-left
    d.path(smooth([(-40, -40), (260, -40), (300, 20), (250, 70), (180, 60), (120, 110), (60, 100), (-40, 160)]), "#5f7a56", INK, 4)
    d.path(smooth([(-40, 60), (60, 60), (120, 90), (60, 120), (-40, 140)]), "#4a6346", op=0.8)
    d.path(smooth([(80, -20), (200, -10), (240, 30), (180, 30)]), "#8fa58a", op=0.8)
    d.path("M-20 120C20 200 44 320 50 600L0 610Z", "#5e3b26", INK, 4)
    d.path("M30 220C60 180 100 150 140 130", "none", INK, 14)
    d.path("M30 220C60 180 100 150 140 130", "none", "#5e3b26", 9)
    d.path("M10 200C30 300 36 420 34 600", "none", "#3e2618", 4, op=0.5)
    if night:
        night_overlay(d)
        finish(d, 12, 0.5, 300)
    else:
        finish(d, 11, 0.38)
    return d


def night_overlay(d):
    """Re-light the exterior for night: deep-blue wash, stars, moon, warm windows & lamps."""
    d.rect(0, 0, 1280, 720, "#141c30", op=0.62)
    r = random.Random(77)
    for _ in range(70):
        x, y = r.uniform(0, 1280), r.uniform(0, 260)
        d.circle(x, y, r.uniform(0.8, 2.2), "#fff6d8", op=r.uniform(0.4, 0.95))
    glow(d, 1080, 110, 120, "#fff4d0", 0.35)
    d.circle(1080, 110, 34, "#fbf0d4")
    d.circle(1094, 102, 30, "#3a4766", op=0.0)
    d.circle(1068, 104, 6, "#e6dcc0"); d.circle(1088, 124, 4, "#e6dcc0")
    # lit upper windows (some dark)
    for i, wx in enumerate((200, 320, 440, 590, 710)):
        if i in (1, 3):
            glow(d, wx + 43, 220, 110, "#ffcf7a", 0.35)
            window(d, wx, 160, 86, 120, "#c9b99a", ("#ffe2a0", "#f0a050"), arch=True, panes=(2, 3))
            # lived-in rooms upstairs: drawn curtains, a lampshade, a figure reading by the glass
            d.path("M%d 196q14 40 6 84h-10v-84Z" % (wx + 4), "#7a3a2a", op=0.85)
            d.path("M%d 196q-14 40 -6 84h10v-84Z" % (wx + 82), "#7a3a2a", op=0.85)
            if i == 1:
                d.path("M%d 280c0 -30 6 -44 18 -46c-8 -4 -8 -20 4 -22c12 2 12 18 4 22c12 4 16 20 16 46Z" % (wx + 26), "#3a1e14", op=0.9)
            else:
                d.path("M%d 238h28l-6 -16h-16Z" % (wx + 30), "#fff0c8")
                d.path("M%d 238v42" % (wx + 44), "none", "#3a1e14", 3)
    # storefronts: a real interior seen through the glass - a dim warm room lit by two hanging bulbs,
    # back shelves in silhouette, the display goods rim-lit from behind
    for wx in (182, 600):
        glow(d, wx + 115, 490, 200, "#ffcf7a", 0.3)
        d.rect(wx, 440, 230, 90, "#3a2418")
        d.rect(wx, 440, 230, 90, d.lingrad([(0, "#5a3420"), (0.6, "#2e1c14"), (1, "#20140e")]))
        d.begin(clip=d.clip("M%d 440h230v90h-230Z" % wx))
        for bx in (wx + 60, wx + 170):
            d.circle(bx, 470, 60, d.radgrad([(0, "#ffd890", 0.85), (0.35, "#ffb860", 0.4), (1, "#ffb860", 0)], bx, 470, 60))
            d.path("M%d 440v16" % bx, "none", "#1a100a", 2)
            d.circle(bx, 460, 5, "#fff4d0")
        sr = random.Random(wx)
        for y in (462, 492):
            d.path("M%d %dh230" % (wx, y), "none", "#1a100a", 4)
            x = wx + 4
            sil = ""
            while x < wx + 222:
                w = sr.uniform(6, 16); h = sr.uniform(8, 20)
                sil += "M%d %dv-%dh%dv%dZ" % (x, y, h, w, h)
                x += w + sr.uniform(1, 6)
            d.path(sil, "#24160e", op=0.85)
        d.end()
        P.clutter(d, wx + 4, wx + 226, 530, 0.75, wx)
        d.rect(wx, 440, 230, 90, d.lingrad([(0, "#14182a", 0), (0.7, "#14182a", 0), (1, "#14182a", 0.35)]))
        # cool moon reflection streak on the glass
        d.path("M%d 530l46 -90h26l-46 90Z" % (wx + 140), "#c8d8ff", op=0.12)
        d.rect(wx, 440, 230, 90, "none", INK, 3)
    glow(d, 505, 340, 200, "#ffd890", 0.35)
    d.rect(310, 318, 390, 48, "none", "#ffe6a6", 3, rx=4)
    # side building window: a lamp-lit back room, shelves, a cat on the sill
    d.rect(912, 432, 136, 70, "#2e2018", INK, 2.5)
    d.begin(clip=d.clip("M912 432h136v70h-136Z"))
    d.circle(990, 450, 70, d.radgrad([(0, "#ffd890", 0.8), (0.4, "#ffb060", 0.35), (1, "#ffb060", 0)], 990, 450, 70))
    d.path("M912 470h136M912 488h136", "none", "#1a100a", 3)
    d.path("M920 470v-10h8v10M934 470v-14h6v14M952 470v-8h12v8M1010 470v-16h6v16M1024 470v-10h14v10M922 488v-9h20v9M1000 488v-12h8v12",
           "#24160e")
    d.end()
    d.path("M930 502c0 -14 6 -20 14 -20c2 -6 4 -8 6 -8l2 6c4 2 4 8 2 12c6 4 6 10 4 10Z", "#120c0a")
    d.path("M958 502q14 -2 16 -12", "none", "#120c0a", 3)
    d.rect(912, 432, 136, 70, "none", INK, 2.5)
    glow(d, 980, 470, 140, "#ffcf7a", 0.3)
    # street lamp (moved clear of the clapboard shop) - pool + wet reflections
    LX = 1160
    glow(d, LX, 244, 160, "#ffe6a6", 0.6)
    d.rect(LX - 13, 236, 26, 18, "#fff0c0", INK, 2.5)
    d.ellipse(LX, 600, 150, 30, "#ffe6a6", op=0.25)
    # puddles on the road + sidewalk, each holding broken reflections of the windows, the lamp and the moon
    pr = random.Random(9)
    for (x, y, rx, ry) in ((300, 660, 120, 16), (700, 690, 150, 18), (1090, 650, 90, 12), (520, 572, 70, 8), (60, 690, 70, 12)):
        d.ellipse(x, y, rx, ry, "#0a0e1c", op=0.55)
        d.begin(clip=d.clip("M%d %da%d %d 0 1 0 %d 0a%d %d 0 1 0 -%d 0Z" % (x - rx, y, rx, ry, 2 * rx, rx, ry, 2 * rx)))
        s1 = ""
        s2 = ""
        for _ in range(10):
            xx = x + pr.uniform(-rx, rx); yy = y + pr.uniform(-ry, ry)
            s1 += "M%d %dh%d" % (xx, yy, pr.uniform(8, 30))
        for (sx, c) in ((297, "#ffcf7a"), (715, "#ffcf7a"), (LX, "#fff0c0"), (1080, "#e8ecff"), (980, "#ffcf7a")):
            if abs(sx - x) < rx:
                for k in range(4):
                    s2 += "M%d %dh%d" % (sx - 14 + pr.uniform(-6, 6), y - ry + 3 + k * ry * 0.5, pr.uniform(10, 28))
        d.path(s1, "none", "#6a7aa8", 2.5, 0.6)
        d.path(s2, "none", "#ffd890", 3, 0.85)
        d.end()
        d.path("M%d %da%d %d 0 0 0 %d 0" % (x - rx, y, rx, ry, 2 * rx), "none", "#9ab0d0", 1.5, 0.35)
    for (x, w, c) in ((297, 120, "#ffcf7a"), (715, 120, "#ffcf7a"), (505, 60, "#ffd890"), (LX, 20, "#ffe6a6")):
        d.path("M%d 620h%dl-10 100h%dZ" % (x - w / 2, w, -w + 20), c, op=0.22)
    # moonlight: cool rim on the cornice, the pediment and the right edges of both buildings
    d.path("M136 74H874M404 74L505 6L606 74", "none", "#c8d8ff", 3, 0.6)
    d.path("M136 104H874", "none", "#c8d8ff", 2, 0.35)
    d.path("M862 70V530M1090 250V530M846 252L975 196L1104 252", "none", "#a8bce8", 2.5, 0.35)
    d.path("M150 108h710", "none", "#0a0e1c", 6, 0.35)
    d.path("M0 640h1280", "none", "#9ab0d0", 2, op=0.25)


# =====================================================================================
def booth_unit(d, x0, x1, ytop, yfloor, seed, back=PAPER_D, peg=True, shelves=(0.35, 0.65), frame_col=WOOD):
    """Front-facing vendor booth (used in the mall interior aisle)."""
    w = x1 - x0
    d.rect(x0, ytop, w, yfloor - ytop, back, INK, 3)
    if peg:
        s = ""
        for yy in range(int(ytop) + 10, int(yfloor) - 10, 20):
            for xx in range(int(x0) + 8, int(x1) - 4, 20):
                s += "M%d %dh0.1" % (xx, yy)
        d.path(s, "none", "#a68a66", 3.2, op=0.55)
    for t in shelves:
        y = ytop + (yfloor - ytop) * t
        P.clutter(d, x0 + 4, x1 - 4, y, w / 360, seed + int(t * 100))
        P.shelf(d, x0, y, w, 8, frame_col)
    d.rect(x0 - 6, ytop - 12, w + 12, 14, frame_col, INK, 3)


@scene
def mall_interior():
    d = Doc(1280, 720)
    vpx, vpy = 640, 300
    # ceiling + skylight
    d.rect(0, 0, 1280, 200, "#e8d0a4")
    d.path(poly([(0, 0), (1280, 0), (820, 170), (460, 170)]), "#d8b98a")
    s = ""
    for i in range(0, 1281, 80):
        s += "M%d 0L%s 170" % (i, f(vpx + (i - vpx) * 0.28))
    d.path(s, "none", "#b8946a", 3, op=0.6)
    d.path(poly([(520, 0), (760, 0), (700, 150), (580, 150)]), "#fff0c8", INK, 3)
    d.path("M600 0L620 150M680 0L660 150M560 50h160M570 100h140", "none", "#c8a878", 4)
    # back wall far
    d.rect(440, 170, 400, 190, "#d9b48a", INK, 3)
    window(d, 560, 190, 160, 120, PAPER, ("#ffe9b8", "#f2b06a"), arch=True, panes=(3, 2))
    glow(d, 640, 260, 300, "#ffe4a0", 0.5)
    # floor
    planks(d, 340, 720, vpx, "#a8754d", 30, -600, 1880)
    # aisle runner
    d.path(poly([(600, 360), (680, 360), (900, 720), (380, 720)]), "#a44f42", INK, 3)
    d.path(poly([(610, 366), (670, 366), (860, 720), (420, 720)]), "none", BRASS, 4)
    # booths left (receding)
    depth = [(0, 250, 40, 600, 1), (250, 380, 110, 430, 2), (380, 450, 150, 372, 3)]
    for (a, b, top, fl, sd) in depth:
        pass
    # left wall of booths drawn as perspective panels
    def side_booths(sign):
        segs = [(0.0, 0.42), (0.42, 0.68), (0.68, 0.84), (0.84, 0.93)]
        cols = ["#9fb193", "#d9a58a", "#c9b07a", "#a7b8b0"] if sign < 0 else ["#d9a58a", "#a9a4c0", "#9fb193", "#d8c098"]
        for i, (t0, t1) in enumerate(segs):
            # interpolate x positions between the edge (x=0 or 1280) and back wall (440 or 840)
            ex = 0 if sign < 0 else 1280
            bx = 440 if sign < 0 else 840
            xa = ex + (bx - ex) * t0
            xb = ex + (bx - ex) * t1
            topa = 40 + (170 - 40) * t0
            topb = 40 + (170 - 40) * t1
            fla = 640 + (360 - 640) * t0
            flb = 640 + (360 - 640) * t1
            pts = [(xa, topa), (xb, topb), (xb, flb), (xa, fla)]
            d.path(poly(pts), cols[i % 4], INK, 3)
            # wallpaper stripes + light falloff toward the viewer
            cidp = d.clip(poly(pts))
            d.begin(clip=cidp)
            ss = ""
            for q in range(14):
                tq = q / 14.0
                xq = xa + (xb - xa) * tq
                ss += "M%s %sL%s %s" % (f(xq), f(topa + (topb - topa) * tq), f(xq), f(fla + (flb - fla) * tq))
            d.path(ss, "none", "#ffffff", 4, op=0.18)
            d.path(poly(pts), d.lingrad([(0, "#3a2016", 0.35), (1, "#3a2016", 0.0)], 0, 0, 1, 0) if sign < 0 else d.lingrad([(0, "#3a2016", 0.0), (1, "#3a2016", 0.35)], 0, 0, 1, 0))
            d.end()
            d.path(poly(pts), "none", INK, 3)
            # shelves along the panel
            for k in (0.36, 0.66):
                ya = topa + (fla - topa) * k
                yb = topb + (flb - topb) * k
                d.path(poly([(xa, ya), (xb, yb), (xb, yb + 8 * (1 - t1)), (xa, ya + 10 * (1 - t0))]), WOOD, INK, 2)
                # silhouettes of goods
                n = max(2, int(abs(xb - xa) / 70))
                rr = random.Random(i * 10 + int(k * 10) + (1 if sign > 0 else 0))
                for j in range(n):
                    tt = (j + 0.5) / n
                    xx = xa + (xb - xa) * tt
                    yy = ya + (yb - ya) * tt
                    sc = (1 - (t0 + (t1 - t0) * tt)) * 1.0 + 0.2
                    c = rr.choice(P.COLS)
                    kind = rr.random()
                    if kind < 0.4:
                        vase(d, xx, yy, sc * 0.8, c)
                    elif kind < 0.7:
                        d.rect(xx - 14 * sc, yy - 44 * sc, 28 * sc, 44 * sc, c, INK, 2)
                    else:
                        d.circle(xx, yy - 22 * sc, 20 * sc, c, INK, 2)
            # posts
            d.path(poly([(xa - 5, topa - 8), (xa + 5, topa - 8), (xa + 5, fla), (xa - 5, fla)]), WOOD_D, INK, 2.5)
            # hanging booth number tag (blank brass plates)
            d.rect(xa + (xb - xa) * 0.4 - 16, topa - 2, 34, 20, BRASS, INK, 2, rx=3)
        # ceiling lamps over booths
    side_booths(-1)
    side_booths(1)
    # far booths on back wall sides
    booth_unit(d, 450, 545, 200, 360, 5, shelves=(0.4, 0.72))
    booth_unit(d, 735, 830, 200, 360, 6, shelves=(0.4, 0.72))
    # foreground furniture: a dresser with lamp on the left, an armchair on the right
    d.rect(40, 520, 200, 140, WOOD, INK, 4)
    for i in range(3):
        d.rect(54, 534 + i * 42, 172, 34, shade(WOOD, -0.1), INK, 2.5)
        d.circle(140, 551 + i * 42, 5, BRASS, INK, 1.5)
    d.rect(40, 520, 200, 140, d.lingrad([(0, "#2a1810", 0.3), (1, "#2a1810", 0)], 0, 0, 1, 0))
    lamp(d, 90, 520, 1.6, "#e9c48a")
    vase(d, 190, 520, 1.1, TEAL)
    # armchair
    d.path(smooth([(1060, 660), (1050, 560), (1070, 470), (1140, 450), (1210, 470), (1230, 560), (1220, 660)]), "#6b4a6e", INK, 4)
    d.path(smooth([(1040, 660, 'c'), (1036, 580), (1070, 570), (1080, 660, 'c')], False) + "Z", "#5a3c5c", INK, 3)
    d.path(smooth([(1200, 660, 'c'), (1204, 580), (1240, 576), (1244, 660, 'c')], False) + "Z", "#5a3c5c", INK, 3)
    d.path(smooth([(1080, 600), (1200, 600), (1200, 640), (1080, 640)]), "#7d5a80", INK, 3)
    d.rect(1180, 500, 40, 36, BRASS, INK, 2, rx=3)  # price tag hanging
    d.line("M1150 470L1186 500", 2)
    # pendant lamps
    for (x, y, sc) in ((300, 120, 1.0), (980, 120, 1.0), (520, 175, 0.6), (760, 175, 0.6)):
        pendant(d, x, y, 120 * sc, BRASS, 160 * sc)
    shaft(d, [(560, 0), (720, 0), (900, 720), (380, 720)], "#fff0c0", 0.18)
    dust(d, 4, (420, 60, 880, 520), 16)
    finish(d, 12, 0.42, 260)
    return d


# =====================================================================================
BOOTH_SHELVES = {
    # surface line y, x range: items sit with their bottom on y
    "peg_wall": (300, 70, 980, 210),      # x0,y0,x1,y1 area for hanging items
    "shelf_top": (290, 990, 262),
    "shelf_mid": (290, 990, 418),
    "table": (210, 1070, 586),
}


@scene
def booth():
    d = Doc(1280, 720)
    # side partitions (perspective)
    d.rect(0, 0, 1280, 720, "#cfae84")
    for pts, col, sgn in (([(0, 0), (200, 40), (200, 560), (0, 720)], "#9fb193", -1),
                          ([(1280, 0), (1080, 40), (1080, 560), (1280, 720)], "#d9a58a", 1)):
        pp = poly(pts)
        d.path(pp, col)
        cid = d.clip(pp)
        d.begin(clip=cid)
        ss = ""
        for q in range(8):
            xq = pts[0][0] + (pts[1][0] - pts[0][0]) * (q + 0.5) / 8
            ss += "M%s 0V720" % f(xq)
        d.path(ss, "none", "#ffffff", 7, op=0.2)
        d.path(pp, d.lingrad([(0, "#2a1810", 0.4), (1, "#2a1810", 0.05)], 0, 0, 1, 0) if sgn < 0 else d.lingrad([(0, "#2a1810", 0.05), (1, "#2a1810", 0.4)], 0, 0, 1, 0))
        d.end()
        d.path(pp, "none", INK, 4)
    # wall sconce + small framed photo on the left partition
    d.path("M70 150l40 6v60l-40 -2Z", "#5e3b26", INK, 3)
    d.path("M78 168l24 3v34l-24 -1Z", "#e8c896", INK, 2)
    d.path("M150 250h20v16h-20Z", BRASS, INK, 2)
    glow(d, 160, 230, 90, "#ffe6a8", 0.5)
    d.path("M140 226l40 0l-6 -26h-28Z", "#f4ead7", INK, 2.5)
    # back wall
    d.rect(200, 40, 880, 520, "#ead9b8", INK, 4)
    d.rect(200, 40, 880, 520, d.lingrad([(0, "#ffffff", 0.0), (1, "#5a3020", 0.18)]))
    # pegboard panel
    d.rect(260, 56, 760, 490, "#d8bc90", INK, 3)
    s = ""
    for yy in range(72, 540, 22):
        for xx in range(276, 1010, 22):
            s += "M%d %dh0.1" % (xx, yy)
    d.path(s, "none", "#8a6a48", 4.5, op=0.6)
    # a few empty peg hooks + brass hooks
    for (x, y) in ((360, 116), (480, 116), (620, 116), (760, 116), (900, 116)):
        d.path("M%d %dh14c6 0 8 10 2 12" % (x, y), "none", INK, 5)
        d.path("M%d %dh14c6 0 8 10 2 12" % (x, y), "none", "#d0d0c8", 2.5)
    # warm light from top-right lamp
    glow(d, 980, 40, 520, "#ffe6a8", 0.45)
    # top & middle shelves (clear surfaces) on brass brackets
    for (y, ) in ((262,), (418,)):
        d.rect(286, y, 708, 18, "#9a6a46", INK, 3)
        d.line("M290 %dh700" % (y + 4), 2.5, "#ffd8a8", 0.6)
        d.rect(286, y + 18, 708, 10, "#2a1810", op=0.22)
        for bxx in (330, 640, 950):
            d.path("M%d %dv34l24 -34Z" % (bxx, y + 18), BRASS, INK, 2.5)
    # booth header board w/ empty name plate + string lights
    d.rect(180, 8, 920, 40, WOOD_D, INK, 4)
    d.rect(540, 12, 200, 32, "#f4ead7", INK, 3, rx=4)
    d.rect(548, 18, 184, 20, "none", BRASS, 2, rx=3)
    s = "M200 56"
    for i in range(12):
        s += "Q%d 84 %d 56" % (236 + i * 73, 273 + i * 73)
    d.path(s, "none", INK, 2)
    for i in range(12):
        x = 236 + i * 73
        glow(d, x, 74, 26, "#ffe6a0", 0.6)
        d.circle(x, 72, 6, "#fff0c0", INK, 1.8)
    # floor
    planks(d, 560, 720, 640, "#9e6c48", 24, -200, 1480)
    # display table (platform) - clear top
    d.path(poly([(196, 586), (1084, 586), (1110, 618), (170, 618)]), "#b07c52", INK, 4)
    d.line("M210 592H1070", 2.5, "#ffd8a8", 0.6)
    d.rect(170, 618, 940, 70, "#8a5a3b", INK, 4)
    d.rect(170, 618, 940, 70, d.lingrad([(0, "#2a1810", 0.0), (1, "#2a1810", 0.3)]))
    for x in (380, 640, 900):
        d.rect(x - 50, 632, 100, 40, "#7a4c30", INK, 2.5)
        d.circle(x, 652, 5, BRASS, INK, 1.5)
    # tablecloth runner hanging front
    d.path(poly([(560, 618), (720, 618), (712, 690), (568, 690)]), "#a44f42", INK, 3)
    d.path("M576 680h128", "none", BRASS, 3)
    # side decor: a potted fern left, a coat stand right (outside shelf areas)
    d.rect(60, 560, 80, 100, "#b86a3a", INK, 4, rx=6)
    for a in range(-60, 70, 20):
        x2 = 100 + 90 * math.sin(math.radians(a)); y2 = 560 - 90 * math.cos(math.radians(a))
        d.path("M100 560Q%s %s %s %s" % (f(100 + 30 * math.sin(math.radians(a))), f(500), f(x2), f(y2)), "none", INK, 7)
        d.path("M100 560Q%s %s %s %s" % (f(100 + 30 * math.sin(math.radians(a))), f(500), f(x2), f(y2)), "none", "#6f8a5c", 4.5)
    d.rect(1180, 260, 12, 420, WOOD_D, INK, 3)
    d.path("M1150 690h72l-10 -20h-52Z", WOOD_D, INK, 3)
    d.path("M1186 270c-30 0 -40 20 -40 30M1186 270c30 0 40 20 40 30", "none", INK, 4)
    d.path(smooth([(1160, 290), (1210, 290), (1226, 420), (1200, 470), (1150, 460), (1146, 380)]), "#2f6f73", INK, 3)
    # bunting under the header board (palette pennants)
    bc = [ROSE, "#d9b25a", TEAL, SAGE, PLUM]
    d.path("M200 50Q640 74 1080 50", "none", INK, 2)
    for i in range(22):
        x = 214 + i * 40
        yy = 50 + 24 * (1 - ((x - 640) / 440.0) ** 2) * 0.5
        d.path("M%d %sl20 0l-10 22Z" % (x - 10, f(yy)), bc[i % 5], INK, 1.8)
    # left partition: Rosalind's framed photo (silhouette) + a hanging price-tag garland
    d.path("M70 300l64 8v84l-64 -6Z", BRASS, INK, 3)
    d.path("M78 310l48 6v66l-48 -4Z", "#e8d8b8", INK, 2)
    d.path("M84 380c2 -20 10 -28 18 -30c-8 -4 -8 -20 2 -22c10 0 12 14 4 22c10 2 16 12 16 32Z", "#8a6a5a", op=0.8)
    # floor left: basket of rolled maps & a hatbox beside the fern
    d.path("M150 700l10 -60h70l10 60Z", "#c9a070", INK, 3)
    s2 = ""
    for y in range(652, 700, 10):
        s2 += "M156 %dH234" % y
    d.path(s2, "none", WOOD_D, 1.6, op=0.5)
    for (x, a, c) in ((172, -14, PAPER), (190, -4, "#e8d0a0"), (208, 8, PAPER_D), (222, 16, "#f0e0c0")):
        d.begin(transform="rotate(%d %d 640)" % (a, x))
        d.rect(x - 6, 560, 12, 86, c, INK, 2, rx=5)
        d.ellipse(x, 560, 6, 3, shade(c, 0.2), INK, 1.5)
        d.end()
    # right: umbrella in the coat stand's foot + a little round stool
    d.path("M1236 690l-6 -150c0 -14 18 -14 18 0l-4 150Z", ROSE, INK, 2.5)
    d.path("M1239 540c0 -12 -14 -12 -14 -2", "none", INK, 3)
    # rug in front of the table
    rug(d, [(300, 700), (980, 700), (1020, 720), (260, 720)], "#6b4a6e", BRASS)
    shaft(d, [(1080, 0), (1180, 0), (700, 720), (520, 720)], "#fff0c0", 0.12)
    finish(d, 13, 0.36)
    return d


exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "scenes2.py")).read())
# round 3: richer layered scenes (override the earlier versions of the same ids)
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "scenes3.py")).read())
# round 4: painted value structure / lighting pass (override the earlier versions of the same ids)
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "scenes4.py")).read())


# round 5: every background gets an opaque base layer under the art, so anti-aliased seams and the
# few gaps between abutting shapes never let whatever is behind the TextureRect (title screen text,
# other UI) show through. Colours are the local mid-tones of each scene (top -> bottom).
BACKDROP = {
    "mall_interior": ("#f1dfb8", "#8a5e3e"), "storage_unit": ("#6a5a4c", "#4e4238"),
    "estate_attic": ("#8a6a4a", "#5e4430"), "thrift_store": ("#d8ccb6", "#8a6a48"),
    "office": ("#c9a77e", "#5e3b26"), "workshop": ("#c9a77e", "#5e3f2a"),
    "estate_house": ("#b8a184", "#7a5e44"), "diner": ("#d0b48e", "#9a7a58"),
    "antique_store": ("#c4a888", "#7a5a40"),
}


def backdrop(svg, k):
    top, bot = BACKDROP.get(k, ("#d8c09c", "#6e4c34"))
    grad = ('<linearGradient id="bgbase" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="%s"/>'
            '<stop offset="1" stop-color="%s"/></linearGradient>' % (top, bot))
    rect = '<rect width="1280" height="720" fill="url(#bgbase)"/>'
    i = svg.index(">", svg.index("<svg")) + 1
    if "<defs>" in svg:
        svg = svg.replace("<defs>", "<defs>" + grad, 1)
        j = svg.index("</defs>") + len("</defs>")
        return svg[:j] + rect + svg[j:]
    return svg[:i] + "<defs>" + grad + "</defs>" + rect + svg[i:]


import kit as K  # noqa: E402
PRE = globals().get("PRE", {})
POST = globals().get("POST", {})


def main(only):
    for k, fn in SCENES.items():
        if only and k not in only:
            continue
        K.HOOK = PRE.get(k)
        import light as L
        del L.LIGHTS[:]
        del L.GLOWS[:]
        d = fn()
        K.HOOK = None
        if k in POST:
            POST[k](d)
        s = backdrop(d.svg(), k)
        # The brush-stroke paint pass was judged to muddy the line art (critic, wave 2) — opt-in only.
        if os.environ.get("PAINT"):
            import paint
            s = paint.paint(s, k)
        with open(os.path.join(OUT, k + ".svg"), "w") as fh:
            fh.write(s)
        print(k, len(s), "OVER 60K" if len(s) > 60000 else "")


if __name__ == "__main__":
    main(sys.argv[1:])
    import paint
    paint.cleanup()
