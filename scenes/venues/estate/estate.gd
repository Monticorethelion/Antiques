extends Control
## POP-UP ESTATE SALE (P5) — Router key "venue_estate".
## Marisol Vega opens up a late neighbour's home. She tells you about the family (their stories ride along
## on the items as provenance), you choose how early to show up, then browse 2-3 rooms of tagged pieces
## while other shoppers drift around and snap things up in real time. Fill a basket, haggle at Marisol's
## table (patience meter, family pieces with high floors, bundle deals), and head home with a summary card.
## Router params (optional): {"no_travel": true} skips the 60-minute drive.
## Dev hooks for shot scripts: room_views, current_room, basket, snatch_speed, haggle, go_room(), checkout().

const VenueGate := preload("res://scenes/hub/venue_gate.gd")
const EData := preload("res://scenes/venues/estate/estate_data.gd")
const RoomView := preload("res://scenes/venues/estate/room_view.gd")
const HaggleView := preload("res://scenes/venues/estate/haggle_view.gd")
const HaulSummary := preload("res://scenes/venues/auction/haul_summary.gd")
const AData := preload("res://scenes/venues/auction/auction_data.gd")
const FR := preload("res://autoload/friendship.gd")

const TRAVEL_MIN := 60
const MOVE_MIN := 5
const ASK_MIN := 3
const CHECKOUT_MIN := 10

var fam: Dictionary = {}
var stock: Dictionary = {}
var rooms: Array = []
var room_views: Dictionary = {}
var current_room := ""
var basket: Array = []
var bought: Array = []
var bought_values: Dictionary = {}
var paid_total := 0
var notes: Array = []
var snatched: Array = []
var snatch_speed := 1.0          # >1 = shoppers move faster (tests / strolling in late)
var snatch_enabled := true
var haggle: Control
var arrival := "line"            # line | stroll | early
var start_abs := 0
var _snatch_t := 6.0
var _snatch_max := 6.0
var _clock_t := 0.0
var _crowd_pulse := 0.0
var _crowd_base := 0.2
var _browsing := false
var _leaving := false
var _top: TopBar
var _stage: Control
var _hud: Control
var _room_btns: Dictionary = {}
var _basket_l: Label
var _basket_sub: Label
var _checkout_btn: BrassButton
var _thumbs: HBoxContainer
var _fam_card: Control
var rng := RandomNumberGenerator.new()

signal phase_changed(phase: String)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Palette.NIGHT
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var front := TextureRect.new()
	front.texture = load("res://art/backgrounds/estate_house.svg")
	front.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	front.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	front.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(front)
	_stage = Control.new()
	_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	_top = TopBar.new()
	_top.title = ""
	_top.show_back = true
	_top.back_pressed.connect(_on_back)
	add_child(_top)
	rng.seed = GameState.day * 977 + 5
	fam = EData.family_for_day(GameState.day)
	VenueGate.note_trip("estate")
	stock = EData.stock(GameState.day, fam)
	# rw17: what Marisol held for you on preview day isn't out on the floor
	load("res://autoload/favours.gd").estate_filter(stock, GameState.day)
	# nor what you bought here earlier today (the app was closed in the middle of the sale)
	var mine := _bought_today()
	stock.all = (stock.all as Array).filter(func(e): return not mine.has(int(e.eid)))
	for rid in stock.rooms:
		stock.rooms[rid] = (stock.rooms[rid] as Array).filter(func(e): return not mine.has(int(e.eid)))
	start_abs = GameState.abs_minute()
	# closed (no sale today / night / already done) or the story's Reyes sale takes over
	if await VenueGate.gate(self, "estate"):
		return
	if not Router.params.get("no_travel", false):
		GameState.advance_time(TRAVEL_MIN)
		_top.refresh()
	_intro()

## The eids of what you've bought at today's sale, kept in the save.
func _bought_today() -> Array:
	var s = GameState.flags.get("p5_estate_bought", null)
	if not s is Dictionary or int(s.get("day", -1)) != GameState.day:
		s = {"day": GameState.day, "eids": []}
		GameState.flags["p5_estate_bought"] = s
	return s.eids

