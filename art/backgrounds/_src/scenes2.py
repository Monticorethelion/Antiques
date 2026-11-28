# Executed inside gen_bgs.py's namespace (scene decorator, props, Doc, ...).
# Interior & venue backgrounds.


def wall_boards(d, x0, y0, x1, y1, col, w=46, seed=1):
    d.rect(x0, y0, x1 - x0, y1 - y0, col)
    r = random.Random(seed)
    s = ""
    x = x0
    while x < x1:
        s += "M%d %dV%d" % (x, y0, y1)
        x += w
    d.path(s, "none", INK, 2.2, op=0.45)
    s = ""
    for _ in range(int((x1 - x0) / 30)):
        xx = r.uniform(x0, x1); yy = r.uniform(y0, y1)
        s += "M%d %dc4 6 4 14 0 20" % (xx, yy)
    d.path(s, "none", INK, 1.5, op=0.18)


def wallpaper(d, x0, y0, x1, y1, base, motif, kind="stripe", seed=1, op=0.35):
    d.rect(x0, y0, x1 - x0, y1 - y0, base)
    if kind == "stripe":
        s = ""
        for x in range(int(x0) + 10, int(x1), 36):
            s += "M%d %dV%d" % (x, y0, y1)
        d.path(s, "none", motif, 8, op=op)
    elif kind == "damask":
        s = ""
        for j, y in enumerate(range(int(y0) + 30, int(y1), 70)):
            for x in range(int(x0) + (35 if j % 2 else 0), int(x1), 70):
                s += "M%d %dc8 -10 8 -20 0 -26c-8 6 -8 16 0 26c8 10 8 20 0 26c-8 -6 -8 -16 0 -26ZM%d %dh0.1" % (x, y, x - 14, y)
        d.path(s, motif, op=op)
    elif kind == "floral":
        s = ""
        r = random.Random(seed)
        for j, y in enumerate(range(int(y0) + 24, int(y1), 56)):
            for x in range(int(x0) + (28 if j % 2 else 0), int(x1), 56):
                s += "M%d %da5 5 0 1 0 0.1 0Z" % (x, y)
        d.path(s, motif, op=op)
        s = ""
        for j, y in enumerate(range(int(y0) + 24, int(y1), 56)):
            for x in range(int(x0) + (28 if j % 2 else 0), int(x1), 56):
                s += "M%d %dc6 4 12 4 16 0" % (x + 6, y + 6)
        d.path(s, "none", "#6f8a5c", 2.5, op=op + 0.1)


def tag(d, x, y, ang=0, col=PAPER):
    """Little paper price tag on a string (estate sale)."""
    d.begin(transform="rotate(%s %s %s)" % (ang, x, y))
    d.line("M%d %dc-6 -10 -2 -20 6 -24" % (x, y), 1.6)
    d.path("M%d %dh22l8 8v14h-30Z" % (x - 4, y), col, INK, 2)
    d.circle(x + 20, y + 7, 2.2, "#8a6a48")
    d.line("M%d %dh14" % (x, y + 14), 1.6, op=0.5)
    d.end()


def hammer(d, x, y, s=1):
    d.rect(x - 4 * s, y, 8 * s, 70 * s, WOOD, INK, 2)
    d.path("M%s %sh36v12h-14l-4 6h-18Z" % (f(x - 18 * s), f(y - 6 * s)), "#8c9294", INK, 2)


def saw(d, x, y, s=1):
    d.path("M%s %sL%s %sL%s %sL%s %sZ" % (f(x), f(y), f(x + 90 * s), f(y + 10 * s), f(x + 90 * s), f(y + 26 * s), f(x), f(y + 36 * s)), "#b7bcbc", INK, 2)
    d.path("M%s %sh26v34h-26Z" % (f(x - 24 * s), f(y + 2 * s)), WOOD, INK, 2)
    d.rect(x - 18 * s, y + 12 * s, 14 * s, 14 * s, "#d2b48a", INK, 1.5, rx=4)


def wrench(d, x, y, s=1):
    d.rect(x - 4 * s, y, 8 * s, 60 * s, "#9aa0a2", INK, 2)
    d.circle(x, y, 10 * s, "#9aa0a2", INK, 2)
    d.circle(x, y - 3 * s, 4 * s, "#d8bc90")


def driver(d, x, y, s=1, col=ROSE):
    d.rect(x - 5 * s, y, 10 * s, 26 * s, col, INK, 2, rx=3)
    d.rect(x - 1.5 * s, y + 26 * s, 3 * s, 30 * s, "#9aa0a2", INK, 1.5)


def jar(d, x, y, s=1, col="#d9b25a", lid=BRASS):
    d.rect(x - 14 * s, y - 34 * s, 28 * s, 34 * s, "#cfe4e0", INK, 2, rx=4)
    d.rect(x - 12 * s, y - 20 * s, 24 * s, 18 * s, col, op=0.9)
    d.rect(x - 15 * s, y - 40 * s, 30 * s, 8 * s, lid, INK, 2, rx=2)
    d.line("M%s %sv18" % (f(x - 8 * s), f(y - 30 * s)), 2, "#ffffff", 0.6)


def can(d, x, y, s=1, col=ROSE):
    d.rect(x - 16 * s, y - 40 * s, 32 * s, 40 * s, col, INK, 2)
    d.rect(x - 16 * s, y - 30 * s, 32 * s, 14 * s, PAPER, INK, 1.5)
    d.ellipse(x, y - 40 * s, 16 * s, 4 * s, "#b9bcbc", INK, 1.5)


