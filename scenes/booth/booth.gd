extends Control
## The Booth (P7; the realistic booth, 2026-12-22): every piece stands where you put it at its real size
## (layout.gd, booth_stage.gd). Step back to see the whole booth, lean in to a table, shelf or wall; stock it from the
## stockroom drawer, dress it from the Dress panel. Also: price tags, booth appeal, open for a shift of customers who
## browse and haggle (VN conversations), regulars' requests, Swapline selling, end-of-shift report.
##
## Router params (all optional): {"swapline": true} opens the phone, {"requests": true} the board,
##   {"open": true} starts a shift straight away.
## rw2: "Leave Dot in charge" (dot_toggle.gd, under the appeal card) lets Dot sell at the tag while
##   you're away (dot_minder.gd); her "While you were out" ledger (dot_ledger.gd) shows on arrival.
##   GameState.tending_booth is true while you run a shift, so she never minds those minutes.
## Public helpers used by tests/shots: place(uid, where := {}), select_stock(uid), open_price(uid), open_panel("stock"
##   | "find" | "dress" | ""), open_swapline(), open_requests(), start_shift(visitors := []), close_early().

const BL := preload("res://scenes/booth/booth_logic.gd")
const SW := preload("res://scenes/booth/swapline_market.gd")
const LY := preload("res://scenes/booth/layout.gd")
const Stage := preload("res://scenes/booth/booth_stage.gd")
const FindPanel := preload("res://scenes/booth/find_panel.gd")
const DressPanel := preload("res://scenes/booth/dress_panel.gd")
const SoldSheet := preload("res://scenes/booth/sold_sheet.gd")
const StockDrawer := preload("res://scenes/booth/stock_drawer.gd")
const AppealCard := preload("res://scenes/booth/appeal_card.gd")
const PriceSheet := preload("res://scenes/booth/price_sheet.gd")
const GF := preload("res://autoload/gifts.gd")
const SetAside := preload("res://scenes/hub/set_aside.gd")
const HaggleView := preload("res://scenes/booth/haggle_view.gd")
const RequestsBoard := preload("res://scenes/booth/requests_board.gd")
const SwaplinePhone := preload("res://scenes/booth/swapline_phone.gd")
const ShiftReport := preload("res://scenes/booth/shift_report.gd")
const DecoNews := preload("res://scenes/booth/deco_news.gd")
const BE := preload("res://scenes/booth/beauty.gd")
const LooksCard := preload("res://scenes/booth/looks_card.gd")
const LooksSheet := preload("res://scenes/booth/looks_sheet.gd")
const AppealTips := preload("res://scenes/booth/appeal_tips.gd")
const PinCard := preload("res://scenes/booth/pin_card.gd")
const DM := preload("res://scenes/booth/dot_minder.gd")
const ST := preload("res://scenes/booth/stacks.gd")
const StackArt := preload("res://scenes/booth/stack_art.gd")
const StackSheet := preload("res://scenes/booth/stack_sheet.gd")
const SA := preload("res://scenes/booth/stock_age.gd")
const DotLedger := preload("res://scenes/booth/dot_ledger.gd")
const DotToggle := preload("res://scenes/booth/dot_toggle.gd")
const NeighbourSign := preload("res://scenes/booth/neighbour_sign.gd")
const MS := preload("res://autoload/mall_standing.gd")
const RG := preload("res://autoload/regulars.gd")

const PANEL_W := 264.0
const DRAWER_W := 300.0
const DRAWER_WIDE := 414.0   # three cards across, where the screen has room
const COL_W := 196.0
const DRAG_START := 14.0

var mode := "curate"            # curate | shift
var panel := ""                 # curate: "" | "stock" (putting stock out) | "find" | "dress"
var stage: Stage
var fx_layer: Control
var items: Dictionary:          # slot -> booth_piece
	get:
		return stage.items if stage else {}
var drawer: StockDrawer
var appeal_card: AppealCard
var looks_card: LooksCard       # the hearts, under it
var top_bar: TopBar
var column: Control             # the buttons down the right while you just look
var nav: Control                # leaned in: the arrows, Stock and Step back
var find_panel: FindPanel
var dress_panel: DressPanel
var hint: Control               # a paper slip under the top bar: what you're looking at, or what to tap
var btn_stock: BrassButton
var btn_find: BrassButton
var btn_dress: BrassButton
var btn_sold: BrassButton
var btn_prev: BrassButton
var btn_next: BrassButton
var btn_back: BrassButton
var btn_lean_stock: BrassButton
var shift_bar: Control
var btn_requests: BrassButton
var btn_swapline: BrassButton
var btn_open: BrassButton
var dot_toggle: Button          # "Leave Dot in charge" (rw2)
var neighbour_sign: Control     # rw10 round 2: the booth next door (neighbour_sign.gd)
var rng := RandomNumberGenerator.new()
var selected_uid := ""
var report: Dictionary = {}
var _close_req := false
var _shift_progress: Control
var _shift_end := 0
var _shift_start := 0
var _booked := true
## GameState.foot_traffic as it was when the shift opened.
var _traffic_before := {}
var _asking_open := false   # today's crowd booked for the current shift (rw1)
var _takings_l: Label
var _visitors_l: Label
var _cust: VNPortrait
var _cust_card: Control
# drag state
var _press := false
var _press_pos := Vector2.ZERO
var _press_uid := ""
var _press_from := ""          # "drawer" | "stage"
var _press_slot := -1
var _press_fix := ""
var _dragging := false
var _drag_fix := false
var _ghost: TextureRect
var _scrolling := false
var _last_y := 0.0
var _undo: Array = []          # layout.gd snapshots, newest last
var btn_remove: BrassButton    # leaned in on one of the mall's pieces: send it back
var btn_undo: BrassButton      # right after that, till anything else changes: bring it back
var _undo_offer := false
var _drop := {}                # where the piece being dragged would land
var _phone = null
var _listed_n := -1
## Test/shot hook: cid -> uid a visiting customer will pick up (if it's still on show).
var forced_picks := {}

func _ready() -> void:
	rng.seed = GameState.day * 1009 + GameState.minute
	BL.register_cast()
	BL.ensure_booth()
	_build()
	Toast.set_right_inset(316.0)   # clear of the buttons and panels down the right side
	_refresh_all(true)
	var gone := BL.expire_requests()
	SW.catch_up()
	GameState.time_changed.connect(_on_time)
	GameState.inventory_changed.connect(_on_inventory)
	_update_badges()
	await get_tree().process_frame
	await _moving_in()
	if not is_inside_tree():
		return
	await _something_new()
	if not is_inside_tree():
		return
	for e in gone:
		BL.note("%s's request ran out — maybe next time." % BL.cname(e.cid), "bad", "clock")
	# rw2: what Dot sold since you last looked: a toast (tap it for her ledger), or her card if someone
	# walked out over a tag (its "Lower to $X" buttons fix the tag right here)
	if await _dot_intro():
		if not is_inside_tree():
			return
	elif DM.has_news():
		await DotLedger.arrive("booth")
		if not is_inside_tree():
			return
		_refresh_all()
	var n := SW.unread_count()
	if n > 0:
		BL.note("Swapline: %d new message%s" % [n, "" if n == 1 else "s"], "info", "speech")
	var p: Dictionary = Router.params if Router.current_key == "booth" else {}
	if p.get("swapline", false):
		open_swapline()
	elif p.get("requests", false):
		open_requests()
	elif p.get("open", false):
		open_up()

# =============================================================================================
# build
# =============================================================================================
func _build() -> void:
	stage = Stage.new()
	stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	stage.view_changed.connect(_on_view_changed)
	add_child(stage)
	fx_layer = Control.new()
	fx_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	fx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fx_layer)
	hint = Control.new()
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.size = Vector2(620, 48)
	hint.draw.connect(_draw_hint)
	add_child(hint)
	# left: how the booth appeals, at a glance (tap: the full card and tips)
	appeal_card = AppealCard.new()
	appeal_card.compact = true
	appeal_card.size = Vector2(148, 142)
	appeal_card.position = Vector2(6, 98)
	appeal_card.tapped.connect(_show_appeal_tips)
	add_child(appeal_card)
	looks_card = LooksCard.new()
	looks_card.size = Vector2(148, 92)
	looks_card.position = Vector2(6, 250)
	looks_card.tapped.connect(_show_looks)
	add_child(looks_card)
	# right: what you can do here
	column = VBoxContainer.new()
	column.size = Vector2(COL_W, 0)
	column.add_theme_constant_override("separation", 8)
	add_child(column)
	btn_open = BrassButton.make("Open up", "money", COL_W, 78)
	btn_open.icon_name = "play"
	btn_open.font_size = 25
	btn_open.pressed.connect(func(): open_up())
	btn_stock = BrassButton.make("Stock", "teal", COL_W, 66)
	btn_stock.icon_name = "bag"
	btn_stock.pressed.connect(func(): open_panel("stock"))
	btn_find = BrassButton.make("Find a piece", "wood", COL_W, 64)
	btn_find.icon_name = "search"
	btn_find.font_size = 19
	btn_find.pressed.connect(func(): open_panel("find"))
	btn_dress = BrassButton.make("Dress it up", "plum", COL_W, 64)
	btn_dress.icon_name = "home"
	btn_dress.font_size = 19
	btn_dress.pressed.connect(func(): open_panel("dress"))
	btn_requests = BrassButton.make("Requests", "wood", COL_W, 64)
	btn_requests.icon_name = "note"
	btn_requests.font_size = 20
	btn_requests.pressed.connect(open_requests)
	btn_swapline = BrassButton.make("Swapline", "rose", COL_W, 64)
	btn_swapline.icon_name = "tag"
	btn_swapline.font_size = 20
	btn_swapline.pressed.connect(func(): open_swapline())
	for b in [btn_open, btn_stock, btn_find, btn_dress, btn_requests, btn_swapline]:
		column.add_child(b)
	# rw2: leave Dot in charge while you're out (sells at the tag only, takes a cut)
	dot_toggle = DotToggle.new()
	dot_toggle.toggled_dot.connect(_on_dot_toggled)
	column.add_child(dot_toggle)
	btn_sold = BrassButton.make("Sold", "money", 210, 66)
	btn_sold.icon_name = "coin"
	btn_sold.font_size = 20
	btn_sold.pressed.connect(open_sold)
	add_child(btn_sold)
	# leaned in: on to the next table, or back
	nav = Control.new()
	nav.set_anchors_preset(Control.PRESET_FULL_RECT)
	nav.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nav.visible = false
	add_child(nav)
	btn_prev = _nav_btn("◂", "paper", 84, func(): stage.next_view(-1))
	btn_next = _nav_btn("▸", "paper", 84, func(): stage.next_view(1))
	btn_back = _nav_btn("Step back", "teal", 186, func(): _step_back())
	btn_lean_stock = _nav_btn("Stock", "wood", 150, func(): open_panel("stock"))
	btn_remove = _nav_btn("Remove table", "rose", 276, func(): remove_mall(_leaned_mall()))
	btn_remove.icon_name = "stow"
	btn_undo = BrassButton.make("Undo", "paper", 170, 66)
	btn_undo.icon_name = "back"
	btn_undo.font_size = 20
	btn_undo.visible = false
	btn_undo.pressed.connect(undo)
	add_child(btn_undo)
	# right-hand panels
	drawer = StockDrawer.new()
	drawer.size = Vector2(DRAWER_W, 616)
	drawer.visible = false
	add_child(drawer)
	drawer.fill_pressed.connect(fill_shelves)
	drawer.rotate_pressed.connect(rotate_stale)
	drawer.refill_pressed.connect(fill_shelves)
	drawer.fill_pressed_filter_changed.connect(_refresh_fill)
	drawer.undo_pressed.connect(undo)
	drawer.done_pressed.connect(func(): open_panel(""))
	drawer.arrange_pressed.connect(rearrange)
	drawer.turn_pressed.connect(func(): turn(selected_uid))
	drawer.tag_pressed.connect(func(): open_price(selected_uid))
	drawer.only_pressed.connect(func(): toggle_display_only(selected_uid))
	drawer.away_pressed.connect(func(): take_down(selected_uid, true))
	find_panel = FindPanel.new()
	find_panel.size = Vector2(PANEL_W, 616)
	find_panel.visible = false
	find_panel.picked.connect(show_piece)
	find_panel.done.connect(func(): open_panel(""))
	add_child(find_panel)
	dress_panel = DressPanel.new()
	dress_panel.size = Vector2(PANEL_W + 40, 616)
	dress_panel.visible = false
	dress_panel.changed.connect(_on_dressed)
	dress_panel.more_space.connect(_offer_expand)
	dress_panel.remove.connect(remove_mall)
	dress_panel.done.connect(func(): open_panel(""))
	add_child(dress_panel)
	_build_shift_bar()
	# rw10 round 2: the booth next door (top-right): FOR LEASE, then the first new dealer, as the Mall
	# Standing rises (tap: what it's about)
	neighbour_sign = NeighbourSign.new()
	add_child(neighbour_sign)
	top_bar = TopBar.new()
	top_bar.title = ""
	top_bar.show_back = true
	top_bar.back_pressed.connect(_on_back)
	add_child(top_bar)
	_ghost = TextureRect.new()
	_ghost.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_ghost.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_ghost.size = Vector2(120, 120)
	_ghost.pivot_offset = Vector2(60, 60)
	_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ghost.visible = false
	add_child(_ghost)
	resized.connect(func(): _layout(true))

func _nav_btn(txt: String, variant: String, w: float, what: Callable) -> BrassButton:
	var b := BrassButton.make(txt, variant, w, 74)
	b.font_size = 34 if w < 100.0 else 22
	b.size = Vector2(w, 74)
	b.pressed.connect(what)
	nav.add_child(b)
	return b

## Friends don't ask for a chat while the booth's open and customers are at the counter (friend_chat.gd).
func chat_quiet() -> bool:
	return mode == "shift"

## (scenes/hub/friend_chat.gd) Their "Chat with" tag makes room for the line on what to tap; the cameo stays.
func chat_tag_folded() -> bool:
	return hint.visible

