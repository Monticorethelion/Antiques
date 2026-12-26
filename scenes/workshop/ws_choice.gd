extends PModal
## How to mend it: the quick fix and the better one side by side, what each takes and how far it can go, with the
## better one for sale here if you haven't got it. The restorer underneath when the piece is worth it.
##   var pick = await Choice.choose(inst)   -> a fix id (ws_fix.gd), "pro", or "" (not now)

const WS := preload("res://scenes/workshop/ws_common.gd")
const Fix := preload("res://scenes/workshop/ws_fix.gd")
const WSIcons := preload("res://scenes/workshop/ws_icons.gd")
const COL_W := 408.0

var inst: Dictionary = {}
var _row: HBoxContainer
var _fresh := ""   # just bought

static func choose(i: Dictionary) -> String:
	var m = load("res://scenes/workshop/ws_choice.gd").new()
	m.inst = i
	m.dismiss_result = ""
	PModal.root_add(m)
	return str(await m.closed)

func _build() -> void:
	panel_size = Vector2(900, 0)
	panel.custom_minimum_size = panel_size
	panel.padding = 26
	body.add_theme_constant_override("separation", 10)
	body.add_child(heading("How will you mend it?", 30))
	var sub := Palette.label("%s · %s · %s, %d" % [ItemDB.display_name(inst), WS.material_name(inst), WS.cond_word(float(inst.condition)), int(inst.condition)], Palette.font_ui_bold, 16, Palette.INK_SOFT)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(sub)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 20)
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(_row)
	_fill()
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 20)
	body.add_child(foot)
	var Rep = load("res://scenes/workshop/ws_repair.gd")
	if Rep.pro_helps(inst):
		var pb := BrassButton.make("Send to a restorer · %s" % Palette.money_str(Rep.pro_cost(inst)), "plum", COL_W, 64)
		pb.icon_name = "coin"
		pb.font_size = 19
		pb.disabled = WS.free_slots() <= 0
		pb.pressed.connect(func(): close("pro"))
		foot.add_child(pb)
	var no := BrassButton.make("Not now", "paper", COL_W, 64)
	no.icon_name = "back"
	no.pressed.connect(func(): close(""))
	foot.add_child(no)

func _fill() -> void:
	for c in _row.get_children():
		_row.remove_child(c)
		c.queue_free()
	_row.add_child(_card(Fix.quick_for(inst)))
	if not WS.is_beads(inst):   # (one way to mend those)
		_row.add_child(_card(Fix.better_for(inst)))

func _card(id: String) -> Control:
	var info: Dictionary = Fix.INFO[id]
	var quick := Fix.tier(id) == "quick"
	var owned := Fix.owns(id)
	var pp := PaperPanel.new()
	pp.look = "plain"
	pp.padding = 16
	pp.seed = 12 if quick else 29
	pp.paper_color = Palette.PAPER_LIGHT if quick else Palette.MANILA
	pp.custom_minimum_size = Vector2(COL_W, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	pp.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	v.add_child(top)
	var ic := Control.new()
	ic.custom_minimum_size = Vector2(76, 76)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.draw.connect(func():
		ic.draw_circle(Vector2(38, 38), 36, Color(Palette.INK, 0.08))
		WSIcons.draw(ic, str(info.glyph), Vector2(38, 38), 62))
	top.add_child(ic)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 0)
	tv.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_child(tv)
	if Fix.tier(id) != "beads":
		tv.add_child(Palette.label("QUICK FIX" if quick else "BETTER FIX", Palette.font_ui_black, 16, Palette.ink(Palette.TEAL if quick else Palette.ROSE)))
	tv.add_child(Palette.label(str(info.name), Palette.font_title_bold, 25, Palette.INK))
	var bl := Palette.label(str(info.blurb) if str(info.blurb) != "" else str(WS.REPAIRS[id].blurb), Palette.font_ui_semibold, 16, Palette.INK_SOFT)
	bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bl.custom_minimum_size = Vector2(COL_W - 36, 66)
	v.add_child(bl)
	v.add_child(_reach(id))
	var bench := GameState.bench_time(inst, Fix.bench_minutes(inst, id))
	v.add_child(_fact("clock", "%d min of work, %s" % [Fix.work_minutes(id), "then ready at once" if bench <= 0 else "then %s on the bench" % ItemDB.duration_label(bench)]))
	v.add_child(_fact("check" if quick else "eye", "Can't go wrong" if quick else "Takes a steady hand. Can be botched"))
	var why := Fix.blocked(inst, id)
	if why == "" and WS.free_slots() <= 0 and not WS.INSTANT_METHODS.has(id):
		why = "No room on the bench for it."
	var b: BrassButton
	if not owned:
		var cost := Fix.price(id)
		b = BrassButton.make("Get the tools · %s" % Palette.money_str(cost), "money" if GameState.money >= cost else "paper", COL_W - 36, 66)
		b.icon_name = "coin"
		b.pressed.connect(_buy.bind(id))
	else:
		b = BrassButton.make(str(info.do), "teal" if quick else "rose", COL_W - 36, 66)
		b.disabled = why != ""
		b.pressed.connect(func(): close(id))
	b.font_size = 20
	v.add_child(b)
	# (always there, so both cards keep the same height)
	var wl := Palette.label(("New on your pegboard!" if _fresh == id and why == "" else why) if owned else "Yours for good, for all %s." % str(info["for"]).to_lower(), Palette.font_ui_bold, 16, Palette.INK_SOFT)
	wl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(wl)
	return pp

func _fact(icon: String, txt: String) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var i := Control.new()
	i.custom_minimum_size = Vector2(22, 22)
	i.mouse_filter = Control.MOUSE_FILTER_IGNORE
	i.draw.connect(func(): PIcons.draw(i, icon, Vector2(11, 11), 20, Palette.INK_SOFT))
	h.add_child(i)
	h.add_child(Palette.label(txt, Palette.font_ui_bold, 16, Palette.INK))
	return h

## Condition now, and as far as this fix can take it.
func _reach(id: String) -> Control:
	var now := int(inst.condition)
	var top := maxi(now, Fix.cap(id))
	var c := Control.new()
	c.custom_minimum_size = Vector2(COL_W - 36, 62)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var f: Font = Palette.font_ui_black
		c.draw_string(f, Vector2(0, 17), "At its best: %s, %d" % [WS.cond_word(top), top] if top > now else "No better than it is", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Palette.INK)
		var gain := int(round((ItemDB.condition_factor(top) / ItemDB.condition_factor(now) - 1.0) * 100.0))
		if gain > 0:
			var t := "+%d%% value" % gain
			c.draw_string(f, Vector2(c.size.x - f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x, 17), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Palette.ink(Palette.MONEY))
		var r := Rect2(0, 28, c.size.x, 22)
		Palette.draw_round_rect(c, r, 10, Palette.PAPER_DARK, Palette.INK, 2)
		var w := r.size.x - 6
		Palette.draw_round_rect(c, Rect2(3, 31, w * top / 100.0, 16), 7, Color(Palette.MONEY, 0.45))
		Palette.draw_round_rect(c, Rect2(3, 31, w * now / 100.0, 16), 7, ItemDB.condition_color(inst)))
	return c

func _buy(id: String) -> void:
	if not Fix.buy(id):
		PSfx.play("error", 1.0, -4.0)
		Toast.show_toast("Not enough cash for that yet.", "bad")
		return
	PSfx.play("coin", 1.0, -2.0)
	_fresh = id
	_fill()
