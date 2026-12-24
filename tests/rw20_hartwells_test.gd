extends "res://tools/test_base.gd"
## Rework step 20: Hartwell's, the auction house in the city (autoload/hartwells.gd "HW", scenes/venues/
## hartwells/, data/story/rw20_hartwells.vn, Pip in data/cast.json). Checks:
##   data        Pip in the cast with every portrait, the saleroom, the star lots (rarity 5, loot false, art,
##               styles, never in a loot roll), the VN's labels, the router key, the hub's pin
##   unlock      the catalogue's morning: from day 59 (after the truce), Talked about, a quiet morning (the
##               story-day guard: not a town / finale / story day), early, not after the season unless playing
##               on (Continue mode); at once when a Larkspur piece is bound for the room; the hook opens it
##   schedule    every other Thursday (67, 81; 95 in Continue mode), none on the finale days, venue_open,
##               enter_reason (locked / day / late / done / night), the next sale, the consign sale
##   catalogue   deterministic, two stars + three fine + a set, estimates, genuine, numbers stable, looking
##               changes nothing (uid counter, rng), viewing (time, your read), marks
##   bidding     bid_auto: the premium on top, cash-capped, the reserve; win(): paid split, hw_from, the
##               house's guarantee; resolve(); the bid view itself (headless, fast clock, auto bidder)
##   consign     the desk: commission, reserve never above the low estimate, bought in (fee, home again), at
##               most three, the floor, every block (Larkspur, keepsake, chapter, gift, bench...), settled at
##               the sale in the room or that night; the fresh-to-market lift, not for pieces bought here
##   copies      a copy at the desk is found out (known copy, fee, kept), never a copy among the house's lots
##   exploits    no bids on your own lot (mark refused, bid_auto), the buy-back loop loses money (simulated
##               across sales), FRESH_DAYS lock, reserve abuse costs the fee, no reputation / standing / warmth
##   larkspur    the city buyer consigns here once open (else Vivian); the Panama hat always; the lot at the
##               first sale CATALOGUE_DAYS on; all in never above the chain's price (rival and partner terms);
##               won: back through the registry; lost or skipped: Vivian has it, never gone; the guarantee
##   save_load   a consignment survives save/load; an old save (no hartwells) loads locked; Continue mode
##   scenes      every label plays (no rel / warmth / money moves); intro opens the room; the copy line
##   facts       ages and years (Pip 59, 1931, thirty years at the rostrum), the premium and commission as
##               the scenes say them
##   (economy: tests/rw20_hartwells_econ_test.gd)
const HW := preload("res://autoload/hartwells.gd")
const LK := preload("res://autoload/larkspur.gd")
const LC := preload("res://autoload/lark_chains.gd")
const MS := preload("res://autoload/mall_standing.gd")
const CH := preload("res://autoload/chapters.gd")
const FR := preload("res://autoload/friendship.gd")
const BL := preload("res://scenes/booth/booth_logic.gd")
const HV := preload("res://scenes/hub/hub_venues.gd")
const HWBid := preload("res://scenes/venues/hartwells/hw_bid.gd")

func run() -> void:
	GameState.autosave_enabled = false
	PatinaSettings.ensure_loaded()
	var speed := PatinaSettings.text_speed
	PatinaSettings.text_speed = 1.0
	BL.register_cast()
	data_ok()
	unlock()
	schedule()
	catalogue()
	bidding()
	await bid_view()
	consign()
	copies()
	exploits()
	larkspur()
	await lark_live()
	lark_in_season()
	r2_fixes()
	star_lots()
	season_end()
	save_load()
	facts()
	await scenes()
	PatinaSettings.text_speed = speed
	GameState.autosave_enabled = true
	print("rw20 hartwells: every section ran (%d failures)" % failures)

# =============================================================================================
func fresh(d := 67, hh := 8, tier := 1) -> void:
	GameState.new_game()
	GameState.stats["run_id"] = "rw20_test"
	GameState.day = d
	GameState.minute = hh * 60
	GameState.money = 30000
	for b in ["ch1_end", "w2_dot_diner", "w1_first_sunday", "ch2_marisol_sale", "w6_vivian_june", "w7_teapot_hunt", "w9_vivian_truce"]:
		GameState.flags["beat_" + b] = true
	MS.data()["tier"] = tier
	var fc = GameState.friend_chat()
	if fc:
		fc.enabled = false

func open_up(d := 67, hh := 8) -> void:
	fresh(d, hh)
	HW.open_now()

func give(id: String, authentic := true, paid := 10) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = hash(id + str(GameState._uid_counter))
	var inst := ItemDB.make_instance(id, "antique", r, 0.3)
	inst["uid"] = GameState.next_uid()
	inst["authentic"] = authentic
	inst["paid"] = paid
	inst["condition"] = 85
	inst.erase("repro_known")
	GameState.add_item(inst)
	return GameState.get_item(str(inst.uid))

func snapshot() -> Dictionary:
	var out := {}
	for npc in ["dot", "benny", "ike", "june", "marisol", "gus", "vivian", "hazel"]:
		out[npc] = [int(FR.entry(npc).get("warm", 0)), int(GameState.relationships.get(npc, 0))]
	return out

func quiet_thursday(from: int) -> int:
	for k in 60:
		var d := from + k
		if HW.sale_on(d) and CH.story_day(d) == "":
			return d
	return from

# =============================================================================================
func data_ok() -> void:
	check(Palette.cast.has("pip"), "Pip is in the cast")
	eq(int(Palette.cast.get("pip", {}).get("age", 0)), 59, "Pip is 59")
	for ex in ["neutral", "smile", "laugh", "worried", "annoyed", "surprised", "thinking"]:
		check(ResourceLoader.exists("res://art/characters/pip/%s.svg" % ex), "Pip's %s portrait" % ex)
	check(ResourceLoader.exists("res://art/backgrounds/hartwells_saleroom.svg"), "the saleroom background")
	check(ResourceLoader.exists("res://scenes/venues/hartwells/hartwells.tscn"), "the venue scene")
	check(FileAccess.get_file_as_string("res://autoload/router.gd").contains("\"venue_hartwells\": \"res://scenes/venues/hartwells/hartwells.tscn\""), "the router knows it")
	check(HV.VENUES.has("hartwells") and bool(HV.VENUES.hartwells.get("painted", false)), "the hub has its pin")
	for id in HW.STAR:
		var d := ItemDB.get_def(id)
		check(not d.is_empty(), "star lot %s exists" % id)
		eq(int(d.get("rarity", 0)), 5, "%s is rarity 5" % id)
		check(d.get("loot", true) == false, "%s never comes out of a loot table" % id)
		check(ResourceLoader.exists("res://art/items/%s.svg" % id), "%s has art" % id)
		check(ItemDB.styles_of(id).size() >= 1, "%s has a style" % id)
		check(not str(d.get("name", "")).begins_with("The"), "%s's name doesn't start with The" % id)
		var WSc: GDScript = load("res://scenes/workshop/ws_common.gd")
		check(WSc.MATERIALS.has(WSc.material({"id": id})), "%s is a workshop material (%s)" % [id, WSc.material({"id": id})])
	for id in HW.FINE:
		check(not ItemDB.get_def(id).is_empty(), "fine lot %s exists" % id)
	for id in HW.SET_LOTS:
		check(not ItemDB.get_set(id).is_empty(), "set lot %s exists" % id)
	var r := RandomNumberGenerator.new()
	var leaked := 0
	for i in 400:
		r.seed = i
		var it := ItemDB.roll_item("antique", r, {})
		if not it.is_empty() and HW.STAR.has(str(it.id)):
			leaked += 1
	eq(leaked, 0, "no star lot ever rolls out of the antique store's table")
	var src := FileAccess.get_file_as_string("res://data/story/rw20_hartwells.vn")
	for l in ["intro", "first", "lark", "lark_partner", "lark_won", "vivian", "panama", "copy"]:
		check(src.contains("label %s\n" % l), "the VN has %s" % l)

