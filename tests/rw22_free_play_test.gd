extends "res://tools/test_base.gd"
## Rework step 22: the free-play year (Continue mode), system by system past day 84.
## - Dot's list (scenes/hub/year_end.gd): offered the first morning after Continue (not the ending's own) and open any
##   day from the office's books; a new list each year (year 2, year 3, then a yearly three whose browsers last the
##   year), leftovers carried; each project paid for once (a yearly one once a year), its standing on the partner row,
##   its browsers in BL.mall_factor, refused before Continue, when the till can't cover it, or when it would leave the
##   till short of the next rent
## - the Nest's name past its tier (free play): +1% browsers per 25 points over the next tier's mark, +8% at most
## - the year's end: due the morning after day 168 (and within the week after for a late load), once; its figures
##   count the year's own sales (the snapshot taken at Continue), then the next year's snapshot
## - perk points keep coming in the free-play year (sales since Continue), never in the season
## - old free-play saves get a snapshot and the perk baseline on load
## - every system cycles: the Window Walk / Founders' Day (year 2: 133 / 161; their scenes' year-2 lines), the
##   festivals (years 2 and 3), Hartwell's every Thursday (a consignment sells in year 2), the Society's membership
##   lapses with the year, the riverbank's stretches come back for a new year, the story-day guard has no "finale"
##   on a free-play year's last weekend, the Larkspur chains keep moving and a piece is always recoverable, the
##   calendar's labels (Y2 · Week 1 ...), rent flat
## - after the season without Continue: no festivals, no year's end, no projects

const YE := preload("res://scenes/hub/year_end.gd")
const SE := preload("res://scenes/hub/season_end.gd")
const FD := preload("res://scenes/hub/founders_day.gd")
const FS := preload("res://scenes/hub/festivals.gd")
const MS := preload("res://autoload/mall_standing.gd")
const CH := preload("res://autoload/chapters.gd")
const HS := preload("res://autoload/society.gd")
const HW := preload("res://autoload/hartwells.gd")
const RB := preload("res://autoload/riverbank.gd")
const LK := preload("res://autoload/larkspur.gd")
const LC := preload("res://autoload/lark_chains.gd")
const BL := preload("res://scenes/booth/booth_logic.gd")

func run() -> void:
	BL.register_cast()
	projects()
	year_end()
	perks()
	old_save()
	calendar()
	hartwells()
	society_and_bank()
	chains()
	not_playing_on()

func fresh(d: int, money := 30000, fp := true) -> void:
	GameState.new_game()
	GameState.autosave_enabled = false
	GameState.stats["run_id"] = "rw22_fp"
	GameState.day = 85
	GameState.minute = 480
	GameState.money = money
	GameState.flags["season_over"] = true
	if fp:
		SE.continue_year()
	GameState.day = d

