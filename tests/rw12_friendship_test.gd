extends "res://tools/test_base.gd"
## Rework step 12: visible friendship tiers (autoload/friendship.gd, data/people.json).
## - tiers from points (10 points = one old rel step): rival band < 0, Acquaintance 0, Friendly 20,
##   Friend 50, Close friend 100, Kindred spirit 160
## - the old scale keeps working: rel() is still the whole steps, add_rel(npc, d) is d * 10 points (VN
##   `rel` too), direct writes to relationships move the points; June's / Marisol's >= 5 perks are the
##   Friend tier, and points from chats count toward them
## - the daily chat: once a day per person, only where they are (and on their days), small points,
##   tier-up line first, hints heard in turn, rotating small talk
## - tier-up: the signal, the toast text, FriendChat's toast record, the line on the next encounter, no
##   second toast after falling back and climbing again
## - hints: known when heard, or once you're a tier past them; bio lines fill in by tier
## - Vivian's rival band (and "On the outs" for the others)
## - the ending's friend lines read end_friend_<npc> (and VN `friend:<npc>`)
## - save/load; an old save (no friendship) derives points from its ints, without toasting

const FR := preload("res://autoload/friendship.gd")
const AData := preload("res://scenes/venues/antique_store/antique_data.gd")
const EData := preload("res://scenes/venues/estate/estate_data.gd")
const SE := preload("res://scenes/hub/season_end.gd")
const VNP := preload("res://vn/vn_parser.gd")

var ups: Array = []

func run() -> void:
	GameState.friendship_tier_up.connect(func(n, t): ups.append([n, t]))
	data_ok()
	tiers()
	old_scale()
	daily_chat()
	tier_up()
	hints_by_tier()
	rival()
	ending_hook()
	save_load()
	old_saves()

func fresh(d := 1) -> void:
	GameState.new_game()
	GameState.day = d
	ups.clear()

func data_ok() -> void:
	var order := FR.friends()
	eq(order.size(), 7, "seven main friends")
	for npc in ["dot", "benny", "vivian", "gus", "marisol", "ike", "june"]:
		check(order.has(npc), "%s has a page" % npc)
		var d := FR.def(npc)
		check(not d.get("where", []).is_empty(), "%s: where to find them" % npc)
		check(d.get("likes", []).size() >= 3 and d.get("mentions", []).size() >= 3, "%s: likes and mentions" % npc)
		check(d.get("bio", []).size() >= 4, "%s: a bio that fills in" % npc)
		for t in [1, 2, 3, 4]:
			check(str(d.get("tierup", {}).get(str(t), "")) != "", "%s: a tier-up line for tier %d" % [npc, t])
		for h in d.get("likes", []):
			# step 14's gift tastes need something to match on
			check(h.has("cats") or h.has("makers") or h.has("items") or h.has("sets"), "%s like %s is matchable" % [npc, h.id])
		check(ResourceLoader.exists("res://art/characters/%s/smile.svg" % npc), "%s: portrait" % npc)

func tiers() -> void:
	fresh()
	eq(FR.tier_of(-1), -1, "below 0: the rival band")
	eq(FR.tier_of(0), 0, "0: Acquaintance")
	eq(FR.tier_of(19), 0, "19: still Acquaintance")
	eq(FR.tier_of(20), 1, "20: Friendly")
	eq(FR.tier_of(49), 1, "49: Friendly")
	eq(FR.tier_of(50), 2, "50: Friend")
	eq(FR.tier_of(100), 3, "100: Close friend")
	eq(FR.tier_of(160), 4, "160: Kindred spirit")
	eq(FR.tier_of(999), 4, "no tier past Kindred spirit")
	eq(FR.tier_name("ike", 2), "Friend", "tier names")
	eq(FR.tier_name("ike", 4), "Kindred spirit", "top tier name")
	GameState.add_friendship("ike", 7, "test")
	eq(GameState.friend_points("ike"), 7, "7 points")
	eq(GameState.rel("ike"), 0, "7 points is no whole rel step yet")
	GameState.add_friendship("ike", 7, "test")
	eq(GameState.friend_points("ike"), 14, "14 points")
	eq(GameState.rel("ike"), 1, "14 points: rel 1")
	GameState.add_friendship("ike", -20, "test")
	eq(GameState.friend_points("ike"), -6, "points can go below zero")
	eq(GameState.rel("ike"), -1, "rel floors (-6 points = rel -1)")
	eq(GameState.friend_tier("ike"), -1, "the band below Acquaintance")
	eq(FR.history("ike").size(), 3, "history kept")
	eq(str(FR.history("ike")[0].why), "test", "with its reason")
	# progress through a tier
	fresh()
	GameState.add_friendship("june", 35, "")
	check(absf(FR.progress("june") - 0.5) < 0.01, "35 points: halfway through Friendly (%.2f)" % FR.progress("june"))
	eq(FR.next_at("june"), 50, "next tier at 50")

