"""Hero-detail passes drawn on top of an item (POST hooks): maker's marks and the other little
surface details that the item's appraisal tells talk about."""
from lib import *

LK = "#a9c3a4"
LK_D = "#7e9c7c"
GILT = "#d4ac4c"
CLAY = "#d9a08a"


def gilt_glints(d, pts):
    for x, y in pts:
        d.fill(ell(x, y, 3.2, 2), "#fff6d0", 0.9)


@post("larkspur_teapot")
def _lk_teapot(d):
    # glaze pooled dark in the crevice under the lid and above the foot
    d.line(smooth([(178, 228), (256, 236), (334, 228)], closed=False), 5, dk(LK_D, 0.4), 0.55)
    d.line(smooth([(150, 428), (256, 434), (362, 428)], closed=False), 4, dk(LK_D, 0.4), 0.5)
    # closed larkspur-bud knob: sepals + tip
    d.line("M247 196 Q252 180 256 166 M265 196 Q260 180 256 166", 2.2, INK, 0.7)
    d.fill(ell(256, 166, 4, 5), "#9b8fd3")
    # unglazed foot ring in pinkish river clay, with the impressed spur mark
    d.fill(rrect(166, 441, 180, 6, 3), CLAY, 0.9)
    spur_mark(d, 256, 433, 0.7, 0.6)
    gilt_glints(d, [(170, 256), (300, 262), (230, 418)])


@post("larkspur_vase")
def _lk_vase(d):
    # fine, even, frosty crazing over the whole body
    body = lathe([(52, 78), (40, 96), (34, 140), (60, 200), (108, 270), (118, 330), (98, 396), (70, 430), (68, 446)])
    d.clip_open(body)
    rng = d.rng
    segs = []
    for gy in range(110, 440, 22):
        for gx in range(140, 380, 22):
            segs.append(walk(rng, gx + rng.uniform(-8, 8), gy + rng.uniform(-8, 8), 2, 13, rng.uniform(0, 6.28), 1.6))
    d.line(multi_line(segs), 0.9, "#f4fbef", 0.4)
    # glaze pools darker toward the foot
    d.fill(rrect(150, 404, 220, 30), dk(LK_D, 0.3), 0.35)
    d.clip_close()
    d.fill(rrect(188, 440, 136, 7, 3), CLAY, 0.95)
    # spur mark + painter's initial 'R' on the foot
    spur_mark(d, 246, 431, 0.72, 0.65)
    d.mark(glyphs("R", 270, 426, 8, 0.3), 1.4, 0.65)
    gilt_glints(d, [(222, 104), (296, 103), (210, 423)])


@post("larkspur_creamer")
def _lk_creamer(d):
    # gilt rim worn thin where lips touched it (broken line near the spout)
    d.dash(smooth([(186, 200), (215, 204), (244, 207)], closed=False), 7, LK, "5 8", 0.9)
    # potter's thumb-dent on the spout
    d.fill(ell(166, 184, 8, 4), dk(LK_D, 0.3), 0.55)
    d.fill(ell(164, 182, 4, 2), "#ffffff", 0.6)
    d.fill(rrect(214, 440, 84, 5, 2), CLAY, 0.9)
    spur_mark(d, 256, 432, 0.55, 0.55)
    gilt_glints(d, [(310, 200)])


@post("larkspur_sugar_bowl")
def _lk_sugar(d):
    # closed-bud finial with sepals
    d.line("M244 212 Q250 190 256 168 M268 212 Q262 190 256 168", 2.2, INK, 0.7)
    d.fill(ell(256, 170, 4.5, 5), "#9b8fd3")
    # glaze pooled in the lid seam
    d.line(smooth([(124, 256), (256, 268), (388, 256)], closed=False), 4, dk(LK_D, 0.4), 0.5)
    # unglazed pinkish foot ring
    d.fill(rrect(176, 444, 160, 6, 3), CLAY, 0.95)
    spur_mark(d, 256, 438, 0.55, 0.6)
    gilt_glints(d, [(170, 270), (320, 228)])


