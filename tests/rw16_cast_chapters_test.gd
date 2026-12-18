extends "res://tools/test_base.gd"
## Rework step 16: the rest of the cast's provenance chapters (data/chapters.json friends dot, benny, june,
## marisol, gus, vivian; scenes data/story/rw16_chapters.vn; engine autoload/chapters.gd).
## - data: six arcs of three chapters, each object-led, a scene of some length with a real choice whose
##   flags something later reads; spots and ways are the friend's own; the keepsakes exist (art, never loot,
##   keepsakes); the close-up cards pin only physical facts; the speakers are in the cast; the arcs keep off
##   the main plot (no Karl, no Unit 31C, no Larkspur) and off the stacked tropes (no deaths, clearances,
##   unposted letters, shame)
## - gating: tier / day / seen / flags (a list = any of them) / after / one a day; how: visit, chat in place,
##   enter on arrival, after the sale (the auction's wrap-up); status and the People page's Story rows
## - engine: give lists with `if`, provenance by choice, after_here / play_after, mins_now, defaults
## - end to end: every arc through the real VN, both sets of choices, through the way each chapter really
##   starts (Dot at the till, June's tea, Benny on the phone, Gus at the gate and after the sale, Marisol at
##   the door, Vivian's window), the Story rows, the keepsakes, the About lines, the ending's lines
## - partial endings: a line for every partial state of every arc
## - save / load mid-arc; old saves start every arc at chapter 1
## - pacing: rw14's seasons (average, devoted, greedy) with rw16's enter / after chapters: the chapter days
##   per friend, nobody Kindred before day 42, an average player finishes a couple of arcs and hears part
##   of the others

const FR := preload("res://autoload/friendship.gd")
const CH := preload("res://autoload/chapters.gd")
const GF := preload("res://autoload/gifts.gd")
const VNP := preload("res://vn/vn_parser.gd")
const Visits := preload("res://scenes/hub/visits.gd")
const RW14 := preload("res://tests/rw14_gifts_test.gd")

const ARCS := ["dot", "benny", "june", "marisol", "gus", "vivian"]
const SCRIPT := "res://data/story/rw16_chapters.vn"
const WAYS := ["visit", "chat", "enter", "after"]
## Story rel for a tier (no warmth): Acquaintance 0, Friendly 3, Friend 5, Close 9.
const REL := [0, 3, 5, 9, 13]

## How each chapter is played end to end: [way, scene key, weekdays, hour, tier].
const PLAN := {
	"dot": [["here", "booth", ["Tue"], 14, 2], ["here", "booth", ["Wed", "Fri"], 14, 2], ["eve", "", ["Thu"], 17, 3]],
	"benny": [["day", "booth", ["Tue", "Thu"], 15, 2], ["here", "venue_online", ["Wed", "Fri"], 10, 2], ["eve", "", ["Mon", "Fri"], 17, 3]],
	"june": [["here", "venue_antique", ["Mon"], 11, 2], ["eve", "", ["Wed", "Sat"], 17, 2], ["day", "venue_antique", ["Tue", "Wed"], 15, 3]],
	"marisol": [["enter", "venue_estate", ["Fri"], 10, 1], ["eve", "", ["Wed"], 17, 2], ["eve", "", ["Sat"], 17, 3]],
	"gus": [["enter", "venue_auction", ["Wed"], 10, 0], ["here", "booth", ["Thu"], 14, 0], ["after", "venue_auction", ["Sat"], 16, 2]],
	"vivian": [["enter", "venue_auction", ["Sat"], 10, 0], ["eve", "", ["Mon"], 17, 0], ["eve", "", ["Mon"], 17, 2]],
}
## The choice flags picking the first (0) or second (1) option at every choice, chapter by chapter.
const PICKS := {
	"dot": [["dot_c1_asked", "dot_c2_june", "dot_c3_take"], ["dot_c1_tease", "dot_c2_secret", "dot_c3_till"]],
	"benny": [["benny_c1_call", "benny_c2_road", "benny_c3_sings"], ["benny_c1_keep", "benny_c2_grandad", "benny_c3_myself"]],
	"june": [["june_c1_a", "june_c2_knock", "june_c3_days"], ["june_c1_fed", "june_c2_note", "june_c3_cat"]],
	"marisol": [["marisol_c1_give", "marisol_c2_ruben", "marisol_c3_ribbon"], ["marisol_c1_lend", "marisol_c2_delgado", "marisol_c3_cup"]],
	"gus": [["gus_c1_call", "gus_c2_yes", "gus_c3_call"], ["gus_c1_give", "gus_c2_rope", "gus_c3_twice"]],
	"vivian": [["vivian_c1_who", "vivian_c2_know", "vivian_c3_nest"], ["vivian_c1_count", "vivian_c2_help", "vivian_c3_keep"]],
}
## A line each chapter must say (a check it really played), by chapter.
const SAYS := {
	"dot": ["SECOND CHANCES. 75¢", "$1. D.", "SOLD 1971. NOT FOR SALE."],
	"benny": ["She sings now.", "Forty-one radios!", "Fix it yourself."],
	"june": ["a capital A", "There's the Admiral.", "basis for negotiation"],
	"marisol": ["Seven glass buttons", "VESTRY · CUPBOARD 3", "Abuela's song"],
	"gus": ["LIVE AT THE GRANGE · 1981", "THE STAPLERS PLAY THE CLIPBOARDS", "Rope Line Blues"],
	"vivian": ["C.T. · 2ND SHELF · 1961.", "Watch the top shelf.", "I gave it to you to sell."],
}
## The ending's line once the arc is told, by the set of choices (0 / 1), and for chapters 2 and 1 told.
const END_FULL := {
	"dot": ["facing the door", "sold in 1971"], "benny": ["rings on Sundays", "FIXED IT MYSELF"],
	"june": ["being an admiral", "being an admiral"], "marisol": ["jar number two", "jar number two"],
	"gus": ["second from the left", "second from the left"], "vivian": ["what she charges for a stall", "first Monday of the month"],
}
const END_PART := {
	"dot": ["milk-glass hen under my till", "Six tickets in an envelope"],
	"benny": ["tag in a walnut radio", "Forty-three of Grandad's radios"],
	"june": ["mustard jumper", "Terms are being drawn up"],
	"marisol": ["One came out of my jar", "the key was in the vestry"],
	"gus": ["Forty-eight copies", "flyer on my office door"],
	"vivian": ["amber dish in my coat pocket", "one in Ohio"],
}
const KEEP := {"dot": ["milk_glass_hen", "dot_first_ticket"], "benny": ["okafor_tags", "okafor_tags"], "june": ["admiral_jumper", "admiral_jumper"],
	"marisol": ["reyes_jar", "reyes_jar"], "gus": ["clipboards_record", "clipboards_record"], "vivian": ["celia_sorrel_dish", "celia_sorrel_dish"]}

