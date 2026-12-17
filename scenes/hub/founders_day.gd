extends RefCounted
## Rework step 11: Founders' Day, the town's birthday, and the Larkspur case by the Nest's front door.
##   const FD := preload("res://scenes/hub/founders_day.gd")
##
## When: the Sunday of week 11 (day FIRST_DAY = 77), and again every EVERY (84) days in continue mode
## (year 2 on day 161, ...: "next year's Founders' Day"). Dot gives notice on the Wednesday before
## (present_notice; a toast in later years). The day itself plays at the hub's first entry that day
## (present_day): the case card (founders_card.gd: the Larkspur pieces you hold always go in; pick up to
## SHOWCASE_MAX of your finest finds or complete sets for the showcase beside it), then the staged scene
## (data/story/rw11_founders.vn "day"), then the standing: hold(picks) ->
##   GameState.add_standing("exhibit", n, "founders_<year>")     n = score(): BASE_PTS + PIECE_PTS per
##        Larkspur piece shown + the showcase (FINE_PTS a fine piece, SET_PTS a complete set), up to CAP
##   GameState.add_standing("exhibit", WHOLE_PTS, MS.FULL_SET_KEY) when all five are in the case.
## The tier rises that night as ever (MS.refresh in end_day; Destination's scene and the Gazette's
## feature the next morning). The exhibition takes the morning (HOURS minutes of the clock).
##
## The whole set later: once you hold all five and they haven't been on show together, Dot offers to
## open the case on any Saturday or Sunday morning (whole_due / present_whole: "Open the case today" /
## "Next weekend"), in the season (the finale's vase on Saturday -> Sunday) and in continue mode. A set
## made whole on the season's last day is shown on the season's end morning before the epilogue
## (season_end.gd). Shown after the season ended, the morning after brings the short "the set is whole"
## epilogue once (late_due / play_late, ending.vn "late_whole"), then the end card again.

const MS := preload("res://autoload/mall_standing.gd")
const LK := preload("res://autoload/larkspur.gd")

const FIRST_DAY := MS.FOUNDERS_FIRST
const EVERY := MS.FOUNDERS_EVERY
## Dot's notice comes this many days before (the Wednesday).
const NOTICE_BEFORE := 4
const BASE_PTS := 4
const PIECE_PTS := 5
const FINE_PTS := 2
const PLAIN_PTS := 1
const SET_PTS := 4
## A fine piece for the showcase: worth at least this much.
const FINE_MIN := 150
const SHOWCASE_MAX := 3
const CANDIDATES := 5
const CAP := 30
const WHOLE_PTS := 16
const HOURS := 180

# =============================================================================================
# The calendar
# =============================================================================================
static func year_of(d := -1) -> int:
	if d < 0:
		d = GameState.day
	return 1 if d <= FIRST_DAY else (d - FIRST_DAY - 1) / EVERY + 2

static func day_of(y: int) -> int:
	return FIRST_DAY + (maxi(1, y) - 1) * EVERY

## The next Founders' Day on or after day d.
static func next_day(d := -1) -> int:
	if d < 0:
		d = GameState.day
	return day_of(year_of(d))

static func key(y: int) -> String:
	return "founders_%d" % y

static func done(y: int) -> bool:
	return GameState.flags.has("fd_done_%d" % y)

static func _blocked() -> bool:
	return bool(GameState.flags.get("game_over", false))

## Today is Founders' Day and it hasn't been held yet.
static func due_today() -> bool:
	var d := GameState.day
	return not _blocked() and d == next_day(d) and not done(year_of(d))

## Dot's notice: from the Wednesday before until the Saturday, once a year.
static func notice_due() -> bool:
	var d := GameState.day
	var fd := next_day(d)
	var y := year_of(d)
	return not _blocked() and fd - d <= NOTICE_BEFORE and fd - d >= 1 and not GameState.flags.has("fd_notice_%d" % y) and not done(y)

