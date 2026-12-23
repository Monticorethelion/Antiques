extends RefCounted
## Venue table and daily teasers for the hub (P8). Static only.
##   const HV := preload("res://scenes/hub/hub_venues.gd")
## Teasers read other parts' data scripts at runtime (load(), guarded) so a broken venue can't break the hub.

const VR := preload("res://scenes/hub/venue_rhythm.gd")

const MAP_SCALE := 0.79
const MAP_ORIGIN := Vector2(14, 100)
## The shade over what can wait on the first morning. Any darker and its words drop under 4.5:1.
const QUIET := Color(0.88, 0.82, 0.74)

const VENUES := {
	"estate": {"name": "Estate Sale", "kind": "Pop-up estate sale", "owner": "marisol", "travel": 60, "route": "venue_estate",
		"bg": "estate_house", "pin": Vector2(330, 128), "tag": Vector2(30, -14), "color": Color("#6f8a6a"),
		# rw21 r2: once the riverbank's on the map its tag sits where this one did: this one drops below its pin,
		# narrower (clear of the Nest's pin)
		"tag_rb": Vector2(24, 47), "tag_w_rb": 196,
		"blurb": "Whole houses, whole lives. Marisol runs the line, knows every story, and haggles like a friend."},
	"thrift": {"name": "Second Chances", "kind": "Thrift store", "owner": "ike", "travel": 30, "route": "venue_thrift",
		"bg": "thrift_store", "pin": Vector2(300, 428), "tag": Vector2(30, -8), "color": Color("#c9a24a"),
		"blurb": "Cheap, chaotic, mostly junk. Ike's sticker prices are firm, and the dig bin hides the odd sleeper."},
	"mall": {"name": "The Magpie's Nest", "kind": "Your booth at the mall", "owner": "dot", "travel": 0, "route": "booth",
		"bg": "mall_interior", "pin": Vector2(640, 312), "tag": Vector2(34, 25), "color": Color("#c46a5a"),
		"blurb": "Rosalind's booth, now yours. Stock the shelves, set the tags, and charm the regulars."},
	"antique": {"name": "Albright's Antiques", "kind": "Antique store", "owner": "june", "travel": 30, "route": "venue_antique",
		"bg": "antique_store", "pin": Vector2(930, 198), "tag": Vector2(-22, 12), "tag_exact": true, "tag_w": 288, "color": Color("#6b4a6e"),
		"blurb": "The finest stock in the county, at prices to match. June Albright haggles like it's a blood sport."},
	"auction": {"name": "Pellerin Storage", "kind": "Storage-unit auction", "owner": "gus", "travel": 60, "route": "venue_auction",
		"bg": "storage_facility", "pin": Vector2(1060, 480), "tag": Vector2(-206, -13), "color": Color("#2f6f73"),
		"blurb": "Gus rolls up the doors, you get one peek, then bid against the regulars. Vivian rarely misses one."},
	"online": {"name": "Swapline", "kind": "Online marketplace", "owner": "benny", "travel": 45, "route": "venue_online",
		"bg": "", "pin": Vector2(-1, -1), "color": Color("#2f6f73"),
		"blurb": "Blurry photos, chatty sellers, the odd scammer. Browsing is free; a pickup is a 45-minute drive."},
	# rw19: the Historical Society, up the hill road in the old Number Two schoolhouse (autoload/society.gd). On
	# the map only once Hazel has asked you up (HS.unlocked()); its pin and the little schoolhouse are drawn by
	# map_pin.gd (`painted`), its tag sits above the pin (`tag_exact`), clear of the Estate Sale pin.
	"society": {"name": "Historical Society", "kind": "Archive & reading room", "owner": "hazel", "travel": 20, "route": "venue_society",
		"bg": "society_room", "pin": Vector2(175, 158), "tag": Vector2(-118, -120), "tag_exact": true, "painted": true, "color": Color("#3f5f8f"),
		"blurb": "Hazel Kowalczyk's archive in the old schoolhouse. Bring a piece with a where-from and she'll find the rest. Lend to the case, read the town's past. It all takes hours you'd spend at the booth."},
	# rw20: Hartwell's, the auction house in the city (autoload/hartwells.gd). Off the painted map: the pin stands
	# on a signpost at the map's bottom right, where the river road follows the river out towards the city
	# (map_pin.gd `painted`); its tag below and to the left, over the scale bar (clear of Pellerin's pin and tag
	# above, even on a day with Pellerin's third line, and of the morning's card to the left).
	"hartwells": {"name": "Hartwell's", "kind": "City auction house", "owner": "pip", "travel": 90, "route": "venue_hartwells",
		"bg": "hartwells_saleroom", "pin": Vector2(1238, 577), "tag": Vector2(-214, 40), "tag_exact": true, "painted": true, "color": Color("#2c3a5c"),
		"blurb": "Pip Hartwell's saleroom in the city: a catalogue sale every Thursday. View the lots, bid in the room (the buyer's premium on top), or consign your best pieces. A trip to the city: the lunch rush and the afternoon."},
	# rw21: the riverbank below the falls, where the pottery works stood (autoload/riverbank.gd). On the map once
	# Hazel's card has come (RB.unlocked()); the pin stands at the foot of the painted falls (map_pin.gd `painted`
	# draws a little spade by it). r2: its tag just right of and below the pin, under the map's title ribbon (the
	# Estate Sale's tag moves down to make room: "tag_rb"); no teaser line, so it stays short.
	"riverbank": {"name": "The Riverbank", "kind": "A dig below the falls", "owner": "", "travel": 25, "route": "venue_riverbank",
		"bg": "riverbank", "pin": Vector2(500, 84), "tag": Vector2(30, 8), "tag_exact": true, "painted": true, "color": Color("#5f7d55"),
		"blurb": "The bank below the falls, where the Larkspur Pottery Works stood: the works' broken seconds, the flood's leavings, and now and then something better. A trowel, a brush, a probe and the river's say-so. It takes hours you'd spend at the booth."},
}