func refit() -> void:
	_layout(true)

## Puts everything where it goes for this screen: phones run from 16:9 to 20:9.
func _layout(instant := false) -> void:
	var vp := get_viewport_rect().size
	var looking := mode == "curate" and panel == ""
	var leaned := stage.view >= 0
	# the booth itself runs edge to edge; what you tap and read stays clear of a camera cutout
	var cut := ScreenFit.safe_sides()
	var rx := vp.x - cut.y
	column.position = Vector2(rx - COL_W - 8.0, 96)
	column.visible = looking and not leaned
	appeal_card.visible = looking and not leaned
	looks_card.visible = appeal_card.visible
	appeal_card.position.x = 6.0 + cut.x
	looks_card.position.x = 6.0 + cut.x
	# next door: beside the top bar, or a small card under the hearts when there's no room there
	var roomy := rx - cut.x >= 1360.0
	neighbour_sign.fit(not roomy)
	neighbour_sign.position = Vector2(rx - neighbour_sign.size.x - 6.0, 4) if roomy else Vector2(6.0 + cut.x, 352)
	neighbour_sign.visible = roomy or appeal_card.visible
	btn_sold.position = Vector2(10.0 + cut.x, vp.y - 78.0)
	nav.visible = mode == "curate" and leaned
	btn_lean_stock.visible = panel == ""
	btn_prev.visible = stage.views.size() > 1
	btn_next.visible = btn_prev.visible
	btn_prev.position = Vector2(10.0 + cut.x, vp.y - 82.0)
	btn_next.position = Vector2(102.0 + cut.x, vp.y - 82.0)
	var lent := _leaned_mall()
	btn_remove.visible = lent != ""
	if lent != "":
		btn_remove.text = "Remove %s" % LY.mall_noun(lent)
	btn_remove.position = Vector2(btn_next.position.x + 98.0 if panel == "" else 396.0 + cut.x, vp.y - 82.0)
	if panel == "":
		btn_back.position = Vector2(rx - 196.0, vp.y - 82.0)
		btn_lean_stock.position = Vector2(rx - 356.0, vp.y - 82.0)
	else:
		btn_back.position = Vector2(200.0 + cut.x, vp.y - 82.0)
	var dw := DRAWER_WIDE if vp.x >= 1500.0 else DRAWER_W
	drawer.fit_to(Vector2(dw, vp.y - 104.0))
	drawer.position = Vector2(rx - dw - 6.0, 98)
	drawer.visible = mode == "curate" and panel == "stock"
	find_panel.position = Vector2(rx - PANEL_W - 6.0, 98)
	find_panel.size.y = vp.y - 104.0
	find_panel.visible = mode == "curate" and panel == "find"
	dress_panel.position = Vector2(rx - PANEL_W - 46.0, 98)
	dress_panel.size.y = vp.y - 104.0
	dress_panel.visible = mode == "curate" and panel == "dress"
	shift_bar.position = Vector2(clampf((rx + cut.x - 360.0 - 794.0) * 0.5, 8.0 + cut.x, 400.0 + cut.x), vp.y - 86.0)
	var bottom := vp.y - (92.0 if leaned or mode == "shift" else 6.0)
	var left := (112.0 if looking and not leaned else 8.0) + cut.x
	var right := rx - 8.0
	if mode == "shift":
		right = rx - 350.0
	elif panel == "dress":
		right = dress_panel.position.x - 8.0
	elif panel != "":
		right = (drawer if panel == "stock" else find_panel).position.x - 10.0
	elif not leaned:
		right = column.position.x - 8.0
	stage.frame = Rect2(left, 90, right - left, bottom - 90.0)
	stage.aim(instant)
	btn_undo.visible = _undo_offer and mode == "curate" and not leaned and panel != "stock"
	btn_undo.position = Vector2(stage.frame.get_center().x - 85.0, vp.y - 76.0)
	_refresh_hint()
	_refresh_sold()

func _on_view_changed() -> void:
	if panel == "stock" and selected_uid != "":
		_light_up(selected_uid)
	_layout()

func _step_back() -> void:
	stage.highlight = -1
	stage.step_back()

## Opens one of the right-hand panels ("" closes them).
func open_panel(which: String) -> void:
	if mode != "curate":
		return
	if dress_panel.put_back():
		_on_dressed()
	panel = which
	_undo_offer = false
	set_selected("")
	stage.highlight = -1
	stage.highlight_fix = ""
	match which:
		"stock":
			_undo.clear()
			drawer.can_undo = false
			drawer.refresh()
			_refresh_fill()
		"find":
			find_panel.refresh()
		"dress":
			dress_panel.refresh()
			if stage.view >= 0:
				stage.step_back()
	PSfx.play("page", 1.0, -6.0)
	_layout()

# ---- the slip under the top bar
var _hint_text := ""

func _refresh_hint() -> void:
	var t := ""
	if mode == "curate":
		if panel == "stock" and selected_uid != "":
			var it: Dictionary = GameState.get_item(selected_uid)
			if BL.slot_of(selected_uid) >= 0:
				t = "Tap a green place to move it, or drag it"
			elif not stage.swaps.is_empty():
				t = "Tap a green place, or a mall table to swap it" if not stage.zones.is_empty() else "Tap one of the mall's pieces to swap it for yours"
			elif stage.zones.is_empty():
				t = "No room for %s here" % _the(it) if stage.view >= 0 else "No room for %s. Put something away first" % _the(it)
			else:
				t = "Tap any green place for %s, then slide it along" % _the(it)
		elif panel == "stock":
			t = "Tap a piece in the stockroom, or one on show to move it"
		elif panel == "dress" and dress_panel.tab == "things":
			t = "Drag it to move it" if dress_panel.selected != "" else "Tap one of the mall's pieces to change or remove it"
		elif stage.view >= 0:
			t = view_words(stage.view)
	_hint_text = t
	hint.visible = t != ""
	hint.queue_redraw()
	hint.position = Vector2(stage.frame.get_center().x - 310.0, 94)

func _the(it: Dictionary) -> String:
	return str(BL.item_words(str(it.get("id", ""))).get("the_item", "it"))

## "Mall table · 8 pieces · Hollis Bluebird 3 of 6"
func view_words(i: int) -> String:
	var v: Dictionary = stage.views[i]
	var who := str(v.who)
	var name := "On the wall"
	if who.begins_with("f"):
		var f: Dictionary = LY.data().fix.get(who, {"kind": ""})   # (undo may just have taken it away)
		name = "The mall's table" if bool(f.get("fill", false)) else str(LY.KINDS.get(str(f.kind), {}).get("name", "Stand"))
	elif who.begins_with("s"):
		name = str(ItemDB.get_def(str(LY.pos_of(int(who.substr(1))).get("hold", ""))).get("name", ""))
	var n := 0
	var sets := {}
	for s in items:
		if stage.view_of_slot(s) != i:
			continue
		n += 1
		for u in items[s].uids:
			var id := str(GameState.get_item(str(u)).get("id", ""))
			var sid := str(ItemDB.get_def(id).get("set_id", ""))
			if sid != "" and sid != "null":
				if not sets.has(sid):
					sets[sid] = {}
				sets[sid][id] = true
	var out := "%s  ·  %s" % [name, "nothing on it yet" if n == 0 else ("1 piece" if n == 1 else "%d pieces" % n)]
	var best := ""
	for sid in sets:
		if (sets[sid] as Dictionary).size() >= 2 and (best == "" or sets[sid].size() > sets[best].size()):
			best = sid
	if best != "":
		var sd: Dictionary = ItemDB.get_set(best)
		out += "  ·  %s %d of %d" % [str(sd.get("name", "")), (sets[best] as Dictionary).size(), (sd.get("pieces", []) as Array).size()]
	return out

func _draw_hint() -> void:
	if _hint_text == "":
		return
	var f: Font = Palette.font_hand
	var w := minf(stage.frame.size.x - 20.0, f.get_string_size(_hint_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x + 40.0)
	# clear of the friend's cameo at the top left, and of its "Chat with" tag where there's room for both
	var cut := ScreenFit.safe_sides().x
	var left := maxf(296.0 + cut, minf(428.0 + cut, stage.frame.end.x - w - 8.0)) - hint.position.x
	var r := Rect2(maxf((hint.size.x - w) * 0.5, left), 0, w, 42)
	Palette.draw_paper(hint, r, 12, Palette.PAPER_LIGHT, {"amp": 1.5})
	hint.draw_string(f, r.position + Vector2(0, 30), _hint_text, HORIZONTAL_ALIGNMENT_CENTER, w, 25, Palette.INK)

func _refresh_sold() -> void:
	var l: Array = LY.data().sold
	var tot := 0
	var n := 0
	for t in l:
		tot += int(t.price)
		n += int(t.get("n", 1))
	btn_sold.text = "%d sold: %s" % [n, Palette.money_str(tot)]
	btn_sold.visible = mode == "curate" and panel == "" and stage.view < 0 and n > 0

## What's sold since you last looked: the list, and the gaps' tickets put away.
func open_sold() -> void:
	var m := SoldSheet.new()
	PModal.root_add(m)
	var res = await m.closed
	if not is_inside_tree():
		return
	if res == "clear" or res == "stock":
		_put_away_tickets()
	if res == "stock":
		open_panel("stock")

## Puts away one Sold ticket, or all of them, for good: Undo brings back places, not tickets you've put away.
func _put_away_tickets(one := {}) -> void:
	for l in [LY.data()] + _undo.map(func(s): return s.layout):
		l["sold"] = [] if one.is_empty() else (l.sold as Array).filter(func(t): return ["id", "day", "x", "y"].any(func(k): return t.get(k) != one.get(k)))
	_refresh_sold()
	stage.redraw_tags()

## Decorations that came to you since you were last here, and what people have started saying (deco_news.gd).
func _something_new() -> void:
	BL.DC.check()
	var said: Array = BL.KF.data().news
	if (BL.DC.data().news as Array).is_empty() and said.is_empty() or VN.active:
		return
	var m := DecoNews.new()
	m.said = said.duplicate()
	m.keys = (BL.DC.data().news as Array).duplicate()
	said.clear()
	(BL.DC.data().news as Array).clear()
	PModal.root_add(m)
	if await m.closed == "dress" and is_inside_tree():
		open_panel("dress")

## The first look at the realistic booth on an older save: Dot says what's happened, and what went to the back.
func _moving_in() -> void:
	var spill: Array = LY.data().get("spill", [])
	if spill.is_empty():
		return
	LY.data().erase("spill")
	var names: Array = []
	for u in spill:
		var it: Dictionary = GameState.get_item(str(u))
		if not it.is_empty():
			names.append(ItemDB.display_name(it))
	if names.is_empty() or VN.active:
		return
	var shown := ", ".join(names.slice(0, 6)) + ("" if names.size() <= 6 else " and %d more" % (names.size() - 6))
	await ConfirmDialog.ask("Everything at its real size", "Your booth now holds what a real one would. %d piece%s didn't fit and went to the stockroom, tags and all: %s." % [names.size(), "" if names.size() == 1 else "s", shown], "Got it", "")

func _build_shift_bar() -> void:
	shift_bar = Control.new()
	shift_bar.size = Vector2(794, 78)
	shift_bar.visible = false
	shift_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shift_bar)
	var card := Control.new()
	card.size = Vector2(560, 74)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.draw.connect(func():
		Palette.draw_paper(card, Rect2(Vector2.ZERO, card.size), 31, Palette.PAPER, {"amp": 2.0})
		# OPEN sign
		Palette.draw_round_rect(card, Rect2(14, 14, 92, 46), 8, Palette.MONEY.darkened(0.1), Palette.INK, 2.5)
		card.draw_string(Palette.font_title_black, Vector2(14, 47), "OPEN", HORIZONTAL_ALIGNMENT_CENTER, 92, 24, Palette.PAPER_LIGHT))
	shift_bar.add_child(card)
	_shift_progress = Control.new()
	_shift_progress.position = Vector2(122, 12)
	_shift_progress.size = Vector2(250, 50)
	_shift_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shift_progress.draw.connect(_draw_shift_progress)
	card.add_child(_shift_progress)
	_takings_l = Palette.label("$0", Palette.font_title_black, 30, Palette.ink(Palette.MONEY))
	_takings_l.position = Vector2(388, 6)
	card.add_child(_takings_l)
	_visitors_l = Palette.label("", Palette.font_ui_semibold, 16, Palette.INK_SOFT)
	_visitors_l.position = Vector2(390, 44)
	card.add_child(_visitors_l)
	var close_b := BrassButton.make("Close early", "wood", 210, 70)
	close_b.icon_name = "close"
	close_b.position = Vector2(580, 2)
	close_b.pressed.connect(close_early)
	shift_bar.add_child(close_b)

func _draw_shift_progress() -> void:
	var c := _shift_progress
	var span := float(maxi(1, _shift_end - _shift_start))
	var f := clampf(float(GameState.minute - _shift_start) / span, 0.0, 1.0)
	c.draw_string(Palette.font_ui_black, Vector2(0, 14), "UNTIL %s" % Palette.time_str(_shift_end), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.INK_SOFT)
	var r := Rect2(0, 24, c.size.x, 14)
	Palette.draw_round_rect(c, r, 7, Color(Palette.INK, 0.12), Color(Palette.INK, 0.5), 1.5)
	if f > 0.01:
		Palette.draw_round_rect(c, Rect2(r.position, Vector2(r.size.x * f, r.size.y)), 7, Palette.TEAL)
	c.draw_string(Palette.font_hand, Vector2(0, 58), Palette.time_str(GameState.minute), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Palette.INK)

# =============================================================================================
# refresh
# =============================================================================================
func _refresh_all(instant := false) -> void:
	# a piece written straight into GameState.booth finds its place; anything gone is forgotten
	BL.ensure_booth()
	# rw3: what's just gone up is a new arrival; what's come down starts resting
	DM.stamp_shelf(GameState.day)
	stage.rebuild()
	_undo_offer = false
	if panel == "stock":
		# rw3: the refill offer after resting stale stock stands while there are gaps it can fill
		var gaps := refill_count()
		if gaps == 0:
			_refill_offer = false
		drawer.refill_n = gaps
		drawer.refresh()
		_refresh_fill()
	if selected_uid != "" and GameState.get_item(selected_uid).is_empty():
		selected_uid = ""
	_light_up(selected_uid)
	appeal_card.refresh(instant)
	_refresh_looks(instant)
	_update_badges()
	_layout(instant)

