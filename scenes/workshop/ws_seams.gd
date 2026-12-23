extends RefCounted
## Where each needle job sits on its piece (P4). Static only:
##   const Seams := preload("res://scenes/workshop/ws_seams.gd")
##
## Coordinates are the item art's own 512 x 512 drawing space, so they can be read straight off the
## SVG in art/items/. A seam is placed by hand on open cloth, or along a join that is really drawn
## there (a hem, piping, the edge of a patch), so the split, the stitches and the picture agree.
## Every piece repaired with "stitch" needs an entry in SEAMS, and every "restring" piece one in
## BEADS (tests/sewing_seams_test.gd checks). A piece with no entry falls back to fallback().

const ART := 512.0

## path: the split, start to end (smoothed through the points).
## inside: what shows through it (stuffing, lining, canvas); left out = a dark lining.
## thread: thread colour; left out = thread_for() the cloth.
const SEAMS := {
	# down the tummy, clear of the bow tie and the green patch
	"teddy_bear": {"path": [Vector2(238, 300), Vector2(232, 332), Vector2(234, 364), Vector2(244, 394), Vector2(262, 416)], "inside": "#efe0bd"},
	# across the backrest, under the buttons
	"club_armchair": {"path": [Vector2(182, 240), Vector2(220, 252), Vector2(256, 247), Vector2(298, 256), Vector2(334, 246)], "inside": "#d9c391"},
	# the bare linen under the lawn
	"needlework_sampler": {"path": [Vector2(130, 398), Vector2(188, 401), Vector2(250, 398), Vector2(312, 401), Vector2(372, 398)]},
	# round the front of the brim
	"felt_fedora": {"path": [Vector2(116, 366), Vector2(182, 377), Vector2(256, 381), Vector2(330, 377), Vector2(396, 366)]},
	# the vamp seam of the near boot, ankle to instep
	"western_boots": {"path": [Vector2(148, 312), Vector2(172, 330), Vector2(200, 352), Vector2(232, 380), Vector2(272, 404)]},
	# round the crown, above the band
	"cloche_hat": {"path": [Vector2(128, 270), Vector2(178, 260), Vector2(230, 256), Vector2(282, 260), Vector2(324, 268)]},
	# the hem: where the teal border joins the cream
	"silk_scarf": {"path": [Vector2(112, 268), Vector2(142, 296), Vector2(172, 323), Vector2(202, 351), Vector2(232, 378)]},
	# the piping along the bottom of the bag
	"leather_satchel": {"path": [Vector2(150, 421), Vector2(204, 422), Vector2(258, 421), Vector2(312, 422), Vector2(364, 421)]},
	# down the sleeve
	"chore_jacket": {"path": [Vector2(98, 172), Vector2(84, 214), Vector2(77, 262), Vector2(75, 312), Vector2(76, 366)], "thread": "#f3e6c8"},
	# the cloth covering on the front of the case
	"record_player": {"path": [Vector2(150, 376), Vector2(204, 381), Vector2(258, 377), Vector2(312, 382), Vector2(368, 377)], "inside": "#8a6238"},
	# along the join between two rows of patches
	"patchwork_quilt": {"path": [Vector2(136, 249), Vector2(196, 249.5), Vector2(256, 249), Vector2(316, 249.5), Vector2(376, 249)], "inside": "#f6efdf"},
	# under the embroidered flowers
	"lace_tablecloth": {"path": [Vector2(136, 252), Vector2(190, 256), Vector2(244, 252), Vector2(298, 256), Vector2(348, 252)], "thread": "#5b86b8"},
	# the heel of the palm
	"baseball_glove": {"path": [Vector2(162, 338), Vector2(206, 354), Vector2(254, 360), Vector2(302, 355), Vector2(342, 340)], "inside": "#e0c79a"},
	# the plain cloth under the lantern
	"lantern_apron": {"path": [Vector2(136, 408), Vector2(194, 411), Vector2(252, 408), Vector2(310, 411), Vector2(356, 408)], "thread": "#b5862c"},
	# below the letter
	"admiral_jumper": {"path": [Vector2(158, 374), Vector2(206, 381), Vector2(256, 383), Vector2(306, 381), Vector2(352, 374)]},
	# the seat cushion, where it meets its piping
	"gossip_bench": {"path": [Vector2(66, 301), Vector2(106, 303), Vector2(148, 302), Vector2(190, 303), Vector2(232, 301)], "inside": "#efe0bd"},
	# the night sky between the frame and the tiger's ears; bare canvas shows behind velvet
	"velvet_tiger": {"path": [Vector2(118, 116), Vector2(166, 107), Vector2(214, 113), Vector2(262, 106), Vector2(306, 112)], "thread": "#f3e6c8", "inside": "#c9ab78"},
	# down the sleeve
	"ringmaster_tailcoat": {"path": [Vector2(122, 158), Vector2(106, 188), Vector2(96, 220), Vector2(90, 252), Vector2(87, 286)]},
	# the piped join between the side panel and the front
	"bowling_shirt": {"path": [Vector2(326, 268), Vector2(326, 306), Vector2(326, 344), Vector2(326, 382), Vector2(326, 418)], "thread": "#2b3a5a"},
	# over the crown, above the goggles
	"flying_helmet": {"path": [Vector2(142, 116), Vector2(196, 99), Vector2(256, 93), Vector2(318, 99), Vector2(372, 116)], "inside": "#eadfc4"},
	# down the sleeve
	"dragon_jacket": {"path": [Vector2(124, 172), Vector2(113, 212), Vector2(104, 252), Vector2(97, 292), Vector2(92, 332)]},
}

