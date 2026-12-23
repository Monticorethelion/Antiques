# Round-3 scenes. exec'd by gen_bgs.py after scenes2.py; each @scene here replaces the older one.
# Layer rule for every scene: (1) far plane with warm gradient + atmospheric fade, (2) a hero
# midground drawn at prop quality (outlines, 3 tones, wear, grain), (3) a cropped foreground frame.
# One light direction per scene (K.SUN), cast shadows for every object, rim light, grain + vignette.
import kit as K
from kit import KDoc, sm, P, dots, poly, CREAM, OXBLOOD, FOREST, NAVY, TAN, MUSTARD, DELFT, CELADON, AMBER, BOTTLE

SH = K.SHADOW


def persp_strips(d, quad, n, cols, power=1.0, op=None):
    """Fill a perspective quad (far-top, far-bottom, near-bottom, near-top) with n alternating strips."""
    (ax, ay), (bx, by), (cx, cy), (ex, ey) = quad
    paths = ["" for _ in cols]
    for i in range(n):
        t0 = (i / n) ** power; t1 = ((i + 1) / n) ** power
        p = [(ax + (ex - ax) * t0, ay + (ey - ay) * t0), (ax + (ex - ax) * t1, ay + (ey - ay) * t1),
             (bx + (cx - bx) * t1, by + (cy - by) * t1), (bx + (cx - bx) * t0, by + (cy - by) * t0)]
        paths[i % len(cols)] += poly(p)
    for p, c in zip(paths, cols):
        d.path(p, c, op=op)


# =====================================================================================
@scene
def storage_unit():
    K.SUN = 1
    d = KDoc(1280, 720)
    bx0, by0, bx1, by1 = 300, 140, 980, 470
    # ---- far plane: back wall (corrugated, dim, cool shadow at the back)
    K.corrugated(d, bx0, by0, bx1 - bx0, by1 - by0, "#a7a196", pitch=17, op=0.55)
    d.rect(bx0, by1 - 26, bx1 - bx0, 26, "#d9b25a", op=0.55)            # faded safety stripe
    d.path("".join("M%d %dl18 -26h14l-18 26Z" % (x, by1) for x in range(bx0 + 6, bx1 - 20, 44)), "#3a3028", op=0.35)
    d.rect(bx0, by0, bx1 - bx0, by1 - by0, d.lingrad([(0, "#24180f", 0.45), (1, "#24180f", 0.15)]))
    # rust streaks + a scuffed patch on the back wall
    d.path("M372 190c2 40 -2 80 2 120M376 196c1 20 -1 40 1 60M880 160c-2 60 2 110 -1 170M884 170c1 30 -1 50 1 80",
           "none", "#8a4a2a", 3, 0.35)
    d.rect(bx0, by0, bx1 - bx0, by1 - by0, "none", INK, 4)
    # ---- side walls: corrugated in perspective
    for side in (-1, 1):
        if side < 0:
            quad = [(bx0, by0), (bx0, by1), (0, 720), (0, 98)]
        else:
            quad = [(bx1, by0), (bx1, by1), (1280, 720), (1280, 98)]
        persp_strips(d, quad, 44, ["#b2ab9e", "#8c867a", "#9f998c"], power=1.6)
        d.path(poly(quad), d.lingrad([(0, "#24180f", 0.5), (1, "#24180f", 0.05)], user=(quad[0][0], 300, quad[3][0], 300)))
        # yellow stripe along the base of the wall
        d.path(poly([quad[1], (quad[1][0], quad[1][1] - 26), (quad[2][0], quad[2][1] - 70), quad[2]]), "#d9b25a", op=0.55)
        d.path(poly(quad), "none", INK, 4)
    # ---- ceiling: steel deck + joists receding to the back wall
    d.path(poly([(0, 0), (1280, 0), (1280, 98), (bx1, by0), (bx0, by0), (0, 98)]), "#6e675e")
    s = ""
    for t in (0.0, 0.25, 0.5, 0.75, 1.0):
        xa = 0 + 1280 * t; xb = bx0 + (bx1 - bx0) * t
        s += "M%d %dL%d %d" % (xa, 60, xb, by0)
    d.path(s, "none", "#4a443c", 10)
    d.path(s, "none", "#8a8278", 3, 0.6)
    d.path(poly([(0, 0), (1280, 0), (1280, 98), (bx1, by0), (bx0, by0), (0, 98)]), "none", INK, 4)
    # bulb (off) on its cord + conduit
    d.path("M640 %dV200M%d %dH600" % (by0, bx0, by0 + 6), "none", INK, 2.5)
    d.path("M630 198h20v9h-20Z", "#9aa0a2", INK, 2)
    d.circle(640, 216, 12, "#e8e0c8", INK, 2.5)
    d.path("M634 210q-2 6 2 10", "none", "#ffffff", 2, 0.8)
    # cobwebs in the back corners
    d.path("M300 140l60 0M300 140l0 50M300 140l46 40M314 140c4 10 4 16 -14 18M330 140c6 18 -2 30 -30 30M346 140c6 26 -4 44 -46 44",
           "none", "#efe8d8", 1.4, 0.7)
    d.path("M980 140l-60 0M980 140l0 50M980 140l-46 40M966 140c-4 10 -4 16 14 18M950 140c-6 18 2 30 30 30", "none", "#efe8d8", 1.4, 0.7)
    # ---- floor: sealed concrete with joints, dust, scuffs, oil stain
    fl = [(0, 720), (bx0, by1), (bx1, by1), (1280, 720)]
    d.path(poly(fl), d.lingrad([(0, "#857a6c"), (0.45, "#a89a86"), (1, "#c8b498")], user=(0, by1, 0, 720)))
    # expansion joints (perspective)
    s = "M640 %dL640 720M%d %dL%d %d" % (by1, (bx0 + 640) / 2, by1, 320, 720)
    s += "M%d %dL%d %d" % ((bx1 + 640) / 2, by1, 960, 720)
    s += "M%d %dH%dM%d %dH%d" % (bx0 - 70, 528, bx1 + 70, bx0 - 180, 610, bx1 + 180)
    d.path(s, "none", "#5e554a", 2.2, 0.55)
    d.path(s.replace("M640 ", "M642 "), "none", "#e8dcc4", 1, 0.3)
    r = random.Random(41)
    # dust drifts along the wall bases
    d.path(poly([(bx0, by1), (bx1, by1), (bx1 + 60, by1 + 26), (bx0 - 60, by1 + 26)]), "#d8c8a8", op=0.35)
    d.path(sm([(bx0 - 20, by1 + 16), (bx0 + 120, by1 + 8), (bx0 + 300, by1 + 20), (bx1 - 200, by1 + 10), (bx1 + 20, by1 + 18),
               (bx1 + 40, by1 + 30), (bx0 - 40, by1 + 30)]), "#e6d6b6", op=0.35)
    # scuffs / dolly tracks
    sc = ""
    for _ in range(26):
        x = r.uniform(120, 1160); y = r.uniform(490, 715)
        L = r.uniform(14, 60) * (y - 400) / 300
        sc += "M%d %dq%d %d %d %d" % (x, y, L / 2, r.uniform(-4, 4), L, r.uniform(-3, 3))
    d.path(sc, "none", "#5a5046", 2, 0.35)
    # (round 5: the oil stain moved off the item stage, into the right-hand corner by the flattened box)
    d.path(sm([(1090, 668), (1130, 660), (1166, 670), (1150, 684), (1104, 684)]), "#3a2e26", op=0.36)
    # grit dots
    dots(d, [(r.uniform(60, 1220), r.uniform(480, 715)) for _ in range(70)], "#5a5046", 2.2, 0.45)
    dots(d, [(r.uniform(60, 1220), r.uniform(480, 715)) for _ in range(40)], "#efe2c8", 2, 0.5)
    # ---- leftovers at the sides (outside the item rect): leaning pallet, cardboard, tape roll, cord
    K.cast_floor(d, 210, 548, 120, 90, op=0.2, rise=-0.25)
    pal = [(150, 640), (262, 560), (258, 300), (150, 370)]
    d.path(poly(pal), "#b99060", INK, 3)
    for i in range(5):
        t0 = i / 5 + 0.03; t1 = t0 + 0.13
        a = (pal[3][0] + (pal[2][0] - pal[3][0]) * t0, pal[3][1] + (pal[2][1] - pal[3][1]) * t0)
        b = (pal[3][0] + (pal[2][0] - pal[3][0]) * t1, pal[3][1] + (pal[2][1] - pal[3][1]) * t1)
        c = (pal[0][0] + (pal[1][0] - pal[0][0]) * t1, pal[0][1] + (pal[1][1] - pal[0][1]) * t1)
        e = (pal[0][0] + (pal[1][0] - pal[0][0]) * t0, pal[0][1] + (pal[1][1] - pal[0][1]) * t0)
        d.path(poly([a, b, c, e]), ["#caa070", "#b88e5e", "#d2ac7c"][i % 3], INK, 2)
        d.path("M%d %dL%d %d" % ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2 + 20, (c[0] + e[0]) / 2, (c[1] + e[1]) / 2 - 30), "none", "#8a6a44", 1.4, 0.6)
    for t in (0.06, 0.5, 0.94):
        a = (pal[3][0] + (pal[0][0] - pal[3][0]) * t, pal[3][1] + (pal[0][1] - pal[3][1]) * t)
        b = (pal[2][0] + (pal[1][0] - pal[2][0]) * t, pal[2][1] + (pal[1][1] - pal[2][1]) * t)
        d.path("M%d %dL%d %d" % (a[0] - 6, a[1], b[0] - 6, b[1]), "none", INK, 16)
        d.path("M%d %dL%d %d" % (a[0] - 6, a[1], b[0] - 6, b[1]), "none", "#8a6440", 11)
    dots(d, [(170, 400), (240, 340), (170, 620), (240, 580)], INK, 3.5)
    # flattened box + tape roll on the right
    K.cast_floor(d, 1070, 560, 150, 60, op=0.18, rise=-0.2)
    d.path("M1000 560l120 -10l90 40l-130 14Z", "#c9a070", INK, 3)
    d.path("M1040 556l100 32M1020 558l14 6", "none", "#8a6a44", 2)
    d.path("M1060 572l40 -4", "none", "#e8d8b0", 6, 0.8)
    d.ellipse(1176, 618, 20, 9, "#d9c49a", INK, 2.5)
    d.ellipse(1176, 618, 9, 4, "#8a7a5a", INK, 1.5)
    d.path("M1196 620q30 10 40 40t-20 40", "none", INK, 3)
    d.path("M1196 620q30 10 40 40t-20 40", "none", "#c46a5a", 1.5)
    # ---- light: golden daylight spilling in from the open door behind us
    K.light_pool(d, [(30, 720), (230, 560), (1030, 560), (1250, 720)], "#ffd48a", 0.34)
    # long shadows of the door rails / our silhouettes stretch into the unit
    d.path(poly([(30, 720), (70, 720), (420, 500), (404, 500)]), SH, op=0.22)
    d.path(poly([(1210, 720), (1250, 720), (900, 500), (884, 500)]), SH, op=0.18)
    # (round 5: no figure shadows on the floor - that area is the clear stage for item sprites)
    # reveal lighting: the low sun rakes the lower back wall gold under the door lip's shadow, the bare
    # bulb is switched on, and a warm stage pool sits where the unit's contents will be placed
    d.rect(bx0, by0, bx1 - bx0, by1 - by0, d.lingrad([(0, "#ffcf80", 0), (0.45, "#ffcf80", 0.05), (1, "#ffcf80", 0.42)]))
    d.path("M%d %dL%d %dL%d %dL%d %dZ" % (bx0 + 40, by1, bx0 + 150, by0 + 70, bx0 + 210, by0 + 70, bx0 + 130, by1), "#fff4d0", op=0.12)
    d.path("M%d %dL%d %dL%d %dL%d %dZ" % (bx1 - 220, by1, bx1 - 150, by0 + 90, bx1 - 110, by0 + 90, bx1 - 160, by1), "#fff4d0", op=0.1)
    K.glow(d, 640, 222, 230, "#ffe2a0", 0.55)
    d.circle(640, 216, 12, "#fff6d0", INK, 2.5)
    K.glow(d, 640, 216, 40, "#ffffff", 0.8)
    K.beam(d, [(624, 228), (656, 228), (980, 690), (300, 690)], "#fff0c0", 0.16)
    d.ellipse(640, 610, 420, 110, d.radgrad([(0, "#ffe0a0", 0.42), (0.6, "#ffd890", 0.16), (1, "#ffd890", 0)], 0, 0, 1, bbox=True))
    # darker, cooler upper corners so the eye drops to the stage
    d.path(poly([(0, 98), (bx0, by0), (bx0, by0 + 120), (0, 360)]), SH, op=0.25)
    d.path(poly([(1280, 98), (bx1, by0), (bx1, by0 + 120), (1280, 360)]), SH, op=0.25)
    # warm rim on the near wall ribs
    d.path("M0 98L300 140M1280 98L980 140", "none", K.RIM, 3, 0.35)
    dust(d, 77, (120, 160, 1160, 640), 40, "#fff1c8", 0.6)
    dust(d, 78, (420, 240, 860, 620), 46, "#fff6d8", 0.85)
    # ---- foreground: rolled-up door lip, side rails, handle (cropped, slightly out of focus)
    d.rect(0, 0, 1280, 70, "#b85a4a")
    d.path("".join("M0 %dH1280" % y for y in range(8, 70, 12)), "none", "#8a3a2e", 4, 0.8)
    d.path("".join("M0 %dH1280" % y for y in range(12, 70, 12)), "none", "#e08a74", 2, 0.6)
    d.rect(0, 62, 1280, 14, "#5a5048", INK, 3)
    d.path("M0 66H1280", "none", "#c8c0b0", 2, 0.6)
    d.rect(0, 76, 1280, 26, d.lingrad([(0, SH, 0.45), (1, SH, 0)]))
    for x in (380, 900):
        d.path("M%d 76v22h40v-22" % x, "none", INK, 9)
        d.path("M%d 76v22h40v-22" % x, "none", "#9aa0a2", 5)
    d.path("M636 76h8v16h-8Z", "#c9a24a", INK, 2)
    for x, w in ((0, 34), (1246, 34)):
        d.rect(x, 0, w, 720, "#4a443e")
        d.rect(x + (w - 10 if x == 0 else 0), 0, 10, 720, "#7a746c")
        d.path("M%d 0V720" % (x + (w if x == 0 else 0)), "none", INK, 3)
        dots(d, [(x + 17, y) for y in range(40, 720, 90)], "#2a241e", 6)
    K.finish(d, 101, vig=0.55, grade=0.12)
    return d


# =====================================================================================
def person(d, x, y, s, coat, hem=-70, sw=20, hw=None, legs="#3a3440", skin="#c88c63", hair="#2b1e18", style="short",
           hat=None, hat_col=None, prop=None, facing=1, shoes="#2a1e18", arm_col=None, collar=None):
    """Standing figure seen from behind / 3/4 back (~180*s px tall). Lit from the SUN side with a warm rim."""
    hw = hw or sw + 4
    lp = sm(P(x, y, s, [(-15, hem + 6, 'c'), (-3, hem + 6, 'c'), (-5, -2, 'c'), (-14, -2, 'c')]))
    rp = sm(P(x, y, s, [(2, hem + 6, 'c'), (15, hem + 6, 'c'), (13, -2, 'c'), (4, -2, 'c')]))
    d.path(lp + rp, legs, INK, 2.2)
    d.path(sm(P(x, y, s, [(-17, 0, 'c'), (-2, 0, 'c'), (-3, -6), (-14, -7)])) + sm(P(x, y, s, [(2, 0, 'c'), (18, 0, 'c'), (16, -6), (4, -7)])), shoes, INK, 2)
    ac = arm_col or shade(coat, 0.12)
    for sg in (-1, 1):
        if prop == "phone" and sg == facing:
            a = "M%s %sQ%s %s %s %s" % (f(x + sg * sw * s), f(y - 146 * s), f(x + sg * (sw + 14) * s), f(y - 120 * s), f(x + sg * 8 * s), f(y - 122 * s))
        else:
            a = "M%s %sQ%s %s %s %s" % (f(x + sg * sw * s), f(y - 146 * s), f(x + sg * (sw + 10) * s), f(y - 112 * s), f(x + sg * (sw + 5) * s), f(y - 82 * s))
        d.path(a, "none", INK, 17 * s)
        d.path(a, "none", ac, 12 * s)
    torso = sm(P(x, y, s, [(-sw, -150), (-sw - 3, -124), (-hw, hem, 'c'), (hw, hem, 'c'), (sw + 3, -124), (sw, -150), (9, -158), (-9, -158)]))
    side = -K.SUN
    K.shaded(d, torso, coat, [(poly(P(x, y, s, [(side * 4, -170), (side * 40, -170), (side * 40, 10), (side * 8, 10)])), shade(coat, 0.22)),
                              ("M0 0", "none")], sw=2.4)
    d.path("M%s %sQ%s %s %s %s" % (f(x - 4 * s), f(y - 150 * s), f(x - 2 * s), f(y + (hem - 150) / 2 * s), f(x), f(y + hem * s)), "none", shade(coat, 0.3), 1.6, 0.7)
    rim_x = x - K.SUN * (sw + 2) * s
    d.path("M%s %sQ%s %s %s %s" % (f(rim_x), f(y - 146 * s), f(rim_x - K.SUN * 3 * s), f(y - 120 * s), f(x - K.SUN * (hw - 2) * s), f(y + hem * s)), "none", K.RIM, 2.4, 0.5)
    if collar:
        d.path(sm(P(x, y, s, [(-12, -160), (12, -160), (14, -148), (0, -144), (-14, -148)])), collar, INK, 2)
    d.rect(x - 5 * s, y - 166 * s, 10 * s, 12 * s, shade(skin, 0.15), INK, 1.6)
    hx, hy = x + facing * 2 * s, y - 176 * s
    F = facing
    d.ellipse(hx, hy, 13 * s, 15 * s, skin, INK, 2.2)
    # profile sliver: brow, nose and chin on the facing side (3/4 back view)
    d.path(sm(P(hx, hy, s, [(F * 11, -6), (F * 14, 0), (F * 16, 5, 'c'), (F * 13, 6), (F * 13, 10), (F * 9, 14)]), False), skin, INK, 1.8)
    back = [(F * 9, -9), (F * 3, -16), (-F * 7, -16), (-F * 13, -8), (-F * 14, 4), (-F * 8, 13), (-F * 1, 11), (F * 1, 2), (F * 4, -5)]
    if style == "short":
        d.path(sm(P(hx, hy, s, back)), hair, INK, 2)
    elif style == "bun":
        d.path(sm(P(hx, hy, s, back)), hair, INK, 2)
        d.circle(hx - F * 13 * s, hy - 2 * s, 7.5 * s, hair, INK, 2)
        d.path("M%s %sq%s -8 %s -6" % (f(hx + F * 6 * s), f(hy - 12 * s), f(-F * 8 * s), f(-F * 16 * s)), "none", shade(hair, -0.4), 1.6, 0.8)
    elif style == "curly":
        pts = [(hx + (-F * math.cos(a) * 12 - F * 2) * s, hy + (math.sin(a) * 13 - 3) * s) for a in [i * 0.55 - 1.9 for i in range(8)]]
        d.path(sm(P(hx, hy, s, back)), hair)
        dots(d, pts, INK, 14 * s)
        dots(d, pts, hair, 11 * s)
        d.circle(hx - F * 4 * s, hy - 4 * s, 12 * s, hair)
    elif style == "pony":
        d.path(sm(P(hx, hy, s, [(-F * 12, -2), (-F * 22, 8), (-F * 20, 30), (-F * 14, 18), (-F * 10, 6)])), hair, INK, 2)
        d.path(sm(P(hx, hy, s, back)), hair, INK, 2)
    elif style == "bald":
        d.path(sm(P(hx, hy, s, [(-F * 13, -4), (-F * 14, 4), (-F * 8, 12), (F * 0, 10), (F * 1, 4), (-F * 6, 4)])), hair, INK, 1.8)
    d.ellipse(hx + F * 2 * s, hy + 2 * s, 3.2 * s, 5 * s, shade(skin, 0.1), INK, 1.6)   # ear
    hc = hat_col or WOOD
    if hat == "cap":
        d.path(sm(P(hx, hy, s, [(-15, -4, 'c'), (-14, -12), (-4, -18), (8, -17), (15, -8), (15, -4, 'c')])), hc, INK, 2)
        d.path(sm(P(hx, hy, s, [(facing * 10, -6), (facing * 26, -4), (facing * 24, 0), (facing * 8, -2)])), shade(hc, 0.2), INK, 2)
    elif hat == "flat":
        d.path(sm(P(hx, hy, s, [(-16, -4, 'c'), (-12, -14), (2, -18), (16, -12), (facing * 22, -4, 'c')])), hc, INK, 2)
    elif hat == "beanie":
        d.path(sm(P(hx, hy, s, [(-15, -2, 'c'), (-14, -14), (0, -22), (14, -14), (15, -2, 'c')])), hc, INK, 2)
        d.path("M%s %sh%s" % (f(hx - 14 * s), f(hy - 4 * s), f(28 * s)), "none", shade(hc, 0.3), 4 * s)
    d.path("M%s %sa13 15 0 0 %d %s %s" % (f(hx - K.SUN * 9 * s), f(hy - 11 * s), 0 if K.SUN > 0 else 1, f(-K.SUN * 4 * s), f(20 * s)), "none", K.RIM, 2.4, 0.6)
    if prop == "bag":
        bx = x + facing * (sw + 6) * s
        d.path("M%s %sq%s %s %s 0" % (f(bx - 8 * s), f(y - 100 * s), f(8 * s), f(-16 * s), f(16 * s)), "none", INK, 2.4)
        d.path(poly(P(bx, y, s, [(-14, -100), (14, -100), (17, -74), (-17, -74)])), K.OXBLOOD, INK, 2.2)
        d.path("M%s %sh%s" % (f(bx - 12 * s), f(y - 94 * s), f(24 * s)), "none", BRASS, 1.6)
    elif prop == "phone":
        px = x + facing * 8 * s
        d.rect(px - 5 * s, y - 136 * s, 10 * s, 16 * s, "#1a1a22", INK, 1.6, rx=2 * s)
        K.glow(d, px, y - 128 * s, 16 * s, "#bfe8ff", 0.5)
    elif prop == "cane":
        cx = x + facing * (sw + 8) * s
        d.path("M%s %sV%sq0 -8 -8 -8" % (f(cx), f(y), f(y - 84 * s)), "none", INK, 6 * s)
        d.path("M%s %sV%sq0 -8 -8 -8" % (f(cx), f(y), f(y - 84 * s)), "none", WOOD, 3 * s)
    elif prop == "coffee":
        cx = x + facing * (sw + 6) * s
        d.path(poly(P(cx, y, s, [(-6, -96), (6, -96), (5, -80), (-5, -80)])), CREAM, INK, 1.8)
        d.rect(cx - 6 * s, y - 92 * s, 12 * s, 5 * s, WOOD)