func projects() -> void:
	fresh(85)
	eq(YE.due(), "", "not on the ending's own morning")
	GameState.day = 86
	eq(YE.due(), "list", "Dot's list the next morning")
	GameState.flags["ye_list"] = 86
	eq(YE.due(), "", "...once")
	eq(YE.factor(86), 1.0, "nothing done: no change")
	var p0 := MS.points()
	var m0 := GameState.money
	check(YE.fund("glass"), "new glass paid for")
	eq(GameState.money, m0 - int(YE.PROJECTS.glass.cost), "it cost $%d" % int(YE.PROJECTS.glass.cost))
	eq(MS.points() - p0, int(YE.PROJECTS.glass.pts), "the Nest's name +%d" % int(YE.PROJECTS.glass.pts))
	check(not YE.fund("glass"), "once")
	eq(YE.can_fund("glass"), "Done.", "...it says so")
	eq(YE.can_fund("upstairs"), "Not on this year's list.", "year 3's projects wait for year 3")
	check(absf(YE.factor(86) - 1.03) < 0.001, "+3%% browsers (%.3f)" % YE.factor(86))
	check(YE.fund("tearoom"), "the tea corner")
	var wd := 86
	while GameState.weekday_index(wd) < 5:
		wd += 1
	check(absf(YE.factor(wd) - 1.03 * 1.06) < 0.001, "weekends +6%% more (day %d: %.3f)" % [wd, YE.factor(wd)])
	check(absf(YE.factor(wd - 1) - 1.03) < 0.001, "...a weekday not (%.3f)" % YE.factor(wd - 1))
	check(absf(BL.mall_factor(wd) / (MS.visitor_factor(wd) * MS.event_factor(wd)) - YE.factor(wd)) < 0.02, "in the mall's browsers (BL.mall_factor)")
	var rows := {}
	for r in MS.breakdown():
		rows[str(r[0])] = int(r[1])
	eq(int(rows.get("The Nest's improvements", 0)), int(YE.PROJECTS.glass.pts) + int(YE.PROJECTS.tearoom.pts), "the card's row")
	GameState.money = 100
	check(YE.can_fund("sign") != "", "short of money: not yet (%s)" % YE.can_fund("sign"))
	check(not YE.fund("sign"), "...and nothing spent")
	eq(GameState.money, 100, "the till untouched")
	# r2: never past the next rent (missing rent ends the game)
	GameState.money = int(YE.PROJECTS.sign.cost) + GameState.next_rent() - 1
	check(YE.can_fund("sign").begins_with("Keep"), "a project that would leave the till short of rent waits (%s)" % YE.can_fund("sign"))
	GameState.money += 1
	eq(YE.can_fund("sign"), "", "...with the rent kept back, it's on")
	# the costs sit where a $15-60k bank feels them
	var total := 0
	for id in YE.ORDER:
		total += int(YE.PROJECTS[id].cost)
		check(int(YE.PROJECTS[id].cost) >= 3000 and int(YE.PROJECTS[id].cost) <= 10000, "%s costs $%d" % [id, int(YE.PROJECTS[id].cost)])
	check(total >= 15000 and total <= 20000, "the list comes to $%d" % total)
	check(YE.factor(wd) <= 1.12, "everything done: at most +12%% at weekends (%.3f)" % YE.factor(wd))
	# r2: a new list each year
	GameState.money = 60000
	GameState.day = 170
	eq(YE.year_of(), 3, "day 170 is year 3")
	var l3: Array = YE.list()
	check(l3.has("upstairs") and l3.has("lamps") and l3.has("mural"), "year 3's own list (%s)" % str(l3))
	check(l3.has("sign") and not l3.has("glass"), "...with year 2's leftover still on it, not what's done")
	var f3 := YE.factor(170)
	check(YE.fund("upstairs"), "the upstairs gallery")
	check(YE.factor(170) > f3, "...more browsers")
	GameState.day = 254
	eq(YE.year_of(), 4, "day 254 is year 4")
	var l4: Array = YE.list()
	check(l4.has("paper") and l4.has("fair") and l4.has("roof"), "year 4's yearly list (%s)" % str(l4))
	var pp := MS.points()
	check(YE.fund("paper") and YE.fund("roof"), "the city paper and the roof fund")
	eq(MS.points() - pp, int(YE.PROJECTS.paper.pts) + int(YE.PROJECTS.roof.pts), "standing for them")
	eq(YE.can_fund("paper"), "Done this year.", "once a year")
	var f4 := YE.factor(254)
	GameState.day = 338
	eq(YE.year_of(), 5, "year 5")
	eq(YE.can_fund("paper"), "", "the city paper's back on the list in year 5 (a yearly sink)")
	check(YE.factor(338) < f4 * 1.0001 and YE.factor(338) <= f4, "...and last year's advert's browsers are gone (%.3f vs %.3f)" % [YE.factor(338), f4])
	# the open entry: present("open") is the card any day (the office's books)
	check(YE.open_count() > 0, "something on the list to do (%d)" % YE.open_count())
	var src := FileAccess.get_file_as_string("res://scenes/office/ledger_board.gd")
	check(src.contains("YE.present(\"open\")") and src.contains("playing_on"), "the office's books open Dot's list while you play on")
	name_factor()

func name_factor() -> void:
	fresh(90, 30000)
	eq(YE.name_factor(), 1.0, "no name past the tier yet")
	var marks := [MS.TALKED, MS.DEST, MS.LANDMARK, MS.LANDMARK]
	MS.data().extra["festivals"] = MS.TALKED
	MS.refresh()
	eq(MS.tier(), 1, "Talked about (no Larkspur pieces: Destination is out of reach)")
	var over := MS.points() - int(marks[MS.tier()])
	MS.data().extra["festivals"] = int(MS.data().extra.get("festivals", 0)) + maxi(0, -over) + 60
	MS.refresh()
	eq(MS.tier(), 1, "...still, however many points")
	var n := YE.name_over()
	check(n >= 50, "points past the tier's next mark (%d, tier %d)" % [n, MS.tier()])
	check(absf(YE.name_factor() - (1.0 + 0.01 * float(n / 25))) < 0.001, "+1%% per 25 (%.3f)" % YE.name_factor())
	MS.data().extra["festivals"] = int(MS.data().extra.get("festivals", 0)) + 1000
	MS.refresh()
	check(absf(YE.name_factor() - 1.08) < 0.001, "capped at +8%% (%.3f)" % YE.name_factor())
	check(absf(YE.factor(90) - YE.name_factor()) < 0.001, "in the mall's browsers through YE.factor")
	GameState.flags.erase("free_play")
	eq(YE.name_factor(), 1.0, "only in a free-play year (the season's balance is untouched)")