## at: the run of beads that has come off, in threading order, each on a bead that is really drawn.
## r: bead radius in the art, outline included. cols: one colour per bead (or one for all).
## ends: the beads either side of the run that stayed put. cut: true = nothing behind the beads, so
## they are cut out of the art; false = they sit on cloth, whose colour (cloth) shows where they were.
const BEADS := {
	# pearls 2 to 7 down the left of the strand
	"marguerite_necklace": {
		"at": [Vector2(86.9, 132.1), Vector2(103.8, 160.2), Vector2(120.7, 190.2), Vector2(137.6, 220.0), Vector2(154.5, 248.4), Vector2(171.5, 274.4)],
		"r": 14.0, "cols": ["#f3ece0"], "ends": [Vector2(70, 110), Vector2(188.4, 297.4)], "cut": true},
	# a diagonal thread of the blue ground, left of the flower
	"beaded_evening_bag": {
		"at": [Vector2(139, 326), Vector2(161, 341), Vector2(184, 356), Vector2(206, 371), Vector2(229, 386), Vector2(251, 401)],
		"r": 5.0, "cols": ["#8a9ac0", "#5a6a92", "#5a6a92", "#5a6a92", "#5a6a92", "#8a9ac0"], "ends": [], "cut": false, "cloth": "#3e4a6a"},
}

const RED_THREAD := Color("#a8402f")
const CREAM_THREAD := Color("#f3e6c8")

## Red thread, or cream where red would be lost on the cloth.
static func thread_for(cloth: Color) -> Color:
	var d := Vector3(cloth.r, cloth.g, cloth.b).distance_to(Vector3(RED_THREAD.r, RED_THREAD.g, RED_THREAD.b))
	return RED_THREAD if d > 0.3 else CREAM_THREAD

static func seam(id: String, alpha_img: Image, bounds: Rect2) -> Dictionary:
	if SEAMS.has(id):
		return SEAMS[id]
	return {"path": fallback(alpha_img, bounds)}

## For a piece nobody has placed a seam on yet: the longest level run that stays well inside the
## outline, trimmed at both ends, so the split at least never leaves the item.
static func fallback(img: Image, b: Rect2) -> Array:
	const WS := preload("res://scenes/workshop/ws_common.gd")
	var best := Vector3(b.get_center().x - 0.1, b.get_center().x + 0.1, b.get_center().y)
	var best_len := 0.0
	for row in 9:
		var y := b.position.y + b.size.y * lerpf(0.35, 0.7, row / 8.0)
		var start := -1.0
		var x := b.position.x
		while x <= b.end.x + 0.011:
			if WS.inside(img, Vector2(x, y), 0.03):
				if start < 0.0:
					start = x
				if x - start > best_len:
					best_len = x - start
					best = Vector3(start, x, y)
			else:
				start = -1.0
			x += 0.01
	var c := (best.x + best.y) * 0.5
	var h := minf((best.y - best.x) * 0.4, 0.24)
	var out: Array = []
	for i in 5:
		out.append(Vector2(lerpf(c - h, c + h, i / 4.0), best.z) * ART)
	return out

## The path smoothed through its points and evenly resampled about every `step` art pixels.
static func smooth(path: Array, step := 4.0) -> PackedVector2Array:
	var fine := PackedVector2Array()
	for i in range(path.size() - 1):
		var a: Vector2 = path[i]
		var b: Vector2 = path[i + 1]
		var pre: Vector2 = path[i - 1] if i > 0 else a * 2.0 - b
		var post: Vector2 = path[i + 2] if i + 2 < path.size() else b * 2.0 - a
		for k in 12:
			fine.append(a.cubic_interpolate(b, pre, post, k / 12.0))
	fine.append(path[path.size() - 1])
	var total := length(fine)
	var n := maxi(2, int(round(total / step)))
	var out := PackedVector2Array()
	for i in n + 1:
		out.append(at(fine, total * i / n))
	return out

static func length(p: PackedVector2Array) -> float:
	var l := 0.0
	for i in range(1, p.size()):
		l += p[i].distance_to(p[i - 1])
	return l

## Point `s` along a polyline.
static func at(p: PackedVector2Array, s: float) -> Vector2:
	var acc := 0.0
	for i in range(1, p.size()):
		var l := p[i].distance_to(p[i - 1])
		if acc + l >= s and l > 0.0:
			return p[i - 1].lerp(p[i], (s - acc) / l)
		acc += l
	return p[p.size() - 1]

## Unit direction of travel at `s`.
static func dir(p: PackedVector2Array, s: float) -> Vector2:
	var l := length(p)
	return (at(p, minf(l, s + 3.0)) - at(p, maxf(0.0, s - 3.0))).normalized()
