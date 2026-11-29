"""P6 Swapline pickup backgrounds (1280x720), painted in the same kit as art/backgrounds (P2's round-4
lighting toolkit, used read-only): one dominant golden-hour light, cool shadow masses, haze, grain.

  porch.svg       a seller's front porch: clapboard house, screen door, lit window, rocker, plants, steps
  lot.svg         strip-mall parking lot: storefronts, cart corral, light pole, the seller's open hatchback
  lot_empty.svg   the same lot with nobody there (no-shows)
  lobby.svg       apartment-building lobby: brass mailboxes, radiator, tiled floor, stairs, glass entry door

Layout contract (pickup scene, swap_pickup.gd): the seller bust stands at the LEFT (x 0-420), choice cards in
the middle column, the piece sits on a surface on the RIGHT:
  porch: bench top  y=474, x 860-1150     lot: trunk floor y=468, x 830-1130     lobby: bench top y=478, x 860-1150
Keep the lower 160 px calm (dialogue box).

Run: python3 scenes/venues/online/_src/pickup_bgs.py
"""
import math
import os
import random
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", "..", "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "art", "characters", "_src"))
sys.path.insert(0, os.path.join(ROOT, "art", "backgrounds", "_src"))
from props import *  # noqa: F401,F403,E402
import props as P  # noqa: E402
import kit as K  # noqa: E402
import light as L  # noqa: E402
from kit import KDoc, sm, dots, poly, CREAM, OXBLOOD, FOREST, NAVY, TAN, MUSTARD  # noqa: E402

OUT = os.path.normpath(os.path.join(HERE, "..", "art", "pickup"))


def clouds_band(d, rr, items, body="#e8a08a", lit="#ffe2b0"):
    for (cx, cy, w, h) in items:
        b = "M%d %dq%d %d %d %dq%d %d %d %dq%d %d %d %dz" % (cx - w / 2, cy, w * 0.2, -h * 1.4, w * 0.5, -h * 0.9,
                                                             w * 0.25, -h * 0.4, w * 0.5, h * 0.4, -w * 0.5, h * 0.9, -w, h * 0.5)
        d.path(b, body, op=0.7)
        d.path("M%d %dq%d %d %d %d" % (cx - w / 2 + 10, cy + 4, w * 0.5, h * 0.6, w - 20, -h * 0.35), "none", lit, 3, 0.8)


