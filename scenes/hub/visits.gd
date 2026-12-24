extends RefCounted
## Rework step 13: playing visits (static). The rules live in autoload/friendship.gd (FR); this plays them.
##   * A day visit (FriendChat's "Sit with Ike a while · 1 h" button on the chat slip): the scene for their
##     tier (data/story/rw13_visits.vn) or a one-line visit once those are seen, then the warmth and the
##     friend's small turn (FR.commit_visit, FR.perk_*) and an hour of the clock (GameState.advance_time),
##     and a toast saying both.
##   * The evening visit (the evening ledger's "This evening" buttons, from four until six; hub.gd _night):
##     an evening with Dot shuts the booth from the minute you leave (flag fr_dot_eve_at: she can't mind
##     the till and eat pie with you), then Dot's ledger, the scene at their evening spot (flag
##     fr_eve_spot says which, for scenes set in two places), the warmth; the day then ends as usual
##     (rent, the next morning's events all unchanged; Dot's Sunday office sherry is only offered when the
##     till covers the rent, FR.evening_options).
##   * Rework step 14: a piece set aside for the friend you visit can be handed over at the end of the
##     visit (scenes/hub/set_aside.gd present(npc, true): asked first, "Give it now?", saying so if this
##     week's gift is already given; their reaction, warmth via FR.add), day or evening. gift_note(npc)
##     is the " · you'll bring her the ..." on the slip's visit note and the evening ledger's button. A
##     visit also says where a past gift lives now (GF.remembered: once per gift).
##   * Rework step 15: when the friend's next provenance chapter is ready and set at this spot (autoload/
##     chapters.gd), FR.visit_preview hands back the chapter instead (v.chapter, v.script): it plays from
##     data/story/rw15_chapters.vn (flag chap_eve = an evening), FR.commit_visit tells it (CH.complete: the
##     chapter's warmth on top, an object held or given), and its own toast says what came of it.
##     Round 2: a chapter is the whole visit (no gift asked, no past gift remembered after it: the story
##     has the last word), one toast says both; play_here plays a chapter in place (CH "chat" / "enter":
##     from the chat slip at the till, or on arriving), its own warmth and `mins` of the clock.
##   * Rework step 17: a friend who's come to a favour (autoload/favours.gd) offers it at the end of a day or
##     evening visit (not after a chapter: that's the whole visit), scenes/hub/favour_ui.gd tell().
##   const Visits := preload("res://scenes/hub/visits.gd")

const FR := preload("res://autoload/friendship.gd")
const SD := preload("res://scenes/hub/story_director.gd")
const SCRIPT := "rw13_visits"
const SetAside := preload("res://scenes/hub/set_aside.gd")
const GF := preload("res://autoload/gifts.gd")
const CH := preload("res://autoload/chapters.gd")

## rw14: " · the Shell Cameo Pendant's waiting for her" for the visit's note ("" if nothing's set aside), and
## a warning when this week's gift is already given. "" once they've had one today: a visit won't offer another.
static func gift_note(npc: String, short := false) -> String:
	var it := GF.waiting_for(npc)
	if it.is_empty() or GF.friend_block(npc) != "" or int(FR.entry(npc).get("gift_day", -1)) == GameState.day:
		return ""
	if short:
		return " · your gift for %s goes too" % SetAside._obj(npc)
	var t := " · you can give %s the %s" % [SetAside._obj(npc), str(ItemDB.get_def(str(it.id)).get("name", "piece"))]
	if GF.week_used(npc):
		t += " (this week's gift is given)"
	return t

## Why no evening visit tonight, at the hub's level: "" (you can), "over" (game over), "story" (a story
## scene has the evening: w12_eve), else FR.evening_block(): done / early / late / rent / none.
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
	var who: Array = FR.evening_options().map(func(o): return str(o.name))
	match evening_block():
		"early":
			var are := ("%s is" % who[0]) if who.size() == 1 else ("%s and %s are" % [", ".join(who.slice(0, who.size() - 1)), who[-1]])
			return "%s expecting you this evening. Evening visits are from four until six." % are
		"late":
			return "Too late to call on %s tonight: evening visits set off by six. %s" % [" or ".join(who) if not who.is_empty() else "anyone", next_evening_text()]
		"none":
			return "Nobody's expecting you tonight. %s" % next_evening_text()
		"rent":
			return "Dot's doing the rent sums tonight. The sherry waits for a Sunday the till covers it. %s" % next_evening_text()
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
	var held: bool = GameState.begin_scene()
	await _play(v)
	var r := FR.commit_visit(v)
	var g: Dictionary = {}
	if str(v.get("chapter", "")) == "":
		await _remember(npc)
		# rw14: you brought something along (asked first)
		g = await SetAside.present(npc, true)
		# rw17: a favour they've come to offer (the friendship's reached it): at the end of the hour
		r["favour"] = await _favour(npc, scene_key, "")
	GameState.advance_time(FR.VISIT_MINS)
	GameState.end_scene(held)
	var nm := FR.name_of(npc)
	var msg := "An hour with %s. %s" % [nm, "You're a little closer." if int(r.get("points", 0)) > 0 else "Good company."]
	var pk := str(v.get("perk", ""))
	if pk != "":
		msg += " " + pk.substr(0, 1).to_upper() + pk.substr(1) + "."
	if not chapter_toast(r, msg):
		Toast.show_toast(msg, "good", "people", 4.5, "visit")
	r.merge(v)
	r["gift"] = g
	return r

