extends "res://tools/test_base.gd"
## Rework step 18: regulars become friends (autoload/regulars.gd "RG", data/regulars.json,
## data/story/rw18_regulars.vn, the booth's _regular_moment, the People page's Regulars) and Vivian takes a
## stall (scenes/hub/vivian_booth.gd "VB", data/story/rw18_vivian_booth.vn, flags.vivian_booth). Checks:
##   data_ok        every regular (not the Lantern's envoy) has three beats, a story piece that exists and can be
##                  found, a perk of a known kind, About lines and an ending line; the scenes parse and speak
##                  in the cast's voices; the arithmetic in them (ages, years) adds up
##   progression    stage 1 / 2 by purchases and requests filled; one beat a day; the personal request (fair
##                  price, within their budget, a longer deadline); filling it makes a friend; asked again
##                  when it runs out, never lost; flags rg_<cid> / rg_friends
##   perks          word (+3% browsers on their days, never more than +6%; the walk-in remark), brings
##                  (every 14 days, 85% of street, genuine, never Larkspur), standing (stockroom only, never
##                  over street, never a copy / story / Larkspur / a held piece), and their bounds
##   econ           the econ sim's average season with every word friend from day 1: a small lift
##   pacing         nothing here moves the main cast's warmth, rel() or tiers
##   vivian gates   Destination AND a close friendship (Close, or Friend with vivian_c3_nest); a rival never;
##                  the truce; not while she's racing you to Unit 31C; the Gazette first (LAG)
##   vivian guards  story days, town days, game over, the season's end before the choice, continue mode
##   vivian take    the flag, the Mall Standing row (+10, once), the floor drawn, her week at the Nest, her
##                  chat at the booth, the "booth by the window" line retired
##   endings        the "booth nineteen" lines fire, "asked Dorothea" is replaced; Sorrel / keep branches;
##                  the regulars' lines in the ending
##   save_load      regulars' records and the flag saved; an old save (no rf, no flag) loads and catches up
##   scenes         the beats and Vivian's scene play through the VN runner
## Round 2 (the critic's review, findings 1-23):
##   withheld       a regular's story piece is never theirs by another door before they're a friend: the
##                  shelves (pick_item), their ordinary requests, whole and part set offers; a save where
##                  they'd already bought it: beat 2 remembers it (rg_had branch), a friend then and there
##   handover       one beat a visit: the personal request isn't handed over on the visit it was asked (or
##                  asked again); the genuine piece first; a copy is caught (their line), no sale
##   asks           ordinary requests carry on between personal asks; softer and further apart after three;
##                  long deadlines read "N days from now"; "A pair of ... Earrings"
##   standing       unknown copies caught and marked, known copies skipped, the showcase skipped, budget cap
##   guards         no beat, ask or perk on a story / town day
##   vivian gates   chapter 3 first, always: Destination + "The Nest has people" + Friend; or chapter 3 kept
##                  in her window + Close (her scene remembers it); a week after the chapter; the People
##                  page's pencil signpost; booth nineteen held for her on the floor (never a dealer's)
##   continuity     one theatre (the Falls Playhouse), one Lou (the diner), Gus's Nadia, Dez's carousel
##                  (the set's rarest), Kenji's dirt, the ending's and the Gazette's Vivian lines
##   natural season the econ sim's average season with the regulars visiting as they're drawn, requests
##                  hunted, every story piece put on the shelves early: nobody gets their story piece by
##                  another door, and no personal request is filled on the visit it was asked
const RG := preload("res://autoload/regulars.gd")
const VB := preload("res://scenes/hub/vivian_booth.gd")
const FR := preload("res://autoload/friendship.gd")
const MS := preload("res://autoload/mall_standing.gd")
const CH := preload("res://autoload/chapters.gd")
const BL := preload("res://scenes/booth/booth_logic.gd")
const MallView := preload("res://scenes/hub/mall_view.gd")
const Sim := preload("res://tests/lib/econ_sim.gd")
const SEEDS := [7, 2024, 99, 1000, 1001, 1002, 1003, 1004]   # (three seeds read +-6% on dice alone)
const MAIN := ["dot", "benny", "ike", "june", "marisol", "gus", "vivian"]

func run() -> void:
	GameState.autosave_enabled = false
	PatinaSettings.ensure_loaded()
	BL.register_cast()
	data_ok()
	progression()
	perks()
	pacing()
	vivian_gates()
	vivian_guards()
	vivian_take()
	endings()
	save_load()
	withheld()
	handover()
	asks()
	standing_r2()
	guards()
	mall_aisle()
	continuity()
	await scenes()
	natural_season()
	econ()
	GameState.autosave_enabled = true

# =============================================================================================
func fresh(d := 30, hh := 10) -> void:
	GameState.new_game()
	GameState.day = d
	GameState.minute = hh * 60
	GameState.money = 5000
	FR.reset_best()
	var fc = GameState.friend_chat()
	if fc:
		fc.enabled = false

## A regular with n purchases and r requests filled (the booth's own record).
func regular(cid: String, n: int, r: int) -> Dictionary:
	var st: Dictionary = BL.cstate(cid)
	st["purchases"] = n
	st["regular"] = n >= BL.regular_threshold()
	st["requests_done"] = r
	return st

func befriend(cid: String) -> void:
	regular(cid, 6, 2)
	RG.set_stage(cid, 1)
	GameState.day += 6
	RG.set_stage(cid, 2)
	RG.ask_story(cid)
	BL.cstate(cid)["request"] = null
	RG.complete(cid)

func set_tier(npc: String, t: int) -> void:
	var e := FR.entry(npc)
	var want := int(FR.TIER_PTS[clampi(t, 0, 4)])
	e["warm"] = maxi(0, int(e.get("warm", 0)) + want - FR.points(npc))
	if FR.tier(npc) > t:
		e["warm"] = maxi(0, int(e.get("warm", 0)) - (FR.points(npc) - want))

## Vivian as a friend at tier t after the truce (story rel 0: out of the rival band).
func vivian_friend(t: int) -> void:
	GameState.flags["vivian_first"] = "polite"
	GameState.flags["beat_w9_vivian_truce"] = true
	GameState.relationships["vivian"] = 0
	set_tier("vivian", t)

## Her chapter 3 told `ago` days back, with what you said that night ("nest" or "keep").
func chapter3(answer := "nest", ago := 10) -> void:
	GameState.flags["ch_vivian_3"] = GameState.day - ago
	GameState.flags.erase("vivian_c3_nest")
	GameState.flags.erase("vivian_c3_keep")
	GameState.flags["vivian_c3_" + answer] = 1

func destination(days_ago := 5) -> void:
	MS.data()["tier"] = 2
	MS.data().tier_day["2"] = GameState.day - days_ago

func vn_text(script: String) -> String:
	return FileAccess.get_file_as_string("res://data/story/%s.vn" % script)