func old_scale() -> void:
	fresh()
	# add_rel on a main friend is 10 points; customers stay plain ints
	GameState.add_rel("june", 3)
	eq(GameState.friend_points("june"), 30, "add_rel(june, 3) = 30 points")
	eq(GameState.rel("june"), 3, "rel() unchanged in meaning")
	GameState.add_rel("mabel", 2)
	eq(GameState.rel("mabel"), 2, "a customer's affinity is untouched")
	check(not GameState.friendship.has("mabel"), "customers get no friendship entry")
	# direct writes (presets, shot scripts) move the points
	GameState.relationships["marisol"] = 6
	eq(GameState.friend_points("marisol"), 60, "relationships[marisol] = 6 -> 60 points")
	eq(GameState.friend_tier("marisol"), 2, "Friend")
	# June's and Marisol's >= 5 perks are the Friend tier
	for npc in ["june", "marisol"]:
		for r in [3, 4, 5, 6, 9]:
			GameState.relationships[npc] = r
			check((GameState.friend_tier(npc) >= 2) == (GameState.rel(npc) >= 5), "%s rel %d: Friend tier <-> rel >= 5" % [npc, r])
	GameState.relationships["june"] = 4
	var p4 := AData.patience()
	GameState.relationships["june"] = 5
	eq(AData.patience(), p4 + 1, "June's extra patience at rel 5 (Friend)")
	# points from chats count toward it: 4 + 3 chats' points
	fresh()
	GameState.relationships["june"] = 4
	var base := AData.patience()
	var e := {"price": 100, "attached": false}
	var fl := EData.item_floor(e)
	for d in range(2, 6):
		GameState.day = d
		FR.chat("june", "venue_antique")
	check(GameState.friend_points("june") >= 50, "chats carried June over 50 (%d)" % GameState.friend_points("june"))
	eq(AData.patience(), base + 1, "the old >= 5 perk follows the chats")
	GameState.relationships["marisol"] = 4
	GameState.add_friendship("marisol", 10, "")
	check(EData.item_floor(e) < fl, "Marisol's floor drops at Friend")
	# the VN `rel` command goes through friendship (with its script in the history)
	fresh()
	var VNs = VN
	VNs.current_script = "w2_dot_diner"
	VNs._exec_effect({"t": "rel", "id": "dot", "delta": 2})
	eq(GameState.friend_points("dot"), 20, "VN rel dot+2 = 20 points")
	eq(str(FR.history("dot")[-1].why), "story:w2_dot_diner", "story history names the scene")
	eq(FR.why_label(FR.history("dot")[-1]), "a good talk", "and reads as a good talk")
	check(VNP.eval_cond("rel:dot>=2"), "rel:dot>=2 still true in VN conditions")
	check(VNP.eval_cond("friend:dot>=1"), "friend:dot>=1 (Friendly)")
	VNs.current_script = ""

