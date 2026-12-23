extends PModal
## Rework step 17: the favours' one card for choosing pieces (scenes/hub/favour_ui.gd opens it).
##   FavourPick.open({npc, cap ("IKE ON THE PHONE"), title, line (their words), entries: [{inst, price, note}],
##       max (how many you may pick; 1 for a call), ok ("Hold it for me" / "Hold these"), no ("Not this
##       time"), pay: false when nothing's paid now (a hold, a request: the till doesn't grey the button)})
##       -> Array of the chosen entries ([] = not now)
## Their cameo and words at the head; the pieces as cards in a touch-scrolling grid (196 x 222: art on the
## left, the price on a tag in the column to its right (a struck-through ticket under it for a friend's
## price: entry `was`), name on two lines, a pencilled note: "for your Hollis Bluebird", "Kitchen · good,
## dusty"), tap to pick (a brass rim and a tick; with max 1 a tap moves the pick); the foot says how many
## and what it costs, greys the confirm when the till can't cover it. The card is as wide as its pieces
## need (one piece: a small card).

const PA := preload("res://scenes/notebook/people_art.gd")
const BL := preload("res://scenes/booth/booth_logic.gd")
const CARD := Vector2(196, 222)
## the art's width (left of the card; the price tag stands in the column to its right)
const ART_W := 100

var o: Dictionary = {}
var picked: Array = []
var cards: Array = []
var _ok: BrassButton
var _sum: Label

static func open(opts: Dictionary) -> Array:
	var m = load("res://scenes/hub/favour_pick.gd").new()
	m.o = opts
	m.dismiss_result = []
	PModal.root_add(m)
	var r = await m.closed
	return r if typeof(r) == TYPE_ARRAY else []

func _build() -> void:
	var entries: Array = o.get("entries", [])
	var vw := get_viewport().get_visible_rect().size.x if get_viewport() else 1280.0
	var cols := clampi(int((minf(vw - 120.0, 1240.0) - 60.0) / (CARD.x + 12.0)), 3, 6)
	# (round 2: sized to what's on it: one card from Ike's call makes a small card, not a 760 px one)
	cols = mini(cols, maxi(1, entries.size()))
	panel_size = Vector2(maxf(600.0 if entries.size() <= 2 else 760.0, cols * (CARD.x + 12.0) + 60.0), 0)
	panel.custom_minimum_size = panel_size
	panel.padding = 24
	body.add_theme_constant_override("separation", 10)
	var npc := str(o.get("npc", ""))
	# --- head: their cameo, the caption, their words ------------------------------------------------
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	body.add_child(head)
	var cam := Control.new()
	cam.custom_minimum_size = Vector2(92, 96)
	cam.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cam.draw.connect(func(): PA.draw_cameo(cam, Vector2(46, 48), 38, 44, npc, "smile", false, Color("#e9dcc4"), 1.15))
	head.add_child(cam)
	var hc := VBoxContainer.new()
	hc.add_theme_constant_override("separation", 2)
	hc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(hc)
	var col := Color(str(Palette.cast_info(npc).get("color", "#6b4a6e")))
	hc.add_child(Palette.label(str(o.get("cap", "")).to_upper(), Palette.font_ui_black, 16, col.darkened(0.2)))
	var tl := Palette.label(str(o.get("title", "")), Palette.font_title_bold, 28, Palette.INK)
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tl.custom_minimum_size.x = panel_size.x - 170
	hc.add_child(tl)
	var ln := para("[i]“%s”[/i]" % str(o.get("line", "")), 19, panel_size.x - 170)
	hc.add_child(ln)
	# --- the pieces ----------------------------------------------------------------------------------
	var rows := ceili(float(entries.size()) / float(cols))
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(cols * (CARD.x + 12.0), minf(rows, 2) * (CARD.y + 10.0) + (8.0 if rows > 2 else 0.0))
	sc.scroll_deadzone = 12
	body.add_child(sc)
	var grid := GridContainer.new()
	grid.columns = cols
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	sc.add_child(grid)
	preload("res://ui/scroll_fade.gd").on(sc)
	for i in entries.size():
		var c := _card(entries[i], i)
		grid.add_child(c)
		cards.append(c)
	if rows > 2:
		var more := Palette.label("drag the cards up to see all %d" % entries.size(), Palette.font_hand, 19, Palette.INK_SOFT)
		more.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		body.add_child(more)
	# --- foot ----------------------------------------------------------------------------------------
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 16)
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(foot)
	_sum = Palette.label("", Palette.font_ui_bold, 18, Palette.INK_SOFT)
	var small := entries.size() <= 2
	_sum.custom_minimum_size.x = 130 if small else 300
	_sum.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	foot.add_child(_sum)
	var no := BrassButton.make(str(o.get("no", "Not now")), "paper", 200 if small else 220, 66)
	no.pressed.connect(func(): close([]))
	foot.add_child(no)
	_ok = BrassButton.make(str(o.get("ok", "Hold these")), "plum", 260 if small else 280, 66)
	_ok.icon_name = "check"
	_ok.pressed.connect(func():
		var out: Array = []
		for i in picked:
			out.append(entries[int(i)])
		close(out))
	foot.add_child(_ok)
	if int(o.get("max", 1)) == 1 and entries.size() == 1:
		picked = [0]
	_refresh()

