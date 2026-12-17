extends "res://tools/test_base.gd"
## Rework step 6, round 2 (critic fixes), the game changes:
## - Dot's loan: no game over in weeks 1-5. A second missed rent, or back rent still owed when the grace
##   runs out, is Dot's loan instead (flags.dot_loan, event "dot_loan"); the late mark stays; she's paid
##   back with a later rent the till covers both; from week 6 the old rule stands.
## - Dot's mark-downs: DM.markdown_plan() (balked pieces to what folks offered, not below cost unless the
##   piece has sat two weeks; stale pieces -10%, halved after two weeks) and DM.apply_markdowns().
## - The town's limit: a regular is only half as sated (SATED_KEEP_REGULAR); a sated customer says what
##   they bought and when (BL.sated_line); the shift report's word-of-mouth bar (BL.word_of_mouth).
## - Dot's dice follow the run (the market seed), so two runs don't meet the same browsers.

const BL := preload("res://scenes/booth/booth_logic.gd")
const DM := preload("res://scenes/booth/dot_minder.gd")
const SA := preload("res://scenes/booth/stock_age.gd")

func _rent_night(d: int) -> void:
	# the hub's night: end_day() at the end of day d
	GameState.day = d
	GameState.minute = 20 * 60
	GameState.pending_events.clear()
	GameState.end_day()

func _types() -> Array:
	return GameState.pending_events.map(func(e): return str(e.get("type", "")))

func run() -> void:
	BL.register_cast()
	loan()
	markdowns()
	sated()
	dot_dice()
	print("rw6 rescue / mark-downs / sated: checks run")

func loan() -> void:
	# week 1 short: a strike and the warning (unchanged), then the grace runs out still short: Dot's loan
	GameState.new_game()
	GameState.money = 120
	_rent_night(7)
	check(_types().has("rent_missed") and GameState.rent_strikes == 1, "week 1 short: a late mark and Dot's warning come first (%s)" % str(_types()))
	var owed := GameState.rent_owed
	check(owed == 200 - (120 - GameState.PARTIAL_RENT_FLOAT), "...the till down to the float, the rest owed ($%d)" % owed)
	GameState.money = 50
	for d in range(8, 11):
		_rent_night(d)
	check(not (GameState.flag("game_over") == true), "the grace runs out short in week 2: no game over")
	check(_types().has("dot_loan"), "...Dot lends the rest instead (%s)" % str(_types()))
	check(GameState.rent_owed == 0 and int(GameState.flags.get("dot_loan", 0)) == owed - 10, "...the back rent is cleared and written in her book ($%d lent, $10 from the till)" % int(GameState.flags.get("dot_loan", 0)))
	check(GameState.rent_strikes == 1, "...and the late mark stays")
	# week 2 rent missed again (a second strike would close the booth): Dot's loan again, still week 2
	GameState.money = 0
	_rent_night(14)
	check(not (GameState.flag("game_over") == true) and _types().has("dot_loan"), "a second missed rent in week 2: Dot's loan, not the end (%s)" % str(_types()))
	var loan_now := int(GameState.flags.get("dot_loan", 0))
	check(loan_now >= 275 and GameState.rent_strikes == 1, "...the loan grows by the week's rent ($%d) and the mark stays" % loan_now)
	# week 5 is still covered
	GameState.money = 0
	_rent_night(35)
	check(not (GameState.flag("game_over") == true), "week 5: still Dot's loan (RESCUE_WEEKS = %d)" % GameState.RESCUE_WEEKS)
	# week 6, short with a late mark: the old rule (the booth closes)
	GameState.money = 0
	_rent_night(42)
	check((GameState.flag("game_over") == true), "week 6 short with a late mark: the booth closes (the old rule)")
	# paying her back: a good rent night from week 6 on takes the loan too (with the float left)
	GameState.new_game()
	GameState.flags["dot_loan"] = 300
	GameState.money = 2000
	_rent_night(35)
	check(int(GameState.flags.get("dot_loan", 0)) == 300, "week 5's rent doesn't take the loan back yet")
	GameState.money = 2000
	_rent_night(42)
	check(int(GameState.flags.get("dot_loan", 0)) == 0 and _types().has("loan_repaid"), "week 6, the till covers both: Dot's paid back (%s)" % str(_types()))
	check(GameState.money == 2000 - GameState.rent_for_week(6) - 300, "...rent and loan, nothing more ($%d)" % GameState.money)
	GameState.flags["dot_loan"] = 500
	GameState.money = GameState.rent_for_week(7) + 100
	_rent_night(49)
	check(int(GameState.flags.get("dot_loan", 0)) == 500 and not _types().has("loan_repaid") and _types().has("rent_paid"), "a tight week: rent paid, the loan waits")
	# a fresh run has no loan (old saves: flags without dot_loan read as none)
	GameState.new_game()
	check(int(GameState.flags.get("dot_loan", 0)) == 0 and int(GameState.flags.get("dot_loans", 0)) == 0, "a new run has no loan")