# =========================================================================================== PORCH
def porch():
    K.SUN = 1
    d = KDoc(1280, 720)
    # ---- sky + yard at the far left (beyond the porch post)
    d.rect(0, 0, 1280, 470, d.lingrad([(0, "#f2b07a"), (0.6, "#ffd9a0"), (1, "#ffeccc")]))
    L.bloom(d, 40, 300, 260, "#fff6d8", 0.9, "#ffb860", 0.5)
    clouds_band(d, None, ((60, 90, 260, 24), (120, 190, 200, 16)))
    hills(d, 380, "#d9a888", 20, 4, 90, x0=-40, x1=240, bottom=480)
    P.tree(d, 70, 420, 1.3, "#8fa070", seed=3, outline=True)
    # picket fence in the yard
    pk = ""
    for x in range(-10, 190, 22):
        pk += "M%d 470V418l8 -10l8 10V470Z" % x
    d.path(pk, "#f4ead7", INK, 2.2)
    d.path("M-10 430H190M-10 456H190", "none", "#d8c8a8", 5)
    L.haze(d, 0, 0, 240, 480, "#ffe0a8", 0.55, 40, 320, 300)
    # ---- the house wall: clapboard (sage), in warm low sun from the left
    WX = 170
    d.rect(WX, 0, 1280 - WX, 474, "#9fb7a2")
    cb = ""
    hl = ""
    for y in range(-6, 474, 24):
        cb += "M%d %dH1280v6H%dZ" % (WX, y + 18, WX)
        hl += "M%d %dH1280" % (WX, y + 17)
    d.path(cb, "#7e9a86", op=0.85)
    d.path(hl, "none", "#d8ead8", 1.6, 0.6)
    L.strokes(d, WX, 0, 1280, 470, "#6a8a76", seed=5, n=30, op=0.08)
    # corner trim + soffit shadow at the top
    d.rect(WX - 8, 0, 26, 474, "#f4ead7", INK, 3)
    d.rect(WX, 0, 1110, 46, d.lingrad([(0, L.DEEP, 0.55), (1, L.DEEP, 0)]))
    d.path("M%d 34H1280" % WX, "none", INK, 2, 0.4)
    # ---- the big front window (lit lamp inside, lace curtains)
    wx, wy, ww, wh = 280, 110, 250, 230
    d.rect(wx - 22, wy - 22, ww + 44, wh + 44, "#f4ead7", INK, 3.5)
    d.rect(wx - 30, wy + wh + 14, ww + 60, 18, "#f4ead7", INK, 3)
    d.rect(wx, wy, ww, wh, d.lingrad([(0, "#5a3e3a"), (1, "#3a2a2c")]))
    L.bloom(d, wx + 170, wy + 120, 120, "#ffe4a0", 0.8, "#ffb860", 0.4)
    # lamp silhouette + bookshelf inside
    d.path(poly([(wx + 150, wy + 96), (wx + 196, wy + 96), (wx + 206, wy + 130), (wx + 140, wy + 130)]), "#ffd890", INK, 2)
    d.path("M%d %dv70M%d %dh36" % (wx + 173, wy + 130, wx + 155, wy + 200), "none", INK, 3)
    d.rect(wx + 14, wy + 120, 90, 110, "#4a2e26")
    d.path("M%d %dh90M%d %dh90" % (wx + 14, wy + 156, wx + 14, wy + 192), "none", "#2a1a16", 4)
    for i, c in enumerate((OXBLOOD, MUSTARD, NAVY, FOREST, TAN, PLUM)):
        d.rect(wx + 18 + i * 13, wy + 128, 10, 26, c, op=0.8)
    # lace curtains, sashes
    for side in (0, 1):
        x0 = wx if side == 0 else wx + ww - 70
        d.path(sm([(x0, wy, 'c'), (x0 + 70, wy, 'c'), (x0 + 50 if side == 0 else x0 + 70, wy + 120),
                   (x0 + 60 if side == 0 else x0 + 10, wy + wh, 'c'), (x0 if side == 0 else x0 + 70, wy + wh, 'c')]),
               "#fbf3e4", INK, 2, 0.85)
    d.path("M%d %dV%dM%d %dH%d" % (wx + ww / 2, wy, wy + wh, wx, wy + wh / 2, wx + ww), "none", "#f4ead7", 9)
    d.rect(wx, wy, ww, wh, "none", INK, 3)
    d.path(poly([(wx + 20, wy + wh), (wx + 110, wy), (wx + 150, wy), (wx + 60, wy + wh)]), "#ffffff", op=0.12)
    # flower box under the window
    d.rect(wx - 10, wy + wh + 32, ww + 20, 40, "#b85c38", INK, 3)
    d.path("M%d %dH%d" % (wx - 10, wy + wh + 44, wx + ww + 10), "none", "#d97a52", 3, 0.8)
    rr = random.Random(9)
    fl = []
    for i in range(16):
        fl.append((wx + rr.uniform(0, ww), wy + wh + 30 - rr.uniform(0, 26)))
    d.path("".join("M%d %dq%d %d %d %d" % (x, wy + wh + 34, rr.uniform(-8, 8), -14, x - x + rr.uniform(-6, 6), y - wy - wh - 34)
                   for x, y in fl), "none", "#5f8a5a", 3)
    dots(d, fl[::2], "#e8735a", 12)
    dots(d, fl[1::2], "#f4d06a", 10)
    dots(d, fl, "#fff4d0", 3)
    # ---- the front door with a screen door, sidelight, porch light, house number, mailbox
    dx, dy, dw, dh = 610, 120, 170, 354
    d.rect(dx - 24, dy - 24, dw + 48, dh + 24, "#f4ead7", INK, 3.5)
    d.rect(dx, dy, dw, dh, "#2f6f73", INK, 3)
    for (px, py, pw, ph) in ((dx + 20, dy + 24, 130, 120), (dx + 20, dy + 170, 56, 160), (dx + 94, dy + 170, 56, 160)):
        d.rect(px, py, pw, ph, "#24575a", INK, 2)
        d.path("M%d %dh%d" % (px + 4, py + 4, pw - 8), "none", "#5a9a9c", 2, 0.7)
    d.rect(dx + 30, dy + 34, 110, 100, "#f2d29a", INK, 2)
    d.path("M%d %dv100M%d %dh110" % (dx + 85, dy + 34, dx + 30, dy + 84), "none", "#24575a", 4)
    d.circle(dx + dw - 22, dy + 200, 7, BRASS, INK, 2)
    # screen door ajar in front (aluminium frame, mesh)
    sd = [(dx - 6, dy - 4), (dx + 120, dy + 10), (dx + 120, dy + dh - 6), (dx - 6, dy + dh)]
    d.path(poly(sd), "#c8d0d0", INK, 3, 0.22)
    d.path(poly(sd), "none", "#d8dede", 7)
    d.path(poly(sd), "none", INK, 2)
    d.path("M%d %dL%d %d" % (dx - 6, dy + 200, dx + 120, dy + 196), "none", "#d8dede", 7)
    # house number plaque (blank tiles) + mailbox
    d.rect(dx + dw + 36, dy + 20, 30, 70, "#f4ead7", INK, 2.4, rx=4)
    for k in range(3):
        d.rect(dx + dw + 42, dy + 28 + k * 21, 18, 16, "#2f6f73", INK, 1.4, rx=2)
    d.path(sm([(dx + dw + 30, dy + 120, 'c'), (dx + dw + 90, dy + 120, 'c'), (dx + dw + 90, dy + 160, 'c'), (dx + dw + 30, dy + 160, 'c')]), "#3a3a40", INK, 3)
    d.path("M%d %dh60" % (dx + dw + 30, dy + 130), "none", "#5a5a64", 3)
    d.rect(dx + dw + 80, dy + 96, 6, 34, "#b84a3a", INK, 1.6)
    # porch light with glow
    d.rect(dx + dw + 112, dy + 30, 34, 52, INK)
    d.rect(dx + dw + 116, dy + 34, 26, 44, "#ffe6a8")
    L.bloom(d, dx + dw + 129, dy + 56, 90, "#fff2c8", 0.7, "#ffc870", 0.3)
    # hanging fern + wind chime from the porch ceiling
    d.path("M1060 0V70M1040 70h40", "none", INK, 2)
    K.plant(d, 1060, 120, 1.5, pot="#c46a5a", leaf="#5f8a5a", seed=4, trailing=True)
    d.path("M560 0V40", "none", INK, 2)
    d.circle(560, 44, 8, BRASS, INK, 2)
    for k, ln in enumerate((40, 56, 48, 62)):
        x = 548 + k * 8
        d.path("M%d 50V%d" % (x, 50 + ln), "none", "#c8c4bb", 4)
        d.path("M%d 50V%d" % (x, 50 + ln), "none", INK, 1, 0.5)
    # sun patch thrown across the wall through the posts + long cast shadows of the posts
    L.patch(d, [(WX, 140), (560, 170), (560, 474), (WX, 474)], (WX, 300), (560, 300), L.WARM, 0.35, L.HOT, 0.2)
    for x in (430, 900):
        L.fade_poly(d, [(x, 0), (x + 40, 0), (x + 140, 474), (x + 90, 474)], L.COOL, (x, 0), (x + 120, 474), 0.22, 0.1)
    # ---- porch floor (painted boards receding) + skirt
    K.plank_floor(d, 474, 720, 820, cols=("#9a7a5a", "#a68462", "#8e6e50"), seed=8, k=0.42, bw=90)
    d.rect(0, 470, 1280, 10, "#6e5238")
    d.path("M0 474H1280", "none", INK, 3)
    L.patch(d, [(0, 480), (700, 480), (520, 720), (0, 720)], (0, 560), (620, 560), L.WARM, 0.3, L.HOT, 0.18)
    # welcome mat
    d.path(poly([(600, 520), (800, 520), (830, 582), (574, 582)]), "#8a7a4a", INK, 3)
    d.path(poly([(612, 528), (790, 528), (814, 574), (588, 574)]), "none", "#b8a06a", 3, 0.8)
    # ---- rocking chair at the far left (behind the seller's shoulder) + basket of 'free' stuff
    rc = "#f4ead7"
    d.path("M60 640C120 668 220 668 300 640", "none", INK, 12)
    d.path("M60 640C120 668 220 668 300 640", "none", "#d8c8a8", 7)
    for x in (110, 250):
        d.path("M%d 650L%d 470" % (x, x + 10), "none", INK, 12)
        d.path("M%d 650L%d 470" % (x, x + 10), "none", rc, 7)
    d.path(poly([(96, 560), (270, 560), (262, 590), (104, 590)]), rc, INK, 3)
    d.path("M120 470V350M240 470V350M116 360H246M116 400H246M116 440H246", "none", INK, 11)
    d.path("M120 470V350M240 470V350M116 360H246M116 400H246M116 440H246", "none", rc, 6)
    d.path(poly([(112, 534), (262, 534), (256, 566), (116, 566)]), "#c46a5a", INK, 2.5)
    # box of "garage sale" odds by the door
    K.box3(d, 470, 470, 100, 66, 14, "#c9a06a", seed=3, side=1, grain=False)
    d.path("M470 470l18 -26h64l18 26", "#d8b47a", INK, 2.4)
    K.vessel(d, 494, 470, 0.8, "jug", "#9fbfa8", rng=random.Random(2)) if hasattr(K, "vessel") else None
    # ---- the wicker bench where the seller set the piece (right)
    BX0, BX1, BY = 846, 1166, 474
    L.fade_poly(d, [(BX0 + 20, 590), (BX1, 590), (BX1 + 140, 660), (BX0 + 120, 660)], L.DEEP, (BX0, 590), (BX1 + 120, 660), 0.4, 0.05)
    d.path(poly([(BX0, BY), (BX1, BY), (BX1 + 10, BY + 26), (BX0 - 10, BY + 26)]), "#d9b47a", INK, 3)
    weave = ""
    for x in range(BX0, BX1, 14):
        weave += "M%d %dl7 26" % (x, BY)
    d.path(weave, "none", "#a8824a", 2, 0.8)
    d.path(poly([(BX0 - 6, BY + 26), (BX1 + 6, BY + 26), (BX1, BY + 60), (BX0, BY + 60)]), "#c9a06a", INK, 3)
    d.path("M%d %dH%d" % (BX0 + 4, BY + 3, BX1 - 4), "none", "#fff0c0", 3, 0.8)
    for x in (BX0 + 14, BX1 - 26):
        d.rect(x, BY + 60, 14, 54, "#a8824a", INK, 2.5)
    # porch posts + railing: left post frames the seller, right post at the edge
    for x in (176, 1236):
        d.rect(x - 20, 0, 40, 480, "#f4ead7", INK, 3.5)
        d.rect(x + 8, 0, 10, 480, "#d8c8a8")
        d.rect(x - 28, 440, 56, 40, "#efe2c4", INK, 3)
    rail = ""
    for x in range(1196, 1290, 22):
        rail += "M%d 474V380h10V474Z" % x
    d.path(rail, "#f4ead7", INK, 2)
    d.rect(1180, 370, 100, 14, "#f4ead7", INK, 2.5)
    # ---- lighting: golden-hour grade, cool right side, motes
    L.side_shade(d, 900, 1280, 0, 720, L.COOL, 0.32, from_left=False)
    d.rect(0, 600, 1280, 120, d.lingrad([(0, L.DEEP, 0), (1, L.DEEP, 0.4)]))
    L.motes(d, 12, [(180, 120), (620, 160), (620, 470), (180, 470)], 26, "#fff3cf", 0.7)
    L.finish(d, 41, light=(80, 300), r=1100, wop=0.2, cop=0.26, vig=0.45, vcx=640, vcy=340, bottom=0.18)
    return d


