extends Control
## One venue marker on the hub's town map (P8): a pulsing ring around the painted pin, an invisible
## tap target over the pin itself, and a paper tag (name + travel time / open status) next to it.
## Emits `pressed(key)`. Position this control at the pin tip in screen space.

signal pressed(key: String)

const HV := preload("res://scenes/hub/hub_venues.gd")

var key := ""
var title := ""
var status_text := ""
var status_col := Palette.MONEY
var open := true
var highlight := false     # story/event today: golden ring + star
var guide := false         # the first morning (HV.first_morning): a soft brass pulse, start here
var quiet := false         # the first morning: in the shade, it can wait
var teaser := ""           # tiny third line: today's hook ("Sale today: the Whitcombe house")
var badge := ""            # rw5 venue rhythm: a ribbon on the tag's top edge ("NEW RACKS TODAY", "PICKED OVER")
var badge_col := Palette.TEAL
var tag_offset := Vector2(30, -10)
## rw21 r2: the widest the tag may be (the Estate Sale's narrows once the riverbank's tag is beside it)
var tag_max_w := 262.0
## rw19: the tag sits exactly at tag_offset (a negative x doesn't flip it to the pin's left)
var tag_exact := false
## rw19: a place the painted town map doesn't have (the Historical Society): the pin and a little schoolhouse
## are drawn here instead
var painted := false
var _t := randf() * 10.0
var _tag: _Tag
var _hit: Button