func _put(id: String, slot: int, paid: int, ask: int, shelved: int) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = hash(id)
	var inst := ItemDB.make_instance(id, "thrift", r)
	inst["authentic"] = true
	inst["paid"] = paid
	inst["ask_price"] = ask
	GameState.add_item(inst)
	var it := GameState.get_item(str(inst.uid))
	GameState.booth[slot] = str(it.uid)
	it["shelved_day"] = shelved
	return it

func markdowns() -> void:
	GameState.new_game()
	GameState.day = 30
	BL.ensure_booth()
	for k in GameState.booth.size():
		GameState.booth[k] = ""
	var ids: Array = []
	for id in ItemDB.all_ids():
		var def := ItemDB.get_def(str(id))
		if str(def.get("set_id", "")) == "" and not str(id).begins_with("larkspur") and not bool(def.get("story", false)):
			ids.append(str(id))
		if ids.size() >= 6:
			break
	check(ids.size() >= 6, "found plain pieces to tag")
	var slots: Array = []
	for k in GameState.booth.size():
		slots.append(k)
	var fresh := _put(ids[0], slots[0], 20, 60, 29)
	var balked := _put(ids[1], slots[1], 20, 80, 26)
	balked["balk_offer"] = 50
	var balked_low := _put(ids[2], slots[2], 40, 90, 26)
	balked_low["balk_offer"] = 30
	var stale := _put(ids[3], slots[3], 20, 100, 21)
	var stale_cheap := _put(ids[4], slots[4], 90, 120, 21)
	var old := _put(ids[5], slots[5], 60, 100, 14)
	old["balk_offer"] = 10
	var plan := DM.markdown_plan()
	var by := {}
	for p in plan:
		by[str(p.uid)] = p
	check(not by.has(str(fresh.uid)), "a fresh piece nobody balked at: no mark-down")
	check(by.has(str(balked.uid)) and int(by[str(balked.uid)].to) == 50 and str(by[str(balked.uid)].why) == "offer", "a balked piece: down to what they'd pay ($80 -> $%d)" % int(by.get(str(balked.uid), {"to": -1}).to))
	check(by.has(str(balked_low.uid)) and int(by[str(balked_low.uid)].to) == BL.cost_floor(balked_low), "...but not below cost plus the margin while it's under two weeks ($%d)" % int(by.get(str(balked_low.uid), {"to": -1}).to))
	check(by.has(str(stale.uid)) and int(by[str(stale.uid)].to) == SA.markdown_price(100) and str(by[str(stale.uid)].why) == "stale", "a stale piece: the price sheet's -10%% ($100 -> $%d)" % int(by.get(str(stale.uid), {"to": -1}).to))
	check(not by.has(str(stale_cheap.uid)) or int(by[str(stale_cheap.uid)].to) >= BL.cost_floor(stale_cheap), "a stale piece already at cost isn't cut below it")
	check(by.has(str(old.uid)) and int(by[str(old.uid)].to) == 10 and str(by[str(old.uid)].why) == "clear", "two weeks on the shelf and someone offered $10: let it go ($%d)" % int(by.get(str(old.uid), {"to": -1}).to))
	check(int(plan[0].from) >= int(plan[-1].from), "the plan lists the biggest tags first")
	var n := DM.apply_markdowns(plan)
	check(n == plan.size(), "one tap takes them all (%d)" % n)
	check(BL.ask_of(balked) == 50 and not balked.has("balk_offer") and not bool(balked.get("tag_auto", false)), "...new tags, hand-set, the balk forgotten")
	check(SA.marked_down_day(stale) == GameState.day and not SA.is_stale(stale), "...a stale piece's cut counts as a mark-down (another week)")
	check(DM.markdown_plan().filter(func(p): return str(p.uid) == str(balked.uid)).is_empty(), "the next plan leaves a fixed tag alone")
	check(DM.apply_markdowns(plan) == 0, "taking the same plan twice changes nothing")
	# Dot remembers offers over the tag when people walk out on her
	GameState.load_preset("midgame")
	GameState.dot_minding = {}
	GameState.foot_traffic = {}
	GameState.minute = 9 * 60
	BL.ensure_booth()
	DM.set_on(true)
	for u in BL.booth_uids():
		var it := GameState.get_item(u)
		it["ask_price"] = maxi(1, int(ItemDB.market_value(it) * 2.0))
		it["shelved_day"] = GameState.day - 3
	GameState.advance_time(10 * 60)
	GameState.dot_catch_up(true)
	var remembered := 0
	for u in BL.booth_uids():
		if int(GameState.get_item(u).get("balk_offer", 0)) > 0:
			remembered += 1
	var lg: Dictionary = DM.take_log()
	check(not (lg.get("walkouts", []) as Array).is_empty(), "tags at twice market: people walk out on Dot (%d)" % (lg.get("walkouts", []) as Array).size())
	check(remembered > 0, "a walk-out leaves the piece the best offer heard (%d pieces)" % remembered)
	check(DM.markdown_plan().any(func(p): return str(p.why) == "offer"), "...and Dot's plan picks it up")