var reveals: Array = []
var SAY_RX := RegEx.create_from_string("^[a-z]+(\\[[a-z]+\\])?:")
var lines: Array = []

func run() -> void:
	GameState.autosave_enabled = false
	var cb := func(_sp, t): lines.append(str(t))
	VN.line_shown.connect(cb)
	data_ok()
	gating()
	engine()
	await end_to_end()
	await partial_endings()
	save_load()
	VN.line_shown.disconnect(cb)
	pacing()
	GameState.autosave_enabled = true

# =============================================================================================
## A fresh game: everyone met (Vivian only for her own run: she's a rival otherwise), on day d at hh:00.
func fresh(npc: String, d := 20, hh := 14) -> void:
	GameState.new_game()
	GameState.day = d
	GameState.minute = hh * 60
	GameState.money = 50000
	GameState.flags["p6_met_ike"] = true
	GameState.flags["p6_antique"] = {"met": true}
	GameState.flags["p5_met_gus"] = true
	GameState.flags["p5_met_marisol_estate"] = true
	for b in ["ch1_end", "w2_dot_diner", "w1_first_sunday"]:
		GameState.flags["beat_" + b] = true
	GameState.flags["vivian_first"] = "polite"
	if npc == "vivian":
		GameState.flags["beat_w9_vivian_truce"] = true
		GameState.relationships["vivian"] = 0
		# Gus's chapters would come first at the sale's gate (one arrival, one chapter)
		for i in range(1, 4):
			GameState.flags["ch_gus_%d" % i] = 1
	FR.reset_best()
	var fc = GameState.friend_chat()
	if fc:
		fc.enabled = false

func set_tier(npc: String, t: int) -> void:
	GameState.relationships[npc] = maxi(int(GameState.relationships.get(npc, 0)), REL[t])

func seen(npc: String, label: String) -> void:
	var e := FR.entry(npc)
	if typeof(e.get("vis_seen", null)) != TYPE_DICTIONARY:
		e["vis_seen"] = {}
	(e["vis_seen"] as Dictionary)[label] = GameState.day

func day_on(d: int, wds: Array) -> int:
	for k in 14:
		if wds.has(FR.WD[GameState.weekday_index(d + k)]):
			return d + k
	return d

## Moves to the first of these weekdays at least `gap` days on, at hh:00, the day fresh (no visit, evening
## or chat with npc yet).
func go(npc: String, gap: int, wds: Array, hh: int) -> void:
	GameState.day = day_on(GameState.day + gap, wds)
	GameState.minute = hh * 60
	var e := FR.entry(npc)
	e["visit_day"] = -1
	e["chat_day"] = -1
	GameState.friendship.erase("eve")

