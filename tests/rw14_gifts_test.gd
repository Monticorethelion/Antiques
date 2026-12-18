extends "res://tools/test_base.gd"
## Rework step 14: "Set it aside" gifts (autoload/gifts.gd, scenes/hub/set_aside.gd).
## - data: every friend's gift block (hello, reaction pools, dislikes with People-page words and a line,
##   fond categories, special story pieces that exist), a gift line on every like; no spoilers (Karl,
##   Agnes, Marisol's brothers, Pearl) in lines that aren't story-gated
## - set aside and un-set: the piece leaves the shelf, is marked, is capped at MAX_ASIDE, comes back
## - nobody sells a set-aside piece: the booth (booth_uids / Fill the shelves / place), Dot (a minded day
##   with it forced onto a shelf at $1), Swapline, collector calls, Vivian's stake, requests, Founders' Day
## - never giftable: Larkspur (genuine and copies), the Lantern regalia, story pieces, keepsakes (the
##   sketchbook), Benny's barn-find signs, a piece on the bench or listed
## - reactions by tier: loved (a heard like by category; a like's maker / set / item whether heard or not),
##   liked (an unheard like's category, a fond category), neutral, kind (a dislike); special story pieces
##   and a second piece of a set; copies and junk step down; hint-known ("I knew"), a like learned by a gift
## - warmth only via FR.add (rel() never moves); one gift a week per friend counts; value matters a
##   little, taste more (a cheap loved find beats an expensive mismatch); the repeat flag halves it
## - history: the gift list, the People-page lines, why_label; the slip / visit hand-over helpers
## - save / load and old saves (no gift state: nothing set aside, nothing given)
## - pacing: rw13's season with gifts: an average player who gives now and then (one or two Kindred,
##   weeks 9-12); every friend for a devoted player giving a good gift every week (Kindred inside the
##   season, never before day 42); and what the gifts cost in stock

const FR := preload("res://autoload/friendship.gd")
const GF := preload("res://autoload/gifts.gd")
const BL := preload("res://scenes/booth/booth_logic.gd")
const DM := preload("res://scenes/booth/dot_minder.gd")
const SW := preload("res://scenes/booth/swapline_market.gd")
const VH := preload("res://autoload/vivian_hunt.gd")
const FD := preload("res://scenes/hub/founders_day.gd")
const RW12 := preload("res://tests/rw12_friendship_test.gd")
const SetAside := preload("res://scenes/hub/set_aside.gd")
const Visits := preload("res://scenes/hub/visits.gd")

var rng := RandomNumberGenerator.new()

func run() -> void:
	GameState.autosave_enabled = false
	rng.seed = 1414
	data_ok()
	set_aside_unset()
	never_giftable()
	no_sale()
	reactions()
	warmth()
	history()
	await hand_over()
	save_load()
	old_saves()
	pacing()
	GameState.autosave_enabled = true

func fresh(d := 1, hh := 9) -> void:
	GameState.new_game()
	GameState.day = d
	GameState.minute = hh * 60
	GameState.flags["p6_met_ike"] = true
	GameState.flags["p6_antique"] = {"met": true}
	GameState.flags["p5_met_gus"] = true
	GameState.flags["p5_met_marisol_estate"] = true
	GameState.flags["vivian_first"] = "polite"

## A fresh instance of id in your stock (authentic, decent condition).
func piece(id: String, cond := 85) -> Dictionary:
	var inst: Dictionary = ItemDB.make_instance(id, "thrift", rng)
	inst["authentic"] = true
	inst["condition"] = cond
	inst["dirt"] = 10
	inst["paid"] = 5
	inst.erase("repro_known")
	GameState.add_item(inst)
	return GameState.get_item(str(inst.uid))

func hear(npc: String, like_id: String) -> void:
	var e := FR.entry(npc)
	var h: Array = e.get("heard", [])
	if not h.has(like_id):
		h.append(like_id)
	e["heard"] = h

