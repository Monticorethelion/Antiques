extends "res://tools/test_base.gd"
## Rework step 12: visible friendship tiers (autoload/friendship.gd, data/people.json, FriendChat).
## - two pools: rel() (story and venue moments, every old perk reads it) and warmth (chats, shopping at
##   Ike's, gifts later): chats never move rel(), so June's / Marisol's perks, the cake stand margin and
##   Vivian's w9 rivalry are untouched by them; repeatable shopping steps (kind "shop") move rel() but
##   count toward friendship only as weekly-capped warmth
## - tiers from points (story rel x 20 + warmth): Acquaintance 0, Friendly 50, Friend 100 (= rel 5),
##   Close friend 180, Kindred spirit 260; story rel below 0 = the rival band (Vivian starts there)
## - chats: a preview changes nothing, a commit books it (FriendChat only commits once the slip has been
##   on screen ~1 s with no VN; a VN cutting in leaves the chat for later); once a day; only where they
##   are, on their days, once met (nested met flag for June); weekly diminishing warmth; nothing from a
##   rival; weekday-tagged lines on their days only; no line again within a week
## - tier-up: the signal, the celebration queue, the line on the next chat, no second celebration after a
##   fall, and a fall below the waiting line's tier takes the line back
## - hints: known only once heard; the lowest unheard at or below the tier comes first (a skipped tier's
##   hints still come up); story flags gate spoilers (Dot's Karl, Vivian's Agnes)
## - the ending's friend lines for all seven (end_friend_<npc>, Kindred lines too)
## - save/load; old saves (no friendship; or the first cut's `bits`)
## - the pacing sim: an average season (story choices of a middling player, visits like the econ sim's
##   average routine plus the odd sale and auction, tapping about two chats in three) prints the day each
##   friend reaches each tier; a chat-only player stays at Friendly

const FR := preload("res://autoload/friendship.gd")
const AData := preload("res://scenes/venues/antique_store/antique_data.gd")
const EData := preload("res://scenes/venues/estate/estate_data.gd")
const SE := preload("res://scenes/hub/season_end.gd")
const VNP := preload("res://vn/vn_parser.gd")

var ups: Array = []

func run() -> void:
	GameState.autosave_enabled = false
	GameState.friendship_tier_up.connect(func(n, t): ups.append([n, t]))
	data_ok()
	tiers()
	two_pools()
	daily_chat()
	met_gating()
	await chat_commit_when_seen()
	tier_up()
	hints_by_tier()
	flag_gates()
	rival()
	ending_hook()
	save_load()
	old_saves()
	pacing()
	GameState.autosave_enabled = true

func fresh(d := 1) -> void:
	GameState.new_game()
	GameState.day = d
	ups.clear()
	# met everyone (met_gating() checks the flags themselves)
	GameState.flags["p6_met_ike"] = true
	GameState.flags["p6_antique"] = {"met": true}
	GameState.flags["p5_met_gus"] = true
	GameState.flags["p5_met_marisol_estate"] = true
	GameState.flags["vivian_first"] = "polite"

func data_ok() -> void:
	var order := FR.friends()
	eq(order.size(), 7, "seven main friends")
	var beats := {}
	for b in load("res://scenes/hub/story_director.gd").beats():
		beats["beat_" + str(b.id)] = true
	# rw16: a bio line can wait for (or stop at) a told chapter, "ch_<id>" / "!ch_<id>"
	for a in load("res://autoload/chapters.gd").friends():
		for c in load("res://autoload/chapters.gd").chapters(str(a)):
			beats["ch_" + str(c.id)] = true
			beats["!ch_" + str(c.id)] = true
	# rw18: Vivian's stall at the Nest (scenes/hub/vivian_booth.gd sets it)
	beats["vivian_booth"] = true
	beats["!vivian_booth"] = true
	# rw19: the Historical Society's wage book (autoload/society.gd read_file("wages") sets it)
	beats["hs_agnes"] = true
	for npc in ["dot", "benny", "vivian", "gus", "marisol", "ike", "june"]:
		check(order.has(npc), "%s has a page" % npc)
		var d := FR.def(npc)
		check(not d.get("week", {}).is_empty() and not FR.where_lines(npc).is_empty(), "%s: where to find them (rw13: their week)" % npc)
		check(d.get("likes", []).size() >= 3 and d.get("mentions", []).size() >= 3, "%s: likes and mentions" % npc)
		check(d.get("bio", []).size() >= 5, "%s: a bio that fills in" % npc)
		for t in [1, 2, 3, 4]:
			check(d.get("tierup", {}).has(str(t)), "%s: a tier-up line for tier %d" % [npc, t])
		for h in d.get("likes", []):
			# step 14's gift tastes need something to match on
			check(h.has("cats") or h.has("makers") or h.has("items") or h.has("sets"), "%s like %s is matchable" % [npc, h.id])
		for bname in d.get("chat", {}):
			check((d.chat[bname] as Array).size() >= 8, "%s: %d small-talk lines in band %s (8+)" % [npc, d.chat[bname].size(), bname])
		# every story gate names a real beat (or flag the story sets)
		for k in ["bio", "likes", "mentions"]:
			for h in d.get(k, []):
				var g = h.get("flag", null)
				for f in (g if typeof(g) == TYPE_ARRAY else ([g] if g != null else [])):
					check(beats.has(str(f)), "%s %s gate %s is a beat flag" % [npc, k, f])
		check(ResourceLoader.exists("res://art/characters/%s/smile.svg" % npc), "%s: portrait" % npc)
	# no one mentions Pearl Ashby (she only comes with a Destination standing, rw10)
	var raw := FileAccess.get_file_as_string("res://data/people.json")
	check(raw.find("Pearl ") < 0 and raw.find("Pearl'") < 0 and raw.find("Ashby") < 0, "people.json doesn't mention Pearl Ashby")
	check(raw.find("Buick") < 0 or raw.find("Ros's Buick") < 0, "no Buick for Ros (Karl's car is the Buick)")
	for k in FR.defs().get("scenes", {}):
		check(FileAccess.file_exists("res://data/story/%s.vn" % k), "scene label %s is a story script" % k)

