extends RefCounted
## Rework step 13: playing visits (static). The rules live in autoload/friendship.gd (FR); this plays them.
##   * A day visit (FriendChat's "Sit with Ike a while · 1 h" button on the chat slip): the scene for their
##     tier (data/story/rw13_visits.vn) or a one-line visit once those are seen, then the warmth
##     (FR.commit_visit) and an hour of the clock (GameState.advance_time), and a toast.
##   * The evening visit (the evening ledger's "This evening" buttons, hub.gd _night): after Dot's ledger,
##     the scene at their evening spot (flag fr_eve_spot says which, for scenes set in two places), the
##     warmth; the day then ends as usual (rent, Dot's minding, the next morning's events all unchanged).
##   const Visits := preload("res://scenes/hub/visits.gd")

const FR := preload("res://autoload/friendship.gd")
const SD := preload("res://scenes/hub/story_director.gd")
const SCRIPT := "rw13_visits"

## Why no evening visit tonight, at the hub's level: "" (you can), "over" (game over), "story" (a story
## scene has the evening: w12_eve), else FR.evening_block(): done / late / none.
static func evening_block() -> String:
	if GameState.flag("game_over"):
		return "over"
	if not SD.evening_beats().is_empty():
		return "story"
	return FR.evening_block()

## Tonight's choices for the evening ledger (empty when evening_block() isn't "").
static func evening_options() -> Array:
	if evening_block() != "":
		return []
	return FR.evening_options()

## The evening ledger's line when there's no visit to offer (or "" when there's nothing to say).
static func evening_note() -> String:
	match evening_block():
		"late":
			return "Too late to call on anyone tonight: folks turn in by eight. %s" % next_evening_text()
		"none":
			return "Nobody's expecting you tonight. %s" % next_evening_text()
		"story":
			return "Not tonight: you've somewhere to be."
	return ""

## "Tomorrow evening: pie with Dot at the diner." (the next night anyone's expecting you, within a week)
static func next_evening_text() -> String:
	for i in range(1, 8):
		var opts := FR.evening_options(GameState.day + i)
		if opts.is_empty():
			continue
		var names: Array = opts.map(func(o): return str(o.name))
		var when := "Tomorrow evening" if i == 1 else Palette.weekday(GameState.day + i) + " evening"
		if names.size() == 1:
			var lb := str(opts[0].label)
			return "%s: %s." % [when, lb.substr(0, 1).to_lower() + lb.substr(1)]
		return "%s: %s." % [when, " or ".join([", ".join(names.slice(0, names.size() - 1)), names[-1]])]
	return ""

## A day visit with npc at scene_key: plays it, books it, takes the hour. Returns FR.commit_visit's result
## plus the preview ({} when it couldn't happen).
static func play_day(npc: String, scene_key: String) -> Dictionary:
	var v := FR.visit_preview(npc, scene_key)
	if v.is_empty():
		return {}
	await _play(v)
	var r := FR.commit_visit(v)
	GameState.advance_time(FR.VISIT_MINS)
	var nm := FR.name_of(npc)
	var msg := "An hour with %s. %s" % [nm, "You're a little closer." if int(r.get("points", 0)) > 0 else "Good company."]
	Toast.show_toast(msg, "good", "people", 3.5, "visit")
	r.merge(v)
	return r

## The evening visit with npc (from the evening ledger). Plays it and books it; the caller ends the day.
static func play_evening(npc: String) -> Dictionary:
	var v := FR.visit_preview(npc, "", true)
	if v.is_empty():
		return {}
	GameState.flags["fr_eve_spot"] = str(v.spot)
	await _play(v)
	var r := FR.commit_visit(v)
	r.merge(v)
	return r

static func _play(v: Dictionary) -> void:
	if str(v.get("label", "")) != "":
		await VN.play(SCRIPT, str(v.label))
		return
	# a quiet visit: one line over their place
	var bg := str(v.get("bg", ""))
	if bg == "" and not bool(v.get("evening", false)):
		bg = {"booth": "mall_interior", "venue_thrift": "thrift_store", "venue_antique": "antique_store",
			"venue_estate": "estate_house", "venue_auction": "storage_facility"}.get(str(FR.spot(str(v.npc), str(v.spot)).get("venue", "")), "")
	VN.begin()
	if bg != "":
		VN.set_bg(bg, 0.5)
	VN.show_char(str(v.npc), "smile", "center")
	await VN.say("", str(v.quiet))
	await VN.finish()
