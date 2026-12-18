extends "res://tools/test_base.gd"
## Rework step 17: favours by friendship tier (autoload/favours.gd "FV", scenes/hub/favour_ui.gd,
## data/favours.json, data/story/rw17_favours.vn). Each friend's favour unlocks at Friend, improves at
## Close friend and Kindred spirit, works once they've offered it (a short scene), pauses while the
## friendship has slipped (the rival band, a drop below the tier) and resumes by itself. Checks:
##   data_ok      every friend has a favour, three levels, a scene per level, no rel / money in the scenes
##   unlocks      levels per tier; nothing until offered; pending; page rows
##   each favour  Dot's rate, Ike's calls, Benny's page, June's finder, Marisol's preview, Gus's word,
##                Vivian's second opinion: what each does at each level
##   no_leak      offering and using every favour moves neither warmth nor rel
##   rival/drop   on the outs / below the tier: paused, back without a new scene; Vivian as a rival
##   guards       story days, the finale, Continue mode, game over
##   ui_hooks     the surfaces read FV (ledger, People page, price sheet, Swapline, week card, trip card,
##                auction, chat slip, visits)
##   save_load    favours saved; an old save (no "favours") loads with nothing offered
##   scene        FavourUI.tell plays the scene(s) and offers every level reached, no warmth
##   economy      the econ sim's average player with the average friendships (rw13 pacing) and with every
##                favour at Kindred from day 1 vs the plain average player, 84 days, three seeds
const FV := preload("res://autoload/favours.gd")
const FR := preload("res://autoload/friendship.gd")
const FavourUI := preload("res://scenes/hub/favour_ui.gd")
const DM := preload("res://scenes/booth/dot_minder.gd")
const BL := preload("res://scenes/booth/booth_logic.gd")
const ED := preload("res://scenes/venues/estate/estate_data.gd")
const Sim := preload("res://tests/lib/econ_sim.gd")
const NPCS := ["dot", "benny", "ike", "june", "marisol", "gus", "vivian"]
## The average season's friendships (rw13's pacing: Friend / Close / Kindred days)
const AVG_PLAN := {"dot": [[20, 2], [52, 3], [70, 4]], "benny": [[15, 2], [44, 3], [66, 4]], "ike": [[47, 2], [65, 3]],
	"june": [[38, 2]], "marisol": [[32, 2]]}
## Everyone Kindred from day 1 (an upper bound no real season reaches)
const CAP_PLAN := {"dot": [[1, 4]], "benny": [[1, 4]], "ike": [[1, 4]], "june": [[1, 4]], "marisol": [[1, 4]], "gus": [[1, 4]]}
const SEEDS := [7, 2024, 31337]

var lines: Array = []

func run() -> void:
	GameState.autosave_enabled = false
	PatinaSettings.ensure_loaded()
	var speed := PatinaSettings.text_speed
	PatinaSettings.text_speed = 1.0
	BL.register_cast()
	data_ok()
	unlocks()
	dot()
	ike()
	benny()
	june()
	marisol()
	gus()
	vivian()
	no_leak()
	rival_drop()
	guards()
	ui_hooks()
	save_load()
	await scene_play()
	PatinaSettings.text_speed = speed
	economy()
	GameState.autosave_enabled = true

# =============================================================================================
func fresh(d := 20, hh := 10) -> void:
	GameState.new_game()
	GameState.day = d
	GameState.minute = hh * 60
	GameState.money = 5000
	GameState.flags["p6_met_ike"] = true
	GameState.flags["p6_antique"] = {"met": true}
	GameState.flags["p5_met_gus"] = true
	GameState.flags["p5_met_marisol_estate"] = true
	for b in ["ch1_end", "w2_dot_diner", "w1_first_sunday", "ch2_marisol_sale", "w6_vivian_june", "w7_teapot_hunt"]:
		GameState.flags["beat_" + b] = true
	GameState.flags["vivian_first"] = "polite"
	FR.reset_best()
	var fc = GameState.friend_chat()
	if fc:
		fc.enabled = false

## Tier by warmth (never rel: the story's perks stay where they are).
func set_tier(npc: String, t: int) -> void:
	var e := FR.entry(npc)
	var want := int(FR.TIER_PTS[clampi(t, 0, 4)])
	e["warm"] = maxi(0, int(e.get("warm", 0)) + want - FR.points(npc))
	if FR.tier(npc) > t:
		e["warm"] = maxi(0, int(e.get("warm", 0)) - (FR.points(npc) - want))

func friend(npc: String, t: int) -> void:
	set_tier(npc, t)
	FV.tell(npc, FV.unlocked(npc))

