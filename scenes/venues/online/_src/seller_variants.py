"""P6 Swapline: two extra looks per seller persona, so two 'savvy' sellers aren't the same woman.
Reads the busts written by sellers.py (art/sellers/<persona>/<expr>.svg) and recolours them: a different skin
tone, a different hair colour and the clothes rotated round the colour wheel. Output: art/sellers/<persona>_b/,
art/sellers/<persona>_c/.  Run after sellers.py:  python3 scenes/venues/online/_src/seller_variants.py
"""
import colorsys
import inspect
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import sellers as S  # noqa: E402

OUT = S.OUT
HEX = re.compile(r"#[0-9a-fA-F]{6}")

SKINS = [
    ("#efc19e", "#d39b78", "#fcdcc0"),
    ("#9a6142", "#7a462e", "#bf8462"),
    ("#c98e66", "#a8704c", "#e0ae88"),
    ("#6e4430", "#52301f", "#8f5c44"),
    ("#f3cfb3", "#dba98a", "#fde6d2"),
]
HAIRS = [
    ("#b8683a", "#8a4a26", "#d88a56", "#e8a878"),   # copper
    ("#8c8c8c", "#646464", "#b0b0b0", "#d0d0d0"),   # grey
    ("#2a1c16", "#1a110d", "#4a362c", "#6a5244"),   # near-black
    ("#c9a25a", "#a07c3c", "#e0c07a", "#f0d89a"),   # dark blonde
    ("#5a3a2c", "#3e271d", "#7a5442", "#9a7462"),   # brown
]
HAIR_OF = {"clueless": S.KH, "savvy": S.RH, "flaky": S.SH, "scammer": S.DH, "sentimental": S.MH}
BODY_OF = {"clueless": S.kenny_body, "savvy": S.rhonda_body, "flaky": S.skye_body, "scammer": S.dex_body,
           "sentimental": S.marj_body}
SPEC_OF = {"clueless": S.KENNY, "savvy": S.RHONDA, "flaky": S.SKYE, "scammer": S.DEX, "sentimental": S.MARJ}
# (skin index, hair index, clothes hue shift) for variants b and c, per persona
PLAN = {
    "clueless": [(3, 1, 0.55), (2, 0, 0.33)],
    "savvy": [(4, 0, 0.42), (2, 1, 0.78)],
    "flaky": [(1, 2, 0.35), (0, 3, 0.62)],
    "scammer": [(2, 0, 0.5), (3, 1, 0.2)],
    "sentimental": [(3, 4, 0.3), (2, 1, 0.6)],
}


def hue_shift(h, k):
    r, g, b = (int(h[i:i + 2], 16) / 255.0 for i in (1, 3, 5))
    hh, ll, ss = colorsys.rgb_to_hls(r, g, b)
    if ss < 0.12:
        return h
    r, g, b = colorsys.hls_to_rgb((hh + k) % 1.0, ll, ss)
    return "#%02x%02x%02x" % (int(r * 255), int(g * 255), int(b * 255))


def mapping(persona, skin_i, hair_i, shift):
    m = {}
    for a, b in zip(SPEC_OF[persona]["skin"], SKINS[skin_i]):
        m[a.lower()] = b
    for a, b in zip(HAIR_OF[persona], HAIRS[hair_i]):
        m.setdefault(a.lower(), b)
    src = inspect.getsource(BODY_OF[persona])
    for h in set(x.lower() for x in HEX.findall(src)):
        if h in m or h in ("#f0ece4", "#c9c4bb", "#ffffff", "#000000"):
            continue
        m[h] = hue_shift(h, shift)
    return m


def main():
    for persona in S.SELLERS:
        for vi, (si, hi, sh) in enumerate(PLAN[persona]):
            m = mapping(persona, si, hi, sh)
            d = os.path.join(OUT, "%s_%s" % (persona, "bc"[vi]))
            os.makedirs(d, exist_ok=True)
            for e in S.EXPRS:
                src = open(os.path.join(OUT, persona, e + ".svg")).read()
                out = HEX.sub(lambda mo: m.get(mo.group(0).lower(), mo.group(0)), src)
                with open(os.path.join(d, e + ".svg"), "w") as fh:
                    fh.write(out)
            print(persona, "bc"[vi], "ok")


if __name__ == "__main__":
    main()