@scene
def storage_facility():
    K.SUN = -1
    d = KDoc(1280, 720)
    HZ = 374
    # ---- sky + far plane
    d.rect(0, 0, 1280, HZ + 10, d.lingrad([(0, "#d88a74"), (0.45, "#f0b482"), (0.8, "#fad6a0"), (1, "#fde6b8")]))
    K.glow(d, 1120, 300, 520, "#fff2c8", 0.9)
    d.circle(1120, 300, 40, "#fff6dc")
    for (cx, cy, sc) in ((300, 90, 1.3), (760, 60, 0.9), (1000, 170, 0.7), (520, 190, 0.6)):
        cloud(d, cx, cy, sc, "#fbe0c4", 0.85, "#e8a088")
        d.path("M%d %dq%d -6 %d 0" % (cx - 80 * sc, cy + 12 * sc, 80 * sc, 170 * sc), "none", "#fff4d8", 3, 0.7)
    # distant ridge + town + water tower (atmospheric fade)
    hills(d, 352, "#e0ae94", 26, 8, 190, bottom=HZ + 20)
    hills(d, 366, "#cf9c84", 18, 9, 120, bottom=HZ + 20)
    d.path("M1180 %dv-74M1210 %dv-74M1176 300h40" % (HZ, HZ), "none", "#b88a78", 4)
    d.path("M1170 300q25 -30 50 0v-16q-25 -24 -50 0Z", "#b88a78")
    # tree line beyond the fence (two value layers, clustered canopies)
    r = random.Random(12)
    for layer, (col, y0, sc) in enumerate((("#b49a80", HZ + 4, 0.8), ("#8e8a6a", HZ + 14, 1.0))):
        s = ""
        x = 640
        while x < 1300:
            w = r.uniform(40, 80) * sc; h = r.uniform(50, 90) * sc
            s += "M%d %dc%d %d %d %d %d 0c%d %d %d %d %d 0Z" % (x, y0, -4, -h * 0.9, w * 0.5, -h * 1.2, w * 0.55, w * 0.3, -h * 0.9, w * 0.55, -h * 0.4, w * 0.45)
            x += w * 0.85
        d.path(s, col)
        if layer:
            d.path(s, "none", "#fff0c0", 2, 0.35)
    # power line poles
    d.path("M760 %dV230M1060 %dV214M746 240h28M1046 224h28" % (HZ + 10, HZ + 10), "none", "#6a5a50", 4)
    d.path("M600 262Q680 270 760 240Q910 262 1060 224Q1180 250 1300 230", "none", "#5a4a40", 1.5, 0.7)
    # chain-link fence across the back
    FY0, FY1 = 300, HZ + 46
    fx0 = 700
    cl = ""
    for x in range(fx0, 1290, 12):
        cl += "M%d %dl50 %dM%d %dl-50 %d" % (x, FY0, FY1 - FY0, x + 50, FY0, FY1 - FY0)
    cid = d.clip("M%d %dH1280V%dH%dZ" % (fx0, FY0, FY1, fx0))
    d.begin(clip=cid)
    d.path(cl, "none", "#6a6460", 1.3, 0.5)
    d.end()
    d.path("M%d %dH1280M%d %dH1280" % (fx0, FY0, fx0, FY1 - 6), "none", "#5a5450", 4)
    d.path("".join("M%d %dc6 -8 12 -8 18 0" % (x, FY0 - 2) for x in range(fx0, 1280, 18)), "none", "#6a6460", 1.6, 0.7)
    for x in range(fx0, 1290, 110):
        d.rect(x - 4, FY0 - 12, 8, FY1 - FY0 + 14, "#7a7470", INK, 2)
        d.path("M%d %dV%d" % (x + 2, FY0 - 10, FY1), "none", K.RIM, 2, 0.6)
    # ---- ground: asphalt lot with patches, cracks, painted lines, weeds
    g = d.lingrad([(0, "#b49a88"), (0.4, "#94806e"), (1, "#6e5e52")], user=(0, HZ, 0, 720))
    d.rect(0, HZ, 1280, 720 - HZ, g)
    d.path("M0 %dH1280" % HZ, "none", INK, 2, 0.6)
    d.path(sm([(700, 520), (840, 506), (980, 530), (920, 560), (760, 556)]), "#7e6c5e", op=0.6)
    d.path(sm([(80, 640), (260, 620), (420, 650), (300, 690), (120, 680)]), "#7a685a", op=0.5)
    cr = "M560 700l30 -40l-6 -20l24 -30M1000 640l40 -24l30 6l40 -30M200 560l40 -10l14 -20M860 470l26 -10l20 4"
    d.path(cr, "none", "#3a2e26", 2.2, 0.6)
    d.path("M1140 720L860 420M1280 640L1010 420", "none", "#f0e2b8", 7, 0.55)
    tufts = "".join("M%d %dl-4 -12M%d %dl2 -14M%d %dl6 -10" % (x, y, x + 3, y, x + 6, y) for x, y in ((612, 640), (1060, 616), (254, 542), (930, 470)))
    d.path(tufts, "none", "#6a7a4a", 2.4)
    # puddle reflecting the sky
    d.path(sm([(860, 640), (960, 628), (1060, 640), (1000, 656), (900, 656)]), "#f0c49a", op=0.75)
    d.path("M890 642h60M980 648h40", "none", "#fff2d0", 2, 0.8)
    # ---- the row of units (perspective facade receding toward VP)
    VX, VY = 988, 374
    def fy(x, y0):
        return y0 + (VY - y0) * x / VX
    top0, bot0 = 110, 610
    d.path(poly([(0, fy(0, top0) - 30), (720, fy(720, top0) - 18), (720, fy(720, bot0)), (0, bot0)]), "#d8c6aa", INK, 3)
    # roof fascia
    d.path(poly([(0, top0 - 34), (730, fy(730, top0 - 34)), (730, fy(730, top0)), (0, top0)]), "#9e4c3f", INK, 3)
    d.path(poly([(0, top0 - 34), (730, fy(730, top0 - 34)), (730, fy(730, top0 - 26)), (0, top0 - 22)]), "#c06a58")
    xs = [0, 196, 352, 470, 556, 622, 672, 712]
    cols = ["#b8584a", TEAL, "#c9a24a", "#b8584a", "#3f7f74", "#c9a24a", "#b8584a"]
    OPEN = 1
    for i in range(len(xs) - 1):
        xa, xb = xs[i] + 18 * (1 - xs[i] / 800), xs[i + 1] - 6
        ya0, yb0 = fy(xa, top0 + 34), fy(xb, top0 + 34)
        ya1, yb1 = fy(xa, bot0), fy(xb, bot0)
        q = [(xa, ya0), (xb, yb0), (xb, yb1), (xa, ya1)]
        if i == OPEN:
            d.path(poly(q), "#24180f", INK, 3)
            # glimpse of contents in the dark: rolled rug, lamp, bike wheel, boxes, chair
            gx, gy = xa, ya1
            d.path(poly([(gx + 10, gy - 4), (gx + 70, gy - 6), (gx + 70, gy - 60), (gx + 10, gy - 58)]), "#6a4a32", INK, 2)
            d.path(poly([(gx + 20, gy - 58), (gx + 64, gy - 60), (gx + 60, gy - 96), (gx + 24, gy - 94)]), "#8a6a44", INK, 2)
            d.circle(gx + 118, gy - 40, 34, "none", "#8a8a8a", 3)
            d.path("M%d %dl0 -68M%d %dl34 0" % (gx + 118, gy - 6, gx + 84, gy - 40), "none", "#8a8a8a", 1.5)
            d.path("M%d %dl10 -90l40 0l10 90" % (gx + 76, gy - 120), "#c98a6a", INK, 2)
            d.path(poly([(gx + 82, gy - 210), (gx + 128, gy - 210), (gx + 138, gy - 176), (gx + 72, gy - 176)]), "#d9b88a", INK, 2)
            d.path("M%d %dv-50" % (gx + 104, gy - 120), "none", INK, 3)
            d.path("M%d %dl70 -30" % (gx + 20, gy - 110), "none", "#a05a4a", 14)
            d.path(poly(q), d.lingrad([(0, "#24180f", 0.0), (1, "#24180f", 0.55)], user=(0, ya0, 0, ya1)))
            # rolled-up door bundle at the top
            d.path(poly([(xa, ya0), (xb, yb0), (xb, yb0 + 30), (xa, ya0 + 34)]), cols[i], INK, 3)
            d.path("M%d %dL%d %dM%d %dL%d %d" % (xa, ya0 + 12, xb, yb0 + 10, xa, ya0 + 24, xb, yb0 + 21), "none", INK, 1.5, 0.4)
            # the sun reaches in: warm wedge on the floor of the open unit
            d.path(poly([(xa + 60, ya1), (xb, yb1), (xb - 30, yb1 - 20), (xa + 90, ya1 - 24)]), "#ffd890", op=0.35)
            continue
        c = cols[i]
        n = max(8, int((ya1 - ya0) / 11))
        paths = ["", ""]
        for k in range(n):
            t0 = k / n; t1 = (k + 0.5) / n
            paths[0] += poly([(xa, ya0 + (ya1 - ya0) * t0), (xb, yb0 + (yb1 - yb0) * t0), (xb, yb0 + (yb1 - yb0) * t1), (xa, ya0 + (ya1 - ya0) * t1)])
        d.path(poly(q), c)
        d.path(paths[0], shade(c, 0.18), op=0.8)
        # dents, rust at the bottom, handle + padlock hasp
        d.path(poly([(xa, ya1 - 18), (xb, yb1 - 14), (xb, yb1), (xa, ya1)]), "#7a3a24", op=0.35)
        mx = (xa + xb) / 2; my = (ya1 + yb1) / 2
        hsz = max(4, (xb - xa) / 14)
        d.rect(mx - hsz * 1.5, my - hsz * 3.2, hsz * 3, hsz * 1.1, "#9aa0a2", INK, 1.5)
        d.path("M%s %sa%s %s 0 0 1 %s 0" % (f(mx - hsz * 0.6), f(my - hsz * 1.6), f(hsz * 0.6), f(hsz * 0.6), f(hsz * 1.2)), "none", INK, 1.6)
        d.rect(mx - hsz * 0.8, my - hsz * 1.6, hsz * 1.6, hsz * 1.4, BRASS, INK, 1.2)
        d.path(poly(q), "none", INK, 3)
        # unit number plate (blank enamel)
        pw = (xb - xa) * 0.22
        d.rect(mx - pw / 2, (ya0 + yb0) / 2 - 22 * (1 - xa / 1000), pw, 10 * (1 - xa / 1000), CREAM, INK, 1.4)
    # pilasters between units with lit edges (sun is behind/right so faces are in shade)
    for xx in xs[1:-1]:
        d.path("M%d %dL%d %d" % (xx, fy(xx, top0 + 30), xx, fy(xx, bot0)), "none", "#b8a688", 6)
    d.path(poly([(0, fy(0, top0) - 30), (720, fy(720, top0) - 18), (720, fy(720, bot0)), (0, bot0)]),
           d.lingrad([(0, SH, 0.3), (1, SH, 0.05)], 0, 0, 1, 0))
    d.path("M720 %dV%d" % (fy(720, top0) - 18, fy(720, bot0)), "none", K.RIM, 4, 0.8)
    # concrete apron + building's long shadow cast left/forward onto the lot
    d.path(poly([(0, bot0), (720, fy(720, bot0)), (740, fy(720, bot0) + 6), (0, bot0 + 22)]), "#b8a690", INK, 2)
    # ---- Gus's podium: lectern on a pallet, bell, bullhorn, clipboard
    K.cast_floor(d, 412, 588, 120, 220, op=0.26, rise=0.05)
    d.path(poly([(340, 588), (488, 588), (500, 568), (352, 568)]), "#b99060", INK, 2.5)
    d.path("M348 578H492", "none", "#8a6440", 4)
    K.box3(d, 372, 470, 84, 98, 18, "#8a5a3b", seed=7, side=1)
    d.path(poly([(360, 470), (468, 470), (476, 446), (352, 446)]), "#9a6a44", INK, 2.5)
    d.path("M362 452H466", "none", K.RIM, 2.4, 0.8)
    d.rect(392, 490, 44, 52, "#6a4229", INK, 2)
    d.path("M398 496h32v40h-32Z", "none", BRASS, 1.6)
    d.path("M380 446c0 -16 24 -16 24 0Z", BRASS, INK, 2)
    d.path("M392 430v-4", "none", INK, 3)
    d.path(poly([(424, 446), (468, 438), (480, 422), (430, 432)]), "#e8e2d0", INK, 2)
    d.path(poly([(426, 442), (438, 422), (476, 416), (470, 436)]), "#c9a24a", INK, 2)
    # bullhorn leaning on the pallet
    d.path(poly([(488, 566), (520, 548), (536, 586), (494, 584)]), "#e8e2da", INK, 2.4)
    d.ellipse(528, 568, 9, 20, "#f4efe6", INK, 2.4, rot=-25)
    d.path("M496 576l-10 4", "none", INK, 5)
    # ---- the crowd of bidders (midground, varied, recognisable silhouettes)
    crowd = [
        # x, y, s, kwargs
        (620, 520, 0.86, dict(coat="#6f8fb0", hem=-60, legs="#4a4038", skin="#e8b896", hair="#c9c2b8", style="bald", hat="flat", hat_col="#7a6a5a", prop="cane", facing=-1)),
        (705, 512, 0.82, dict(coat="#8a5a8a", hem=-74, legs="#2f3a4a", skin="#7b4b32", hair="#21150f", style="curly", prop="coffee", facing=-1)),
        (780, 528, 0.9, dict(coat="#c39a68", hem=-36, sw=19, hw=28, legs="#2a2430", skin="#f0c7a7", hair="#4a2418", style="bun", prop="bag", facing=-1, collar="#2a3443", shoes="#7a2a24")),
        (872, 522, 0.98, dict(coat="#d1a84c", hem=-80, sw=22, legs="#3a4a5a", skin="#8d5b3e", hair="#21150f", style="short", hat="cap", hat_col=TEAL, prop="phone", facing=-1)),
        (958, 530, 1.04, dict(coat="#7a4a3a", hem=-72, sw=27, hw=30, legs="#4a5a6a", skin="#e2b48e", hair="#6e4a2a", style="short", hat="cap", hat_col="#4f8a4b", facing=-1, arm_col="#a04a3a")),
        (1040, 516, 0.84, dict(coat="#5a7a6a", hem=-66, legs="#3a3030", skin="#c88c63", hair="#2b1e18", style="pony", hat="beanie", hat_col="#c46a5a", facing=-1)),
        (1130, 530, 0.92, dict(coat="#4a5a7a", hem=-76, sw=21, legs="#5a4a3a", skin="#f0c7a7", hair="#8e3a24", style="short", facing=-1, prop="coffee")),
    ]
    for x, y, sc, kw in crowd:
        K.cast_floor(d, x, y, 40 * sc, 190 * sc, op=0.22, rise=0.06)
    for x, y, sc, kw in sorted(crowd, key=lambda c: c[1]):
        person(d, x, y, sc, **kw)
    # rope line in front of the crowd
    for x in (580, 760, 940, 1120):
        K.cast_floor(d, x, 600, 14, 70, op=0.22, rise=0.04)
        d.path(poly([(x - 14, 600), (x + 14, 600), (x + 10, 592), (x - 10, 592)]), BRASS, INK, 2)
        d.rect(x - 4, 532, 8, 62, "#c9a24a", INK, 2)
        d.circle(x, 530, 7, BRASS, INK, 2)
        d.path("M%d 528a6 6 0 0 1 4 6" % (x + 2), "none", "#fff4d0", 2, 0.8)
    rope = "M580 540Q670 572 760 540Q850 572 940 540Q1030 572 1120 540"
    d.path(rope, "none", INK, 8)
    d.path(rope, "none", "#8e2f3a", 5)
    d.path(rope, "none", "#c85a5a", 1.5, 0.7)
    # ---- foreground: tailgate of Gus's pickup cropped bottom-right, traffic cone + weeds bottom-left
    d.path(sm([(1080, 720, 'c'), (1096, 660), (1120, 640, 'c'), (1280, 630, 'c'), (1280, 720, 'c')]), "#2a5a5e", INK, 4)
    d.path("M1120 650H1280M1110 676H1280", "none", "#1e4447", 5, 0.8)
    d.path("M1124 644H1280", "none", K.RIM, 3, 0.7)
    d.rect(1140, 690, 60, 16, "#c9a24a", INK, 2.5, rx=3)
    d.rect(1220, 660, 40, 14, "#b84a3a", INK, 2, rx=3)
    d.path(poly([(60, 720), (140, 720), (112, 590), (92, 590)]), "#e0773a", INK, 4)
    d.path(poly([(78, 660), (124, 660), (119, 636), (84, 636)]), "#f4ead7")
    d.path(poly([(40, 720), (160, 720), (160, 706), (40, 706)]), "#c85a2a", INK, 3)
    d.path("M98 596L76 712", "none", K.RIM, 3, 0.4)
    d.path("M0 720c10 -40 20 -60 14 -90M20 720c4 -30 20 -50 30 -60M180 720c-4 -20 6 -40 16 -46M200 720c0 -20 -10 -34 -20 -40", "none", "#4a5a30", 5, 0.9)
    K.finish(d, 91, vig=0.45, grade=0.14)
    return d


# =====================================================================================
def sheet_drape(d, pts_outline, folds, col="#efe6d2"):
    """A dust sheet thrown over furniture: soft outline, 3 tones, fold lines."""
    dd = sm(pts_outline)
    K.shaded(d, dd, col, [(sm(folds[0]), shade(col, 0.12)), (sm(folds[1]), shade(col, 0.22))] if len(folds) > 1 else [], sw=3)
    for fl in folds[2:]:
        d.path(sm(fl, False), "none", shade(col, 0.35), 2, 0.8)


def rocking_horse(d, x, y, s, col="#c9a070"):
    rk = "M%s %sQ%s %s %s %s" % (f(x - 70 * s), f(y - 30 * s), f(x), f(y + 14 * s), f(x + 70 * s), f(y - 30 * s))
    d.path(rk, "none", INK, 11 * s)
    d.path(rk, "none", "#8a5a3b", 7 * s)
    d.path("M%s %sl8 -40M%s %sl-8 -40M%s %sl6 -40M%s %sl-6 -40" % (f(x - 44 * s), f(y - 12 * s), f(x + 44 * s), f(y - 12 * s), f(x - 24 * s), f(y - 6 * s), f(x + 24 * s), f(y - 6 * s)), "none", INK, 8 * s)
    d.path("M%s %sl8 -40M%s %sl-8 -40" % (f(x - 44 * s), f(y - 12 * s), f(x + 44 * s), f(y - 12 * s)), "none", col, 4.5 * s)
    body = sm(P(x, y, s, [(-46, -50), (-30, -64), (20, -64), (36, -74), (40, -100), (54, -112), (70, -104), (72, -92), (58, -88), (50, -62), (36, -46), (-36, -44)]))
    K.shaded(d, body, col, [(poly(P(x, y, s, [(-60, -54), (50, -54), (50, -30), (-60, -30)])), shade(col, 0.2))], sw=2.6)
    d.path(sm(P(x, y, s, [(38, -78), (42, -104), (50, -114), (36, -110), (30, -90)])), "#7a4a2a", INK, 2)   # mane
    d.path("M%s %sq-20 4 -26 26" % (f(x - 44 * s), f(y - 54 * s)), "none", "#7a4a2a", 7 * s)
    d.path(poly(P(x, y, s, [(-14, -64), (14, -64), (16, -50), (-16, -50)])), ROSE, INK, 2)
    dots(d, [(x + 58 * s, y - 102 * s)], INK, 4 * s)
    d.path("M%s %sq20 -6 34 -40" % (f(x - 30 * s), f(y - 64 * s)), "none", K.RIM, 2.4, 0.7)


def dress_form(d, x, y, s, col="#b85a4a"):
    d.path("M%s %sl-26 0M%s %sl26 0M%s %sV%s" % (f(x), f(y), f(x), f(y), f(x), f(y), f(y - 70 * s)), "none", INK, 5 * s)
    d.path("M%s %sl-24 0M%s %sl24 0M%s %sV%s" % (f(x), f(y), f(x), f(y), f(x), f(y), f(y - 70 * s)), "none", "#5e3b26", 3 * s)
    torso = sm(P(x, y, s, [(-26, -196), (-30, -170), (-20, -140), (-26, -100), (-24, -72, 'c'), (24, -72, 'c'), (26, -100), (20, -140), (30, -170), (26, -196), (8, -204), (-8, -204)]))
    K.shaded(d, torso, col, [(poly(P(x, y, s, [(-K.SUN * 4, -210), (-K.SUN * 40, -210), (-K.SUN * 40, -60), (-K.SUN * 4, -60)])), shade(col, 0.22))], sw=2.6)
    d.path(sm(P(x, y, s, [(-4, -204), (-2, -150), (-6, -110), (-2, -74)]), False), "none", shade(col, 0.35), 1.6, 0.8)
    d.path(poly(P(x, y, s, [(-6, -204), (6, -204), (5, -214), (-5, -214)])), "#5e3b26", INK, 2)
    d.circle(x, y - 218 * s, 6 * s, BRASS, INK, 2)
    # tape measure draped over the shoulders
    tm = sm(P(x, y, s, [(-30, -120), (-24, -170), (-6, -198), (10, -196), (22, -170), (30, -130)]), False)
    d.path(tm, "none", INK, 6 * s)
    d.path(tm, "none", "#f0d890", 4 * s)
    d.path("M%s %sq10 50 -4 90" % (f(x + K.SUN * 22 * s), f(y - 190 * s)), "none", K.RIM, 2.4, 0.7)


@scene
def estate_attic():
    K.SUN = -1
    d = KDoc(1280, 720)
    VX, VY = 640, 330
    # ---- far gable wall with a fan window blazing with low sun
    d.path(poly([(470, 470), (470, 250), (640, 140), (810, 250), (810, 470)]), "#a87850")
    d.path("".join("M%d 470V%d" % (x, 250 - (170 - abs(x - 640)) * 0.65 if abs(x - 640) < 170 else 250) for x in range(482, 810, 22)), "none", "#8a5e3c", 2, 0.6)
    d.path("M610 330a30 30 0 0 1 60 0Z", "none")
    d.path("M560 352a80 80 0 0 1 160 0Z", "#fff0c4", INK, 5)
    d.path("M560 352a80 80 0 0 1 160 0Z", d.radgrad([(0, "#fffbe8"), (0.7, "#ffe4a0"), (1, "#f8c070")], 640, 352, 90))
    d.path("M640 352V272M640 352L583 296M640 352L697 296M640 352L566 330M640 352L714 330", "none", "#8a5e3c", 5)
    d.path("M610 352a30 30 0 0 1 60 0Z", "#fff6d8", "#8a5e3c", 4)
    d.path("M556 352H724", "none", INK, 6)
    K.glow(d, 640, 320, 330, "#fff0c0", 0.7)
    # ---- roof: boards between rafter pairs, receding
    ridge = lambda t: (VX, 140 + (-260 - 140) * t)
    for side in (-1, 1):
        q = [(640, 140), (640 + side * 170, 250), (640 + side * 900, 250 + 330 * 1.6), (640, -300)]
        d.path(poly([(640, 140), (640 + side * 170, 250), (640 + side * 760, 720), (640 + side * 760, -300), (640, -300)]), "#6e4a32")
        s = ""
        for k in range(1, 14):
            t = k / 14
            a = (640 + side * 170 * (1 - t) + side * 0 * t, 140 + 110 * (1 - t))
            s += "M%d %dL%d %d" % (640 + side * 170 * t, 140 + 110 * t, 640 + side * (170 + 1100 * t), 250 + 110 * t + 700 * t)
        d.path(s, "none", "#4a301e", 2.5, 0.7)
    # knee walls
    d.path(poly([(470, 470), (470, 250), (0, 560), (0, 720)]), "#7a5236")
    d.path(poly([(810, 470), (810, 250), (1280, 560), (1280, 720)]), "#6a4630")
    K.grain_lines(d, 0, 300, 470, 300, "#4a301e", 3, n=10, op=0.25)
    # ---- floor
    d.begin(clip=d.clip("M0 720L470 470H810L1280 720Z"))
    K.plank_floor(d, 470, 720, 640, cols=("#8a6040", "#7d5638", "#96693f"), seed=8, k=0.3, bw=110)
    d.end()
    d.path("M0 720L470 470H810L1280 720", "none", INK, 3)
    L.mark(d, "floor")
    # rafter pairs (A-frames) receding toward the gable
    for t in (0.16, 0.36, 0.6, 1.0):
        k = 1 / (0.35 + t * 1.6)
        w = 14 + 40 * k
        apex = (640, 140 - 380 * k)
        foot_l = (640 - 170 - 900 * k, 470 + 220 * k)
        foot_r = (640 + 170 + 900 * k, 470 + 220 * k)
        col = shade("#9a6a44", 0.25 * (1 - k))
        for foot in (foot_l, foot_r):
            dd = "M%d %dL%d %d" % (apex[0], apex[1], foot[0], foot[1])
            d.path(dd, "none", INK, w + 6)
            d.path(dd, "none", col, w)
            d.path(dd, "none", K.RIM if foot is foot_r else shade(col, 0.3), max(2, w * 0.15), 0.6)
        # collar tie
        cy = apex[1] + (foot_l[1] - apex[1]) * 0.3
        cxl = apex[0] + (foot_l[0] - apex[0]) * 0.3; cxr = apex[0] + (foot_r[0] - apex[0]) * 0.3
        d.path("M%d %dH%d" % (cxl, cy, cxr), "none", INK, w * 0.7 + 6)
        d.path("M%d %dH%d" % (cxl, cy, cxr), "none", col, w * 0.7)
    # ---- light shafts from the fan window + pool on the floor
    K.beam(d, [(570, 300), (712, 300), (520, 720), (160, 720)], "#fff0c0", 0.26)
    K.beam(d, [(600, 330), (690, 330), (760, 720), (520, 720)], "#fff0c0", 0.14)
    K.light_pool(d, [(420, 560), (600, 520), (560, 720), (180, 720)], "#ffd890", 0.25)
    # ---- props, back to front (shadows fall toward the camera/left)
    # far-left: stacked framed canvases leaning on the knee wall
    for i, (x, w, h, kind) in enumerate(((330, 90, 120, "land"), (350, 70, 96, "portrait"), (372, 80, 70, "still"))):
        d.begin(transform="rotate(-8 %d 540)" % x)
        K.painting(d, x - w / 2, 540 - h, w, h, kind, ["gilt", "dark", "plain"][i], seed=i)
        d.end()
    # dresser on the right knee wall with a lamp and hatboxes
    K.cast_floor(d, 900, 548, 170, 120, op=0.25, rise=-0.1)
    top = K.dresser(d, 820, 548, 170, 120, "#7a4e30", seed=4, drawers=3)
    K.table_lamp(d, 850, 428, 0.9, "#d98a7a", BRASS)
    K.hatbox(d, 920, 428, 1.0, "#8fa58a", CREAM)
    K.hatbox(d, 918, 382, 0.8, "#d98a7a", CREAM)
    # standing oval mirror catching the light
    K.cast_floor(d, 1030, 600, 70, 130, op=0.25, rise=-0.12)
    d.path("M1000 600l20 -180M1062 600l-20 -180", "none", INK, 9)
    d.path("M1000 600l20 -180M1062 600l-20 -180", "none", "#6a4229", 5)
    d.ellipse(1031, 470, 44, 74, "#6a4229", INK, 3)
    d.ellipse(1031, 470, 34, 64, d.lingrad([(0, "#f6e8c8"), (0.5, "#c8b8a0"), (1, "#8a7a6a")], 0, 0, 1, 1), INK, 2)
    d.path("M1010 440l30 -40M1014 470l40 -54", "none", "#ffffff", 4, 0.5)
    # steamer trunk, lid open, stickers
    K.cast_floor(d, 300, 640, 220, 140, op=0.28, rise=-0.08)
    d.path(poly([(200, 520), (400, 520), (420, 470), (220, 470)]), "#5e3b26", INK, 3)
    d.path(poly([(206, 516), (394, 516), (412, 476), (226, 476)]), "#b8584a", op=0.85)
    K.box3(d, 196, 548, 210, 92, 22, "#4a5a6a", seed=2, side=1, grain=False)
    for xx in (226, 366):
        d.rect(xx - 8, 548, 16, 92, "#8a5a3b", INK, 2)
    d.path("M196 590H406", "none", BRASS, 3)
    d.rect(292, 566, 20, 18, BRASS, INK, 2)
    d.circle(256, 610, 13, CREAM, INK, 1.6)
    d.path("M248 612l8 -8l8 8", "none", ROSE, 2)
    d.rect(318, 596, 30, 18, MUSTARD, INK, 1.6, rx=3)
    d.path("M210 524h170", "none", CREAM, 4, 0.9)
    d.path("M216 520c40 -10 80 4 120 -6", "none", "#f4ead7", 6, 0.8)   # folded linen in the lid
    # rocking horse in the light
    K.cast_floor(d, 560, 612, 140, 110, op=0.28, rise=-0.06)
    rocking_horse(d, 560, 612, 1.05)
    # dress form
    K.cast_floor(d, 740, 594, 50, 120, op=0.25, rise=-0.1)
    dress_form(d, 740, 594, 0.95, "#8a5a8a")
    # sheeted armchair, right foreground-ish
    K.cast_floor(d, 1150, 700, 260, 160, op=0.3, rise=-0.06)
    sheet_drape(d, [(1020, 704, 'c'), (1030, 620), (1040, 560), (1080, 520), (1140, 500), (1210, 506), (1260, 540), (1282, 600), (1284, 708, 'c')],
                [[(1030, 704), (1040, 610), (1090, 560), (1100, 704)], [(1180, 708), (1200, 600), (1250, 560), (1284, 600), (1284, 708)],
                 [(1080, 530), (1100, 600), (1094, 700)], [(1150, 506), (1160, 580), (1186, 700)], [(1040, 600), (1070, 640), (1060, 700)]])
    # ---- dust motes
    dust(d, 66, (300, 300, 760, 680), 60, "#fff4d0", 0.8)
    # ---- foreground: the nearest rafter pair cropping the top corners + hanging sheet corner + web
    for foot, sx in (((-60, 760), -1), ((1340, 760), 1)):
        dd = "M%d %dL%d %d" % (640 + sx * 260, -200, foot[0], foot[1] - 400)
    d.path("M-20 380L420 -20", "none", "#24160d", 70)
    d.path("M1300 380L860 -20", "none", "#24160d", 70)
    d.path("M-20 340L380 -20M1300 340L900 -20", "none", "#5a3a22", 6, 0.6)
    d.path("M10 0c30 30 40 70 30 110M0 30c40 0 70 20 90 50M0 70q50 -10 60 -60", "none", "#efe8d8", 1.4, 0.5)
    K.finish(d, 33, vig=0.6, grade=0.12)
    return d


