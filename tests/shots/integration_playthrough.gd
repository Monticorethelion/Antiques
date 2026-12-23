extends "res://tests/shots/p4_workshop.gd"
## INTEGRATION: one continuous playthrough from the title screen, the way a player would go:
## New Game (sign the bequest), the opening story, the hub, then a first week in Larkspur Falls:
##   Day 1 (Mon)  Second Chances (thrift) -> Swapline (buy + the Sell tab, same app) -> workshop (appraise,
##                clean, repair) -> booth (list on Swapline, fill the shelves, a shift) -> notebook -> office
##   Day 2 (Tue)  Benny's beat -> the estate pin is closed -> Albright's Antiques (June's counter)
##   Day 3 (Wed)  Pellerin Storage auction (peek, bid, uncover) -> the auction pin says "Done today"
##   Day 5 (Fri)  Marisol's estate sale (rooms, basket, haggle)
##   Day 7 (Sun)  a shift to make rent, end the day -> the night's rent receipt -> Day 8 morning
## Uses real buttons wherever it can, and the scenes' dev hooks (the same ones the part shot scripts use)
## for the fiddly gestures. Run: SHOT_WALL=1200 SHOT_TIMEOUT=1160 tools/shot.sh tests/shots/integration_playthrough.gd
## PLAY_W=1560 plays it at a phone's width (1280 otherwise).

const BL := preload("res://scenes/booth/booth_logic.gd")
const SW := preload("res://scenes/booth/swapline_market.gd")
const HV := preload("res://scenes/hub/hub_venues.gd")

var last_line := ""
var _shot_lines := {}

func _on_line(_s, t) -> void:
	last_line = str(t)

func plog(msg: String) -> void:
	print("PLAYTHROUGH [%ds] day %d %s $%d: %s" % [Time.get_ticks_msec() / 1000, GameState.day, GameState.time_string(), GameState.money, msg])

# ------------------------------------------------------------------------------------------ helpers
func _choice_open() -> bool:
	return VN._choice != null and VN._choice.visible and not VN._choice._cards.is_empty() and not VN._choice._busy

## Wait for a visible button whose text contains `text`, press it. Returns false (no failure) if it never shows.
func btn(text: String, timeout := 4.0) -> bool:
	var t := 0.0
	while t < timeout:
		var b := find_button(text)
		if b and not b.disabled:
			b.pressed.emit()
			await frames(2)
			return true
		await wait(0.2)
		t += 0.2
	plog("button not found: " + text)
	return false

## Tap through VN lines (picking the first choice, or one containing a preferred substring) until
## `cond` is true or `max_t` seconds pass. Shoots `_shot_lines` needles as their lines appear.
func pump(cond: Callable = Callable(), max_t := 20.0, prefer: Array = []) -> bool:
	var t := 0.0
	while t < max_t:
		if cond.is_valid() and cond.call():
			return true
		if not cond.is_valid() and not VN.active and not _reveal_open():
			return true
		for k in _shot_lines.keys():
			if str(k) in last_line and VN._state != 1:
				var nm: String = _shot_lines[k]
				_shot_lines.erase(k)
				await wait(0.35)
				await shot(nm)
		if _choice_open():
			var picked := false
			for p in prefer:
				var b := find_button(str(p))
				if b:
					b.pressed.emit()
					picked = true
					break
			if not picked:
				VN._choice._on_pick(0)
			await wait(0.5)
			t += 0.5
			continue
		if VN.active or _reveal_open():
			await tap(Vector2(640, 660))
		await wait(0.18)
		t += 0.25
	return false

func _reveal_open() -> bool:
	for c in tree.root.get_children():
		if c.get_script() and str(c.get_script().resource_path).ends_with("piece_reveal.gd") and not c.closing:
			return true
	return false

func _modal_top() -> Node:
	var ms: Array = tree.get_nodes_in_group("patina_modal")
	return ms[-1] if not ms.is_empty() else null

func at(key: String) -> bool:
	return Router.current_key == key and scene() != null and not Router._busy

func hub_ready() -> bool:
	var s = scene()
	return at("hub") and s and "busy" in s and not s.busy and not VN.active and tree.get_nodes_in_group("patina_modal").is_empty()

## The hub, ready for a tap: talks through the scenes and closes the cards that come up on arrival (the
## Gazette, word for next week, Dot's ledger).
func wait_hub(max_t := 40.0) -> void:
	var until := Time.get_ticks_msec() + int(max_t * 1000.0)
	while Time.get_ticks_msec() < until:
		await pump(func(): return hub_ready() or (at("hub") and not VN.active and _modal_top() != null), 4.0)
		if hub_ready():
			break
		if at("hub") and not VN.active and _modal_top() != null:
			await _close_card()
	await wait(0.5)

