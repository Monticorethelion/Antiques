extends Control
## P6 Swapline pickup: look the piece over BEFORE you pay. A hands-on mini-interaction:
##   * the piece sits big on a felt mat with four brass "look here" rings (surface, maker's mark, base and a
##     part that depends on what it is: joints, rim, movement, clasp...). Tap one to check it: the piece turns
##     over if needed, a loupe swings in over that spot and shows what's really there; each look costs minutes.
##   * a "listing photo vs in person" strip on the right pays off the blurry photo: whatever the photo hid gets
##     circled on the in-person view, and findings stack up underneath.
##   * only once you've looked do the choices appear: Pay / Ask for less (citing what you found) / Walk away.
##   var ins := Inspect.new(); ins.setup(listing, spots, price); add_child(ins)
##   signals: spot_checked(spot) (the scene makes the seller react), action("pay"|"ask"|"walk")

signal spot_checked(spot: Dictionary)
signal action(kind: String)

const Kit := preload("res://scenes/venues/thrift/p6_kit.gd")
const StockDrawer := preload("res://scenes/booth/stock_drawer.gd")
const ItemNode := preload("res://scenes/venues/thrift/p6_item.gd")
const Photo := preload("res://scenes/venues/online/swap_photo.gd")

const MAT := Rect2(404, 104, 476, 476)
const SIDE := Rect2(896, 104, 372, 476)
const LOUPE_SHADER := """
shader_type canvas_item;
uniform vec2 center = vec2(0.5);
uniform float zoom = 0.3;
void fragment() {
	vec2 d = UV - vec2(0.5);
	float r = length(d);
	if (r > 0.5) discard;
	vec4 c = texture(TEXTURE, center + d * zoom);
	vec3 bg = vec3(0.86, 0.8, 0.68);
	vec3 col = mix(bg, c.rgb, c.a);
	col *= 1.0 - smoothstep(0.36, 0.5, r) * 0.25;
	COLOR = vec4(col, 1.0);
}
"""
static var _loupe_shader: Shader

var listing: Dictionary = {}
var spots: Array = []
var price := 0
var deposit := 0
var checked: Array = []
var minutes := 0
var asked := false
var _item: Control
var _marks: Control
var _rings: Array = []
var _loupe: Control
var _loupe_tex: TextureRect
var _loupe_spot: Dictionary = {}
var _loupe_k := 0.0
var _side: Control
var _real: TextureRect
var _photo: Control
var _rows: VBoxContainer
var _actions: HBoxContainer
var _hint: Control
var _busy := false
var _t := 0.0
var _flip := 1.0

func setup(l: Dictionary, s: Array, p: int, dep := 0) -> void:
	listing = l
	spots = s
	price = p
	deposit = dep

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.25)
	# the piece, big, on the mat
	var id := str(listing.inst.id)
	var px := Kit.fit_px(id, 400, 340)
	_item = ItemNode.new()
	_item.setup(listing.inst, px, false)
	_item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_item.place(Vector2(MAT.get_center().x, MAT.end.y - 70))
	_item.pivot_offset = Vector2(px, px) * 0.5
	add_child(_item)
	_marks = Control.new()
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_marks.draw.connect(_draw_marks)
	add_child(_marks)
	for s in spots:
		var r := _Ring.new()
		r.spot = s
		r.ins = self
		r.position = spot_pos(s) - Vector2(38, 38)
		add_child(r)
		_rings.append(r)
	_build_loupe()
	_build_side()
	_hint = Control.new()
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.position = Vector2(MAT.position.x, 596)
	_hint.size = Vector2(864, 80)
	_hint.draw.connect(func():
		var r := Rect2(Vector2(0, 8), Vector2(_hint.size.x, 64))
		Palette.draw_paper(_hint, r, 77, Palette.PAPER_LIGHT, {"amp": 3.0, "alpha": 0.95})
		PIcons.draw(_hint, "search", Vector2(44, 40), 30, Palette.TEAL)
		_hint.draw_string(Palette.font_body_medium, Vector2(80, 48), "Tap a brass ring to check that part. Each look takes a few minutes.", HORIZONTAL_ALIGNMENT_LEFT, _hint.size.x - 100, 22, Palette.INK))
	add_child(_hint)
	_actions = HBoxContainer.new()
	_actions.position = Vector2(MAT.position.x, 600)
	_actions.size = Vector2(864, 76)
	_actions.add_theme_constant_override("separation", 14)
	_actions.visible = false
	add_child(_actions)