func tiers() -> void:
	fresh()
	eq(FR.REL_PTS, 20, "a story step is 20 points")
	eq(FR.tier_of(-1), -1, "below 0: the rival band")
	eq(FR.tier_of(0), 0, "0: Acquaintance")
	eq(FR.tier_of(49), 0, "49: still Acquaintance")
	eq(FR.tier_of(50), 1, "50: Friendly")
	eq(FR.tier_of(100), 2, "100: Friend")
	eq(FR.tier_of(180), 3, "180: Close friend")
	eq(FR.tier_of(260), 4, "260: Kindred spirit")
	eq(FR.tier_of(999), 4, "no tier past Kindred spirit")
	eq(FR.tier_name("ike", 2), "Friend", "tier names")
	eq(FR.tier_name("ike", 4), "Kindred spirit", "top tier name")
	GameState.add_friendship("ike", 7, "test")
	eq(GameState.friend_points("ike"), 7, "7 warmth points")
	eq(GameState.rel("ike"), 0, "warmth never moves rel()")
	GameState.add_friendship("ike", 7, "test")
	eq(GameState.friend_points("ike"), 14, "14 points")
	eq(FR.history("ike").size(), 2, "history kept")
	eq(str(FR.history("ike")[0].why), "test", "with its reason")
	fresh()
	GameState.add_friendship("june", 75, "")
	check(absf(FR.progress("june") - 0.5) < 0.01, "75 points: halfway through Friendly (%.2f)" % FR.progress("june"))
	eq(FR.next_at("june"), 100, "next tier at 100")

func two_pools() -> void:
	fresh()
	# add_rel on a main friend: rel() moves and the points with it; customers stay plain ints
	GameState.add_rel("june", 3)
	eq(GameState.friend_points("june"), 60, "add_rel(june, 3) = 60 points")
	eq(GameState.rel("june"), 3, "rel() is the whole steps")
	GameState.add_rel("mabel", 2)
	eq(GameState.rel("mabel"), 2, "a customer's affinity is untouched")
	check(not GameState.friendship.has("mabel"), "customers get no friendship entry")
	# direct writes (presets, shot scripts) move the tier
	GameState.relationships["marisol"] = 6
	eq(GameState.friend_points("marisol"), 120, "relationships[marisol] = 6 -> 120 points")
	eq(GameState.friend_tier("marisol"), 2, "Friend")
	for npc in ["june", "marisol"]:
		for r in [3, 4, 5, 6, 9]:
			GameState.relationships[npc] = r
			check((GameState.friend_tier(npc) >= 2) == (GameState.rel(npc) >= 5), "%s rel %d: Friend tier <-> rel >= 5 (no warmth)" % [npc, r])
	# chats stay out of the old perks: June at rel 4, a month of chats
	fresh(1)
	GameState.relationships["june"] = 4
	GameState.relationships["marisol"] = 4
	var p0 := AData.patience()
	var ff0 := AData.floor_frac(GameState.rel("june"))
	var e := {"price": 100, "attached": false}
	var fl := EData.item_floor(e)
	for d in range(1, 40):
		GameState.day = d
		FR.chat("june", "venue_antique")
		FR.chat("marisol", "venue_estate")
		GameState.add_friendship("june", 3, "gift")
	check(GameState.friend_points("june") > 100, "June's friendship grew past 100 (%d)" % GameState.friend_points("june"))
	eq(GameState.rel("june"), 4, "June's rel() didn't move with chats or gifts")
	eq(AData.patience(), p0, "June's haggle patience unchanged by chats")
	eq(AData.floor_frac(GameState.rel("june")), ff0, "June's floor unchanged by chats")
	eq(EData.item_floor(e), fl, "Marisol's floor unchanged by chats")
	eq(AData.patience(), p0, "the back room's rel >= 5 not reached by chatting")
	# a repeatable buy at June's: rel() moves (perks), friendship only by weekly shopping warmth
	fresh(1)
	for i in 6:
		GameState.add_rel("june", 1, "a good buy at Albright's", "shop")
	eq(GameState.rel("june"), 6, "six $60+ buys: rel 6 (the back room / patience perks as before)")
	eq(GameState.friend_points("june"), 6, "but friendship: two buys' warmth this week (2 x 3)")
	GameState.day = 8
	GameState.add_rel("june", 1, "a good buy at Albright's", "shop")
	eq(GameState.friend_points("june"), 9, "a new week: shopping warmth again")
	# a lowball at Marisol's: rel() down, a little warmth lost, no rivalry
	GameState.add_friendship("marisol", 10, "")
	GameState.add_rel("marisol", -1, "a lowball offer stung", "shop")
	eq(GameState.rel("marisol"), -1, "rel -1 (her patience)")
	eq(GameState.friend_points("marisol"), 7, "warmth 10 -> 7")
	check(GameState.friend_tier("marisol") >= 0, "a lowball doesn't make her a rival")
	# the VN `rel` command goes through friendship, with its script in the history and its name on the page
	fresh()
	var VNs = VN
	VNs.current_script = "w2_dot_diner"
	VNs._exec_effect({"t": "rel", "id": "dot", "delta": 2})
	eq(GameState.friend_points("dot"), 40, "VN rel dot+2 = 40 points")
	eq(str(FR.history("dot")[-1].why), "story:w2_dot_diner", "story history names the scene")
	eq(FR.why_label(FR.history("dot")[-1]), "pie at the diner", "and the page says which scene")
	check(VNP.eval_cond("rel:dot>=2"), "rel:dot>=2 still true in VN conditions")
	check(VNP.eval_cond("friend:dot>=0"), "friend:dot condition")
	VNs.current_script = ""
	# Vivian's w9 choice: a rival stays a rival however much you chat
	fresh(58)
	GameState.relationships["vivian"] = -3
	GameState.set_flag("vivian_rival", 1)
	for d in range(58, 84):
		GameState.day = d
		FR.chat("vivian", "venue_auction")
	eq(GameState.rel("vivian"), -3, "chats don't move Vivian's rel")
	eq(GameState.friend_tier("vivian"), -1, "still a Rival after a month of chats")
	eq(FR.warmth("vivian"), 0, "a rival's chats bring no warmth")

