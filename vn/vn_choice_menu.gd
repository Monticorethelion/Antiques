class_name VNChoiceMenu
extends Control
## Choice options as tappable paper cards, staggering in one by one just above the dialogue box.
## With characters on stage (`docked` = true, set by VN) the cards dock in a column on the right
## while VN slides the busts to the left half, so no face or torso is ever covered; a feathered
## gradient darkens only the card column. With nobody on stage the cards stack centred, with a
## soft radial vignette and a feathered gradient that starts above the first card.
## The picked card lights up brass and pops; the others drop away.
## Emits `chosen(index)` with the index into the list passed to open().

signal chosen(index: int)

var _cards: Array = []
var _busy := false

class ChoiceCard extends FaceButton:
	var idx := 0
	var seed := 0
	var tilt := 0.0
	var picked := false
	func _init() -> void:
		super._init()
		add_theme_font_override("font", Palette.font_body_medium)
		add_theme_font_size_override("font_size", PatinaSettings.story_size(23))
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			add_theme_color_override(k, Palette.INK)
		var pad := StyleBoxEmpty.new()
		pad.content_margin_left = 76
		pad.content_margin_right = 52
		for s in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			add_theme_stylebox_override(s, pad)
		alignment = HORIZONTAL_ALIGNMENT_LEFT
		autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		custom_minimum_size = Vector2(CARD_W, CARD_H)
	## The height its text needs on a card `w` wide. A button only knows that once it has been drawn, and
	## larger text on two rows is taller than the usual card.
	func height_at(w: float) -> float:
		if not PatinaSettings.large_text:
			return CARD_H
		var words := get_theme_font("font").get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, w - 128.0, get_theme_font_size("font_size"))
		return maxf(CARD_H, ceilf(words.y) + 16.0)
	func _draw_face(f: Control, r: Rect2, state: String) -> void:
		var down := state == "pressed" or picked
		var col := Palette.PAPER_LIGHT if not down else Palette.MANILA
		if picked:
			f.draw_rect(r.grow(7), Color(Palette.GLOW, 0.35))
			f.draw_rect(r.grow(3), Color(Palette.BRASS, 0.9))
		Palette.draw_paper(f, r, seed, col, {"amp": 3.0, "shadow": 0.6 if down else 1.4, "shadow_scale": 1.5})
		if down:
			f.draw_rect(Rect2(r.position + Vector2(6, 6), r.size - Vector2(12, 12)), Color(Palette.BRASS_DARK, 0.7), false, 2.0)
		var c := Vector2(40, r.size.y * 0.5)
		f.draw_circle(c + Vector2(1, 2), 19, Color(Palette.INK, 0.25))
		f.draw_circle(c, 19, Palette.BRASS_DARK)
		f.draw_circle(c - Vector2(0, 1), 17, Palette.BRASS if not down else Palette.GLOW)
		f.draw_arc(c, 13, 0, TAU, 24, Color(Palette.BRASS_LIGHT, 0.8), 1.5, true)
		var fnt: Font = Palette.font_title_black
		var s := str(idx + 1)
		var w := fnt.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		f.draw_string(fnt, c + Vector2(-w * 0.5, 7), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Palette.INK)
		# small brass chevron on the right: "tap me"
		var cx := r.size.x - 28.0
		var cy := r.size.y * 0.5
		f.draw_polyline(PackedVector2Array([Vector2(cx - 5, cy - 8), Vector2(cx + 3, cy), Vector2(cx - 5, cy + 8)]), Color(Palette.BRASS_DARK, 0.85), 3.0, true)

const CARD_W := 600.0
## Width of the cards when docked on the right, and their margin from the screen edge.
const DOCK_W := 520.0
const DOCK_MARGIN := 36.0
const CARD_H := 70.0
const GAP := 10.0
## Bottom of the card stack, measured up from the bottom of the screen (just above the box ribbon).
const STACK_BOTTOM := 172.0
## The darkening gradient behind the cards starts (fully clear) this far above the first card
## and reaches full strength at the card tops.
const FEATHER := 100.0

