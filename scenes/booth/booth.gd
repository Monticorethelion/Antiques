extends Control
## The Booth (P7): curate your display, price tags, booth appeal, open for a shift of customers who
## browse and haggle (VN conversations), regulars' requests, Swapline selling, end-of-shift report.
##
## Router params (all optional): {"swapline": true} opens the phone, {"requests": true} the board,
##   {"open": true} starts a shift straight away.
## rw2: "Leave Dot in charge" (dot_toggle.gd, under the appeal card) lets Dot sell at the tag while
##   you're away (dot_minder.gd); her "While you were out" ledger (dot_ledger.gd) shows on arrival.
##   GameState.tending_booth is true while you run a shift, so she never minds those minutes.
## Public helpers used by tests/shots: place(uid, slot), select_stock(uid), open_price(uid),
##   open_swapline(), open_requests(), start_shift(visitors := []), close_early().

const BL := preload("res://scenes/booth/booth_logic.gd")
const SW := preload("res://scenes/booth/swapline_market.gd")
const BoothItem := preload("res://scenes/booth/booth_item.gd")
const StockDrawer := preload("res://scenes/booth/stock_drawer.gd")
const AppealCard := preload("res://scenes/booth/appeal_card.gd")
const PriceSheet := preload("res://scenes/booth/price_sheet.gd")
const GF := preload("res://autoload/gifts.gd")
const SetAside := preload("res://scenes/hub/set_aside.gd")
const HaggleView := preload("res://scenes/booth/haggle_view.gd")
const RequestsBoard := preload("res://scenes/booth/requests_board.gd")
const SwaplinePhone := preload("res://scenes/booth/swapline_phone.gd")
const ShiftReport := preload("res://scenes/booth/shift_report.gd")
const AppealTips := preload("res://scenes/booth/appeal_tips.gd")
const PinCard := preload("res://scenes/booth/pin_card.gd")
const Dress := preload("res://scenes/booth/booth_dressing.gd")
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

const DRAWER_RECT := Rect2(1010, 96, 262, 534)
const DRAG_START := 14.0

var mode := "curate"            # curate | shift
var bg: TextureRect
var slot_layer: Control
var item_layer: Control
var fx_layer: Control
var dress_back: Control         # appeal-reactive set dressing behind the stock (string lights)
var dress_front: Control        # ...and in front of it (lace edging, set cards)
var dress: Dictionary = {}      # what the current appeal earns: {lace, lights, sets:[{name,n,pos,row}]}
var items := {}                 # slot -> BoothItem
var drawer: StockDrawer
var appeal_card: AppealCard
var top_bar: TopBar
var bottom_bar: Control
var shift_bar: Control
var btn_requests: BrassButton
var btn_swapline: BrassButton
var btn_open: BrassButton
var btn_expand: BrassButton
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
var _asking_open := false   # today's crowd booked for the current shift (rw1)
var _takings_l: Label
var _visitors_l: Label
var _cust: VNPortrait
var _cust_card: Control
# drag state
var _press := false
var _press_pos := Vector2.ZERO
var _press_uid := ""
var _press_from := ""          # "drawer" | "slot"
var _press_slot := -1
var _dragging := false
var _ghost: TextureRect
var _hover_slot := -1
var _scrolling := false
var _last_y := 0.0
var _phone = null
var _listed_n := -1
## Test/shot hook: cid -> uid a visiting customer will pick up (if it's still on show).
var forced_picks := {}

