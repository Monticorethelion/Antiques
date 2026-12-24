extends Control
## SECOND CHANCES thrift store (P6) — Router key "venue_thrift". Ike Mendel's place: cheap, mostly junk,
## the odd sleeper. Walk the shop floor, then rummage the housewares gondola, flick through the clothes
## rack and dig through the bin (drag the junk out). Prices are fixed coloured stickers; on sale days one
## colour is half off, and on bag days Ike will stuff the small stuff into one bag for a flat $15.
## Spotting a sleeper gives you a jolt (with keen_eye they glint on the shelf). Pay at Ike's counter.
## Router params (optional): {"no_travel": true} skips the 30-minute drive.
## Dev hooks for shot scripts: stock, basket, view, views, open_station(), add_to_basket(), checkout().

const VenueGate := preload("res://scenes/hub/venue_gate.gd")
const Kit := preload("res://scenes/venues/thrift/p6_kit.gd")
const TData := preload("res://scenes/venues/thrift/thrift_data.gd")
const ShelfView := preload("res://scenes/venues/thrift/thrift_shelf_view.gd")
const RackView := preload("res://scenes/venues/thrift/thrift_rack_view.gd")
const FR := preload("res://autoload/friendship.gd")
const BinView := preload("res://scenes/venues/thrift/thrift_bin_view.gd")
const Thrill := preload("res://scenes/venues/thrift/p6_thrill.gd")
const Inspect := preload("res://scenes/venues/thrift/thrift_inspect.gd")
const Lookup := preload("res://scenes/venues/thrift/thrift_lookup.gd")
const Hotspot := preload("res://scenes/venues/thrift/p6_hotspot.gd")

const VR := preload("res://scenes/hub/venue_rhythm.gd")

const TRAVEL_MIN := 30

var stock: Dictionary = {}
var deal: Dictionary = {}
var basket: Array = []
var _tray_off := 0   # first basket piece shown in the tray
var station := "floor"
var view: Control
var rng := RandomNumberGenerator.new()
var busy := false
var _st: Dictionary = {}
var _visited: Dictionary = {}
var _top: TopBar
var _bg: TextureRect
var _floor: Control
var _spots: Array = []
var _stage: Control
var _hud: Control
var _nav: Dictionary = {}
var _tray: PaperPanel
var _tray_thumbs: HBoxContainer
var _tray_total: Label
var _tray_sub: Label
var _tray_deal: Label
var _checkout_b: BrassButton
var _closing := false
var bought_now: Array = []
var rhythm: Dictionary = {}   # VR.status("thrift"): new racks / picked over / settled
var _story_arrival := false   # a story beat played on the way in (Ike skips his rhythm line)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rng.seed = GameState.day * 101 + GameState.minute
	_st = Kit.state("p6_thrift")
	if int(_st.get("day", -1)) != GameState.day:
		_st.clear()
		_st["day"] = GameState.day
		_st["bought"] = []
	deal = TData.deal_for_day(GameState.day)
	VenueGate.note_trip("thrift")
	# rw5: the floor carries over between rack days (Tue, Fri); what you bought earlier stays bought
	stock = TData.floor_now()
	rhythm = VR.status("thrift")
	_bg = Kit.bg("res://art/backgrounds/thrift_store.svg")
	add_child(_bg)
	_floor = Control.new()
	Kit.full_rect(_floor)
	_floor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_floor)
	_stage = Control.new()
	Kit.full_rect(_stage)
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	_build_floor()
	_build_hud()
	_top = TopBar.new()
	_top.title = ""
	_top.show_back = true
	_top.back_pressed.connect(_on_back)
	add_child(_top)
	_refresh_tray()
	if GameState.minutes_left_today() <= 0:
		_closed()
		return
	# rw5 round 2: a story scene on arrival (Ike's cart, ...) has the floor to itself: no rhythm chat after
	_story_arrival = not VenueGate.SD.arrival_beat("thrift").is_empty()
	if await VenueGate.gate(self, "thrift", false):
		return
	if not Router.params.get("no_travel", false):
		GameState.advance_time(TRAVEL_MIN)
		_top.refresh()
	_start_closing_watch()
	_arrive()