func year_end() -> void:
	fresh(85, 30000)
	GameState.stats["sold_total"] = 40000
	GameState.stats["sold_count"] = 300
	SE.continue_year()   # (again: keeps the first snapshot)
	var sn: Dictionary = GameState.flags.ye_snap
	eq(int(sn.y), 2, "the free-play year's snapshot is year 2's")
	GameState.stats["sold_total"] = 0
	fresh(85, 30000)
	GameState.stats["sold_total"] = 0
	YE.snapshot(2)
	GameState.stats["sold_total"] = 61000
	GameState.stats["sold_count"] = 480
	GameState.flags["ye_list"] = 86
	for d in [120, 168]:
		GameState.day = d
		eq(YE.due(), "", "day %d: not yet" % d)
	GameState.day = 169
	eq(YE.ended_year(), 2, "day 169: year 2 just ended")
	eq(YE.due(), "end", "the year's end, the morning of day 169")
	var st := YE.year_stats(2)
	eq(int(st.sold), 61000, "the year's own sales")
	GameState.day = 175
	eq(YE.due(), "end", "a late load within the week still gets it")
	GameState.day = 176
	eq(YE.due(), "", "...not after")
	GameState.day = 169
	GameState.flags["ye_end_2"] = 169
	YE.snapshot(3)
	eq(YE.due(), "", "once")
	GameState.stats["sold_total"] = 70000
	eq(int(YE.year_stats(3).sold), 9000, "year 3 counts from its own start")
	GameState.day = 253
	eq(YE.due(), "end", "and year 3's end on day 253")
	# the scenes play to their end
	for t in [0, 2, 3]:
		GameState.flags["ye_tier"] = t
		var w := _walk("rw22_festivals", "ye_end")
		check(w.size() >= 3, "ye_end at tier %d (%d lines)" % [t, w.size()])
	check(_walk("rw22_festivals", "ye_list").size() >= 3, "ye_list plays")

func perks() -> void:
	GameState.new_game()
	GameState.autosave_enabled = false
	GameState.stats["sold_total"] = 90000
	var season := GameState.perk_points_earned()
	GameState.flags["free_play"] = true
	eq(GameState.perk_points_earned(), season, "no free-play points without Continue's baseline")
	GameState.flags.erase("free_play")
	GameState.day = 85
	GameState.flags["season_over"] = true
	SE.continue_year()
	eq(int(GameState.flags.fp_sold0), 90000, "the baseline taken at Continue")
	eq(GameState.perk_points_earned(), season, "nothing new at once")
	GameState.stats["sold_total"] = 90000 + GameState.FREE_PLAY_PERK_SALES * 2 + 10
	eq(GameState.perk_points_earned(), season + 2, "a point per $%d sold since" % GameState.FREE_PLAY_PERK_SALES)
	var nx: Array = GameState.next_perk_milestones()
	var nxs: Array = nx.filter(func(m): return str(m.kind) == "sales")
	check(nxs.size() == 1 and int(nxs[0].at) == 90000 + GameState.FREE_PLAY_PERK_SALES * 3, "the next one named (%s)" % str(nx))
	GameState.stats["sold_total"] = 90000 + GameState.FREE_PLAY_PERK_SALES * 50
	eq(GameState.perk_points_earned(), season + GameState.FREE_PLAY_PERK_MAX, "capped at %d" % GameState.FREE_PLAY_PERK_MAX)
	check(GameState.next_perk_milestones().filter(func(m): return str(m.kind) == "sales").is_empty(), "...and then no more sales points named")

func old_save() -> void:
	GameState.new_game()
	GameState.autosave_enabled = false
	GameState.day = 120
	GameState.stats["sold_total"] = 50000
	GameState.flags["season_over"] = true
	GameState.flags["free_play"] = true
	GameState.flags["end_pieces"] = 2
	var d := GameState._to_dict()
	var fl := FileAccess.open(GameState.SAVE_PATH % 5, FileAccess.WRITE)
	fl.store_string(JSON.stringify(d))
	fl.close()
	GameState.new_game()
	check(GameState.load_game(5), "an old free-play save loads")
	check(GameState.flags.has("ye_snap") and int(GameState.flags.ye_snap.sold) == 50000, "...with this year's figures counted from now")
	eq(int(GameState.flags.get("fp_sold0", -1)), 50000, "...and the perk baseline")
	eq(YE.due(), "list", "...and Dot's list waiting")

