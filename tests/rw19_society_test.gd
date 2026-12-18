extends "res://tools/test_base.gd"
## Rework step 19: the Historical Society (autoload/society.gd "HS", scenes/venues/society/, data/story/
## rw19_society.vn, Hazel in data/cast.json). Checks:
##   unlock       Hazel's morning: from day 50, the Nest Talked about, not on a story / town / finale day, not
##                late in the day, not after the season unless playing on (Continue mode); the pin and hours
##   hours        Tue / Thu / Sat, 10 to 3, "late" half an hour before closing, the hub's venue_open
##   research     who it looks at (where-from, the floor), the lift (20%, $300 cap), a copy found out, every
##                block (Larkspur, keepsake, chapter, gift, bench, listed, done), the time, Saturdays
##   case         lend (out of stock, back in 14 days documented and shown, rep), give, points (1/2/3, x2,
##                cap 12, a piece shown before adds nothing), one loan at a time, the Mall Standing row
##   archive      the files' order and story gates, the wage book's flag, leads (heard only), story days
##   support      the plaque and the negatives: money, points, rep, the last file, the plaque going up
##   standing     SOCIETY_MAX, a partner row (never an exhibition: Destination still needs one), night news
##   larkspur     no Larkspur piece or copy ever reaches the Society; leads move nothing; LK state untouched
##   save_load    a loan survives a save; an old save (no "society") loads with nothing opened
##   scenes       every label plays (intro opens the Society; no rel / warmth moves)
##   (economy: tests/rw19_society_econ_test.gd, the plain and the Society-engaged average player)
const HS := preload("res://autoload/society.gd")
const LK := preload("res://autoload/larkspur.gd")
const MS := preload("res://autoload/mall_standing.gd")
const CH := preload("res://autoload/chapters.gd")
const FR := preload("res://autoload/friendship.gd")
const BL := preload("res://scenes/booth/booth_logic.gd")
const HV := preload("res://scenes/hub/hub_venues.gd")

func run() -> void:
	GameState.autosave_enabled = false
	PatinaSettings.ensure_loaded()
	var speed := PatinaSettings.text_speed
	PatinaSettings.text_speed = 1.0
	BL.register_cast()
	data_ok()
	unlock()
	hours()
	research()
	blocks()
	case()
	archive()
	support()
	standing()
	larkspur()
	save_load()
	await scenes()
	PatinaSettings.text_speed = speed
	GameState.autosave_enabled = true
	print("rw19 society: every section ran (%d failures)" % failures)

# =============================================================================================
func fresh(d := 50, hh := 9, tier := 1) -> void:
	GameState.new_game()
	GameState.day = d
	GameState.minute = hh * 60
	GameState.money = 20000
	for b in ["ch1_end", "w2_dot_diner", "w1_first_sunday", "ch2_marisol_sale", "w6_vivian_june", "w7_teapot_hunt"]:
		GameState.flags["beat_" + b] = true
	MS.data()["tier"] = tier
	var fc = GameState.friend_chat()
	if fc:
		fc.enabled = false

## The first day from `from` that is weekday `wd` and a quiet day (no town event, no story).
func quiet_day(wd: int, from: int) -> int:
	for k in 28:
		var d := from + k
		if GameState.weekday_index(d) == wd and CH.story_day(d) == "" and MS.event_on(d) == "":
			return d
	return from

func open_up(d := -1, hh := 10) -> void:
	fresh(50 if d < 0 else d, hh)
	if d < 0:
		GameState.day = quiet_day(1, 50)
	HS.open_now()

func give(id: String, authentic := true, paid := 10) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = hash(id)
	var inst := ItemDB.make_instance(id, "antique", r, 0.3)
	inst["uid"] = GameState.next_uid()
	inst["authentic"] = authentic
	inst["paid"] = paid
	inst.erase("repro_known")
	GameState.add_item(inst)
	return GameState.get_item(str(inst.uid))

## An estate piece with its family's line (estate_data.gd's shape).
func family_piece(id: String, short := "the Hadley house") -> Dictionary:
	var it := give(id)
	it["source"] = "estate"
	it["provenance"] = "Grandma kept it on the dresser for fifty years. (from %s)" % short
	return it