# =============================================================================================
func unlock() -> void:
	fresh(58, 8)
	check(not HW.intro_due(), "not before day 59 (the truce is day 58)")
	fresh(HW.FIRST_DAY, 8, 0)
	check(not HW.intro_due(), "not while the Nest is Sleepy")
	var qd := HW.FIRST_DAY
	while CH.story_day(qd) != "":
		qd += 1
	fresh(qd, 8)
	check(HW.intro_due(), "day %d, Talked about, a quiet morning: the catalogue comes" % qd)
	GameState.flags.erase(HW.TRUCE)
	check(not HW.intro_due(), "...only once the truce has played (review: keyed on the beat, not the day)")
	GameState.flags[HW.TRUCE] = true
	GameState.minute = 12 * 60
	check(not HW.intro_due(), "not after eleven")
	# the story-day guard
	var sd := -1
	# (rw22: a story day of the story's own, not a festival: a festival's morning before it opens is quiet)
	for d in range(59, 84):
		if CH.story_day(d, false) != "":
			sd = d
			break
	if sd > 0:
		fresh(sd, 8)
		check(not HW.intro_due(), "not on a story / town day (day %d: %s)" % [sd, CH.story_day(sd)])
	fresh(83, 8)
	check(not HW.intro_due(), "not on the finale")
	fresh(90, 8)
	GameState.flags["season_over"] = true
	check(not HW.intro_due(), "not after the season")
	GameState.flags["free_play"] = true
	var cd := 90
	while CH.story_day(cd) != "":
		cd += 1
	GameState.day = cd
	check(HW.intro_due(), "Continue mode: it comes")
	# a Larkspur piece bound for the room: whatever the tier
	fresh(86, 8, 0)
	GameState.flags["season_over"] = true
	GameState.flags["free_play"] = true
	GameState.flags["finale_done"] = 1
	LK.move("larkspur_vase", "elsewhere", "panama_dealer", "test")
	check(HW.lark_owed(), "the Panama hat has it, bound for Hartwell's: the catalogue's owed already")
	LK.move("larkspur_vase", "elsewhere", "hartwells", "test")
	check(HW.lark_owed(), "consigned to Hartwell's: owed")
	var dd := 86
	while CH.story_day(dd) != "":
		dd += 1
	GameState.day = dd
	check(HW.intro_due(), "...the catalogue comes at once, Sleepy or not")
	HW.hook(["open"])
	check(HW.unlocked() and HW.intro_seen(), "call hartwells open: on the map")
	check(not HW.intro_due(), "...and only once")
	check(HV.order().has("hartwells"), "the hub shows its pin")

# =============================================================================================
func schedule() -> void:
	fresh(60, 8)
	check(not HV.order().has("hartwells"), "no pin before it opens")
	eq(HW.enter_reason(), "locked", "locked before the catalogue")
	check(not GameState.venue_open("hartwells"), "venue_open: not before it opens")
	HW.open_now()
	var days: Array = []
	for d in range(1, 120):
		if HW.sale_on(d):
			days.append(d)
	for d in days:
		eq(GameState.weekday_index(d), HW.SALE_WD, "day %d is a Thursday" % d)
	eq(str(days), str([67, 74, 81, 88, 95, 102, 109, 116]), "every Thursday from day 67")
	check(not HW.sale_on(60), "none before day 67")
	check(not HW.sale_on(83) and not HW.sale_on(84), "nothing on the finale's days")
	eq(HW.next_sale(60), 67, "next sale from day 60: 67")
	eq(HW.consign_sale(67), 74, "consigned on 67: the 74 sale")
	check(HW.in_season(81) and not HW.in_season(88), "in the season: 67, 74, 81 (88 is after the finale)")
	GameState.flags["free_play"] = true
	check(HW.in_season(88), "...and every sale once you play on")
	GameState.flags.erase("free_play")
	eq(HW.day_short(67), "Thu, day 67", "the pin's tag, eight days ahead (review: not just \"Thu\")")
	GameState.day = 67
	check(GameState.venue_open("hartwells"), "venue_open on 67")
	GameState.minute = 8 * 60
	eq(HW.enter_reason(), "", "8 AM on a sale day: you can go")
	GameState.minute = 12 * 60
	eq(HW.enter_reason(), "", "noon: you can still go (there at half past one)")
	GameState.minute = 13 * 60
	eq(HW.enter_reason(), "late", "1 PM: you'd arrive after two")
	eq(HW.enter_reason(13 * 60 + 45), "", "...unless you're already near (arrive 1:45)")
	GameState.minute = 8 * 60
	HW.sit_sale(67)
	eq(HW.enter_reason(), "done", "done after the sale")
	GameState.day = 68
	eq(HW.enter_reason(), "day", "no sale on Friday")
	GameState.minute = GameState.DAY_END
	eq(HW.enter_reason(), "night", "night")
	GameState.day = 67
	GameState.minute = 8 * 60
	eq(GameState.venue_days("hartwells"), "Thursdays", "the venue days line")