# =============================================================================================
func data_ok() -> void:
	var spoil := ["Karl", "Agnes", "Rubén", "Danny", "brothers", "Pearl Ashby", "Larkspur set"]
	for npc in FR.friends():
		var d := FR.def(str(npc))
		var g: Dictionary = d.get("gift", {})
		check(not g.is_empty(), "%s: a gift block" % npc)
		check(str(g.get("hello", "")) != "", "%s: a hello for the gift slip" % npc)
		for k in ["liked", "neutral", "kind"]:
			check((g.get(k, []) as Array).size() >= 2, "%s: %s lines" % [npc, k])
		for k in ["again", "week", "set"]:
			check(str(g.get(k, "")) != "", "%s: a '%s' line" % [npc, k])
		check((g.get("dislikes", []) as Array).size() >= 1, "%s: something they'd rather not have" % npc)
		for dl in g.get("dislikes", []):
			check(str(dl.get("id", "")) != "" and str(dl.get("text", "")) != "" and str(dl.get("line", "")) != "", "%s: a dislike with words" % npc)
			for c in dl.get("cats", []):
				check(ItemDB.CATEGORIES.has(str(c)), "%s: dislike category %s is real" % [npc, c])
		for c in g.get("fond", []):
			check(ItemDB.CATEGORIES.has(str(c)), "%s: fond category %s is real" % [npc, c])
		for sp in g.get("special", []):
			for id in sp.get("items", []):
				check(not ItemDB.get_def(str(id)).is_empty(), "%s: special piece %s exists" % [npc, id])
				check(GF.block_reason({"id": str(id), "uid": "x"}) == "", "%s: special piece %s can be given" % [npc, id])
			check(str(sp.get("line", "")) != "", "%s: a special line" % npc)
		for h in d.get("likes", []):
			check(str(h.get("gift", "")) != "", "%s: like %s has its gift line" % [npc, h.id])
			for id in h.get("items", []):
				check(not ItemDB.get_def(str(id)).is_empty(), "%s: like item %s exists" % [npc, id])
		check(SetAside.PRONOUN.has(str(npc)), "%s: a pronoun for the notes" % npc)
		# no story spoilers in lines that aren't gated
		var texts: Array = [str(g.get("hello", "")), str(g.get("again", "")), str(g.get("week", "")), str(g.get("set", "")), str(g.get("copy", ""))]
		for k in ["liked", "neutral", "kind"]:
			texts.append_array(g.get(k, []))
		for dl in g.get("dislikes", []):
			texts.append(str(dl.line))
			texts.append(str(dl.text))
		for h in d.get("likes", []):
			if h.get("flag", null) == null:
				texts.append(str(h.gift))
		for sp in g.get("special", []):
			if sp.get("flag", null) == null:
				texts.append(str(sp.line))
		for t in texts:
			for w in spoil:
				check(str(t).find(w) < 0, "%s: no spoiler '%s' in \"%s\"" % [npc, w, t])

# =============================================================================================
func set_aside_unset() -> void:
	fresh(3)
	BL.ensure_booth()
	var a := piece("cameo_pendant")
	GameState.booth[0] = str(a.uid)
	eq(GF.set_aside(str(a.uid), "june"), "", "set aside a cameo for June")
	check(GF.is_aside(a) and GF.aside_npc(a) == "june" and int(a.aside_day) == 3, "the piece is marked for June, today")
	check(BL.slot_of(str(a.uid)) < 0, "setting aside takes it off the shelf")
	check(GameState.is_set_aside(a) and GameState.not_for_sale(a), "GameState: set aside = not for sale")
	eq(GF.count(), 1, "one set aside")
	check(GF.can_set_aside(a, "june") != "", "can't set it aside for June twice")
	# move it to someone else (allowed, doesn't count twice)
	eq(GF.set_aside(str(a.uid), "dot"), "", "change your mind: for Dot instead")
	eq(GF.count(), 1, "...still one set aside")
	var b := piece("tin_robot")
	var c := piece("ridgeway_jack_plane")
	var d := piece("enamel_coffee_pot")
	eq(GF.set_aside(str(b.uid), "benny"), "", "second")
	eq(GF.set_aside(str(c.uid), "ike"), "", "third")
	check(GF.set_aside(str(d.uid), "ike") != "", "the fourth is refused (cap %d)" % GF.MAX_ASIDE)
	eq(GF.count(), GF.MAX_ASIDE, "capped")
	check(GF.unset(str(c.uid)), "un-set the plane")
	check(not GF.is_aside(c) and not c.has("aside_day"), "...it's back in stock, unmarked")
	eq(GF.set_aside(str(d.uid), "ike"), "", "now there's room for the coffee pot")
	eq(GF.asides("ike").size(), 1, "asides(npc)")
	check(not GF.unset(str(c.uid)), "un-setting a piece that isn't set aside does nothing")
	# friends you can't give to
	GameState.flags.erase("p5_met_gus")
	check(GF.can_set_aside(c, "gus").find("not met") >= 0, "not for someone you haven't met")
	GameState.relationships["vivian"] = -2
	check(GF.can_set_aside(c, "vivian").find("not taking gifts") >= 0, "not for Vivian while she's a rival")