func daily_chat() -> void:
	fresh(2)   # a Tuesday
	check(FR.friends_at("venue_thrift").has("ike"), "Ike is at the thrift")
	check(FR.friends_at("booth").has("dot"), "Dot is at the booth")
	check(not FR.friends_at("venue_thrift").has("dot"), "Dot isn't at the thrift")
	check(not FR.friends_at("venue_auction").has("gus"), "no Gus on a Tuesday")
	GameState.day = 3   # Wednesday
	check(FR.friends_at("venue_auction").has("gus"), "Gus on auction day")
	check(not FR.friends_at("venue_auction").has("vivian"), "Vivian not before you've met her")
	GameState.set_flag("met_vivian", 1)
	check(FR.friends_at("venue_auction").has("vivian"), "Vivian at the auction once met")
	check(not FR.friends_at("hub").has("dot"), "nobody chats on the hub")
	GameState.day = 2
	var c := FR.chat("ike", "venue_thrift")
	check(not c.is_empty(), "a chat")
	check(str(c.text) != "", "with a line")
	eq(int(c.points), 4, "Ike's chat is worth 4 points")
	eq(GameState.friend_points("ike"), 4, "points booked")
	check(FR.chat("ike", "venue_thrift").is_empty(), "once a day")
	check(not FR.friends_at("venue_thrift").has("ike"), "no second chat today")
	GameState.add_friendship("ike", 0, "")
	var texts := {}
	var kinds := []
	for d in range(3, 12):
		GameState.day = d
		var cc := FR.chat("ike", "venue_thrift")
		check(not cc.is_empty(), "a chat on day %d" % d)
		texts[str(cc.text)] = true
		kinds.append(str(cc.kind))
	check(texts.size() >= 5, "the lines rotate (%d different in 9 days)" % texts.size())
	check(kinds.has("chat") and kinds.has("hint"), "small talk and hints (%s)" % str(kinds))
	for i in kinds.size() - 1:
		check(not (kinds[i] == "hint" and kinds[i + 1] == "hint"), "never two hints running")
	eq(FR.history("ike")[-1].why, "chat:venue_thrift", "a chat in the history")
	eq(FR.why_label(FR.history("ike")[-1]), "a chat", "reads as a chat")
	# the thrift's checkout once a day is half a step for Ike
	var dc := FR.def("dot")
	eq(int(dc.get("chat_pts", 0)), 3, "Dot's daily chat is smaller (you see her every day)")

func tier_up() -> void:
	fresh(2)
	var fc = GameState.friend_chat()
	check(fc != null, "FriendChat is installed")
	var n0: int = fc.toasts.size() if fc else 0
	GameState.add_friendship("ike", 19, "")
	eq(ups.size(), 0, "no tier-up below 20")
	GameState.add_friendship("ike", 1, "")
	eq(ups.size(), 1, "Friendly at 20")
	eq(ups[0], ["ike", 1], "the event names Ike and the tier")
	eq(FR.toast_text("ike", 2), "Ike: you're Friends now", "toast wording")
	eq(FR.toast_text("ike", 1), "Ike: you're on friendly terms now", "toast wording (Friendly)")
	if fc:
		eq(fc.toasts.size(), n0 + 1, "FriendChat toasted it")
		eq(str(fc.toasts[-1].text), "Ike: you're on friendly terms now", "the toast text")
	eq(FR.pending_tierup("ike"), 1, "a tier-up line waits for the next encounter")
	var c := FR.chat("ike", "venue_thrift")
	eq(str(c.kind), "tierup", "the next chat is the tier-up line")
	eq(str(c.text), str(FR.def("ike").tierup["1"]), "Ike's Friendly line")
	eq(FR.pending_tierup("ike"), -9, "said once")
	GameState.day = 3
	check(str(FR.chat("ike", "venue_thrift").kind) != "tierup", "not again")
	# a jump of two tiers at once: one event, for the tier reached
	ups.clear()
	GameState.add_friendship("ike", 80, "")
	eq(ups.size(), 1, "one event for a jump")
	eq(int(ups[0][1]), 3, "Close friend")
	# falling back and climbing again doesn't toast twice
	ups.clear()
	GameState.add_friendship("ike", -30, "")
	eq(GameState.friend_tier("ike"), 2, "back to Friend")
	GameState.add_friendship("ike", 30, "")
	eq(GameState.friend_tier("ike"), 3, "Close friend again")
	eq(ups.size(), 0, "no second toast")
	# a preset's tiers aren't news
	GameState.load_preset("midgame")
	ups.clear()
	GameState.add_rel("dot", 1)
	eq(ups.size(), 0, "the midgame preset's Dot (rel 6 -> 7) doesn't toast Friend")
	eq(GameState.friend_tier("dot"), 2, "Dot is a Friend in the midgame preset")