func day_with(wd: int, from: int) -> int:
	for k in 14:
		if GameState.weekday_index(from + k) == wd and GameState.MS.event_on(from + k) == "":
			return from + k
	return from

func shelve(uid: String) -> void:
	for i in GameState.booth.size():
		if str(GameState.booth[i]) == "":
			GameState.booth[i] = uid
			return
	GameState.booth.append(uid)

func give(id: String, authentic := true) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = hash(id)
	var inst := ItemDB.make_instance(id, "antique", r, 0.3)
	inst["uid"] = GameState.next_uid()
	inst["authentic"] = authentic
	inst["paid"] = 10
	GameState.add_item(inst)
	return GameState.get_item(str(inst.uid))

# =============================================================================================
func data_ok() -> void:
	var src := FileAccess.get_file_as_string("res://data/story/rw17_favours.vn")
	check(src.length() > 2000, "rw17_favours.vn is there")
	for npc in NPCS:
		var d := FV.def(npc)
		check(not d.is_empty(), "%s has a favour (%s)" % [npc, str(d.get("name", ""))])
		eq((d.get("lines", []) as Array).size(), 4, "...three levels of what it does")
		eq((d.get("toast", []) as Array).size(), 4, "...three toasts")
		check(str(d.get("where", "")) != "" and str(d.get("paused", "")) != "" and str(d.get("offer", "")) != "", "...where / paused / offer lines")
		for l in range(1, 4):
			check(src.contains("label %s_f%d\n" % [npc, l]), "...scene %s_f%d" % [npc, l])
	var bad := 0
	for ln in src.split("\n"):
		var s := ln.strip_edges()
		if s.begins_with("rel ") or s.begins_with("money ") or s.begins_with("warm") or s.begins_with("call add_rel") or s.begins_with("call friendship") or s.begins_with("bg "):
			bad += 1
	eq(bad, 0, "the scenes move no rel, warmth or money and set no background (the caller's)")
	for w in ["Tomczak", "Pearl", "never once"]:
		check(not src.contains(w), "the scenes don't mention '%s'" % w)

func unlocks() -> void:
	fresh()
	for npc in NPCS:
		if npc == "vivian":
			continue
		eq(FV.unlocked(npc), 0, "%s: nothing at Acquaintance" % npc)
		set_tier(npc, 1)
		eq(FV.unlocked(npc), 0, "...nothing at Friendly")
		set_tier(npc, 2)
		eq(FV.unlocked(npc), 1, "...level 1 at Friend")
		eq(FV.level(npc), 0, "...but not working until offered")
		eq(FV.pending(npc), 1, "...offered next time")
		eq(str(FV.page_rows(npc)[0].state), "offer", "...the People page has it in red pen (to offer)")
		FV.tell(npc, 1)
		eq(FV.level(npc), 1, "...working once offered")
		eq(FV.pending(npc), 0, "...nothing more to offer")
		var rows := FV.page_rows(npc)
		eq(rows.size(), 2, "...the page: level 1 in ink and level 2 in pencil")
		eq(str(rows[1].state), "next", "...the next one up waits in pencil")
		set_tier(npc, 3)
		eq(FV.pending(npc), 2, "...Close: level 2 to offer")
		set_tier(npc, 4)
		eq(FV.pending(npc), 2, "...Kindred before Close was offered: both offered in one go (from 2)")
		FV.tell(npc, 3)
		eq(FV.level(npc), 3, "...Kindred: level 3")
		eq(FV.page_rows(npc).size(), 3, "...three rows, all in ink")
	# unmet: nothing
	fresh()
	GameState.flags.erase("p5_met_gus")
	set_tier("gus", 4)
	eq(FV.unlocked("gus"), 0, "not met: no favour whatever the warmth")

func dot() -> void:
	fresh()
	eq(snappedf(DM.rate(), 0.001), 0.15, "Dot's usual cut 15%")
	var want := [0.15, 0.12, 0.10, 0.08]
	for t in range(2, 5):
		friend("dot", t)
		eq(snappedf(DM.base_rate(), 0.001), want[t - 1], "Dot's favour at tier %d: %d%%" % [t, int(want[t - 1] * 100)])
	eq(DM.cut_of(100), 8, "...$8 on a $100 sale at the family rate")
	# a dev / old save's lower state.rate wins if lower
	DM.state()["rate"] = 0.05
	eq(snappedf(DM.base_rate(), 0.001), 0.05, "...a lower house rate (old save, dev) still wins")
	DM.state()["rate"] = 0.15
	# Pearl's help (Mall Standing) still comes off the friend's rate, floor 5%
	check(DM.rate() <= DM.base_rate(), "Mall Standing's discount applies on top (floor 5%)")

