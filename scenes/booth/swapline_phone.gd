extends CanvasLayer
## Swapline on your phone (P7): the fictional local marketplace app. Selling tab (your listings with
## views/watchers/offers), Inbox (buyer threads: "is this still available?", lowballers, serious
## buyers) with Accept / Counter / Decline, and a List tab to post a piece with a photo, a price and a
## small fee. Offers arrive with game time (swapline_market.gd).
##   var p := SwaplinePhone.new(); p.compose_uid = uid; root.add_child(p); await p.closed

signal closed()

const BL := preload("res://scenes/booth/booth_logic.gd")
const SW := preload("res://scenes/booth/swapline_market.gd")

const SwapApp := preload("res://scenes/venues/online/swap_app.gd")

## Brand colours: the same Swapline app as the buying side (scenes/venues/online/swap_app.gd).
const CORAL := SwapApp.CORAL
const CORAL_D := SwapApp.CORAL_D
const DEEP := SwapApp.DEEP          # Swapline teal: status + app bar, dark buttons
const TXT := SwapApp.TXT
const CREAM := SwapApp.CREAM
const MINT := Color("#5fae8c")
const GREY := SwapApp.MUTED
const LINE := SwapApp.LINE
const BUBBLE := Color("#efe9e2")

const PHONE := Rect2(452, 14, 392, 694)
const SCREEN := Rect2(468, 52, 360, 620)

var compose_uid := ""
var from_buy := false          # opened from the Swapline buying screen (venue_online): Browse just closes
var wants_browse := false      # the Browse tab was pressed: the opener should show the buying feed
var page := "selling"          # selling | inbox | list | compose | listing | chat
var cur_listing: Dictionary = {}
var cur_thread: Dictionary = {}
var compose_price := 0
var counter_amt := 0
var _root: Control
var _desk: Control   # the phone and Benny's rules, on a 1280x720 board in the middle of any screen
var _screen: Control
var _content: Control
var _tabs: Control
var _dim: ColorRect
var _phone_node: Control
var _closing := false
var _counter_open := false