# =============================================================================================
func never_giftable() -> void:
	fresh(5)
	for id in ["larkspur_teapot", "larkspur_creamer", "larkspur_sugar_bowl", "larkspur_cake_stand", "larkspur_vase"]:
		var inst: Dictionary = ItemDB.make_instance(id, "estate", rng)
		inst["authentic"] = false   # even a later copy: it's evidence for "prove a fake"
		GameState.add_item(inst)
		check(GF.block_reason(GameState.get_item(str(inst.uid))).find("Larkspur") >= 0, "%s (a copy) is never a gift" % id)
		check(GF.set_aside(str(inst.uid), "vivian") != "" and GF.set_aside(str(inst.uid), "dot") != "", "%s can't be set aside" % id)
	var real := GameState.story_give("larkspur_sugar_bowl", "estate", 0, "rosalind_hatbox")
	if not real.is_empty():
		check(GF.block_reason(real) != "" and GF.give("dot", str(real.uid)).is_empty(), "the genuine sugar bowl can't be given, even by force")
		check(not GameState.get_item(str(real.uid)).is_empty(), "...and stays yours")
	for id in ["lantern_gavel", "lantern_ring", "lantern_minutes"]:
		var li := piece(id)
		check(GF.block_reason(li).find("Lantern") >= 0, "%s (the Lantern regalia) is never a gift" % id)
	var st := piece("pocket_watch")
	st["story"] = true
	check(GF.block_reason(st) != "", "a story piece isn't a gift")
	var sk := piece("agnes_sketchbook")
	sk["keepsake"] = true
	check(GF.block_reason(sk).find("keepsake") >= 0, "the sketchbook (a keepsake, Vivian's trade) isn't a gift")
	var hu := piece("dairy_enamel_sign")
	hu["hustle"] = "joined"
	check(GF.block_reason(hu) != "", "Benny's barn-find signs aren't a gift")
	var bench := piece("mantel_clock")
	GameState.workshop_jobs.append({"uid": str(bench.uid), "kind": "clean", "done_at_abs_minute": GameState.abs_minute() + 600})
	check(GF.block_reason(bench).find("bench") >= 0, "a piece on the workshop bench waits for the job")
	GameState.workshop_jobs.clear()
	var lst := piece("typewriter")
	SW.list_item(lst, 80)
	check(GF.block_reason(lst).find("Swapline") >= 0, "a Swapline listing comes down first")
	# the quest-holding paths never pick a gift's piece back up either: LK's registry untouched by gifts
	var ok := piece("hollis_bluebird_saucer")
	eq(GF.block_reason(ok), "", "an ordinary piece can be a gift")

# =============================================================================================
func no_sale() -> void:
	# --- Dot: a whole minded day with the gift forced onto a shelf at a $1 tag ----------------------
	GameState.load_preset("midgame")
	GameState.foot_traffic = {}
	GameState.dot_minding = {}
	GameState.tending_booth = false
	GameState.minute = GameState.DAY_START
	BL.ensure_booth()
	for it in GameState.inventory:
		if BL.slot_of(str(it.uid)) >= 0 or BL.is_listed(str(it.uid)) or BL.on_bench(str(it.uid)):
			continue
		var s := BL.best_free_slot(it)
		if s >= 0:
			GameState.booth[s] = str(it.uid)
	var gifts: Array = []
	for u in BL.booth_uids().slice(0, 3):
		var it := GameState.get_item(u)
		it["ask_price"] = 1
		GameState.flags["p6_antique"] = {"met": true}
		check(GF.set_aside(u, "dot") == "" or GF.set_aside(u, "benny") == "", "set aside a shelf piece")
		gifts.append(u)
	check(gifts.size() == 3, "test set-up: three pieces set aside")
	for i in gifts.size():
		# an old save, or a slot that still names it: force it back onto a shelf
		GameState.booth[i] = str(gifts[i])
	for u in gifts:
		check(not BL.booth_uids().has(u), "the booth never counts a set-aside piece as on sale")
	for u in BL.booth_uids():
		var it := GameState.get_item(u)
		if int(it.get("ask_price", 0)) <= 0:
			it["ask_price"] = BL.default_ask(it)
	DM.set_on(true)
	var sold_before := int(GameState.stats.get("sold_count", 0))
	for d in 3:
		GameState.day = 18 + d
		GameState.minute = GameState.DAY_START
		GameState.foot_traffic = {}
		DM.state()["upto"] = GameState.DAY_START
		DM.state()["day"] = GameState.day
		GameState.advance_time(GameState.DAY_END - GameState.DAY_START)
	DM.set_on(false)
	print("rw14 no_sale: Dot sold %d pieces over three days" % (int(GameState.stats.get("sold_count", 0)) - sold_before))
	for u in gifts:
		check(not GameState.get_item(str(u)).is_empty(), "Dot never sells a piece set aside (even tagged $1 on a shelf)")
	# --- the booth's own paths ---------------------------------------------------------------------
	var g0 := GameState.get_item(str(gifts[0]))
	eq(SW.can_list(g0).find("Set aside") >= 0, true, "Swapline won't list it")
	check(not VH.stake_candidates().has(g0), "Vivian's wager can't take it as a stake")
	check(not FD._showable(g0), "it doesn't go in the Founders' Day case (that sells)")
	# a regular's request for exactly that piece doesn't reserve or hand it over
	var req := {"id": str(g0.id), "min_condition": 0, "max_dirt": 100, "deadline": GameState.day + 3, "reward": 50, "rel": 2, "text": "x", "category": ""}
	check(BL.request_match_uid(req) != str(g0.uid), "a request never claims a set-aside piece")
	check(not BL.reserved_for_requests().has(str(g0.uid)), "...nor reserves it")
	# a collector's call never picks it (GameState._buyer_pick)
	var cats: Array = []
	for c in ItemDB.CATEGORIES:
		cats.append(c)
	for u in gifts:
		var gi := GameState.get_item(str(u))
		gi["authentic"] = true
	var bp: Dictionary = GameState._buyer_pick(cats)
	check(bp.is_empty() or not gifts.has(str(bp.get("uid", ""))), "a collector's call never picks a set-aside piece")
	# load: a set-aside piece found on a shelf comes off it
	GameState.save_game(7)
	check(GameState.load_game(7), "loads")
	for u in gifts:
		check(BL.slot_of(str(u)) < 0, "a loaded game takes a set-aside piece off the shelf")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.SAVE_PATH % 7))