# =========================================================================================== LOT
def store(d, x, y, w, h, awning, emblem, seed):
    d.rect(x, y, w, h, "#d9c4a4", INK, 3)
    K.brick_wall(d, x + 3, y + 3, w - 6, 40, "#b8735a", seed=seed, bw=30, bh=12, op=0.9)
    # sign band (blank panel + emblem)
    d.rect(x + 20, y + 8, w - 40, 30, "#f4ead7", INK, 2.4, rx=4)
    emblem(d, x + w / 2, y + 23)
    # striped awning
    aw = poly([(x - 4, y + 50), (x + w + 4, y + 50), (x + w + 14, y + 92), (x - 14, y + 92)])
    d.path(aw, awning)
    s = ""
    for k in range(0, int(w), 36):
        s += poly([(x + k, y + 50), (x + k + 18, y + 50), (x + k + 18 + 10 * (k / w - 0.5), y + 92), (x + k + 10 * (k / w - 0.5), y + 92)])
    d.path(s, "#f4ead7", op=0.85)
    d.path(aw, "none", INK, 3)
    scal = "".join("M%d %da9 9 0 0 0 18 0" % (x - 14 + k, y + 92) for k in range(0, int(w) + 20, 18))
    d.path(scal, awning, INK, 2)
    # windows (warm interior with shelving shapes) + door
    gl = d.lingrad([(0, "#ffd890"), (1, "#c88a5a")])
    d.rect(x + 14, y + 104, w * 0.56, h - 116, gl, INK, 3)
    rr = random.Random(seed)
    for k in range(3):
        yy = y + 128 + k * 34
        d.path("M%d %dh%d" % (x + 18, yy, w * 0.56 - 8), "none", "#8a5a3b", 4, 0.7)
        for j in range(int(w * 0.56 / 16)):
            d.rect(x + 20 + j * 16, yy - rr.uniform(10, 22), 10, 10, rr.choice([ROSE, TEAL, MUSTARD, SAGE, PLUM]), op=0.6)
    d.path(poly([(x + 24, y + h - 12), (x + 70, y + 104), (x + 100, y + 104), (x + 54, y + h - 12)]), "#ffffff", op=0.18)
    d.rect(x + w * 0.66, y + 104, w * 0.26, h - 104, "#3e5a66", INK, 3)
    d.rect(x + w * 0.66 + 8, y + 112, w * 0.26 - 16, h - 130, d.lingrad([(0, "#ffe0a0"), (1, "#a86a4a")]), INK, 2)
    d.path("M%d %dh14" % (x + w * 0.66 + 10, y + 104 + (h - 104) / 2), "none", "#c9c4bb", 4)