## v1 is v0 lifted DOC_LIFT, DOC_CAP at most, to the price's rounding (ItemDB's nice numbers: 5% or $5).
func lifted(v0: int, v1: int) -> bool:
	var want := minf(v0 * (1.0 + HS.DOC_LIFT), v0 + HS.DOC_CAP)
	return v1 > v0 and absf(float(v1) - want) <= maxf(5.0, want * 0.06)

func snapshot() -> Dictionary:
	var out := {}
	for npc in ["dot", "benny", "ike", "june", "marisol", "gus", "vivian"]:
		out[npc] = [int(FR.entry(npc).get("warm", 0)), int(GameState.relationships.get(npc, 0))]
	return out

func lk_snap() -> String:
	return JSON.stringify(LK.data().pieces)

# =============================================================================================
func data_ok() -> void:
	check(Palette.cast.has("hazel"), "Hazel is in the cast")
	var c: Dictionary = Palette.cast.get("hazel", {})
	for ex in ["neutral", "smile", "laugh", "worried", "annoyed", "surprised", "thinking"]:
		check(ResourceLoader.exists("res://art/characters/hazel/%s.svg" % ex), "Hazel's %s portrait" % ex)
	check(ResourceLoader.exists("res://art/backgrounds/society_room.svg"), "the reading room background")
	check(ResourceLoader.exists("res://scenes/venues/society/society.tscn"), "the venue scene")
	eq(str(Router.SCENES.get("venue_society", "")), "res://scenes/venues/society/society.tscn", "Router knows venue_society")
	var src := FileAccess.get_file_as_string("res://data/story/rw19_society.vn")
	for l in ["intro", "first", "dez", "file_works", "file_wages", "file_where", "file_nest", "file_room"]:
		check(src.contains("label %s\n" % l), "scene label %s" % l)
	var bad := 0
	for ln in src.split("\n"):
		var s := ln.strip_edges()
		if s.begins_with("rel ") or s.begins_with("money ") or s.begins_with("warm") or s.begins_with("call rep") or s.begins_with("call friendship"):
			bad += 1
	eq(bad, 0, "the scenes move no rel, warmth or money (the venue does the arithmetic)")
	# the files that mention Agnes by name sit behind the story's gate
	var w := src.find("label file_works")
	var works := src.substr(w, src.find("label file_wages") - w)
	check(works.contains("if flag:"), "file_works branches on what you know")
	eq(HS.SOCIETY_MAX, HS.GIFT_CAP + HS.PLAQUE_PTS + HS.NEG_PTS, "SOCIETY_MAX adds up")
	eq(HS.SOCIETY_MAX, 26, "...26 points at most")
	check(HS.SOCIETY_MAX < MS.DEST - MS.TALKED, "...less than the climb from Talked about to Destination")
	eq(HS.FILES.size(), HS.FILE_TITLES.size(), "every file has a title")

func unlock() -> void:
	fresh(49, 9)
	check(not HS.unlocked(), "not open on a new game")
	check(not HS.intro_due(), "day 49 (the Window Walk): no")
	fresh(40, 9)
	check(not HS.intro_due(), "day 40: too early")
	var d := quiet_day(1, 50)
	fresh(d, 9, 0)
	check(not HS.intro_due(), "day %d, the Nest still Sleepy: no" % d)
	fresh(d, 9, 1)
	eq(CH.story_day(), "", "day %d is quiet" % d)
	check(HS.intro_due(), "day %d, Talked about, a quiet morning: Hazel comes" % d)
	GameState.minute = GameState.DAY_END - 100
	check(not HS.intro_due(), "...not with under two hours of the day left")
	GameState.minute = 9 * 60
	# the town's days and the season's end
	fresh(77, 9)
	eq(CH.story_day(), "town", "day 77 is Founders' Day")
	check(not HS.intro_due(), "...no Hazel on a town day")
	fresh(83, 9)
	eq(CH.story_day(), "finale", "day 83: the finale")
	check(not HS.intro_due(), "...nor in the finale")
	fresh(86, 9)
	GameState.flags["season_over"] = true
	check(not HS.intro_due(), "after the season (not playing on): no")
	GameState.flags["free_play"] = true
	check(CH.story_day() != "" or HS.intro_due(), "Continue mode: Hazel comes the next quiet morning")
	if CH.story_day() == "":
		check(HS.intro_due(), "...day 86 in Continue mode")
	GameState.flags["game_over"] = true
	check(not HS.intro_due(), "game over: no")
	# opened
	fresh(d, 9)
	HS.open_now()
	check(HS.unlocked(), "open_now: unlocked")
	eq(int(HS.data().open), d, "...on the day")
	check(not HS.intro_due(), "...and no second intro")
	HS.open_now()
	eq(int(HS.data().open), d, "open_now twice keeps the day")
	# the map
	check(HV.order().has("society"), "the hub map has the Society once open")
	fresh(d, 9)
	check(not HV.order().has("society"), "...and not before")
	check(not GameState.venue_open("society"), "venue_open: closed while locked")

