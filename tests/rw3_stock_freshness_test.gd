extends "res://tools/test_base.gd"
## Rework step 3: fresh and stale stock (scenes/booth/stock_age.gd).
## - new arrivals (shelved within 2 days) lift the booth's appeal (+2 each, up to +8), catch the eye
##   (a regular's most) and, three or more, pull extra browsers
## - pieces 7+ days on the shelf go stale: they're passed over and the appeal drops with the number and
##   share of stale stock; a booth left alone for a week and a half loses appeal
## - one stamp (shelved_day): moving a piece between slots, or pulling it and putting it back the same
##   day (or the next), keeps its old day; rested off the shelf 3+ days it comes back as new
## - outs: a 10%+ mark-down on a stale tag buys it another week; "Rest stale" takes them all down
## - returning browsers remark on stale and new pieces; first-timers and walk-ins don't
## - stamps survive save/load; an old save (no stamps) loads with nothing new and nothing stale
## - Dot's "new arrivals are yours first" reads the same stamp

const BL := preload("res://scenes/booth/booth_logic.gd")
const SA := preload("res://scenes/booth/stock_age.gd")
const DM := preload("res://scenes/booth/dot_minder.gd")
const AppealCard := preload("res://scenes/booth/appeal_card.gd")

func setup_booth() -> void:
	GameState.load_preset("midgame")
	GameState.foot_traffic = {}
	GameState.dot_minding = {}
	GameState.tending_booth = false
	GameState.minute = GameState.DAY_START
	BL.ensure_booth()
	for it in GameState.inventory:
		if BL.slot_of(str(it.uid)) >= 0 or BL.is_listed(str(it.uid)) or BL.on_bench(str(it.uid)):
			continue
		if bool(it.get("story", false)) or str(it.id).begins_with("larkspur"):
			continue
		var s := BL.best_free_slot(it)
		if s >= 0:
			GameState.booth[s] = str(it.uid)
	for u in BL.booth_uids():
		var it := GameState.get_item(u)
		if int(it.get("ask_price", 0)) <= 0:
			it["ask_price"] = BL.default_ask(it)
	# everything went up three days ago: neither new nor stale
	set_age(BL.booth_uids(), 3)

func set_age(uids: Array, days: int) -> void:
	for u in uids:
		var it := GameState.get_item(str(u))
		it["shelved_day"] = GameState.day - days
		it.erase("off_shelf_day")
		it.erase("was_shelved_day")
		it.erase("marked_down_day")

## A piece in the stockroom that fits an open spot (making room if needed).
func stock_piece() -> String:
	for it in GameState.inventory:
		var u := str(it.uid)
		if BL.slot_of(u) >= 0 or BL.is_listed(u) or BL.on_bench(u) or bool(it.get("story", false)) or str(it.id).begins_with("larkspur"):
			continue
		return u
	return ""