# =============================================================================================
func reactions() -> void:
	fresh(10)
	# June: brooches (tier 0) by category once heard; Hollis & Wren by maker even unheard
	var br := piece("marguerite_brooch")
	var r := GF.react("june", br)
	eq(str(r.r), "liked", "an unheard like's category: liked")
	check(str(r.learn) == "june_brooches", "...and the gift would teach you that like")
	hear("june", "june_brooches")
	r = GF.react("june", br)
	eq(str(r.r), "loved", "a heard like's category: loved")
	check(bool(r.knew), "...and you knew (\"I knew she'd like it\")")
	check(str(r.line).find("brooch") >= 0, "...with the like's own words (%s)" % r.line)
	var tc := piece("hollis_bluebird_creamer")
	r = GF.react("june", tc)
	eq(str(r.r), "loved", "a like's maker (Hollis & Wren) is loved even unheard")
	check(not bool(r.knew), "...but you didn't know")
	# Dot: a mug is a dislike; toys too
	r = GF.react("dot", piece("souvenir_mug"))
	eq(str(r.r), "kind", "Dot and a mug: kind of you")
	check(str(r.line).find("mug") >= 0, "...with the mug line")
	eq(str(GF.react("dot", piece("tin_rocket")).r), "kind", "Dot and a toy: kind of you")
	# fond: June and art
	eq(str(GF.react("june", piece("duck_decoy")).r), "liked", "a fond category: liked")
	# neutral: Ike and a book of paperbacks... (books_paper is Ike's cookbooks like: liked); clothing is neutral for Ike
	eq(str(GF.react("ike", piece("felt_fedora")).r), "neutral", "nothing either way: neutral")
	# special story piece: Ike's enamel coffee pot from Friendly (tier 1)
	var cp := piece("enamel_coffee_pot")
	r = GF.react("ike", cp)
	eq(str(r.r), "loved", "Ike's enamel coffee pot (a named like item): loved at any tier")
	check(not bool(r.special), "...but not the special story piece before Friendly")
	FR.add("ike", 60, "test")
	r = GF.react("ike", cp)
	check(bool(r.special) and str(r.special_why) == "story", "from Friendly it's the special piece (%s)" % str(r))
	# a second piece of a set you gave them before: special (set)
	var m1 := piece("meadowlark_flour")
	var g1 := GF.give("ike", str(m1.uid))
	check(not g1.is_empty() and str(g1.r) == "loved", "Ike loves a Meadowlark canister (his enamel like's maker)")
	var m2 := piece("meadowlark_tea")
	r = GF.react("ike", m2)
	check(bool(r.special) and str(r.special_why) == "set", "a second Meadowlark canister goes with the first: special")
	check(str(r.line) == str(GF.gift_def("ike").set), "...with the set line")
	# a copy steps down (Dot, June, Vivian always see it; anyone if you knew)
	var fk := piece("cameo_pendant")
	fk["authentic"] = false
	eq(str(GF.react("june", fk).r), "liked", "June spots a copy: a loved brooch steps down to liked")
	check(bool(GF.react("june", fk).copy), "...and says so")
	eq(str(GF.react("benny", fk).r), str(GF.react("benny", piece("cameo_pendant")).r), "Benny doesn't spot an unflagged copy")
	# junk: a sub-$10 common piece is no present
	var pp := piece("paint_by_number")
	hear("june", "june_brooches")
	r = GF.react("june", pp)
	check(str(r.r) == "neutral" and bool(r.junk), "paint-by-number ducks are fond-category junk for June: neutral, not liked")
	# a postcard is cheap but the very thing for Marisol (Riverbend by maker): loved
	eq(str(GF.react("marisol", piece("postcard_falls")).r), "loved", "a $10 Riverbend postcard is loved by Marisol (a named match isn't junk)")
	# flag gate: Marisol's abuela like waits for ch1_end
	GameState.flags.erase("beat_ch1_end")
	var cd := piece("uranium_candy_dish")
	var before := str(GF.react("marisol", cd).like)
	check(before != "marisol_abuela", "Marisol's abuela like doesn't match before ch1_end")
	# forecast: only what you know
	var f := GF.forecast("dot", piece("box_camera"))
	check(not bool(f.sure), "the picker doesn't give away a like you haven't heard (%s)" % f.text)
	hear("dot", "dot_loupes")
	f = GF.forecast("dot", piece("box_camera"))
	check(bool(f.sure) and str(f.text).begins_with("you know"), "...but says so once you've heard it: %s" % f.text)