func _ready() -> void:
	rng.seed = GameState.day * 1009 + GameState.minute
	BL.register_cast()
	BL.ensure_booth()
	_build()
	_refresh_all(true)
	var gone := BL.expire_requests()
	SW.catch_up()
	GameState.time_changed.connect(_on_time)
	GameState.inventory_changed.connect(_on_inventory)
	_update_badges()
	await get_tree().process_frame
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
	bg = TextureRect.new()
	bg.texture = load("res://art/backgrounds/booth.svg")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	slot_layer = Control.new()
	slot_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	slot_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot_layer.draw.connect(_draw_slots)
	add_child(slot_layer)
	dress_back = Control.new()
	dress_back.set_anchors_preset(Control.PRESET_FULL_RECT)
	dress_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dress_back.draw.connect(_draw_dress_back)
	add_child(dress_back)
	item_layer = Control.new()
	item_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	item_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(item_layer)
	dress_front = Control.new()
	dress_front.set_anchors_preset(Control.PRESET_FULL_RECT)
	dress_front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dress_front.draw.connect(_draw_dress_front)
	add_child(dress_front)
	fx_layer = Control.new()
	fx_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	fx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fx_layer)
	# left: appeal card
	appeal_card = AppealCard.new()
	appeal_card.position = Vector2(14, 100)
	appeal_card.size = Vector2(184, 406)
	appeal_card.tapped.connect(_show_appeal_tips)
	add_child(appeal_card)
	# "rent more space" lives OFF the display, on a brass plate under the appeal card
	btn_expand = BrassButton.make("More space", "wood", 184, 66)
	btn_expand.icon_name = "plus"
	btn_expand.font_size = 19
	btn_expand.position = Vector2(14, 520)
	btn_expand.pressed.connect(func(): _offer_expand(GameState.booth.size()))
	add_child(btn_expand)
	# rw2: leave Dot in charge while you're out (sells at the tag only, takes a cut)
	dot_toggle = DotToggle.new()
	dot_toggle.position = Vector2(10, 596)
	dot_toggle.toggled_dot.connect(_on_dot_toggled)
	add_child(dot_toggle)
	# right: stockroom
	drawer = StockDrawer.new()
	drawer.position = DRAWER_RECT.position
	drawer.size = DRAWER_RECT.size
	add_child(drawer)
	drawer.fill_pressed.connect(fill_shelves)
	drawer.rotate_pressed.connect(rotate_stale)
	drawer.refill_pressed.connect(fill_shelves)
	drawer.fill_pressed_filter_changed.connect(func(): drawer.fill_btn.disabled = _fillable().is_empty())
	# bottom bar
	bottom_bar = HBoxContainer.new()
	bottom_bar.position = Vector2(210, 634)
	bottom_bar.size = Vector2(794, 78)
	(bottom_bar as HBoxContainer).add_theme_constant_override("separation", 14)
	(bottom_bar as HBoxContainer).alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(bottom_bar)
	btn_requests = BrassButton.make("Requests", "wood", 210, 70)
	btn_requests.icon_name = "note"
	btn_requests.pressed.connect(open_requests)
	btn_swapline = BrassButton.make("Swapline", "rose", 210, 70)
	btn_swapline.icon_name = "tag"
	btn_swapline.pressed.connect(open_swapline)
	btn_open = BrassButton.make("Open the booth", "money", 330, 70)
	btn_open.icon_name = "play"
	btn_open.font_size = 23
	btn_open.pressed.connect(func(): open_up())
	for b in [btn_requests, btn_swapline, btn_open]:
		bottom_bar.add_child(b)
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

func _build_shift_bar() -> void:
	shift_bar = Control.new()
	shift_bar.position = Vector2(210, 634)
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
	_takings_l = Palette.label("$0", Palette.font_title_black, 30, Palette.MONEY)
	_takings_l.position = Vector2(388, 6)
	card.add_child(_takings_l)
	_visitors_l = Palette.label("", Palette.font_ui_semibold, 14, Palette.INK_SOFT)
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
	c.draw_string(Palette.font_ui_black, Vector2(0, 14), "UNTIL %s" % Palette.time_str(_shift_end), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Palette.INK_SOFT)
	var r := Rect2(0, 24, c.size.x, 14)
	Palette.draw_round_rect(c, r, 7, Color(Palette.INK, 0.12), Color(Palette.INK, 0.5), 1.5)
	if f > 0.01:
		Palette.draw_round_rect(c, Rect2(r.position, Vector2(r.size.x * f, r.size.y)), 7, Palette.TEAL)
	c.draw_string(Palette.font_hand, Vector2(0, 58), Palette.time_str(GameState.minute), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Palette.INK)

# =============================================================================================
# refresh
# =============================================================================================
func _refresh_all(instant := false) -> void:
	# rw3: what's just gone up is a new arrival; what's come down starts resting
	DM.stamp_shelf(GameState.day)
	for k in items:
		items[k].queue_free()
	items.clear()
	for i in GameState.booth.size():
		var u := str(GameState.booth[i])
		if u == "" or i >= BL.SLOTS.size():
			continue
		var it: Dictionary = GameState.get_item(u)
		if it.is_empty():
			ST.remove(u)
			continue
		var si := i
		if not BL.slot_accepts(i, it):
			# legacy/preset placement that doesn't fit: move it somewhere it does
			si = _free_slot_for(it)
			if si < 0:
				ST.clear(i)
				continue
			ST.swap(i, si)
		if not items.has(si):
			_add_item_node(si, it)
	# back-to-front: peg hooks, top shelf, middle shelf, table back row, table front row
	var order: Array = items.keys()
	order.sort_custom(func(a, b): return int(BL.SLOTS[a].layer) < int(BL.SLOTS[b].layer) or (int(BL.SLOTS[a].layer) == int(BL.SLOTS[b].layer) and int(BL.SLOTS[a].x) < int(BL.SLOTS[b].x)))
	for k in order.size():
		item_layer.move_child(items[order[k]], k)
	# rw3: the refill offer after resting stale stock stands while there are gaps it can fill
	var gaps := refill_count()
	if gaps == 0:
		_refill_offer = false
	drawer.refill_n = gaps
	drawer.refresh()
	drawer.fill_btn.disabled = _fillable().is_empty()
	appeal_card.refresh(instant)
	slot_layer.queue_redraw()
	_dress_refresh()
	_update_badges()

func _dress_refresh() -> void:
	dress = Dress.compute()
	dress_back.queue_redraw()
	dress_front.queue_redraw()

func _draw_dress_back() -> void:
	Dress.draw_back(dress_back, dress, Time.get_ticks_msec() / 1000.0)

func _draw_dress_front() -> void:
	Dress.draw_front(dress_front, dress, Time.get_ticks_msec() / 1000.0)

func _add_item_node(i: int, it: Dictionary) -> BoothItem:
	BL.auto_tag(it)
	var n := BoothItem.new()
	n.setup(i, it)
	item_layer.add_child(n)
	items[i] = n
	return n