func daily_chat() -> void:
	fresh(2)   # a Tuesday
	check(FR.friends_at("venue_thrift").has("ike"), "Ike is at the thrift")
	check(FR.friends_at("booth").has("dot"), "Dot is at the booth")
	check(not FR.friends_at("venue_thrift").has("dot"), "Dot isn't at the thrift")
	check(not FR.friends_at("venue_auction").has("gus"), "no Gus on a Tuesday")
	GameState.day = 3   # Wednesday
	check(FR.friends_at("venue_auction").has("gus"), "Gus on auction day")
	check(FR.friends_at("venue_auction").has("vivian"), "Vivian at the auction once met")
	check(not FR.friends_at("hub").has("dot"), "nobody chats on the hub")
	GameState.day = 2
	# a preview changes nothing
	var before := JSON.stringify(GameState.friendship)
	var pv := FR.chat_preview("ike", "venue_thrift")
	check(not pv.is_empty() and str(pv.text) != "", "a preview with a line")
	eq(JSON.stringify(GameState.friendship), before, "the preview changed nothing")
	check(FR.can_chat("ike"), "still free to chat")
	var c := FR.commit_chat(pv)
	eq(int(c.points), 2, "Ike's first chat of the week: 2 points")
	eq(GameState.friend_points("ike"), 2, "points booked")
	eq(GameState.rel("ike"), 0, "and rel() untouched")
	check(FR.chat("ike", "venue_thrift").is_empty(), "once a day")
	check(not FR.friends_at("venue_thrift").has("ike"), "no second chat today")
	# the week's chats: 2, 2, 1, 1, then just company
	fresh(1)
	var pts: Array = []
	for d in range(1, 8):
		GameState.day = d
		pts.append(int(FR.chat("ike", "venue_thrift").points))
	eq(pts, [2, 2, 1, 1, 0, 0, 0], "diminishing chat warmth in a week")
	GameState.day = 8
	eq(int(FR.chat("ike", "venue_thrift").points), 2, "a new week starts fresh")
	eq(int(FR.def("dot").get("chat_pts", 0)), 1, "Dot's chat is smaller (you see her every day)")
	# small talk: weekday lines only on their days, no line twice within a week, rotation
	fresh(1)
	FR.entry("ike")["heard"] = FR.def("ike").likes.map(func(h): return h.id) + FR.def("ike").mentions.map(func(h): return h.id)
	var seen := {}
	var by_day := {}
	for d in range(1, 43):
		GameState.day = d
		var cc := FR.chat("ike", "venue_thrift")
		eq(str(cc.kind), "chat", "small talk once the hints are heard")
		var wd := GameState.weekday_index()
		if str(cc.text) == "Racks are out. Go on.":
			check(wd == 1 or wd == 4, "'Racks are out' only on Tue / Fri (day %d)" % d)
		if str(cc.text).begins_with("New racks tomorrow"):
			check(wd == 0 or wd == 3, "'New racks tomorrow' only on Mon / Thu (day %d)" % d)
		if by_day.has(str(cc.text)):
			check(d - int(by_day[str(cc.text)]) >= FR.REPEAT_DAYS, "'%s' not again within a week (days %d, %d)" % [cc.text, by_day[str(cc.text)], d])
		by_day[str(cc.text)] = d
		seen[str(cc.text)] = true
	check(seen.size() >= 8, "the lines rotate (%d different in six weeks)" % seen.size())
	# hints and small talk take turns
	fresh(2)
	var kinds := []
	for d in range(2, 14):
		GameState.day = d
		kinds.append(str(FR.chat("ike", "venue_thrift").kind))
	check(kinds.has("chat") and kinds.has("hint"), "small talk and hints (%s)" % str(kinds))
	for i in kinds.size() - 1:
		check(not (kinds[i] == "hint" and kinds[i + 1] == "hint"), "never two hints running")
	eq(FR.history("ike")[-1].why if not FR.history("ike").is_empty() else "", "chat:venue_thrift", "a chat in the history")
	# shopping at Ike's: warmth a few days a week
	fresh(1)
	var got := 0
	for d in range(1, 8):
		GameState.day = d
		got += int(FR.add_small("ike", "thrift", "shopped at Second Chances").pts)
	eq(got, 3, "Ike's checkout: 1 point, three days a week")
	eq(GameState.rel("ike"), 0, "shopping never moves Ike's rel")
	# June says your name at Friend
	fresh(1)
	GameState.player_name = "Robin"
	GameState.relationships["june"] = 5
	FR.entry("june")["tierup"] = 2
	var jl := FR.chat("june", "venue_antique")
	check(str(jl.text).find("Robin") >= 0, "June's Friend line uses your name (%s)" % jl.text)
	GameState.player_name = "Sam"