# ------------------------------------------------------------------------------------------ arrival
func _arrive() -> void:
	busy = true
	await get_tree().create_timer(0.45).timeout
	PSfx.play("door_bell", 1.0, -4.0)
	VN.begin()
	VN.show_char("ike", "neutral", "center")
	if not GameState.flag("p6_met_ike"):
		GameState.set_flag("p6_met_ike")
		await VN.say("ike", "Welcome to Second Chances. I'm Ike. I run the place, which mostly means I sweep it.", "neutral")
		await VN.say("ike", "Rosalind's kin, huh? Best eye in the county. Worst parking.", "smile")
		await VN.say("ike", "Stickers are the price. I don't haggle. Colours mean something on sale days, and the dig bin's yours to wreck.", "neutral")
		await VN.say("ike", "And pick things up. Turn 'em over. Half of what looks good in here is a copy, and half the stickers are on the bottom.", "thinking")
	else:
		var g: Array = TData.GREET[rng.randi() % TData.GREET.size()]
		await VN.say("ike", g[0], g[1])
	var k := str(deal.kind)
	var line: String = TData.DEAL_LINES[k]
	if k == "color":
		line = line % str(deal.color)
	await VN.say("ike", line, "thinking" if k == "none" else "smile")
	# rw5: the floor's rhythm, in Ike's words
	var rl: Array = [] if _story_arrival else TData.rhythm_line(str(rhythm.get("kind", "")), GameState.day, rng)
	if not rl.is_empty():
		await VN.say("ike", str(rl[0]), str(rl[1]))
	await VN.finish()
	busy = false
	_check_time()

func _closed() -> void:
	busy = true
	await get_tree().create_timer(0.4).timeout
	VN.begin()
	VN.show_char("ike", "annoyed", "center")
	await VN.say("ike", "Sign says closed, friend. Same sign as yesterday. Come back in the morning.", "annoyed")
	await VN.finish()
	Router.goto("hub")

# ------------------------------------------------------------------------------------------ floor
func _build_floor() -> void:
	var spots := [
		["rack", Vector2(262, 330), "Clothes rack", "bag"],
		["shelves", Vector2(878, 392), "Housewares", "search"],
		["bin", Vector2(365, 528), "Dig bin", "sparkle"],   # the crate of toys by the door
		["ike", Vector2(640, 352), "Ike's counter", "speech"],
	]
	for s in spots:
		var h = Hotspot.new()
		h.caption = s[2]
		h.glyph = s[3]
		h.set_meta("at", s[1])
		h.pressed.connect(_on_spot.bind(s[0]))
		_floor.add_child(h)
		_spots.append(h)
	_place_spots()
	resized.connect(_place_spots)
	# today's deal: a hand-lettered sign taped to the wall
	var sign := DealSign.new()
	sign.text = TData.deal_text(deal)
	sign.kind = str(deal.kind)
	sign.color = TData.TAG_COLORS.get(str(deal.get("color", "yellow")), Palette.BRASS)
	sign.position = Vector2(24, 104)
	ScreenFit.to_left(sign)
	_floor.add_child(sign)
	# rw5: the floor's rhythm on a second card (new racks today / picked over / when the next racks go out)
	var rs := RhythmSign.new()
	rs.kind = str(rhythm.get("kind", ""))
	var nr: int = VR.next_rack_day(GameState.day)
	rs.next_txt = "tomorrow" if nr == GameState.day + 1 else Palette.weekday(nr)
	rs.since_txt = Palette.weekday(VR.rack_day(GameState.day))
	rs.position = Vector2(30, 216)
	ScreenFit.to_left(rs)
	_floor.add_child(rs)

## The markers follow the shelves and the bin they mark on every screen shape; one whose spot is cropped
## off the side of a tall screen waits at the edge, and none hides its name behind the buttons.
func _place_spots() -> void:
	var vs := get_viewport_rect().size
	for h in _spots:
		var p := ScreenFit.on_art(h.get_meta("at"), vs)
		h.position = Vector2(clampf(p.x, 88.0, vs.x - 88.0), minf(p.y, vs.y - 160.0)) - Vector2(80, 44)

func _on_spot(id: String) -> void:
	if busy:
		return
	if id == "ike":
		_talk_ike()
	else:
		open_station(id)