## Stock that could go on show right now (not displayed, listed or on the bench, and a spot fits it).
func _fillable() -> Array:
	var out: Array = []
	var held := BL.reserved_for_requests()
	for it in GameState.inventory:
		var u := str(it.get("uid", ""))
		if BL.slot_of(u) >= 0 or BL.is_listed(u) or BL.on_bench(u) or held.has(u) or GameState.not_for_sale(it):
			continue
		if int(it.get("condition", 100)) < StockDrawer.fill_min_condition():
			continue
		if SA.is_stale(it):
			continue
		if BL.best_free_slot(it) >= 0 or BL.stack_slot(it) >= 0:
			out.append(u)
	return out

## What "Fill the shelves" would put out right now, without moving anything: {placed: [[slot, uid]],
## held: pieces kept back for requests, stacked: how many go on a stack instead of an open spot (the
## spares, once nothing open fits them), resting: stale pieces left to rest, fresh: how many of the
## placed pieces go up as new arrivals}. Set pieces first so they land side by side, then pieces that
## go up as new arrivals (rw3), then the most valuable. Each goes to the spot that suits it best.
func _fill_plan() -> Dictionary:
	var cand: Array = []
	var held := BL.reserved_for_requests()
	var n_held := 0
	var n_resting := 0
	for it in GameState.inventory:
		var u := str(it.get("uid", ""))
		if BL.slot_of(u) >= 0 or BL.is_listed(u) or BL.on_bench(u) or GameState.not_for_sale(it):
			continue
		if held.has(u):
			n_held += 1
			continue
		if int(it.get("condition", 100)) < StockDrawer.fill_min_condition():
			continue
		# rw3: a stale piece just taken down to rest stays down (it would go back up stale)
		if SA.is_stale(it):
			n_resting += 1
			continue
		# the one-tap fill never puts Rosalind's Larkspur pieces (or other story keepsakes) up for sale;
		# you can still shelve one by hand if you really mean to
		if bool(it.get("story", false)) or str(it.get("id", "")).begins_with("larkspur_"):
			continue
		cand.append(it)
	cand.sort_custom(func(a, b):
		var sa := 0 if ["", "null"].has(str(ItemDB.get_def(str(a.id)).get("set_id", ""))) else 1
		var sb := 0 if ["", "null"].has(str(ItemDB.get_def(str(b.id)).get("set_id", ""))) else 1
		if sa != sb:
			return sa > sb
		var na := 1 if SA.would_be_new(a) else 0
		var nb := 1 if SA.would_be_new(b) else 0
		if na != nb:
			return na > nb
		return ItemDB.market_value(a) > ItemDB.market_value(b))
	var saved := GameState.booth.duplicate()
	var saved_st := ST.all().duplicate(true)
	var n_stacked := 0
	var placed: Array = []
	var fresh := 0
	for it in cand:
		var i := BL.best_free_slot(it)
		if i >= 0:
			GameState.booth[i] = str(it.uid)
		else:
			i = BL.stack_slot(it)
			if i < 0 or not ST.add(i, str(it.uid)):
				continue
			n_stacked += 1
		placed.append([i, str(it.uid)])
		if SA.would_be_new(it):
			fresh += 1
	for i in saved.size():
		GameState.booth[i] = saved[i]
	ST.restore(saved_st)
	return {"placed": placed, "stacked": n_stacked, "held": n_held, "resting": n_resting, "fresh": fresh}

## "Fill the shelves": dress every open spot from the stockroom (see _fill_plan).
func fill_shelves() -> void:
	if _blocked():
		return
	_refill_offer = false
	var plan := _fill_plan()
	var n_held := int(plan.held)
	var n := 0
	for pl in plan.placed:
		var it: Dictionary = GameState.get_item(str(pl[1]))
		if str(GameState.booth[int(pl[0])]) == "":
			GameState.booth[int(pl[0])] = str(pl[1])
		else:
			ST.add(int(pl[0]), str(pl[1]))
		BL.auto_tag(it)
		n += 1
	if n == 0:
		BL.note("Nothing in the stockroom fits the open spots." + (" (Pieces kept for requests stay put.)" if n_held > 0 else "")
			+ (" (Stale pieces are resting.)" if int(plan.resting) > 0 else ""), "info")
		_refresh_all()
		return
	set_selected("")
	_refresh_all()
	for k in items:
		items[k].pop()
	PSfx.play("chime", 1.0, -6)
	var fresh := int(plan.fresh)
	if fresh > 0 and fresh == n:
		BL.note("Put out %d new arrival%s. Tap any of them to adjust its tag." % [n, "" if n == 1 else "s"], "good", "sparkle")
	elif fresh > 0:
		BL.note("Put out %d pieces, %d new arrival%s. Tap any of them to adjust its tag." % [n, fresh, "" if fresh == 1 else "s"], "good", "sparkle")
	else:
		BL.note("Put out %d piece%s — tap any of them to adjust its tag." % [n, "" if n == 1 else "s"], "good", "sparkle")
	if n_held > 0:
		BL.note("Kept %d piece%s back for your regulars' requests." % [n_held, "" if n_held == 1 else "s"], "story", "note")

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
## after SA.REST_DAYS days it counts as a new arrival again; Fill the shelves leaves it be till then.
## Then the drawer offers to fill the gaps with fresh stock in one tap.
func rotate_stale(from_tips := false) -> void:
	if mode != "curate" or (_blocked() and not from_tips):
		return
	var n := SA.rotate_stale()
	if n == 0:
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

