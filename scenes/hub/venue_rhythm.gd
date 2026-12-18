extends RefCounted
## Venue rhythm (rw5): when sourcing pays. Static helpers only; state lives in GameState.venue_log:
##   {visits: {venue: [day, ...]} (last few days you set out there), waves: {venue: last wave key seen},
##    thrift_taken: {key: day} (pieces you bought off the current racks), thrift_rack: int,
##    j_last: {venue: day of that venue's last jackpot}, j_since: {venue: trips since it},
##    j_days: {venue: [days a trip there found its sleeper]} (the last few)}
##
## - Second Chances puts out NEW RACKS on Tuesdays and Fridays (and on day 1, the store's first morning
##   for you): the full rack with the best odds. Other days the floor is what's left of it (stock carries
##   over; you and other shoppers buy it down; a few plain front-door donations trickle in).
## - Back the very next day (not a rack day) and the floor is PICKED OVER: the same pickers have been
##   through and the better pieces are gone for good. Spacing visits pays.
## - Swapline posts in waves: each evening at 5 PM, and weekend mornings at 8 AM. Looking again before the
##   next wave shows the same listings.
## - Albright's turns over its vitrine (the whole shop) on Mondays, with the Gazette's trend, and tops up
##   the jewelry case, the parlour floor and the back room on Thursdays.
## - Estate sales and auctions keep their own schedule (GameState.VENUE_SCHEDULE).
## The jackpot curve (GameState.begin_trip) follows the same rhythm; see jackpot_for().

const RACK_WEEKDAYS := [1, 4]   # Tuesday, Friday (GameState.weekday_index)
const WAVE_EVENING := 17 * 60
const WAVE_MORNING := 8 * 60
const KEEP_VISITS := 8

static func _log() -> Dictionary:
	var l = GameState.venue_log
	if not (l is Dictionary):
		GameState.venue_log = {}
		l = GameState.venue_log
	return l

static func _sub(k: String) -> Dictionary:
	var l := _log()
	if not (l.get(k, null) is Dictionary):
		l[k] = {}
	return l[k]

# ------------------------------------------------------------------------------------------ thrift racks
static func is_rack_day(d: int) -> bool:
	return d <= 1 or GameState.weekday_index(d) in RACK_WEEKDAYS

## The morning the floor's current racks went out (d itself on a rack day).
static func rack_day(d: int) -> int:
	var t := maxi(1, d)
	while t > 1 and not is_rack_day(t):
		t -= 1
	return t

static func next_rack_day(d: int) -> int:
	var t := d + 1
	while not is_rack_day(t):
		t += 1
	return t

# ------------------------------------------------------------------------------------------ visits
static func visits(venue: String) -> Array:
	var v = _sub("visits").get(venue, [])
	return v if v is Array else []

static func record_visit(venue: String, d: int) -> void:
	var vs: Array = []
	for v in visits(venue):
		vs.append(int(v))   # (a loaded save's JSON numbers are floats)
	if not vs.has(d):
		vs.append(d)
	vs.sort()
	if vs.size() > KEEP_VISITS:
		vs = vs.slice(vs.size() - KEEP_VISITS)
	_sub("visits")[venue] = vs

## Your last visit strictly before day d (-1 if none on record).
static func last_visit_before(venue: String, d: int) -> int:
	var best := -1
	for v in visits(venue):
		if int(v) < d and int(v) > best:
			best = int(v)
	return best

## Days since your last visit before d (999 if none on record).
static func gap(venue: String, d: int) -> int:
	var lv := last_visit_before(venue, d)
	return 999 if lv < 0 else d - lv

static func visited_on(venue: String, d: int) -> bool:
	for v in visits(venue):
		if int(v) == d:
			return true
	return false

## The thrift floor is picked over on day d: you were in yesterday and no new racks went out today.
## rw13: unless you sat sorting donations with Ike yesterday: the box you sorted is out on the floor.
static func picked_over(venue: String, d: int) -> bool:
	if venue != "thrift" or is_rack_day(d):
		return false
	if load("res://autoload/friendship.gd").perk_on("ike", d - 1):
		return false
	return visited_on(venue, d - 1)

## How many picked-over days the current racks have been through by day d (they stay picked over):
## days you came back to the very next day (today counts if you were in yesterday). A day you stayed
## away isn't one (rw5 round 2): the pickers only beat you to it when you come in day after day, so
## Tuesday and Thursday is a spaced habit, not a picked-over one.
static func picked_days(d: int, from_day: int) -> int:
	var n := 0
	for t in range(maxi(from_day, rack_day(d) + 1), d + 1):
		if picked_over("thrift", t) and (t == d or visited_on("thrift", t)):
			n += 1
	return n

