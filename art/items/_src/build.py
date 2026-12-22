"""Builds every art/items/<id>.svg from the drawing functions. Run: python3 build.py [ids...]"""
import os, sys, importlib
sys.path.insert(0, os.path.dirname(__file__))
from lib import REG, Doc, POST
from mats import ITEM_MAT, ITEM_SCALE
MODS = ["heroes", "ceramics", "toys", "trinkets", "paper", "kitchen", "jewelry", "tools", "furniture", "artworks", "clothing", "tech", "extras", "household", "society", "hartwells", "finds_home", "finds_wear", "finds_shop", "stacked"]
for m in MODS:
    if os.path.exists(os.path.join(os.path.dirname(__file__), m + ".py")):
        importlib.import_module(m)
OUT = os.path.normpath(os.path.join(os.path.dirname(__file__), ".."))
ids = sys.argv[1:] or sorted(REG)
for i in ids:
    d = Doc()
    d.start(i, ITEM_MAT.get(i))
    REG[i](d)
    for fn in POST.get(i, []):
        fn(d)
    s = d.svg(ITEM_SCALE.get(i, 1.0))
    with open(os.path.join(OUT, i + ".svg"), "w") as fh:
        fh.write(s)
    if len(s) > 40000:
        print("TOO BIG", i, len(s))
print("built", len(ids))