func told_to(npc: String, n: int, d := 30) -> void:
	for i in range(1, n + 1):
		GameState.flags["ch_%s_%d" % [npc, i]] = d

# =============================================================================================
func data_ok() -> void:
	eq(CH.friends(), FR.friends(), "every friend has an arc now, in the People order")
	var parsed: Dictionary = VNP.parse(FileAccess.get_file_as_string(SCRIPT))
	eq((parsed.get("errors", []) as Array).size(), 0, "rw16_chapters.vn parses clean %s" % str(parsed.get("errors", [])))
	for c in parsed.cmds:
		check(str(c.get("t", "")) != "rel", "chapter scenes never move rel (warmth is CH.complete's)")
	var src := FileAccess.get_file_as_string(SCRIPT)
	var labels13: Dictionary = VNP.parse(FileAccess.get_file_as_string("res://data/story/rw13_visits.vn")).labels
	var ending: Dictionary = VNP.parse(FileAccess.get_file_as_string("res://data/story/ending.vn"))
	eq((ending.get("errors", []) as Array).size(), 0, "ending.vn parses clean")
	var later := src + FileAccess.get_file_as_string("res://data/chapters.json") + FileAccess.get_file_as_string("res://data/story/ending.vn") \
		+ FileAccess.get_file_as_string("res://data/people.json") + FileAccess.get_file_as_string("res://data/story/rw13_visits.vn")
	var all_ids: Array = []
	var objects: Array = []
	for npc in ARCS:
		var arc := CH.arc(npc)
		check(str(arc.get("arc", "")) != "" and str(arc.get("pron", "")) in ["his", "her"], "%s: an arc title and pronoun" % npc)
		var df := FR.def(npc)
		var spots: Array = (df.get("spots", {}) as Dictionary).keys()
		for ev in df.get("evening", []):
			spots.append(str(ev.spot))
		var n := 0
		for c in CH.chapters(npc):
			n += 1
			var id := str(c.id)
			check(not all_ids.has(id), "chapter ids are unique (%s)" % id)
			all_ids.append(id)
			eq(id, "%s_%d" % [npc, n], "%s is chapter %d" % [id, n])
			eq(int(c.n), n, "%s numbered" % id)
			for k in ["title", "object", "label"]:
				check(str(c.get(k, "")) != "", "%s has a %s" % [id, k])
			check(CH.pick_text(c.get("where", "")) != "", "%s says where to find them" % id)
			check(not objects.has(str(c.object)), "%s opens with its own object" % id)
			objects.append(str(c.object))
			eq(str(c.get("script", "")), "rw16_chapters", "%s plays from rw16_chapters.vn" % id)
			check(parsed.labels.has(str(c.label)), "%s: scene %s exists" % [id, c.label])
			check(not (c.get("at", []) as Array).is_empty(), "%s lists its spots" % id)
			for s in c.get("at", []):
				check(spots.has(str(s)), "%s plays at one of %s's spots (%s)" % [id, npc, s])
			for w in CH.ways(c):
				check(WAYS.has(str(w)), "%s starts a known way (%s)" % [id, w])
			for l in c.get("seen", []):
				check(labels13.has(str(l)), "%s waits for a visit scene that exists (%s)" % [id, l])
			if n > 1:
				check(int(c.get("after", 0)) >= 3, "%s waits a few days after the last (%d)" % [id, int(c.get("after", 0))])
				check(CH.pick_text(c.get("wait", {}).get("after", "")) != "", "%s says what it waits on" % id)
			var res: Dictionary = c.get("results", {})
			check(int(res.get("warm", 0)) > 0 and int(res.get("warm", 0)) <= 12, "%s: a little warmth (%d)" % [id, int(res.get("warm", 0))])
			check(CH.pick_text(res.get("done", "")) != "", "%s: a Story line once told" % id)
			check(str(res.get("toast", "")).begins_with(FR.name_of(npc) + "'s story, chapter %d" % n), "%s: its toast" % id)
			check(not (res.get("defaults", []) as Array).is_empty(), "%s: its choice has a default" % id)
			for f in CH.choice_flags(c):
				check(src.find("[set flag:%s=1]" % f) >= 0, "%s: the scene sets %s" % [id, f])
				check(later.count(f) >= 3, "%s: the choice flag %s is read later (%d uses)" % [id, f, later.count(f)])
			for iid in CH.give_ids(c):
				check(not ItemDB.get_def(iid).is_empty(), "%s: gives %s, which exists" % [id, iid])
				check(ItemDB.art(iid) != null, "%s has art" % iid)
				check(ItemDB.get_def(iid).get("loot", true) == false, "%s never rolls as loot" % iid)
				check(GameState.is_keepsake({"id": iid}), "%s is a keepsake" % iid)
				check(not str(ItemDB.get_def(iid).name).begins_with("The"), "%s's name doesn't start with 'The'" % iid)
			# a real choice and some length: lines from its label to the next chapter's
			var from := src.find("label %s\n" % c.label)
			var to := src.find("\n# ----", from + 10)
			var body := src.substr(from, (to - from) if to > 0 else -1)
			var says := 0
			for ln in body.split("\n"):
				var t := ln.strip_edges()
				if t.begins_with("\"") or SAY_RX.search(t) != null:
					says += 1
			check(body.find("\nchoice ") >= 0, "%s has a choice" % id)
			check(says >= 30, "%s is a scene of some length (%d lines)" % [id, says])
			if n == CH.chapters(npc).size():
				check(not CH.give_ids(c).is_empty(), "%s: the arc ends in a keepsake" % id)
				check(CH.pick_text(res.get("bio", "")) != "", "%s: the arc ends in an About line" % id)
		eq(n, 3, "%s's arc is three chapters" % npc)
		for k in ["%s_story", "%s_story2", "%s_story1"]:
			check(ending.labels.has(k % npc), "the ending has %s" % (k % npc))
	# close-ups: every one the scenes call exists, and pins only what's on the object
	var PRK: Dictionary = load("res://scenes/hub/piece_reveal.gd").KINDS
	var called: Array = []
	for c in parsed.cmds:
		if str(c.get("t", "")) == "call":
			check(str(c.get("name", "")) == "show_piece", "the only hook the chapters call is show_piece (%s)" % str(c.get("name", "")))
			if str(c.get("name", "")) == "show_piece":
				check(PRK.has(str(c.args[0])), "close-up %s exists" % str(c.args[0]))
				called.append(str(c.args[0]))
	eq(called.size(), 6, "one close-up per arc")
	for k in called:
		var card := str(PRK[k].note) + " " + str(PRK[k].sub) + " " + str(PRK[k].title) + " " + str(PRK[k].cap)
		for w in ["Dot's", "Dorothea", "June's", "Biscuit's", "Admiral", "Grandad", "Clement", "C.O.", "Clipboards", "Gus's", "Lucía", "Celia", "mother", "Walter", "Albright", "she sings", "1971"]:
			check(card.find(w) < 0, "%s's card doesn't tell the scene first (%s)" % [k, w])
	# the speakers are in the cast
	for c in parsed.cmds:
		var sp := str(c.get("speaker", c.get("who", "")))
		if sp != "" and sp != "narrator":
			check(Palette.cast.has(sp), "speaker %s is in the cast" % sp)
	for v in ["clement", "abel", "lucia", "priya", "celia"]:
		check(Palette.cast.has(v) and src.find("\n%s:" % v) >= 0, "%s is a voice in the cast and speaks" % v)
	# keeping off the main plot and the stacked tropes
	var low := ""
	for ln in src.split("\n"):
		var t := ln.strip_edges()
		if t.begins_with("#") or t.begins_with("bg ") or t.begins_with("label") or t.begins_with("show") or t.begins_with("if ") or t.begins_with("jump"):
			continue
		low += t.to_lower() + "\n"
	for w in ["karl", "31c", "kessler unit", "larkspur", "the vase", "died", "dying", "funeral", "passed away", "in the spring", "ashamed", "shame", "clearance", "unposted", "never sent", "grave"]:
		var rx := RegEx.create_from_string("\\b%s\\b" % w)
		check(rx.search(low) == null, "the arcs never say '%s'" % w)
	for w in ["He doesn't have to.", "you suspect", "Most things that matter", "it turns out, was"]:
		check(src.find(w) < 0, "no over-reaching narrator line (%s)" % w)
	# the visit scenes, bios and hints the arcs would contradict now remember them
	var vis := FileAccess.get_file_as_string("res://data/story/rw13_visits.vn")
	check(vis.find("if flag:ch_gus_1 -> gus_d4_more") >= 0, "gus_d4 ('last copy') remembers Unit Nine")
	check(vis.find("if flag:ch_gus_3 -> gus_e4_dock") >= 0, "gus_e4 ('haven't played this for anybody') remembers the loading dock")
	check(vis.find("if flag:ch_marisol_1 -> marisol_d4_again") >= 0, "marisol_d4 (the jar shown at Kindred) remembers you've seen it")
	check(vis.find("if flag:ch_vivian_3 -> vivian_e3_after") >= 0, "vivian_e3 (the Sorrel window) remembers her mother's night")
	var bios := {"gus": FR.def("gus").bio, "marisol": FR.def("marisol").bio}
	for npc in bios:
		var gated := (bios[npc] as Array).filter(func(b): return int(b.tier) == 4)
		check(gated.any(func(b): return str(b.get("flag", "")) == "!ch_%s_1" % npc) and gated.any(func(b): return str(b.get("flag", "")) == "ch_%s_1" % npc), "%s's Kindred About line has a before / after the story version" % npc)
	for h in FR.def("benny").likes:
		if str(h.id) == "benny_radio":
			check(str(h.text).find("doesn't work") < 0, "Benny's radio hint doesn't promise a radio that never works")
	for npc in ARCS:
		var q: Array = FR.def(npc).get("visit_quiet", []) + FR.def(npc).get("eve_quiet", [])
		check(q.any(func(x): return typeof(x) == TYPE_DICTIONARY and str(x.get("flag", "")).find(npc) >= 0), "%s has a quiet line that remembers the arc" % npc)