func run() -> void:
	# --- the preset: shelves dressed a couple of days ago --------------------------------------------
	GameState.load_preset("midgame")
	var s0 := SA.summary()
	check(int(s0.n) > 6 and int(s0.fresh) == 0 and int(s0.stale) == 0, "the midgame preset's shelves are neither new nor stale (%d new, %d stale of %d)" % [int(s0.fresh), int(s0.stale), int(s0.n)])

	# --- fresh bump ----------------------------------------------------------------------------------
	setup_booth()
	var uids: Array = BL.booth_uids()
	check(uids.size() >= 10, "test set-up: a stocked booth (%d pieces)" % uids.size())
	var a0: int = BL.appeal().score
	var bv0 := BL.base_visitors(a0)
	set_age(uids.slice(0, 2), 0)
	var a2: int = BL.appeal().score
	eq(int(SA.summary().bonus), 4, "two new arrivals: +4")
	check(a2 == mini(100, a0 + 4), "two new arrivals lift the appeal by 4 (%d -> %d)" % [a0, a2])
	set_age(uids.slice(0, 6), 1)
	var a6: int = BL.appeal().score
	eq(int(SA.summary().fresh), 6, "pieces shelved yesterday still count as new")
	check(a6 == mini(100, a0 + 8), "six new arrivals: capped at +8 (%d -> %d)" % [a0, a6])
	var bv6 := BL.base_visitors(a6)
	check(bv6 > bv0 + 0.4, "three or more new arrivals pull extra browsers (%.2f -> %.2f)" % [bv0, bv6])
	var fit := GameState.get_item(str(uids[0]))
	check(SA.eye(fit, false) > 1.0 and SA.eye(fit, true) > SA.eye(fit, false), "a new arrival catches the eye, a regular's most")
	set_age(uids.slice(0, 6), 2)
	eq(int(SA.summary().fresh), 0, "two days on, they're no longer new")

	# --- stale penalty -------------------------------------------------------------------------------
	setup_booth()
	uids = BL.booth_uids()
	a0 = BL.appeal().score
	set_age(uids.slice(0, 3), 7)
	var sm := SA.summary()
	var a3: int = BL.appeal().score
	var want_pen := int(round(2.0 * 3 + 12.0 * 3.0 / float(uids.size())))
	eq(int(sm.stale), 3, "pieces 7 days on the shelf are stale")
	eq(int(sm.penalty), want_pen, "3 stale pieces: -2 each plus the share")
	check(a3 == maxi(0, a0 - want_pen), "the stale pieces drag the appeal down (%d -> %d)" % [a0, a3])
	set_age(uids.slice(0, 3), 6)
	eq(int(SA.summary().stale), 0, "6 days isn't stale yet")
	set_age(uids, 12)
	var aall: int = BL.appeal().score
	check(int(SA.summary().penalty) == int(SA.STALE_CAP) and aall < a0 - 15, "a booth gone stale throughout loses a lot (%d -> %d, -%d)" % [a0, aall, int(SA.summary().penalty)])
	var sit := GameState.get_item(str(uids[0]))
	check(SA.eye(sit, true) < 1.0, "a stale piece gets passed over")
	# the card explains
	set_age(uids, 3)
	set_age(uids.slice(0, 3), 9)
	set_age(uids.slice(3, 5), 0)
	var chips: Array = AppealCard.fresh_chips(BL.appeal().fresh)
	check(chips.size() == 2 and str(chips[0][0]) == "2 new arrivals" and str(chips[0][1]) == "+4", "the appeal card shows \"2 new arrivals +4\" (%s)" % str(chips))
	check(chips.size() == 2 and str(chips[1][0]) == "3 stale pieces" and str(chips[1][1]) == "−%d" % int(SA.summary().penalty), "the appeal card shows \"3 stale pieces −N\" (%s)" % str(chips))
	var tips: Array = BL.appeal().tips
	check(tips.any(func(t): return str(t).find("3 pieces have sat a week or more") >= 0), "Dot's tips name the stale stock")

	# --- pick weights: a stale piece is picked less often ----------------------------------------------
	setup_booth()
	uids = BL.booth_uids()
	var target := str(uids[0])
	var r := RandomNumberGenerator.new()
	var cids: Array = BL.defs().keys()
	var hits_neutral := 0
	var hits_stale := 0
	var hits_new := 0
	for pass_i in 3:
		set_age([target], [3, 10, 0][pass_i])
		r.seed = 5
		var ap: int = BL.appeal().score
		var h := 0
		for k in 600:
			if BL.pick_item(str(cids[k % cids.size()]), r, ap) == target:
				h += 1
		if pass_i == 0:
			hits_neutral = h
		elif pass_i == 1:
			hits_stale = h
		else:
			hits_new = h
	check(hits_stale < hits_neutral and hits_neutral < hits_new, "picked: stale %d < neutral %d < new %d (of 600 looks)" % [hits_stale, hits_neutral, hits_new])

	# --- a booth left alone loses its appeal ---------------------------------------------------------
	setup_booth()
	set_age(BL.booth_uids(), 0)
	var day_one: int = BL.appeal().score
	for k in 10:
		GameState.end_day()
	GameState.advance_time(10)
	var day_ten: int = BL.appeal().score
	check(day_ten < day_one - 15, "fill once and leave it: the appeal falls from %d to %d in ten days" % [day_one, day_ten])

	# --- one stamp: moving or same-day re-shelving is no refresh ---------------------------------------
	setup_booth()
	uids = BL.booth_uids()
	var u := str(uids[0])
	var it := GameState.get_item(u)
	set_age([u], 9)
	var old_day := int(it.shelved_day)
	var slot := BL.slot_of(u)
	# moved to another (free) spot
	GameState.booth[slot] = ""
	var other := BL.best_free_slot(it)
	if other == slot or other < 0:
		other = slot
	GameState.booth[other] = u
	GameState.advance_time(15)
	check(int(it.get("shelved_day", -1)) == old_day and SA.is_stale(it), "moving a piece along the shelf keeps its day")
	# pulled, time passes, put back the same day
	GameState.booth[BL.slot_of(u)] = ""
	GameState.advance_time(30)
	check(not it.has("shelved_day") and int(it.get("off_shelf_day", -1)) == GameState.day and int(it.get("was_shelved_day", -1)) == old_day, "taken down: the stamp comes off, remembered with the day it came down")
	check(SA.is_stale(it) and SA.rest_left(it) == SA.REST_DAYS, "a stale piece just pulled would go back up stale (rest %d days)" % SA.rest_left(it))
	GameState.booth[slot] = u
	GameState.advance_time(15)
	check(int(it.get("shelved_day", -1)) == old_day and SA.is_stale(it), "re-shelved the same day: still stale (no exploit)")
	check(not DM.is_new_arrival(it), "...and not a new arrival for Dot either")
	# pulled, put back two days later: still stale
	GameState.booth[slot] = ""
	GameState.advance_time(15)
	GameState.end_day()
	GameState.end_day()
	GameState.advance_time(5)
	check(SA.rest_left(it) == 1 and SA.is_stale(it), "two days' rest isn't enough (rest left %d)" % SA.rest_left(it))
	GameState.booth[slot] = u
	GameState.advance_time(5)
	check(int(it.get("shelved_day", -1)) == old_day and SA.is_stale(it) and not it.has("off_shelf_day"), "back up after two days: the old day, still stale")

	# --- rested 3+ days in the stockroom: fresh again ---------------------------------------------------
	GameState.booth[slot] = ""
	GameState.advance_time(5)
	for k in 3:
		GameState.end_day()
	GameState.advance_time(5)
	check(SA.rest_left(it) == 0 and not SA.is_stale(it), "three days' rest and it's ready to go back up")
	GameState.booth[slot] = u
	GameState.advance_time(5)
	check(int(it.get("shelved_day", -1)) == GameState.day and SA.state_of(it) == "new", "rested 3 days and re-shelved: a new arrival again")
	check(not it.has("off_shelf_day") and not it.has("was_shelved_day"), "the rest notes are cleared once it's back up")

	# --- rotate stale --------------------------------------------------------------------------------
	setup_booth()
	uids = BL.booth_uids()
	set_age(uids.slice(0, 4), 8)
	var nb := uids.size()
	var rot := SA.rotate_stale()
	eq(rot, 4, "Rest stale takes the 4 stale pieces down")
	check(BL.booth_uids().size() == nb - 4 and int(SA.summary().stale) == 0, "the booth has no stale stock left")
	var rested := GameState.get_item(str(uids[0]))
	check(not rested.has("shelved_day") and SA.is_stale(rested) and SA.rest_left(rested) == SA.REST_DAYS, "the rested pieces would go back up stale until they've rested")

	# --- mark-downs ----------------------------------------------------------------------------------
	setup_booth()
	uids = BL.booth_uids()
	var mk := GameState.get_item(str(uids[0]))
	set_age([uids[0]], 8)
	mk["ask_price"] = 200
	var tag := BL.ask_of(mk)
	check(not SA.note_price_change(mk, tag, int(tag * 0.95)), "a 5% trim doesn't count as a mark-down")
	check(SA.is_stale(mk), "...still stale")
	check(SA.note_price_change(mk, tag, int(floor(tag * 0.9))), "a 10% cut on a stale tag counts")
	check(not SA.is_stale(mk) and SA.state_of(mk) == "" and SA.days_to_stale(mk) == SA.STALE_DAYS, "marked down: another week before it's stale (not new, though)")
	var fresh_it := GameState.get_item(str(uids[1]))
	set_age([uids[1]], 2)
	check(not SA.note_price_change(fresh_it, 100, 50), "a mark-down on a piece that isn't stale changes nothing")
	check(not fresh_it.has("marked_down_day"), "...no mark-down day on it")

	# --- customers' remarks --------------------------------------------------------------------------
	setup_booth()
	uids = BL.booth_uids()
	set_age(uids.slice(0, 2), 9)
	var said := 0
	var stale_ok := true
	for cid in BL.defs():
		check(SA.remark(str(cid), -1).is_empty() and SA.remark(str(cid), GameState.day).is_empty(), "%s: no remark on a first visit or a second look the same day" % cid)
		var rk := SA.remark(str(cid), GameState.day - 3)
		if not rk.is_empty():
			said += 1
			stale_ok = stale_ok and str(rk[0]) == "stale_seen" and (uids.slice(0, 2) as Array).has(str(rk[1]))
	check(said > 0 and said < BL.defs().size(), "some returning browsers remark on it, not all (%d of %d)" % [said, BL.defs().size()])
	check(stale_ok, "what they remark on is the stale stock they saw last time")
	var ln := BL.fill(str(BL.GENERIC_LINES.stale_seen[0]), BL.item_words("brass_candlesticks" if not ItemDB.get_def("brass_candlesticks").is_empty() else str(GameState.get_item(str(uids[0])).id)))
	check(ln.begins_with("Still got the ") and ln.ends_with(", I see."), "\"%s\"" % ln)
	set_age(uids, 3)
	set_age(uids.slice(0, 1), 0)
	var said_new := ""
	for cid in BL.defs():
		var rk2 := SA.remark(str(cid), GameState.day - 2)
		if not rk2.is_empty():
			said_new = str(rk2[0])
			break
	eq(said_new, "new_seen", "a returning browser notices what's new since they came")
	check(SA.remark(str(BL.walkin_ids()[0]), -1).is_empty(), "a walk-in (never been before) says nothing")

	# --- save / load ---------------------------------------------------------------------------------
	setup_booth()
	uids = BL.booth_uids()
	set_age(uids.slice(0, 2), 0)
	set_age(uids.slice(2, 5), 10)
	var down := GameState.get_item(str(uids[5]))
	set_age([uids[5]], 9)
	GameState.booth[BL.slot_of(str(uids[5]))] = ""
	GameState.advance_time(5)
	var md := GameState.get_item(str(uids[6]))
	set_age([uids[6]], 8)
	SA.note_price_change(md, 100, 80)
	var before := SA.summary()
	var snap_down := [int(down.get("off_shelf_day", -1)), int(down.get("was_shelved_day", -1))]
	GameState.save_game(7)
	for x in GameState.inventory:
		x.erase("shelved_day")
	check(GameState.load_game(7), "the save loads")
	var after := SA.summary()
	check(int(after.fresh) == int(before.fresh) and int(after.stale) == int(before.stale) and int(after.penalty) == int(before.penalty), "new and stale survive save/load (%d new, %d stale)" % [int(after.fresh), int(after.stale)])
	var down2 := GameState.get_item(str(uids[5]))
	check(int(down2.get("off_shelf_day", -1)) == snap_down[0] and int(down2.get("was_shelved_day", -1)) == snap_down[1] and SA.is_stale(down2), "a resting piece's notes survive save/load")
	check(not SA.is_stale(GameState.get_item(str(uids[6]))), "a mark-down survives save/load")
	# an old save: no stamps at all
	var f := FileAccess.open(GameState.SAVE_PATH % 7, FileAccess.READ)
	var raw: Dictionary = JSON.parse_string(f.get_as_text())
	f.close()
	for x in raw.get("inventory", []):
		for k in ["shelved_day", "off_shelf_day", "was_shelved_day", "marked_down_day"]:
			x.erase(k)
	var w := FileAccess.open(GameState.SAVE_PATH % 7, FileAccess.WRITE)
	w.store_string(JSON.stringify(raw))
	w.close()
	check(GameState.load_game(7), "an old save loads")
	var old := SA.summary()
	check(int(old.n) > 0 and int(old.fresh) == 0 and int(old.stale) == 0, "an old save's shelves are neither new nor stale (%d new, %d stale of %d)" % [int(old.fresh), int(old.stale), int(old.n)])
	check(BL.booth_uids().all(func(x): return int(GameState.get_item(str(x)).get("shelved_day", -1)) == GameState.day - 2), "...stamped as up since the day before yesterday")
	check(BL.booth_uids().all(func(x): return not DM.is_new_arrival(GameState.get_item(str(x)))), "...and all Dot's to sell")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.SAVE_PATH % 7))