func hints_by_tier() -> void:
	fresh(2)
	var likes := FR.hints("ike", "likes")
	eq(likes.filter(func(h): return h.known).size(), 0, "nothing known before talking")
	eq(FR.bio("ike").size(), 1, "one bio line at Acquaintance")
	var c := FR.chat("ike", "venue_thrift")
	eq(str(c.kind), "hint", "first chat: a hint")
	eq(str(c.hint_id), "ike_tools", "the tier-0 like first")
	check(FR.is_known("ike", FR.def("ike").likes[0]), "now written in")
	eq(FR.known_hints("ike", "likes").size(), 1, "one like known")
	# a tier-1 hint isn't said at tier 0
	for d in range(3, 9):
		GameState.day = d
		var cc := FR.chat("ike", "venue_thrift")
		if str(cc.kind) == "hint":
			check(int(_hint_tier("ike", str(cc.hint_id))) <= GameState.friend_tier("ike"), "hints only at or below the tier (%s)" % cc.hint_id)
	# reaching Friend writes in what Friendly would have taught (a tier past it), and its bio lines
	fresh(2)
	GameState.add_friendship("ike", 55, "")
	eq(GameState.friend_tier("ike"), 2, "Friend")
	for h in FR.hints("ike", "likes") + FR.hints("ike", "mentions"):
		if int(h.tier) < 2:
			check(h.known, "%s known a tier past it" % h.id)
		else:
			check(not h.known, "%s not known yet (tier %d, unheard)" % [h.id, int(h.tier)])
	eq(FR.bio("ike").size(), 3, "three bio lines at Friend")
	var cc := FR.chat("ike", "venue_thrift")   # the tier-up line first
	eq(str(cc.kind), "tierup", "tier-up line first")
	GameState.day = 3
	cc = FR.chat("ike", "venue_thrift")
	eq(str(cc.kind), "hint", "then a Friend-tier hint")
	eq(_hint_tier("ike", str(cc.hint_id)), 2, "at tier 2")
	check(FR.is_known("ike", _hint("ike", str(cc.hint_id))), "known once heard")

func _hint(npc: String, id: String) -> Dictionary:
	for k in ["likes", "mentions"]:
		for h in FR.def(npc).get(k, []):
			if str(h.id) == id:
				return h
	return {}

func _hint_tier(npc: String, id: String) -> int:
	return int(_hint(npc, id).get("tier", -1))

func rival() -> void:
	GameState.load_preset("midgame")
	GameState.day = 3
	ups.clear()
	eq(GameState.rel("vivian"), -2, "Vivian starts at -2 in the midgame preset")
	eq(GameState.friend_points("vivian"), -20, "-20 points")
	eq(GameState.friend_tier("vivian"), -1, "the rival band")
	eq(GameState.friend_tier_name("vivian"), "Rival", "named Rival")
	eq(FR.bio("vivian").size(), 2, "her rival line and the basics")
	var c := FR.chat("vivian", "venue_auction")
	check(FR.def("vivian").chat.rival.has(str(c.text)) or str(c.kind) == "hint", "a rival's line (%s)" % c.text)
	eq(GameState.friend_points("vivian"), -17, "a chat with a rival: 3 points")
	GameState.add_rel("vivian", 2, "won the dealer's wager")
	eq(GameState.friend_tier("vivian"), 0, "out of the rival band")
	eq(ups.size(), 1, "a tier-up event")
	eq(FR.toast_text("vivian", 0), "Vivian: not rivals any more", "the toast")
	GameState.day = 4
	var c2 := FR.chat("vivian", "venue_auction")
	eq(str(c2.text), str(FR.def("vivian").tierup["0"]), "her line on leaving the rival band")
	# anyone else below zero is On the outs
	GameState.relationships["benny"] = -1
	eq(GameState.friend_tier_name("benny"), "On the outs", "Benny below zero")

