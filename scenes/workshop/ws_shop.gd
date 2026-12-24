extends PModal
## Tools & upgrades: the pegboard catalogue, on two pages: tools, and the better ways to mend (ws_fix.gd).
## Each row says what the tool does now and what the next level adds, with its price. Spending goes through
## GameState.spend.

const WS := preload("res://scenes/workshop/ws_common.gd")
const Fix := preload("res://scenes/workshop/ws_fix.gd")
const WSIcons := preload("res://scenes/workshop/ws_icons.gd")

var _rows: VBoxContainer
var _money: Label
var bought := 0
var _bought_ms := -1000   # when the last purchase was made
var page := "tools"
var _tabs: Dictionary = {}

static func open() -> int:
	var m = load("res://scenes/workshop/ws_shop.gd").new()
	PModal.root_add(m)
	await m.closed
	return m.bought

func _build() -> void:
	panel_size = Vector2(940, 0)
	panel.custom_minimum_size = panel_size
	panel.padding = 26
	body.add_theme_constant_override("separation", 8)
	var top := HBoxContainer.new()
	body.add_child(top)
	# the two pages, where the title would be
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(tabs)
	for t in [["tools", "Tools & upgrades", 244], ["mend", "Better fixes", 184]]:
		var tb := BrassButton.make(t[1], "paper", t[2], 64)
		tb.font_size = 19
		tb.pressed.connect(func():
			page = t[0]
			_fill())
		tabs.add_child(tb)
		_tabs[t[0]] = tb
	_money = Palette.label("", Palette.font_ui_black, 22, Palette.ink(Palette.MONEY))
	_money.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(_money)
	var close_b := BrassButton.make("Done", "wood", 130, 64)
	close_b.pressed.connect(func(): close(bought))
	top.add_child(close_b)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 6)
	body.add_child(_rows)
	_fill()

func _fill() -> void:
	for c in _rows.get_children():
		c.queue_free()
	_money.text = "You have %s   " % Palette.money_str(GameState.money)
	for k in _tabs:
		_tabs[k].modulate = Color.WHITE if k == page else Color(1, 1, 1, 0.6)
	if page == "mend":
		for id in Fix.BETTER:
			var own := Fix.owns(id)
			_rows.add_child(_row(str(Fix.INFO[id].glyph), str(Fix.INFO[id].name), 1 if own else 0, 1, str(Fix.INFO[id]["for"]),
				"" if own else "yours", str(Fix.INFO[id].blurb), 0 if own else Fix.price(id), _buy_fix.bind(id), "Yours"))
		return
	var glyphs := {"loupe": "loupe", "blacklight": "uv", "books": "books", "cleaning": "soap", "repair": "glue"}
	for d in WS.TOOLS:
		var lvl := WS.tool_level(str(d.key))
		var mx := int(d.max)
		var nxt := "" if lvl >= mx else str(d.levels[lvl + 1])
		if nxt != "" and d.has("next"):
			nxt += ". " + str(d.next[lvl])
		var price := 0 if lvl >= mx else int(d.cost[lvl])
		_rows.add_child(_row(glyphs[d.key], str(d.name), lvl, mx, str(d.levels[lvl]), nxt, str(d.does), price, _buy_tool.bind(str(d.key), price)))
	var slots := WS.bench_slots()
	var bp := 0 if slots >= WS.BENCH_MAX else int(WS.BENCH_COST[slots])
	_rows.add_child(_row("bench", "Bench space", slots - 2, WS.BENCH_MAX - 2, "%d slots" % slots, "%d slots" % (slots + 1) if slots < WS.BENCH_MAX else "",
		"Clear another corner so one more piece can cure while you work.", bp, _buy_slot.bind(bp)))

func _row(glyph: String, name: String, lvl: int, mx: int, now: String, nxt: String, does: String, price: int, cb: Callable, full := "Maxed") -> Control:
	var pp := PaperPanel.new()
	pp.look = "plain"
	pp.padding = 10
	pp.seed = hash(name) % 50
	pp.paper_color = Palette.PAPER_LIGHT
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 14)
	pp.add_child(hb)
	var ic := Control.new()
	ic.custom_minimum_size = Vector2(64, 64)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.draw.connect(func():
		ic.draw_circle(Vector2(32, 32), 30, Color(Palette.INK, 0.08))
		WSIcons.draw(ic, glyph, Vector2(32, 32), 52))
	hb.add_child(ic)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 0)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(vb)
	var tl := HBoxContainer.new()
	tl.add_theme_constant_override("separation", 10)
	vb.add_child(tl)
	tl.add_child(Palette.label(name, Palette.font_ui_black, 19, Palette.INK))
	var pips := Control.new()
	pips.custom_minimum_size = Vector2(mx * 18 + 4, 22)
	pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pips.draw.connect(func():
		for i in mx:
			var c := Vector2(9 + i * 18, 12)
			pips.draw_circle(c, 7, Palette.INK)
			pips.draw_circle(c, 5.5, Palette.BRASS if i < lvl else Palette.PAPER_DARK))
	tl.add_child(pips)
	tl.add_child(Palette.label(now, Palette.font_hand, 20, Palette.TEAL.darkened(0.1)))
	var dl := Palette.label(does, Palette.font_ui_semibold, 16, Palette.INK_SOFT)
	dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dl.custom_minimum_size.x = 520
	vb.add_child(dl)
	if nxt != "" and full == "Maxed":
		var nl := Palette.label("Next: " + nxt, Palette.font_ui_bold, 16, Palette.PLUM)
		vb.add_child(nl)
	var b: BrassButton
	if nxt == "":
		b = BrassButton.make(full, "paper", 170, 64)
		b.disabled = true
	else:
		b = BrassButton.make(Palette.money_str(price), "money" if GameState.money >= price else "paper", 170, 64)
		b.icon_name = "coin"
		b.pressed.connect(func():
			# the next level's price comes up under the finger: a double tap buys once
			if Time.get_ticks_msec() - _bought_ms < 500:
				return
			var n := bought
			cb.call()
			if bought > n:
				_bought_ms = Time.get_ticks_msec())
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(b)
	return pp

func _buy_tool(key: String, price: int) -> void:
	if not GameState.spend(price, "Workshop: " + key):
		PSfx.play("error", 1.0, -4.0)
		WS.toast("Not enough cash for that yet.", "bad")
		return
	WS.set_tool_level(key, WS.tool_level(key) + 1)
	bought += 1
	PSfx.play("coin", 1.0, -2.0)
	var d := WS.tool_def(key)
	WS.toast("New on the pegboard: %s" % str(d.levels[WS.tool_level(key)]), "good", "sparkle")
	_fill()

func _buy_fix(id: String) -> void:
	if not Fix.buy(id):
		PSfx.play("error", 1.0, -4.0)
		WS.toast("Not enough cash for that yet.", "bad")
		return
	bought += 1
	PSfx.play("coin", 1.0, -2.0)
	WS.toast("New on the pegboard: %s" % str(Fix.INFO[id].name), "good", "sparkle")
	_fill()

func _buy_slot(price: int) -> void:
	if not GameState.spend(price, "Workshop: bench space"):
		PSfx.play("error", 1.0, -4.0)
		WS.toast("Not enough cash for that yet.", "bad")
		return
	GameState.flags["ws_bench_slots"] = WS.bench_slots() + 1
	bought += 1
	PSfx.play("coin", 1.0, -2.0)
	WS.toast("More bench space: %d slots" % WS.bench_slots(), "good", "sparkle")
	_fill()