func ike() -> void:
	fresh(day_with(2, 20), 8)
	eq(FV.ike_call().size(), 0, "no favour: Ike doesn't ring")
	friend("ike", 2)
	var c := FV.ike_call()
	check(not c.is_empty(), "Friend, a Wednesday morning: Ike rings (day %d)" % GameState.day)
	if c.is_empty():
		return
	check(bool(c.inst.get("authentic", false)), "...the real thing")
	check(int(c.price) >= 3 and int(c.price) <= 60, "...at a thrift sticker ($%d)" % int(c.price))
	check(not FV.LK_is(c.inst), "...never Larkspur")
	eq(FV.ike_call(), c, "...one call a day, the same piece if asked again")
	eq(FV.ike_answer(true), "held", "yes: he holds it at the till")
	check(not FV.ike_waiting().is_empty(), "...waiting")
	eq(FV.ike_call().size() > 0 and str(FV.ike_call().state) == "held", true, "...the call is answered")
	var m0 := GameState.money
	var n0 := GameState.inventory.size()
	check(FV.ike_collect(), "collected at the till")
	eq(GameState.money, m0 - int(c.price), "...paid the sticker")
	eq(GameState.inventory.size(), n0 + 1, "...into stock")
	check(FV.ike_waiting().is_empty(), "...nothing waiting now")
	# Friend: held till closing tomorrow; then it lapses
	GameState.day += 7
	var c2 := FV.ike_call()
	check(not c2.is_empty(), "next Wednesday: another call")
	FV.ike_answer(true)
	eq(int(c2.until), GameState.day + 1, "...Friend: held till closing tomorrow")
	GameState.day += 2
	check(FV.ike_waiting().is_empty(), "...gone back on the rack the day after")
	# not on Saturdays below Kindred; Kindred: Saturdays too, and he drops it round
	GameState.day = day_with(5, GameState.day)
	eq(FV.ike_call().size(), 0, "Close: no Saturday call")
	friend("ike", 4)
	var c3 := FV.ike_call()
	check(not c3.is_empty(), "Kindred: Saturday calls too")
	var m1 := GameState.money
	eq(FV.ike_answer(true), "sent", "...he drops it round")
	eq(GameState.money, m1 - int(c3.price), "...paid now")
	GameState.money = 0
	GameState.day += 4
	var c4 := FV.ike_call()
	if not c4.is_empty():
		eq(FV.ike_answer(true), "short", "...not if the till can't cover it")
		eq(FV.ike_answer(false), "declined", "...no thanks")
	# Close: held three days
	fresh(day_with(2, 30), 8)
	friend("ike", 3)
	var c5 := FV.ike_call()
	FV.ike_answer(true)
	eq(int(c5.until), GameState.day + 3, "Close: held three days")
	# not once the day's over
	fresh(day_with(2, 30), 8)
	friend("ike", 2)
	GameState.minute = 21 * 60
	eq(FV.ike_call().size(), 0, "no call once the day's done")

func benny() -> void:
	fresh(20, 10)
	var ids := []
	for id in ItemDB.all_ids():
		var d := ItemDB.get_def(str(id))
		if d.get("loot", true) != false and str(d.get("set_id", "")) == "" and int(d.get("base_value", 0)) >= 30 and int(d.get("base_value", 0)) <= 200:
			ids.append(str(id))
		if ids.size() >= 5:
			break
	check(ids.size() >= 5, "five ordinary pieces to shelve")
	var us: Array = []
	for id in ids:
		var it := give(id)
		us.append(str(it.uid))
	shelve(us[0])
	shelve(us[1])
	shelve(us[2])
	shelve(us[3])
	eq(FV.set_cross(us[0], true), "off", "no favour: nothing goes on his page")
	friend("benny", 2)
	eq(FV.benny_slots(), 1, "Friend: one piece")
	eq(FV.set_cross(us[4], true), "Only pieces on your shelf.", "...only off your shelf")
	eq(FV.set_cross(us[0], true), "", "...on his page")
	eq(FV.set_cross(us[1], true), "full", "...one at a time")
	friend("benny", 3)
	eq(FV.set_cross(us[1], true), "", "Close: two")
	friend("benny", 4)
	eq(FV.set_cross(us[2], true), "", "Kindred: three")
	eq(FV.crossed().size(), 3, "...three on his page")
	# set aside as a gift: off his page
	GameState.get_item(us[2])["aside"] = "june"
	check(not FV.is_crossed(us[2]), "a piece set aside for a friend drops off his page")
	GameState.get_item(us[2]).erase("aside")
	# chance: fair tag better than a steep one; Kindred quicker
	var it0 := GameState.get_item(us[0])
	it0["ask_price"] = maxi(1, ItemDB.street_value(it0))
	var p_fair := FV.benny_p(it0)
	it0["ask_price"] = ItemDB.street_value(it0) * 3
	var p_steep := FV.benny_p(it0)
	check(p_fair > p_steep, "a fair tag sells quicker on his page (%.2f vs %.2f)" % [p_fair, p_steep])
	check(p_fair <= 0.6 and p_steep >= 0.03, "...within bounds")
	it0["ask_price"] = maxi(1, ItemDB.street_value(it0))
	# nights: sales at the tag, no fee, the slot freed
	var sold := 0
	var m := 0
	var got := 0
	for n in 40:
		var before := GameState.money
		var lines_ := FV.benny_night()
		got += GameState.money - before
		sold += lines_.size()
		for ln in lines_:
			check(str(ln).contains("no fee"), "...the morning line: " + str(ln))
		GameState.day += 1
		m += 1
		if FV.crossed().is_empty():
			break
	check(sold >= 1, "his followers buy within %d nights (%d sold)" % [m, sold])
	eq(int(GameState.stats.get("benny_sales", 0)), sold, "...counted")
	eq(int(GameState.stats.get("benny_takings", 0)), got, "...the tag in the till, no fee")
	check(BL.slot_of(us[0]) < 0 or not GameState.get_item(us[0]).is_empty(), "...sold off your shelf")

