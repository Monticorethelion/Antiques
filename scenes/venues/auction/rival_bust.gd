extends Control
## A rival bidder standing at the rope line (P5): bust portrait (house style), brass name plate with paddle
## number, a tell slip under the plate (what you can SEE them do), and with the auction_nerve perk a
## second "read" line that says what it MEANS. Raises a numbered paddle when they bid, greys out with an
## OUT stamp when they drop.

const AData := preload("res://scenes/venues/auction/auction_data.gd")

var rid := ""
var data: Dictionary = {}
var paddle := 0
var expr := "neutral"
var out := false
var leading := false
var tell_text := ""
var read_text := ""
var read_col := Palette.TEAL
var _tex: TextureRect
var _clip: Control
var _t := randf() * 10.0
var _paddle_up := 0.0
var _pop := 0.0
var _fidget := 0.0
var _tell_a := 0.0
var _out_a := 0.0
var _tic_t := 0.0
var _tic_n := 0
var tell_kind := ""
var focus := true            # only one rival at a time gets the full tell card; the rest show a "!" badge
const W := 196.0
## Room for the name plate: narrower when the rope line is crowded, so plates never cover each other.
var plate_w := W - 16.0
const PORTRAIT_H := 252.0
const SC := 0.4              # screen pixels to a drawing pixel
const TOP := -14.0

func setup(id: String, paddle_no: int) -> void:
	rid = id
	data = AData.RIVALS[id]
	paddle = paddle_no
	custom_minimum_size = Vector2(W, 350)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip = Control.new()
	_clip.clip_contents = true
	_clip.position = Vector2(0, 0)
	_clip.size = Vector2(W, PORTRAIT_H)
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_clip)
	_tex = TextureRect.new()
	_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tex.stretch_mode = TextureRect.STRETCH_SCALE
	_place_tex()
	_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip.add_child(_tex)
	set_expr("neutral", true)

## The figure behind the rope: head and chest in the clip, the rest hidden by the name plate.
func _place_tex() -> void:
	var r := PersonArt.figure_rect(Vector2((W - PersonArt.BUST.size.x * SC) * 0.5 - 4, TOP), SC)
	_tex.position = r.position
	_tex.size = r.size
	_tex.pivot_offset = Vector2(r.size.x * 0.5, PersonArt.BUST.size.y * SC * 0.5)

func set_expr(e: String, instant := false) -> void:
	if e == expr and not instant:
		return
	expr = e
	_tex.texture = AData.rival_tex(rid, e)
	if not instant:
		_pop = 1.0

func raise_paddle() -> void:
	_paddle_up = 1.0
	_pop = 1.0
	var tw := create_tween()
	tw.tween_property(self, "_paddle_up", 0.0, 1.2).set_delay(0.6)

func fidget() -> void:
	_fidget = 1.0

func set_tell(t: String, read := "", col := Palette.TEAL, kind := "") -> void:
	if t == tell_text and read == read_text:
		return
	tell_text = t
	read_text = read
	read_col = col
	tell_kind = kind
	_tic_t = 0.0
	_tic_n = 0
	if t != "":
		_tell_a = 0.0
		fidget()
		_pop = 1.0
		PSfx.play("page", 1.5, -12.0)

func set_out(v: bool) -> void:
	out = v
	if v:
		tell_text = ""
		read_text = ""
		var tw := create_tween()
		tw.tween_property(self, "_out_a", 1.0, 0.3)

func head_point() -> Vector2:
	return global_position + Vector2(W * 0.62, 64)

func _process(delta: float) -> void:
	_t = PatinaSettings.loop_time(_t + delta)
	_pop = maxf(0.0, _pop - delta * 4.0)
	_fidget = maxf(0.0, _fidget - delta * 1.2)
	_tell_a = minf(1.0, _tell_a + delta * 4.0)
	# the tic repeats while the tell is on: a twitch every second and a half
	if tell_text != "" and not out and PatinaSettings.less_motion:
		_fidget = 1.0   # the twitch marks simply stay on
	elif tell_text != "" and not out:
		_tic_t += delta
		if _tic_t > 1.5:
			_tic_t = 0.0
			_tic_n += 1
			fidget()
			_pop = 0.7
	var bob := sin(_t * 1.6) * 2.0
	var shake := sin(_t * 38.0) * 3.0 * _fidget
	_tex.position.y = TOP + bob - _pop * 6.0
	_tex.position.x = (W - _tex.size.x) * 0.5 - 6 + shake
	_tex.scale = Vector2.ONE * (1.0 + _pop * 0.03)
	var g := 1.0 - 0.45 * _out_a
	_tex.modulate = Color(g, g, g * 1.04, 1.0)
	queue_redraw()