func _free_slot_for(it: Dictionary) -> int:
	return BL.best_free_slot(it)

func _update_badges() -> void:
	# counts ride on little badges so the buttons never change width (the bar can't reflow)
	var nreq := BL.active_requests().size()
	_set_badge(btn_requests, str(nreq) if nreq > 0 else "", Palette.ROSE)
	var un := SW.unread_count()
	var nl := SW.active().size()
	_set_badge(btn_swapline, ("%d new" % un) if un > 0 else (str(nl) if nl > 0 else ""), Palette.DANGER if un > 0 else Palette.TEAL)
	if btn_expand:
		var more := GameState.booth.size() < BL.MAX_SLOTS
		btn_expand.visible = mode == "curate" and more
		_set_badge(btn_expand, Palette.money_str(expand_cost()) if more else "", Palette.BRASS_DARK)
	var left := GameState.minutes_left_today()
	btn_open.disabled = left < 30 or mode != "curate"
	btn_open.text = "Open the booth" if left >= 30 else "Mall's closing"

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
			var w := maxf(28.0, Palette.font_ui_black.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 16.0)
			var r := Rect2(bd.size.x - w, 0, w, 28)
			bd.draw_rect(Rect2(r.position + Vector2(1, 3), r.size), Color(0, 0, 0, 0.0))
			Palette.draw_round_rect(bd, r.grow(1), 14, Color(0, 0, 0, 0.25))
			Palette.draw_round_rect(bd, r, 14, c, Palette.PAPER_LIGHT, 2)
			bd.draw_string(Palette.font_ui_black, Vector2(r.position.x, 20), t, HORIZONTAL_ALIGNMENT_CENTER, w, 15, Palette.PAPER_LIGHT))
		b.add_child(bd)
	bd.size = Vector2(b.custom_minimum_size.x + 10, 30)
	bd.position = Vector2(0, -12)
	bd.set_meta("t", txt)
	bd.set_meta("c", col)
	bd.queue_redraw()

func _on_inventory() -> void:
	if mode == "curate" and is_inside_tree():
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
		await VN.say("dot", "Good. Off you go, then. The switch is down by the appeal card if you change your mind.", "laugh")
	else:
		await VN.say("dot", "Suit yourself. The switch is down by the appeal card when you want me.", "neutral")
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
	# leaving mid-shift (app closed, scene changed): you're not behind the counter any more
	if mode == "shift":
		GameState.tending_booth = false

func _on_back() -> void:
	if mode == "shift":
		close_early()
		return
	Router.goto("hub")

# =============================================================================================
# slots drawing
# =============================================================================================
func _draw_slots() -> void:
	var c := slot_layer
	var drag_it: Dictionary = GameState.get_item(_press_uid) if _dragging else {}
	var sel_it: Dictionary = GameState.get_item(selected_uid) if selected_uid != "" else {}
	var t := Time.get_ticks_msec() / 1000.0
	var cap := GameState.booth.size()
	for i in BL.SLOTS.size():
		if i >= cap:
			# the next spot to rent is a faint dashed "ghost" footprint — empty by definition, so it
			# never sits on stock. The priced offer itself lives on the brass plate under the appeal card.
			if i == cap and mode == "curate" and i < BL.MAX_SLOTS and not _dragging:
				var gr := BL.slot_rect(i).grow(-6)
				_dashed_rect(c, gr, Color(Palette.PAPER_LIGHT, 0.28 + 0.1 * sin(t * 2.0)), 2.0)
				c.draw_circle(gr.get_center(), 13, Color(Palette.BRASS, 0.55))
				PIcons.draw(c, "plus", gr.get_center(), 13, Color(Palette.INK, 0.6))
			continue
		var filled := str(GameState.booth[i]) != ""
		# (while you drag a piece, or have one selected, the displays it would stack on light up too)
		var moving := _press_uid if _dragging else selected_uid
		var joins: bool = filled and moving != "" and not ST.uids_at(i).has(moving) and BL.can_stack(i, GameState.get_item(moving))
		if filled and not joins and not (_dragging and _press_from == "slot" and _press_slot == i):
			continue
		# Empty spots are invisible while you just look at the booth (a half-stocked booth reads as
		# intentional); they light up only while a piece is being dragged or is selected.
		var ok := false
		if _dragging:
			ok = BL.slot_accepts(i, drag_it)
		elif not sel_it.is_empty():
			ok = BL.slot_accepts(i, sel_it)
			if not ok:
				continue
		else:
			continue
		var r := BL.slot_rect(i).grow(-4)
		var col := Color(Palette.GLOW, 0.75) if ok else Color(Palette.DANGER, 0.3)
		var wdt := 3.0
		if _dragging and i == _hover_slot:
			col = Color(Palette.MONEY.lightened(0.3), 0.95) if ok else Color(Palette.DANGER, 0.85)
			wdt = 4.5
			c.draw_rect(r, Color(col, 0.16))
		elif not _dragging:
			col = Color(Palette.GLOW, 0.55 + 0.3 * sin(t * 4.0))
		_dashed_rect(c, r, col, wdt)
		if not _dragging:
			c.draw_circle(r.get_center(), 11, Color(col, col.a * 0.6))
			PIcons.draw(c, "plus", r.get_center(), 13, Color(Palette.INK, 0.45))