# ------------------------------------------------------------------------------------------ thrift taken
## Pieces you bought off Second Chances' floor this rack cycle: {key: day}.
static func taken() -> Dictionary:
	var l := _log()
	var r := rack_day(GameState.day)
	if int(l.get("thrift_rack", -1)) != r or not (l.get("thrift_taken", null) is Dictionary):
		# new racks: what you bought off the old ones is history
		l["thrift_rack"] = r
		l["thrift_taken"] = {}
	return l.thrift_taken

static func note_taken(key: String, d: int = -1) -> void:
	taken()[key] = GameState.day if d < 0 else d

# ------------------------------------------------------------------------------------------ Swapline waves
## A wave key: day * 2 (+1 for the evening wave). Weekday mornings still show last night's wave;
## Saturday and Sunday also get a morning wave.
static func wave_key(d: int, m: int) -> int:
	if m >= WAVE_EVENING:
		return d * 2 + 1
	if GameState.weekday_index(d) >= 5 and m >= WAVE_MORNING:
		return d * 2
	return (d - 1) * 2 + 1

static func wave_now() -> int:
	return wave_key(GameState.day, GameState.minute)

static func wave_day(w: int) -> int:
	return w / 2

static func wave_is_evening(w: int) -> bool:
	return w % 2 == 1

## When the next wave posts after (d, m): [day, minute].
static func next_wave(d: int, m: int) -> Array:
	if m < WAVE_MORNING and GameState.weekday_index(d) >= 5:
		return [d, WAVE_MORNING]
	if m < WAVE_EVENING:
		return [d, WAVE_EVENING]
	if GameState.weekday_index(d + 1) >= 5:
		return [d + 1, WAVE_MORNING]
	return [d + 1, WAVE_EVENING]

static func seen_wave(venue: String) -> int:
	return int(_sub("waves").get(venue, -1))

static func note_wave(venue: String, w: int) -> void:
	_sub("waves")[venue] = w

static func wave_unseen() -> bool:
	return seen_wave("online") != wave_now()

# ------------------------------------------------------------------------------------------ June
## Albright's restocks on Mondays (with the Gazette).
static func june_cycle(d: int) -> int:
	return (maxi(1, d) - 1) / 7

static func june_new_today(d: int) -> bool:
	return d > 1 and (d - 1) % 7 == 0

## ...and tops up the case and the floor on Thursdays (antique_data.gd TOPUP).
static func june_topup_today(d: int) -> bool:
	return (maxi(1, d) - 1) % 7 == 3

# ------------------------------------------------------------------------------------------ jackpot curve
## Called by GameState.begin_trip once per trip (before the visit is recorded). Returns true if this trip
## hides today's sleeper.
##   thrift: every rack day; between them, a spaced trip (2+ days since the last) if the last one had none;
##           never on a picked-over floor. Week one: every trip but every other picked-over one.
##   online: a fresh wave you haven't looked at, every other time (the first always).
##   estate: every 2-3 sales (as before).
static func jackpot_for(venue: String, d: int) -> bool:
	var jl := _sub("j_last")
	var js := _sub("j_since")
	match venue:
		"thrift":
			var g := gap("thrift", d)
			var picked := picked_over("thrift", d)
			if d <= 7:
				return not picked or int(jl.get("thrift", -9)) != d - 1
			if picked:
				return false
			if is_rack_day(d):
				return true
			# between rack days: a spaced trip pays if the last one didn't
			return g >= 2 and int(jl.get("thrift", -9)) != last_visit_before("thrift", d)
		"online":
			if seen_wave("online") == wave_now():
				return false
			return int(js.get("online", 1)) >= 1
		"estate":
			var n := int(js.get("estate", 0)) + 1
			var coin := (d * 7 + n) % 2 == 0
			return n >= 3 or (n >= 2 and (coin or not jl.has("estate")))
	return false

static func note_jackpot(venue: String, d: int, hit: bool) -> void:
	var js := _sub("j_since")
	if hit:
		_sub("j_last")[venue] = d
		js[venue] = 0
		var jd: Array = []
		for x in _sub("j_days").get(venue, []):
			jd.append(int(x))
		if not jd.has(d):
			jd.append(d)
		if jd.size() > KEEP_VISITS:
			jd = jd.slice(jd.size() - KEEP_VISITS)
		_sub("j_days")[venue] = jd
	else:
		js[venue] = int(js.get(venue, 0)) + 1

