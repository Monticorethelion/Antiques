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
##   round 2      Benny's absurd tags (no sale past 1.5x street, no floor), his slots after a tier drop,
##                June's finder's fee, Vivian never vouching / always catching a copy, Dot's rate stacking
##                with Pearl and what it kept you, Ike's drop-off at night, the preview's time and discount,
##                the sale's sleeper never on preview, history-free scenes, guards on June's card and the
##                People page's preview line, Gus's two doors and his word after the sale
##   (economy: tests/rw17_favour_econ_test.gd, the friendly / devoted / bound profiles)
const FV := preload("res://autoload/favours.gd")
const FR := preload("res://autoload/friendship.gd")
const FavourUI := preload("res://scenes/hub/favour_ui.gd")
const DM := preload("res://scenes/booth/dot_minder.gd")
const BL := preload("res://scenes/booth/booth_logic.gd")
const ED := preload("res://scenes/venues/estate/estate_data.gd")
const NPCS := ["dot", "benny", "ike", "june", "marisol", "gus", "vivian"]
const Sim := preload("res://tests/lib/econ_sim.gd")
const GSEEDS := [7, 2024, 31337]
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
	round2()
	gus_econ()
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
		var early := FV.tier_for(npc, 1) == 1
		eq(FV.unlocked(npc), 0, "%s: nothing at Acquaintance" % npc)
		set_tier(npc, 1)
		eq(FV.unlocked(npc), 1 if early else 0, "...%s at Friendly" % ("level 1" if early else "nothing"))
		set_tier(npc, 2)
		check(FV.unlocked(npc) >= 1, "...level 1 by Friend")
		eq(FV.level(npc), 0, "...but not working until offered")
		eq(FV.pending(npc), 1, "...offered next time")
		eq(str(FV.page_rows(npc)[0].state), "offer", "...the People page has it in red pen (to offer)")
		FV.tell(npc, 1)
		eq(FV.level(npc), 1, "...working once offered")
		set_tier(npc, FV.tier_for(npc, 1))
		eq(FV.pending(npc), 0, "...nothing more to offer at its tier")
		var rows := FV.page_rows(npc)
		eq(rows.size(), 2, "...the page: level 1 in ink and level 2 in pencil")
		eq(str(rows[1].state), "next", "...the next one up waits in pencil")
		set_tier(npc, FV.tier_for(npc, 2))
		eq(FV.pending(npc), 2, "...level 2 to offer at tier %d" % FV.tier_for(npc, 2))
		set_tier(npc, 4)
		eq(FV.pending(npc), 2, "...Kindred before level 2 was offered: offered in one go (from 2)")
		FV.tell(npc, 3)
		eq(FV.level(npc), 3, "...Kindred: level 3")
		eq(FV.page_rows(npc).size(), 3, "...three rows, all in ink")
	eq([FV.tier_for("gus", 1), FV.tier_for("gus", 2), FV.tier_for("gus", 3)], [1, 3, 4], "Gus: Friendly / Close / Kindred (you only meet him at the sale)")
	eq([FV.tier_for("vivian", 1), FV.tier_for("vivian", 2), FV.tier_for("vivian", 3)], [1, 2, 3], "Vivian: Friendly / Friend / Close")
	eq([FV.tier_for("dot", 1), FV.tier_for("dot", 2), FV.tier_for("dot", 3)], [2, 3, 4], "everyone else: Friend / Close / Kindred")
	# unmet: nothing
	fresh()
	GameState.flags.erase("p5_met_gus")
	set_tier("gus", 4)
	eq(FV.unlocked("gus"), 0, "not met: no favour whatever the warmth")