def em_shirt(d, x, y):
    d.path("M%d %dl-14 6l4 8l6 -3v10h16v-10l6 3l4 -8l-14 -6c-2 4 -6 4 -8 0z" % (x - 4, y - 10), TEAL, INK, 1.6)
    d.path("M%d %dl6 -4l6 4" % (x - 6, y - 14), "none", INK, 1.6)


def em_cart(d, x, y):
    d.path("M%d %dh6l5 14h16l4 -10h-23" % (x - 16, y - 9), "none", ROSE, 3)
    dots(d, [(x - 2, y + 9), (x + 10, y + 9)], INK, 5)


def em_donut(d, x, y):
    d.circle(x, y, 11, "#e8a86a", INK, 1.6)
    d.circle(x, y, 11, "none", "#e88aa8", 5)
    d.circle(x, y, 4, "#f4ead7", INK, 1.4)
    dots(d, [(x - 6, y - 4), (x + 4, y - 7), (x + 7, y + 3)], "#f4ead7", 2.4)


def hatchback(d, x, y):
    """Rear 3/4 of a small hatchback, tailgate up, at bottom-centre (x, y) = rear bumper ground line."""
    body = "#8e3a42"
    dark = "#6a2a30"
    # shadow under the car
    L.fade_poly(d, [(x - 230, y), (x + 260, y), (x + 360, y + 60), (x - 160, y + 60)], L.DEEP, (x, y), (x + 200, y + 60), 0.55, 0.1)
    # side panel receding to the right
    d.path(poly([(x + 190, y - 40), (x + 330, y - 120), (x + 340, y - 260), (x + 200, y - 250)]), dark, INK, 3)
    d.path(poly([(x + 200, y - 210), (x + 330, y - 230), (x + 334, y - 260), (x + 204, y - 250)]), "#3e5a66", INK, 2)
    d.circle(x + 270, y - 70, 40, "#2a2a2e", INK, 3)
    d.circle(x + 270, y - 70, 18, "#8a8e94", INK, 2)
    # rear body
    rb = [(x - 210, y - 30), (x + 200, y - 30), (x + 206, y - 250), (x + 170, y - 300), (x - 180, y - 300), (x - 216, y - 250)]
    d.path(poly(rb), body, INK, 3.5)
    d.path(poly([(x - 216, y - 250), (x + 206, y - 250), (x + 200, y - 220), (x - 212, y - 220)]), "#a84a52")
    # open cargo bay (dark interior, carpet floor = surface for the item)
    bay = [(x - 172, y - 120), (x + 162, y - 120), (x + 170, y - 284), (x - 166, y - 284)]
    d.path(poly(bay), "#2a2224", INK, 3)
    d.path(poly([(x - 150, y - 252), (x + 146, y - 252), (x + 120, y - 196), (x - 126, y - 196)]), "#3a3034")
    d.path(poly([(x - 172, y - 120), (x + 162, y - 120), (x + 132, y - 200), (x - 140, y - 200)]), "#4a4044", INK, 2)
    d.path("M%d %dH%d" % (x - 168, y - 124, x + 158), "none", "#6a6064", 3)
    # back seat silhouettes + a blanket
    d.path(sm([(x - 130, y - 200), (x - 120, y - 250), (x - 10, y - 252), (x - 4, y - 200)]), "#4a3a40", INK, 2)
    d.path(sm([(x + 6, y - 200), (x + 12, y - 252), (x + 120, y - 250), (x + 128, y - 200)]), "#4a3a40", INK, 2)
    d.path(sm([(x + 40, y - 200), (x + 60, y - 236), (x + 120, y - 230), (x + 132, y - 200)]), "#4f6b8a", INK, 2)
    # tailgate lifted
    tg = [(x - 196, y - 300), (x + 186, y - 300), (x + 170, y - 410), (x - 180, y - 410)]
    d.path(poly(tg), body, INK, 3.5)
    d.path(poly([(x - 150, y - 316), (x + 140, y - 316), (x + 128, y - 390), (x - 138, y - 390)]), "#3e5a66", INK, 2.5)
    d.path(poly([(x - 120, y - 320), (x - 60, y - 388), (x - 30, y - 388), (x - 90, y - 320)]), "#ffffff", op=0.2)
    d.path("M%d %dH%d" % (x - 178, y - 406, x + 168), "none", "#c86068", 3, 0.8)
    # gas struts
    d.path("M%d %dL%d %dM%d %dL%d %d" % (x - 166, y - 280, x - 176, y - 330, x + 160, y - 280, x + 168, y - 330), "none", "#9a9aa4", 5)
    # tail lights, bumper, plate
    for tx in (x - 206, x + 168):
        d.rect(tx, y - 140, 36, 60, "#e8735a", INK, 2.5, rx=6)
        d.rect(tx + 6, y - 132, 24, 20, "#ffb0a0", op=0.7)
    d.rect(x - 226, y - 48, 450, 34, "#3a3a40", INK, 3, rx=8)
    d.rect(x - 56, y - 104, 112, 40, "#f4ead7", INK, 2.5, rx=4)
    d.path("M%d %dh80M%d %dh80" % (x - 40, y - 90, x - 40, y - 78), "none", "#2f6f73", 5, 0.8)
    # rim light on the left edges (sun from the left)
    d.path("M%d %dL%d %dL%d %d" % (x - 212, y - 40, x - 216, y - 250, x - 180, y - 300), "none", K.RIM, 3, 0.7)