# =============================================================================================
func data_ok() -> void:
	var d := RG.data()
	var custs: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/customers.json")).customers
	var src := vn_text(RG.SCRIPT)
	var parsed := VNParser.parse(src)
	eq(parsed.errors, [], "rw18_regulars.vn parses")
	var ending := vn_text("ending")
	var ids := RG.ids()
	eq(ids.size(), 10, "ten regulars can become friends")
	check(not ids.has("ambrose"), "the Quiet Lantern's envoy keeps his own story")
	var kinds := {}
	for cid in ids:
		var c := str(cid)
		check(custs.has(c), "%s is a booth customer" % c)
		var df := RG.def(c)
		eq((df.get("thread", []) as Array).size(), 3, "%s: three beats" % c)
		for b in [1, 2, 3]:
			check(parsed.labels.has("%s_%d" % [c, b]), "%s: beat %d scene" % [c, b])
		check(parsed.labels.has("%s_had" % c) and src.find("if flag:rg_had -> %s_had" % c) > src.find("label %s_2" % c) and src.find("if flag:rg_had -> %s_had" % c) < src.find("label %s_3" % c),
			"%s: beat 2 remembers a story piece already sold to them" % c)
		check(str(df.get("copy", "")) != "" and str(df.get("ask_soft", "")) != "", "%s: a line for a copy, and a softer ask" % c)
		var sid := str(df.get("story", {}).get("id", ""))
		var idef: Dictionary = ItemDB.get_def(sid)
		check(not idef.is_empty() and idef.get("loot", true) != false and str(idef.get("set_id", "")) != "larkspur",
			"%s: the personal request (%s) is a findable piece" % [c, sid])
		var k := RG.perk_kind(c)
		check(k in ["word", "brings", "standing"], "%s: a known perk (%s)" % [c, k])
		kinds[k] = int(kinds.get(k, 0)) + 1
		check(str(RG.perk(c).get("txt", "")) != "" and str(RG.perk(c).get("short", "")) != "", "%s: the perk in words" % c)
		if k == "word":
			check(str(RG.perk(c).get("remark", "")) != "" and not (RG.perk(c).get("days", []) as Array).is_empty(), "%s: word days and a walk-in's remark" % c)
		elif k == "brings":
			check(str(RG.perk(c).get("offer", "")) != "" and not (RG.perk(c).get("cats", []) as Array).is_empty(), "%s: what they bring" % c)
		else:
			check(str(RG.perk(c).get("ask", "")) != "" and str(RG.perk(c).get("copy", "")) != "", "%s: their standing order's ask, and a line for a copy" % c)
		for s in ["1", "2", "3"]:
			check(str(df.get("about", {}).get(s, "")) != "", "%s: About line at stage %s" % [c, s])
		check(str(df.get("ask_again", "")) != "" and str(df.get("where", "")) != "", "%s: asks again; where to find them" % c)
		check(ending.find("label rg_%s\n" % c) >= 0 and ending.find("if flag:rg_%s>=3 -> rg_%s" % [c, c]) >= 0, "%s: a line in the ending" % c)
	eq(kinds, {"word": 4, "brings": 3, "standing": 3}, "perks spread across the three kinds")
	# word days don't overlap: one friend's word a day at most
	var seen := {}
	for cid in ids:
		for wd in RG.perk(str(cid)).get("days", []):
			check(not seen.has(wd), "word days don't overlap (%s)" % wd)
			seen[wd] = true
	# speakers in the cast; no story hooks (the booth applies the stage); no tics the critics flagged
	for c in parsed.cmds:
		if str(c.t) == "say" and str(c.who) != "" and str(c.who) != "you":
			check(Palette.cast.has(str(c.who)), "speaker %s is in the cast" % str(c.who))
			check(ids.has(str(c.who)), "only the regulars speak in their beats (%s)" % str(c.who))
		check(str(c.t) != "call" and str(c.t) != "rel" and str(c.t) != "money" and str(c.t) != "bg", "beats move nothing and keep the booth behind them")
	check(src.find("never once") < 0 and src.find("Ohio") < 0, "none of the flagged tics")
	# the customer Priya speaks as herself (rw16's Priya Nair no longer shadows her id)
	eq(str(Palette.cast.priya.get("full_name", "")), "Priya Raman", "the booth's Priya keeps her own name and portrait")
	check(Palette.cast.has("nadia") and not Palette.cast.has("priya_nair"), "Gus's keyboardist is Nadia Nair now (one Priya at the booth)")
	# arithmetic: Mabel 72 lost the pot at 26 -> 46 years; Hank 40 years, the roundhouse 6 years shut at 66;
	# Theo 24 bought it at 14; Kenji's drawer 1931; Walt danced from 1961
	eq(int(custs.mabel.age) - 26, 46, "Mabel: twenty-six to seventy-two is forty-six years")
	check(src.find("Forty-six years") >= 0 and src.find("twenty-six") >= 0, "...and the scene says so")
	check(int(custs.hank.age) - 6 - 40 >= 18, "Hank started on the engines as a grown man (%d)" % (int(custs.hank.age) - 46))
	check(int(custs.theo.age) > 16 and src.find("I was fourteen") >= 0, "Theo bought it at fourteen, ten years ago")
	check(str(custs.walt.bio).find("1961") >= 0 and src.find("from 1961") >= 0, "Walt and Rosalind from 1961, as his bio")
	check(str(custs.lou.bio).find("Rhoda") >= 0, "Lou runs the diner for Rhoda (rw13's owner)")
	# Vivian's scene
	var vsrc := vn_text(VB.SCRIPT)
	var vp := VNParser.parse(vsrc)
	eq(vp.errors, [], "rw18_vivian_booth.vn parses")
	for l in ["start", "nest", "keep", "terms", "sign"]:
		check(vp.labels.has(l), "Vivian's scene: %s" % l)
	check(not vp.labels.has("plain"), "no branch for a stall before her chapter 3 (it never comes first)")
	check(vsrc.find("You told me to keep it") >= 0, "the keep branch remembers your answer that night")
	check(vsrc.find("nineteen") >= 0 and vsrc.find("Thorne at the Nest") >= 0 and vsrc.find("Larkspur") >= 0, "booth nineteen, the sign, and no Larkspur on its shelves")
	check(vsrc.find("Thirty pieces") >= 0, "the cabinet: thirty of thirty-one pieces (rw16)")

# =============================================================================================
func progression() -> void:
	fresh(30)
	var cid := "mabel"
	regular(cid, 2, 0)
	eq(RG.beat_due(cid), 0, "not a regular yet: nothing")
	regular(cid, 4, 0)
	eq(RG.beat_due(cid), 0, "a regular with no request found yet: nothing")
	regular(cid, 4, 1)
	eq(RG.beat_due(cid), 1, "four purchases and a request filled: on first-name terms")
	RG.set_stage(cid, 1)
	eq(RG.stage(cid), 1, "stage 1")
	eq(RG.stage_name(cid), "On first-name terms", "...by name")
	eq(int(GameState.flags.get("rg_mabel", 0)), 1, "flag rg_mabel mirrors the stage")
	eq(RG.on_page(), ["mabel"], "on the People page's Regulars from stage 1")
	eq(RG.beat_due(cid), 0, "one beat a day")
	regular(cid, 6, 2)
	GameState.day += 1
	eq(RG.beat_due(cid), 0, "stage 2 waits a few days")
	GameState.day += 4
	eq(RG.beat_due(cid), 2, "...then their story")
	BL.cstate(cid)["request"] = {"id": "x", "deadline": GameState.day + 3, "reward": 10}
	eq(RG.beat_due(cid), 0, "...not while an ordinary request is open")
	BL.cstate(cid)["request"] = null
	RG.set_stage(cid, 2)
	var q := RG.ask_story(cid)
	check(RG.is_story_req(q) and str(q.id) == "hollis_bluebird_teapot", "their personal request: the Bluebird teapot")
	eq(int(q.deadline) - GameState.day, RG.STORY_DAYS, "...with twelve days to find it")
	check(str(q.text).find("within 12 days") >= 0, "...said as a count of days, not 'by Sunday' (%s)" % str(q.text))
	check(str(BL.request_subs(q).day).find("12 days from now") >= 0, "...and the reminder's day reads '12 days from now' (%s)" % str(BL.request_subs(q).day))
	var g: Vector2i = ItemDB.guide_range(str(q.id))
	check(int(q.reward) <= int(BL.cdef(cid).budget_max) and float(q.reward) <= (g.x + g.y) * 0.5 * 1.3 + 15.0, "...at a fair price, within her budget ($%d)" % int(q.reward))
	eq(BL.active_requests().size(), 1, "...pinned like any request (board, reserve, June's finder see it)")
	check(RG.next_text(cid).begins_with("Looking for"), "People page: what you're looking for")
	# it runs out: asked again, never lost
	GameState.day = int(q.deadline) + 1
	BL.expire_requests()
	eq(RG.stage(cid), 2, "a lapsed personal request doesn't undo the friendship")
	eq(RG.ask_again_due(cid), false, "...they ask again a few days on")
	GameState.day += RG.ASK_AGAIN_DAYS
	eq(RG.ask_again_due(cid), true, "...and then they do")
	q = RG.ask_story(cid)
	check(not q.is_empty() and int(RG.rec(cid).asks) == 2, "asked a second time, a fresh deadline")
	# a walk-in never becomes anyone's friend
	eq(RG.beat_due("walkin_a"), 0, "walk-ins have no thread")
	# filling it: a friend
	var it := ItemDB.make_instance("hollis_bluebird_teapot", "estate", RandomNumberGenerator.new())
	it["condition"] = 95
	it["dirt"] = 0
	it["authentic"] = true
	GameState.add_item(it)
	eq(BL.request_match_uid(q), str(it.uid), "the teapot fits her request")
	var m0 := GameState.money
	BL.fulfil_request(cid, str(it.uid))
	RG.complete(cid)
	eq(RG.stage(cid), 3, "a friend")
	eq(GameState.money - m0, int(q.reward), "paid what she said")
	eq(int(GameState.flags.get("rg_friends", 0)), 1, "rg_friends counts them")
	eq(RG.requests(cid), 3, "and it counts as a request filled (the Mall Standing's row)")
	eq(RG.beat_due(cid), 0, "nothing more to tell")

