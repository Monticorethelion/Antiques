extends Control
## ALBRIGHT'S ANTIQUES (P6) — Router key "venue_antique". June Albright's shop: the priciest source,
## but the best odds of quality and set pieces. Four curated displays (vitrine, salon wall, jewelry
## case, parlour floor), each piece wearing June's handwritten ticket. Ask June about a piece (she knows
## her stock, and mentions set pieces she has seen — including the Larkspur set), pay her price, or haggle
## at the counter (she's proud and hard; relationship and silver_tongue soften her). Buy enough from her
## and she opens her back room. Stock turns over every three days.
## Router params (optional): {"no_travel": true}.
## Dev hooks: stock, view, display, open_display(), haggle(), ask_june(), purchase().

const VenueGate := preload("res://scenes/hub/venue_gate.gd")
const Kit := preload("res://scenes/venues/thrift/p6_kit.gd")
const AData := preload("res://scenes/venues/antique_store/antique_data.gd")
const Display := preload("res://scenes/venues/antique_store/antique_display.gd")
const Haggle := preload("res://scenes/venues/antique_store/june_haggle.gd")
const Hotspot := preload("res://scenes/venues/thrift/p6_hotspot.gd")
const FR := preload("res://autoload/friendship.gd")
## rw13: the day you sit an hour at June's bench, her friend's price: this much off a ticket (not on
## a Larkspur piece: that ticket's what it cost her to bring it back).
const FRIEND_OFF := 0.10

const TRAVEL_MIN := 30

var stock: Dictionary = {}
var _spots: Array = []
var display := "shop"
var view: Control
var haggle_view: Control
var busy := false
var rng := RandomNumberGenerator.new()
var _st: Dictionary = {}       # persistent: spent, backroom, met
var _cy: Dictionary = {}       # per stock cycle: cycle, bought, locked
var _visited: Dictionary = {}
var _top: TopBar
var _room: Control
var _stage: Control
var _nav: Dictionary = {}
var _ledger: PaperPanel
var _ledger_l: RichTextLabel
var _back_spot: Control

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rng.seed = GameState.day * 313 + GameState.minute
	_st = Kit.state("p6_antique")
	_cy = Kit.state("p6_antique_cycle")
	if int(_cy.get("cycle", -1)) != AData.cycle(GameState.day):
		_cy.clear()
		_cy["cycle"] = AData.cycle(GameState.day)
		_cy["bought"] = []
		_cy["locked"] = {}
	VenueGate.note_trip("antique")
	stock = AData.stock(GameState.day)
	for d in stock:
		var keep: Array = []
		for e in stock[d]:
			if not (_cy.bought as Array).has(e.key):
				keep.append(e)
		stock[d] = keep
	add_child(Kit.bg("res://art/backgrounds/antique_store.svg"))
	_room = Control.new()
	Kit.full_rect(_room)
	_room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_room)
	_stage = Control.new()
	Kit.full_rect(_stage)
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	_build_room()
	_build_hud()
	_top = TopBar.new()
	_top.show_back = true
	_top.back_pressed.connect(_on_back)
	add_child(_top)
	_refresh_ledger()
	if GameState.minutes_left_today() <= 0:
		_closed()
		return
	if await VenueGate.gate(self, "antique", false):
		return
	if not Router.params.get("no_travel", false):
		GameState.advance_time(TRAVEL_MIN)
		_top.refresh()
	_start_closing_watch()
	_arrive()

func rel() -> int:
	return int(GameState.relationships.get("june", 0))

func backroom_open() -> bool:
	return bool(_st.get("backroom", false))

