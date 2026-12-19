extends RefCounted
## Rework step 11: the season's end and what comes after it.
##   const SE := preload("res://scenes/hub/season_end.gd")
##
## The night of day 84 queues "season_end" (GameState.end_day). The hub (hub.gd _season_end), round 2
## one big moment, not four:
##   1. begin_end(): a set made whole but never shown goes in the case (FD.show_whole, no scene of its
##      own: the ending says Dot put them in this morning, flag end_case_today); the standing is brought
##      up to date (MS.refresh)
##   2. a Talked about / Destination scene still due plays as ever; a Landmark reached overnight is told
##      inside the ending instead of its own scene (fold_landmark: flag end_landmark_new)
##   3. prepare() sets the ending's flags; data/story/ending.vn plays:
##        the pieces and the finale (end_variant: complete | shared | shared_partial | close | modest),
##        then the mall by its standing (end_mall: sleepy | talked | destination | landmark),
##        then each friend's line by the mall's tier (end_tier; Vivian shares only with flag vivian_booth,
##        step 18's hook), and (rw12) a line more from each friend by your friendship
##        (end_friend_<npc> = GameState.friend_tier: Friend 2, Close friend 3, Kindred spirit 4), then the coda.
##   4. the end card (end_card.gd "season"): Continue (a free-play year on the same save: flags.free_play,
##      rent stays at the week-12 level, missing pieces still findable, Founders' Day next year) or
##      Start over (a new season, from the title's name entry).
## The set made whole after the season (continue mode) plays ending.vn "late_whole" once
## (founders_day.gd late_due / play_late), then the end card "late".
## Old saves: a save past the season's end that never chose gets the choice again on load (on_load()).

const MS := preload("res://autoload/mall_standing.gd")
const LK := preload("res://autoload/larkspur.gd")
const FD := preload("res://scenes/hub/founders_day.gd")

const VARIANTS := ["complete", "shared", "shared_partial", "close", "modest"]
const MALL := ["sleepy", "talked", "destination", "landmark"]

## The pieces-and-finale variant (the same reading the season ending always had).
static func variant() -> String:
	var n := LK.count_yours()
	var fr := str(GameState.flags.get("finale_result", ""))
	if n >= 5:
		return "shared" if fr == "ally_won" else "complete"
	if fr == "ally_won":
		return "shared_partial"
	if n >= 3:
		return "close"
	return "modest"

static func mall_key(t := -1) -> String:
	if t < 0:
		t = MS.tier()
	return MALL[clampi(t, 0, 3)]

## Sets the flags the ending reads (VN hook `call ending_state`; also the hub before it plays).
## late: the "set is whole" epilogue (the season's own figures stay as they were).
static func prepare(late := false) -> void:
	GameState.refresh_story_flags()
	var f := GameState.flags
	var t := MS.tier()
	var prefix := "late_" if late else "end_"
	f[prefix + "tier"] = t
	f[prefix + "mall"] = mall_key(t)
	f[prefix + "pieces"] = MS.pieces_held()
	f[prefix + "variant"] = variant()
	f[prefix + "day"] = GameState.day
	if not late:
		f["end_credited"] = MS.pieces_credited()
	# a piece or more came back by way of Vivian (her table, the sketchbook, the wager, the proof)
	# rw12: each friend's friendship tier, for the friends' lines (ending.vn: if flag:end_friend_ike>=3)
	for npc in load("res://autoload/friendship.gd").friends():
		f["end_friend_" + str(npc)] = GameState.friend_tier(str(npc))
	# rw21: Agnes Thorne's charger's home ("case" | "vivian" | "sold" | 0), and the masterworks restored
	f["end_cg"] = str(f.get("cg_to", "")) if str(f.get("cg_to", "")) != "" else 0
	f["end_mws"] = int(GameState.riverbank.get("mws", 0)) if typeof(GameState.riverbank) == TYPE_DICTIONARY else 0
	f["end_viv_help"] = 1 if int(GameState.stats.get("lk_cashless", 0)) > 0 or int(GameState.stats.get("lk_buybacks", 0)) > 0 else 0

## The verdict's second line on the end card: the mall by its standing.
static func mall_line(t := -1) -> String:
	if t < 0:
		t = MS.tier()
	return ["The Magpie's Nest is still a sleepy mall, but its lights are on and its regulars come back.",
		"People in Larkspur Falls are talking about the Nest again.",
		"The Magpie's Nest is a destination now: folks drive in from the next county.",
		"The Magpie's Nest is a Larkspur Falls landmark, with a brass plaque by the door."][clampi(t, 0, 3)]

static func in_free_play() -> bool:
	return bool(GameState.flags.get("free_play", false))