func dot() -> void:
	fresh()
	eq(snappedf(DM.rate(), 0.001), 0.15, "Dot's usual cut 15%")
	var want := [0.15, 0.09, 0.07, 0.05]
	for t in range(2, 5):
		friend("dot", t)
		eq(snappedf(DM.base_rate(), 0.001), want[t - 1], "Dot's favour at tier %d: %d%%" % [t, int(round(want[t - 1] * 100))])
		eq(FV.dot_pct(), int(round(want[t - 1] * 100)), "...what the scenes and the ledger say")
	eq(FV.dot_pct(0), 15, "...and without it")
	eq(DM.cut_of(100), 5, "...$5 on a $100 sale at the family rate")
	# subtracted from whatever her rate is (a dev / old save's lower rate keeps the favour felt), floor 5%
	DM.state()["rate"] = 0.12
	eq(snappedf(DM.base_rate(), 0.001), 0.02, "...points off a lower house rate too")
	eq(snappedf(DM.rate(), 0.001), 0.05, "...never under 5%")
	DM.state()["rate"] = 0.15
	# Pearl's help (Mall Standing) stacks: the favour is still felt at Destination
	var ms = GameState.MS
	ms.data()["tier"] = 2
	eq(FV.dot_pct(0), 13, "Destination without the favour: 13% (Pearl's help)")
	eq(FV.dot_pct(), 5, "...with the family rate: ten points more off (floor 5%)")
	friend("dot", 2)
	eq(FV.dot_pct(), 7, "...a friend's rate at Destination: 7%, six points under 13%")
	eq(MS_pct(), 7, "...the rw10 scenes' {dot_cut:2} agrees")
	ms.data()["tier"] = 0
	# the scene text never hard-codes a number: {dot_fav:<lvl>}
	var src := FileAccess.get_file_as_string("res://data/story/rw17_favours.vn")
	var dot_src := src.substr(src.find("label dot_f1"), src.find("label benny_f1") - src.find("label dot_f1"))
	var plain_txt := RegEx.create_from_string("\\{dot_fav:[0-3]\\}").sub(dot_src, "", true)
	var digits := 0
	for l in plain_txt.split("\n"):
		var ls := str(l).strip_edges()
		if ls.begins_with("label") or ls.begins_with("#") or ls.begins_with("show"):
			continue
		if RegEx.create_from_string("[0-9]").search(ls) != null:
			digits += 1
	eq(digits, 0, "Dot's scenes don't hard-code a number (only {dot_fav:n})")
	for w in ["Twelve", "Eight", "love language", "coffee without"]:
		check(not dot_src.contains(w), "...nor '%s'" % w)
	check(dot_src.contains("{dot_fav:1}") and dot_src.contains("{dot_fav:2}") and dot_src.contains("{dot_fav:3}"), "...they read {dot_fav:<level>}")
	friend("dot", 2)
	eq(VN._interp("{dot_fav:1}% not {dot_fav:0}%"), "9% not 15%", "...VN fills the tokens in")
	# what the friend's rate kept you: by sale, the week, and a Monday line
	fresh(day_with(4, 20), 12)
	friend("dot", 2)
	var it := give(first_item())
	var s0 := DM.sell("c_test", it, 200)
	eq(int(s0.cut), 18, "a $200 sale at 9%: $18 cut")
	eq(FV.dot_saved_today(), 12, "...kept you $12 (15% would be $30)")
	eq(int(GameState.stats.get("dot_saved", 0)), 12, "...counted for the season")
	GameState.day = day_with(0, GameState.day + 1)
	var ln := FV.dot_week_line()
	check(ln.contains("$12") and ln.contains("friend's rate"), "Monday: Dot says what it kept you last week: " + ln)
	eq(FV.dot_week_line(), "", "...once")