# ------------------------------------------------------------------------------------------ stations
func open_station(id: String) -> void:
	if id == station:
		return
	Kit.clear_toasts()
	if view:
		view.queue_free()
		view = null
	station = id
	_floor.visible = id == "floor"
	if id != "floor":
		var mins: int = TData.STATION_MIN[id] if not _visited.has(id) else 2
		_visited[id] = true
		GameState.advance_time(mins)
		_top.refresh()
		match id:
			"shelves":
				view = ShelfView.new()
			"rack":
				view = RackView.new()
			"bin":
				view = BinView.new()
		view.setup(_free(id), deal, GameState.day)
		if id == "shelves":
			view.sparse = str(rhythm.get("kind", "")) == "picked"
		view.item_tapped.connect(_on_item_tapped)
		if view.has_signal("time_spent"):
			view.time_spent.connect(func(m):
				GameState.advance_time(m)
				_top.refresh()
				_check_time())
		_stage.add_child(view)
		view.modulate.a = 0.0
		view.scale = Vector2.ONE if PatinaSettings.less_motion else Vector2(1.04, 1.04)
		view.pivot_offset = Vector2(640, 380)
		var tw := view.create_tween().set_parallel(true)
		tw.tween_property(view, "modulate:a", 1.0, 0.22)
		tw.tween_property(view, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		PSfx.play("whoosh", 1.2, -12.0)
		if id == "bin" and not GameState.flag("p6_bin_hint"):
			GameState.set_flag("p6_bin_hint")
			Toast.show_toast("Drag junk out of the bin to dig. A tap flicks it aside.", "info", "sparkle", 4.0)
	for k in _nav:
		(_nav[k] as BrassButton).variant = "teal" if k == id else "paper"
	_check_time()

func _free(st: String) -> Array:
	var out: Array = []
	for e in stock[st]:
		if not _in_basket(e):
			out.append(e)
	return out

func _in_basket(e: Dictionary) -> bool:
	for b in basket:
		if b.key == e.key:
			return true
	return false

func _on_item_tapped(e: Dictionary, _node: Control) -> void:
	if busy or _in_basket(e):
		return
	busy = true
	Kit.clear_toasts()
	GameState.specialist_peek(e.inst)   # an owned specialty reads the piece in your hands
	var act: String = await Inspect.present(e, deal)
	if act == "Into basket":
		add_to_basket(e)
	busy = false

func add_to_basket(e: Dictionary) -> void:
	if _in_basket(e):
		return
	basket.append(e)
	if view and view.has_method("remove_entry"):
		view.remove_entry(str(e.key))
	PSfx.play("pop", 1.3, -6.0)
	_refresh_tray(true)

# ------------------------------------------------------------------------------------------ HUD
func _build_hud() -> void:
	_hud = Control.new()
	Kit.full_rect(_hud)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hud)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.position = Vector2(14, 638)
	_hud.add_child(row)
	ScreenFit.to_bottom(row)
	ScreenFit.to_left(row)
	for s in [["floor", "Floor", "home"], ["shelves", "Shelves", ""], ["rack", "Rack", ""], ["bin", "Dig bin", ""]]:
		var b := BrassButton.make(s[1], "teal" if s[0] == "floor" else "paper", (138 if s[0] != "floor" else 150) - ScreenFit.squeeze(4, 30), 70)
		b.font_size = 20
		if s[2] != "":
			b.icon_name = s[2]
		b.pressed.connect(func():
			if not busy:
				open_station(s[0]))
		row.add_child(b)
		_nav[s[0]] = b
	_tray = PaperPanel.new()
	_tray.look = "card"
	_tray.padding = 12
	_tray.seed = 23
	_tray.position = Vector2(642, 604)
	_tray.custom_minimum_size = Vector2(626, 110)
	_tray.size = _tray.custom_minimum_size
	_hud.add_child(_tray)
	ScreenFit.to_bottom(_tray)
	ScreenFit.to_right(_tray)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	_tray.add_child(h)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 2)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(left)
	var hdr := HBoxContainer.new()
	left.add_child(hdr)
	_tray_total = Palette.label("", Palette.font_ui_black, 16, Palette.INK)
	hdr.add_child(_tray_total)
	_tray_deal = Palette.label("", Palette.font_hand, 19, Palette.ink(Palette.ROSE))
	_tray_deal.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tray_deal.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hdr.add_child(_tray_deal)
	_tray_thumbs = HBoxContainer.new()
	_tray_thumbs.add_theme_constant_override("separation", 4)
	_tray_thumbs.custom_minimum_size = Vector2(0, 58)
	left.add_child(_tray_thumbs)
	_tray_sub = Palette.label("", Palette.font_body_italic, 16, Palette.INK_SOFT)
	_tray_thumbs.add_child(_tray_sub)
	_checkout_b = BrassButton.make("Pay Ike", "money", 176, 76)
	_checkout_b.icon_name = "coin"
	_checkout_b.pressed.connect(func():
		if not busy:
			checkout())
	h.add_child(_checkout_b)