# ------------------------------------------------------------------------------------------ arrival
func _arrive() -> void:
	busy = true
	await get_tree().create_timer(0.45).timeout
	PSfx.play("door_bell", 0.8, -4.0)
	VN.begin()
	VN.show_char("june", "neutral", "center")
	if not bool(_st.get("met", false)):
		_st["met"] = true
		await VN.say("june", "Albright's Antiques. Established before you were born, dear.", "neutral")
		await VN.say("june", "You must be Rosalind's. You have her habit of checking the ceiling for water damage.", "smile")
		await VN.say("june", "My prices are on the tickets and they are fair. If you'd like to discuss them, I'm at the counter. Bring manners.", "thinking")
	else:
		var g: Array = AData.greet(rel(), rng)
		await VN.say("june", g[0], g[1])
	# rw5: Monday is new-stock day; the first look of the week gets a word on it
	if int(_st.get("week_told", -1)) != AData.cycle(GameState.day):
		_st["week_told"] = AData.cycle(GameState.day)
		if (GameState.day - 1) % 7 == 0 and GameState.day > 1:
			await VN.say("june", "You're in luck. New pieces went out this morning. I dress the shop on Mondays, and what sells is gone till the next one.", "smile")
		elif bool(_st.get("met", false)) and GameState.day > 7:
			await VN.say("june", "I put new stock out on Mondays, dear, and I top up the jewelry case and the floor on Thursdays.", "neutral")
	# rw5 round 2: Thursday's top-up gets its own word, once
	if AData.topup_today(GameState.day) and int(_st.get("topup_told", -1)) != GameState.day and GameState.day > 1:
		_st["topup_told"] = GameState.day
		await VN.say("june", "Thursday, so I've filled the gaps. A few new things in the jewelry case and out on the floor, and I've been through the back room again.", "smile")
	# June's finder service: a missing piece for a set you've started, kept back in the vitrine
	for e in stock.get("vitrine", []):
		if bool(e.get("find", false)) and int(_st.get("find_told", -1)) != AData.cycle(GameState.day):
			_st["find_told"] = AData.cycle(GameState.day)
			var nm := str(ItemDB.get_def(str(e.inst.id)).get("name", "piece"))
			await VN.say("june", "Before you start poking about: I put something by for you. The %s, bottom of the vitrine. Nobody else in the county would have found it for your set." % nm, "smile")
	await VN.finish()
	busy = false
	_check_time()

func _closed() -> void:
	busy = true
	await get_tree().create_timer(0.4).timeout
	VN.begin()
	VN.show_char("june", "annoyed", "center")
	await VN.say("june", "We are closed, dear. Even antiques need their beauty sleep.", "annoyed")
	await VN.finish()
	Router.goto("hub")