func _dashed_rect(c: CanvasItem, r: Rect2, col: Color, w: float) -> void:
	var pts := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]
	for k in 4:
		var a: Vector2 = pts[k]
		var b: Vector2 = pts[k + 1]
		var L := a.distance_to(b)
		var n := int(L / 14.0)
		for j in n:
			if j % 2 == 0:
				c.draw_line(a.lerp(b, float(j) / n), a.lerp(b, float(j + 1) / n), col, w, true)

func _process(_d: float) -> void:
	if _dragging or selected_uid != "":
		slot_layer.queue_redraw()
	if bool(dress.get("lights", false)):
		dress_back.queue_redraw()
	if _phone != null:
		var nl := SW.active().size()
		if nl != _listed_n:
			_listed_n = nl
			drawer.refresh()
			drawer.fill_btn.disabled = _fillable().is_empty()
			_update_badges()

# =============================================================================================
# input: drag from the stockroom / between slots, taps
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

func _on_down(p: Vector2) -> void:
	_press = false
	_press_uid = ""
	_scrolling = false
	if drawer.contains(p):
		var u := drawer.tile_at(p)
		_press = true
		_press_pos = p
		_last_y = p.y
		_press_from = "drawer"
		_press_uid = u
		return
	var s := _slot_at(p)
	if s >= 0 and s < GameState.booth.size() and str(GameState.booth[s]) != "":
		_press = true
		_press_pos = p
		_press_from = "slot"
		_press_slot = s
		_press_uid = str(GameState.booth[s])
		return
	if s >= 0:
		# empty / locked slot tap
		_press = true
		_press_pos = p
		_press_from = "empty"
		_press_slot = s

func _on_move(p: Vector2, rel: Vector2) -> void:
	if _dragging:
		_ghost.position = p - _ghost.size * 0.5 - Vector2(0, 30)
		_hover_slot = _slot_at(p, true)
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
	elif _press_from == "slot":
		if d.length() >= DRAG_START:
			_begin_drag(p)

func _begin_drag(p: Vector2) -> void:
	var it: Dictionary = GameState.get_item(_press_uid)
	if it.is_empty():
		return
	var why := ""
	if BL.is_listed(_press_uid):
		why = "It's listed on Swapline — delist it first."
	elif BL.on_bench(_press_uid):
		why = "It's still on the workshop bench."
	if why != "":
		_press = false
		BL.note(why, "bad")
		return
	_dragging = true
	for ch in _ghost.get_children():
		ch.queue_free()
	var lot := BL.bundle(it)
	if lot.is_empty():
		_ghost.texture = ItemDB.thumb(str(it.id), 128)
		ItemDB.apply_look(_ghost, it)
	else:
		# a stack sold only as a set moves as one
		_ghost.texture = null
		_ghost.material = null
		_ghost.add_child(StackArt.fit(lot, 120))
	_ghost.visible = true
	_ghost.position = p - _ghost.size * 0.5 - Vector2(0, 30)
	_ghost.scale = Vector2(0.6, 0.6)
	create_tween().tween_property(_ghost, "scale", Vector2(1.05, 1.05), 0.15).set_trans(Tween.TRANS_BACK)
	if _press_from == "slot" and items.has(_press_slot):
		items[_press_slot].dim = true
	PSfx.play("pop", 1.1, -6)
	set_selected("")
	get_viewport().set_input_as_handled()

func _on_up(p: Vector2) -> void:
	if not _press:
		return
	_press = false
	if _dragging:
		_dragging = false
		_ghost.visible = false
		var s := _slot_at(p, true)
		if _press_from == "slot" and items.has(_press_slot):
			items[_press_slot].dim = false
		if drawer.contains(p) and _press_from == "slot":
			take_down(_press_uid, true)
		elif s >= 0:
			place(_press_uid, s)
		_hover_slot = -1
		slot_layer.queue_redraw()
		get_viewport().set_input_as_handled()
		return
	if _scrolling:
		_scrolling = false
		return
	# taps
	match _press_from:
		"drawer":
			if _press_uid != "":
				_tap_stock(_press_uid)
		"slot":
			open_price(_press_uid)
		"empty":
			_tap_empty_slot(_press_slot)

func _slot_at(p: Vector2, generous := false) -> int:
	var best := -1
	var bd := 1e9
	for i in BL.SLOTS.size():
		if i > GameState.booth.size() or (i == GameState.booth.size() and (generous or mode != "curate")):
			continue
		var r := BL.slot_rect(i)
		if generous:
			r = r.grow(18)
		if items.has(i):
			r = r.merge(items[i].hit_rect())
		if r.has_point(p):
			var dd := p.distance_to(r.get_center())
			if dd < bd:
				bd = dd
				best = i
	return best