# =============================================================================================
func perks() -> void:
	fresh(40)
	# word
	for d in 7:
		eq(RG.word_factor(GameState.day + d), 1.0, "nobody's word before they're friends")
	befriend("mabel")
	befriend("theo")
	befriend("lou")
	befriend("birdie")
	var tot := 0.0
	var hi := 1.0
	for d in 7:
		var f := RG.word_factor(GameState.day + d)
		tot += f
		hi = maxf(hi, f)
		check(f <= RG.WORD_CAP + 0.0001, "word never past +6%")
	check(hi <= 1.031, "one friend's word a day: +3%% at most (%.3f)" % hi)
	check(tot / 7.0 > 1.0 and tot / 7.0 <= 1.0301, "all four word friends: ~+%.1f%% browsers over a week" % ((tot / 7.0 - 1.0) * 100.0))
	var tue := GameState.day
	while GameState.weekday_index(tue) != 1:
		tue += 1
	check(is_equal_approx(BL.mall_factor(tue), MS.visitor_factor(tue) * MS.event_factor(tue) * 1.03), "BL.mall_factor carries Mabel's Tuesday word")
	var rem := 0
	for k in 200:
		if RG.word_remark("walkin_%d" % k, tue) != "":
			rem += 1
	check(rem > 30 and rem < 80, "about one walk-in in four says who sent them on a word day (%d/200)" % rem)
	# brings
	fresh(40)
	befriend("hank")
	eq(RG.brings_due("hank"), false, "Hank's first piece a week after he's a friend")
	GameState.day += RG.BRING_FIRST
	eq(RG.brings_due("hank"), true, "...then he brings one")
	var n_ok := 0
	var shares := []
	for k in 40:
		GameState.day += 1
		var off := RG.bring_offer("hank")
		if off.is_empty():
			continue
		n_ok += 1
		var inst: Dictionary = off.inst
		var idef: Dictionary = ItemDB.get_def(str(inst.id))
		check(bool(inst.authentic) and str(idef.get("set_id", "")) != "larkspur" and int(idef.rarity) <= 3, "brought: genuine, not Larkspur, rarity 3 at most")
		check(["tools_signs", "clocks_tech"].has(str(idef.category)), "Hank brings tools and clocks")
		shares.append(float(off.price) / maxf(1.0, float(ItemDB.street_value(inst))))
	check(n_ok >= 30, "something to bring most days (%d/40)" % n_ok)
	var mx := 0.0
	for s in shares:
		mx = maxf(mx, float(s))
	check(mx <= 0.95, "always under street value (85%%, rounded; max %.2f)" % mx)
	var off2 := RG.bring_offer("hank")
	var m0 := GameState.money
	var c0 := GameState.inventory.size()
	check(RG.buy_bring("hank", off2), "bought what he brought")
	eq(m0 - GameState.money, int(off2.price), "...paid his price")
	eq(GameState.inventory.size(), c0 + 1, "...it's in your stock")
	eq(RG.brings_due("hank"), false, "...and the next is two weeks off")
	GameState.day += RG.BRING_EVERY - 1
	eq(RG.brings_due("hank"), false, "not before fourteen days")
	GameState.day += 1
	eq(RG.brings_due("hank"), true, "fourteen days on, another")
	RG.decline_bring("hank")
	eq(RG.brings_due("hank"), false, "saying no also waits two weeks")
	GameState.money = 0
	check(not RG.buy_bring("hank", RG.bring_offer("hank")), "no money, no sale")
	# standing order
	fresh(40)
	befriend("kenji")
	GameState.day += RG.STANDING_EVERY
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var w := ItemDB.make_instance("pocket_watch", "antique", rng)
	w["condition"] = 92
	w["authentic"] = true
	w["ask_price"] = 9999
	GameState.add_item(w)
	var fake := ItemDB.make_instance("mantel_clock", "antique", rng)
	fake["condition"] = 95
	fake["authentic"] = false
	fake["repro_known"] = true
	GameState.add_item(fake)
	var lk := ItemDB.make_instance("signet_ring", "antique", rng)
	lk["condition"] = 95
	lk["authentic"] = true
	lk["keepsake"] = true
	GameState.add_item(lk)
	var pk := RG.standing_pick("kenji")
	eq(str(pk.get("uid", "")), str(w.uid), "Kenji's standing order: the watch (not the known copy, not a keepsake)")
	eq(int(pk.price), int(ItemDB.street_value(w)), "a silly tag: he pays street value, no more")
	w["ask_price"] = 10
	eq(int(RG.standing_pick("kenji").price), 10, "a low tag: your tag")
	w["ask_price"] = 0
	check(int(RG.standing_pick("kenji").price) <= int(ItemDB.street_value(w)), "an untagged piece: never over street")
	GameState.booth[0] = str(w.uid)
	eq(RG.standing_pick("kenji"), {}, "a piece on the shelf is the booth's, not the back room's")
	GameState.booth[0] = ""
	check(RG.sell_standing("kenji", RG.standing_pick("kenji")), "sold from the back room")
	eq(GameState.get_item(str(w.uid)), {}, "...gone from your stock")
	eq(RG.standing_pick("kenji"), {}, "...and nothing more this week")
	# Priya's order: furniture / art only; Dez's: his sets
	fresh(40)
	befriend("dez")
	GameState.day += RG.STANDING_EVERY
	var top := ItemDB.make_instance("tin_robot", "antique", rng)
	top["condition"] = 70
	top["authentic"] = true
	GameState.add_item(top)
	var toy := ItemDB.make_instance("pocket_watch", "antique", rng)
	toy["authentic"] = true
	toy["condition"] = 90
	GameState.add_item(toy)
	eq(str(RG.standing_pick("dez").get("uid", "")), str(top.uid), "Dez: pieces of his sets (Whirligig), not a watch")

# =============================================================================================
func pacing() -> void:
	fresh(30)
	for npc in MAIN:
		set_tier(npc, 1)
	var before := {}
	for npc in MAIN:
		before[npc] = [FR.points(npc), GameState.rel(npc), FR.tier(npc)]
	for cid in RG.ids():
		befriend(str(cid))
	for k in 30:
		GameState.day += 1
		for cid in RG.ids():
			var c := str(cid)
			if RG.brings_due(c):
				RG.decline_bring(c)
			RG.standing_pick(c)
	for npc in MAIN:
		eq([FR.points(npc), GameState.rel(npc), FR.tier(npc)], before[npc], "%s: the regulars' friendships move nothing of the main cast's" % npc)
	var src := FileAccess.get_file_as_string("res://autoload/regulars.gd")
	check(src.find("FR.add") < 0 and src.find("add_friendship") < 0 and src.find("add_rel(") < 0, "regulars.gd never adds warmth or rel")
	var vb := FileAccess.get_file_as_string("res://scenes/hub/vivian_booth.gd")
	check(vb.find("FR.add") < 0 and vb.find("add_rel") < 0 and vn_text(VB.SCRIPT).find("\nrel ") < 0, "Vivian's stall adds no warmth (Kindred pacing unchanged)")

