extends PModal
## P6 Second Chances: after paying, you look up what you just bought on your phone. This is where the
## player's read pays off (or doesn't): each piece is identified, the price guide range for a genuine one
## is shown, and the verdict compares it with what you checked in the shop. A mark you read that matches
## the guide = your hunch was right; a mark that doesn't = you bought a reproduction; a piece you never
## turned over stays a question for the workshop.
##   await ThriftLookup.present(entries)    # entries = the bought thrift entries (with paid set)

const Clues := preload("res://scenes/venues/thrift/thrift_clues.gd")

var entries: Array = []
var done_text := "Back inside"

static func present(list: Array, done := "Back inside") -> void:
	var m = load("res://scenes/venues/thrift/thrift_lookup.gd").new()
	m.entries = list
	m.done_text = done
	m.dismiss_result = ""
	PModal.root_add(m)
	await m.closed

## {text, color, kind: "win"|"loss"|"open"|"meh"}
static func verdict(e: Dictionary) -> Dictionary:
	var inst: Dictionary = e.inst
	var id := str(inst.id)
	var genuine := bool(inst.get("authentic", true))
	var m: Dictionary = e.clues.mark
	var g := ItemDB.guide_range(id)
	var place := str(e.clues.place[2])
	var paid := int(inst.get("paid", 0))
	var flipped := bool(e.get("flipped", false))
	var junkish := genuine and not bool(e.sleeper) and int(ItemDB.get_def(id).get("base_value", 0)) <= 20
	if junkish:
		var mv := ItemDB.market_value(inst)
		if mv >= paid * 2:
			return {"text": "Cheap and honest. A tidy little flip once it's cleaned up.", "color": Palette.ink(Palette.MONEY), "kind": "meh"}
		return {"text": "About what you paid. No harm done.", "color": Palette.INK_SOFT, "kind": "meh"}
	if not flipped:
		return {"text": "Guide says %s–%s for a genuine one. You never checked %s. The workshop will tell." % [Palette.money_str(g.x), Palette.money_str(g.y), place],
			"color": Palette.ink(Palette.ROSE), "kind": "open"}
	if genuine:
		if str(m.style) == "worn":
			return {"text": "The mark's too rubbed to match, but the rest reads right. Fingers crossed.", "color": Palette.TEAL, "kind": "open"}
		if bool(e.sleeper):
			var what := "The mark matches the guide" if str(m.style) == "soft" else "Everything you checked matches the guide"
			return {"text": "%s. Your read was right: that's a real find." % what, "color": Palette.ink(Palette.MONEY), "kind": "win"}
		return {"text": "The mark matches the guide. Genuine, and fairly priced.", "color": Palette.ink(Palette.MONEY), "kind": "meh"}
	# reproduction
	match str(m.style):
		"misspelt":
			return {"text": "The guide's mark reads \"%s\". Yours reads \"%s\". That's a reproduction." % [Clues.stamp_name(str(ItemDB.get_def(id).maker)), str(m.text)], "color": Palette.ink(Palette.DANGER), "kind": "loss"}
		"crisp":
			return {"text": "The guide's mark is soft and sunk into the glaze. Yours is crisp as a rubber stamp. Reproduction.", "color": Palette.ink(Palette.DANGER), "kind": "loss"}
		"foil":
			return {"text": "The guide never mentions a gold GENUINE ANTIQUE sticker. Real ones don't need one. Reproduction.", "color": Palette.ink(Palette.DANGER), "kind": "loss"}
		"worn":
			return {"text": "The mark's too rubbed to match. The workshop will tell.", "color": Palette.TEAL, "kind": "open"}
	return {"text": "No mark where the guide says there should be one. Hmm.", "color": Palette.ink(Palette.DANGER), "kind": "loss"}

func _build() -> void:
	panel_size = Vector2(900, 0)
	panel.custom_minimum_size = panel_size
	panel.padding = 26
	body.add_theme_constant_override("separation", 10)
	body.add_child(heading("A Quick Look-up", 32))
	var sub := Palette.label("Out in the lot, you thumb through the price guide on your phone.", Palette.font_body_italic, 19, Palette.INK_SOFT)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(sub)
	body.add_child(ornament())
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 8)
	# every piece gets its row (tracker #12); the interesting verdicts float to the top and the
	# list scrolls when the haul is bigger than the screen
	var order := {"win": 0, "loss": 1, "open": 2, "meh": 3}
	var shown: Array = entries.duplicate()
	shown.sort_custom(func(a, b): return int(order.get(verdict(a).kind, 9)) < int(order.get(verdict(b).kind, 9)))
	for i in shown.size():
		list.add_child(_row(shown[i], i))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_child(list)
	preload("res://ui/scroll_fade.gd").on(scroll)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(scroll)
	var refit := func():
		var max_h := maxf(200.0, get_viewport().get_visible_rect().size.y - 260.0)
		var want := list.get_combined_minimum_size()
		scroll.custom_minimum_size = Vector2(want.x + (Palette.SCROLL_W + 4.0 if want.y > max_h else 0.0), minf(want.y, max_h))
	list.minimum_size_changed.connect(refit)
	refit.call()
	if shown.size() > 4:
		var hint := Palette.label("%d pieces. Scroll for the rest." % shown.size(), Palette.font_body_italic, 17, Palette.INK_SOFT)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		body.add_child(hint)
	var b := BrassButton.make(done_text, "teal", 240, 70)
	b.pressed.connect(func(): close(""))
	var cc := CenterContainer.new()
	cc.add_child(b)
	body.add_child(cc)

func _row(e: Dictionary, i: int) -> Control:
	var v := verdict(e)
	var p := PanelContainer.new()
	var bg: Color = Palette.PAPER_LIGHT
	if v.kind == "win":
		bg = Color("#eef3dc")
	elif v.kind == "loss":
		bg = Color("#f6e0d8")
	p.add_theme_stylebox_override("panel", Palette.sb_flat(bg, Color(v.color, 0.6), 2, 10))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	p.add_child(h)
	var a := ItemDB.make_art(e.inst, 128)
	a.custom_minimum_size = Vector2(84, 84)
	h.add_child(a)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(col)
	var def := ItemDB.get_def(str(e.inst.id))
	var top := HBoxContainer.new()
	col.add_child(top)
	var nm := Palette.label(str(def.get("name", "")), Palette.font_title_bold, 21, Palette.INK)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(nm)
	top.add_child(Palette.label("paid %s" % Palette.money_str(int(e.inst.get("paid", 0))), Palette.font_ui_bold, 17, Palette.INK_SOFT))
	var vl := Label.new()
	vl.text = str(v.text)
	vl.add_theme_font_override("font", Palette.font_hand)
	vl.add_theme_font_size_override("font_size", 21)
	vl.add_theme_color_override("font_color", v.color)
	vl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vl.custom_minimum_size.x = 700
	col.add_child(vl)
	# rows land one by one
	p.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_interval(0.25 + 0.35 * mini(i, 5))
	tw.tween_property(p, "modulate:a", 1.0, 0.2)
	if v.kind == "loss":
		tw.tween_callback(func(): PSfx.play("error", 1.0, -10.0))
	elif v.kind == "win":
		tw.tween_callback(func(): PSfx.play("chime", 1.3, -6.0))
	return p