var _dim := 0.0
var _strip := Rect2()
## true: dock the cards on the right (VN sets this when characters are on stage).
var docked := false
var _dock_x := 0.0
## Extra room the dialogue box takes for a long prompt (VN keeps this up to date).
var lift := 0.0:
	set(v):
		if is_equal_approx(lift, v):
			return
		lift = v
		_replace()
var _slides: Array[Tween] = []

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	resized.connect(_replace)

func _set_dim(v: float) -> void:
	_dim = v
	queue_redraw()

func _ready() -> void:
	Palette.settings_changed.connect(_on_settings)

## "Larger story text" was switched with cards up: deal them again at their new size.
func _on_settings() -> void:
	if not _cards.is_empty() and not _busy and _cards[0].get_theme_font_size("font_size") != PatinaSettings.story_size(23):
		open(_cards.map(func(c): return c.text))

static var _vig_tex: GradientTexture2D

static func _vignette() -> GradientTexture2D:
	if _vig_tex:
		return _vig_tex
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.12), Color(1, 1, 1, 1.0)])
	_vig_tex = GradientTexture2D.new()
	_vig_tex.gradient = g
	_vig_tex.fill = GradientTexture2D.FILL_RADIAL
	_vig_tex.fill_from = Vector2(0.5, 0.42)
	_vig_tex.fill_to = Vector2(1.08, 0.42)
	_vig_tex.width = 256
	_vig_tex.height = 144
	return _vig_tex

func _draw() -> void:
	if _dim <= 0.0:
		return
	if docked:
		# faces stay lit on the left; only the card column on the right falls into soft shadow
		draw_texture_rect(_vignette(), Rect2(Vector2.ZERO, size), false, Color(Palette.NIGHT, 0.3 * _dim))
		var left := _dock_x - FEATHER * 1.4
		var full := _dock_x - 12.0
		var n := 12
		for i in n:
			var x0 := lerpf(left, full, float(i) / n)
			var x1 := lerpf(left, full, float(i + 1) / n)
			var c0 := Color(Palette.NIGHT, smoothstep(0.0, 1.0, float(i) / n) * 0.42 * _dim)
			var c1 := Color(Palette.NIGHT, smoothstep(0.0, 1.0, float(i + 1) / n) * 0.42 * _dim)
			draw_polygon(PackedVector2Array([Vector2(x0, 0), Vector2(x1, 0), Vector2(x1, size.y), Vector2(x0, size.y)]), PackedColorArray([c0, c1, c1, c0]))
		draw_rect(Rect2(full, 0, size.x - full, size.y), Color(Palette.NIGHT, 0.42 * _dim))
		return
	# 1) full-screen radial vignette: edges and corners fall into warm shadow, faces stay lit
	draw_texture_rect(_vignette(), Rect2(Vector2.ZERO, size), false, Color(Palette.NIGHT, 0.55 * _dim))
	# 2) feathered gradient from just below the chins down to the box (no hard edges)
	if _strip.size.y > 0.0:
		var top := _strip.position.y
		var full := top + FEATHER
		var n := 10
		for i in n:
			var y0 := lerpf(top, full, float(i) / n)
			var y1 := lerpf(top, full, float(i + 1) / n)
			var a0 := smoothstep(0.0, 1.0, float(i) / n) * 0.40 * _dim
			var a1 := smoothstep(0.0, 1.0, float(i + 1) / n) * 0.40 * _dim
			var c0 := Color(Palette.NIGHT, a0)
			var c1 := Color(Palette.NIGHT, a1)
			draw_polygon(PackedVector2Array([Vector2(0, y0), Vector2(size.x, y0), Vector2(size.x, y1), Vector2(0, y1)]), PackedColorArray([c0, c0, c1, c1]))
		draw_rect(Rect2(0, full, size.x, size.y - full), Color(Palette.NIGHT, 0.40 * _dim))