# =====================================================================================
def blinds_window(d, x, y, w, h, raised=0.35, sky=("#f6b884", "#fde0a8")):
    """Sash window with venetian blinds part-raised; scenery visible through the slat gaps."""
    d.rect(x - 16, y - 16, w + 32, h + 32, "#e8dcc4", INK, 3)
    d.rect(x - 16, y + h + 8, w + 32, 14, "#f0e6d0", INK, 3)          # sill
    d.rect(x - 22, y + h + 18, w + 44, 8, SH, op=0.25)
    d.rect(x, y, w, h, d.lingrad([(0, sky[0]), (1, sky[1])]))
    # outside: a tree and a neighbouring roof in the low sun
    d.path("M%d %dl60 -40l70 40Z" % (x + 10, y + h * 0.75), "#b8705a")
    d.rect(x + 22, y + h * 0.75, 110, h * 0.25, "#d8a88a")
    d.path(sm([(x + w - 10, y + h), (x + w - 30, y + h * 0.6), (x + w - 80, y + h * 0.5), (x + w - 70, y + h * 0.25), (x + w - 20, y + h * 0.1), (x + w + 10, y + h * 0.2)]), "#8a9a6a")
    K.glow(d, x + w * 0.3, y + h * 0.4, 120, "#fff6d0", 0.8)
    # sash bars
    d.path("M%d %dV%dM%d %dH%d" % (x + w / 2, y, y + h, x, y + h / 2, x + w), "none", "#f0e6d0", 8)
    # blinds: head rail + slats over the lower part
    by = y + h * raised
    d.rect(x - 6, y - 8, w + 12, 14, "#efe6d2", INK, 2)
    d.path("".join("M%d %dH%d" % (x, yy, x + w) for yy in range(int(by), int(y + h), 12)), "none", "#efe2c4", 7)
    d.path("".join("M%d %dH%d" % (x, yy + 3, x + w) for yy in range(int(by), int(y + h), 12)), "none", "#c8b494", 1.5, 0.8)
    d.rect(x - 4, by - 8, w + 8, 10, "#efe6d2", INK, 2)
    d.path("M%d %dV%dM%d %dV%d" % (x + w * 0.25, y, by, x + w * 0.75, y, by), "none", "#c8b494", 1.2)
    d.path("M%d %dv%dl-4 8h8l-4 -8" % (x + w - 12, by, 60), CREAM, INK, 1.4)
    d.rect(x, y, w, h, "none", INK, 3)


@scene
def office():
    K.SUN = -1
    d = KDoc(1280, 720)
    WB = 560   # wall/floor line
    # ---- back wall: patterned paper above a panelled wainscot
    K.stripes_wall(d, 150, 0, 1130, 420, "#a9b897", "#8fa080", pitch=40, width=12, op=0.5)
    K.damask(d, 150, 0, 1130, 400, "#e8ecd8", pitch=40, op=0.25)
    d.rect(150, 0, 1130, 420, d.lingrad([(0, SH, 0.35), (1, SH, 0.0)]))
    # free wall slot (wall_left): the office scene hangs the piece, with its own wire to the picture rail
    # wainscot
    d.rect(150, 410, 1130, WB - 410, "#7e5034")
    K.grain_lines(d, 150, 430, 1130, WB - 430, "#5e3b26", 6, n=10, op=0.3)
    for x in range(170, 1280, 150):
        d.rect(x, 438, 128, 104, "none", "#5e3b26", 3)
        d.path("M%d 440h124" % (x + 2), "none", K.RIM, 1.5, 0.4)
    d.rect(150, 408, 1130, 18, "#a8754d", INK, 3)
    d.path("M150 411H1280", "none", K.RIM, 2, 0.6)
    d.rect(150, WB - 14, 1130, 14, "#5e3b26", INK, 2)
    L.mark(d, "wall")
    # ---- left side wall in perspective with an open door (foreground jamb)
    d.path(poly([(0, -20), (150, 0), (150, WB), (0, 650)]), "#93a483")
    K.damask(d, 0, 0, 150, 640, "#e8ecd8", pitch=40, op=0.18)
    d.path(poly([(0, -20), (150, 0), (150, WB), (0, 650)]), d.lingrad([(0, SH, 0.1), (1, SH, 0.45)], 1, 0, 0, 0))
    d.path(poly([(20, 140), (120, 120), (120, 520), (20, 572)]), "#3a2418", INK, 3)   # doorway into the dark hall
    d.path(poly([(20, 140), (60, 132), (60, 538), (20, 572)]), "#5e3b26", INK, 2)
    d.path("M150 0V%d" % WB, "none", INK, 3)
    # ---- floor
    K.plank_floor(d, WB, 720, 700, cols=("#7a4e32", "#86583a", "#6e4630"), seed=12, k=0.55, bw=150)
    # window light patch on the floor (striped by the blinds)
    stripes = ""
    for i in range(7):
        y0 = 590 + i * 18
        stripes += poly([(560 - i * 20, y0), (900 - i * 26, y0), (890 - i * 28, y0 + 9), (550 - i * 22, y0 + 9)])
    d.path(stripes, "#ffd890", op=0.3)
    K.rug(d, [(260, 600), (1020, 600), (1120, 700), (160, 700)], "#2f5f63", MUSTARD, "#7a3a32", seed=3)
    d.path(poly([(160, 700), (1120, 700), (1140, 720), (140, 720)]), "#5e3b26", op=0.6)
    L.mark(d, "floor")
    # ---- bookcase (back wall, left)
    K.cast_floor(d, 225, WB + 4, 150, 40, op=0.25, rise=0.15)
    d.rect(160, 40, 140, 524, "#5e3b26", INK, 4)
    K.grain_lines(d, 162, 44, 12, 516, "#3a2418", 2, n=2, vertical=True)
    rr = random.Random(5)
    for i in range(5):
        y = 132 + i * 100
        d.rect(174, y - 88, 112, 88, "#2e1c12")
        d.rect(174, y - 88, 112, 20, SH, op=0.4)
        if i == 2:
            K.globe_stand(d, 206, y, 0.95)
            K.mantel_clock(d, 258, y, 0.5, "#8a5a3b")
        elif i == 4:
            K.box_radio(d, 230, y, 0.95, TEAL)
        else:
            K.book_row(d, 178, y, 1.15, rr, maxw=94)
        d.rect(170, y, 120, 10, "#7a4e32", INK, 2)
        d.path("M172 %dH288" % (y + 2), "none", K.RIM, 1.5, 0.5)
    d.rect(150, 30, 160, 14, "#7a4e32", INK, 3)
    # ---- corkboard with pinned notes, photos, string
    d.rect(560, 90, 220, 170, "#c49a6a", INK, 3)
    dots(d, [(rr.uniform(566, 774), rr.uniform(96, 254)) for _ in range(60)], "#a07a4a", 2.5, 0.6)
    d.rect(560, 90, 220, 170, "none", "#5e3b26", 9)
    d.rect(556, 86, 228, 178, "none", INK, 2.5)
    notes = [(578, 106, -5, CREAM, 0), (646, 102, 4, "#f3d97a", 0), (712, 112, -3, "#f4f0e4", 1), (590, 178, 6, "#e8b4a4", 0), (680, 172, -4, "#f4f0e4", 2)]
    for (x, y, a, c, kind) in notes:
        d.begin(transform="rotate(%d %d %d)" % (a, x + 25, y + 30))
        d.rect(x + 3, y + 4, 52, 58, SH, op=0.25)
        d.rect(x, y, 52, 58, c, INK, 1.8)
        if kind == 1:
            d.rect(x + 6, y + 6, 40, 32, "#8aa0a8")
            d.path("M%d %dl12 -14l10 8l18 -10v16h-40Z" % (x + 6, y + 38), "#6f8a5a")
        elif kind == 2:
            d.path("M%d %dc6 -10 18 -10 22 0c4 10 -10 16 -22 0z" % (x + 14, y + 26), "none", ROSE, 2)
            d.path("M%d %dh30M%d %dh22" % (x + 10, y + 42, x + 10, y + 50), "none", INK, 1.6, 0.4)
        else:
            d.path("M%d %dh36M%d %dh28M%d %dh32" % (x + 8, y + 20, x + 8, y + 30, x + 8, y + 40), "none", INK, 1.6, 0.45)
        d.end()
        dots(d, [(x + 26, y + 6)], INK, 9)
        dots(d, [(x + 26, y + 6)], ROSE, 6)
    d.path("M604 112L672 108L738 120L616 184L706 178", "none", "#b84a3a", 1.8)
    # ---- window with blinds (light source)
    blinds_window(d, 830, 110, 210, 230, raised=0.42)
    # a proper sill board that sticks out into the room (decor slot window_sill: things stand at y 356)
    d.path(poly([(812, 378), (1062, 378), (1050, 392), (806, 392)]), SH, op=0.3)
    d.path(poly([(816, 346), (1054, 346), (1066, 362), (804, 362)]), "#fbf2dc", INK, 2.5)
    d.path("M820 350H1050", "none", "#c8b494", 2, 0.7)
    d.rect(804, 362, 262, 15, "#dccdaa", INK, 2.5)
    d.path("M807 365H1063", "none", K.RIM, 2, 0.7)
    K.beam(d, [(830, 210), (1040, 210), (700, 720), (380, 720)], "#fff0c0", 0.12)
    # floating wall shelf right of the window (decor slot shelf_top: surface y 262, kept empty)
    K.wall_shelf(d, 1100, 262, 164, "#7a4e32", seed=9)
    # ---- desk (3/4: top surface visible), right half dressed, left half clear (desk_left slot)
    K.cast_floor(d, 680, 700, 720, 90, op=0.3, rise=0.1)
    d.path(poly([(330, 474), (1030, 474), (1010, 446), (350, 446)]), "#a06e48", INK, 3)
    K.grain_lines(d, 352, 448, 656, 24, "#6e4630", 11, n=3, op=0.35)
    d.path("M352 450H1008", "none", K.RIM, 2, 0.4)
    d.rect(322, 474, 716, 30, "#7a4c30", INK, 3)
    d.path("M326 478H1034", "none", K.RIM, 2, 0.6)
    for x0 in (340, 780):
        d.rect(x0, 504, 240, 196, "#6e4429", INK, 3)
        K.grain_lines(d, x0 + 4, 506, 232, 190, "#4a2e1e", x0, n=8, op=0.3)
        for i in range(3):
            d.rect(x0 + 16, 518 + i * 58, 208, 48, "#7e5034", INK, 2.5)
            d.path("M%d %dH%d" % (x0 + 18, 521 + i * 58, x0 + 222), "none", K.RIM, 1.5, 0.45)
            d.path("M%d %dq20 10 40 0" % (x0 + 100, 538 + i * 58), "none", INK, 5)
            d.path("M%d %dq20 10 40 0" % (x0 + 100, 538 + i * 58), "none", BRASS, 3)
    d.rect(580, 504, 200, 196, "#2a1810")
    d.rect(580, 504, 200, 40, SH, op=0.5)
    L.mark(d, "desktop")
    # desk items (right half): banker's lamp, typewriter, ledgers, mug, phone
    K.glow(d, 990, 420, 170, "#ffe6a8", 0.4)
    K.cast_wall(d, 720, 462, 90, 70, op=0.18)
    K.typewriter(d, 720, 462, 1.0, "#2f4a4a")
    d.path("M948 462v-56", "none", INK, 5)
    d.rect(934, 456, 30, 8, BRASS, INK, 2)
    d.path("M916 406q32 -26 64 0Z", "#3f7a4b", INK, 2.5)
    d.path("M920 404q30 -20 56 0", "none", "#7ab08a", 2, 0.7)
    d.path("M918 406h60", "none", "#fff0c0", 4, 0.9)
    for i, (c, w) in enumerate(((OXBLOOD, 70), (NAVY, 64), (FOREST, 72))):
        d.rect(816 + (i % 2) * 4, 462 - (i + 1) * 12, w, 12, c, INK, 1.8)
        d.path("M%d %dh%d" % (820 + (i % 2) * 4, 462 - (i + 1) * 12 + 6, w - 8), "none", BRASS, 1.2)
    K.rotary_phone(d, 1000, 470, 0.8, "#2a2a2a")
    d.path("M862 462l6 -26h22l6 26Z", "#c46a5a", INK, 2)
    d.path("M894 442q12 2 0 14", "none", INK, 3)
    d.path("M868 432q4 -10 0 -18M880 432q4 -10 0 -18", "none", "#ffffff", 1.6, 0.5)
    # ---- foreground: big potted fiddle-leaf plant cropped bottom-left, chair back at the right edge
    K.fg_leaves(d, 40, 760, 1.1, "#2e3a24", seed=4, flip=1, n=8)
    K.finish(d, 31, vig=0.5, grade=0.14)
    return d


# =====================================================================================
class Cam:
    """Tiny pinhole projector: world x right, y up (eye at 0), z forward. Screen = (cx + f*x/z, cy - f*y/z)."""

    def __init__(self, cx=700, cy=330, fl=487):
        self.cx, self.cy, self.fl = cx, cy, fl

    def p(self, x, y, z):
        return (self.cx + self.fl * x / z, self.cy - self.fl * y / z)

    def poly(self, pts):
        return poly([self.p(*q) for q in pts])

    def quad(self, d, pts, fill, stroke=INK, sw=3, op=None):
        d.path(self.poly(pts), fill, stroke, sw, op)


@scene
def diner():
    K.SUN = -1
    d = KDoc(1280, 720)
    C = Cam(700, 330, 487)
    FY, CY = -1.6, 1.7       # floor / ceiling heights
    XL, XR, ZB = -3.7, 3.2, 6.2
    # ---- shell: ceiling, back wall, left wall, right wall, floor
    C.quad(d, [(XL, CY, 1), (XR, CY, 1), (XR, CY, ZB), (XL, CY, ZB)], "#2a5a5e", None)
    s = ""
    for z in (1.6, 2.4, 3.4, 4.6):
        s += C.poly([(XL, CY, z), (XR, CY, z), (XR, CY, z + 0.08), (XL, CY, z + 0.08)])
    d.path(s, "#1e4447")
    C.quad(d, [(XL, CY, ZB), (XR, CY, ZB), (XR, FY, ZB), (XL, FY, ZB)], "#f0e2c4", None)
    C.quad(d, [(XL, -0.2, ZB), (XR, -0.2, ZB), (XR, FY, ZB), (XL, FY, ZB)], "#e8dcc4", None)
    # back wall tiles (lower half)
    tl = ""
    for i in range(1, 30):
        x = XL + (XR - XL) * i / 30
        a = C.p(x, -0.2, ZB); b = C.p(x, FY, ZB)
        tl += "M%d %dV%d" % (a[0], a[1], b[1])
    for yy in (-0.5, -0.8, -1.1, -1.4):
        a = C.p(XL, yy, ZB); b = C.p(XR, yy, ZB)
        tl += "M%d %dH%d" % (a[0], a[1], b[0])
    d.path(tl, "none", "#c8b894", 1.2)
    a = C.p(XL, -0.2, ZB); b = C.p(XR, -0.15, ZB)
    d.rect(a[0], a[1] - 4, b[0] - a[0], 8, "#c46a5a")
    # left wall (behind the counter): mirror band + back bar
    C.quad(d, [(XL, CY, 1), (XL, CY, ZB), (XL, FY, ZB), (XL, FY, 0.6)], "#e8d8b8", None)
    # wall finish: cream upper / red wainscot with a chrome rail, so the plane is never blank
    C.quad(d, [(XL, -0.2, 1.0), (XL, -0.2, ZB), (XL, FY, ZB), (XL, FY, 0.6)], "#b8584a", None)
    C.quad(d, [(XL, -0.16, 1.0), (XL, -0.16, ZB), (XL, -0.24, ZB), (XL, -0.24, 1.0)], "#dfe4e8", INK, 2)
    # back-bar: mirror panels between chrome pilasters, two glass shelves stocked with cups, glasses, pies
    for (z0, z1) in ((1.3, 2.3), (2.5, 3.5), (3.7, 4.7), (4.9, 5.9)):
        C.quad(d, [(XL, 1.05, z0), (XL, 1.05, z1), (XL, 0.05, z1), (XL, 0.05, z0)], d.lingrad([(0, "#dfe8e6"), (1, "#a8b8b6")], 1, 0, 0, 0), INK, 2.5)
        d.path(C.poly([(XL, 0.95, z0 + 0.15), (XL, 0.95, z0 + 0.4), (XL, 0.15, z0 + 0.7), (XL, 0.15, z0 + 0.45)]), "#ffffff", op=0.35)
    for z in (1.2, 2.4, 3.6, 4.8, 6.0):
        C.quad(d, [(XL, 1.15, z - 0.05), (XL, 1.15, z + 0.05), (XL, -0.05, z + 0.05), (XL, -0.05, z - 0.05)], "#c8ccd0", INK, 1.6)
    rb = random.Random(14)
    for sy in (0.62, 0.12):
        C.quad(d, [(XL, sy, 1.2), (XL + 0.35, sy, 1.2), (XL + 0.35, sy, ZB), (XL, sy, ZB)], "#e8f0f0", INK, 2)
        z = 1.45
        while z < ZB - 0.2:
            a = C.p(XL + 0.2, sy, z)
            sc = 2.2 / z
            k = rb.random()
            if k < 0.4:
                for j in range(2):
                    d.ellipse(a[0] + j * 3 * sc, a[1] - (6 + j * 9) * sc, 12 * sc, 4 * sc, "#f4f0e4", INK, 1.4)
                    d.path(poly(P(a[0] + j * 3 * sc, a[1] - j * 9 * sc, sc, [(-11, -6), (11, -6), (9, 2), (-9, 2)])), "#f4f0e4", INK, 1.4)
            elif k < 0.7:
                d.path(poly(P(a[0], a[1], sc, [(-8, 0), (8, 0), (10, -26), (-10, -26)])), "#cfe2e4", INK, 1.4, 0.9)
                d.path(poly(P(a[0] + 18 * sc, a[1], sc, [(-8, 0), (8, 0), (10, -26), (-10, -26)])), "#cfe2e4", INK, 1.4, 0.9)
            else:
                K.cake_stand(d, a[0], a[1], sc * 0.8)
                d.path(poly(P(a[0], a[1] - 14 * sc, sc * 0.8, [(-18, -6), (16, -6), (10, -16), (-14, -18)])), "#e8b070", INK, 1.4)
            z += 0.42 + rb.random() * 0.2
    # soffit / canopy over the counter: red fascia with a cream stripe, underside lit by the pendants
    S0, S1, SY0, SY1, SZ0 = XL, -1.75, 1.32, 1.62, 1.0
    C.quad(d, [(S0, SY0, SZ0), (S1, SY0, SZ0), (S1, SY0, ZB), (S0, SY0, ZB)], "#e8d2a8", INK, 2.5)
    C.quad(d, [(S1, SY1, SZ0), (S1, SY1, ZB), (S1, SY0, ZB), (S1, SY0, SZ0)], "#c84a3a", INK, 3)
    C.quad(d, [(S1, SY0 + 0.1, SZ0), (S1, SY0 + 0.1, ZB), (S1, SY0 + 0.16, ZB), (S1, SY0 + 0.16, SZ0)], "#f4ead7", None)
    for z in (1.6, 2.6, 3.6, 4.6, 5.6):
        a = C.p((S0 + S1) / 2 + 0.4, SY0, z)
        K.glow(d, a[0], a[1] + 6, 487 * 0.5 / z, "#fff2c8", 0.5)
        d.ellipse(a[0], a[1] + 2, 487 * 0.16 / z, 487 * 0.04 / z, "#fff6d8", INK, 1.4)
    # back bar counter along the left wall + chrome coffee urns / milkshake mixer
    C.quad(d, [(XL, -0.5, 1.0), (XL + 0.6, -0.5, 1.0), (XL + 0.6, -0.5, ZB), (XL, -0.5, ZB)], "#d8d0c0", INK, 2)
    for z in (2.0, 3.0):
        a = C.p(XL + 0.3, -0.5, z); h = 487 * 0.6 / z; w = 487 * 0.24 / z
        d.rect(a[0] - w / 2, a[1] - h, w, h, "#c8ccd0", INK, 2.5, rx=w * 0.2)
        d.rect(a[0] - w / 2 + w * 0.6, a[1] - h, w * 0.4, h, "#8a9096", op=0.6, rx=w * 0.2)
        d.path("M%d %dh%d" % (a[0] - w / 2 + 3, a[1] - h * 0.3, w - 6), "none", "#5a6066", 3)
        d.ellipse(a[0], a[1] - h, w / 2, w * 0.15, "#e8ecf0", INK, 2)
        d.path("M%d %dv%d" % (a[0] - w * 0.25, a[1] - h * 0.8, h * 0.5), "none", "#ffffff", 3, 0.7)
    a = C.p(XL + 0.3, -0.5, 4.2)
    K.vessel(d, a[0], a[1], 1.05, "vase_tall", "#9fc0c8")
    a = C.p(XL + 0.3, -0.5, 5.0)
    K.cake_stand(d, a[0], a[1], 0.9)
    # ---- back wall features: pass-through window, menu boards, round clock
    pw = [(-1.2, 0.6, ZB), (1.4, 0.6, ZB), (1.4, -0.2, ZB), (-1.2, -0.2, ZB)]
    C.quad(d, pw, "#ffcf80", INK, 4)
    a = C.p(-1.2, 0.6, ZB); b = C.p(1.4, -0.2, ZB)
    K.glow(d, (a[0] + b[0]) / 2, (a[1] + b[1]) / 2, 120, "#fff2c8", 0.9)
    d.path("M%d %dh40v-30q-20 -16 -40 0Z" % (a[0] + 60, b[1]), "#f4f0e4", INK, 2)          # cook's hat
    d.path("M%d %dh%d" % (a[0] + 8, a[1] + 16, b[0] - a[0] - 16), "none", "#9aa0a2", 3)  # ticket rail
    for i in range(5):
        d.rect(a[0] + 20 + i * 36, a[1] + 16, 22, 30, "#f4f0e4", INK, 1.4)
    d.rect(a[0] - 6, b[1] - 4, b[0] - a[0] + 12, 12, "#c8ccd0", INK, 2.5)
    K.vessel(d, a[0] + 150, b[1] - 4, 0.6, "bowl", "#e8eef0")
    for i, xx in enumerate((-2.6, -1.0, 0.6, 2.0)):
        p0 = C.p(xx, 1.5, ZB); p1 = C.p(xx + 1.2, 0.8, ZB)
        d.rect(p0[0], p0[1], p1[0] - p0[0], p1[1] - p0[1], "#2a3a34", INK, 3)
        d.rect(p0[0] + 3, p0[1] + 3, p1[0] - p0[0] - 6, p1[1] - p0[1] - 6, "none", "#c9a24a", 1.6)
        ln = ""
        for k in range(4):
            yy = p0[1] + 12 + k * 11
            ln += "M%d %dh%dM%d %dh8" % (p0[0] + 10, yy, (p1[0] - p0[0]) * (0.45 + 0.1 * ((k + i) % 3)), p1[0] - 22, yy)
        d.path(ln, "none", "#e8e2d0", 2, 0.85)
    c0 = C.p(2.6, 0.25, ZB)
    d.circle(c0[0], c0[1], 26, CREAM, INK, 3)
    d.circle(c0[0], c0[1], 21, "none", "#c46a5a", 2)
    d.path("M%d %dv-14M%d %dl10 4" % (c0[0], c0[1], c0[0], c0[1]), "none", INK, 2.4)
    # ---- right wall with big windows on the dusk street (the light source)
    C.quad(d, [(XR, CY, 0.7), (XR, CY, ZB), (XR, FY, ZB), (XR, FY, 0.7)], "#e6d2ae", None)
    C.quad(d, [(XR, -0.45, 0.7), (XR, -0.45, ZB), (XR, FY, ZB), (XR, FY, 0.7)], "#b8584a", None)
    wins = [(1.0, 2.4), (2.6, 3.9), (4.1, 5.8)]
    for (z0, z1) in wins:
        q = [(XR, 1.2, z0), (XR, 1.2, z1), (XR, -0.35, z1), (XR, -0.35, z0)]
        cid = d.clip(C.poly(q))
        d.begin(clip=cid)
        a = C.p(XR, 1.2, z1); b = C.p(XR, -0.35, z0)
        d.rect(a[0] - 10, 0, 1280 - a[0] + 20, 720, d.lingrad([(0, "#e6907a"), (0.5, "#f8c088"), (1, "#fde2a8")], user=(0, 60, 0, 420)))
        K.glow(d, 1200, 330, 260, "#fff4d0", 0.9)
        # street outside: shopfronts and a lamp post
        d.path("M%d 420V300h40v-30h50v40h30v-50h60v140Z" % (a[0] - 20), "#c48a78")
        d.path("M%d 420V340h50v-20h40v100Z" % (a[0] + 150), "#b47a6a")
        d.path("M1180 420V250M1170 250h20", "none", "#5a4a4a", 5)
        d.end()
        d.path(C.poly(q), "none", "#e8e2d0", 12)
        zm = (z0 + z1) / 2
        d.path("M%d %dL%d %d" % (C.p(XR, 1.2, zm)[0], C.p(XR, 1.2, zm)[1], C.p(XR, -0.35, zm)[0], C.p(XR, -0.35, zm)[1]), "none", "#e8e2d0", 7)
        d.path(C.poly(q), "none", INK, 3)
        # sun patch the window throws onto the floor (projected along the light direction)
        def proj(y, z):
            t = (y - FY)
            return (XR - t * 1.35, FY, z + t * 0.15)
        fl = [proj(1.2, z0), proj(1.2, z1), proj(-0.35, z1), proj(-0.35, z0)]
        d.path(C.poly(fl), "#ffd890", op=0.0)
    # ---- floor: checker tiles in perspective
    C.quad(d, [(XL, FY, 0.55), (XR, FY, 0.55), (XR, FY, ZB), (XL, FY, ZB)], "#efe4cc", None)
    tiles = ""
    T = 0.55
    z = 0.55; row = 0
    while z < ZB:
        x = XL; col = row % 2
        while x < XR:
            if col % 2 == 0:
                tiles += C.poly([(x, FY, z), (min(XR, x + T), FY, z), (min(XR, x + T), FY, min(ZB, z + T)), (x, FY, min(ZB, z + T))])
            x += T; col += 1
        z += T; row += 1
    d.path(tiles, "#2f6f73")
    C.quad(d, [(XL, FY, 0.55), (XR, FY, 0.55), (XR, FY, ZB), (XL, FY, ZB)], d.lingrad([(0, SH, 0.35), (0.5, SH, 0.05), (1, "#fff0d0", 0.1)]), None)
    L.mark(d, "floor")
    # warm window light spilling onto the floor: feathered pools (no hard-edged patches)
    for (z0, z1) in wins:
        zc = (z0 + z1) / 2
        c = C.p(XR - 1.3, FY, zc + 0.2)
        rx = 487 * (z1 - z0) * 0.9 / zc
        d.ellipse(c[0], c[1], rx * 1.4, rx * 0.42, d.radgrad([(0, "#ffd890", 0.34), (0.55, "#ffd890", 0.14), (1, "#ffd890", 0)], 0, 0, 1, bbox=True))
    # ---- booths along the right wall (red vinyl, chrome trim) + tables
    for (z0, z1) in ((4.3, 5.7), (2.5, 3.9)):
        bx0 = XR - 1.05
        # far bench: tufted back facing us + seat cushion
        C.quad(d, [(bx0, 0.05, z1), (XR, 0.05, z1), (XR, FY, z1), (bx0, FY, z1)], "#b8443a", INK, 3)
        C.quad(d, [(bx0, 0.05, z1), (XR, 0.05, z1), (XR, 0.05, z1 + 0.2), (bx0, 0.05, z1 + 0.2)], "#e8ecf0", INK, 2)
        dots(d, [C.p(bx0 + 0.25 + i * 0.28, -0.2 - j * 0.3, z1) for i in range(3) for j in range(2)], "#7a2a24", 487 * 0.05 / z1)
        C.quad(d, [(bx0, -1.0, z1 - 0.5), (XR, -1.0, z1 - 0.5), (XR, -1.0, z1), (bx0, -1.0, z1)], "#d0584a", INK, 2)
        C.quad(d, [(bx0, -1.0, z1 - 0.5), (XR, -1.0, z1 - 0.5), (XR, FY, z1 - 0.5), (bx0, FY, z1 - 0.5)], "#9e3a32", INK, 2.5)
        C.quad(d, [(bx0, -1.0, z1 - 0.5), (bx0, -1.0, z1), (bx0, FY, z1), (bx0, FY, z1 - 0.5)], "#8a3028", INK, 2)
        # table
        zt = (z0 + z1) / 2
        a = C.p(XR - 0.55, -0.72, zt); b = C.p(XR - 0.55, FY, zt)
        d.path("M%d %dL%d %d" % (a[0], a[1], b[0], b[1]), "none", INK, 487 * 0.08 / zt)
        d.path("M%d %dL%d %d" % (a[0], a[1], b[0], b[1]), "none", "#9aa0a6", 487 * 0.05 / zt)
        C.quad(d, [(XR - 1.1, -0.65, zt - 0.3), (XR, -0.65, zt - 0.3), (XR, -0.65, zt + 0.3), (XR - 1.1, -0.65, zt + 0.3)], "#e8e2d4", INK, 2.5)
        C.quad(d, [(XR - 1.1, -0.65, zt - 0.3), (XR, -0.65, zt - 0.3), (XR, -0.72, zt - 0.3), (XR - 1.1, -0.72, zt - 0.3)], "#c8ccd0", INK, 2)
        tp = C.p(XR - 0.45, -0.65, zt)
        K.vessel(d, tp[0] - 16 * 3.5 / zt, tp[1], 0.4 * 4 / zt, "bottle", "#c84a3a")
        d.rect(tp[0], tp[1] - 22 * 3.5 / zt, 20 * 3.5 / zt, 22 * 3.5 / zt, "#c8ccd0", INK, 1.6)
        # near bench: we see the back of its seat-back
        C.quad(d, [(bx0, 0.05, z0), (XR, 0.05, z0), (XR, FY, z0), (bx0, FY, z0)], "#8a3028", INK, 3)
        C.quad(d, [(bx0, 0.05, z0), (XR, 0.05, z0), (XR, 0.05, z0 - 0.2), (bx0, 0.05, z0 - 0.2)], "#e8ecf0", INK, 2)
        C.quad(d, [(bx0, 0.05, z0 - 0.2), (bx0, 0.05, z0), (bx0, FY, z0), (bx0, FY, z0 - 0.2)], "#6e2620", INK, 2)
        e0 = C.p(bx0, 0.0, z0); e1 = C.p(bx0, FY, z0)
        d.path("M%d %dL%d %d" % (e0 + e1), "none", K.RIM, 3, 0.6)
    # ---- counter (left) + stools
    cx0, cx1, ctop = -2.7, -1.9, -0.55
    C.quad(d, [(cx1, ctop, 0.8), (cx1, ctop, 5.6), (cx1, FY, 5.6), (cx1, FY, 0.8)], "#c85a4a", INK, 3)
    rib = ""
    for k in range(1, 24):
        z = 0.8 + (5.6 - 0.8) * (k / 24) ** 1.6
        a = C.p(cx1, ctop - 0.1, z); b = C.p(cx1, FY + 0.15, z)
        rib += "M%d %dL%d %d" % (a + b)
    d.path(rib, "none", "#9e3e34", 3, 0.8)
    C.quad(d, [(cx1, FY + 0.15, 0.8), (cx1, FY + 0.15, 5.6), (cx1, FY, 5.6), (cx1, FY, 0.8)], "#c8ccd0", INK, 2)
    C.quad(d, [(cx1, ctop - 0.06, 0.8), (cx1, ctop - 0.06, 5.6), (cx1, ctop - 0.16, 5.6), (cx1, ctop - 0.16, 0.8)], "#e8ecf0", INK, 2)
    C.quad(d, [(cx0, ctop, 0.8), (cx1 + 0.12, ctop, 0.8), (cx1 + 0.12, ctop, 5.6), (cx0, ctop, 5.6)], "#f0e6d4", INK, 3)
    dots(d, [C.p(random.Random(i).uniform(cx0, cx1), ctop, random.Random(i * 7).uniform(1, 5.5)) for i in range(40)], "#c8b894", 3, 0.8)
    C.quad(d, [(cx1 + 0.12, ctop, 0.8), (cx1 + 0.12, ctop, 5.6), (cx1 + 0.12, ctop - 0.06, 5.6), (cx1 + 0.12, ctop - 0.06, 0.8)], "#dfe4e8", INK, 2)
    d.path("M%d %dL%d %d" % (C.p(cx1 + 0.12, ctop, 0.8) + C.p(cx1 + 0.12, ctop, 5.6)), "none", "#ffffff", 3, 0.8)
    # things on the counter
    for z, kind in ((4.6, "sugar"), (3.4, "cup"), (2.2, "pie")):
        a = C.p(-2.3, ctop, z); sc = 2.4 / z
        if kind == "sugar":
            K.vessel(d, a[0], a[1], sc * 0.9, "bottle", "#e8eef0")
            K.vessel(d, a[0] + 20 * sc, a[1], sc * 0.7, "bottle", "#d9a23a")
        elif kind == "cup":
            d.ellipse(a[0], a[1], 26 * sc, 6 * sc, "#f4f0e4", INK, 2)
            d.path(poly(P(a[0], a[1], sc, [(-12, -4), (12, -4), (10, -24), (-10, -24)])), "#f4f0e4", INK, 2)
            d.path("M%d %dq%d 2 0 %d" % (a[0] + 11 * sc, a[1] - 20 * sc, 12 * sc, 12 * sc), "none", INK, 2.4)
        else:
            K.cake_stand(d, a[0], a[1], sc * 1.1)
            d.path(poly(P(a[0], a[1], sc * 1.1, [(-18, -18), (16, -18), (10, -28), (-14, -30)])), "#e8b070", INK, 1.6)
    for z in (1.5, 2.3, 3.2, 4.1, 5.0):
        top = C.p(-1.4, -0.75, z); base = C.p(-1.4, FY, z)
        r = 487 * 0.24 / z
        K.cast_floor(d, base[0], base[1], r * 1.4, r * 2.4, op=0.22, rise=0.08)
        d.ellipse(base[0], base[1], r * 0.9, r * 0.25, "#9aa0a6", INK, 2)
        d.path("M%d %dV%d" % (base[0], base[1], top[1]), "none", INK, max(4, r * 0.24))
        d.path("M%d %dV%d" % (base[0], base[1], top[1]), "none", "#c8ccd0", max(2, r * 0.16))
        d.path("M%d %dh%d" % (base[0] - r * 0.5, (base[1] + top[1]) / 2 + r * 0.3, r), "none", "#c8ccd0", max(2, r * 0.1))
        d.ellipse(top[0], top[1] + r * 0.12, r, r * 0.34, "#8a9096", INK, 2)
        d.ellipse(top[0], top[1], r, r * 0.32, "#c84a3a", INK, 2)
        d.ellipse(top[0] + r * 0.2, top[1] - r * 0.06, r * 0.5, r * 0.12, "#e8806a", op=0.8)
    # pendant lamps
    for z, x in ((2.4, -0.6), (4.0, -0.6), (3.2, 2.6), (5.0, 2.6)):
        a = C.p(x, CY, z); b = C.p(x, 0.7, z); r = 487 * 0.22 / z
        d.path("M%d %dV%d" % (a[0], a[1], b[1]), "none", INK, 2)
        K.glow(d, b[0], b[1] + r * 0.6, r * 3, GLOW, 0.4)
        d.path("M%d %dq%d %d %d 0Z" % (b[0] - r, b[1] + r * 0.6, r, -r * 1.4, 2 * r), "#c84a3a", INK, 2)
        d.ellipse(b[0], b[1] + r * 0.6, r, r * 0.22, "#fff2c0", INK, 1.6)
    # ---- foreground: the near end of a booth table with a coffee + pie (cropped bottom-right)
    d.path(poly([(1010, 720), (1050, 640), (1290, 620), (1290, 720)]), "#e8e2d4", INK, 4)
    d.path(poly([(1050, 640), (1290, 620), (1290, 632), (1048, 652)]), "#c8ccd0", INK, 3)
    d.path("M1052 642L1288 622", "none", "#ffffff", 2, 0.8)
    d.ellipse(1150, 680, 50, 14, "#f4f0e4", INK, 2.5)
    d.path(poly([(1124, 676), (1176, 676), (1172, 636), (1128, 636)]), "#f4f0e4", INK, 2.5)
    d.ellipse(1150, 636, 22, 6, "#5a3020", INK, 2)
    d.path("M1176 646q22 4 0 22", "none", INK, 4)
    d.path("M1140 626q6 -12 0 -24M1156 626q6 -12 0 -24", "none", "#ffffff", 2, 0.5)
    d.path("M1210 700l60 -30l10 30Z", "#e8b070", INK, 2.5)
    d.path("M1210 700l60 -30", "none", "#c87a3a", 5)
    K.finish(d, 51, vig=0.45, grade=0.12)
    return d