func met_gating() -> void:
	GameState.new_game()
	GameState.day = 3   # a Wednesday
	for npc in ["ike", "june", "gus", "marisol"]:
		check(not FR.met(npc), "%s not met on day one" % npc)
	check(FR.met("dot") and FR.met("benny"), "Dot and Benny met in the bequest scene")
	check(not FR.met("vivian"), "Vivian before ch1_intro's choice")
	check(not FR.friends_at("venue_thrift").has("ike"), "no chat with Ike before you've met")
	check(not FR.can_chat("ike"), "can_chat says no too")
	check(FR.chat("ike", "venue_thrift").is_empty(), "no chat at all")
	GameState.flags["p6_met_ike"] = true
	check(FR.met("ike") and FR.friends_at("venue_thrift").has("ike"), "met at the thrift: Ike chats")
	GameState.flags["p6_antique"] = {"met": false}
	check(not FR.met("june"), "June's nested flag false")
	GameState.flags["p6_antique"] = {"met": true, "backroom": false}
	check(FR.met("june"), "June met (flags.p6_antique.met)")
	GameState.set_flag("beat_ch1_end", true)
	check(FR.met("marisol"), "Marisol met by her call at the end of chapter one")
	GameState.flags["vivian_first"] = "cold"
	check(FR.met("vivian"), "Vivian met in ch1_intro")
	check(not FR.met("gus"), "Gus still not met")

## FriendChat books a chat only once its slip has been seen (about a second, no VN over it).
func chat_commit_when_seen() -> void:
	fresh(2)
	var fc = GameState.friend_chat()
	check(fc != null, "FriendChat is installed")
	if fc == null:
		return
	fc._on_scene("venue_thrift")
	var c: Dictionary = fc.open_chat("ike")
	check(not c.is_empty(), "the slip opens on a tap")
	check(fc.slip_open(), "a slip is up")
	await wait(0.3)
	check(FR.can_chat("ike"), "not booked after 0.3 s")
	await wait(1.0)
	check(not FR.can_chat("ike"), "booked once it's been read")
	eq(fc.shown.size() > 0 and str(fc.shown[-1].npc) == "ike", true, "recorded as shown")
	# a story scene cutting in before it's read: nothing is booked, the chat waits
	GameState.day = 3
	fc._on_scene("venue_thrift")
	var c2: Dictionary = fc.open_chat("ike")
	check(not c2.is_empty(), "a second day's slip")
	await wait(0.2)
	VN.begin()
	await wait(1.4)
	check(FR.can_chat("ike"), "a VN took the stage: the chat isn't booked")
	check(not fc.slip_open(), "the slip stepped aside")
	VN.finish()
	await wait(0.5)
	fc._on_scene("hub")