# ------------------------------------------------------------------------------------------ room
func _build_room() -> void:
	var spots := [
		["vitrine", Vector2(485, 300), "The Vitrine", "search"],
		["wall", Vector2(1008, 196), "Salon Wall", "star"],
		["case", Vector2(1010, 470), "Jewelry Case", "sparkle"],
		["floor", Vector2(262, 456), "Parlour", "home"],
		["june", Vector2(820, 330), "June", "speech"],
		["back", Vector2(640, 350), "Back room", "info"],
	]
	for s in spots:
		var h = Hotspot.new()
		h.caption = s[2]
		h.glyph = s[3]
		h.set_meta("at", s[1])
		h.pressed.connect(_on_spot.bind(s[0]))
		_room.add_child(h)
		_spots.append(h)
		if s[0] == "back":
			_back_spot = h
	_back_spot.locked = not backroom_open()
	# June's own wall plates by the window: give them hangers and a painted rim so they read as china,
	# not as tappable rings.
	var plates := Control.new()
	Kit.full_rect(plates)
	plates.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plates.draw.connect(func(): _draw_wall_plates(plates))
	_room.add_child(plates)
	_room.move_child(plates, 0)
	_place_spots()
	resized.connect(_place_spots)
	# June's shop card on the wall
	var card := PaperPanel.new()
	card.look = "note"
	card.padding = 14
	card.position = Vector2(20, 100)
	card.custom_minimum_size = Vector2(300, 0)
	card.rotation = -0.02
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_room.add_child(card)
	ScreenFit.to_left(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	card.add_child(v)
	v.add_child(Kit.lbl("ALBRIGHT'S ANTIQUES", Palette.font_ui_black, 16, Palette.PLUM))
	v.add_child(Kit.lbl("Fine & curious things", Palette.font_title_italic, 22, Palette.INK))
	# rw5: June turns the shop over on Mondays and tops up the case and the floor on Thursdays
	var wd := (GameState.day - 1) % 7
	var nxt := ("Top-up Thursday" if wd < AData.TOPUP_WEEKDAY else "New stock Monday") if wd != 6 else "New stock tomorrow"
	if wd == AData.TOPUP_WEEKDAY - 1:
		nxt = "Top-up tomorrow"
	v.add_child(Kit.lbl("%s · %d pieces out" % [nxt, _count_out()], Palette.font_body_italic, 16, Palette.INK_SOFT))

## The markers stay on the furniture they name on every screen shape; one whose spot is cropped off the
## side of a tall screen waits at the edge.
func _place_spots() -> void:
	var vs := get_viewport_rect().size
	for h in _spots:
		var p := ScreenFit.on_art(h.get_meta("at"), vs)
		h.position = Vector2(clampf(p.x, 88.0, vs.x - 88.0), p.y) - Vector2(80, 44)

func _draw_wall_plates(ci: Control) -> void:
	# painted straight onto the background, so they scale and move with it
	var vs := get_viewport_rect().size
	ci.draw_set_transform(ScreenFit.on_art(Vector2.ZERO, vs), 0.0, Vector2.ONE * ScreenFit.cover_scale(vs))
	for p in [[Vector2(318, 262), 23.0], [Vector2(352, 300), 17.0], [Vector2(316, 336), 19.0]]:
		var c: Vector2 = p[0]
		var r: float = p[1]
		var nail := c + Vector2(0, -r - 12)
		ci.draw_line(nail, c + Vector2(-r * 0.8, -r * 0.55), Color("#4a4238"), 1.5, true)
		ci.draw_line(nail, c + Vector2(r * 0.8, -r * 0.55), Color("#4a4238"), 1.5, true)
		ci.draw_circle(nail, 2.2, Color("#8a7a5a"))
		ci.draw_circle(c + Vector2(1.5, 2.5), r + 1, Color(0.1, 0.05, 0.1, 0.25))
		ci.draw_circle(c, r + 1, Color("#5c5448"))
		ci.draw_circle(c, r, Color("#f2efe6"))
		for i in 10:
			var a := TAU * i / 10.0
			ci.draw_circle(c + Vector2(cos(a), sin(a)) * r * 0.8, r * 0.13, Color("#3f5f8a"))
		ci.draw_arc(c, r * 0.6, 0, TAU, 28, Color("#3f5f8a"), 1.4, true)
		for i in 5:
			var a := TAU * i / 5.0 + 0.3
			ci.draw_circle(c + Vector2(cos(a), sin(a)) * r * 0.24, r * 0.15, Color("#6a86b0"))
		ci.draw_circle(c, r * 0.11, Color("#d9a23a"))
		ci.draw_arc(c, r * 0.9, PI * 1.1, PI * 1.45, 8, Color(1, 1, 1, 0.7), 2.0)

func _count_out() -> int:
	var n := 0
	for d in AData.DISPLAYS:
		n += (stock[d] as Array).size()
	return n

func _on_spot(id: String) -> void:
	if busy:
		return
	match id:
		"june":
			_talk_june()
		"back":
			if backroom_open():
				open_display("back")
			else:
				_back_locked()
		_:
			open_display(id)

func open_display(id: String) -> void:
	if id == display:
		return
	if view:
		view.queue_free()
		view = null
	display = id
	_room.visible = id == "shop"
	if id != "shop":
		var mins: int = AData.DISPLAY_MIN[id] if not _visited.has(id) else 1
		_visited[id] = true
		GameState.advance_time(mins)
		_top.refresh()
		view = Display.new()
		view.setup(id, stock.get(id, []))
		view.item_tapped.connect(_on_item)
		_stage.add_child(view)
		view.modulate.a = 0.0
		var tw := view.create_tween()
		tw.tween_property(view, "modulate:a", 1.0, 0.25)
		PSfx.play("whoosh", 1.0, -14.0)
		_add_plaque(AData.DISPLAY_NAMES[id], (stock.get(id, []) as Array).size())
	for k in _nav:
		(_nav[k] as BrassButton).variant = "plum" if k == id else "paper"
	if id == "back" and not bool(_st.get("back_seen", false)):
		_st["back_seen"] = true
		_back_intro()
	_check_time()

func _add_plaque(title: String, n: int) -> void:
	var p := PaperPanel.new()
	p.look = "card"
	p.padding = 10
	p.position = Vector2(16, 98)
	p.custom_minimum_size = Vector2(240, 0)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.add_child(p)
	p.position.x += maxf(0.0, ScreenFit.safe_sides().x - ScreenFit.margin(get_viewport_rect().size).x)   # clear of a camera
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	p.add_child(v)
	v.add_child(Kit.lbl(title, Palette.font_title_bold, 22, Palette.INK))
	v.add_child(Kit.lbl("%d piece%s · tap a ticket" % [n, "" if n == 1 else "s"] if n > 0 else "Nothing left here this week", Palette.font_body_italic, 16, Palette.INK_SOFT))

# ------------------------------------------------------------------------------------------ HUD
func _build_hud() -> void:
	var hud := Control.new()
	Kit.full_rect(hud)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hud)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.position = Vector2(12, 640)
	hud.add_child(row)
	ScreenFit.to_bottom(row)
	ScreenFit.to_left(row)
	for s in [["shop", "Shop", "home"], ["vitrine", "Vitrine", ""], ["wall", "Wall", ""], ["case", "Jewelry", ""], ["floor", "Parlour", ""], ["back", "Back room", ""]]:
		var b := BrassButton.make(s[1], "plum" if s[0] == "shop" else "paper", (130 if s[0] != "back" else 150) - ScreenFit.squeeze(6, 10), 68)
		b.font_size = 19
		if s[2] != "":
			b.icon_name = s[2]
		b.pressed.connect(func():
			if busy:
				return
			if s[0] == "back" and not backroom_open():
				_back_locked()
			else:
				open_display(s[0]))
		row.add_child(b)
		_nav[s[0]] = b
	_ledger = PaperPanel.new()
	_ledger.look = "card"
	_ledger.padding = 12
	_ledger.seed = 9
	_ledger.position = Vector2(860, 620)
	_ledger.custom_minimum_size = Vector2(408, 92)
	_ledger.size = _ledger.custom_minimum_size
	_ledger.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_ledger)
	ScreenFit.to_bottom(_ledger)
	ScreenFit.to_right(_ledger)
	_ledger_l = Kit.rich("", 17, 384)
	_ledger.add_child(_ledger_l)

