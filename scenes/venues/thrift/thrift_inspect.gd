extends PModal
## P6 Second Chances: picking a piece up. No name, no rarity, no value — only what you can see and feel:
## Ike's masking-tape label, the sticker (if it's on this side), a rough age read, weight in the hand,
## where the wear sits, the grime, and — once you turn it over — the maker's mark (or a foil sticker, or
## nothing). keen_eye adds one tell to interpret. Your notebook chimes in only if you've met the piece
## before. Deciding whether it's a sleeper, a reproduction or just a $3 mug is the player's call.
##   var act: String = await ThriftInspect.present(entry, deal)   # "Into basket" | ""

const TData := preload("res://scenes/venues/thrift/thrift_data.gd")
const Clues := preload("res://scenes/venues/thrift/thrift_clues.gd")
const Sticker := preload("res://scenes/venues/thrift/p6_sticker.gd")

var e: Dictionary = {}
var deal: Dictionary = {}
var _front: Control
var _back: Control
var _face_holder: Control
var _flip_b: BrassButton
var _mark_val: Label
var _price_row: HBoxContainer
var _showing_back := false
var _flipping := false

static func present(entry: Dictionary, d: Dictionary) -> String:
	PSfx.play("pop", 1.0, -3.0)
	var m = load("res://scenes/venues/thrift/thrift_inspect.gd").new()
	m.e = entry
	m.deal = d
	m.dismiss_result = ""
	PModal.root_add(m)
	var r = await m.closed
	return str(r) if r != null else ""

func _build() -> void:
	panel_size = Vector2(1010, 0)
	panel.custom_minimum_size = panel_size
	panel.padding = 26
	var inst: Dictionary = e.inst
	var cl: Dictionary = e.clues
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 26)
	body.add_child(row)
	# ---- left: the piece in your hands, front or back ---------------------------------------------
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 12)
	row.add_child(left)
	var frame := PaperPanel.new()
	frame.paper_color = Palette.PAPER_LIGHT
	frame.custom_minimum_size = Vector2(360, 360)
	frame.padding = 14
	frame.tape = true
	frame.rotation = -0.02
	left.add_child(frame)
	_face_holder = Control.new()
	_face_holder.custom_minimum_size = Vector2(332, 332)
	_face_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(_face_holder)
	_front = Control.new()
	_front.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face_holder.add_child(_front)
	var art := ItemDB.make_art(inst, 256)
	art.custom_minimum_size = Vector2.ZERO
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_front.add_child(art)
	if not bool(e.get("hidden_tag", false)):
		_front.add_child(_sticker(Vector2(250, 250)))
	_back = Control.new()
	_back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back.visible = false
	_back.draw.connect(func():
		Clues.draw_mark_face(_back, Rect2(Vector2(8, 8), Vector2(316, 316)), inst, cl.mark, str(cl.place[0])))
	_face_holder.add_child(_back)
	if bool(e.get("hidden_tag", false)):
		_back.add_child(_sticker(Vector2(236, 30)))
	_flip_b = BrassButton.make(str(cl.place[1]), "wood", 360, 70)
	_flip_b.icon_name = "search"
	_flip_b.font_size = 21
	_flip_b.pressed.connect(_flip)
	left.add_child(_flip_b)

	# ---- right: what you can tell ------------------------------------------------------------------
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	col.custom_minimum_size = Vector2(560, 0)
	row.add_child(col)
	col.add_child(Kit_lbl("IKE'S MASKING-TAPE LABEL", Palette.font_ui_black, 16, Palette.INK_SOFT))
	var tape := TapeLabel.new()
	tape.text = str(cl.label)
	col.add_child(tape)
	_price_row = HBoxContainer.new()
	_price_row.add_theme_constant_override("separation", 10)
	col.add_child(_price_row)
	_refresh_price()
	col.add_child(_rule())
	_clue(col, "clock", "Age", str(cl.era))
	_clue(col, "bag", "In the hand", str(cl.feel))
	_clue(col, "eye", "Wear", "%s · %s" % [ItemDB.condition_label(inst), str(cl.wear)])
	_clue(col, "sparkle", "Grime", ItemDB.dirt_label(inst))
	_mark_val = _clue(col, "search", "Mark", "")
	_refresh_mark()
	if GameState.has_perk("keen_eye") and str(cl.hint) != "":
		var kp := PanelContainer.new()
		kp.add_theme_stylebox_override("panel", Palette.sb_flat(Color(Palette.BRASS_LIGHT, 0.35), Palette.BRASS, 2, 10))
		var kl := Label.new()
		kl.text = "Your eye catches: %s." % str(cl.hint)
		kl.add_theme_font_override("font", Palette.font_hand)
		kl.add_theme_font_size_override("font_size", 23)
		kl.add_theme_color_override("font_color", Palette.INK)
		kl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		kl.custom_minimum_size.x = 530
		kp.add_child(kl)
		col.add_child(kp)
	var nb := _notebook_line()
	if nb != "":
		var nl := Label.new()
		nl.text = nb
		nl.add_theme_font_override("font", Palette.font_body_italic)
		nl.add_theme_font_size_override("font_size", 18)
		nl.add_theme_color_override("font_color", Palette.TEAL.darkened(0.2))
		nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nl.custom_minimum_size.x = 540
		col.add_child(nl)
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sp.custom_minimum_size.y = 4
	col.add_child(sp)
	var ar := HBoxContainer.new()
	ar.add_theme_constant_override("separation", 16)
	col.add_child(ar)
	var b1 := BrassButton.make("Into basket", "teal", 210, 72)
	b1.icon_name = "bag"
	b1.pressed.connect(func(): close("Into basket"))
	ar.add_child(b1)
	var b2 := BrassButton.make("Put back", "paper", 170, 72)
	b2.pressed.connect(func(): close(""))
	ar.add_child(b2)
	if bool(e.get("flipped", false)):
		_show_back(true, true)