# =============================================================================================
func vivian_gates() -> void:
	fresh(60)
	vivian_friend(3)
	chapter3("nest")
	eq(VB.gates().ok, false, "her chapter told, a close friend, but the Nest not a Destination: no stall")
	MS.data()["tier"] = 1
	check(not VB.due(), "Talked about isn't enough")
	destination(1)
	eq(VB.gates().ok, false, "Destination this morning: the Gazette's feature first")
	destination(5)
	eq(VB.gates().ok, true, "Destination, chapter 3 with 'The Nest has people', a friend: she takes it")
	check(VB.due(), "...this morning")
	# round 2 (finding 3): her chapter 3 always comes first, however close you are
	GameState.flags.erase("ch_vivian_3")
	GameState.flags.erase("vivian_c3_nest")
	set_tier("vivian", 4)
	eq(VB.gates().ok, false, "Kindred, Destination, but Celia hasn't seen the window yet: no stall")
	check((VB.gates().why as Array).has("her mother has seen the window (her story, chapter 3)"), "...and it says why")
	eq(VB.hint(), "", "no signpost before her chapter 3 (nothing to hint at yet)")
	chapter3("nest", 2)
	eq(VB.gates().ok, false, "chapter 3 two days ago: she's still thinking it over (Mother rings on Sundays)")
	chapter3("nest", VB.CH3_LAG)
	eq(VB.gates().ok, true, "...a week on, yes")
	# the "nest" path: a Friend is enough; Friendly isn't
	set_tier("vivian", 2)
	eq(VB.gates().ok, true, "'The Nest has people' and a Friend: yes")
	set_tier("vivian", 1)
	eq(VB.gates().ok, false, "Friendly isn't enough, whatever her mother says")
	# the "keep" path: you told her to keep it lit; later, as a close friend
	chapter3("keep")
	set_tier("vivian", 2)
	eq(VB.gates().ok, false, "you said keep it in her window, and she's only a Friend: not yet")
	check((VB.gates().why as Array).has("she's a close friend"), "...it waits on a close friendship")
	set_tier("vivian", 3)
	eq(VB.gates().ok, true, "...a Close friend later on: she takes it (her scene remembers your answer)")
	# the signpost (People page, in pencil): from chapter 3 until she's taken it
	set_tier("vivian", 2)
	var h := VB.hint()
	check(h.find("Saturday queue") >= 0 and h.find("close friend") >= 0, "People page signpost (keep): %s" % h)
	chapter3("nest")
	MS.data()["tier"] = 1
	h = VB.hint()
	check(h.find("booth nineteen") >= 0 and h.find("the Nest is a Destination") >= 0, "People page signpost (nest): %s" % h)
	destination(5)
	check(VB.hint().find("Any quiet morning now") >= 0, "...and when it's only a morning away: %s" % VB.hint())
	# rivals, the truce, Unit 31C, meeting her
	set_tier("vivian", 4)
	GameState.relationships["vivian"] = -1
	check(FR.is_rival("vivian") and not VB.gates().ok, "a rival never takes a stall (Kindred warmth or not)")
	eq(VB.hint(), "", "...and no signpost for a rival")
	GameState.relationships["vivian"] = 0
	GameState.flags.erase("beat_w9_vivian_truce")
	eq(VB.gates().ok, false, "no truce, no stall")
	GameState.flags["sk_stage"] = 4
	eq(VB.gates().ok, true, "the sketchbook traded is a truce too (as her chapter 1's gate)")
	GameState.flags["vivian_rival"] = 1
	eq(VB.gates().ok, false, "racing you to Unit 31C: not until it's settled")
	GameState.flags["finale_result"] = "won"
	eq(VB.gates().ok, true, "...after the finale, she can")
	GameState.flags.erase("vivian_first")
	GameState.flags.erase("met_vivian")
	eq(VB.gates().ok, false, "never met: no")
	# the season's pacing (rw16): devoted Vivian chapter 3 ~day 71, Destination day 78 (Founders' Day night):
	# the earliest stall is day 80 (Destination + 2), then 83-84 are the finale's: a devoted player can see it
	# in the last week; the average player (her chapters 1-2 by day 78) meets it in continue mode
	fresh(80)
	vivian_friend(2)
	GameState.flags["ch_vivian_3"] = 71
	GameState.flags["vivian_c3_nest"] = 1
	MS.data()["tier"] = 2
	MS.data().tier_day["2"] = 78
	check(VB.due(), "a devoted season: day 80, the stall")
	GameState.day = 79
	check(not VB.due(), "...not the morning after Founders' Day (the Gazette first)")

func vivian_guards() -> void:
	fresh(60)
	vivian_friend(3)
	chapter3("nest")
	destination(5)
	check(VB.due(), "an ordinary morning: due")
	GameState.minute = GameState.DAY_END - 60
	check(not VB.due(), "not with an hour left")
	GameState.minute = 600
	GameState.flags["game_over"] = true
	check(not VB.due(), "not after game over")
	GameState.flags.erase("game_over")
	GameState.day = MS.FOUNDERS_FIRST
	destination(5)
	check(CH.story_day() != "" and not VB.due(), "not on Founders' Day")
	GameState.day = 84
	destination(5)
	check(not VB.due(), "not on the finale's weekend")
	GameState.day = 90
	destination(5)
	GameState.flags["season_over"] = true
	check(not VB.due(), "not after the season's end before Continue")
	GameState.flags["free_play"] = true
	GameState.flags["finale_result"] = "won"
	check(VB.due(), "continue mode: she can take it after week 12")
	VB.take()
	check(not VB.due(), "once")

func vivian_take() -> void:
	fresh(60)
	vivian_friend(3)
	destination(5)
	var p0 := MS.points()
	VB.take()
	eq(int(GameState.flags.get("vivian_booth", 0)), 60, "flags.vivian_booth = the day")
	eq(MS.points() - p0, VB.PTS, "the Nest's name +10")
	VB.take()
	MS.add_standing("partner", VB.PTS, VB.KEY)
	eq(MS.points() - p0, VB.PTS, "...once")
	var rows := MS.breakdown()
	check(rows.any(func(r): return str(r[0]) == "Thorne at the Nest" and int(r[1]) == VB.PTS), "a row of its own on the card")
	check(rows.any(func(r): return str(r[0]) == "Exhibitions" and int(r[1]) == 0), "...not counted as an exhibition")
	check(not MS.has_exhibit(), "it doesn't open Destination's exhibition gate")
	# the floor: her stall on booth nineteen
	var v := MallView.new()
	check(v._viv_on(), "the mall floor draws her stall")
	eq(MallView.LAYOUT.find(MallView.VIV_SLOT), 6, "...the aisle's seventh stall: booth nineteen")
	v.free()
	# her week
	var tue := GameState.day
	while GameState.weekday_index(tue) != 1 or MS.event_on(tue) != "":
		tue += 1
	eq(FR.spot_key("vivian", tue, "am"), "booth", "Tuesdays at her booth")
	var sun := tue + 5
	eq(FR.spot_key("vivian", sun, "pm"), "booth", "Sunday afternoons too")
	var wed := tue + 1
	eq(FR.spot_key("vivian", wed, "am"), "auction", "still at Pellerin's on auction days")
	check(FR.where_lines("vivian").any(func(w): return str(w.place).find("booth nineteen") >= 0), "People page: where to find her includes booth nineteen")
	GameState.day = tue
	GameState.minute = 600
	check(FR.here("vivian", "booth"), "at the booth on a Tuesday: a chat cameo there")
	var c := FR.chat_preview("vivian", "booth")
	var pool: Array = FR.def("vivian").chat.at_booth
	var texts: Array = pool.map(func(x): return str(x) if typeof(x) != TYPE_DICTIONARY else str(x.t))
	check(str(c.kind) != "chat" or texts.has(str(c.text)), "her small talk at the booth is about the booth")
	check(FR.bio("vivian").any(func(b): return str(b).find("booth nineteen") >= 0), "About: her booth")
	# the retired line
	for ln in FR.def("vivian").chat.high:
		if typeof(ln) == TYPE_DICTIONARY and str(ln.t).begins_with("If I ever take a booth"):
			check(not FR.cond_ok(ln.get("if", null)), "'If I ever take a booth...' retires once she has")
	# without the booth: her old week
	fresh(60)
	vivian_friend(3)
	eq(FR.spot_key("vivian", tue, "am"), "shop", "no booth: Tuesdays at her shop")
	check(not FR.where_lines("vivian").any(func(w): return str(w.place).find("booth nineteen") >= 0), "...and nowhere on the page")
	var v2 := MallView.new()
	check(not v2._viv_on(), "...nor on the floor")
	v2.free()

# =============================================================================================
func walk(label := "start") -> Dictionary:
	var sc := VNParser.parse(vn_text("ending"))
	var cmds: Array = sc.cmds
	var labels: Dictionary = sc.labels
	var pc := int(labels.get(label, -1))
	var out := {"labels": [], "lines": []}
	var steps := 0
	while pc >= 0 and pc < cmds.size() and steps < 3000:
		steps += 1
		var c: Dictionary = cmds[pc]
		pc += 1
		match str(c.t):
			"label":
				out.labels.append(str(c.name))
			"jump":
				pc = int(labels.get(str(c.target), -1))
			"if":
				if VNParser.eval_cond(str(c.cond)):
					pc = int(labels.get(str(c.target), -1))
			"say":
				out.lines.append(str(c.text))
			"choice":
				pc = int(labels.get(str(c.options[0].target), -1))
			"end":
				break
	return out

func endings() -> void:
	fresh(84)
	vivian_friend(3)
	GameState.flags["ch_vivian_3"] = 70
	GameState.flags["vivian_c3_nest"] = 1
	GameState.flags["end_friend_vivian"] = 3
	var w := walk("vivian")
	check(w.labels.has("vivian_story_nest") and not w.labels.has("vivian_booth"), "no booth: her own shop's season")
	check((w.lines as Array).any(func(l): return str(l).find("asked Dorothea") >= 0), "...and the 'asked Dorothea about a stall' line")
	VB.take()
	w = walk("vivian")
	check(w.labels.has("vivian_booth") and w.labels.has("vivian_story_booth"), "with the booth: 'booth nineteen' fires")
	check(not (w.lines as Array).any(func(l): return str(l).find("asked Dorothea") >= 0), "...and 'asked Dorothea' is replaced")
	check((w.lines as Array).any(func(l): return str(l).find("booth nineteen") >= 0), "...Mother's glass in booth nineteen")
	check(CH.bio_lines("vivian").any(func(b): return str(b).find("booth nineteen") >= 0 and str(b).find("Sorrel") >= 0), "her chapter's About line follows (the Sorrel)")
	# the keep branch: the glass stays in her window; the booth has Agnes's brushes
	GameState.flags.erase("vivian_c3_nest")
	GameState.flags["vivian_c3_keep"] = 1
	w = walk("vivian")
	check(w.labels.has("vivian_booth") and not w.labels.has("vivian_story_booth"), "keep branch: the booth, and her window's Mondays")
	check(CH.bio_lines("vivian").any(func(b): return str(b).find("jam jar") >= 0), "...About: the brushes in booth nineteen, the glass in her window")
	# the regulars' lines
	fresh(84)
	w = walk("regulars")
	check(not w.labels.has("regulars_in"), "no regular friends: no regulars' paragraph")
	befriend("mabel")
	befriend("dez")
	regular("walt", 6, 2)
	RG.set_stage("walt", 2)
	w = walk("regulars")
	check(w.labels.has("rg_mabel") and w.labels.has("rg_dez") and not w.labels.has("rg_walt"), "friends get their line; a regular on the way doesn't")
	check(w.labels.has("coda"), "...then the coda")
	# the ending reaches the regulars after Vivian's lines on every friendship tier
	for t in [0, 2, 3, 4]:
		GameState.flags["end_friend_vivian"] = t
		check(walk("vivian").labels.has("regulars"), "Vivian's lines lead on to the regulars (tier %d)" % t)

