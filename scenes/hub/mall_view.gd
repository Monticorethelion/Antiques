extends Control
## Rework step 10: one aisle of The Magpie's Nest, drawn (no assets): the river-side aisle, booths 12
## to 20, eight stalls under the mall's sign (the Nest has forty-two booths; this is the one you work
## on). Yours (Rosalind's stall-and-a-half, 14 and 15), two old-timers, and five empty stalls with FOR
## LEASE cards: the new dealers fill four as the Mall Standing rises (mall_standing.gd DEALERS / dealers();
## the first takes booth 16, next to yours; the fifth goes to the front aisle, MS.AISLE_DEALERS), and booth
## nineteen under the river window keeps its card until Vivian takes it (rw18 round 2, "viv").
## Browsers in the aisle follow the tier; at Landmark a brass heritage plaque hangs under the sign.
##   var v := MallView.new(); v.tier = MS.tier(); v.fresh = [indices of dealers who just arrived]
## Used by the Mall Standing card (standing_card.gd) and the Gazette's feature (as an engraving).

const MS := preload("res://autoload/mall_standing.gd")

## Stall order along the floor (booths 12, 13, 14-15, 16, 17, 18, 19, 20): "you", "old:<i>", "new:<i>" (the
## dealers' order of arrival), "viv" (booth nineteen: Vivian's, or for lease).
const LAYOUT := ["old:0", "new:1", "you", "new:0", "old:1", "new:2", "viv", "new:3"]
const BROWSERS := [2, 4, 6, 8]

var tier := 0
## Dealer indices (into MS.DEALERS) to mark NEW: the ones who arrived with the latest tier.
var fresh: Array = []
## Printed look for the newspaper: ink on newsprint, no colour.
var printed := false
## rw18: Vivian's booth nineteen (the LAYOUT slot "viv"): -1 reads flags.vivian_booth, 0 / 1 forces it;
## viv_fresh glows it like a new dealer (the morning she signs).
var vivian := -1
var viv_fresh := false
var _t := 0.0

## rw18: booth nineteen is the aisle's seventh drawn stall (12, 13, 14-15, 16, 17, 18, 19, 20).
const VIV_SLOT := "viv"
const VIV := {"short": "Thorne", "what": "Thorne at the Nest", "col": "#7a2e3a", "viv": true}
const GLASS := ["#c98a2e", "#d98a9a", "#8fc79a", "#e0b04a", "#b8d8a0"]

func _viv_on() -> bool:
	if vivian >= 0:
		return vivian == 1
	return int(GameState.flags.get("vivian_booth", 0)) > 0

func _init() -> void:
	custom_minimum_size = Vector2(948, 196)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(d: float) -> void:
	if (fresh.is_empty() and not viv_fresh) or printed:
		return
	_t = PatinaSettings.loop_time(_t + d)
	queue_redraw()

func _col(c: Color) -> Color:
	if not printed:
		return c
	var v := 0.3 * c.r + 0.59 * c.g + 0.11 * c.b
	return Color("#efe6cf").lerp(Palette.INK, clampf(1.0 - v, 0.0, 1.0) * 0.9 + 0.05)