# =============================================================================================
# What goes in the case
# =============================================================================================
## The Larkspur pieces you hold (genuine, the registry's "yours"): always in the case.
static func larkspur_shown() -> Array:
	var out: Array = []
	for id in LK.PIECES:
		if LK.state(str(id)) == "yours":
			out.append(str(id))
	return out

static func _showable(it: Dictionary) -> bool:
	var id := str(it.get("id", ""))
	if id == "" or LK.is_piece(id) or GameState.is_keepsake(it) or bool(it.get("repro_known", false)):
		return false
	if str(ItemDB.get_def(id).get("set_id", "")) == "larkspur":
		return false
	return true

## The showcase's candidates, best first: complete sets in your stock, then your finest single pieces.
## Each {kind: "set"|"piece", ref: set id or uid, id: an item id for its art, name, value, pts}.
static func showcase_candidates(n := CANDIDATES) -> Array:
	var out: Array = []
	var in_sets := {}
	for sid in ItemDB.sets():
		if str(sid) == "larkspur":
			continue
		var pr: Dictionary = ItemDB.set_progress(str(sid))
		if not bool(pr.get("complete", false)):
			continue
		var ok := true
		for p in pr.owned:
			if LK.is_piece(str(p)):
				ok = false
		if not ok:
			continue
		for p in pr.uids:
			in_sets[str(pr.uids[p])] = true
		var sd: Dictionary = ItemDB.get_set(str(sid))
		out.append({"kind": "set", "ref": str(sid), "id": str((pr.owned as Array)[0]), "name": str(sd.get("name", sid)) + " (the set)",
			"value": int(pr.get("value_complete", 0)), "pts": SET_PTS})
	out.sort_custom(func(a, b): return int(a.value) > int(b.value))
	var pieces: Array = []
	for it in GameState.inventory:
		if not _showable(it) or in_sets.has(str(it.get("uid", ""))):
			continue
		var v := ItemDB.market_value(it)
		pieces.append({"kind": "piece", "ref": str(it.uid), "id": str(it.id), "name": ItemDB.display_name(it),
			"value": v, "pts": FINE_PTS if v >= FINE_MIN else PLAIN_PTS})
	pieces.sort_custom(func(a, b): return int(a.value) > int(b.value))
	out.append_array(pieces)
	return out.slice(0, n)

## The showcase a player who doesn't fuss would pick: the best few.
static func auto_picks() -> Array:
	return showcase_candidates().slice(0, SHOWCASE_MAX)

## Standing points for a showing: the base, each Larkspur piece in the case, the showcase; capped.
static func score(lark_n: int, picks: Array) -> int:
	var n := BASE_PTS + PIECE_PTS * mini(lark_n, 5)
	for p in picks.slice(0, SHOWCASE_MAX):
		n += int(p.get("pts", PLAIN_PTS))
	return mini(CAP, n)

## Holds this year's Founders' Day with this showcase (pure logic: sims and tests call it directly).
## Returns {year, points, lark, fine, sets, whole}.
static func hold(picks: Array) -> Dictionary:
	GameState.refresh_story_flags()
	var y := year_of()
	var lark := larkspur_shown()
	picks = picks.slice(0, SHOWCASE_MAX)
	var pts := score(lark.size(), picks)
	GameState.add_standing("exhibit", pts, key(y))
	var fine := 0
	var sets := 0
	var names: Array = []
	for p in picks:
		if str(p.get("kind", "")) == "set":
			sets += 1
		else:
			fine += 1
		names.append(str(p.get("name", "")))
	var f := GameState.flags
	f["fd_done_%d" % y] = pts
	f["fd_year"] = y
	f["fd_lark"] = lark.size()
	f["fd_fine"] = fine
	f["fd_set"] = sets
	f["fd_show"] = picks.size()
	f["fd_pts"] = pts
	f["fd_names"] = names
	var whole := lark.size() >= 5
	if whole:
		show_whole()
	return {"year": y, "points": pts, "lark": lark.size(), "fine": fine, "sets": sets, "whole": whole}