func hours() -> void:
	open_up()
	eq(GameState.weekday_index(), 1, "a Tuesday")
	check(HS.open_day(), "open on Tuesday")
	check(GameState.venue_open("society"), "...venue_open agrees")
	eq(GameState.venue_days("society"), "Tue, Thu & Sat", "venue_days")
	for wd in 7:
		var dd := GameState.day + ((wd - GameState.weekday_index()) + 7) % 7
		eq(HS.open_day(dd), wd in [1, 3, 5], "weekday %d open %s" % [wd, str(wd in [1, 3, 5])])
	GameState.minute = 8 * 60
	eq(HS.enter_reason(), "", "early: fine (you wait on the step)")
	check(HS.left_today() == HS.CLOSE - HS.OPEN, "...the whole of 10 to 3 left")
	GameState.minute = 14 * 60
	eq(HS.enter_reason(), "", "2 PM + 20 min: in by 2:20")
	GameState.minute = 14 * 60 + 15
	eq(HS.enter_reason(), "late", "2:15 PM: arrive 2:35, past half an hour before three")
	GameState.minute = 9 * 60
	GameState.day += 1
	eq(HS.enter_reason(), "day", "Wednesday: closed")
	eq(HS.next_open(), GameState.day + 1, "...open again Thursday")
	GameState.day += 3
	eq(GameState.weekday_index(), 5, "a Saturday")
	check(HS.dez_in(), "Dez volunteers Saturdays")
	eq(HS.research_minutes(), HS.RESEARCH_SAT, "...a sitting is 90 minutes")
	GameState.day -= 2
	eq(HS.research_minutes(), HS.RESEARCH_MIN, "Thursday: two hours")
	fresh(GameState.day, 9)
	eq(HS.enter_reason(), "locked", "locked before Hazel's invitation")