func june() -> void:
	fresh(20, 10)
	eq(FV.june_options().size(), 0, "no favour: nothing to ask June for")
	# a set started: its missing pieces
	var sid := ""
	for s in ItemDB.set_defs.keys():
		var sd := ItemDB.get_set(str(s))
		if str(s) != "larkspur" and not bool(sd.get("story", false)) and (sd.get("pieces", []) as Array).size() >= 2:
			sid = str(s)
			break
	check(sid != "", "a set to start")
	var first := str((ItemDB.get_set(sid).get("pieces", []) as Array)[0])
	give(first)
	friend("june", 2)
	var opts := FV.june_options()
	check(opts.size() >= 1 and str(opts[0].why).begins_with("for your"), "Friend: the missing pieces of a set you've started (%d)" % opts.size())
	for o in opts:
		check(not str(o.id).begins_with("larkspur"), "...never Larkspur (%s)" % str(o.id))
	var notebook_n := opts.filter(func(o): return str(o.why) == "in your notebook").size()
	eq(notebook_n, 0, "...not the notebook until Close")
	eq(FV.june_free(), 1, "...one request at a time")
	var q := FV.june_place(str(opts[0].id))
	check(not q.is_empty(), "a request placed")
	eq(int(q.ready), GameState.day + 7, "...Friend: about a week")
	eq(FV.june_free(), 0, "...no slot left")
	eq(FV.june_place(str(opts[0].id)).size(), 0, "...one at a time")
	for k in 6:
		GameState.day += 1
		FV.june_tick()
	eq(FV.june_found().size(), 0, "...not found yet on day 6")
	GameState.day += 1
	var news := FV.june_tick()
	eq(FV.june_found().size(), 1, "...found on day 7")
	check(news.size() == 1 and str(news[0]).contains("June rang"), "...the morning news says so")
	var f: Dictionary = FV.june_found()[0]
	check(bool(f.inst.get("authentic", false)) and int(f.price) > 0, "...the real thing, her ticket ($%d)" % int(f.price))
	var m0 := GameState.money
	check(FV.june_collect(f), "collected at Albright's")
	eq(GameState.money, m0 - int(f.price), "...paid her ticket")
	# Close: the notebook, five days; Kindred: two at a time, three days
	for id in ItemDB.all_ids():
		var dd := ItemDB.get_def(str(id))
		if dd.get("loot", true) != false and str(dd.get("set_id", "")) == "" and int(dd.get("rarity", 1)) <= 4 and int(dd.get("base_value", 0)) >= 20:
			GameState.notebook[str(id)] = {"seen": true}
			break
	friend("june", 3)
	check(FV.june_options().any(func(o): return str(o.why) == "in your notebook"), "Close: anything in your notebook too")
	friend("june", 4)
	eq(FV.june_free(), 2, "Kindred: two requests")
	var q2 := FV.june_place(str(FV.june_options()[0].id))
	eq(int(q2.ready), GameState.day + 3, "...about three days")
	# a find left a week goes in her window
	for k in 3:
		GameState.day += 1
		FV.june_tick()
	eq(FV.june_found().size(), 1, "found")
	for k in FV.JUNE_KEEP + 1:
		GameState.day += 1
		FV.june_tick()
	eq(FV.june_found().size(), 0, "...left a week: back in her window")