# =====================================================================================
@scene
def workshop():
    d = Doc(1280, 720)
    wall_boards(d, 0, 0, 1280, 500, "#9a6a46", 52, 3)
    d.rect(0, 0, 1280, 500, d.lingrad([(0, "#2a1810", 0.35), (0.6, "#2a1810", 0.05), (1, "#2a1810", 0.2)]))
    # window right with evening glow
    window(d, 930, 70, 240, 200, "#d8c8a8", ("#ffd99a", "#f08a5a"), panes=(3, 2))
    d.path("M960 270C1000 240 1060 230 1140 250L1170 270Z", "#c07a6a", op=0.5)
    shaft(d, [(930, 120), (1170, 70), (700, 500), (420, 500)], "#ffd08a", 0.2)
    # pegboard with tools
    d.rect(80, 60, 520, 260, "#d2b083", INK, 4)
    s = ""
    for yy in range(76, 312, 20):
        for xx in range(96, 590, 20):
            s += "M%d %dh0.1" % (xx, yy)
    d.path(s, "none", "#7a5a3a", 4, op=0.5)
    hammer(d, 140, 100); hammer(d, 190, 110, 0.8)
    saw(d, 260, 100, 1.1)
    for i, c in enumerate((ROSE, TEAL, "#d9b25a", PLUM)):
        driver(d, 270 + i * 26, 190, 1, c)
    wrench(d, 400, 200); wrench(d, 430, 196, 0.85)
    d.path("M480 110c0 -20 40 -20 40 0v60h-40Z", "none", INK, 5)  # coil of wire
    d.circle(500, 230, 34, "none", "#b86a3a", 6)
    d.circle(500, 230, 34, "none", INK, 1.5)
    d.circle(500, 230, 24, "none", "#b86a3a", 6)
    for i in range(4):
        d.rect(540 + i * 12, 200, 6, 70, ["#e8d8b0", "#c9a24a", "#e8d8b0", "#9aa0a2"][i], INK, 1.5)
    # shelves with jars & cans
    P.shelf(d, 640, 140, 260, 12)
    P.shelf(d, 640, 280, 260, 12)
    for i in range(6):
        jar(d, 664 + i * 40, 140, 1, ["#d9b25a", ROSE, SAGE, "#b86a3a", TEAL, "#e8d8b0"][i])
    for i in range(5):
        can(d, 670 + i * 48, 280, 1, [ROSE, TEAL, "#d9b25a", SAGE, PLUM][i])
    # big articulated lamp + warm cone
    d.path(poly([(250, 230), (180, 470), (720, 470), (390, 230)]), "#ffe2a0", op=0.25)
    glow(d, 330, 420, 300, "#ffd88a", 0.45)
    d.line("M120 470L160 330L300 230", 9)
    d.line("M120 470L160 330L300 230", 5, "#2f6f73")
    d.circle(160, 330, 8, BRASS, INK, 2)
    d.path("M270 200l70 -10l26 48l-58 30Z", "#2f6f73", INK, 3)
    d.ellipse(334, 252, 30, 12, "#fff2c0", INK, 2.5, rot=-30)
    # workbench
    d.rect(40, 460, 1200, 34, "#b98656", INK, 4)
    d.line("M50 468H1230", 3, "#ffe0b0", 0.6)
    s = ""
    for x in range(40, 1240, 150):
        s += "M%d 460v34" % x
    d.path(s, "none", INK, 2, op=0.4)
    d.rect(0, 494, 1280, 120, "#4a2e1e")
    d.rect(60, 494, 1160, 120, "#7a4c30", INK, 4)
    for i in range(4):
        d.rect(90 + i * 290, 510, 240, 40, "#8a5a3b", INK, 3)
        d.rect(185 + i * 290, 524, 50, 10, BRASS, INK, 2, rx=4)
    d.rect(60, 494, 1160, 30, "#2a1810", op=0.3)
    # vise on right end
    d.rect(1080, 420, 110, 40, "#5f7470", INK, 3, rx=4)
    d.rect(1060, 428, 24, 26, "#5f7470", INK, 3)
    d.line("M1040 441H1060", 6)
    d.circle(1036, 441, 8, "#5f7470", INK, 2)
    # small bits on bench (kept to the edges)
    d.rect(150, 430, 70, 30, "#c46a5a", INK, 3, rx=3)
    d.rect(160, 420, 50, 14, "#9e4c3f", INK, 2, rx=3)
    jar(d, 260, 460, 0.9, "#8fa58a")
    for i in range(3):
        d.path("M%d 460l18 -46l8 3l-14 46Z" % (960 + i * 18), ["#d8bc90", "#b86a3a", "#2f6f73"][i], INK, 2)
    d.rect(900, 440, 50, 20, PAPER, INK, 2)
    # floor
    planks(d, 614, 720, 640, "#86593a", 22, -200, 1480)
    d.rect(0, 614, 1280, 40, "#2a1810", op=0.3)
    d.path("M0 614H1280", "none", INK, 3)
    # wood shavings + sawdust under the bench
    rr = random.Random(4)
    sh = ""
    for _ in range(26):
        x = rr.uniform(160, 1120); y = rr.uniform(628, 706)
        sh += "M%d %dc6 -8 16 -6 14 2c-2 6 -10 4 -8 -2" % (x, y)
    d.path(sh, "none", "#e8c890", 2.4, op=0.85)
    dust(d, 9, (100, 630, 1180, 720), 50, "#f0d8a8", 0.55)
    # foreground left: stacked crates + a paint-spattered stool edge
    crate(d, -20, 720, 150, 90, "#a87a4e")
    crate(d, 10, 630, 110, 64, "#c9a070")
    d.path("M30 596c10 -4 30 -4 40 0", "none", ROSE, 4)
    jar(d, 70, 566, 1.0, "#6f8fb0")
    # foreground right: paint cans, broom leaning on the bench
    d.line("M1268 720L1160 470", 9)
    d.line("M1268 720L1160 470", 5, "#c9a070")
    d.path("M1150 452l26 -8l30 70l-34 14Z", "#d9b25a", INK, 3)
    s2 = ""
    for k in range(6):
        s2 += "M%d %dl22 52" % (1152 + k * 5, 452 - k * 1.5)
    d.path(s2, "none", "#a07a30", 1.6, op=0.8)
    can(d, 1110, 720, 1.6, TEAL)
    can(d, 1180, 720, 1.3, ROSE)
    d.path("M1086 660c8 6 4 14 -2 18", "none", TEAL, 4)
    dust(d, 7, (300, 60, 1000, 460), 24)
    finish(d, 21, 0.45, 350)
    return d


# =====================================================================================
OFFICE_DECOR = {
    "wall_left": (300, 90, 200, 160),     # empty wall space for a framed piece
    "shelf_top": (1100, 1260, 262),       # x0, x1, surface y: floating shelf right of the window
    "floor_right": (1080, 400, 180, 260), # corner for plant / chair / lamp
    "desk_left": (420, 600, 470),         # x0, x1, desk surface y
}


@scene
def office():
    d = Doc(1280, 720)
    wallpaper(d, 0, 0, 1280, 420, "#9fb193", "#c8d4bc", "stripe", op=0.45)
    d.rect(0, 0, 1280, 420, d.lingrad([(0, "#2a1810", 0.25), (1, "#2a1810", 0)]))
    # wainscot
    d.rect(0, 410, 1280, 140, "#8a5a3b", INK, 4)
    d.rect(0, 410, 1280, 16, "#a8754d", INK, 3)
    for x in range(30, 1280, 160):
        d.rect(x, 440, 130, 90, "none", "#5e3b26", 3)
    # window with curtains
    window(d, 820, 110, 230, 230, PAPER, ("#ffd6a0", "#e8906a"), panes=(2, 2))
    d.path("M820 350C870 300 990 300 1050 350L1050 340H820Z", "#c07a6a", op=0.3)
    for (x0, sgn) in ((800, 1), (1070, -1)):
        d.path(smooth([(x0, 90), (x0 + 50 * sgn, 92), (x0 + 30 * sgn, 220), (x0 + 50 * sgn, 360), (x0, 370)]), "#c46a5a", INK, 3.5)
        d.path("M%d 120C%d 200 %d 280 %d 350" % (x0 + 20 * sgn, x0 + 12 * sgn, x0 + 26 * sgn, x0 + 18 * sgn), "none", "#9e4c3f", 3)
    d.rect(780, 82, 310, 12, BRASS, INK, 3, rx=5)
    # floating wall shelf right of the window (decor slot - surface kept empty)
    P.shelf(d, 1096, 262, 168, 14)
    for bx in (1120, 1240):
        d.path("M%d 276v22l-14 -22Z" % bx, BRASS, INK, 2)
    # framed botanical prints + clock to fill the upper-right wall
    frame(d, 1110, 110, 60, 80, "portrait")
    frame(d, 1190, 120, 64, 64, "land")
    shaft(d, [(830, 120), (1050, 120), (840, 720), (420, 720)], "#ffe0a8", 0.16)
    # bookshelf left
    d.rect(30, 60, 230, 520, "#6e4630", INK, 4)
    for i in range(5):
        y = 150 + i * 95
        d.rect(44, y - 84, 202, 84, "#4a2e1e")
        P.shelf(d, 40, y, 210, 10)
        books(d, 50, y, 1.25, i * 7 + 1) if i != 2 else (globe(d, 100, y, 1.2), radio(d, 190, y, 0.9))
    # corkboard with notes + string
    d.rect(560, 90, 220, 170, "#c49a6a", WOOD_D, 8)
    d.rect(560, 90, 220, 170, "none", INK, 3)
    notes = [(580, 108, -4, PAPER), (650, 104, 3, "#f3d97a"), (712, 116, -2, PAPER), (596, 180, 5, "#e8b4a4"), (680, 176, -3, PAPER)]
    for (x, y, a, c) in notes:
        d.begin(transform="rotate(%d %d %d)" % (a, x + 25, y + 30))
        d.rect(x, y, 52, 58, c, INK, 2)
        d.line("M%d %dh36M%d %dh28M%d %dh32" % (x + 8, y + 20, x + 8, y + 30, x + 8, y + 40), 2, op=0.4)
        d.end()
        d.circle(x + 26, y + 6, 4, ROSE, INK, 1.5)
    d.path("M606 114L676 110L738 122L622 186L706 182", "none", ROSE, 2)
    planks(d, 550, 720, 640, "#7e5236", 20)
    rug(d, [(180, 640), (1100, 640), (1180, 720), (100, 720)], "#2f6f73", BRASS)
    # desk
    d.path(poly([(360, 470), (1000, 470), (1040, 500), (320, 500)]), "#9a6a46", INK, 4)
    d.line("M370 476H990", 2.5, "#ffe0b0", 0.6)
    d.rect(320, 500, 720, 30, "#7a4c30", INK, 4)
    d.rect(340, 530, 240, 170, "#7a4c30", INK, 4)
    d.rect(780, 530, 240, 170, "#7a4c30", INK, 4)
    for x0 in (340, 780):
        for i in range(3):
            d.rect(x0 + 16, 544 + i * 50, 208, 40, "#8a5a3b", INK, 2.5)
            d.rect(x0 + 100, 560 + i * 50, 40, 8, BRASS, INK, 1.5, rx=3)
    d.rect(580, 530, 200, 170, "#3a2418")
    # desk items (right side; left kept clear)
    d.rect(800, 456, 30, 14, BRASS, INK, 2)
    d.line("M815 456V400", 4)
    d.path("M770 400h90l-10 -30h-70Z", "#4f8a4b", INK, 3)
    glow(d, 815, 410, 120, "#ffe6a8", 0.5)
    d.rect(650, 444, 110, 26, PAPER, INK, 2)
    d.rect(656, 436, 100, 10, PAPER_D, INK, 2)
    d.path("M880 470l10 -40h34l10 40Z", "#c46a5a", INK, 2.5)
    d.path("M924 440c12 0 12 18 0 18", "none", INK, 3)
    d.rect(940, 438, 60, 32, "#5e3b26", INK, 2.5)  # ledger
    d.line("M944 446h52", 2, BRASS)
    # armchair corner is the decor slot (floor_right) – leave clear
    vignette(d, op=0.42)
    grain(d, 31, 420)
    return d


