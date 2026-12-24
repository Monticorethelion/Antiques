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
## - reactions (round 2, review step14_r1): a like's own line only for the thing it names (items / makers
##   / sets / subs / words); its field (cats) is a near miss, liked, with the like's near line; every loved
##   pair in the catalogue checked; a dislike that names the piece before any like, a dislike's field before
##   a like's field (Dot's mug); fond (liked, written in People); special story pieces; a set piece's bonus
##   once per set; trinkets (< JUNK_BASE) and copies step down and clear the special and its line
## - forecast: only what you know; near / fond / trinket / known copy get no ribbon; an eye for copies noted;
##   proper nouns kept ("Hollis & Wren china"); a known dislike never hidden; idea_for ranks item > maker >
##   set > kind
## - warmth only via FR.add (rel() never moves); one gift a week per friend counts; value steps on loved
##   only (a fine piece they love is the best gift and costs real money; a near miss or a dear mismatch
##   earns nothing for its price); the repeat flag halves it; a collector's call can't take a set-aside piece
## - history: the gift list (one voice: "you knew she'd love it"), the People-page lines, why_label; how it's
##   handed over (box / tissue / van / Gazette); a story piece's lasting line; later visits say where a
##   past gift lives (once each, never a "kind of you" one)
## - hand-over: the piece on a pinned card; the slip; a visit asks first ("Keep it for another day" keeps
##   it), its note says a gift's waiting and warns when the week's gift is given
## - save / load and old saves (no gift state: nothing set aside, nothing given)
## - pacing: rw13's season with gifts: an average player who gives now and then (one or two Kindred,
##   weeks 9-12); every friend for a devoted player giving a good gift every week (Kindred inside the
##   season, never before day 42); a greedy optimizer giving the catalogue's best gift every week (never
##   Kindred before day 42); and what the gifts cost in stock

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
const CH := preload("res://autoload/chapters.gd")
## rw15 round 2: how often a player takes a friend's chapter when its letter is on their cameo (in place,
## at the till) or its "ON HIS MIND" tag is on tonight's button (the average player; the devoted always do)
const CH_TAKE := 0.6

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
			check(str(h.get("short", "")) != "", "%s: like %s has its few words for the picker" % [npc, h.id])
			if not (h.get("cats", []) as Array).is_empty():
				check(str(h.get("near", "")) != "" and str(h.near) != str(h.gift), "%s: like %s has a near-miss line for its field" % [npc, h.id])
			for id in h.get("items", []):
				check(not ItemDB.get_def(str(id)).is_empty(), "%s: like item %s exists" % [npc, id])
			for c in h.get("cats", []):
				check(ItemDB.CATEGORIES.has(str(c)), "%s: like category %s is real" % [npc, c])
		for dl in g.get("dislikes", []):
			check(str(dl.get("short", "")) != "", "%s: dislike %s has its few words" % [npc, dl.id])
		for sp in g.get("special", []):
			check(str(sp.get("keeps", "")) != "", "%s: a story piece leaves a lasting line" % npc)
		check((g.get("shown", []) as Array).size() == 2 and str(g.shown[0]).find("{item}") >= 0 and str(g.shown[1]).find("{item}") >= 0,
			"%s: two lines for where a past gift lives" % npc)
		check(SetAside.PRONOUN.has(str(npc)), "%s: a pronoun for the notes" % npc)
		# no story spoilers in lines that aren't gated
		var texts: Array = [str(g.get("hello", "")), str(g.get("again", "")), str(g.get("week", "")), str(g.get("set", "")), str(g.get("copy", ""))]
		for k in ["liked", "neutral", "kind"]:
			texts.append_array(g.get(k, []))
		for dl in g.get("dislikes", []):
			texts.append(str(dl.line))
			texts.append(str(dl.text))
		texts.append_array(g.get("shown", []))
		for h in d.get("likes", []):
			if h.get("flag", null) == null:
				texts.append(str(h.gift))
				texts.append(str(h.get("near", "")))
		for sp in g.get("special", []):
			if sp.get("flag", null) == null:
				texts.append(str(sp.line))
				texts.append(str(sp.get("keeps", "")))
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
	# --- review 1: a like's own line only for the thing it names; its field gets the near-miss line ----
	var br := piece("marguerite_brooch")
	var r := GF.react("june", br)
	eq(str(r.r), "loved", "a brooch is the very thing June's brooch like names: loved, heard or not")
	check(bool(r.exact) and not bool(r.knew), "...exactly, and you didn't know yet")
	check(str(r.learn) == "june_brooches", "...and the gift would teach you that like")
	check(str(r.line).find("brooch") >= 0, "...with the like's own words (%s)" % r.line)
	hear("june", "june_brooches")
	r = GF.react("june", br)
	check(str(r.r) == "loved" and bool(r.knew), "heard: loved, and you knew")
	var cam := piece("cameo_pendant")
	r = GF.react("june", cam)
	eq(str(r.r), "liked", "a cameo PENDANT is jewelry, not a brooch: a near miss, liked")
	check(bool(r.near) and str(r.line).find("A brooch.") < 0 and str(r.line) == str(_like("june", "june_brooches").near),
		"...with the near-miss line, not the brooch line (%s)" % r.line)
	# the reviewer's cases: none of these hears a line about some other object
	for c in [["dot", "mantel_clock", "dot_loupes"], ["vivian", "signet_ring", "vivian_pearls"], ["ike", "box_camera", "ike_galley"],
			["benny", "dairy_enamel_sign", "benny_knobs"], ["marisol", "postcard_mill", "marisol_photos"],
			["dot", "box_camera", "dot_specs"]]:
		var rr := GF.react(str(c[0]), piece(str(c[1])))
		check(str(rr.line) != str(_like(str(c[0]), str(c[2])).get("gift", "")),
			"%s and a %s: not the %s line (%s: %s)" % [c[0], c[1], c[2], rr.r, rr.line])
	check(str(GF.react("ike", piece("meadowlark_flour")).line).find("Coffee") < 0, "Ike's enamel line no longer says coffee for a flour canister")
	eq(str(GF.react("vivian", piece("marguerite_earrings")).r), "loved", "Pearl drop earrings: Vivian's pearls, by name")
	eq(str(GF.react("ike", piece("copper_jelly_mould")).like), "ike_galley", "a copper mould: Ike's galley brass-and-copper, by name")
	eq(str(GF.react("gus", piece("leather_satchel")).like), "gus_trunks", "a saddle-leather satchel: a travel case for Gus")
	# every loved-by-name line in the game is the like's own line, and every like with a field has a near line
	var n_exact := 0
	for npc in FR.friends():
		for id in ItemDB.all_ids():
			var inst := {"id": id, "uid": "-", "authentic": true, "condition": 80, "dirt": 10}
			if GF.block_reason(inst) != "":
				continue
			var x := GF.react(str(npc), inst)
			if str(x.r) == "loved" and not bool(x.special) and not bool(x.repeat):
				n_exact += 1
				check(bool(x.exact) and str(x.line) == str(_like(str(npc), str(x.like)).get("gift", "")), "%s loves the %s for its own like's line (%s)" % [npc, id, x.like])
			if bool(x.near):
				check(str(x.line) == str(_like(str(npc), str(x.like)).get("near", "")), "%s: a near miss (%s) plays the near line" % [npc, id])
	print("rw14 taste: %d friend x piece pairs are loved by name" % n_exact)
	# --- review 2: a dislike is never hidden by a like ------------------------------------------------
	hear("dot", "dot_cups")
	r = GF.react("dot", piece("souvenir_mug"))
	check(str(r.r) == "kind" and str(r.line).find("mug") >= 0, "Dot and a mug: kind of you, the mug line, even though you've heard she likes cups (%s)" % r.line)
	check(not bool(GF.forecast("dot", piece("souvenir_mug")).sure), "...and the picker never promised SHE'D LOVE IT on a mug")
	eq(str(GF.react("june", piece("ceramic_poodle")).r), "kind", "June and gift-shop stock: kind, before her fondness for trinkets")
	eq(str(GF.react("vivian", piece("souvenir_mug")).r), "kind", "Vivian and gift-shop stock: kind")
	eq(str(GF.react("dot", piece("tin_rocket")).r), "kind", "Dot and a toy: kind of you")
	# fond: June and art (liked, the pool's words)
	r = GF.react("june", piece("duck_decoy"))
	check(str(r.r) == "liked" and str(r.fond) == "art", "a fond category: liked (and it'd be noted)")
	eq(str(GF.react("ike", piece("felt_fedora")).r), "neutral", "nothing either way: neutral")
	# special story piece: Ike's enamel coffee pot from Friendly (tier 1)
	var cp := piece("enamel_coffee_pot")
	r = GF.react("ike", cp)
	eq(str(r.r), "loved", "Ike's enamel coffee pot (a named like item): loved at any tier")
	check(not bool(r.special), "...but not the special story piece before Friendly")
	FR.add("ike", 60, "test")
	r = GF.react("ike", cp)
	check(bool(r.special) and str(r.special_why) == "story", "from Friendly it's the special piece (%s)" % str(r))
	# --- review 5: a second piece of a set: +SET_PTS, once per set -----------------------------------
	var g1 := GF.give("ike", str(piece("meadowlark_flour").uid))
	check(not g1.is_empty() and str(g1.r) == "loved", "Ike loves a Meadowlark canister (his enamel like's maker)")
	GameState.day += 7
	r = GF.react("ike", piece("meadowlark_tea"))
	check(bool(r.special) and str(r.special_why) == "set", "a second Meadowlark canister goes with the first: the set bonus")
	check(str(r.line) == str(GF.gift_def("ike").set), "...with the set line")
	eq(GF.gift_points("ike", r) - GF.gift_points("ike", r.merged({"special": false, "special_why": ""}, true)), GF.SET_PTS, "...worth SET_PTS")
	GF.give("ike", str(piece("meadowlark_tea").uid))
	GameState.day += 7
	r = GF.react("ike", piece("meadowlark_coffee"))
	check(not bool(r.special) and str(r.special_why) == "", "a third canister: the set bonus came once (%s)" % str(r.special_why))
	# --- review 7: a step-down clears the special and its line -----------------------------------------
	GF.give("marisol", str(piece("postcard_mill").uid))
	GameState.day += 7
	r = GF.react("marisol", piece("postcard_falls"))
	check(bool(r.junk) and not bool(r.special) and str(r.special_why) == "", "a trinket postcard after a set postcard: no set bonus (%s)" % str(r.special_why))
	check(str(r.line) != str(GF.gift_def("marisol").set), "...and no set line without the bonus (%s)" % r.line)
	GF.give("june", str(piece("hollis_bluebird_creamer").uid))
	var fk := piece("hollis_bluebird_saucer")
	fk["authentic"] = false
	r = GF.react("june", fk)
	check(bool(r.copy) and str(r.r) == "liked" and str(r.special_why) == "" and str(r.line) == str(GF.gift_def("june").copy),
		"June and a copy of a Bluebird saucer: one step down, no set bonus, her copy line (%s %s)" % [r.r, r.special_why])
	var fb := piece("marguerite_brooch")
	fb["authentic"] = false
	eq(str(GF.react("june", fb).r), "liked", "June spots a copy: a loved brooch steps down to liked")
	eq(str(GF.react("benny", fb).r), str(GF.react("benny", piece("marguerite_brooch")).r), "Benny doesn't spot an unflagged copy")
	# junk: a trinket that isn't the thing is no present
	r = GF.react("june", piece("paint_by_number"))
	check(str(r.r) == "neutral" and bool(r.junk), "paint-by-number ducks are fond-category junk for June: neutral")
	eq(str(GF.react("dot", piece("hollis_bluebird_saucer")).r), "loved", "a $14 Bluebird saucer is still the very thing for Dot (a named match isn't junk)")
	# flag gate: Marisol's abuela like waits for ch1_end
	GameState.flags.erase("beat_ch1_end")
	check(str(GF.react("marisol", piece("hurricane_lamp")).like) != "marisol_abuela", "Marisol's abuela like doesn't match before ch1_end")
	GameState.flags["beat_ch1_end"] = true
	eq(str(GF.react("marisol", piece("hurricane_lamp")).like), "marisol_abuela", "...and does after")
	# --- forecast: only what you know (review 9, 12) -----------------------------------------------------
	fresh(11)
	var f := GF.forecast("dot", piece("pocket_watch"))
	check(not bool(f.sure), "the picker doesn't give away a like you haven't heard (%s)" % f.text)
	hear("dot", "dot_loupes")
	f = GF.forecast("dot", piece("pocket_watch"))
	check(bool(f.sure) and str(f.text).begins_with("you know: things that measure"), "...but says so once you've heard it: %s" % f.text)
	f = GF.forecast("dot", piece("box_camera"))
	check(not bool(f.sure) and bool(f.near), "a box camera is only near what Dot likes: no ribbon (%s)" % f.text)
	hear("june", "june_bluebird")
	f = GF.forecast("june", piece("hollis_bluebird_teapot"))
	check(str(f.text).find("Hollis & Wren china") >= 0, "proper nouns keep their capitals: %s" % f.text)
	check(str(f.text).find("if it's not a copy") >= 0, "June has an eye for copies: noted on a piece that might be one (%s)" % f.text)
	hear("marisol", "marisol_recipes")
	f = GF.forecast("marisol", piece("paperback_bundle"))
	check(bool(f.trinket) and not bool(f.sure) and not bool(f.near), "a $4 bundle of paperbacks: a trinket, no ribbon (%s)" % f.text)
	hear("june", "june_brooches")
	var kc := piece("marguerite_brooch")
	kc["authentic"] = false
	kc["repro_known"] = true
	f = GF.forecast("june", kc)
	check(bool(f.copy) and not bool(f.sure), "a brooch you know is a copy: no ribbon for June (%s)" % f.text)
	# a known dislike is shown before a heard like's field
	FR.entry("dot")["dislikes_known"] = ["dot_mugs"]
	hear("dot", "dot_cups")
	f = GF.forecast("dot", piece("souvenir_mug"))
	check(bool(f.dislike) and str(f.text).find("mugs") >= 0, "a mug: 'not for her: mugs', never her cups like (%s)" % f.text)
	# --- review 13: a gift idea goes to the friend whose like names the piece most surely --------------
	fresh(12)
	hear("dot", "dot_loupes")
	hear("ike", "ike_tools")
	eq(GF.idea_for(piece("ridgeway_jack_plane")), "ike", "a Ridgeway plane: Ike (his tools like, by maker), not Dot")
	eq(GF.idea_for(piece("ridgeway_spirit_level")), "dot", "a spirit level: Dot names that very item")
	eq(GF.idea_for(piece("mantel_clock")), "", "a mantel clock: nobody you know loves one (Dot's tools are near, not it)")