func _draw() -> void:
	var W := size.x
	var H := size.y
	var ink := Palette.INK
	# back wall and floor
	draw_rect(Rect2(0, 0, W, H), _col(Color("#d9c39a")))
	for i in int(W / 24.0) + 1:
		draw_line(Vector2(i * 24.0, 0), Vector2(i * 24.0, H * 0.78), _col(Color("#cdb48a")), 1.0)
	draw_rect(Rect2(0, H * 0.8, W, H * 0.2), _col(Color("#8a5a3b")))
	for i in int(W / 60.0) + 1:
		draw_line(Vector2(i * 60.0 - 20, H * 0.8), Vector2(i * 60.0 - 40, H), _col(Color("#6e4630")), 1.5)
	draw_line(Vector2(0, H * 0.8), Vector2(W, H * 0.8), ink, 2.0)
	# the mall's sign across the top
	var sign_t := "THE MAGPIE'S NEST"
	var f: Font = Palette.font_title_black
	var sw := f.get_string_size(sign_t, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	var sr := Rect2((W - sw) * 0.5 - 22, 4, sw + 44, 32)
	Palette.draw_round_rect(self, sr, 6, _col(Color("#5e3b26")), ink, 2)
	draw_string(f, Vector2(sr.position.x + 22, 28), sign_t, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, _col(Palette.BRASS_LIGHT) if not printed else Color("#efe6cf"))
	# which aisle this is (left of the sign)
	draw_string(Palette.font_ui_black, Vector2(10, 26), "RIVER-SIDE AISLE", HORIZONTAL_ALIGNMENT_LEFT, sr.position.x - 20, 16, _col(Palette.INK_SOFT))
	if tier >= 3:
		# the county heritage plaque, brass, under the sign
		var pr := Rect2(sr.end.x + 14, 6, 168, 30)
		Palette.draw_round_rect(self, pr, 5, _col(Palette.BRASS), ink, 2)
		draw_string(Palette.font_ui_black, Vector2(pr.position.x + 10, 26), "HERITAGE LISTED", HORIZONTAL_ALIGNMENT_LEFT, pr.size.x - 16, 16, ink)
	# stalls
	var n := LAYOUT.size()
	var gap := 6.0
	var sw2 := (W - gap * (n + 1)) / float(n)
	var top := 44.0
	var bot := H * 0.8
	var count := MS.dealer_count(tier)
	for i in n:
		var x := gap + i * (sw2 + gap)
		var r := Rect2(x, top, sw2, bot - top)
		var key: String = LAYOUT[i]
		var who := {}
		var mine := key == "you"
		var is_new := false
		if key.begins_with("old:"):
			who = MS.OLD_TIMERS[int(key.get_slice(":", 1))]
		elif key == VIV_SLOT:
			# rw18: booth nineteen, held for Vivian (round 2: no dealer takes it; FOR LEASE till she signs)
			if _viv_on():
				who = VIV.duplicate()
				who["glass"] = int(GameState.flags.get("vivian_c3_nest", 0)) > 0
				is_new = viv_fresh
		elif key.begins_with("new:"):
			var di := int(key.get_slice(":", 1))
			if di < count:
				who = MS.DEALERS[di]
				is_new = fresh.has(di)
		if mine:
			who = {"short": "Your booth", "what": "Rosalind's stall", "col": "#c46a5a"}
		if who.is_empty():
			_empty_stall(r, i)
		else:
			_stall(r, who, mine, is_new, i)
	# browsers in the aisle
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for k in BROWSERS[clampi(tier, 0, 3)]:
		var px := rng.randf_range(20, W - 20)
		var py := H * 0.8 + rng.randf_range(10, H * 0.2 - 6)
		var c := _col(Color.from_hsv(rng.randf(), 0.35, 0.55))
		_person(Vector2(px, py), c, rng.randf_range(0.85, 1.1))

func _stall(r: Rect2, who: Dictionary, mine: bool, is_new: bool, i: int) -> void:
	var ink := Palette.INK
	var col := _col(Color(str(who.get("col", "#8a5a3b"))))
	if is_new and not printed:
		var k := 0.5 + 0.5 * sin(_t * 3.0)
		Palette.draw_round_rect(self, r.grow(4 + 2 * k), 8, Color(Palette.GLOW, 0.0), Color(Palette.BRASS, 0.6 + 0.35 * k), 3)
	# the stall's back and shelves
	draw_rect(r, _col(Color("#f4ead7").darkened(0.06)))
	for s in 3:
		var y := r.position.y + 50 + s * ((r.size.y - 60) / 3.0)
		draw_line(Vector2(r.position.x + 4, y), Vector2(r.end.x - 4, y), _col(Color("#8a5a3b")), 3.0)
		# goods on the shelf: small shapes in the dealer's colour
		var rng := RandomNumberGenerator.new()
		rng.seed = i * 31 + s
		var gx := r.position.x + 8
		while gx < r.end.x - 14:
			var gw := rng.randf_range(8, 16)
			var gh := rng.randf_range(10, 22)
			var gc := col.lerp(_col(Color("#f4ead7")), rng.randf_range(0.0, 0.5))
			if bool(who.get("glass", false)):
				# rw18: Celia Thorne's Sorrel glass, amber at the bottom, rose in the middle, green on top
				gc = _col(Color(GLASS[clampi(2 - s, 0, 2)] if rng.randf() < 0.8 else GLASS[3 + rng.randi() % 2]))
				gc.a = 0.85
			if rng.randf() < 0.5:
				draw_rect(Rect2(gx, y - gh, gw, gh), gc)
			else:
				draw_circle(Vector2(gx + gw * 0.5, y - gw * 0.5 - 1), gw * 0.5, gc)
			gx += gw + rng.randf_range(3, 7)
	# the awning: stripes in the dealer's colour
	var aw := Rect2(r.position.x - 2, r.position.y, r.size.x + 4, 22)
	var stripes := 6
	for s in stripes:
		var sx := aw.position.x + s * aw.size.x / stripes
		draw_rect(Rect2(sx, aw.position.y, aw.size.x / stripes, aw.size.y), col if s % 2 == 0 else _col(Color("#f4ead7")))
	for s in stripes:
		var cx := aw.position.x + (s + 0.5) * aw.size.x / stripes
		draw_circle(Vector2(cx, aw.end.y), aw.size.x / stripes * 0.5, col if s % 2 == 0 else _col(Color("#f4ead7")))
	draw_rect(aw, Palette.INK, false, 2.0)
	draw_rect(r, Palette.INK, false, 2.0)
	# name plate
	var nm := str(who.get("short", who.get("name", "")))
	var f: Font = Palette.font_ui_black
	var fs := 16
	var pw := minf(r.size.x - 6, f.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 12)
	var pr := Rect2(r.position.x + (r.size.x - pw) * 0.5, r.end.y - 30, pw, 24)
	Palette.draw_round_rect(self, pr, 4, _col(Palette.PAPER_LIGHT) if not mine else _col(Palette.ROSE), ink, 2)
	draw_string(f, Vector2(pr.position.x + 6, pr.position.y + 18), nm, HORIZONTAL_ALIGNMENT_CENTER, pr.size.x - 12, fs, ink if not mine else Palette.PAPER_LIGHT)
	if is_new and not printed:
		var nr := Rect2(r.end.x - 44, r.position.y + 26, 40, 20)
		Palette.draw_round_rect(self, nr, 4, Palette.TEAL, ink, 1)
		draw_string(Palette.font_ui_black, Vector2(nr.position.x + 5, nr.position.y + 16), "NEW", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.PAPER_LIGHT)

func _empty_stall(r: Rect2, i: int) -> void:
	var ink := Palette.INK
	draw_rect(r, _col(Color("#6e5646")))
	draw_rect(r.grow(-6), _col(Color("#5a4436")))
	draw_rect(r, ink, false, 2.0)
	# a bare shelf, dust and a cobweb in the corner
	draw_line(Vector2(r.position.x + 6, r.position.y + r.size.y * 0.55), Vector2(r.end.x - 6, r.position.y + r.size.y * 0.55), _col(Color("#4a382c")), 3.0)
	var c := r.position + Vector2(6, 6)
	for a in 4:
		var ang := a * PI / 8.0
		draw_line(c, c + Vector2(cos(ang), sin(ang)) * 26.0, Color(1, 1, 1, 0.25), 1.0)
	for rr in [10.0, 18.0]:
		var pts := PackedVector2Array()
		for a in 5:
			var ang2 := a * PI / 8.0
			pts.append(c + Vector2(cos(ang2), sin(ang2)) * rr)
		draw_polyline(pts, Color(1, 1, 1, 0.22), 1.0)
	# the FOR LEASE card, taped on a slant
	var card := Rect2(-38, -22, 76, 44)
	draw_set_transform(r.get_center() + Vector2(0, -8), -0.06 + 0.04 * (i % 3), Vector2.ONE)
	Palette.draw_round_rect(self, card, 3, _col(Palette.PAPER_LIGHT), ink, 2)
	draw_rect(Rect2(-12, -28, 24, 10), Color(Palette.MANILA, 0.85))
	draw_string(Palette.font_ui_black, Vector2(-36, -2), "FOR", HORIZONTAL_ALIGNMENT_CENTER, 72, 16, _col(Palette.DANGER))
	draw_string(Palette.font_ui_black, Vector2(-36, 16), "LEASE", HORIZONTAL_ALIGNMENT_CENTER, 72, 16, _col(Palette.DANGER))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _person(p: Vector2, c: Color, s: float) -> void:
	var ink := Palette.INK
	draw_circle(p + Vector2(0, -26) * s, 6.5 * s, _col(Color("#e0b89a")))
	draw_arc(p + Vector2(0, -26) * s, 6.5 * s, 0, TAU, 16, ink, 1.5)
	var body := PackedVector2Array([p + Vector2(-8, -19) * s, p + Vector2(8, -19) * s, p + Vector2(10, 2) * s, p + Vector2(-10, 2) * s])
	draw_colored_polygon(body, c)
	body.append(body[0])
	draw_polyline(body, ink, 1.5)