func _refresh_fill() -> void:
	drawer.fill_btn.disabled = not _any_fillable()

func _may_fill(it: Dictionary, held: Dictionary) -> bool:
	var u := str(it.get("uid", ""))
	if BL.slot_of(u) >= 0 or BL.is_listed(u) or BL.on_bench(u) or held.has(u) or GameState.not_for_sale(it):
		return false
	# the one-tap fill never puts Rosalind's Larkspur pieces (or other story keepsakes) up for sale;
	# you can still put one out by hand if you really mean to
	if bool(it.get("story", false)) or str(it.get("id", "")).begins_with("larkspur_"):
		return false
	# rw3: a stale piece just taken down to rest stays down (it would go back up stale)
	return int(it.get("condition", 100)) >= StockDrawer.fill_min_condition() and not SA.is_stale(it)

## Is there anything "Put out new stock" would put out right now?
func _any_fillable() -> bool:
	var held := BL.reserved_for_requests()
	for it in GameState.inventory:
		if _may_fill(it, held) and (LY.room_for(it) or BL.stack_slot(it) >= 0):
			return true
	return false

## Puts out everything from the stockroom that fits, without moving anything that's out: {placed: [uids], held:
## pieces kept back for requests, stacked: how many went on a stack (the spares, once there's no room of their own),
## resting: stale pieces left to rest, fresh: how many go up as new arrivals}. Furniture first (it holds the
## rest), set pieces next so they land together, then new arrivals (rw3), then the most valuable.
func _fill() -> Dictionary:
	var held := BL.reserved_for_requests()
	var out := {"placed": [], "stacked": 0, "held": 0, "resting": 0, "fresh": 0}
	var cand: Array = []
	for it in GameState.inventory:
		var u := str(it.get("uid", ""))
		if BL.slot_of(u) < 0 and not BL.is_listed(u) and not BL.on_bench(u) and not GameState.not_for_sale(it):
			if held.has(u):
				out.held += 1
			elif SA.is_stale(it):
				out.resting += 1
		if _may_fill(it, held):
			var d := ItemDB.get_def(str(it.id))
			var key := float(ItemDB.market_value(it))
			key += 1e7 if LY.size_of(str(it.id)).has("surf") else 0.0
			key += 0.0 if ["", "null"].has(str(d.get("set_id", ""))) else 1e6
			key += 1e5 if SA.would_be_new(it) else 0.0
			cand.append([key, it])
	cand.sort_custom(func(a, b): return a[0] > b[0])
	var before := LY._used_surfaces()
	for c in cand:
		var it: Dictionary = c[1]
		var i := BL.best_free_slot(it)
		if i >= 0:
			GameState.booth[i] = str(it.uid)
		else:
			i = BL.stack_slot(it)
			if i < 0 or not ST.add(i, str(it.uid)):
				continue
			out.stacked += 1
		(out.placed as Array).append(str(it.uid))
		if SA.would_be_new(it):
			out.fresh += 1
	LY.settle()
	LY.spread(before)
	return out

## What _fill would put out right now, leaving everything as it was.
func _fill_plan() -> Dictionary:
	var snap := LY.snapshot()
	var plan := _fill()
	LY.restore(snap)
	return plan

## "Put out new stock": fill the gaps from the stockroom (see _fill). What's out stays where you put it.
func fill_shelves() -> void:
	if _blocked():
		return
	_refill_offer = false
	remember()
	var had: int = LY.data().fix.size()
	var plan := _fill()
	var gone: int = had - LY.data().fix.size()
	var n_held := int(plan.held)
	var n: int = (plan.placed as Array).size()
	if n == 0:
		_undo.pop_back()
		BL.note("Nothing in the stockroom fits the room that's left." + (" (Pieces kept for requests stay put.)" if n_held > 0 else "")
			+ (" (Stale pieces are resting.)" if int(plan.resting) > 0 else ""), "info")
		_refresh_all()
		return
	set_selected("")
	for u in plan.placed:
		BL.auto_tag(GameState.get_item(str(u)))
	_refresh_all()
	for u in plan.placed:
		var s := BL.slot_of(str(u))
		if items.has(s):
			items[s].pop()
	PSfx.play("chime", 1.0, -6)
	var fresh := int(plan.fresh)
	if fresh > 0 and fresh == n:
		BL.note("Put out %d new arrival%s." % [n, "" if n == 1 else "s"], "good", "sparkle")
	elif fresh > 0:
		BL.note("Put out %d pieces, %d new arrival%s." % [n, fresh, "" if fresh == 1 else "s"], "good", "sparkle")
	else:
		BL.note("Put out %d piece%s." % [n, "" if n == 1 else "s"], "good", "sparkle")
	if gone > 0:
		BL.note("The mall took back an empty table or shelf to make room." if gone == 1 else "The mall took back its empty tables and shelves to make room.", "info", "stow", 3.5)
	if n_held > 0:
		BL.note("Kept %d piece%s back for your regulars' requests." % [n_held, "" if n_held == 1 else "s"], "story", "note")

# ---- undo, and starting over
func remember() -> void:
	_undo_offer = false
	_undo.append(LY.snapshot())
	if _undo.size() > 25:
		_undo.pop_front()
	drawer.can_undo = not _undo.is_empty()

func undo() -> void:
	if _undo.is_empty() or _blocked():
		return
	LY.restore(_undo.pop_back())
	for i in GameState.booth.size():
		for u in ST.uids_at(i):
			if BL.left_sale(str(u)):
				ST.remove(str(u))
	set_selected("")
	PSfx.play("page")
	_refresh_all()
	if panel == "dress":
		dress_panel.refresh()
	drawer.can_undo = not _undo.is_empty()

## "Rearrange everything": every piece finds a new place. Undo puts it all back.
func rearrange() -> void:
	if _blocked():
		return
	remember()
	var lost := LY.rearrange()
	LY.data().erase("spill")
	set_selected("")
	_refresh_all()
	for k in items:
		items[k].pop()
	PSfx.play("chime", 1.0, -6)
	BL.note("Everything's been moved round. Undo puts it back." if lost.is_empty() else "Moved round. %d piece%s went back to the stockroom. Undo puts it all back." % [lost.size(), "" if lost.size() == 1 else "s"], "good", "sparkle", 3.5)

## rw3: after "Rest N stale", the drawer offers a one-tap refill of the gaps with stockroom pieces that
## go up as new arrivals (till it's taken, nothing fits, or you leave the booth).
var _refill_offer := false

## How many gaps a refill would fill right now (0 when there's no offer standing).
func refill_count() -> int:
	if not _refill_offer:
		return 0
	var plan := _fill_plan()
	return (plan.placed as Array).size() - int(plan.stacked)

## rw3: "Rest N stale": every piece that's sat a week or more comes down to the stockroom. Back up
## after SA.REST_DAYS days it counts as a new arrival again; Put out new stock leaves it be till then.
## Then the drawer offers to fill the gaps with fresh stock in one tap.
func rotate_stale(from_tips := false) -> void:
	if mode != "curate" or (_blocked() and not from_tips):
		return
	if panel != "stock":
		open_panel("stock")   # (where the offer to fill the gaps is)
	remember()
	var n := SA.rotate_stale()
	if n == 0:
		_undo.pop_back()
		return
	set_selected("")
	_refill_offer = true
	_refresh_all()
	PSfx.play("page")
	var gaps := refill_count()
	var what := "1 stale piece is" if n == 1 else "%d stale pieces are" % n
	if gaps > 0:
		BL.note("%s resting in the stockroom. Fill the gaps with new stock from the button over your stockroom." % what, "good", "sparkle", 4.5)
	else:
		BL.note("%s resting in the stockroom. Put back out in %d days, %s count as new arrivals." % [
			what, SA.REST_DAYS, "it'll" if n == 1 else "they'll"], "good", "sparkle", 4.0)

func _update_badges() -> void:
	# counts ride on little badges so the buttons never change width (the bar can't reflow)
	var nreq := BL.active_requests().size()
	_set_badge(btn_requests, str(nreq) if nreq > 0 else "", Palette.ROSE)
	var un := SW.unread_count()
	var nl := SW.active().size()
	_set_badge(btn_swapline, ("%d new" % un) if un > 0 else (str(nl) if nl > 0 else ""), Palette.DANGER if un > 0 else Palette.TEAL)
	dress_panel.queue_redraw()
	var left := GameState.minutes_left_today()
	btn_open.disabled = left < 30 or mode != "curate"
	btn_open.text = "Open up" if left >= 30 else "Closing"

func _set_badge(b: Control, txt: String, col: Color) -> void:
	var bd: Control = b.get_node_or_null("badge")
	if bd == null:
		bd = Control.new()
		bd.name = "badge"
		bd.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bd.draw.connect(func():
			var t := str(bd.get_meta("t", ""))
			if t == "":
				return
			var c: Color = bd.get_meta("c", Palette.ROSE)
			var w := maxf(28.0, Palette.font_ui_black.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 16.0)
			var r := Rect2(bd.size.x - w, 0, w, 28)
			bd.draw_rect(Rect2(r.position + Vector2(1, 3), r.size), Color(0, 0, 0, 0.0))
			Palette.draw_round_rect(bd, r.grow(1), 14, Color(0, 0, 0, 0.25))
			Palette.draw_round_rect(bd, r, 14, c, Palette.PAPER_LIGHT, 2)
			bd.draw_string(Palette.font_ui_black, Vector2(r.position.x, 20), t, HORIZONTAL_ALIGNMENT_CENTER, w, 16, Palette.PAPER_LIGHT))
		b.add_child(bd)
	bd.size = Vector2(b.custom_minimum_size.x + 10, 30)
	bd.position = Vector2(0, -12)
	bd.set_meta("t", txt)
	bd.set_meta("c", col)
	bd.queue_redraw()

func _on_inventory() -> void:
	if mode == "curate" and is_inside_tree() and panel == "stock":
		drawer.refresh()

func _on_time(_d: int, _m: int) -> void:
	var news := SW.catch_up()
	if news > 0 and is_inside_tree():
		if _phone == null:
			BL.note("Swapline: %d new message%s" % [news, "" if news == 1 else "s"], "info", "speech")
		else:
			_phone.refresh()
	if shift_bar:
		_shift_progress.queue_redraw()
	if is_inside_tree():
		_update_badges()
		if dot_toggle:
			dot_toggle.queue_redraw()

## rw2: the first time you're in the booth from day 2 on, Dot offers to mind it while you're out (the
## feature, in her words). Returns true if the scene played. Flag "dot_offer_seen".
func _dot_intro() -> bool:
	if GameState.flag("dot_offer_seen") or GameState.day < 2 or DM.is_on() or VN.active or GameState.minutes_left_today() <= 0:
		return false
	GameState.set_flag("dot_offer_seen", true)
	VN.begin()
	VN.show_char("dot", "smile", "center")
	await VN.say("dot", "You can't stand behind this counter every hour God sends, kiddo. You've got pieces to find.", "smile")
	VN.show_char("dot", "thinking", "center")
	await VN.say("dot", "I'm in the mall all day anyway. Leave me in charge when you're out and I'll keep the booth open.", "thinking")
	VN.show_char("dot", "neutral", "center")
	await VN.say("dot", "Tag price only. I don't haggle, so if they want a deal they can wait for you. And I'll leave today's new arrivals for you to show first.", "neutral")
	var ch: int = await VN.ask("Fifteen percent of whatever I sell. That's the deal.", ["Leave Dot in charge", "Not yet, thanks"], "dot")
	if ch == 0:
		DM.set_on(true)
		VN.show_char("dot", "laugh", "center")
		await VN.say("dot", "Good. Off you go, then. The switch is by the other buttons if you change your mind.", "laugh")
	else:
		await VN.say("dot", "Suit yourself. The switch is by the other buttons when you want me.", "neutral")
	await VN.finish()
	if is_inside_tree():
		dot_toggle.queue_redraw()
		_refresh_all()
	return true

func _on_dot_toggled(on: bool) -> void:
	if on:
		BL.note("Dot's in charge while you're out: tag price only, %d%% cut. Today's new arrivals wait for you; she won't sell story pieces or anything kept for a request." % int(round(DM.rate() * 100.0)), "good", "note", 4.5)
	else:
		BL.note("Dot's off the clock. The booth only sells while you're here.", "info", "clock", 3.0)

func _exit_tree() -> void:
	Toast.set_right_inset()
	# leaving mid-shift (app closed, scene changed): you're not behind the counter any more
	if mode == "shift":
		GameState.tending_booth = false

func _on_back() -> void:
	if mode == "shift":
		close_early()
		return
	if panel != "":
		open_panel("")
		return
	if stage.view >= 0:
		_step_back()
		return
	Router.goto("hub")

func _process(_d: float) -> void:
	if _phone != null:
		var nl := SW.active().size()
		if nl != _listed_n:
			_listed_n = nl
			if panel == "stock":
				drawer.refresh()
				_refresh_fill()
			_update_badges()

# =============================================================================================
# input: taps, and drags from the stockroom or about the booth
# =============================================================================================
func _blocked() -> bool:
	if mode != "curate" or VN.active or _phone != null:
		return true
	return not get_tree().get_nodes_in_group("patina_modal").is_empty()

func _input(e: InputEvent) -> void:
	if _blocked():
		_press = false
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		# rw17: a tap on the friend's slip (its button, the cameo) isn't a tap on the shelf under it
		var fc = GameState.friend_chat()
		if e.pressed and fc and fc.covers(e.position):
			_press = false
			return
		if e.pressed:
			_on_down(e.position)
		else:
			_on_up(e.position)
	elif e is InputEventMouseMotion and _press:
		_on_move(e.position, e.relative)