def wall_tf(C, X, ytop, ybot, z0, z1, w, h):
    """Affine transform mapping a frontal (0,0)-(w,h) drawing onto the side-wall plane x=X (approximate perspective)."""
    O = C.p(X, ytop, z0); U = C.p(X, ytop, z1); V = C.p(X, ybot, z0)
    return "matrix(%.4f %.4f %.4f %.4f %.1f %.1f)" % ((U[0] - O[0]) / w, (U[1] - O[1]) / w, (V[0] - O[0]) / h, (V[1] - O[1]) / h, O[0], O[1])


def chandelier2(d, x, y, s=1.0):
    d.path("M%s 0V%s" % (f(x), f(y - 40 * s)), "none", INK, 3)
    K.glow(d, x, y, 220 * s, GLOW, 0.45)
    arms = ""
    for sg in (-1, 1):
        for k in (1, 2):
            arms += "M%s %sq%s %s %s %s" % (f(x), f(y), f(sg * 30 * k * s), f(30 * s), f(sg * 46 * k * s), f(-6 * s))
    d.path(arms, "none", INK, 6 * s)
    d.path(arms, "none", BRASS, 3 * s)
    K.lathe(d, x, y + 20 * s, s * 0.9, [(6, 0), (14, 8), (16, 22), (8, 40), (4, 60)], BRASS, gloss=True)
    for sg in (-1, 1):
        for k in (1, 2):
            cx = x + sg * 46 * k * s
            d.rect(cx - 3 * s, y - 22 * s, 6 * s, 16 * s, CREAM, INK, 1.5)
            d.path("M%s %sq-4 -6 0 -12q4 6 0 12" % (f(cx), f(y - 22 * s)), "#ffe08a", INK, 1)
            K.glow(d, cx, y - 28 * s, 26 * s, "#fff2c0", 0.8)
    drops = [(x + i * 12 * s, y + 18 * s + abs(i) * 2 * s) for i in range(-8, 9)] + [(x + i * 10 * s, y + 34 * s) for i in range(-3, 4)]
    d.path("".join("M%s %sv%s" % (f(a), f(b - 14 * s), f(14 * s)) for a, b in drops[::2]), "none", "#e8e0c8", 1, 0.8)
    dots(d, drops, "#fff8e8", 5 * s)
    dots(d, drops[::3], "#ffffff", 2.5 * s)


