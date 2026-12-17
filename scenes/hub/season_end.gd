extends RefCounted
## Rework step 11: the season's end and what comes after it.
##   const SE := preload("res://scenes/hub/season_end.gd")
##
## The night of day 84 queues "season_end" (GameState.end_day). The hub (hub.gd _season_end):
##   1. a set made whole on the last weekend but never shown goes in the case first (FD.present_whole(true))
##   2. the standing is brought up to date (MS.refresh) and any tier scene still due plays now
##   3. prepare() sets the ending's flags; data/story/ending.vn plays:
##        the pieces and the finale (end_variant: complete | shared | shared_partial | close | modest),
##        then the mall by its standing (end_mall: sleepy | talked | destination | landmark),
##        then each friend's line by the mall's tier (end_tier; Vivian shares only with flag vivian_booth,
##        step 18's hook), then the coda.
##   4. the end card (end_card.gd "season"): Continue (a free-play year on the same save: flags.free_play,
##      rent stays at the week-12 level, missing pieces still findable, Founders' Day next year) or
##      Start over (a new season, from the title's name entry).
## The set made whole after the season (continue mode) plays ending.vn "late_whole" once
## (founders_day.gd late_due / play_late), then the end card "late".
## Old saves: a save past the season's end that never chose gets the choice again on load (on_load()).

const MS := preload("res://autoload/mall_standing.gd")
const LK := preload("res://autoload/larkspur.gd")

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

## Continue: the same save, a free-play year. Rent stays at the week-12 level (GameState.rent_for_week
## levels off after week 12), the chains and Vivian keep moving, Founders' Day comes round again.
static func continue_year() -> void:
	var f := GameState.flags
	f["free_play"] = true
	if not f.has("free_play_from"):
		f["free_play_from"] = GameState.day

## Start over: a brand-new season (the title's name entry signs the bequest again).
static func start_over() -> void:
	GameState.new_game()

## An old save loaded past the season's end that never made the choice (no free_play) and has no
## season_end waiting: it gets the ending and the choice again. Called by GameState.load_game.
static func on_load() -> void:
	var f := GameState.flags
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