# =====================================================================================
TOWN_PINS = {
    "mall": (640, 352), "thrift": (300, 468), "antique": (930, 238), "estate": (330, 168), "storage": (1060, 520),
}


def map_house(d, x, y, s=1, col=ROSE, roof=WOOD_D):
    d.rect(x - 12 * s, y - 14 * s, 24 * s, 14 * s, col, INK, 1.8)
    d.path("M%s %sL%s %sL%s %sZ" % (f(x - 15 * s), f(y - 14 * s), f(x), f(y - 26 * s), f(x + 15 * s), f(y - 14 * s)), roof, INK, 1.8)


def map_tree(d, x, y, s=1):
    d.circle(x, y - 8 * s, 9 * s, "#7f9a72", INK, 1.6)
    d.circle(x + 3 * s, y - 11 * s, 3 * s, "#a8bf98")


def pin(d, x, y, col=ROSE):
    d.ellipse(x, y + 2, 10, 4, "#2a1810", op=0.3)
    d.path("M%d %dC%d %d %d %d %d %dA16 16 0 1 1 %d %dC%d %d %d %d %d %dZ" % (
        x, y, x - 4, y - 12, x - 16, y - 20, x - 16, y - 34, x + 16, y - 34, x + 16, y - 20, x + 4, y - 12, x, y), col, INK, 3)
    d.circle(x, y - 34, 6, PAPER, INK, 2)


@scene
def town_map():
    d = Doc(1280, 720)
    d.rect(0, 0, 1280, 720, "#5e3b26")
    # parchment with deckled edge
    r = random.Random(5)
    pts = []
    for x in range(20, 1261, 40):
        pts.append((x, 18 + r.uniform(-5, 5)))
    for y in range(20, 701, 40):
        pts.append((1262 + r.uniform(-5, 5), y))
    for x in range(1260, 19, -40):
        pts.append((x, 702 + r.uniform(-5, 5)))
    for y in range(700, 19, -40):
        pts.append((18 + r.uniform(-5, 5), y))
    parch = poly(pts)
    d.path(parch, "#efe0bf", INK, 4)
    cid = d.clip(parch)
    d.begin(clip=cid)
    d.rect(0, 0, 1280, 720, d.radgrad([(0.5, "#f6ead0", 0.0), (1, "#b88a58", 0.55)], 640, 360, 760))
    # hills (top) + falls
    for i, x in enumerate(range(60, 1240, 90)):
        d.path("M%d 120q40 -50 80 0" % x, "#d8c49a", INK, 2)
        d.path("M%d 120q20 -26 30 -30" % (x + 30), "none", INK, 1.5, op=0.4)
    # land tints
    d.path(smooth([(40, 140), (500, 130), (700, 200), (620, 320), (380, 300), (120, 340), (40, 300)]), "#dfe2bf", op=0.7)
    d.path(smooth([(760, 420), (1220, 400), (1240, 660), (820, 680), (720, 560)]), "#e8d6b0", op=0.8)
    # river (Larkspur) – from the falls at top-left of center down to bottom-right
    riv = "M520 60C540 160 470 230 520 300C580 380 720 380 780 430C860 500 900 600 1040 640C1120 660 1200 690 1300 700"
    d.path(riv, "none", INK, 46)
    d.path(riv, "none", "#8fb8c0", 40)
    d.path(riv, "none", "#b8d6d8", 14, op=0.7)
    # waterfall glyph
    d.path("M496 40h52v34h-52Z", "#9aa0a2", INK, 2.5)
    d.path("M506 74v20M520 74v24M534 74v20", "none", "#ffffff", 3)
    # roads
    roads = ["M0 380C200 370 420 360 640 352C860 344 1080 330 1280 320",
             "M300 468C400 420 520 380 640 352", "M330 168C380 240 520 300 640 352",
             "M930 238C820 270 720 320 640 352", "M1060 520C960 470 760 380 640 352", "M300 468C240 560 160 640 80 720"]
    for rd in roads:
        d.path(rd, "none", INK, 14)
        d.path(rd, "none", "#f8efdc", 9)
        d.path(rd, "none", "#c9a878", 1.5, op=0.8, extra=' stroke-dasharray="8 8"')
    # bridge
    d.rect(690, 352, 70, 14, "#c9a878", INK, 2.5)
    d.path("M690 352L660 340M760 354L780 346", "none", INK, 2.5)
    # railroad near storage
    d.path("M760 700C900 600 1080 560 1280 540", "none", INK, 6)
    d.path("M760 700C900 600 1080 560 1280 540", "none", "#8a6a48", 10, op=0.6, extra=' stroke-dasharray="2 10"')
    # town blocks around the mall
    rr = random.Random(9)
    for _ in range(46):
        x = rr.uniform(470, 860); y = rr.uniform(260, 460)
        if abs(y - (352 + (640 - x) * 0.05)) < 28 or (600 < x < 690 and 310 < y < 380):
            continue
        if 0 < (y - 300) - (x - 520) * 0.9 < 60 and x > 520:
            continue
        map_house(d, x, y, 0.8, rr.choice([ROSE, PAPER_D, "#d9b25a", SAGE]))
    # tree clusters
    for _ in range(70):
        x = rr.uniform(40, 1240); y = rr.uniform(150, 680)
        if 440 < x < 880 and 250 < y < 470:
            continue
        map_tree(d, x, y, rr.uniform(0.8, 1.2))
    # location vignettes
    # mall (brick w/ arches)
    d.rect(600, 300, 80, 50, "#b86450", INK, 3)
    d.rect(596, 292, 88, 10, PAPER_D, INK, 2.5)
    for i in range(3):
        d.path("M%d 330v-12a8 8 0 0 1 16 0v12Z" % (610 + i * 22), "#ffd890", INK, 1.6)
    d.path("M598 340h84", "none", TEAL, 5)
    # thrift (low shop with awning)
    d.rect(266, 430, 70, 38, "#d9b25a", INK, 3)
    d.path("M262 440h78l-6 -14h-66Z", ROSE, INK, 2.5)
    d.rect(292, 446, 16, 22, "#5e3b26", INK, 2)
    # antique store (tall elegant, plum)
    d.rect(900, 190, 60, 48, "#6b4a6e", INK, 3)
    d.path("M894 192L930 168L966 192Z", "#3e2840", INK, 2.5)
    d.rect(918, 212, 24, 26, "#ffd890", INK, 2)
    # estate house on the hill (big gabled house)
    d.rect(290, 128, 84, 42, PAPER_D, INK, 3)
    d.path("M282 130L312 100L342 130M326 130L352 106L382 130Z", "#8a5a3b", INK, 2.5)
    for i in range(3):
        d.rect(300 + i * 24, 140, 12, 14, "#ffd890", INK, 1.6)
    # storage (rows of units)
    for k in range(2):
        d.rect(1010, 486 + k * 26, 110, 20, "#c8b8a0", INK, 2.5)
        for i in range(5):
            d.rect(1016 + i * 21, 490 + k * 26, 16, 14, [ROSE, TEAL][(i + k) % 2], INK, 1.4)
    # compass rose
    cx, cy = 1160, 140
    d.circle(cx, cy, 52, "none", INK, 2)
    d.circle(cx, cy, 44, "none", BRASS, 3)
    for a in range(0, 360, 90):
        ra = math.radians(a)
        d.path("M%s %sL%s %sL%s %sZ" % (f(cx + math.cos(ra) * 56), f(cy + math.sin(ra) * 56),
                                        f(cx + math.cos(ra + 1.4) * 10), f(cy + math.sin(ra + 1.4) * 10),
                                        f(cx + math.cos(ra - 1.4) * 10), f(cy + math.sin(ra - 1.4) * 10)),
               ROSE if a == 270 else "#efe0bf", INK, 2)
    d.circle(cx, cy, 6, BRASS, INK, 2)
    # decorative cartouche (blank banner for the title drawn by UI)
    d.path("M60 40h300l-16 26l16 26h-300l16 -26Z", "#e6d5b5", INK, 3)
    d.path("M84 52h252M84 80h252", "none", BRASS, 2)
    # pins
    for k, (x, y) in TOWN_PINS.items():
        pin(d, x, y - 40, {"mall": ROSE, "thrift": "#d9b25a", "antique": PLUM, "estate": SAGE, "storage": TEAL}[k])
    grain(d, 41, 500, op=0.09)
    d.end()
    d.path(parch, "none", INK, 4)
    return d