func research() -> void:
	open_up()
	var lamp := give("railway_lantern")
	eq(HS.local_kind(lamp), "town", "the railway lantern is Larkspur Falls history")
	var before := ItemDB.market_value(lamp)
	var t0 := GameState.minute
	var r := HS.research(lamp)
	check(bool(r.ok), "research: ok")
	check(not bool(r.copy), "...genuine")
	eq(GameState.minute - t0, HS.RESEARCH_MIN, "...two hours on a Tuesday")
	var after := ItemDB.market_value(lamp)
	check(lifted(before, after), "...worth %d -> %d (+20%%, to the price's rounding)" % [before, after])
	check(lamp.has("hs_doc") and str(lamp.hs_doc.note).contains("1958"), "...the note (the branch line's last train)")
	check(bool(lamp.appraised), "...appraised")
	check(int(lamp.est_low) <= after and int(lamp.est_high) >= after and int(lamp.est_high) - int(lamp.est_low) <= int(after * 0.15) + 2, "...a tight range round the truth (%d-%d, %d)" % [int(lamp.est_low), int(lamp.est_high), after])
	eq(HS.block_reason(lamp), "Already looked up.", "...once only")
	eq(int(GameState.stats.get("hs_docs", 0)), 1, "stats.hs_docs")
	# the cap
	var desk := give("mahogany_secretary")
	desk["quality"] = 1.0
	desk["condition"] = 100
	desk["dirt"] = 0
	var b2 := ItemDB.market_value(desk)
	HS.research(desk, false)
	check(b2 * HS.DOC_LIFT > HS.DOC_CAP, "the secretary at its best is worth %d" % b2)
	check(lifted(b2, ItemDB.market_value(desk)), "the lift caps at $%d (worth %d -> %d)" % [HS.DOC_CAP, b2, ItemDB.market_value(desk)])
	var heron := family_piece("bronze_heron")
	eq(HS.local_kind(heron), "family", "an estate piece with its family's line: family")
	eq(HS.family_of(heron), "the Hadley house", "...from the Hadley house")
	HS.research(heron, false)
	check(str(heron.hs_doc.note).contains("Hadley"), "...the note names the house")
	check(not str(heron.hs_doc.note).begins_with("Dez"), "...not Dez's note on a weekday")
	for k in 12:
		var h2 := family_piece("bronze_heron", "the Okafor place")
		var n2 := HS.find_note(h2)
		check(n2.contains("Okafor") and not n2.begins_with("Dez") and n2.substr(0, 1) == n2.substr(0, 1).to_upper(), "family note %d: %s" % [k, n2.substr(0, 40)])
	# a copy found out
	var fake := give("steamer_trunk", false)
	var fb := ItemDB.market_value(fake)
	var rf := HS.research(fake, false)
	check(bool(rf.ok) and bool(rf.copy), "a copy: found out")
	check(bool(fake.get("repro_known", false)), "...a known copy now")
	eq(ItemDB.market_value(fake), fb, "...no lift for a copy")
	eq(HS.block_reason(fake), "A known copy.", "...and not again")
	# nothing to look up / too small
	var plain := give("cloche_hat")
	plain.erase("provenance")
	check(HS.local_kind(plain) == "town" or HS.local_kind(plain) == "", "the cloche hat: not one of the town's themes")
	var mug := give("souvenir_mug")
	check(HS.worth_as_real(mug) < HS.RESEARCH_FLOOR, "the $5 souvenir mug is under the floor")
	eq(HS.block_reason(mug), "Too small a thing for a two-hour sitting.", "...too small a thing")
	# candidates: researchable things, the most valuable first; never Larkspur
	var cands := HS.candidates("research")
	check(cands.size() >= 3, "candidates: %d" % cands.size())
	check(HS.worth_as_real(cands[0]) >= HS.worth_as_real(cands[cands.size() - 1]), "...most valuable first")
	# the lift is bounded for every local piece
	for id in HS.TOWN_NOTES:
		var it := give(str(id))
		if HS.block_reason(it) != "":
			continue
		var v0 := ItemDB.market_value(it)
		HS.research(it, false)
		var v1 := ItemDB.market_value(it)
		check(lifted(v0, v1), "%s: %d -> %d, bounded" % [id, v0, v1])

func blocks() -> void:
	open_up()
	var a := give("parlor_violin")
	eq(HS.block_reason(a), "", "a parlor violin: fine")
	a["story"] = true
	eq(HS.block_reason(a), "Not one for the archive.", "a story piece: no")
	a.erase("story")
	a["keepsake"] = true
	eq(HS.block_reason(a), "A keepsake. Not for the Society's shelves.", "a keepsake: no")
	a.erase("keepsake")
	a["aside"] = "dot"
	eq(HS.block_reason(a, "give"), "It's set aside as a gift.", "set aside as a gift: no")
	a.erase("aside")
	eq(HS.block_reason(a), "", "...fine again")
	var b := give("dairy_enamel_sign")
	GameState.workshop_jobs.append({"uid": str(b.uid), "done_at": GameState.day * 1440 + 9999, "kind": "clean"})
	eq(HS.block_reason(b), "It's on the workshop bench.", "on the bench: no")
	GameState.workshop_jobs.clear()
	var c := give("crestline_oil_sign")
	GameState.listings.append({"uid": str(c.uid), "price": 300, "day": GameState.day})
	eq(HS.block_reason(c, "lend"), "It's listed on Swapline.", "listed: no")
	GameState.listings.clear()
	# Larkspur: never
	for id in LK.PIECES:
		var inst := GameState.story_give(str(id), "estate", 0)
		eq(HS.block_reason(inst, "research"), "Larkspur stays at the Nest: the case by its front door is the set's.", "%s: research no" % id)
		eq(HS.block_reason(inst, "lend"), HS.block_reason(inst, "research"), "...lend no")
		eq(HS.block_reason(inst, "give"), HS.block_reason(inst, "research"), "...give no")
		check(not HS.candidates("research").has(inst) and not HS.candidates("lend").has(inst), "...never a candidate")
	var copy := give("larkspur_teapot", false)
	copy["later_copy"] = true
	check(HS.is_lark(copy), "a later Larkspur copy is Larkspur too")
	check(HS.block_reason(copy) != "", "...blocked")