# =============================================================================================
func gating() -> void:
	# Dot: Friend, her own tier-2 scene first, from day 14; told in place at the till or as a visit there
	fresh("dot", 10, 14)
	set_tier("dot", 1)
	eq(CH.status("dot"), "locked", "Dot Friendly: locked")
	check(str(CH.story_rows("dot")[0].text).find("once we're closer") >= 0, "...'once we're closer'")
	set_tier("dot", 2)
	check(CH.unmet("dot", CH.current("dot")).has("seen"), "Friend, but dot_d2 / dot_e2 first")
	check(str(CH.story_rows("dot")[0].text).find("next time we sit a while") >= 0, "...'next time we sit a while'")
	seen("dot", "dot_d2")
	check(CH.unmet("dot", CH.current("dot")).has("day"), "...and not before day 14")
	GameState.day = day_on(14, ["Tue"])
	eq(CH.status("dot"), "ready", "day 14+, seen: ready")
	eq(str(CH.in_place("dot", "booth").get("id", "")), "dot_1", "told in place at the till (chat)")
	check(CH.ready_here("dot", "booth"), "...or as a visit at the till")
	check(CH.entering("booth").is_empty(), "never on arrival (no 'enter')")
	GameState.tending_booth = true
	check(CH.in_place("dot", "booth").is_empty(), "not mid-shift")
	GameState.tending_booth = false
	CH.complete("dot", "dot_1")
	check(CH.unmet("dot", CH.current("dot")).has("after"), "chapter 2 waits a few days")
	eq(CH.story_rows("dot")[1].state, "waiting", "...the Story row says so")
	GameState.day += 4
	eq(CH.status("dot"), "ready", "four days on: ready")
	check(CH.ready_at("dot", "diner").is_empty(), "chapter 2 isn't at the diner")
	check(not CH.ready_at("dot", "office").is_empty(), "...it is at the Sunday office")
	# Gus: Acquaintance from day 20, at the gate on arrival, or the Nest on a Thursday; chapter 3 after the sale
	fresh("gus", 19, 10)
	GameState.day = day_on(15, ["Wed"])
	check(CH.unmet("gus", CH.current("gus")).has("day"), "Gus: not before day 20")
	GameState.day = day_on(20, ["Wed"])
	check(GameState.venue_open("auction"), "an auction day")
	eq(str(CH.entering("venue_auction").get("ch", {}).get("id", "")), "gus_1", "Gus's chapter 1 plays as you arrive at the sale")
	GameState.day = day_on(20, ["Thu"])
	GameState.minute = 14 * 60
	eq(str(CH.in_place("gus", "booth").get("id", "")), "gus_1", "...or in place at the Nest on a Thursday")
	told_to("gus", 2, GameState.day)
	GameState.day = day_on(GameState.day + 4, ["Sat"])
	GameState.minute = 16 * 60
	set_tier("gus", 1)
	check(CH.unmet("gus", CH.current("gus")).has("tier"), "chapter 3 wants Friend (a gig is a big ask)")
	set_tier("gus", 2)
	eq(str(CH.after_here("venue_auction").get("ch", {}).get("id", "")), "gus_3", "chapter 3 waits for the end of the sale")
	check(CH.entering("venue_auction").is_empty() and CH.in_place("gus", "venue_auction").is_empty(), "...not on arrival, not from the slip")
	GameState.minute = GameState.DAY_END - 5
	check(not CH.after_here("venue_auction").is_empty(), "...whatever the hour (the sale's over)")
	eq(CH.mins_now(CH.find("gus_3")), 5, "...and only the minutes left in the day")
	# Vivian: not before the truce or the sketchbook (either opens it), never while a rival
	fresh("vivian", 40, 10)
	GameState.flags.erase("beat_w9_vivian_truce")
	GameState.day = day_on(40, ["Sat"])
	check(CH.unmet("vivian", CH.current("vivian")).has("flags"), "Vivian: waits for the truce or the sketchbook")
	GameState.flags["beat_rw9_sketchbook_dot"] = true
	check(not CH.unmet("vivian", CH.current("vivian")).has("flags"), "...the sketchbook alone opens it (a list = any)")
	GameState.relationships["vivian"] = -2
	eq(CH.status("vivian"), "locked", "...but never while she's a rival")
	GameState.relationships["vivian"] = 0
	eq(str(CH.entering("venue_auction").get("ch", {}).get("id", "")), "vivian_1", "at her table as you arrive")
	# Marisol: after ch1_end, Friendly, at the door of her sale
	fresh("marisol", 33, 10)
	GameState.flags.erase("beat_ch1_end")
	set_tier("marisol", 1)
	GameState.day = day_on(33, ["Fri"])
	check(CH.unmet("marisol", CH.current("marisol")).has("flags"), "Marisol: waits for the end of chapter one (Abuela)")
	GameState.flags["beat_ch1_end"] = true
	eq(str(CH.entering("venue_estate").get("ch", {}).get("id", "")), "marisol_1", "at the door of her sale")
	# June: chapter 2 is tea after closing only
	fresh("june", 30, 11)
	set_tier("june", 2)
	seen("june", "june_d2")
	told_to("june", 1, 30)
	GameState.day = day_on(33, ["Wed"])
	GameState.minute = 11 * 60
	check(CH.in_place("june", "venue_antique").is_empty(), "June's chapter 2 isn't told at the counter")
	GameState.minute = FR.EVE_FROM + 30
	check(CH.ready_tonight("june"), "...it's tonight's tea")
	# Benny: chapter 2 can be a call on Swapline (his morning spot)
	fresh("benny", 30, 10)
	set_tier("benny", 2)
	told_to("benny", 1, 25)
	GameState.day = day_on(30, ["Wed"])
	eq(str(CH.in_place("benny", "venue_online").get("id", "")), "benny_2", "Benny's chapter 2 rings you on Swapline")