func tier_up() -> void:
	fresh(2)
	var fc = GameState.friend_chat()
	var n0: int = fc.toasts.size() if fc else 0
	GameState.add_friendship("ike", 49, "")
	eq(ups.size(), 0, "no tier-up below 50")
	GameState.add_friendship("ike", 1, "")
	eq(ups.size(), 1, "Friendly at 50")
	eq(ups[0], ["ike", 1], "the event names Ike and the tier")
	eq(FR.toast_text("ike", 2), "Ike: you're Friends now", "wording")
	if fc:
		eq(fc.toasts.size(), n0 + 1, "FriendChat queued a celebration")
		eq(str(fc.toasts[-1].text), "Ike: you're on friendly terms now", "its text")
	eq(FR.pending_tierup("ike"), 1, "a tier-up line waits for the next chat")
	var c := FR.chat("ike", "venue_thrift")
	eq(str(c.kind), "tierup", "the next chat is the tier-up line")
	eq(str(c.text), str(FR.def("ike").tierup["1"]), "Ike's Friendly line")
	eq(FR.pending_tierup("ike"), -9, "said once")
	GameState.day = 3
	check(str(FR.chat("ike", "venue_thrift").kind) != "tierup", "not again")
	# a jump of two tiers at once: one event, for the tier reached
	ups.clear()
	GameState.add_rel("ike", 7, "story:w7_ike_cart")
	eq(ups.size(), 1, "one event for a jump")
	eq(int(ups[0][1]), 3, "Close friend")
	# a drop below the waiting line's tier takes the line back
	GameState.add_rel("ike", -3, "story:test")
	eq(GameState.friend_tier("ike"), 2, "back to Friend")
	eq(FR.pending_tierup("ike"), -9, "the Close-friend line isn't owed any more")
	GameState.day = 4
	check(str(FR.chat("ike", "venue_thrift").kind) != "tierup", "no Close-friend line from a Friend")
	# climbing back doesn't celebrate twice
	ups.clear()
	GameState.add_rel("ike", 3, "story:test")
	eq(GameState.friend_tier("ike"), 3, "Close friend again")
	eq(ups.size(), 0, "no second celebration")
	# a preset's tiers aren't news
	GameState.load_preset("midgame")
	ups.clear()
	GameState.add_rel("dot", 1)
	eq(ups.size(), 0, "the midgame preset's Dot (rel 6 -> 7) doesn't celebrate Friend")
	eq(GameState.friend_tier("dot"), 2, "Dot is a Friend in the midgame preset")

func hints_by_tier() -> void:
	fresh(2)
	eq(FR.known_hints("ike", "likes").size(), 0, "nothing known before talking")
	eq(FR.bio("ike").size(), 1, "one bio line at Acquaintance")
	var c := FR.chat("ike", "venue_thrift")
	eq(str(c.kind), "hint", "first chat: a hint")
	eq(str(c.hint_id), "ike_tools", "the tier-0 like first")
	check(FR.is_known("ike", FR.def("ike").likes[0]), "now written in")
	for d in range(3, 9):
		GameState.day = d
		var cc := FR.chat("ike", "venue_thrift")
		if str(cc.kind) == "hint":
			check(_hint_tier("ike", str(cc.hint_id)) <= GameState.friend_tier("ike"), "hints only at or below the tier (%s)" % cc.hint_id)
	# a skipped tier: reaching Friend straight from Acquaintance, the Friendly hints still come, first
	fresh(2)
	GameState.add_rel("ike", 5, "story:w7_ike_cart")
	eq(GameState.friend_tier("ike"), 2, "Friend")
	for h in FR.hints("ike", "likes") + FR.hints("ike", "mentions"):
		check(not h.known, "%s not known until it's said" % h.id)
	eq(FR.bio("ike").size(), 3, "three bio lines at Friend")
	var said: Array = []
	for d in range(3, 20):
		GameState.day = d
		var cc := FR.chat("ike", "venue_thrift")
		if str(cc.kind) == "hint":
			said.append(_hint_tier("ike", str(cc.hint_id)))
	check(said.size() >= 6, "six hints said (%s)" % str(said))
	eq(said.slice(0, 4), [0, 0, 1, 1], "lowest first: tier 0, then the skipped tier 1, before tier 2")
	check(said.has(2), "then tier 2's")
	check(not said.has(3), "never a tier-3 hint at Friend")

func _hint(npc: String, id: String) -> Dictionary:
	for k in ["likes", "mentions"]:
		for h in FR.def(npc).get(k, []):
			if str(h.id) == id:
				return h
	return {}

func _hint_tier(npc: String, id: String) -> int:
	return int(_hint(npc, id).get("tier", -1))