func _card(e: Dictionary, i: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = CARD
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	var inst: Dictionary = e.get("inst", {})
	var nm := ItemDB.display_name(inst)
	var price := int(e.get("price", 0))
	var note := str(e.get("note", ""))
	var was := int(e.get("was", 0))
	c.draw.connect(func():
		var on := picked.has(i)
		var r := Rect2(Vector2(2, 2), CARD - Vector2(4, 4))
		Palette.draw_round_rect(c, r, 12, Palette.PAPER_LIGHT if on else Palette.PAPER, Palette.BRASS_DARK if on else Color(Palette.INK, 0.35), 4.0 if on else 1.5)
		Palette.draw_glow(c, Vector2(10 + ART_W * 0.5, 70), 54, Color(Palette.GLOW, 0.3))
		c.draw_multiline_string(Palette.font_ui_bold, Vector2(12, 146), nm, HORIZONTAL_ALIGNMENT_LEFT, CARD.x - 24, 16, 2, Palette.INK)
		# (a long set name wraps to a second line rather than running off the card)
		var nfs := 17 if Palette.font_hand.get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x <= CARD.x - 24 else 15
		var ny := 211.0 if nfs == 17 else 193.0
		c.draw_multiline_string(Palette.font_hand, Vector2(12, ny), note, HORIZONTAL_ALIGNMENT_LEFT, CARD.x - 24, nfs, 2, Color("#34527a"))
		# the price on a little tag, in its own column right of the art (round 2: never over the art at
		# any width); a struck-through ticket under it when it's a friend's price
		var pt := Palette.money_str(price)
		var pfs := 22
		while pfs > 15 and Palette.font_hand.get_string_size(pt, HORIZONTAL_ALIGNMENT_LEFT, -1, pfs).x + 16 > CARD.x - ART_W - 22:
			pfs -= 1
		var pw := Palette.font_hand.get_string_size(pt, HORIZONTAL_ALIGNMENT_LEFT, -1, pfs).x + 16
		var tr := Rect2(CARD.x - pw - 8, 12, pw, 30)
		Palette.draw_round_rect(c, tr, 6, Color("#fbf3dc"), Palette.INK, 1.5)
		c.draw_string(Palette.font_hand, tr.position + Vector2(8, 22), pt, HORIZONTAL_ALIGNMENT_LEFT, -1, pfs, Palette.INK)
		if was > price:
			var wt := Palette.money_str(was)
			var ww := Palette.font_hand.get_string_size(wt, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
			var wp := Vector2(CARD.x - ww - 12, 64)
			c.draw_string(Palette.font_hand, wp, wt, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Palette.INK_SOFT)
			c.draw_line(wp + Vector2(-2, -6), wp + Vector2(ww + 2, -6), Palette.DANGER, 1.6)
		if on:
			# (the tick in the right-hand column, under the price: the art would cover it on the left)
			var tk := Vector2(CARD.x - 32, 106)
			c.draw_circle(tk, 17, Palette.PLUM)
			c.draw_polyline(PackedVector2Array([tk + Vector2(-8, 0), tk + Vector2(-2, 6), tk + Vector2(8, -7)]), Palette.PAPER_LIGHT, 3.0, true))
	var art := BL.art(inst, ART_W, 120)
	art.position = Vector2(10, 12)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(art)
	c.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			c.accept_event()
			toggle(i))
	return c

## Picks or unpicks card i (tests and shots call it too).
func toggle(i: int) -> void:
	var mx := int(o.get("max", 1))
	if picked.has(i):
		picked.erase(i)
	elif mx == 1:
		picked = [i]
	elif picked.size() < mx:
		picked.append(i)
	else:
		Toast.show_toast("%s holds %d for you. Untick one first." % [Palette.cast_name(str(o.get("npc", ""))), mx], "info", "", 2.4)
	_refresh()

func _refresh() -> void:
	var entries: Array = o.get("entries", [])
	var tot := 0
	for i in picked:
		tot += int(entries[int(i)].get("price", 0))
	var mx := int(o.get("max", 1))
	# (a hold or a request is paid later: only a piece paid for now greys the button)
	var short := bool(o.get("pay", true)) and tot > GameState.money
	if _sum:
		if picked.is_empty():
			_sum.text = ("Pick up to %d" % mx) if mx > 1 else ("Pick one" if entries.size() > 1 else "")
		else:
			_sum.text = "%d of %d · %s%s" % [picked.size(), mx, Palette.money_str(tot), ("  (you've %s)" % Palette.money_str(GameState.money)) if short else ""]
		_sum.add_theme_color_override("font_color", Palette.ink(Palette.DANGER) if short else Palette.INK_SOFT)
	if _ok:
		_ok.disabled = picked.is_empty() or short
	for c in cards:
		c.queue_redraw()