func _like(npc: String, id: String) -> Dictionary:
	for h in FR.def(npc).get("likes", []):
		if str(h.get("id", "")) == id:
			return h
	return {}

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
	eq(int(g.pts), GF.PTS.loved + GF.value_bonus(int(g.value)), "a loved brooch: loved + its value step ($%d)" % int(g.value))
	# the week: a second gift to June counts for nothing, a gift to someone else still counts
	var b2 := piece("cameo_pendant")
	check(GF.week_used("june"), "June's gift for the week is given")
	check(GF.note_for("june", b2).find("this week's gift is given") >= 0, "the picker says so before you give")
	var g2 := GF.give("june", str(b2.uid))
	check(int(g2.pts) == 0 and bool(g2.week), "a second gift in the same week: just kind")
	check(SetAside.result_text(g2).find("already given") >= 0, "...and the toast says why")
	var g3 := GF.give("dot", str(piece("pocket_watch").uid))
	check(int(g3.pts) > 0, "a gift for Dot the same week still counts")
	GameState.day += 7
	check(not GF.week_used("june"), "a new week, a new gift")
	# --- review 3: a fine piece they love is the best gift, and it costs real money ------------------
	fresh(20)
	hear("june", "june_brooches")
	var fine := GF.react("june", piece("marguerite_brooch", 90))
	var cheap_near := GF.react("june", piece("charm_bracelet", 70))
	var dear_miss := GF.react("ike", piece("marguerite_necklace", 95))
	var cheap_loved := GF.react("ike", piece("ridgeway_hand_drill", 50))
	var mid_loved := GF.react("ike", piece("ridgeway_jack_plane", 90))
	var pf := GF.gift_points("june", fine)
	var pn := GF.gift_points("june", cheap_near)
	var pm := GF.gift_points("ike", dear_miss)
	var pc := GF.gift_points("ike", cheap_loved)
	var pmid := GF.gift_points("ike", mid_loved)
	print("rw14 value vs taste: June $%d brooch (%s) %d | June $%d bracelet (%s) %d | Ike $%d drill (%s) %d | Ike $%d plane (%s) %d | Ike $%d necklace (%s) %d" % [
		int(fine.value), fine.r, pf, int(cheap_near.value), cheap_near.r, pn, int(cheap_loved.value), cheap_loved.r, pc, int(mid_loved.value), mid_loved.r, pmid, int(dear_miss.value), dear_miss.r, pm])
	check(int(fine.value) >= 150 and pf == GF.PTS.loved + 2, "a fine brooch June loves: the most a plain gift brings (%d)" % pf)
	check(pf > pmid and pmid > pc, "among loved pieces, the finer counts more: $%d %d > $%d %d > $%d %d" % [int(fine.value), pf, int(mid_loved.value), pmid, int(cheap_loved.value), pc])
	check(pc > pn, "a cheap piece that IS the thing beats a near miss in the same field (%d vs %d)" % [pc, pn])
	check(pc > pm, "...and a dear mismatch earns nothing for its price (%d vs %d)" % [pc, pm])
	eq(GF.gift_points("june", {"r": "liked", "value": 400}), GF.PTS.liked, "a near miss earns nothing for its price")
	eq(GF.gift_points("ike", {"r": "kind", "value": 2000}), GF.PTS.kind, "nor does a dislike")
	eq(GF.gift_points("ike", {"r": "neutral", "value": 900}), GF.PTS.neutral, "nor a neutral piece")
	# the cheapest match is no longer always best: the best gift for June costs real money
	var best_v := 0
	var best_p := -1
	for id in ItemDB.all_ids():
		var inst := {"id": id, "uid": "-", "authentic": true, "condition": 85, "dirt": 10}
		if GF.block_reason(inst) != "":
			continue
		var x := GF.react("june", inst)
		var p := GF.gift_points("june", x)
		if p > best_p or (p == best_p and int(x.value) < best_v):
			best_p = p
			best_v = int(x.value)
	check(best_v >= 150, "the cheapest best gift for June is still worth $%d (it costs a real sale)" % best_v)
	# the repeat flag: the same thing twice is flagged before, and counts half
	hear("ike", "ike_tools")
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
	# --- review 8: a collector's call can't buy a piece set aside --------------------------------------
	fresh(21)
	var ca := piece("pocket_watch")
	GF.set_aside(str(ca.uid), "dot")
	GameState.flags["call"] = {"day": GameState.day, "kind": "buyer", "branch": "x", "uid": str(ca.uid), "price": 300, "done": false, "line": 0}
	var m0 := GameState.money
	var why := GameState.accept_call()
	check(why.find("set aside for Dot") >= 0, "accepting a collector's call for a set-aside piece is refused (%s)" % why)
	check(not GameState.get_item(str(ca.uid)).is_empty() and GameState.money == m0, "...the piece stays, no money changes hands")