## Close the top pop-up the way a player does: Android Back, or its first button when it insists on an answer.
func _close_card() -> void:
	await wait(0.6)
	var m := _modal_top()
	if m == null:
		return
	plog("card: " + str(m.get_script().resource_path).get_file())
	if Router.handle_back() == "blocked":
		for b in m.find_children("*", "BaseButton", true, false):
			if b.is_visible_in_tree() and not b.disabled:
				b.pressed.emit()
				break
	await wait(0.6)

## Tap a venue's pin on the hub map (or the Swapline phone). Asks the hub where it is: on a wide phone the
## map is centred, so its pins aren't at HV.pin_screen().
func tap_pin(key: String) -> void:
	var c: Control = scene().phone if key == "online" else scene().pins[key]._hit
	await tap(c.get_global_transform() * (c.size * 0.5))
	await wait(0.8)

## From the hub map: tap the pin, read the trip card, set off. A trip that doesn't happen is a failure;
## callers skip the visit when this returns false.
func drive(key: String, card_shot := "") -> bool:
	var there := await _drive(key, card_shot)
	if not there:
		await shot("stuck_on_the_way_to_" + key)
	check(there, "the trip to %s left the hub (day %d)" % [key, GameState.day])
	return there

func _drive(key: String, card_shot: String) -> bool:
	await wait_hub()
	if not hub_ready():
		return false
	await tap_pin(key)
	if card_shot != "":
		await shot(card_shot)
	var go := "Open Swapline" if key == "online" else "Drive there"
	if not await btn(go, 3.0):
		for m in tree.get_nodes_in_group("patina_modal"):
			if m.has_method("close"):
				m.close(null)
		return false
	# the van's drive, and any story scene waiting at the door: talk through it
	var route := str(HV.VENUES[key].route)
	await pump(func(): return at(route), 60.0)
	await wait(0.8)
	return at(route)

func dock(key: String) -> void:
	await wait_hub()
	scene()._go_place(key)
	await pump(func(): return at(key), 60.0)
	await wait(0.8)

func back_to_hub() -> void:
	if not at("hub"):
		Router.goto("hub")
		await Router.scene_changed
	await wait_hub()

## End the day from the hub: (skip to evening), the evening ledger, lock up, the night, the next morning.
func end_day(ledger_shot := "", night_shot := "", morning_shot := "") -> void:
	await wait_hub()
	var d0 := GameState.day
	await btn("End day")
	await wait(0.7)
	if find_button("Skip to evening"):
		await btn("Skip to evening")
		await wait(0.8)
	await wait(0.6)
	if ledger_shot != "":
		await shot(ledger_shot)
	await btn("Lock up", 6.0)
	# Dot's ledger comes up before the night when she sold something after your last look
	await wait(1.0)
	if _modal_top() != null:
		await _close_card()
	if night_shot != "":
		await wait(2.2)
		await shot(night_shot)
	for i in 200:
		if GameState.day > d0 and at("hub"):
			break
		await wait(0.1)
	for i in 80:
		var fl = null
		for c in tree.root.get_children():
			if c is Flourish:
				fl = c
		if fl == null or fl._txt >= 0.99:
			break
		await wait(0.1)
	await wait(1.2)
	# the morning card sweeps away before the shot (otherwise the planner is caught as blank paper)
	for i in 80:
		var still := false
		for c in tree.root.get_children():
			if c is Flourish and is_instance_valid(c):
				still = true
		if not still:
			break
		await wait(0.1)
	await wait(0.4)
	if morning_shot != "":
		await shot(morning_shot)
	await wait_hub(60.0)
	plog("new morning")

# ------------------------------------------------------------------------------------------ run
func run() -> void:
	if OS.get_environment("PLAY_W") != "":
		tree.root.size = Vector2i(int(OS.get_environment("PLAY_W")), 720)
	PatinaSettings.text_speed = 1.0
	VN.line_shown.connect(_on_line)
	await title_and_intro()
	await day1()
	await day2()
	await day3()
	await quiet_day()                      # Thursday: a thrift run and an afternoon at the booth
	await end_day()
	await day5()
	await quiet_day()                      # Saturday
	await end_day()
	await day7()
	plog("done: %d shots" % shot_count)