@post("larkspur_cake_stand")
def _lk_cake(d):
    # pedestal thrown separately: the join seam
    d.line(smooth([(226, 372), (256, 377), (286, 372)], closed=False), 2.2, INK, 0.55)
    d.line(smooth([(226, 375), (256, 380), (286, 375)], closed=False), 1.4, "#ffffff", 0.45)
    # three kiln stilt marks under the plate rim
    for x in (130, 256, 382):
        d.fill(ell(x, 330 if x == 256 else 318, 4, 2.4), CLAY, 0.95)
    d.fill(rrect(160, 442, 192, 5, 2), CLAY, 0.9)
    spur_mark(d, 256, 432, 0.55, 0.5)
    gilt_glints(d, [(120, 236), (388, 286)])


# --- furniture -------------------------------------------------------------------------------------
@post("mahogany_secretary")
def _secretary(d):
    rng = d.rng
    # wavy hand-blown glass: rippled reflections across both door panes
    for x in (150, 262):
        d.clip_open(rrect(x, 74, 100, 134, 4))
        segs = ""
        for k in range(5):
            y = 92 + k * 24
            segs += smooth([(x - 4, y), (x + 25, y - 4), (x + 50, y + 3), (x + 75, y - 3), (x + 104, y + 2)], closed=False)
        d.line(segs, 1.6, "#ffffff", 0.35)
        d.fill(ell(x + 30, 120, 3, 2), "#ffffff", 0.7)
        d.fill(ell(x + 70, 170, 2, 1.5), "#ffffff", 0.7)
        d.clip_close()
    # hand-cut dovetails on the drawer sides (wider at one end)
    for k in range(3):
        y = 300 + k * 46
        for j in range(3):
            yy = y + 6 + j * 12
            d.fill(poly([(122, yy), (134, yy - 2), (134, yy + 8), (122, yy + 6)]), "#c08a68", 0.75)
            d.line(poly([(122, yy), (134, yy - 2), (134, yy + 8), (122, yy + 6)]), 1.2, INK, 0.5)
    # brass escutcheons + tarnished bail pulls with specular glints
    for k in range(3):
        y = 300 + k * 46
        d.fill(smooth([(256, y + 12), (262, y + 20), (258, y + 22), (258, y + 30, 'c'), (254, y + 30, 'c'), (254, y + 22), (250, y + 20)]), "#2a1810", 0.85)
        d.line(ell(256, y + 21, 13, 12), 2.2, "#c9a24a")
        for x in (186, 326):
            d.fill(ell(x - 6, y + 16, 5, 2), "#fff3c0", 0.85)
            d.fill(ell(x + 8, y + 24, 6, 2.5), "#4b5a36", 0.35)
    # slant-front keyhole + worn finish where hands rested
    d.fill(ell(256, 262, 5, 6), "#2a1810")
    d.fill(ell(196, 244, 40, 5), "#d98a6a", 0.25)
    d.fill(ell(316, 244, 40, 5), "#d98a6a", 0.25)


# --- art -------------------------------------------------------------------------------------------
@post("duck_decoy")
def _decoy(d):
    body = smooth([(70, 330), (90, 270), (170, 240), (300, 246), (420, 270), (466, 300), (440, 350), (300, 380), (140, 378)])
    d.clip_open(body)
    # feathering brush strokes over the brown breast/sides
    segs = ""
    rng = d.rng
    for k in range(26):
        x = rng.uniform(100, 420)
        y = rng.uniform(320, 372)
        segs += "M%s Q%s %s" % (P(x, y), P(x + 6, y - 6), P(x + 14, y - 2))
    d.line(segs, 2, "#4a2e18", 0.45)
    # paint rubbed through to bare cedar where hands held it: grain in the worn patches
    for x, y, r in [(150, 300, 16), (330, 350, 12), (110, 340, 10)]:
        d.line("M%s L%s M%s L%s" % (P(x - r, y - 2), P(x + r, y), P(x - r * 0.8, y + 4), P(x + r * 0.7, y + 5)), 1.2, "#8a5e34", 0.7)
    d.clip_close()
    # carved wing outline, tail feather split
    d.line(smooth([(200, 268), (300, 256), (420, 276)], closed=False), 2.5, INK, 0.6)
    # glass eye set in a carved socket: rim + bright specular
    d.line(ell(110, 200, 12), 2, "#1e3a28", 0.8)
    d.fill(ell(107, 197, 2.6), "#ffffff", 0.95)
    # carved bill separation & nostril
    d.line("M40 230 L64 226", 1.6, INK, 0.6)
    d.fill(ell(48, 226, 2.2, 1.4), INK, 0.7)
    # head sheen
    d.line(smooth([(100, 172), (130, 166), (160, 176)], closed=False), 4, "#8fd0a8", 0.5)
    # lead weight nailed underneath (peeking out)
    d.part(rrect(230, 376, 80, 10, 3), "#7a7c80", sw=4, mat=None)
    d.fill(ell(242, 381, 2), INK)
    d.fill(ell(298, 381, 2), INK)