# =============================================================================================
func warmth() -> void:
	fresh(15)
	hear("june", "june_brooches")
	var rel0: Dictionary = GameState.relationships.duplicate()
	var w0 := FR.warmth("june")
	var br := piece("marguerite_brooch")
	GF.set_aside(str(br.uid), "june")
	var g := GF.give("june")
	check(not g.is_empty(), "June gets the brooch")
	check(GameState.get_item(str(br.uid)).is_empty(), "the brooch leaves your stock")
	eq(GameState.relationships, rel0, "a gift never moves rel() (perks and story stay put)")
	eq(FR.warmth("june") - w0, int(g.pts), "the warmth goes in through FR.add (%d)" % int(g.pts))
	check(int(g.pts) == GF.PTS.loved + 1, "a loved $150+ brooch: loved + a little for value (%d)" % int(g.pts))
	# the week: a second gift to June counts for nothing, a gift to someone else still counts
	var b2 := piece("cameo_pendant")
	check(GF.week_used("june"), "June's gift for the week is given")
	check(GF.note_for("june", b2).find("this week's gift is given") >= 0, "the picker says so before you give")
	var g2 := GF.give("june", str(b2.uid))
	eq(int(g2.pts), 0, "a second gift in the same week: just kind")
	var g3 := GF.give("dot", str(piece("pocket_watch").uid))
	check(int(g3.pts) > 0, "a gift for Dot the same week still counts")
	# next week June's counts again
	GameState.day += 7
	check(not GF.week_used("june"), "a new week, a new gift")
	# value vs taste: a cheap loved find beats an expensive mismatch
	fresh(20)
	hear("ike", "ike_tools")
	var cheap := piece("ridgeway_hand_drill", 60)
	var dear := piece("marguerite_necklace", 95)
	var rc := GF.react("ike", cheap)
	var rd := GF.react("ike", dear)
	print("rw14 value vs taste: Ike, $%d hand drill (%s) %d pts vs $%d necklace (%s) %d pts" % [int(rc.value), rc.r, GF.gift_points("ike", rc),
		int(rd.value), rd.r, GF.gift_points("ike", rd)])
	check(int(rc.value) < int(rd.value) / 4, "test set-up: the drill is far cheaper ($%d vs $%d)" % [int(rc.value), int(rd.value)])
	check(GF.gift_points("ike", rc) >= GF.gift_points("ike", rd) * 4, "the cheap loved drill counts far more than the dear mismatch")
	# value matters a little: the same reaction, a better piece, a point or two more
	var lo := GF.gift_points("ike", {"r": "liked", "value": 20})
	var hi := GF.gift_points("ike", {"r": "liked", "value": 400})
	check(hi > lo and hi - lo <= 2, "a dearer piece adds a little (%d vs %d)" % [hi, lo])
	eq(GF.gift_points("ike", {"r": "kind", "value": 2000}), GF.PTS.kind, "a mismatch earns nothing for its price")
	# the repeat flag: the same thing twice is flagged before, and counts half
	var r1 := piece("ridgeway_jack_plane")
	GF.give("ike", str(r1.uid))
	GameState.day += 7
	var r2 := piece("ridgeway_jack_plane")
	var rr := GF.react("ike", r2)
	check(bool(rr.repeat), "giving Ike another jack plane is flagged")
	check(GF.note_for("ike", r2).find("you gave Ike one of these already") >= 0, "...in the picker's words")
	check(GF.gift_points("ike", rr) < GF.gift_points("ike", GF.react("ike", piece("ridgeway_spirit_level"))), "...and counts less than a new piece")
	check(str(rr.line) == str(GF.gift_def("ike").again), "...and he says so")
	# a rival gets nothing (and can't be given to)
	GameState.relationships["vivian"] = -2
	check(GF.give("vivian", str(piece("cameo_pendant").uid)).is_empty(), "no gifts for a rival")

# =============================================================================================
func history() -> void:
	fresh(22)
	hear("june", "june_brooches")
	GF.give("june", str(piece("marguerite_brooch").uid))
	var gl: Array = GF.gifts("june")
	eq(gl.size(), 1, "the gift is remembered")
	var ln := GF.gift_line(gl[0])
	check(ln.begins_with("Gave: Marguerite Daisy Brooch · loved it") and ln.find("I knew") >= 0, "the People page line: %s" % ln)
	var h: Array = FR.history("june")
	check(FR.why_label(h[-1]).begins_with("gave the Marguerite Daisy Brooch"), "Lately: %s" % FR.why_label(h[-1]))
	# a dislike met is written in
	GF.give("dot", str(piece("souvenir_mug").uid))
	check(GF.known_dislikes("dot").size() == 1, "Dot's mug view is written in People")
	# a like learned by a gift
	var r := GF.give("benny", str(piece("tin_mouse").uid))
	check(str(r.learned) != "" and FR.is_known("benny", {"id": "benny_toys"}), "Benny's toys like is learned by giving him one")
	# stats
	check(int(GameState.stats.get("gifts_given", 0)) == 3 and int(GameState.stats.get("gifts_value", 0)) > 0, "stats count gifts and their value")
	# hand-over helpers: in person, not over the phone, once a day
	var t := piece("tin_robot")
	GF.set_aside(str(t.uid), "benny")
	GameState.day = 23   # Tuesday
	GameState.minute = 15 * 60
	check(FR.here("benny", "booth"), "Benny at the Nest on Tuesday afternoon")
	check(GF.can_give("benny", "booth"), "a piece waiting for Benny: you can give it at the Nest")
	GameState.minute = 9 * 60
	check(not GF.can_give("benny", "venue_online"), "...but not over the phone")
	GameState.minute = 15 * 60
	check(GF.giftable_at("booth").has("benny"), "giftable_at")
	GF.give("benny")
	check(not GF.can_give("benny", "booth"), "once a day")