func title_and_intro() -> void:
	if tree.current_scene == null or tree.current_scene.scene_file_path != "res://scenes/title/title.tscn":
		await goto("title")
	await wait(2.4)
	await shot("title")
	await btn("New Game")
	await wait(0.8)
	if find_button("Start fresh"):
		# an old save on this machine (other test runs): the title asks before starting over
		await btn("Start fresh")
		await wait(0.8)
	var edits: Array = tree.root.find_children("*", "LineEdit", true, false)
	if not edits.is_empty():
		(edits[0] as LineEdit).text = "Harper"
	await wait(0.3)
	await shot("name_entry_signed")
	await btn("Sign & Begin")
	await wait(0.6)
	await btn("That's me")   # #1: the bequest asks you to confirm your name
	await Router.scene_changed
	check(GameState.player_name == "Harper", "player name set from the bequest")
	await wait(1.6)
	await shot("chapter_one_card")
	_shot_lines = {"lawyer's envelope": "intro_letter", "Booth thirty": "intro_benny",
		"LARKSPUR": "intro_notebook", "smells of cedar": "intro_sugar_bowl",
		"Your booth's there": "intro_map_tour"}
	var got_reveal := false
	var t := 0.0
	while t < 160.0 and not hub_ready():
		if _reveal_open() and not got_reveal:
			got_reveal = true
			await wait(1.4)
			await shot("intro_sugar_bowl_closeup")
			await wait(0.6)
		await pump(func(): return hub_ready() or (_reveal_open() and not got_reveal), 4.0)
		t += 4.0
	check(got_reveal, "the sugar bowl close-up showed in the intro")
	check(GameState.larkspur_count() == 1, "Rosalind's sugar bowl is ours")
	await wait(0.6)
	await shot("first_morning_hub")
	plog("intro done")

func day1() -> void:
	await _second_chances()
	await _swapline_visit()
	await _workshop_booth_office()

func _second_chances() -> void:
	if not await drive("thrift", "trip_card_thrift"):
		return
	await pump(func(): return not VN.active, 20.0)
	await wait(0.5)
	await shot("thrift_floor")
	var s = scene()
	s.open_station("shelves")
	await wait(0.9)
	await shot("thrift_shelves")
	var picks: Array = []
	var ents: Array = s._free("shelves")
	ents.sort_custom(func(a, b): return float(ItemDB.market_value(a.inst)) / maxf(1.0, a.price) > float(ItemDB.market_value(b.inst)) / maxf(1.0, b.price))
	# one breakable piece for the workshop's repair bench, plus the two best-looking buys
	for e in ents:
		if WS.material(e.inst) == "ceramic" and int(e.price) <= 20:
			picks.append(e)
			break
	for e in ents:
		if picks.size() >= 3:
			break
		if not picks.has(e) and int(e.price) <= 25:
			picks.append(e)
	var n := 0
	for e in picks:
		if s.view.has_method("show_entry"):
			s.view.show_entry(e.key)
			await wait(0.4)
		var node = s.view.nodes.get(e.key) if "nodes" in s.view else null
		s._on_item_tapped(e, node)
		await wait(0.9)
		if n == 0:
			await shot("thrift_pick_up_piece")
		var m = _modal_top()
		if m and m.has_method("_flip"):
			m._flip()
			await wait(0.6)
		await btn("Into basket")
		await wait(0.5)
		n += 1
	s.checkout()
	await wait(0.9)
	await shot("thrift_checkout_ike")
	await pump(func(): return find_button("Back inside") != null, 20.0)
	await wait(1.2)
	await shot("thrift_look_up")
	await btn("Back inside")
	await wait(0.6)
	plog("thrift: %d pieces" % GameState.inventory.size())
	s._on_back()
	await wait(0.4)
	if at("venue_thrift"):
		s._on_back()
	await wait_hub()