func engine() -> void:
	fresh("dot", 40, 14)
	var c3 := CH.find("dot_3")
	GameState.flags["dot_c3_take"] = 1
	eq(str(CH.give_of(c3).get("id", "")), "milk_glass_hen", "give by choice: the hen if you took it")
	GameState.flags.erase("dot_c3_take")
	eq(str(CH.give_of(c3).get("id", "")), "dot_first_ticket", "...her first ticket if it stays on her till")
	eq(CH.give_ids(c3), ["milk_glass_hen", "dot_first_ticket"], "give_ids lists both")
	# a skipped scene still has an outcome, and the keepsake comes clean and known
	told_to("dot", 2, 30)
	set_tier("dot", 3)
	var r := CH.complete("dot", "dot_3")
	check(GameState.flag("dot_c3_till") and not GameState.flag("dot_c3_take"), "skipped: the default (her till)")
	var k: Dictionary = r.get("give", {})
	eq(str(k.get("id", "")), "dot_first_ticket", "...her first ticket")
	check(bool(k.get("keepsake", false)) and int(k.get("dirt", 9)) == 0 and bool(k.get("appraised", false)), "...a keepsake, clean, appraised")
	check(str(k.get("provenance", "")).find("PAID IN FULL") >= 0, "...its provenance")
	eq(str(k.get("from", "")), "dot", "...from Dot")
	check(GF.block_reason(k) != "", "...never a gift")
	check(GameState.not_for_sale(k), "...never for sale")
	# provenance by choice (Marisol's jar)
	fresh("marisol", 40, 10)
	told_to("marisol", 2, 30)
	GameState.flags["marisol_c1_lend"] = 1
	GameState.flags["marisol_c3_cup"] = 1
	r = CH.complete("marisol", "marisol_3")
	check(str(r.give.provenance).find("lent to the wedding dress") >= 0 and str(r.give.provenance).find("coffee cups") >= 0, "provenance follows the choices")
	# max one chapter a friend a day, even with no `after`
	fresh("gus", 30, 10)
	GameState.day = day_on(30, ["Wed"])
	CH.complete("gus", "gus_1")
	GameState.flags["ch_gus_1"] = GameState.day
	check(CH.unmet("gus", CH.current("gus")).has("after"), "never two of a friend's chapters on one day")
	# the slip's note doesn't promise "+0 warmth"
	var fc_src := FileAccess.get_file_as_string("res://scenes/hub/friend_chat.gd")
	check(fc_src.find("if w > 0 else") >= 0, "the slip names the warmth only when there is some")
	check(FileAccess.get_file_as_string("res://scenes/venues/auction/auction.gd").find("play_after(\"venue_auction\")") >= 0, "the auction's wrap-up plays an 'after' chapter")