class _Tag extends FaceButton:
	var owner_pin
	var seed := 3
	func _draw_face(f: Control, r: Rect2, state: String) -> void:
		var p = owner_pin
		var rr := Rect2(r.position + Vector2(0, 4 if state == "pressed" else 2), r.size - Vector2(0, 6))
		var col := Palette.PAPER if p.open else Palette.PAPER_DARK
		Palette.draw_paper(f, rr, seed, col, {"amp": 2.5, "shadow": 1.3, "specks": false})
		# colour stripe for the venue
		var stripe := Rect2(rr.position + Vector2(6, 7), Vector2(5, rr.size.y - 14))
		f.draw_rect(stripe, HV.VENUES[p.key].color)
		var fnt: Font = Palette.font_ui_black
		var fs := 19
		f.draw_string(fnt, rr.position + Vector2(20, 27), p.title, HORIZONTAL_ALIGNMENT_LEFT, rr.size.x - 28, fs, Palette.INK if p.open or p.quiet else Palette.INK_SOFT)
		var f2: Font = Palette.font_ui_bold
		f.draw_circle(rr.position + Vector2(25, 45), 5, p.status_col)
		f.draw_string(f2, rr.position + Vector2(36, 51), p.status_text, HORIZONTAL_ALIGNMENT_LEFT, rr.size.x - 40, 16, Palette.ink(p.status_col))
		if p.teaser != "":
			var tc := Palette.PLUM.darkened(0.1) if not p.highlight else Palette.ink(Palette.ROSE)
			f.draw_line(rr.position + Vector2(18, 60), rr.position + Vector2(rr.size.x - 12, 60), Color(Palette.INK, 0.15), 1.0)
			f.draw_string(Palette.font_hand, rr.position + Vector2(18, 80), p.teaser, HORIZONTAL_ALIGNMENT_LEFT, rr.size.x - 28, 21, tc)
		if p.highlight and p.badge == "":
			PIcons.draw(f, "star", rr.position + Vector2(rr.size.x - 14, 14), 18, Palette.BRASS_DARK)
		if p.badge != "":
			_draw_badge(f, rr, p)
		if not p.open:
			# a pencilled "closed" diagonal
			f.draw_line(rr.position + Vector2(14, rr.size.y - 10), rr.position + Vector2(rr.size.x - 10, 10), Color(Palette.ROSE, 0.25), 2.0, true)

	## The rhythm ribbon: a little paper label pinned over the tag's top-right corner, tilted.
	func _draw_badge(f: Control, rr: Rect2, p) -> void:
		var fs := 16
		var tw := Palette.font_ui_black.get_string_size(p.badge, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var w := tw + 22
		var c := Vector2(rr.end.x - w * 0.5 - 4, rr.position.y - 9)
		f.draw_set_transform(c, 0.035, Vector2.ONE)
		var r := Rect2(-w * 0.5, -13, w, 26)
		f.draw_rect(Rect2(r.position + Vector2(2, 3), r.size), Color(0, 0, 0, 0.22))
		f.draw_rect(r, p.badge_col)
		# notched ribbon ends
		for side in [-1.0, 1.0]:
			var x: float = r.position.x if side < 0 else r.end.x
			f.draw_colored_polygon(PackedVector2Array([Vector2(x, r.position.y), Vector2(x + side * 8, r.position.y), Vector2(x + side * 3, 0), Vector2(x + side * 8, r.end.y), Vector2(x, r.end.y)]), p.badge_col.darkened(0.18))
		f.draw_rect(r.grow(-2.5), Color(Palette.PAPER, 0.35), false, 1.0)
		f.draw_string(Palette.font_ui_black, Vector2(-tw * 0.5, 6), p.badge, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Palette.PAPER)
		f.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hit = Button.new()
	_hit.flat = true
	_hit.focus_mode = Control.FOCUS_NONE
	var empty := StyleBoxEmpty.new()
	for s in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		_hit.add_theme_stylebox_override(s, empty)
	_hit.position = Vector2(-38, -72)
	_hit.size = Vector2(76, 86)
	_hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_hit.pressed.connect(func(): PSfx.play("click", 1.0, -6.0); pressed.emit(key))
	add_child(_hit)
	_tag = _Tag.new()
	_tag.owner_pin = self
	_tag.seed = hash(key) % 997
	_tag.text = title
	_tag.hide_text = true
	_tag.position = tag_offset
	_tag.pressed.connect(func(): pressed.emit(key))
	add_child(_tag)
	_size_tag()

func _size_tag() -> void:
	var w := maxf(Palette.font_ui_black.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x, Palette.font_ui_bold.get_string_size(status_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 14) + 42
	if badge != "":
		w = maxf(w, Palette.font_ui_black.get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 60)
	if teaser != "":
		w = maxf(w, Palette.font_hand.get_string_size(teaser, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x + 34)
	w = clampf(w, 190, maxf(190.0, tag_max_w))
	if teaser != "":
		while teaser.length() > 8 and Palette.font_hand.get_string_size(teaser, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x > w - 34:
			teaser = teaser.substr(0, teaser.length() - 2).strip_edges() + "…"
			teaser = teaser.replace("……", "…")
	_tag.size = Vector2(w, 94 if teaser != "" else 70)
	_tag.custom_minimum_size = _tag.size
	_tag.position = tag_offset
	if tag_offset.x < 0 and not tag_exact:
		_tag.position.x = -_tag.size.x - 30

func refresh() -> void:
	set_process(open)   # only an open place has the moving ring
	if _tag:
		_size_tag()
		if quiet:
			status_col = Palette.INK
		_tag.modulate = HV.QUIET if quiet else Color.WHITE
		_tag.queue_redraw()
		_tag._face.queue_redraw()
	queue_redraw()

func _process(d: float) -> void:
	_t = PatinaSettings.loop_time(_t + d)
	queue_redraw()

## rw19: the Historical Society isn't on the painted map: a little white schoolhouse with a bell cupola on the
## hill road, and a map pin in the venue's colour standing on it.
func _draw_painted() -> void:
	if key == "hartwells":
		_draw_city_sign()
		_draw_pin_head(Vector2(0, -14))
		return
	if key == "riverbank":
		_draw_dig()
		_draw_pin_head(Vector2(0, -10))
		return
	var ink := Palette.INK
	var b := Vector2(0, 14)
	draw_rect(Rect2(b + Vector2(-21, -6), Vector2(42, 20)), Color(0, 0, 0, 0.18))
	draw_rect(Rect2(b + Vector2(-20, -10), Vector2(40, 20)), Color("#f4ecdc"))
	for k in 3:
		draw_line(b + Vector2(-20, -4 + k * 6), b + Vector2(20, -4 + k * 6), Color(ink, 0.25), 1.0)
	draw_rect(Rect2(b + Vector2(-4, 0), Vector2(8, 10)), Color("#8a5a3b"))
	for wx in [-14.0, 8.0]:
		draw_rect(Rect2(b + Vector2(wx, -6), Vector2(6, 7)), Color("#a8c4c8"))
	var roof := PackedVector2Array([b + Vector2(-24, -10), b + Vector2(0, -24), b + Vector2(24, -10)])
	draw_colored_polygon(roof, Color("#7a3a2c"))
	draw_polyline(PackedVector2Array([roof[0], roof[1], roof[2], roof[0]]), ink, 1.6, true)
	draw_rect(Rect2(b + Vector2(-20, -10), Vector2(40, 20)), ink, false, 1.6)
	_draw_pin_head(Vector2(0, -6))

## rw21: the riverbank: a stub of the works' old wall, a heap of turned earth and a spade stuck in it.
func _draw_dig() -> void:
	var ink := Palette.INK
	var b := Vector2(0, 16)
	# the wall stub (brick, broken top)
	var wall := PackedVector2Array([b + Vector2(-24, 2), b + Vector2(-24, -18), b + Vector2(-18, -22), b + Vector2(-13, -16), b + Vector2(-8, -20), b + Vector2(-8, 2)])
	draw_colored_polygon(wall, Color("#a65a3e"))
	draw_polyline(PackedVector2Array([wall[0], wall[1], wall[2], wall[3], wall[4], wall[5]]), ink, 1.4, true)
	for k in 3:
		draw_line(b + Vector2(-24, -4 - k * 5), b + Vector2(-8, -4 - k * 5), Color(ink, 0.3), 1.0)
	# turned earth
	draw_colored_polygon(PackedVector2Array([b + Vector2(-6, 4), b + Vector2(4, -6), b + Vector2(16, -7), b + Vector2(26, 4)]), Color("#7a5a3c"))
	draw_line(b + Vector2(-8, 4), b + Vector2(28, 4), ink, 1.6, true)
	# the spade
	draw_line(b + Vector2(18, -6), b + Vector2(22, -26), Color("#6a4229"), 3.0, true)
	draw_line(b + Vector2(18, -27), b + Vector2(26, -25), Color("#6a4229"), 3.0, true)
	var blade := PackedVector2Array([b + Vector2(14, -8), b + Vector2(21, -7), b + Vector2(19, 1), b + Vector2(15, 0)])
	draw_colored_polygon(blade, Color("#9aa4a8"))
	draw_polyline(PackedVector2Array([blade[0], blade[1], blade[2], blade[3], blade[0]]), ink, 1.3, true)

## rw20: Hartwell's: a fingerpost where the river road leaves for the city (an arrow board pointing off the map's
## edge, a little grey skyline behind it).
func _draw_city_sign() -> void:
	var ink := Palette.INK
	var base := Vector2(0, 18)
	# the city, small and far off up the river road: a faded pencil skyline on the paper behind the post (r2:
	# inside the map, never past its edge)
	var sky := Color("#8e9a9c", 0.38)
	var hz := base + Vector2(-58, -30)
	for r in [Rect2(0, -8, 7, 8), Rect2(8, -14, 6, 14), Rect2(15, -5, 8, 5), Rect2(24, -11, 5, 11), Rect2(30, -7, 7, 7)]:
		draw_rect(Rect2(hz + r.position, r.size), sky)
		draw_rect(Rect2(hz + r.position, r.size), Color(ink, 0.22), false, 1.0)
	draw_line(hz + Vector2(-4, 0), hz + Vector2(42, 0), Color(ink, 0.22), 1.0)
	# the post and its arrow board
	draw_rect(Rect2(base + Vector2(-3, -30), Vector2(6, 34)), Color("#6a4229"))
	draw_rect(Rect2(base + Vector2(-3, -30), Vector2(6, 34)), ink, false, 1.4)
	var bd := PackedVector2Array([base + Vector2(-16, -28), base + Vector2(14, -28), base + Vector2(22, -21), base + Vector2(14, -14), base + Vector2(-16, -14)])
	draw_colored_polygon(bd, Color("#f4ecdc"))
	draw_polyline(PackedVector2Array([bd[0], bd[1], bd[2], bd[3], bd[4], bd[0]]), ink, 1.6, true)
	draw_line(base + Vector2(-11, -21), base + Vector2(10, -21), Color("#2c3a5c"), 2.0)
	draw_line(base + Vector2(6, -24), base + Vector2(10, -21), Color("#2c3a5c"), 2.0)
	draw_line(base + Vector2(6, -18), base + Vector2(10, -21), Color("#2c3a5c"), 2.0)

func _draw_pin_head(tip: Vector2) -> void:
	var ink := Palette.INK
	var col: Color = HV.VENUES[key].color if HV.VENUES.has(key) else Palette.ROSE
	var cc := tip + Vector2(0, -26)
	draw_circle(cc + Vector2(2, 3), 13, Color(0, 0, 0, 0.2))
	draw_colored_polygon(PackedVector2Array([tip, cc + Vector2(-11, 6), cc + Vector2(11, 6)]), col)
	draw_circle(cc, 13, col)
	draw_arc(cc, 13, deg_to_rad(150), deg_to_rad(390), 24, ink, 2.0, true)
	draw_line(cc + Vector2(-11, 7), tip, ink, 2.0, true)
	draw_line(cc + Vector2(11, 7), tip, ink, 2.0, true)
	draw_circle(cc, 5, Color("#f4ead7"))

func _draw() -> void:
	if painted:
		_draw_painted()
	# soft pulse ring under the painted pin's tip
	var c := Vector2(0, -2)
	var ph := fmod(_t * 0.6, 1.0)
	var col := Palette.GLOW if highlight else Color(1, 1, 1)
	if guide:
		var k := 0.5 + 0.5 * sin(_t * 3.0)
		draw_arc(c + Vector2(0, -10), 42 + 5 * k, 0, TAU, 48, Color(Palette.BRASS, 0.55 + 0.4 * k), 3.5, true)
		Palette.draw_round_rect(self, _tag.get_rect().grow(5 + 3 * k), 14, Color(Palette.GLOW, 0.35), Color(Palette.BRASS, 0.55 + 0.4 * k), 3)
	if open and not quiet:
		draw_arc(c, 10 + ph * 26, 0, TAU, 40, Color(col, (1.0 - ph) * (0.75 if highlight else 0.5)), 3.0, true)
		draw_circle(c, 5, Color(Palette.INK, 0.25))
	else:
		draw_circle(c, 6, Color(Palette.INK, 0.2))
	# a dotted leader from pin to tag (rw19 r2: a tag sitting straight above its pin gets a little pointer
	# down to the pin's head instead)
	if tag_exact:
		if _tag:
			var bx := clampf(0.0, _tag.position.x + 14.0, _tag.position.x + _tag.size.x - 14.0)
			var head := Vector2(0, -44) if painted else Vector2(0, -30)
			# rw20: a tag below the pin (Hartwell's) points up from its top edge to the pin's foot
			var below := _tag.position.y > head.y
			var by := _tag.position.y + 2.0 if below else _tag.position.y + _tag.size.y - 2.0
			var tip := Vector2(bx * 0.35, minf(0.0, by - 6)) if below else Vector2(head.x, maxf(head.y, by + 6))
			draw_colored_polygon(PackedVector2Array([Vector2(bx - 9, by), Vector2(bx + 9, by), tip]), Color("#f4ead7"))
			draw_polyline(PackedVector2Array([Vector2(bx - 9, by), tip, Vector2(bx + 9, by)]), Color(Palette.INK, 0.6), 1.5, true)
		return
	var tag_anchor := _tag.position + Vector2(0 if _tag.position.x > 0 else _tag.size.x, _tag.size.y * 0.5) if _tag else c
	var a := c + (tag_anchor - c).normalized() * 12
	var n := int(a.distance_to(tag_anchor) / 7)
	for i in n:
		var p := a.lerp(tag_anchor, float(i) / maxf(n, 1))
		draw_circle(p, 1.4, Color(Palette.INK, 0.45))