## Is there a button or a panel here, over the booth?
func _covered(p: Vector2) -> bool:
	if p.y < 90.0:
		return true
	for c in [appeal_card, looks_card, neighbour_sign, btn_sold, find_panel, dress_panel, drawer, btn_prev, btn_next, btn_back, btn_lean_stock, btn_remove, btn_undo]:
		if c.is_visible_in_tree() and c.get_global_rect().has_point(p):
			return true
	if column.is_visible_in_tree():
		for c in column.get_children():
			if c.get_global_rect().has_point(p):
				return true
	return false

func _on_down(p: Vector2) -> void:
	_press = false
	_press_uid = ""
	_press_slot = -1
	_press_fix = ""
	_scrolling = false
	if panel == "stock" and drawer.contains(p):
		if not drawer.in_cards(p):
			return
		_press = true
		_press_pos = p
		_last_y = p.y
		_press_from = "drawer"
		_press_uid = drawer.tile_at(p)
		return
	if _covered(p):
		return
	_press = true
	_press_pos = p
	_press_from = "stage"
	_press_slot = stage.slot_at(p)
	if _press_slot >= 0:
		_press_uid = str(GameState.booth[_press_slot])
	if panel == "dress":
		_press_fix = stage.fixture_at(p)

func _on_move(p: Vector2, rel: Vector2) -> void:
	if _dragging:
		_drag_to(p)
		get_viewport().set_input_as_handled()
		return
	var d := p - _press_pos
	if _press_from == "drawer":
		if _scrolling:
			drawer.scroll_by(-(p.y - _last_y))
			drawer.fling(-rel.y * 40.0)
			_last_y = p.y
			return
		if d.length() < DRAG_START:
			return
		if absf(d.y) > absf(d.x) * 1.1 or _press_uid == "":
			_scrolling = true
			_last_y = p.y
			return
		_begin_drag(p)
	elif d.length() >= DRAG_START:
		if panel == "stock" and _press_slot >= 0:
			_begin_drag(p)
		elif panel == "dress" and _press_fix != "":
			_dragging = true
			_drag_fix = true
			remember()
			stage.highlight_fix = _press_fix
			dress_panel.select(_press_fix)

func _begin_drag(p: Vector2) -> void:
	var it: Dictionary = GameState.get_item(_press_uid)
	if it.is_empty():
		return
	var why := ""
	if BL.is_listed(_press_uid):
		why = "It's listed on Swapline. Delist it first."
	elif BL.on_bench(_press_uid):
		why = "It's still on the workshop bench."
	if why != "":
		_press = false
		BL.note(why, "bad")
		return
	_dragging = true
	_drag_fix = false
	set_selected(_press_uid)
	for ch in _ghost.get_children():
		ch.queue_free()
	var lot := BL.bundle(it)
	# what you're holding is the size it'll be on the shelf (never smaller than a fingertip)
	var ids := _moving_ids(_press_uid)
	var sz := LY.dims(ids)
	var px := clampf(maxf(sz.x, sz.y) * stage._scale * 1.15, 56.0, 420.0)
	_ghost.size = Vector2(px, px)
	_ghost.pivot_offset = _ghost.size * 0.5
	if lot.is_empty():
		_ghost.texture = ItemDB.thumb(str(it.id), 256)
		ItemDB.apply_look(_ghost, it)
	else:
		# a stack sold only as a set moves as one
		_ghost.texture = null
		_ghost.material = null
		_ghost.add_child(StackArt.fit(lot, px))
	_ghost.visible = true
	_ghost.scale = Vector2(0.6, 0.6)
	create_tween().tween_property(_ghost, "scale", Vector2(1.0, 1.0), 0.15).set_trans(Tween.TRANS_BACK)
	if _press_slot >= 0 and items.has(_press_slot):
		items[_press_slot].dim = true
	PSfx.play("pop", 1.1, -6)
	_drag_to(p)
	get_viewport().set_input_as_handled()

func _drag_to(p: Vector2) -> void:
	if _drag_fix:
		var q := stage.to_inches(p)
		var pl := LY.snap_fixture(_press_fix, q.x, -q.y)
		if not pl.is_empty():
			LY.data().fix[_press_fix]["x"] = pl.x
			LY.data().fix[_press_fix]["y"] = pl.y
			stage.rebuild()
		return
	# the piece rides above the finger, so you can see where it's going
	var at := p - Vector2(0, _ghost.size.y * 0.5 + 6.0)
	_ghost.position = at - _ghost.size * 0.5
	_drop = _target_at(at + Vector2(0, _ghost.size.y * 0.35), _press_uid)
	stage.ghost = stage.ghost_for(_drop, _moving_ids(_press_uid)) if not _drop.has("join") else Rect2(stage.to_inches(stage.slot_screen_rect(int(_drop.join)).position), stage.slot_screen_rect(int(_drop.join)).size / stage._scale)
	stage.redraw_tags()

func _on_up(p: Vector2) -> void:
	if not _press:
		return
	_press = false
	if _dragging:
		_dragging = false
		if _drag_fix:
			_drag_fix = false
			PSfx.play("pop", 0.9, -4)
			_refresh_all()
			return
		_ghost.visible = false
		stage.ghost = Rect2()
		if _press_slot >= 0 and items.has(_press_slot):
			items[_press_slot].dim = false
		if drawer.contains(p):
			if _press_slot >= 0:
				take_down(_press_uid, true)
			else:
				set_selected("")
		elif _drop.is_empty():
			PSfx.play("error")
			BL.note("There's no room for it there.", "info")
			_light_up(selected_uid)
		else:
			place(_press_uid, _drop)
		_drop = {}
		get_viewport().set_input_as_handled()
		return
	if _scrolling:
		_scrolling = false
		return
	if _press_from == "drawer":
		if _press_uid != "":
			_tap_stock(_press_uid)
		return
	# a sideways flick while leaned in goes along to the next table
	var d := p - _press_pos
	if stage.view >= 0 and absf(d.x) > 110.0 and absf(d.y) < 90.0:
		stage.next_view(-1 if d.x > 0.0 else 1)
		return
	if d.length() < 24.0:
		_tap_stage(p)

func _tap_stage(p: Vector2) -> void:
	var tk := stage.ticket_at(p)
	if tk >= 0 and selected_uid == "":
		_put_away_tickets(LY.data().sold[tk])
		PSfx.play("page", 1.2, -6)
		return
	match panel:
		"dress":
			stage.highlight_fix = _press_fix
			dress_panel.select(_press_fix)
			stage.redraw_tags()
			return
		"stock":
			_tap_stocking(p)
			return
	if _press_slot < 0:
		if stage.view < 0:
			var v := stage.view_at(p)
			if v >= 0:
				PSfx.play("page", 1.1, -8)
				stage.lean(v)
		return
	if stage.view >= 0:
		open_price(_press_uid)
		return
	# stepped back: a tag, or a piece with nothing on it, opens; anything smaller, or a loaded table, leans you in
	var on_tag: bool = stage._tag_rects.has(_press_slot) and (stage._tag_rects[_press_slot] as Rect2).grow(6).has_point(p)
	var vi := stage.view_of_slot(_press_slot)
	if not on_tag and str(LY.pos_of(_press_slot).get("hold", "")) != "" and not LY.on_body("s%d" % _press_slot).is_empty():
		vi = stage.view_at(p)
	if on_tag or vi < 0:
		open_price(_press_uid)
	else:
		PSfx.play("page", 1.1, -8)
		stage.lean(vi)

func _tap_stocking(p: Vector2) -> void:
	if selected_uid != "":
		if _press_slot >= 0 and _press_uid == selected_uid:
			set_selected("")
			return
		var t := _target_at(p, selected_uid)
		# (leaned in, a tap squarely on another piece picks that one up instead)
		var other: bool = _press_slot >= 0 and stage.view >= 0 and stage.slot_screen_rect(_press_slot).has_point(p) and not t.has("join")
		if not t.is_empty() and not other:
			place(selected_uid, t)
			return
	if _press_slot >= 0 and (stage.view >= 0 or stage._is_furniture(_press_slot) or stage.view_of_slot(_press_slot) < 0):
		set_selected(_press_uid)
		PSfx.play("click", 1.2, -8)
		return
	var v := stage.view_at(p)
	if v >= 0 and v != stage.view and stage.view < 0:
		stage.lean(v)

# =============================================================================================
# placing & pricing
# =============================================================================================
## Everything that moves when this piece does, bottom to top: the piece, or the whole of a stack sold only as a set.
func _moving(uid: String) -> Array:
	var lot := ST.lot(uid)
	return lot if not lot.is_empty() else [uid]

func _moving_ids(uid: String) -> Array:
	return ST.ids_of(_moving(uid))

## Where a piece would go if you let go of it (or tapped) here: a place from layout.gd, {join: slot} onto a stack it
## goes with, {fill: id} in place of one of the mall's pieces, or {}.
func _target_at(p: Vector2, uid: String) -> Dictionary:
	var ids := _moving_ids(uid)
	var from := BL.slot_of(uid)
	var hit := stage.slot_at(p)
	if hit >= 0 and hit != from and _joins(hit, _moving(uid)):
		return {"join": hit}
	var skip := [from] if from >= 0 and _moving(uid).size() == ST.uids_at(from).size() else []
	var fid := stage.fixture_at(p)
	if fid != "" and _may_swap(fid, ids):
		var pl := LY.swap_place(fid, ids, skip)
		# (too wide for a stand-in's place: place() says so; elsewhere, the nearest room will do)
		if not pl.is_empty() or bool(LY.data().fix[fid].get("fill", false)):
			pl["fill"] = fid
			return pl
	return stage.place_at(p, ids, skip, stage.zones)

## Furniture of yours can take the place of the mall's. What's small enough to stand on the mall's table goes on it
## instead, unless that's only a stand-in.
func _may_swap(fid: String, ids: Array) -> bool:
	var f: Dictionary = LY.data().fix[fid]
	return LY.holder_id(ids) != "" and str(f.on) != "wall" and not (f.surf as Array).is_empty() and (bool(f.get("fill", false)) or not LY.goes(str(ids[-1]), "top"))

func _joins(slot: int, moving: Array) -> bool:
	if ST.group_for(ST.ids_of(ST.uids_at(slot) + moving)) == "":
		return false
	return BL.room_to_join(slot, moving)

## Lights the places that would take a piece ("" for none).
func _light_up(uid: String) -> void:
	stage.zones = []
	stage.swaps = []
	stage.highlight = -1
	if uid != "" and panel == "stock":
		var from := BL.slot_of(uid)
		var skip := [from] if from >= 0 and _moving(uid).size() == ST.uids_at(from).size() else []
		var ids := _moving_ids(uid)
		stage.zones = stage.find_zones(ids, skip)
		stage.swaps = LY.data().fix.keys().filter(func(f): return (stage.view < 0 or _leaned_mall() == str(f)) and _may_swap(str(f), ids) and not LY.swap_place(str(f), ids, skip).is_empty())
		stage.highlight = from
	stage.redraw_tags()
	_refresh_hint()

## Puts a piece at a place (from _target_at or layout.gd), or the best one free. False, with a word why, if it can't go.
func place(uid: String, where: Dictionary = {}) -> bool:
	var it: Dictionary = GameState.get_item(uid)
	if it.is_empty():
		return false
	if GameState.is_on_bench(uid):
		BL.note("%s is still on the workshop bench." % ItemDB.display_name(it), "bad")
		PSfx.play("error")
		return false
	if GameState.is_keepsake(it):
		# rw9: Agnes Thorne's sketchbook: not for sale (Vivian would trade a Larkspur piece for it)
		BL.note("%s isn't for sale. It's a keepsake: it stays in the office." % ItemDB.display_name(it), "bad")
		PSfx.play("error")
		return false
	if GameState.is_chapter_held(it):
		# rw15: a friend's object, held for their chapter (Ike's galley clock: mend it, take it back)
		BL.note("%s isn't for sale. %s" % [ItemDB.display_name(it), load("res://autoload/chapters.gd").block_reason(it)], "bad")
		PSfx.play("error")
		return false
	if GameState.is_set_aside(it):
		# rw14: set aside as a gift: tap it to put it back in stock first
		BL.note("%s is set aside for %s. To sell it after all, open its tag and choose Back in stock." % [ItemDB.display_name(it), Palette.cast_name(str(it.aside))], "bad")
		PSfx.play("error")
		return false
	if BL.is_listed(uid):
		BL.note("It's listed on Swapline. Delist it first.", "bad")
		return false
	remember()
	var from := BL.slot_of(uid)
	var moving := _moving(uid)
	if where.has("join"):
		var n0 := ST.uids_at(int(where.join)).size()
		for u in moving:
			ST.remove(str(u))   # (all of them first: the room they leave may be needed)
		for u in moving:
			ST.add(int(where.join), str(u))
			BL.auto_tag(GameState.get_item(str(u)))
		_after_place(uid)
		if n0 == 1:
			BL.note("Stacked. Tap it to choose: sell as a set only, or one at a time.", "good", "sparkle", 3.5)
		return true
	var whole_spot := from >= 0 and moving.size() == ST.uids_at(from).size()
	if where.is_empty() and from < 0:
		var s := BL.best_free_slot(it)
		if s < 0:
			_undo.pop_back()
			BL.note("There's no room for it. Put something away first.", "info")
			return false
		GameState.booth[s] = uid
	elif where.is_empty():
		_undo.pop_back()
		return true
	elif whole_spot and not where.has("fill"):
		LY.move(from, where)
	else:
		if not whole_spot and from >= 0:
			ST.remove(uid)
		var s2 := from if whole_spot else LY.blank_slot()
		GameState.booth[s2] = uid
		if where.has("fill"):
			var noun := LY.mall_noun(str(where.fill))
			var have := "have" if noun == "shelves" else "has"
			var res := LY.replace_filler(str(where.fill), s2)
			if not bool(res.ok):
				undo()
				BL.note("It's too wide to stand there.", "info")
				return false
			if (res.back as Array).is_empty():
				BL.note("The mall's %s %s gone back." % [noun, have], "good", "sparkle")
			else:
				var nm: Array = (res.back as Array).map(func(u): return ItemDB.display_name(GameState.get_item(str(u))))
				BL.note("The mall's %s %s gone back. No room on yours for %s: in the stockroom." % [noun, have, ", ".join(nm)], "info", "stow", 5.0)
		else:
			LY.write(s2, where, uid, [str(it.id)])
	BL.auto_tag(it)
	_after_place(uid)
	return true