def lot(empty=False):
    K.SUN = 1
    d = KDoc(1280, 720)
    HZ = 300
    d.rect(0, 0, 1280, HZ + 40, d.lingrad([(0, "#7a5a7a"), (0.35, "#d0807a"), (0.7, "#f6b27a"), (1, "#ffe2a8")]))
    L.bloom(d, 120, 250, 300, "#fff6d8", 0.95, "#ffb860", 0.55)
    d.circle(120, 250, 30, "#fffbea")
    clouds_band(d, None, ((360, 60, 460, 28), (900, 40, 380, 22), (700, 130, 300, 16), (1120, 120, 260, 14)), "#9a6a8a", "#ffc890")
    hills(d, 220, "#c88a84", 16, 11, 150, bottom=320)
    # ---- strip mall facade across the back
    FY = 120
    d.rect(0, FY - 24, 1280, 24, "#8a5a4a", INK, 3)
    d.path("M0 %dH1280" % (FY - 16), "none", "#c47a5a", 4, 0.8)
    stores = [(10, 300, "#2f6f73", em_shirt, 1), (320, 330, "#b8483c", em_cart, 2), (660, 280, "#6b4a6e", em_donut, 3),
              (950, 320, "#c9a24a", em_shirt, 4)]
    for (x, w, aw, em, s) in stores:
        store(d, x, FY, w, 230, aw, em, s)
    d.rect(0, FY + 230, 1280, 14, "#b8a690", INK, 2)     # sidewalk curb
    # facade in the sun's raking light: cool on the right
    L.side_shade(d, 640, 1280, FY - 24, FY + 244, L.COOL, 0.3, from_left=False)
    L.haze(d, 0, 0, 1280, FY + 250, "#ffd8a0", 0.35, 120, 260, 700)
    # ---- asphalt lot
    G0 = FY + 244
    g = d.lingrad([(0, "#9a8478"), (0.4, "#6e625e"), (1, "#3e3438")], user=(0, G0, 0, 720))
    d.rect(0, G0, 1280, 720 - G0, g)
    rr = random.Random(5)
    d.path("".join("M%d %dh.5" % (rr.uniform(0, 1280), rr.uniform(G0, 720)) for _ in range(500)), "none", "#a89a90", 2.2, 0.5)
    # parking stripes (perspective, VP above centre)
    VX, VY = 700, 60
    st = ""
    for k in range(-6, 9):
        x0 = VX + k * 170
        t0 = (G0 + 10 - VY) / (720 - VY)
        st += "M%d %dL%d %d" % (VX + (x0 - VX) * t0, G0 + 10, x0, 720)
    d.path(st, "none", "#f0e2b8", 6, 0.6)
    d.path("M0 %dH1280" % (G0 + 60), "none", "#f0e2b8", 4, 0.35)
    # cracks, patch, oil stain, puddle
    d.path("M140 640l30 -40l-6 -20l24 -30M560 560l40 -24l30 6l40 -30M980 700l20 -30l30 -10", "none", "#2a2226", 2.2, 0.6)
    d.ellipse(600, 650, 80, 16, "#2a2226", op=0.35)
    d.path(sm([(320, 600), (420, 590), (500, 606), (430, 620), (340, 618)]), "#e8b08a", op=0.6)
    # ---- shopping cart corral + light pole + a parked car in the distance
    d.path("M60 %dh220M60 %dh220M60 %dv-50M280 %dv-50" % (G0 + 40, G0 + 10, G0 + 40, G0 + 40), "none", "#c9c4bb", 5)
    d.path("M60 %dh220" % (G0 - 10), "none", "#b84a3a", 6)
    for k in range(3):
        cx = 90 + k * 40
        d.path("M%d %dh60l-8 30h-46z" % (cx, G0 - 4), "none", "#a8aab0", 2.4)
        d.path("M%d %dl10 -12" % (cx, G0 - 4), "none", "#a8aab0", 3)
    # distant parked car (centre-left, silhouetted)
    d.path(sm([(440, G0 + 50, 'c'), (444, G0 + 16), (480, G0 - 6), (560, G0 - 8), (600, G0 + 14), (610, G0 + 50, 'c')]), "#4f6b8a", INK, 3)
    d.path(poly([(486, G0 + 2), (552, G0 + 0), (574, G0 + 16), (474, G0 + 18)]), "#9ab0c0", INK, 2)
    d.circle(476, G0 + 50, 12, "#2a2a2e", INK, 2)
    d.circle(580, G0 + 50, 12, "#2a2a2e", INK, 2)
    L.fade_poly(d, [(440, G0 + 52), (612, G0 + 52), (760, G0 + 80), (560, G0 + 82)], L.DEEP, (520, G0 + 52), (700, G0 + 80), 0.45, 0.05)
    # light pole (right) with a bin at its foot
    d.rect(1196, 30, 14, G0 + 120, "#5a5e64", INK, 2.4)
    d.path("M1203 34h-70", "none", "#5a5e64", 8)
    d.path(poly([(1120, 30), (1150, 30), (1146, 44), (1124, 44)]), "#3a3a40", INK, 2)
    d.rect(1170, G0 + 96, 60, 70, "#3f5a45", INK, 3, rx=6)
    d.path("M1176 %dh48" % (G0 + 110), "none", "#2a3a2e", 4)
    L.fade_poly(d, [(1196, G0 + 160), (1210, G0 + 160), (1600, G0 + 360), (1560, G0 + 380)], L.DEEP, (1200, G0 + 160), (1500, G0 + 360), 0.4, 0.05)
    # ---- the seller's hatchback, tailgate up (surface: trunk floor y=468, x 830-1130)
    if not empty:
        hatchback(d, 980, 590)
    else:
        # an empty bay with the oil stain where a car usually sits
        d.ellipse(980, 600, 160, 26, "#2a2226", op=0.3)
        d.path("M900 560l40 -20l60 6", "none", "#2a2226", 2, 0.5)
    # long sun shadows from the left (pole, cart corral)
    L.fade_poly(d, [(280, G0 + 40), (290, G0 + 40), (900, G0 + 140), (880, G0 + 150)], L.DEEP, (280, G0 + 40), (880, G0 + 145), 0.25, 0.0)
    L.patch(d, [(0, G0 + 20), (700, G0 + 20), (420, 720), (0, 720)], (0, 500), (600, 500), L.WARM, 0.28, L.HOT, 0.14)
    d.rect(0, 600, 1280, 120, d.lingrad([(0, L.DEEP, 0), (1, L.DEEP, 0.4)]))
    L.motes(d, 17, [(0, 120), (700, 120), (700, 400), (0, 400)], 24, "#fff3cf", 0.6)
    L.finish(d, 43, light=(120, 260), r=1200, wop=0.22, cop=0.3, vig=0.45, vcx=640, vcy=340, bottom=0.2)
    return d