# =============================================================================================
# placing & pricing
# =============================================================================================
func place(uid: String, s: int) -> bool:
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
	if s >= GameState.booth.size():
		_tap_empty_slot(s)
		return false
	if not BL.slot_accepts(s, it):
		BL.note(BL.slot_reason(s, it), "bad")
		PSfx.play("error")
		return false
	var from := BL.slot_of(uid)
	if from == s:
		return true
	var there := ST.uids_at(s)
	# what's moving: the piece, or everything in a stack that's sold only as a set
	var moving := ST.lot(uid)
	if moving.is_empty():
		moving = [uid]
	var joins := not there.is_empty() and ST.group_for(ST.ids_of(there + moving)) != ""
	if str(BL.SLOTS[s].kind) == "peg" and (joins or moving.size() > 1):
		BL.note("Nothing stacks on a hook. Use a shelf or the table.", "bad")
		PSfx.play("error")
		return false
	for u in moving:
		if not BL.slot_accepts(s, GameState.get_item(str(u))):
			BL.note(BL.slot_reason(s, GameState.get_item(str(u))), "bad")
			PSfx.play("error")
			return false
	if joins:
		return _stack_up(s, moving, there)
	if there.size() > 1 and ST.full_for(there, it):
		BL.note("That stack's as big as it goes.", "bad")
		PSfx.play("error")
		return false
	if from < 0:
		# out of the stockroom: whatever was there goes back
		ST.clear(s)
		GameState.booth[s] = uid
	elif moving.size() == ST.uids_at(from).size():
		# swap if what's there fits where this one came from
		for u in there:
			if not BL.slot_accepts(from, GameState.get_item(str(u))) or (there.size() > 1 and str(BL.SLOTS[from].kind) == "peg"):
				BL.note("Those two won't swap — the other piece doesn't fit there.", "bad")
				return false
		ST.swap(from, s)
	elif there.is_empty():
		ST.remove(uid)
		GameState.booth[s] = uid
	else:
		BL.note("Something's already there. Clear a spot for it first.", "bad")
		PSfx.play("error")
		return false
	BL.auto_tag(it)
	_refresh_all()
	if items.has(s):
		items[s].pop()
	PSfx.play("pop", 0.95, -4)
	return true

## Puts pieces on top of what's on a spot (they go together: place has checked).
func _stack_up(s: int, moving: Array, there: Array) -> bool:
	for u in moving:
		ST.add(s, str(u))
		BL.auto_tag(GameState.get_item(str(u)))
	_refresh_all()
	if items.has(s):
		items[s].pop()
	PSfx.play("pop", 0.95, -4)
	if there.size() == 1:
		BL.note("Stacked. Tap it to choose: sell as a set only, or one at a time.", "good", "sparkle", 3.5)
	return true

## `lot`: if the piece is the face of a stack sold only as a set, the whole stack comes down.
func take_down(uid: String, lot := false) -> void:
	var s := BL.slot_of(uid)
	if s < 0:
		return
	if lot and not ST.lot(uid).is_empty():
		ST.clear(s)
	else:
		ST.remove(uid)
	PSfx.play("page")
	_refresh_all()

func set_selected(uid: String) -> void:
	selected_uid = uid
	drawer.set_selected(uid)
	slot_layer.queue_redraw()

func select_stock(uid: String) -> void:
	set_selected(uid)

func _tap_stock(uid: String) -> void:
	if BL.slot_of(uid) >= 0:
		open_price(uid)
		return
	if selected_uid == uid:
		open_price(uid)
		return
	set_selected(uid)
	PSfx.play("click", 1.2, -8)
	var it: Dictionary = GameState.get_item(uid)
	if _free_slot_for(it) < 0 and not BL.is_listed(uid) and BL.stack_slot(it) < 0:
		BL.note("No free spot that fits it — take something down first.", "info")

func _tap_empty_slot(s: int) -> void:
	if s >= GameState.booth.size():
		_offer_expand(s)
		return
	if selected_uid != "":
		var u := selected_uid
		if place(u, s):
			set_selected("")

func expand_cost() -> int:
	return 120 + 60 * maxi(0, GameState.booth_size - 8 - int(GameState.flags.get("bonus_booth_applied", 0)))