func MS_pct() -> int:
	return int(GameState.MS.dot_pct_at(2))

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
	# not on Saturdays below Kindred; Kindred: Saturdays too, and he drops it round that night
	GameState.day = day_with(5, GameState.day)
	eq(FV.ike_call().size(), 0, "Close: no Saturday call")
	friend("ike", 4)
	var c3 := FV.ike_call()
	check(not c3.is_empty(), "Kindred: Saturday calls too")
	var m1 := GameState.money
	var n1 := GameState.inventory.size()
	eq(FV.ike_answer(true), "sent", "...he'll drop it round")
	eq(GameState.money, m1 - int(c3.price), "...paid now")
	eq(GameState.inventory.size(), n1, "...but not in your stockroom yet: he's at the till all day")
	var nl := FV.night()
	eq(GameState.inventory.size(), n1 + 1, "...there by morning (the night)")
	check(nl.any(func(l): return str(l).contains("Ike dropped")), "...and the morning news says so")
	eq(GameState.money, m1 - int(c3.price), "...not paid twice")
	eq(FV.night().filter(func(l): return str(l).contains("Ike")).size(), 0, "...once")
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
	# chance: fair tag better than a steep one; none at all past 1.5x street (no floor); Kindred quicker
	var it0 := GameState.get_item(us[0])
	var st0 := maxi(1, ItemDB.street_value(it0))
	it0["ask_price"] = st0
	var p_fair := FV.benny_p(it0)
	it0["ask_price"] = int(st0 * 1.4)
	var p_steep := FV.benny_p(it0)
	it0["ask_price"] = int(ceil(st0 * 1.5)) + 1
	var p_over := FV.benny_p(it0)
	check(p_fair > p_steep and p_steep > 0.0, "a fair tag sells quicker on his page (%.3f vs %.3f at 1.4x)" % [p_fair, p_steep])
	eq(p_over, 0.0, "...past 1.5x the street price nobody on his page buys")
	check(FV.benny_word(it0) != "", "...and Benny says so: " + FV.benny_word(it0))
	check(p_fair <= 0.6, "...within bounds")
	it0["ask_price"] = st0
	eq(FV.benny_word(it0), "", "...not at a fair tag")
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
	for s_ in ItemDB.set_defs.keys():
		var sd := ItemDB.get_set(str(s_))
		if str(s_) != "larkspur" and not bool(sd.get("story", false)) and (sd.get("pieces", []) as Array).size() >= 2:
			sid = str(s_)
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
	check(bool(f.inst.get("authentic", false)) and int(f.price) > 0, "...the real thing ($%d)" % int(f.price))
	# round 2: her finder's fee: what it's worth plus 10%, never under her own ticket (not a flip)
	var AD = load("res://scenes/venues/antique_store/antique_data.gd")
	check(float(f.price) >= float(ItemDB.street_value(f.inst)) * 1.05, "...at what it's worth plus her fee ($%d for a $%d piece)" % [int(f.price), ItemDB.street_value(f.inst)])
	check(int(f.price) >= int(AD.price_for(f.inst)), "...never under her own ticket")
	var m0 := GameState.money
	check(FV.june_collect(f), "collected at Albright's")
	eq(GameState.money, m0 - int(f.price), "...paid")
	# Close: the notebook (by name, not dearest first), five days; Kindred: two at a time, three days
	var nb_ids: Array = []
	for id in ItemDB.all_ids():
		var dd := ItemDB.get_def(str(id))
		if dd.get("loot", true) != false and str(dd.get("set_id", "")) == "" and int(dd.get("rarity", 1)) <= 4 and int(dd.get("base_value", 0)) >= 20:
			GameState.notebook[str(id)] = {"seen": true}
			nb_ids.append(str(id))
			if nb_ids.size() >= 4:
				break
	friend("june", 3)
	var nbo: Array = FV.june_options().filter(func(o): return str(o.why) == "in your notebook")
	check(not nbo.is_empty(), "Close: anything in your notebook too")
	var nms: Array = nbo.map(func(o): return str(ItemDB.get_def(str(o.id)).get("name", "")))
	var srt := nms.duplicate()
	srt.sort()
	eq(nms, srt, "...listed by name, not dearest first")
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
	eq(int(pv.get("picks", 0)), 2, "Friend: two pieces held")
	eq(int(pv.get("sale_day", 0)), d + 1, "...for tomorrow's sale")
	eq(FV.preview_cost(), 120, "...the drive out and an hour round the house: two hours")
	var stk := FV.preview_stock(d + 1)
	check(stk.size() >= 3, "...the sale's own pieces to look over (%d)" % stk.size())
	var full: Dictionary = ED.stock(d + 1, ED.family_for_day(d + 1))
	var e0: Dictionary = stk[0]
	eq(int(e0.fav_price), int(round(float(e0.price) * 0.85)), "...fifteen percent off the ticket (Friend)")
	var m0 := GameState.money
	var got := FV.preview_take(d + 1, [stk[0], stk[1], stk[2]])
	eq(got.size(), 2, "...two taken")
	eq(GameState.money, m0 - int(e0.fav_price) - int(stk[1].fav_price), "...paid")
	eq(FV.preview_today().size(), 0, "...once per preview")
	# tomorrow's sale: the held pieces are gone from the floor, nothing else moved
	full = ED.stock(d + 1, ED.family_for_day(d + 1))
	var n_all := (full.all as Array).size()
	var ids_before: Dictionary = {}
	for x in full.all:
		ids_before[int(x.eid)] = str(x.inst.get("id", ""))
	FV.estate_filter(full, d + 1)
	eq((full.all as Array).size(), n_all - 2, "the sale opens without the pieces you had held")
	eq((full.all as Array).filter(func(x): return int(x.eid) == int(e0.eid)).size(), 0, "...that one")
	var moved := 0
	for x in full.all:
		if str(x.inst.get("id", "")) != str(ids_before[int(x.eid)]):
			moved += 1
	eq(moved, 0, "...and no other piece on the floor is overwritten")
	# Close: three, 20% off
	fresh(d + 7, 9)
	friend("marisol", 3)
	pv = FV.preview_today()
	eq(int(pv.get("picks", 0)), 3, "Close: three pieces")
	var stc := FV.preview_stock(int(pv.sale_day))
	eq(int(stc[0].fav_price), int(round(float(stc[0].price) * 0.8)), "...twenty percent off")
	# Kindred: four, at her floor
	friend("marisol", 4)
	pv = FV.preview_today()
	eq(int(pv.get("picks", 0)), 4, "Kindred: four pieces")
	var st2 := FV.preview_stock(int(pv.sale_day))
	check(st2.all(func(x): return int(x.fav_price) <= int(x.price)), "...at her floor")
	# late in the day: not enough time for the drive and the hour
	GameState.minute = GameState.DAY_END - FV.preview_cost()
	eq(FV.preview_today().size(), 0, "too late in the day for the drive and an hour round the house")