# =====================================================================================
def garment(d, x, y, col, kind=0, s=1):
    d.path("M%s %sc0 -10 12 -10 12 -2" % (f(x - 6), f(y - 2)), "none", "#9aa0a2", 2.5)
    if kind == 0:
        dd = "M%s %sl22 6l8 30l-12 2v70h-36v-70l-12 -2l8 -30Z" % (f(x), f(y))
    elif kind == 1:
        dd = "M%s %sl18 6l14 90h-64l14 -90Z" % (f(x), f(y))
    else:
        dd = "M%s %sl20 6l6 110h-52l6 -110Z" % (f(x), f(y))
    d.path(dd, col, INK, 2.5)
    d.path("M%s %sv100" % (f(x + 8), f(y + 10)), "none", shade(col, 0.25), 8, op=0.6)


@scene
def thrift_store():
    d = Doc(1280, 720)
    d.rect(0, 0, 1280, 470, "#e9d6a6")
    d.rect(0, 0, 1280, 60, "#d8c090", INK, 3)
    for x in (200, 640, 1080):
        d.rect(x - 140, 20, 280, 16, "#fff8e0", INK, 2.5, rx=8)
        glow(d, x, 40, 260, "#fff4d0", 0.35)
    # back wall shelving (mismatched goods)
    d.rect(40, 90, 760, 330, "#c79a64", INK, 4)
    for i, y in enumerate((170, 260, 350)):
        d.rect(52, y - 78, 736, 78, "#a87a4e")
        P.clutter(d, 52, 790, y, 1.3, 30 + i, ["vase", "jug", "books", "teapot", "radio", "lamp", "clock"])
        P.shelf(d, 44, y, 752, 10)
    d.rect(52, 360, 736, 52, "#a87a4e")
    for i in range(7):
        crate(d, 64 + i * 104, 412, 90, 46, ["#b98a58", "#c9a070", "#a87a4e"][i % 3])
    # hanging signs (blank arrows, coloured)
    for (x, c) in ((180, ROSE), (520, TEAL), (1040, "#d9b25a")):
        d.line("M%d 58V64M%d 58V64" % (x - 30, x + 30), 2)
        d.path("M%d 64h80l14 12l-14 12h-80Z" % (x - 50), c, INK, 2.5)
        d.line("M%d 72h52M%d 80h34" % (x - 40, x - 40), 2.4, PAPER, 0.8)
    # clothing racks
    for (x0, y0, n) in ((840, 200, 6), (80, 470, 0)):
        pass
    d.line("M830 180H1250", 8)
    d.line("M830 180H1250", 4, "#b7bcbc")
    d.line("M840 180V440M1240 180V440", 6)
    rr = random.Random(3)
    for i in range(10):
        garment(d, 858 + i * 40, 182, rr.choice([ROSE, TEAL, "#d9b25a", SAGE, PLUM, PAPER, "#6f8fb0"]), rr.randint(0, 2))
    # checker floor (perspective)
    d.rect(0, 420, 1280, 300, "#e6d5b5")
    vp = 640
    s = ""
    for i in range(-10, 30):
        x0 = i * 80 - 400
        s += "M%s 420L%s 720" % (f(vp + (x0 - vp) * 0.5), f(x0))
    d.path(s, "none", INK, 1.5, op=0.35)
    rows = [420, 446, 478, 518, 568, 632, 720]
    chk = []
    for j in range(len(rows) - 1):
        ya, yb = rows[j], rows[j + 1]
        ta = (ya - 420) / 300.0; tb = (yb - 420) / 300.0
        for i in range(-10, 30):
            if (i + j) % 2:
                continue
            xa0 = i * 80 - 400; xa1 = xa0 + 80
            def X(x, t):
                return vp + (x - vp) * (0.5 + 0.5 * t)
            chk.append(poly([(X(xa0, ta), ya), (X(xa1, ta), ya), (X(xa1, tb), yb), (X(xa0, tb), yb)]))
    d.path("".join(chk), "#5f8f8a", op=0.75)
    # counter + register (right foreground)
    d.path(poly([(900, 470), (1280, 470), (1280, 520), (880, 520)]), "#b98656", INK, 4)
    d.rect(880, 520, 400, 200, "#8a5a3b", INK, 4)
    for x in range(900, 1280, 60):
        d.line("M%d 530V720" % x, 2.5, op=0.4)
    d.path("M1060 470l10 -60h110l14 60Z", "#6f8a6c", INK, 3)
    d.rect(1080, 420, 90, 30, "#24303f", INK, 2.5)
    d.rect(1090, 426, 50, 16, "#a8e0c0", INK, 1.5)
    for i in range(3):
        for j in range(2):
            d.rect(1088 + i * 26, 452 + j * 8, 20, 6, PAPER, INK, 1.2)
    d.rect(940, 440, 80, 30, "#d9b25a", INK, 2.5)  # tip jar-ish box
    # dig bin in foreground left (wire basket with goods)
    d.path(poly([(60, 560), (380, 560), (360, 700), (80, 700)]), "#8a5a3b", INK, 4)
    for i in range(7):
        vase(d, 100 + i * 40, 572 + (i % 2) * 6, 0.8, P.COLS[i])
    d.rect(80, 560, 280, 140, "none")
    s = ""
    for x in range(70, 380, 22):
        s += "M%d 560L%d 700" % (x, x + (220 - x) * 0.06)
    for y in range(580, 700, 22):
        s += "M64 %dH376" % y
    d.path(poly([(60, 572), (380, 572), (360, 700), (80, 700)]), "#c9a070", INK, 4)
    d.path(s, "none", "#5e3b26", 2.5, op=0.6)
    d.rect(150, 600, 140, 40, "#f4ead7", INK, 3, rx=4)  # blank bin card
    d.line("M166 616h100M166 628h70", 3, ROSE)
    vignette(d, op=0.35)
    grain(d, 51, 220)
    return d


# =====================================================================================
def chandelier(d, x, y):
    d.line("M%d 0V%d" % (x, y - 40), 3)
    glow(d, x, y, 220, "#ffe6a8", 0.45)
    d.path("M%d %dC%d %d %d %d %d %d" % (x - 90, y, x - 60, y + 40, x + 60, y + 40, x + 90, y), "none", BRASS, 6)
    d.path("M%d %dC%d %d %d %d %d %d" % (x - 90, y, x - 60, y + 40, x + 60, y + 40, x + 90, y), "none", INK, 1.5)
    d.ellipse(x, y - 30, 24, 14, BRASS, INK, 2.5)
    for i in range(5):
        cx = x - 90 + i * 45
        cy = y + (14 if i in (1, 3) else (24 if i == 2 else 0))
        d.rect(cx - 4, cy - 26, 8, 22, "#fff8e8", INK, 1.5)
        d.path("M%d %dc4 -6 4 -10 0 -14c-4 4 -4 8 0 14Z" % (cx, cy - 26), "#ffd060", INK, 1)
        glow(d, cx, cy - 34, 26, "#fff0b0", 0.8)
        d.ellipse(cx, cy - 4, 10, 4, BRASS, INK, 1.5)
    for i in range(6):
        d.circle(x - 50 + i * 20, y + 34 + (i % 2) * 6, 3.5, "#e8f4ff", INK, 1)