func _draw() -> void:
	var col: Color = data.get("color", Palette.WOOD)
	# back-light pool behind the bust in their colour
	if not out:
		Palette.draw_glow(self, Vector2(W * 0.5, PORTRAIT_H * 0.55), W * 0.55, Color(col.lightened(0.35), 0.18 if not leading else 0.34), 8)
	# floor/rope line under the bust
	draw_line(Vector2(4, PORTRAIT_H), Vector2(W - 4, PORTRAIT_H), Color(Palette.INK, 0.6), 2.0)

const TELL_FS := 18
## The card's tail, from the middle of its top edge: foot, foot, tip.
const TELL_TAIL := [Vector2(38, 2), Vector2(62, 2), Vector2(34, -24)]

## Where the tell card goes, on the bust: over the chest from this rival's chin down, its tail beside the jaw, so the
## mouth stays free. A long sign makes it wider, not taller: the name on the plate stays free too.
func tell_card() -> Rect2:
	var cw := W + 6.0
	if _wrap2(tell_text, cw - 26, TELL_FS).size() > 2:
		cw += 36.0
	var chin := TOP + PersonArt.face_box(rid if data.get("cast", false) else "rv_" + rid).end.y * SC
	return Rect2((W - cw) * 0.5, chin - 2.0, cw, _wrap2(tell_text, cw - 26, TELL_FS).size() * (TELL_FS + 4) + 20)