func gus() -> void:
	fresh(day_with(2, 20), 9)
	var units := [{"label": "4A", "jackpot": false, "items": [{"id": "x"}]},
		{"label": "7C", "jackpot": true, "items": [{"id": first_item(), "standout": true}]},
		{"label": "9F", "jackpot": false, "items": [{"id": "x"}]}]
	eq(FV.gus_tip(units).size(), 0, "no favour: no word")
	friend("gus", 1)
	var t := FV.gus_tip(units)
	eq(int(t.get("i", -9)), 1, "Friendly: his word is about the unit hiding something (%s)" % str(t.get("label", "")))
	eq((t.get("pair", []) as Array).size(), 2, "...narrowed to two doors, not named (%s)" % str(t.get("labels", [])))
	check((t.pair as Array).has(1), "...one of them the right one")
	eq(str(t.get("what", "")), "", "...and not what")
	eq(FV.gus_nods().size(), 0, "...not said yet")
	FV.gus_tip_given(t)
	eq(FV.gus_nods().size(), 2, "...the run sheet marks both doors")
	eq(FV.gus_nod(), -1, "...but no single nod")
	GameState.day += 3
	eq(FV.gus_tip(units).size(), 0, "Friendly: once a week")
	friend("gus", 2)
	eq(FV.level("gus"), 1, "Friend: still level 1 for Gus (his next is at Close)")
	friend("gus", 3)
	var t2 := FV.gus_tip(units)
	check(not t2.is_empty() and (t2.pair as Array).size() == 2, "Close: every sale, still two doors")
	friend("gus", 4)
	var t3 := FV.gus_tip(units)
	eq((t3.pair as Array).size(), 1, "Kindred: the one door")
	check(str(t3.get("what", "")) != "", "...and what kind of thing (%s)" % str(t3.get("what", "")))
	FV.gus_tip_given(t3)
	eq(FV.gus_nod(), 1, "...his nod on the run sheet")
	var plain := [{"label": "1", "jackpot": false, "items": []}]
	GameState.day += 1
	eq(int(FV.gus_tip(plain).get("i", 0)), -1, "nothing hiding: he says so")
	# after the sale he remembers his word
	GameState.day += 1
	FV.gus_tip_given(FV.gus_tip(units))
	var won := [{"status": "lost"}, {"status": "won", "winner": "you"}, {"status": "skipped"}]
	check(str(FavourUI.gus_after(won)[0]).contains("weather"), "after the sale, won his unit: " + str(FavourUI.gus_after(won)[0]))
	var lost := [{"status": "won", "winner": "you"}, {"status": "lost"}, {"status": "skipped"}]
	check(not FavourUI.gus_after(lost).is_empty(), "...lost it: " + str(FavourUI.gus_after(lost)[0]))
	GameState.day += 1
	eq(FavourUI.gus_after(won).size(), 0, "...nothing to say on a day without his word")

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
	set_tier("vivian", 1)
	FV.tell("vivian", FV.unlocked("vivian"))
	eq(FV.viv_left(), 1, "Friendly: one look a week")
	var a := give(first_item())
	var b := give(first_item())
	var r := FV.viv_opinion(a)
	check(int(r.get("low", 0)) > 0 and int(r.get("high", 0)) >= int(r.get("low", 0)), "...her range $%d-$%d" % [int(r.get("low", 0)), int(r.get("high", 0))])
	check(bool(a.get("appraised", false)) and str(a.get("appraised_by", "")) == "vivian", "...it counts as appraised, by her")
	check(str(r.get("line", "")).contains("Nothing wrong I can see"), "...a genuine piece: she sees nothing wrong, never vouches: " + str(r.get("line", "")))
	check(not str(r.get("line", "")).contains("is right") and not str(r.get("line", "")).contains("real thing"), "...never 'it's right' from a photo")
	eq(FV.viv_left(), 0, "...used")
	check(FV.viv_block(b) != "", "...no more this week")
	check(FV.viv_block(a) != "", "...and not the same piece twice")
	# a copy: always caught, at every level (the levels differ only in how many she'll look at)
	var caught := 0
	var n := 0
	for wk in 12:
		GameState.day += 7
		var c := give(first_item(), false)
		BL.auto_tag(c)
		var tag := int(c.ask_price)
		var rc := FV.viv_opinion(c)
		check(int(c.ask_price) < tag and int(c.ask_price) == BL.default_ask(c), "...the booth's own tag comes down with it ($%d, then $%d)" % [tag, int(c.ask_price)])
		n += 1
		if bool(c.get("repro_known", false)) and bool(rc.get("copy", false)) and str(rc.get("line", "")).contains("copy"):
			caught += 1
	eq(caught, n, "Friendly: she catches every copy (%d of %d)" % [caught, n])
	friend("vivian", 2)
	GameState.day += 7
	eq(FV.viv_left(), 3, "Friend: three a week")
	friend("vivian", 3)
	eq(FV.viv_left(), 6, "Close: six a week")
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
	eq(snappedf(DM.base_rate(), 0.001), 0.09, "...9% meanwhile")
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