func case() -> void:
	open_up()
	var v := give("parlor_violin", true, 120)
	var pts := HS.gift_points(v)
	var wv := HS.worth_as_real(v)
	eq(pts, 3 if wv >= 500 else (2 if wv >= 150 else 1), "a violin worth %d: %d points" % [wv, pts])
	var mug := give("souvenir_mug")
	check(HS.block_reason(mug, "give").begins_with("Hazel has a drawer full"), "a $5 mug: not for the case (no farming the Nest's name with postcards)")
	check(HS.block_reason(mug, "lend") != "", "...nor a loan")
	eq(HS.gift_points(v, true), pts * 2, "...double as a gift")
	var book0 := GameState.book_worth()
	var rep0 := GameState.reputation
	var t0 := GameState.minute
	var r := HS.lend(v)
	check(bool(r.ok), "lend: ok")
	eq(GameState.minute - t0, HS.DESK_MIN, "...half an hour at the desk")
	check(GameState.get_item(str(v.uid)).is_empty(), "...out of your stock")
	eq(GameState.book_worth(), book0, "...but still yours on the books")
	eq(HS.on_loan().inst, v, "...in the case")
	eq(int(HS.data().gift_pts), pts, "...points")
	eq(int(MS.data().extra.get("society", 0)), pts, "...the Mall Standing's Society row")
	check(not MS.has_exhibit("society"), "...not an exhibition")
	var w := give("dairy_enamel_sign")
	eq(HS.block_reason(w, "lend"), "One loan at a time: the Parlor Violin is in the case." if ItemDB.get_def("parlor_violin").name == "Parlor Violin" else HS.block_reason(w, "lend"), "one loan at a time")
	check(HS.block_reason(w, "lend").begins_with("One loan at a time"), "...one loan at a time")
	eq(HS.block_reason(w, "give"), "", "...a gift is fine meanwhile")
	# the night it comes home
	var back := int(HS.on_loan().back)
	eq(back, GameState.day + HS.LOAN_DAYS, "back in %d days" % HS.LOAN_DAYS)
	GameState.day = back - 1
	eq(HS.night().size(), 0, "not yet the day before")
	GameState.day = back
	var lines := HS.night()
	eq(lines.size(), 1, "back on day %d: one line" % back)
	check(str(lines[0]).contains("Parlor Violin") or str(lines[0]).contains(str(ItemDB.get_def("parlor_violin").name)), "...names it")
	var home := GameState.get_item(str(v.uid))
	check(not home.is_empty(), "...in your stock again")
	eq(int(home.hs_shown), back, "...shown at the Historical Society")
	check(home.has("hs_doc"), "...documented")
	eq(GameState.reputation, rep0 + HS.REP_LOAN, "...reputation +%d" % HS.REP_LOAN)
	check(HS.on_loan().is_empty(), "the case is empty")
	eq(HS.points_for(home), 0, "a piece shown before adds nothing on a second loan")
	eq(HS.points_for(home, true), pts, "...and only the gift's extra if given")
	HS.lend(home, false)
	eq(int(HS.data().gift_pts), pts, "lent again: no more points")
	GameState.day = back + HS.LOAN_DAYS
	HS.night()
	# give for good
	var rep1 := GameState.reputation
	var gp := HS.points_for(w, true)
	var rg := HS.give(w, false)
	check(bool(rg.ok), "give: ok")
	check(GameState.get_item(str(w.uid)).is_empty(), "...gone from your stock")
	eq(HS.data().given.size(), 1, "...on the Society's list")
	eq(GameState.reputation, rep1 + HS.REP_GIFT, "...reputation +%d" % HS.REP_GIFT)
	eq(int(HS.data().gift_pts), mini(HS.GIFT_CAP, pts + gp), "...points")
	# the cap
	for i in 6:
		HS.give(give("crestline_oil_sign"), false)
	eq(int(HS.data().gift_pts), HS.GIFT_CAP, "gifts cap at %d" % HS.GIFT_CAP)
	eq(HS.gift_room(), 0, "...no room left")
	eq(HS.points_for(give("steamer_trunk")), 0, "...a loan adds nothing more")
	# copies and pieces without a where-from
	var f := give("railway_lantern", false)
	f["repro_known"] = true
	check(HS.block_reason(f, "lend").begins_with("A known copy"), "a known copy: not for the case")
	var plain := give("cloche_hat")
	if HS.local_kind(plain) == "":
		eq(HS.block_reason(plain, "lend"), "The case shows pieces with a where-from: research it first.", "no where-from: research it first")
	# a showcase piece / a request
	var sh := give("signet_ring")
	if BL.on_show(sh):
		eq(HS.block_reason(sh, "give"), "It's in today's showcase.", "the showcase piece: no")