# =============================================================================================
func _drive_vn(done: Array, pick := 0, max_steps := 900) -> void:
	for i in max_steps:
		if done[0]:
			return
		for c in tree.root.get_children():
			if c.get_script() and str(c.get_script().resource_path).ends_with("piece_reveal.gd") and not c.closing:
				if not reveals.has(str(c.kind)):
					reveals.append(str(c.kind))
				c._can_close = true
				c._close()
		if VN.active:
			if VN._choice.visible:
				VN._choice._on_pick(mini(pick, VN._choice._cards.size() - 1))
			else:
				VN._advance()
		await wait(0.03)

func _play(npc: String, step: Array, pick: int) -> Dictionary:
	var out := [false, {}]
	var way := str(step[0])
	var key := str(step[1])
	var run1 := func():
		match way:
			"here":
				out[1] = await Visits.play_here(npc, key, "chat")
			"enter":
				out[1] = await Visits.play_here(npc, key, "enter")
			"after":
				out[1] = await Visits.play_after(key)
			"day":
				out[1] = await Visits.play_day(npc, key)
			"eve":
				out[1] = await Visits.play_evening(npc)
		out[0] = true
	run1.call()
	await _drive_vn(out, pick)
	return out[1]

func _ending(npc: String) -> void:
	GameState.flags["end_tier"] = 1
	GameState.flags["end_friend_" + npc] = FR.tier(npc)
	lines.clear()
	var done := [false]
	var lbl := "friends" if npc == "dot" else npc
	var run_end := func():
		await VN.play("ending", lbl)
		done[0] = true
	run_end.call()
	await _drive_vn(done, 0, 400)