func Kit_lbl(t: String, f: Font, s: int, c: Color) -> Label:
	var l := Palette.label(t, f, s, c)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _rule() -> Control:
	var r := Control.new()
	r.custom_minimum_size = Vector2(540, 8)
	r.draw.connect(func(): r.draw_line(Vector2(0, 4), Vector2(540, 4), Color(Palette.INK, 0.18), 2))
	return r

func _clue(col: VBoxContainer, icon: String, cap: String, txt: String) -> Label:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	col.add_child(h)
	var ic := Control.new()
	ic.custom_minimum_size = Vector2(30, 30)
	ic.draw.connect(func(): PIcons.draw(ic, icon, Vector2(15, 15), 24, Palette.TEAL))
	h.add_child(ic)
	var c := Palette.label(cap, Palette.font_ui_black, 16, Palette.INK_SOFT)
	c.custom_minimum_size = Vector2(108, 0)
	h.add_child(c)
	var v := Palette.label(txt, Palette.font_body_medium, 19, Palette.INK)
	v.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.custom_minimum_size.x = 400
	h.add_child(v)
	return v

func _sticker(at: Vector2) -> Control:
	var st = Sticker.new()
	var price := TData.effective_price(e, deal)
	st.setup(int(e.price), TData.TAG_COLORS[e.color], price if price < int(e.price) else 0)
	st.position = at
	st.scale = Vector2(1.3, 1.3)
	return st

func _refresh_price() -> void:
	for c in _price_row.get_children():
		c.queue_free()
	var hidden := bool(e.get("hidden_tag", false)) and not _showing_back and not bool(e.get("flipped", false))
	if hidden:
		_price_row.add_child(Kit_lbl("No sticker on this side. %s to find it." % str(e.clues.place[1]), Palette.font_body_italic, 19, Palette.INK_SOFT))
		return
	var price := TData.effective_price(e, deal)
	var dot := Control.new()
	dot.custom_minimum_size = Vector2(36, 36)
	var c: Color = TData.TAG_COLORS[e.color]
	dot.draw.connect(func(): Sticker.draw_dot(dot, Vector2(18, 18), 15, c, str(e.color), false))
	_price_row.add_child(dot)
	var t := "%s sticker · %s" % [str(e.color).capitalize(), Palette.money_str(price)]
	if price < int(e.price):
		t += "  (half off today, was %s)" % Palette.money_str(int(e.price))
	_price_row.add_child(Kit_lbl(t, Palette.font_ui_bold, 21, Palette.INK))

func _refresh_mark() -> void:
	if _showing_back or bool(e.get("flipped", false)):
		_mark_val.text = str(e.clues.mark.note)
	else:
		_mark_val.text = "Not checked. %s." % str(e.clues.place[1])
		_mark_val.add_theme_color_override("font_color", Palette.INK_SOFT)

func _notebook_line() -> String:
	var id := str(e.inst.id)
	var piece: String = load("res://scenes/booth/booth_logic.gd").a_an(str(ItemDB.get_def(id).name))
	if ItemDB.is_researched(id):
		var g := ItemDB.guide_range(id)
		return "Notebook: this looks like %s. Guide %s–%s for a genuine one." % [piece, Palette.money_str(g.x), Palette.money_str(g.y)]
	var log: Array = ItemDB.price_log(id)
	if not log.is_empty():
		var last: Dictionary = log[-1]
		var w := ItemDB.where_label(str(last.get("where", "")))
		return "Notebook: you've seen %s go for %s%s." % [piece, Palette.money_str(int(last.p)), (" at " + w) if w != "" else ""]
	return ""

func _flip() -> void:
	if _flipping:
		return
	_show_back(not _showing_back)