func calendar() -> void:
	fresh(133)
	eq(FD.due_event(), "window", "year 2's Window Walk, day 133")
	GameState.day = 161
	eq(FD.due_event(), "founders", "year 2's Founders' Day, day 161")
	GameState.day = 157
	check(FD.notice_due("founders"), "Dot's notice the Wednesday before")
	for d in [104, 146, 153, 188, 230, 237]:
		GameState.day = d
		check(FS.today() != "", "a festival on day %d" % d)
	eq(SE.week_name(85), "Y2 · Week 1", "the week's name")
	eq(SE.week_name(168), "Y2 · Week 12", "...to week 12")
	eq(SE.week_name(169), "Y3 · Week 1", "...then year 3")
	eq(Palette.weekday(168), "Sunday", "the weekday maths holds")
	for d in [167, 168]:
		check(CH.story_day(d) != "finale", "day %d: no finale weekend in a free-play year" % d)
	eq(GameState.rent_for_week(30), GameState.rent_for_week(12), "rent flat")
	# the season's town days' scenes don't replay year 1's surprise
	GameState.flags["fd_year"] = 2

func hartwells() -> void:
	fresh(86, 30000)
	HW.open_now()
	HW.data()["intro"] = 86
	GameState.flags[HW.TRUCE] = true
	for d in [88, 95, 102, 165, 172]:
		check(HW.sale_on(d) and HW.in_season(d), "a sale on Thursday %d" % d)
	check(not HW.catalogue(88).is_empty(), "with a catalogue")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var it := ItemDB.make_instance("mahogany_secretary", "estate", rng)
	it["authentic"] = true
	it["condition"] = 95
	it["dirt"] = 0
	GameState.add_item(it)
	var r := HW.consign(it, 0.5, false)
	check(bool(r.get("ok", false)), "consigned in the free-play year (%s)" % str(r.get("why", "")))
	var sale := int(r.get("sale", 0))
	check(sale > 86 and sale <= 102, "at a sale soon (day %d)" % sale)
	var m0 := GameState.money
	while GameState.day <= sale:
		GameState.end_day()
	check(HW.data().cons.is_empty(), "settled after its sale")
	check(GameState.money != m0 or not GameState.get_item(str(it.uid)).is_empty(), "sold (or came home bought in): $%d -> $%d" % [m0, GameState.money])

func society_and_bank() -> void:
	fresh(90, 30000)
	HS.open_now()
	HS.data()["member"] = 1
	GameState.day = 84
	check(HS.member(), "a member in year 1")
	GameState.day = 90
	check(not HS.member(), "lapsed in year 2 (renew for $%d)" % HS.MEMBER_COST)
	RB.data()["open"] = 60
	var p := RB.plot("kiln")
	p["rich"] = 0.2
	p["last"] = 80
	p["n"] = 4
	check(RB.richness("kiln", 84) < RB.RICH_YEAR, "thin at the season's end")
	check(RB.richness("kiln", 90) >= RB.RICH_YEAR, "a new year: the river's turned it over (%.2f)" % RB.richness("kiln", 90))
	check(RB.playing_on(), "the riverbank stays open playing on")

func chains() -> void:
	fresh(86, 30000)
	var inst := GameState.story_give("larkspur_creamer", "estate", 0)
	inst["sold_for"] = 600
	GameState.remove_item(str(inst.uid), "buyer")
	eq(LK.state("larkspur_creamer"), "elsewhere", "let go in the free-play year")
	var holders: Array = []
	for i in 70:
		GameState.end_day()
		GameState.pending_events.clear()
		check(not LC.routes("larkspur_creamer").is_empty(), "day %d: a way back (%s)" % [GameState.day, LK.holder("larkspur_creamer")])
		var h := LK.holder("larkspur_creamer")
		if holders.is_empty() or holders[-1] != h:
			holders.append(h)
	check(holders.size() >= 2, "the chain moved on in the free-play year (%s)" % str(holders))
	var price := int(LC.routes("larkspur_creamer")[0].price)
	check(price <= LC.ceiling("larkspur_creamer"), "never past its ceiling ($%d <= $%d)" % [price, LC.ceiling("larkspur_creamer")])
	check(not LC.recover("larkspur_creamer", price).is_empty(), "bought back")

func not_playing_on() -> void:
	fresh(104, 30000, false)
	eq(FS.today(), "", "no festival after the season without Continue")
	GameState.day = 169
	eq(YE.due(), "", "no year's end")
	check(YE.fund("glass") == false and YE.can_fund("glass") != "", "no projects")

func _walk(script: String, label: String) -> Array:
	var sc := VNParser.parse(FileAccess.get_file_as_string("res://data/story/%s.vn" % script))
	var pc := int(sc.labels.get(label, -1))
	var out: Array = []
	var steps := 0
	while pc >= 0 and pc < sc.cmds.size() and steps < 400:
		steps += 1
		var c: Dictionary = sc.cmds[pc]
		pc += 1
		match str(c.t):
			"jump":
				pc = int(sc.labels.get(str(c.target), -1))
			"if":
				if VNParser.eval_cond(str(c.cond)):
					pc = int(sc.labels.get(str(c.target), -1))
			"say":
				out.append(str(c.text))
			"end":
				return out
	return []