const ORDER := ["estate", "thrift", "mall", "antique", "auction"]

## The pins on the map today: the Historical Society joins once Hazel has asked you up (rw19).
static func order() -> Array:
	var o: Array = ORDER.duplicate()
	if load("res://autoload/society.gd").unlocked():
		o.append("society")
	if load("res://autoload/hartwells.gd").unlocked():
		o.append("hartwells")
	if load("res://autoload/riverbank.gd").unlocked():
		o.append("riverbank")
	return o

static func pin_screen(key: String) -> Vector2:
	var v: Dictionary = VENUES[key]
	return MAP_ORIGIN + Vector2(v.pin) * MAP_SCALE

static func _try(path: String) -> Script:
	if not ResourceLoader.exists(path):
		return null
	var s = load(path)
	if s is Script and s.can_instantiate():
		return s
	return null

## One-line teaser for today (or the next open day).
static func teaser(key: String, day: int = -1) -> String:
	if day < 0:
		day = GameState.day
	var ev := GameState.venue_event(key, day)
	if not ev.is_empty():
		return str(ev.teaser)
	match key:
		"riverbank":
			# rw21 r2: no teaser (the tag stays two lines, clear of its neighbours: the trip card has the rest)
			return ""
		"hartwells":
			# rw20: the next sale and its best lot
			var HW = load("res://autoload/hartwells.gd")
			var nx: int = HW.next_trip()
			for l in HW.catalogue(nx):
				if str(l.kind) == "lark":
					return "Sale %s: Rosalind's Larkspur is lot %d" % [HW.day_text(nx), int(l.n)]
			for l in HW.catalogue(nx):
				if str(l.kind) == "star":
					return "Sale %s: the %s" % [HW.day_text(nx), str(l.name)]
			return "Next sale %s" % HW.day_text(nx)
		"estate":
			var s := _try("res://scenes/venues/estate/estate_data.gd")
			var house := ""
			if s:
				var fam = s.call("family_for_day", day if GameState.venue_open("estate") else day + GameState.days_until_open("estate"))
				if typeof(fam) == TYPE_DICTIONARY:
					house = str(fam.get("house", ""))
			if GameState.venue_open("estate"):
				return "Sale today: %s" % house if house != "" else "Estate sale today"
			var n := GameState.days_until_open("estate")
			return "Next sale %s%s" % [Palette.weekday(day + n), (": " + house) if house != "" else ""]
		"thrift":
			# rw5: the floor's rhythm first (new racks / picked over / what's left), then today's tag deal
			var rl := str(VR.status("thrift", day).line)
			var s := _try("res://scenes/venues/thrift/thrift_data.gd")
			if s:
				var deal = s.call("deal_for_day", day)
				var t := str(s.call("deal_text", deal))
				if t != "":
					return "%s %s." % [rl, t.capitalize()]
			return rl
		"antique":
			return str(VR.status("antique", day).line)
		"auction":
			if not GameState.venue_open("auction"):
				var n := GameState.days_until_open("auction")
				return "Next auction %s, 10 AM" % Palette.weekday(day + n)
			var s := _try("res://scenes/venues/auction/auction_data.gd")
			if s:
				var d = s.call("make_day", day)
				if typeof(d) == TYPE_DICTIONARY:
					var units: Array = d.get("units", [])
					var viv := (d.get("rivals", []) as Array).has("vivian")
					return "%d units today%s" % [units.size(), " · Vivian's bidding" if viv else ""]
			return "Auction today at 10 AM"
		"online":
			var s := _try("res://scenes/venues/online/swap_data.gd")
			if s:
				var l = s.call("listings", day)
				if typeof(l) == TYPE_ARRAY:
					var st := VR.status("online", day)
					if str(st.kind) == "fresh":
						return "%d %s. Next batch %s." % [(l as Array).size(), str(st.short).to_lower(), str(st.when)]
					return str(st.line)
			return "New listings near you"
		"mall":
			return _booth_line()
	return ""