@scene
def antique_store():
    d = Doc(1280, 720)
    wallpaper(d, 0, 0, 1280, 470, "#5a3a5e", "#7d5a80", "damask", op=0.6)
    d.rect(0, 0, 1280, 470, d.lingrad([(0, "#1a0e10", 0.35), (1, "#1a0e10", 0)]))
    # crown moulding
    d.rect(0, 0, 1280, 26, "#5e3b26", INK, 3)
    d.rect(0, 26, 1280, 8, BRASS, INK, 2)
    # wainscot panelling
    d.rect(0, 360, 1280, 180, "#4e2f1d", INK, 4)
    d.rect(0, 360, 1280, 14, "#6e4630", INK, 3)
    for x in range(20, 1280, 140):
        d.rect(x, 390, 116, 130, "#5e3b26", "#3a2214", 3)
        d.rect(x + 8, 398, 100, 114, "none", "#7a5036", 2)
    # tall window with drapes (right)
    window(d, 1010, 70, 180, 280, "#e8d8b8", ("#ffe0a8", "#e89a6a"), arch=True, panes=(2, 4))
    for (x0, sgn) in ((990, 1), (1210, -1)):
        d.path(smooth([(x0, 50), (x0 + 50 * sgn, 52), (x0 + 30 * sgn, 200), (x0 + 60 * sgn, 380), (x0, 390)]), "#8e2f3a", INK, 3.5)
        d.path("M%d 80C%d 200 %d 300 %d 370" % (x0 + 20 * sgn, x0 + 12 * sgn, x0 + 30 * sgn, x0 + 22 * sgn), "none", "#6a1f2a", 4)
        d.circle(x0 + 34 * sgn, 230, 8, BRASS, INK, 2)
    shaft(d, [(1010, 120), (1190, 120), (900, 720), (560, 720)], "#ffd8a0", 0.16)
    # gilt-framed paintings (salon hang)
    frame(d, 330, 80, 170, 130, "land")
    frame(d, 520, 70, 110, 150, "portrait")
    frame(d, 650, 90, 150, 110, "land")
    frame(d, 820, 110, 90, 90, "x")
    frame(d, 380, 230, 90, 100, "portrait")
    frame(d, 700, 220, 120, 90, "x")
    for (x, y) in ((415, 80), (575, 70), (725, 90)):
        d.line("M%d 34L%d %d" % (x, x, y), 1.5, BRASS)
    # grandfather clock (left)
    d.rect(80, 120, 120, 420, "#6e3a22", INK, 4)
    d.path("M70 130L140 70L210 130Z", "#6e3a22", INK, 4)
    d.circle(140, 190, 42, BRASS, INK, 3)
    d.circle(140, 190, 34, PAPER, INK, 2)
    d.line("M140 190V164M140 190L158 198", 3)
    d.rect(108, 260, 64, 200, "#3a1e12", INK, 3)
    d.line("M140 270V420", 2.5, BRASS)
    d.circle(140, 420, 18, BRASS, INK, 2.5)
    d.rect(80, 120, 120, 420, d.lingrad([(0, "#000000", 0.25), (1, "#ffffff", 0.08)], 0, 0, 1, 0))
    chandelier(d, 640, 90)
    # floor + persian rug
    planks(d, 540, 720, 640, "#5e3b26", 26)
    rug(d, [(240, 560), (1040, 560), (1180, 720), (100, 720)], "#8e2f3a", BRASS)
    d.path(poly([(460, 600), (820, 600), (880, 680), (400, 680)]), "none", "#2f6f73", 4)
    # glass display case (foreground center)
    d.rect(330, 440, 620, 30, "#3a2214", INK, 4)
    d.path(poly([(340, 380), (940, 380), (940, 440), (340, 440)]), "#cfe8e8", INK, 3, op=0.5)
    d.rect(340, 380, 600, 60, "none", BRASS, 3)
    # velvet trays inside with jewellery
    for i in range(4):
        x = 360 + i * 145
        d.rect(x, 418, 120, 20, "#4a2a50", INK, 2)
        for k in range(4):
            d.circle(x + 18 + k * 28, 424, 6, [BRASS, "#e8f4ff", ROSE, TEAL][(k + i) % 4], INK, 1.5)
    d.path("M360 384L420 384L380 436Z", "#ffffff", op=0.3)
    d.path("M700 384L740 384L700 436L680 436Z", "#ffffff", op=0.2)
    d.rect(330, 470, 620, 120, "#4e2f1d", INK, 4)
    for x in range(350, 940, 150):
        d.rect(x, 486, 130, 90, "#5e3b26", "#3a2214", 3)
    d.rect(330, 470, 620, 10, BRASS, INK, 2)
    # velvet armchair right of case
    d.path(smooth([(1000, 640), (996, 520), (1020, 440), (1090, 420), (1160, 440), (1180, 520), (1176, 640)]), "#2f6f73", INK, 4)
    d.path(smooth([(1020, 580), (1160, 580), (1160, 630), (1020, 630)]), "#4a8d8f", INK, 3)
    for x in (1010, 1166):
        d.rect(x - 4, 636, 8, 30, "#5e3b26", INK, 2)
    for x in range(1040, 1160, 30):
        d.circle(x, 470, 3.5, BRASS, INK, 1)
    vignette(d, op=0.5)
    grain(d, 61, 380)
    return d


# =====================================================================================
@scene
def estate_house():
    d = Doc(1280, 720)
    wallpaper(d, 0, 0, 1280, 500, "#e2b8a2", "#c46a5a", "floral", op=0.45)
    d.rect(0, 0, 1280, 500, d.lingrad([(0, "#2a1810", 0.25), (1, "#2a1810", 0.0)]))
    d.rect(0, 0, 1280, 22, PAPER_D, INK, 3)
    d.rect(0, 470, 1280, 40, "#e6d5b5", INK, 3)  # chair rail / skirting
    # window left with lace curtains + golden light
    window(d, 70, 90, 220, 260, PAPER, ("#ffe3a8", "#f2a868"), panes=(2, 3))
    d.path("M60 80H300V160C240 190 120 190 60 160Z", "#fbf6ec", INK, 3, op=0.9)
    s = ""
    for x in range(72, 296, 16):
        s += "M%d 150a8 8 0 0 0 16 0" % x
    d.path(s, "none", "#d8c8b0", 2)
    shaft(d, [(70, 200), (290, 140), (760, 720), (240, 720)], "#ffe0a0", 0.22)
    # fireplace (center)
    d.rect(470, 200, 340, 300, "#e8dcc4", INK, 4)
    d.rect(450, 190, 380, 26, "#8a5a3b", INK, 4)
    d.rect(560, 300, 160, 200, "#2a1810", INK, 4)
    d.path("M560 300Q640 260 720 300", "none", INK, 4)
    d.path("M590 500q20 -40 50 -40q30 0 50 40Z", "#5e3b26", INK, 3)
    d.rect(470, 200, 340, 300, d.lingrad([(0, "#000000", 0.0), (1, "#000000", 0.18)], 0, 0, 1, 0))
    # mantel items with tags
    clock(d, 640, 160, 1.2)
    d.rect(608, 182, 64, 10, WOOD_D, INK, 2)
    for x in (500, 780):
        d.rect(x - 6, 140, 12, 50, BRASS, INK, 2)
        d.rect(x - 4, 120, 8, 22, "#fff8e8", INK, 1.5)
    vase(d, 560, 190, 0.8, TEAL)
    tag(d, 660, 186, 12)
    tag(d, 570, 190, -10)
    # mirror above
    d.path("M560 40h160v60a80 30 0 0 1 -160 0Z", BRASS, INK, 3)
    d.path("M572 50h136v48a68 24 0 0 1 -136 0Z", "#cfe0dc", INK, 2)
    d.path("M590 56l30 0l-26 40Z", "#ffffff", op=0.4)
    # paintings
    frame(d, 880, 110, 140, 110, "land")
    frame(d, 1050, 90, 100, 130, "portrait")
    tag(d, 950, 220, 8)
    planks(d, 510, 720, 640, "#9a6a46", 24)
    rug(d, [(380, 560), (900, 560), (1000, 700), (280, 700)], "#6b4a6e", "#d9b25a")
    # armchairs both sides & side tables
    def armchair(x, col):
        d.path(smooth([(x - 90, 640), (x - 96, 520), (x - 70, 430), (x, 410), (x + 70, 430), (x + 96, 520), (x + 90, 640)]), col, INK, 4)
        d.path(smooth([(x - 70, 560), (x + 70, 560), (x + 70, 610), (x - 70, 610)]), shade(col, -0.2), INK, 3)
        d.path(smooth([(x - 110, 640, 'c'), (x - 112, 560), (x - 76, 548), (x - 66, 640, 'c')], False) + "Z", shade(col, 0.15), INK, 3)
        d.path(smooth([(x + 66, 640, 'c'), (x + 76, 548), (x + 112, 560), (x + 110, 640, 'c')], False) + "Z", shade(col, 0.15), INK, 3)
        for xx in (x - 96, x + 92):
            d.rect(xx - 4, 640, 8, 26, WOOD_D, INK, 2)
    armchair(330, "#8fa58a")
    armchair(1000, "#c49a6a")
    tag(d, 400, 440, 20)
    tag(d, 1060, 440, -15)
    # side table with lamp + teapot
    d.path(poly([(150, 470), (250, 470), (240, 480), (160, 480)]), WOOD, INK, 3)
    d.rect(186, 480, 28, 200, WOOD_D, INK, 3)
    lamp(d, 200, 470, 1.4, "#f4ead7")
    tag(d, 220, 420, 25)
    d.path(poly([(1120, 520), (1240, 520), (1230, 530), (1130, 530)]), WOOD, INK, 3)
    d.rect(1166, 530, 28, 160, WOOD_D, INK, 3)
    teapot(d, 1180, 520, 1.1, "#6f8fb0")
    tag(d, 1210, 486, -20)
    # boxes of goods
    crate(d, 520, 690, 120, 70, "#c9a070")
    crate(d, 660, 700, 100, 56, "#b98a58")
    books(d, 530, 620, 1.0, 4)
    tag(d, 600, 640, 10)
    dust(d, 3, (80, 160, 700, 600), 26)
    vignette(d, op=0.4)
    grain(d, 71, 360)
    return d