## The season's end morning, before any scene: the whole set into the case if it never went on show
## (the ending tells it), then the standing brought up to date (the night already raised it; showing the
## set this morning can raise it again).
static func begin_end() -> void:
	var f := GameState.flags
	f.erase("end_case_today")
	f.erase("end_landmark_new")
	if FD.whole_ready():
		FD.show_whole()
		f["end_case_today"] = 1
	MS.refresh()

## A Landmark reached overnight (or this morning) on the season's end: told inside the ending (its
## mall_landmark_news), so its own scene is marked as seen. True when folded.
static func fold_landmark() -> bool:
	if MS.scene_due() != 3:
		return false
	MS.mark_scene(3)
	GameState.flags["end_landmark_new"] = 1
	return true

## Start over's confirmation, in plain words: what's overwritten and what ends.
static func start_over_text() -> String:
	var t := "Starting over [b]replaces this save[/b] with a brand-new season from day one. This booth, its stock, your Larkspur pieces and the Mall Standing don't come with you."
	if in_free_play():
		t += " Your free-play year ends here too."
	return t + " This can't be undone."

## Continue: the same save, a free-play year. Rent stays at the week-12 level (GameState.rent_for_week
## levels off after week 12), the chains and Vivian keep moving, Founders' Day comes round again.
static func continue_year() -> void:
	var f := GameState.flags
	f["free_play"] = true
	if not f.has("free_play_from"):
		f["free_play_from"] = GameState.day
		# rw22: the free-play year's own figures start here (its card at the year's end: year_end.gd)
		load("res://scenes/hub/year_end.gd").snapshot()
		# rw22: the free-play year's perk points count sales from here (GameState.free_play_perk_points)
		f["fp_sold0"] = int(GameState.stats.get("sold_total", 0))

## Start over: a brand-new season (the title's name entry signs the bequest again).
static func start_over() -> void:
	GameState.new_game()

## An old save loaded past the season's end that never made the choice (no free_play) and has no
## season_end waiting: it gets the ending and the choice again. Called by GameState.load_game.
static func on_load() -> void:
	var f := GameState.flags
	# round 2: a save that ended its season before step 11 never noted how many pieces it ended with:
	# take what it holds now (so the late "set is whole" epilogue plays only if the set gets finished later)
	if bool(f.get("season_over", false)) and not f.has("end_pieces") and not bool(f.get("game_over", false)):
		var waiting := false
		for e in GameState.pending_events:
			if typeof(e) == TYPE_DICTIONARY and str(e.get("type", "")) == "season_end":
				waiting = true
		if not waiting:
			f["end_pieces"] = MS.pieces_held()
	# rw22: a free-play save from before step 22: the year's figures and the free-play perk points count from now
	if bool(f.get("free_play", false)):
		if not f.has("ye_snap"):
			load("res://scenes/hub/year_end.gd").snapshot()
		if not f.has("fp_sold0"):
			f["fp_sold0"] = int(GameState.stats.get("sold_total", 0))
		if not f.has("free_play_from"):
			f["free_play_from"] = maxi(GameState.SEASON_DAYS + 1, GameState.day - 1)
	if bool(f.get("game_over", false)) or bool(f.get("free_play", false)):
		return
	var over := bool(f.get("season_over", false))
	if not over and GameState.day <= GameState.SEASON_DAYS:
		return
	if not over:
		# (past day 84 without the flag: a save from before the season's end was flagged)
		f["season_over"] = true
	for e in GameState.pending_events:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("type", "")) == "season_end":
			return
	GameState.pending_events.append({"type": "season_end"})

## The calendar line for the planner and the office: "WEEK 3 of 12" in the season, then the free-play
## year's own count ("YEAR 2 · WEEK 1").
static func week_label(d := -1) -> String:
	if d < 0:
		d = GameState.day
	var w := (d - 1) / 7 + 1
	if d <= GameState.SEASON_DAYS:
		return "WEEK %d of 12" % w
	var y := (d - 1) / GameState.SEASON_DAYS + 1
	var wy := ((d - 1) % GameState.SEASON_DAYS) / 7 + 1
	return "YEAR %d · WEEK %d" % [y, wy]

## The short week name the top bar uses, for every other place that says the week (round 2: the
## Gazette chip said "WEEK 13" while the top bar said "Y2 · Week 1"): "Week 3", then "Y2 · Week 1".
static func week_name(d := -1) -> String:
	if d < 0:
		d = GameState.day
	if d <= GameState.SEASON_DAYS:
		return "Week %d" % ((d - 1) / 7 + 1)
	return "Y%d · Week %d" % [(d - 1) / GameState.SEASON_DAYS + 1, ((d - 1) % GameState.SEASON_DAYS) / 7 + 1]

## The same for a week number as GameState.week() counts them (1, 2, ... 13, ...).
static func week_name_of(wk: int) -> String:
	return week_name((maxi(1, wk) - 1) * 7 + 1)