## The days in [from_day, to_day] whose trip to `venue` found a sleeper (rw5 round 2: a thrift sleeper
## you leave on the floor stays there, a sleeper, until somebody buys it).
static func jackpot_days(venue: String, from_day: int, to_day: int) -> Array:
	var out: Array = []
	for x in _sub("j_days").get(venue, []):
		if int(x) >= from_day and int(x) <= to_day and not out.has(int(x)):
			out.append(int(x))
	return out

## Did a trip to `venue` on day d already turn up its sleeper?
static func jackpot_on(venue: String, d: int) -> bool:
	for x in _sub("j_days").get(venue, []):
		if int(x) == d:
			return true
	return false

# ------------------------------------------------------------------------------------------ labels
## The rhythm at a venue on day d, for the map and the trip card:
## {kind, badge (map ribbon, "" for none), line (trip card / planner sentence), col}
static func status(venue: String, d: int = -1) -> Dictionary:
	if d < 0:
		d = GameState.day
	match venue:
		"thrift":
			var g := gap("thrift", d)
			var nr := next_rack_day(d)
			var nr_txt := "tomorrow" if nr == d + 1 else Palette.weekday(nr)
			if is_rack_day(d):
				var why := "Ike's put out this week's donations." if d > 1 else "Fresh stock on the floor."
				return {"kind": "rack", "badge": "NEW RACKS TODAY", "short": "New racks today", "col": Palette.TEAL,
					"line": "New racks today. %s Best odds of the week." % why}
			if picked_over("thrift", d):
				return {"kind": "picked", "badge": "PICKED OVER", "short": "Picked over", "col": Palette.ROSE.darkened(0.15),
					"line": "Picked over: you were in yesterday, and so were the other pickers. New racks %s." % nr_txt}
			var rd := rack_day(d)
			var since := d - rd
			var racks := "Racks went out %s" % ("yesterday" if since == 1 else Palette.weekday(rd))
			var ago := ""
			if g < 999 and not visited_on("thrift", d):
				ago = " %d days since your last visit: the floor's settled, and fresh donations have come in. Worth a look." % g
			return {"kind": "settled", "badge": "", "short": "Racks out %s" % Palette.weekday_short(rd), "col": Palette.WOOD,
				"line": "%s; donations trickle in daily. New racks %s.%s" % [racks, nr_txt, ago]}
		"online":
			var w := wave_now() if d == GameState.day else wave_key(d, WAVE_MORNING)
			var nw := next_wave(GameState.day, GameState.minute)
			var when := Palette.time_str(int(nw[1])) if int(nw[0]) == GameState.day else "%s %s" % [Palette.weekday_short(int(nw[0])), Palette.time_str(int(nw[1]))]
			if seen_wave("online") != w:
				var lbl := "New listings tonight" if wave_is_evening(w) and wave_day(w) == GameState.day else ("New this morning" if wave_day(w) == GameState.day else "New since last night")
				return {"kind": "fresh", "badge": "NEW LISTINGS", "short": lbl, "col": Palette.TEAL, "when": when,
					"line": "%s, not looked at yet. Next batch %s." % [lbl, when]}
			return {"kind": "seen", "badge": "", "short": "Nothing new yet", "col": Palette.INK_SOFT, "when": when,
				"line": "Nothing new since you looked. People post in the evening (and weekend mornings): next batch %s." % when}
		"antique":
			if june_new_today(d):
				return {"kind": "new", "badge": "NEW STOCK", "short": "New in the vitrine", "col": Palette.PLUM,
					"line": "New stock in the vitrine today: June turns the shop over on Mondays."}
			if june_topup_today(d):
				return {"kind": "topup", "badge": "TOP-UP TODAY", "short": "Thursday top-up", "col": Palette.PLUM,
					"line": "June's Thursday top-up: new pieces in the jewelry case and on the floor, and the back room's had another look."}
			var nm := d + (7 - (d - 1) % 7)
			var tu := "" if (d - 1) % 7 >= 3 else " (top-up %s)" % ("tomorrow" if (d - 1) % 7 == 2 else "Thursday")
			return {"kind": "week", "badge": "", "short": "", "col": Palette.PLUM,
				"line": "June turns the shop over on Mondays%s; next new stock %s. What sells is gone till then." % [tu, Palette.weekday(nm)]}
	return {"kind": "", "badge": "", "short": "", "col": Palette.INK_SOFT, "line": ""}

## "Been today / Last visit: yesterday / Last visit: N days ago / Not been yet" for the trip card.
static func last_visit_text(venue: String, d: int = -1) -> String:
	if d < 0:
		d = GameState.day
	if visited_on(venue, d):
		return "Been today"
	var g := gap(venue, d)
	if g >= 999:
		return "Not been yet"
	if g == 1:
		return "Last visit: yesterday"
	return "Last visit: %d days ago" % g