func _refresh_ledger() -> void:
	var spent := int(_st.get("spent", 0))
	# rw12: her friendship tier by name (the notebook's People page has the marks)
	var t := "[font_size=16][b]JUNE ALBRIGHT[/b][/font_size]   [color=#b0507a]%s[/color]\n" % GameState.friend_tier_name("june")
	if backroom_open():
		t += "[i]You're a friend of the shop. The back room is open.[/i]"
	else:
		var need := maxi(0, AData.BACKROOM_SPEND - spent)
		t += "[i]Spent here: %s. Back room: spend %s more, or win her over.[/i]" % [Palette.money_str(spent), Palette.money_str(need)]
	_ledger_l.text = t

# ------------------------------------------------------------------------------------------ items
func _on_item(e: Dictionary, node: Control) -> void:
	if busy:
		return
	busy = true
	ItemDB.note_tag(str(e.inst.id), int(e.price), "antique", AData.cycle(GameState.day) * 7 + 1)
	GameState.specialist_peek(e.inst)
	var asked := false
	while true:
		e.inst["ask_price"] = int(e.price)
		var locked := int((_cy.locked as Dictionary).get(e.key, -1)) == GameState.day
		# rw8: a genuine Larkspur piece June holds (a holder chain brought it): she doesn't haggle over it,
		# and her ticket says why it's over her estimate
		var lark := bool(e.get("lark", false))
		var pay := friend_price(e)
		var acts: Array = ["Haggle" if not locked and not lark else "Ticket stands", "Pay $%d" % pay]
		if lark:
			acts.reverse()   # paying is the way forward; "Ticket stands" just explains why there's no haggling
		if not asked:
			acts.append("Ask June")
		var title := "JUNE'S TICKET · $%d" % int(e.price)
		if str(e.display) == "back":
			title = "FROM THE BACK ROOM · $%d" % int(e.price)
		if pay < int(e.price):
			title += " · YOURS $%d (FRIEND'S PRICE)" % pay
		var co := {"title": title, "actions": acts}
		if lark:
			co["note"] = GameState.lark().chains().ticket_note(str(e.inst.id))
		var act: String = await ItemCard.present(e.inst, co)
		e.inst["ask_price"] = 0
		if act == "Ask June":
			asked = true
			await ask_june(e)
			continue
		if act.begins_with("Pay"):
			if GameState.money < pay:
				Toast.show_toast("You can't cover June's ticket.", "bad")
				continue
			await purchase(e, pay)
		elif act == "Haggle":
			await haggle(e)
		elif act == "Ticket stands":
			VN.begin()
			if lark:
				VN.show_char("june", "thinking", "center")
				await VN.say("june", "Not on this one, dear. Rosalind's set isn't something I haggle over. The ticket's what it cost to bring it back, and it's the same for anyone.", "thinking")
			else:
				VN.show_char("june", "annoyed", "center")
				await VN.say("june", "We've had that conversation today, dear. The ticket stands.", "annoyed")
			await VN.finish()
			continue
		break
	busy = false
	_check_time()

