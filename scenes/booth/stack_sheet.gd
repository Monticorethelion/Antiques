extends PModal
## The sheet for a stack on the shelf (stacks.gd): how it sells ("Sell one at a time" / "Sell as a set only"),
## the set's one tag, and every piece in it (tap one for its own price sheet). Changes are made as you tap.
## closed(result) -> {"action": "done" | "piece" (with "uid") | "top" | "clear"}

const BL := preload("res://scenes/booth/booth_logic.gd")
const ST := preload("res://scenes/booth/stacks.gd")
const SA := preload("res://scenes/booth/stock_age.gd")
const StackArt := preload("res://scenes/booth/stack_art.gd")
const W := 880.0

var slot := -1
var insts: Array = []
var one_b: BrassButton
var set_b: BrassButton
var _how: RichTextLabel
var _set_row: HBoxContainer
var _one_row: Control
var _tag: PriceTag
var _ratio: Label
var _profit: Label
var _rows: Array = []

func _init() -> void:
	super()
	panel_size = Vector2(960, 0)
	dismiss_result = {"action": "done"}

func _whole() -> bool:
	return bool(ST.at(slot).get("whole", false))

func _build() -> void:
	var uids := ST.uids_at(slot)
	insts = uids.map(func(u): return GameState.get_item(str(u)))
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 26)
	body.add_child(top)
	var artbox := Control.new()
	artbox.custom_minimum_size = Vector2(220, 230)
	artbox.draw.connect(func():
		var r := Rect2(Vector2(4, 4), Vector2(212, 222))
		artbox.draw_rect(Rect2(r.position + Vector2(3, 5), r.size), Color(Palette.INK, 0.2))
		Palette.draw_round_rect(artbox, r, 12, Palette.PAPER_DARK, Color(Palette.INK, 0.5), 2.0)
		Palette.draw_glow(artbox, Vector2(110, 110), 100, Color(Palette.GLOW, 0.35)))
	var art := StackArt.fit(insts, 190)
	art.position = Vector2(15, 20)
	artbox.add_child(art)
	top.add_child(artbox)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(col)
	col.add_child(Palette.label(ST.title(uids), Palette.font_title_bold, 32, Palette.INK))
	# how it sells
	var seg := HBoxContainer.new()
	seg.add_theme_constant_override("separation", 10)
	one_b = BrassButton.make("Sell one at a time", "paper", 280, 64)
	set_b = BrassButton.make("Sell as a set only", "paper", 280, 64)
	for b in [one_b, set_b]:
		b.font_size = 21
		seg.add_child(b)
	one_b.pressed.connect(func(): _choose(false))
	set_b.pressed.connect(func(): _choose(true))
	col.add_child(seg)
	_how = para("", 19, 600)
	_how.custom_minimum_size.y = 84
	col.add_child(_how)
	# the pieces, the one that sells next first
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 8)
	body.add_child(grid)
	var order := insts.duplicate()
	order.reverse()
	for k in order.size():
		grid.add_child(_piece_row(order[k], k))
	# the set's tag
	var foot := Control.new()
	foot.custom_minimum_size = Vector2(W, 132)
	body.add_child(foot)
	_set_row = HBoxContainer.new()
	_set_row.add_theme_constant_override("separation", 14)
	_set_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_set_row.size = foot.custom_minimum_size
	foot.add_child(_set_row)
	var minus := IconButton.make("minus", "Less", 64)
	minus.pressed.connect(func(): _set_price(_ask() - BL.step_for(_ask())))
	_set_row.add_child(minus)
	var tagbox := Control.new()
	tagbox.custom_minimum_size = Vector2(150, 130)
	_tag = PriceTag.make(_ask())
	_tag.position = Vector2(19, 0)
	_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tagbox.add_child(_tag)
	_set_row.add_child(tagbox)
	var plus := IconButton.make("plus", "More", 64)
	plus.pressed.connect(func(): _set_price(_ask() + BL.step_for(_ask())))
	_set_row.add_child(plus)
	var quick := VBoxContainer.new()
	quick.add_theme_constant_override("separation", 4)
	var q := HBoxContainer.new()
	q.add_theme_constant_override("separation", 8)
	for d in [["Market", "sage", 136, func(): _set_price(_market())], ["+10%", "paper", 104, func(): _set_price(BL.nice(_ask() * 1.1))], ["−10%", "paper", 104, func(): _set_price(SA.markdown_price(_ask()))]]:
		var qb := BrassButton.make(str(d[0]), str(d[1]), int(d[2]), 64)
		qb.font_size = 19
		qb.pressed.connect(d[3])
		q.add_child(qb)
	quick.add_child(q)
	_ratio = Palette.label("", Palette.font_ui_semibold, 17, Palette.INK_SOFT)
	quick.add_child(_ratio)
	_profit = Palette.label("", Palette.font_ui_bold, 18, Palette.ink(Palette.MONEY))
	quick.add_child(_profit)
	_set_row.add_child(quick)
	# one at a time: what they come to, tag by tag
	_one_row = Control.new()
	_one_row.size = foot.custom_minimum_size
	_one_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_one_row.draw.connect(_draw_one_row)
	foot.add_child(_one_row)
	# actions
	var arow := HBoxContainer.new()
	arow.add_theme_constant_override("separation", 14)
	arow.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(arow)
	for a in [["Take top off", "wood", 220, "back", "top"], ["Take all down", "wood", 230, "stow", "clear"], ["Done", "teal", 170, "check", "done"]]:
		var b := BrassButton.make(str(a[0]), str(a[1]), int(a[2]), 66)
		b.icon_name = str(a[3])
		b.pressed.connect(func(): close({"action": str(a[4])}))
		arow.add_child(b)
	_refresh()