## The slip and visit hand-overs: present() gives and plays the reaction (VN), toast and result.
func hand_over() -> void:
	fresh(26)   # a Friday
	hear("dot", "dot_loupes")
	var lp := piece("pocket_knife")
	GF.set_aside(str(lp.uid), "dot")
	var done := [false]
	var res := [{}]
	var run_it := func():
		res[0] = await SetAside.present("dot")
		done[0] = true
	run_it.call()
	await _drive_vn(done)
	check(done[0], "present() plays through")
	var g: Dictionary = res[0]
	check(not g.is_empty() and str(g.r) == "loved" and bool(g.knew), "Dot loved the knife, and you knew (%s)" % str(g.get("r", "")))
	check(GameState.get_item(str(lp.uid)).is_empty(), "the knife is Dot's now")
	check((await SetAside.present("dot")).is_empty(), "nothing left to give")
	# a day visit hands the piece over at its end
	fresh(1, 14)   # Monday afternoon: Ike sorting out back (time to sit)
	var en := piece("enamel_coffee_pot")
	GF.set_aside(str(en.uid), "ike")
	var w0 := FR.warmth("ike")
	var done2 := [false]
	var res2 := [{}]
	var run2 := func():
		res2[0] = await Visits.play_day("ike", "venue_thrift")
		done2[0] = true
	run2.call()
	await _drive_vn(done2)
	check(done2[0], "the visit played through")
	var vg: Dictionary = res2[0].get("gift", {})
	check(not vg.is_empty() and str(vg.r) == "loved", "the coffee pot went to Ike at the end of the visit (%s)" % str(vg.get("r", "")))
	check(GameState.get_item(str(en.uid)).is_empty(), "...and left your stock")
	check(FR.warmth("ike") - w0 >= int(vg.get("pts", 0)) + 1, "visit warmth and gift warmth both count")
	await wait(0.3)

## Taps through a VN (first choice at every choice) until `done[0]`.
func _drive_vn(done: Array, max_steps := 300) -> void:
	for i in max_steps:
		if done[0]:
			return
		if VN.active:
			if VN._choice.visible:
				VN._choice._on_pick(0)
			else:
				VN._advance()
		await wait(0.05)

# =============================================================================================
func save_load() -> void:
	fresh(30)
	hear("june", "june_brooches")
	var a := piece("cameo_pendant")
	GF.set_aside(str(a.uid), "june")
	GF.give("gus", str(piece("crestline_oil_sign").uid))
	var gl := GF.gifts("gus").duplicate(true)
	GameState.save_game(7)
	GameState.new_game()
	check(GameState.load_game(7), "loads")
	check(GF.aside_npc(GameState.get_item(str(a.uid))) == "june", "a set-aside piece survives save/load")
	eq(GF.gifts("gus"), gl, "the gift list survives save/load")
	check(GF.week_used("gus"), "...and the week's count")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.SAVE_PATH % 7))

func old_saves() -> void:
	fresh(30)
	GameState.save_game(7)
	var f := FileAccess.open(GameState.SAVE_PATH % 7, FileAccess.READ)
	var raw: Dictionary = JSON.parse_string(f.get_as_text())
	f.close()
	# a step 13 save: friendship entries without gifts / gift_day, stock without aside
	for k in raw.get("friendship", {}):
		if typeof(raw.friendship[k]) == TYPE_DICTIONARY:
			raw.friendship[k].erase("gifts")
			raw.friendship[k].erase("gift_day")
			raw.friendship[k].erase("dislikes_known")
	var w := FileAccess.open(GameState.SAVE_PATH % 7, FileAccess.WRITE)
	w.store_string(JSON.stringify(raw))
	w.close()
	check(GameState.load_game(7), "an old save loads")
	eq(GF.count(), 0, "nothing set aside")
	for npc in FR.friends():
		eq(GF.gifts(str(npc)).size(), 0, "%s: nothing given" % npc)
		check(not GF.week_used(str(npc)), "%s: this week's gift still to give" % npc)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.SAVE_PATH % 7))

# =============================================================================================
# Pacing: rw13's season with gifts
# =============================================================================================
## A piece for npc: "loved" = what you'd pick knowing them (a heard like, else a like's maker / item /
## set; for a devoted player the story piece once they're close enough), "liked" = a fond category, "any"
## = a random piece. Avoids repeats where it can. Returns an item id.
func _gift_id(npc: String, kind: String, r: RandomNumberGenerator) -> String:
	var ids: Array = ItemDB.all_ids().filter(func(id): return GF.block_reason({"id": id, "uid": "-"}) == "" and int(ItemDB.get_def(id).get("base_value", 0)) >= 15 and int(ItemDB.get_def(id).get("rarity", 1)) <= 3)
	var pool: Array = []
	if kind == "special":
		for sp in GF.gift_def(npc).get("special", []):
			if FR.tier(npc) >= int(sp.get("tier", 0)):
				for id in sp.get("items", []):
					if not GF.gave_before(npc, str(id)):
						pool.append(str(id))
		if pool.is_empty():
			kind = "loved"
	if kind == "loved":
		for id in ids:
			var re := GF.react(npc, {"id": id, "uid": "-", "authentic": true, "condition": 80, "dirt": 10})
			if str(re.r) == "loved" and (bool(re.knew) or str(re.like) != "") and not GF.gave_before(npc, id):
				pool.append(id)
	elif kind == "liked":
		for id in ids:
			if (GF.gift_def(npc).get("fond", []) as Array).has(str(ItemDB.get_def(id).category)) and not GF.gave_before(npc, id):
				pool.append(id)
	if pool.is_empty():
		pool = ids
	return str(pool[r.randi() % pool.size()])

