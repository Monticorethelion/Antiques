extends PModal
## Rework step 4, round 2: "Re-tag for this week", opened from Monday's Gazette card (and the hub chip).
##   Top:    the market tags (Put out new stock, the Market button, Swapline's suggestion): how many move
##           up and down, a few named, and one button to move them all.
##   Middle: tags you set by hand that are now well over or under this week's market (on show or
##           listed, in a category that moved), one row each: the piece, its tag -> this week's market,
##           and "Set $X". Biggest gaps first; up to HAND_ROWS.
##   Bottom: a plain line on how tags follow the market, and Done.
##   await RetagSheet.open()   # returns how many tags were moved

const Retag := preload("res://scenes/booth/retag.gd")
const TrendCard := preload("res://scenes/hub/trend_card.gd")

const HAND_ROWS := 4

var moved := 0

static func open() -> int:
	var m = load("res://scenes/booth/retag_sheet.gd").new()
	PModal.root_add(m)
	await m.closed
	if m.moved > 0 and GameState.autosave_enabled:
		GameState.autosave("retag")
	return int(m.moved)

func _init() -> void:
	super()
	panel_size = Vector2(900, 0)
	dismissable = true
	dismiss_result = "done"

func _build() -> void:
	panel.padding = 28
	body.add_theme_constant_override("separation", 12)
	var p := Retag.plan()
	var title := Palette.label("Re-tag for this week", Palette.font_title_bold, 34, Palette.INK)
	body.add_child(title)
	var t := _week_line()
	if t != "":
		body.add_child(Palette.label(t, Palette.font_ui_bold, 18, Palette.INK_SOFT))
	# --- market tags: one tap ------------------------------------------------------------------------
	var auto: Array = p.auto
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	body.add_child(box)
	var al := VBoxContainer.new()
	al.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	al.add_theme_constant_override("separation", 2)
	box.add_child(al)
	if auto.is_empty():
		al.add_child(Palette.label("Market tags: all at this week's prices.", Palette.font_ui_bold, 20, Palette.INK))
		al.add_child(_soft("Tags set by Put out new stock, the Market button or Swapline's suggestion follow the paper."))
	else:
		var ups := auto.filter(func(r): return int(r.to) > int(r.from)).size()
		var dns := auto.size() - ups
		var parts: Array = []
		if ups > 0:
			parts.append("%d up" % ups)
		if dns > 0:
			parts.append("%d down" % dns)
		al.add_child(Palette.label("%d market tag%s to move (%s)" % [auto.size(), "" if auto.size() == 1 else "s", ", ".join(parts)], Palette.font_ui_bold, 20, Palette.INK))
		var names: Array = []
		for r in auto.slice(0, 3):
			names.append("%s %s → %s" % [str(r.name), Palette.money_str(int(r.from)), Palette.money_str(int(r.to))])
		var more := "" if auto.size() <= 3 else "  and %d more" % (auto.size() - 3)
		var nl := _soft(" · ".join(names) + more)
		al.add_child(nl)
		var all := BrassButton.make("Move them all", "sage", 250, 66)
		all.icon_name = "tag"
		all.font_size = 20
		all.pressed.connect(func():
			moved += Retag.apply_auto()
			PSfx.play("page")
			_rebuild())
		box.add_child(all)
	# --- hand-set tags off this week's market: one tap each ------------------------------------------
	var hand: Array = p.hand
	if not hand.is_empty():
		body.add_child(_rule())
		body.add_child(Palette.label("Set by hand, now off this week's market", Palette.font_ui_bold, 20, Palette.INK))
		for r in hand.slice(0, HAND_ROWS):
			body.add_child(_hand_row(r))
		if hand.size() > HAND_ROWS:
			body.add_child(_soft("And %d more. Fix these first, then look again." % (hand.size() - HAND_ROWS)))
	elif not auto.is_empty() or moved > 0:
		body.add_child(_soft("Your hand-set tags are all near this week's market. They stay as you set them."))
	# --- footer -------------------------------------------------------------------------------------
	body.add_child(_rule())
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 18)
	body.add_child(foot)
	var info := _soft("A tag you set by hand is yours: it only moves if you tap it here. A market tag moves with the Gazette every Monday.")
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.custom_minimum_size.x = 580
	foot.add_child(info)
	var ok := BrassButton.make("Done", "wood", 200, 66)
	ok.icon_name = "check"
	ok.pressed.connect(func(): close("done"))
	foot.add_child(ok)

func _week_line() -> String:
	var MT = load("res://scenes/hub/market_trends.gd")
	return str(MT.short_line())

func _rebuild() -> void:
	for c in body.get_children():
		body.remove_child(c)
		c.queue_free()
	_build()

func _soft(txt: String) -> Label:
	var l := Palette.label(txt, Palette.font_ui_semibold, 17, Palette.INK_SOFT)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 560
	return l

func _rule() -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, 8)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func(): c.draw_line(Vector2(0, 4), Vector2(c.size.x, 4), Color(Palette.INK, 0.25), 1.5))
	return c

## A thumbnail, the name and where it is, its tag -> this week's market with the arrow, and "Set $X".
func _hand_row(r: Dictionary) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	var th := TextureRect.new()
	th.texture = ItemDB.thumb(str(r.id), 96)
	th.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	th.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	th.custom_minimum_size = Vector2(60, 60)
	th.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(th)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 0)
	h.add_child(v)
	var nm := Palette.label(str(r.name), Palette.font_ui_bold, 19, Palette.INK)
	nm.clip_text = true
	nm.custom_minimum_size.x = 380
	v.add_child(nm)
	var where: String = {"booth": "On show", "swapline": "On Swapline", "stock": "In the stockroom"}.get(str(r.where), "")
	var off := "over" if str(r.get("off", "")) == "over" else "under"
	var hot := str(r.heat)
	var why := " · hot this week" if hot == "up" else (" · cold this week" if hot == "down" else " · back to normal this week")
	var col: Color = TrendCard.UP_COL if hot == "up" else (TrendCard.DOWN_COL if hot == "down" else Palette.INK_SOFT)
	v.add_child(Palette.label("%s · %s %s, %s market%s" % [where, "tagged", Palette.money_str(int(r.from)), off, why], Palette.font_ui_semibold, 16, col.darkened(0.1)))
	var arrow := Control.new()
	arrow.custom_minimum_size = Vector2(150, 60)
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var up: bool = int(r.to) > int(r.from)
	arrow.draw.connect(func():
		var f: Font = Palette.font_ui_black
		var a := Palette.money_str(int(r.from))
		var aw := f.get_string_size(a, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
		arrow.draw_string(f, Vector2(0, 38), a, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(Palette.INK_SOFT, 0.8))
		arrow.draw_line(Vector2(0, 31), Vector2(aw, 31), Color(Palette.INK_SOFT, 0.7), 1.5)
		TrendCard.draw_arrow(arrow, Vector2(aw + 18, 31), 9.0, up, TrendCard.UP_COL if up else TrendCard.DOWN_COL)
		arrow.draw_string(f, Vector2(aw + 34, 38), Palette.money_str(int(r.to)), HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Palette.INK))
	h.add_child(arrow)
	var b := BrassButton.make("Set %s" % Palette.money_str(int(r.to)), "paper", 150, 64)
	b.font_size = 19
	b.pressed.connect(func():
		if Retag.apply(r):
			moved += 1
			GameState.inventory_changed.emit()
			PSfx.play("pop", 1.1, -6.0)
		_rebuild())
	h.add_child(b)
	return h