## rw15 round 2: a chapter told in place (CH "chat": the chat slip's "Something's on Ike's mind" where
## there's no time to sit, Ike at the till; "enter": as you arrive; rw16 "after": once the sale's over,
## the auction's wrap-up calls play_after). Its own warmth (CH.complete, FR.add),
## its own minutes of the clock, one toast. Returns {ch, chapter, npc, ...} ({} if none was ready).
static func play_here(npc: String, scene_key: String, way := "chat") -> Dictionary:
	var ch: Dictionary = {}
	match way:
		"chat":
			ch = CH.in_place(npc, scene_key)
		"after":
			ch = CH.after_here(scene_key).get("ch", {})
		_:
			ch = CH.entering(scene_key).get("ch", {})
	if ch.is_empty() or CH.npc_of(str(ch.id)) != npc:
		return {}
	var m := CH.mins_now(ch)
	var v := {"npc": npc, "name": FR.name_of(npc), "evening": false, "spot": FR.spot_key(npc), "chapter": str(ch.id),
		"label": str(ch.get("label", "")), "script": str(ch.get("script", CH.SCRIPT)), "title": str(ch.get("title", "")), "way": way}
	var held: bool = GameState.begin_scene()
	await _play(v)
	var c := CH.complete(npc, str(ch.id))
	GameState.advance_time(m)
	GameState.end_scene(held)
	var r := {"ch": c, "points": int(c.get("warm", 0)), "tier": int(c.get("tier", FR.tier(npc))), "up": bool(c.get("up", false))}
	var hrs := m / 60.0
	var lead := "%s with %s." % ["An hour" if m == 60 else ("%d minutes" % m if hrs < 1.0 else "%s hours" % str(snappedf(hrs, 0.5))), FR.name_of(npc)]
	if m <= 0:
		lead = "The evening with %s." % FR.name_of(npc)
	chapter_toast(r, lead)
	r.merge(v)
	return r

## rw16: the after-the-sale hook (the auction's wrap-up, before the haul): plays the chapter waiting for the
## end of the sale here, if any. Returns play_here's result ({} if none).
static func play_after(scene_key: String) -> Dictionary:
	var a := CH.after_here(scene_key)
	if a.is_empty():
		return {}
	return await play_here(str(a.npc), scene_key, "after")

## Setting off for the evening with npc (before the clock runs on): with Dot, the booth shuts from now
## (she's at the diner or in the office with you, not at the till).
static func set_off(npc: String) -> void:
	if npc == "dot":
		GameState.dot_catch_up(true)
		GameState.flags["fr_dot_eve_at"] = GameState.day * 1440 + GameState.minute
		var why := "Out for the evening with you"
		for o in FR.evening_options():
			if str(o.npc) == "dot":
				why = str(o.get("away", why))
		GameState.flags["fr_dot_eve_why"] = why

## The evening visit with npc (from the evening ledger). Plays it and books it; the caller ends the day.
static func play_evening(npc: String) -> Dictionary:
	var v := FR.visit_preview(npc, "", true)
	if v.is_empty():
		return {}
	GameState.flags["fr_eve_spot"] = str(v.spot)
	await _play(v)
	var r := FR.commit_visit(v)
	r["gift"] = {}
	if str(v.get("chapter", "")) == "":
		await _remember(npc)
		r["gift"] = await SetAside.present(npc, true)
		r["favour"] = await _favour(npc, "", str(v.get("bg", "")))
	chapter_toast(r)
	r.merge(v)
	return r

## rw15: a chapter told: its own toast (the story star), saying what came of it; `lead` (the visit's own
## words) goes in front so one toast says both (the notebook clears it when it opens). False when there
## was no chapter.
static func chapter_toast(r: Dictionary, lead := "") -> bool:
	var c: Dictionary = r.get("ch", {})
	if c.is_empty() or str(c.get("toast", "")) == "":
		return false
	Toast.clear_key("visit", true)
	Toast.show_toast((lead + " " if lead != "" else "") + str(c.toast), "story", "star", 5.5, "chapter")
	return true

## rw17: their favour, if they've one to offer now (scenes/hub/favour_ui.gd: the scene, then a toast). Not on
## a big story day; a chapter is the whole visit, so the favour waits for the next one. Returns the level.
static func _favour(npc: String, scene_key: String, bg: String) -> int:
	var FV = load("res://autoload/favours.gd")
	if int(FV.pending(npc)) <= 0 or not FV.story_quiet():
		return 0
	return await load("res://scenes/hub/favour_ui.gd").tell(npc, scene_key, bg)

## rw14: a past gift, where it lives now (once per gift, the oldest first).
static func _remember(npc: String) -> void:
	var m := GF.remembered(npc)
	if m.is_empty():
		return
	GF.mark_remembered(npc, int(m.i))
	VN.begin()
	VN.show_char(npc, "smile", "center")
	await VN.say("", str(m.text))
	await VN.finish()

static func _play(v: Dictionary) -> void:
	# rw15: a chapter of their story (data/story/rw15_chapters.vn): its choice flags cleared first, its scene
	# flags set (chap_eve, chap_spot, what became of the object: chi_*), and cleared after
	if str(v.get("chapter", "")) != "":
		CH.prep(str(v.get("npc", "")), CH.find(str(v.chapter)), bool(v.get("evening", false)), str(v.get("spot", "")))
		await VN.play(str(v.get("script", CH.SCRIPT)), str(v.label))
		CH.unprep()
		return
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