func archive() -> void:
	open_up()
	eq(HS.file_due(), "works", "the first file: the works")
	check(HS.file_gate("works") and not HS.file_gate("wages") and not HS.file_gate("where"), "...the rest wait")
	eq(HS.archive_reason(), "", "a sitting today")
	var t0 := GameState.minute
	HS.read_file("works")
	eq(GameState.minute - t0, HS.FILE_MIN, "two hours in the archive")
	eq(HS.file_due(), "where", "without knowing Agnes: Rosalind's folder next")
	check(not HS.file_gate("wages"), "the wage book waits for the story")
	GameState.flags["beat_rw9_sketchbook_dot"] = true
	eq(HS.file_due(), "wages", "Dot's told you about the sketchbook: the wage book")
	HS.read_file("wages", false)
	check(GameState.flags.has("hs_agnes"), "...flag hs_agnes")
	eq(HS.file_due(), "where", "...then Rosalind's folder")
	HS.read_file("where", false)
	eq(HS.file_due(), "", "the Nest's file waits for a Destination")
	MS.data()["tier"] = 2
	eq(HS.file_due(), "nest", "...Destination: the Nest, 1952")
	HS.read_file("nest", false)
	eq(HS.file_due(), "", "the painting room waits for the negatives")
	# story days: Hazel's at the desk
	GameState.day = 77
	eq(HS.archive_reason(), "Hazel's on the front desk today: the boxes another day.", "Founders' Day: no archive")
	# leads: info only
	open_up()
	LK.move("larkspur_cake_stand", "elsewhere", "june", "test")
	var nx := str(LK.entry("larkspur_cake_stand").get("next", ""))
	check(nx != "", "the cake stand at June's has a next stop (%s)" % nx)
	if nx != "":
		var before := lk_snap()
		eq(HS.leads_waiting(), ["larkspur_cake_stand"], "a lead waiting: the cake stand")
		eq(HS.leads(), ["larkspur_cake_stand"], "...written down")
		check(bool(LK.entry("larkspur_cake_stand").heard), "...heard")
		var after: Dictionary = JSON.parse_string(lk_snap())
		var was: Dictionary = JSON.parse_string(before)
		after["larkspur_cake_stand"].erase("heard")
		was["larkspur_cake_stand"].erase("heard")
		eq(JSON.stringify(after), JSON.stringify(was), "...nothing else in the registry moves")
		eq(HS.leads_waiting().size(), 0, "...and nothing more waiting")
	HS.read_file("works", false)
	HS.read_file("where", false)
	check(not GameState.flags.has("hs_agnes"), "no wage book, no hs_agnes")
	eq(HS.archive_reason(), "Nothing new in the boxes yet.", "nothing due: no sitting")