func open(options: Array) -> void:
	for c in _cards:
		c.queue_free()
	_cards.clear()
	_busy = false
	visible = true
	PSfx.play("page", 1.1, -8.0)
	create_tween().tween_method(_set_dim, 0.0, 1.0, 0.25)
	var cw := DOCK_W if docked else CARD_W
	for i in options.size():
		var card := ChoiceCard.new()
		card.text = str(options[i])
		card.idx = i
		card.seed = 300 + i * 17
		card.custom_minimum_size = Vector2(cw, card.height_at(cw))
		card.pressed.connect(_on_pick.bind(i))
		add_child(card)
		card.size = Vector2(cw, CARD_H)
		card.reset_size()
		_cards.append(card)
		var h := maxf(card.get_combined_minimum_size().y, CARD_H)
		card.custom_minimum_size = Vector2(cw, h)
		card.size = Vector2(cw, h)
		card.pivot_offset = card.size * 0.5
	var spots := _spots()
	_slides.clear()
	for i in _cards.size():
		var card: ChoiceCard = _cards[i]
		card.position = spots[i]
		card.modulate.a = 0.0
		if docked:
			card.position.x += 40   # docked cards slide in from the right edge
		else:
			card.position.y += 26
		card.scale = Vector2(0.96, 0.96)
		var d := 0.08 + i * 0.09
		var tw := card.create_tween().set_parallel(true)
		tw.tween_property(card, "modulate:a", 1.0, 0.18).set_delay(d)
		tw.tween_property(card, "position", spots[i], 0.34).set_delay(d).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(card, "scale", Vector2.ONE, 0.3).set_delay(d).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_slides.append(tw)

## Where each card belongs for the size the screen has now: stacked upward from just above the
## dialogue box, so the cards sit at chest height.
func _spots() -> Array[Vector2]:
	var out: Array[Vector2] = []
	if _cards.is_empty():
		return out
	var cw: float = _cards[0].size.x
	var total := -GAP
	for c in _cards:
		total += c.size.y + GAP
	var y := maxf(16.0, size.y - STACK_BOTTOM - lift - total)
	_strip = Rect2(0, y - 24.0, size.x, total)
	_dock_x = size.x - DOCK_MARGIN - cw
	for c in _cards:
		out.append(Vector2(roundf(_dock_x if docked else (size.x - cw) * 0.5), y))
		y += c.size.y + GAP
	return out

## The screen changed shape with cards up (a foldable opening or closing): put them where they
## belong now. A slide-in still running would pull them back to the old spot, so it ends here.
func _replace() -> void:
	if _cards.is_empty() or _busy:
		return
	for tw in _slides:
		if tw and tw.is_valid():
			tw.kill()
	_slides.clear()
	var spots := _spots()
	for i in _cards.size():
		_cards[i].position = spots[i]
		_cards[i].modulate.a = 1.0
		_cards[i].scale = Vector2.ONE
	queue_redraw()

func _on_pick(i: int) -> void:
	if _busy:
		return
	_busy = true
	PSfx.play("chime", 1.0, -8.0)
	for k in _cards.size():
		var c: Control = _cards[k]
		var tw := c.create_tween().set_parallel(true)
		if k == i:
			c.picked = true
			c.queue_redraw()
			c._face.queue_redraw()
			tw.tween_property(c, "scale", Vector2(1.06, 1.06), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(c, "modulate:a", 0.0, 0.2).set_delay(0.34)
		else:
			tw.tween_property(c, "modulate:a", 0.0, 0.18)
			tw.tween_property(c, "position:y", c.position.y + 18, 0.2)
	create_tween().tween_method(_set_dim, 1.0, 0.0, 0.4).set_delay(0.15)
	await get_tree().create_timer(0.56).timeout
	close()
	chosen.emit(i)

func close() -> void:
	for c in _cards:
		c.queue_free()
	_cards.clear()
	visible = false
