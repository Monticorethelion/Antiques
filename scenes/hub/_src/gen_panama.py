"""The man in the Panama hat (P8): the city dealer who turns up for the finale's unit 31C auction.
Built on the shared portrait kit (art/characters/_src) and P5's rival clothing helpers, both imported
read-only, so he matches the rope-line bidders exactly.

Run: python3 scenes/hub/_src/gen_panama.py
Out: scenes/hub/art/panama_<expr>.svg (600x900, same framing as the cast busts).
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "art", "characters", "_src"))
sys.path.insert(0, os.path.join(ROOT, "scenes", "venues", "auction", "_src"))

from svglib import smooth, poly, INK  # noqa: E402
import face as F  # noqa: E402
import gen as G  # noqa: E402
import gen_rivals as R  # noqa: E402

OUT = os.path.normpath(os.path.join(HERE, "..", "art"))
EXPRS = ["neutral", "smile", "worried", "annoyed", "surprised", "thinking"]


def hair_back(d, C):
    g = ("#d8d2c8", "#aaa398", "#8a8379")
    d.shaded(smooth([(200, 290), (224, 282), (222, 336), (212, 372), (196, 380), (186, 350), (188, 310)]),
             g[1], [(smooth([(184, 340), (216, 340), (208, 384), (184, 384)]), g[2])], sw=3.2)


def hat(d, C):
    s = ("#ecdcae", "#d4bf88", "#b8a26a", "#fbf0cc")
    band = ("#2d2a2e", "#1c1a1d")
    crown = smooth([(214, 282, 'c'), (210, 236), (224, 196), (262, 170), (310, 160), (360, 166), (398, 190),
                    (414, 230), (416, 280, 'c'), (360, 272), (300, 270), (250, 276)])
    d.shaded(crown, s[0], [
        (smooth([(196, 220), (250, 196), (262, 296), (196, 296)]), s[1]),
        (smooth([(300, 168), (356, 168), (394, 194), (404, 226), (370, 206), (330, 186)]), s[3]),
    ], rim=("#fff0c8", 0.55, -6, 4, 8))
    # the pinch of a fedora-style crown
    d.line("M312 168C304 200 306 228 316 258", 2.6, op=0.45)
    d.line("M262 186C276 200 284 214 288 232", 2.0, op=0.35)
    d.line("M366 184C352 200 346 214 344 232", 2.0, op=0.35)
    # straw weave
    for y in range(196, 262, 12):
        d.line("M226 %dC280 %d 350 %d 404 %d" % (y, y - 6, y - 6, y), 1.4, col=s[2], op=0.45)
    # black band with a little feather
    bd = smooth([(214, 256, 'c'), (300, 246), (416, 254, 'c'), (416, 282, 'c'), (300, 274), (214, 284, 'c')])
    d.shaded(bd, band[0], [("M214 272L416 268L416 284L214 284Z", band[1], 0.7)], sw=3)
    d.path(smooth([(380, 258), (404, 232), (414, 236), (394, 264)]), "#2f6f73", INK, 2.2)
    d.line("M384 258L408 236", 1.4, col="#9cc7c0", op=0.8)
    brim = smooth([(160, 292, 'c'), (220, 270), (300, 264), (380, 266), (448, 276), (486, 292, 'c'), (450, 306),
                   (380, 300), (300, 298), (220, 302), (176, 308, 'c')])
    d.shaded(brim, s[1], [(smooth([(170, 300), (300, 292), (480, 296), (440, 312), (200, 314)]), s[2])],
             rim=("#fff0c8", 0.45, -4, 3, 6))
    d.line("M190 296C260 282 360 280 470 292", 1.6, col=s[3], op=0.7)


def glasses(d, C):
    fr = "#5a3a22"
    d.path(smooth([(240, 334), (296, 332), (298, 368), (244, 372)]), "#cfe3ea", None, op=0.2)
    d.path(smooth([(240, 334), (296, 332), (298, 368), (244, 372)]), "none", fr, 3.6)
    d.path(smooth([(330, 332), (384, 334), (380, 370), (332, 368)]), "#cfe3ea", None, op=0.2)
    d.path(smooth([(330, 332), (384, 334), (380, 370), (332, 368)]), "none", fr, 3.6)
    d.path("M298 344C308 338 320 338 330 344", "none", fr, 3.4)
    d.path("M240 342L212 334", "none", fr, 3.4)
    d.line("M252 342l14 -6", 2, col="#ffffff", op=0.7)


def moustache(d, C, ex):
    m = ("#cfc8bc", "#a8a194")
    sh = smooth([(300, 410), (318, 400), (340, 398), (362, 402), (380, 414), (368, 418), (342, 412), (318, 416)])
    d.shaded(sh, m[0], [(smooth([(296, 414), (384, 414), (384, 422), (296, 422)]), m[1])], sw=2.6)


def body(d, C):
    c = ("#e6d6b4", "#cdb98e", "#a8946a", "#f6ead0")
    R.jacket(d, C, c, ("#9fc0cc", "#86a8b6"), collar="shirt")
    # navy knit tie
    d.path(poly([(292, 520), (312, 520), (318, 560), (300, 574), (286, 560)]), "#2d3e5c", INK, 2.6)
    d.path(poly([(288, 566), (316, 566), (326, 760), (302, 790), (280, 760)]), "#2d3e5c", INK, 2.8)
    for y in range(590, 760, 18):
        d.line("M286 %dl34 0" % y, 1.4, col="#4a6088", op=0.7)
    # pocket square, rose silk
    R.pocket(d, 400, 700, 52, 56, c[1])
    d.path(smooth([(404, 698), (416, 676), (428, 690), (438, 672), (450, 694)]), "#c46a5a", INK, 2.4)
    # a folded auction catalogue sticking out of the left pocket
    d.path(poly([(132, 700), (186, 690), (190, 760), (136, 768)]), "#f4ead7", INK, 2.6)
    d.line("M142 712l36 -6M142 724l30 -5", 1.6, op=0.5)
    R.pocket(d, 126, 730, 64, 62, c[1])


PANAMA = dict(
    dy=0, skin=("#b88062", "#966048", "#d39e7e"), iris="#4a3a2a", iris_dark="#1f170f", iris_lt="#8a6a4a",
    brow="#bdb6aa", brow_w=10, age=2, blush="#b8604e", blush_k=0.6, neck_w=6, rim="#ffd8a8",
    hairshadow=smooth([(210, 298), (300, 290), (410, 296), (404, 316), (300, 308), (214, 320)]),
    hair_back=hair_back, body=body, beard=moustache,
    extras=lambda d, C, e: (glasses(d, C), hat(d, C)),
)

F.SHAPES["panama"] = dict(fj=(386, 432), ch=(324, 474), cw=14, nj=(242, 450), cheek=0, ew=0.94, eh=0.86, tilt=-2,
                          ir=11.5, hood=1, bw=10, arch=6, bstyle="thin", nw=1.12, nt=2, ny=1, mw=0.94, lf=0.9, age=2)
F.H_SCALE["panama"] = (0.98, 1.02)


def main():
    os.makedirs(OUT, exist_ok=True)
    big = 0
    for e in EXPRS:
        s = G.build("panama", PANAMA, e)
        with open(os.path.join(OUT, "panama_%s.svg" % e), "w") as fh:
            fh.write(s)
        big = max(big, len(s))
    print("panama ok max", big)


if __name__ == "__main__":
    main()