# =============================================================================================
func catalogue() -> void:
	open_up(67)
	var u0: int = GameState._uid_counter
	var a := HW.catalogue(67)
	var b := HW.catalogue(67)
	eq(GameState._uid_counter, u0, "looking at the catalogue draws no uids")
	eq(a.size(), b.size(), "same size twice")
	eq(JSON.stringify(a), JSON.stringify(b), "the same catalogue every time")
	var kinds := {}
	for l in a:
		kinds[str(l.kind)] = int(kinds.get(str(l.kind), 0)) + 1
		check(int(l.lo) > 0 and int(l.lo) < int(l.hi), "lot %d: an estimate %d-%d" % [int(l.n), int(l.lo), int(l.hi)])
		check(int(l.reserve) <= int(l.lo), "lot %d: the house's reserve is under its low estimate" % int(l.n))
		for it in l.insts:
			check(bool(it.get("authentic", false)), "lot %d: the house sells the real thing" % int(l.n))
		if str(l.kind) == "star":
			eq(int(ItemDB.get_def(str(l.id)).rarity), 5, "a star lot is rarity 5")
			check(int(l.worth) >= 1500, "a star lot is worth thousands (%d)" % int(l.worth))
	eq(int(kinds.get("star", 0)), 2, "two star lots")
	eq(int(kinds.get("fine", 0)), 3, "three fine lots")
	eq(int(kinds.get("set", 0)), 1, "one whole set")
	for i in a.size():
		eq(int(a[i].n), i + 1, "numbered in order")
	var c81 := HW.catalogue(81)
	check(JSON.stringify(c81) != JSON.stringify(a), "a different sale, a different catalogue")
	# another save, another catalogue
	GameState.stats["run_id"] = "another"
	check(JSON.stringify(HW.catalogue(67)) != JSON.stringify(a), "another save, another catalogue")
	GameState.stats["run_id"] = "rw20_test"
	# viewing and marking
	var lot: Dictionary = a[0]
	var m0 := GameState.minute
	HW.view(lot)
	eq(GameState.minute - m0, HW.VIEW_MIN, "a look takes %d minutes" % HW.VIEW_MIN)
	HW.view(lot)
	eq(GameState.minute - m0, HW.VIEW_MIN, "...once")
	check(HW.viewed(lot), "viewed")
	var rd := HW.read(lot)
	check(int(rd.lo) <= int(lot.worth) * 1.3 and int(rd.hi) >= int(lot.worth) * 0.75, "your read brackets what it's worth (%d-%d, %d)" % [int(rd.lo), int(rd.hi), int(lot.worth)])
	HW.mark(lot)
	check(HW.marked(lot), "marked")
	HW.mark(lot, false)
	check(not HW.marked(lot), "unmarked")
	check(HW.condition_line(lot) != "", "a condition report")

# =============================================================================================
func bidding() -> void:
	open_up(67)
	var lots := HW.catalogue(67)
	var lot: Dictionary = lots[0]
	var lim := HW.limits(lot)
	var top := 0
	for k in lim:
		top = maxi(top, int(lim[k]))
	var res := HW.bid_auto(lot, top + 2000)
	eq(str(res.winner), "you", "over the room's best: yours")
	check(int(res.hammer) > top and int(res.hammer) <= top + HW.increment(top), "one step over the best (%d vs %d)" % [int(res.hammer), top])
	var lose := HW.bid_auto(lot, int(top * 0.5))
	check(str(lose.winner) != "you", "under the room: not yours")
	eq(HW.premium(1000), 200, "the premium is 20%")
	eq(HW.total_for(1000), 1200, "a $1,000 hammer costs $1,200")
	# cash caps it, premium included
	GameState.money = HW.total_for(top) - 1
	var capped := HW.bid_auto(lot, top + 2000)
	check(str(capped.winner) != "you", "you can't bid past what you can pay with the premium")
	eq(HW.max_hammer(1200), 1000, "max hammer for $1,200 is $1,000")
	GameState.money = 30000
	var m0 := GameState.money
	var n0 := GameState.inventory.size()
	var got := HW.win(lot, int(res.hammer))
	eq(m0 - GameState.money, HW.total_for(int(res.hammer)), "win: paid the hammer plus the premium")
	eq(GameState.inventory.size() - n0, (lot.insts as Array).size(), "win: the pieces come home")
	var paid := 0
	for it in got:
		paid += int(it.paid)
		eq(int(it.hw_from), 67, "from Hartwell's on day 67")
		check(bool(it.authentic), "the house's guarantee: genuine")
		check(str(it.uid) != "" and not str(it.uid).begins_with("hw"), "a real uid")
	eq(paid, HW.total_for(int(res.hammer)), "the pieces' paid adds up to what you paid")
	check((HW.sale(67).won as Array).has(int(lot.n)), "the sale records it")
	# a set lot: every piece home, the paid split
	var setlot := {}
	for l in lots:
		if str(l.kind) == "set":
			setlot = l
	var sres := HW.bid_auto(setlot, 99999)
	var sgot := HW.win(setlot, int(sres.hammer))
	eq(sgot.size(), (setlot.insts as Array).size(), "a whole set comes home whole")
	var sp := 0
	for it in sgot:
		sp += int(it.paid)
	eq(sp, HW.total_for(int(sres.hammer)), "...its paid splits to the total")
	# the reserve: a lot nobody reaches is passed
	var low: Dictionary = (lots[1] as Dictionary).duplicate(true)
	low["reserve"] = 999999
	eq(str(HW.resolve(low).winner), "", "under the reserve: passed")
	eq(str(HW.bid_auto(low, 5000).winner), "", "...even with you bidding under it")

func bid_view() -> void:
	open_up(67)
	var lots := HW.catalogue(67)
	var lot: Dictionary = lots[0]
	var lim := HW.limits(lot)
	var top := 0
	for k in lim:
		top = maxi(top, int(lim[k]))
	var v = HWBid.new()
	v.setup(lot)
	v.speed = 12.0
	v.auto_max = top + 500
	tree.root.add_child(v)
	var out := [{}]
	v.finished.connect(func(r): out[0] = r)
	for i in 1200:
		if not (out[0] as Dictionary).is_empty():
			break
		await wait(0.02)
	eq(str(out[0].get("winner", "")), "you", "the bid view: bidding past the room wins it")
	check(int(out[0].get("price", 0)) <= top + 500 and int(out[0].get("price", 0)) >= int(lot.reserve), "...at a price inside your limit, over the reserve (%d)" % int(out[0].get("price", 0)))
	v.queue_free()
	var v2 = HWBid.new()
	v2.setup(lot)
	v2.speed = 12.0
	v2.auto_max = 10
	tree.root.add_child(v2)
	var out2 := [{}]
	v2.finished.connect(func(r): out2[0] = r)
	for i in 1500:
		if not (out2[0] as Dictionary).is_empty():
			break
		await wait(0.02)
	check(str(out2[0].get("winner", "?")) != "you" and str(out2[0].get("winner", "?")) != "?", "dropping out: the room takes it (%s)" % str(out2[0]))
	v2.queue_free()