static func _booth_line() -> String:
	var n: int = load("res://scenes/booth/booth_logic.gd").booth_uids().size()
	return "Booth: nothing out yet" if n == 0 else "Booth: %d piece%s out" % [n, "" if n == 1 else "s"]

## A very short hook for the pin plate (fits ~26 characters of handwriting).
static func pin_teaser(key: String) -> String:
	var ev := GameState.venue_event(key)
	if not ev.is_empty():
		return str(ev.title)
	for t in _sd().teasers():
		if str(t.get("at", "")) == key:
			return str(t.text)
	if GameState.minutes_left_today() <= 0:
		return ""
	if done_today(key) and key != "hartwells":
		for i in range(1, 8):
			if GameState.weekday_index(GameState.day + i) in GameState.VENUE_SCHEDULE.get(key, []):
				return "Next one %s" % Palette.weekday_short(GameState.day + i)
		return ""
	match key:
		"estate":
			if GameState.venue_open("estate"):
				var s := _try("res://scenes/venues/estate/estate_data.gd")
				if s:
					var fam = s.call("family_for_day", GameState.day)
					if typeof(fam) == TYPE_DICTIONARY and str(fam.get("house", "")) != "":
						# the map tag has room for the house, not the directions: "the Okafor place out on Mill Road"
						var h := str(fam.house).get_slice(" out on ", 0).get_slice(" on ", 0).get_slice(" off ", 0).get_slice(",", 0)
						return h.substr(0, 1).to_upper() + h.substr(1)
				return "Estate sale today"
			return ""
		"auction":
			# (nothing about the start once it has started)
			return "Units at 10 AM" if GameState.venue_open("auction") and GameState.minute <= 600 else ""
		"society":
			return ""
		"hartwells":
			# the status line says it ("90 min · Sale at 2" / "Next sale Thu"): a short tag, clear of Pellerin's pin
			return ""
		"antique":
			if VR.june_new_today(GameState.day):
				return "New stock in the vitrine"
			if VR.june_topup_today(GameState.day):
				return "New in the case and on the floor"
			return "New stock %s" % Palette.weekday_short(GameState.day + (7 - (GameState.day - 1) % 7))
		"thrift":
			# rw5: on a picked-over day the hook is when to come back
			if VR.picked_over("thrift", GameState.day):
				var nr := VR.next_rack_day(GameState.day)
				return "New racks %s" % ("tomorrow" if nr == GameState.day + 1 else Palette.weekday_short(nr))
			if not VR.is_rack_day(GameState.day) and VR.gap("thrift", GameState.day) < 999 and not VR.visited_on("thrift", GameState.day):
				return "Floor's settled: worth a look"
			var s2 := _try("res://scenes/venues/thrift/thrift_data.gd")
			if s2:
				var t := str(s2.call("deal_text", s2.call("deal_for_day", GameState.day)))
				return t.capitalize() if t != "" else ""
		"mall":
			return _booth_line()
	return ""

## rw5 venue rhythm: the ribbon on a map tag, [text, colour] (text "" for none). Thrift: new racks /
## picked over / how long since you were in; Albright's: new stock on Mondays.
static func badge(key: String) -> Array:
	if GameState.minutes_left_today() <= 0 or not GameState.venue_open(key):
		return ["", Palette.TEAL]
	match key:
		"thrift":
			if VR.visited_on("thrift", GameState.day):
				return ["", Palette.TEAL]
			var st := VR.status("thrift")
			if str(st.badge) != "":
				return [str(st.badge), st.col]
			# (rw5 round 2: say what the gap means: a floor that's settled since you were in)
			var g := VR.gap("thrift", GameState.day)
			if g < 999:
				return ["%d DAYS SINCE YOUR VISIT" % g, Palette.WOOD]
		"antique":
			var st2 := VR.status("antique")
			if str(st2.badge) != "" and not VR.visited_on("antique", GameState.day):
				return [str(st2.badge), st2.col]
		"mall":
			# rw10: the mall's standing, once it's more than sleepy
			var MS = load("res://autoload/mall_standing.gd")
			var t: int = MS.tier()
			if t > 0:
				# round 2: and the dealers who've come ("TALKED ABOUT · 1 NEW DEALER")
				return [str(MS.pin_badge()), load("res://scenes/hub/standing_card.gd").TIER_COLS[t].darkened(0.15)]
	return ["", Palette.TEAL]

