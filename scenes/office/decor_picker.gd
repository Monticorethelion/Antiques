extends PModal
## Pick, buy, place or store a decor piece for one office slot (P8). Closes with true if anything changed.

const SLOT_NAMES := {
	"wall_left": ["The bare wall", "Between the bookcase and the corkboard"],
	"shelf_top": ["The little shelf", "On brass brackets, right of the window"],
	"window_sill": ["The window sill", "Where the afternoon sun lands"],
	"desk_left": ["The desk", "Left of the typewriter, within reach"],
	"floor_right": ["The corner", "The empty floor beside the desk"],
}

var slot := ""
var _changed := false
var _list: VBoxContainer

static func present(s: String) -> bool:
	var m = load("res://scenes/office/decor_picker.gd").new()
	m.slot = s
	m.dismiss_result = false
	PModal.root_add(m)
	var r = await m.closed
	return r == true

func _build() -> void:
	panel_size = Vector2(860, 0)
	panel.custom_minimum_size = panel_size
	panel.padding = 28
	var names: Array = SLOT_NAMES.get(slot, [slot, ""])
	body.add_child(heading(names[0], 32))
	var sub := Palette.label(names[1], Palette.font_title_italic, 19, Palette.INK_SOFT)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(sub)
	body.add_child(ornament())
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 10)
	body.add_child(_list)
	_fill()
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(row)
	var done := BrassButton.make("Done", "paper", 220)
	done.pressed.connect(func(): close(_changed))
	row.add_child(done)

func _fill() -> void:
	for c in _list.get_children():
		c.queue_free()
	for d in GameState.decor_defs():
		if str(d.slot) != slot:
			continue
		_list.add_child(_row(d))

func _row(d: Dictionary) -> Control:
	var id := str(d.id)
	var owned := GameState.owns_decor(id)
	var placed := str(GameState.decor.get(slot, "")) == id
	var pc := PanelContainer.new()
	var sb := Palette.sb_flat(Color(Palette.PAPER_DARK, 0.55) if not placed else Color(Palette.SAGE, 0.25), Color(Palette.INK, 0.25) if not placed else Palette.SAGE.darkened(0.2), 2, 12)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	pc.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	pc.add_child(h)
	var tex := TextureRect.new()
	var ap := "res://scenes/office/art/%s.svg" % id
	if ResourceLoader.exists(ap):
		tex.texture = load(ap)
	tex.custom_minimum_size = Vector2(96, 96)
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h.add_child(tex)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 2)
	h.add_child(v)
	v.add_child(Palette.label(str(d.name), Palette.font_ui_black, 20, Palette.INK))
	var desc := para(str(d.desc), 16, 440)
	v.add_child(desc)
	var bt := Palette.label(str(d.get("buff_text", "")).to_upper(), Palette.font_ui_bold, 16, Palette.TEAL.darkened(0.1) if not (d.get("buff", {}) as Dictionary).is_empty() else Palette.INK_SOFT)
	v.add_child(bt)
	var act := VBoxContainer.new()
	act.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(act)
	if placed:
		var b := BrassButton.make("Put away", "paper", 170, 64)
		b.pressed.connect(func():
			GameState.remove_decor(slot)
			_changed = true
			PSfx.play("page")
			_fill())
		act.add_child(b)
		var l := Palette.label("On display", Palette.font_hand, 20, Palette.ink(Palette.MONEY))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		act.add_child(l)
	elif owned:
		var b := BrassButton.make("Place it", "teal", 170, 64)
		b.pressed.connect(func():
			GameState.place_decor(slot, id)
			_changed = true
			PSfx.play("pop")
			close(true))
		act.add_child(b)
		var l := Palette.label("In storage", Palette.font_hand, 20, Palette.INK_SOFT)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		act.add_child(l)
	else:
		var price := int(d.price)
		var b := BrassButton.make("Buy " + Palette.money_str(price), "money", 170, 64)
		b.disabled = GameState.money < price
		b.pressed.connect(func():
			if GameState.buy_decor(id):
				GameState.place_decor(slot, id)
				_changed = true
				close(true))
		act.add_child(b)
		if GameState.money < price:
			var l := Palette.label("Not enough cash", Palette.font_hand, 18, Palette.ink(Palette.DANGER))
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			act.add_child(l)
	return pc