# =============================================================================================
# The whole set on show (any weekend after it's complete)
# =============================================================================================
static func whole_ready() -> bool:
	return not _blocked() and MS.pieces_held() >= 5 and not MS.has_exhibit(MS.FULL_SET_KEY)

## Dot's offer: a Saturday or Sunday morning with all five in hand and never shown together.
static func whole_due() -> bool:
	if not whole_ready() or due_today():
		return false
	if not (Palette.weekday_short(GameState.day) in ["Sat", "Sun"]):
		return false
	return int(GameState.flags.get("fd_whole_ask", -1)) != GameState.day

## The whole set in the case: Landmark's exhibition (MS.FULL_SET_KEY).
static func show_whole() -> void:
	GameState.add_standing("exhibit", WHOLE_PTS, MS.FULL_SET_KEY)
	GameState.flags["fd_whole_day"] = GameState.day

## The "set is whole" epilogue, once: the whole set went on show after the season's ending (which had
## fewer than five), and a night has passed (the Landmark scene, if earned, plays first).
static func late_due() -> bool:
	var f := GameState.flags
	if _blocked() or not bool(f.get("season_over", false)) or bool(f.get("late_ending_seen", false)):
		return false
	if not MS.has_exhibit(MS.FULL_SET_KEY) or int(f.get("end_pieces", 0)) >= 5:
		return false
	return GameState.day > int(f.get("fd_whole_day", 1 << 30))

# =============================================================================================
# At the hub
# =============================================================================================
static func present_notice() -> void:
	var y := year_of()
	GameState.flags["fd_notice_%d" % y] = GameState.day
	if y <= 1:
		await VN.play("rw11_founders", "notice")
	else:
		Toast.show_toast("Founders' Day is %s: Dot's clearing the case by the door. Your Larkspur pieces go in, and your best finds." % Palette.weekday(next_day()), "story", "sparkle", 6.0, "fd_notice")

static func present_day() -> void:
	var FC = load("res://scenes/hub/founders_card.gd")
	await Flourish.play("Founders' Day", "%s  ·  the town comes to the Nest" % Palette.weekday(GameState.day), 1.3)
	var picks: Array = await FC.present(showcase_candidates(), larkspur_shown())
	var r := hold(picks)
	await VN.play("rw11_founders", "day")
	if GameState.minutes_left_today() > 0:
		GameState.advance_time(mini(HOURS, GameState.minutes_left_today()))
	Toast.show_toast("Founders' Day: the Nest's name +%d%s" % [int(r.points) + (WHOLE_PTS if bool(r.whole) else 0), ("  ·  " + MS.next_hint()) if MS.next_hint() != "" else ""], "good", "sparkle", 6.0, "standing_news")
	if GameState.autosave_enabled:
		GameState.autosave("founders")

## Dot's weekend offer. auto: the season's end morning (no choice: she's already put them in).
static func present_whole(auto := false) -> bool:
	if auto:
		await VN.play("rw11_founders", "whole_auto")
	else:
		await VN.play("rw11_founders", "whole_offer")
		if not bool(GameState.flags.get("fd_whole_yes", false)):
			GameState.flags["fd_whole_ask"] = GameState.day
			return false
	GameState.flags.erase("fd_whole_yes")
	show_whole()
	if not auto and GameState.minutes_left_today() > 0:
		GameState.advance_time(mini(120, GameState.minutes_left_today()))
	Toast.show_toast("The whole Larkspur set on show: the Nest's name +%d%s" % [WHOLE_PTS, ("  ·  " + MS.next_hint()) if MS.next_hint() != "" else ""], "good", "sparkle", 6.0, "standing_news")
	if GameState.autosave_enabled:
		GameState.autosave("founders")
	return true

## The late epilogue (then the hub shows the end card: hub.gd _end_run("late")).
static func play_late() -> void:
	GameState.flags["late_ending_seen"] = GameState.day
	var SE = load("res://scenes/hub/season_end.gd")
	SE.prepare(true)
	await Flourish.play("The Set is Whole", "%s  ·  all five, home" % Palette.weekday(GameState.day), 1.3)
	await VN.play("ending", "late_whole")