## Swapline: buy something, then the Sell tab of the same app
func _swapline_visit() -> void:
	if not await drive("online"):
		return
	await pump(func(): return not VN.active, 20.0)
	await wait(0.5)
	var s = scene()
	await shot("swapline_feed")
	var pick: Dictionary = {}
	for l in s.listings:
		if str(l.persona) in ["clueless", "sentimental", "savvy"] and int(l.price) <= mini(120, GameState.money - 150) and bool(l.inst.get("authentic", true)) and not bool(l.inst.get("misdescribed", false)):
			if pick.is_empty() or int(l.price) < int(pick.price):
				pick = l
	if not pick.is_empty():
		var inv0 := GameState.inventory.size()
		s.app.open_listing(pick)
		await wait(0.7)
		await shot("swapline_listing")
		await btn("Message seller")
		await wait(0.4)
		await s.app.send("avail")
		await s.app.send("full")
		await wait(0.5)
		await shot("swapline_chat_agreed")
		if await btn("Head over now"):
			await wait(1.4)
			for i in 12:
				var lb := find_button("Look it over first")
				if lb and lb.is_visible_in_tree():
					break
				await tap(Vector2(640, 650))
				await wait(0.5)
			await wait(0.4)
			await shot("swapline_pickup")
			await btn("Look it over first")
			await wait(1.0)
			var pk = null
			for c in s.get_children():
				if c.get_script() and str(c.get_script().resource_path).ends_with("swap_pickup.gd"):
					pk = c
			if pk and pk._ins:
				for r in pk._ins._rings:
					await tap(r.global_position + r.size * 0.5)
					for k in 30:
						if pk._ins == null or not pk._ins._busy:
							break
						await wait(0.1)
				await wait(0.5)
				await shot("swapline_inspect")
			for b in tree.root.find_children("*", "BaseButton", true, false):
				if (b as BaseButton).is_visible_in_tree() and str(b.get("text")).begins_with("Pay"):
					(b as BaseButton).pressed.emit()
					break
			await wait(1.0)
			for i in 16:
				if not s._busy:
					break
				await tap(Vector2(640, 650))
				await wait(0.45)
			await wait(0.6)
			await shot("swapline_paid")
			check(GameState.inventory.size() > inv0, "the Swapline buy came home")
		plog("swapline: bought %s" % str(pick.get("title", "")))
	# the Sell tab: the selling screens open over the buying app (one app, same chrome)
	s.app.open_sell()
	s.app.sell_pressed.emit()
	await wait(1.2)
	await shot("swapline_sell_tab_same_app")
	var ph = _phone()
	if ph:
		ph.show_page("list")
		await wait(0.5)
		await shot("swapline_sell_list_tab")
	await btn("Back to browsing")
	await wait(1.0)
	await shot("swapline_back_to_browse")
	s._on_back()
	await wait_hub()

