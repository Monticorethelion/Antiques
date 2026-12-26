extends "res://tools/test_base.gd"
## P8: GameState rules — rent schedule, missed rent = game over (rw22), venue days, perk points,
## decor buffs and a save/load round trip. Run: tools/test.sh tests/p8_state_test.gd

func _sleep_to(d: int) -> void:
	while GameState.day < d and not bool(GameState.flags.get("game_over", false)):
		GameState.end_day()

func run() -> void:
	var GS = GameState
	# rent schedule
	eq(GS.rent_for_week(1), 200, "week 1 rent (the soft ramp)")
	eq(GS.rent_for_week(3), 350, "week 3 rent")
	eq(GS.rent_for_week(12), 600, "week 12 rent")
	check(GS.rent_for_week(6) > 350 and GS.rent_for_week(6) < 600, "rent rises")
	GS.new_game()
	eq(GS.day, 1, "day 1")
	eq(GS.days_until_rent(), 6, "rent in 6 days on Monday")
	eq(GS.weekday_index(), 0, "day 1 is Monday")

	# paid rent
	GS.money = 1000
	_sleep_to(8)
	eq(GS.money, 800, "week 1 rent paid")
	eq(GS.rent_log.size(), 1, "rent logged")
	check(bool(GS.rent_log[0].paid), "marked paid")

	# rw22 (Monti's rule): a rent night the till can't cover ends the run, in any week. No grace, no strikes, no loan.
	GS.money = 199 + 7
	_sleep_to(14)
	GS.money = 274
	_sleep_to(15)
	check(GS.flags.get("game_over") == true, "week 2: $1 short of the rent: the run ends")
	eq(str(GS.flags.get("game_over_reason", "")), "rent", "...over the rent")
	eq(int(GS.flags.get("game_over_short", 0)), 1, "...$1 short")
	eq(GS.rent_strikes, 0, "no strikes")
	eq(GS.rent_owed, 0, "nothing carried as owed")
	check(not GS.flags.has("dot_loan") or int(GS.flags.dot_loan) == 0, "no rescue loan")
	var ev: Array = GS.pending_events.filter(func(e): return str(e.get("type", "")) == "game_over")
	check(ev.size() == 1 and int(ev[0].owed) == 275 and int(ev[0].short) == 1 and int(ev[0].till) == 274, "the game-over event says the rent, the till and the gap (%s)" % str(ev))
	check(not bool(GS.rent_log[-1].paid), "the rent log shows it unpaid")
	# exactly enough is enough
	GS.new_game()
	GS.money = 200
	_sleep_to(8)
	check(GS.flags.get("game_over") != true and GS.money == 0, "exactly the rent: paid, the till at $0, still trading")
	eq(GS.rent_short_tonight(), 0, "not rent night: nothing short")
	# week 1 too: no early rescue
	GS.new_game()
	GS.money = 0
	_sleep_to(8)
	check(GS.flags.get("game_over") == true, "week 1 short: the run ends (no rescue loan)")
	eq(GS.day, 8, "...the night of day 7")
	# rent_short_tonight on rent day
	GS.new_game()
	GS.day = 7
	GS.money = 150
	eq(GS.rent_short_tonight(), 50, "rent night: $50 short")
	# Benny's teapot loan can wait; the rent can't
	GS.new_game()
	GS.money = 100000
	_sleep_to(9 * 7 + 1)
	GS.flags["benny_debt"] = 300
	GS.money = GS.rent_for_week(10) + 100
	_sleep_to(10 * 7 + 1)
	check(GS.flags.get("game_over") != true, "rent covered, Benny's loan not: no game over")
	eq(int(GS.flags.get("benny_debt", 0)), 300, "...Benny waits")
	check(bool(GS.flags.get("benny_debt_late", false)), "...and it's noted late")
	eq(GS.money, 100, "...the rent came out")
	GS.money = GS.rent_for_week(11) + 300
	_sleep_to(11 * 7 + 1)
	eq(int(GS.flags.get("benny_debt", 0)), 0, "paid Benny with a rent the till covers both")
	eq(GS.money, 0, "...both came out")
	# an old save with back rent, strikes and Dot's loan: migrated to a plain debt to Dot, never a game over by itself
	GS.new_game()
	GS.day = 30
	GS.money = 50
	GS.rent_owed = 120
	GS.rent_strikes = 1
	GS.rent_grace_until = 31
	GS.flags["dot_loan"] = 200
	var od := GS._to_dict()
	var fl := FileAccess.open(GS.SAVE_PATH % 6, FileAccess.WRITE)
	fl.store_string(JSON.stringify(od))
	fl.close()
	GS.new_game()
	check(GS.load_game(6), "an old save with back rent loads")
	eq(GS.rent_owed, 0, "back rent folded into Dot's loan")
	eq(GS.rent_strikes, 0, "late marks forgotten")
	eq(GS.rent_grace_until, 0, "no grace day")
	eq(int(GS.flags.get("dot_loan", 0)), 320, "Dot's loan: $200 + the $120 back rent")
	_sleep_to(34)
	check(GS.flags.get("game_over") != true, "the loan alone never ends the run (day %d)" % GS.day)
	GS.money = GS.rent_for_week(5) + 320
	_sleep_to(36)
	eq(int(GS.flags.get("dot_loan", 0)), 0, "repaid with a rent the till covers both")
	eq(GS.money, 0, "...rent and loan out of the till")
	# places in the booth come back where they were, also when one was stored a hair under a whole number
	GS.new_game()
	GS.flags["places"] = {"a": 68.9999983787537, "b": 3.99999980926514, "c": 12.5, "d": 40.0, "e": -68.9999983787537}
	GS.save_game(6)
	GS.load_game(6)
	eq(GS.flags.places, {"a": 69, "b": 4, "c": 12.5, "d": 40, "e": -69}, "near-whole numbers from a save")
	GS.new_game()
	GS.money = 150
	_sleep_to(2)
	# the pace line has something to say once a day has passed
	check(bool(GS.pace().known), "pace known after a day")

	# venues
	GS.new_game()
	check(GS.venue_open("thrift"), "thrift open Monday")
	check(not GS.venue_open("estate"), "estate closed Monday")
	check(not GS.venue_open("auction"), "auction closed Monday")
	eq(GS.days_until_open("estate"), 4, "estate opens Friday")
	eq(GS.days_until_open("auction"), 2, "auction opens Wednesday")
	GS.force_open("auction")
	check(GS.venue_open("auction"), "force_open")

	# perks
	GS.new_game()
	eq(GS.perk_points(), 1, "one starting point")
	var a0: float = GS.appraisal_skill()
	check(GS.buy_perk("keen_eye"), "buy keen eye")
	eq(GS.perk_points(), 0, "point spent")
	check(GS.appraisal_skill() > a0, "keen eye raises appraisal")
	check(not GS.can_buy_perk("dots_protege"), "no points left")
	GS.reputation = 50
	check(GS.perk_points() > 0, "reputation milestones earn points")

	# decor
	GS.money = 5000
	var d: Dictionary = GS.decor_defs()[0]
	check(GS.buy_decor(str(d.id)), "buy decor")
	GS.place_decor(str(d.slot), str(d.id))
	eq(str(GS.decor.get(str(d.slot), "")), str(d.id), "placed")

	# save / load round trip
	GS.player_name = "Tester"
	GS.set_flag("vow_stay", 1)
	GS.add_rel("dot", 3)
	GS.save_game(7)
	var snap: Dictionary = GS._to_dict()
	GS.new_game()
	check(GS.load_game(7), "load")
	for k in ["player_name", "money", "day", "reputation", "perks", "decor", "decor_owned", "rent_strikes", "perk_points_spent"]:
		eq(str(GS._to_dict()[k]), str(snap[k]), "round trip " + k)
	eq(GS.rel("dot"), 3, "relationship kept")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GS.SAVE_PATH % 7))

	# economy: day-18 midgame (rep 45, ~$2.5k sales, one story point) has only a handful of points
	GS.new_game()
	GS.reputation = 45
	GS.stats["sold_total"] = 2521
	GS.stats["perk_bonus"] = 1
	eq(GS.perk_points_earned(), 4, "midgame points are scarce")
	GS.reputation = 100
	GS.stats["sold_total"] = 30000
	GS.stats["perk_bonus"] = 2
	eq(GS.perk_points_earned(), 12, "season cap")
	# capstones wait for their chapter
	GS.perks = ["keen_eye", "dots_protege"]
	check(GS.perk_block_reason("rosalinds_margins").begins_with("Opens in Chapter"), "capstone gated by chapter")
	GS.set_flag("chapter", 3)
	eq(GS.perk_block_reason("rosalinds_margins"), "", "capstone opens in chapter 3")

	# specialties: the read, bench speed, the clothes rail, the network call
	GS.new_game()
	GS.perks = ["spec_art", "spec_clothing", "spec_clocks_tech", "clock_network"]
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var art: Dictionary = ItemDB.make_instance("river_landscape", "antique", r)
	art["authentic"] = false
	GS.add_item(art)
	check(art.has("spec_read") and bool(art.get("repro_known", false)), "art read exposes the fake")
	check(bool(art.get("appraised", false)), "art read appraises")
	var cup: Dictionary = ItemDB.make_instance("hollis_bluebird_teacup", "thrift", r)
	GS.add_item(cup)
	check(not cup.has("spec_read"), "no glass specialty, no read")
	GS._sync_slot_bonuses()
	eq(GS.booth_size, 9, "garment rail: +1 booth spot")
	eq(GS.booth.size() >= 9, true, "booth array grown")
	var clock: Dictionary = ItemDB.make_instance("mantel_clock", "thrift", r)
	GS.add_item(clock)
	var now: int = GS.abs_minute()
	GS.workshop_jobs.append({"uid": clock.uid, "kind": "repair", "done_at_abs_minute": now + 240, "started_at": now, "minutes": 240})
	GS._adjust_jobs()
	eq(int(GS.workshop_jobs[0].done_at_abs_minute) - now, 120, "clocks bench time halved")
	check(GS.is_on_bench(str(clock.uid)), "the clock is on the bench")
	GS.flags["call"] = {}
	GS.flags["network_first"] = true
	eq(str(GS.todays_call().kind) == "buyer" and str(GS.todays_call().get("uid", "")) == str(clock.uid), false, "a piece on the bench isn't offered to a buyer")
	GS.flags.erase("call")
	GS.workshop_jobs.clear()   # off the bench: now it can be sold
	GS.flags["network_first"] = true
	var c: Dictionary = GS.todays_call()
	eq(str(c.kind), "buyer", "network: first call is a buyer for the clock")
	var m0: int = GS.money
	eq(GS.accept_call(), "", "sell to the contact")
	check(GS.money > m0 and GS.get_item(str(clock.uid)).is_empty(), "contact paid and took the piece")

	# preset
	GS.load_preset("midgame")
	eq(GS.larkspur_count(), 1, "midgame holds the sugar bowl")
	GS.new_game()