# =====================================================================================
@scene
def estate_attic():
    d = Doc(1280, 720)
    d.rect(0, 0, 1280, 720, "#6e4630")
    # gable back wall
    d.path(poly([(260, 520), (260, 300), (640, 60), (1020, 300), (1020, 520)]), "#a8754d", INK, 4)
    s = ""
    for x in range(260, 1020, 40):
        s += "M%d 0V520" % x
    cid = d.clip(poly([(260, 520), (260, 300), (640, 60), (1020, 300), (1020, 520)]))
    d.begin(clip=cid)
    d.path(s, "none", INK, 2, op=0.35)
    glow(d, 640, 230, 360, "#ffe0a0", 0.5)
    d.end()
    # round window
    d.circle(640, 230, 84, "#e8d8b8", INK, 4)
    d.circle(640, 230, 70, d.lingrad([(0, "#ffe9b8"), (1, "#f29a62")]), INK, 3)
    d.path("M570 230H710M640 160V300", "none", "#e8d8b8", 7)
    d.path("M570 230H710M640 160V300", "none", INK, 1.5)
    # sloped roof planes (left/right)
    d.path(poly([(0, 0), (640, 0), (640, 60), (260, 300), (0, 460)]), "#5e3b26", INK, 4)
    d.path(poly([(1280, 0), (640, 0), (640, 60), (1020, 300), (1280, 460)]), "#6a4229", INK, 4)
    for i in range(1, 6):
        t = i / 6.0
        d.line("M%s %sL%s %s" % (f(640 * t), f(0), f(640 - 380 * t + 0), f(60 + 240 * t)), 2, op=0.0)
    # rafters
    for k in range(5):
        t = k / 4.0
        xa = 640 - 640 * (1 - t * 0.0)
    for (a, b) in [((0, 120), (330, 254)), ((0, 300), (290, 280)), ((1280, 120), (950, 254)), ((1280, 300), (990, 280))]:
        pass
    rafters = [[(60, 0), (110, 0), (380, 230), (340, 254)], [(330, 0), (380, 0), (520, 140), (480, 160)],
               [(1220, 0), (1170, 0), (900, 230), (940, 254)], [(950, 0), (900, 0), (760, 140), (800, 160)]]
    for rp in rafters:
        d.path(poly(rp), "#8a5a3b", INK, 3)
    d.path(poly([(250, 296), (1030, 296), (1030, 316), (250, 316)]), "#7a4c30", INK, 3)  # tie beam
    # light shafts + dust
    shaft(d, [(580, 200), (700, 200), (900, 720), (420, 720)], "#ffe8b0", 0.25)
    dust(d, 11, (450, 180, 860, 640), 60, "#fff4d0", 0.8)
    # floor
    planks(d, 520, 720, 640, "#8a5a3b", 22)
    # trunks, boxes, dress form, rocking chair, sheet-covered furniture
    d.rect(300, 560, 220, 120, "#5e3b26", INK, 4, rx=10)
    d.rect(300, 560, 220, 40, "#6e4630", INK, 3, rx=10)
    for x in (330, 490):
        d.rect(x - 6, 560, 12, 120, BRASS, INK, 2)
    d.rect(396, 594, 28, 24, BRASS, INK, 2, rx=3)
    crate(d, 120, 600, 150, 110, "#c9a070")
    crate(d, 150, 490, 110, 80, "#b98a58")
    crate(d, 1040, 620, 140, 100, "#c9a070")
    # sheet-covered armchair (ghostly)
    d.path(smooth([(800, 640), (790, 540), (820, 460), (880, 440), (950, 460), (980, 540), (990, 640, 'c'), (900, 660), (800, 650)]), "#efe6d6", INK, 4)
    d.path("M830 520C860 560 880 600 870 640M930 500C920 560 940 600 950 640", "none", "#c8b8a0", 3)
    # dress form
    d.rect(1150, 400, 8, 160, WOOD_D, INK, 2)
    d.path("M1130 560h48l-10 12h-28Z", WOOD_D, INK, 2)
    d.path(smooth([(1120, 300), (1190, 300), (1196, 340), (1180, 380), (1190, 420), (1120, 420), (1128, 380), (1114, 340)]), "#c46a5a", INK, 3)
    d.rect(1146, 280, 16, 20, WOOD_D, INK, 2)
    # hanging bulb
    d.line("M640 0V40", 2)
    # cobwebs
    for (x, y, sx) in ((0, 0, 1), (1280, 0, -1)):
        d.path("M%d %dL%d %dM%d %dL%d %dM%d %dL%d %d" % (x, y + 80, x + 80 * sx, y, x, y + 50, x + 50 * sx, y, x, y + 110, x + 110 * sx, y), "none", "#e8e0d0", 1.6, op=0.6)
    vignette(d, op=0.55)
    grain(d, 81, 360)
    return d


# =====================================================================================
def unit_door(d, x0, x1, ytop, ybot, col, opened=0.0):
    d.rect(x0, ytop, x1 - x0, ybot - ytop, "#2a1e18", INK, 3)
    h = (ybot - ytop) * (1 - opened)
    d.rect(x0, ytop, x1 - x0, h, col, INK, 3)
    s = ""
    yy = ytop + 8
    while yy < ytop + h - 2:
        s += "M%s %sH%s" % (f(x0 + 2), f(yy), f(x1 - 2))
        yy += max(4, (ybot - ytop) / 14)
    d.path(s, "none", INK, 1.5, op=0.35)
    if opened < 0.9:
        d.rect((x0 + x1) / 2 - 8, ytop + h - 10, 16, 6, "#9aa0a2", INK, 1.5)