func marisol() -> void:
	fresh(18, 9)
	var d := 0
	friend("marisol", 2)
	for k in 14:
		if FV.preview_on(18 + k):
			d = 18 + k
			break
	check(d > 0, "a preview day (day %d, a %s)" % [d, ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"][GameState.weekday_index(d)]])
	eq(GameState.weekday_index(d), 3, "...the Thursday before her Friday sale")
	check(not FV.preview_on(d + 1), "...not on the sale day itself")
	GameState.day = d
	var pv := FV.preview_today()
	eq(int(pv.get("picks", 0)), 1, "Friend: one piece held")
	eq(int(pv.get("sale_day", 0)), d + 1, "...for tomorrow's sale")
	var stk := FV.preview_stock(d + 1)
	check(stk.size() >= 3, "...the sale's own pieces to look over (%d)" % stk.size())
	var full: Dictionary = ED.stock(d + 1, ED.family_for_day(d + 1))
	var e0: Dictionary = stk[0]
	eq(int(e0.fav_price), int(e0.price), "...at the sale's price (Friend)")
	var m0 := GameState.money
	var got := FV.preview_take(d + 1, [stk[0], stk[1]])
	eq(got.size(), 1, "...one taken")
	eq(GameState.money, m0 - int(e0.fav_price), "...paid")
	eq(FV.preview_today().size(), 0, "...once per preview")
	# tomorrow's sale: the held piece is gone from the floor
	full = ED.stock(d + 1, ED.family_for_day(d + 1))
	var n_all := (full.all as Array).size()
	FV.estate_filter(full, d + 1)
	eq((full.all as Array).size(), n_all - 1, "the sale opens without the piece you had held")
	eq((full.all as Array).filter(func(x): return int(x.eid) == int(e0.eid)).size(), 0, "...that one")
	# Kindred: three, at her floor
	fresh(d + 7, 9)
	friend("marisol", 4)
	pv = FV.preview_today()
	eq(int(pv.get("picks", 0)), 3, "Kindred: three pieces")
	var st2 := FV.preview_stock(int(pv.sale_day))
	check(st2.all(func(x): return int(x.fav_price) <= int(x.price)), "...at her floor")
	# late in the day: not enough time
	GameState.minute = 20 * 60
	eq(FV.preview_today().size(), 0, "too late in the day for an hour round the house")

func gus() -> void:
	fresh(day_with(2, 20), 9)
	var units := [{"label": "4A", "jackpot": false, "items": [{"id": "x"}]},
		{"label": "7C", "jackpot": true, "items": [{"id": first_item(), "standout": true}]}]
	eq(FV.gus_tip(units).size(), 0, "no favour: no word")
	friend("gus", 2)
	var t := FV.gus_tip(units)
	eq(int(t.get("i", -9)), 1, "Friend: he nods at the unit hiding something (%s)" % str(t.get("label", "")))
	eq(str(t.get("what", "")), "", "...but not what")
	eq(FV.gus_nod(), -1, "...not said yet")
	FV.gus_tip_given(t)
	eq(FV.gus_nod(), 1, "...the run sheet marks his nod")
	GameState.day += 3
	eq(FV.gus_tip(units).size(), 0, "Friend: once a week")
	friend("gus", 3)
	check(not FV.gus_tip(units).is_empty(), "Close: every sale")
	friend("gus", 4)
	check(str(FV.gus_tip(units).get("what", "")) != "", "Kindred: and what kind of thing (%s)" % str(FV.gus_tip(units).get("what", "")))
	var plain := [{"label": "1", "jackpot": false, "items": []}]
	GameState.day += 1
	eq(int(FV.gus_tip(plain).get("i", 0)), -1, "nothing hiding: he says so")

func first_item() -> String:
	for id in ItemDB.all_ids():
		if str(ItemDB.get_def(str(id)).get("category", "")) != "":
			return str(id)
	return ""

func vivian() -> void:
	fresh(60, 10)
	GameState.relationships["vivian"] = -2
	set_tier("vivian", 4)
	eq(FV.unlocked("vivian"), 0, "Vivian a rival: no favour, whatever the warmth")
	GameState.flags["beat_w9_vivian_truce"] = true
	GameState.relationships["vivian"] = 0
	set_tier("vivian", 2)
	FV.tell("vivian", FV.unlocked("vivian"))
	eq(FV.viv_left(), 1, "Friend: one look a week")
	var a := give(first_item())
	var b := give(first_item())
	var r := FV.viv_opinion(a)
	check(int(r.get("low", 0)) > 0 and int(r.get("high", 0)) >= int(r.get("low", 0)), "...her range $%d-$%d" % [int(r.get("low", 0)), int(r.get("high", 0))])
	check(bool(a.get("appraised", false)) and str(a.get("appraised_by", "")) == "vivian", "...it counts as appraised, by her")
	check(str(r.get("line", "")) != "", "...in her words")
	eq(FV.viv_left(), 0, "...used")
	check(FV.viv_block(b) != "", "...no more this week")
	check(FV.viv_block(a) != "", "...and not the same piece twice")
	GameState.day += 7
	eq(FV.viv_left(), 1, "next week: another")
	friend("vivian", 4)
	eq(FV.viv_left(), 6, "Kindred: six a week")
	var c := give(first_item(), false)
	FV.viv_opinion(c)
	check(bool(c.get("repro_known", false)), "Kindred: she always catches a copy")
	var lk := {"id": "larkspur_teapot", "uid": "zz"}
	check(FV.viv_block(lk) != "", "never a Larkspur piece")

func snapshot() -> Dictionary:
	var out := {}
	for npc in NPCS:
		out[npc] = [int(FR.entry(npc).get("warm", 0)), int(GameState.relationships.get(npc, 0))]
	return out

func no_leak() -> void:
	fresh(day_with(2, 40), 8)
	for npc in NPCS:
		if npc != "vivian":
			set_tier(npc, 4)
	GameState.flags["beat_w9_vivian_truce"] = true
	GameState.relationships["vivian"] = 0
	set_tier("vivian", 4)
	var s0 := snapshot()
	for npc in NPCS:
		FV.tell(npc, 3)
	FV.ike_call()
	FV.ike_answer(true)
	var it := give(first_item())
	shelve(str(it.uid))
	FV.set_cross(str(it.uid), true)
	for n in 5:
		FV.night()
	if not FV.june_options().is_empty():
		FV.june_place(str(FV.june_options()[0].id))
	FV.viv_opinion(give(first_item()))
	FV.gus_tip_given(FV.gus_tip([]))
	eq(snapshot(), s0, "offering and using every favour moves no warmth and no rel")

func rival_drop() -> void:
	fresh(30, 10)
	friend("dot", 3)
	eq(FV.level("dot"), 2, "Dot at Close: level 2")
	set_tier("dot", 2)
	eq(FV.level("dot"), 1, "dropped to Friend: back to level 1")
	check(FV.paused("dot"), "...level 2 paused")
	eq(FV.pending("dot"), 0, "...nothing new to offer")
	eq(snappedf(DM.base_rate(), 0.001), 0.12, "...12% meanwhile")
	var rows := FV.page_rows("dot")
	eq(str(rows[1].state), "paused", "...the page has it in pencil (on hold)")
	set_tier("dot", 3)
	eq(FV.level("dot"), 2, "back to Close: level 2 again, no new scene")
	eq(FV.pending("dot"), 0, "...nothing to offer again")
	# on the outs (story rel < 0): everything paused
	GameState.relationships["dot"] = -1
	eq(FV.level("dot"), 0, "on the outs: no favour")
	eq(snappedf(DM.base_rate(), 0.001), 0.15, "...her usual 15%")
	check(FV.paused("dot"), "...paused, not lost")
	GameState.relationships["dot"] = 0
	eq(FV.level("dot"), 2, "...mended: it's back")
	# Benny's page empties while paused
	fresh(30, 10)
	friend("benny", 2)
	var it := give(first_item())
	shelve(str(it.uid))
	FV.set_cross(str(it.uid), true)
	GameState.relationships["benny"] = -1
	eq(FV.crossed().size(), 0, "Benny on the outs: nothing on his page")
	eq(FV.benny_night().size(), 0, "...no sales")
	GameState.relationships["benny"] = 0
	eq(FV.crossed().size(), 1, "...back on it when it's mended")

func guards() -> void:
	# a town day: no offers, no call, no preview
	fresh(49, 8)
	for npc in NPCS:
		if npc != "vivian":
			set_tier(npc, 2)
	eq(load("res://autoload/chapters.gd").story_day(), "town", "day 49 is the town's")
	check(not FV.story_quiet(), "...not quiet")
	eq(FV.offer_at("booth").size(), 0, "...no favour offered")
	FV.tell("ike", 1)
	eq(FV.ike_call().size(), 0, "...Ike doesn't ring")
	# the finale's days: Ike doesn't ring on 83 (a Saturday), even at Kindred; in Continue mode he does
	fresh(83, 8)
	friend("ike", 4)
	eq(load("res://autoload/chapters.gd").story_day(), "finale", "day 83: the season's end")
	eq(FV.ike_call().size(), 0, "...no call")
	GameState.flags["free_play"] = true
	check(not FV.ike_call().is_empty(), "...in Continue mode the favours carry on")
	# a preview the Thursday before the last ordinary sale (day 82), not otherwise in the finale
	fresh(81, 8)
	friend("marisol", 2)
	check(FV.preview_on(81), "the Thursday before the season's last ordinary sale: a preview")
	GameState.force_open("estate", 84)
	GameState.force_open("estate", 83)
	check(not FV.preview_on(82) and not FV.preview_on(83), "...none for the finale's sales")
	# game over
	fresh(day_with(2, 30), 8)
	friend("ike", 2)
	GameState.flags["game_over"] = true
	eq(FV.ike_call().size(), 0, "game over: no calls")

func ui_hooks() -> void:
	var hooks := {
		"res://scenes/booth/dot_ledger.gd": "FV",
		"res://scenes/notebook/people_page.gd": "page_rows",
		"res://scenes/booth/price_sheet.gd": "set_cross",
		"res://scenes/booth/swapline_phone.gd": "_benny_section",
		"res://scenes/hub/week_card.gd": "preview_on",
		"res://scenes/hub/trip_card.gd": "marisol_preview",
		"res://scenes/venues/auction/auction.gd": "gus_tip",
		"res://scenes/hub/friend_chat.gd": "hear_favour",
		"res://scenes/hub/visits.gd": "_favour",
		"res://scenes/hub/hub.gd": "ike_call_flow",
		"res://scenes/venues/estate/estate.gd": "estate_filter",
		"res://autoload/game_state.gd": "FV.morning",
	}
	for p in hooks:
		check(FileAccess.get_file_as_string(p).contains(str(hooks[p])), "%s reads the favours (%s)" % [p.get_file(), hooks[p]])
	# the ledger card's slip says the rate
	fresh(30, 18)
	friend("dot", 2)
	var Ledger = load("res://scenes/booth/dot_ledger.gd")
	check(Ledger != null, "the ledger card loads")
	# the chat slip's favour line
	fresh(30, 10)
	set_tier("dot", 2)
	check(FV.offer_at("booth").has("dot") or not FR.here("dot", "booth"), "Dot at the till: a favour to offer at the booth")
	check(FavourUI.offer_line("dot") != "", "...her line: " + FavourUI.offer_line("dot"))

func save_load() -> void:
	fresh(30, 10)
	friend("june", 3)
	friend("dot", 4)
	var opts := FV.june_options()
	if not opts.is_empty():
		FV.june_place(str(opts[0].id))
	GameState.save_game(7)
	GameState.new_game()
	check(GameState.load_game(7), "a save with favours loads")
	eq(FV.told("june"), 2, "...June's favour as offered")
	eq(FV.level("dot"), 3, "...Dot's family rate")
	eq(FV.june_open().size(), 1 if opts.size() > 0 else 0, "...the request still open")
	# an old save: no "favours" key
	var d: Dictionary = GameState._to_dict()
	d.erase("favours")
	var f := FileAccess.open(GameState.SAVE_PATH % 7, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()
	GameState.new_game()
	check(GameState.load_game(7), "an old save (no favours) loads")
	eq(FV.told("dot"), 0, "...nothing offered yet")
	eq(FV.unlocked("dot"), 3, "...the friendship's still Kindred")
	eq(FV.pending("dot"), 1, "...Dot offers from level 1 next time (all three in one sitting)")
	eq(snappedf(DM.base_rate(), 0.001), 0.15, "...her usual rate until then")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.SAVE_PATH % 7))

func _drive(done: Array) -> void:
	for i in 900:
		if done[0]:
			return
		if VN.active:
			if VN._choice.visible:
				VN._choice._on_pick(0)
			else:
				VN._advance()
		await wait(0.02)

func scene_play() -> void:
	fresh(30, 10)
	set_tier("marisol", 4)
	var s0 := snapshot()
	var out := [false, 0]
	var cb := func(_sp, t): lines.append(str(t))
	VN.line_shown.connect(cb)
	var f := func():
		out[1] = await FavourUI.tell("marisol", "venue_estate")
		out[0] = true
	f.call()
	await _drive(out)
	VN.line_shown.disconnect(cb)
	check(out[0], "FavourUI.tell finishes")
	eq(int(out[1]), 3, "...Marisol offers all three levels in one sitting")
	eq(FV.level("marisol"), 3, "...working")
	eq(FavourUI.told_log.slice(-3).map(func(x): return int(x.lvl)), [1, 2, 3], "...in order")
	check(lines.size() >= 9, "...the scenes played (%d lines)" % lines.size())
	eq(snapshot(), s0, "...no warmth, no rel")
	check(not GameState.flags.has("fv_at"), "...the scene's place flag cleared")
	# every label plays to its end
	for npc in NPCS:
		for l in range(1, 4):
			var o2 := [false]
			var g := func():
				await VN.play(FV.SCRIPT, FV.label_for(npc, l))
				o2[0] = true
			g.call()
			await _drive(o2)
			check(o2[0], "%s plays" % FV.label_for(npc, l))

func economy() -> void:
	var rows := {"plain": [], "avg": [], "cap": []}
	for sd in SEEDS:
		for prof in rows:
			var S = Sim.new()
			if prof != "plain":
				S.favours_on = true
				S.friends_plan = AVG_PLAN if prof == "avg" else CAP_PLAN
			var o: Dictionary = S.play("average", 84, sd)
			rows[prof].append(o)
	var mean := func(k: String, p: String) -> float:
		var t := 0.0
		for o in rows[p]:
			t += float(o[k])
		return t / float(rows[p].size())
	var w_plain: float = mean.call("worth", "plain")
	var w_avg: float = mean.call("worth", "avg")
	var w_cap: float = mean.call("worth", "cap")
	print("economy, the average player over 84 days (mean of %d seeds):" % SEEDS.size())
	print("  plain           worth $%.0f  Dot's cut $%.0f" % [w_plain, mean.call("cut", "plain")])
	for p in ["avg", "cap"]:
		var fv := {}
		for o in rows[p]:
			for k in o.fav:
				fv[k] = int(fv.get(k, 0)) + int(o.fav[k])
		print("  %-14s  worth $%.0f (%+.1f%%)  Dot's cut $%.0f  Benny %.1f sold ($%.0f)  Ike %d ($%d paid, ~$%d worth)  June %d ($%d / $%d)  preview %d ($%d / $%d)" % [
			"friendly" if p == "avg" else "all Kindred d1", mean.call("worth", p), (mean.call("worth", p) / w_plain - 1.0) * 100.0, mean.call("cut", p),
			mean.call("benny_n", p), mean.call("benny", p), int(fv.ike_n) / SEEDS.size(), int(fv.ike_paid) / SEEDS.size(), int(fv.ike_val) / SEEDS.size(),
			int(fv.june_n) / SEEDS.size(), int(fv.june_paid) / SEEDS.size(), int(fv.june_val) / SEEDS.size(),
			int(fv.prev_n) / SEEDS.size(), int(fv.prev_paid) / SEEDS.size(), int(fv.prev_val) / SEEDS.size()])
		for o in rows[p]:
			check(not bool(o.over), "%s: no game over" % p)
	check(w_plain >= 18000.0 and w_plain <= 26000.0, "the plain average player lands where rw6 has it (~$20-22k: $%.0f)" % w_plain)
	check(w_avg > w_plain * 1.02, "friends' favours are worth having: +%.1f%% (over 2%%)" % ((w_avg / w_plain - 1.0) * 100.0))
	check(w_avg < w_plain * 1.15, "...but not dominant: under +15%% for a friendly season")
	check(w_cap < w_plain * 1.35, "...even every favour at Kindred from day 1 stays under +35%% (+%.1f%%)" % ((w_cap / w_plain - 1.0) * 100.0))
	check(mean.call("cut", "avg") < mean.call("cut", "plain"), "Dot's friend's rate shows in her cut ($%.0f vs $%.0f)" % [mean.call("cut", "avg"), mean.call("cut", "plain")])
	# Gus: the auction routine, his word at Kindred
	var g0: Array = []
	var g1: Array = []
	for sd in SEEDS:
		var S0 = Sim.new()
		g0.append(S0.play("mixed_june_gus", 56, sd))
		var S1 = Sim.new()
		S1.favours_on = true
		S1.friends_plan = {"gus": [[1, 4]]}
		g1.append(S1.play("mixed_june_gus", 56, sd))
	var tips := 0
	var won := 0
	var a0 := 0.0
	var a1 := 0.0
	for i in SEEDS.size():
		tips += int(g1[i].fav.gus_tips)
		won += int(g1[i].fav.gus_won)
		a0 += float(g0[i].worth)
		a1 += float(g1[i].worth)
	print("  Gus's word, June & Gus routine 8 weeks: %d tips, %d nodded units won; worth $%.0f vs $%.0f (%+.1f%%)" % [tips, won, a1 / SEEDS.size(), a0 / SEEDS.size(), (a1 / a0 - 1.0) * 100.0])
	check(tips >= 6, "Gus's word comes at his sales (%d)" % tips)
	check(a1 < a0 * 1.2, "...and isn't a jackpot machine (under +20%%)")