func ask_june(e: Dictionary) -> void:
	var def := ItemDB.get_def(str(e.inst.id))
	VN.begin()
	VN.show_char("june", "thinking", "center")
	GameState.advance_time(3)
	await VN.say("june", str(AData.ABOUT_CAT.get(str(def.get("category", "")), "A lovely thing.")), "thinking")
	var sid := str(def.get("set_id", ""))
	if sid != "":
		var sname := str(ItemDB.get_set(sid).get("name", "set"))
		if sid == "larkspur":
			GameState.set_flag("p6_june_larkspur_hint")
			if bool(e.inst.get("later_copy", false)):
				# rw7: June never sells a copy as the real thing
				await VN.say("june", AData.LARKSPUR_COPY[rng.randi() % AData.LARKSPUR_COPY.size()], "thinking")
			else:
				await VN.say("june", AData.LARKSPUR[rng.randi() % AData.LARKSPUR.size()], "worried")
		else:
			var line: String = AData.SET_SEEN[rng.randi() % AData.SET_SEEN.size()] % sname
			await VN.say("june", line, "smile")
			var prog := ItemDB.set_progress(sid)
			if int(prog.get("count", 0)) > 0:
				await VN.say("june", "And you have %d of the %d already? Well. Now I'm curious." % [int(prog.count), int(prog.total)], "surprised")
	elif str(e.inst.get("provenance", "")) != "":
		await VN.say("june", "Provenance on request, and you requested: %s" % str(e.inst.provenance), "neutral")
	await VN.finish()
	_top.refresh()

func haggle(e: Dictionary) -> void:
	haggle_view = Haggle.new()
	haggle_view.setup(e, rel())
	add_child(haggle_view)
	move_child(haggle_view, _top.get_index())
	haggle_view.modulate.a = 0.0
	haggle_view.create_tween().tween_property(haggle_view, "modulate:a", 1.0, 0.25)
	var res: Dictionary = await haggle_view.finished
	var hv := haggle_view
	var tw := hv.create_tween()
	tw.tween_property(hv, "modulate:a", 0.0, 0.25)
	tw.tween_callback(hv.queue_free)
	haggle_view = null
	_top.refresh()
	if str(res.outcome) == "bought":
		await purchase(e, int(res.price), true)
	else:
		(_cy.locked as Dictionary)[e.key] = GameState.day

## June's ticket for you today: her friend's price the day you sat at her bench (rw13), else the ticket.
func friend_price(e: Dictionary) -> int:
	if bool(e.get("lark", false)) or not FR.perk_today("june"):
		return int(e.price)
	return maxi(1, int(round(float(e.price) * (1.0 - FRIEND_OFF))))