func flag_gates() -> void:
	# Dot's Karl waits for the postcard (w3_postcard, day 20) even as a Close friend
	fresh(10)
	GameState.relationships["dot"] = 10
	check(GameState.friend_tier("dot") >= 3, "Dot a Close friend early")
	var karl := func(): return FR.bio("dot").any(func(b): return str(b).find("Karl") >= 0)
	check(not karl.call(), "no Karl in her bio before the postcard")
	check(FR.bio_more("dot") > 0, "the page says there's more to learn")
	GameState.set_flag("beat_w3_postcard", true)
	check(karl.call(), "Karl after the postcard")
	# Vivian's grandmother waits for the truce (or Dot telling you over the sketchbook)
	fresh(30)
	GameState.relationships["vivian"] = 9
	var agnes := func(): return FR.bio("vivian").any(func(b): return str(b).find("grandmother") >= 0)
	check(not agnes.call(), "no grandmother before the truce")
	var lk: Dictionary = FR.hints("vivian", "likes").filter(func(h): return str(h.id) == "vivian_agnes")[0]
	check(not lk.open, "her Agnes like is closed too")
	for d in range(30, 50):
		GameState.day = d
		var c := FR.chat("vivian", "venue_auction")
		check(str(c.get("hint_id", "")) != "vivian_agnes", "never says the Agnes like early")
		check(str(c.get("text", "")).find("Agnes") < 0, "no Agnes in her chats early (%s)" % c.get("text", ""))
	GameState.set_flag("beat_w9_vivian_truce", true)
	check(agnes.call(), "after the truce")
	fresh(30)
	GameState.relationships["vivian"] = 3
	GameState.set_flag("beat_rw9_sketchbook_dot", true)
	check(agnes.call(), "or after Dot's sketchbook scene")
	# Marisol's abuela waits for her call (ch1_end)
	fresh(5)
	GameState.relationships["marisol"] = 4
	check(not FR.bio("marisol").any(func(b): return str(b).find("Inés") >= 0), "no Inés before ch1_end")
	GameState.set_flag("beat_ch1_end", true)
	check(FR.bio("marisol").any(func(b): return str(b).find("Inés") >= 0), "Inés after it")

func rival() -> void:
	fresh(1)
	eq(GameState.rel("vivian"), GameState.VIVIAN_START, "a new game: Vivian at her rival start")
	eq(GameState.friend_tier("vivian"), -1, "the rival band")
	eq(GameState.friend_tier_name("vivian"), "Rival", "named Rival")
	# ch1_intro: polite softens it, cold deepens it, neither ends it
	var VNs = VN
	VNs.current_script = "ch1_intro"
	VNs._exec_effect({"t": "rel", "id": "vivian", "delta": 1})
	eq(GameState.rel("vivian"), -1, "polite: -1")
	eq(GameState.friend_tier("vivian"), -1, "still a rival")
	VNs._exec_effect({"t": "rel", "id": "vivian", "delta": -2})
	eq(GameState.rel("vivian"), -3, "cold: deeper")
	VNs.current_script = ""
	check(FR.progress("vivian") < 0.5, "the rival marks: far from mending (%.2f)" % FR.progress("vivian"))
	var c := FR.chat("vivian", "venue_auction")
	check(FR.def("vivian").chat.rival.has(str(c.text)) or _rival_dict_has(str(c.text)) or str(c.kind) == "hint", "a rival's line (%s)" % c.text)
	eq(int(c.points), 0, "a chat with a rival: no warmth")
	ups.clear()
	# the truce: partners
	GameState.relationships["vivian"] = -2
	GameState.add_rel("vivian", 4, "story:w9_vivian_truce")
	eq(GameState.friend_tier("vivian"), 0, "out of the rival band")
	eq(ups.size(), 1, "a celebration")
	eq(FR.toast_text("vivian", 0), "Vivian: not rivals any more", "the wording")
	GameState.day = 4
	var c2 := FR.chat("vivian", "venue_auction")
	eq(str(c2.text), str(FR.def("vivian").tierup["0"]), "her line on leaving the rival band")
	# the cake stand reads her bite relative to the start (a new game's -2 is no extra bite)
	GameState.relationships["benny"] = -1
	eq(GameState.friend_tier_name("benny"), "On the outs", "Benny below zero")
	var bl := FR.chat("benny", "venue_online")
	check(FR.def("benny").chat.rival.has(str(bl.text)) or str(bl.kind) != "chat", "Benny on the outs sounds it (%s)" % bl.text)

func _rival_dict_has(t: String) -> bool:
	for l in FR.def("vivian").chat.rival:
		if typeof(l) == TYPE_DICTIONARY and str(l.t) == t:
			return true
	return false

func ending_hook() -> void:
	fresh(84)
	GameState.relationships["ike"] = 9    # Close friend
	GameState.relationships["june"] = 6   # Friend
	GameState.relationships["dot"] = 13   # Kindred spirit
	GameState.relationships["benny"] = 1
	SE.prepare()
	eq(int(GameState.flags.get("end_friend_ike", -9)), 3, "end_friend_ike = Close friend")
	eq(int(GameState.flags.get("end_friend_june", -9)), 2, "end_friend_june = Friend")
	eq(int(GameState.flags.get("end_friend_dot", -9)), 4, "end_friend_dot = Kindred spirit")
	eq(int(GameState.flags.get("end_friend_benny", -9)), 0, "end_friend_benny = Acquaintance")
	eq(int(GameState.flags.get("end_friend_vivian", -9)), -1, "end_friend_vivian = Rival")
	check(VNP.eval_cond("flag:end_friend_dot>=4"), "ending: Dot's kindred line")
	var src := FileAccess.get_file_as_string("res://data/story/ending.vn")
	var parsed := VNP.parse(src)
	var labels: Dictionary = parsed.get("labels", {})
	for npc in ["dot", "benny", "ike", "june", "marisol", "gus", "vivian"]:
		for l in ["_f", "_kindred", "_close", "_friend"]:
			check(labels.has(npc + l), "ending.vn label %s%s" % [npc, l])
	eq((parsed.get("errors", []) as Array).size(), 0, "ending.vn parses clean %s" % str(parsed.get("errors", [])))