# =============================================================================================
func consign() -> void:
	open_up(67, 12)
	var rep0 := GameState.reputation
	var ms0 := JSON.stringify(MS.data())
	var s0 := snapshot()
	var it := give("mahogany_secretary", true, 400)
	eq(HW.consign_reason(it), "", "a good piece: the desk takes it")
	var m0 := GameState.minute
	var res := HW.consign(it, 0.8)
	check(bool(res.ok), "consigned")
	eq(GameState.minute - m0, HW.DESK_MIN, "half an hour at the desk")
	eq(int(res.sale), 74, "for the next sale (74)")
	check(GameState.get_item(str(it.uid)).is_empty(), "out of your stock")
	check(int(res.reserve) <= int(res.lo), "reserve never above the low estimate")
	eq(int(res.reserve), HW._nice(int(res.lo) * 0.8), "80% of the low")
	eq(HW.reserve_for(1000, 1.0), 1000, "the low estimate at most")
	eq(HW.reserve_for(1000, 3.0), 1000, "...never above it, whatever's asked")
	check(HW.worth_held() > 0, "still counted in your worth while it's away")
	var lot: Dictionary = {}
	for l in HW.catalogue(74):
		if str(l.kind) == "yours":
			lot = l
	check(not lot.is_empty() and bool(lot.get("fresh", false)), "it's a lot on 74, fresh to the market")
	check(HW.consign_sale(67) == 74 and HW.catalogue(67).filter(func(x): return str(x.kind) == "yours").is_empty(), "never in today's sale")
	# settles that night if you're not in the room
	var exp := HW.resolve(lot)
	var money0 := GameState.money
	GameState.day = 75
	var lines := HW.night()
	check(lines.size() >= 1, "settled the night after the sale (%s)" % str(lines))
	if str(exp.winner) != "":
		eq(GameState.money - money0, HW.net_for(int(exp.hammer)), "sold: the hammer less 15%")
	else:
		check(not GameState.get_item(str(it.uid)).is_empty(), "bought in: home again")
	eq(HW.pending().size(), 0, "nothing left at the desk")
	eq(GameState.reputation, rep0, "no reputation from the saleroom")
	eq(JSON.stringify(MS.data()), ms0, "no Mall Standing from the saleroom")
	eq(snapshot(), s0, "no warmth")
	# bought in: home, and the fee
	open_up(67, 12)
	var it2 := give("bronze_heron", true, 100)
	HW.consign(it2, 1.0)
	var c: Dictionary = HW.pending()[0]
	c["reserve"] = 20000
	c["lo"] = 20000
	var mm := GameState.money
	var row := HW._settle_one(c)
	check(not bool(row.sold), "a reserve nobody reaches: bought in")
	eq(mm - GameState.money, maxi(HW.BOUGHT_IN_MIN, int(round(20000 * HW.BOUGHT_IN))), "the bought-in fee")
	check(not GameState.get_item(str(it2.uid)).is_empty(), "...and it's home")
	# in the room: settled at the sale
	open_up(67, 12)
	var it3 := give("club_armchair", true, 100)
	HW.consign(it3, 0.0)
	GameState.day = 74
	GameState.minute = 8 * 60
	var rows := HW.sit_sale(74)
	var mine := rows.filter(func(r): return str(r.kind) == "yours")
	eq(mine.size(), 1, "your lot in the sale's results")
	eq(HW.pending().size(), 0, "settled in the room")
	check(str(mine[0].winner) != "", "no reserve: it sells")
	# at most three
	open_up(67, 12)
	for id in ["mahogany_secretary", "bronze_heron", "rooster_weathervane"]:
		check(bool(HW.consign(give(id, true, 50), 0.8).ok), "%s consigned" % id)
	var fourth := give("stained_glass_panel", true, 50)
	check(HW.consign_reason(fourth) != "", "a fourth: the catalogue's full")
	check(not bool(HW.consign(fourth).ok), "...refused")
	# the floor and the blocks
	open_up(67, 12)
	var small := give("souvenir_mug", true, 5)
	check(HW.consign_reason(small) != "", "too small for the city")
	var lark := GameState.story_give("larkspur_teapot", "estate", 0)
	check(HW.consign_reason(lark).begins_with("Not the Larkspur"), "never a Larkspur piece")
	var keep := give("oval_portrait")
	keep["keepsake"] = true
	if GameState.is_keepsake(keep):
		check(HW.consign_reason(keep) != "", "a keepsake: blocked")
	var aside := give("parlor_violin")
	aside["aside"] = "dot"
	check(HW.consign_reason(aside) != "", "set aside as a gift: blocked")
	# a piece bought here: not fresh, and locked a while
	var bought := give("bronze_heron")
	bought["hw_from"] = 67
	check(HW.consign_reason(bought).contains("sold in this room"), "bought here: not back so soon")
	GameState.day = 67 + HW.FRESH_DAYS
	GameState.flags["free_play"] = true
	eq(HW.consign_reason(bought), "", "...after %d days, it can go back (Continue mode: day %d is after the season)" % [HW.FRESH_DAYS, GameState.day])
	HW.consign(bought, 0.0)
	var bl := {}
	for l in HW.catalogue(HW.consign_sale(GameState.day - 0)):
		if str(l.kind) == "yours" and str(l.uid) == str(bought.uid):
			bl = l
	check(not bl.is_empty() and not bool(bl.get("fresh", true)), "...but it isn't fresh to the market")

# =============================================================================================
func copies() -> void:
	open_up(67, 12)
	var fake := give("mahogany_secretary", false, 300)
	eq(HW.consign_reason(fake), "", "a copy looks like any piece until the specialist sees it")
	var m0 := GameState.money
	var res := HW.consign(fake, 0.8)
	check(not bool(res.ok) and bool(res.copy), "the specialist finds it out")
	check(bool(GameState.get_item(str(fake.uid)).get("repro_known", false)), "a known copy now")
	check(int(BL.known_value(fake).high) < HW.worth_as_real(fake) / 4, "...taken for a copy's worth, up to $%d (as real $%d)" % [BL.known_value(fake).high, HW.worth_as_real(fake)])
	check(not GameState.get_item(str(fake.uid)).is_empty(), "...back with you")
	eq(m0 - GameState.money, HW.copy_fee(fake), "...and the fee")
	check(HW.copy_fee(fake) >= HW.COPY_FEE_MIN, "the fee's at least $%d" % HW.COPY_FEE_MIN)
	eq(HW.pending().size(), 0, "not in the catalogue")
	check(HW.consign_reason(GameState.get_item(str(fake.uid))) != "", "a known copy can't go again")
	# never a copy among the house's lots, any sale
	var bad := 0
	for d in [67, 81, 95, 109, 123]:
		for l in HW.catalogue(d):
			for it in l.insts:
				if not bool(it.get("authentic", false)):
					bad += 1
	eq(bad, 0, "the house never sells a copy")

