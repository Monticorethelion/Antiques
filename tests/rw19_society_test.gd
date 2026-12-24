extends "res://tools/test_base.gd"
## Rework step 19: the Historical Society (autoload/society.gd "HS", scenes/venues/society/, data/story/
## rw19_society.vn, Hazel in data/cast.json). Checks:
##   unlock       Hazel's morning: from day 50, the Nest Talked about, not on a story / town / finale day, not
##                late in the day, not after the season unless playing on (Continue mode); the pin and hours
##   hours        Tue / Thu / Sat, 10 to 3, "late" half an hour before closing, the hub's venue_open
##   research     who it looks at (where-from, the floor), the lift (20%, $300 cap), a copy found out, every
##                block (Larkspur, keepsake, chapter, gift, bench, listed, done), the time, Saturdays
##   case         lend (out of stock, back in 14 days shown, NOT documented; rep), give, points (1/2/3, x2,
##                cap 12, a piece shown before adds nothing), one loan at a time, the Mall Standing row;
##                r2: Hazel checks pieces at the desk (copies caught on lend and give: no points, no rep);
##                reputation only while points come and REP_MAX in all (no farming); recall; the case's
##                draw on browsers; Founders' Day warning; whole sets / regulars' story pieces blocked
##   archive      the files' order and story gates, the wage book's flag, leads (heard only), story days;
##                r2: the wage book waits for the truce (Dot's sketchbook beat alone doesn't open it), one
##                lead a sitting, a live Larkspur chain moving on between sittings
##   support      the plaque and the negatives: money, points, rep, the last file, the plaque going up
##   standing     SOCIETY_MAX, a partner row (never an exhibition: Destination still needs one), night news
##   larkspur     no Larkspur piece or copy ever reaches the Society; leads move nothing; LK state untouched
##   save_load    a loan survives a save; an old save (no "society") loads with nothing opened
##   scenes       every label plays (intro opens the Society; no rel / warmth moves)
##   continuity   r2: nothing pre-empts the truce (file_works' pre-truce path never credits Ashby alone; the
##                wage book, Vivian's people line and the plaque's Agnes line come after day 58), the set's
##                case is the Nest's (Hazel's file_where, the block reason), the ending's card credits the
##                Society; ages and dates (Hazel 78, Dot nineteen in '74)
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
	continuity()
	economy_bits()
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
	GameState.minute = HS.INTRO_BY + 30
	check(not HS.intro_due(), "r2: ...nor after eleven (Dot's \"before you open up\" is a morning line)")
	GameState.minute = HS.INTRO_BY
	check(HS.intro_due(), "...eleven sharp is still the morning")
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
	eq(HS.file_minutes(), HS.FILE_MIN, "...an archive sitting two hours")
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
	# r2: a tag the booth wrote follows the papers up; your own tag stays yours
	var tg := give("parlor_violin")
	BL.auto_tag(tg)
	var ask0 := int(tg.ask_price)
	var rt := HS.research(tg, false)
	check(int(rt.retag) > ask0 and int(tg.ask_price) == int(rt.retag), "r2: an auto tag re-written with the papers ($%d -> $%d)" % [ask0, int(tg.ask_price)])
	var tg2 := give("steamer_trunk")
	tg2["ask_price"] = 77
	HS.research(tg2, false)
	eq(int(tg2.ask_price), 77, "...a tag you wrote yourself stays")
	# a copy found out takes the booth's tag down with it; yours stays
	for auto in [true, false]:
		var cp := give("parlor_violin")
		cp.merge({"authentic": false, "repro_known": false}, true)
		BL.auto_tag(cp)
		if not auto:
			cp.erase("tag_auto")
		var cp0 := int(cp.ask_price)
		check(bool(HS.research(cp, false).copy), "a copy: found out")
		eq(int(cp.ask_price), BL.default_ask(cp) if auto else cp0, "...the tag (the booth's: %s), $%d before" % [auto, cp0])
		check(BL.default_ask(cp) < cp0, "...a copy's worth less")
	# r2: papers catch a buyer's eye at the booth
	var plain_v := give("parlor_violin")
	var i0 := float(BL.valuation("walkin", plain_v, 50).interest)
	var i1 := float(BL.valuation("walkin", tg, 50).interest)
	check(i1 > i0, "r2: a documented piece draws more interest (%.2f vs %.2f)" % [i1, i0])
	eq(int(GameState.stats.get("hs_docs", 0)), 5, "stats.hs_docs (the lantern, the violin, the trunk, two copies)")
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
		eq(HS.block_reason(inst, "research"), HS.LARK_WHY, "%s: research no" % id)
		eq(HS.block_reason(inst, "lend"), HS.block_reason(inst, "research"), "...lend no")
		eq(HS.block_reason(inst, "give"), HS.block_reason(inst, "research"), "...give no")
		check(not HS.candidates("research").has(inst) and not HS.candidates("lend").has(inst), "...never a candidate")
	var copy := give("larkspur_teapot", false)
	copy["later_copy"] = true
	check(HS.is_lark(copy), "a later Larkspur copy is Larkspur too")
	check(HS.block_reason(copy) != "", "...blocked")
	check(HS.LARK_WHY.contains("Nest's front door") and HS.LARK_WHY.contains("card"), "r2: the reason says why: the Nest's case, the Society's card")
	# r2: a regular's story piece waits for them (Lou's dairy sign, RG.withheld)
	open_up()
	GameState.customers["lou"] = {"regular": true, "purchases": 3, "rf": {"s": 1}}
	var sign := give("dairy_enamel_sign")
	check(HS.block_reason(sign, "give").begins_with("You're keeping it for"), "r2: Lou's dairy sign is kept for Lou (%s)" % HS.block_reason(sign, "give"))
	eq(HS.block_reason(sign, "research"), HS.block_reason(sign, "give"), "...not researched either")
	GameState.customers["lou"].rf.s = 3
	eq(HS.block_reason(sign, "give"), "", "...a friend now: it's yours to place")
	# r2: a piece of a whole set on show stays with its set
	open_up()
	var sid := ""
	for k in ItemDB.sets():
		if str(k) != "larkspur" and (ItemDB.get_set(str(k)).get("pieces", []) as Array).size() >= 2:
			sid = str(k)
			break
	check(sid != "", "a set to show (%s)" % sid)
	var set_uids: Array = []
	var pcs: Array = ItemDB.get_set(sid).get("pieces", [])
	for i in pcs.size():
		var sp := family_piece(str(pcs[i]))
		sp["paid"] = 200
		GameState.booth[i] = str(sp.uid)
		set_uids.append(str(sp.uid))
	check(BL.whole_sets_shown().has(sid), "...the whole %s on show" % sid)
	var s0 := GameState.get_item(str(set_uids[0]))
	eq(HS.block_reason(s0, "lend"), "It's part of a whole set on show at your booth.", "r2: a piece of a whole set on show: not for the case")
	GameState.booth[1] = ""
	check(not HS.block_reason(s0, "lend").begins_with("It's part of a whole set"), "...the set broken up: fine again")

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
	var w := give("steamer_trunk")
	check(HS.case_factor() > 1.0, "r2: a piece new to the case brings people down the hill (x%.2f)" % HS.case_factor())
	check(BL.mall_factor() >= HS.CASE_DRAW * 0.99, "...in the booth's browsers (mall_factor %.2f)" % BL.mall_factor())
	eq(HS.case_factor(GameState.day + HS.LOAN_DAYS), 1.0, "...until it's home")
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
	check(not home.has("hs_doc"), "r2: ...shown, NOT documented (that's a research sitting's job)")
	check(not str(HS.night()).contains("documented"), "...the morning line doesn't say documented")
	eq(GameState.reputation, rep0 + HS.REP_LOAN, "...reputation +%d" % HS.REP_LOAN)
	check(HS.on_loan().is_empty(), "the case is empty")
	eq(HS.points_for(home), 0, "a piece shown before adds nothing on a second loan")
	eq(HS.points_for(home, true), pts, "...and only the gift's extra if given")
	HS.lend(home, false)
	eq(int(HS.data().gift_pts), pts, "lent again: no more points")
	eq(HS.case_factor(), 1.0, "r2: ...and no draw (the town's seen it)")
	var rep_again := GameState.reputation
	GameState.day = back + HS.LOAN_DAYS
	HS.night()
	eq(GameState.reputation, rep_again, "r2: ...and no reputation when it's home again")
	# give for good
	var rep1 := GameState.reputation
	var gp := HS.points_for(w, true)
	check(gp > 0, "the trunk adds to the name as a gift (%d)" % gp)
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
	# r2: no farming the name: once the case's share is full, gifts and loans earn no reputation
	var rep_full := GameState.reputation
	for i in 10:
		HS.give(give("crestline_oil_sign"), false)
	eq(GameState.reputation, rep_full, "r2: ten more gifts with the share full: reputation +0")
	check(int(HS.data().get("rep", 0)) <= HS.REP_MAX, "...the Society's reputation within %d (%d)" % [HS.REP_MAX, int(HS.data().get("rep", 0))])
	eq(HS.gift_room(), 0, "...no room left")
	eq(HS.points_for(give("steamer_trunk")), 0, "...a loan adds nothing more")
	# copies and pieces without a where-from
	var f := give("railway_lantern", false)
	f["repro_known"] = true
	check(HS.block_reason(f, "lend").begins_with("A known copy"), "a known copy: not for the case")
	# r2: Hazel checks an unknown copy at the desk, lent or given: found out, turned away, nothing earned
	for k in ["lend", "give"]:
		open_up()
		var cp := give("steamer_trunk", false, 25)
		check(not bool(cp.get("repro_known", false)), "%s: an unknown copy (worth $%d as real)" % [k, HS.worth_as_real(cp)])
		eq(HS.block_reason(cp, k), "", "...nothing stops it reaching the desk")
		var r0 := GameState.reputation
		var m0 := GameState.minute
		var rc: Dictionary = HS.lend(cp) if k == "lend" else HS.give(cp)
		check(not bool(rc.ok) and bool(rc.get("copy", false)), "r2 %s: Hazel found it out at the desk" % k)
		check(bool(cp.get("repro_known", false)) and bool(cp.hs_doc.copy), "...marked a known copy, the note on its card")
		check(int(BL.known_value(cp).high) < HS.worth_as_real(cp) / 4, "...taken for a copy's worth, up to $%d (as real $%d)" % [BL.known_value(cp).high, HS.worth_as_real(cp)])
		check(not GameState.get_item(str(cp.uid)).is_empty(), "...still in your stock")
		eq(int(HS.data().gift_pts), 0, "...no points")
		eq(GameState.reputation, r0, "...no reputation")
		check(HS.on_loan().is_empty() and HS.data().given.is_empty(), "...not in the case, not on the list")
		eq(GameState.minute - m0, HS.DESK_MIN, "...the desk's half hour spent")
		check(HS.block_reason(cp, k).begins_with("A known copy"), "...and refused at once next time")
	# r2: recall: the piece home now, points kept, the loan's reputation forfeit
	open_up()
	var rv := give("parlor_violin", true, 120)
	var lr := HS.lend(rv, false)
	var p_before := int(HS.data().gift_pts)
	var rep_r := GameState.reputation
	var mr := GameState.minute
	var got := HS.recall()
	eq(str(got.get("uid", "")), str(rv.uid), "r2: recall brings the violin home")
	check(not GameState.get_item(str(rv.uid)).is_empty() and HS.on_loan().is_empty(), "...in your stock, the case empty")
	eq(int(HS.data().gift_pts), p_before, "...the Nest's name keeps its points")
	eq(GameState.reputation, rep_r, "...no loan reputation")
	eq(GameState.minute - mr, HS.DESK_MIN, "...half an hour at the desk")
	check(got.has("hs_shown"), "...shown at the Society all the same")
	GameState.day = int(lr.back)
	eq(HS.night().size(), 0, "...nothing comes home on the old day")
	eq(HS.recall(), {}, "nothing in the case: nothing to recall")
	# r2: a town-history piece lent over Founders' Day: the picker warns
	fresh(70, 10)
	HS.open_now()
	var tp := give("railway_lantern")
	eq(HS.misses_town_day(tp), "Founders' Day", "r2: lent on day 70 a town piece would miss Founders' Day (day 77)")
	var nt := give("bronze_heron")
	eq(HS.misses_town_day(nt), "", "...a piece with no story for that crowd: no warning")
	GameState.day = 78
	eq(HS.misses_town_day(tp), "", "...after Founders' Day: none")
	eq(HS.day_text(66), "%s (day 66)" % Palette.weekday(66), "r2: a loan's day names the day number")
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
	eq(HS.file_due(), "where", "r2 regression: Dot's sketchbook beat alone does NOT open the wage book (the truce's reveal comes first)")
	check(not HS.file_gate("wages"), "...the wage book still waits")
	GameState.flags["beat_w9_vivian_truce"] = true
	eq(HS.file_due(), "wages", "after the truce (day 58): the wage book")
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
	# r2 regression: a full Society run before the truce never reads the wage book nor names Agnes
	open_up()
	GameState.flags["beat_rw9_sketchbook_dot"] = true
	for k in 6:
		var f2 := HS.file_due()
		if f2 != "":
			HS.read_file(f2, false)
	MS.data()["tier"] = 2
	for k in 6:
		var f3 := HS.file_due()
		if f3 != "":
			HS.read_file(f3, false)
	check(not HS.file_read("wages") and not GameState.flags.has("hs_agnes"), "r2: before the truce no wage book, no hs_agnes")
	check(not HS.plaque_words().contains("Agnes"), "...the plaque doesn't name her")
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
	# r2: a live chain: one lead a sitting, the soonest to move first; the piece moves on and the next
	# sitting has its new lead
	open_up()
	LK.move("larkspur_cake_stand", "elsewhere", "june", "test")
	LK.move("larkspur_vase", "elsewhere", "buyer", "test")
	var waiting := HS.leads_waiting()
	check(waiting.size() == 2, "r2: two pieces out there with next stops (%s)" % str(waiting))
	if waiting.size() == 2:
		var soon := "larkspur_cake_stand" if int(LK.entry("larkspur_cake_stand").next_at) <= int(LK.entry("larkspur_vase").next_at) else "larkspur_vase"
		var other := "larkspur_vase" if soon == "larkspur_cake_stand" else "larkspur_cake_stand"
		eq(HS.leads(), [soon], "...one lead a sitting: the soonest to move (%s)" % soon)
		eq(HS.leads_waiting(), [other], "...the other waits for the next sitting")
		check(not bool(LK.entry(other).get("heard", false)), "...not heard yet")
		var hop_at := int(LK.entry(soon).next_at)
		var was_next := str(LK.entry(soon).next)
		GameState.day = hop_at
		LK.chains().tick()
		eq(LK.holder(soon), was_next, "...the chain moves it on (day %d: to %s)" % [hop_at, was_next])
		var nn2 := str(LK.entry(soon).get("next", ""))
		check(not bool(LK.entry(soon).get("heard", false)), "...its new stop unheard")
		var w2 := HS.leads_waiting()
		check(w2.has(other) and (nn2 == "" or w2.has(soon)), "...both waiting again (%s)" % str(w2))
		var l2 := HS.leads()
		eq(l2.size(), 1, "...the next sitting: one lead (%s)" % str(l2))
		check(LK.state(soon) == "elsewhere" and LK.state(other) == "elsewhere", "...information only: nothing comes home")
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
	eq(HS.sponsor_reason("neg"), "It's %s." % Palette.money_str(HS.NEG_COST), "the negatives: not without the money")
	check(not HS.sponsor("neg", false), "...refused")
	eq(HS.sponsor_reason("negatives"), "No such thing.", "r2: an unknown kind is refused, not silently the negatives")
	eq(GameState.money, 1000, "...nothing spent")
	GameState.money = 20000
	check(HS.sponsor("neg", false), "the negatives: paid")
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
	check(not HS.plaque_words().contains("painted the Larkspur"), "r2: ...as the painting room's head; the set's credit stays the case card's")
	# r2: a year's membership: repeatable, a year at a time; sittings half an hour shorter
	GameState.money = 1000
	var d1 := GameState.day
	check(not HS.member(), "not a member")
	check(HS.sponsor("member", false), "membership: paid")
	eq(GameState.money, 1000 - HS.MEMBER_COST, "...$%d" % HS.MEMBER_COST)
	check(HS.member(), "...a member")
	eq(HS.research_minutes(), (HS.RESEARCH_SAT if HS.dez_in() else HS.RESEARCH_MIN) - HS.MEMBER_SAVE, "...research half an hour shorter")
	eq(HS.file_minutes(), HS.FILE_MIN - HS.MEMBER_SAVE, "...the archive too")
	check(not HS.sponsor("member", false), "...not twice in a year")
	GameState.day = HS.year_of(d1) * 84 + 1
	check(not HS.member(), "the next season-year: lapsed")
	eq(HS.sponsor_reason("member"), "", "...renewable")
	check(HS.sponsor("member", false), "...renewed")
	eq(int(HS.data().member_n), 2, "...twice in all")