func purchase(e: Dictionary, price: int, haggled := false) -> void:
	if bool(e.get("lark", false)):
		# rw8: June's genuine Larkspur piece comes back through the holder chains (vouched for by June,
		# lk_back_<piece>, the registry's history)
		if GameState.lark().chains().recover(str(e.inst.id), price, "antique", e.inst).is_empty():
			Toast.show_toast("Not enough cash.", "bad")
			return
		Toast.show_toast("Larkspur %s: back in your stock" % str(GameState.lark().SHORT[str(e.inst.id)]).to_lower(), "story", "star", 3.0)
	elif not Kit.buy(e.inst, price, "antique", "Albright's: " + str(ItemDB.get_def(str(e.inst.id)).get("name", ""))):
		Toast.show_toast("Not enough cash.", "bad")
		return
	(_cy.bought as Array).append(e.key)
	(stock[e.display] as Array).erase(e)
	if view and view.has_method("remove_entry"):
		view.remove_entry(e.key)
	_st["spent"] = int(_st.get("spent", 0)) + price
	var warmed := price >= 60
	if warmed:
		GameState.add_rel("june", 1, "a good buy at Albright's", "shop")
	PSfx.play("coin", 1.0, -4.0)
	Toast.show_toast("Bought %s for %s." % [ItemDB.display_name(e.inst), Palette.money_str(price)], "money", "bag", 2.0)
	if warmed:
		Toast.show_toast("June warms to you  ·  %s" % GameState.friend_tier_name("june"), "story", "star", 2.6)
	GameState.advance_time(5)
	_top.refresh()
	_refresh_ledger()
	VN.begin()
	VN.show_char("june", "smile", "center")
	if haggled:
		await VN.say("june", "I'll wrap it in tissue. Don't tell anyone what you paid.", "smile")
	elif price < int(e.price):
		await VN.say("june", "Friend's price, for the company at my bench. Don't let it go to your head. I'll wrap it in tissue.", "smile")
	else:
		await VN.say("june", "Full ticket. A person of taste and principle. I'll wrap it in tissue.", "laugh")
	if not backroom_open() and (int(_st.spent) >= AData.BACKROOM_SPEND or rel() >= AData.BACKROOM_REL):
		_st["backroom"] = true
		_back_spot.locked = false
		VN.show_char("june", "thinking", "center")
		await VN.say("june", "...You know, you're becoming a regular. Most people who come in here just want to tell me what their grandmother had.", "thinking")
		await VN.say("june", "There's a back room. I keep the good things there. The things I don't want just anyone pawing at.", "smile")
		await VN.say("june", "You may look. Friends of the shop only.", "laugh")
		Toast.show_toast("June opened her back room to you.", "story", "star", 4.0)
		_refresh_ledger()
	await VN.finish()

func _back_locked() -> void:
	busy = true
	VN.begin()
	VN.show_char("june", "neutral", "center")
	await VN.say("june", "That's my back room. It's for friends of the shop.", "neutral")
	await VN.say("june", "Friends of the shop buy things. Occasionally at full ticket. Hint, hint.", "smile")
	await VN.finish()
	busy = false

func _back_intro() -> void:
	busy = true
	await get_tree().create_timer(0.5).timeout
	VN.begin()
	VN.show_char("june", "smile", "center")
	await VN.say("june", "Mind the step. And the cat, if he's in here. He bites people he doesn't respect.", "smile")
	var has_lark := false
	var lark_copy := false
	for e in stock.back:
		if str(ItemDB.get_def(str(e.inst.id)).get("set_id", "")) == "larkspur":
			has_lark = true
			lark_copy = bool(e.inst.get("later_copy", false))
	if has_lark and lark_copy:
		# rw7: the back room's Larkspur is a later copy unless the registry says June holds the real piece
		await VN.say("june", "And before you get excited: the Larkspur on the table is a later copy. Gift-shop, eighties. Printed mark. It says so on the ticket.", "thinking")
		await VN.say("june", "I keep one about so people can learn what the real thing isn't.", "smile")
		GameState.set_flag("p6_june_larkspur_hint")
	elif has_lark:
		await VN.say("june", "And yes. That's Larkspur on the table. The real thing. I've been holding it. I think I was holding it for Rosalind.", "worried")
		GameState.set_flag("p6_june_larkspur_hint")
	else:
		await VN.say("june", "Sets, mostly. People break them up and I put them back together. It's a sickness.", "laugh")
	await VN.finish()
	busy = false

