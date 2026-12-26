extends RefCounted
## Story scheduling (P8). Beats live in res://data/story/beats.json:
##   {id, script, day, [until], [when:"morning"|"arrival"], [at:"booth"|"antique"|...], [if:"<VN condition>"],
##    [chapter:int], [title:"Chapter 2", subtitle:"Scattered Pieces"], [teaser:"Dot wants a word"]}
## A beat plays once (flag "beat_<id>"). Morning beats play at the hub when today >= day (and <= until,
## default day + 2 so a missed beat still catches up). Arrival beats play when the player sets off for
## `at` between day..until; on `until` they fall back to playing in the morning.
##   const SD := preload("res://scenes/hub/story_director.gd")
##   for b in SD.morning_beats(): await SD.play(b)

const BEATS_PATH := "res://data/story/beats.json"
static var _beats: Array = []

static func beats() -> Array:
	if _beats.is_empty():
		var f := FileAccess.open(BEATS_PATH, FileAccess.READ)
		if f:
			var d = JSON.parse_string(f.get_as_text())
			if typeof(d) == TYPE_DICTIONARY:
				_beats = d.get("beats", [])
	return _beats

static func seen(b: Dictionary) -> bool:
	var v = GameState.flag("beat_" + str(b.id))
	return VNParser._truthy(v)

static func _cond_ok(b: Dictionary) -> bool:
	GameState.refresh_story_flags()
	var c := str(b.get("if", ""))
	if c == "":
		return true
	for part in c.split("&&"):
		if not VNParser.eval_cond(part.strip_edges()):
			return false
	return true

static func _until(b: Dictionary) -> int:
	return int(b.get("until", int(b.day) + 2))

static func morning_beats() -> Array:
	var out: Array = []
	if GameState.flag("game_over"):
		return out
	for b in beats():
		if seen(b):
			continue
		var d := GameState.day
		var when := str(b.get("when", "morning"))
		if d < int(b.day) or d > _until(b):
			continue
		if when == "arrival" and d < _until(b):
			continue
		if when == "evening":
			continue
		if not _cond_ok(b):
			continue
		out.append(b)
	return out

static func evening_beats() -> Array:
	var out: Array = []
	for b in beats():
		if seen(b) or str(b.get("when", "")) != "evening":
			continue
		if GameState.day < int(b.day) or GameState.day > _until(b):
			continue
		if _cond_ok(b):
			out.append(b)
	return out

static func arrival_beat(place: String) -> Dictionary:
	for b in beats():
		if seen(b) or str(b.get("when", "")) != "arrival" or str(b.get("at", "")) != place:
			continue
		if GameState.day < int(b.day) or GameState.day > _until(b):
			continue
		if _cond_ok(b):
			return b
	return {}

## A one-line hint for the planner ("Dot wants a word") about a beat waiting at a place today.
static func teasers() -> Array:
	var out: Array = []
	for b in beats():
		if seen(b) or str(b.get("teaser", "")) == "":
			continue
		if GameState.day >= int(b.day) and GameState.day <= _until(b) and _cond_ok(b):
			out.append({"text": str(b.teaser), "at": str(b.get("at", "")), "when": str(b.get("when", "morning"))})
	return out

## Beats with an "event" key mark their venue on the map (GameState.add_venue_event, which also
## force-opens it) for every day of their window while they haven't been played. Idempotent.
static func sync_events() -> void:
	for b in beats():
		var ev := str(b.get("event", ""))
		if ev == "" or seen(b) or str(b.get("at", "")) == "":
			continue
		if GameState.day > _until(b) or not _cond_ok_soft(b):
			continue
		for d in range(int(b.day), _until(b) + 1):
			if GameState.venue_event(str(b.at), d).is_empty():
				GameState.add_venue_event(str(b.at), d, ev)

## True once the beat behind a venue event has been played: no news any more, though the venue stays open.
static func event_over(id: String) -> bool:
	return beats().any(func(b): return str(b.get("event", "")) == id and seen(b))

## Conditions for showing an event early: a beat gated on a flag set by the morning beat of the same
## day (the teapot alert) still shows on that day's map once the morning has played.
static func _cond_ok_soft(b: Dictionary) -> bool:
	if GameState.day < int(b.day):
		return true
	return _cond_ok(b)

static func mark(b: Dictionary) -> void:
	GameState.set_flag("beat_" + str(b.id), true)
	# when it played (day * 1440 + minute): Dot minding the booth (rw2) knows when a scene had her away
	GameState.set_flag("beat_%s_at" % str(b.id), GameState.day * 1440 + GameState.minute)
	if b.has("chapter"):
		GameState.set_flag("chapter", int(b.chapter))

## A save from when closing the app during the opening lost it: still day 1, the opening behind you and neither
## the sugar bowl nor Rosalind's boxes given. It plays again. What its first lines already gave (Dot, Benny and
## Vivian's first impressions) goes back to the start, so nothing counts twice. Called by GameState.load_game.
static func on_load() -> void:
	var f := GameState.flags
	if GameState.day != 1 or not f.has("beat_ch1_intro"):
		return
	if f.has("rosalind_sugar_bowl") or f.has("starter_stock") or f.has("intro_done"):
		return
	for k in ["beat_ch1_intro", "beat_ch1_intro_at", "hat_first", "vow_stay", "vow_unsure", "vivian_first"]:
		f.erase(k)
	for npc in ["dot", "benny", "vivian"]:
		GameState.relationships.erase(npc)
		GameState.friendship.erase(npc)
	GameState.relationships["vivian"] = GameState.VIVIAN_START
	GameState.FR.migrate()

## Plays a beat (chapter card first when it has one). Await it.
static func play(b: Dictionary) -> void:
	var held: bool = GameState.begin_scene()
	mark(b)
	GameState.refresh_story_flags()
	if str(b.get("title", "")) != "":
		# the card's desk calendar reads its header from the subtitle's first word: lead with the weekday
		var sub := str(b.get("subtitle", ""))
		sub = Palette.weekday(GameState.day) + ("  ·  " + sub if sub != "" else "")
		await Flourish.play(str(b.title), sub, 1.3)
	await VN.play(str(b.script))
	GameState.end_scene(held)

static func chapter() -> int:
	return maxi(1, int(GameState.flag("chapter") if GameState.flag("chapter") != null else 1))

const CHAPTERS := {1: "The Bequest", 2: "Scattered Pieces", 3: "The Keystone"}