# =============================================================================================
# round 2: the critic's findings, each with its regression
# =============================================================================================
func round2() -> void:
	# 1. Benny's page was a money printer: a ~$105 teapot tagged $5,250 sold at the tag in ~a month
	fresh(30, 10)
	friend("benny", 4)
	var tid := ""
	for id in ItemDB.all_ids():
		var d := ItemDB.get_def(str(id))
		if str(d.get("set_id", "")) == "" and d.get("loot", true) != false and int(d.get("base_value", 0)) >= 80 and int(d.get("base_value", 0)) <= 140:
			tid = str(id)
			break
	var tp := give(tid)
	shelve(str(tp.uid))
	tp["ask_price"] = 5250
	eq(FV.set_cross(str(tp.uid), true), "", "an absurd tag can still go on his page (%s, street $%d, tag $5,250)" % [tid, ItemDB.street_value(tp)])
	eq(FV.benny_p(tp), 0.0, "...but no follower will buy it")
	var sold := 0
	var said := 0
	for n in 90:
		for l in FV.benny_night():
			if str(l).contains("sold"):
				sold += 1
			if str(l).contains("Nobody on my page"):
				said += 1
		GameState.day += 1
	eq(sold, 0, "...ninety nights, no sale at an absurd tag")
	eq(said, 1, "...Benny says so once, after three nights")
	eq(int(GameState.stats.get("benny_takings", 0)), 0, "...no money printed")
	# a copy you haven't spotted: his followers know better, but Benny's word never gives it away
	var cp := give(tid, false)
	shelve(str(cp.uid))
	cp["ask_price"] = int(ItemDB.street_value(ItemDB._as_genuine(cp)))
	check(FV.benny_p(cp) < 0.05, "an unspotted copy tagged as the real thing barely sells on his page (%.3f)" % FV.benny_p(cp))
	eq(FV.benny_word(cp), "", "...and Benny's word doesn't give the copy away")
	# 2. his slots after a tier drop: Kindred 3 on his page, back to Close -> 2, the stored list trimmed
	fresh(30, 10)
	friend("benny", 4)
	var us: Array = []
	for k in 3:
		var it := give(first_item())
		shelve(str(it.uid))
		it["ask_price"] = ItemDB.street_value(it)
		us.append(str(it.uid))
		FV.set_cross(str(it.uid), true)
	eq(FV.crossed().size(), 3, "Kindred: three on his page")
	set_tier("benny", 3)
	eq(FV.benny_slots(), 2, "dropped to Close: two slots")
	eq(FV.crossed().size(), 2, "...two on his page, not 3/2")
	eq(FV.crossed(), us.slice(0, 2), "...the newest came off")
	eq((FV.ent("benny").x as Array).size(), 2, "...and the stored list is trimmed")
	var sells := 0
	for n in 60:
		sells += FV.benny_night().filter(func(l): return str(l).contains("sold")).size()
		GameState.day += 1
	check(GameState.get_item(us[2]).size() > 0, "...the third never sells off his page (%d sold)" % sells)
	# 10. Benny never offers over the phone (the scene is in person)
	fresh(day_with(1, 30), 10)
	set_tier("benny", 2)
	check(not FV.offer_at("venue_online").has("benny"), "Benny's favour isn't offered over Swapline")
	# 5. Vivian never calls a copy the real thing (checked above at every level); her offer isn't "Sit down"
	check(not str(FV.def("vivian").get("offer", "")).contains("Sit down"), "Vivian's offer line isn't 'Sit down' at a rope")
	# 7 / 12. scenes stand alone and keep clear of the main plot and other voices' lines
	var src := FileAccess.get_file_as_string("res://data/story/rw17_favours.vn")
	for w in ["Your last piece", "sold three of your pieces", "tackle box", "Okonkwo", "Mi casa", "love language", "coffee without",
			"Don't tell Linda", "Thirty-one", "thirty-one", "eleven years", "arrears", "Sit down", "Ashby", "Pruitt", "booth fourteen"]:
		check(not src.contains(w), "the favour scenes don't say '%s'" % w)
	for npc in NPCS:
		for l in [2, 3]:
			var a := src.find("label %s_f%d\n" % [npc, l])
			var b := src.find("\nend", a)
			var body := src.substr(a, b - a)
			for w in ["same as before", "last time", "your last", "again,"]:
				check(not body.contains(w), "%s_f%d stands on its own (no '%s')" % [npc, l, w])
	# 8. preview: the sale's sleeper is never on preview; notes show room and condition (FavourUI)
	fresh(18, 9)
	friend("marisol", 4)
	var pd := 0
	for k in 60:
		if FV.preview_on(18 + k) and GameState.jackpot_at("estate", 19 + k):
			pd = 18 + k
			break
	if pd > 0:
		var stk: Dictionary = ED.stock(pd + 1, ED.family_for_day(pd + 1))
		var jk: Array = (stk.all as Array).filter(func(x): return bool(x.get("jackpot", false)))
		var pv_ids: Array = FV.preview_stock(pd + 1).map(func(x): return int(x.eid))
		check(not jk.is_empty() and not pv_ids.has(int(jk[0].eid)), "the sale's sleeper (day %d) isn't on preview" % (pd + 1))
	else:
		check(true, "(no sleeper sale in the first 60 days to check)")
	var fsrc := FileAccess.get_file_as_string("res://scenes/hub/favour_ui.gd")
	check(fsrc.contains("condition_label") and fsrc.contains("dirt_label") and not fsrc.contains("\"her floor price\" if"), "the preview cards show room and condition, not 'her floor price' on every card")
	check(FileAccess.get_file_as_string("res://scenes/hub/trip_card.gd").contains("preview_cost"), "...the trip card charges the drive and the hour")
	# 11. June's card: not on game over or a big story day; People page: "today" only if it can happen today
	fresh(49, 10)
	friend("june", 2)
	check(not FV.story_quiet(), "day 49: the town's day")
	var jsrc := fsrc.substr(fsrc.find("static func june_request"), 600)
	check(jsrc.contains("game_over") and jsrc.contains("story_quiet"), "June's request card checks game over and the story day")
	fresh(18, 9)
	friend("marisol", 2)
	for k in 14:
		if FV.preview_on(18 + k):
			GameState.day = 18 + k
			break
	check(not FV.preview_today().is_empty(), "a preview day, morning: on")
	GameState.minute = GameState.DAY_END - 30
	eq(FV.preview_today().size(), 0, "...late: not today")
	var PP = load("res://scenes/notebook/people_page.gd")
	var st_lines: Array = PP._favour_state("marisol")
	check(not st_lines.any(func(l): return str(l).contains("today")), "...the People page doesn't say 'today' then (%s)" % str(st_lines))
	# 11. Ike's Kindred card says what really happens (in your stockroom by morning)
	check(fsrc.contains("in your stockroom by morning") and not fsrc.contains("dropped round tonight\"]"), "Ike's Kindred call says it comes by morning")
	# 13. the price sheet's favour buttons share the actions row (no extra 64 px row)
	var psrc := FileAccess.get_file_as_string("res://scenes/booth/price_sheet.gd")
	check(psrc.contains("_favour_row(arow, nf)"), "the price sheet's favour buttons are in the actions row")