# =============================================================================================
func history() -> void:
	fresh(22)
	hear("june", "june_brooches")
	GF.give("june", str(piece("marguerite_brooch").uid))
	var gl: Array = GF.gifts("june")
	eq(gl.size(), 1, "the gift is remembered")
	var ln := GF.gift_line(gl[0], "june")
	check(ln.begins_with("Gave: Marguerite Daisy Brooch · loved it") and ln.find("you knew she'd love it") >= 0, "the People page line, one voice: %s" % ln)
	var h: Array = FR.history("june")
	check(FR.why_label(h[-1]).begins_with("gave the Marguerite Daisy Brooch"), "Lately: %s" % FR.why_label(h[-1]))
	# a dislike met is written in
	GF.give("dot", str(piece("souvenir_mug").uid))
	check(GF.known_dislikes("dot").size() == 1, "Dot's mug view is written in People")
	# a like learned by a gift
	var r := GF.give("benny", str(piece("tin_mouse").uid))
	check(str(r.learned) != "" and FR.is_known("benny", {"id": "benny_toys"}), "Benny's toys like is learned by giving him one")
	# --- review 14: a fond field shows itself, and is written in --------------------------------------
	r = GF.give("ike", str(piece("rocking_chair").uid))
	check(str(r.fond) == "furniture" and str(r.fond_learned) == "Furniture", "Ike was pleased with a rocker: noted (%s)" % str(r.fond_learned))
	eq(GF.known_fond("ike"), ["Furniture"], "...on his People page")
	check(bool(GF.forecast("ike", piece("piecrust_table")).fond), "...and the picker remembers it")
	# stats
	check(int(GameState.stats.get("gifts_given", 0)) == 4 and int(GameState.stats.get("gifts_value", 0)) > 0, "stats count gifts and their value")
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
	# --- review 11: how you hand it over fits the piece ----------------------------------------------
	check(SetAside.handover_line("june", {"id": "cameo_pendant"}).find("small box") >= 0, "jewelry comes in a small box")
	check(SetAside.handover_line("marisol", {"id": "lace_tablecloth"}).find("tissue") >= 0, "linens in tissue paper")
	check(SetAside.handover_line("gus", {"id": "steamer_trunk"}).find("van") >= 0, "a trunk comes in from the van")
	check(SetAside.handover_line("ike", {"id": "ridgeway_jack_plane"}).find("Gazette") >= 0, "the rest in last week's Gazette")
	# --- review 6: what stays ---------------------------------------------------------------------------
	fresh(30)
	FR.add("ike", 60, "test")
	GF.give("ike", str(piece("enamel_coffee_pot").uid))
	var kl := GF.keeps_lines("ike")
	check(kl.size() == 1 and str(kl[0]).find("enamel pot") >= 0, "Ike's story piece leaves a lasting line on his page (%s)" % str(kl))
	GameState.day += 1
	var m := GF.remembered("ike")
	check(not m.is_empty() and str(m.text).find("enamel pot") >= 0, "a later visit says where it lives: %s" % str(m.get("text", "")))
	GF.mark_remembered("ike", int(m.i))
	check(GF.remembered("ike").is_empty(), "...once")
	GF.give("june", str(piece("marguerite_brooch").uid))
	check(GF.remembered("june").is_empty(), "not on the day you gave it")
	GameState.day += 1
	m = GF.remembered("june")
	check(str(m.get("text", "")).find("Marguerite Daisy Brooch") >= 0, "June mentions the brooch the next time: %s" % str(m.get("text", "")))
	GF.give("dot", str(piece("tin_rocket").uid))
	GameState.day += 1
	check(GF.remembered("dot").is_empty(), "a gift that went down as 'kind of you' isn't put on display")