func _after_place(uid: String) -> void:
	selected_uid = uid if panel == "stock" else ""
	_refresh_all()
	drawer.set_selected(selected_uid)
	var s := BL.slot_of(uid)
	if items.has(s):
		items[s].pop()
	PSfx.play("pop", 0.95, -4)

func turn(uid: String) -> void:
	var s := BL.slot_of(uid)
	if s < 0:
		return
	remember()
	LY.flip(s)
	_after_place(uid)

## "Display only": it stays out to be looked at, and nobody can buy it.
func toggle_display_only(uid: String) -> void:
	var s := BL.slot_of(uid)
	if s < 0:
		return
	var on := not bool(GameState.get_item(uid).get("display_only", false))
	for u in ST.uids_at(s):
		var it: Dictionary = GameState.get_item(str(u))
		if on:
			it["display_only"] = true
		else:
			it.erase("display_only")
	PSfx.play("click")
	_refresh_all()
	drawer.set_selected(selected_uid)
	BL.note("Just for show now: nobody will ask to buy it." if on else "Back on sale.", "good", "eye" if on else "tag")

## `lot`: if the piece is the face of a stack sold only as a set, the whole stack comes down.
func take_down(uid: String, lot := false) -> void:
	var s := BL.slot_of(uid)
	if s < 0:
		return
	remember()
	set_selected("")
	if lot and not ST.lot(uid).is_empty():
		ST.clear(s)
	else:
		ST.remove(uid)
	PSfx.play("page")
	_refresh_all()

## The mall's piece you're leaned in on, or "".
func _leaned_mall() -> String:
	if stage.view < 0 or stage.view >= stage.views.size():
		return ""
	var who := str(stage.views[stage.view].who)
	return who if LY.data().fix.has(who) else ""

## Sends one of the mall's pieces back (or puts one of your show pieces away). What stood on it finds another place, or
## goes to the stockroom. Undo brings it all back.
func remove_mall(fid: String) -> void:
	if mode != "curate" or _blocked() or not LY.data().fix.has(fid):
		return
	if stage.view >= 0:
		stage.step_back()
	remember()
	var noun := LY.mall_noun(fid)
	var yours := str(LY.data().fix[fid].kind).begins_with("prop_")
	var n := 0
	for s in LY.on_body(fid):
		n += ST.uids_at(int(s)).size()
	var back := LY.remove_fixture(fid).size()
	set_selected("")
	dress_panel.selected = ""
	stage.highlight_fix = ""
	PSfx.play("page")
	_refresh_all()
	if panel == "dress":
		dress_panel.refresh()
	var t := "The %s %s." % [noun, "is put away" if yours else ("have gone back" if noun == "shelves" else "has gone back")]
	if back > 0 and back == n:
		t += " What was on %s is in the stockroom." % ("them" if noun == "shelves" else "it")
	elif back > 0:
		t += " %d of the %d pieces went to the stockroom, the rest found room." % [back, n]
	elif n > 0:
		t += " What was on %s has found other places." % ("them" if noun == "shelves" else "it")
	BL.note(t, "info", "stow", 5.0)
	_undo_offer = true
	_layout()

func set_selected(uid: String) -> void:
	selected_uid = uid
	drawer.set_selected(uid)
	_light_up(uid)

func select_stock(uid: String) -> void:
	if panel != "stock":
		open_panel("stock")
	set_selected(uid)

func _tap_stock(uid: String) -> void:
	var s := BL.slot_of(uid)
	if s >= 0:
		# it's out: go and look at it
		var v := stage.view_of_slot(s)
		if v >= 0:
			stage.lean(v)
		elif stage.view >= 0:
			stage.step_back()
		set_selected(uid)
		return
	if selected_uid == uid:
		open_price(uid)
		return
	set_selected(uid)
	PSfx.play("click", 1.2, -8)
	if BL.is_listed(uid) or BL.on_bench(uid):
		return
	# nowhere here takes it, but somewhere else in the booth does: step back to see where
	if stage.zones.is_empty() and stage.view >= 0:
		stage.step_back()

func expand_cost() -> int:
	return 120 + 60 * maxi(0, GameState.booth_size - 8 - int(GameState.flags.get("bonus_booth_applied", 0)))

func _offer_expand() -> void:
	if LY.feet() >= LY.MAX_FT:
		return
	var cost := expand_cost()
	if await ConfirmDialog.ask("A wider booth?", "Dot can move the partition along a foot for a one-off [b]%s[/b]: %d feet of booth instead of %d. Nothing you've put out has to move." % [Palette.money_str(cost), LY.feet() + 1, LY.feet()], "Rent it · %s" % Palette.money_str(cost), "Not now", "money"):
		if GameState.spend(cost, "Booth expansion"):
			GameState.booth_size += 1
			_refresh_all()
			dress_panel.refresh()
			BL.note("Your booth is %d feet wide now." % LY.feet(), "good", "sparkle")
		else:
			BL.note("Not enough cash for that yet.", "bad")

func _on_dressed() -> void:
	stage.highlight_fix = dress_panel.selected
	_refresh_all()

## Find a piece: go to it and ring it.
func show_piece(uid: String) -> void:
	var s := BL.slot_of(uid)
	if s < 0:
		return
	var v := stage.view_of_slot(s)
	if v >= 0:
		stage.lean(v)
	else:
		stage.step_back()
	stage.highlight = s
	if items.has(s):
		items[s].pop()

func open_price(uid: String) -> void:
	var st := ST.of(uid)
	if st.is_empty():
		await _open_piece(uid)
	else:
		await _open_stack(int(st.slot))

## A stack's own sheet (stack_sheet.gd): how it sells, the set's tag, and each piece's tag one tap away.
func _open_stack(s: int) -> void:
	set_selected("")
	BL.clear_notes()
	while not ST.at(s).is_empty():
		var face: Dictionary = GameState.get_item(str(GameState.booth[s]))
		var was_whole := bool(ST.at(s).whole)
		var old_ask := BL.ask_of(face)
		var res: Dictionary = await StackSheet.open(s)
		# rw3: cutting a stale set's tag freshens it up, the same as a piece's
		if was_whole and bool(ST.at(s).get("whole", false)) and SA.note_price_change(face, old_ask, BL.ask_of(face)):
			BL.note("Reduced! It won't count as stale for another week.", "good", "tag")
		var act := str(res.get("action", ""))
		if act == "piece":
			await _open_piece(str(res.uid))
			continue
		if act == "top":
			ST.remove(str(face.uid))
			PSfx.play("page")
		elif act == "clear":
			ST.clear(s)
			PSfx.play("page")
		break
	_refresh_all()

func _open_piece(uid: String) -> void:
	var it: Dictionary = GameState.get_item(uid)
	if it.is_empty():
		return
	set_selected("")
	# rw14: the booth's notes would sit over the sheet
	BL.clear_notes()
	var shown := BL.slot_of(uid) >= 0
	var can := not shown and LY.room_for(it) and not BL.is_listed(uid) and not BL.on_bench(uid)
	var old_ask := BL.piece_ask(it)
	var res: Dictionary = await PriceSheet.open(it, shown, can)
	if int(res.get("price", -1)) > 0:
		it.ask_price = int(res.get("price", 0))
		# rw4: a tag left at this week's market (the Market button, or untouched auto tag) follows the
		# market each Monday; a hand-set tag stays put
		if bool(res.get("auto", false)):
			it["tag_auto"] = true
		else:
			it.erase("tag_auto")
		# rw3: a real mark-down on a stale piece freshens it up for another week
		if shown and SA.note_price_change(it, old_ask, int(it.ask_price)):
			BL.note("Reduced! %s won't count as stale for another week." % ItemDB.display_name(it), "good", "tag")
	match str(res.get("action", "")):
		"take_down":
			take_down(uid)
		"display":
			place(uid)
		"swapline":
			open_swapline(uid)
		"aside":
			await set_aside(uid)
		"unset":
			if GF.unset(uid):
				BL.note("%s is back in stock." % ItemDB.display_name(it), "good", "stow")
	var s := BL.slot_of(uid)
	if items.has(s):
		items[s].refresh_price()
		items[s].set_age_state(SA.state_of(it))
	appeal_card.refresh()
	looks_card.refresh()
	stage.redraw_tags()
	if panel == "stock":
		drawer.refresh()

## rw14: "Set aside…" on the price sheet: who is it for? (scenes/hub/set_aside.gd), then off the shelf
## and out of sale until you give it.
func set_aside(uid: String) -> void:
	var it: Dictionary = GameState.get_item(uid)
	if it.is_empty():
		return
	var npc: String = await SetAside.pick(it)
	if npc == "":
		return
	var why := GF.set_aside(uid, npc)
	if why != "":
		BL.note(why, "bad")
		return
	PSfx.play("page")
	_refresh_all()
	BL.note("%s is set aside for %s. Give it the next time you chat or visit." % [ItemDB.display_name(it), Palette.cast_name(npc)], "good", "gift", 4.0)

func _refresh_looks(instant := false) -> void:
	looks_card.refresh(instant)
	dress_panel.hearts = int(looks_card.data.hearts)
	dress_panel.queue_redraw()

## "How it looks": the hearts, what people notice, one idea.
func _show_looks() -> void:
	if _blocked() and mode == "curate":
		return
	var m := LooksSheet.new()
	PModal.root_add(m)
	var res = await m.closed
	if typeof(res) == TYPE_STRING and res != "" and is_inside_tree():
		if res == "dress":
			open_panel("dress")
		else:
			show_piece(res)

func _show_appeal_tips() -> void:
	if _blocked() and mode == "curate":
		return
	var m := AppealTips.new()
	m.allow_rotate = mode == "curate"
	PModal.root_add(m)
	var res = await m.closed
	if typeof(res) == TYPE_STRING and res == "rotate":
		rotate_stale(true)

# =============================================================================================
# boards & phone
# =============================================================================================
func open_requests() -> void:
	BL.clear_notes()
	var m := RequestsBoard.new()
	PModal.root_add(m)
	await m.closed
	_update_badges()

func open_swapline(uid: String = "") -> void:
	if _phone != null:
		return
	BL.clear_notes()
	_phone = SwaplinePhone.new()
	_phone.add_to_group("swapline_phone")
	_phone.compose_uid = uid
	get_tree().root.add_child(_phone)
	await _phone.closed
	var browse: bool = is_instance_valid(_phone) and _phone.wants_browse
	_phone = null
	_refresh_all()
	if browse:
		# the app's Browse tab: the buying side of Swapline
		Router.goto("venue_online")

# =============================================================================================
# SHIFT
# =============================================================================================
## The OPEN button (rw1): on a thin crowd (a quiet hour, or most of today's browsers already seen)
## Dot's word comes first, with the browsers to expect and when the day's best stretch is, and the
## player decides whether to open anyway.
func open_up() -> void:
	if mode != "curate" or _asking_open:
		return
	if GameState.minutes_left_today() >= 30 and not BL.booth_uids().is_empty():
		var q := open_question()
		if not q.is_empty():
			_asking_open = true
			var ok: bool = await ConfirmDialog.ask(str(q.title), str(q.body), "Open anyway", "Not now", "rose")
			_asking_open = false
			if not ok or not is_inside_tree():
				return
	start_shift()

## {title, body} for the "open anyway?" question, or {} when the crowd's fine.
func open_question() -> Dictionary:
	var s := GameState.minute
	var e := mini(s + BL.SHIFT_MINUTES, GameState.DAY_END)
	var crowd: Array = BL.crowd_note(s, e)
	if str(crowd[1]) != "bad":
		return {}
	var ap: int = BL.appeal().score
	var n := maxi(1, roundi(BL.expected_visitors(ap, s, maxi(e, s + 30))))
	var title := "Thin crowd: ~%d browser%s" % [n, "" if n == 1 else "s"]
	var why := "Most of today's browsers have already been round." if BL.crowd_left(-1, s) < 0.6 else "It's a quiet hour at the mall."
	var tip := ""
	var best: Array = BL.best_shift_visitors(ap)
	var later := _next_better(ap, n)
	if not later.is_empty():
		tip = " Open at [b]%s[/b] and you'd likely see [b]~%d[/b]." % [Palette.time_str(int(later[1])), int(later[0])]
	elif int(best[1]) < s:
		tip = " A fresh %s shift would bring about %d." % ["weekend midday" if BL.is_weekend(GameState.day) else "lunch-rush", roundi(float(best[0]))]
	return {"title": title, "body": "%s A shift now should bring about [b]%d[/b] %s.%s Open anyway?" % [why, n, "person" if n == 1 else "people", tip]}

## The best later start today (on the half hour), if it should bring clearly more browsers than now:
## [n, minute] or [].
func _next_better(ap: int, now_n: int) -> Array:
	var best := []
	var m := (GameState.minute / 30 + 1) * 30
	while m + 60 <= GameState.DAY_END:
		var v := roundi(BL.expected_visitors(ap, m, mini(m + BL.SHIFT_MINUTES, GameState.DAY_END)))
		if v >= maxi(now_n + 2, int(now_n * 1.5)) and (best.is_empty() or v > int(best[0])):
			best = [v, m]
		m += 30
	return best