@scene
def storage_facility():
    d = Doc(1280, 720)
    sky(d, [(0, "#e6a07c"), (0.5, "#f6cc90"), (1, "#fbe4b4")], 420)
    glow(d, 980, 330, 380, "#fff0c0", 0.7)
    cloud(d, 300, 80, 1.1, "#fbe0c0", 0.8, "#eaa98a")
    cloud(d, 900, 120, 0.8, "#fbe0c0", 0.7, "#eaa98a")
    hills(d, 360, "#c9a08a", 30, 2, 150)
    for i in range(9):
        tree(d, 700 + i * 70, 420, 0.6 + (i % 3) * 0.1, "#8a9a78", i, False, "#6a5040")
    # chain-link fence right
    d.rect(660, 330, 640, 100, "#9aa0a2", op=0.0)
    s = ""
    for x in range(660, 1300, 14):
        s += "M%d 330L%d 430M%d 330L%d 430" % (x, x + 30, x + 30, x)
    cidf = d.clip("M660 330H1290V430H660Z")
    d.begin(clip=cidf)
    d.path(s, "none", "#5a5a5a", 1.4, op=0.5)
    d.end()
    d.path("M660 330H1290", "none", INK, 4)
    for x in range(660, 1290, 120):
        d.rect(x - 3, 320, 6, 112, "#6a6e70", INK, 2)
    # asphalt lot
    d.rect(0, 420, 1280, 300, d.lingrad([(0, "#a08878"), (1, "#7a665c")]))
    d.path("M0 420H1280", "none", INK, 3)
    d.path("M760 470L1280 610M900 450L1280 520", "none", "#f0e0b0", 5, op=0.6)
    d.path("M300 600c40 -10 80 4 120 -6M820 680c30 -8 60 6 100 -4M200 520c30 4 50 -4 70 0", "none", INK, 2, op=0.4)
    # row of units receding (left building)
    d.path(poly([(0, 140), (640, 300), (640, 440), (0, 560)]), "#d8c8b0", INK, 4)
    d.path(poly([(0, 110), (660, 290), (660, 304), (0, 146)]), "#9e4c3f", INK, 3)
    cols = [ROSE, TEAL, "#d9b25a", ROSE, TEAL, "#d9b25a", ROSE, TEAL]
    xs = [0, 150, 280, 380, 460, 520, 570, 610, 640]
    for i in range(len(xs) - 1):
        xa, xb = xs[i] + 10, xs[i + 1] - 6
        ta, tb = xa / 640.0, xb / 640.0
        ya0, yb0 = 160 + 150 * ta, 160 + 150 * tb
        ya1, yb1 = 550 - 116 * ta, 550 - 116 * tb
        opened = 0.75 if i == 1 else 0
        pts = [(xa, ya0), (xb, yb0), (xb, yb1), (xa, ya1)]
        d.path(poly(pts), "#2a1e18" if opened else cols[i], INK, 3)
        if not opened:
            cidd = d.clip(poly(pts))
            d.begin(clip=cidd)
            s = ""
            for k in range(16):
                t = k / 16.0
                s += "M%s %sL%s %s" % (f(xa), f(ya0 + (ya1 - ya0) * t), f(xb), f(yb0 + (yb1 - yb0) * t))
            d.path(s, "none", INK, 1.6, op=0.35)
            d.end()
        else:
            # rolled door at top + peek of contents
            d.path(poly([(xa, ya0), (xb, yb0), (xb, yb0 + 40), (xa, ya0 + 44)]), cols[i], INK, 3)
            d.rect(xa + 20, ya1 - 90, 50, 80, "#8a5a3b", INK, 2)
            d.circle(xa + 100, ya1 - 50, 30, "#c46a5a", INK, 2)
            d.path(poly([(xa, ya0 + 44), (xb, yb0 + 40), (xb + 120, 720), (xa - 60, 720)]), "#ffe0a0", op=0.0)
        # unit number plates (blank)
        d.rect((xa + xb) / 2 - 12 * (1 - ta), (ya0 + yb0) / 2 - 26, 24 * (1 - ta * 0.6), 12, PAPER, INK, 1.5)
    d.path(poly([(0, 140), (640, 300), (640, 440), (0, 560)]), d.lingrad([(0, "#2a1810", 0.25), (1, "#2a1810", 0)], 0, 0, 1, 0))
    # auctioneer's crowd area: rope barrier with posts + folding table
    for x in (720, 860, 1000, 1140):
        d.rect(x - 5, 470, 10, 80, "#c9a24a", INK, 2)
        d.circle(x, 468, 8, BRASS, INK, 2)
    d.path("M720 480Q790 510 860 480Q930 510 1000 480Q1070 510 1140 480", "none", "#8e2f3a", 6)
    d.path("M720 480Q790 510 860 480Q930 510 1000 480Q1070 510 1140 480", "none", INK, 1.5)
    # auction crowd seen from behind (opaque, outlined, varied hats & coats)
    rr = random.Random(5)
    coats = [ROSE, TEAL, "#d9b25a", SAGE, PLUM, "#6f8fb0", "#8a5a3b", "#b86a3a"]
    skins = ["#f0c7a7", "#c88c63", "#8d5b3e", "#e8b896", "#7b4b32"]
    hairs = ["#3b2a20", "#6e625a", "#c9c2b8", "#8e3a24", "#21150f"]
    people = []
    for i in range(8):
        people.append((750 + i * 52 + rr.uniform(-8, 8), 446 + rr.uniform(-4, 4), 0.82))
    for i in range(6):
        people.append((780 + i * 66 + rr.uniform(-10, 10), 470 + rr.uniform(-3, 3), 1.0))
    for k, (x, y, sc) in enumerate(people):
        c = rr.choice(coats)
        w = 22 * sc
        d.path("M%s %sc0 -%s %s -%s %s 0v%sh-%sZ" % (f(x - w), f(y), f(46 * sc), f(w * 2), f(46 * sc), f(w * 2), f(40 * sc), f(w * 2)),
               c, INK, 2.5)
        d.path("M%s %sc0 -%s %s -%s %s -%sv%sh-%sZ" % (f(x + w * 0.2), f(y + 40 * sc), f(30 * sc), f(w * 0.6), f(40 * sc), f(w * 0.8), f(44 * sc),
                                                    f(44 * sc), f(w * 0.8)), shade(c, 0.25), op=0.7)
        d.circle(x, y - 46 * sc, 13 * sc, rr.choice(skins), INK, 2.2)
        hk = k % 4
        hc = rr.choice(hairs)
        if hk == 0:
            d.path("M%s %sh%sl-%s -%sh-%sZ" % (f(x - 22 * sc), f(y - 52 * sc), f(44 * sc), f(9 * sc), f(14 * sc), f(26 * sc)),
                   rr.choice([WOOD, WOOD_D, "#d9c49a"]), INK, 2)
        elif hk == 1:
            d.path("M%s %sa%s %s 0 0 1 %s 0Z" % (f(x - 14 * sc), f(y - 46 * sc), f(14 * sc), f(14 * sc), f(28 * sc)), hc, INK, 2)
        elif hk == 2:
            d.path("M%s %sa%s %s 0 0 1 %s 0Z" % (f(x - 14 * sc), f(y - 48 * sc), f(14 * sc), f(13 * sc), f(28 * sc)),
                   rr.choice([TEAL, ROSE, "#d9b25a"]), INK, 2)
            d.path("M%s %sh%s" % (f(x - 4 * sc), f(y - 49 * sc), f(-14 * sc)), "none", INK, 3)
        else:
            d.path("M%s %sa%s %s 0 0 1 %s 0v%sh-%sZ" % (f(x - 14 * sc), f(y - 44 * sc), f(14 * sc), f(15 * sc), f(28 * sc), f(14 * sc), f(28 * sc)),
                   hc, INK, 2)
        d.path("M%s %sc4 -14 %s -18 %s -18" % (f(x + 8 * sc), f(y - 8 * sc), f(10 * sc), f(14 * sc)), "none", "#ffe0b0", 3, op=0.5)
    # folding table with the auctioneer's bell + cash box
    d.path(poly([(1150, 520), (1270, 520), (1280, 532), (1140, 532)]), "#e6e2da", INK, 3)
    d.line("M1152 532L1144 600M1262 532L1272 600", 4)
    d.path("M1180 520c0 -18 24 -18 24 0Z", BRASS, INK, 2)
    d.rect(1214, 500, 40, 20, "#4f8a4b", INK, 2)
    # long shadows
    d.path(poly([(640, 440), (0, 560), (0, 720), (300, 720)]), "#3b2a20", op=0.18)
    vignette(d, op=0.38)
    grain(d, 91, 360)
    return d


# =====================================================================================
STORAGE_FLOOR = (220, 440, 1060, 700)


@scene
def storage_unit():
    d = Doc(1280, 720)
    bx0, by0, bx1, by1 = 300, 140, 980, 470
    # back wall (corrugated)
    d.rect(bx0, by0, bx1 - bx0, by1 - by0, "#b8b4a8", INK, 4)
    s = ""
    for x in range(bx0 + 10, bx1, 18):
        s += "M%d %dV%d" % (x, by0, by1)
    d.path(s, "none", "#8a867c", 5, op=0.6)
    d.path(s.replace("M", "M3 ").replace("M3 ", "M") if False else s, "none", "#d8d4c8", 1.5, op=0.6)
    # side walls
    for (pts, col) in (([(0, 0), (bx0, by0), (bx0, by1), (0, 720)], "#a39f94"), ([(1280, 0), (bx1, by0), (bx1, by1), (1280, 720)], "#9a968c")):
        d.path(poly(pts), col, INK, 4)
        cid = d.clip(poly(pts))
        d.begin(clip=cid)
        s = ""
        x0 = pts[0][0]
        for k in range(1, 26):
            t = k / 26.0
            x = x0 + (pts[1][0] - x0) * t
            ya = pts[0][1] + (pts[1][1] - pts[0][1]) * t
            yb = pts[3][1] + (pts[2][1] - pts[3][1]) * t
            s += "M%s %sL%s %s" % (f(x), f(ya), f(x), f(yb))
        d.path(s, "none", "#6e6a62", 4, op=0.5)
        d.end()
    # ceiling
    d.path(poly([(0, 0), (1280, 0), (bx1, by0), (bx0, by0)]), "#8a867c", INK, 4)
    # rolled-up door at the top edge (we're looking in from the open door)
    d.rect(0, 0, 1280, 60, "#c46a5a", INK, 4)
    s = ""
    for y in range(10, 60, 10):
        s += "M0 %dH1280" % y
    d.path(s, "none", INK, 2, op=0.4)
    d.rect(0, 52, 1280, 10, "#2a1810", op=0.3)
    # concrete floor (empty: items are placed here by code)
    d.path(poly([(0, 720), (bx0, by1), (bx1, by1), (1280, 720)]), "#a89c8c", INK, 4)
    d.path(poly([(0, 720), (bx0, by1), (bx1, by1), (1280, 720)]), d.lingrad([(0, "#3a2a20", 0.35), (1, "#ffe0a0", 0.25)]))
    d.path("M420 540c60 -10 120 6 160 -4c30 -8 60 4 70 10M780 640c40 -10 90 4 130 -8M380 650c20 4 40 -4 60 0", "none", "#6e6458", 2.5, op=0.5)
    d.ellipse(860, 560, 70, 18, "#6e6458", op=0.25)
    d.ellipse(460, 610, 50, 12, "#6e6458", op=0.2)
    # bare bulb
    d.line("M640 140V200", 2.5)
    glow(d, 640, 214, 300, "#fff0c0", 0.5)
    d.path("M630 200h20v8h-20Z", "#9aa0a2", INK, 2)
    d.circle(640, 220, 13, "#fff6d0", INK, 2.5)
    # cobwebs
    d.path("M300 140l60 0M300 140l0 50M300 140l46 40M314 140c4 10 4 16 -14 18M330 140c6 18 -2 30 -30 30", "none", "#f0ece0", 1.6, op=0.7)
    d.path("M980 140l-60 0M980 140l0 50M980 140l-46 40M966 140c-4 10 -4 16 14 18", "none", "#f0ece0", 1.6, op=0.7)
    # outside golden light spilling in from the open door (front)
    d.path(poly([(0, 60), (1280, 60), (1280, 140), (0, 140)]), "#ffe0a0", op=0.0)
    shaft(d, [(640, 720), (640, 720), (1280, 300), (1280, 720)], "#ffd890", 0.0)
    d.path(poly([(120, 720), (1160, 720), (1000, 520), (280, 520)]), "#ffe6b0", op=0.18)
    d.rect(0, 0, 1280, 720, d.lingrad([(0, "#ffb060", 0.0), (0.5, "#ffb060", 0.08), (1, "#ffc070", 0.22)]))
    # warm light from outside stretching in, with the door frame shadow
    d.path(poly([(0, 720), (180, 560), (1100, 560), (1280, 720)]), "#ffd890", op=0.16)
    d.path(poly([(0, 62), (1280, 62), (1280, 110), (0, 110)]), "#2a1810", op=0.18)
    # floor drain + tape marks + scuffs
    d.ellipse(640, 600, 26, 8, "#6e6458", INK, 2)
    d.path("M624 600h32M640 594v12", "none", INK, 1.5, op=0.6)
    d.path("M330 480l30 0M330 480l0 10M950 480l-30 0M950 480l0 10", "none", "#d9b25a", 5, op=0.7)
    # wall hooks + a stencilled unit number plate (blank) on back wall
    d.rect(600, 160, 80, 30, "#d9b25a", INK, 3, rx=4)
    d.line("M612 175h56", 3, INK, 0.4)
    for x in (360, 920):
        d.path("M%d 260h16v6h-10v10h-6Z" % x, "#6e6a62", INK, 2)
    vignette(d, op=0.5)
    grain(d, 101, 360)
    return d