func _workshop_booth_office() -> void:
	# --- the workshop: appraise, clean, repair
	await dock("workshop")
	await pump(func(): return not VN.active, 20.0)
	await wait(0.6)
	var ws = scene()
	var target := _ws_pick(["ceramic", "metal", "painted", "wood"], 1000)
	var grimy := _ws_pick([], 1000, true, target)
	if target != "":
		ws.select(target)
		await wait(0.6)
		await btn("Appraise")
		await wait(0.9)
		var g = ws.last_overlay
		aim = g.global_position
		await sweep_spots(g, 1)
		await shot("workshop_appraise_loupe")
		await sweep_spots(g, 4)
		aim = Vector2.ZERO
		await btn("Write it up")
		await wait(2.6)
		await shot("workshop_valuation_card")
		await btn("Note it down")
		await wait(1.2)
		await pump(func(): return not VN.active, 10.0)
		check(bool(GameState.get_item(target).get("appraised", false)), "appraised at the bench")
	if grimy != "":
		var gi := GameState.get_item(grimy)
		gi["dirt"] = maxi(int(gi.dirt), 55)
		ws._refresh_tray()
		ws.select(grimy)
		await wait(0.5)
		await btn("Clean")
		await wait(0.9)
		var g = ws.last_overlay
		var ci := 0
		for k in WS.CLEANERS.size():
			if int(WS.CLEANERS[k].lvl) == 0 and WS.cleaner_fit(WS.CLEANERS[k], gi) == "best":
				ci = k
				break
		await tap(g.global_position + Vector2(148, 178 + 94 * ci))
		await wait(0.2)
		aim = g.global_position
		await _scrub(g, 3)
		aim = Vector2.ZERO
		await wait(0.3)
		await shot("workshop_cleaning")
		await btn("Done")
		await wait(3.4)
		await shot("workshop_clean_result")
		await btn("Put it on the bench")
		await wait(1.0)
	if target != "":
		var ti := GameState.get_item(target)
		ti["condition"] = mini(int(ti.condition), 62)   # (the shelf knock it took on the drive home)
		ws._refresh_tray()
		ws.select(target)
		await wait(0.5)
		await btn("Repair")
		await wait(1.0)
		await shot("workshop_repair_choice")
		await btn("Not now")
		await wait(0.6)
		ws.open_game("repair", WS.repair_kind(ti))
		await wait(1.0)
		var g = ws.last_overlay
		aim = g.global_position
		await _repair(g, WS.repair_kind(ti))
		aim = Vector2.ZERO
		await wait(0.6)
		await shot("workshop_repair_done")
		await btn("Leave it to set" if find_button("Leave it to set") else "Set it to cure")
		await wait(2.8)
		await shot("workshop_repair_result")
		await btn("Put it on the bench")
		await wait(1.0)
		check(GameState.is_on_bench(target), "the repaired piece is curing on the bench")
	await shot("workshop_bench_busy")
	await back_to_hub()

	# --- the booth: list on Swapline, stock the shelves, open up
	await dock("booth")
	await pump(func(): return not VN.active, 20.0)
	await wait(0.5)
	var b = scene()
	if target != "":
		check(b.place(target) == false, "a piece on the bench can't go on a shelf")
	var lst := ""
	for it in GameState.inventory:
		if SW.can_list(it) == "" and not bool(it.get("story", false)):
			lst = str(it.uid)
			break
	if lst != "":
		b.open_swapline(lst)
		await wait(1.0)
		await shot("booth_swapline_compose")
		await btn("Post listing")
		await wait(0.8)
		await btn("Put phone away")
		await wait(0.8)
		check(not SW.active().is_empty(), "a Swapline listing is live")
	await _fill_booth()
	await wait(0.8)
	await shot("booth_stocked")
	# Fill the shelves never books a loss for you: every tag covers what you paid, plus a margin
	for u in BL.booth_uids():
		var it: Dictionary = GameState.get_item(u)
		check(BL.ask_of(it) >= int(it.get("paid", 0)), "auto tag %s covers its cost ($%d paid, tag $%d)" % [it.id, int(it.get("paid", 0)), BL.ask_of(it)])
	await _shift("booth_shift")
	# Android Back: closes the top pop-up first; a pop-up never outlives its scene
	if await btn("Requests", 2.0):
		await wait(0.8)
		await shot("booth_requests_modal")
		check(Router.handle_back() == "modal", "Back closes the Requests pop-up")
		await wait(0.6)
		check(tree.get_nodes_in_group("patina_modal").is_empty(), "the Requests pop-up is gone after Back")
		await btn("Requests", 2.0)
		await wait(0.6)
	Router.goto("hub")
	await Router.scene_changed
	await wait(0.6)
	check(tree.get_nodes_in_group("patina_modal").filter(func(m): return is_instance_valid(m) and not m.is_queued_for_deletion()).is_empty(), "no pop-up survives a scene change")
	await wait_hub()
	# Back on the map asks before quitting (and never quits on the spot)
	check(Router.handle_back() == "quit?", "Back at the hub asks before quitting")
	await wait(0.8)
	await shot("hub_back_confirm_quit")
	await btn("Keep playing", 3.0)
	await wait(0.6)

	# --- the notebook and the office
	await dock("notebook")
	await pump(func(): return not VN.active, 10.0)
	await wait(0.6)
	var nb = scene()
	if nb.has_method("select_item") and not GameState.inventory.is_empty():
		nb.select_item(str(GameState.inventory[0].id))
		await wait(0.6)
		await shot("notebook_first_find")
	await back_to_hub()
	await dock("office")
	await wait(1.0)
	await pump(func(): return not VN.active, 20.0)
	await wait(0.5)
	await shot("office")
	if await btn("Perks", 2.0):
		await wait(0.9)
		await shot("office_perks")
		for m in tree.get_nodes_in_group("patina_modal"):
			if m.has_method("close"):
				m.close(null)
		await wait(0.5)
	await back_to_hub()
	await end_day("day1_evening_ledger", "day1_night", "day2_morning")

func day2() -> void:
	await wait_hub()
	# the estate pin on a Tuesday: closed, says when it opens
	await tap_pin("estate")
	await shot("trip_card_estate_closed")
	for m in tree.get_nodes_in_group("patina_modal"):
		if m.has_method("close"):
			m.close(false)
	await wait(0.5)
	# Albright's Antiques
	if await drive("antique"):
		await pump(func(): return not VN.active, 20.0)
		await wait(0.4)
		var s = scene()
		await shot("antique_shop")
		var best: Dictionary = {}
		for d in ["vitrine", "case", "wall", "floor"]:
			for e in s.stock.get(d, []):
				if int(e.price) <= GameState.money - 260 and (best.is_empty() or int(e.price) < int(best.price)):
					best = e
					best["_d"] = d
		if not best.is_empty():
			s.open_display(str(best._d))
			await wait(0.8)
			s.busy = false
			s.haggle(best)
			await wait(1.0)
			var h = s.haggle_view
			if h:
				await shot("antique_june_haggle")
				h.offer = h._clamp(h.floor_price)
				h._refresh()
				h.make_offer()
				await wait(1.6)
				await shot("antique_haggle_offer")
				h._pay()
				await wait(1.2)
				await pump(func(): return not VN.active, 12.0)
				plog("antique: bought")
		s.busy = false
		s._on_back()
		await wait(0.4)
		if at("venue_antique"):
			s._on_back()
	await end_day()