# =============================================================================================
func save_load() -> void:
	fresh(50)
	befriend("lou")
	regular("hank", 5, 1)
	RG.set_stage("hank", 1)
	vivian_friend(3)
	chapter3("nest")
	destination(5)
	VB.take()
	var took := GameState.day
	GameState.save_game(7)
	GameState.new_game()
	check(GameState.load_game(7), "a step-18 save loads")
	eq(RG.stage("lou"), 3, "...Lou a friend")
	eq(RG.stage("hank"), 1, "...Hank on first-name terms")
	eq(int(GameState.flags.get("vivian_booth", 0)), took, "...Vivian's booth")
	eq(int(MS.data().extra.get("vivian_booth", 0)), VB.PTS, "...and her share of the Nest's name")
	# an old save: no rf, no flag
	var d: Dictionary = GameState._to_dict()
	for cid in d.customers:
		if typeof(d.customers[cid]) == TYPE_DICTIONARY:
			(d.customers[cid] as Dictionary).erase("rf")
	(d.flags as Dictionary).erase("vivian_booth")
	(d.flags as Dictionary).erase("rg_lou")
	(d.flags as Dictionary).erase("rg_hank")
	(d.flags as Dictionary).erase("rg_friends")
	d.standing.extra.erase("vivian_booth")
	var f := FileAccess.open(GameState.SAVE_PATH % 7, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()
	GameState.new_game()
	check(GameState.load_game(7), "an old save (no regulars' records) loads")
	eq(RG.stage("lou"), 0, "...nobody's a friend yet")
	eq(RG.beat_due("lou"), 1, "...a regular with history catches up from their first beat")
	eq(RG.word_factor(), 1.0, "...no word yet")
	check(not VB.taken() and VB.gates().ok, "...no booth, and the gates read live: she can take it")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.SAVE_PATH % 7))

# =============================================================================================
## A genuine (or not) piece in your stock, on the shelf if `shelf`.
func piece(id: String, shelf := false, cond := 92, authentic := true) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = hash(id + str(GameState.inventory.size()))
	var it := ItemDB.make_instance(id, "estate", r)
	it["condition"] = cond
	it["dirt"] = 0
	it["authentic"] = authentic
	it.erase("repro_known")
	it["ask_price"] = maxi(5, int(ItemDB.street_value(it)))
	GameState.add_item(it)
	if shelf:
		BL.ensure_booth()
		var sl := BL.best_free_slot(it)
		if sl < 0:
			for i in GameState.booth.size():
				if str(GameState.booth[i]) == "":
					sl = i
					break
		GameState.booth[sl] = str(it.uid)
	return it

func clear_stock() -> void:
	GameState.inventory.clear()
	BL.ensure_booth()
	for i in GameState.booth.size():
		GameState.booth[i] = ""

## Finding 1: until they're a friend, their story piece only reaches them as their own request.
func withheld() -> void:
	fresh(40)
	clear_stock()
	for cid in RG.ids():
		eq(RG.withheld(str(cid)), RG.story_id(str(cid)), "%s: their story piece is held back from them until they're a friend" % cid)
	eq(RG.withheld("walkin_a"), "", "nothing held back from a stranger")
	eq(RG.withheld("ambrose"), "", "...nor from someone with no thread")
	# the shelves: Mabel never picks the Bluebird teapot (a collector of the set, it's what she'd want most)
	regular("mabel", 5, 1)
	var tp := piece("hollis_bluebird_teapot", true)
	var r := RandomNumberGenerator.new()
	var hits := 0
	for k in 300:
		r.seed = k
		if BL.pick_item("mabel", r, 90) == str(tp.uid):
			hits += 1
	eq(hits, 0, "Mabel never picks her own story piece off the shelf before she's a friend")
	var other := 0
	for k in 300:
		r.seed = k
		if BL.pick_item("lou", r, 90) == str(tp.uid):
			other += 1
	check(other > 0, "...anyone else can buy it (%d/300 for Lou)" % other)
	# her ordinary requests never ask for it (she collects the set: it'd be the first thing on her list)
	GameState.inventory.clear()
	for i in GameState.booth.size():
		GameState.booth[i] = ""
	var asked := {}
	for k in 400:
		r.seed = k
		var q := BL.make_request("mabel", r)
		asked[str(q.get("id", ""))] = true
	check(not asked.has("hollis_bluebird_teapot"), "Mabel's ordinary requests never ask for the teapot (%d different asks)" % asked.size())
	for cid in ["walt", "theo", "lou", "hank", "kenji", "priya", "celeste", "dez", "birdie"]:
		regular(cid, 5, 1)
		var seen := {}
		for k in 200:
			r.seed = k
			seen[str(BL.make_request(cid, r).get("id", ""))] = true
		check(not seen.has(RG.story_id(cid)), "%s: never asked for as an ordinary request (%s)" % [cid, RG.story_id(cid)])
	# whole-set and part-set offers: Dez (a Whirligig collector) won't take the carousel in a set
	clear_stock()
	for p in ItemDB.get_set("whirligig").pieces:
		piece(str(p), true, 92)
	regular("dez", 5, 1)
	var so := BL.collector_set_offer("dez", r)
	var with_car := false
	for u in so.get("uids", []):
		if str(GameState.get_item(str(u)).get("id", "")) == "tin_carousel":
			with_car = true
	check(not with_car, "Dez's set offer leaves out the carousel (%s)" % str(so.get("set_id", "")) + (" partial" if bool(so.get("partial", false)) else ""))
	check(so.is_empty() or bool(so.get("partial", false)), "...no whole-set offer with it in")
	befriend("dez")
	so = BL.collector_set_offer("dez", r)
	check(not so.is_empty() and not bool(so.get("partial", false)), "a friend now: Dez bids for the whole Whirligig run again")
	# a save from before the rule: Mabel bought the teapot already. Beat 2 remembers it and makes a friend.
	fresh(40)
	regular("mabel", 6, 2)
	(BL.cstate("mabel").bought as Array).append({"id": "hollis_bluebird_teapot", "price": 160, "day": 20})
	RG.set_stage("mabel", 1)
	GameState.day += 6
	check(RG.had_story("mabel") and RG.beat_due("mabel") == 2, "an old save: Mabel had the teapot, and beat 2 is due")
	GameState.flags["rg_had"] = 1
	var w := walk_vn(RG.SCRIPT, "mabel_2")
	GameState.flags.erase("rg_had")
	check((w.labels as Array).has("mabel_had") and not (w.lines as Array).any(func(l): return str(l).begins_with("If you ever see")), "...her beat 2 remembers the one you sold her and doesn't ask for another")
	RG.set_stage("mabel", 2)
	RG.complete("mabel", true)
	check(RG.is_friend("mabel") and RG.open_request("mabel").is_empty(), "...and she's a friend, with no request pinned")
	w = walk_vn(RG.SCRIPT, "mabel_2")
	check(not (w.labels as Array).has("mabel_had"), "without rg_had, beat 2 asks as before")