func save_load() -> void:
	fresh(5)
	GameState.add_friendship("ike", 27, "shopped")
	FR.chat("ike", "venue_thrift")   # -> heard a hint, chat_day 5
	GameState.add_rel("june", 5, "story:w3_june_creamer")
	GameState.add_rel("marisol", 2, "paid her asking price", "shop")
	var pts := GameState.friend_points("ike")
	var mp := GameState.friend_points("marisol")
	var heard: Array = FR.entry("ike").heard.duplicate()
	GameState.save_game(7)
	GameState.new_game()
	eq(GameState.friend_points("ike"), 0, "a new game starts at 0")
	check(GameState.load_game(7), "loads")
	eq(GameState.friend_points("ike"), pts, "warmth kept")
	eq(GameState.friend_points("marisol"), mp, "shopping steps kept apart (prel)")
	eq(GameState.rel("marisol"), 2, "and her rel")
	eq(FR.entry("ike").heard, heard, "heard hints kept")
	check(not FR.can_chat("ike"), "today's chat stays used")
	eq(FR.pending_tierup("june"), 2, "June's tier-up line still due")
	eq(typeof(FR.entry("ike").warm), TYPE_INT, "ints after JSON")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.SAVE_PATH % 7))

func old_saves() -> void:
	fresh(30)
	GameState.relationships = {"dot": 7, "benny": 4, "vivian": -2, "june": 5, "mabel": 3}
	var d := GameState._to_dict()
	d.erase("friendship")
	var fl := FileAccess.open(GameState.SAVE_PATH % 7, FileAccess.WRITE)
	fl.store_string(JSON.stringify(d))
	fl.close()
	GameState.new_game()
	ups.clear()
	check(GameState.load_game(7), "a pre-rw12 save loads")
	eq(GameState.friend_points("dot"), 140, "Dot's points from her int")
	eq(GameState.friend_tier("dot"), 2, "Friend")
	eq(GameState.friend_tier("benny"), 1, "Benny Friendly")
	eq(GameState.friend_tier("vivian"), -1, "Vivian still a rival")
	eq(GameState.friend_tier("june"), 2, "June a Friend (rel 5)")
	eq(GameState.friend_tier("gus"), 0, "Gus an acquaintance")
	eq(int(FR.entry("dot").best), 2, "Dot's tier counts as reached")
	eq(FR.pending_tierup("dot"), -9, "no tier-up line owed for what it already had")
	GameState.add_rel("dot", 1)
	eq(ups.size(), 0, "no celebration for a tier the save already had")
	eq(GameState.rel("mabel"), 3, "customer affinity kept")
	check(FR.can_chat("dot"), "chats start fresh")
	# the first cut of step 12 kept `bits`: they become warmth
	d = GameState._to_dict()
	d["friendship"]["ike"] = {"bits": 7, "best": 0, "tierup": -9, "chat_day": 3, "chat_i": 2, "last": "chat", "heard": ["ike_tools"], "hist": []}
	fl = FileAccess.open(GameState.SAVE_PATH % 7, FileAccess.WRITE)
	fl.store_string(JSON.stringify(d))
	fl.close()
	check(GameState.load_game(7), "a first-cut rw12 save loads")
	eq(FR.warmth("ike"), 7, "its bits are warmth now")
	check(not FR.entry("ike").has("bits"), "bits gone")
	check(FR.is_known("ike", FR.def("ike").likes[0]), "what it heard is kept")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.SAVE_PATH % 7))

# =============================================================================================
# Pacing: an average season
# =============================================================================================
## A middling player's story choices (the kind-but-not-perfect option, as read from the scripts; the
## cake stand won at June's table (enc_stand +2), the honest word about a fake at the Reyes sale):
## [day, npc, delta, script].
const AVG_STORY := [
	[1, "dot", 2, "ch1_intro"], [1, "benny", 2, "ch1_intro"], [1, "vivian", 1, "ch1_intro"],
	[2, "benny", 1, "w1_benny_swapline"],
	[9, "vivian", -1, "w2_vivian_offer"], [9, "dot", 1, "w2_vivian_offer"],
	[12, "dot", 1, "w2_dot_diner"],
	[15, "benny", 1, "w3_benny_hustle"],
	[17, "june", 1, "w3_june_creamer"],
	[20, "dot", 1, "w3_postcard"],
	[24, "marisol", 2, "ch1_end"],
	[29, "benny", 1, "w5_benny_trouble"],
	[32, "marisol", 2, "ch2_marisol_sale"], [32, "marisol", 1, "ch2_marisol_sale"],
	[38, "vivian", -1, "w6_vivian_june"], [38, "june", 1, "w6_vivian_june"], [38, "june", 2, "w6_vivian_june"],
	[44, "benny", 1, "w7_teapot_hunt"],
	[47, "ike", 3, "w7_ike_cart"],
	[52, "dot", 4, "ch2_end"],
	[58, "vivian", 4, "w9_vivian_truce"],
	[66, "benny", 2, "w10_benny_offer"],
	[72, "dot", 2, "w11_dot_letter"],
]

