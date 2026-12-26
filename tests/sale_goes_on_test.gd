extends "res://tools/test_base.gd"
## The app closed in the middle of a sale (Android does it to an app in the background), then Continue and back to
## the sale the same day: what you bought is yours and off the sale, what's left is still there.
## Run: tools/test.sh tests/sale_goes_on_test.gd

const HW := preload("res://autoload/hartwells.gd")
const HV := preload("res://scenes/hub/hub_venues.gd")

func run() -> void:
	Engine.time_scale = 5.0
	await _auction()
	print("auction: done")
	await _estate()
	print("estate: done")
	await _hartwells()
	Engine.time_scale = 1.0
	GameState.autosave_enabled = false
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.SAVE_PATH % 0))

## Also when the game is on its way somewhere by itself.
func goto(key: String, params: Dictionary = {}) -> void:
	while Router._busy:
		await wait(0.05)
	Router.goto(key, params)
	while Router._busy:
		await wait(0.05)
	await wait(0.3)

func _day(d: int, m := 600) -> void:
	GameState.load_preset("midgame")
	for b in load("res://scenes/hub/story_director.gd").beats():
		GameState.set_flag("beat_" + str(b.id), true)
	GameState.day = d
	GameState.minute = m
	GameState.money = 16000
	GameState.friend_chat().enabled = false
	GameState.autosave_enabled = true

## The phone closes the app; it's opened again and Continue pressed.
func _reopen() -> void:
	Router.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	GameState.autosave_enabled = false
	VN.close()
	await goto("title")
	GameState.new_game()
	check(GameState.load_game(0), "there's a day to continue")
	GameState.autosave_enabled = true
	await goto("hub", {"skip_flow": true})

## Taps through what's said until `ready`.
func _until(what: String, ready: Callable) -> void:
	for i in 1500:
		if VN._choice.visible:
			VN._choice._on_pick(0)
		elif VN.active:
			VN.set_skip(true)
			VN._advance()
		elif ready.call():
			return
		else:
			for m in tree.get_nodes_in_group("patina_modal"):
				if m is PModal and not m._closing:
					m.close(m.dismiss_result)
		await wait(0.05)
	check(false, "waited too long for " + what)

func _have(ids: Array) -> Array:
	return ids.map(func(id): return GameState.inventory.filter(func(it): return str(it.id) == id).size())

func _hammer(winner: String, price: int) -> void:
	scene()._bid_current([])
	await wait(0.2)
	scene().current_view.finished.emit({"winner": winner, "price": price})
	await wait(0.2)

func _auction() -> void:
	_day(24)   # a Wednesday
	await goto("venue_auction")
	await _until("the run sheet", func(): return scene().current_view != null)
	var s = scene()
	var kept: Array = s.units[0].items.slice(0, 3)
	var ids: Array = kept.map(func(x): return str(x.id))
	var labels: Array = s.units.map(func(u): return u.label)
	var before := _have(ids)
	await _hammer("you", 100)
	s.current_view.finished.emit({"kept": kept, "dumped": [], "cost": 0, "minutes": 15, "gut": {}})
	await wait(0.2)
	var rival := str(s.rivals[0])
	await _hammer(rival, 90)
	var left := int(s.rival_state[rival].budget_left)
	var mine := _have(ids)
	check(mine != before, "auction: the first unit's in the truck")
	await _reopen()
	eq(_have(ids), mine, "auction: still yours after Continue")
	check(not HV.done_today("auction"), "auction: the sale's still on")
	await goto("venue_auction")
	await _until("the run sheet again", func(): return scene().current_view != null)
	s = scene()
	eq(s.units.map(func(u): return u.label), labels, "auction: the same sheet")
	eq([s.results[0].status, s.results[0].winner, s.results[1].status, s.results[1].winner], ["won", "you", "lost", rival], "auction: two units gone")
	eq(int(s.cur), 2, "auction: the third is up next")
	eq(int(s.rival_state[rival].budget_left), left, "auction: a rival's money stays spent")
	while Router.current_key == "venue_auction" and s.cur < s.units.size():
		s.skip_current()
	await _until("the drive home", func(): return Router.current_key == "hub" and not Router._busy)
	check(HV.done_today("auction"), "auction: over once the last unit's called")
	# next week's sale starts from its first unit
	GameState.day += 7
	GameState.minute = 600
	await goto("venue_auction")
	await _until("next week's sheet", func(): return scene().current_view != null)
	eq(int(scene().cur), 0, "auction: next week's sale is a new one")

func _tables() -> Array:
	return scene().stock.all.map(func(e): return [int(e.eid), str(e.inst.id), int(e.price)])

func _estate() -> void:
	_day(26)   # a Friday
	await goto("venue_estate")
	await _until("the house", func(): return scene()._browsing)
	var s = scene()
	s.snatch_enabled = false
	var all := _tables()
	var buy: Array = s._free_entries().slice(0, 3)
	var ids: Array = buy.map(func(e): return str(e.inst.id))
	var gone: Array = buy.map(func(e): return int(e.eid))
	s._pay(buy, 60)
	var mine := _have(ids)
	await _reopen()
	eq(_have(ids), mine, "estate: still yours after Continue")
	await goto("venue_estate")
	await _until("the house again", func(): return scene()._browsing)
	s = scene()
	eq(_tables(), all.filter(func(e): return not gone.has(e[0])), "estate: everything but what you bought is on the tables")
	check(s._free_entries().size() > 0, "estate: there's more to buy")
	# the rest as well, and back once more: nothing left to show
	s._pay(s.stock.all.duplicate(), 60)
	await _reopen()
	await goto("venue_estate")
	await _until("the way home from an empty house", func(): return Router.current_key == "hub" and not Router._busy)
	check(HV.done_today("estate"), "estate: over once everything's sold")

## In the city the doors close when the first lot's called: nothing is offered twice, and what you won is yours.
func _hartwells() -> void:
	_day(67, 720)
	GameState.HS().open_now()
	HW.open_now()
	HW.data()["intro"] = 60
	while not HW.sale_on():
		GameState.day += 1
	await goto("venue_hartwells", {"skip_arrival": true, "no_travel": true})
	var lots: Array = HW.catalogue().filter(func(l): return str(l.kind) in ["star", "fine", "set"]).slice(0, 2)
	for l in lots:
		HW.mark(l)
	var had := GameState.inventory.size()
	var s = scene()
	s._do("seat")
	await _until("the first lot", func(): return s.bid_view != null)
	var first = s.bid_view
	first.finished.emit({"winner": "you", "price": 200})
	await _until("the second lot", func(): return s.bid_view != null and s.bid_view != first)
	var mine := GameState.inventory.size()
	check(mine > had, "Hartwell's: the first lot's yours")
	await _reopen()
	eq(GameState.inventory.size(), mine, "Hartwell's: still yours after Continue")
	eq(HW.enter_reason(), "late", "Hartwell's: the doors are closed")
	await goto("venue_hartwells")
	await _until("the way back from the door", func(): return Router.current_key == "hub" and not Router._busy)
	eq(GameState.inventory.size(), mine, "Hartwell's: nothing more")
