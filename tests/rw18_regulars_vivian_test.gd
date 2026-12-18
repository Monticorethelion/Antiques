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
const RG := preload("res://autoload/regulars.gd")
const VB := preload("res://scenes/hub/vivian_booth.gd")
const FR := preload("res://autoload/friendship.gd")
const MS := preload("res://autoload/mall_standing.gd")
const CH := preload("res://autoload/chapters.gd")
const BL := preload("res://scenes/booth/booth_logic.gd")
const MallView := preload("res://scenes/hub/mall_view.gd")
const Sim := preload("res://tests/lib/econ_sim.gd")
const SEEDS := [7, 2024, 99]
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
	await scenes()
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
			check(str(RG.perk(c).get("ask", "")) != "", "%s: their standing order's ask" % c)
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
	check(Palette.cast.has("priya_nair"), "Gus's Priya speaks as priya_nair")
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
	for l in ["start", "nest", "keep", "plain", "terms", "sign"]:
		check(vp.labels.has(l), "Vivian's scene: %s" % l)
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
	GameState.add_item(fake)
	var lk := ItemDB.make_instance("signet_ring", "antique", rng)
	lk["condition"] = 95
	lk["authentic"] = true
	lk["keepsake"] = true
	GameState.add_item(lk)
	var pk := RG.standing_pick("kenji")
	eq(str(pk.get("uid", "")), str(w.uid), "Kenji's standing order: the watch (not the copy, not a keepsake)")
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
	eq(VB.gates().ok, false, "a close friend, but the Nest not a Destination: no stall")
	MS.data()["tier"] = 1
	check(not VB.due(), "Talked about isn't enough")
	destination(1)
	eq(VB.gates().ok, false, "Destination this morning: the Gazette's feature first")
	destination(5)
	eq(VB.gates().ok, true, "Destination and a close friend: she takes it")
	check(VB.due(), "...this morning")
	# friendship
	set_tier("vivian", 2)
	eq(VB.gates().ok, false, "only a Friend, no 'The Nest has people': not yet")
	GameState.flags["vivian_c3_nest"] = 1
	GameState.flags["ch_vivian_3"] = GameState.day - 10
	eq(VB.gates().ok, true, "a Friend who heard her mother's advice (and yours): yes")
	set_tier("vivian", 1)
	eq(VB.gates().ok, false, "Friendly isn't enough, whatever her mother says")
	# rivals
	set_tier("vivian", 4)
	GameState.relationships["vivian"] = -1
	check(FR.is_rival("vivian") and not VB.gates().ok, "a rival never takes a stall (Kindred warmth or not)")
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

func vivian_guards() -> void:
	fresh(60)
	vivian_friend(3)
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
	for cid in ["mabel", "kenji"]:
		for b in [1, 2, 3]:
			await _play(RG.SCRIPT, "%s_%d" % [cid, b])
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