## Foreground layer (drawn by the bid view above the portrait): plate, paddle, tell, OUT stamp.
func draw_overlay(ci: CanvasItem, origin: Vector2) -> void:
	var col: Color = data.get("color", Palette.WOOD)
	var o := origin
	# paddle pops up at the right of the head
	if _paddle_up > 0.01:
		var k := clampf(_paddle_up * 1.6, 0.0, 1.0)
		var pc := o + Vector2(30, 170 - 90 * k)
		ci.draw_line(pc + Vector2(0, 30), pc + Vector2(0, 92), Palette.WOOD_DARK, 9.0)
		ci.draw_line(pc + Vector2(0, 30), pc + Vector2(0, 92), Palette.INK, 2.0)
		ci.draw_circle(pc, 27, Palette.PAPER_LIGHT)
		ci.draw_arc(pc, 27, 0, TAU, 32, Palette.INK, 3.0, true)
		ci.draw_arc(pc, 22, 0, TAU, 32, Color(col, 0.8), 3.0, true)
		var ns := str(paddle)
		var ts := Palette.font_ui_black.get_string_size(ns, HORIZONTAL_ALIGNMENT_LEFT, -1, 26)
		ci.draw_string(Palette.font_ui_black, pc + Vector2(-ts.x * 0.5, 9), ns, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Palette.INK)
	# brass name plate
	var pr := Rect2(o + Vector2((W - plate_w) * 0.5, PORTRAIT_H - 18), Vector2(plate_w, 40))
	Palette.draw_round_rect(ci, Rect2(pr.position + Vector2(0, 3), pr.size), 9, Color(0, 0, 0, 0.3))
	Palette.draw_round_rect(ci, pr, 9, Palette.BRASS if leading else Palette.PAPER, Palette.INK, 2)
	Palette.draw_round_rect(ci, pr.grow(-4), 6, Color(0, 0, 0, 0), Color(Palette.BRASS_DARK if leading else col, 0.7), 1)
	ci.draw_circle(pr.position + Vector2(20, 20), 12, col)
	var nstr := str(paddle)
	var nts := Palette.font_ui_black.get_string_size(nstr, HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
	ci.draw_string(Palette.font_ui_black, pr.position + Vector2(20 - nts.x * 0.5, 25), nstr, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Palette.PAPER)
	ci.draw_string(Palette.font_ui_black, pr.position + Vector2(38, 28), str(data.get("short", rid)), HORIZONTAL_ALIGNMENT_LEFT, pr.size.x - 44, 20, Palette.INK)
	if tell_text != "" and not out and not focus:
		var bc := o + Vector2(W * 0.5 + 56, 40)
		var pulse := 1.0 + 0.12 * _fidget
		ci.draw_circle(bc + Vector2(1, 3), 17 * pulse, Color(0, 0, 0, 0.3))
		ci.draw_circle(bc, 17 * pulse, Palette.PAPER_LIGHT)
		ci.draw_arc(bc, 17 * pulse, 0, TAU, 28, Color(read_col if read_text != "" else Palette.INK, 1.0), 3.0, true)
		var ew := Palette.font_ui_black.get_string_size("!", HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		ci.draw_string(Palette.font_ui_black, bc + Vector2(-ew * 0.5, 8), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, read_col if read_text != "" else Palette.INK)
	# tell card: a narration bubble over the chest, its tail pointing at the face
	if tell_text != "" and not out and focus:
		var a := _tell_a
		var k := 0.6 + 0.4 * _ease_back(a)
		var fs := TELL_FS
		var card := tell_card()
		var lines := _wrap2(tell_text, card.size.x - 26, fs)
		var cc := o + card.get_center()
		ci.draw_set_transform(cc, -0.02 + 0.03 * sin(_t * 1.3), Vector2(k, k))
		var rr := Rect2(-card.size * 0.5, card.size)
		var tail := PackedVector2Array(TELL_TAIL.map(func(p): return p + Vector2(0, rr.position.y)))
		ci.draw_colored_polygon(tail, Color(Palette.PAPER_LIGHT, a))
		ci.draw_polyline(PackedVector2Array([tail[0], tail[2], tail[1]]), Color(Palette.INK, a), 2.5)
		Palette.draw_round_rect(ci, Rect2(rr.position + Vector2(3, 5), rr.size), 12, Color(0, 0, 0, 0.35 * a))
		Palette.draw_round_rect(ci, rr, 12, Color(Palette.PAPER_LIGHT, a), Color(Palette.INK, a), 3)
		ci.draw_line(tail[0] + Vector2(2, -1), tail[1] + Vector2(-2, -1), Color(Palette.PAPER_LIGHT, a), 4.0)
		Palette.draw_round_rect(ci, Rect2(rr.position.x, rr.position.y, 8, rr.size.y), 4, Color(col, a))
		var y := rr.position.y + fs + 8
		for l in lines:
			ci.draw_string(Palette.font_body_italic, Vector2(rr.position.x + 16, y), l, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(Palette.INK, a))
			y += fs + 4
		ci.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		# twitch marks beside the head on each tic
		if _fidget > 0.05:
			var hc := o + Vector2(W * 0.5 + 8, 70)
			for sgn in [-1.0, 1.0]:
				for j in 3:
					var ang := (-0.5 + j * 0.5) * 0.6
					var d0 := Vector2(sgn * cos(ang), sin(ang)) * 64.0
					var d1 := Vector2(sgn * cos(ang), sin(ang)) * (78.0 + 10.0 * _fidget)
					ci.draw_line(hc + d0, hc + d1, Color(Palette.INK, 0.85 * _fidget), 3.0)
		# the read (auction_nerve): a coloured rubber stamp under the name plate
		if read_text != "":
			var sc := o + Vector2(W * 0.5, PORTRAIT_H + 52)
			var sk := 1.0 + 0.6 * (1.0 - clampf(a * 1.4 - 0.4, 0.0, 1.0))
			var sa := clampf(a * 1.4 - 0.4, 0.0, 1.0)
			ci.draw_set_transform(sc, -0.07, Vector2(sk, sk))
			var txt := read_text.to_upper().replace("READ: ", "")
			var fs2 := 15
			var tw := Palette.font_ui_black.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x
			var bw := clampf(tw + 26, 120.0, W + 10)
			var br := Rect2(-bw * 0.5, -24, bw, 48)
			Palette.draw_round_rect(ci, br, 6, Color(Palette.PAPER_LIGHT, 0.94 * sa), Color(read_col, sa), 4)
			ci.draw_rect(br.grow(-6), Color(read_col, 0.45 * sa), false, 1.5)
			PIcons.draw(ci, "eye", Vector2(-24, -9), 15, Color(read_col, sa))
			ci.draw_string(Palette.font_ui_black, Vector2(-12, -3), "READ", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(read_col, sa))
			ci.draw_string(Palette.font_ui_black, Vector2(-tw * 0.5, 16), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, Color(read_col.darkened(0.15), sa))
			ci.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	if out:
		var c := o + Vector2(W * 0.5, PORTRAIT_H * 0.83)
		ci.draw_set_transform(c, -0.12, Vector2.ONE * (0.75 + 0.08 * _out_a))
		var sr := Rect2(-62, -26, 124, 52)
		ci.draw_rect(sr, Color(Palette.DANGER, 0.85 * _out_a), false, 5.0)
		ci.draw_rect(sr.grow(-6), Color(Palette.DANGER, 0.6 * _out_a), false, 2.0)
		var ts2 := Palette.font_ui_black.get_string_size("OUT", HORIZONTAL_ALIGNMENT_LEFT, -1, 34)
		ci.draw_string(Palette.font_ui_black, Vector2(-ts2.x * 0.5, 12), "OUT", HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color(Palette.DANGER, 0.9 * _out_a))
		ci.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func _ease_back(x: float) -> float:
	var c1 := 1.70158
	var c3 := c1 + 1.0
	return 1.0 + c3 * pow(x - 1.0, 3) + c1 * pow(x - 1.0, 2)

func _wrap2(t: String, width: float, fs: int) -> PackedStringArray:
	var out_l := PackedStringArray()
	var cur := ""
	var f := Palette.font_body_italic
	for word in t.split(" "):
		var trial := word if cur == "" else cur + " " + word
		if f.get_string_size(trial, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width and cur != "":
			out_l.append(cur)
			cur = word
		else:
			cur = trial
	if cur != "":
		out_l.append(cur)
	return out_l