## Gus's word in money: the June & Gus routine (the average player never goes to the auction), 12 weeks,
## his favour as the average season has it (Friendly d32: two doors, once a week) and devoted to him
## (Friendly d6 / Close d31 / Kindred d52), against the same routine without it. (The other favours:
## tests/rw17_favour_econ_test.gd.)
func gus_econ() -> void:
	var g0 := 0.0
	for sd in GSEEDS:
		var S0 = Sim.new()
		g0 += float(S0.play("mixed_june_gus", 84, sd).worth)
	for gp in [["average", [[32, 1]]], ["devoted", [[6, 1], [17, 2], [31, 3], [52, 4]]]]:
		var g1 := 0.0
		var tips := 0
		var won := 0
		for sd in GSEEDS:
			var S1 = Sim.new()
			S1.favours_on = true
			S1.friends_plan = {"gus": gp[1]}
			var o: Dictionary = S1.play("mixed_june_gus", 84, sd)
			g1 += float(o.worth)
			tips += int(o.fav.gus_tips)
			won += int(o.fav.gus_won)
		var gd := (g1 / g0 - 1.0) * 100.0
		print("rw17 Gus's word, %s (June & Gus routine, 12 weeks): %d tips, %d nodded units won; worth $%.0f vs $%.0f (%+.1f%%)" % [gp[0], tips, won, g1 / GSEEDS.size(), g0 / GSEEDS.size(), gd])
		check(tips >= 3, "Gus's word reaches the %s season's auction player (%d tips)" % [gp[0], tips])
		# rw18 round 2: withholding the regulars' story pieces reshuffles which pieces the sim's customers
		# buy, and the devoted figure moved from +11.1% to +12.2% with Gus's favour untouched; the bound
		# keeps a point of room for that noise.
		check(gd <= 13.0, "...and isn't a jackpot machine (%+.1f%%, at most +13%%)" % gd)