@post("river_landscape")
def _river(d):
    pic = rrect(70, 128, 372, 268)
    d.clip_open(pic)
    rng = d.rng
    # visible brushwork: short dabs in the foliage and sky, ripple strokes on the river
    dabs = ""
    for k in range(40):
        x, y = rng.uniform(80, 432), rng.uniform(250, 390)
        dabs += "M%s L%s" % (P(x, y), P(x + rng.uniform(4, 9), y - rng.uniform(1, 4)))
    d.line(dabs, 3, "#2f4a2a", 0.35)
    sky = ""
    for k in range(14):
        x, y = rng.uniform(80, 432), rng.uniform(140, 230)
        sky += "M%s L%s" % (P(x, y), P(x + rng.uniform(16, 30), y + rng.uniform(-2, 2)))
    d.line(sky, 3.5, "#fff2d0", 0.45)
    d.line("M236 360 L262 358 M248 376 L280 374 M228 388 L256 386 M286 336 L304 334", 2, "#e6f4f4", 0.8)
    # craquelure in the varnish (fine network over the whole picture)
    segs = []
    for gy in range(140, 396, 26):
        for gx in range(80, 440, 26):
            segs.append(walk(rng, gx + rng.uniform(-9, 9), gy + rng.uniform(-9, 9), 2, 15, rng.uniform(0, 6.28), 1.5))
    d.line(multi_line(segs), 0.9, "#3b2a20", 0.2)
    # signed 'E.C.' in the lower corner
    d.line(glyphs("E.C.", 382, 372, 13, 0.25), 2, "#6a2a1a", 0.9)
    d.clip_close()


@post("bronze_heron")
def _heron(d):
    # foundry mark stamped on the plinth edge
    d.mark(glyphs("F&C", 314, 418, 10, 0.3), 1.4, 0.55)
    d.mark(ell(306, 423, 5), 1.2, 0.5)
    # warm burnished high points, feather incisions
    d.line(smooth([(240, 272), (280, 268), (310, 280)], closed=False), 3, "#f0d090", 0.6)
    d.line("M230 300 L250 312 M248 296 L268 310 M266 294 L286 306", 1.6, "#3b2a12", 0.55)
    d.fill(ell(300, 150, 3, 14), "#f0d090", 0.6)


@post("stained_glass_panel")
def _stained(d):
    win = smooth([(140, 452, 'c'), (140, 150), (256, 62), (372, 150), (372, 452, 'c')])
    d.clip_open(win)
    rng = d.rng
    # seeds (bubbles) and waves in the hand-blown glass
    bub = [(rng.uniform(146, 366), rng.uniform(80, 446)) for _ in range(40)]
    d.line(dots_path(bub), 3, "#ffffff", 0.55)
    waves = ""
    for k in range(10):
        y = 100 + k * 36
        waves += smooth([(130, y), (190, y - 5), (250, y + 4), (310, y - 4), (380, y + 3)], closed=False)
    d.line(waves, 1.5, "#ffffff", 0.22)
    # soft oxidised lead: grey highlight along the came
    for pth in ["M140 218 H372", "M198 220 L198 452", "M310 220 L310 452", "M254 62 L254 220"]:
        d.line(pth, 1.6, "#8a8a92", 0.7)
    d.clip_close()


# --- tech & clocks -----------------------------------------------------------------------------------
@post("typewriter")
def _typewriter(d):
    # glass-topped keys with chrome rings
    rings, glints = [], []
    for r, n in enumerate((10, 9, 8)):
        y = 280 + r * 34
        x0 = 256 - (n - 1) * 34 / 2 + r * 6
        for k in range(n):
            x = x0 + k * 34
            rings.append(ell(x, y, 13, 11))
            glints.append((x - 4, y - 4))
    d.line("".join(rings), 2.6, "#c9ccc8")
    d.line(dots_path(glints), 4, "#ffffff", 0.95)
    # chrome strip + glint, crinkle-paint sheen on the body
    d.line("M84 166 L428 166", 3, "#d0d4d0", 0.8)
    d.line(smooth([(70, 250), (84, 330), (78, 400)], closed=False), 4, "#9aaea6", 0.45)
    # metal ribbon spools
    for x in (110, 402):
        d.part(ell(x, 186, 26, 10), "#b8bcb8", sw=4, mat="chrome")
        d.fill(ell(x, 186, 10, 4), "#3b2a20", 0.85)
    # typed lines read as text on the sheet
    d.line("M190 62 H300", 2, "#5a4a3a", 0.5)