func _offer_expand(s: int) -> void:
	if s != GameState.booth.size() or s >= BL.MAX_SLOTS:
		BL.note("Unlock the spots in order — tap \"More space\" under the appeal card.", "info")
		return
	var cost := expand_cost()
	var where: String = {"shelf_mid": "middle shelf", "table": "display table", "shelf_top": "top shelf", "peg": "pegboard (a hook for something that hangs)"}.get(str(BL.SLOTS[s].kind), "booth")
	if await ConfirmDialog.ask("More display space?", "Dot can let you have another spot on the [b]%s[/b] for a one-off [b]%s[/b]. More stock on show, more for customers to fall for." % [where, Palette.money_str(cost)], "Rent it · %s" % Palette.money_str(cost), "Not now", "money"):
		if GameState.spend(cost, "Booth expansion"):
			GameState.booth_size += 1
			BL.ensure_booth()
			_refresh_all()
			BL.note("New display spot unlocked!", "good", "sparkle")
		else:
			BL.note("Not enough cash for that yet.", "bad")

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
	var can := _free_slot_for(it) >= 0 and not BL.is_listed(uid) and not BL.on_bench(uid)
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
			var j := _free_slot_for(it)
			if j >= 0:
				place(uid, j)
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
	_dress_refresh()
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
	# Dot settles whatever she minded up to now, then you're behind the counter yourself (rw2)
	GameState.dot_catch_up(true)
	GameState.tending_booth = true
	mode = "shift"
	set_selected("")
	_close_req = false
	_shift_start = GameState.minute
	_shift_end = mini(GameState.minute + BL.SHIFT_MINUTES, GameState.DAY_END)
	_booked = false
	var ap: int = BL.appeal().score
	# how busy the mall is right now (rw1)
	var crowd: Array = BL.crowd_note(_shift_start, _shift_end)
	var expect := BL.expected_visitors(ap, _shift_start, maxi(_shift_end, _shift_start + 30))
	if visitors.is_empty():
		# the planned roster; the day's crowd is booked at closing with who actually came (_book_crowd)
		visitors = BL.shift_visitors(rng, ap, false)
	# rw8: a regular who has a Larkspur piece you sold them comes by to offer it back (once a day)
	for cid in GameState.lark().chains().booth_callers():
		if not visitors.has(cid) and BL.available(str(cid)):
			visitors.insert(mini(1, visitors.size()), cid)
	var cn := str(crowd[0])
	var about := "About %d browser%s expected." % [maxi(1, roundi(expect)), "" if roundi(expect) == 1 else "s"]
	BL.note(about if cn == "" else cn + " " + about, str(crowd[1]) if cn != "" else "info", "clock", 3.4)
	report = {"start": _shift_start, "end": _shift_end, "sales": [], "visitors": [], "new_regulars": [],
		"requests": [], "fulfilled": [], "money0": GameState.money, "appeal": ap, "walkouts": 0, "day": GameState.day}
	_update_badges()
	# UI swap: stockroom + buttons slide away, the OPEN strip comes up
	var tw := create_tween().set_parallel(true)
	tw.tween_property(drawer, "position:x", 1300.0, 0.35).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(bottom_bar, "modulate:a", 0.0, 0.2)
	tw.tween_property(dot_toggle, "modulate:a", 0.0, 0.2)
	shift_bar.visible = true
	shift_bar.modulate.a = 0.0
	tw.tween_property(shift_bar, "modulate:a", 1.0, 0.3).set_delay(0.15)
	bottom_bar.visible = true
	slot_layer.queue_redraw()
	await tw.finished
	bottom_bar.visible = false
	dot_toggle.visible = false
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
## leaves the rest of the crowd for later) and only the people who actually came in.
func _book_crowd() -> void:
	if _booked:
		return
	_booked = true
	BL.record_shift(int(report.get("day", GameState.day)), _shift_start, mini(GameState.minute, _shift_end), report.get("visitors", []))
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
	sign.position = Vector2(640 - 190 - 50, -330)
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
	tw.parallel().tween_property(sign, "rotation", 0.06, 0.3)
	tw.tween_property(sign, "rotation", -0.04, 0.35).set_trans(Tween.TRANS_SINE)
	tw.tween_property(sign, "rotation", 0.015, 0.35).set_trans(Tween.TRANS_SINE)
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
	_shift_progress.queue_redraw()