# =============================================================================================
func exploits() -> void:
	open_up(67, 12)
	var it := give("mahogany_secretary", true, 400)
	HW.consign(it, 0.0)
	var mine := {}
	for l in HW.catalogue(74):
		if str(l.kind) == "yours":
			mine = l
	HW.mark(mine)
	check(not HW.marked(mine), "no marking your own lot")
	check(str(HW.bid_auto(mine, 999999).winner) != "you", "no bids on your own lot")
	# the loop: buy at Hartwell's and sell it back here loses money, across many sales and seeds
	var spent := 0
	var back := 0
	var n := 0
	for seed_s in ["a", "b", "c", "d"]:
		for d in [67, 81, 95, 109, 123, 137]:
			GameState.stats["run_id"] = "loop_" + seed_s
			for l in HW.house_lots(d):
				var lim := HW.limits(l)
				var top := 0
				for k in lim:
					top = maxi(top, int(lim[k]))
				var hammer := maxi(int(l.reserve), top + HW.increment(top))
				spent += HW.total_for(hammer)
				# back in a later sale: the room's best bid for it (not fresh), less the commission
				var w := 0
				for x in l.insts:
					w += ItemDB.market_value(x)
				var est := {"lo": HW._nice(w * 0.8), "hi": HW._nice(w * 1.15)}
				var yl := {"n": 1, "kind": "yours", "id": str(l.id), "insts": l.insts, "cat": str(l.cat), "lo": int(est.lo), "hi": int(est.hi),
					"worth": w, "reserve": 0, "sale": d + 28, "bidders": l.bidders, "fresh": false}
				var r := HW.resolve(yl)
				back += int(int(r.hammer) * (1.0 - HW.COMMISSION))
				n += 1
	GameState.stats["run_id"] = "rw20_test"
	print("  the buy-back loop over %d lots: paid %d, got back %d (%.0f%%)" % [n, spent, back, 100.0 * back / maxf(1.0, spent)])
	check(back < spent * 0.85, "buying here to sell here again loses money (%.0f%% back)" % (100.0 * back / maxf(1.0, spent)))
	# r2: the star lot's round trip (won at one step over the room, sold to a collector's call at its middle):
	# modest, and only one call a week however many you hold
	var s_paid := 0
	var s_back := 0.0
	for seed_s in ["a", "b", "c", "d"]:
		for d in [67, 74, 81, 88, 95, 102]:
			GameState.stats["run_id"] = "star_" + seed_s
			for l in HW.house_lots(d):
				if str(l.kind) != "star":
					continue
				var lim := HW.limits(l)
				var top := 0
				for k in lim:
					top = maxi(top, int(lim[k]))
				s_paid += HW.total_for(maxi(int(l.reserve), top + HW.increment(top)))
				s_back += float(l.worth) * HW.trend(l) * (HW.STAR_CALL_LO + HW.STAR_CALL_HI) * 0.5 * (1.0 - HW.STAR_CALL_FEE)
	GameState.stats["run_id"] = "rw20_test"
	print("  the star lot round trip: paid %d, a collector's call brings back about %.0f (%+.0f%%)" % [s_paid, s_back, 100.0 * (s_back / maxf(1.0, s_paid) - 1.0)])
	check(s_back > s_paid and s_back < s_paid * 1.25, "a star lot sold to a caller: a modest gain, never a money machine (%+.0f%%)" % (100.0 * (s_back / maxf(1.0, s_paid) - 1.0)))
	check(HW.STAR_CALL_EVERY >= 7, "...one call a week at most")
	# reserve abuse: a high reserve that fails costs the fee, and the piece only comes home
	check(HW.BOUGHT_IN > 0 and HW.BOUGHT_IN_MIN > 0, "a bought-in lot always costs something")

# =============================================================================================
func lark_open(d: int) -> void:
	fresh(d, 8)
	HW.open_now()

func larkspur() -> void:
	# the city buyer: Vivian before the room's open, Hartwell's after
	fresh(60)
	LK.move("larkspur_creamer", "elsewhere", "city_buyer", "test")
	eq(LC.next_of("larkspur_creamer", "city_buyer"), "vivian", "the city buyer sells to Vivian before Hartwell's opens to you")
	lark_open(60)
	eq(LC.next_of("larkspur_creamer", "city_buyer"), "hartwells", "...and consigns to Hartwell's after")
	eq(LC.next_of("larkspur_creamer", "hartwells"), "vivian", "Hartwell's next: Vivian (the catch-all)")
	eq(LC.next_of("larkspur_vase", "panama_dealer"), "hartwells", "the Panama hat always sends his to Hartwell's")
	# a piece consigned: its lot, its terms, its route
	lark_open(60)
	var id := "larkspur_creamer"
	LK.move(id, "elsewhere", "hartwells", "test")
	var since := int(LK.entry(id).get("since", GameState.day))
	var sd := HW.lark_sale(since)
	check(sd >= since + HW.CATALOGUE_DAYS and HW.sale_on(sd), "a lot at the first sale %d days on (day %d)" % [HW.CATALOGUE_DAYS, sd])
	var r := LC.route(id)
	eq(str(r.kind), "lot", "the way back: a lot in the room")
	eq(int(r.sale), sd, "...on that sale's day")
	check(str(r.label).contains("Hartwell's"), "...labelled (%s)" % str(r.label))
	check(HW.lark_lots(sd).has(id), "in that sale's catalogue")
	check(not HW.lark_lots(sd + 14).has(id), "only that sale's")
	var lot := {}
	for l in HW.catalogue(sd):
		if str(l.kind) == "lark":
			lot = l
	check(not lot.is_empty(), "the Larkspur lot is in the catalogue")
	for partner in [false, true]:
		GameState.flags["vivian_ally"] = partner
		GameState.flags["vivian_rival"] = not partner
		var t := HW.lark_terms(id)
		check(HW.total_for(int(t.top)) <= int(t.price), "%s: the top all in (%d) never above the chain's price (%d)" % ["partner" if partner else "rival", HW.total_for(int(t.top)), int(t.price)])
		check(int(t.rival_max) < int(t.top) and int(t.reserve) <= int(t.top), "...the rival and the reserve under it")
		eq(str(t.rival), "book" if partner else "vivian", "...%s" % ("she stands aside" if partner else "Vivian bids"))
		var lt := HW.lark_lot(id, 7, sd)
		var res := HW.bid_auto(lt, 999999)
		eq(str(res.winner), "you", "...you can always take it")
		check(HW.total_for(int(res.hammer)) <= int(t.price), "...within the price")
	# won: back through the registry
	GameState.day = sd
	GameState.flags["vivian_ally"] = false
	var lt2 := HW.lark_lot(id, 7, sd)
	var res2 := HW.bid_auto(lt2, 999999)
	var m0 := GameState.money
	var got := HW.win(lt2, int(res2.hammer))
	eq(got.size(), 1, "won: the piece")
	eq(LK.state(id), "yours", "...in the registry as yours")
	check(LK.is_genuine(got[0]), "...the genuine one")
	eq(m0 - GameState.money, HW.total_for(int(res2.hammer)), "...paid the hammer and the premium")
	# lost in the room: Vivian has it
	lark_open(60)
	LK.move(id, "elsewhere", "hartwells", "test")
	sd = HW.lark_sale(int(LK.entry(id).get("since", 60)))
	GameState.day = sd
	GameState.minute = 8 * 60
	HW.sit_sale(sd)
	eq(LK.holder(id), "vivian", "not bid on: Vivian has it after the sale")
	eq(LK.state(id), "elsewhere", "...elsewhere, never gone")
	check(not LC.routes(id).is_empty(), "...and there's a way back")
	# never went at all: the chain moves it on the morning after the sale
	lark_open(60)
	LK.move(id, "elsewhere", "hartwells", "test")
	sd = HW.lark_sale(int(LK.entry(id).get("since", 60)))
	for d in range(60, sd + 3):
		GameState.day = d
		LC.tick()
		if d <= sd:
			eq(LK.holder(id), "hartwells", "day %d: still at Hartwell's through the sale" % d)
	eq(LK.holder(id), "vivian", "skipped the sale: Vivian has it the morning after")
	check(not LC.routes(id).is_empty(), "...a way back")
	# the Panama hat, after the finale: in Continue mode the room opens for it
	fresh(86, 8, 0)
	GameState.flags["finale_done"] = 1
	GameState.flags["season_over"] = true
	GameState.flags["free_play"] = true
	LK.move("larkspur_vase", "elsewhere", "panama_dealer", "Unit 31C went to the man in the Panama hat.")
	var guard := 0
	while LK.holder("larkspur_vase") == "panama_dealer" and guard < 30:
		GameState.day += 1
		LC.tick()
		guard += 1
	eq(LK.holder("larkspur_vase"), "hartwells", "the Panama hat consigns the vase to Hartwell's")
	check(HW.lark_owed(), "...the catalogue's owed")
	check(HW.panama_in(), "...and he's in the room after the finale")
	# the house's lots never name the Larkspur, and the Panama hat is never in the room before the finale
	fresh(67)
	HW.open_now()
	check(not HW.panama_in(), "no Panama hat in the room before the finale")
	for l in HW.catalogue(67):
		check(not (l.bidders as Array).has("panama"), "lot %d: no Panama hat before the finale" % int(l.n))
		check(not str(l.id).begins_with("larkspur_"), "a house lot is never Larkspur")