## Finding 2 (and 7): one beat a visit; the real thing.
func handover() -> void:
	fresh(40)
	clear_stock()
	regular("kenji", 6, 2)
	RG.set_stage("kenji", 1)
	GameState.day += 6
	RG.set_stage("kenji", 2)
	var q := RG.ask_story("kenji")
	var e1 := piece("marguerite_earrings", false, 95)
	e1["dirt"] = 40
	eq(int(q.max_dirt), 100, "Kenji's story keeps its own dirt limit: he wants to see them before you clean them")
	eq(RG.story_match_uid(q), str(e1.uid), "an uncleaned pair fits his request")
	eq(RG.handover_ok("kenji", q), false, "...but not on the visit he told you the story and asked (one beat a visit)")
	check(RG.handover_ok("kenji", {"id": "x", "deadline": GameState.day + 3}), "(an ordinary request is handed over any visit)")
	GameState.day += 1
	eq(RG.handover_ok("kenji", q), true, "...the next visit, yes")
	# a copy and the real thing: the real thing first
	var fake := piece("marguerite_earrings", false, 99, false)
	eq(RG.story_match_uid(q), str(e1.uid), "the genuine pair first, though the copy's in better condition")
	GameState.remove_item(str(e1.uid))
	eq(RG.story_match_uid(q), str(fake.uid), "only the copy left: it's what you'd hand over...")
	check(RG.copy_line("kenji").find("F&V") >= 0, "...and Kenji knows it by the missing mark: \"%s\"" % RG.copy_line("kenji"))
	fake["repro_known"] = true
	eq(RG.story_match_uid(q), "", "...a known copy never fits")
	var bsrc := FileAccess.get_file_as_string("res://scenes/booth/booth.gd")
	check(bsrc.find("RG.handover_ok(cid, req)") >= 0 and bsrc.find("RG.copy_line(cid)") >= 0 and bsrc.find("RG.story_match_uid(req)") >= 0, "the booth uses all three")
	# the ask-again also counts as the visit's beat
	BL.cstate("kenji")["request"] = null
	GameState.day = int(RG.rec("kenji").ask) + RG.ASK_AGAIN_DAYS
	check(RG.ask_again_due("kenji"), "asked again after it lapsed")
	RG.rec("kenji")["last"] = GameState.day
	q = RG.ask_story("kenji")
	eq(RG.handover_ok("kenji", q), false, "...and not handed over on that same visit either")

## Finding 8 / 20: ordinary requests in between; softer after three asks; plurals; long deadlines.
func asks() -> void:
	fresh(40)
	clear_stock()
	regular("walt", 6, 2)
	RG.set_stage("walt", 1)
	GameState.day += 6
	RG.set_stage("walt", 2)
	var q := RG.ask_story("walt")
	GameState.day = int(q.deadline) + 1
	BL.expire_requests()
	var bsrc := FileAccess.get_file_as_string("res://scenes/booth/booth.gd")
	check(bsrc.find("if RG.stage(cid) == 2:\n\t\treturn") < 0, "a regular whose personal request lapsed can ask for other things in between")
	BL.cstate("walt")["request"] = {"id": "souvenir_mug", "deadline": GameState.day + 4, "reward": 20, "made_day": GameState.day}
	GameState.day += RG.ASK_AGAIN_DAYS
	# (rw22: off a festival day; day 62 is the Harvest Social, a story day when nobody's beats play)
	while str(load("res://autoload/chapters.gd").story_day()) != "":
		GameState.day += 1
	eq(RG.ask_again_due("walt"), false, "...and their own ask waits while an ordinary one is open")
	BL.cstate("walt")["request"] = null
	eq(RG.ask_again_due("walt"), true, "...then comes round again")
	RG.ask_story("walt")
	BL.cstate("walt")["request"] = null
	RG.ask_story("walt")
	eq(int(RG.rec("walt").asks), RG.ASK_SOFTEN, "asked three times")
	BL.cstate("walt")["request"] = null
	GameState.day = int(RG.rec("walt").ask) + RG.ASK_AGAIN_DAYS
	eq(RG.ask_again_due("walt"), false, "after three asks they stop pressing: not three days on...")
	check(RG.next_text("walt").find("in %d days" % (RG.ASK_LATE_DAYS - RG.ASK_AGAIN_DAYS)) >= 0, "...the People page says when (%s)" % RG.next_text("walt"))
	GameState.day = int(RG.rec("walt").ask) + RG.ASK_LATE_DAYS
	while CH.story_day() != "":
		GameState.day += 1
	eq(RG.ask_again_due("walt"), true, "...but ten (the first ordinary day after)")
	eq(RG.ask_again_line("walt"), str(RG.def("walt").ask_soft), "...in a softer line")
	# plurals and the long deadline
	eq(BL.an("Marguerite Pearl Drop Earrings"), "A pair of Marguerite Pearl Drop Earrings", "a pair of earrings")
	eq(BL.an("Hollis Bluebird Teapot"), "A Hollis Bluebird Teapot", "a teapot")
	eq(BL.an("Odette Hand Mirror"), "An Odette Hand Mirror", "an Odette mirror")
	regular("kenji", 6, 2)
	RG.set_stage("kenji", 1)
	RG.set_stage("kenji", 2)
	check(str(RG.story_request("kenji").text).begins_with("A pair of Marguerite"), "Kenji's request: %s" % str(RG.story_request("kenji").text))

## Findings 5, 6, 16: the standing order judges what you show them, within their budget, not the showcase.
func standing_r2() -> void:
	fresh(40)
	clear_stock()
	befriend("kenji")
	GameState.day += RG.STANDING_EVERY
	var fake := piece("pocket_watch", false, 95, false)
	var pk := RG.standing_pick("kenji")
	check(str(pk.get("uid", "")) == str(fake.uid) and bool(pk.get("copy", false)), "a copy you didn't know about can be his pick (he judges what you show him)")
	RG.standing_copy("kenji", pk)
	check(bool(fake.get("repro_known", false)), "...he names it: a known copy in your stock now")
	eq(RG.standing_pick("kenji"), {}, "...and the order waits a week")
	GameState.day += RG.STANDING_EVERY
	eq(RG.standing_pick("kenji"), {}, "a known copy is never his pick")
	# budget: Priya (budget $900) never takes a piece worth more
	fresh(40)
	clear_stock()
	befriend("priya")
	GameState.day += RG.STANDING_EVERY
	var big := piece("mantel_clock", false, 95)
	var cap := int(BL.cdef("priya").budget_max)
	var r := RandomNumberGenerator.new()
	var dear: Dictionary = {}
	for id in ItemDB.ids_in_category("furniture"):
		var dd: Dictionary = ItemDB.get_def(str(id))
		if float(dd.get("base_value", 0)) > cap * 1.3 and str(dd.get("set_id", "")) != "larkspur":
			dear = piece(str(id), false, 95)
			break
	check(not dear.is_empty() and int(ItemDB.street_value(dear)) > cap, "(a piece of furniture worth more than Priya's $%d)" % cap)
	var cheap := {}
	for id in ItemDB.ids_in_category("art"):
		var dd2: Dictionary = ItemDB.get_def(str(id))
		if float(dd2.get("base_value", 0)) < 200 and float(dd2.get("base_value", 0)) > float(big.get("paid", 0)) and str(dd2.get("set_id", "")) == "" and int(dd2.get("rarity", 1)) <= 3:
			cheap = piece(str(id), false, 90)
			break
	var p2 := RG.standing_pick("priya")
	check(str(p2.get("uid", "")) != str(dear.get("uid", "")) and int(p2.get("street", 0)) <= cap, "Priya's order stays within her budget (%s)" % str(p2))
	# the showcase: a piece on show today isn't for sale
	cheap["fd_show_day"] = GameState.day
	check(BL.on_show(cheap), "(the portrait's in today's showcase)")
	check(str(RG.standing_pick("priya").get("uid", "")) != str(cheap.uid), "...and not the standing order's pick")

## Finding 15: nothing on a story or town day.
func guards() -> void:
	fresh(MS.FOUNDERS_FIRST)
	regular("mabel", 6, 2)
	check(CH.story_day() != "", "(Founders' Day is a town day)")
	eq(RG.beat_due("mabel"), 0, "no beat on Founders' Day")
	befriend("hank")
	GameState.day = MS.FOUNDERS_FIRST
	RG.rec("hank")["brought"] = GameState.day - 30
	eq(RG.brings_due("hank"), false, "no brought piece on a town day")
	befriend("kenji")
	GameState.day = MS.FOUNDERS_FIRST
	RG.rec("kenji")["stood"] = GameState.day - 30
	RG.rec("kenji")["last"] = -1
	piece("pocket_watch", false, 95)
	eq(RG.standing_pick("kenji"), {}, "no standing order on a town day")
	GameState.day += 1
	while CH.story_day() != "":
		GameState.day += 1
	check(not RG.standing_pick("kenji").is_empty(), "...the next ordinary day (%d), yes" % GameState.day)