func day3() -> void:
	# Wednesday: Gus's storage auction
	if await drive("auction", "trip_card_auction"):
		await wait(0.6)
		await pump(func(): return not VN.active, 30.0, ["Any tips"])
		await wait(0.8)
		var s = scene()
		await shot("auction_run_sheet")
		var cap := maxi(0, GameState.money - 140)
		var won := false
		for unit in 3:
			for i in 80:
				if find_button("Peek at") != null:
					break
				await wait(0.1)
			if find_button("Peek at") == null:
				break
			s.peek_current()
			await wait(1.6)
			var bv = null
			for i in 300:
				var v = s.current_view
				if v and is_instance_valid(v) and "leader" in v:
					bv = v
					break
				await wait(0.1)
			if bv == null:
				break
			await wait(1.0)
			if unit == 0:
				await shot("auction_bidding")
			var guard := 0
			while is_instance_valid(bv) and not bv.done and guard < 900:
				guard += 1
				if bv.leader != "you" and not bv._you_out and (bv.bid > 0 or bv.t > 1.2):
					var nxt: int = bv._next_amount()
					if nxt > cap:
						await btn("Drop out", 1.0)
						break
					await wait(0.9)
					var bb = find_button("Bid $")
					if bb and not bb.disabled and not bv.done and bv.leader != "you":
						bb.pressed.emit()
				await wait(0.1)
			for i in 300:
				if not is_instance_valid(bv) or bv.done:
					break
				await wait(0.1)
			won = is_instance_valid(bv) and bv.leader == "you"
			await wait(0.4)
			if won or unit == 2:
				await shot("auction_hammer")
			if won:
				break
			await wait(2.0)
		plog("auction: %s" % ("won" if won else "lost"))
		if won:
			await wait(3.0)
			var uv = scene().current_view
			if uv and uv.has_method("open_all"):
				uv.open_all()
				for i in 500:
					if not uv._busy:
						break
					await wait(0.1)
				await wait(0.6)
				await shot("auction_uncovered")
				if find_button("Dig deeper"):
					await btn("Dig deeper")
					await wait(1.4)
					uv.open_all()
					for i in 600:
						if not uv._busy:
							break
						await wait(0.1)
					await wait(0.8)
				await shot("auction_finds")
				await btn("Load the truck")
				await wait(0.8)
				var lp = uv._load_panel
				if lp and lp.view.load_sum(lp.truck) > lp.cap():
					var keys: Array = lp.truck.duplicate()
					keys.sort_custom(func(a, b): return int(uv.gut.get(a, 0)) < int(uv.gut.get(b, 0)))
					for k in keys:
						if lp.view.load_sum(lp.truck) <= lp.cap():
							break
						lp.toggle(k)
				await btn("Drive off")
				await wait(1.6)
		else:
			await wait(3.5)
		await btn("Call it a day", 6.0)
		await wait(0.6)
		await btn("Head home", 3.0)
		await wait(1.0)
		await pump(func(): return find_button("Back to town") != null, 15.0)
		await wait(0.6)
		await shot("auction_summary")
		await btn("Back to town")
		await wait_hub()
		await shot("hub_auction_done_today")
		check(HV.status("auction")[0] == "Done today", "the auction pin says Done today")
	# a quick afternoon shift
	await dock("booth")
	await pump(func(): return not VN.active, 10.0)
	await _fill_booth()
	await wait(0.5)
	await _shift("booth_wednesday_shift", false)
	await back_to_hub()
	await end_day()

## An ordinary day between the big sales: a quick thrift run (no photos) and a booth shift.
func quiet_day() -> void:
	await wait_hub()
	if await drive("thrift"):
		await pump(func(): return not VN.active, 20.0)
		var s = scene()
		var got := 0
		for st in ["shelves", "rack", "bin"]:
			for e in s._free(st):
				if got >= 3 or GameState.money < 200:
					break
				var mv := ItemDB.market_value(e.inst)
				if int(e.price) <= 20 and mv >= int(e.price) * 2:
					s.add_to_basket(e)
					got += 1
		if s.has_method("checkout") and got > 0:
			s.checkout()
			await pump(func(): return find_button("Back inside") != null, 20.0)
			await btn("Back inside")
		s._on_back()
		await wait(0.4)
		if at("venue_thrift"):
			s._on_back()
		plog("quiet day thrift: %d" % got)
	await dock("booth")
	await pump(func(): return not VN.active, 10.0)
	await _fill_booth()
	await wait(0.5)
	await _shift("quiet", false)
	await back_to_hub()

