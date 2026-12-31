extends RefCounted
## Venue entry rules shared by every sourcing venue (P8 integration). Static only.
##   const VenueGate := preload("res://scenes/hub/venue_gate.gd")
##   if await VenueGate.gate(self, "estate"): return     # in the venue's _ready(), BEFORE charging travel
##
## gate() returns true when the venue must NOT run its own visit, because it already handled things:
##   - closed today (schedule / night / already done today): the owner says so in a short friendly
##     scene, then Router goes back to the hub. No travel is charged (you turned round at the door).
##   - a story arrival beat waits here (entered directly, i.e. not from the hub pin which plays it
##     itself): the beat's set piece runs right here (the Reyes sale, Unit 31C, ...) and Router moves on.
## Plain arrival beats (no set piece, e.g. Ike's Kessler pallet) are played here and the visit continues
## (gate returns false). Travel is charged exactly once: by the venue (unless Router.params.no_travel),
## or by the set piece when it takes over.

const SD := preload("res://scenes/hub/story_director.gd")
const SetPieces := preload("res://scenes/hub/set_pieces.gd")

const OWNER := {"estate": "marisol", "auction": "gus", "thrift": "ike", "antique": "june", "online": "benny"}
const TRAVEL := {"estate": 60, "auction": 60, "thrift": 30, "antique": 30, "online": 0}

## Why `key` can't be visited right now ("" = it can).
static func closed_reason(key: String) -> String:
	if GameState.minutes_left_today() <= 0:
		return "night"
	if not GameState.venue_open(key):
		return "schedule"
	if key in ["estate", "auction"] and GameState.flag("p5_%s_done_day" % key) == GameState.day:
		return "done"
	return ""

static func closed_line(key: String, why: String) -> Array:
	var next := Palette.weekday(GameState.day + GameState.days_until_open(key)) if why == "schedule" else ""
	match key:
		"estate":
			if why == "schedule":
				return ["No sale on today, hon. My sales run %s; the next one's %s. I'll save you a spot in line." % [GameState.venue_days("estate"), next], "smile"]
			if why == "done":
				return ["We're all packed up here, hon. What's left goes to the church rummage. Come find me at the next one.", "smile"]
			return ["It's dark, hon. Even I go home sometime. Next sale, first thing.", "smile"]
		"auction":
			if why == "schedule":
				return ["Gate's locked today, friend. Units go up %s at ten sharp. See you %s." % [GameState.venue_days("auction"), next], "smile"]
			if why == "done":
				return ["That's the whole sheet for today, friend. Come back next sale day. I'll save you a spot on the rope.", "smile"]
			return ["Lot's dark and so's my voice. Next sale day, ten sharp.", "laugh"]
		"thrift":
			return ["Sign says closed, friend. Same sign as yesterday. Come back in the morning.", "annoyed"]
		"antique":
			return ["We are closed, dear. Even antiques need their beauty sleep.", "annoyed"]
	return ["Closed for today.", "neutral"]

## A sourcing visit is starting (call before rolling the venue's stock): counts the trip for the
## jackpot curve (GameState.begin_trip) unless the door is shut.
static func note_trip(key: String) -> void:
	if closed_reason(key) == "":
		GameState.begin_trip(key)

## The friendly closed scene (the owner at the door), then back to the hub.
static func play_closed(host: Node, key: String, why: String) -> void:
	await host.get_tree().create_timer(0.4).timeout
	var who := str(OWNER.get(key, ""))
	var l := closed_line(key, why)
	VN.begin()
	if who != "":
		VN.show_char(who, str(l[1]), "center")
	await VN.say(who, str(l[0]), str(l[1]))
	await VN.finish()
	Router.goto("hub")

## Closing time is enforced while you browse (not only after an action): a heads-up half an hour before, then
## `call_time` (the owner calls time, rings up the basket and sends you home).
static func watch_closing(shop: Node, shop_name: String, call_time: Callable) -> void:
	var warned := [false]
	var t := Timer.new()
	t.wait_time = 0.5
	t.autostart = true
	t.timeout.connect(func():
		var left := GameState.minutes_left_today()
		if left <= 30 and left > 0 and not warned[0]:
			warned[0] = true
			Toast.show_toast("%s closes at 9 PM: %d minutes left." % [shop_name, left], "info", "clock", 3.5)
		if left <= 0 and not VN.active and shop.get_tree().get_nodes_in_group("patina_modal").is_empty():
			call_time.call())
	shop.add_child(t)

## See the header. `check_closed` = false for venues that run their own closed scene.
static func gate(host: Node, key: String, check_closed := true) -> bool:
	var params: Dictionary = Router.params if Router.params is Dictionary else {}
	var why := closed_reason(key)
	# a story event forces the venue open (and its set piece runs even past the usual "done today")
	var b := SD.arrival_beat(key) if why != "night" else {}
	if not b.is_empty() and (b.get("auction", false) or str(b.get("encounter", "")) != ""):
		await host.get_tree().process_frame
		var travel := 0 if bool(params.get("no_travel", false)) else int(b.get("travel", TRAVEL.get(key, 0)))
		if b.get("auction", false):
			SD.mark(b)
			var FA = load("res://scenes/hub/finale_auction.gd")
			await FA.run(host, travel, {})
			Router.goto("hub")
			return true
		SD.mark(b)
		var next: String = await SetPieces.run(host, b, travel)
		if next != "" and next != Router.current_key:
			Router.goto(next, {"no_travel": true})
		elif next != "":
			# the set piece hands back to this very venue: carry on with the visit, travel already paid
			Router.params = {"no_travel": true}
			return false
		else:
			Router.goto("hub")
		return true
	if check_closed and why != "":
		await play_closed(host, key, why)
		return true
	if not b.is_empty():
		await host.get_tree().process_frame
		await SD.play(b)
	return false