## Finding 4: booth nineteen is held for Vivian; the dealers' fifth goes out front.
func mall_aisle() -> void:
	fresh(60)
	MS.data()["tier"] = 3
	var el := str(MS.effect_lines(3))
	check(el.find("let but booth nineteen") >= 0 and el.find("out front") >= 0, "Landmark without Vivian: every stall let but nineteen, one more out front (%s)" % el)
	check(not MS.vivian_in() and str(MS.next_door().tip).find("Vivian") < 0, "...nobody in nineteen yet")
	var wl := walk("mall_landmark_aisle")
	check((wl.lines as Array).any(func(l): return str(l).find("let but one: nineteen") >= 0), "the ending at Landmark: every stall let but nineteen")
	check(FileAccess.get_file_as_string("res://scenes/hub/standing_card.gd").find("let but nineteen") >= 0, "...and the standing card's 'top of the tree' says so")
	var v := MallView.new()
	v.tier = 3
	check(not v._viv_on(), "the floor: booth nineteen still for lease at Landmark")
	v.free()
	var heritage := vn_text("rw10_standing")
	check(heritage.find("I'm keeping that one for somebody") >= 0 and heritage.find("if flag:vivian_booth -> tier3_let") >= 0, "Dot holds the window booth 'for somebody' (a signpost), or names Vivian in it")
	check(heritage.find("The Lindqvist sisters and Ezra Bloom moved in") < 0, "the Lindqvists take twenty, Ezra Bloom the front aisle")
	vivian_friend(3)
	VB.take()
	wl = walk("mall_landmark_aisle")
	check((wl.lines as Array).any(func(l): return str(l).find("nineteen too") >= 0), "the ending at Landmark with Vivian: nineteen let too")
	el = str(MS.effect_lines(3))
	check(el.find("Every stall on the river-side aisle is let") >= 0 and el.find("Vivian Thorne in booth nineteen") >= 0, "with Vivian: every stall let, and her line (%s)" % el)
	MS.data()["tier"] = 2
	el = str(MS.effect_lines(2))
	check(el.find("3 new dealers") >= 0 and el.find("Vivian Thorne in booth nineteen") >= 0, "at Destination: three dealers, and Vivian counted (%s)" % el)
	var nd := MS.next_door()
	check(str(nd.tip).find("Vivian Thorne, in booth nineteen") >= 0 and int(nd.more) == 3, "the neighbour sign counts her: %s" % str(nd))
	var vsrc := vn_text(VB.SCRIPT)
	check(vsrc.find("FOR LEASE card in it for as long as you've been here") >= 0, "her scene's 'FOR LEASE as long as you've been here' holds: no dealer ever takes nineteen")

## Findings 9-13, 19-23: continuity.
func continuity() -> void:
	var custs: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/customers.json")).customers
	var perks := FileAccess.get_file_as_string("res://data/perks.json")
	var all := ""
	for f in ["data/customers.json", "data/perks.json", "data/regulars.json", "data/story/w4_pick_a_lane.vn", "data/story/rw13_visits.vn", "data/story/rw18_regulars.vn"]:
		all += FileAccess.get_file_as_string("res://" + f)
	check(all.find("Riverside Playhouse") < 0 and str(custs.celeste.bio).find("Falls Playhouse") >= 0 and perks.find("Falls Playhouse") >= 0, "one theatre: the Falls Playhouse")
	check(all.find("Lou Fairweather") < 0 and all.find("Lou at the Playhouse") < 0 and all.find("Lou is at the Playhouse") < 0, "one Lou: Lou Martel at the diner (the Playhouse's props man is Gil)")
	check(str(custs.lou.bio).find("Rhoda") >= 0, "...who runs it for Rhoda")
	# Dez: the carousel is the run's rarest piece ("made fewer of those than anything else")
	var top := 0
	for p in ItemDB.get_set("whirligig").pieces:
		top = maxi(top, int(ItemDB.get_def(str(p)).rarity))
	eq(RG.story_id("dez"), "tin_carousel", "Dez waits for the Musical Carousel")
	eq(int(ItemDB.get_def("tin_carousel").rarity), top, "...the rarest piece of the Whirligig run")
	check(vn_text(RG.SCRIPT).find("Humming Top") < 0, "...the Humming Top (the commonest) is no longer his grail")
	# Kenji's "before you clean them"
	check(int(RG.def("kenji").story.get("max_dirt", 0)) >= 100 and str(RG.def("kenji").ask_again).find("before you clean them") >= 0, "Kenji's request takes them uncleaned, as he asks")
	# the ending and the Gazette: Vivian shares in the mall's crowds only with her booth
	var ending := vn_text("ending")
	var vhi := ending.substr(ending.find("label vivian_hi"), 300)
	check(vhi.find("best season") < 0 and vhi.find("empty pavement outside mine") >= 0, "the ending (Destination, no booth): no 'best season', the empty pavement")
	var vh := FileAccess.get_file_as_string("res://autoload/vivian_hunt.gd")
	check(vh.find("booth nineteen at the Nest) has just paid out") >= 0, "the Gazette's dealer column knows booth nineteen")
	# vignettes describe their own things, not stock you may not have (finding 14)
	var src := vn_text(RG.SCRIPT)
	for bad in ["tambour clock on the top shelf", "enamel coffee pot on your second shelf", "takes a plane off your shelf", "picks up a paperback from the shelf", "in good nick"]:
		check(src.find(bad) < 0, "the beats don't assume '%s'" % bad)
	# About's stage-1 lines tell you something the bio doesn't (finding 19)
	for cid in RG.ids():
		var a1 := str(RG.def(str(cid)).about["1"])
		var bio := str(custs[str(cid)].bio)
		for frag in ["Hums 'The Ash Grove' when she likes", "every year from 1961", "Reads the backs of paperbacks", "Catalogues his own collections at night"]:
			check(not (a1.find(frag) >= 0), "%s: About's first line isn't the bio again (%s)" % [cid, frag])
		check(a1 != bio, "%s: About's first line is new" % cid)
	# Vivian's amber and her Mondays (finding 21)
	var ppl := FileAccess.get_file_as_string("res://data/people.json")
	check(ppl.find("where she has to look up to complain") < 0, "the amber at Celia's eye level, as in the scene")
	var chs := FileAccess.get_file_as_string("res://data/chapters.json")
	check(chs.find("Celia comes in on the first Monday") < 0 and chs.find("Vivian drives her in, opens the booth specially") >= 0, "the first Monday: Vivian opens the booth for her")
	# one Priya at the booth (finding 23)
	check(FileAccess.get_file_as_string("res://data/story/rw16_chapters.vn").find("Priya") < 0, "Gus's keyboardist is Nadia")
	var rp := FileAccess.get_file_as_string("res://data/regulars.json")
	check(rp.find("Hollis bluebird") < 0, "Hollis Bluebird, capitalised")

## A label of a .vn walked with the parser's own conditions (choices take the first option).
func walk_vn(script: String, label: String) -> Dictionary:
	var sc := VNParser.parse(vn_text(script))
	var cmds: Array = sc.cmds
	var labels: Dictionary = sc.labels
	var pc := int(labels.get(label, -1))
	var out := {"labels": [label], "lines": []}
	var steps := 0
	while pc >= 0 and pc < cmds.size() and steps < 500:
		steps += 1
		var c: Dictionary = cmds[pc]
		pc += 1
		match str(c.t):
			"label":
				out.labels.append(str(c.name))
			"jump":
				pc = int(labels.get(str(c.target), -1))
			"if":
				if VNParser.eval_cond(str(c.cond)):
					pc = int(labels.get(str(c.target), -1))
			"say":
				out.lines.append(str(c.text))
			"choice":
				pc = int(labels.get(str(c.options[0].target), -1))
			"end":
				break
	return out

# =============================================================================================
func _drive(done: Array) -> void:
	for i in 1200:
		if done[0]:
			return
		if VN.active:
			if VN._choice.visible:
				VN._choice._on_pick(0)
			else:
				VN._advance()
		await wait(0.02)

func _play(script: String, label: String) -> void:
	var done := [false]
	var fn := func():
		await VN.play(script, label)
		done[0] = true
	fn.call()
	await _drive(done)
	check(done[0], "%s %s plays through" % [script, label])

func scenes() -> void:
	var speed := PatinaSettings.text_speed
	PatinaSettings.text_speed = 1.0
	fresh(60)
	for cid in ["mabel", "kenji", "dez"]:
		for b in [1, 2, 3]:
			await _play(RG.SCRIPT, "%s_%d" % [cid, b])
	GameState.flags["rg_had"] = 1
	await _play(RG.SCRIPT, "kenji_2")
	GameState.flags.erase("rg_had")
	vivian_friend(3)
	for flags in [{"vivian_c3_nest": 1, "ch_vivian_3": 50}, {"ch_vivian_3": 50, "vivian_c3_keep": 1}, {}]:
		for k in ["vivian_c3_nest", "ch_vivian_3", "vivian_c3_keep"]:
			GameState.flags.erase(k)
		for k in flags:
			GameState.flags[k] = flags[k]
		await _play(VB.SCRIPT, "start")
	VN.close()
	PatinaSettings.text_speed = speed