func day5() -> void:
	# Friday: Marisol's estate sale
	await wait_hub()
	if await drive("estate", "trip_card_estate"):
		await wait(0.6)
		await shot("estate_marisol")
		await pump(func(): return not VN.active, 30.0, ["Get in line"])
		await wait(1.2)
		var s = scene()
		s.snatch_enabled = false
		await shot("estate_room")
		var rv = s.room_views[s.current_room]
		var free: Array = s._free_entries(s.current_room)
		if not free.is_empty():
			var e: Dictionary = free[0]
			for x in free:
				if int(x.price) < int(e.price):
					e = x
			await tap(rv.entry_center(e))
			await wait(0.9)
			await shot("estate_item_card")
			await btn("Into basket")
			await wait(0.6)
		for rid in s.rooms:
			if rid == s.current_room:
				continue
			s.go_room(rid)
			await wait(1.0)
			var fe: Array = s._free_entries(rid)
			fe.sort_custom(func(a, b): return int(a.price) < int(b.price))
			if not fe.is_empty() and int(fe[0].price) < GameState.money / 4:
				s._put_in_basket(fe[0])
			break
		await wait(0.4)
		if not s.basket.is_empty():
			await btn("Checkout")
			await wait(1.6)
			var hv = s.haggle
			if hv:
				hv.set_offer(int(lerpf(hv.floor_total, hv.ask, 0.3)))
				await btn("Offer")
				await wait(2.0)
				await shot("estate_haggle_counter")
				var paid := false
				for b in tree.root.find_children("*", "BaseButton", true, false):
					if (b as BaseButton).is_visible_in_tree() and not (b as BaseButton).disabled and (str(b.get("text")).begins_with("Pay") or str(b.get("text")).begins_with("Deal")):
						(b as BaseButton).pressed.emit()
						paid = true
						break
				await wait(2.6)
				await shot("estate_paid")
				plog("estate: paid=%s" % str(paid))
		await btn("Back", 2.0)
		await wait(0.7)
		await btn("Head home", 3.0)
		await wait(1.0)
		await pump(func(): return find_button("Back to town") != null, 15.0)
		await wait(0.5)
		await shot("estate_summary")
		await btn("Back to town")
		await wait_hub()
	await end_day()

func day7() -> void:
	# Sunday: rent night. A shift to make the money, then lock up
	await wait_hub()
	await dock("booth")
	await pump(func(): return not VN.active, 10.0)
	await _fill_booth()
	await wait(0.5)
	await _shift("booth_rent_day_shift", false)
	await back_to_hub()
	plog("before rent: $%d, rent $%d" % [GameState.money, GameState.next_rent()])
	await end_day("rent_night_ledger", "rent_night_receipt")
	check(GameState.day == 8, "a full week played (day %d)" % GameState.day)
	check(not GameState.rent_log.is_empty(), "rent came due at the end of week 1")
	if not GameState.rent_log.is_empty():
		plog("rent: %s" % str(GameState.rent_log[0]))
	await wait_hub()
	await shot("week_two_hub")
	# the week in numbers (the economy pass: flips should pay, sleepers should turn up)
	var sold := 0
	var cost := 0
	for e in GameState.ledger:
		var k := GameState.ledger_kind(e)
		if k == "sale":
			sold += int(e.amount)
		elif k == "stock":
			cost -= int(e.amount)
	plog("week one: sales $%d, spent on stock $%d, sleepers offered %d, trips %d" % [sold, cost, int(GameState.stats.get("jackpots", 0)), int(GameState.stats.get("trips", 0))])
	check(int(GameState.stats.get("jackpots", 0)) >= 1, "at least one guaranteed sleeper turned up in week one")
	# economy pass 3: a week of ordinary play clears the soft first rent with real room to spare
	check(GameState.rent_strikes == 0 and GameState.money >= 300, "week one clears rent with room to spare ($%d left)" % GameState.money)

# ------------------------------------------------------------------------------------------ pieces
func _phone():
	for n in tree.get_nodes_in_group("swapline_phone"):
		return n
	return null

## An inventory piece for the workshop: material in `mats` (any if empty), not on the bench, not `not_uid`.
func _ws_pick(mats: Array, max_value: int, grimy := false, not_uid := "") -> String:
	for it in GameState.inventory:
		var u := str(it.uid)
		if u == not_uid or GameState.is_on_bench(u) or bool(it.get("story", false)):
			continue
		if not mats.is_empty() and not mats.has(WS.material(it)):
			continue
		if not grimy and not WS.repair_kind(it) in ["glue", "polish", "fill"]:
			continue
		return u
	return ""