func _talk_june() -> void:
	busy = true
	VN.begin()
	VN.show_char("june", "neutral", "center")
	var opts: Array = ["Any set pieces about?", "What's the best thing in the shop?", "Just browsing, thanks"]
	# rw8: June's finder service for a Larkspur piece sold to someone nobody named opens the topic too
	# (and a piece she holds herself, on her table or behind the counter)
	if GameState.flag("p6_june_larkspur_hint") or not GameState.lark().chains().offers_at("antique", "", false).is_empty() \
			or GameState.lark().june_piece() != "":
		opts.insert(2, "About the Larkspur set...")
	var c: int = await VN.ask("June peers at you over her cat-eye glasses.", opts, "june")
	if c == 2 and opts.size() == 4:
		await _larkspur_talk()
		c = -1
	match c:
		0:
			GameState.advance_time(3)
			var sets_seen: Array = []
			for d in stock:
				for e in stock[d]:
					var sid := str(ItemDB.get_def(str(e.inst.id)).get("set_id", ""))
					if sid != "" and sid != "larkspur" and not sets_seen.has(sid):
						sets_seen.append(sid)
			if not sets_seen.is_empty():
				var sid: String = sets_seen[rng.randi() % sets_seen.size()]
				await VN.say("june", "I've a piece of the %s out at the moment. Completed sets fetch a great deal more than their parts. Remember that." % str(ItemDB.get_set(sid).get("name", "")), "thinking")
			else:
				await VN.say("june", "Not out front, no. Sets go to the back room. Friends of the shop.", "neutral")
			GameState.set_flag("p6_june_larkspur_hint")
			await VN.say("june", AData.LARKSPUR[(GameState.day + rel()) % AData.LARKSPUR.size()], "worried")
		1:
			var best: Dictionary = {}
			for d in AData.DISPLAYS:
				for e in stock[d]:
					if best.is_empty() or int(e.price) > int(best.price):
						best = e
			if best.is_empty():
				await VN.say("june", "You've cleaned me out, dear. Come back when the new stock's in.", "laugh")
			else:
				await VN.say("june", "The %s, in the %s. And I'll know if you so much as breathe on it." % [ItemDB.display_name(best.inst), str(AData.DISPLAY_NAMES[best.display]).to_lower().trim_prefix("the ")], "smile")
		-1:
			pass
		_:
			await VN.say("june", "Browse with your eyes, dear.", "neutral")
	await VN.finish()
	_top.refresh()
	busy = false
	_check_time()

## A Larkspur piece's name in the middle of a sentence: lower case, but 'Falls' is the pattern's name.
static func _piece_name(id) -> String:
	return str(ItemDB.get_def(str(id)).get("name", "")).replace("Larkspur ", "").to_lower().replace("'falls'", "'Falls'")