# =========================================================================================== LOBBY
def lobby():
    K.SUN = 1
    d = KDoc(1280, 720)
    FY = 480
    # ---- back wall: two-tone (dado panelling below, warm paint above), crown moulding
    d.rect(0, 0, 1280, FY, "#d8b98a")
    L.strokes(d, 0, 0, 1280, 300, "#c4a070", seed=3, n=36, op=0.1)
    d.rect(0, 300, 1280, FY - 300, "#6a7a5a", INK, 2)
    pan = ""
    for x in range(20, 1280, 130):
        pan += "M%d 320h100v140h-100Z" % x
    d.path(pan, "none", "#53624a", 4)
    d.path(pan, "none", "#8a9a76", 1.6, 0.6)
    d.rect(0, 292, 1280, 12, "#efe2c4", INK, 2.4)
    d.rect(0, 0, 1280, 30, "#efe2c4", INK, 2.4)
    d.path("M0 34H1280", "none", INK, 2, 0.4)
    # ---- glass entry door on the left: the low sun pours in
    ex, ew = 40, 220
    d.rect(ex - 16, 40, ew + 32, FY - 40, "#5e3b26", INK, 3)
    d.rect(ex, 56, ew, FY - 56, d.lingrad([(0, "#ffe6b0"), (1, "#f6b27a")]), INK, 2.5)
    d.path("M%d 56V%dM%d 200H%d" % (ex + ew / 2, FY, ex, ex + ew), "none", "#5e3b26", 10)
    # street outside: tree + parked car shapes, faded by glare
    P.tree(d, ex + 60, 330, 0.9, "#a0b07a", seed=8, outline=False)
    d.path(sm([(ex + 110, 400, 'c'), (ex + 116, 370), (ex + 160, 356), (ex + 210, 370), (ex + 220, 400, 'c')]), "#c4706a", op=0.6)
    L.bloom(d, ex + 110, 200, 200, "#fff8e0", 0.85, "#ffd080", 0.45)
    d.rect(ex + 6, 70, 30, 120, "#ffffff", op=0.25)
    # transom with blank brass numerals plaque
    d.rect(ex + 40, 12, 140, 22, BRASS, INK, 2)
    # ---- the door's light: a big parallelogram on the floor and on the wall
    L.patch(d, [(ex + ew, FY), (ex, FY), (ex + 260, 720), (ex + 640, 720)], (ex + 100, FY), (ex + 400, 720), L.WARM, 0.45, L.HOT, 0.3)
    # ---- wall of brass mailboxes (centre-left, behind the seller's head)
    mx, my, mw, mh = 300, 96, 300, 180
    d.rect(mx - 10, my - 10, mw + 20, mh + 20, "#5e3b26", INK, 3)
    cols, rows = 6, 4
    cw_, ch_ = mw / cols, mh / rows
    boxes = ""
    knobs = []
    for i in range(cols):
        for j in range(rows):
            bx, by = mx + i * cw_ + 3, my + j * ch_ + 3
            boxes += "M%d %dh%dv%dh%dZ" % (bx, by, cw_ - 6, ch_ - 6, -(cw_ - 6))
            knobs.append((bx + cw_ - 16, by + ch_ / 2))
    d.path(boxes, BRASS, INK, 2)
    d.path(boxes.replace("Z", ""), "none", "#ead08a", 1.4, 0.7)
    dots(d, knobs, "#7a5a2a", 6)
    d.path("".join("M%d %dh16" % (k[0] - 26, k[1] - 6) for k in knobs), "none", "#f4ead7", 4)
    # a stuffed box with flyers poking out
    d.path(poly([(mx + 2 * cw_ + 8, my + ch_ + 2), (mx + 2 * cw_ + 40, my + ch_ - 14), (mx + 2 * cw_ + 44, my + ch_ + 6)]), "#f4ead7", INK, 1.6)
    # ---- bulletin board with flyers (no text: shapes + tear-off tabs)
    bbx, bby = 650, 90
    d.rect(bbx, bby, 200, 150, "#c8955a", INK, 3)
    d.rect(bbx + 8, bby + 8, 184, 134, "#b07a44")
    dots(d, [(bbx + 30 + (k * 53) % 150, bby + 30 + (k * 37) % 100) for k in range(14)], "#9a6a3a", 4)
    for (fx, fy, fw, fh, col, rot) in ((bbx + 16, bby + 16, 60, 74, "#f4ead7", -4), (bbx + 86, bby + 20, 52, 64, "#ffe08a", 3),
                                       (bbx + 140, bby + 30, 46, 58, "#cfe6ee", -2), (bbx + 40, bby + 90, 70, 44, "#f6c0b0", 2)):
        d.begin(transform="rotate(%d %d %d)" % (rot, fx + fw / 2, fy))
        d.rect(fx, fy, fw, fh, col, INK, 1.6)
        d.path("M%d %dh%dM%d %dh%d" % (fx + 6, fy + 12, fw - 12, fx + 6, fy + 22, fw - 20), "none", INK, 2, 0.4)
        d.circle(fx + fw / 2, fy + 4, 3, ROSE, INK, 1)
        d.end()
    tabs = "".join("M%d %dv14" % (bbx + 92 + k * 7, bby + 84) for k in range(6))
    d.path(tabs, "none", INK, 1.2, 0.5)
    # ---- wall sconces with glow
    for x in (620, 1040):
        L.bloom(d, x, 150, 90, "#fff0c8", 0.6, "#ffc870", 0.3)
        d.path(poly([(x - 16, 130), (x + 16, 130), (x + 12, 160), (x - 12, 160)]), "#f6e2b0", INK, 2)
        d.rect(x - 6, 160, 12, 14, BRASS, INK, 1.6)
    # ---- stairs + banister on the right going up out of frame
    sx = 1000
    st = ""
    for k in range(9):
        y = FY - k * 34
        st += "M%d %dh%dv-34h-%dZ" % (sx + k * 30, y, 300 - k * 30, 300 - k * 30)
    d.path(st, "#8a5a3b", INK, 2.4)
    d.path("".join("M%d %dh%d" % (sx + k * 30, FY - k * 34 - 32, 300 - k * 30) for k in range(9)), "none", K.RIM, 2, 0.5)
    d.path("M%d %dL1280 120" % (sx - 20, FY - 120), "none", INK, 14)
    d.path("M%d %dL1280 120" % (sx - 20, FY - 120), "none", "#6a4229", 9)
    bal = "".join("M%d %dV%d" % (sx + k * 30 + 10, FY - k * 34 - 30, FY - 120 - k * 30 + 4) for k in range(0, 9))
    d.path(bal, "none", INK, 6)
    d.path(bal, "none", "#efe2c4", 3)
    d.rect(sx - 34, FY - 150, 30, 150, "#6a4229", INK, 3)
    d.circle(sx - 19, FY - 158, 14, "#7a4a2c", INK, 3)
    # ---- radiator under the mailboxes + potted ficus between
    rx0 = 330
    d.rect(rx0, 380, 220, 96, "#e6dcc8", INK, 3, rx=6)
    d.path("".join("M%d 388V468" % (rx0 + 14 + k * 16) for k in range(13)), "none", "#b8ac98", 6)
    d.path("".join("M%d 388V468" % (rx0 + 14 + k * 16) for k in range(13)), "none", "#ffffff", 1.4, 0.5)
    K.plant(d, 600, 478, 2.4, pot="#c46a5a", leaf="#5f8a5a", seed=11)
    # ---- floor: black-and-white mosaic tile in perspective
    d.rect(0, FY, 1280, 720 - FY, "#e8dcc4")
    VX, VY = 640, 80
    tl = ""
    for k in range(-14, 16):
        x0 = VX + k * 90
        t0 = (FY - VY) / (720 - VY)
        tl += "M%d %dL%d %d" % (VX + (x0 * 3 - VX * 3) * t0 / 1.0 + 0, FY, VX + (x0 - VX) * 3, 720)
    d.path(tl, "none", "#b8ac94", 2, 0.7)
    rows_y = [FY + 14, FY + 32, FY + 56, FY + 88, FY + 130, FY + 186, FY + 240]
    d.path("".join("M0 %dH1280" % y for y in rows_y), "none", "#b8ac94", 2, 0.7)
    # border band of dark tiles
    d.rect(0, FY + 4, 1280, 8, "#3a3a40")
    d.path("M0 %dH1280" % FY, "none", INK, 3)
    # a scatter of dark accent tiles
    acc = ""
    for (x, y, w) in ((180, FY + 40, 22), (420, FY + 70, 28), (760, FY + 44, 22), (980, FY + 100, 34), (300, FY + 160, 40), (1180, FY + 60, 24), (620, FY + 200, 46)):
        acc += "M%d %dl%d %dl%d %dl%d %dZ" % (x, y, w, w * 0.4, -w, w * 0.4, -w, -w * 0.4)
    d.path(acc, "#3a3a40", op=0.75)
    # rubber entry mat
    d.path(poly([(30, FY + 30), (300, FY + 30), (340, FY + 110), (0, FY + 110)]), "#5a3a36", INK, 2.5)
    # ---- the long lobby bench at right where the seller set the piece (surface y=478, x 860-1150)
    BX0, BX1, BY = 846, 1166, 478
    L.fade_poly(d, [(BX0 + 30, BY + 120), (BX1, BY + 120), (BX1 + 140, BY + 190), (BX0 + 120, BY + 190)], L.DEEP, (BX0, BY + 120), (BX1 + 140, BY + 190), 0.4, 0.05)
    K.box3(d, BX0, BY, BX1 - BX0, 26, 12, "#8a5a3b", seed=6, side=1)
    for x in (BX0 + 12, BX1 - 34):
        d.rect(x, BY + 26, 22, 94, "#6a4229", INK, 2.5)
    d.path("M%d %dH%d" % (BX0 + 4, BY + 2, BX1 - 4), "none", "#ffe0a0", 3, 0.7)
    L.patch(d, [(ex + ew, FY), (ex, FY), (ex + 260, 720), (ex + 640, 720)], (ex + 100, FY), (ex + 400, 720), L.WARM, 0.3, L.HOT, 0.2)
    L.side_shade(d, 820, 1280, 0, 720, L.COOL, 0.35, from_left=False)
    d.rect(0, 600, 1280, 120, d.lingrad([(0, L.DEEP, 0), (1, L.DEEP, 0.42)]))
    L.motes(d, 19, [(40, 60), (520, 60), (640, 480), (100, 480)], 30, "#fff3cf", 0.75)
    L.finish(d, 47, light=(150, 260), r=1100, wop=0.2, cop=0.3, vig=0.5, vcx=640, vcy=340, bottom=0.2)
    return d


def main():
    os.makedirs(OUT, exist_ok=True)
    for name, fn in (("porch", porch), ("lot", lot), ("lot_empty", lambda: lot(True)), ("lobby", lobby)):
        s = fn().svg()
        top, bot = "#d8c09c", "#6e4c34"
        with open(os.path.join(OUT, name + ".svg"), "w") as fh:
            fh.write(s)
        print(name, len(s), "OVER 60K" if len(s) > 60000 else "")


if __name__ == "__main__":
    main()
