"""Pieces as they look inside a stack, where the ordinary drawing's angle doesn't fit: art/items/stack/<id>.svg.
Which pieces stack, and how, is data/stacks.json (scenes/booth/stacks.gd, stack_art.gd). No ground shadows here."""
from lib import *
from ceramics import hollis_cup_saucer


@item("stack/hollis_bluebird_saucer")
def saucer_side(d):
    """The Bluebird saucer from the side, under its cup."""
    hollis_cup_saucer(d)


def flat_book(d, col, cream, mark):
    """A closed book lying flat, spine toward you."""
    d.part(poly([(84, 340), (118, 304), (420, 304), (432, 340)]), dk(col, 0.12), mat=None, extra=lambda dd: dd.line("M118 316 H414", 3, lt(col, 0.3), 0.7))
    def spine(dd):
        dd.fill(rrect(74, 344, 370, 12), "#ffffff", 0.22)
        dd.fill(rrect(74, 404, 370, 16), "#1a120c", 0.22)
        dd.fill(rrect(150, 352, 196, 52, 3), cream)
        dd.fill(rrect(168, 364, 128, 8, 3), col)
        dd.fill(rrect(168, 382, 92, 8, 3), "#7a5a3a")
        dd.fill(rrect(104, 338, 8, 84), cream, 0.8)
        dd.fill(rrect(404, 338, 8, 84), cream, 0.8)
        mark(dd, 322, 378)
    d.part(rrect(78, 338, 360, 82, 12), col, extra=spine, mat=None)


@item("stack/merriweather_vol1")
def flat_1(d):
    def key(dd, x, y):
        dd.fill(ell(x - 6, y, 9), "#c9a24a")
        dd.fill(rrect(x, y - 2, 18, 5), "#c9a24a")
    flat_book(d, "#2f6f73", "#e9d6a8", key)


@item("stack/merriweather_vol2")
def flat_2(d):
    def tower(dd, x, y):
        dd.fill(rrect(x - 6, y - 6, 13, 24), "#6b4a6e")
        dd.fill(poly([(x - 10, y - 6), (x, y - 20), (x + 11, y - 6)]), "#6b4a6e")
    flat_book(d, "#6b4a6e", "#e9d6a8", tower)


@item("stack/merriweather_vol3")
def flat_3(d):
    def cup(dd, x, y):
        dd.fill(smooth([(x - 13, y - 8, 'c'), (x + 13, y - 8, 'c'), (x + 7, y + 11, 'c'), (x - 7, y + 11, 'c')]), "#a84f42")
        dd.fill(ell(x, y + 14, 16, 3), "#a84f42")
    flat_book(d, "#a84f42", "#e9d6a8", cup)