# =============================================================================================
# r2: the Larkspur lot in the live bid view (review: the partner couldn't win it)
# =============================================================================================
func _run_view(lot: Dictionary, auto_max: int, meet := false) -> Dictionary:
	var v = HWBid.new()
	v.setup(lot)
	v.speed = 14.0
	v.auto_max = auto_max
	tree.root.add_child(v)
	var out := [{}]
	v.finished.connect(func(r): out[0] = r)
	for i in 1500:
		if not (out[0] as Dictionary).is_empty():
			break
		await wait(0.02)
	v.queue_free()
	return out[0]

func lark_live() -> void:
	for partner in [true, false]:
		for id in LK.PIECES:
			lark_open(60)
			GameState.flags["vivian_ally"] = partner
			GameState.flags["vivian_rival"] = not partner
			LK.move(id, "elsewhere", "hartwells", "test")
			var sd := HW.lark_sale(int(LK.entry(id).get("since", 60)))
			GameState.day = sd
			var lot := {}
			for l in HW.catalogue(sd):
				if str(l.kind) == "lark":
					lot = l
			var t := HW.lark_terms(id)
			var tag := "%s, %s" % [LK.SHORT[id], "partner" if partner else "rival"]
			eq(int(lot.get("n", 0)), 1, "%s: Pip puts it on first: lot 1" % tag)
			check(HW.marked(lot), "%s: always in your bidding, marked or not" % tag)
			# a player who'll go to the top (never past the chain's price all in)
			var res: Dictionary = await _run_view(lot, int(t.top))
			eq(str(res.get("winner", "")), "you", "%s: the live bid view: bidding to the top wins it (%s)" % [tag, str(res)])
			check(int(res.get("price", 0)) >= int(t.reserve) and HW.total_for(int(res.get("price", 0))) <= int(t.price), "%s: at or over the reserve, all in (%d) within the chain's price (%d)" % [tag, HW.total_for(int(res.get("price", 0))), int(t.price)])
	# holding the bid under the reserve: the button meets it (the partner's lot: reserve = top)
	lark_open(60)
	GameState.flags["vivian_ally"] = true
	GameState.flags["vivian_rival"] = false
	var pid := "larkspur_sugar_bowl"
	LK.move(pid, "elsewhere", "hartwells", "test")
	var psd := HW.lark_sale(int(LK.entry(pid).get("since", 60)))
	GameState.day = psd
	var plot: Dictionary = HW.catalogue(psd)[0]
	var v = HWBid.new()
	v.setup(plot)
	v.hold_open = true
	tree.root.add_child(v)
	await wait(0.1)
	v.bid = int(plot.reserve) - HW.increment(int(plot.reserve))
	v.leader = "you"
	v._refresh_buttons()
	eq(v.meet_amount(), int(plot.reserve), "holding under the reserve: meet it at the reserve")
	check(not v._bid_btn.disabled and str(v._bid_btn.text).begins_with("Meet the reserve"), "...the Bid button says so (%s)" % v._bid_btn.text)
	v._on_bid()
	eq(v.bid, int(plot.reserve), "...one tap: the bid is the reserve")
	check(HW.total_for(v.bid) <= int(plot.worth), "...all in within the chain's price")
	v.queue_free()
	GameState.flags.erase("vivian_ally")
	GameState.flags.erase("vivian_rival")
	# the venue's sale bids on every Larkspur lot, marked or not
	var src := FileAccess.get_file_as_string("res://scenes/venues/hartwells/hartwells.gd")
	check(src.contains("not HW.marked(lot)"), "the venue's sale plays every lot HW.marked() says (a Larkspur lot always)")

## r2: every chain route offers an in-season way back: a piece the city buyer gets on any day of the season,
## the room open from day 59, never sits at Hartwell's for a sale after the season's last (day 81).
func lark_in_season() -> void:
	var dead := 0
	var to_room := 0
	for start in range(40, 83):
		for who in ["city_buyer", "swapline_seller", "swapline:jo_k"]:
			fresh(start)
			GameState.flags["vivian_ally"] = false
			LK.move("larkspur_teapot", "elsewhere", who, "test")
			for d in range(start, 83):
				GameState.day = d
				if d >= 59 and not HW.unlocked():
					HW.open_now()
				LC.tick()
				if LK.state("larkspur_teapot") != "elsewhere":
					break
				var rs := LC.routes("larkspur_teapot")
				var ok := false
				for r in rs:
					if str(r.kind) != "lot" or int(r.get("sale", 999)) <= HW.SEASON_LAST:
						ok = true
				if LK.holder("larkspur_teapot") == "hartwells":
					to_room += 1 if d == int(LK.entry("larkspur_teapot").get("since", 0)) else 0
					if HW.lark_sale(int(LK.entry("larkspur_teapot").get("since", 0))) > HW.SEASON_LAST:
						ok = false
				if not ok:
					dead += 1
					if dead < 4:
						printerr("in season: %s from day %d, day %d: %s at %s" % [who, start, d, str(rs), LK.holder("larkspur_teapot")])
	eq(dead, 0, "every in-season day has a way back the season can use")
	check(to_room > 0, "...and the hop to Hartwell's still happens when its lot is in the season (%d)" % to_room)
	# the review's probe: the city buyer from day 70 (hold 10-14: day 80-84) goes to Vivian, not a day-88 lot
	fresh(70)
	HW.open_now()
	LK.move("larkspur_teapot", "elsewhere", "city_buyer", "test")
	eq(str(LK.entry("larkspur_teapot").get("next", "")), "vivian", "the city buyer from day 70: Vivian's table, not Hartwell's after the season")
	fresh(60)
	HW.open_now()
	LK.move("larkspur_teapot", "elsewhere", "city_buyer", "test")
	eq(str(LK.entry("larkspur_teapot").get("next", "")), "hartwells", "...from day 60: Hartwell's (a lot by day 81)")
	GameState.flags["free_play"] = true
	GameState.flags["season_over"] = true
	fresh(90)
	GameState.flags["free_play"] = true
	GameState.flags["season_over"] = true
	HW.open_now()
	LK.move("larkspur_teapot", "elsewhere", "city_buyer", "test")
	eq(str(LK.entry("larkspur_teapot").get("next", "")), "hartwells", "Continue mode: Hartwell's any week")