@scene
def antique_store():
    K.SUN = 1
    d = KDoc(1280, 720)
    C = Cam(640, 330, 520)
    FY, CY, XL, XR, ZB = -1.6, 2.0, -3.6, 3.6, 7.2
    # ---- shell
    C.quad(d, [(XL, CY, 1), (XR, CY, 1), (XR, CY, ZB), (XL, CY, ZB)], "#e8d8b8", None)
    s = ""
    for z in (1.6, 2.6, 3.8, 5.4):
        s += C.poly([(XL, CY, z), (XR, CY, z), (XR, CY, z + 0.1), (XL, CY, z + 0.1)])
    d.path(s, "#d4c09c")
    back = [(XL, CY, ZB), (XR, CY, ZB), (XR, FY, ZB), (XL, FY, ZB)]
    C.quad(d, back, "#6b4a6e", None)
    a = C.p(XL, CY, ZB); b = C.p(XR, FY, ZB)
    K.damask(d, a[0], a[1], b[0] - a[0], b[1] - a[1], "#8a6a8e", pitch=36, op=0.5)
    # left wall (window wall) + right wall (salon wall)
    C.quad(d, [(XL, CY, 0.6), (XL, CY, ZB), (XL, FY, ZB), (XL, FY, 0.6)], "#5e3f62", None)
    C.quad(d, [(XR, CY, 0.6), (XR, CY, ZB), (XR, FY, ZB), (XR, FY, 0.6)], "#644466", None)
    for X in (XL, XR):
        d.begin(transform=wall_tf(C, X, CY, FY, 0.9, ZB, 1000, 600))
        K.damask(d, 0, 0, 1000, 600, "#86668a", pitch=60, op=0.45)
        d.end()
    # wainscot + crown moulding on all walls
    for (q, col) in (([(XL, -0.6, ZB), (XR, -0.6, ZB), (XR, FY, ZB), (XL, FY, ZB)], "#4a2e1e"),
                     ([(XL, -0.6, 0.6), (XL, -0.6, ZB), (XL, FY, ZB), (XL, FY, 0.6)], "#3e2618"),
                     ([(XR, -0.6, 0.6), (XR, -0.6, ZB), (XR, FY, ZB), (XR, FY, 0.6)], "#46291b")):
        C.quad(d, q, col, None)
    for X, z in ((XL, 1), (XR, 1)):
        for k in range(6):
            z0 = 1.2 + k * 1.0
            d.path(C.poly([(X, -0.75, z0), (X, -0.75, z0 + 0.8), (X, -1.45, z0 + 0.8), (X, -1.45, z0)]), "none", "#6e4630", 2.5)
    for k in range(8):
        x0 = XL + 0.2 + k * 0.9
        d.path(C.poly([(x0, -0.75, ZB), (x0 + 0.7, -0.75, ZB), (x0 + 0.7, -1.45, ZB), (x0, -1.45, ZB)]), "none", "#6e4630", 2)
    for y0, h, col in ((CY, -0.18, "#f0e2c4"), (-0.58, -0.06, BRASS)):
        d.path(C.poly([(XL, y0, 0.6), (XL, y0, ZB), (XL, y0 + h, ZB), (XL, y0 + h, 0.6)]) + C.poly([(XL, y0, ZB), (XR, y0, ZB), (XR, y0 + h, ZB), (XL, y0 + h, ZB)])
               + C.poly([(XR, y0, ZB), (XR, y0, 0.6), (XR, y0 + h, 0.6), (XR, y0 + h, ZB)]), col, INK, 2)
    # ---- floor: basket-weave parquet in perspective + oriental runner
    C.quad(d, [(XL, FY, 0.7), (XR, FY, 0.7), (XR, FY, ZB), (XL, FY, ZB)], "#8a5a36", None)
    pq = ["", ""]
    T = 0.8
    zz = 0.7; row = 0
    while zz < ZB:
        xx = XL; col = row
        while xx < XR:
            for k in range(3):
                if col % 2 == 0:
                    q = [(xx, FY, zz + T * k / 3), (xx + T, FY, zz + T * k / 3), (xx + T, FY, zz + T * (k + 1) / 3), (xx, FY, zz + T * (k + 1) / 3)]
                else:
                    q = [(xx + T * k / 3, FY, zz), (xx + T * (k + 1) / 3, FY, zz), (xx + T * (k + 1) / 3, FY, zz + T), (xx + T * k / 3, FY, zz + T)]
                pq[k % 2] += C.poly(q)
            xx += T; col += 1
        zz += T; row += 1
    d.path(pq[0], "#9a6a40", "#5e3b26", 1)
    d.path(pq[1], "#7e5032", "#5e3b26", 1)
    C.quad(d, [(XL, FY, 0.7), (XR, FY, 0.7), (XR, FY, ZB), (XL, FY, ZB)], d.lingrad([(0, SH, 0.4), (0.6, SH, 0.0), (1, "#ffe0b0", 0.12)]), None)
    K.rug(d, [C.p(-1.1, FY, 6.4), C.p(1.1, FY, 6.4), C.p(1.3, FY, 1.6), C.p(-1.3, FY, 1.6)], "#7a2a32", MUSTARD, NAVY, seed=2)
    L.mark(d, "floor")
    # ---- left wall: tall arched window with heavy drapes (the light source)
    wq = [(XL, 1.3, 2.2), (XL, 1.3, 4.2), (XL, -0.5, 4.2), (XL, -0.5, 2.2)]
    d.begin(transform=wall_tf(C, XL, 1.6, -0.5, 3.0, 5.0, 200, 210))
    d.path("M0 210V60A100 60 0 0 1 200 60V210Z", "#f0e2c4", INK, 4)
    d.path("M12 204V64A88 52 0 0 1 188 64V204Z", "#ffe6b0")
    d.path("M12 204V64A88 52 0 0 1 188 64V204Z", d.lingrad([(0, "#ffd890"), (1, "#fff6dc")]))
    d.path("M100 204V10M12 120H188M12 160H188M60 204V20M140 204V20", "none", "#f0e2c4", 5)
    d.path("M12 204V64A88 52 0 0 1 188 64V204Z", "none", INK, 2)
    for sg, x0 in ((1, -10), (-1, 210)):
        d.path(sm([(x0, -10), (x0 + sg * 70, -6), (x0 + sg * 40, 90), (x0 + sg * 56, 210), (x0, 214)]), "#7a2a3a", INK, 3)
        d.path("M%d 20q%d 90 %d 190M%d 20q%d 90 %d 190" % (x0 + sg * 20, sg * 10, sg * 4, x0 + sg * 40, sg * 8, sg * 10), "none", "#5a1e2a", 4)
        d.path("M%d 100q%d 10 %d -6" % (x0 + sg * 50, sg * 10, sg * 26), "none", BRASS, 5)
    d.path("M-20 -8H220", "none", BRASS, 10)
    d.path("M-20 -8H220", "none", INK, 2)
    d.end()
    # light from the window: beam + pool across the floor to the right
    K.beam(d, [C.p(XL, 1.3, 3.1), C.p(XL, 1.3, 4.9), C.p(0.8, FY, 4.6), C.p(0.4, FY, 2.8)], "#fff0c0", 0.2)
    # soft sun pool on the floor (feathered ellipse, no hard edges across the rug)
    pc = C.p((XL + 0.8) / 2, FY, 4.0)
    d.ellipse(pc[0], pc[1], 300, 70, d.radgrad([(0, "#ffd890", 0.3), (0.6, "#ffd890", 0.12), (1, "#ffd890", 0)], 0, 0, 1, bbox=True))
    # ---- right wall: salon hang of gilt frames + sideboard
    d.begin(transform=wall_tf(C, XR, 1.5, -0.4, 3.4, 6.8, 400, 200))
    for i, (x, y, w, h, kind) in enumerate(((10, 10, 90, 110, "portrait"), (120, 0, 150, 100, "land"), (290, 20, 90, 70, "still"),
                                             (130, 120, 70, 70, "flower"), (220, 116, 120, 80, "sea"), (20, 140, 80, 56, "x"))):
        K.painting(d, x, y, w, h, kind, "gilt" if i % 3 else "dark", seed=i + 20)
    d.end()
    # ---- back wall: arched doorway to a lit back room, grandfather clock, lit display cabinet
    a = C.p(-0.6, 1.0, ZB); b = C.p(0.6, FY, ZB)
    dw = "M%d %dV%dA%d %d 0 0 1 %d %dV%dZ" % (a[0], b[1], a[1] + 30, (b[0] - a[0]) / 2, 34, b[0], a[1] + 30, b[1])
    d.path(dw, "#f6d8a0", INK, 4)
    d.path("M%d %dh%dv-60h-%dZ" % (a[0] + 20, b[1], b[0] - a[0] - 40, b[0] - a[0] - 40), "#c89a6a")
    d.rect(a[0] + 30, a[1] + 56, 40, 50, "#a07a5a", INK, 1.5)
    d.path(dw, "none", "#f0e2c4", 8)
    d.path(dw, "none", INK, 2)
    # grandfather clock (right of the doorway)
    gc = C.p(1.7, FY, ZB - 0.25)
    gx, gy = gc
    K.cast_wall(d, gx, gy, 60 * 520 * 2.2 / (ZB - 0.25) / 326, 520 * 2.2 / (ZB - 0.25), op=0.25, k=0.15)
    S5 = 520 * 2.2 / (ZB - 0.25) / 326
    d.path(poly(P(gx, gy, S5, [(-30, 0), (30, 0), (26, -10), (-26, -10)])), "#4a2e1e", INK, 2.5)
    K.board(d, gx - 22 * S5, gy - 220 * S5, 44 * S5, 210 * S5, "#6a3e28", seed=4, vertical=True)
    d.rect(gx - 14 * S5, gy - 190 * S5, 28 * S5, 140 * S5, "#3a2418", INK, 2)
    d.path("M%s %sv%s" % (f(gx), f(gy - 186 * S5), f(90 * S5)), "none", BRASS, 2)
    d.circle(gx, gy - 92 * S5, 10 * S5, BRASS, INK, 2)
    d.path(sm(P(gx, gy, S5, [(-30, -220, 'c'), (30, -220, 'c'), (30, -290), (14, -318), (0, -326), (-14, -318), (-30, -290)])), "#6a3e28", INK, 2.5)
    d.circle(gx, gy - 272 * S5, 22 * S5, BRASS, INK, 2)
    d.circle(gx, gy - 272 * S5, 17 * S5, CREAM, INK, 1.5)
    d.path("M%s %sl0 -12M%s %sl8 4" % (f(gx), f(gy - 272 * S5), f(gx), f(gy - 272 * S5)), "none", INK, 2)
    # lit glass display cabinet (left of the doorway)
    cb0 = C.p(-2.9, 1.2, ZB - 0.3); cb1 = C.p(-1.2, FY, ZB - 0.3)
    x0, y0, x1, y1 = cb0[0], cb0[1], cb1[0], cb1[1]
    K.cast_wall(d, (x0 + x1) / 2, y1, x1 - x0, y1 - y0, op=0.22, k=0.12)
    d.rect(x0 - 6, y0 - 14, x1 - x0 + 12, 16, "#4a2e1e", INK, 2.5)
    d.rect(x0, y0, x1 - x0, y1 - y0, "#3a2418", INK, 3)
    d.rect(x0 + 8, y0 + 8, x1 - x0 - 16, y1 - y0 - 44, d.lingrad([(0, "#fff0c8"), (1, "#e8c890")]))
    rr = random.Random(9)
    for k in range(3):
        sy = y0 + 8 + (y1 - y0 - 44) * (k + 1) / 3.2
        d.path("M%d %dH%d" % (x0 + 8, sy, x1 - 8), "none", "#d8e4e8", 3)
        K.dress_shelf(d, x0 + 10, x1 - 10, sy - 2, 0.62, rr, kinds=["decanter", "ginger", "vase", "bowl", "bird", "candles", "teapot", "urn", "trophy"], books=0, shadow=False)
    d.path("M%d %dV%d" % ((x0 + x1) / 2, y0 + 8, y1 - 36), "none", "#4a2e1e", 4)
    d.path("M%d %dl30 -60M%d %dl20 -40" % (x0 + 20, y0 + 120, x1 - 40, y0 + 90), "none", "#ffffff", 5, 0.35)
    d.rect(x0 + 8, y1 - 34, x1 - x0 - 16, 26, "#4a2e1e", INK, 2)
    # ---- chandelier
    chandelier2(d, 640, 150, 1.1)
    # ---- midground hero: the glass-topped jewellery vitrine (lit inside) + brass register
    vx0, vx1, vz0, vz1, vy = 0.9, 3.0, 2.6, 3.4, -0.55
    K.cast_floor(d, C.p(2.0, FY, 3.0)[0], C.p(2.0, FY, 3.0)[1], 260, 160, op=0.28, rise=-0.05)
    # body (mahogany base)
    C.quad(d, [(vx0, -1.1, vz0), (vx1, -1.1, vz0), (vx1, FY, vz0), (vx0, FY, vz0)], "#6a3e28", INK, 3)
    C.quad(d, [(vx0, -1.1, vz0), (vx0, -1.1, vz1), (vx0, FY, vz1), (vx0, FY, vz0)], "#4a2a1a", INK, 3)
    a = C.p(vx0 + 0.1, -1.2, vz0); b = C.p(vx1 - 0.1, -1.5, vz0)
    d.rect(a[0], a[1], b[0] - a[0], b[1] - a[1], "none", "#8a5a3b", 3)
    # glass box: back/inner velvet lit, front glass with reflections, brass frame
    C.quad(d, [(vx0, -1.1, vz1), (vx1, -1.1, vz1), (vx1, vy, vz1), (vx0, vy, vz1)], "#5a2a3a", None)
    C.quad(d, [(vx0, -1.1, vz0), (vx1, -1.1, vz0), (vx1, -1.1, vz1), (vx0, -1.1, vz1)], "#7a3a4a", INK, 2)
    gems = []
    rr = random.Random(4)
    for i in range(14):
        gx_, gz_ = rr.uniform(vx0 + 0.15, vx1 - 0.15), rr.uniform(vz0 + 0.1, vz1 - 0.1)
        gems.append(C.p(gx_, -1.08, gz_))
    dots(d, gems, BRASS, 9)
    dots(d, gems[::2], "#c84a5a", 5)
    dots(d, gems[1::2], "#5ab0c8", 5)
    for i in range(4):
        p_ = C.p(vx0 + 0.3 + i * 0.5, -1.08, vz0 + 0.4)
        d.ellipse(p_[0], p_[1] - 2, 12, 5, "none", "#e8e0d0", 2.5)
    K.glow(d, C.p(2.0, -0.8, 3.0)[0], C.p(2.0, -0.8, 3.0)[1], 160, "#fff0c8", 0.45)
    C.quad(d, [(vx0, -1.1, vz0), (vx1, -1.1, vz0), (vx1, vy, vz0), (vx0, vy, vz0)], "#e8f4f4", None, op=0.18)
    C.quad(d, [(vx0, vy, vz0), (vx1, vy, vz0), (vx1, vy, vz1), (vx0, vy, vz1)], "#f4fafa", None, op=0.3)
    a = C.p(vx0 + 0.3, vy, vz0); b = C.p(vx0 + 0.6, -1.1, vz0)
    d.path("M%d %dl40 0l-70 %dl-40 0Z" % (a[0], a[1], b[1] - a[1]), "#ffffff", op=0.3)
    edges = ""
    for q in ([(vx0, vy, vz0), (vx1, vy, vz0), (vx1, vy, vz1), (vx0, vy, vz1)], [(vx0, -1.1, vz0), (vx1, -1.1, vz0)],
              [(vx0, vy, vz0), (vx0, -1.1, vz0)], [(vx1, vy, vz0), (vx1, -1.1, vz0)], [(vx0, vy, vz1), (vx0, -1.1, vz1)]):
        edges += poly([C.p(*t) for t in q], closed=len(q) > 2)
    d.path(edges, "none", INK, 5)
    d.path(edges, "none", BRASS, 2.5)
    # brass register + bell on top
    rp = C.p(2.4, vy, 3.0)
    rs = 0.9
    d.path(poly(P(rp[0], rp[1], rs, [(-40, 0), (40, 0), (34, -40), (20, -50), (-30, -50), (-36, -40)])), BRASS, INK, 2.5)
    d.path(poly(P(rp[0], rp[1], rs, [(-30, -50), (20, -50), (16, -70), (-26, -70)])), shade(BRASS, 0.15), INK, 2)
    dots(d, [(rp[0] + (i % 5 - 2) * 12 * rs, rp[1] - (12 + (i // 5) * 10) * rs) for i in range(10)], "#f4ead7", 6 * rs)
    d.path("M%s %sh%s" % (f(rp[0] - 34 * rs), f(rp[1] - 40 * rs), f(60 * rs)), "none", K.RIM, 2.4, 0.8)
    bp = C.p(1.3, vy, 3.0)
    d.path("M%d %dc0 -16 22 -16 22 0Z" % (bp[0] - 11, bp[1]), BRASS, INK, 2)
    d.path("M%d %dv-5" % (bp[0], bp[1] - 12), "none", INK, 3)
    # velvet settee on the left (midground), in the window light
    sp = C.p(-2.4, FY, 3.2)
    sx, sy = sp
    K.cast_floor(d, sx + 20, sy, 220, 160, op=0.28, rise=-0.05)
    d.path(sm([(sx - 120, sy - 60), (sx - 110, sy - 130), (sx - 40, sy - 150), (sx + 40, sy - 140), (sx + 110, sy - 150), (sx + 140, sy - 120), (sx + 130, sy - 60)]), "#2f5a5e", INK, 3)
    dots(d, [(sx + i * 40, sy - 110) for i in range(-2, 3)], "#1e4447", 6)
    d.path(sm([(sx - 140, sy - 30, 'c'), (sx - 146, sy - 80), (sx - 120, sy - 90), (sx - 104, sy - 70), (sx - 110, sy - 30, 'c')]), "#3a6e72", INK, 3)
    d.path(sm([(sx + 150, sy - 30, 'c'), (sx + 156, sy - 80), (sx + 130, sy - 90), (sx + 114, sy - 70), (sx + 120, sy - 30, 'c')]), "#2a5256", INK, 3)
    d.rect(sx - 112, sy - 66, 230, 36, "#3a6e72", INK, 3, rx=12)
    d.path("M%d %dH%d" % (sx - 104, sy - 62, sx + 110), "none", K.RIM, 2.5, 0.7)
    d.rect(sx - 130, sy - 32, 270, 18, "#4a2e1e", INK, 2.5)
    d.path("M%d %dl-4 16M%d %dl4 16" % (sx - 120, sy - 14, sx + 130, sy - 14), "none", INK, 6)
    d.path("M%d %dq20 -24 46 -6q-10 20 -46 6Z" % (sx - 70, sy - 66), "#c9a24a", INK, 2)   # silk cushion
    # ---- foreground: palm fronds bottom-left, velvet drape + tassel top-right
    K.fg_leaves(d, 60, 760, 1.2, "#22301e", seed=9, flip=1, n=9)
    d.path(sm([(1200, -10), (1290, -10), (1290, 420), (1270, 400), (1250, 260), (1230, 120)]), "#4a1e2a", None)
    d.path("M1246 0q10 200 30 400M1226 0q12 120 30 200", "none", "#6a2a3a", 6, 0.8)
    d.path("M1250 270q14 6 30 0", "none", BRASS, 8)
    d.path("M1262 274v40l-10 30h24l-8 -30", BRASS, INK, 2)
    K.finish(d, 61, vig=0.5, grade=0.12)
    return d


def ptag(d, x, y, ang=0, s=1.0, col="#f6efdc"):
    """Paper price tag hanging on a string from (x, y)."""
    d.begin(transform="translate(%s %s) rotate(%s) scale(%s)" % (f(x), f(y), ang, f(s)))
    d.path("M0 0q-4 10 2 16", "none", INK, 1.4)
    d.path("M-6 14h22l6 7v14h-28Z", col, INK, 1.8)
    d.path("M-1 20h.5", "none", "#8a6a48", 3)
    d.path("M-2 28q4 -3 8 0t8 0", "none", "#b84a3a", 1.6)
    d.end()


def wingchair(d, x, y, s, col="#8a9a6a", flip=1):
    """Wingback armchair, 3/4 view, bottom-centre (x, y)."""
    F = flip
    back = sm(P(x, y, s, [(-50 * F, -70), (-56 * F, -150), (-40 * F, -184), (10 * F, -190), (40 * F, -170), (44 * F, -100), (30 * F, -70)]))
    K.shaded(d, back, col, [(poly(P(x, y, s, [(-60 * F, -200), (-20 * F, -200), (-24 * F, -60), (-60 * F, -60)])), shade(col, 0.22))], sw=3)
    dots(d, [(x + (i * 20 - 20) * F * s, y - 140 * s) for i in range(3)] + [(x + (i * 20 - 10) * F * s, y - 110 * s) for i in range(2)], shade(col, 0.4), 5 * s)
    wing = sm(P(x, y, s, [(-62 * F, -60), (-70 * F, -120), (-64 * F, -150), (-46 * F, -146), (-40 * F, -90), (-36 * F, -60)]))
    K.shaded(d, wing, shade(col, 0.1), [], sw=3)
    seat = sm(P(x, y, s, [(-64 * F, -60), (-40 * F, -82), (40 * F, -84), (66 * F, -62), (60 * F, -40), (-60 * F, -38)]))
    K.shaded(d, seat, shade(col, -0.12), [(poly(P(x, y, s, [(-70 * F, -60), (70 * F, -60), (70 * F, -30), (-70 * F, -30)])), shade(col, 0.15))], sw=3)
    arm = sm(P(x, y, s, [(46 * F, -96), (70 * F, -96), (80 * F, -80), (74 * F, -30), (54 * F, -30), (50 * F, -70)]))
    K.shaded(d, arm, col, [(poly(P(x, y, s, [(64 * F, -110), (90 * F, -110), (90 * F, -20), (64 * F, -20)])), shade(col, 0.2))], sw=3)
    d.path("M%s %sq%s %s %s %s" % (f(x + 48 * F * s), f(y - 92 * s), f(10 * F * s), f(-8 * s), f(28 * F * s), f(-4 * s)), "none", K.RIM, 2.4, 0.8)
    legs = "".join("M%s %sl%s %s" % (f(x + lx * F * s), f(y - 36 * s), f(lx * 0.05 * F * s), f(34 * s)) for lx in (-56, -20, 40, 66))
    d.path(legs, "none", INK, 8 * s)
    d.path(legs, "none", "#5e3b26", 5 * s)


@scene
def estate_house():
    K.SUN = 1
    d = KDoc(1280, 720)
    C = Cam(600, 320, 500)
    FY, CY, XL, XR, ZB = -1.6, 1.9, -3.4, 3.8, 6.4
    # ---- shell: ceiling, walls with floral paper, picture rail
    C.quad(d, [(XL, CY, 1), (XR, CY, 1), (XR, CY, ZB), (XL, CY, ZB)], "#efe2c8", None)
    C.quad(d, [(XL, CY, ZB), (XR, CY, ZB), (XR, FY, ZB), (XL, FY, ZB)], "#d8c49a", None)
    a = C.p(XL, CY, ZB); b = C.p(XR, FY, ZB)
    K.stripes_wall(d, a[0], a[1], b[0] - a[0], b[1] - a[1], "#d8c49a", "#c8b088", pitch=26, width=8, op=0.6)
    K.damask(d, a[0], a[1], b[0] - a[0], b[1] - a[1], "#9a7a5a", pitch=34, op=0.25)
    C.quad(d, [(XL, CY, 0.6), (XL, CY, ZB), (XL, FY, ZB), (XL, FY, 0.6)], "#c8b088", None)
    C.quad(d, [(XR, CY, 0.6), (XR, CY, ZB), (XR, FY, ZB), (XR, FY, 0.6)], "#bea47c", None)
    for X in (XL, XR):
        d.begin(transform=wall_tf(C, X, CY, FY, 1.0, ZB, 900, 500))
        K.damask(d, 0, 0, 900, 500, "#9a7a5a", pitch=50, op=0.22)
        d.end()
    # picture rail / skirting
    for y0, h, col in ((1.45, 0.05, "#7a5236"), (FY + 0.22, -0.22, "#6a4429")):
        d.path(C.poly([(XL, y0, 0.6), (XL, y0, ZB), (XL, y0 + h, ZB), (XL, y0 + h, 0.6)]) + C.poly([(XL, y0, ZB), (XR, y0, ZB), (XR, y0 + h, ZB), (XL, y0 + h, ZB)])
               + C.poly([(XR, y0, ZB), (XR, y0, 0.6), (XR, y0 + h, 0.6), (XR, y0 + h, ZB)]), col, INK, 1.6)
    # pale rectangles where pictures hung for decades (already sold)
    for (xx, yy, w, h) in ((-2.6, 1.1, 0.6, 0.7), (2.2, 1.2, 0.5, 0.5)):
        C.quad(d, [(xx, yy, ZB), (xx + w, yy, ZB), (xx + w, yy - h, ZB), (xx, yy - h, ZB)], "#efe0b8", None, op=0.6)
    L.mark(d, "walls")
    # ---- floor: boards + worn rug
    K.plank_floor(d, C.p(0, FY, ZB)[1], 720, 600, cols=("#8a5a36", "#7e5032", "#946440"), seed=21, k=500 / ZB / 500 * 0.95, bw=240)
    K.rug(d, [C.p(-1.9, FY, 5.2), C.p(1.9, FY, 5.2), C.p(2.3, FY, 1.6), C.p(-2.3, FY, 1.6)], "#4a5a7a", "#c9a070", "#7a3a32", seed=6)
    L.mark(d, "floor")
    # ---- left wall: pair of tall sash windows with lace (light source)
    for z0 in (2.5, 4.3):
        z1 = z0 + 1.2
        fr = [(XL, 1.4, z0 - 0.08), (XL, 1.4, z1 + 0.08), (XL, -0.72, z1 + 0.08), (XL, -0.72, z0 - 0.08)]
        C.quad(d, fr, "#f4ead7", INK, 3)
        gl = [(XL, 1.3, z0), (XL, 1.3, z1), (XL, -0.6, z1), (XL, -0.6, z0)]
        C.quad(d, gl, d.lingrad([(0, "#ffe0a0"), (1, "#fff6dc")]), INK, 2)
        zm = (z0 + z1) / 2
        mull = "M%d %dL%d %d" % (C.p(XL, 1.3, zm) + C.p(XL, -0.6, zm))
        for yy in (0.82, 0.35, -0.12):
            mull += "M%d %dL%d %d" % (C.p(XL, yy, z0) + C.p(XL, yy, z1))
        d.path(mull, "none", "#f4ead7", 5)
        # lace curtains gathered to each side
        C.quad(d, [(XL, 1.3, z0), (XL, 1.3, z0 + 0.35), (XL, -0.6, z0 + 0.2), (XL, -0.6, z0)], "#ffffff", None, op=0.6)
        C.quad(d, [(XL, 1.3, z1 - 0.35), (XL, 1.3, z1), (XL, -0.6, z1), (XL, -0.6, z1 - 0.2)], "#ffffff", None, op=0.6)
        dots(d, [C.p(XL, 1.1 - j * 0.3, z0 + 0.1 + (j % 2) * 0.08) for j in range(6)] + [C.p(XL, 1.1 - j * 0.3, z1 - 0.12 - (j % 2) * 0.08) for j in range(6)], "#e8dcc4", 5, 0.9)
        C.quad(d, [(XL, -0.72, z0 - 0.12), (XL, -0.72, z1 + 0.12), (XL - 0.0, -0.8, z1 + 0.12), (XL, -0.8, z0 - 0.12)], "#f4ead7", INK, 2)
    K.beam(d, [C.p(XL, 1.3, 2.0), C.p(XL, 1.3, 5.1), C.p(1.2, FY, 4.8), C.p(0.6, FY, 2.4)], "#fff0c0", 0.18)
    for zc in (2.85, 4.65):
        pc = C.p(XL * 0.55, FY, zc)
        d.ellipse(pc[0], pc[1], 330 / zc * 3.2, 90 / zc * 3.2, d.radgrad([(0, "#ffd890", 0.3), (0.6, "#ffd890", 0.12), (1, "#ffd890", 0)], 0, 0, 1, bbox=True))
    # ---- back wall: fireplace + mantel mirror + flanking built-in shelves
    fx = 0.2
    mq = C.p(fx - 1.1, -0.15, ZB - 0.05); mq2 = C.p(fx + 1.1, FY, ZB - 0.05)
    x0, y0, x1, y1 = mq[0], mq[1], mq2[0], mq2[1]
    K.cast_wall(d, (x0 + x1) / 2, y1, x1 - x0, y1 - y0, op=0.22, k=0.1)
    d.rect(x0, y0, x1 - x0, y1 - y0, "#e8dcc8", INK, 3)
    K.grain_lines(d, x0 + 4, y0 + 4, x1 - x0 - 8, y1 - y0 - 8, "#b8a888", 5, n=6, op=0.4)
    fb = (x1 - x0) * 0.24
    d.path("M%d %dV%dQ%d %d %d %dV%dZ" % (x0 + fb, y1, y0 + 34, (x0 + x1) / 2, y0 + 20, x1 - fb, y0 + 34, y1), "#2a1810", INK, 3)
    d.path("M%d %dh%dl-10 -10h%dZ" % (x0 + fb + 10, y1, x1 - x0 - 2 * fb - 20, -(x1 - x0 - 2 * fb - 40)), "#4a3a34")
    d.path("M%d %dl20 -18l16 10l18 -14l14 22Z" % ((x0 + x1) / 2 - 30, y1 - 8), "#5e3b26", INK, 2)   # cold logs
    d.rect(x0 - 12, y0 - 10, x1 - x0 + 24, 14, "#f0e6d4", INK, 3)
    d.path("M%d %dH%d" % (x0 - 8, y0 - 8, x1 + 8), "none", K.RIM, 2, 0.8)
    # mirror above (gilt) with reflected window light
    mr0 = C.p(fx - 0.8, 1.15, ZB); mr1 = C.p(fx + 0.8, -0.05, ZB)
    d.rect(mr0[0], mr0[1], mr1[0] - mr0[0], mr1[1] - mr0[1], BRASS, INK, 3, rx=6)
    d.rect(mr0[0] + 8, mr0[1] + 8, mr1[0] - mr0[0] - 16, mr1[1] - mr0[1] - 16, d.lingrad([(0, "#e8e0d0"), (1, "#a89a88")], 0, 0, 1, 1), INK, 1.6)
    d.path("M%d %dl40 -50h20l-40 50Z" % (mr0[0] + 30, mr1[1] - 12), "#ffffff", op=0.4)
    L.mark(d, "fire")
    # mantel dressing (with tags)
    ms = 0.62
    K.mantel_clock(d, (x0 + x1) / 2, y0 - 10, ms * 1.3, "#6a3e28")
    for xx in (x0 + 20, x1 - 20):
        K.vessel(d, xx, y0 - 10, ms, "candle", BRASS)
    K.vessel(d, x0 + 54, y0 - 10, ms, "ginger", CREAM)
    K.bird_figure(d, x1 - 56, y0 - 10, ms * 1.2, "#6f9ab0")
    ptag(d, (x0 + x1) / 2 + 26, y0 - 30, 12, 0.8)
    ptag(d, x0 + 60, y0 - 34, -10, 0.7)
    # built-in shelves either side, half emptied
    rr = random.Random(31)
    for (sx0, sx1) in ((-3.3, -1.3), (1.6, 3.6)):
        p0 = C.p(sx0, 1.4, ZB - 0.02); p1 = C.p(sx1, FY, ZB - 0.02)
        d.rect(p0[0], p0[1], p1[0] - p0[0], p1[1] - p0[1], "#6a4429", INK, 3)
        for k in range(4):
            yy = p0[1] + 10 + k * (p1[1] - p0[1] - 20) / 4
            hh = (p1[1] - p0[1] - 20) / 4
            d.rect(p0[0] + 8, yy, p1[0] - p0[0] - 16, hh - 8, "#3a2418")
            d.rect(p0[0] + 8, yy, p1[0] - p0[0] - 16, 10, SH, op=0.4)
            d.rect(p0[0] + 4, yy + hh - 8, p1[0] - p0[0] - 8, 8, "#7a5236", INK, 1.6)
            if k == 1 and sx0 < 0:
                K.globe_stand(d, p0[0] + 40, yy + hh - 8, 0.6)
                K.vessel(d, p0[0] + 84, yy + hh - 8, 0.62, "ginger", DELFT)
                K.book_row(d, p0[0] + 108, yy + hh - 8, 0.8, rr, maxw=50, lean=True)
            elif k != 3:
                K.book_row(d, p0[0] + 12, yy + hh - 8, 0.8, rr, maxw=(p1[0] - p0[0] - 80) / 0.8)
        ptag(d, p0[0] + 40, p0[1] + 40, -8, 0.7)
    # ---- right wall: doorway into the dim hall, staircase rising beyond it, lit by a far window
    dq = [(XR, 0.9, 3.0), (XR, 0.9, 4.05), (XR, FY, 4.05), (XR, FY, 3.0)]
    C.quad(d, dq, "#3a2618", INK, 3)
    d.begin(clip=d.clip(C.poly(dq)))
    X0, X1 = C.p(XR, 0, 4.05)[0], C.p(XR, 0, 3.0)[0]
    d.rect(X0 - 10, 100, X1 - X0 + 20, 520, d.lingrad([(0, "#7a5638"), (0.5, "#4a3020"), (1, "#2e1e14")], 0, 0, 1, 0))
    # far hall window throwing a slab of light on the hall wall
    d.path("M%d 230h44v150h-44Z" % (X0 + 6), "#ffe2a8", op=0.75)
    d.path("M%d 230v150M%d 300h44" % (X0 + 28, X0 + 6), "none", "#c8a070", 3)
    d.path("M%d 380h44l40 160h-60Z" % (X0 + 6), "#ffd890", op=0.22)
    # staircase: risers climbing from the near jamb toward the back, treads catching the light
    st = [(X1 + 20, 620)]
    x, y = X1 + 20, 596
    for i in range(9):
        st += [(x, y), (x - 20, y)]
        x, y = x - 20, y - 32
    st += [(x, y + 32), (X0 - 20, y + 32), (X0 - 20, 620)]
    d.path(poly(st), "#6a4229", INK, 2.5)
    d.path("".join("M%d %dh-20" % (X1 + 20 - 20 * i, 596 - 32 * i) for i in range(9)), "none", "#d8a870", 3, 0.9)
    # banister: rail parallel to the stair line, balusters, newel post at the bottom
    r0, r1 = (X1 + 4, 500), (X1 - 176, 212)
    d.path("".join("M%d %dV%d" % (X1 - 2 - 20 * i, 590 - 32 * i, 500 - 32 * i) for i in range(8)), "none", "#e8dcc4", 4)
    d.path("M%d %dL%d %d" % (r0 + r1), "none", INK, 11)
    d.path("M%d %dL%d %d" % (r0 + r1), "none", "#7a4a2c", 7)
    d.rect(X1 - 6, 488, 20, 132, "#7a4a2c", INK, 2.5)
    d.circle(X1 + 4, 482, 11, "#8a5a3b", INK, 2.5)
    d.end()
    d.path(C.poly(dq), "none", "#f0e6d4", 10)
    d.path(C.poly(dq), "none", INK, 2.5)
    # ---- furniture with tags: china cabinet (right wall), wingback chair, side table w/ lamp, folding sale table
    cc = C.p(XR - 0.4, FY, 4.6)
    K.cast_floor(d, cc[0], cc[1], 110, 60, op=0.25, rise=0.1)
    cx0, cy1 = cc[0] - 55, cc[1]
    d.rect(cx0, cy1 - 200, 110, 200, "#5e3b26", INK, 3)
    d.rect(cx0 + 8, cy1 - 190, 94, 110, d.lingrad([(0, "#f4ead7"), (1, "#c8b898")]), INK, 2)
    for k in range(2):
        yy = cy1 - 190 + 55 * (k + 1)
        d.path("M%d %dh94" % (cx0 + 8, yy), "none", "#8a6a48", 3)
        K.dress_shelf(d, cx0 + 10, cx0 + 100, yy - 1, 0.45, rr, kinds=["plates", "teapot", "bowl", "ginger", "jug"], books=0, shadow=False)
    d.rect(cx0 + 8, cy1 - 74, 94, 66, "#6a4429", INK, 2)
    d.path("M%d %dh30M%d %dh30" % (cx0 + 16, cy1 - 44, cx0 + 64, cy1 - 44), "none", BRASS, 3)
    d.path(sm([(cx0 - 6, cy1 - 200), (cx0 + 55, cy1 - 222), (cx0 + 116, cy1 - 200)]), "#5e3b26", INK, 3)
    ptag(d, cx0 + 92, cy1 - 186, 16, 0.85)
    # wingback chair left-mid in the window light, with a tag on the arm
    wp = C.p(-2.0, FY, 3.0)
    K.cast_floor(d, wp[0], wp[1], 150, 170, op=0.3, rise=-0.04)
    wingchair(d, wp[0], wp[1], 1.0, "#8a9a6a", flip=-1)
    ptag(d, wp[0] - 64, wp[1] - 96, 6, 1.0)
    # side table + lamp + stacked books
    tp = C.p(-0.9, FY, 3.6)
    K.cast_floor(d, tp[0], tp[1], 70, 120, op=0.26, rise=-0.04)
    d.ellipse(tp[0], tp[1] - 96, 46, 12, "#7a4e32", INK, 2.5)
    d.path("M%d %dv92M%d %dl-20 4M%d %dl20 4" % (tp[0], tp[1] - 90, tp[0], tp[1] - 2, tp[0], tp[1] - 2), "none", INK, 6)
    d.path("M%d %dv92" % (tp[0], tp[1] - 90), "none", "#6a4429", 3)
    K.table_lamp(d, tp[0] - 10, tp[1] - 98, 0.85, "#e8c890", "#b8584a")
    K.book_row(d, tp[0] + 14, tp[1] - 98, 0.5, random.Random(3), maxw=40, lean=False)
    ptag(d, tp[0] + 30, tp[1] - 96, -14, 0.8)
    # folding sale table on the right, crowded with smalls + tags
    st = C.p(1.9, FY, 2.6)
    tx0, tx1, ty = st[0] - 150, st[0] + 150, st[1] - 120
    K.cast_floor(d, st[0], st[1], 300, 140, op=0.25, rise=-0.04)
    d.path(poly([(tx0, ty), (tx1, ty), (tx1 - 20, ty - 26), (tx0 + 20, ty - 26)]), "#f0e6d4", INK, 2.5)
    d.path("M%d %dl-20 120M%d %dl20 120M%d %dl10 120M%d %dl-10 120" % (tx0 + 20, ty, tx1 - 20, ty, tx0 + 30, ty, tx1 - 30, ty), "none", "#8a9096", 5)
    d.rect(tx0, ty, tx1 - tx0, 22, "#e8dcc4", INK, 2.5)
    d.path("M%d %dq20 18 40 0t40 0t40 0t40 0t40 0t40 0t40 0" % (tx0 + 10, ty + 18), "none", "#c9a070", 2)
    K.dress_shelf(d, tx0 + 26, tx1 - 26, ty - 12, 0.7, rr, kinds=["jug", "radio", "bottles", "camera", "teapot", "phone", "jewel", "candles", "bird"], books=0.2)
    for i in range(4):
        ptag(d, tx0 + 50 + i * 64, ty - 8, (-1) ** i * 10, 0.8)
    # ---- foreground: back of a sheet-draped sofa cropped at the bottom-left + hanging fern top-right
    K.cast_floor(d, 200, 720, 380, 120, op=0.3, rise=0.12)
    sheet_drape(d, [(-20, 730, 'c'), (-18, 646), (4, 612), (44, 606), (70, 626), (92, 612), (150, 596), (200, 602),
                    (232, 618), (262, 600), (316, 598), (352, 616), (372, 646), (380, 690), (384, 730, 'c')],
                [[(-20, 730), (-14, 650), (40, 640), (90, 700), (110, 730)], [(250, 730), (270, 650), (330, 630), (384, 660), (384, 730)],
                 [(70, 628), (96, 672), (88, 726)], [(232, 620), (246, 672), (236, 726)], [(150, 600), (160, 640), (150, 700)],
                 [(10, 618), (30, 660), (20, 720)], [(330, 604), (346, 660), (340, 724)]], "#e6ddca")
    d.path("M-10 660q60 -14 110 6M270 656q50 -14 104 6", "none", "#ffffff", 3, 0.5)
    d.path("M150 598q40 -8 80 18M262 602q40 -6 86 14", "none", K.RIM, 3, 0.6)
    ptag(d, 250, 616, 20, 1.2)
    d.path("M1180 0v60", "none", INK, 2)
    K.fg_leaves(d, 1180, 70, 0.7, "#2e3a24", seed=14, flip=1, n=7)
    K.fg_leaves(d, 1180, 70, 0.7, "#2e3a24", seed=15, flip=-1, n=6)
    K.finish(d, 71, vig=0.5, grade=0.12)
    return d


def garment2(d, x, y, s, col, kind=0, pattern=None):
    """Garment on a hanger hanging from the rail at (x, y)."""
    d.path("M%s %sq0 -8 6 -8t4 8M%s %sl-%s %sh%sZ" % (f(x - 4 * s), f(y + 2 * s), f(x), f(y + 2 * s), f(16 * s), f(10 * s), f(32 * s)), "none", INK, 2)
    if kind == 0:     # shirt / blouse
        pts = [(-16, 12), (-30, 18), (-36, 50), (-26, 52), (-22, 36), (-22, 100), (22, 100), (22, 36), (26, 52), (36, 50), (30, 18), (16, 12), (0, 22)]
    elif kind == 1:   # dress
        pts = [(-12, 12), (-20, 20), (-18, 50), (-34, 140), (34, 140), (18, 50), (20, 20), (12, 12), (0, 20)]
    elif kind == 2:   # long coat
        pts = [(-18, 12), (-32, 22), (-38, 130), (-28, 132), (-26, 60), (-24, 150), (24, 150), (26, 60), (28, 132), (38, 130), (32, 22), (18, 12), (0, 28)]
    else:             # cardigan / sweater
        pts = [(-18, 12), (-34, 20), (-40, 80), (-30, 84), (-26, 44), (-26, 96), (26, 96), (26, 44), (30, 84), (40, 80), (34, 20), (18, 12), (0, 18)]
    body = sm(P(x, y, s, [(a, b, 'c') if i in (0, len(pts) - 1) else (a, b) for i, (a, b) in enumerate(pts)]), t=0.5)
    K.shaded(d, body, col, [(poly(P(x, y, s, [(K.SUN * 6, 0), (K.SUN * 50, 0), (K.SUN * 50, 160), (K.SUN * 6, 160)])), shade(col, 0.2))], sw=2.2)
    folds = "M%s %sq%s %s %s %sM%s %sq%s %s %s %s" % (f(x - 8 * s), f(y + 40 * s), f(-4 * s), f(30 * s), f(2 * s), f(56 * s), f(x + 10 * s), f(y + 50 * s), f(4 * s), f(20 * s), f(0), f(44 * s))
    d.path(folds, "none", shade(col, 0.3), 1.6, 0.8)
    if pattern == "dots":
        dots(d, [(x + (i % 3 - 1) * 10 * s, y + (36 + (i // 3) * 18) * s) for i in range(9)], CREAM, 4 * s, 0.9)
    elif pattern == "stripe":
        d.path("".join("M%s %sh%s" % (f(x - 20 * s), f(y + (40 + i * 14) * s), f(40 * s)) for i in range(4)), "none", CREAM, 3 * s, 0.8)
    elif pattern == "buttons":
        dots(d, [(x, y + (30 + i * 16) * s) for i in range(4)], BRASS, 4 * s)


def gondola(d, C, x0, x1, z, FY, shelves, rng, kinds=None, col="#c8c0b0"):
    """Free-standing shelving unit facing the camera at depth z, dressed with varied props."""
    a = C.p(x0, 0.4, z); b = C.p(x1, FY, z)
    sc = 520 / z / 260
    K.cast_floor(d, (a[0] + b[0]) / 2, b[1], b[0] - a[0], 60 * sc * 2, op=0.25, rise=0.08)
    d.rect(a[0], a[1], b[0] - a[0], b[1] - a[1], col, INK, 3)
    d.rect(a[0] + 6, a[1] + 6, b[0] - a[0] - 12, b[1] - a[1] - 12, shade(col, 0.35))
    H = b[1] - a[1]
    for k in range(shelves):
        sy = a[1] + H * (k + 1) / (shelves + 0.4)
        d.rect(a[0] + 6, sy - H / (shelves + 0.4) + 6, b[0] - a[0] - 12, 10, SH, op=0.25)
        if k == 0:
            K.dress_shelf(d, a[0] + 10, b[0] - 10, sy, sc * 1.1, rng, kinds=kinds, max_h=H / (shelves + 0.4) - 8, books=0.0, gap=(4, 12), shadow=False)
        else:
            xx = a[0] + 10
            while xx < b[0] - 60 * sc:
                if rng.random() < 0.5:
                    xx += K.book_row(d, xx, sy, sc * 1.2, rng, maxw=rng.uniform(40, 80), lean=False) + 6
                else:
                    kk = rng.choice(kinds)
                    w = K.WIDTH[kk] * sc * 1.1
                    if xx + w > b[0] - 10:
                        break
                    K.PROP_FNS[kk](d, xx + w / 2, sy, sc * 1.1, rng)
                    xx += w + 8
        d.rect(a[0] + 2, sy, b[0] - a[0] - 4, max(5, 12 * sc), shade(col, 0.1), INK, 2)
        d.path("M%s %sH%s" % (f(a[0] + 4), f(sy + 2), f(b[0] - 4)), "none", K.RIM, 1.6, 0.6)
    d.rect(a[0] - 4, a[1] - 8, b[0] - a[0] + 8, 10, shade(col, 0.15), INK, 2.5)


@scene
def thrift_store():
    K.SUN = 1
    d = KDoc(1280, 720)
    C = Cam(660, 320, 520)
    FY, CY, XL, XR, ZB = -1.6, 1.8, -4.2, 4.0, 8.0
    rr = random.Random(77)
    # ---- shell: drop ceiling with fluorescent panels, pegboard back wall, painted side walls
    C.quad(d, [(XL, CY, 1), (XR, CY, 1), (XR, CY, ZB), (XL, CY, ZB)], "#e8e0d0", None)
    grid = ""
    for k in range(9):
        x = XL + (XR - XL) * k / 8
        grid += "M%d %dL%d %d" % (C.p(x, CY, 1.2) + C.p(x, CY, ZB))
    for z in (1.4, 2.0, 2.8, 4.0, 5.6):
        grid += "M%d %dL%d %d" % (C.p(XL, CY, z) + C.p(XR, CY, z))
    d.path(grid, "none", "#b8b0a0", 2)
    for z in (2.0, 4.0):
        for x in (-2.1, 1.05):
            q = [(x, CY, z), (x + 1.0, CY, z), (x + 1.0, CY, z + 0.8 * z / 2), (x, CY, z + 0.8 * z / 2)]
            C.quad(d, q, "#fffbe8", "#b8b0a0", 2)
    C.quad(d, [(XL, CY, ZB), (XR, CY, ZB), (XR, FY, ZB), (XL, FY, ZB)], "#d9a870", None)
    a = C.p(XL, CY, ZB); b = C.p(XR, FY, ZB)
    K.dot_grid(d, a[0] + 6, a[1] + 6, b[0] - a[0] - 6, b[1] - a[1] - 8, 11, "#a07848", 2.4, 0.7)
    C.quad(d, [(XL, CY, 0.6), (XL, CY, ZB), (XL, FY, ZB), (XL, FY, 0.6)], "#8fb0a8", None)
    C.quad(d, [(XR, CY, 0.6), (XR, CY, ZB), (XR, FY, ZB), (XR, FY, 0.6)], "#e0c070", None)
    # bunting across the back
    bpts = [C.p(XL + i * (XR - XL) / 16, 1.45 - 0.12 * ((i % 2)), ZB - 0.1) for i in range(17)]
    d.path(poly(bpts, False), "none", INK, 1.6)
    flags = {}
    for i in range(16):
        p0, p1 = bpts[i], bpts[i + 1]
        c = [ROSE, MUSTARD, TEAL, "#8fa58a", PLUM][i % 5]
        flags[c] = flags.get(c, "") + poly([p0, p1, ((p0[0] + p1[0]) / 2, max(p0[1], p1[1]) + 16)])
    for c, pth in flags.items():
        d.path(pth, c, INK, 1.4)
    # pegboard hangers: guitar, frying pans, handbags, tennis racket, framed print
    hx = lambda x: C.p(x, 1.0, ZB)
    g = hx(-3.3)
    d.path(sm([(g[0], g[1] - 10), (g[0] + 5, g[1] + 40), (g[0] - 18, g[1] + 70), (g[0] - 10, g[1] + 104), (g[0] + 22, g[1] + 108), (g[0] + 26, g[1] + 72), (g[0] + 8, g[1] + 44), (g[0] + 12, g[1] - 10)]), "#c07a3a", INK, 2.4)
    d.circle(g[0] + 4, g[1] + 78, 7, "#3a2418")
    d.path("M%d %dV%d" % (g[0] + 6, g[1] - 50, g[1] + 100), "none", "#5e3b26", 5)
    K.painting(d, hx(-1.6)[0], hx(-1.6)[1] - 10, 70, 52, "sea", "plain", seed=3)
    K.painting(d, hx(1.2)[0], hx(1.2)[1] - 16, 52, 66, "flower", "gilt", seed=4)
    # ---- left wall: big shop windows w/ decals (light source)
    for z0 in (2.6, 4.6, 6.4):
        q = [(XL, 1.2, z0), (XL, 1.2, z0 + 1.3), (XL, -0.6, z0 + 1.3), (XL, -0.6, z0)]
        C.quad(d, q, "#fde6b0", None)
        cid = d.clip(C.poly(q))
        d.begin(clip=cid)
        a = C.p(XL, 1.2, z0); b = C.p(XL, -0.6, z0 + 1.3)
        d.rect(0, 0, 640, 720, d.lingrad([(0, "#f8c890"), (1, "#fff0c8")]))
        d.path("M%d 400q40 -60 90 -30q30 -70 90 -40q20 -40 70 -10V460H%dZ" % (a[0] - 60, a[0] - 60), "#a8b088", op=0.7)
        d.path("M%d 460V330h60v-24h50v154Z" % (a[0] - 10), "#d8a088", op=0.7)
        d.end()
        zm = z0 + 0.65
        d.path("M%d %dL%d %dM%d %dL%d %d" % (C.p(XL, 1.2, zm) + C.p(XL, -0.6, zm) + C.p(XL, 0.35, z0) + C.p(XL, 0.35, z0 + 1.3)), "none", "#f4ead7", 6)
        d.path(C.poly(q), "none", "#f4ead7", 10)
        d.path(C.poly(q), "none", INK, 2.5)
        st = C.p(XL, 0.9, z0 + 0.5)
        d.path("M%d %dl4 10h11l-9 7l3 11l-9 -7l-9 7l3 -11l-9 -7h11Z" % (st[0], st[1] - 14), "#f4ead7", op=0.8)
    K.beam(d, [C.p(XL, 1.2, 2.6), C.p(XL, 1.2, 7.7), C.p(0.5, FY, 6.6), C.p(-0.3, FY, 2.6)], "#fff0c0", 0.15)
    # ---- floor: speckled linoleum tiles
    C.quad(d, [(XL, FY, 0.6), (XR, FY, 0.6), (XR, FY, ZB), (XL, FY, ZB)], "#d8cdb4", None)
    tl = ""
    T = 0.7
    z = 0.6; row = 0
    while z < ZB:
        x = XL; col = row
        while x < XR:
            if col % 3 == 0:
                tl += C.poly([(x, FY, z), (x + T, FY, z), (x + T, FY, z + T), (x, FY, z + T)])
            x += T; col += 1
        z += T; row += 1
    d.path(tl, "#b8c0a8")
    lines = ""
    for k in range(13):
        x = XL + k * T
        lines += "M%d %dL%d %d" % (C.p(x, FY, 0.6) + C.p(x, FY, ZB))
    z = 0.6
    while z < ZB:
        lines += "M%d %dL%d %d" % (C.p(XL, FY, z) + C.p(XR, FY, z)); z += T
    d.path(lines, "none", "#a89c84", 1.4, 0.8)
    dots(d, [(rr.uniform(0, 1280), rr.uniform(470, 720)) for _ in range(50)], "#8a7a64", 2.4, 0.5)
    C.quad(d, [(XL, FY, 0.6), (XR, FY, 0.6), (XR, FY, ZB), (XL, FY, ZB)], d.lingrad([(0, SH, 0.2), (0.5, SH, 0), (1, "#fff0d0", 0.15)]), None)
    d.path(C.poly([(XL + 0.2, FY, 2.0), (XL + 0.2, FY, 7.0), (-0.6, FY, 6.6), (-1.0, FY, 2.2)]), "#ffd890", op=0.2)
    # ---- right wall shelving run (affine-mapped) full of smalls
    d.begin(transform=wall_tf(C, XR, 1.2, FY, 3.6, ZB - 0.1, 600, 300))
    d.rect(0, 0, 600, 300, "#6a4a3a", INK, 4)
    rr2 = random.Random(5)
    for k in range(2):
        sy = 140 + k * 148
        d.rect(6, sy - 134, 588, 134, "#4a3428")
        d.rect(6, sy - 134, 588, 20, SH, op=0.4)
        if k == 0:
            K.dress_shelf(d, 10, 590, sy, 1.4, rr2, kinds=["gramophone", "lamp", "birdcage", "radio", "globe", "hatbox", "plant"], books=0.2, gap=(6, 16), shadow=False)
        else:
            K.dress_shelf(d, 10, 590, sy, 1.4, rr2, kinds=["crock", "jug", "teapot", "urn", "plates", "cake", "ginger"], books=0.3, gap=(6, 16), shadow=False)
        d.rect(0, sy, 600, 12, "#8a6a4a", INK, 2)
    d.end()
    # ---- gondolas
    gondola(d, C, -2.6, -0.7, 5.0, FY, 2, random.Random(11), kinds=["jug", "teapot", "plates", "bowl", "vase", "crock", "decanter", "bottles", "gourd"], col="#c8d0c8")
    gondola(d, C, 0.9, 2.8, 4.4, FY, 2, random.Random(12), kinds=["radio", "boxradio", "phone", "camera", "lamp", "clock", "truck", "globe", "typewriter", "hatbox"], col="#d8c8b0")
    # ---- rolling clothes rack, midground left
    rk0 = C.p(-3.4, 0.2, 3.0); rk1 = C.p(-1.2, 0.2, 3.0); rb = C.p(-3.4, FY, 3.0)
    K.cast_floor(d, (rk0[0] + rk1[0]) / 2, rb[1], rk1[0] - rk0[0], 120, op=0.25, rise=-0.04)
    gs = rk1[0] - rk0[0]
    gar = [(ROSE, 2, None), ("#6f8fb0", 0, "stripe"), (MUSTARD, 3, "buttons"), ("#8a5a8a", 1, "dots"), (TEAL, 0, None), ("#c08a5a", 2, "buttons"), ("#a8b890", 3, None)]
    for i, (c, kd, pt) in enumerate(gar):
        garment2(d, rk0[0] + 30 + i * (gs - 60) / (len(gar) - 1), rk0[1] + 4, 1.0, c, kd, pt)
    d.path("M%d %dH%d" % (rk0[0] - 10, rk0[1], rk1[0] + 10), "none", INK, 8)
    d.path("M%d %dH%d" % (rk0[0] - 10, rk0[1], rk1[0] + 10), "none", "#c8ccd0", 4)
    for xx in (rk0[0] - 6, rk1[0] + 6):
        d.path("M%d %dV%d" % (xx, rk0[1], rb[1] - 10), "none", INK, 7)
        d.path("M%d %dV%d" % (xx, rk0[1], rb[1] - 10), "none", "#c8ccd0", 3)
        d.circle(xx, rb[1] - 6, 7, "#3a3a3a", INK, 2)
    # ---- dig bin (front right): cardboard gaylord full of jumble
    bp = C.p(2.6, FY, 2.3)
    bx, by = bp
    K.cast_floor(d, bx, by, 300, 160, op=0.28, rise=-0.05)
    d.path(poly([(bx - 160, by - 150), (bx + 150, by - 150), (bx + 166, by), (bx - 170, by)]), "#c49a64", INK, 3)
    d.path(poly([(bx - 160, by - 150), (bx - 120, by - 182), (bx + 120, by - 182), (bx + 150, by - 150)]), "#7a5a3a", INK, 3)
    jr = random.Random(8)
    for i in range(10):
        jx = bx + jr.uniform(-120, 110); jy = by - 160 + jr.uniform(-20, 8)
        c = jr.choice([ROSE, TEAL, MUSTARD, CREAM, "#8fa58a", PLUM, "#6f8fb0"])
        d.ellipse(jx, jy, jr.uniform(14, 26), jr.uniform(8, 14), c, INK, 2, rot=jr.uniform(-30, 30))
    K.teapot(d, bx - 40, by - 168, 0.7, ROSE)
    K.tin_truck(d, bx + 60, by - 166, 0.7, TEAL)
    d.circle(bx - 100, by - 178, 14, "#c8a060", INK, 2)                 # teddy head
    d.circle(bx - 112, by - 190, 6, "#c8a060", INK, 2)
    d.circle(bx - 88, by - 190, 6, "#c8a060", INK, 2)
    dots(d, [(bx - 104, by - 180), (bx - 96, by - 180)], INK, 3)
    K.board(d, bx - 166, by - 140, 330, 26, "#b48a58", seed=3, vertical=False, bevel=False, stroke=None)
    d.path("M%d %dL%d %d" % (bx - 160, by - 120, bx + 156, by - 120), "none", "#8a6a44", 2)
    d.path(poly([(bx - 40, by - 110), (bx + 40, by - 110), (bx + 40, by - 70), (bx - 40, by - 70)]), "#f4ead7", INK, 2)
    d.path("M%d %dl12 -16l12 16l12 -16l12 16" % (bx - 30, by - 82), "none", ROSE, 3)   # hand-drawn sign, no words
    # ---- foreground: shopping basket handle + basket edge cropped bottom-left
    d.path("M-20 640q140 -140 300 -20", "none", INK, 18)
    d.path("M-20 640q140 -140 300 -20", "none", "#c84a3a", 11)
    d.path(poly([(-30, 650), (310, 640), (290, 730), (-30, 730)]), "#c84a3a", INK, 4)
    d.path("".join("M%d 660v70" % x for x in range(10, 300, 26)), "none", "#9e3a32", 8)
    d.path("M-30 652L308 642", "none", "#e8806a", 4)
    K.finish(d, 81, vig=0.45, grade=0.12)
    return d


def coat_stand(d, x, y, s=1.0, coat="#8fa58a"):
    K.cast_floor(d, x, y, 70 * s, 140 * s, op=0.25, rise=0.08)
    d.path(poly(P(x, y, s, [(-36, 0), (36, 0), (24, -14), (-24, -14)])), "#5e3b26", INK, 3)
    d.path("M%s %sV%s" % (f(x), f(y - 14 * s), f(y - 430 * s)), "none", INK, 13 * s)
    d.path("M%s %sV%s" % (f(x), f(y - 14 * s), f(y - 430 * s)), "none", "#6a4229", 8 * s)
    d.path("M%s %sV%s" % (f(x - K.SUN * 2 * s), f(y - 20 * s), f(y - 426 * s)), "none", K.RIM, 2, 0.6)
    d.path("M%s %sc-30 0 -40 20 -40 34M%s %sc30 0 40 20 40 34" % (f(x), f(y - 410 * s), f(x), f(y - 410 * s)), "none", INK, 5)
    d.circle(x, y - 436 * s, 9 * s, BRASS, INK, 2)
    # Rosalind's cardigan, a scarf and a straw hat on the hooks
    cg = sm(P(x, y, s, [(-26, -406), (-48, -380), (-56, -250), (-40, -230), (-34, -300), (-30, -200), (24, -198), (30, -300), (36, -232), (52, -250), (48, -380), (26, -406), (0, -396)]))
    K.shaded(d, cg, coat, [(poly(P(x, y, s, [(K.SUN * 0, -420), (K.SUN * 60, -420), (K.SUN * 60, -180), (K.SUN * 0, -180)])), shade(coat, 0.2))], sw=2.6)
    dots(d, [(x + 4 * s, y - (380 - i * 40) * s) for i in range(5)], BRASS, 6 * s)
    d.path("M%s %sq-4 60 2 110M%s %sq4 60 -2 110" % (f(x - 14 * s), f(y - 380 * s), f(x + 18 * s), f(y - 370 * s)), "none", shade(coat, 0.3), 2)
    d.path(sm(P(x, y, s, [(-10, -404), (-20, -330), (-14, -260), (-4, -262), (-2, -330), (4, -400)])), "#c46a5a", INK, 2)
    d.path("M%s %sh10M%s %sh10" % (f(x - 18 * s), f(y - 300 * s), f(x - 16 * s), f(y - 290 * s)), "none", CREAM, 2)
    d.ellipse(x - 8 * s, y - 440 * s, 56 * s, 12 * s, "#e0c078", INK, 2.4)
    d.path(sm(P(x, y, s, [(-32, -444), (-26, -470), (10, -472), (16, -444)])), "#e8cc88", INK, 2.4)
    d.path("M%s %sq20 6 46 0" % (f(x - 30 * s), f(y - 448 * s)), "none", "#7a3a32", 5 * s)


@scene
def booth():
    K.SUN = -1
    d = KDoc(1280, 720)
    # ---- far plane: the mall beyond our booth (ceiling, skylight glow, neighbour booths, soft & warm)
    d.rect(0, 0, 1280, 720, d.lingrad([(0, "#e8c896"), (1, "#c89a6a")]))
    d.path("M0 0H1280V30H0Z", "#b88a5a")
    K.glow(d, 1100, 0, 520, "#fff0c0", 0.7)
    # ---- side partitions in perspective (Rosalind's wallpaper on the left, neighbour's panelling on the right)
    LP = [(0, -10), (240, 40), (240, 570), (0, 700)]
    RP = [(1280, -10), (1040, 40), (1040, 570), (1280, 700)]
    d.path(poly(LP), "#93a888")
    d.begin(clip=d.clip(poly(LP)))
    d.begin(transform="matrix(1 0.2 0 1 0 0)")
    K.damask(d, 0, -60, 240, 760, "#e8f0dc", pitch=40, op=0.35)
    d.end()
    d.path("".join("M%d 0V720" % x for x in range(20, 240, 30)), "none", "#7a9070", 5, 0.4)
    d.path(poly([(0, 520), (240, 470), (240, 570), (0, 700)]), "#6a4a30")
    d.path(poly(LP), d.lingrad([(0, SH, 0.45), (1, SH, 0.1)], 0, 0, 1, 0))
    d.end()
    d.path(poly(LP), "none", INK, 4)
    d.path(poly(RP), "#c89a72")
    d.begin(clip=d.clip(poly(RP)))
    d.path("".join("M%d 0V720" % x for x in range(1050, 1280, 26)), "none", "#a87a52", 6, 0.6)
    d.path(poly(RP), d.lingrad([(0, SH, 0.05), (1, SH, 0.35)], 0, 0, 1, 0))
    d.end()
    d.path(poly(RP), "none", INK, 4)
    # ---- back wall + pegboard (the hanging area)
    d.rect(240, 40, 800, 530, "#e6d2ac", INK, 4)
    K.board(d, 256, 50, 768, 504, "#d8bc90", seed=3, bevel=False, stroke=INK)
    K.dot_grid(d, 274, 70, 740, 470, 22, "#8a6a48", 4.5, 0.55)
    d.rect(256, 50, 768, 504, d.lingrad([(0, SH, 0.0), (0.7, SH, 0.05), (1, SH, 0.25)]))
    # wooden posts framing the booth
    for x in (240, 1024):
        K.board(d, x - 14, 40, 30, 532, "#7a4c30", seed=x, vertical=True)
    # peg hooks (README: x 360/480/620/760/900 at y~116)
    hk = "".join("M%d 116h14c6 0 8 10 2 12" % x for x in (360, 480, 620, 760, 900))
    d.path(hk, "none", INK, 5)
    d.path(hk, "none", "#d8d4c8", 2.5)
    # postcards & snapshots tucked along the pegboard border (outside the slots)
    for (x, y, a, c, k) in ((268, 66, -8, "#f4ead7", 0), (998, 70, 6, "#e8c8b0", 1), (264, 470, 5, "#f4ead7", 2), (992, 452, -6, "#dce8e0", 0)):
        d.begin(transform="rotate(%d %d %d)" % (a, x, y))
        d.rect(x - 16, y, 34, 26, c, INK, 1.6)
        if k == 0:
            d.path("M%d %dl10 -10l8 6l10 -8v12h-28Z" % (x - 13, y + 22), "#8fa58a")
        elif k == 1:
            d.circle(x, y + 12, 7, "#c46a5a")
        else:
            d.path("M%d %dq8 -10 16 0" % (x - 8, y + 16), "none", DELFT, 2)
        d.end()
    # ---- shelves (top surfaces y 262 / 418, x 286..994) — kept clear for items
    for y in (262, 418):
        d.rect(300, y + 18, 708, 12, SH, op=0.22)
        for bxx in (330, 640, 950):
            d.path("M%d %dh18v6l-14 30h-4Z" % (bxx, y + 18), BRASS, INK, 2.2)
        K.board(d, 286, y, 708, 18, "#9a6a46", seed=y)
        d.path("M288 %dH992" % (y + 1.5), "none", K.RIM, 2.5, 0.7)
    # ---- header beam with the painted magpie sign + bunting + string lights
    K.board(d, 220, 6, 840, 42, "#5e3b26", seed=5)
    d.rect(520, 2, 240, 50, "#2f4a4e", INK, 3, rx=8)
    d.rect(528, 9, 224, 36, "none", BRASS, 2, rx=6)
    magpie(d, 640, 28, 0.55, NIGHT, PAPER)
    d.path("M560 28q20 -10 30 0t30 0M690 28q20 -10 30 0t30 0", "none", BRASS, 2)
    bc = [ROSE, MUSTARD, TEAL, "#8fa58a", PLUM]
    flags = {}
    for i in range(20):
        x = 262 + i * 38
        yy = 50 + 14 * (1 - ((x - 640) / 400.0) ** 2)
        flags[bc[i % 5]] = flags.get(bc[i % 5], "") + "M%d %dl22 0l-11 22Z" % (x - 11, yy)
    d.path("M250 50Q640 78 1030 50", "none", INK, 1.6)
    for c, p_ in flags.items():
        d.path(p_, c, INK, 1.6)
    s_ = "M240 64"
    bulbs = []
    for i in range(11):
        s_ += "Q%d 92 %d 64" % (276 + i * 73, 313 + i * 73)
        bulbs.append((276 + i * 73, 80))
    d.path(s_, "none", INK, 1.8)
    for (x, y) in bulbs:
        K.glow(d, x, y, 22, "#ffe6a0", 0.55)
    dots(d, bulbs, INK, 12)
    dots(d, bulbs, "#fff2c0", 8)
    # ---- skylight light raking across from the upper right
    K.beam(d, [(1040, 0), (1240, 0), (700, 720), (380, 720)], "#fff0c0", 0.13)
    # ---- left partition: Rosalind's corner (oval portrait, sconce, pressed-flower frame, little shelf)
    d.begin(transform="matrix(1 0.21 0 1 0 0)")
    d.ellipse(110, 250, 40, 52, BRASS, INK, 3)
    d.ellipse(110, 250, 31, 43, "#4a5a48", INK, 1.6)
    d.path("M84 290q26 -40 52 0Z", "#6b4a6e")
    d.ellipse(110, 244, 12, 15, "#e8c0a0")
    d.path("M96 246q0 -22 14 -24q16 0 16 24q-4 -10 -16 -12q-10 2 -14 12Z", "#dedad3")
    d.rect(60, 330, 70, 84, "#f0e6d0", INK, 2.5)
    d.rect(66, 336, 58, 72, "none", "#8a6a48", 1.6)
    d.path("M95 400V350M95 370l-12 -10M95 380l12 -12", "none", "#5a7a4a", 2)
    dots(d, [(83, 358), (107, 366), (95, 346)], ROSE, 7)
    d.path("M150 120v24", "none", INK, 3)
    d.path("M134 144h32l-6 30h-20Z", "#f4ead7", INK, 2.5)
    K.glow(d, 150, 160, 70, GLOW, 0.5)
    d.end()
    # ---- floor + rug
    K.plank_floor(d, 570, 720, 640, cols=("#9e6c48", "#a8764e", "#8e5e3e"), seed=24, k=0.75, bw=110)
    K.rug(d, [(250, 650), (1030, 650), (1110, 720), (170, 720)], "#7a3a32", MUSTARD, NAVY, seed=4)
    # ---- display table (top surface y 600, front edge 618) — top kept clear
    K.cast_floor(d, 640, 700, 900, 60, op=0.3, rise=0.12)
    d.path(poly([(196, 586), (1084, 586), (1110, 618), (170, 618)]), "#b07c52", INK, 3)
    K.grain_lines(d, 210, 589, 860, 26, "#8a5a3b", 9, n=3, op=0.35)
    d.path("M200 589H1080", "none", K.RIM, 2.5, 0.8)
    d.rect(170, 618, 940, 82, "#8a5a3b", INK, 3)
    K.grain_lines(d, 174, 622, 932, 74, "#6a4229", 10, n=6, op=0.3)
    for x in (360, 920):
        d.rect(x - 70, 634, 140, 48, "#7a4c30", INK, 2.5)
        d.path("M%d %dh136" % (x - 68, 637), "none", K.RIM, 1.6, 0.5)
        d.path("M%d 656q14 8 28 0" % (x - 14), "none", INK, 5)
        d.path("M%d 656q14 8 28 0" % (x - 14), "none", BRASS, 3)
    # lace runner hanging over the front edge, with a scalloped hem
    d.path("M540 618H740V676" + "".join("q-10 12 -20 0" for _ in range(10)) + "Z", "#f4f0e4", INK, 2.5)
    dots(d, [(550 + i * 20, 664) for i in range(10)], "#c8bca0", 5)
    d.path("M548 630h184", "none", "#c8bca0", 2, 0.8)
    d.rect(170, 618, 940, 82, d.lingrad([(0, SH, 0.0), (1, SH, 0.35)]))
    # ---- right side: coat stand with Rosalind's cardigan + umbrella, side table with tea + guest book
    coat_stand(d, 1180, 690, 1.0, "#8fa58a")
    d.path("M1238 690l-6 -150c0 -14 18 -14 18 0l-4 150Z", ROSE, INK, 2.5)
    d.path("M1239 540c0 -12 -14 -12 -14 -2", "none", INK, 3)
    # hanging birdcage (empty) in the upper right corner, outside every slot
    d.path("M1100 50V96", "none", INK, 2)
    K.birdcage(d, 1100, 200, 0.95)
    # ---- left: big fern in a pot + basket of rolled maps
    K.cast_floor(d, 100, 680, 90, 60, op=0.25, rise=0.1)
    K.lathe(d, 100, 680, 1.6, [(18, 0), (20, 3), (24, 34), (27, 36), (27, 42)], "#b86a3a", gloss=False)
    fr = ""
    for a in range(-70, 80, 14):
        x2 = 100 + 110 * math.sin(math.radians(a)); y2 = 610 - 110 * math.cos(math.radians(a)) + abs(a) * 0.6
        fr += "M100 612Q%s %s %s %s" % (f(100 + 40 * math.sin(math.radians(a))), f(540), f(x2), f(y2))
    d.path(fr, "none", INK, 9)
    d.path(fr, "none", "#6f8a5c", 5.5)
    d.path(fr, "none", "#9ab88a", 1.5, 0.7)
    # ---- foreground: soft out-of-focus fern fronds bottom-left corner
    K.fg_leaves(d, -20, 760, 0.9, "#2a3420", seed=5, flip=1, n=6)
    K.finish(d, 13, vig=0.45, grade=0.1)
    return d


def tool_on_board(d, kind, x, y, s=1.0):
    """Tool hanging on the pegboard with its painted outline (shadow board) offset behind it."""
    shapes = {
        "hammer": ["M-4 0h8v74h-8Z", "M-20 -8h38v13h-14l-4 6h-20Z"],
        "saw": ["M0 0L96 10L96 28L0 38Z", "M-26 2h28v34h-28Z"],
        "wrench": ["M-4 0h8v66h-8Z", "M-11 -10a11 11 0 1 0 22 0l-6 -2v8h-10v-8Z"],
        "chisel": ["M-5 0h10v30h-10Z", "M-3 30h6v34l-3 6l-3 -6Z"],
        "square": ["M0 0h10v80h50v10h-60Z"],
        "pliers": ["M-3 0l-8 50l5 2l7 -40l7 40l5 -2l-8 -50Z", "M-4 -2a5 5 0 1 0 8 0l-2 -18h-4Z"],
        "brace": ["M0 0v20h30v30h-30v20", "M-6 -6h12v8h-12Z"],
    }
    cols = {"hammer": ["#8a5a3b", "#8c9294"], "saw": ["#c8ccd0", "#8a5a3b"], "wrench": ["#9aa0a2", "#9aa0a2"],
            "chisel": ["#c46a5a", "#c8ccd0"], "square": ["#c8ccd0"], "pliers": ["#c46a5a", "#9aa0a2"], "brace": ["#5a5a5a", "#8a5a3b"]}
    tf = "translate(%s %s) scale(%s)" % (f(x), f(y), f(s))
    d.begin(transform="translate(%s %s) scale(%s)" % (f(x + 5), f(y + 4), f(s)))
    for sp in shapes[kind]:
        d.path(sp, "none", "#7a5034", 5, 0.5)
    d.end()
    d.begin(transform=tf)
    for sp, c in zip(shapes[kind], cols[kind]):
        if kind == "brace" and sp.startswith("M0 0v"):
            d.path(sp, "none", INK, 7)
            d.path(sp, "none", c, 4)
        else:
            d.path(sp, c, INK, 2.2 / s)
    d.end()


@scene
def workshop():
    K.SUN = 1
    d = KDoc(1280, 720)
    # ---- back wall: board-and-batten in warm wood, darker toward the corners
    d.rect(0, 0, 1280, 520, "#a8805a")
    K.grain_lines(d, 0, 0, 1280, 520, "#7a5638", 2, n=30, op=0.3, vertical=True)
    d.path("".join("M%d 0V520" % x for x in range(40, 1280, 64)), "none", "#7a5638", 6, 0.6)
    d.path("".join("M%d 0V520" % (x + 4) for x in range(40, 1280, 64)), "none", K.RIM, 1.5, 0.35)
    # steel-framed factory window (light source, upper left)
    wx, wy, ww, wh = 70, 60, 300, 210
    d.rect(wx - 12, wy - 12, ww + 24, wh + 24, "#4a4a48", INK, 3)
    d.rect(wx, wy, ww, wh, d.lingrad([(0, "#f6b880"), (0.6, "#fcd8a0"), (1, "#fde8c0")]))
    d.path("M%d %dq60 -40 120 -16q50 -40 110 -6V%dH%dZ" % (wx, wy + 150, wy + wh, wx), "#c8a07a", op=0.8)
    d.path("M%d %dh60v-50h40v50h30v-30h50v%dh-180Z" % (wx + 60, wy + 190, 20), "#b08068", op=0.8)
    K.glow(d, wx + 220, wy + 90, 120, "#fff6d8", 0.9)
    grid = "".join("M%d %dV%d" % (wx + i * ww / 5, wy, wy + wh) for i in range(1, 5)) + "".join("M%d %dH%d" % (wx, wy + j * wh / 4, wx + ww) for j in range(1, 4))
    d.path(grid, "none", "#4a4a48", 6)
    d.path(poly([(wx + 3 * ww / 5, wy + wh / 4), (wx + 4 * ww / 5, wy + wh / 4), (wx + 4 * ww / 5, wy + wh / 2), (wx + 3 * ww / 5, wy + wh / 2)]), "#e8d0a0", op=0.7)   # one pane propped open
    d.rect(wx, wy, ww, wh, "none", INK, 3)
    d.rect(wx - 18, wy + wh + 10, ww + 36, 14, "#6a4a30", INK, 2.5)
    for i, (k, c) in enumerate((("bottle", BOTTLE), ("jug", CREAM), ("bottle", AMBER))):
        K.vessel(d, wx + 40 + i * 50, wy + wh + 10, 0.7, k, c)
    K.plant(d, wx + 250, wy + wh + 10, 0.8, "#b86a3a", SAGE, 3, True)
    # ---- pegboard with tools on painted outlines
    px0, py0, px1, py1 = 440, 70, 900, 330
    d.rect(px0, py0, px1 - px0, py1 - py0, "#c89a68", INK, 3)
    K.dot_grid(d, px0 + 10, py0 + 10, px1 - px0 - 16, py1 - py0 - 16, 16, "#8a6440", 3, 0.6)
    L.mark(d, "peg")
    tools = [("saw", 470, 96, 1.0), ("hammer", 640, 106, 1.0), ("hammer", 690, 112, 0.8), ("wrench", 740, 110, 1.0),
             ("wrench", 770, 112, 0.8), ("pliers", 815, 118, 1.0), ("chisel", 852, 100, 0.9), ("chisel", 876, 100, 0.8),
             ("square", 470, 190, 1.0), ("brace", 560, 200, 1.1), ("chisel", 640, 216, 1.0), ("chisel", 664, 216, 0.9), ("chisel", 688, 216, 0.8)]
    for k, x, y, sc in tools:
        tool_on_board(d, k, x, y, sc)
    # coiled extension cord + tape measure on hooks
    d.ellipse(790, 250, 34, 30, "none", INK, 9)
    d.ellipse(790, 250, 34, 30, "none", "#e0a03a", 5)
    d.ellipse(790, 250, 24, 20, "none", "#e0a03a", 4)
    d.rect(848, 228, 34, 34, "#e8c040", INK, 2.5, rx=6)
    d.circle(865, 245, 8, "#4a4a48")
    # ---- shelf of jars, cans, brushes on the right
    sx0, sy = 950, 236
    K.wall_shelf(d, sx0, sy, 300, "#7a5034", seed=4)
    rr = random.Random(6)
    xx = sx0 + 18
    for i, c in enumerate((MUSTARD, ROSE, TEAL, "#8fa58a", AMBER)):
        if i % 2:
            K.cast_wall(d, xx + 14, sy, 30, 40, op=0.18)
            d.rect(xx, sy - 40, 30, 40, c, INK, 2)
            d.rect(xx, sy - 30, 30, 14, CREAM, INK, 1.5)
            d.ellipse(xx + 15, sy - 40, 15, 4, "#b9bcbc", INK, 1.5)
            d.path("M%d %dq4 10 -2 18" % (xx + 8, sy - 40), "none", c, 4, 0.8)   # paint drip
            xx += 40
        else:
            K.cast_wall(d, xx + 15, sy, 30, 36, op=0.18)
            d.rect(xx, sy - 34, 30, 34, "#d8ece6", INK, 2, rx=4)
            d.rect(xx + 2, sy - 18, 26, 16, c, op=0.9)
            d.rect(xx - 1, sy - 40, 32, 8, BRASS, INK, 2, rx=2)
            d.path("M%d %dv18" % (xx + 7, sy - 30), "none", "#ffffff", 2, 0.6)
            xx += 40
    K.vessel(d, xx + 22, sy, 0.9, "crock", "#c9a878")
    d.path("M%d %dl-6 -40M%d %dl2 -46M%d %dl10 -40" % (xx + 16, sy - 40, xx + 22, sy - 40, xx + 28, sy - 40), "none", "#8a5a3b", 4)
    d.path("M%d %dl-3 -10h8l2 10ZM%d %dl0 -12h8l0 12Z" % (xx + 8, sy - 80, xx + 20, sy - 86), "#e8d8b0", INK, 1.5)
    K.wall_shelf(d, sx0 + 20, 356, 280, "#7a5034", seed=8)
    K.box_radio(d, sx0 + 80, 356, 0.9, "#b8584a")
    K.book_row(d, sx0 + 140, 356, 0.9, rr, maxw=80, lean=True)
    K.vessel(d, sx0 + 266, 356, 0.8, "gourd", CELADON)
    # ---- floor
    K.plank_floor(d, 520, 720, 560, cols=("#8a6a4a", "#7e5e40", "#94704e"), seed=33, k=0.6, bw=120)
    # wood shavings + sawdust under the bench
    rs = random.Random(3)
    sh = "".join("M%d %dq6 -8 12 0q-6 6 -12 0" % (rs.uniform(260, 960), rs.uniform(640, 712)) for _ in range(28))
    d.path(sh, "none", "#e8c890", 3, 0.9)
    d.path(poly([(250, 700), (980, 700), (940, 650), (300, 650)]), "#d8b080", op=0.25)
    # ---- workbench (top surface y 460; x 300..880 kept clear)
    K.cast_floor(d, 620, 706, 760, 120, op=0.3, rise=0.06)
    d.path(poly([(236, 460), (1004, 460), (980, 436), (258, 436)]), "#c8945e", INK, 3)
    K.grain_lines(d, 262, 438, 716, 20, "#8a5a3b", 12, n=3, op=0.45)
    dots(d, [(420, 448), (560, 452), (810, 446)], "#5e3b26", 6, 0.35)     # old stain rings / knots
    d.path("M600 446a18 5 0 1 0 36 0a18 5 0 1 0 -36 0", "none", "#6a4229", 2, 0.4)
    d.path("M240 461H1000", "none", K.RIM, 3, 0.8)
    K.board(d, 232, 460, 776, 34, "#a87444", seed=13)
    for lx in (262, 948):
        K.board(d, lx, 494, 36, 210, "#8a5a3b", seed=lx, vertical=True)
    K.board(d, 296, 600, 652, 20, "#8a5a3b", seed=17)
    L.mark(d, "bench")
    # lower shelf under the bench: crates, paint cans
    K.box3(d, 330, 548, 130, 52, 10, "#c49a64", seed=21)
    d.path("M340 566h110M340 584h110", "none", "#8a6a44", 2)
    d.rect(500, 558, 40, 42, "#4f8a4b", INK, 2)
    d.rect(500, 568, 40, 14, CREAM, INK, 1.5)
    d.rect(548, 566, 34, 34, "#c46a5a", INK, 2)
    K.suitcase(d, 760, 600, 0.9, TAN)
    # bench vise bolted to the right end of the top: base plate, body, jaws with brass-lined faces,
    # the sliding jaw hanging over the front edge with its T-bar screw handle
    d.rect(900, 428, 96, 10, "#3a4652", INK, 2.5, rx=3)
    d.path("M912 430V398q0 -8 8 -8h52q8 0 8 8V430Z", "#4a5a6a", INK, 3)
    d.path("M916 404h60", "none", "#7a8a9a", 3, 0.8)
    d.rect(908, 382, 34, 12, "#5a6a7a", INK, 2.5)
    d.rect(950, 382, 34, 12, "#5a6a7a", INK, 2.5)
    d.path("M942 386h8", "none", "#c9a24a", 4)
    d.path("M922 436h52v30q0 8 -8 8h-36q-8 0 -8 -8Z", "#5a6a7a", INK, 3)
    d.path("M928 442v26", "none", "#8a9aaa", 2.5, 0.8)
    d.path("M948 474v20", "none", INK, 8)
    d.path("M948 474v20", "none", "#c8ccd0", 4)
    d.path("M914 494h68", "none", INK, 8)
    d.path("M914 494h68", "none", "#c8ccd0", 4)
    dots(d, [(912, 494), (984, 494)], INK, 13)
    dots(d, [(912, 494), (984, 494)], "#9aa0a6", 8)
    d.path("M902 438l-4 18M994 438l4 18", "none", INK, 4)
    # articulated work lamp clamped at the back-left corner of the bench (lit, aimed at the work area)
    d.path("M248 424h28v12h-28Z", "#2a4a4c", INK, 2.5)
    d.path("M256 436v20h12v-20", "#2a4a4c", INK, 2.5)
    arm = "M262 424L270 372L332 318L384 340"
    d.path(arm, "none", INK, 9)
    d.path(arm, "none", "#2f6f73", 5)
    d.path("M266 400L300 346", "none", "#c8ccd0", 1.6, 0.8)          # tension spring
    dots(d, [(270, 372), (332, 318), (384, 340)], INK, 13)
    dots(d, [(270, 372), (332, 318), (384, 340)], BRASS, 8)
    d.begin(transform="rotate(38 384 340)")
    d.path("M372 332q12 -20 34 -4l18 34q-28 18 -64 0Z", "#2f6f73", INK, 3)
    d.path("M378 332q10 -12 24 -2", "none", "#6fa8a8", 3, 0.8)
    d.ellipse(392, 362, 32, 8, "#fff4c8", INK, 2.5)
    d.end()
    K.glow(d, 380, 384, 130, "#ffe6a8", 0.55)
    K.beam(d, [(372, 352), (412, 384), (640, 460), (360, 460)], "#fff0c0", 0.3)
    # ---- half-restored shop stool, right: round seat, three splayed legs, one leg sanded back to bare wood
    K.cast_floor(d, 1150, 700, 130, 110, op=0.28, rise=0.12)
    for (x0, x1, col) in ((1100, 1084, "#6a3e28"), (1200, 1216, "#6a3e28"), (1150, 1152, "#d8b07a")):
        d.path("M%d 572L%d 704" % (x0, x1), "none", INK, 13)
        d.path("M%d 572L%d 704" % (x0, x1), "none", col, 8)
    d.path("M1092 650q58 16 116 0", "none", INK, 8)
    d.path("M1092 650q58 16 116 0", "none", "#8a5a3b", 4)
    d.ellipse(1150, 574, 72, 16, "#5e3b26", INK, 3)
    d.path("M1078 566v8a72 16 0 0 0 144 0v-8", "#5e3b26", INK, 3)
    d.ellipse(1150, 564, 72, 16, "#8a5a3b", INK, 3)
    d.path("M1150 548a72 16 0 0 1 72 16a72 16 0 0 1 -72 16Z", "#c8945e", op=0.9)   # stripped half of the seat
    d.path("M1150 549V579", "none", "#e8d8b0", 2)
    d.path("M1100 560q30 -8 40 -2", "none", K.RIM, 2, 0.7)
    d.path("M1188 704l30 -6l10 6Z", "#c8945e", INK, 2)                                # sandpaper on the floor
    # ---- foreground: sawhorse + plank cropped bottom-left, clamp hanging at right edge
    d.path("M-20 640L380 600L384 626L-20 668Z", "#5a3a22", INK, 4)
    d.path("M-20 650L380 610", "none", "#7a5232", 4, 0.8)
    d.path("M60 664L20 740M80 662L130 740M300 630L260 740M320 628L370 740", "none", INK, 22)
    d.path("M60 664L20 740M80 662L130 740M300 630L260 740M320 628L370 740", "none", "#4a2e1c", 16)
    d.path("M1250 -10V120h-30v40h60", "none", INK, 14)
    d.path("M1250 -10V120h-30v40h60", "none", "#4a4a48", 9)
    K.finish(d, 21, vig=0.5, grade=0.12)
    return d


@scene
def mall_interior():
    K.SUN = 1
    d = KDoc(1280, 720)
    vpx, vpy = 640, 300
    rr = random.Random(19)
    # ---- ceiling with beams + skylight
    d.rect(0, 0, 1280, 200, "#e8d0a4")
    d.path(poly([(0, 0), (1280, 0), (820, 170), (460, 170)]), "#d8b98a")
    s = "".join("M%d 0L%s 170" % (i, f(vpx + (i - vpx) * 0.28)) for i in range(0, 1281, 80))
    d.path(s, "none", "#b8946a", 3, 0.6)
    for t in (0.0, 0.35, 0.62):
        y = 170 * t
        xl = 460 * t; xr = 1280 - 460 * t
        d.path("M%d %dH%d" % (xl, y + 6, xr), "none", "#8a6a48", 14 - 8 * t)
    d.path(poly([(520, 0), (760, 0), (700, 150), (580, 150)]), "#fff4d0", INK, 3)
    d.path("M600 0L620 150M680 0L660 150M560 50h160M570 100h140", "none", "#c8a878", 4)
    K.glow(d, 640, 80, 260, "#fff6d8", 0.6)
    # ---- far back wall with an arched window
    d.rect(440, 170, 400, 190, "#d9b48a", INK, 3)
    K.damask(d, 440, 170, 400, 190, "#f0d8b0", pitch=30, op=0.35)
    d.path("M580 320V230a60 60 0 0 1 120 0V320Z", "#f4ead7", INK, 4)
    d.path("M590 316V232a50 50 0 0 1 100 0V316Z", d.lingrad([(0, "#ffd890"), (1, "#fff2d0")]))
    d.path("M640 316V182M590 260H690M615 316V200M665 316V200", "none", "#f4ead7", 4)
    d.path("M590 316V232a50 50 0 0 1 100 0V316Z", "none", INK, 2)
    K.glow(d, 640, 270, 280, "#ffe4a0", 0.55)
    # ---- floor + aisle runner
    K.plank_floor(d, 360, 720, vpx, cols=("#a8754d", "#9a6a44", "#b07e54"), seed=4, k=0.2, bw=230)
    K.rug(d, [(600, 362), (680, 362), (930, 720), (350, 720)], "#9a3e36", MUSTARD, NAVY, seed=8)
    # ---- side booths receding (perspective panels) with varied goods on their shelves
    def side_booths(sign):
        segs = [(0.0, 0.42), (0.42, 0.68), (0.68, 0.84), (0.84, 0.93)]
        cols = ["#9fb193", "#d9a58a", "#c9b07a", "#a7b8b0"] if sign < 0 else ["#d9a58a", "#a9a4c0", "#9fb193", "#d8c098"]
        for i, (t0, t1) in enumerate(segs):
            ex = 0 if sign < 0 else 1280
            bx = 440 if sign < 0 else 840
            xa = ex + (bx - ex) * t0; xb = ex + (bx - ex) * t1
            topa = 40 + 130 * t0; topb = 40 + 130 * t1
            fla = 640 - 280 * t0; flb = 640 - 280 * t1
            pts = [(xa, topa), (xb, topb), (xb, flb), (xa, fla)]
            d.path(poly(pts), cols[i % 4])
            d.begin(clip=d.clip(poly(pts)))
            ss = "".join("M%s %sL%s %s" % (f(xa + (xb - xa) * q / 14), f(topa + (topb - topa) * q / 14), f(xa + (xb - xa) * q / 14), f(fla + (flb - fla) * q / 14)) for q in range(1, 14, 2))
            d.path(ss, "none", "#ffffff", 4, 0.18)
            d.path(poly(pts), d.lingrad([(0, SH, 0.4), (1, SH, 0.0)], 0, 0, 1, 0) if sign < 0 else d.lingrad([(0, SH, 0.0), (1, SH, 0.3)], 0, 0, 1, 0))
            d.end()
            d.path(poly(pts), "none", INK, 3)
            for k in (0.36, 0.66):
                ya = topa + (fla - topa) * k
                yb = topb + (flb - topb) * k
                n = max(1, int(abs(xb - xa) / 170)) if i < 2 else 0
                # cheap filler stock packed between the hero props: spines, jars, tins and boxes,
                # batched one path per colour so the aisle reads crammed without blowing the size budget
                if i < 3:
                    fill = {}
                    xx = xa + 6 * -sign * 0 + 4
                    while (xx < xb - 6) if xb > xa else (xx > xb + 6):
                        tt = (xx - xa) / (xb - xa)
                        yy = ya + (yb - ya) * tt
                        sc = (1 - (t0 + (t1 - t0) * tt)) * 1.05 + 0.15
                        w = max(4, round(rr.uniform(10, 20) * sc))
                        h = max(8, round(rr.uniform(26, 52) * sc))
                        xx, yy = round(xx), round(yy)
                        c = rr.choice(["#7a3a32", "#2f4058", "#3f5a45", "#c49a3a", "#efe2c4", "#9fc0c8", "#c46a5a"])
                        kind = rr.random()
                        if kind < 0.55:
                            sh_ = "M%s %sh%sv%sh%sZ" % (f(xx), f(yy), f(w), f(-h), f(-w))
                        elif kind < 0.8:
                            sh_ = "M%s %sv%sq0 %s %s %sv%sZ" % (f(xx), f(yy), f(-h * 0.6), f(-h * 0.3), f(w * 1.4), f(-h * 0.3), f(h * 0.9))
                        else:
                            sh_ = "M%s %sh%sv%sh%sZ" % (f(xx), f(yy), f(w * 2.2), f(-h * 0.5), f(-w * 2.2))
                        fill.setdefault(c, []).append(sh_)
                        xx += (w * (2.4 if kind >= 0.8 else 1.5) + rr.uniform(0, 4) * sc) * (1 if xb > xa else -1)
                    for c, parts in fill.items():
                        d.path("".join(parts), c, INK, 1.4)
                for j in range(n):
                    tt = (j + 0.5) / n
                    xx = xa + (xb - xa) * tt
                    yy = ya + (yb - ya) * tt
                    sc = (1 - (t0 + (t1 - t0) * tt)) * 1.05 + 0.15
                    kk = rr.choice(list(K.PROP_FNS.keys()))
                    if K.HEIGHT[kk] * sc > (fla - topa) * 0.28:
                        kk = rr.choice(["bowl", "jewel", "camera", "truck", "phone", "boxradio"])
                    K.PROP_FNS[kk](d, xx, yy, sc, rr)
                d.path(poly([(xa, ya), (xb, yb), (xb, yb + 9 * (1 - t1) + 2), (xa, ya + 12 * (1 - t0) + 2)]), WOOD, INK, 2)
                d.path("M%s %sL%s %s" % (f(xa), f(ya + 1), f(xb), f(yb + 1)), "none", K.RIM, 2, 0.6)
            d.path(poly([(xa - 6, topa - 8), (xa + 6, topa - 8), (xa + 6, fla), (xa - 6, fla)]), WOOD_D, INK, 2.5)
            d.path("M%s %sV%s" % (f(xa + 4 * -sign), f(topa), f(fla)), "none", K.RIM, 2, 0.5)
            # hanging enamel booth-number plates (blank)
            d.rect(xa + (xb - xa) * 0.4 - 16 * (1 - t0), topa - 2, 34 * (1 - t0 * 0.7), 20 * (1 - t0 * 0.7), BRASS, INK, 2, rx=3)
            # floor shadow of the booth front (sun from the skylight / left)
            d.path(poly([(xa, fla), (xb, flb), (xb + sign * -30 * (1 - t1), flb + 6), (xa + sign * -40 * (1 - t0), fla + 8)]), SH, op=0.18)
    side_booths(-1)
    side_booths(1)
    # far booths beside the window
    for (x0, x1, seed) in ((450, 560, 5), (720, 830, 6)):
        d.rect(x0, 200, x1 - x0, 160, PAPER_D, INK, 3)
        K.dot_grid(d, x0 + 6, 208, x1 - x0 - 8, 144, 14, "#a68a66", 2.6, 0.5)
        r2 = random.Random(seed)
        for y in (262, 316):
            xx = x0 + 6
            while xx < x1 - 30:
                xx += K.book_row(d, xx, y, 0.6, r2, maxw=r2.uniform(30, 60), lean=False) + r2.uniform(6, 16)
            d.rect(x0, y, x1 - x0, 6, WOOD, INK, 1.6)
        d.rect(x0 - 6, 188, x1 - x0 + 12, 14, WOOD, INK, 3)
    # ---- light: skylight shaft + dust
    K.beam(d, [(560, 0), (720, 0), (930, 720), (360, 720)], "#fff0c0", 0.16)
    dust(d, 4, (420, 60, 880, 520), 26, "#fff4d0", 0.7)
    # pendant lamps
    for (x, y, sc) in ((300, 120, 1.0), (980, 120, 1.0), (520, 175, 0.6), (760, 175, 0.6)):
        pendant(d, x, y, 120 * sc, BRASS, 160 * sc)
    # ---- midground/foreground furniture: dresser w/ lamp + bits (left), wingback with tag (right)
    K.cast_floor(d, 150, 662, 220, 160, op=0.28, rise=-0.05)
    top = K.dresser(d, 40, 662, 210, 150, "#8a5a3b", seed=7, drawers=3)
    K.table_lamp(d, 86, 512, 1.4, "#e9c48a", CELADON, lit=True)
    K.vessel(d, 160, 512, 1.0, "ginger", CREAM)
    K.mantel_clock(d, 218, 512, 0.6, "#6a3e28")
    ptag(d, 230, 520, 12, 1.0)
    K.cast_floor(d, 1150, 690, 180, 140, op=0.28, rise=-0.05)
    wingchair(d, 1150, 690, 1.25, "#6b4a6e", flip=1)
    ptag(d, 1218, 580, -10, 1.2)
    # ---- foreground: out-of-focus palm fronds bottom-right and a hanging fern top-left
    K.fg_leaves(d, 1300, 780, 1.1, "#24301e", seed=21, flip=-1, n=7)
    d.path("M70 0v70", "none", INK, 2)
    K.fg_leaves(d, 70, 80, 0.6, "#2e3a24", seed=22, flip=1, n=6)
    K.fg_leaves(d, 70, 80, 0.6, "#2e3a24", seed=23, flip=-1, n=5)
    K.finish(d, 12, vig=0.45, grade=0.12)
    return d


GLYPHS = {   # single-stroke hand-lettering (baseline y=0, cap height 26), width
    "L": ("M3 -26C2 -16 3 -8 2 0C7 1 12 -1 17 0", 19),
    "a": ("M13 -12C10 -15 3 -14 2 -7C1 -1 8 1 12 -5M13 -13C12 -8 12 -3 15 0", 17),
    "r": ("M3 -13C3 -8 3 -4 3 0M3 -7C5 -12 9 -14 12 -13", 13),
    "k": ("M3 -27C3 -18 3 -8 3 0M12 -14C9 -11 6 -8 3 -6M6 -8C8 -5 11 -2 14 0", 15),
    "s": ("M11 -12C9 -14 4 -14 3 -11C2 -7 11 -7 11 -3C11 1 4 1 2 -2", 14),
    "p": ("M3 -13C3 -5 3 3 3 9M3 -9C6 -14 13 -14 13 -7C13 0 6 1 3 -3", 16),
    "u": ("M3 -13C2 -6 3 0 8 0C12 0 13 -5 13 -13M13 -8C13 -4 13 -2 15 0", 17),
    "F": ("M3 -26C3 -17 3 -8 3 0M3 -26C8 -27 13 -26 17 -26M3 -14C7 -14 10 -14 13 -14", 18),
    "l": ("M4 -27C4 -18 3 -7 5 -2C6 0 8 0 9 -1", 11),
    " ": ("", 10),
}


def lettering(d, text, x, y, size=1.0, col=INK, sw=3.2):
    """Draw text as hand-lettered stroke paths (no <text> elements)."""
    pth = ""
    cx = 0
    for ch in text:
        g, w = GLYPHS[ch]
        if g:
            # translate the glyph by cx using relative re-anchoring
            import re as _re
            nums = _re.split(r"([MC])", g)
            out = ""
            for tok in nums:
                if tok in ("M", "C"):
                    out += tok
                elif tok.strip():
                    vals = [float(v) for v in tok.split()]
                    out += " ".join("%d" % (vals[i] + cx) if i % 2 == 0 else "%d" % vals[i] for i in range(len(vals)))
            pth += out
        cx += w
    tf = "translate(%s %s) scale(%s) skewX(-8)" % (f(x), f(y), f(size))
    d.begin(transform=tf)
    d.path(pth, "none", col, sw / size)
    d.end()
    return cx * size


def map_trees(d, centres, rng, n=(5, 12), spread=40):
    """Clustered forests: crowns merge into one inked mass (outline dots under fill dots), mixed with conifers."""
    crowns = []
    firs = []
    for (cx, cy) in centres:
        for _ in range(rng.randint(*n)):
            p = (cx + rng.gauss(0, spread * 0.55), cy + rng.gauss(0, spread * 0.3))
            (firs if rng.random() < 0.25 else crowns).append(p)
    crowns.sort(key=lambda p: p[1])
    dots(d, [(x, y + 9) for x, y in crowns], "#5e3b26", 3)
    dots(d, crowns, INK, 24)
    dots(d, crowns, "#7f9a72", 19)
    dots(d, [(x + 3, y + 4) for x, y in crowns], "#6a8460", 10)
    dots(d, [(x - 4, y - 4) for x, y in crowns], "#a8bf98", 6)
    fp = "".join("M%d %dl8 -24l8 24Z" % (x - 8, y + 6) for x, y in sorted(firs, key=lambda p: p[1]))
    d.path(fp, "#5f7a58", INK, 1.8)
    d.path("".join("M%d %dl4 -12" % (x - 2, y + 2) for x, y in firs), "none", "#8aa880", 2)


@scene
def town_map():
    d = KDoc(1280, 720)
    rng = random.Random(5)
    d.rect(0, 0, 1280, 720, "#4a2e1e")
    pts = []
    for x in range(20, 1261, 40):
        pts.append((x, 18 + rng.uniform(-5, 5)))
    for y in range(20, 701, 40):
        pts.append((1262 + rng.uniform(-5, 5), y))
    for x in range(1260, 19, -40):
        pts.append((x, 702 + rng.uniform(-5, 5)))
    for y in range(700, 19, -40):
        pts.append((18 + rng.uniform(-5, 5), y))
    parch = poly(pts)
    d.path(parch, "#efe0bf", INK, 4)
    d.begin(clip=d.clip(parch))
    d.rect(0, 0, 1280, 720, d.radgrad([(0.45, "#f8ecd2", 0.0), (1, "#b88a58", 0.6)], 640, 380, 760))
    d.path(sm([(860, 80), (960, 60), (1000, 120), (940, 160), (870, 140)]), "#c8a070", op=0.15)        # old stains
    d.path(sm([(120, 600), (200, 580), (230, 640), (160, 670), (110, 640)]), "#c8a070", op=0.12)
    # ---- land tints: meadows, fields
    d.path(sm([(40, 160), (420, 150), (520, 240), (460, 330), (240, 360), (40, 330)]), "#dfe2bf", op=0.75)
    d.path(sm([(700, 380), (1000, 400), (1240, 460), (1240, 680), (880, 690), (720, 560)]), "#e6dcb0", op=0.6)
    fields = [[(60, 520), (170, 500), (190, 580), (70, 600)], [(170, 500), (270, 490), (290, 560), (190, 580)],
              [(70, 600), (190, 580), (210, 660), (80, 670)], [(190, 580), (290, 560), (310, 640), (210, 660)],
              [(1100, 300), (1220, 290), (1230, 360), (1110, 370)]]
    fc = ["#d8d49a", "#e8c890", "#c8d4a0", "#e0d0a0", "#d8d49a"]
    for q, c in zip(fields, fc):
        d.path(poly(q), c, "#a08a60", 1.6)
        a, b, cc, e = q
        fur = "".join("M%d %dL%d %d" % (a[0] + (e[0] - a[0]) * t, a[1] + (e[1] - a[1]) * t, b[0] + (cc[0] - b[0]) * t, b[1] + (cc[1] - b[1]) * t) for t in (0.2, 0.4, 0.6, 0.8))
        d.path(fur, "none", "#a08a60", 1.2, 0.7)
    # ---- background hills / ridge (varied shapes, hatched shadow sides)
    ridge = [(20, 128), (80, 92), (130, 110), (190, 70), (260, 104), (330, 84), (400, 112), (440, 96), (600, 100), (650, 78), (720, 106),
             (790, 64), (860, 100), (930, 82), (1000, 110), (1060, 74), (1130, 104), (1200, 88), (1270, 120)]
    d.path(sm(ridge, False) + "L1270 150L20 150Z", "#d8c49a", INK, 2.2)
    hatch = ""
    for (x, y) in ridge[1:-1]:
        for k in range(4):
            hatch += "M%d %dl%d %d" % (x + 4 + k * 6, y + 6 + k * 5, 6, 14 - k * 2)
    d.path(hatch, "none", INK, 1.3, 0.55)
    # ---- waterfall: cliff, falls, foam, mist
    d.path("M488 40C490 60 492 80 494 100", "none", INK, 22)
    d.path("M488 40C490 60 492 80 494 100", "none", "#8fb8c0", 16)
    d.path(sm([(420, 142, 'c'), (430, 116), (452, 104), (470, 110), (482, 98), (510, 96), (524, 106), (548, 100), (566, 114), (580, 142, 'c')]), "#a89a88", INK, 2.5)
    d.path("M440 130l14 -10l10 8M528 120l14 -8l12 12M452 112l6 6M556 126l8 -4", "none", INK, 1.4, 0.6)
    d.path("M434 140q20 -10 40 -4M520 138q24 -10 50 0", "none", "#c8bca8", 3)
    # ---- river
    riv = "M496 136C506 190 470 240 520 300C566 352 560 420 640 452C740 492 820 470 900 540C980 610 1100 604 1290 640"
    d.path(riv, "none", INK, 44)
    d.path(riv, "none", "#8fb8c0", 38)
    d.path(riv, "none", "#b8d6d8", 12, 0.7)
    d.path("M530 330q10 8 4 20M700 470q20 6 34 2M960 580q16 8 34 8M1150 622q20 4 36 2", "none", "#ffffff", 2, 0.8)
    d.path(poly([(480, 98), (510, 98), (514, 140), (476, 140)]), "#b8dce4", INK, 2.2)
    d.path("M484 102v36M492 100v40M500 100v40M508 102v36", "none", "#ffffff", 2.4, 0.9)
    foam = [(462 + i * 6 + rng.uniform(-3, 3), 142 + rng.uniform(-5, 4)) for i in range(12)]
    dots(d, foam, INK, 16)
    dots(d, foam, "#ffffff", 12)
    dots(d, [(455 + rng.uniform(0, 80), 124 + rng.uniform(-14, 6)) for _ in range(14)], "#ffffff", 3, 0.85)
    # little sailboat
    d.path("M806 492h26l-4 6h-18Z", "#8a5a3b", INK, 1.6)
    d.path("M818 490v-22l12 20Z", CREAM, INK, 1.6)
    # ---- roads (cream with dashed centre), crossing the river on stone bridges
    roads = ["M0 380C200 372 420 362 640 352C860 342 1080 330 1280 318",
             "M300 468C400 432 520 392 640 352", "M330 168C380 240 520 300 640 352",
             "M930 238C820 270 720 320 640 352", "M1060 520C960 470 760 380 640 352", "M300 468C240 560 160 640 80 720"]
    for rd in roads:
        d.path(rd, "none", INK, 14)
    for rd in roads:
        d.path(rd, "none", "#f8efdc", 9)
    for rd in roads:
        d.path(rd, "none", "#c9a878", 1.5, 0.8, extra=' stroke-dasharray="8 8"')
    for (bx, by, ang) in ((548, 392, -22), (490, 262, 34), (566, 366, -5)):
        d.begin(transform="rotate(%d %d %d)" % (ang, bx, by))
        d.rect(bx - 30, by - 9, 60, 18, "#c8b8a0", INK, 2.5)
        d.path("M%d %dh56M%d %dh56" % (bx - 28, by - 9, bx - 28, by + 9), "none", "#8a7a68", 3)
        d.path("M%d %dq10 -8 20 0q10 -8 20 0q10 -8 20 0" % (bx - 30, by + 9), "none", INK, 1.6)
        dots(d, [(bx - 30, by - 9), (bx + 30, by - 9), (bx - 30, by + 9), (bx + 30, by + 9)], INK, 5)
        d.end()
    # ---- forests (clustered crowns), avoiding the town, pins and roads
    centres = [(120, 230), (210, 270), (90, 440), (420, 200), (760, 220), (840, 180), (1080, 210), (1180, 240), (1180, 420),
               (880, 640), (1000, 690), (420, 560), (520, 640), (660, 600), (60, 340), (760, 140)]
    map_trees(d, centres, random.Random(3), (7, 14), 40)
    # ---- town around the mall: houses with varied roofs + church
    rr = random.Random(9)
    houses = []
    for _ in range(60):
        x = rr.uniform(470, 860); y = rr.uniform(250, 440)
        if (595 < x < 690 and 290 < y < 380) or abs(y - (352 + (640 - x) * 0.05)) < 18:
            continue
        if y > 400 and x < 640:
            continue
        houses.append((x, y))
    houses.sort(key=lambda p: p[1])
    walls = {}; roofs = {}
    for (x, y) in houses[:34]:
        c = rr.choice([ROSE, CREAM, "#d9b25a", "#a8b890", "#c8a888"])
        rc = rr.choice([WOOD_D, "#7a3a2a", "#4a5a6a"])
        walls[c] = walls.get(c, "") + "M%d %dh18v-11h-18Z" % (x - 9, y)
        roofs[rc] = roofs.get(rc, "") + "M%d %dl11 -10l11 10Z" % (x - 11, y - 11)
    for c, p_ in walls.items():
        d.path(p_, c, INK, 1.5)
    for c, p_ in roofs.items():
        d.path(p_, c, INK, 1.5)
    d.path("M760 300h18v-24h-18ZM760 276l9 -22l9 22Z", "#efe0bf", INK, 1.6)
    d.path("M769 254v-8M765 250h8", "none", INK, 1.5)
    # ---- the five locations
    d.rect(600, 300, 80, 50, "#b86450", INK, 3)
    d.rect(596, 292, 88, 10, PAPER_D, INK, 2.5)
    for i in range(3):
        d.path("M%d 330v-12a8 8 0 0 1 16 0v12Z" % (610 + i * 22), "#ffd890", INK, 1.6)
    d.path("M598 340h84", "none", TEAL, 5)
    d.rect(266, 430, 70, 38, "#d9b25a", INK, 3)
    d.path("M262 440h78l-6 -14h-66Z", ROSE, INK, 2.5)
    d.rect(292, 446, 16, 22, "#5e3b26", INK, 2)
    d.rect(900, 190, 60, 48, "#6b4a6e", INK, 3)
    d.path("M894 192L930 168L966 192Z", "#3e2840", INK, 2.5)
    d.rect(918, 212, 24, 26, "#ffd890", INK, 2)
    d.rect(290, 128, 84, 42, PAPER_D, INK, 3)
    d.path("M282 130L312 100L342 130M326 130L352 106L382 130Z", "#8a5a3b", INK, 2.5)
    for i in range(3):
        d.rect(300 + i * 24, 140, 12, 14, "#ffd890", INK, 1.6)
    for k in range(2):
        d.rect(1010, 486 + k * 26, 110, 20, "#c8b8a0", INK, 2.5)
        for i in range(5):
            d.rect(1016 + i * 21, 490 + k * 26, 16, 14, [ROSE, TEAL][(i + k) % 2], INK, 1.4)
    # ---- compass rose (16 points, brass ring)
    cx, cy = 1160, 140
    d.circle(cx, cy, 54, "#f4e8cc", INK, 2)
    d.circle(cx, cy, 46, "none", BRASS, 3)
    tk = "".join("M%s %sL%s %s" % (f(cx + math.cos(math.radians(a)) * 46), f(cy + math.sin(math.radians(a)) * 46), f(cx + math.cos(math.radians(a)) * 52), f(cy + math.sin(math.radians(a)) * 52)) for a in range(0, 360, 15))
    d.path(tk, "none", INK, 1.4)
    for a in range(45, 360, 90):
        ra = math.radians(a)
        d.path(poly([(cx + math.cos(ra) * 34, cy + math.sin(ra) * 34), (cx + math.cos(ra + 1.3) * 7, cy + math.sin(ra + 1.3) * 7), (cx + math.cos(ra - 1.3) * 7, cy + math.sin(ra - 1.3) * 7)]), "#d8c49a", INK, 1.6)
    for a in range(0, 360, 90):
        ra = math.radians(a)
        tip = (cx + math.cos(ra) * 58, cy + math.sin(ra) * 58)
        d.path(poly([tip, (cx + math.cos(ra + 1.4) * 10, cy + math.sin(ra + 1.4) * 10), (cx, cy)]), ROSE if a == 270 else "#efe0bf", INK, 2)
        d.path(poly([tip, (cx + math.cos(ra - 1.4) * 10, cy + math.sin(ra - 1.4) * 10), (cx, cy)]), shade(ROSE, 0.3) if a == 270 else "#c8b490", INK, 2)
    d.circle(cx, cy, 6, BRASS, INK, 2)
    # ---- scale bar (bottom right)
    d.path("M1040 668h160", "none", INK, 6)
    d.path("M1040 668h40M1120 668h40", "none", "#efe0bf", 3)
    d.path("M1040 660v16M1200 660v16M1120 662v12", "none", INK, 2)
    # ---- title cartouche: ribbon banner with hand-lettered name (round 5: moved to the top-centre-right,
    # over the hills, so it no longer collides with the estate pin)
    d.begin(transform="translate(650 0)")
    d.path("M44 56l30 -4l-4 22l4 22l-30 -4l14 -18Z", "#c8a878", INK, 2.5)
    d.path("M376 56l-30 -4l4 22l-4 22l30 -4l-14 -18Z", "#c8a878", INK, 2.5)
    d.path("M70 40C160 30 260 30 350 40L350 92C260 82 160 82 70 92Z", "#efe0c4", INK, 3)
    d.path("M78 46C160 37 260 37 342 46M78 86C160 77 260 77 342 86", "none", BRASS, 2)
    tw = sum(GLYPHS[c][1] for c in "Larkspur Falls")
    sz = 240 / tw
    lettering(d, "Larkspur Falls", 210 - tw * sz / 2, 74, sz, INK, 3.4)
    dots(d, [(92, 66), (328, 66)], ROSE, 6)
    d.end()
    # ---- decorative border: double rule + corner fleurons
    d.path("M38 38H1242V682H38Z", "none", INK, 2)
    d.path("M46 46H1234V674H46Z", "none", "#8a6a48", 1.4)
    for (x, y, sx, sy) in ((38, 38, 1, 1), (1242, 38, -1, 1), (38, 682, 1, -1), (1242, 682, -1, -1)):
        d.path("M%d %dq%d 0 %d %dq0 %d %d %dM%d %dq%d %d %d %d" % (x, y + sy * 30, sx * 30, sx * 30, -sy * 30, -sy * 0, -sx * 0, 0, x + sx * 8, y + sy * 8, sx * 14, sy * 2, sx * 18, sy * 14), "none", INK, 2)
        d.circle(x + sx * 12, y + sy * 12, 5, ROSE, INK, 1.6)
    # ---- pins
    for k, (x, y) in TOWN_PINS.items():
        pin(d, x, y - 40, {"mall": ROSE, "thrift": "#d9b25a", "antique": PLUM, "estate": SAGE, "storage": TEAL}[k])
    K.paper_grain(d, 41, op=0.1)
    d.end()
    d.path(parch, "none", INK, 4)
    d.rect(0, 0, 1280, 720, d.radgrad([(0.6, "#24120a", 0), (1, "#24120a", 0.4)], 640, 360, 780))
    return d


# =====================================================================================
# Exterior: reuse the round-2 composition (critic liked it) but dress the shop windows with the
# new varied prop library and add a cropped foreground planter for depth.
_EXT = {"night": False}


def _window_clutter(d, x0, x1, y, s=1.0, seed=1, kinds=None):
    K.SUN = -1
    n = getattr(d, "_clut", 0) + 1
    d._clut = n
    if _EXT["night"] and n <= 2:
        return      # the night overlay redraws the window goods on top; skip the hidden day copy
    K.dress_shelf(d, x0, x1, y, s * 1.05, random.Random(seed), kinds=["lamp", "radio", "jug", "clock", "globe", "teapot", "decanter", "birdcage", "hatbox", "vase", "phone"],
                  books=0.15, gap=(4, 10), shadow=False)


P.clutter = _window_clutter
_old_exterior = SCENES["mall_exterior"]


def mall_exterior(night=False):
    _EXT["night"] = night
    d = _old_exterior(night)
    K.SUN = -1
    # cropped half-barrel planter with blooms, bottom-right foreground
    d.path("M1060 730l14 -96h220v96Z", "#6a4229", INK, 4)
    d.path("M1066 660h230M1070 700h230", "none", "#4a2e1e", 6)
    d.path("M1064 664h230", "none", K.RIM, 2, 0.6)
    rr = random.Random(4)
    blooms = [(1080 + rr.uniform(0, 210), 620 + rr.uniform(-40, 10)) for _ in range(16)]
    d.path("".join("M%d 640Q%d %d %d %d" % (x, x + rr.uniform(-20, 20), y + 20, x, y) for x, y in blooms), "none", "#4f6a3e", 4)
    lv = "".join("M%d %dq14 -12 26 0q-14 10 -26 0Z" % (x - 12, y + 26) for x, y in blooms[::2])
    d.path(lv, "#5f7a56", INK, 1.6)
    cols = [ROSE, "#e9b44c", CREAM, "#d98aa0"]
    for i, c in enumerate(cols):
        pts = blooms[i::4]
        dots(d, pts, INK, 22)
        dots(d, pts, c, 18)
        dots(d, pts, "#f6d880" if c != "#e9b44c" else "#b86a3a", 6)
    if night:
        # night shade hugging the planter's own silhouette (one group so overlaps stay even)
        d.begin(op=0.55)
        d.path("M1060 730l14 -96h220v96Z", "#141c30")
        d.path(lv, "#141c30")
        dots(d, blooms, "#141c30", 22)
        d.end()
    K.paper_grain(d, 93, op=0.06)
    return d


SCENES["mall_exterior"] = mall_exterior