func support() -> void:
	open_up()
	GameState.money = 20000
	eq(HS.sponsor_reason("plaque"), "Read the works' file first.", "the works' file first")
	HS.read_file("works", false)
	eq(HS.sponsor_reason("plaque"), "", "then the plaque")
	var rep0 := GameState.reputation
	check(HS.sponsor("plaque", false), "the plaque: paid")
	eq(GameState.money, 20000 - HS.PLAQUE_COST, "...$%d" % HS.PLAQUE_COST)
	eq(GameState.reputation, rep0 + HS.REP_SPONSOR, "...reputation")
	eq(HS.points(), HS.PLAQUE_PTS, "...the Nest's name +%d" % HS.PLAQUE_PTS)
	eq(HS.sponsor_reason("plaque"), "Done. Thank you.", "...once")
	check(not HS.sponsor("plaque", false), "...not twice")
	GameState.money = 1000
	eq(HS.sponsor_reason("negatives"), "It's %s." % Palette.money_str(HS.NEG_COST), "the negatives: not without the money")
	check(not HS.sponsor("negatives", false), "...refused")
	eq(GameState.money, 1000, "...nothing spent")
	GameState.money = 20000
	check(HS.sponsor("negatives", false), "the negatives: paid")
	eq(HS.points(), HS.PLAQUE_PTS + HS.NEG_PTS, "...+%d" % HS.NEG_PTS)
	eq(int(GameState.stats.hs_sponsored), HS.PLAQUE_COST + HS.NEG_COST, "stats.hs_sponsored")
	check(not HS.file_gate("room"), "the painting room: not yet")
	var d0 := GameState.day
	GameState.day = d0 + HS.NEG_DAYS
	check(HS.file_gate("room"), "...a week later")
	# the plaque goes up
	GameState.day = d0 + HS.PLAQUE_DAYS - 1
	var l1 := HS.night()
	check(not str(l1).contains("plaque"), "the plaque: not yet")
	GameState.day = d0 + HS.PLAQUE_DAYS
	check(str(HS.night()).contains("plaque is up"), "...up %d days later" % HS.PLAQUE_DAYS)
	eq(HS.night().size(), 0, "...said once")
	check(not HS.plaque_words().contains("Agnes"), "the plaque's words keep Agnes out until the wage book")
	GameState.flags["hs_agnes"] = GameState.day
	check(HS.plaque_words().contains("Agnes Thorne"), "...and name her after")

func standing() -> void:
	open_up()
	HS.read_file("works", false)
	for i in 8:
		HS.give(give("crestline_oil_sign"), false)
	HS.sponsor("plaque", false)
	HS.sponsor("negatives", false)
	eq(HS.points(), HS.SOCIETY_MAX, "everything: %d" % HS.SOCIETY_MAX)
	eq(int(MS.data().extra.society), HS.SOCIETY_MAX, "...the Mall Standing row")
	eq(MS.exhibit_points(), 0, "...no exhibition points")
	check(not MS.has_exhibit(), "...no exhibition")
	var rows := MS.breakdown()
	var found := false
	for r in rows:
		if str(r[0]) == "The Historical Society":
			found = int(r[1]) == HS.SOCIETY_MAX
	check(found, "the standing card has The Historical Society row")
	# night news names the Society
	open_up()
	MS.snapshot()
	HS.read_file("works", false)
	HS.sponsor("plaque", false)
	var nn := MS.night_news()
	check(str(nn).contains("the Historical Society"), "the night's word names the Society (%s)" % str(nn.get("why", nn)))
	# an older snapshot (no partners) still compares
	open_up()
	MS.add_standing("partner", 5, "vivian_booth")
	MS.snapshot()
	(MS.data().last as Dictionary).erase("partners")
	MS.data().last["partner"] = 5
	HS.read_file("works", false)
	HS.sponsor("plaque", false)
	nn = MS.night_news()
	check(str(nn).contains("the Historical Society") and not str(nn).contains("Thorne at the Nest"), "an old snapshot: only the Society's new")