# =============================================================================================
## Findings 1 and 2 in an ordinary season: the econ sim's average player (real stock, real shifts: the
## regulars buy what they pick off your shelves), with the regulars' booth moments played each day for
## those who came by (BL.traffic_today().seen), in the booth's order (beat / ask again, then the request
## hand-over, a set offer, a new request), a player who hunts their requests (a fitting piece turns up two
## days after any request, genuine), and every regular's story piece put on your shelves from week one and
## kept there (the worst case for finding 1; it's also in stock the day they ask, the worst case for 2).
var ns := {}

func ns_visit(cid: String, rng: RandomNumberGenerator) -> void:
	var d := GameState.day
	var st: Dictionary = BL.cstate(cid)
	var r := RG.rec(cid)
	var b := RG.beat_due(cid)
	if b > 0:
		RG.set_stage(cid, b)
		if b == 2:
			if RG.had_story(cid):
				RG.complete(cid, true)
				ns.had += 1
			else:
				RG.ask_story(cid)
				if RG.story_match_uid(st.request) != "":
					ns.in_stock_at_ask += 1
	elif RG.ask_again_due(cid):
		r["last"] = d
		RG.ask_story(cid)
		ns.asked_again += 1
	elif RG.brings_due(cid):
		RG.decline_bring(cid)
	elif not RG.standing_pick(cid).is_empty():
		RG.decline_standing(cid)
	var req = st.get("request", null)
	if typeof(req) == TYPE_DICTIONARY and not req.is_empty():
		if not RG.handover_ok(cid, req):
			ns.held_same_visit += 1
		else:
			var personal := RG.is_story_req(req)
			var mu := RG.story_match_uid(req) if personal else BL.request_match_uid(req)
			if mu != "":
				if personal and RG.stage(cid) != 2:
					ns.bad.append("%s: a personal request handed over at stage %d" % [cid, RG.stage(cid)])
				BL.fulfil_request(cid, mu)
				if personal:
					RG.complete(cid)
					ns.friends += 1
					if int(r.get("d2", -1)) == d:
						ns.bad.append("%s: beat 2 and 3 on the same day %d" % [cid, d])
	var so := BL.collector_set_offer(cid, rng)
	var wh := RG.withheld(cid)
	for u in so.get("uids", []):
		if wh != "" and str(GameState.get_item(str(u)).get("id", "")) == wh:
			ns.bad.append("%s: a set offer with their story piece in it, day %d" % [cid, d])
	if open_req(cid).is_empty() and rng.randf() < 0.6:
		var q := BL.make_request(cid, rng)
		if not q.is_empty():
			if str(q.id) == wh:
				ns.bad.append("%s: asked for their story piece as an ordinary request, day %d" % [cid, d])
			st["request"] = q
			ns.ordinary += 1

func open_req(cid: String) -> Dictionary:
	return RG.open_request(cid)

func ns_day(d: int, S) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = d * 7919 + 13
	BL.expire_requests()
	# the player finds what's asked for, two days on (genuine, good order)
	for e in BL.active_requests():
		var q: Dictionary = e.req
		if d - int(q.get("made_day", d)) >= 2 and BL.request_match_uid(q) == "":
			var it := ItemDB.make_instance(str(q.id), "estate", rng)
			it["condition"] = maxi(int(q.get("min_condition", 70)) + 2, 92)
			it["dirt"] = 0
			it["authentic"] = true
			it.erase("repro_known")
			it["paid"] = 40
			GameState.add_item(it)
	# every story piece of a regular not yet a friend sits on your shelves (re-stocked each morning it's sold)
	BL.ensure_booth()
	for cid in RG.ids():
		var sid := RG.story_id(str(cid)) if RG.stage(str(cid)) < 3 else ""
		if sid == "":
			continue
		var shown := false
		for u in BL.booth_uids():
			if str(GameState.get_item(str(u)).get("id", "")) == sid:
				shown = true
		if shown:
			ns.shelf_days += 1
			continue
		var it2 := ItemDB.make_instance(sid, "estate", rng)
		it2["condition"] = 95
		it2["dirt"] = 0
		it2["authentic"] = true
		it2.erase("repro_known")
		it2["ask_price"] = int(ItemDB.street_value(it2))
		it2["paid"] = 50
		GameState.add_item(it2)
		var sl := BL.best_free_slot(it2)
		if sl >= 0:
			GameState.booth[sl] = str(it2.uid)
			ns.put += 1
	# the regulars who came by today (the sim's shifts and Dot's), in the booth's order
	var seen: Array = BL.traffic_today(d).get("seen", [])
	for cid in RG.ids():
		if seen.has(str(cid)) and RG.is_regular(str(cid)):
			ns.visits += 1
			ns_visit(str(cid), rng)
	# finding 1: nobody bought their own story piece before they were a friend
	for cid in RG.ids():
		var c := str(cid)
		var d3 := int(RG.rec(c).get("d3", 1 << 20)) if RG.stage(c) >= 3 else 1 << 20
		for bt in BL.cstate(c).get("bought", []):
			if typeof(bt) == TYPE_DICTIONARY and str(bt.id) == RG.story_id(c) and int(bt.day) < d3 and not ns.flagged.has(c):
				ns.flagged[c] = true
				ns.bad.append("%s bought their story piece (%s) on day %d, before they were a friend" % [c, RG.story_id(c), int(bt.day)])

func natural_season() -> void:
	ns = {"bad": [], "flagged": {}, "visits": 0, "friends": 0, "had": 0, "in_stock_at_ask": 0, "held_same_visit": 0,
		"asked_again": 0, "ordinary": 0, "shelf_days": 0, "put": 0}
	var S = Sim.new()
	S.day_hook = func(d: int): ns_day(d, S)
	var res: Dictionary = S.play("average", 84, 7)
	var stages := {}
	for cid in RG.ids():
		stages[str(cid)] = RG.stage(str(cid))
		if RG.stage(str(cid)) >= 3 and not RG.rec(str(cid)).has("had"):
			check(int(RG.rec(str(cid)).d3) > int(RG.rec(str(cid)).d2), "%s: their story's last beat (day %d) came on a later visit than their ask (day %d)" % [cid, int(RG.rec(str(cid)).d3), int(RG.rec(str(cid)).d2)])
	print("rw18 natural season (average, seed 7, 84 days, worth $%d): stages %s; regulars' visits %d, friends %d, ordinary requests %d, asked again %d; story pieces on the shelves %d regular-days; a story piece already in stock when asked %d, held to a later visit %d" % [
		int(res.worth), str(stages), ns.visits, ns.friends, ns.ordinary, ns.asked_again, ns.shelf_days, ns.in_stock_at_ask, ns.held_same_visit])
	eq(ns.bad, [], "a natural season: no story piece by another door, no personal request filled on the visit it was asked")
	check(ns.shelf_days + ns.put > 100, "(the story pieces were on the shelves all along: put out %d times, still there %d mornings)" % [ns.put, ns.shelf_days])
	check(ns.friends >= 3, "(regulars became friends in the season: %d)" % ns.friends)
	check(ns.in_stock_at_ask >= 1 and ns.held_same_visit >= 1, "(the piece was in stock when they asked, and the hand-over waited: %d / %d)" % [ns.in_stock_at_ask, ns.held_same_visit])
	eq(ns.had, 0, "(nobody had their piece already: the rule held all season)")

# =============================================================================================
## The econ sim's average season, plain and with all four word friends from day 2 (a ceiling: nobody has
## four regular friends in week one): +3% browsers a day at most, which the sim can't tell from its own
## noise (a few points a seed). The other perks are booth visits the sim doesn't play; perks() bounds them.
func econ() -> void:
	var w := {"plain": 0.0, "word": 0.0}
	for sd in SEEDS:
		for p in w:
			var S = Sim.new()
			if p == "word":
				S.day_hook = func(d: int):
					if d == 1:
						for cid in ["mabel", "theo", "lou", "birdie"]:
							# (only the friendship's record: a regular's flag would change the sim's booth picks)
							BL.cstate(cid)["rf"] = {"s": 3}
			var r: Dictionary = S.play("average", 84, sd)
			w[p] = float(w[p]) + float(r.worth)
	var lift := float(w.word) / float(w.plain) - 1.0
	print("rw18 economy: average player 84 days, plain $%.0f, every word friend from day 2 $%.0f (%+.1f%%)" % [float(w.plain) / SEEDS.size(), float(w.word) / SEEDS.size(), lift * 100.0])
	# (+3% browsers is inside the sim's dice noise, a few points either way a seed: the bound is the point)
	check(lift < 0.04, "four regulars' word from week one is no economy lever: under +4%% (%+.1f%%)" % (lift * 100.0))
	check(lift > -0.06, "...and costs nothing beyond the sim's noise (%+.1f%%)" % (lift * 100.0))