func start_shift(visitors: Array = []) -> void:
	if mode != "curate":
		return
	if GameState.minutes_left_today() < 30:
		BL.note("The mall closes at 9 — too late to open up.", "bad", "clock")
		return
	if BL.booth_uids().is_empty():
		BL.note("Put something on the shelves first!", "bad")
		return
	# what was only being tried on comes down before anybody walks in
	if dress_panel.put_back():
		_on_dressed()
	# Dot settles whatever she minded up to now, then you're behind the counter yourself (rw2)
	GameState.dot_catch_up(true)
	GameState.tending_booth = true
	mode = "shift"
	_undo_offer = false
	set_selected("")
	_close_req = false
	_shift_start = GameState.minute
	_shift_end = mini(GameState.minute + BL.SHIFT_MINUTES, GameState.DAY_END)
	_booked = false
	_traffic_before = GameState.foot_traffic
	var ap: int = BL.appeal().score
	# how busy the mall is right now (rw1)
	var crowd: Array = BL.crowd_note(_shift_start, _shift_end)
	var expect := BL.expected_visitors(ap, _shift_start, maxi(_shift_end, _shift_start + 30))
	if visitors.is_empty():
		# the planned roster; the day's crowd is booked as they come in (_book_so_far)
		visitors = BL.shift_visitors(rng, ap, false)
	# rw8: a regular who has a Larkspur piece you sold them comes by to offer it back (once a day)
	for cid in GameState.lark().chains().booth_callers():
		if not visitors.has(cid) and BL.available(str(cid)):
			visitors.insert(mini(1, visitors.size()), cid)
	var cn := str(crowd[0])
	var about := "About %d browser%s expected." % [maxi(1, roundi(expect)), "" if roundi(expect) == 1 else "s"]
	BL.note(about if cn == "" else cn + " " + about, str(crowd[1]) if cn != "" else "info", "clock", 3.4)
	report = {"start": _shift_start, "end": _shift_end, "sales": [], "visitors": [], "new_regulars": [],
		"requests": [], "fulfilled": [], "word": [], "money0": GameState.money, "appeal": ap, "walkouts": 0, "day": GameState.day}
	_update_badges()
	# the buttons go, the OPEN strip comes up, and you see the whole booth
	panel = ""
	stage.view = -1
	stage.highlight = -1
	_layout()
	var tw := create_tween()
	shift_bar.visible = true
	shift_bar.modulate.a = 0.0
	tw.tween_property(shift_bar, "modulate:a", 1.0, 0.4).set_delay(0.1)
	await tw.finished
	_refresh_shift_bar()
	await _open_sign("%s – %s" % [Palette.time_str(_shift_start), Palette.time_str(_shift_end)])
	# the first browser is in within a few minutes of the sign going up; the rest spread over the shift
	var gap := float(_shift_end - _shift_start - 12) / maxf(1.0, float(visitors.size()))
	# rw6: people who only look round (no request, nothing to say, nothing picked up) are grouped into
	# one short beat ("Two folks just browsed") instead of a tap-through visit each
	var lookers: Array = []
	for vi in visitors.size():
		var cid = visitors[vi]
		if _close_req or GameState.minute >= _shift_end:
			break
		var want := rng.randf_range(4.0, 12.0) if vi == 0 else gap * rng.randf_range(0.7, 1.15)
		var adv := int(clampf(want, 4.0, float(_shift_end - GameState.minute)))
		GameState.advance_time(adv)
		_book_so_far()
		_shift_progress.queue_redraw()
		if not is_inside_tree():
			return
		var pre := _preview(str(cid))
		if bool(pre.get("looker", false)):
			_note_visit(str(cid))
			lookers.append(str(cid))
			if lookers.size() >= LOOKERS_MAX:
				await _lookers_beat(lookers)
				lookers = []
			continue
		if not lookers.is_empty():
			await _lookers_beat(lookers)
			lookers = []
		if not is_inside_tree():
			_book_crowd()
			return
		await _visit(str(cid), pre)
		if not is_inside_tree():
			_book_crowd()
			return
		_refresh_shift_bar()
	if not lookers.is_empty() and is_inside_tree():
		await _lookers_beat(lookers)
	if not is_inside_tree():
		_book_crowd()
		return
	if not _close_req and GameState.minute < _shift_end:
		GameState.advance_time(_shift_end - GameState.minute)
	report["end"] = GameState.minute
	_book_crowd()
	await _end_shift()

## Books the shift against today's crowd (rw1): only the minutes actually worked (closing early
## leaves the rest of the crowd for later) and only the people who actually came in. Booked again from the start
## as the shift goes on, so a save in the middle of it has them too.
func _book_so_far() -> void:
	GameState.foot_traffic = _traffic_before
	BL.record_shift(int(report.get("day", GameState.day)), _shift_start, mini(GameState.minute, _shift_end), report.get("visitors", []))

func _book_crowd() -> void:
	if _booked:
		return
	_booked = true
	_book_so_far()
	# the shift's over: from here, time away from the booth is Dot's again (if she's minding)
	GameState.tending_booth = false
	if DM.is_on():
		DM.state()["upto"] = clampi(GameState.minute, GameState.DAY_START, GameState.DAY_END)