func _ready() -> void:
	layer = 66
	add_to_group("patina_modal")
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	_dim = ColorRect.new()
	_dim.color = Color(Palette.NIGHT, 0.0)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed:
			close())
	_root.add_child(_dim)
	_desk = Control.new()
	_desk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_desk)
	ScreenFit.centre(_desk, true)
	_build_side_notes()
	_phone_node = Control.new()
	_phone_node.position = Vector2.ZERO
	_phone_node.size = Vector2(1280, 720)
	_phone_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_phone_node.draw.connect(_draw_phone)
	_desk.add_child(_phone_node)
	_screen = Control.new()
	_screen.position = SCREEN.position
	_screen.size = SCREEN.size
	_screen.clip_contents = true
	_screen.draw.connect(_draw_screen_chrome)
	_phone_node.add_child(_screen)
	_content = Control.new()
	_content.position = Vector2(0, 74)
	_content.size = Vector2(SCREEN.size.x, SCREEN.size.y - 74 - 66)
	_content.clip_contents = true
	_screen.add_child(_content)
	_tabs = HBoxContainer.new()
	_tabs.position = Vector2(0, SCREEN.size.y - 66)
	_tabs.size = Vector2(SCREEN.size.x, 66)
	(_tabs as HBoxContainer).add_theme_constant_override("separation", 0)
	_screen.add_child(_tabs)
	SW.catch_up()
	if compose_uid != "" and SW.can_list(GameState.get_item(compose_uid)) == "":
		_open_compose(compose_uid)
	else:
		show_page("selling" if not SW.active().is_empty() or SW.unread_count() == 0 else "inbox")
	_phone_node.position.y = 760
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_dim, "color:a", 0.6, 0.25)
	tw.tween_property(_phone_node, "position:y", 0.0, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	PSfx.play("whoosh", 1.2, -10)

func _build_side_notes() -> void:
	var note := Control.new()
	note.position = Vector2(110, 150)
	note.size = Vector2(300, 300)
	note.rotation = -0.04
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fee := int(round(SW.fee_rate() * 100))
	note.draw.connect(func():
		note.draw_rect(Rect2(Vector2(6, 8), note.size), Color(0, 0, 0, 0.3))
		note.draw_rect(Rect2(Vector2.ZERO, note.size), Color("#fbf3dc"))
		for k in 8:
			note.draw_line(Vector2(10, 70 + k * 30), Vector2(note.size.x - 10, 70 + k * 30), Color(Palette.TEAL, 0.14), 1)
		note.draw_rect(Rect2(note.size.x * 0.5 - 40, -10, 80, 24), Color(0.96, 0.92, 0.76, 0.85))
		note.draw_string(Palette.font_hand, Vector2(18, 48), "Benny's Swapline rules", HORIZONTAL_ALIGNMENT_LEFT, -1, 27, Palette.ink(Palette.ROSE))
		var lines := ["1. Sells faster than the booth.", "2. ...but buyers pay a bit less.", "3. Fee is %d%%, paid when you post%s." % [fee, " (pro rate!)" if GameState.has_perk("swapline_pro") else ""],
			"4. Lowballers gonna lowball.", "5. Counter! Most folks budge.", "6. Offers expire after a day.", "7. Can't list what's on a shelf."]
		for k in lines.size():
			note.draw_string(Palette.font_hand, Vector2(18, 92 + k * 30), lines[k], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("#2b4a7a")))
	_desk.add_child(note)
	var close_b := BrassButton.make("Back to browsing" if from_buy else "Put phone away", "wood", 250, 68)
	close_b.icon_name = "close"
	close_b.position = Vector2(920, 620)
	close_b.pressed.connect(close)
	_desk.add_child(close_b)

func close() -> void:
	if _closing:
		return
	_closing = true
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_dim, "color:a", 0.0, 0.2)
	tw.tween_property(_phone_node, "position:y", 760.0, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	for c in _desk.get_children():
		if c != _dim and c != _phone_node:
			tw.tween_property(c, "modulate:a", 0.0, 0.2)
	await tw.finished
	closed.emit()
	queue_free()

func refresh() -> void:
	show_page(page)

# =============================================================================================
# chrome
# =============================================================================================
func _draw_phone() -> void:
	var c := _phone_node
	var r := PHONE
	c.draw_rect(Rect2(r.position + Vector2(10, 14), r.size), Color(0, 0, 0, 0.35))
	Palette.draw_round_rect(c, r, 46, Color("#1d2229"), Palette.INK, 4)
	Palette.draw_round_rect(c, r.grow(-4), 42, Color("#2a313a"))
	Palette.draw_round_rect(c, Rect2(r.position + Vector2(8, 8), r.size - Vector2(16, 16)), 38, Color("#111418"))
	# side buttons
	c.draw_rect(Rect2(r.end.x - 1, r.position.y + 140, 5, 60), Color("#2a313a"))
	c.draw_rect(Rect2(r.position.x - 4, r.position.y + 120, 5, 40), Color("#2a313a"))
	c.draw_rect(Rect2(r.position.x - 4, r.position.y + 170, 5, 40), Color("#2a313a"))
	# screen frame
	Palette.draw_round_rect(c, SCREEN.grow(2), 26, Color("#000000"))
	# camera notch
	Palette.draw_round_rect(c, Rect2(SCREEN.position.x + SCREEN.size.x * 0.5 - 50, SCREEN.position.y - 24, 100, 18), 9, Color("#000000"))
	c.draw_circle(Vector2(SCREEN.position.x + SCREEN.size.x * 0.5 + 30, SCREEN.position.y - 15), 4, Color("#1c2a3a"))
	# gloss
	c.draw_line(r.position + Vector2(40, 6), r.position + Vector2(r.size.x - 60, 6), Color(1, 1, 1, 0.12), 2)

func _draw_screen_chrome() -> void:
	var s := _screen
	Palette.draw_round_rect(s, Rect2(Vector2.ZERO, SCREEN.size), 24, CREAM)
	# status bar + app bar in Swapline teal, exactly like the buying side of the app
	Palette.draw_round_rect(s, Rect2(0, 0, SCREEN.size.x, 40), 24, DEEP)
	s.draw_rect(Rect2(0, 20, SCREEN.size.x, 54), DEEP)
	s.draw_string(Palette.font_ui_black, Vector2(22, 21), Palette.time_str(GameState.minute), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
	for k in 4:
		s.draw_rect(Rect2(SCREEN.size.x - 78 + k * 6, 16 - k * 3, 4, 4 + k * 3), Color.WHITE)
	Palette.draw_round_rect(s, Rect2(SCREEN.size.x - 46, 8, 28, 13), 3, Color(0, 0, 0, 0), Color.WHITE, 1.5)
	s.draw_rect(Rect2(SCREEN.size.x - 43, 11, 17, 7), Color.WHITE)
	SwapApp._logo(s, Vector2(14, 33), 1.0)
	s.draw_string(Palette.font_ui_black, Vector2(54, 61), "Swapline", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color.WHITE)
	var sub: String = {"selling": "Selling", "inbox": "Messages", "list": "New listing", "compose": "New listing", "listing": "Listing", "chat": "Messages"}.get(page, "")
	s.draw_string(Palette.font_ui_bold, Vector2(0, 58), sub, HORIZONTAL_ALIGNMENT_RIGHT, SCREEN.size.x - 16, 16, Color(1, 1, 1, 0.8))
	# tab bar background
	s.draw_rect(Rect2(0, SCREEN.size.y - 66, SCREEN.size.x, 66), Color.WHITE)
	s.draw_line(Vector2(0, SCREEN.size.y - 66), Vector2(SCREEN.size.x, SCREEN.size.y - 66), LINE, 1.5)

static func _draw_logo(ci: CanvasItem, c: Vector2, r: float) -> void:
	# the one Swapline mark (coral tile, two chasing arrows), shared with the buying screens
	var k := r / 16.0
	SwapApp._logo(ci, c - Vector2(16, 16) * k, k)

# =============================================================================================
# widgets
# =============================================================================================
func _app_button(t: String, col: Color, w: float, h: float = 64.0, txt_col: Color = CREAM) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(w, h)
	b.focus_mode = Control.FOCUS_NONE
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = col if st != "pressed" else col.darkened(0.15)
		if st == "disabled":
			sb.bg_color = Color(col, 0.35)
		sb.set_corner_radius_all(14)
		sb.content_margin_left = 8
		sb.content_margin_right = 8
		if st == "focus":
			sb.draw_center = false
		b.add_theme_stylebox_override(st, sb)
	b.add_theme_font_override("font", Palette.font_ui_black)
	b.add_theme_font_size_override("font_size", 30 if t.length() <= 1 else 17)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, txt_col)
	b.add_theme_color_override("font_disabled_color", Color(txt_col, 0.6))
	b.pressed.connect(func(): PSfx.play("blip", 1.4, -10))
	return b

## The back chip is 52x48; `area` is the room round it that takes the tap as well (nothing else is tappable
## in there).
func _back_button(chip: Vector2, area: Rect2) -> Button:
	var b := _app_button("", DEEP, area.size.x, area.size.y)
	b.position = area.position
	b.size = area.size
	for st in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.draw.connect(func():
		var r := Rect2(chip - area.position, Vector2(52, 48))
		Palette.draw_round_rect(b, r, 14, DEEP.darkened(0.15) if b.is_pressed() else DEEP)
		PIcons.draw(b, "back", r.get_center(), 22, CREAM))
	return b

func _row_button(h: float) -> Button:
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(SCREEN.size.x, h)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(CORAL, 0.08)
	b.add_theme_stylebox_override("pressed", sb)
	b.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return b

func _scroll_box() -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.size = _content.size
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_content.add_child(sc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.custom_minimum_size.x = SCREEN.size.x
	sc.add_child(v)
	preload("res://ui/scroll_fade.gd").on(sc, CREAM)
	return v

func _avatar(ci: CanvasItem, c: Vector2, r: float, t: Dictionary) -> void:
	var cols := [Color("#7c9cc4"), Color("#c4887c"), Color("#8cb48a"), Color("#b89ac8"), Color("#d4b060"), Color("#6aa8a8")]
	var col: Color = cols[int(t.get("seed", 0)) % cols.size()]
	ci.draw_circle(c, r, col)
	ci.draw_string(Palette.font_ui_black, c + Vector2(-r, r * 0.38), str(t.get("buyer", "?")).substr(0, 1), HORIZONTAL_ALIGNMENT_CENTER, r * 2, int(r * 1.05), Color.WHITE)

func _photo(it_id: String, inst: Dictionary, px: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(px, px)
	c.size = Vector2(px, px)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var r := Rect2(Vector2.ZERO, Vector2(px, px))
		Palette.draw_round_rect(c, r, px * 0.1, Color("#d9cdbd"))
		# a phone snapshot on a tabletop: warm light top-left, darker bottom
		Palette.draw_glow(c, Vector2(px * 0.35, px * 0.3), px * 0.7, Color(1, 0.95, 0.8, 0.5))
		c.draw_rect(Rect2(0, px * 0.72, px, px * 0.28), Color("#b89c7a")))
	var art := BL.art(inst if not inst.is_empty() else {"id": it_id, "uid": it_id}, px * 0.84, 128 if px <= 128 else 256)
	art.position = Vector2(px * 0.08, px * 0.06)
	c.add_child(art)
	return c

# =============================================================================================
# pages
# =============================================================================================
func show_page(p: String) -> void:
	page = p
	_counter_open = false
	for ch in _content.get_children():
		ch.queue_free()
	for ch in _tabs.get_children():
		ch.queue_free()
	_build_tabs()
	match p:
		"selling":
			_page_selling()
		"inbox":
			_page_inbox()
		"list":
			_page_list()
		"compose":
			_page_compose()
		"listing":
			_page_listing()
		"chat":
			_page_chat()
	_screen.queue_redraw()

func _build_tabs() -> void:
	var un := SW.unread_count()
	# one app: Browse (the buying feed) next to the selling tabs, same nav style as the buying screens
	var defs := [["browse", "Browse", "search"], ["selling", "Selling", "tag"], ["inbox", "Messages", "speech"], ["list", "List item", "plus"]]
	var tw := SCREEN.size.x / float(defs.size())
	for d in defs:
		var key: String = d[0]
		var b := Button.new()
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.text = d[1]
		b.custom_minimum_size = Vector2(tw, 66)
		b.add_theme_font_override("font", Palette.font_ui_bold)
		b.add_theme_font_size_override("font_size", 16)
		var on := page == key or (key == "selling" and page == "listing") or (key == "inbox" and page == "chat") or (key == "list" and page == "compose")
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(k, CORAL if on else GREY)
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		var ic := Control.new()
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic.position = Vector2(tw * 0.5 - 30, 5)
		ic.size = Vector2(60, 26)
		var icon: String = d[2]
		ic.draw.connect(func():
			if on:
				Palette.draw_round_rect(ic, Rect2(Vector2.ZERO, ic.size), 13, Color(CORAL, 0.14))
			PIcons.draw(ic, icon, Vector2(30, 13), 20, CORAL if on else GREY))
		b.add_child(ic)
		b.add_theme_constant_override("h_separation", 0)
		var sb := StyleBoxEmpty.new()
		sb.content_margin_top = 28
		for st in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, sb)
		b.pressed.connect(func():
			PSfx.play("blip", 1.3, -10)
			if key == "browse":
				wants_browse = true
				close()
				return
			show_page(key))
		_tabs.add_child(b)
		if key == "inbox" and un > 0:
			var dot := Control.new()
			dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			dot.position = Vector2(tw * 0.5 + 8, 0)
			var us := str(un)
			dot.draw.connect(func():
				dot.draw_circle(Vector2(9, 9), 9, CORAL)
				var w := Palette.font_ui_black.get_string_size(us, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
				dot.draw_string(Palette.font_ui_black, Vector2(9 - w * 0.5, 13.5), us, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE))
			b.add_child(dot)

func _empty_note(v: VBoxContainer, title: String, txt: String) -> void:
	var c := Control.new()
	c.custom_minimum_size = Vector2(SCREEN.size.x, 260)
	c.draw.connect(func():
		_draw_logo(c, Vector2(SCREEN.size.x * 0.5, 80), 38)
		c.draw_string(Palette.font_ui_black, Vector2(0, 160), title, HORIZONTAL_ALIGNMENT_CENTER, SCREEN.size.x, 19, TXT)
		c.draw_multiline_string(Palette.font_ui_semibold, Vector2(30, 188), txt, HORIZONTAL_ALIGNMENT_CENTER, SCREEN.size.x - 60, 16, -1, GREY))
	v.add_child(c)

# --- selling -----------------------------------------------------------------------------------
func _page_selling() -> void:
	var v := _scroll_box()
	var act := SW.active()
	var sold: Array = []
	for l in GameState.listings:
		if bool(l.get("sold", false)):
			sold.append(l)
	# rw17: Benny's favour: booth pieces he cross-lists on his own page (your tag, no fee)
	var FV = load("res://autoload/favours.gd")
	if int(FV.level("benny")) > 0:
		_benny_section(v, FV)
	if act.is_empty() and sold.is_empty():
		_empty_note(v, "Nothing for sale yet", "Tap “List item” to post a piece. Buyers in town will start messaging as time passes.")
		var b := _app_button("List something", CORAL, 220)
		var cc := CenterContainer.new()
		cc.add_child(b)
		b.pressed.connect(func(): show_page("list"))
		v.add_child(cc)
		return
	_section(v, "ACTIVE · %d" % act.size())
	for l in act:
		v.add_child(_listing_row(l))
	if not sold.is_empty():
		_section(v, "SOLD")
		for k in range(sold.size() - 1, maxi(-1, sold.size() - 5), -1):
			v.add_child(_listing_row(sold[k]))

## rw17: "ON BENNY'S PAGE · n/N": his cross-listings of your booth pieces (still on your shelf), the empty
## places with how to fill one, and what his followers have bought lately.
func _benny_section(v: VBoxContainer, FV) -> void:
	var xs: Array = FV.crossed()
	_section(v, "ON BENNY'S PAGE · %d/%d · NO FEE" % [xs.size(), int(FV.benny_slots())])
	for u in xs:
		var inst := GameState.get_item(str(u))
		var c := Control.new()
		c.custom_minimum_size = Vector2(SCREEN.size.x, 84)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ph := _photo(str(inst.id), inst, 64)
		ph.position = Vector2(14, 10)
		c.add_child(ph)
		var nm := str(ItemDB.get_def(str(inst.id)).get("name", ""))
		var tag := Palette.money_str(BL.ask_of(inst))
		# (round 2: past what his followers pay, Benny's note says so instead of the plain line)
		var sub := "@benny.finds · on your shelf too" if FV.benny_word(inst) == "" else "Benny: too steep (street ~%s)" % Palette.money_str(FV.benny_street(inst))
		var subc := GREY if FV.benny_word(inst) == "" else CORAL
		c.draw.connect(func():
			c.draw_string(Palette.font_ui_black, Vector2(92, 28), _fit(nm, 16, 250), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, TXT)
			c.draw_string(Palette.font_ui_black, Vector2(92, 52), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, CORAL)
			c.draw_string(Palette.font_ui_semibold, Vector2(92, 74), sub, HORIZONTAL_ALIGNMENT_LEFT, SCREEN.size.x - 100, ScreenFit.text_size(Palette.font_ui_semibold, sub, SCREEN.size.x - 100, 16), subc)
			c.draw_line(Vector2(92, 83), Vector2(SCREEN.size.x, 83), LINE, 1))
		v.add_child(c)
	if xs.size() < int(FV.benny_slots()):
		var e := Control.new()
		e.custom_minimum_size = Vector2(SCREEN.size.x, 70)
		e.mouse_filter = Control.MOUSE_FILTER_IGNORE
		e.draw.connect(func():
			e.draw_multiline_string(Palette.font_ui_semibold, Vector2(16, 22), "Tap a piece on your shelf, then \"Benny's page\". It sells at your tag, no haggling, if the tag's near what it goes for.", HORIZONTAL_ALIGNMENT_LEFT, SCREEN.size.x - 32, 16, -1, GREY))
		v.add_child(e)
	var lg: Array = FV.ent("benny").get("sold", [])
	for k in range(lg.size() - 1, maxi(-1, lg.size() - 3), -1):
		var s: Dictionary = lg[k]
		var r := Control.new()
		r.custom_minimum_size = Vector2(SCREEN.size.x, 44)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var t := "SOLD · %s · %s" % [_fit(str(ItemDB.get_def(str(s.id)).get("name", "")), 16, 200), Palette.money_str(int(s.price))]
		var t2 := "to %s, off Benny's page" % str(s.who)
		r.draw.connect(func():
			r.draw_string(Palette.font_ui_black, Vector2(16, 18), t, HORIZONTAL_ALIGNMENT_LEFT, SCREEN.size.x - 24, ScreenFit.text_size(Palette.font_ui_black, t, SCREEN.size.x - 24, 16), MINT)
			r.draw_string(Palette.font_ui_semibold, Vector2(16, 37), t2, HORIZONTAL_ALIGNMENT_LEFT, SCREEN.size.x - 24, ScreenFit.text_size(Palette.font_ui_semibold, t2, SCREEN.size.x - 24, 16), GREY))
		v.add_child(r)

func _section(v: VBoxContainer, t: String) -> void:
	var c := Control.new()
	c.custom_minimum_size = Vector2(SCREEN.size.x, 34)
	c.draw.connect(func(): c.draw_string(Palette.font_ui_black, Vector2(16, 24), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, GREY))
	v.add_child(c)

func _listing_row(l: Dictionary) -> Button:
	var b := _row_button(92)
	var inst: Dictionary = GameState.get_item(str(l.uid))
	var ph := _photo(str(l.id), inst, 70)
	ph.position = Vector2(14, 11)
	b.add_child(ph)
	var nm := str(ItemDB.get_def(str(l.id)).get("name", l.id))
	var offers := 0
	var unread := 0
	for t in l.threads:
		if int(t.get("amount", 0)) > 0 and str(t.state) == "open":
			offers += 1
		if bool(t.get("unread", false)):
			unread += 1
	var is_sold := bool(l.get("sold", false))
	var info := Control.new()
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.size = Vector2(SCREEN.size.x, 92)
	info.draw.connect(func():
		info.draw_string(Palette.font_ui_black, Vector2(96, 30), _fit(nm, 16, 220), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, TXT)
		if is_sold:
			info.draw_string(Palette.font_ui_black, Vector2(96, 54), "SOLD · %s" % Palette.money_str(int(l.get("sold_price", 0))), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, MINT)
			info.draw_string(Palette.font_ui_semibold, Vector2(96, 76), "to @%s" % str(l.get("sold_to", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, GREY)
		else:
			info.draw_string(Palette.font_ui_black, Vector2(96, 54), Palette.money_str(int(l.price)), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, CORAL)
			info.draw_string(Palette.font_ui_semibold, Vector2(96, 76), "%d views · %d watching · %s" % [int(l.views), int(l.watchers), SW.time_ago(int(l.listed_at))], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, GREY)
			if offers > 0:
				var t := "%d offer%s" % [offers, "" if offers == 1 else "s"]
				var w := Palette.font_ui_black.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 16
				Palette.draw_round_rect(info, Rect2(SCREEN.size.x - w - 14, 40, w, 22), 11, CORAL)
				info.draw_string(Palette.font_ui_black, Vector2(SCREEN.size.x - w - 6, 56), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, CREAM)
			if unread > 0:
				info.draw_circle(Vector2(SCREEN.size.x - 20, 22), 6, CORAL)
		info.draw_line(Vector2(96, 91), Vector2(SCREEN.size.x, 91), LINE, 1))
	b.add_child(info)
	if not is_sold:
		b.pressed.connect(func():
			cur_listing = l
			show_page("listing"))
	return b

# --- listing detail ---------------------------------------------------------------------------
func _page_listing() -> void:
	var l := cur_listing
	if l.is_empty():
		show_page("selling")
		return
	var v := _scroll_box()
	var inst: Dictionary = GameState.get_item(str(l.uid))
	var top := Control.new()
	top.custom_minimum_size = Vector2(SCREEN.size.x, 196)
	var ph := _photo(str(l.id), inst, 176)
	ph.position = Vector2(12, 10)
	top.add_child(ph)
	var nm := str(ItemDB.get_def(str(l.id)).get("name", l.id))
	var ago := SW.time_ago(int(l.listed_at))
	var seen := "%d views · %d watching" % [int(l.views), int(l.watchers)]
	var posted := "Listed %s · fee %s" % ["just now" if ago == "now" else ago + " ago", Palette.money_str(int(l.fee))]
	top.draw.connect(func():
		top.draw_multiline_string(Palette.font_ui_black, Vector2(198, 34), nm, HORIZONTAL_ALIGNMENT_LEFT, 150, 16, 3, TXT)
		top.draw_string(Palette.font_ui_black, Vector2(198, 112), Palette.money_str(int(l.price)), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, CORAL)
		top.draw_string(Palette.font_ui_semibold, Vector2(198, 136), seen, HORIZONTAL_ALIGNMENT_LEFT, -1, ScreenFit.text_size(Palette.font_ui_semibold, seen, 156.0, 16), GREY)
		top.draw_string(Palette.font_ui_semibold, Vector2(198, 156), posted, HORIZONTAL_ALIGNMENT_LEFT, -1, ScreenFit.text_size(Palette.font_ui_semibold, posted, 156.0, 14), GREY))
	var back := _back_button(Vector2(14, 14), Rect2(0, 0, 84, 80))
	back.pressed.connect(func(): show_page("selling"))
	top.add_child(back)
	v.add_child(top)
	_section(v, "MESSAGES · %d" % (l.threads as Array).size())
	if (l.threads as Array).is_empty():
		var c := Control.new()
		c.custom_minimum_size = Vector2(SCREEN.size.x, 70)
		c.draw.connect(func(): c.draw_multiline_string(Palette.font_ui_semibold, Vector2(16, 24), "No messages yet. Buyers browse through the day — check back later.", HORIZONTAL_ALIGNMENT_LEFT, SCREEN.size.x - 32, 16, -1, GREY))
		v.add_child(c)
	for t in l.threads:
		v.add_child(_thread_row(l, t))
	var rowb := HBoxContainer.new()
	rowb.add_theme_constant_override("separation", 10)
	rowb.alignment = BoxContainer.ALIGNMENT_CENTER
	rowb.custom_minimum_size = Vector2(SCREEN.size.x, 80)
	var down := _app_button("−5%", DEEP, 90)
	down.pressed.connect(func():
		SW.reprice(l, _five_less(int(l.price)))
		show_page("listing"))
	var delist := _app_button("Take down", GREY, 150)
	delist.pressed.connect(func():
		SW.delist(l)
		BL.note("Listing removed (the fee isn't refunded).", "info")
		show_page("selling"))
	rowb.add_child(down)
	rowb.add_child(delist)
	v.add_child(rowb)

## 5% off; one step down where the rounding would put it back to the same price.
static func _five_less(price: int) -> int:
	var p := BL.nice(price * 0.95)
	return p if p < price else maxi(1, price - BL.step_for(price))

# --- inbox ------------------------------------------------------------------------------------
func _page_inbox() -> void:
	var v := _scroll_box()
	var all: Array = []
	for l in SW.active():
		for t in l.threads:
			all.append([l, t])
	all.sort_custom(func(a, b): return int(a[1].msgs[-1].at) > int(b[1].msgs[-1].at))
	if all.is_empty():
		_empty_note(v, "No messages yet", "List something and buyers will message you over the day: questions, lowball offers and serious buyers.")
		return
	for e in all:
		v.add_child(_thread_row(e[0], e[1]))

func _thread_row(l: Dictionary, t: Dictionary) -> Button:
	var b := _row_button(78)
	var last: Dictionary = t.msgs[-1]
	var nm := str(ItemDB.get_def(str(l.id)).get("name", ""))
	var st := str(t.state)
	var info := Control.new()
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.size = Vector2(SCREEN.size.x, 78)
	var inst: Dictionary = GameState.get_item(str(l.uid))
	var ph := _photo(str(l.id), inst, 34)
	ph.position = Vector2(SCREEN.size.x - 50, 22)
	info.draw.connect(func():
		_avatar(info, Vector2(36, 39), 22, t)
		var unread := bool(t.get("unread", false))
		info.draw_string(Palette.font_ui_black if unread else Palette.font_ui_bold, Vector2(70, 28), "@" + str(t.handle), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, TXT)
		var prev := str(last.text)
		if str(last.from) == "you":
			prev = "You: " + prev
		info.draw_string(Palette.font_ui_semibold, Vector2(70, 50), _fit(prev, 16, 210), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, TXT if unread else GREY)
		var badge := ""
		var bc := GREY
		match st:
			"open":
				if int(t.amount) > 0:
					badge = "OFFER %s" % Palette.money_str(int(t.amount))
					bc = CORAL if str(t.kind) == "serious" or bool(t.get("agreed", false)) else Color("#c49a3a")
			"new_ask":
				badge = "QUESTION"
				bc = Color("#6a8fb4")
			"countered", "asked":
				badge = "WAITING"
			"declined", "gone":
				badge = "CLOSED"
			"accepted":
				badge = "SOLD"
				bc = MINT
		if badge != "":
			info.draw_string(Palette.font_ui_black, Vector2(70, 68), badge + " · " + _fit(nm, 16, 120), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, bc)
		info.draw_string(Palette.font_ui_semibold, Vector2(0, 26), SW.time_ago(int(last.at)), HORIZONTAL_ALIGNMENT_RIGHT, SCREEN.size.x - 58, 16, GREY)
		if unread:
			info.draw_circle(Vector2(10, 39), 5, CORAL)
		info.draw_line(Vector2(70, 77), Vector2(SCREEN.size.x, 77), LINE, 1))
	b.add_child(info)
	info.add_child(ph)
	b.pressed.connect(func():
		cur_listing = l
		cur_thread = t
		show_page("chat"))
	return b

# --- chat -------------------------------------------------------------------------------------
func _page_chat() -> void:
	var l := cur_listing
	var t := cur_thread
	if t.is_empty():
		show_page("inbox")
		return
	t.unread = false
	var head := Control.new()
	head.size = Vector2(SCREEN.size.x, 58)
	var inst: Dictionary = GameState.get_item(str(l.uid))
	var ph := _photo(str(l.id), inst, 42)
	ph.position = Vector2(SCREEN.size.x - 56, 8)
	head.add_child(ph)
	head.draw.connect(func():
		head.draw_rect(Rect2(0, 0, SCREEN.size.x, 58), Color.WHITE)
		_avatar(head, Vector2(88, 29), 18, t)
		head.draw_string(Palette.font_ui_black, Vector2(114, 26), "@" + str(t.handle), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, TXT)
		head.draw_string(Palette.font_ui_semibold, Vector2(114, 45), _fit("%s · listed %s" % [str(ItemDB.get_def(str(l.id)).get("name", "")), Palette.money_str(int(l.price))], 16, 176), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, GREY)
		head.draw_line(Vector2(0, 57), Vector2(SCREEN.size.x, 57), LINE, 1))
	var back := _back_button(Vector2(8, 5), Rect2(0, 0, 84, 72))
	back.pressed.connect(func(): show_page("inbox"))
	head.add_child(back)
	_content.add_child(head)
	# messages
	var msgs := Control.new()
	msgs.position = Vector2(0, 58)
	msgs.size = Vector2(SCREEN.size.x, _content.size.y - 58 - 84)
	msgs.clip_contents = true
	_content.add_child(msgs)
	_content.move_child(head, -1)   # its Back reaches a little below the bar
	var y := 10.0
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	col.size = Vector2(SCREEN.size.x, 0)
	msgs.add_child(col)
	for m in t.msgs:
		col.add_child(_bubble(m, t))
	await get_tree().process_frame
	if not is_instance_valid(col):
		return
	var h := col.get_combined_minimum_size().y
	col.position.y = minf(8.0, msgs.size.y - h - 8.0)
	# actions
	var bar := HBoxContainer.new()
	bar.position = Vector2(0, _content.size.y - 80)
	bar.size = Vector2(SCREEN.size.x, 76)
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 8)
	_content.add_child(bar)
	var st := str(t.state)
	if st == "new_ask":
		var y1 := _app_button("Yes, it's available!", CORAL, 260)
		y1.pressed.connect(func():
			SW.answer_ask(l, t)
			show_page("chat"))
		bar.add_child(y1)
	elif st == "open" and int(t.amount) > 0:
		var a := _app_button("Accept %s" % Palette.money_str(int(t.amount)), MINT, 150)
		a.pressed.connect(func(): _accept(l, t))
		var d := _app_button("✕", GREY, 64)
		d.pressed.connect(func():
			SW.decline(l, t)
			show_page("chat"))
		bar.add_child(a)
		if int(t.amount) < int(l.price):   # (after a price cut they may offer all of it already)
			var c := _app_button("Counter", CORAL, 104)
			c.pressed.connect(func(): _open_counter(l, t))
			bar.add_child(c)
		bar.add_child(d)
	else:
		var note: String = {"countered": "Waiting for their reply…", "asked": "Waiting for their offer…", "declined": "You passed on this one.", "gone": "This buyer has moved on.", "accepted": "Sold! They'll pick it up at the mall."}.get(st, "")
		var lab := Palette.label(note, Palette.font_ui_bold, 16, GREY)
		bar.add_child(lab)

func _bubble(m: Dictionary, t: Dictionary) -> Control:
	var from := str(m.from)
	var c := Control.new()
	var txt := str(m.text)
	var maxw := 230.0
	var f: Font = Palette.font_ui_semibold
	var sz := f.get_multiline_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, maxw, 16)
	var has_amt := m.has("amount") and from == "them"
	var bh := sz.y + 20 + (44 if has_amt else 0)
	var bw := maxf(sz.x + 24, 150.0 if has_amt else 0.0)
	c.custom_minimum_size = Vector2(SCREEN.size.x, bh + (14 if from != "sys" else 0))
	c.draw.connect(func():
		if from == "sys":
			c.draw_string(Palette.font_ui_bold, Vector2(0, 16), "— %s —" % txt, HORIZONTAL_ALIGNMENT_CENTER, SCREEN.size.x, 16, GREY)
			return
		var x := 14.0 if from == "them" else SCREEN.size.x - bw - 14.0
		var r := Rect2(x, 0, bw, bh)
		Palette.draw_round_rect(c, r, 16, BUBBLE if from == "them" else CORAL)
		c.draw_multiline_string(f, Vector2(x + 12, 22), txt, HORIZONTAL_ALIGNMENT_LEFT, maxw, 16, -1, TXT if from == "them" else CREAM)
		if has_amt:
			var ar := Rect2(x + 8, sz.y + 14, bw - 16, 38)
			Palette.draw_round_rect(c, ar, 10, Color.WHITE, Color(CORAL, 0.6), 1.5)
			c.draw_string(Palette.font_ui_black, ar.position + Vector2(10, 26), "OFFER", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, GREY)
			c.draw_string(Palette.font_ui_black, ar.position + Vector2(0, 28), Palette.money_str(int(m.amount)), HORIZONTAL_ALIGNMENT_RIGHT, ar.size.x - 10, 20, CORAL)
		c.draw_string(Palette.font_ui_semibold, Vector2(x + (4 if from == "them" else bw - 40), bh + 12), SW.time_ago(int(m.at)), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, GREY))
	return c

func _accept(l: Dictionary, t: Dictionary) -> void:
	var r: Dictionary = SW.accept(l, t)
	if r.is_empty():
		return
	PSfx.play("coin")
	# the chat itself shows the sale and the HUD pops the cash, so no slip over the phone
	show_page("chat")

func _open_counter(l: Dictionary, t: Dictionary) -> void:
	if _counter_open:
		return
	_counter_open = true
	counter_amt = mini(int(l.price), maxi(int(t.amount) + BL.step_for(int(t.amount)), BL.round_offer((int(t.amount) + int(l.price)) * 0.5)))
	var sheet := Control.new()
	sheet.position = Vector2(0, _content.size.y - 210)
	sheet.size = Vector2(SCREEN.size.x, 210)
	var amt_l := Label.new()
	sheet.draw.connect(func():
		Palette.draw_round_rect(sheet, Rect2(0, 0, SCREEN.size.x, 230), 22, Color.WHITE)
		sheet.draw_line(Vector2(0, 0), Vector2(SCREEN.size.x, 0), LINE, 2)
		Palette.draw_round_rect(sheet, Rect2(SCREEN.size.x * 0.5 - 24, 8, 48, 5), 3, LINE)
		sheet.draw_string(Palette.font_ui_black, Vector2(0, 36), "YOUR COUNTER-OFFER", HORIZONTAL_ALIGNMENT_CENTER, SCREEN.size.x, 16, GREY)
		sheet.draw_string(Palette.font_ui_semibold, Vector2(0, 121), "they offered %s · you listed %s" % [Palette.money_str(int(t.amount)), Palette.money_str(int(l.price))], HORIZONTAL_ALIGNMENT_CENTER, SCREEN.size.x, ScreenFit.text_size(Palette.font_ui_semibold, "they offered %s · you listed %s" % [Palette.money_str(int(t.amount)), Palette.money_str(int(l.price))], SCREEN.size.x, 16), GREY))
	amt_l.text = Palette.money_str(counter_amt)
	amt_l.add_theme_font_override("font", Palette.font_ui_black)
	amt_l.add_theme_font_size_override("font_size", 36)
	amt_l.add_theme_color_override("font_color", CORAL)
	amt_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	amt_l.position = Vector2(90, 44)
	amt_l.size = Vector2(180, 50)
	sheet.add_child(amt_l)
	var mi := _app_button("−", DEEP, 64, 64)
	mi.position = Vector2(20, 40)
	mi.pressed.connect(func():
		counter_amt = mini(int(l.price), maxi(int(t.amount) + 1, counter_amt - BL.step_for(counter_amt)))
		amt_l.text = Palette.money_str(counter_amt))
	var pl := _app_button("+", DEEP, 64, 64)
	pl.position = Vector2(SCREEN.size.x - 84, 40)
	pl.pressed.connect(func():
		counter_amt = mini(int(l.price), counter_amt + BL.step_for(counter_amt))
		amt_l.text = Palette.money_str(counter_amt))
	var send := _app_button("Send counter", CORAL, 220)
	send.position = Vector2(SCREEN.size.x * 0.5 - 110, 132)
	send.pressed.connect(func():
		SW.counter(l, t, counter_amt)
		show_page("chat"))
	sheet.add_child(mi)
	sheet.add_child(pl)
	sheet.add_child(send)
	_content.add_child(sheet)
	sheet.position.y += 220
	create_tween().tween_property(sheet, "position:y", _content.size.y - 210, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

# --- list: pick a piece --------------------------------------------------------------------------
func _page_list() -> void:
	var v := _scroll_box()
	var ok: Array = []
	var blocked := 0
	for it in GameState.inventory:
		if SW.can_list(it) == "":
			ok.append(it)
		else:
			blocked += 1
	if ok.is_empty():
		_empty_note(v, "Nothing to list", "Everything you own is on a shelf, on the bench or already listed. Take something down in the booth first.")
		return
	_section(v, "CHOOSE A PIECE · %d available" % ok.size())
	if blocked > 0:
		_section(v, "%d on shelves/bench" % blocked)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	var mc := MarginContainer.new()
	mc.add_theme_constant_override("margin_left", 10)
	mc.add_child(grid)
	v.add_child(mc)
	for it in ok:
		var b := Button.new()
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(108, 142)
		for st in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		var ph := _photo(str(it.id), it, 104)
		ph.position = Vector2(2, 2)
		b.add_child(ph)
		var nm := str(ItemDB.get_def(str(it.id)).get("name", ""))
		var est := SW.suggested(it)
		var lab := Control.new()
		lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lab.size = Vector2(108, 142)
		lab.draw.connect(func():
			lab.draw_string(Palette.font_ui_bold, Vector2(2, 120), _fit(nm, 16, 104), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, TXT)
			lab.draw_string(Palette.font_ui_black, Vector2(2, 137), "≈ " + Palette.money_str(est), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, CORAL))
		b.add_child(lab)
		var uid := str(it.uid)
		b.pressed.connect(func(): _open_compose(uid))
		grid.add_child(b)

func _open_compose(uid: String) -> void:
	compose_uid = uid
	var it: Dictionary = GameState.get_item(uid)
	compose_price = int(it.get("ask_price", 0)) if int(it.get("ask_price", 0)) > 0 else SW.suggested(it)
	show_page("compose")

func _page_compose() -> void:
	var it: Dictionary = GameState.get_item(compose_uid)
	if it.is_empty():
		show_page("list")
		return
	var v := _scroll_box()
	var top := Control.new()
	top.custom_minimum_size = Vector2(SCREEN.size.x, 212)
	var ph := _photo(str(it.id), it, 196)
	ph.position = Vector2((SCREEN.size.x - 196) * 0.5, 8)
	top.add_child(ph)
	var back := _back_button(Vector2(14, 14), Rect2(0, 0, 84, 80))
	back.pressed.connect(func(): show_page("list"))
	top.add_child(back)
	var cam := Control.new()
	cam.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cam.position = Vector2((SCREEN.size.x + 196) * 0.5 - 40, 170)
	cam.draw.connect(func():
		cam.draw_circle(Vector2(16, 16), 16, Color(DEEP, 0.85))
		cam.draw_rect(Rect2(7, 10, 18, 13), CREAM)
		cam.draw_circle(Vector2(16, 16.5), 4, DEEP))
	top.add_child(cam)
	v.add_child(top)
	var nm := ItemDB.display_name(it)
	var info := Control.new()
	info.custom_minimum_size = Vector2(SCREEN.size.x, 58)
	info.draw.connect(func():
		info.draw_string(Palette.font_ui_black, Vector2(16, 22), _fit(nm, 17, SCREEN.size.x - 32), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, TXT)
		info.draw_string(Palette.font_ui_semibold, Vector2(16, 44), "%s · %s · %s" % [ItemDB.condition_label(it), ItemDB.dirt_label(it), str(ItemDB.get_def(str(it.id)).get("era", ""))], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, GREY))
	v.add_child(info)
	# price stepper
	var prow := HBoxContainer.new()
	prow.alignment = BoxContainer.ALIGNMENT_CENTER
	prow.add_theme_constant_override("separation", 10)
	prow.custom_minimum_size = Vector2(SCREEN.size.x, 70)
	var price_l := Label.new()
	var fee_c := Control.new()
	var upd := func():
		price_l.text = Palette.money_str(compose_price)
		fee_c.queue_redraw()
	var mi := _app_button("−", DEEP, 64, 60)
	mi.pressed.connect(func():
		compose_price = maxi(1, compose_price - BL.step_for(compose_price))
		upd.call())
	var pl := _app_button("+", DEEP, 64, 60)
	pl.pressed.connect(func():
		compose_price += BL.step_for(compose_price)
		upd.call())
	price_l.add_theme_font_override("font", Palette.font_ui_black)
	price_l.add_theme_font_size_override("font_size", 34)
	price_l.add_theme_color_override("font_color", CORAL)
	price_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	price_l.custom_minimum_size = Vector2(150, 50)
	prow.add_child(mi)
	prow.add_child(price_l)
	prow.add_child(pl)
	v.add_child(prow)
	var sug := SW.suggested(it)
	fee_c.custom_minimum_size = Vector2(SCREEN.size.x, 64)
	fee_c.draw.connect(func():
		var fee := SW.fee_for(compose_price)
		fee_c.draw_string(Palette.font_ui_semibold, Vector2(0, 18), "Suggested %s · you'd net %s" % [Palette.money_str(sug), Palette.money_str(compose_price - fee)], HORIZONTAL_ALIGNMENT_CENTER, SCREEN.size.x, ScreenFit.text_size(Palette.font_ui_semibold, "Suggested %s · you'd net %s" % [Palette.money_str(sug), Palette.money_str(compose_price - fee)], SCREEN.size.x, 16), GREY)
		fee_c.draw_string(Palette.font_ui_bold, Vector2(0, 42), "Listing fee %d%% · %s, paid now" % [int(round(SW.fee_rate() * 100)), Palette.money_str(fee)], HORIZONTAL_ALIGNMENT_CENTER, SCREEN.size.x, ScreenFit.text_size(Palette.font_ui_bold, "Listing fee %d%% · %s, paid now" % [int(round(SW.fee_rate() * 100)), Palette.money_str(fee)], SCREEN.size.x, 16), TXT))
	v.add_child(fee_c)
	var post := _app_button("Post listing", CORAL, 260, 60)
	var cc := CenterContainer.new()
	cc.custom_minimum_size = Vector2(SCREEN.size.x, 70)
	cc.add_child(post)
	v.add_child(cc)
	post.pressed.connect(func():
		var l: Dictionary = SW.list_item(it, compose_price)
		if l.is_empty():
			BL.note("Not enough cash for the listing fee.", "bad")
			return
		PSfx.play("chime")
		compose_uid = ""
		cur_listing = l
		show_page("listing"))
	upd.call()

func _fit(t: String, fs: int, w: float) -> String:
	var f: Font = Palette.font_ui_bold
	if f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= w:
		return t
	while t.length() > 1 and f.get_string_size(t + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
		t = t.substr(0, t.length() - 1)
	return t + "…"