func ending_hook() -> void:
	fresh(84)
	GameState.relationships["ike"] = 11   # Close friend
	GameState.relationships["june"] = 6   # Friend
	GameState.relationships["dot"] = 1
	SE.prepare()
	eq(int(GameState.flags.get("end_friend_ike", -9)), 3, "end_friend_ike = Close friend")
	eq(int(GameState.flags.get("end_friend_june", -9)), 2, "end_friend_june = Friend")
	eq(int(GameState.flags.get("end_friend_dot", -9)), 0, "end_friend_dot = Acquaintance")
	check(VNP.eval_cond("flag:end_friend_ike>=3"), "ending: Ike's close-friend line")
	check(not VNP.eval_cond("flag:end_friend_june>=3") and VNP.eval_cond("flag:end_friend_june>=2"), "ending: June's friend line")
	var src := FileAccess.get_file_as_string("res://data/story/ending.vn")
	var parsed := VNP.parse(src)
	var labels: Dictionary = parsed.get("labels", {})
	for l in ["dot_f", "dot_close", "dot_friend", "ike_f", "ike_close", "ike_friend", "june_f", "june_close", "june_friend"]:
		check(labels.has(l), "ending.vn label %s" % l)
	eq((parsed.get("errors", []) as Array).size(), 0, "ending.vn parses clean %s" % str(parsed.get("errors", [])))

func save_load() -> void:
	GameState.autosave_enabled = false
	fresh(5)
	GameState.add_friendship("ike", 27, "shopped")
	FR.chat("ike", "venue_thrift")   # -> heard a hint, chat_day 5
	GameState.add_friendship("june", 52, "")
	var pts := GameState.friend_points("ike")
	var heard: Array = FR.entry("ike").heard.duplicate()
	GameState.save_game(7)
	GameState.new_game()
	eq(GameState.friend_points("ike"), 0, "a new game starts at 0")
	check(GameState.load_game(7), "loads")
	eq(GameState.friend_points("ike"), pts, "points kept (with the bits past whole steps)")
	eq(FR.entry("ike").heard, heard, "heard hints kept")
	eq(FR.history("ike").size(), 2, "history kept")
	check(not FR.can_chat("ike"), "today's chat stays used")
	eq(FR.pending_tierup("june"), 2, "June's tier-up line still due")
	eq(typeof(FR.entry("ike").bits), TYPE_INT, "ints after JSON")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.SAVE_PATH % 7))

func old_saves() -> void:
	GameState.autosave_enabled = false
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
	eq(GameState.friend_points("dot"), 70, "Dot's points from her int")
	eq(GameState.friend_tier("dot"), 2, "Friend")
	eq(GameState.friend_tier("benny"), 1, "Benny Friendly")
	eq(GameState.friend_tier("vivian"), -1, "Vivian still a rival")
	eq(GameState.friend_tier("june"), 2, "June a Friend (rel 5)")
	eq(GameState.friend_tier("gus"), 0, "Gus an acquaintance")
	eq(int(FR.entry("dot").best), 2, "Dot's tier counts as reached")
	eq(FR.pending_tierup("dot"), -9, "no tier-up line owed for what it already had")
	GameState.add_rel("dot", 1)
	eq(ups.size(), 0, "no toast for a tier the save already had")
	eq(GameState.rel("mabel"), 3, "customer affinity kept")
	check(FR.can_chat("dot"), "chats start fresh")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.SAVE_PATH % 7))
	GameState.autosave_enabled = true