func _process(delta: float) -> void:
	_t += delta
	queue_redraw()
	_marks.queue_redraw()
	if _loupe:
		_loupe.queue_redraw()

## Screen position of a hotspot on the piece.
func spot_pos(s: Dictionary) -> Vector2:
	var vr: Rect2 = _item.visible_rect()
	var at: Vector2 = s.at
	return _item.position + vr.position + vr.size * at

# ------------------------------------------------------------------------------------------ checking
func check(s: Dictionary) -> void:
	if _busy or checked.has(s):
		return
	_busy = true
	for r in _rings:
		r.queue_redraw()
	PSfx.play("click", 0.9, -6.0)
	if bool(s.get("flip", false)):
		# turn the piece over to look underneath
		var tw := create_tween()
		tw.tween_property(_item, "scale", Vector2(1.0, 0.04), 0.16).set_ease(Tween.EASE_IN)
		tw.tween_callback(func(): _flip = -1.0)
		tw.tween_property(_item, "scale", Vector2(1.0, -1.0), 0.18).set_ease(Tween.EASE_OUT)
		await tw.finished
		PSfx.play("whoosh", 1.3, -12.0)
	# the loupe swings in over the spot
	_loupe_spot = s
	var b: Rect2 = _item.bounds
	(_loupe_tex.material as ShaderMaterial).set_shader_parameter("center", b.position + b.size * (s.at as Vector2))
	_loupe.position = screen_pos(s) - Vector2(90, 90)
	_loupe.position.x = clampf(_loupe.position.x, MAT.position.x + 4, MAT.end.x - 184)
	_loupe.position.y = clampf(_loupe.position.y, MAT.position.y + 40, MAT.end.y - 200)
	_loupe.visible = true
	var tl := create_tween()
	tl.tween_method(_set_loupe, 0.0, 1.0, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tl.finished
	GameState.advance_time(int(s.min))
	minutes += int(s.min)
	checked.append(s)
	var v := str(s.verdict)
	if v == "bad" or v == "fake":
		PSfx.play("error", 0.8, -8.0)
	elif v == "good":
		PSfx.play("chime", 1.3, -10.0)
	else:
		PSfx.play("blip", 0.8, -8.0)
	_add_row(s)
	spot_checked.emit(s)
	_real.queue_redraw()
	await get_tree().create_timer(1.1).timeout
	var tc := create_tween()
	tc.tween_method(_set_loupe, 1.0, 0.0, 0.2)
	await tc.finished
	_loupe.visible = false
	_loupe_spot = {}
	if _flip < 0:
		var tw2 := create_tween()
		tw2.tween_property(_item, "scale", Vector2(1.0, 0.04), 0.16)
		tw2.tween_callback(func(): _flip = 1.0)
		tw2.tween_property(_item, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		await tw2.finished
	_busy = false
	for r in _rings:
		r.queue_redraw()
	_refresh_actions()

func _set_loupe(v: float) -> void:
	_loupe_k = v
	_loupe.scale = Vector2.ONE * (0.3 + 0.7 * clampf(v, 0.0, 1.2))
	_loupe.modulate.a = clampf(v, 0.0, 1.0)

## Where a spot is on screen right now (follows the piece when it's turned over).
func screen_pos(s: Dictionary) -> Vector2:
	var vr: Rect2 = _item.visible_rect()
	var at: Vector2 = s.at
	var lp := vr.position + vr.size * at
	if _flip < 0:
		lp.y = _item.px - lp.y
	return _item.position + lp

func bad_findings() -> Array:
	var out: Array = []
	for s in checked:
		if str(s.verdict) in ["bad", "fake"]:
			out.append(s)
	return out

func set_price(p: int) -> void:
	price = p
	_refresh_actions()

func _refresh_actions() -> void:
	if checked.is_empty():
		return
	_hint.visible = false
	_actions.visible = true
	for c in _actions.get_children():
		c.queue_free()
	var pay := BrassButton.make("Pay %s" % Palette.money_str(maxi(0, price - deposit)), "money", 260, 72)
	pay.icon_name = "coin"
	pay.pressed.connect(func(): if not _busy: action.emit("pay"))
	_actions.add_child(pay)
	var bad := bad_findings()
	if not bad.is_empty() and not asked:
		var ask := BrassButton.make("Ask for less (%d issue%s)" % [bad.size(), "" if bad.size() == 1 else "s"], "teal", 330, 72)
		ask.icon_name = "speech"
		ask.pressed.connect(func():
			if _busy:
				return
			asked = true
			action.emit("ask"))
		_actions.add_child(ask)
	var walk := BrassButton.make("Walk away", "rose", 240, 72)
	walk.pressed.connect(func(): if not _busy: action.emit("walk"))
	_actions.add_child(walk)

# ------------------------------------------------------------------------------------------ drawing
func _draw() -> void:
	# felt inspection mat on the bench/trunk, with a header tab
	Palette.draw_round_rect(self, Rect2(MAT.position + Vector2(5, 7), MAT.size), 22, Color(0, 0, 0, 0.3))
	Palette.draw_round_rect(self, MAT, 22, Color("#2f5a4e"), Color("#1d3a32"), 4)
	Palette.draw_round_rect(self, MAT.grow(-12), 16, Color("#36685a"))
	for i in 12:
		var y := MAT.position.y + 30 + i * 38
		draw_line(Vector2(MAT.position.x + 16, y), Vector2(MAT.end.x - 16, y + 6), Color(1, 1, 1, 0.025), 2)
	Palette.draw_glow(self, MAT.get_center() + Vector2(-60, -60), 260, Color(1, 0.9, 0.6, 0.12))
	var tab := Rect2(MAT.position.x + 24, MAT.position.y - 18, 250 if minutes == 0 else 330, 44)
	Palette.draw_round_rect(self, Rect2(tab.position + Vector2(2, 3), tab.size), 10, Color(0, 0, 0, 0.3))
	Palette.draw_round_rect(self, tab, 10, Palette.PAPER_LIGHT, Palette.INK, 2)
	PIcons.draw(self, "search", tab.position + Vector2(28, 22), 24, Palette.TEAL)
	draw_string(Palette.font_ui_black, tab.position + Vector2(52, 31), "LOOK IT OVER", HORIZONTAL_ALIGNMENT_LEFT, -1, 23, Palette.INK)
	if minutes > 0:
		draw_string(Palette.font_ui_black, tab.position + Vector2(246, 31), "%d min" % minutes, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Palette.ink(Palette.ROSE))
	# progress pips (n of 4 checked)
	for i in spots.size():
		var c := Vector2(MAT.end.x - 30 - (spots.size() - 1 - i) * 26, MAT.position.y + 26)
		draw_circle(c, 8, Palette.BRASS if i < checked.size() else Color(1, 1, 1, 0.2))
		draw_arc(c, 8, 0, TAU, 16, Color(Palette.INK, 0.5), 1.5, true)
	# the piece's contact shadow on the felt
	var bp: Vector2 = _item.base_point()
	draw_set_transform(bp, 0, Vector2(1, 0.22))
	draw_circle(Vector2.ZERO, _item.visible_rect().size.x * 0.45, Color(0, 0, 0, 0.25))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func _draw_marks() -> void:
	if _flip < 0:
		return
	for s in checked:
		_draw_mark(_marks, s, spot_pos(s), 1.0, false)

## A finding drawn on the piece (or, scaled up, inside the loupe).
func _draw_mark(ci: CanvasItem, s: Dictionary, p: Vector2, k: float, in_loupe: bool) -> void:
	var m := str(s.get("mark", "ok"))
	var red := Color("#c0392b")
	var r := RandomNumberGenerator.new()
	r.seed = hash(str(s.key))
	match m:
		"crack", "repair":
			var pts := PackedVector2Array()
			var x := -46.0 * k
			while x < 46.0 * k:
				pts.append(p + Vector2(x, r.randf_range(-7, 7) * k + x * 0.25))
				x += 9.0 * k
			ci.draw_polyline(pts, Color(Palette.INK, 0.9), 2.6 * k, true)
			if m == "repair":
				ci.draw_polyline(pts, Color("#e0b060", 0.8), 1.4 * k, true)
			if not in_loupe:
				ci.draw_arc(p, 40, 0, TAU, 32, red, 3.5, true)
		"chip", "loose":
			for i in 3:
				var c := p + Vector2(r.randf_range(-30, 30), r.randf_range(-10, 10)) * k
				ci.draw_colored_polygon(PackedVector2Array([c, c + Vector2(10, -4) * k, c + Vector2(6, 8) * k]), Color("#efe2c4"))
				ci.draw_polyline(PackedVector2Array([c, c + Vector2(10, -4) * k, c + Vector2(6, 8) * k, c]), Color(Palette.INK, 0.8), 1.6 * k)
			if not in_loupe:
				ci.draw_arc(p, 36, 0, TAU, 32, red, 3.5, true)
		"grime":
			for i in 7:
				ci.draw_circle(p + Vector2(r.randf_range(-30, 30), r.randf_range(-20, 20)) * k, r.randf_range(4, 10) * k, Color("#4a3a26", 0.35))
			if not in_loupe:
				ci.draw_arc(p, 32, 0, TAU, 32, Color("#c9a24a"), 3.0, true)
		"fake", "wrong":
			if in_loupe:
				ci.draw_rect(Rect2(p - Vector2(46, 16) * k, Vector2(92, 32) * k), Color("#3a5aa0", 0.55))
				ci.draw_string(Palette.font_ui_black, p + Vector2(-40, 8) * k, "MADE IN" if m == "fake" else "MARK", HORIZONTAL_ALIGNMENT_LEFT, -1, int(15 * k), Color(1, 1, 1, 0.8))
			else:
				ci.draw_circle(p, 20, red)
				ci.draw_line(p + Vector2(-8, -8), p + Vector2(8, 8), Color.WHITE, 4)
				ci.draw_line(p + Vector2(8, -8), p + Vector2(-8, 8), Color.WHITE, 4)
		_:
			if not in_loupe:
				ci.draw_circle(p, 18, Palette.MONEY)
				ci.draw_polyline(PackedVector2Array([p + Vector2(-8, 0), p + Vector2(-2, 7), p + Vector2(9, -7)]), Color.WHITE, 4, true)

func _build_loupe() -> void:
	if _loupe_shader == null:
		_loupe_shader = Shader.new()
		_loupe_shader.code = LOUPE_SHADER
	_loupe = Control.new()
	_loupe.size = Vector2(180, 180)
	_loupe.pivot_offset = Vector2(90, 90)
	_loupe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loupe.visible = false
	_loupe_tex = TextureRect.new()
	_loupe_tex.texture = ItemDB.art(str(listing.inst.id))
	_loupe_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_loupe_tex.size = Vector2(164, 164)
	_loupe_tex.position = Vector2(8, 8)
	_loupe_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = _loupe_shader
	m.set_shader_parameter("zoom", 0.26)
	_loupe_tex.material = m
	_loupe.add_child(_loupe_tex)
	var over := Control.new()
	over.size = _loupe.size
	over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	over.draw.connect(func():
		if _loupe_spot.is_empty():
			return
		_draw_mark(over, _loupe_spot, Vector2(90, 90), 1.6, true)
		# brass rim + glass glint + handle
		over.draw_arc(Vector2(90, 90), 84, 0, TAU, 48, Palette.INK, 9, true)
		over.draw_arc(Vector2(90, 90), 84, 0, TAU, 48, Palette.BRASS, 6, true)
		over.draw_arc(Vector2(90, 90), 70, PI * 1.1, PI * 1.45, 12, Color(1, 1, 1, 0.5), 5, true)
		var v := str(_loupe_spot.verdict)
		var col: Color = {"good": Palette.MONEY, "meh": Palette.BRASS_DARK, "bad": Palette.DANGER, "fake": Palette.DANGER}.get(v, Palette.INK)
		var word: String = {"good": "LOOKS RIGHT", "meh": "JUST DIRT", "bad": "PROBLEM", "fake": "FAKE"}.get(v, "")
		var fw := Palette.font_ui_black.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 22
		Palette.draw_round_rect(over, Rect2(90 - fw * 0.5, 160, fw, 30), 15, col, Palette.INK, 2)
		over.draw_string(Palette.font_ui_black, Vector2(90 - fw * 0.5 + 11, 182), word, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE))
	_loupe.add_child(over)
	_loupe.draw.connect(func(): over.queue_redraw())
	add_child(_loupe)

# ------------------------------------------------------------------------------------------ side panel
func _build_side() -> void:
	_side = Control.new()
	_side.position = SIDE.position
	_side.size = SIDE.size
	_side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_side.draw.connect(func():
		var r := Rect2(Vector2.ZERO, _side.size)
		Palette.draw_paper(_side, r, 91, Palette.PAPER_LIGHT, {"amp": 3.0, "shadow": 1.4})
		_side.draw_string(Palette.font_ui_black, Vector2(20, 34), "LISTING PHOTO", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("#c95a43"))
		_side.draw_string(Palette.font_ui_black, Vector2(196, 34), "IN PERSON", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Palette.ink(Palette.TEAL))
		_side.draw_string(Palette.font_title_bold, Vector2(172, 120), "vs", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(Palette.INK, 0.5))
		var title := str(listing.title)
		_side.draw_string(Palette.font_body_italic, Vector2(20, 214), "“%s”" % StockDrawer.fit(Palette.font_body_italic, title, 18, _side.size.x - 56), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(Palette.INK, 0.75))
		_side.draw_line(Vector2(20, 228), Vector2(_side.size.x - 20, 228), Color(Palette.INK, 0.2), 2)
		_side.draw_string(Palette.font_ui_black, Vector2(20, 254), "WHAT YOU FOUND", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Palette.INK)
		if checked.is_empty():
			_side.draw_string(Palette.font_body_italic, Vector2(20, 290), "Nothing yet.", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(Palette.INK, 0.5)))
	add_child(_side)
	_photo = Photo.new()
	_photo.setup(listing, 0)
	_photo.position = Vector2(16, 46)
	_photo.size = Vector2(156, 150)
	_side.add_child(_photo)
	var frame := Control.new()
	frame.position = Vector2(196, 46)
	frame.size = Vector2(156, 150)
	frame.clip_contents = true
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.draw.connect(func(): frame.draw_rect(Rect2(Vector2.ZERO, frame.size), Color("#e8dcc4")))
	_side.add_child(frame)
	_real = TextureRect.new()
	_real.texture = ItemDB.thumb(str(listing.inst.id), 256)
	_real.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_real.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var b := Kit.art_bounds(str(listing.inst.id))
	var s := minf(140.0 / b.size.x, 134.0 / b.size.y)
	_real.size = Vector2(s, s)
	_real.position = Vector2(78, 75) - (b.position + b.size * 0.5) * s
	_real.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ItemDB.apply_look(_real, listing.inst)
	frame.add_child(_real)
	var circ := Control.new()
	circ.size = frame.size
	circ.mouse_filter = Control.MOUSE_FILTER_IGNORE
	circ.draw.connect(func():
		for sp in checked:
			if bool(sp.get("photo_hid", false)) or str(sp.verdict) == "fake":
				var at: Vector2 = sp.at
				var c := _real.position + (b.position + b.size * at) * _real.size.x
				circ.draw_arc(c, 18, 0, TAU, 24, Color("#c0392b"), 3.5, true)
		circ.draw_rect(Rect2(Vector2.ZERO, circ.size), Palette.INK, false, 3))
	frame.add_child(circ)
	_real.draw.connect(func(): circ.queue_redraw())
	var pf := Control.new()
	pf.position = _photo.position
	pf.size = _photo.size
	pf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pf.draw.connect(func(): pf.draw_rect(Rect2(Vector2.ZERO, pf.size), Palette.INK, false, 3))
	_side.add_child(pf)
	_rows = VBoxContainer.new()
	_rows.position = Vector2(16, 266)
	_rows.size = Vector2(_side.size.x - 32, 200)
	_rows.add_theme_constant_override("separation", 6)
	_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_side.add_child(_rows)

func _add_row(s: Dictionary) -> void:
	_side.queue_redraw()
	var v := str(s.verdict)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ic := Control.new()
	ic.custom_minimum_size = Vector2(28, 28)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.draw.connect(func():
		var col: Color = {"good": Palette.MONEY, "meh": Palette.BRASS_DARK, "bad": Palette.DANGER, "fake": Palette.DANGER}.get(v, Palette.INK)
		ic.draw_circle(Vector2(14, 16), 12, col)
		if v == "good":
			ic.draw_polyline(PackedVector2Array([Vector2(8, 16), Vector2(12, 21), Vector2(20, 11)]), Color.WHITE, 3, true)
		elif v == "meh":
			ic.draw_string(Palette.font_ui_black, Vector2(10, 22), "~", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)
		else:
			ic.draw_string(Palette.font_ui_black, Vector2(11, 23), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color.WHITE))
	row.add_child(ic)
	var t := Kit.rich("[b]%s[/b] [color=#6e5646](%d min)[/color]  %s" % [str(s.label), int(s.min), str(s.text)], 17, _rows.size.x - 40)
	t.add_theme_font_override("normal_font", Palette.font_ui_semibold)
	t.add_theme_font_override("bold_font", Palette.font_ui_black)
	t.custom_minimum_size.x = _rows.size.x - 40
	row.add_child(t)
	row.modulate.a = 0.0
	_rows.add_child(row)
	create_tween().tween_property(row, "modulate:a", 1.0, 0.25)
	_fit_rows()

## Four long findings still end above the card's edge.
func _fit_rows() -> void:
	for fs in [17, 16, 15, 14]:
		for r in _rows.get_children():
			var t: Control = r.get_child(1)
			t.add_theme_font_size_override("normal_font_size", fs)
			t.add_theme_font_size_override("bold_font_size", fs)
		await get_tree().process_frame
		if not is_inside_tree() or _rows.position.y + _rows.get_combined_minimum_size().y <= SIDE.size.y - 16.0:
			return

# ------------------------------------------------------------------------------------------ ring
class _Ring extends Control:
	var spot: Dictionary = {}
	var ins: Control
	var _t := 0.0
	func _init() -> void:
		size = Vector2(76, 76)
		mouse_filter = Control.MOUSE_FILTER_STOP
	func _process(d: float) -> void:
		_t = PatinaSettings.loop_time(_t + d)
		queue_redraw()
	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			ins.check(spot)
	func _draw() -> void:
		var done: bool = ins.checked.has(spot)
		if done or ins._flip < 0:
			return
		var c := size * 0.5
		var pulse := 0.5 + 0.5 * sin(_t * 3.2 + position.x * 0.02)
		draw_circle(c, 26 + 6 * pulse, Color(1, 0.92, 0.6, 0.18 * (1.0 - pulse)))
		draw_circle(c + Vector2(1, 2), 22, Color(0, 0, 0, 0.3))
		draw_circle(c, 22, Color(Palette.PAPER_LIGHT, 0.92))
		draw_arc(c, 22, 0, TAU, 32, Palette.INK, 3.5, true)
		draw_arc(c, 19, 0, TAU, 32, Palette.BRASS, 3.0, true)
		PIcons.draw(self, "search", c, 22, Palette.INK)
		# label chip under the ring
		var txt := "%s · %dm" % [str(spot.label), int(spot.min)]
		var fw := Palette.font_ui_black.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 18
		var r := Rect2(c.x - fw * 0.5, c.y + 26, fw, 26)
		Palette.draw_round_rect(self, Rect2(r.position + Vector2(1, 2), r.size), 13, Color(0, 0, 0, 0.3))
		Palette.draw_round_rect(self, r, 13, Palette.INK)
		draw_string(Palette.font_ui_black, r.position + Vector2(9, 19), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.PAPER_LIGHT)