## The slip and visit hand-overs: present() gives and plays the reaction (VN) with the piece pinned on a
## card, toast and result; a visit asks first (review 4) and mentions a past gift (review 6).
func hand_over() -> void:
	fresh(26)   # a Friday
	hear("dot", "dot_loupes")
	var lp := piece("pocket_watch")
	GF.set_aside(str(lp.uid), "dot")
	var done := [false]
	var res := [{}]
	var run_it := func():
		res[0] = await SetAside.present("dot")
		done[0] = true
	run_it.call()
	await wait(0.4)
	var card := _pin_card()
	check(card != null and (card.spec.get("ids", []) as Array).has("pocket_watch"), "the piece is shown on a card while she opens it")
	await _drive_vn(done)
	check(done[0], "present() plays through")
	var g: Dictionary = res[0]
	check(not g.is_empty() and str(g.r) == "loved" and bool(g.knew), "Dot loved the watch, and you knew (%s)" % str(g.get("r", "")))
	check(str(g.line).find("measures honestly") >= 0, "...her line is about a thing that measures (%s)" % str(g.get("line", "")))
	check(SetAside.result_text(g).find("you knew she'd love it") >= 0, "the toast in the same voice: %s" % SetAside.result_text(g))
	check(GameState.get_item(str(lp.uid)).is_empty(), "the watch is Dot's now")
	check((await SetAside.present("dot")).is_empty(), "nothing left to give")
	# a day visit: the note says a gift is waiting; at its end you're asked; "Keep it" keeps it
	fresh(1, 14)   # Monday afternoon: Ike sorting out back (time to sit)
	var en := piece("enamel_coffee_pot")
	GF.set_aside(str(en.uid), "ike")
	check(Visits.gift_note("ike").find("Speckled Enamel Coffee Pot") >= 0, "the visit note says you can give him the coffee pot: %s" % Visits.gift_note("ike"))
	var done1 := [false]
	var res1 := [{}]
	var run1 := func():
		res1[0] = await Visits.play_day("ike", "venue_thrift")
		done1[0] = true
	run1.call()
	await _drive_vn(done1, 300, 1)
	check(done1[0], "the visit played through (keeping the piece)")
	check(res1[0].get("gift", {}).is_empty() and GF.aside_npc(GameState.get_item(str(en.uid))) == "ike", "'Keep it for another day': still set aside for Ike")
	# the next Monday's visit: given (first choice)
	GameState.day += 7
	GameState.minute = 14 * 60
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
	# a week-used warning before the next one, and the past gift mentioned on the visit after
	var p2 := piece("ridgeway_jack_plane")
	GF.set_aside(str(p2.uid), "ike")
	for short in [false, true]:
		eq(Visits.gift_note("ike", short), "", "one gift a day: no note promises a second one today")
	GameState.day += 1
	check(Visits.gift_note("ike").find("this week's gift is given") >= 0, "the note warns this week's gift is given: %s" % Visits.gift_note("ike"))
	GameState.day -= 1
	GF.unset(str(p2.uid))
	GameState.day += 7
	GameState.minute = 14 * 60
	FR.entry("ike")["visit_day"] = -1
	var lines: Array = []
	var cb := func(_sp, t): lines.append(str(t))
	VN.line_shown.connect(cb)
	var done3 := [false]
	var run3 := func():
		await Visits.play_day("ike", "venue_thrift")
		done3[0] = true
	run3.call()
	await _drive_vn(done3)
	VN.line_shown.disconnect(cb)
	check(lines.any(func(t): return t.find("Speckled Enamel Coffee Pot") >= 0 or t.find("enamel pot") >= 0), "a later visit mentions the coffee pot (%s)" % str(lines.slice(-3)))
	await wait(0.3)