# ------------------------------------------------------------------------------------------- intro
func _intro() -> void:
	await get_tree().create_timer(0.5).timeout
	VN.begin()
	VN.show_char("marisol", "smile", "center")
	if not GameState.flag("p5_met_marisol_estate"):
		GameState.set_flag("p5_met_marisol_estate")
		await VN.say("marisol", "You came! Rosalind used to beat me to the front of every line in this county. Welcome to the circuit, hon.", "laugh")
	await VN.say("marisol", "This is %s. %s %s" % [fam.house, fam.who, fam.life], "smile")
	await VN.say("marisol", "(%s.) %s" % [fam.years, fam.heir], "thinking")
	await VN.say("marisol", "So be gentle with the tags, and if something speaks to you, ask me about it. I know where most of it came from.", "smile")
	# rw8: Marisol's word on the Reyes creamer (her family, her cousin Inés): what's next for it, and a way back
	await GameState.lark().chains().venue_offers("estate", self)
	# rw9: the sketchbook hunt: Ruth Bellweather's box (on a Bellweather day, or kept back for you)
	await GameState.lark().chains().vivian().estate_find(self)
	var opts: Array = []
	if GameState.has_perk("early_bird"):
		opts.append("Knock on the side door (Early Bird)")
	elif FR.perk_next("marisol"):
		# rw13: you spent an hour helping her price a room: the side door's yours at her next sale
		opts.append("Knock on the side door (Marisol said to)")
	opts.append("Get in line early (wait an hour)")
	opts.append("Stroll in when it opens")
	var c: int = await VN.ask("Doors open at nine. There's already a line of folding chairs on the lawn.", opts, "")
	var pick: String = opts[c]
	if pick.begins_with("Knock"):
		arrival = "early"
		if pick.contains("Marisol said"):
			FR.perk_use("marisol")
		await VN.say("marisol", "Oh, it's you. Get in here before anyone sees. First pick of the house, and you didn't hear it from me.", "laugh")
		GameState.add_rel("marisol", 1, "knocked at the side door", "shop")
	elif pick.begins_with("Get in line"):
		arrival = "line"
		GameState.advance_time(60)
		_top.refresh()
		await VN.say("marisol", "An hour on a lawn chair with a thermos. That's dedication. You're first through the door.", "smile")
	else:
		arrival = "stroll"
		await VN.say("marisol", "The early birds already went through like locusts, hon. But there's plenty left, if you're quick.", "worried")
	await VN.finish()
	_open_house()

func _closed_today() -> void:
	await get_tree().create_timer(0.4).timeout
	VN.begin()
	VN.show_char("marisol", "smile", "center")
	await VN.say("marisol", "We're all packed up here, hon. What's left goes to the church rummage. Come find me at the next one.", "smile")
	await VN.finish()
	Router.goto("hub")

# ------------------------------------------------------------------------------------------- browsing
func _open_house() -> void:
	if stock.all.is_empty():
		_wrap_up()
		return
	rooms = []
	for rid in EData.ROOM_ORDER:
		if stock.rooms.has(rid) and not (stock.rooms[rid] as Array).is_empty():
			rooms.append(rid)
	# the attic only opens on bigger sales
	if rooms.size() > 2 and GameState.day % 3 == 1:
		rooms.erase("attic")
	var crowd: int = {"early": 1, "line": 2, "stroll": 3}[arrival]
	_crowd_base = {"early": 0.05, "line": 0.2, "stroll": 0.4}[arrival]
	match arrival:
		"stroll":
			snatch_speed *= 1.45
			# a few things are already gone when you walk in
			var pool: Array = _free_entries()
			pool.shuffle()
			for i in mini(3, pool.size() - 6):
				pool[i].state = "sold"
				snatched.append(pool[i])
		"early":
			_snatch_t = 22.0
			_snatch_max = 22.0
		_:
			_snatch_t = 11.0
			_snatch_max = 11.0
	for rid in rooms:
		var rv = RoomView.new()
		rv.setup(rid, stock.rooms[rid], crowd + (1 if rid == "parlour" else 0))
		rv.visible = false
		rv.item_tapped.connect(_on_item_tapped)
		rv.snatch_done.connect(_on_snatch_done.bind(rid))
		_stage.add_child(rv)
		room_views[rid] = rv
		for e in stock.rooms[rid]:
			if str(e.state) == "sold":
				rv.set_sold_instant(e)
	_build_hud()
	_browsing = true
	go_room(rooms[0], true)
	if arrival == "stroll":
		Toast.show_toast("%d things already have SOLD tags." % snatched.size(), "info")