func _show_back(on: bool, instant := false) -> void:
	_flipping = true
	PSfx.play("page", 0.9 if on else 1.1, -6.0)
	_face_holder.pivot_offset = Vector2(166, 166)
	if not instant:
		var tw := create_tween()
		tw.tween_property(_face_holder, "scale:x", 0.0, 0.12).set_trans(Tween.TRANS_SINE)
		await tw.finished
	_showing_back = on
	if on:
		e["flipped"] = true
	_front.visible = not on
	_back.visible = on
	_back.queue_redraw()
	_flip_b.text = "Turn it back" if on else str(e.clues.place[1])
	_refresh_price()
	_refresh_mark()
	if _mark_val.text != "" and on:
		_mark_val.add_theme_color_override("font_color", Palette.INK)
	if not instant:
		var tw2 := create_tween()
		tw2.tween_property(_face_holder, "scale:x", 1.0, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		await tw2.finished
	_flipping = false
	if on and not instant and _mark_matches() and not bool(e.get("wait_hit", false)):
		_wait_hit()

## Turned over a lure and the mark is the real thing: soft, sunk in, spelled right.
func _mark_matches() -> bool:
	var m: Dictionary = e.clues.mark
	return bool(e.get("sleeper", false)) and bool(e.inst.get("authentic", true)) and str(m.get("style", "")) in ["soft", "worn"] and str(m.get("text", "")) != ""

static var _desat_shader: Shader

## The in-store hit: the shop drains of colour behind you, the piece thumps twice in your hands, and your
## own voice says "...wait." The value stays a mystery until the price guide in the parking lot.
func _wait_hit() -> void:
	e["wait_hit"] = true
	if _desat_shader == null:
		_desat_shader = Shader.new()
		_desat_shader.code = """shader_type canvas_item;
uniform sampler2D sc : hint_screen_texture, filter_linear_mipmap;
uniform float amt = 0.0;
void fragment() {
	vec3 c = textureLod(sc, SCREEN_UV, amt * 1.5).rgb;
	float g = dot(c, vec3(0.299, 0.587, 0.114));
	vec2 v = SCREEN_UV - 0.5;
	float vig = 1.0 - smoothstep(0.25, 0.75, length(v)) * 0.55 * amt;
	COLOR = vec4(mix(c, vec3(g) * vec3(0.92, 0.9, 0.86), amt) * vig, 1.0);
}"""
	var ds := ColorRect.new()
	ds.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ds.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = _desat_shader
	ds.material = mat
	add_child(ds)
	move_child(ds, dimmer.get_index() + 1)
	var dt := create_tween()
	dt.tween_method(func(v): mat.set_shader_parameter("amt", v), 0.0, 1.0, 0.5)
	# heartbeat on the piece in your hands
	var fr: Control = _face_holder.get_parent()
	fr.pivot_offset = fr.size * 0.5
	PatinaSettings.vibrate(60)
	var hb := create_tween()
	for k in 2:
		hb.tween_callback(func(): PSfx.play("pop", 0.45, -2.0))
		hb.tween_property(fr, "scale", Vector2.ONE if PatinaSettings.less_motion else Vector2(1.14, 1.14), 0.09).set_trans(Tween.TRANS_SINE)
		hb.tween_property(fr, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_SINE)
		hb.tween_interval(0.16)
	# inner monologue
	var th := ThoughtNote.new()
	th.line2 = "That stamp's sunk right in. No copy."
	var r := fr.get_global_rect()
	th.position = Vector2(r.position.x - 44, r.position.y - 92)
	th.modulate.a = 0.0
	add_child(th)
	var tt := create_tween()
	tt.tween_interval(0.35)
	tt.tween_property(th, "modulate:a", 1.0, 0.3)
	_mark_val.add_theme_color_override("font_color", Palette.ROSE.darkened(0.25))


class ThoughtNote extends Control:
	## "...wait." in your own hand, on a scrap of paper.
	var line2 := ""
	func _init() -> void:
		size = Vector2(340, 96)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		draw_set_transform(Vector2.ZERO, -0.035, Vector2.ONE)
		Palette.draw_paper(self, Rect2(0, 0, 340, 92), 41, Palette.PAPER_LIGHT, {"amp": 2.5, "shadow": 1.0})
		draw_string(Palette.font_hand, Vector2(20, 48), "...wait.", HORIZONTAL_ALIGNMENT_LEFT, -1, 46, Palette.INK)
		draw_string(Palette.font_body_italic, Vector2(22, 78), line2, HORIZONTAL_ALIGNMENT_LEFT, 310, 17, Palette.INK_SOFT)
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)


class TapeLabel extends Control:
	## Ike's masking-tape label, marker scrawl.
	var text := ""
	func _init() -> void:
		custom_minimum_size = Vector2(540, 58)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var f := Palette.font_hand
		var w := minf(f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x + 44, 530)
		draw_set_transform(Vector2(4, 6), -0.015, Vector2.ONE)
		var pts := PackedVector2Array()
		for i in 9:
			pts.append(Vector2(w * i / 8.0, (i % 2) * 2.0))
		for i in 9:
			pts.append(Vector2(w - w * i / 8.0, 46 - (i % 2) * 2.0))
		draw_colored_polygon(pts, Color("#efe0b4"))
		draw_rect(Rect2(0, 0, w, 46), Color(Palette.INK, 0.1), false, 1.0)
		draw_string(f, Vector2(20, 36), text, HORIZONTAL_ALIGNMENT_LEFT, w - 30, 38, Color("#2a1e18"))
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