## Plays 84 days. routine "average": the econ sim's average day (the booth, the thrift unless it's
## picked over (about two days in seven), June on Mondays (and half the Thursdays, her top-up), the phone
## most evenings) plus Marisol's sale
## every other Friday and Gus's auction every other Saturday; taps about two chats in three; June gets a
## $60+ buy about half the Mondays; the side door at Marisol's half the time; asks Gus for tips once.
## routine "chat_only": every venue every day it's open, every chat tapped, no story, no shopping.
## Returns {npc: [day reached tier 0..4 or -1]} and the end tiers.
func season(routine: String) -> Dictionary:
	GameState.new_game()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1217
	var reached := {}
	for npc in FR.friends():
		reached[npc] = [-1, -1, -1, -1, -1]
	var story: Dictionary = {}
	for s in AVG_STORY:
		if not story.has(int(s[0])):
			story[int(s[0])] = []
		story[int(s[0])].append(s)
	GameState.flags["vivian_first"] = "polite"
	for d in range(1, 85):
		GameState.day = d
		var wd := GameState.weekday_index()
		var tap := (func(): return true) if routine == "chat_only" else (func(): return rng.randf() < 0.66)
		if routine == "average":
			for s in story.get(d, []):
				FR.add_rel(str(s[1]), int(s[2]), "story:" + str(s[3]))
				GameState.set_flag("beat_" + str(s[3]), true)
		var visits: Array = ["booth", "venue_online"]
		if routine == "chat_only" or rng.randf() < 0.72:
			visits.append("venue_thrift")
		if routine == "chat_only" or wd == 0 or (wd == 3 and rng.randf() < 0.5):
			visits.append("venue_antique")
		var wk := int((d - 1) / 7)
		if GameState.venue_open("estate") and (routine == "chat_only" or (wd == 4 and wk % 2 == 0)):
			visits.append("venue_estate")
		if GameState.venue_open("auction") and (routine == "chat_only" or (wd == 5 and wk % 2 == 1)):
			visits.append("venue_auction")
		for v in visits:
			match v:
				"venue_thrift":
					GameState.flags["p6_met_ike"] = true
					if routine == "average":
						FR.add_small("ike", "thrift", "shopped at Second Chances")
				"venue_antique":
					GameState.flags["p6_antique"] = {"met": true}
					if routine == "average" and rng.randf() < 0.5:
						FR.add_rel("june", 1, "a good buy at Albright's", "shop")
				"venue_estate":
					GameState.flags["p5_met_marisol_estate"] = true
					if routine == "average" and rng.randf() < 0.5:
						FR.add_rel("marisol", 1, "knocked at the side door", "shop")
				"venue_auction":
					if routine == "average" and not GameState.flags.has("p5_met_gus") and rng.randf() < 0.5:
						FR.add_rel("gus", 1, "asked Gus for tips")
					GameState.flags["p5_met_gus"] = true
			for npc in FR.friends_at(v):
				if tap.call():
					FR.chat(str(npc), v)
		for npc in FR.friends():
			var t := FR.tier(str(npc))
			for k in range(0, t + 1):
				if reached[npc][k] < 0:
					reached[npc][k] = d
	var end := {}
	for npc in FR.friends():
		end[npc] = FR.tier(str(npc))
	return {"reached": reached, "end": end}

func pacing() -> void:
	var avg := season("average")
	print("rw12 pacing (average season): day each tier is reached [Acq, Friendly, Friend, Close, Kindred]")
	for npc in FR.friends():
		print("  %-8s %s  -> %s (%d pts)" % [npc, str(avg.reached[npc]), FR.tier_name(str(npc), int(avg.end[npc])), FR.points(str(npc))])
	var kindred: Array = FR.friends().filter(func(n): return int(avg.end[n]) >= 4)
	check(kindred.size() >= 1 and kindred.size() <= 2, "one or two Kindred spirits by the end of the season (%s)" % str(kindred))
	for n in kindred:
		var kd := int(avg.reached[n][4])
		check(kd >= 57 and kd <= 84, "%s Kindred in weeks 9-12 (day %d)" % [n, kd])
	var at_friend: Array = FR.friends().filter(func(n): return int(avg.end[n]) >= 2)
	check(at_friend.size() >= 4, "most friends at Friend or closer by the end (%s)" % str(at_friend))
	for n in FR.friends():
		var fd := int(avg.reached[n][2])
		check(fd < 0 or fd >= 15, "%s: no one's a Friend in the first two weeks (day %d)" % [n, fd])
	var chat := season("chat_only")
	print("rw12 pacing (chat only, every chat every day, no story or shopping):")
	for npc in FR.friends():
		print("  %-8s %s  -> %s (%d pts)" % [npc, str(chat.reached[npc]), FR.tier_name(str(npc), int(chat.end[npc])), FR.points(str(npc))])
		check(int(chat.end[npc]) <= 1, "%s: chatting alone gets no further than Friendly" % npc)