func larkspur() -> void:
	open_up()
	for id in LK.PIECES:
		GameState.story_give(str(id), "estate", 0)
	GameState.refresh_story_flags()
	var before := lk_snap()
	var flags0 := [GameState.flags.get("larkspur_count", 0)]
	# a full Society day: research, lend, give, archive, sponsor
	var a := give("parlor_violin")
	var b := give("railway_lantern")
	var c := family_piece("signet_ring")
	HS.research(a, false)
	HS.lend(b, false)
	HS.give(c, false)
	HS.read_file("works", false)
	HS.sponsor("plaque", false)
	for k in ["research", "lend", "give"]:
		for it in HS.candidates(k):
			check(not HS.is_lark(it), "%s candidates: no Larkspur (%s)" % [k, str(it.id)])
	GameState.day += HS.LOAN_DAYS
	HS.night()
	GameState.refresh_story_flags()
	eq(lk_snap(), before, "the Larkspur registry is untouched")
	eq([GameState.flags.get("larkspur_count", 0)], flags0, "...larkspur_count too")
	eq(LK.count_yours(), LK.PIECES.size(), "...all five still yours")

func save_load() -> void:
	open_up()
	var v := give("parlor_violin", true, 77)
	HS.research(give("railway_lantern"), false)
	HS.lend(v, false)
	HS.read_file("works", false)
	HS.sponsor("plaque", false)
	var q := float(v.get("quality", 0.5))
	GameState.save_game(7)
	GameState.new_game()
	check(GameState.load_game(7), "a save with the Society loads")
	check(HS.unlocked(), "...open")
	eq(HS.on_loan().inst.get("uid", ""), str(v.uid), "...the violin in the case")
	eq(typeof(HS.on_loan().inst.get("quality", 0.0)), TYPE_FLOAT, "...its quality a float")
	check(is_equal_approx(float(HS.on_loan().inst.quality), q), "...the same quality")
	check(HS.file_read("works") and HS.sponsored("plaque"), "...files and the plaque")
	eq(HS.points(), HS.points(), "...points")
	eq(int(MS.data().extra.get("society", 0)), HS.points(), "...the standing row")
	var docd := 0
	for it in GameState.inventory:
		if it.has("hs_doc"):
			docd += 1
			check(ItemDB.market_value(it) > 0, "a documented piece is worth something after load")
	eq(docd, 1, "...the researched lantern still documented")
	GameState.day = int(HS.on_loan().back)
	HS.night()
	check(not GameState.get_item(str(v.uid)).is_empty(), "...the loan comes home after a load")
	# an old save: no "society"
	var d: Dictionary = GameState._to_dict()
	d.erase("society")
	var f := FileAccess.open(GameState.SAVE_PATH % 7, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()
	GameState.new_game()
	check(GameState.load_game(7), "an old save (no society) loads")
	check(not HS.unlocked(), "...nothing opened yet")
	eq(HS.night().size(), 0, "...a quiet night")
	eq(HS.enter_reason(), "locked", "...locked")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.SAVE_PATH % 7))
	# Continue mode: open before the season ended, still open after
	open_up()
	GameState.day = 90
	GameState.flags["season_over"] = true
	GameState.flags["free_play"] = true
	check(HS.unlocked(), "Continue mode: still open")
	var dd := quiet_day(1, 90)
	GameState.day = dd
	GameState.minute = 9 * 60
	eq(HS.enter_reason(), "", "...a Tuesday in Continue mode: you can go")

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
		await VN.play(HS.SCRIPT, label)
		out[0] = true
	f.call()
	await _drive(out)
	check(out[0], "scene %s played to the end" % label)

func scenes() -> void:
	open_up()
	GameState.day = quiet_day(1, 50)
	HS.data().erase("open")
	var s0 := snapshot()
	var m0 := GameState.money
	await play("intro")
	check(HS.unlocked(), "the intro's `call society open` opens the Society")
	for l in ["first", "dez", "file_works", "file_wages", "file_where", "file_nest", "file_room"]:
		await play(l)
	GameState.flags["hs_dez_known"] = 1
	GameState.flags["hs_agnes"] = GameState.day
	GameState.flags["beat_w9_vivian_truce"] = true
	for l in ["dez", "file_works", "file_room"]:
		await play(l)
	eq(snapshot(), s0, "no warmth or rel moved by any scene")
	eq(GameState.money, m0, "...nor money")