func _pin_card() -> Node:
	for n in tree.root.get_children():
		if n.get_script() == load("res://scenes/booth/pin_card.gd"):
			return n
	return null

## Taps through a VN (choice `pick` at every choice) until `done[0]`.
func _drive_vn(done: Array, max_steps := 300, pick := 0) -> void:
	for i in max_steps:
		if done[0]:
			return
		if VN.active:
			if VN._choice.visible:
				VN._choice._on_pick(mini(pick, VN._choice._cards.size() - 1))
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
## A piece for npc: "loved" = what you'd pick knowing them (a piece a like names: you know the like, or
## you've the eye for it; for a devoted player the story piece once they're close enough), "liked" = a
## fond category, "any" = a random piece, "best" = the greedy optimizer: whatever piece in the catalogue
## would bring the most warmth right now (gift_points; any value, any rarity; ties to the dearer piece).
## Avoids repeats where it can. Returns an item id.
func _gift_id(npc: String, kind: String, r: RandomNumberGenerator) -> String:
	if kind == "best":
		var best := ""
		var bp := -1
		var bv := -1
		for id in ItemDB.all_ids():
			var inst := {"id": id, "uid": "-", "authentic": true, "condition": 80, "dirt": 10}
			if GF.block_reason(inst) != "":
				continue
			var x := GF.react(npc, inst)
			var p := GF.gift_points(npc, x)
			if p > bp or (p == bp and int(x.value) > bv):
				bp = p
				bv = int(x.value)
				best = id
		return best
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
			if str(re.r) == "loved" and not GF.gave_before(npc, id):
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
	var fav := routine.get_slice(":", 1) if routine.begins_with("devoted") or routine.begins_with("greedy") else ""
	var gk := "best" if routine.begins_with("greedy") else "special"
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
	# rw15 round 2: chapters taken in place / chosen in the evening, on their own dice
	var cr := RandomNumberGenerator.new()
	cr.seed = 1515
	var ch_take := 1.0 if fav != "" else CH_TAKE
	for d in range(1, 85):
		GameState.day = d
		GameState.minute = GameState.DAY_START
		var wd := GameState.weekday_index()
		# rw15: a friend's object held for their chapter (Ike's galley clock) is mended the day after it
		# comes to you (a morning at the bench), so the chapter that wants it back can be told
		for it in GameState.inventory:
			if str(it.get("ch_hold", "")) != "" and not bool(it.get("repaired", false)):
				it["repaired"] = true
				it["condition"] = 90
		for s in story.get(d, []):
			FR.add_rel(str(s[1]), int(s[2]), "story:" + str(s[3]))
			GameState.set_flag("beat_" + str(s[3]), true)
			# rw16 round 2: when it played (the story-day guard keeps a friend's chapter off a big beat's day)
			GameState.set_flag("beat_%s_at" % str(s[3]), d * 1440 + GameState.DAY_START)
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
			# rw16: a chapter that starts as you arrive (CH "enter": Marisol at the door of her sale, Gus or
			# Vivian at the auction) plays by itself, before any chat
			var en: Dictionary = CH.entering(v)
			if not en.is_empty() and (fav == "" or str(en.npc) == fav):
				CH.complete(str(en.npc), str(en.ch.id))
				GameState.advance_time(CH.mins_now(en.ch))
				if not seen_today.has(str(en.npc)):
					seen_today.append(str(en.npc))
			for npc in FR.friends_at(v):
				if r.randf() < 0.66 or str(npc) == fav:
					FR.chat(str(npc), v)
					if v != "venue_online" and not seen_today.has(str(npc)):
						seen_today.append(str(npc))
			# rw15 round 2: a chapter told in place (the letter on their cameo: Ike at the till)
			for npc in CH.in_place_at(v):
				if (fav == "" or str(npc) == fav) and cr.randf() < ch_take:
					CH.complete(str(npc), str(CH.current(str(npc)).id))
					GameState.advance_time(60)
					if not seen_today.has(str(npc)):
						seen_today.append(str(npc))
			# rw16: a chapter that waits for the end of the sale (the auction's wrap-up: Gus's loading dock)
			if v == "venue_auction":
				GameState.minute = maxi(GameState.minute, 15 * 60)
				var af: Dictionary = CH.after_here(v)
				if not af.is_empty() and (fav == "" or str(af.npc) == fav):
					CH.complete(str(af.npc), str(af.ch.id))
					GameState.advance_time(CH.mins_now(af.ch))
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
				_give_sim(fav, gk, gr, glog)
		elif not seen_today.is_empty() and gr.randf() < 0.11:
			var who: Array = _weighted(seen_today.map(func(n): return [n]), gr, "")
			var x := gr.randf()
			_give_sim(str(who[0]), "loved" if x < 0.5 else ("liked" if x < 0.83 else "any"), gr, glog)
		GameState.minute = FR.EVE_FROM + 60
		GameState.money = 100000
		var opts: Array = FR.evening_options()
		var want_eve := r.randf() < 0.4 if fav == "" else true
		# rw15 round 2: a chapter tonight (the "ON HIS MIND" tag on its button) is the evening's pick, often
		var ch_eve := ""
		for o in opts:
			if CH.ready_tonight(str(o.npc)) and (fav == "" or str(o.npc) == fav) and cr.randf() < ch_take:
				ch_eve = str(o.npc)
		if ch_eve != "":
			want_eve = true
		if want_eve and not opts.is_empty():
			var ec: Array = opts.map(func(o): return [str(o.npc), "eve", ""])
			var ep: Array = _weighted(ec, r, fav)
			if ch_eve != "":
				ep = [ch_eve, "eve", ""]
			if not ep.is_empty():
				var ev := FR.visit_preview(str(ep[0]), "", true)
				if not ev.is_empty():
					FR.commit_visit(ev)
					ne += 1
					# an evening with the devoted friend: this week's gift if it hasn't gone yet
					if fav != "" and str(ep[0]) == fav and not GF.week_used(fav):
						_give_sim(fav, gk, gr, glog)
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
		check(kd < 0 or kd >= 42, "devoted:%s with weekly gifts: not Kindred before day 42 (day %d)" % [fav, kd])
		check(int(gl.n) >= 8, "devoted:%s gives most weeks (%d)" % [fav, int(gl.n)])
	# the greedy optimizer: devoted, and every week the catalogue's best gift for them (review 5)
	for fav in FR.friends():
		var gd := season("greedy:" + str(fav))
		var gl: Dictionary = gd.gifts
		print("rw14 pacing greedy:%-8s %s reached %s  (%d gifts, %d warmth from them, $%d of stock, %s)" % [fav, fav, str(gd.reached[fav]),
			int(gl.n), int(gl.pts), int(gl.value), str(gl.r)])
		var kd := int(gd.reached[fav][4])
		check(kd < 0 or kd >= 42, "greedy:%s, the best gift every week: nobody Kindred before day 42 (day %d)" % [fav, kd])
		for n in FR.friends():
			var k2 := int(gd.reached[n][4])
			check(k2 < 0 or k2 >= 42, "greedy:%s: %s not Kindred before day 42 either (day %d)" % [fav, n, k2])