## A wooden OPEN sign swings down on its chains over the booth (the booth stays in view), rings the
## bell, hangs for a beat and is hauled back up.
func _open_sign(hours: String) -> void:
	var sign := Control.new()
	sign.size = Vector2(380, 170)
	sign.pivot_offset = Vector2(190, -120)
	sign.position = Vector2(stage.frame.get_center().x - 190, -330)
	sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sign.draw.connect(func():
		var w := sign.size.x
		for x in [70.0, w - 70.0]:
			for k in 12:
				var y := -240.0 + k * 20.0
				sign.draw_arc(Vector2(x, y + 10), 7, 0, TAU, 12, Palette.BRASS_DARK, 3.0)
		sign.draw_rect(Rect2(Vector2(8, 12), sign.size), Color(0, 0, 0, 0.3))
		Palette.draw_round_rect(sign, Rect2(Vector2.ZERO, sign.size), 14, Palette.WOOD, Palette.WOOD_DARK, 4.0)
		Palette.draw_round_rect(sign, Rect2(Vector2(12, 12), sign.size - Vector2(24, 24)), 9, Color(0, 0, 0, 0), Color(Palette.BRASS, 0.8), 2.0)
		for k in 4:
			sign.draw_line(Vector2(20, 40 + k * 32), Vector2(w - 20, 44 + k * 32), Color(Palette.WOOD_DARK, 0.25), 2.0)
		for x in [70.0, w - 70.0]:
			sign.draw_circle(Vector2(x, 10), 7, Palette.BRASS)
		sign.draw_string(Palette.font_title_bold, Vector2(0, 98), "OPEN", HORIZONTAL_ALIGNMENT_CENTER, w, 78, Color(0, 0, 0, 0.3))
		sign.draw_string(Palette.font_title_bold, Vector2(0, 94), "OPEN", HORIZONTAL_ALIGNMENT_CENTER, w, 78, Palette.PAPER_LIGHT)
		sign.draw_string(Palette.font_hand, Vector2(0, 146), "come on in · " + hours, HORIZONTAL_ALIGNMENT_CENTER, w, 27, Palette.BRASS_LIGHT))
	fx_layer.add_child(sign)
	PSfx.play("door_bell")
	var tw := create_tween()
	tw.tween_property(sign, "position:y", 150.0, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var swing := 0.0 if PatinaSettings.less_motion else 1.0
	tw.parallel().tween_property(sign, "rotation", 0.06 * swing, 0.3)
	tw.tween_property(sign, "rotation", -0.04 * swing, 0.35).set_trans(Tween.TRANS_SINE)
	tw.tween_property(sign, "rotation", 0.015 * swing, 0.35).set_trans(Tween.TRANS_SINE)
	tw.tween_property(sign, "rotation", 0.0, 0.3).set_trans(Tween.TRANS_SINE)
	tw.tween_interval(0.35)
	tw.tween_property(sign, "position:y", -330.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	await tw.finished
	sign.queue_free()

func close_early() -> void:
	if mode == "shift" and not _close_req:
		_close_req = true
		BL.note("Closing up after this customer.", "info", "clock")

func _refresh_shift_bar() -> void:
	var tk := 0
	for s in report.get("sales", []):
		tk += int(s.price)
	_takings_l.text = Palette.money_str(tk)
	_visitors_l.text = BL.visit_summary(report)
	var wide := Palette.font_ui_semibold.get_string_size(_visitors_l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	_visitors_l.add_theme_font_size_override("font_size", clampi(int(16.0 * 162.0 / maxf(wide, 1.0)), 12, 16))
	_shift_progress.queue_redraw()

func _end_shift() -> void:
	var m := ShiftReport.new()
	m.report = report
	PModal.root_add(m)
	var res = await m.closed
	mode = "curate"
	GameState.autosave("shift")
	shift_bar.visible = false
	# closing time: the mall takes back any stand-in table with nothing left on it
	LY.collect_fillers(true)
	stage.view = -1
	_refresh_all()
	if res == "hub" or GameState.minutes_left_today() <= 0:
		Router.goto("hub")

# ---------------------------------------------------------------------------------------------
# one customer
# ---------------------------------------------------------------------------------------------
func _enter(cid: String) -> void:
	PSfx.play("door_bell")
	_cust = VNPortrait.new()
	_cust.setup(cid, "neutral")
	_cust.add_to_group("vn_hide_under")
	fx_layer.add_child(_cust)
	_cust.stage_scale = 0.8
	_cust.set_facing(-1.0, true)
	# stands in the aisle at the right, whole head in frame and below their name card
	_cust.base_y = get_viewport_rect().size.y + 110.0 - _cust.size.y
	var vw := get_viewport_rect().size.x
	_cust.base_x = vw + 40.0
	_cust.position = Vector2(vw + 40.0, _cust.base_y)
	_cust.set_focus("neutral", true)
	var tw := create_tween()
	tw.tween_property(_cust, "base_x", vw - 365.0, 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_cust_card = _make_cust_card(cid)
	_cust_card.modulate.a = 0.0
	fx_layer.add_child(_cust_card)
	tw.parallel().tween_property(_cust_card, "modulate:a", 1.0, 0.3).set_delay(0.4)
	await tw.finished

func _leave() -> void:
	if _cust == null:
		return
	var c := _cust
	var card := _cust_card
	_cust = null
	_cust_card = null
	if stage.view >= 0:
		_lean_shift(-1)
	c.set_facing(1.0)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(c, "base_x", get_viewport_rect().size.x + 60.0, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(c, "modulate:a", 0.0, 0.5).set_delay(0.15)
	if card:
		tw.tween_property(card, "modulate:a", 0.0, 0.25)
	await tw.finished
	c.queue_free()
	if card:
		card.queue_free()

func _make_cust_card(cid: String) -> Control:
	var d := BL.cdef(cid)
	var st := BL.cstate(cid)
	var c := Control.new()
	c.position = Vector2(get_viewport_rect().size.x - ScreenFit.safe_sides().y - 262.0, 98)
	c.size = Vector2(250, 150)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var known := BL.traits_known(cid)
	var favs: Array = d.get("favourites", [])
	if known and not BL.styles_for(cid).is_empty():
		# a second row of traits needs its own line, or their taste lands on their likes
		var tx := 16.0
		for t in d.get("traits", []):
			var tw := Palette.font_ui_bold.get_string_size(str(BL.TRAITS[t].name), HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 16
			if tx + tw > c.size.x - 8:
				tx = 16.0
				c.size.y += 24.0
			tx += tw + 6
	var full := str(d.get("full_name", BL.cname(cid)))
	var name_size := ScreenFit.text_size(Palette.font_title_bold, full, c.size.x - 24, 21)
	# a long name goes below the REGULAR stamp, not under it
	var top := 26.0 if bool(st.regular) and Palette.font_title_bold.get_string_size(full, HORIZONTAL_ALIGNMENT_LEFT, -1, name_size).x > c.size.x - 116 else 0.0
	c.size.y += top
	c.draw.connect(func():
		Palette.draw_paper(c, Rect2(Vector2.ZERO, c.size), 5 + cid.length(), Palette.PAPER, {"amp": 2.0})
		var col := BL.ccolor(cid)
		c.draw_rect(Rect2(0, 0, 6, c.size.y), col)
		c.draw_set_transform(Vector2(0, top))
		c.draw_string(Palette.font_title_bold, Vector2(16, 32), full, HORIZONTAL_ALIGNMENT_LEFT, -1, name_size, Palette.INK)
		c.draw_string(Palette.font_ui_semibold, Vector2(16, 52), StockDrawer.fit(Palette.font_ui_semibold, str(d.get("who", "")), 14, c.size.x - 26), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Palette.INK_SOFT)
		var y := 78.0
		if known:
			var x := 16.0
			for t in d.get("traits", []):
				var nm := str(BL.TRAITS[t].name)
				var w := Palette.font_ui_bold.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 16
				if x + w > c.size.x - 8:
					x = 16.0
					y += 24.0
				Palette.draw_round_rect(c, Rect2(x, y - 15, w, 21), 10, Color(col, 0.16), Color(col, 0.7), 1.2)
				c.draw_string(Palette.font_ui_bold, Vector2(x + 8, y), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Palette.INK)
				x += w + 6
		else:
			c.draw_string(Palette.font_hand, Vector2(16, y), "New face — who are they?", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Palette.INK_SOFT)
		y += 28.0
		var ft := "Likes: " + ", ".join(favs.map(func(f): return ItemDB.category_label(str(f))))
		c.draw_string(Palette.font_hand, Vector2(16, y), StockDrawer.fit(Palette.font_hand, ft, 18, c.size.x - 26), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Palette.TEAL.darkened(0.2))
		var sty: Array = BL.styles_for(cid)
		if known and not sty.is_empty():
			var stt := "Taste: " + ", ".join(sty.map(func(f): return ItemDB.style_label(str(f))))
			c.draw_string(Palette.font_hand, Vector2(16, minf(y + 22.0, c.size.y - top - 8.0)), StockDrawer.fit(Palette.font_hand, stt, 18, c.size.x - 26), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Palette.ink(Palette.ROSE))
		c.draw_set_transform(Vector2.ZERO)
		if bool(st.regular):
			c.draw_set_transform(Vector2(c.size.x - 52, 24), -0.18, Vector2.ONE)
			Palette.draw_round_rect(c, Rect2(-44, -13, 88, 26), 4, Color(0, 0, 0, 0), Color(Palette.DANGER, 0.8), 2.5)
			c.draw_string(Palette.font_ui_black, Vector2(-44, 6), "REGULAR", HORIZONTAL_ALIGNMENT_CENTER, 88, 16, Color(Palette.DANGER, 0.85))
			c.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE))
	return c

func _vn(cid: String, text: String, expr: String) -> void:
	VN.show_char(cid, expr, "center")
	await VN.say(cid, text, expr)

## rw6: looks ahead at a browser before they come in: {looker:true} for someone who will only look
## round (no request, no remark, no set offer, nothing picked up, not a regular, not just sated), or
## what was decided for them ({so} the set offer, {pick} the piece) so _visit doesn't roll it again.
func _preview(cid: String) -> Dictionary:
	var st := BL.cstate(cid)
	var req = st.get("request", null)
	if (typeof(req) == TYPE_DICTIONARY and not req.is_empty()) or bool(st.get("regular", false)):
		return {}
	if not GameState.lark().chains().offers_at("booth", cid).is_empty():
		return {}   # rw8: they've come about a Larkspur piece
	if not SA.remark(cid, int(st.get("last_visit", -1))).is_empty():
		return {}
	# the greeting is drawn first, as in the visit itself, so the dice fall in the same order
	var greet := BL.line(cid, "greet", rng)
	var so := BL.collector_set_offer(cid, rng)
	if not so.is_empty():
		return {"so": so, "greet": greet}
	var ap: int = BL.appeal().score
	var pick := BL.pick_item(cid, rng, ap)
	if forced_picks.has(cid) and BL.slot_of(str(forced_picks[cid])) >= 0:
		pick = str(forced_picks[cid])
	# (somebody who was sent always gets to say so, even if they only look: word.gd)
	if pick == "" and BL.sated_line(cid) == "" and BL.WD.guest_as(cid).is_empty():
		return {"looker": true}
	return {"so": {}, "pick": pick, "greet": greet}

## Books a visit (the shift bar's count, the report, the customer's record).
func _note_visit(cid: String) -> int:
	var st := BL.cstate(cid)
	st.visits = int(st.visits) + 1
	var prev_visit := int(st.get("last_visit", -1))
	st["last_visit"] = GameState.day
	(report.visitors as Array).append(cid)
	_book_so_far()
	_refresh_shift_bar()
	return prev_visit

## Most browsers grouped into one "just browsed" beat.
const LOOKERS_MAX := 3

## rw6: one short beat for people who only looked round: their faces on a slip in the aisle, a glance
## along the shelves, "Two folks just browsed". No taps.
func _lookers_beat(cids: Array) -> void:
	var names: Array = []
	var walkins := 0
	for c in cids:
		if BL.is_walkin(str(c)):
			walkins += 1
		else:
			names.append(BL.cname(str(c)))
	if walkins == 1:
		names.append("a passer-by")
	elif walkins > 1:
		names.append("%d passers-by" % walkins)
	var who: String = str(names[0]) if names.size() == 1 else (", ".join(names.slice(0, names.size() - 1)) + " and " + names[-1])
	who = who.substr(0, 1).to_upper() + who.substr(1)
	var head := "Somebody just browsed" if cids.size() == 1 else ("%s folks just browsed" % ["Two", "Three", "Four"][mini(cids.size(), 4) - 2])
	# one of them may have liked it enough to tell somebody
	var said := "%s had a look round. Nothing caught their eye." % who
	var told := {}
	for c in cids:
		if told.is_empty():
			told = BL.WD.tell(str(c))
	if not told.is_empty():
		(report.word as Array).append(told)
		said = "%s: \"%s\"" % [str(told.from), str(told.text)]
	var slip := _lookers_slip(cids, head, said, str(told.get("cid", "")))
	slip.modulate.a = 0.0
	fx_layer.add_child(slip)
	PSfx.play("door_bell", 1.1, -8.0)
	var tw := create_tween()
	tw.tween_property(slip, "modulate:a", 1.0, 0.25)
	await _browse("")
	await get_tree().create_timer(0.9 if told.is_empty() else 2.6).timeout
	if not is_instance_valid(slip):
		return
	var tw2 := create_tween()
	tw2.tween_property(slip, "modulate:a", 0.0, 0.3)
	await tw2.finished
	slip.queue_free()

func _lookers_slip(cids: Array, head: String, sub: String, teller := "") -> Control:
	var c := Control.new()
	c.name = "LookersSlip"
	c.position = Vector2(get_viewport_rect().size.x - ScreenFit.safe_sides().y - 314.0, 250)
	c.size = Vector2(300, 196 if teller == "" else 216)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var faces: Array = []
	for k in mini(cids.size(), LOOKERS_MAX):
		var f := TextureRect.new()
		f.texture = RequestsBoard.face_texture(str(cids[k]))
		f.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		f.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		f.size = Vector2(58, 58)
		f.position = Vector2(18 + k * 66, 50)
		f.modulate = Color(0.85, 0.82, 0.8) if str(cids[k]) != teller else Color.WHITE
		f.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(f)
		faces.append(f)
	c.draw.connect(func():
		Palette.draw_paper(c, Rect2(Vector2.ZERO, c.size), 41, Palette.PAPER, {"amp": 2.0})
		c.draw_rect(Rect2(0, 0, 6, c.size.y), Palette.TEAL)
		PIcons.draw(c, "eye", Vector2(30, 27), 24, Palette.TEAL.darkened(0.2))
		c.draw_string(Palette.font_title_bold, Vector2(50, 35), head, HORIZONTAL_ALIGNMENT_LEFT, c.size.x - 58, 20, Palette.INK)
		for f in faces:
			c.draw_rect(Rect2(f.position - Vector2(1, 1), f.size + Vector2(2, 2)), Color(Palette.INK, 0.4), false, 1.5)
			if teller != "" and str(cids[faces.find(f)]) == teller:
				BE.draw_heart(c, f.position + Vector2(56, 6), 22.0)
		if teller != "":
			c.draw_multiline_string(Palette.font_hand, Vector2(16, 136), sub, HORIZONTAL_ALIGNMENT_LEFT, c.size.x - 26, 21, 3, Color("#2b4a7a"))
			return
		var lines: Array = StockDrawer.wrap2(Palette.font_hand, sub, 19, c.size.x - 30)
		var y := 136.0
		for ln in lines.slice(0, 2):
			c.draw_string(Palette.font_hand, Vector2(16, y), str(ln), HORIZONTAL_ALIGNMENT_LEFT, c.size.x - 26, 19, Palette.INK_SOFT)
			y += 24.0)
	return c

func _visit(cid: String, pre: Dictionary = {}) -> void:
	var st := BL.cstate(cid)
	var prev_visit := _note_visit(cid)
	await _enter(cid)
	await get_tree().create_timer(0.3).timeout
	VN.begin()
	var greet: String = str(pre.greet) if pre.has("greet") else BL.line(cid, "greet", rng)
	# somebody sent them (word.gd): that's the first thing they say
	var hello := BL.WD.hello(cid)
	await _vn(cid, hello if hello != "" else greet, "laugh" if hello != "" else "smile")
	# rw10 round 2: now and then they remark on the mall's growing name (no dice: rng order unchanged)
	var wi := BL.is_walkin(cid)
	var mr := MS.mall_remark(cid, str(BL.walkin_def(cid).get("who", "")) if wi else "", wi)
	if mr != "" and hello == "":
		await _vn(cid, mr, "smile")
	elif wi and hello == "":
		# rw18: on a friend regular's word day, now and then a walk-in says who sent them (hash: no dice)
		var wr := RG.word_remark("%s@%d" % [cid, GameState.minute], GameState.day)
		if wr != "":
			await _vn(cid, wr, "smile")
		else:
			# a Close friend or Kindred spirit sent them (FR.send_remark, hash: no dice)
			var sr := BL.FRs.send_remark("%s@%d" % [cid, GameState.minute], GameState.day)
			if sr != "":
				await _vn(cid, sr, "smile")
	# rw3: a returning browser notices what's new, and what's still sitting there
	var rk := SA.remark(cid, prev_visit)
	if not rk.is_empty():
		var rit: Dictionary = GameState.get_item(str(rk[1]))
		var words := BL.item_words(str(rit.get("id", "")))
		var rl: Array = BL.lines_for(cid, str(rk[0]))
		if not rl.is_empty():
			await _vn(cid, BL.fill(str(rl[absi(("%s%d" % [cid, GameState.day]).hash()) % rl.size()]), words), "smile" if str(rk[0]) == "new_seen" else "thinking")
	# 0) rw8: they bought a Larkspur piece from you and have come to offer it back
	for lid in GameState.lark().chains().offers_at("booth", cid):
		await GameState.lark().chains().offer_scene(str(lid), self)
		VN.show_char(cid, "smile", "center")
	# 0b) rw18: a regular becoming a friend: a beat of their story, their request asked again, or their
	# small turn (a piece they've brought, a standing order). One a visit.
	if not wi:
		await _regular_moment(cid)
	# 1) a regular's request we can fill? (rw18 round 2: a personal one not on the visit they asked it, the
	# genuine piece first if you've two)
	var req = st.get("request", null)
	if typeof(req) == TYPE_DICTIONARY and not req.is_empty() and RG.handover_ok(cid, req):
		var personal0 := RG.is_story_req(req)
		var mu := RG.story_match_uid(req) if personal0 else BL.request_match_uid(req)
		var rs := BL.request_subs(req)
		if mu != "":
			await _vn(cid, BL.line(cid, "request_check", rng, rs), "thinking")
			var mi: Dictionary = GameState.get_item(mu)
			var card := _request_card(cid, req, "Their request", "yours: %s · %s" % [ItemDB.condition_label(mi).to_lower(), ItemDB.dirt_label(mi).to_lower()])
			var ch: int = await VN.ask("You've got one that fits the bill.", ["Hand it over — %s" % Palette.money_str(int(req.reward)), "Not yet, sorry"], "")
			card.dismiss()
			if ch == 0 and personal0 and not bool(GameState.get_item(mu).get("authentic", true)):
				# rw18 round 2: they know their own piece: a copy you didn't spot is caught here, kindly. No sale;
				# it's a known copy now, and their request stays open.
				GameState.get_item(mu)["repro_known"] = true
				VN.show_char(cid, "worried", "center")
				await _vn(cid, RG.copy_line(cid), "worried")
				BL.note("%s spotted a copy: marked in your stock" % BL.cname(cid), "story", "note")
				_refresh_all()
			elif ch == 0:
				var inst: Dictionary = GameState.get_item(mu)
				var s := BL.slot_of(mu)
				var personal := personal0
				var r := BL.fulfil_request(cid, mu)
				(report.fulfilled as Array).append({"cid": cid, "id": str(inst.id), "price": int(r.reward)})
				(report.sales as Array).append({"cid": cid, "id": str(inst.id), "price": int(r.reward), "paid": int(inst.get("paid", 0)), "request": true})
				if r.new_regular:
					(report.new_regulars as Array).append(cid)
				VN.show_char(cid, "laugh", "center")
				VN.hop(cid, 1.0)
				if personal:
					# rw18: their personal request: the last beat of their story, and a friend
					RG.complete(cid)
					await VN.play(RG.SCRIPT, "%s_3" % cid)
					VN.show_char(cid, "smile", "center")
					BL.note("%s is a friend now: %s" % [BL.cname(cid), str(RG.perk_line(cid).short)], "story", "star")
				else:
					await VN.say(cid, BL.line(cid, "request_done", rng, rs), "laugh")
				BL.note("Request filled: +%s" % Palette.money_str(int(r.reward)), "money", "coin")
				if s >= 0:
					_refresh_all()
				_refresh_shift_bar()
				await VN.finish()
				await _leave()
				return
			else:
				await _vn(cid, BL.line(cid, "request_wait", rng, rs), "neutral")
		elif BL.days_left(req) >= 0:
			await _vn(cid, BL.line(cid, "request_remind", rng, rs), "neutral")
	# 2) a collector spots a complete set on display
	var so: Dictionary = pre.so if pre.has("so") else BL.collector_set_offer(cid, rng)
	if not so.is_empty():
		var sw := BL.set_words(str(so.set_id))
		sw["price"] = Palette.money_str(int(so.price))
		var partial := bool(so.get("partial", false))
		if partial:
			await _vn(cid, "You've got %d pieces of the %s out. I'd take them together, %s for the lot." % [(so.uids as Array).size(), str(ItemDB.get_set(str(so.set_id)).get("name", "set")), sw.price], "thinking")
		else:
			await _vn(cid, BL.line(cid, "set_offer", rng, sw), "surprised")
		var ids: Array = []
		for u in so.uids:
			ids.append(str(GameState.get_item(str(u)).get("id", "")))
		var mult := float(so.price) / maxf(1.0, float(so.single))
		var card2 := PinCard.show_card(self, {"cid": cid, "header": "Part-set offer" if partial else "Whole-set offer", "ids": ids,
			"title": str(ItemDB.get_set(str(so.set_id)).get("name", "Set")),
			"lines": [("%d of %d pieces" % [ids.size(), (ItemDB.get_set(str(so.set_id)).get("pieces", []) as Array).size()]) if partial else "%d pieces, all together" % ids.size(), "singly ≈ %s" % Palette.money_str(int(so.single))],
			"money": int(so.price), "money_label": "%s offers" % BL.cname(cid),
			"foot": "×%.1f for selling them together" % mult if partial else ("×%.1f — a whole set is worth more than its parts, even to %s" % [mult, BL.cname(cid)] if BL.has_trait(cid, "knows_worth") else "×%.1f for keeping it whole" % mult)})
		var ch2: int = await VN.ask("Sold one by one, they'd fetch about %s." % Palette.money_str(int(so.single)), [("Sell them together — %s" if partial else "Sell the whole set — %s") % Palette.money_str(int(so.price)), "Hold out for the full set" if partial else "Keep it together for now"], "")
		card2.dismiss()
		if ch2 == 0:
			await VN.finish()
			_sell_set(cid, so)
			await _celebrate_set(so)
			VN.begin()
			await _vn(cid, "A good start on the set. I'll be hunting the rest myself now." if partial else BL.line(cid, "set_done", rng), "laugh")
			await VN.finish()
			await _leave()
			return
		else:
			await _vn(cid, BL.line(cid, "set_wait", rng), "thinking")
	await VN.finish()
	# 3) browse
	var ap: int = BL.appeal().score
	var pick: String = str(pre.pick) if pre.has("pick") else BL.pick_item(cid, rng, ap)
	if forced_picks.has(cid) and BL.slot_of(str(forced_picks[cid])) >= 0:
		pick = str(forced_picks[cid])
	await _browse(pick)
	if pick == "":
		VN.begin()
		# rw6: someone who bought from you in the last few days says so, instead of a shrug
		var sl := BL.sated_line(cid)
		var nothing := BL.line(cid, "nothing", rng)
		var w: Dictionary = BL.WD.tell(cid) if sl == "" and hello == "" else {}
		if not w.is_empty():
			(report.word as Array).append(w)
			nothing = str(w.text)
		await _vn(cid, sl if sl != "" else nothing, "smile" if sl != "" or not w.is_empty() else "neutral")
		await _maybe_request(cid)
		await VN.finish()
		await _leave()
		return
	var inst2: Dictionary = GameState.get_item(pick)
	var slot := BL.slot_of(pick)
	# The One: right kind, wrong condition
	if BL.has_trait(cid, "the_one") and BL.is_want(cid, inst2):
		var why := BL.the_one_problem(cid, inst2)
		if why != "":
			VN.begin()
			await _vn(cid, BL.line(cid, "not_the_one", rng, {"why": why}), "worried")
			await VN.finish()
			if items.has(slot):
				items[slot].lifted = 0.0
				items[slot].gaze = 0.0
			await _leave()
			return
	if items.has(slot):
		items[slot].gaze = 0.0
	var neg := BL.neg_start(cid, inst2, ap, rng)
	_cust.visible = false
	var hv := HaggleView.new()
	hv.setup(cid, inst2, neg, rng.randi())
	add_child(hv)
	var res: Dictionary = await hv.finished
	if _cust:
		_cust.visible = true
	if items.has(slot):
		items[slot].lifted = 0.0
	if str(res.get("outcome", "")) == "sold":
		var price := int(res.get("price", 0))
		if items.has(slot):
			items[slot].set_sold()
		var paid := int(inst2.get("paid", 0))
		var lot := BL.bundle(inst2)
		var r2: Dictionary
		if lot.is_empty():
			r2 = BL.record_sale(cid, inst2, price)
			(report.sales as Array).append({"cid": cid, "id": str(inst2.id), "price": price, "paid": paid})
		else:
			# a stack sold only as a set: all of it goes, noted piece by piece
			var key := str(ItemDB.get_def(str(inst2.id)).get("set_id", "")) if BL.bundle_factor(lot) >= 1.5 else "stack"
			r2 = BL.sell_bundle(cid, lot, price)
			for pc in r2.pieces:
				(report.sales as Array).append({"cid": cid, "id": pc.id, "price": pc.price, "paid": pc.paid, "set": key})
		_refresh_shift_bar()
		await get_tree().create_timer(0.6).timeout
		_refresh_all()
		if r2.new_regular:
			(report.new_regulars as Array).append(cid)
			VN.begin()
			VN.show_char(cid, "laugh", "center")
			BL.note("%s is now a regular!" % BL.cname(cid), "story", "star")
			await VN.say(cid, BL.line(cid, "new_regular", rng), "laugh")
			await _maybe_request(cid, true)
			await VN.finish()
		elif bool(st.regular):
			VN.begin()
			await _maybe_request(cid)
			await VN.finish()
	elif str(res.get("outcome", "")) == "walked":
		report.walkouts = int(report.walkouts) + 1
		if not wi:
			GameState.add_rel(cid, -1)
	await _leave()

func _browse(pick: String) -> void:
	var shown := BL.booth_uids()
	shown.shuffle()
	var looks: Array = []
	for u in shown:
		if u != pick and looks.size() < 2:
			looks.append(u)
	if pick != "":
		looks.append(pick)
	for u in looks:
		var s := BL.slot_of(u)
		if not items.has(s):
			continue
		if u == pick and stage.view_of_slot(s) >= 0:
			# they've gone over to it: lean in after them
			_lean_shift(stage.view_of_slot(s))
			await get_tree().create_timer(0.35).timeout
			if not items.has(s):
				continue
		var n: Node2D = items[s]
		n.stir()
		var tw := create_tween()
		tw.tween_property(n, "gaze", 1.0, 0.18)
		await get_tree().create_timer(0.55).timeout
		if not is_instance_valid(n):
			continue
		if u == pick:
			PSfx.play("pop", 1.05, -6)
			create_tween().tween_property(n, "lifted", 1.0, 0.3).set_trans(Tween.TRANS_BACK)
			await get_tree().create_timer(0.5).timeout
		else:
			create_tween().tween_property(n, "gaze", 0.0, 0.18)

## During a shift the camera follows the customer's eye (-1: the whole booth again).
func _lean_shift(v: int) -> void:
	stage.view = v
	_layout()

func _maybe_request(cid: String, force := false) -> void:
	var st := BL.cstate(cid)
	if not bool(st.regular):
		return
	# (rw18 round 2: a regular whose personal request ran out can ask for other things in between)
	var req = st.get("request", null)
	if typeof(req) == TYPE_DICTIONARY and not req.is_empty():
		return
	if not force and rng.randf() > 0.6:
		return
	var r := BL.make_request(cid, rng)
	if r.is_empty():
		return
	await _vn(cid, BL.line(cid, "request", rng, BL.request_subs(r)), "thinking")
	var card := _request_card(cid, r, "%s's request" % BL.cname(cid))
	var ch: int = await VN.ask("A standing order from a regular. Worth hunting for?", ["I'll find you one", "Can't promise anything"], "")
	card.dismiss()
	st.request = r
	(report.requests as Array).append({"cid": cid, "req": r})
	if ch == 0:
		GameState.add_rel(cid, 1)
		await _vn(cid, BL.line(cid, "request_yes", rng), "laugh")
	else:
		await _vn(cid, BL.line(cid, "request_no", rng), "neutral")
	BL.note("New request pinned to your board", "story", "note")
	_update_badges()

## rw18: a regular on the way to being a friend (autoload/regulars.gd): at most one of these a visit.
##   a beat of their story (1: a vignette; 2: their story and their personal request, pinned to the board),
##   their personal request asked again (it ran out), or a friend's small turn: a piece they've brought
##   for you to buy, or their standing order for a piece in your stockroom.
func _regular_moment(cid: String) -> void:
	if not RG.has(cid):
		return
	var b := RG.beat_due(cid)
	if b > 0:
		var held := GameState.begin_scene()
		RG.set_stage(cid, b)
		# rw18 round 2: a save from before the story piece was held back, where they already bought it from you:
		# beat 2 remembers that one (flag rg_had while it plays) and they're a friend now
		var had := b == 2 and RG.had_story(cid)
		if had:
			GameState.flags["rg_had"] = 1
		await VN.play(RG.SCRIPT, "%s_%d" % [cid, b])
		GameState.flags.erase("rg_had")
		VN.show_char(cid, "smile", "center")
		if had:
			RG.complete(cid, true)
			BL.note("%s is a friend now: %s" % [BL.cname(cid), str(RG.perk_line(cid).short)], "story", "star")
		elif b == 2:
			await _pin_personal(cid, "%s's request" % BL.cname(cid))
		else:
			BL.note("On first-name terms with %s · in your People pages" % BL.cname(cid), "story", "star")
		GameState.end_scene(held)
		return
	if RG.ask_again_due(cid):
		RG.rec(cid)["last"] = GameState.day
		await _vn(cid, RG.ask_again_line(cid), "thinking")
		await _pin_personal(cid, "%s, asking again" % BL.cname(cid))
		return
	if RG.brings_due(cid):
		var off := RG.bring_offer(cid)
		if off.is_empty():
			RG.decline_bring(cid)
			return
		var inst: Dictionary = off.inst
		await _vn(cid, str(RG.perk(cid).get("offer", "")), "smile")
		var card := PinCard.show_card(self, {"cid": cid, "header": "%s brought you this" % BL.cname(cid), "ids": [str(inst.id)],
			"title": str(ItemDB.get_def(str(inst.id)).get("name", "")),
			"lines": ["%s · %s" % [ItemDB.condition_label(inst), ItemDB.dirt_label(inst).to_lower()], "street value ~%s" % Palette.money_str(ItemDB.street_value(inst))],
			"money": int(off.price), "money_label": "Their price", "foot": "a friend's price: %d%% of street" % int(round(RG.BRING_SHARE * 100))})
		var can := GameState.money >= int(off.price)
		var opts: Array = [("Buy it — %s" % Palette.money_str(int(off.price))) if can else "Can't afford it today", "Not this time"]
		var ch: int = await VN.ask("Take what %s brought?" % BL.cname(cid), opts, "")
		card.dismiss()
		if ch == 0 and can and RG.buy_bring(cid, off):
			BL.note("Bought from %s: %s" % [BL.cname(cid), str(ItemDB.get_def(str(inst.id)).get("name", ""))], "money", "coin")
			await _vn(cid, "Good. It'll be happier with you.", "laugh")
			_update_badges()
		else:
			RG.decline_bring(cid)
			await _vn(cid, "Another time, then. I'll keep bringing them.", "smile")
		return
	var pick := RG.standing_pick(cid)
	if not pick.is_empty():
		var it: Dictionary = GameState.get_item(str(pick.uid))
		await _vn(cid, str(RG.perk(cid).get("ask", "")), "thinking")
		if bool(pick.get("copy", false)):
			# rw18 round 2: they judge what you bring out: a copy you didn't know about, caught and named
			RG.standing_copy(cid, pick)
			await _vn(cid, RG.copy_line(cid, str(it.id)), "worried")
			BL.note("%s spotted a copy in your stockroom: marked" % BL.cname(cid), "story", "note")
			return
		var card2 := PinCard.show_card(self, {"cid": cid, "header": "Their standing order", "ids": [str(it.id)],
			"title": str(ItemDB.get_def(str(it.id)).get("name", "")),
			"lines": ["from your stockroom", "street value ~%s" % Palette.money_str(int(pick.street))],
			"money": int(pick.price), "money_label": "%s pays" % BL.cname(cid), "foot": "your tag or street, the lower"})
		var ch2: int = await VN.ask("Sell %s from the back?" % BL.item_words(str(it.id)).get("the_item", "it"), ["Sell it — %s" % Palette.money_str(int(pick.price)), "Not that one"], "")
		card2.dismiss()
		if ch2 == 0 and RG.sell_standing(cid, pick):
			(report.sales as Array).append({"cid": cid, "id": str(it.id), "price": int(pick.price), "paid": int(it.get("paid", 0))})
			_refresh_shift_bar()
			BL.note("Standing order: +%s" % Palette.money_str(int(pick.price)), "money", "coin")
			await _vn(cid, "Thank you. That's exactly the sort of thing.", "laugh")
		else:
			RG.decline_standing(cid)
			await _vn(cid, "Fair enough. I'll ask again another week.", "smile")

## rw18: pins a regular's personal request to the board (beat 2, or asked again).
func _pin_personal(cid: String, header: String) -> void:
	var q := RG.ask_story(cid)
	if q.is_empty():
		return
	var card := _request_card(cid, q, header)
	var ch: int = await VN.ask("It matters to %s. Will you look?" % BL.cname(cid), ["I'll find you one", "I'll keep an eye out"], "")
	card.dismiss()
	(report.requests as Array).append({"cid": cid, "req": q})
	if ch == 0:
		GameState.add_rel(cid, 1)
	BL.note("%s's request pinned to your board" % BL.cname(cid), "story", "note")
	_update_badges()

## The index card pinned beside the choices: what they want, how good, the reward and the deadline.
func _request_card(cid: String, req: Dictionary, header: String, extra := "") -> CanvasLayer:
	var minc := int(req.get("min_condition", 70))
	var lines: Array = ["condition %d+ · dirt under %d" % [minc, int(req.get("max_dirt", 30))]]
	if extra != "":
		lines = [extra]
	var n := BL.days_left(req)
	var foot := "due %s · %s" % [Palette.weekday(int(req.deadline)), "today" if n <= 0 else ("tomorrow" if n == 1 else "%d days" % n)]
	return PinCard.show_card(self, {"cid": cid, "header": header, "ids": [str(req.id)],
		"title": str(ItemDB.get_def(str(req.id)).get("name", "")), "lines": lines,
		"money": int(req.reward), "money_label": "Reward", "foot": foot, "foot_bad": n <= 1})

func _sell_set(cid: String, so: Dictionary) -> void:
	var uids: Array = so.uids
	var total := 0
	var single := maxi(1, int(so.single))
	var price := int(so.price)
	for k in uids.size():
		var it: Dictionary = GameState.get_item(str(uids[k]))
		if it.is_empty():
			continue
		var share := int(round(float(ItemDB.market_value(it)) / single * price))
		if k == uids.size() - 1:
			share = price - total
		total += share
		var paid := int(it.get("paid", 0))
		var r := BL.record_sale(cid, it, share)
		(report.sales as Array).append({"cid": cid, "id": str(it.id), "price": share, "paid": paid, "set": str(so.set_id), "part": bool(so.get("partial", false))})
		if r.new_regular and not (report.new_regulars as Array).has(cid):
			(report.new_regulars as Array).append(cid)
	# rw10: a complete set sold whole counts toward the mall's standing (good trading)
	BL.DC.sold((report.sales as Array).slice(-uids.size()).map(func(x): return str(x.id)), price)
	if not bool(so.get("partial", false)):
		GameState.stats["sets_sold"] = int(GameState.stats.get("sets_sold", 0)) + 1
	_refresh_shift_bar()

func _celebrate_set(so: Dictionary) -> void:
	PSfx.play("chime")
	BL.note(("Pieces sold together: %s!" if so.get("partial", false) else "Complete set sold: %s!") % Palette.money_str(int(so.price)), "money", "star")
	for k in items:
		if items[k].uids.any(func(u): return (so.uids as Array).has(u)):
			items[k].set_sold()
			items[k].pop()
	await get_tree().create_timer(0.9).timeout
	_refresh_all()
