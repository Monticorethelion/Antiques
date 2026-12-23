extends PModal
## Rework step 11 round 2: the visitors' offers after Founders' Day or the Window Walk
## (founders_day.gd present_day). One row per piece (or set) in the showcase: who asked, what they
## offer (above its value: FD.offers), and Sell / Keep. Nothing is sold until "Done"; Keep is the
## default, so a tap-through loses nothing.
##   await FoundersOffers.present(FD.offers(picks), "founders")

const FD := preload("res://scenes/hub/founders_day.gd")

var offers: Array = []
var ev := "founders"
var sell := {}          # index -> true
var _rows: Array = []
var _sum: RichTextLabel

static func present(o: Array, e := "founders") -> Array:
	var m = load("res://scenes/hub/founders_offers.gd").new()
	m.offers = o
	m.ev = e
	PModal.root_add(m)
	var r = await m.closed
	return r if r is Array else []

func _init() -> void:
	super()
	panel_size = Vector2(820, 0)
	dismissable = false

func _build() -> void:
	panel.padding = 24
	body.add_theme_constant_override("separation", 10)
	var kick := Palette.label(("THE WINDOW WALK" if ev == "window" else "FOUNDERS' DAY") + "  ·  OFFERS AT THE SHOWCASE", Palette.font_ui_black, 16, Palette.ink(Palette.BRASS_DARK))
	kick.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(kick)
	body.add_child(heading("Somebody wants it", 30))
	body.add_child(para("[center]Every piece in the showcase drew a visitor who'd take it home today. Sell, or keep it for the booth.[/center]", 18, 760))
	for i in offers.size():
		var r := _row(i)
		_rows.append(r)
		body.add_child(r)
	_sum = para("", 18, 760)
	body.add_child(_sum)
	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(btns)
	var go := BrassButton.make("Done", "teal", 240)
	go.pressed.connect(_done)
	btns.add_child(go)
	_refresh()

func _done() -> void:
	var sold: Array = []
	for i in offers.size():
		if sell.has(i) and FD.accept_offer(offers[i]):
			sold.append(offers[i])
	if not sold.is_empty():
		PSfx.play("coin", 1.0, -4.0)
	close(sold)

func _refresh() -> void:
	var n := 0
	var tot := 0
	for i in sell:
		n += 1
		tot += int(offers[i].price)
	_sum.text = "[center]%s[/center]" % ("Keeping everything. They'll be back in the booth tomorrow." if n == 0 else "Selling %d for [b]%s[/b]." % [n, Palette.money_str(tot)])
	for r in _rows:
		r.queue_redraw()
		for c in r.get_children():
			if c is Control:
				c.queue_redraw()

func _row(i: int) -> Control:
	var o: Dictionary = offers[i]
	var row := Control.new()
	row.custom_minimum_size = Vector2(760, 84)
	row.draw.connect(func():
		var r := Rect2(Vector2(0, 2), row.size - Vector2(0, 4))
		Palette.draw_round_rect(row, r, 10, Palette.PAPER_LIGHT if sell.has(i) else Color(Palette.PAPER_DARK, 0.45), Color(Palette.INK, 0.25), 2)
		var tex := ItemDB.thumb(str(o.id), 128)
		if tex:
			row.draw_texture_rect(tex, Rect2(Vector2(10, 8), Vector2(68, 68)), false)
		row.draw_string(Palette.font_ui_bold, Vector2(90, 30), str(o.name), HORIZONTAL_ALIGNMENT_LEFT, 380, 18, Palette.INK)
		row.draw_string(Palette.font_body_italic, Vector2(90, 54), "%s offers %s." % [str(o.who), Palette.money_str(int(o.price))], HORIZONTAL_ALIGNMENT_LEFT, 380, ScreenFit.text_size(Palette.font_body_italic, "%s offers %s." % [str(o.who), Palette.money_str(int(o.price))], 380, 16), Palette.INK_SOFT)
		row.draw_string(Palette.font_ui_semibold, Vector2(90, 74), "Worth about %s on your shelf" % Palette.money_str(int(o.value)), HORIZONTAL_ALIGNMENT_LEFT, 380, ScreenFit.text_size(Palette.font_ui_semibold, "Worth about %s on your shelf" % Palette.money_str(int(o.value)), 380, 16), Palette.INK_SOFT))
	var keep := BrassButton.make("Keep", "paper", 120)
	keep.position = Vector2(480, 10)
	keep.pressed.connect(func():
		sell.erase(i)
		PSfx.play("click", 1.0, -6.0)
		_refresh())
	row.add_child(keep)
	var sb := BrassButton.make("Sell " + Palette.money_str(int(o.price)), "teal", 150)
	sb.position = Vector2(608, 10)
	sb.pressed.connect(func():
		sell[i] = true
		PSfx.play("click", 1.1, -6.0)
		_refresh())
	row.add_child(sb)
	return row