# =============================================================================================
# r2: the review's other fixes
# =============================================================================================
func r2_fixes() -> void:
	open_up(67)
	# the estimate oracle: the condition report never says which way the estimate leans
	for d in [67, 74, 81, 88, 95]:
		for l in HW.catalogue(d):
			var cl := HW.condition_line(l)
			check(not cl.contains("Catalogued") and not cl.contains("photograph"), "lot %d day %d: no word on the estimate in the condition report" % [int(l.n), d])
	# the room's worth is perk-free; your read has your eye
	var lots := HW.catalogue(67)
	var l0: Dictionary = lots[0]
	var w0 := int(l0.worth)
	var lim0 := JSON.stringify(HW.limits(l0))
	var cat := str(l0.cat)
	GameState.perks.append("spec_" + cat)
	HW._cache.clear()
	var l1: Dictionary = HW.catalogue(67)[0]
	eq(int(l1.worth), w0, "a spec_%s perk doesn't move the lot's worth to the room" % cat)
	eq(JSON.stringify(HW.limits(l1)), lim0, "...nor the bidders' limits")
	var rd := HW.read(l1)
	check(int(rd.hi) >= int(w0 * 1.05), "...but your read has your eye in it (%d-%d vs %d)" % [int(rd.lo), int(rd.hi), w0])
	GameState.perks.erase("spec_" + cat)
	# the Gazette's week: limits move with the trend
	var found := false
	for wk in range(10, 30):
		GameState.day = wk * 7 + 1
		var tf := HW.trend(l0)
		if not is_equal_approx(tf, 1.0):
			var hot := HW.limits(l0)
			for wk2 in range(10, 30):
				GameState.day = wk2 * 7 + 1
				if is_equal_approx(HW.trend(l0), 1.0):
					var flat := HW.limits(l0)
					for k in flat:
						var ratio := float(hot[k]) / maxf(1.0, float(flat[k]))
						if str(k) != "book" and int(flat[k]) >= 200:
							check(absf(ratio - tf) < 0.12, "the trend (%.2f) moves %s's limit (%.2f)" % [tf, str(k), ratio])
					found = true
					break
			break
	check(found, "a week with this lot's category in the news")
	GameState.day = 67
	# Vivian keeps off what you mark when she's your partner
	var vl := {"n": 3, "key": "h3", "kind": "fine", "id": "bronze_heron", "insts": [], "name": "test", "cat": "art", "lo": 400, "hi": 600, "worth": 500, "reserve": 300, "sale": 67, "bidders": ["vivian", "phone"]}
	GameState.flags["vivian_ally"] = true
	check(HW.limits(vl).has("vivian"), "an unmarked lot: Vivian may bid")
	HW.mark(vl)
	check(not HW.limits(vl).has("vivian"), "a marked lot: Vivian keeps off (her word)")
	GameState.flags["vivian_ally"] = false
	check(HW.limits(vl).has("vivian"), "not partners: she bids on it")
	HW.mark(vl, false)
	# Vivian's city Thursdays: not at her shop
	GameState.flags["vivian_ally"] = false
	eq(FR.spot_key("vivian", 67, "pm"), "hartwells", "day 67 (her city day): at Hartwell's, not her shop")
	eq(FR.spot_key("vivian", 74, "pm"), "shop", "day 74: at her shop")
	# the catalogue's kept with the sale once it's out
	HW.fix_catalogue(74)
	var kept := JSON.stringify(HW.house_lots(74))
	GameState.stats["run_id"] = "something_else"
	HW._cache.clear()
	eq(JSON.stringify(HW.house_lots(74)), kept, "a sale's lots are kept once its catalogue is out")
	GameState.stats["run_id"] = "rw20_test"
	# the set lots never hold a regular's story piece
	var RG = load("res://autoload/regulars.gd")
	var story := {}
	for cid in RG.ids():
		story[str(RG.story_id(str(cid)))] = true
	for sid in HW.SET_LOTS:
		for p in ItemDB.get_set(sid).get("pieces", []):
			check(not story.has(str(p)), "set lot %s: %s isn't a regular's story piece" % [sid, str(p)])
	# one rounding for the commission
	eq(HW.net_for(350), 350 - int(round(350 * HW.COMMISSION)), "net for a $350 hammer")
	var vsrc := FileAccess.get_file_as_string("res://scenes/venues/hartwells/hartwells.gd")
	check(vsrc.contains("HW.net_for(") and not vsrc.contains("1.0 - HW.COMMISSION"), "the sale's summary uses the same rounding")
	# the catalogue's copy: no "a month on", no collector who doesn't exist
	var csrc := FileAccess.get_file_as_string("res://scenes/venues/hartwells/hw_catalogue.gd")
	check(not csrc.contains("a month on") and not csrc.contains("a collector you know"), "the catalogue's line matches the rules")
	check(FileAccess.get_file_as_string("res://scenes/venues/hartwells/hw_consign.gd").contains("of its low estimate"), "the copy fee: 15% of its low estimate")
	# the trip card on a day without a sale: no arrival time, no day out
	var tsrc := FileAccess.get_file_as_string("res://scenes/hub/trip_card.gd")
	check(tsrc.contains("No sale today: the next is"), "the trip card on a day without a sale")

# =============================================================================================
# r2: star lots pay at home
# =============================================================================================
func _star_home(id := "bellweather_regulator") -> Dictionary:
	var lot := {}
	for d in [67, 74, 81, 88, 95, 102]:
		for l in HW.catalogue(d):
			if str(l.kind) == "star":
				lot = l
				break
		if not lot.is_empty():
			break
	var got := HW.win(lot, int(lot.lo))
	return got[0]

func star_lots() -> void:
	open_up(67, 12)
	var BLs := BL
	var f0 := HW.star_factor()
	eq(f0, 1.0, "no star lot on your shelves: no draw")
	var it := _star_home()
	check(HW.is_star(it), "won a star lot")
	BLs.ensure_booth()
	var slot := BLs.best_free_slot(it)
	check(slot >= 0, "a slot for it")
	GameState.booth[slot] = str(it.uid)
	it["shelved_day"] = 67
	eq(HW.star_factor(), HW.STAR_DRAW, "on your shelves: people come to see it (x%.2f)" % HW.STAR_DRAW)
	# a collector calls (Pip's private offer), not before STAR_CALL_AFTER days, then now and then
	var first := 0
	for d in range(68, 110):
		GameState.day = d
		HW.night()
		if not HW.call_open().is_empty():
			first = d
			break
	check(first >= 67 + HW.STAR_CALL_AFTER, "a collector's call comes, not before %d days on the shelf (day %d)" % [HW.STAR_CALL_AFTER, first])
	var c := HW.call_open()
	check(int(c.get("price", 0)) >= int(HW.value(it) * HW.STAR_CALL_LO * 0.8), "...at a fair price (%d for a piece worth %d)" % [int(c.get("price", 0)), HW.value(it)])
	check(HW.call_line(c).contains("Pip") and HW.call_line(c).contains("%"), "...through Pip, her introduction said")
	HW.decline_call()
	check(HW.call_open().is_empty(), "keep it: the offer lapses")
	GameState.day += 1
	HW.night()
	check(HW.call_open().is_empty(), "...and not another for a week")
	for d in range(GameState.day + 1, GameState.day + 40):
		GameState.day = d
		HW.night()
		if not HW.call_open().is_empty():
			break
	var c2 := HW.call_open()
	check(not c2.is_empty(), "another call, a week or more on")
	var m0 := GameState.money
	check(HW.take_call(), "take it")
	eq(GameState.money - m0, int(c2.price) - int(c2.fee), "the price less Pip's %d%%" % int(HW.STAR_CALL_FEE * 100))
	check(GameState.get_item(str(it.uid)).is_empty(), "...and it's gone")
	eq(HW.star_factor(), 1.0, "...the draw with it")
	# Founders' Day: a star lot is a themed piece in the showcase
	var FD = load("res://scenes/hub/founders_day.gd")
	eq(str(FD.theme_of("dragonfly_lamp").get("kind", "")), "star", "Founders' Day: a star lot is a themed showcase piece")
	check(int(FD.theme_of("dragonfly_lamp").get("pts", 0)) > FD.FINE_PTS, "...worth more than a plain fine piece")