## Following up the Larkspur hint: what June knows about the set, which pieces you still lack, and one lead
## (rotating by relationship) on where a piece might turn up. The lead is remembered in flags["p6_larkspur_leads"].
func _larkspur_talk() -> void:
	GameState.advance_time(3)
	var prog := ItemDB.set_progress("larkspur")
	var missing: Array = prog.get("missing", [])
	await VN.say("june", "Larkspur Pottery Works. Violets, always in threes. Rosalind wanted the whole service: teapot, creamer, sugar bowl, cake stand, the tall vase.", "thinking")
	if missing.is_empty():
		await VN.say("june", "And you've... got all of it? Well. She'd have cried. I may yet.", "surprised")
		return
	await VN.say("june", "By my count you're still missing the %s." % ", ".join(missing.map(_piece_name)), "neutral")
	await VN.say("june", "And mind: there's only ever one of each. Anything else with violets on it is a later copy, however pretty.", "thinking")
	# rw7: each lead is about one piece (the one-of-one rule: no dig bin turns up a genuine piece). A
	# lead on a piece nobody has traced yet goes in the registry as a rumour.
	var leads := [
		["The cake stand went to a wedding house up on the hill, I always heard. Old families keep cake stands for ever.", "estate", "larkspur_cake_stand"],
		["The creamer never left the county. Rosalind believed a family on the east side had it.", "thrift", "larkspur_creamer"],
		["Somebody's grandmother has the teapot and doesn't know it. That sort ends up on Swapline in a blurry photo. Bring a loupe.", "online", "larkspur_teapot"],
		["A storage unit came up last spring with a crate marked 'LPW'. Vivian outbid everyone. Gus will remember.", "auction", "larkspur_vase"],
	]
	var LK = GameState.lark()
	# a piece somebody has (Vivian, the Reyes family...): June says what she's heard
	var LC = LK.chains()
	for id in missing:
		if LK.state(str(id)) == "elsewhere" and LC.kind_of(LK.holder(str(id))) != "buyer":
			if LK.holder(str(id)) == "june":
				if LC.backroom_open():
					await VN.say("june", "The %s is on my back-room table, dear. The real one. %s, and I'm not haggling with myself about it." % [str(LK.SHORT[str(id)]).to_lower(), Palette.money_str(int(LK.entry(str(id)).get("price", 0)))], "smile")
				# (back room not open to you yet: she offers it at the counter, below)
			else:
				await VN.say("june", "The %s? %s has it now, last I heard. One of each in the world, dear. It hasn't gone anywhere you can't follow." % [str(LK.SHORT[str(id)]).to_lower(), LK.cap(LK.holder_label(LK.holder(str(id))))], "thinking")
			break
	# rw8: what June's heard about where a piece goes next (the notebook writes it down), and her finder
	# service for a piece sold to someone nobody named
	for id in LC.hear_at("june"):
		await VN.say("june", LC.told_line(str(id)), "thinking")
	for id in LC.offers_at("antique", "", false):   # you asked: offered even when it's out of reach today
		await LC.offer_scene(str(id), self)
	var pool: Array = leads.filter(func(x): return missing.has(x[2]) and LK.state(str(x[2])) in ["unknown", "rumoured"])
	if pool.is_empty():
		pool = leads.filter(func(x): return missing.has(x[2]))
	if pool.is_empty():
		pool = leads
	var l: Array = pool[(rel() + GameState.day / 3) % pool.size()]
	await VN.say("june", str(l[0]), "smile")
	LK.rumour(str(l[2]))
	var got = GameState.flags.get("p6_larkspur_leads", [])
	if not (got is Array):
		got = []
	if not got.has(l[1]):
		got.append(l[1])
		GameState.flags["p6_larkspur_leads"] = got
		Toast.show_toast("Larkspur lead noted: %s" % {"estate": "cake stand, a wedding house on the hill", "thrift": "creamer, a family on the east side", "online": "teapot, blurry Swapline photos", "auction": "vase, ask Gus about crate 'LPW'"}[l[1]], "story", "note", 3.0)

# ------------------------------------------------------------------------------------------ leaving
func _check_time() -> void:
	if busy:
		return
	if GameState.minutes_left_today() <= 0:
		busy = true
		VN.begin()
		VN.show_char("june", "neutral", "center")
		await VN.say("june", "That's the clock, dear. I lock up at nine sharp, and I mean sharp.", "neutral")
		await VN.finish()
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
		Toast.show_toast("Albright's closes at 9 PM: %d minutes left." % left, "info", "clock", 3.5)
	if left <= 0 and not VN.active and get_tree().get_nodes_in_group("patina_modal").is_empty():
		_check_time()

func _on_back() -> void:
	if busy:
		return
	if display != "shop":
		open_display("shop")
		return
	Router.goto("hub")