func end_to_end() -> void:
	for npc in ARCS:
		for pick in [0, 1]:
			fresh(npc, 22, 10)
			seen(npc, "%s_d2" % npc)
			if npc == "vivian" and pick == 1:
				GameState.flags["sk_stage"] = 4
			var plan: Array = PLAN[npc]
			for i in 3:
				var step: Array = plan[i]
				set_tier(npc, int(step[4]))
				go(npc, 0 if i == 0 else 5, step[2], int(step[3]))
				lines.clear()
				reveals.clear()
				var id := "%s_%d" % [npc, i + 1]
				eq(CH.status(npc), "ready", "%s ready (%s, pick %d, day %d)" % [id, step[0], pick, GameState.day])
				var w0 := FR.warmth(npc)
				var r := await _play(npc, step, pick)
				eq(str(r.get("chapter", "")), id, "%s played (%s at %s)" % [id, step[0], step[1] if str(step[1]) != "" else "the evening"])
				check(CH.is_done(id), "%s told" % id)
				var f: String = PICKS[npc][pick][i]
				var other: String = PICKS[npc][1 - pick][i]
				check(GameState.flag(f) and not GameState.flag(other), "%s: the choice set %s (only)" % [id, f])
				check(lines.any(func(t): return t.find(SAYS[npc][i]) >= 0), "%s: the scene says '%s'" % [id, SAYS[npc][i]])
				check(lines.size() >= 22, "%s: a scene of some length (%d lines)" % [id, lines.size()])
				check(FR.warmth(npc) - w0 >= int(CH.find(id).results.warm), "%s: its warmth" % id)
				for sf in CH.SCENE_FLAGS:
					check(not GameState.flags.has(sf), "%s: scene flag %s cleared after" % [id, sf])
				var row: Dictionary = CH.story_rows(npc)[i]
				eq(str(row.state), "done", "%s: the Story row is told" % id)
				if i == 0:
					check(not reveals.is_empty() or npc == "marisol", "%s: its object in close-up" % id)
			check(CH.finished(npc), "%s's arc told (pick %d)" % [npc, pick])
			var kid: String = KEEP[npc][pick]
			var keep := GameState._find_by_id(kid)
			check(not keep.is_empty() and GameState.is_keepsake(keep), "%s: the keepsake %s is yours" % [npc, kid])
			check(not CH.bio_lines(npc).is_empty(), "%s: an About line" % npc)
			if npc == "marisol":
				check(reveals.has("marisol_jar"), "Marisol's jar in close-up at the end")
			if npc == "vivian":
				var sk := lines.any(func(t): return t.find("Agnes's sketchbook") >= 0)
				check(sk == (pick == 1), "Celia knows about the sketchbook only if you traded it")
			await _ending(npc)
			var want: String = END_FULL[npc][pick]
			check(lines.any(func(t): return t.find(want) >= 0), "%s's ending (pick %d): '%s'" % [npc, pick, want])
			if npc == "dot":
				eq(lines.any(func(t): return t.find("comes to pie on Thursdays") >= 0), pick == 0, "Dot's ending has June only if you told her")
	await wait(0.2)