func _give_sim(npc: String, kind: String, r: RandomNumberGenerator, log: Dictionary) -> void:
	var id := _gift_id(npc, kind, r)
	var inst: Dictionary = ItemDB.make_instance(id, "thrift", r)
	inst["authentic"] = true
	inst["condition"] = 80
	inst["dirt"] = 10
	GameState.add_item(inst)
	var g := GF.give(npc, str(inst.uid))
	if g.is_empty():
		return
	log.n = int(log.n) + 1
	log.pts = int(log.pts) + int(g.pts)
	log.value = int(log.value) + int(g.value)
	var rc: Dictionary = log.r
	rc[str(g.r)] = int(rc.get(str(g.r), 0)) + 1

## rw13's season (story, shopping, two chats in three, day visits two days in five, evenings two nights in
## five) with gifts. "average": a gift about one day in nine to someone you saw that day (the warmest
## likeliest), from what you know of them: half a piece they'd love, a third something they're fond of,
## the rest anything. "devoted:<npc>": goes where they are, every visit and evening with them, and a good
## gift every week (the story piece once close enough, else a piece they'd love).
func season(routine: String) -> Dictionary:
	GameState.new_game()
	var r := RandomNumberGenerator.new()
	r.seed = 1313
	var gr := RandomNumberGenerator.new()
	gr.seed = 1414
	var fav := routine.get_slice(":", 1) if routine.begins_with("devoted") else ""
	var reached := {}
	for npc in FR.friends():
		reached[npc] = [-1, -1, -1, -1, -1]
	var story: Dictionary = {}
	var st: Array = RW12.AVG_STORY.duplicate()
	if fav == "vivian":
		st.append([33, "vivian", 3, "rw9_sketchbook_dot"])
	for s in st:
		if not story.has(int(s[0])):
			story[int(s[0])] = []
		story[int(s[0])].append(s)
	GameState.flags["vivian_first"] = "polite"
	var glog := {"n": 0, "pts": 0, "value": 0, "r": {}}
	var nv := 0
	var ne := 0
	for d in range(1, 85):
		GameState.day = d
		GameState.minute = GameState.DAY_START
		var wd := GameState.weekday_index()
		for s in story.get(d, []):
			FR.add_rel(str(s[1]), int(s[2]), "story:" + str(s[3]))
			GameState.set_flag("beat_" + str(s[3]), true)
		if d == 7:
			GameState.set_flag("beat_w1_first_sunday", true)
		var plan: Array = [["booth", 14], ["venue_online", 10]]
		if r.randf() < 0.72:
			plan.append(["venue_thrift", 9])
		if wd == 0 or (wd == 3 and r.randf() < 0.5):
			plan.append(["venue_antique", 11])
		var wk := int((d - 1) / 7)
		if GameState.venue_open("estate") and wd == 4 and wk % 2 == 0:
			plan.append(["venue_estate", 10])
		if GameState.venue_open("auction") and wd == 5 and wk % 2 == 1:
			plan.append(["venue_auction", 10])
		if fav != "":
			for b in ["am", "pm"]:
				var fs := FR.spot(fav, FR.spot_key(fav, d, b))
				var fv := str(fs.get("venue", ""))
				if fv != "" and not plan.any(func(x): return str(x[0]) == fv):
					plan.append([fv, 9 if b == "am" else 15])
		var seen_today: Array = []
		for p in plan:
			var v := str(p[0])
			GameState.minute = int(p[1]) * 60
			match v:
				"venue_thrift":
					GameState.flags["p6_met_ike"] = true
					FR.add_small("ike", "thrift", "shopped at Second Chances")
				"venue_antique":
					GameState.flags["p6_antique"] = {"met": true}
					if r.randf() < 0.5:
						FR.add_rel("june", 1, "a good buy at Albright's", "shop")
				"venue_estate":
					GameState.flags["p5_met_marisol_estate"] = true
					if r.randf() < 0.5:
						FR.add_rel("marisol", 1, "knocked at the side door", "shop")
				"venue_auction":
					if not GameState.flags.has("p5_met_gus") and r.randf() < 0.5:
						FR.add_rel("gus", 1, "asked Gus for tips")
					GameState.flags["p5_met_gus"] = true
			for npc in FR.friends_at(v):
				if r.randf() < 0.66 or str(npc) == fav:
					FR.chat(str(npc), v)
					if v != "venue_online" and not seen_today.has(str(npc)):
						seen_today.append(str(npc))
		var cands: Array = []
		for npc in FR.friends():
			var n := str(npc)
			if not FR.met(n) or FR.tier(n) < 0:
				continue
			for b in ["am", "pm"]:
				var s := FR.spot(n, FR.spot_key(n, d, b))
				if bool(s.get("visit", false)):
					cands.append([n, b, str(s.venue)])
					break
		var want_day := r.randf() < 0.4 if fav == "" else true
		if want_day and not cands.is_empty():
			var pick: Array = _weighted(cands, r, fav)
			if not pick.is_empty():
				GameState.minute = 9 * 60 if pick[1] == "am" else 15 * 60
				var vp := FR.visit_preview(str(pick[0]), str(pick[2]))
				if not vp.is_empty():
					FR.commit_visit(vp)
					nv += 1
					if not seen_today.has(str(pick[0])):
						seen_today.append(str(pick[0]))
		# gifts (on its own dice, so the rest of the season plays as in rw13)
		if fav != "":
			if seen_today.has(fav) and not GF.week_used(fav):
				_give_sim(fav, "special", gr, glog)
		elif not seen_today.is_empty() and gr.randf() < 0.11:
			var who: Array = _weighted(seen_today.map(func(n): return [n]), gr, "")
			var x := gr.randf()
			_give_sim(str(who[0]), "loved" if x < 0.5 else ("liked" if x < 0.83 else "any"), gr, glog)
		GameState.minute = FR.EVE_FROM + 60
		GameState.money = 100000
		var opts: Array = FR.evening_options()
		var want_eve := r.randf() < 0.4 if fav == "" else true
		if want_eve and not opts.is_empty():
			var ec: Array = opts.map(func(o): return [str(o.npc), "eve", ""])
			var ep: Array = _weighted(ec, r, fav)
			if not ep.is_empty():
				var ev := FR.visit_preview(str(ep[0]), "", true)
				if not ev.is_empty():
					FR.commit_visit(ev)
					ne += 1
					# an evening with the devoted friend: this week's gift if it hasn't gone yet
					if fav != "" and str(ep[0]) == fav and not GF.week_used(fav):
						_give_sim(fav, "special", gr, glog)
		for npc in FR.friends():
			var t := FR.tier(str(npc))
			for k in range(0, t + 1):
				if reached[npc][k] < 0:
					reached[npc][k] = d
	var end := {}
	for npc in FR.friends():
		end[npc] = FR.tier(str(npc))
	return {"reached": reached, "end": end, "visits": nv, "evenings": ne, "gifts": glog}