func _refresh_tray(bump := false) -> void:
	for c in _tray_thumbs.get_children():
		if c != _tray_sub:
			c.queue_free()
	var plan := TData.checkout_plan(basket, deal)
	_tray_deal.text = "Today: " + TData.deal_text(deal).to_lower()
	if basket.is_empty():
		_tray_total.text = "YOUR BASKET IS EMPTY"
		_tray_sub.text = "Pick things up to look closer. Shove the clutter aside."
		_tray_sub.visible = true
		_checkout_b.disabled = true
		_checkout_b.text = "Pay Ike"
		return
	_tray_sub.visible = false
	_tray_total.text = "BASKET · %d PIECE%s" % [basket.size(), "" if basket.size() == 1 else "S"]
	# up to 6 thumbs fit beside the pay button; a bigger basket pages 5 at a time
	var per := 6 if basket.size() <= 6 else 5
	if _tray_off >= basket.size():
		_tray_off = 0
	if basket.size() <= 6:
		_tray_off = 0
	# the pieces share the free room, so each takes a tap up to a finger's width
	var n := mini(basket.size(), per)
	var room := 416.0 if basket.size() <= 6 else 354.0   # (less the "+N" button)
	var slot_w := clampf((room - 4.0 * (n - 1)) / n, 58.0, FaceButton.TOUCH)
	for e in basket.slice(_tray_off, _tray_off + per):
		var slot := Control.new()
		slot.custom_minimum_size = Vector2(slot_w, 58)
		var f := Control.new()
		f.position.x = (slot_w - 58.0) * 0.5
		f.size = Vector2(58, 58)
		var bgc := Panel.new()
		bgc.add_theme_stylebox_override("panel", Palette.sb_flat(Palette.PAPER_LIGHT, Palette.PAPER_SHADE, 2, 8))
		bgc.size = Vector2(58, 58)
		bgc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		f.add_child(bgc)
		var a := ItemDB.make_art(e.inst, 64)
		a.custom_minimum_size = Vector2.ZERO
		a.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		a.offset_left = 2
		a.offset_top = 2
		a.offset_right = -2
		a.offset_bottom = -2
		f.add_child(a)
		var dot := ColorRect.new()
		dot.color = TData.TAG_COLORS[e.color]
		dot.size = Vector2(12, 12)
		dot.position = Vector2(44, 44)
		f.add_child(dot)
		# tap a piece in the basket to put it back on the shelf (tracker #10)
		var x := Control.new()
		x.size = Vector2(20, 20)
		x.position = Vector2(40, -4)
		x.draw.connect(func():
			x.draw_circle(Vector2(10, 10), 9.5, Palette.DANGER)
			x.draw_circle(Vector2(10, 10), 9.5, Palette.PAPER_LIGHT, false, 1.5, true)
			x.draw_line(Vector2(6, 6), Vector2(14, 14), Palette.PAPER_LIGHT, 2.2, true)
			x.draw_line(Vector2(14, 6), Vector2(6, 14), Palette.PAPER_LIGHT, 2.2, true))
		f.add_child(x)
		for ch in f.get_children():
			ch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		f.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(f)
		var hit := Control.new()
		hit.position.y = 66.0 - FaceButton.TOUCH   # up over the words above, a little below
		hit.size = Vector2(slot_w, FaceButton.TOUCH)
		hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		hit.tooltip_text = "Put back"
		hit.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed:
				ask_put_back(e))
		slot.add_child(hit)
		_tray_thumbs.add_child(slot)
		if bump and e == basket[-1]:
			f.pivot_offset = Vector2(29, 29)
			f.scale = Vector2(0.4, 0.4)
			f.create_tween().tween_property(f, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if basket.size() > 6:
		var rest := basket.size() - per
		var more := BrassButton.make("+%d" % rest, "paper", 58, 58)
		more.font_size = 18
		more.pressed.connect(func():
			if not busy:
				_tray_off = (_tray_off + per) % basket.size()
				_refresh_tray())
		_tray_thumbs.add_child(more)
	_checkout_b.disabled = false
	_checkout_b.text = "Pay $%d" % plan.total

# ------------------------------------------------------------------------------------------ Ike
func _talk_ike() -> void:
	busy = true
	VN.begin()
	VN.show_char("ike", "neutral", "center")
	var asked_tip := int(_st.get("tip_day", -1)) == GameState.day
	var opts: Array = ["Anything good come in?", "What's on sale today?", "How's business, Ike?", "Never mind"]
	var c: int = await VN.ask("Ike looks up from a crossword. \"Yeah?\"", opts, "ike")
	match c:
		0:
			if asked_tip:
				await VN.say("ike", str(TData.TIPS[rng.randi() % TData.TIPS.size()]), "thinking")
			else:
				_st["tip_day"] = GameState.day
				var r := RandomNumberGenerator.new()
				r.seed = GameState.day * 7 + 1
				await VN.say("ike", "Hm.", "thinking")
				await VN.say("ike", TData.stock_tip(stock, r), "neutral")
				GameState.advance_time(5)
		1:
			var k := str(deal.kind)
			var line: String = TData.DEAL_LINES[k]
			if k == "color":
				line = line % str(deal.color)
			await VN.say("ike", line, "neutral")
		2:
			var lines := [
				["Slow. Then a bus tour comes through and everybody wants a lamp shaped like a fish.", "laugh"],
				["Rent's up, donations are up, my knees are down. Net zero.", "annoyed"],
				["Since your aunt passed? Quieter. She used to argue with me about everything. I miss it.", "worried"],
			]
			var l: Array = lines[GameState.day % lines.size()]
			await VN.say("ike", l[0], l[1])
	await VN.finish()
	_top.refresh()
	busy = false
	_check_time()

func checkout() -> void:
	if basket.is_empty():
		return
	busy = true
	VN.begin()
	VN.show_char("ike", "neutral", "center")
	while true:
		var plan := TData.checkout_plan(basket, deal)
		var total: int = plan.total
		var use_bag := false
		if not (plan.bag as Array).is_empty():
			var c: int = await VN.ask("Ike shakes out a paper bag. \"Bag day. I'll put %d of the small ones in here for $%d flat. Saves you $%d.\"" % [plan.bag.size(), TData.BAG_PRICE, plan.bag_saves],
				["Fill the bag ($%d total)" % plan.total, "Ring them up one by one ($%d)" % plan.plain_total], "ike")
			use_bag = c == 0
			total = plan.total if use_bag else plan.plain_total
		if GameState.money < total:
			VN.show_char("ike", "worried", "center")
			var c2: int = await VN.ask("Ike squints at the till. \"You're $%d short, friend.\"" % (total - GameState.money),
				["Put the priciest piece back", "Put it all back"], "ike")
			if c2 == 1:
				_return_all()
				await VN.say("ike", "No harm done. It'll all still be here. Probably.", "neutral")
				break
			var worst: Dictionary = basket[0]
			for e in basket:
				if TData.effective_price(e, deal) > TData.effective_price(worst, deal):
					worst = e
			_return(worst)
			if basket.is_empty():
				break
			continue
		# pay
		var parts := {}
		if use_bag:
			var bag_sum := 0
			for e in plan.bag:
				bag_sum += int(e.price)
			# a dollar each and the rest by sticker, rounded as it adds up, so the shares make BAG_PRICE exactly
			var rest: int = TData.BAG_PRICE - plan.bag.size()
			var upto := 0
			for e in plan.bag:
				var before := roundi(float(upto) / bag_sum * rest)
				upto += int(e.price)
				parts[e.key] = 1 + roundi(float(upto) / bag_sum * rest) - before
		var any_sleeper := false
		bought_now = basket.duplicate()
		for e in basket:
			var p: int = parts.get(e.key, TData.effective_price(e, deal))
			if not GameState.spend(p, "Second Chances: " + str(ItemDB.get_def(str(e.inst.id)).get("name", ""))):
				continue
			e.inst["paid"] = p
			e.inst["source"] = "thrift"
			GameState.add_item(e.inst)
			ItemDB.record_price(str(e.inst.id), p, "thrift")
			TData.take(e)
			(stock[e.station] as Array).erase(e)
			any_sleeper = any_sleeper or bool(e.get("lure", false))
		PSfx.play("coin", 1.0, -4.0)
		var n := basket.size()
		basket.clear()
		_refresh_tray()
		if any_sleeper and rng.randf() < 0.7:
			VN.show_char("ike", "thinking", "center")
			await VN.say("ike", str(TData.SLEEPER_LINES[rng.randi() % TData.SLEEPER_LINES.size()]), "thinking")
		else:
			var l: Array = TData.CHECKOUT_LINES[rng.randi() % TData.CHECKOUT_LINES.size()]
			VN.show_char("ike", l[1], "center")
			await VN.say("ike", l[0], l[1])
		if int(_st.get("rel_day", -1)) != GameState.day:
			_st["rel_day"] = GameState.day
			# rw12: friendship warmth only (rel() isn't moved by shopping), a few days a week
			FR.add_small("ike", "thrift", "shopped at Second Chances")
		GameState.advance_time(5)
		GameState.autosave("thrift checkout")
		break
	await VN.finish()
	if not bought_now.is_empty():
		await _look_up(bought_now)
		bought_now = []
	_top.refresh()
	busy = false
	if not _closing:
		_check_time()

## Out in the lot: look up what you bought. A sleeper whose mark you actually read gets the thrill.
func _look_up(list: Array) -> void:
	Kit.clear_toasts()
	var best: Dictionary = {}
	for e in list:
		if Lookup.verdict(e).kind == "win":
			if best.is_empty() or ItemDB.market_value(e.inst) > ItemDB.market_value(best.inst):
				best = e
	if not best.is_empty():
		var th = Thrill.play(get_tree(), Rect2(size * 0.5 - Vector2(80, 110), Vector2(160, 160)), best.inst, int(best.inst.get("paid", 0)))
		await th.done
	await Lookup.present(list, "Head home" if _closing else "Back inside")

## Tap a basket thumbnail: offer to put that piece back where it came from.
func ask_put_back(e: Dictionary) -> void:
	if busy or not _in_basket(e):
		return
	var nm := str(ItemDB.get_def(str(e.inst.id)).get("name", "this piece"))
	var ok: bool = await ConfirmDialog.ask("Put it back?", "[b]%s[/b] (%s) goes back where you found it." % [nm, Palette.money_str(TData.effective_price(e, deal))], "Put back", "Keep it")
	if ok and _in_basket(e):
		PSfx.play("pop", 0.9, -6.0)
		_return(e)

func _return(e: Dictionary) -> void:
	basket.erase(e)
	_reopen_view()
	_refresh_tray()

func _return_all() -> void:
	basket.clear()
	_reopen_view()
	_refresh_tray()

func _reopen_view() -> void:
	if station != "floor":
		var s := station
		station = "floor"
		_visited[s] = true
		open_station(s)

# ------------------------------------------------------------------------------------------ leaving / time
func _check_time() -> void:
	if _closing or busy:
		return
	if GameState.minutes_left_today() <= 0:
		_closing = true
		busy = true
		VN.begin()
		VN.show_char("ike", "annoyed", "center")
		await VN.say("ike", TData.CLOSING, "annoyed")
		await VN.finish()
		busy = false
		if not basket.is_empty():
			await checkout()
		Router.goto("hub")

## Closing time is enforced while you browse (not only after an action): a heads-up half an hour
## before, then the owner calls time, rings up the basket and sends you home.
var _closing_warned := false
func _start_closing_watch() -> void:
	var t := Timer.new()
	t.wait_time = 0.5
	t.autostart = true
	t.timeout.connect(_closing_tick)
	add_child(t)

func _closing_tick() -> void:
	var left := GameState.minutes_left_today()
	if left <= 30 and left > 0 and not _closing_warned:
		_closing_warned = true
		Toast.show_toast("Second Chances closes at 9 PM: %d minutes left." % left, "info", "clock", 3.5)
	if left <= 0 and not VN.active and get_tree().get_nodes_in_group("patina_modal").is_empty():
		_check_time()

func _on_back() -> void:
	if busy:
		return
	if station != "floor":
		open_station("floor")
		return
	if not basket.is_empty():
		busy = true
		var ok: bool = await ConfirmDialog.ask("Leave the basket?", "Ike will put %d piece%s back where you found them." % [basket.size(), "" if basket.size() == 1 else "s"], "Leave", "Stay")
		busy = false
		if not ok:
			return
	Router.goto("hub")

# ------------------------------------------------------------------------------------------ widgets
class RhythmSign extends Control:
	## rw5: when the racks went out, pinned under the deal sign.
	var kind := ""
	var next_txt := ""
	var since_txt := ""

	func _init() -> void:
		size = Vector2(270, 72)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		rotation = 0.02

	func _draw() -> void:
		var r := Rect2(0, 0, 262, 64)
		var head := "RACKS OUT %s" % since_txt.to_upper()
		var line := "new racks %s" % next_txt
		var col := Palette.WOOD
		match kind:
			"rack":
				head = "NEW RACKS TODAY"
				line = "fresh in this morning!"
				col = Palette.TEAL
			"picked":
				head = "PICKED OVER"
				line = "new racks %s" % next_txt
				col = Palette.ROSE.darkened(0.1)
		Palette.draw_paper(self, r, 91, Palette.PAPER_LIGHT, {"shadow": 4.0})
		draw_rect(Rect2(0, 0, 262, 8), col)
		draw_circle(Vector2(131, 4), 6, Palette.BRASS_DARK)
		draw_circle(Vector2(131, 4), 3.5, Palette.BRASS_LIGHT)
		draw_string(Palette.font_ui_black, Vector2(16, 30), head, HORIZONTAL_ALIGNMENT_LEFT, 200, 16, col.darkened(0.15))
		draw_string(Palette.font_hand, Vector2(16, 55), line, HORIZONTAL_ALIGNMENT_LEFT, 236, 23, Palette.INK)
		if kind == "picked":
			# a pencilled empty hanger: the good stuff's gone
			var o := Vector2(230, 30)
			draw_arc(o + Vector2(0, -12), 5, PI, TAU * 0.9, 10, Color(Palette.INK, 0.6), 2.0, true)
			draw_polyline(PackedVector2Array([o + Vector2(0, -7), o + Vector2(-18, 8), o + Vector2(18, 8), o + Vector2(0, -7)]), Color(Palette.INK, 0.6), 2.0, true)

class DealSign extends Control:
	## Today's deal, hand-lettered on a sheet of paper taped to the wall.
	var text := ""
	var kind := "none"
	var color := Color("#e8c44a")

	func _init() -> void:
		size = Vector2(300, 110)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		rotation = -0.03

	func _draw() -> void:
		var r := Rect2(0, 0, 290, 100)
		Palette.draw_paper(self, r, 77, Palette.PAPER_LIGHT, {"shadow": 5.0})
		draw_rect(Rect2(110, -8, 70, 18), Color(1, 1, 1, 0.55))
		draw_string(Palette.font_ui_black, Vector2(18, 30), "TODAY AT SECOND CHANCES", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.INK_SOFT)
		var x := 18.0
		if kind == "color":
			draw_circle(Vector2(40, 64), 20, color.darkened(0.25))
			draw_circle(Vector2(40, 64), 18, color)
			draw_string(Palette.font_hand, Vector2(30, 73), "½", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Palette.INK)
			x = 70.0
		elif kind == "bag":
			draw_colored_polygon(PackedVector2Array([Vector2(24, 48), Vector2(56, 48), Vector2(60, 88), Vector2(20, 88)]), Color("#c9a26e"))
			draw_polyline(PackedVector2Array([Vector2(24, 48), Vector2(56, 48), Vector2(60, 88), Vector2(20, 88), Vector2(24, 48)]), Palette.INK, 2.5)
			draw_line(Vector2(24, 54), Vector2(56, 54), Color(Palette.INK, 0.4), 2)
			x = 70.0
		draw_string(Palette.font_hand, Vector2(x, 76), text.to_lower(), HORIZONTAL_ALIGNMENT_LEFT, 290 - x - 8, 30, Palette.ink(Palette.ROSE))