func partial_endings() -> void:
	for npc in ARCS:
		for n in [0, 1, 2]:
			fresh(npc, 80, 17)
			told_to(npc, n, 60)
			await _ending(npc)
			if n == 0:
				for t in END_PART[npc]:
					check(not lines.any(func(x): return x.find(t) >= 0), "%s: no story line before chapter 1" % npc)
			else:
				var want: String = END_PART[npc][n - 1]
				check(lines.any(func(x): return x.find(want) >= 0), "%s's ending after chapter %d: '%s'" % [npc, n, want])
	# Gus's Kindred line remembers the loading dock
	fresh("gus", 80, 17)
	told_to("gus", 3, 60)
	set_tier("gus", 4)
	await _ending("gus")
	check(lines.any(func(x): return x.find("Nobody booed") >= 0), "Gus's Kindred ending after the loading dock")
	check(not lines.any(func(x): return x.find("They booed") >= 0), "...not the old one")

func save_load() -> void:
	fresh("dot", 40, 14)
	told_to("dot", 3, 30)
	GameState.flags["dot_c3_take"] = 1
	told_to("gus", 1, 31)
	GameState.flags["gus_c1_call"] = 1
	var k := GameState.story_give("milk_glass_hen", "thrift", 0)
	k["keepsake"] = true
	GameState.save_game(7)
	GameState.new_game()
	check(GameState.load_game(7), "a save mid-arcs loads")
	check(CH.finished("dot") and CH.told("gus") == 1, "the arcs as they were")
	check(GameState.flag("dot_c3_take") and GameState.flag("gus_c1_call"), "...the choices kept")
	check(GameState.is_keepsake(GameState._find_by_id("milk_glass_hen")), "...the keepsake kept")
	eq(str(CH.current("gus").get("id", "")), "gus_2", "Gus waits on chapter 2")
	# an old save (nothing told) starts everyone at chapter 1
	GameState.new_game()
	for npc in ARCS:
		GameState.flags.erase("ch_%s_1" % npc)
	GameState.save_game(7)
	check(GameState.load_game(7), "an old save loads")
	for npc in ARCS:
		eq(str(CH.current(npc).get("id", "")), "%s_1" % npc, "%s starts at chapter 1" % npc)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.SAVE_PATH % 7))

# =============================================================================================
func _days(npc: String) -> String:
	return ", ".join(CH.chapters(npc).map(func(c): return "%d:%s" % [int(c.n), ("d%d" % CH.done_day(str(c.id))) if CH.is_done(str(c.id)) else "-"]))

func pacing() -> void:
	var sim = RW14.new()
	var avg: Dictionary = sim.season("average")
	print("rw16 pacing average (tiers [Acq, Friendly, Friend, Close, Kindred] / chapters):")
	var fin := 0
	for n in FR.friends():
		print("  %-8s %s  chapters %s" % [n, str(avg.reached[n]), _days(str(n))])
		var kd := int(avg.reached[n][4])
		check(kd < 0 or kd >= 42, "average: %s not Kindred before day 42 (%d)" % [n, kd])
		if CH.finished(str(n)):
			fin += 1
	var heard := FR.friends().filter(func(n): return CH.told(str(n)) > 0).size()
	check(fin >= 2, "an average player finishes a couple of arcs in the season (%d)" % fin)
	check(heard >= 6, "...and hears some of nearly everyone's (%d of 7)" % heard)
	for npc in ["dot", "benny"]:
		check(CH.told(npc) >= 2, "average: %s's arc is well under way (%d)" % [npc, CH.told(npc)])
	for npc in ARCS:
		check(CH.told(npc) == 0 or CH.done_day("%s_1" % npc) >= 14, "average: %s's first chapter not in week one or two (d%d)" % [npc, CH.done_day("%s_1" % npc)])
	for kind in ["devoted", "greedy"]:
		for npc in ARCS:
			var s: Dictionary = sim.season(kind + ":" + npc)
			print("rw16 pacing %s:%-8s reached %s  chapters %s" % [kind, npc, str(s.reached[npc]), _days(npc)])
			for n in FR.friends():
				var k2 := int(s.reached[n][4])
				check(k2 < 0 or k2 >= 42, "%s:%s: %s not Kindred before day 42 (day %d)" % [kind, npc, n, k2])
			check(CH.finished(npc), "%s:%s: the arc is told in the season" % [kind, npc])