# =============================================================================================
# r2: nothing strands at the desk when the season ends
# =============================================================================================
func season_end() -> void:
	open_up(81, 12)
	var it := give("mahogany_secretary", true, 400)
	check(HW.consign_reason(it).contains("after the season"), "day 81: the next sale is after the season: the desk says so (%s)" % HW.consign_reason(it))
	check(not bool(HW.consign(it).ok), "...and won't take it")
	GameState.flags["free_play"] = true
	eq(HW.consign_reason(it), "", "playing on: it can go in day 88's sale")
	check(bool(HW.consign(it, 0.8).ok), "...consigned")
	# an old save with a piece at the desk when the season ends without Continue: it comes home, no fee
	GameState.flags.erase("free_play")
	GameState.flags["season_over"] = true
	GameState.day = 85
	var m0 := GameState.money
	var lines := HW.night()
	check(not GameState.get_item(str(it.uid)).is_empty(), "season over, not playing on: home from the desk")
	eq(GameState.money, m0, "...no fee")
	eq(HW.pending().size(), 0, "...nothing left there")
	check(str(lines).contains("came home"), "...and the morning says so")

# =============================================================================================
func save_load() -> void:
	open_up(67, 12)
	var it := give("mahogany_secretary", true, 400)
	var q := float(it.get("quality", 0.5))
	HW.consign(it, 0.8)
	HW.view(HW.catalogue(67)[0])
	GameState.save_game(7)
	GameState.new_game()
	check(GameState.load_game(7), "a save with Hartwell's loads")
	check(HW.unlocked(), "...open")
	eq(HW.pending().size(), 1, "...the consignment")
	eq(typeof((HW.pending()[0].inst as Dictionary).get("quality", 0.0)), TYPE_FLOAT, "...its quality a float")
	check(is_equal_approx(float(HW.pending()[0].inst.quality), q), "...the same quality")
	check(HW.viewed(HW.catalogue(67)[0]), "...what you viewed")
	var d: Dictionary = GameState._to_dict()
	d.erase("hartwells")
	var f := FileAccess.open(GameState.SAVE_PATH % 7, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()
	GameState.new_game()
	check(GameState.load_game(7), "an old save (no hartwells) loads")
	check(not HW.unlocked(), "...nothing opened")
	eq(HW.night().size(), 0, "...a quiet night")
	eq(HW.enter_reason(), "locked", "...locked")
	eq(HW.worth_held(), 0, "...nothing held")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.SAVE_PATH % 7))
	# Continue mode: sales go on after the season
	open_up(67)
	GameState.flags["season_over"] = true
	GameState.flags["free_play"] = true
	GameState.day = 95
	GameState.minute = 8 * 60
	eq(HW.enter_reason(), "", "Continue mode: the day-95 sale")
	check(HW.catalogue(95).size() >= 6, "...with its catalogue")
	GameState.flags["free_play"] = false
	check(not HW.playing_on(), "the season over and not playing on: no more catalogue news")

# =============================================================================================
func facts() -> void:
	var src := FileAccess.get_file_as_string("res://data/story/rw20_hartwells.vn")
	check(src.contains("1931"), "the rooms opened in 1931")
	check(src.contains("thirty years"), "Pip's thirty years at the rostrum (59: from 29)")
	check(src.contains("a dollar twenty"), "Dot's premium: a dollar bid, a dollar twenty paid (20%)")
	eq(int(round(HW.PREMIUM * 100)), 20, "...and the house's premium is 20%")
	check(src.contains("twenty percent"), "Pip says twenty percent")
	check(src.contains("fifteen percent") and int(round(HW.COMMISSION * 100)) == 15, "Pip's fifteen percent commission matches")
	check(src.contains("Three lots a sale") and HW.CONSIGN_MAX == 3, "three lots a sale")
	check(src.contains("half past twelve") and HW.DOORS == 750, "viewing from half past twelve")
	check(src.contains("the sale at two") and HW.SALE_AT == 840, "the sale at two")
	check(src.contains("an hour and a half") and HW.TRAVEL == 90, "an hour and a half there")
	check(src.contains("an hour back") and HW.RETURN == 60, "an hour back")
	check(src.contains("Every Thursday") and HW.FIRST_SALE == 67, "Dot: every Thursday")
	check(not src.contains("note in the margin"), "Pip hears about Rosalind from you, not from a note nobody sent")
	check(src.contains("lot one") and not src.contains("put it on early"), "Pip puts the Larkspur on first, and it is lot 1")
	check(not src.contains("from out of town brought it"), "the Larkspur came from someone in the city (the city buyer, the Panama hat)")
	check(not src.contains("good clock"), "Vivian's partner line matches her likes and her word")
	# spoiler-safety: nothing about who made the set or why it scattered
	for w in ["Agnes", "Ashby", "grandmother", "brush"]:
		check(not src.contains(w), "the scenes don't say '%s'" % w)

# =============================================================================================
func _drive(done: Array) -> void:
	for i in 1500:
		if done[0]:
			return
		if VN.active:
			if VN._choice.visible:
				VN._choice._on_pick(0)
			else:
				VN._advance()
		await wait(0.02)

func play(label: String) -> void:
	var out := [false]
	var f := func():
		await VN.play(HW.SCRIPT, label)
		out[0] = true
	f.call()
	await _drive(out)
	check(out[0], "scene %s played to the end" % label)

func scenes() -> void:
	fresh(60)
	var s0 := snapshot()
	var m0 := GameState.money
	var r0 := GameState.reputation
	GameState.flags["hw_first_sale"] = 67
	await play("intro")
	check(HW.unlocked(), "the intro's `call hartwells open` opens the room")
	GameState.flags["hw_lark_note"] = 1
	await play("intro")
	for l in ["first", "lark", "lark_won", "vivian", "panama", "copy"]:
		await play(l)
	GameState.flags["hw_partner"] = 1
	for l in ["lark", "vivian"]:
		await play(l)
	eq(snapshot(), s0, "no warmth or rel moved by any scene")
	eq(GameState.money, m0, "...nor money")
	eq(GameState.reputation, r0, "...nor reputation")