func _end_shift() -> void:
	var m := ShiftReport.new()
	m.report = report
	PModal.root_add(m)
	var res = await m.closed
	mode = "curate"
	GameState.autosave("shift")
	shift_bar.visible = false
	bottom_bar.visible = true
	bottom_bar.modulate.a = 1.0
	dot_toggle.visible = true
	dot_toggle.modulate.a = 1.0
	drawer.position.x = DRAWER_RECT.position.x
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
	_cust.base_y = 720.0 + 110.0 - _cust.size.y
	_cust.base_x = 1320.0
	_cust.position = Vector2(1320, _cust.base_y)
	_cust.set_focus("neutral", true)
	var tw := create_tween()
	tw.tween_property(_cust, "base_x", 915.0, 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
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
	c.set_facing(1.0)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(c, "base_x", 1340.0, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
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
	c.position = Vector2(1018, 98)
	c.size = Vector2(250, 150)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var known := BL.traits_known(cid)
	var favs: Array = d.get("favourites", [])
	c.draw.connect(func():
		Palette.draw_paper(c, Rect2(Vector2.ZERO, c.size), 5 + cid.length(), Palette.PAPER, {"amp": 2.0})
		var col := BL.ccolor(cid)
		c.draw_rect(Rect2(0, 0, 6, c.size.y), col)
		c.draw_string(Palette.font_title_bold, Vector2(16, 32), str(d.get("full_name", BL.cname(cid))), HORIZONTAL_ALIGNMENT_LEFT, c.size.x - 24, 21, Palette.INK)
		c.draw_string(Palette.font_ui_semibold, Vector2(16, 52), StockDrawer.fit(Palette.font_ui_semibold, str(d.get("who", "")), 13, c.size.x - 26), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Palette.INK_SOFT)
		var y := 78.0
		if known:
			var x := 16.0
			for t in d.get("traits", []):
				var nm := str(BL.TRAITS[t].name)
				var w := Palette.font_ui_bold.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 16
				if x + w > c.size.x - 8:
					x = 16.0
					y += 24.0
				Palette.draw_round_rect(c, Rect2(x, y - 15, w, 21), 10, Color(col, 0.16), Color(col, 0.7), 1.2)
				c.draw_string(Palette.font_ui_bold, Vector2(x + 8, y), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Palette.INK)
				x += w + 6
		else:
			c.draw_string(Palette.font_hand, Vector2(16, y), "New face — who are they?", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Palette.INK_SOFT)
		y += 28.0
		var ft := "Likes: " + ", ".join(favs.map(func(f): return ItemDB.category_label(str(f))))
		c.draw_string(Palette.font_hand, Vector2(16, y), StockDrawer.fit(Palette.font_hand, ft, 18, c.size.x - 26), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Palette.TEAL.darkened(0.2))
		var sty: Array = BL.styles_for(cid)
		if known and not sty.is_empty():
			var stt := "Taste: " + ", ".join(sty.map(func(f): return ItemDB.style_label(str(f))))
			c.draw_string(Palette.font_hand, Vector2(16, minf(y + 22.0, c.size.y - 8.0)), StockDrawer.fit(Palette.font_hand, stt, 18, c.size.x - 26), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Palette.ROSE.darkened(0.2))
		if bool(st.regular):
			c.draw_set_transform(Vector2(c.size.x - 52, 24), -0.18, Vector2.ONE)
			Palette.draw_round_rect(c, Rect2(-44, -13, 88, 26), 4, Color(0, 0, 0, 0), Color(Palette.DANGER, 0.8), 2.5)
			c.draw_string(Palette.font_ui_black, Vector2(-44, 6), "REGULAR", HORIZONTAL_ALIGNMENT_CENTER, 88, 14, Color(Palette.DANGER, 0.85))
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
	if pick == "" and BL.sated_line(cid) == "":
		return {"looker": true}
	return {"so": {}, "pick": pick, "greet": greet}

## Books a visit (the shift bar's count, the report, the customer's record).
func _note_visit(cid: String) -> int:
	var st := BL.cstate(cid)
	st.visits = int(st.visits) + 1
	var prev_visit := int(st.get("last_visit", -1))
	st["last_visit"] = GameState.day
	(report.visitors as Array).append(cid)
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
	var slip := _lookers_slip(cids, head, "%s had a look round. Nothing caught their eye." % who)
	slip.modulate.a = 0.0
	fx_layer.add_child(slip)
	PSfx.play("door_bell", 1.1, -8.0)
	var tw := create_tween()
	tw.tween_property(slip, "modulate:a", 1.0, 0.25)
	await _browse("")
	await get_tree().create_timer(0.9).timeout
	if not is_instance_valid(slip):
		return
	var tw2 := create_tween()
	tw2.tween_property(slip, "modulate:a", 0.0, 0.3)
	await tw2.finished
	slip.queue_free()

func _lookers_slip(cids: Array, head: String, sub: String) -> Control:
	var c := Control.new()
	c.name = "LookersSlip"
	c.position = Vector2(966, 250)
	c.size = Vector2(300, 196)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var faces: Array = []
	for k in mini(cids.size(), LOOKERS_MAX):
		var f := TextureRect.new()
		f.texture = RequestsBoard.face_texture(str(cids[k]))
		f.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		f.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		f.size = Vector2(58, 58)
		f.position = Vector2(18 + k * 66, 50)
		f.modulate = Color(0.85, 0.82, 0.8)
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
	await _vn(cid, str(pre.greet) if pre.has("greet") else BL.line(cid, "greet", rng), "smile")
	# rw10 round 2: now and then they remark on the mall's growing name (no dice: rng order unchanged)
	var wi := BL.is_walkin(cid)
	var mr := MS.mall_remark(cid, str(BL.walkin_def(cid).get("who", "")) if wi else "", wi)
	if mr != "":
		await _vn(cid, mr, "smile")
	elif wi:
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
			"foot": ("×%.1f — a whole set is worth more than its parts, even to %s" % [mult, BL.cname(cid)]) if BL.has_trait(cid, "knows_worth") else ("×%.1f for selling them together" if partial else "×%.1f for keeping it whole") % mult})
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
		await _vn(cid, sl if sl != "" else BL.line(cid, "nothing", rng), "smile" if sl != "" else "neutral")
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
		var n: BoothItem = items[s]
		var tw := create_tween()
		tw.tween_property(n, "gaze", 1.0, 0.18)
		await get_tree().create_timer(0.55).timeout
		if u == pick:
			PSfx.play("pop", 1.05, -6)
			create_tween().tween_property(n, "lifted", 1.0, 0.3).set_trans(Tween.TRANS_BACK)
			await get_tree().create_timer(0.5).timeout
		else:
			create_tween().tween_property(n, "gaze", 0.0, 0.18)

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
		(report.sales as Array).append({"cid": cid, "id": str(it.id), "price": share, "paid": paid, "set": str(so.set_id)})
		if r.new_regular and not (report.new_regulars as Array).has(cid):
			(report.new_regulars as Array).append(cid)
	# rw10: a complete set sold whole counts toward the mall's standing (good trading)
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