func _scrub(g, passes: int) -> void:
	var bnd: Rect2 = g.item_bounds
	var r := Rect2(g.uv_to_screen(bnd.position), bnd.size * g.ITEM_PX).grow(-14)
	for p in passes:
		var pts: Array = []
		for i in 7:
			var y := r.position.y + r.size.y * (i + 0.5) / 7
			pts.append(Vector2(r.position.x if i % 2 == 0 else r.end.x, y))
			pts.append(Vector2(r.end.x if i % 2 == 0 else r.position.x, y))
		await path(pts, 4)

func _repair(g, kind: String) -> void:
	match kind:
		"glue":
			for i in g.pieces.size():
				g.trem_amp = 1.5
				var pc: Dictionary = g.pieces[i]
				var from: Vector2 = pc.pos
				var to: Vector2 = pc.target
				await mouse_down(from)
				var lastp := from
				for k in range(1, 19):
					var p := from.lerp(to, float(k) / 18.0)
					await mouse_move(p, p - lastp)
					lastp = p
				await wait(0.15)
				await mouse_up(to)
				await wait(0.3)
		"polish":
			for sp in g.spots:
				var a := 0.0
				var p0: Vector2 = sp.c + Vector2.from_angle(a) * sp.r * 0.6
				await mouse_down(p0)
				var lastp := p0
				while a < TAU * 8.0 and not sp.done:
					a += 7.0 * clampf(g.get_process_delta_time(), 0.01, 0.25)
					var p: Vector2 = sp.c + Vector2.from_angle(a) * sp.r * 0.6
					await mouse_move(p, p - lastp)
					lastp = p
				await mouse_up(lastp)
		"fill":
			for gg in g.gouges:
				await mouse_down(gg.c)
				var t := 0.0
				while gg.fill < 1.04 and t < 5.0:
					await tree.process_frame
					t += tree.root.get_process_delta_time()
				await mouse_up(gg.c)
			for k in 12:
				if g.complete:
					break
				for gg in g.gouges:
					var dir := Vector2.from_angle(gg.a) * 60.0
					await path([gg.c - dir, gg.c + dir, gg.c - dir, gg.c + dir], 6)

func _hv():
	var b = scene()
	if b == null or not ("HaggleView" in b):
		return null
	for c in b.get_children():
		if c.get_script() == b.HaggleView:
			return c
	return null

func _report():
	var b = scene()
	if b == null or not ("ShiftReport" in b):
		return null
	for n in tree.get_nodes_in_group("patina_modal"):
		if n.get_script() == b.ShiftReport:
			return n
	return null

## Open the booth for a shift (at most 4 visitors, to keep the run short) and sell like a person:
## accept a fair offer, counter once on a lowball.
func _shift(prefix: String, shots := true) -> void:
	var b = scene()
	if not at("booth") or BL.booth_uids().is_empty():
		return
	var ap: int = BL.appeal().score
	var vis: Array = BL.shift_visitors(b.rng, ap)
	if shots:
		vis = vis.slice(0, 4)
	b.start_shift(vis)
	await wait(1.4)
	if shots:
		await shot(prefix + "_open_sign")
	var t := 0.0
	var shot_cust := not shots
	var shot_hag := not shots
	var countered := {}
	while t < 120.0:
		var r = _report()
		if r:
			await wait(1.0)
			await shot(prefix + "_report")
			r.close("booth")
			await wait(0.8)
			break
		var h = _hv()
		if h and not h.busy:
			if h._done:
				h._cont.pressed.emit()
			else:
				if not shot_hag:
					shot_hag = true
					await shot(prefix + "_haggle")
				var key := str(h.get_instance_id())
				var st := str(h.neg.get("state", ""))
				if st not in ["instant", "final"] and not countered.has(key) and int(h.neg.offer) < int(h.neg.ask) * 0.85:
					countered[key] = true
					h._set_counter(BL.round_offer(lerpf(float(h.neg.offer), float(h.neg.ask), 0.6)))
					h._on_counter()
				else:
					h._on_accept()
			await wait(0.6)
			t += 0.6
			continue
		if not shot_cust and b._cust != null and VN.active:
			shot_cust = true
			await wait(0.4)
			await shot(prefix + "_customer")
		if _choice_open():
			VN._choice._on_pick(0)
			await wait(0.5)
		elif VN.active:
			await tap(Vector2(640, 640))
		await wait(0.3)
		t += 0.4
	plog("shift done")

## The booth fills itself from the stockroom ("Put out new stock").
func _fill_booth() -> void:
	var b = scene()
	if b != null and b.has_method("fill_shelves"):
		b.fill_shelves()
	await wait(2.0)