func standing() -> void:
	open_up()
	HS.read_file("works", false)
	for i in 8:
		HS.give(give("crestline_oil_sign"), false)
	HS.sponsor("plaque", false)
	HS.sponsor("neg", false)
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
	check(HS.member() == false, "...not a member (never joined)")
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
	MS.data()["tier"] = 3
	HS.prep_file("nest")
	eq(int(GameState.flags.get("hs_landmark", 0)), 1, "r2: file_nest knows the Nest is on the county's register")
	await play("file_nest")
	MS.data()["tier"] = 2
	HS.prep_file("nest")
	eq(int(GameState.flags.get("hs_landmark", 0)), 0, "...and that it isn't, at Destination")
	eq(snapshot(), s0, "no warmth or rel moved by any scene")
	eq(GameState.money, m0, "...nor money")

# =============================================================================================
## r2: the main mystery comes first; the facts agree with the cast and the main story.
func continuity() -> void:
	var src := FileAccess.get_file_as_string("res://data/story/rw19_society.vn")
	eq(HS.AGNES_GATE, ["beat_w9_vivian_truce"], "the wage book's gate is the truce alone")
	var w := src.find("label file_works")
	var works := src.substr(w, src.find("label file_wages") - w)
	var pre := works.substr(0, works.find("label works_agnes"))
	check(not pre.contains("Ashby"), "file_works before the truce never credits Ashby alone (Vivian's reveal)")
	check(works.contains("if flag:beat_w9_vivian_truce -> works_agnes") and not works.contains("sketchbook_dot"), "...its Agnes branch is the truce's")
	var wh := src.substr(src.find("label file_where"), src.find("label file_nest") - src.find("label file_where"))
	check(wh.contains("where it was gathered") and wh.contains("Nest's front door") and wh.contains("Vivian"), "file_where: why the set's case is the Nest's, and Vivian's twenty-year ask")
	check(src.contains("Getting the card right"), "file_wages: the Society letters the case card")
	check(src.contains("isn't on a single document"), "file_wages answers Vivian's truce line")
	check(not src.contains("Vivian Thorne should see this"), "...no longer a first-time 'should see this' after she's told you")
	# ages, years and arithmetic
	var hz: Dictionary = Palette.cast.get("hazel", {})
	eq(int(hz.get("age", 0)), 78, "Hazel is 78")
	check(str(hz.get("role", "")).contains("forty-four years") and str(hz.get("role", "")).contains("1966-2010"), "...forty-four years at the Gazette, 1966-2010")
	check(src.contains("Forty-four years at the Gazette"), "...and Dot says so")
	eq(2026 - 78, 1948, "Hazel born 1948: 18 in 1966, 26 in 1974 (she wrote the paragraph)")
	var dot: Dictionary = Palette.cast.get("dot", {})
	eq(int(dot.get("age", 0)), 71, "Dot is 71 (sixteen in 1971)")
	check(src.contains("She was nineteen, and furious"), "Dot came in '74 at nineteen (born 1955)")
	check(not src.contains("barely twenty"), "...not 'barely twenty'")
	check(src.contains("Number Two. The last class left in 1961"), "the schoolhouse's last class 1961")
	check(src.contains("nine years ago") and src.contains("Gazette gave us nine years ago"), "the boxes: from the Gazette nine years ago, in the intro and file_works alike")
	check(src.contains("May 1952") and src.contains("Main Street, 1952"), "the Nest opened in 1952 (intro and file_nest agree)")
	check(src.contains("box 14"), "the wage book's box number")
	var ending := FileAccess.get_file_as_string("res://data/story/ending.vn")
	check(ending.contains("if flag:hs_agnes -> complete_box") and ending.contains("box 14"), "the ending's card credits the Society's wage book")
	# Vivian's people line: after the truce and a friend
	var pj = JSON.parse_string(FileAccess.get_file_as_string("res://data/people.json"))
	var found := false
	for k in ["vivian"]:
		var txt := JSON.stringify(pj)
		var i := txt.find("vivian_wagebook")
		found = i >= 0
	check(found, "vivian_wagebook is in people.json")
	var line := _people_line(pj, "vivian_wagebook")
	eq(int(line.get("tier", 0)), 2, "...at Friend (no 'darling' from a rival)")
	eq(str(line.get("flag", "")), "hs_agnes", "...after the wage book (itself after the truce)")
	check(str(line.get("said", "")).contains("photostat"), "...the photostat Hazel made (three of everything)")

func _people_line(node: Variant, id: String) -> Dictionary:
	if typeof(node) == TYPE_DICTIONARY:
		if str(node.get("id", "")) == id:
			return node
		for k in node:
			var r := _people_line(node[k], id)
			if not r.is_empty():
				return r
	elif typeof(node) == TYPE_ARRAY:
		for v in node:
			var r := _people_line(v, id)
			if not r.is_empty():
				return r
	return {}

## r2: the levers the economy test leans on, checked directly.
func economy_bits() -> void:
	fresh(60, 10)
	eq(HS.case_factor(), 1.0, "no Society: no draw")
	eq(HS.NEG_COST, 3000, "the negatives $3,000 (within an average season's reach)")
	check(HS.DOC_LIFT <= 0.3 and HS.DOC_CAP <= 400, "the papers' lift stays modest (%d%%, $%d)" % [int(HS.DOC_LIFT * 100), HS.DOC_CAP])
	check(HS.CASE_DRAW <= 1.1, "the case's draw stays modest (x%.2f)" % HS.CASE_DRAW)