func sated() -> void:
	GameState.new_game()
	GameState.day = 9
	var cid := ""
	for c in BL.defs():
		cid = str(c)
		break
	var st := BL.cstate(cid)
	check(BL.sated_line(cid) == "", "nobody's sated before they buy")
	(st.bought as Array).append({"id": "rotary_phone", "price": 20, "day": 8})
	var line := BL.sated_line(cid)
	check(line != "" and "yesterday" in line, "a buyer from yesterday says so: '%s'" % line)
	st.bought = [{"id": "rotary_phone", "price": 20, "day": 7}]
	check(Palette.weekday(7) in BL.sated_line(cid), "...two days ago by the weekday: '%s'" % BL.sated_line(cid))
	st.bought = [{"id": "rotary_phone", "price": 20, "day": 5}]
	check(BL.sated_line(cid) == "", "after SATED_DAYS they've no excuse")
	st.bought = [{"id": "rotary_phone", "price": 20, "day": 9}]
	var k_new := BL.sated_keep(cid)
	st["regular"] = true
	var k_reg := BL.sated_keep(cid)
	check(is_equal_approx(k_new, BL.SATED_KEEP) and is_equal_approx(k_reg, BL.SATED_KEEP_REGULAR), "a regular is only half as sated (%.2f vs %.2f)" % [k_reg, k_new])
	check(1.0 - k_reg <= (1.0 - k_new) * 0.5 + 0.001, "...half the drop per purchase")
	# word of mouth bar
	GameState.reputation = 10
	GameState.stats["rep_word"] = 0.5
	var w := BL.word_of_mouth()
	check(is_equal_approx(float(w.progress), 0.5) and int(w.sales) == int(ceil(0.5 * BL.rep_sales_per_point() - 0.001)), "word of mouth: halfway, %d more happy sales ('%s')" % [int(w.sales), str(w.text)])
	GameState.reputation = 60
	check("slower" in str(BL.word_of_mouth().text), "a known name is told it spreads slower")
	GameState.reputation = 100
	check(float(BL.word_of_mouth().progress) == 1.0, "at 100 the bar is full")

func dot_dice() -> void:
	var sales := []
	for sd in [1, 2]:
		GameState.load_preset("midgame")
		GameState.market = {"seed": 20261217 + sd * 7919}
		GameState.dot_minding = {}
		GameState.foot_traffic = {}
		GameState.minute = 9 * 60
		BL.ensure_booth()
		DM.set_on(true)
		for u in BL.booth_uids():
			GameState.get_item(u)["shelved_day"] = GameState.day - 3
		GameState.advance_time(10 * 60)
		GameState.dot_catch_up(true)
		var lg: Dictionary = DM.take_log()
		sales.append([int(lg.get("visitors", 0)), (lg.get("sales", []) as Array).map(func(s): return str(s.cid))])
	check(DM.run_seed() != 0, "Dot's dice include the run's seed")
	check(str(sales[0]) != str(sales[1]), "two runs with different seeds don't meet the same browsers (%s vs %s)" % [str(sales[0]), str(sales[1])])