@post("schoolhouse_clock")
def _school(d):
    # flyspecks on the paper dial
    rng = d.rng
    d.line(dots_path([(256 + rng.uniform(-80, 80), 176 + rng.uniform(-80, 80)) for _ in range(28)]), 2.2, "#3b2a20", 0.5)
    # bell stamped on the pendulum bob
    d.mark(smooth([(250, 392, 'c'), (251, 382), (256, 378), (261, 382), (262, 392, 'c')]), 1.3, 0.7)
    # hand-cut keyhole in the drop door
    d.fill(ell(318, 360, 3.5), INK)
    d.fill(poly([(316, 362), (320, 362), (321, 370), (315, 370)]), INK)


@post("tin_robot")
def _robot(d):
    # folded metal tabs holding the body together
    for x, y in [(176, 236), (336, 236), (176, 340), (336, 340), (186, 98), (326, 98)]:
        d.fill(rrect(x - 5, y - 6, 10, 12, 2), "#b0b4b8")
        d.line(rrect(x - 5, y - 6, 10, 12, 2), 1.3, INK, 0.8)
        d.line("M%s L%s" % (P(x - 3, y - 2), P(x + 3, y - 2)), 1, "#ffffff", 0.7)
    # stamped rivets on the chest plate
    for x in (184, 328):
        for y in (260, 300, 346):
            d.fill(ell(x, y, 2.6), "#7a2a20")
            d.fill(ell(x - 0.8, y - 0.8, 1), "#ffd8c8")


@post("rooster_weathervane")
def _vane(d):
    # hammered copper: dents catching light
    rng = d.rng
    d.line(dots_path([(rng.uniform(190, 360), rng.uniform(190, 260)) for _ in range(22)]), 4, "#e8a870", 0.4)
    # verdigris that has settled into the seams
    d.line(smooth([(180, 214), (240, 196), (300, 190), (336, 150)], closed=False), 5, "#6fa892", 0.7)
    # the bullet hole in the tail
    d.fill(ell(112, 160, 7), "#2a1810")
    d.line(ell(112, 160, 9), 2.4, "#e8a870", 0.7)


@post("odette_hand_mirror")
def _mirror(d):
    # silvering loss spots creeping in from the edge of the bevelled glass
    rng = d.rng
    for k in range(12):
        a = rng.uniform(0.3, 2.6)
        r = rng.uniform(92, 104)
        d.fill(blob(rng, 256 + r * math.cos(a), 186 + r * math.sin(a), rng.uniform(3, 7), 6), "#5f6a6c", 0.55)
    d.line(ell(256, 186, 100), 3, "#ffffff", 0.45)


@post("odette_atomiser")
def _atomiser(d):
    # gilt tassel threads + net cord over the silk bulb
    d.clip_open(ell(420, 300, 46, 58))
    net = ""
    for k in range(-3, 4):
        net += smooth([(420 + k * 14 - 20, 240), (420 + k * 16, 300), (420 + k * 14 - 20, 362)], closed=False)
    d.line(net, 1.6, "#e8c870", 0.55)
    d.clip_close()


@post("pocket_watch")
def _watch(d):
    # domed crystal glare over the dial + coin-edge milling on the case
    d.line(smooth([(170, 250), (196, 196), (250, 170)], closed=False), 7, "#ffffff", 0.55)
    d.fill(ell(318, 352, 10, 6), "#ffffff", 0.4)
    mill = ""
    for i in range(72):
        a = math.radians(i * 5)
        mill += "M%s L%s" % (P(256 + 150 * math.cos(a), 280 + 150 * math.sin(a)), P(256 + 158 * math.cos(a), 280 + 158 * math.sin(a)))
    d.line(mill, 1.6, "#7a5a1a", 0.5)