## One piece: its place in the stack, name, condition and tag; a tap opens its own sheet.
func _piece_row(it: Dictionary, k: int) -> Control:
	var b := FaceButton.new()
	b.custom_minimum_size = Vector2((W - 12.0) * 0.5, 64)
	b.pressed.connect(func(): close({"action": "piece", "uid": str(it.uid)}))
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(c)
	var art := BL.art(it, 50)
	art.position = Vector2(10, 7)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(art)
	var nm := ItemDB.display_name(it)
	c.draw.connect(func():
		var r := Rect2(Vector2(1, 1), c.size - Vector2(2, 3))
		Palette.draw_round_rect(c, r, 10, Palette.PAPER_LIGHT, Color(Palette.INK, 0.45), 2.0)
		var next := k == 0 and not _whole()
		c.draw_string(Palette.font_ui_bold, Vector2(70, 27), _cut(Palette.font_ui_bold, nm, 17, 262), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Palette.INK)
		var sub := "%s · %s" % [ItemDB.condition_label(it), ItemDB.dirt_label(it).to_lower()]
		if next:
			sub = "Sells next · " + sub
		c.draw_string(Palette.font_ui_semibold, Vector2(70, 48), _cut(Palette.font_ui_semibold, sub, 16, 262), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.TEAL.darkened(0.2) if next else Palette.INK_SOFT)
		c.draw_string(Palette.font_hand, Vector2(c.size.x - 100, 40), Palette.money_str(BL.piece_ask(it)), HORIZONTAL_ALIGNMENT_RIGHT, 66, 26, Color(Palette.INK, 0.45) if _whole() else Palette.ink(Palette.MONEY))
		c.draw_polyline(PackedVector2Array([Vector2(c.size.x - 22, 24), Vector2(c.size.x - 15, 31), Vector2(c.size.x - 22, 38)]), Palette.INK_SOFT, 2.5, true))
	_rows.append(c)
	return b