func _free_entries(rid := "") -> Array:
	var out: Array = []
	for e in stock.all:
		if str(e.state) == "free" and (rid == "" or str(e.room) == rid):
			out.append(e)
	return out

func go_room(rid: String, free := false) -> void:
	if rid == current_room:
		return
	if current_room != "" and room_views.has(current_room):
		room_views[current_room].visible = false
	current_room = rid
	room_views[rid].visible = true
	for k in _room_btns:
		var b: BrassButton = _room_btns[k]
		b.variant = "teal" if k == rid else "paper"
	if not free:
		GameState.advance_time(MOVE_MIN)
		_top.refresh()
	phase_changed.emit("room_" + rid)
	_check_time()

func _build_hud() -> void:
	_hud = Control.new()
	_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hud)
	move_child(_hud, _top.get_index())
	# family card, top-left: a paper "in memory of" notice
	_fam_card = Control.new()
	_fam_card.position = Vector2(16, 92)
	# as wide as the longest house's name needs
	var hw := Palette.font_ui_black.get_string_size("ESTATE SALE · %s" % str(fam.short).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	_fam_card.size = Vector2(maxf(304.0, ceilf(hw) + 36.0), 156)
	_fam_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fam_card.draw.connect(_draw_fam_card)
	_hud.add_child(_fam_card)
	ScreenFit.to_left(_fam_card)
	# room tabs, bottom-left
	var tabs := HBoxContainer.new()
	tabs.position = Vector2(16, 638)
	tabs.add_theme_constant_override("separation", 10)
	_hud.add_child(tabs)
	ScreenFit.to_bottom(tabs)
	ScreenFit.to_left(tabs)
	for rid in rooms:
		var b := BrassButton.make(str(EData.ROOMS[rid].name), "paper", 168, 66)
		var r: String = rid
		b.pressed.connect(func(): go_room(r))
		tabs.add_child(b)
		_room_btns[rid] = b
	# basket, bottom-right
	var card := PaperPanel.new()
	card.look = "card"
	card.padding = 12
	card.seed = 9
	card.position = Vector2(792, 606)
	card.custom_minimum_size = Vector2(472, 100)
	card.size = card.custom_minimum_size
	_hud.add_child(card)
	ScreenFit.to_bottom(card)
	ScreenFit.to_right(card)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	card.add_child(h)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	_basket_l = Palette.label("", Palette.font_ui_black, 16, Palette.INK)
	v.add_child(_basket_l)
	_thumbs = HBoxContainer.new()
	_thumbs.add_theme_constant_override("separation", 2)
	_thumbs.custom_minimum_size = Vector2(0, 44)
	v.add_child(_thumbs)
	_basket_sub = Palette.label("", Palette.font_hand, 18, Palette.INK_SOFT)
	v.add_child(_basket_sub)
	_checkout_btn = BrassButton.make("Checkout", "money", 172, 72)
	_checkout_btn.icon_name = "coin"
	_checkout_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_checkout_btn.pressed.connect(checkout)
	h.add_child(_checkout_btn)
	_refresh_basket()

## 0..1: how close the next shopper is to grabbing something (the snatch timer), or 1 while they reach.
func crowd_pressure() -> float:
	if not _browsing:
		return 0.0
	var rv = room_views.get(current_room)
	if rv and rv.active_snatch():
		return 1.0
	if not snatch_enabled:
		return 0.0
	return clampf(1.0 - _snatch_t / maxf(_snatch_max, 1.0), 0.0, 1.0)

## How packed the house feels (drives the doorway crowd): the arrival, what's gone, and the pressure.
func crowd_level() -> float:
	var gone := float(snatched.size()) / maxf(1.0, stock.all.size())
	return clampf(_crowd_base + gone * 0.9 + crowd_pressure() * 0.45, 0.0, 1.0)

func crowd_word() -> String:
	var rv = room_views.get(current_room)
	if rv and rv.active_snatch():
		return "GRAB!"
	var pr := crowd_pressure()
	if pr < 0.4:
		return "browsing"
	if pr < 0.75:
		return "busy"
	return "frenzy"

func _draw_fam_card() -> void:
	var c := _fam_card
	var r := Rect2(Vector2.ZERO, c.size)
	Palette.draw_paper(c, r, 31, Palette.PAPER_LIGHT, {"amp": 2.0, "shadow": true})
	c.draw_rect(Rect2(8, 8, r.size.x - 16, r.size.y - 16), Color(Palette.INK, 0.35), false, 1.0)
	c.draw_string(Palette.font_ui_black, Vector2(18, 28), "ESTATE SALE · %s" % str(fam.short).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Palette.ink(Palette.ROSE))
	c.draw_string(Palette.font_title_bold, Vector2(18, 56), str(fam.who), HORIZONTAL_ALIGNMENT_LEFT, 280, 22 if str(fam.who).length() < 22 else 17, Palette.INK)
	var left := _free_entries().size()
	c.draw_string(Palette.font_body_italic, Vector2(18, 78), "%s  ·  %d left on the tables" % [fam.years, left], HORIZONTAL_ALIGNMENT_LEFT, 280, ScreenFit.text_size(Palette.font_body_italic, "%s  ·  %d left on the tables" % [fam.years, left], 280, 16), Palette.INK_SOFT)
	# crowd pressure: fills as the next shopper works up to grabbing something; pulses when it's close
	var pr := crowd_pressure()
	var word := crowd_word()
	var hot := pr >= 0.75
	var pulse := (0.5 + 0.5 * sin(_crowd_pulse * 10.0)) if hot else 0.0
	var col := Palette.SAGE.darkened(0.1).lerp(Palette.BRASS, clampf(pr * 1.6, 0, 1)).lerp(Palette.DANGER, clampf((pr - 0.5) * 2.0, 0, 1))
	c.draw_string(Palette.font_ui_black, Vector2(18, 112), "CROWD", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Palette.INK_SOFT)
	var bar := Rect2(82, 100, 120, 16)
	if hot:
		Palette.draw_round_rect(c, bar.grow(3.0 + pulse * 2.0), 10, Color(Palette.DANGER, 0.18 + 0.2 * pulse))
	Palette.draw_round_rect(c, bar, 8, Color(Palette.INK, 0.12), Color(Palette.INK, 0.5), 1)
	var fillw := maxf(bar.size.x * pr, 14.0)
	Palette.draw_round_rect(c, Rect2(bar.position, Vector2(fillw, bar.size.y)), 8, col)
	# tick marks for the three words
	for f in [0.4, 0.75]:
		c.draw_line(Vector2(bar.position.x + bar.size.x * f, bar.position.y + 2), Vector2(bar.position.x + bar.size.x * f, bar.end.y - 2), Color(Palette.INK, 0.35), 1.5)
	var fs := 21 if word == "GRAB!" else 19
	var wcol := col.darkened(0.25) if word != "GRAB!" else Palette.DANGER.lerp(Palette.INK, 0.2 * pulse)
	c.draw_string(Palette.font_hand if word != "GRAB!" else Palette.font_ui_black, Vector2(210, 116), word, HORIZONTAL_ALIGNMENT_LEFT, 90, fs, wcol)
	# little shopper heads: how many are in the house right now
	var heads := 2 + int(round(crowd_level() * 6.0))
	for i in heads:
		var hp := Vector2(24 + i * 15, 134)
		c.draw_circle(hp, 5, Color(Palette.INK, 0.55))
		c.draw_rect(Rect2(hp.x - 6, hp.y + 4, 12, 6), Color(Palette.INK, 0.55))
	c.draw_string(Palette.font_body_italic, Vector2(32 + heads * 15, 141), "in the house", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.INK_SOFT)

func _refresh_basket() -> void:
	if _basket_l == null:
		return
	var tot := 0
	for e in basket:
		tot += int(e.price)
	_basket_l.text = "YOUR BASKET · %d" % basket.size() if not basket.is_empty() else "YOUR BASKET IS EMPTY"
	_basket_sub.text = ("tags add up to %s" % Palette.money_str(tot)) if not basket.is_empty() else "Tap a tag to look closer."
	for c in _thumbs.get_children():
		c.queue_free()
	# six pictures fit beside the button; a bigger basket shows five and how many more
	var shown := basket.size() if basket.size() <= 6 else 5
	for i in shown:
		var art := ItemDB.make_art(basket[i].inst, 64)
		var holder := Control.new()
		holder.custom_minimum_size = Vector2(42, 42)
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(art)
		art.custom_minimum_size = Vector2.ZERO
		art.size = Vector2(42, 42)
		art.set_deferred("size", Vector2(42, 42))
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_thumbs.add_child(holder)
	if basket.size() > shown:
		_thumbs.add_child(Palette.label("+%d" % (basket.size() - shown), Palette.font_ui_black, 16, Palette.INK_SOFT))
	_checkout_btn.disabled = basket.is_empty()
	if _fam_card:
		_fam_card.queue_redraw()

# ------------------------------------------------------------------------------------------- items
func _on_item_tapped(e: Dictionary) -> void:
	if not _browsing or haggle != null:
		return
	ItemDB.record_price(str(e.inst.id), int(e.price), "estate")
	if str(e.state) == "eyed":
		# a shopper is reaching for it: grab it first, no questions asked. They'll find your name on it.
		_put_in_basket(e)
		PSfx.play("coin", 1.3)
		return
	_show_card(e)

func story_button() -> String:
	return "Ask Marisol"

func _show_card(e: Dictionary) -> void:
	GameState.specialist_peek(e.inst)
	var inst: Dictionary = e.inst.duplicate()
	var cap := "Marisol's tag · %s" % Palette.money_str(int(e.price))
	if bool(e.attached):
		cap += " · family piece"
	var acts: Array
	if str(e.state) == "basket":
		acts = ["Keep it", "Put it back"]
	else:
		acts = ["Into basket"]
		if not bool(e.get("asked", false)):
			acts.append(story_button())
		acts.append("Leave it")
	var act: String = await ItemCard.present(inst, {"title": cap, "actions": acts, "show_price": true})
	if not is_instance_valid(self) or _leaving:
		return
	match act:
		"Into basket":
			if str(e.state) == "sold":
				Toast.show_toast("Too slow. Somebody already paid for it.", "bad")
			else:
				_put_in_basket(e)
				Toast.show_toast("Into the basket.", "good", "bag")
		"Put it back":
			basket.erase(e)
			e.state = "free"
			room_views[str(e.room)].refresh(e)
			_refresh_basket()
	if act == story_button():
		await _ask_about(e)
		if is_instance_valid(self) and str(e.state) != "sold" and not _leaving:
			_show_card(e)

func _put_in_basket(e: Dictionary) -> void:
	e.state = "basket"
	if not basket.has(e):
		basket.append(e)
	room_views[str(e.room)].refresh(e)
	_refresh_basket()

func _ask_about(e: Dictionary) -> void:
	e["asked"] = true
	_browsing = false
	GameState.advance_time(ASK_MIN)
	_top.refresh()
	VN.begin()
	VN.show_char("marisol", "thinking", "right")
	var nm := ItemDB.display_name(e.inst)
	var prov := str(e.inst.get("provenance", ""))
	var story := str(e.get("story", prov))
	await VN.say("marisol", "The %s? Oh, sit down a second. That one has a story." % nm, "smile")
	if story != "":
		await VN.say("marisol", story, "thinking")
	if str(e.get("detail", "")) != "":
		await VN.say("marisol", "You have to understand about %s. %s" % [str(fam.first), str(e.detail)], "smile")
	if bool(e.attached):
		await VN.say("marisol", "Between you and me, the family's attached to the %s. I can sell it, but I can't sell it cheap." % nm, "worried")
	elif rng.randf() < 0.5:
		await VN.say("marisol", "Tag's a suggestion. Bring it up to the table and we'll talk.", "laugh")
	await VN.finish()
	GameState.add_rel("marisol", 0)
	_browsing = true
	_check_time()

# ------------------------------------------------------------------------------------------- shoppers
func _process(delta: float) -> void:
	if not _browsing or _leaving or haggle != null:
		return
	_clock_t += delta
	if _clock_t >= 14.0 * PatinaSettings.extra_time():
		_clock_t = 0.0
		GameState.advance_time(5)
		_top.refresh()
		_check_time()
	_crowd_pulse = PatinaSettings.loop_time(_crowd_pulse + delta)
	if _fam_card:
		_fam_card.queue_redraw()
	var rv = room_views.get(current_room)
	if rv:
		rv.set_crowd(crowd_level())
	if not snatch_enabled:
		return
	# while somebody is already reaching for something in here, the next shopper waits their turn
	if rv and rv.active_snatch():
		return
	_snatch_t -= delta * snatch_speed / PatinaSettings.extra_time()
	if _snatch_t <= 0.0:
		_snatch_t = rng.randf_range(8.0, 14.0)
		_snatch_max = _snatch_t
		_schedule_snatch()

func _schedule_snatch() -> void:
	var total: int = stock.all.size()
	if snatched.size() >= int(total * 0.55):
		return
	var here := _free_entries(current_room)
	var anywhere := _free_entries()
	if anywhere.is_empty():
		return
	# shoppers like the good stuff: weight by tag price
	var pool: Array = here if (not here.is_empty() and rng.randf() < 0.65) else anywhere
	var best: Dictionary = pool[rng.randi() % pool.size()]
	for i in 2:
		var cand: Dictionary = pool[rng.randi() % pool.size()]
		if int(cand.price) > int(best.price):
			best = cand
	snatch(best)

## Send a shopper for this entry: visible if it's in the room you're in, otherwise it just quietly sells.
func snatch(e: Dictionary) -> void:
	var rid := str(e.room)
	if rid == current_room:
		room_views[rid].send_snatcher(e)
	else:
		e.state = "sold"
		room_views[rid].refresh(e)
		snatched.append(e)
		Toast.show_toast("Someone in the %s just bought the %s." % [str(EData.ROOMS[rid].name).to_lower(), ItemDB.display_name(e.inst)], "info")
		_refresh_basket()

func _on_snatch_done(e: Dictionary, got: bool, who: String, rid: String) -> void:
	if got:
		snatched.append(e)
		if rid == current_room and _browsing:
			Toast.show_toast("%s walks off with the %s." % [who, ItemDB.display_name(e.inst)], "bad")
	elif rid == current_room and _browsing:
		Toast.show_toast("%s reaches for it... and finds your name on it." % who, "good", "bag")
	# a snatch (or a near miss) stirs the room up: the next one comes a little sooner
	_snatch_t = minf(_snatch_t, _snatch_max * 0.85)
	_refresh_basket()

func _check_time() -> void:
	if _leaving:
		return
	if GameState.minutes_left_today() <= 0:
		_browsing = false
		if haggle != null:
			return
		_last_call()

func _last_call() -> void:
	if _leaving:
		return
	VN.begin()
	VN.show_char("marisol", "worried", "right")
	await VN.say("marisol", "That's the day, everybody! Last call at the table!", "laugh")
	await VN.finish()
	if not basket.is_empty():
		checkout()
	else:
		_wrap_up()

# ------------------------------------------------------------------------------------------- checkout
func checkout() -> void:
	if basket.is_empty() or haggle != null or _leaving:
		return
	_browsing = false
	_top.show_back = false
	_hud.visible = false
	for rid in room_views:
		room_views[rid].visible = false
	for e in basket:
		ItemDB.record_price(str(e.inst.id), int(e.price), "estate")
	var hv = HaggleView.new()
	hv.setup(basket)
	haggle = hv
	_stage.add_child(hv)
	phase_changed.emit("haggle")
	var res: Dictionary = await hv.finished
	if not is_instance_valid(self):
		return
	GameState.advance_time(CHECKOUT_MIN)
	hv.queue_free()
	haggle = null
	if str(res.outcome) == "bought":
		_pay(res.entries, int(res.paid))
		for e in res.get("left", []):
			notes.append("Left the %s with the family, for Marisol's price on the rest." % ItemDB.display_name(e.inst))
	else:
		for e in basket:
			e.state = "free"
			room_views[str(e.room)].refresh(e)
		notes.append("Walked away from the table once.")
	# anything put back during the haggle goes back on the table
	for e in basket:
		if not (res.entries as Array).has(e) and str(e.state) != "bought":
			e.state = "free"
			room_views[str(e.room)].refresh(e)
	basket.clear()
	_top.show_back = true
	_top.refresh()
	_hud.visible = true
	room_views[current_room].visible = true
	_refresh_basket()
	phase_changed.emit("room_" + current_room)
	if GameState.minutes_left_today() <= 0 or _free_entries().is_empty():
		_wrap_up()
		return
	_browsing = true

func _pay(list: Array, price: int) -> void:
	if not GameState.spend(price, "Estate sale: %s" % fam.who):
		Toast.show_toast("Not enough cash.", "bad")
		return
	paid_total += price
	var tags := 0
	for e in list:
		tags += int(e.price)
	var left := price
	for i in list.size():
		var e: Dictionary = list[i]
		var share := int(round(float(price) * int(e.price) / maxf(1.0, tags)))
		if i == list.size() - 1:
			share = left
		left -= share
		var inst: Dictionary = e.inst
		inst["paid"] = maxi(0, share)
		inst["source"] = "estate"
		inst.erase("ask_price")
		GameState.add_item(inst)
		bought.append(inst)
		_bought_today().append(int(e.eid))
		# the same gut feel the auction uses: fakes fool it, just like they fooled the tag
		bought_values[str(inst.uid)] = AData.gut_value(inst)
		e.state = "bought"
		room_views[str(e.room)].refresh(e)
	var saved := tags - price
	var nt := "%d piece%s for %s" % [list.size(), "" if list.size() == 1 else "s", Palette.money_str(price)]
	if saved > 0:
		nt += " (tags said %s)" % Palette.money_str(tags)
	notes.append(nt + ".")
	GameState.autosave("estate checkout")
	Toast.show_toast("Wrapped in newspaper and in the truck.", "good", "bag")

# ------------------------------------------------------------------------------------------- leaving
func _on_back() -> void:
	if not _browsing or _leaving or haggle != null:
		return
	var body := "Marisol will put your basket back on the tables." if not basket.is_empty() else "There's still stuff on the tables."
	_browsing = false
	var ok: bool = await ConfirmDialog.ask("Head home?", body, "Head home", "Keep browsing", "rose")
	if not is_instance_valid(self):
		return
	if ok:
		for e in basket:
			e.state = "free"
		basket.clear()
		_wrap_up()
	else:
		_browsing = true

func _wrap_up() -> void:
	if _leaving:
		return
	_leaving = true
	_browsing = false
	GameState.set_flag("p5_estate_done_day", GameState.day)
	if _hud:
		_hud.visible = false
	_top.show_back = false
	await get_tree().create_timer(0.3).timeout
	VN.begin()
	VN.show_char("marisol", "smile", "center")
	if _bought_today().is_empty():
		await VN.say("marisol", "Nothing caught you today? That's alright. Next house will. I'll save you a lemon bar.", "smile")
	else:
		await VN.say("marisol", "Take good care of them, hon. %s would be glad they're not going to the dump." % str(fam.who).split(" and ")[0].split(" ")[0], "smile")
	await VN.finish()
	if snatched.size() > 0:
		notes.append("%d piece%s went to other shoppers." % [snatched.size(), "" if snatched.size() == 1 else "s"])
	var mins := GameState.abs_minute() - start_abs
	await HaulSummary.present({"title": "Estate sale haul", "subtitle": "%s · Day %d" % [str(fam.house).substr(0, 1).to_upper() + str(fam.house).substr(1), GameState.day],
		"items": bought, "values": bought_values, "paid": paid_total, "notes": notes, "minutes": mins})
	Router.goto("hub")