static func _sd() -> Script:
	return load("res://scenes/hub/story_director.gd")

## True once today's estate sale / auction has been visited (P5 sets p5_<key>_done_day at checkout).
static func done_today(key: String) -> bool:
	if key == "hartwells":
		return load("res://autoload/hartwells.gd").sale_done()
	return key in ["estate", "auction"] and GameState.flag("p5_%s_done_day" % key) == GameState.day

## The first morning, until the first trip out: the hub pulses around Second Chances and quiets what has
## nothing for a new player yet (everything still opens). Looking at Swapline isn't a trip; buying there is.
static func first_morning() -> bool:
	if GameState.day > 1 or GameState.minutes_left_today() <= 0:
		return false
	var out: bool = GameState.stats.get("trip_keys", []).any(func(k): return not str(k).ends_with(":online"))
	return not out and not GameState.acquired_log.any(func(a): return int(a.get("paid", 0)) > 0)

## Short status for the map tag: [text, colour].
static func status(key: String) -> Array:
	if key == "mall":
		if bool(GameState.dot_minding.get("on", false)) and GameState.minutes_left_today() > 0:
			return ["Dot's minding the booth", Palette.PLUM]
		return ["Home base", Palette.WOOD]
	if GameState.minutes_left_today() <= 0:
		return ["Closed for the night", Palette.DANGER]
	if key == "society":
		# rw19: open three days a week, ten till three
		var HS = load("res://autoload/society.gd")
		match str(HS.enter_reason()):
			"day":
				return ["Opens %s" % Palette.weekday_short(HS.next_open()), Palette.ROSE.darkened(0.15)]
			"late":
				return ["Closed at 3 PM", Palette.ROSE.darkened(0.15)]
		if GameState.minute + int(HS.TRAVEL) < int(HS.OPEN):
			return ["%d min · Opens 10 AM" % int(HS.TRAVEL), Palette.MONEY]
		return ["%d min · Open till 3" % int(HS.TRAVEL), Palette.MONEY]
	if key == "riverbank":
		# rw21: the river decides
		var RB = load("res://autoload/riverbank.gd")
		match str(RB.enter_reason()):
			"high":
				return ["High water today", Palette.ROSE.darkened(0.15)]
			"finale":
				return ["Not this weekend", Palette.ROSE.darkened(0.15)]
			"late":
				return ["Too late: the light's going", Palette.ROSE.darkened(0.15)]
		# r2: no oracle: the water's minute is never on the map (after noon: "due any time")
		return ["%d min · %s" % [int(RB.TRAVEL), str(RB.rise_word()) if str(RB.river()) == "rising" else "Low water"], Palette.MONEY]
	if key == "hartwells":
		# rw20: every Thursday from day 67; the doors close when the first lot's called
		var HW = load("res://autoload/hartwells.gd")
		match str(HW.enter_reason()):
			"day":
				return ["Next sale %s" % HW.day_short(HW.next_sale()), Palette.ROSE.darkened(0.15)]
			"done":
				return ["Done today", Palette.INK_SOFT]
			"late":
				return ["Too late for the sale", Palette.ROSE.darkened(0.15)]
		return ["%d min · Sale at 2" % int(HW.TRAVEL), Palette.MONEY]
	if done_today(key):
		return ["Done today", Palette.INK_SOFT]
	if not GameState.venue_open(key):
		var n := GameState.days_until_open(key)
		return ["Opens %s" % Palette.weekday_short(GameState.day + n), Palette.ROSE.darkened(0.15)]
	var t := int(VENUES[key].travel)
	if key != "online" and GameState.minute + t >= GameState.DAY_END - 15:
		return ["Too late to set out", Palette.ROSE.darkened(0.15)]
	return ["%d min · Open" % t, Palette.MONEY]

## A rotating local-radio tip for the planner (needs the Cathedral Radio decor).
static func radio_tip() -> String:
	var tips: Array = []
	var tomorrow := GameState.day + 1
	var wd := GameState.weekday_index(tomorrow)
	if wd in [4, 5]:
		tips.append("KLRK: there's an estate sale tomorrow. Get there early.")
	if wd in [2, 5]:
		tips.append("KLRK: Gus has units going tomorrow at ten.")
	if wd in [1, 4]:
		tips.append("KLRK: new racks at Second Chances tomorrow morning. Ike says don't block the door.")
	tips.append("KLRK: Albright's puts out new stock on Monday mornings.")
	tips.append("KLRK: Second Chances marks down a tag colour most days.")
	tips.append("KLRK: Collectors pay extra for a complete set. Just saying.")
	return tips[GameState.day % tips.size()]