static func _cut(f: Font, t: String, fs: int, w: float) -> String:
	if f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= w:
		return t
	while t.length() > 1 and f.get_string_size(t + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
		t = t.substr(0, t.length() - 1)
	return t.strip_edges() + "…"

func _ask() -> int:
	return BL.bundle_ask(insts)

## What the lot goes for this week: each piece's market, with what being together adds.
func _market() -> int:
	var t := 0
	for it in insts:
		t += BL.default_ask(it)
	return maxi(1, BL.nice(t * BL.bundle_factor(insts)))

func _choose(on: bool) -> void:
	if on == _whole():
		return
	ST.set_whole(slot, on)
	PSfx.play("click", 1.0, -4.0)
	_refresh()

func _set_price(p: int) -> void:
	p = maxi(1, p)
	# (back at what the pieces come to: follow them again)
	ST.at(slot)["ask"] = 0 if p == BL.bundle_auto_ask(insts) else p
	_tag._kick = 0.6
	_refresh()

func _refresh() -> void:
	var on := _whole()
	one_b.variant = "paper" if on else "teal"
	set_b.variant = "teal" if on else "paper"
	_set_row.visible = on
	_one_row.visible = not on
	var f := BL.bundle_factor(insts)
	var n := insts.size()
	if on:
		_how.text = "Shoppers buy %s or none, at one tag. " % ("both" if n == 2 else "all %d" % n)
		if f >= 1.5:
			_how.text += "[b]A complete set: worth ×%.1f what the pieces fetch alone.[/b]" % f
		elif f > 1.0:
			_how.text += "[b]Part of a set: worth ×%.2f together. The whole set is worth more.[/b]" % f
		else:
			_how.text += "Quicker to clear, but it takes a bigger spender."
	else:
		_how.text = "Shoppers buy the top piece, then the next one comes up. Each sells at its own tag. Tap a piece to change its tag."
		if f >= 1.5:
			_how.text += " [b]A complete set is worth ×%.1f kept together.[/b]" % f
	var ask := _ask()
	_tag.price = ask
	var mk := maxi(1, _market())
	_ratio.text = "%d%% of what they'd fetch together (%s)" % [int(round(100.0 * ask / mk)), Palette.money_str(mk)]
	var paid := 0
	for it in insts:
		paid += int(it.get("paid", 0))
	_profit.visible = paid > 0
	_profit.text = ("Profit if they sell: +%s" if ask >= paid else "Loss if they sell: −%s") % Palette.money_str(absi(ask - paid))
	_profit.add_theme_color_override("font_color", Palette.ink(Palette.MONEY) if ask >= paid else Palette.ink(Palette.DANGER))
	_one_row.queue_redraw()
	for r in _rows:
		r.queue_redraw()

func _draw_one_row() -> void:
	var tot := 0
	var paid := 0
	for it in insts:
		tot += BL.piece_ask(it)
		paid += int(it.get("paid", 0))
	var c := _one_row
	var r := Rect2(Vector2(140, 26), Vector2(W - 280, 80))
	c.draw_rect(Rect2(r.position + Vector2(2, 3), r.size), Color(Palette.INK, 0.15))
	c.draw_rect(r, Color("#fbf3dc"))
	c.draw_string(Palette.font_hand, r.position + Vector2(0, 36), "%s at their own tags come to %s" % ["Both" if insts.size() == 2 else "All %d" % insts.size(), Palette.money_str(tot)], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 26, Color("#2b4a7a"))
	if paid > 0:
		c.draw_string(Palette.font_hand, r.position + Vector2(0, 65), "You paid %s for the lot" % Palette.money_str(paid), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 22, Palette.INK_SOFT)

static func open(slot_i: int) -> Dictionary:
	var m = load("res://scenes/booth/stack_sheet.gd").new()
	m.slot = slot_i
	PModal.root_add(m)
	var res = await m.closed
	return res if typeof(res) == TYPE_DICTIONARY else {"action": "done"}