func _weighted(c: Array, rr: RandomNumberGenerator, fav: String) -> Array:
	if fav != "":
		for x in c:
			if str(x[0]) == fav:
				return x
		return []
	var tot := 0.0
	for x in c:
		tot += 1.0 + maxf(0.0, FR.tier(str(x[0])))
	var v := rr.randf() * tot
	for x in c:
		v -= 1.0 + maxf(0.0, FR.tier(str(x[0])))
		if v <= 0.0:
			return x
	return c[-1]

func _print(title: String, s: Dictionary) -> void:
	var gl: Dictionary = s.gifts
	print(title + " (%d day visits, %d evenings; %d gifts, %d warmth, $%d of stock given: %s)" % [int(s.visits), int(s.evenings),
		int(gl.n), int(gl.pts), int(gl.value), str(gl.r)])
	for npc in FR.friends():
		print("  %-8s %s  -> %s (%d pts)" % [npc, str(s.reached[npc]), FR.tier_name(str(npc), int(s.end[npc])), FR.points(str(npc))])

func pacing() -> void:
	var avg := season("average")
	_print("rw14 pacing (average season with visits and gifts now and then): day each tier is reached [Acq, Friendly, Friend, Close, Kindred]", avg)
	var kindred: Array = FR.friends().filter(func(n): return int(avg.end[n]) >= 4)
	check(kindred.size() >= 1 and kindred.size() <= 2, "one or two Kindred spirits by the end of the season (%s)" % str(kindred))
	for n in kindred:
		var kd := int(avg.reached[n][4])
		check(kd >= 57 and kd <= 84, "%s Kindred in weeks 9-12 (day %d)" % [n, kd])
	for n in FR.friends():
		check(int(avg.reached[n][4]) < 0 or int(avg.reached[n][4]) > 42, "%s: nobody maxed by mid-season" % n)
	check(int(avg.gifts.n) >= 6 and int(avg.gifts.n) <= 14, "the average player gives now and then (%d gifts)" % int(avg.gifts.n))
	for fav in FR.friends():
		var dv := season("devoted:" + str(fav))
		var gl: Dictionary = dv.gifts
		print("rw14 pacing devoted:%-8s %s reached %s  (%d gifts, %d warmth from them, $%d of stock, %s)" % [fav, fav, str(dv.reached[fav]),
			int(gl.n), int(gl.pts), int(gl.value), str(gl.r)])
		var kd := int(dv.reached[fav][4])
		check(kd > 0 and kd <= 84, "devoted:%s with weekly gifts: Kindred inside the season (day %d)" % [fav, kd])
		check(kd < 0 or kd > 42, "devoted:%s with weekly gifts: not Kindred before about day 42 (day %d)" % [fav, kd])
		check(int(gl.n) >= 8, "devoted:%s gives most weeks (%d)" % [fav, int(gl.n)])