# =====================================================================================
@scene
def night_street():
    d = mall_exterior(night=True)
    return d


# =====================================================================================
@scene
def diner():
    d = Doc(1280, 720)
    wallpaper(d, 0, 0, 1280, 570, "#f0e2c4", "#e6d0a6", "stripe", op=0.8)
    d.rect(0, 470, 1280, 100, "#c46a5a", op=0.0)
    d.rect(0, 0, 1280, 40, "#2f6f73", INK, 3)
    d.rect(0, 40, 1280, 10, "#c46a5a", INK, 2)
    # windows w/ dusk street (right)
    for x in (760, 1010):
        d.rect(x, 90, 220, 190, "#e8d8b8", INK, 4)
        d.rect(x + 10, 100, 200, 170, d.lingrad([(0, "#7a6a9a"), (0.6, "#e89a7a"), (1, "#f8c890")]), INK, 2)
        d.path("M%d 270V220h30v-30h40v40h30v-20h50v60Z" % (x + 10), "#5a4a6a", op=0.8)
        for k in range(4):
            d.rect(x + 22 + k * 44, 236, 10, 10, "#ffd890")
        d.path("M%d 100V270" % (x + 110), "none", "#e8d8b8", 8)
        d.path("M%d 100V270" % (x + 110), "none", INK, 1.5)
        d.path(poly([(x + 30, 270), (x + 80, 100), (x + 100, 100), (x + 50, 270)]), "#ffffff", op=0.15)
    # pass-through + menu boards (left)
    d.rect(60, 80, 600, 150, "#3a2a20", INK, 4)
    for i in range(3):
        x = 80 + i * 195
        d.rect(x, 96, 180, 118, "#2a3a36", BRASS, 3)
        s = ""
        for k in range(5):
            s += "M%d %dh%d" % (x + 16, 120 + k * 18, 100 + (k * 23) % 40)
            s += "M%d %dh18" % (x + 146, 120 + k * 18)
        d.path(s, "none", "#f4ead7", 3, op=0.8)
    d.rect(140, 250, 440, 70, "#5e3b26", INK, 3)
    d.rect(150, 258, 420, 54, "#ffd890", INK, 2)
    d.rect(150, 258, 420, 54, d.lingrad([(0, "#fff2c8"), (1, "#e8a060")]))
    d.rect(140, 312, 440, 12, "#c9c4bc", INK, 2)
    for x in (240, 380, 500):
        d.circle(x, 300, 14, "#f4ead7", INK, 2)  # plates waiting
    # pendant lights
    for x in (200, 470):
        pendant(d, x, 345, 300, "#c46a5a", 120)
    # counter
    d.path(poly([(0, 430), (720, 430), (740, 452), (0, 452)]), "#e6e2da", INK, 4)
    d.line("M10 436H710", 2.5, "#ffffff", 0.7)
    d.rect(0, 452, 730, 120, "#c46a5a", INK, 4)
    d.rect(0, 452, 730, 14, "#c9c4bc", INK, 2)
    s = ""
    for x in range(20, 730, 40):
        s += "M%d 470V570" % x
    d.path(s, "none", "#9e4c3f", 4, op=0.6)
    # pie case + coffee + napkins on counter
    d.path("M80 430v-50a60 50 0 0 1 120 0v50Z", "#e8f4f4", INK, 3, op=0.6)
    d.ellipse(140, 418, 46, 10, "#d9b25a", INK, 2)
    d.path("M100 414l40 -10l40 10Z", "#c46a5a", INK, 2)
    d.circle(140, 330, 6, "#9aa0a2", INK, 2)
    d.path("M300 430l6 -46h40l6 46Z", "#24303f", INK, 2.5)
    d.path("M302 400h48", "none", "#9a6a46", 10, op=0.8)
    d.path("M352 398c14 0 14 22 0 22", "none", INK, 3)
    d.rect(440, 404, 36, 26, "#c9c4bc", INK, 2)
    d.path("M446 404l4 -14h16l4 14", "#ffffff", INK, 1.5)
    d.rect(560, 410, 18, 20, "#c46a5a", INK, 2, rx=3)
    d.rect(584, 412, 16, 18, "#d9b25a", INK, 2, rx=3)
    # booths (right)
    d.path(poly([(760, 300), (1280, 300), (1280, 560), (760, 560)]), "#9e4c3f", INK, 4)
    for x in range(780, 1280, 50):
        d.line("M%d 310V420" % x, 3, "#7d3a30", 0.7)
    d.rect(760, 420, 520, 40, "#c46a5a", INK, 3, rx=10)
    d.rect(800, 380, 440, 16, "#e6e2da", INK, 3)
    d.rect(1010, 396, 20, 120, "#b7bcbc", INK, 2)
    d.rect(840, 356, 30, 24, "#f4ead7", INK, 2, rx=4)
    d.path("M1100 380l6 -26h26l6 26Z", "#e8f4f4", INK, 2)
    # checker floor
    d.rect(0, 570, 1280, 150, "#f0e6d2")
    rows = [570, 592, 620, 656, 700, 760]
    chk = []
    vp = 640
    for j in range(len(rows) - 1):
        ya, yb = rows[j], rows[j + 1]
        ta = (ya - 570) / 150.0; tb = (yb - 570) / 150.0
        for i in range(-14, 30):
            if (i + j) % 2:
                continue
            x0 = i * 70 - 300; x1 = x0 + 70
            X = lambda x, t: vp + (x - vp) * (0.6 + 0.4 * t)
            chk.append(poly([(X(x0, ta), ya), (X(x1, ta), ya), (X(x1, tb), yb), (X(x0, tb), yb)]))
    d.path("".join(chk), "#2f6f73", op=0.8)
    d.path("M0 570H1280", "none", INK, 3)
    # counter stools (chrome post, red vinyl seat) standing on the checker floor
    for i, x in enumerate((110, 290, 470, 650)):
        d.ellipse(x + 6, 700, 46, 9, "#2a1810", op=0.25)
        d.rect(x - 5, 596, 10, 100, "#b7bcbc", INK, 2.5)
        d.line("M%d 600V694" % (x - 1), 2, "#ffffff", 0.6)
        d.path("M%d 650h44" % (x - 22), "none", INK, 7)
        d.path("M%d 650h44" % (x - 22), "none", "#c9c4bc", 4)
        d.ellipse(x, 694, 32, 8, "#9aa0a2", INK, 2.5)
        d.path("M%d 596c0 -12 88 -12 88 0v8c0 10 -88 10 -88 0Z" % (x - 44), "#9e4c3f", INK, 3)
        d.ellipse(x, 592, 44, 12, "#c46a5a", INK, 3)
        d.ellipse(x - 12, 589, 18, 4, "#e8907a", op=0.8)
    vignette(d, op=0.36)
    grain(d, 111, 360)
    return d
