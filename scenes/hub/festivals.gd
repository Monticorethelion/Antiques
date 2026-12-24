extends RefCounted
## Rework step 22: the town's festivals, three more days in the Larkspur Falls year beside the Window Walk and
## Founders' Day (scenes/hub/founders_day.gd). Each is optional: a paper flyer pinned to the hub's map
## (festival_flyer.gd) the day before and on the day; tap it to go, and it costs the hours it says (Dot minds the
## booth if she's minding it; if not, the booth is shut while you're out). Each has its own scene
## (data/story/rw22_festivals.vn) on its own background (art/backgrounds/porch_sale.svg, parish_hall, candle_boats.svg),
## a friend's cameo, and a twist of its own (festival_card.gd). All three are on SATURDAYS (r2: never a rent night;
## Saturday is the night before rent, so the confirm and the card say what's due tomorrow and keep it in the till):
##   "porch"   Porch Sale Saturday (Saturday of week 3, day 20): every porch on the hill road has a card table out.
##             The twist is buying: five tables, one piece each, priced by people who just want the space back. Four
##             ordinary tables (uncommon things at PORCH_LO..PORCH_HI of what they'd be worth as the real thing) and
##             one GOOD table (a rare piece at about GOOD_FRAC of that, and a real chance it's a copy: GOOD_COPY).
##             Nothing's appraised and porch prices don't go in the notebook. Benny has walked the trail since
##             seven. A regular you know may have a table. No standing: it's sourcing (and it's the morning of an
##             estate sale and Gus's auction: the trade-off).
##   "social"  The Harvest Social (Saturday of week 9, day 62): the tea dance at St. Brigid's parish hall on
##             Ferry Street. The twist is the raffle for the hall's roof: give a piece as the top prize, or
##             don't. The card shows each piece by what you know of it (seen_value: appraised range, or what it'd
##             be worth as the real thing; a copy you've caught by its copy price); what it earns is settled in
##             attend() by what it's really worth (a copy nobody caught earns a copy's points). The Nest's name:
##             SOCIAL_GO for being there, the prize by its worth (SOCIAL_PRIZE), +1 if it tells a story and is
##             worth SOCIAL_STORY_MIN+, +1 with two or more regulars your friends; SOCIAL_CAP at most. And the hall
##             talks: a week of more browsers (social_boost, by the prize's real worth). Gus calls the draw,
##             Marisol guards the urn, and Walt (a regular, if you know him) is there.
##   "boats"   Candle Boats (Saturday of week 10, day 69): at dusk the town floats paper boats with tea lights
##             down from the old works landing, a habit since the year after the flood of '27. The twist is
##             the table of "things the river gave back": up to BOATS_MAX pieces of the town's or the pottery's
##             past, scored by how strong the link is (boat_points: the town's 1, the pottery's / the river's own
##             finds 2, +1 with the Society's papers), BOATS_GO for coming; and if the Historical Society's open to
##             you, Hazel writes up the FIRST one you put out (HS.research, free: the evening's the cost; a copy
##             she finds out). Ike's cameo. It eats the after-work rush: that's the trade.
## Every one comes round each 84-day year (year 2: days 104, 146, 153). Not after the season's end unless
## you're playing on (Continue), never on the season's last weekend, never on a day the story already owns
## (CH.story_day's beats); and it's a "town" day for the story-day guard (chapters, favours, Vivian's stall, Hazel's
## and Pip's mornings wait) only while you can still go, or once you went (blocks_day).
## Standing goes to one partner row, "The town's festivals" (MS.PARTNERS "festivals"; added, once per festival per
## year).
## State in flags: fs_<k>_<y> = what came of it ({d, pts, ...}); fs_told_<day> (the morning's word).

const MS := preload("res://autoload/mall_standing.gd")
const LK := preload("res://autoload/larkspur.gd")
const FD := preload("res://scenes/hub/founders_day.gd")
const BL := preload("res://scenes/booth/booth_logic.gd")

const SCRIPT := "rw22_festivals"
const EVERY := 84
## open: the earliest you can set off; last: the latest; end: when it's over; mins: what it takes, there and back.
const FEST := {
	"porch": {"first": 20, "name": "Porch Sale Saturday", "short": "Porch Sale", "place": "the hill road", "open": 480, "last": 720, "end": 780, "mins": 150,
		"when": "8 AM till 1", "col": Color("#6f8a6a"), "bg": "porch_sale",
		"what": "Every porch on the hill road has a card table out: five with something worth a look, one piece each, priced to clear. One looks too good to be true."},
	"social": {"first": 62, "name": "The Harvest Social", "short": "Harvest Social", "place": "St. Brigid's hall, Ferry Street", "open": 780, "last": 990, "end": 1080, "mins": 120,
		"when": "1 till 6", "col": Color("#a0522d"), "bg": "parish_hall",
		"what": "The tea dance at St. Brigid's parish hall. The raffle's for the roof: give a piece as the top prize, and the hall hears the Nest's name."},
	"boats": {"first": 69, "name": "Candle Boats", "short": "Candle Boats", "place": "the old works landing", "open": 1020, "last": 1170, "end": 1260, "mins": 90,
		"when": "from 5 PM", "col": Color("#3f5f8f"), "bg": "candle_boats",
		"what": "At dusk the town floats candle boats down from the old works landing. There's a table for things the river gave back: bring the town's past."},
}
const ORDER := ["porch", "social", "boats"]

const PORCH_TABLES := 5
const PORCH_LO := 0.45
const PORCH_HI := 0.75
## The good table: a rare piece at about GOOD_FRAC of what it'd be worth as the real thing, a copy GOOD_COPY of the time.
const GOOD_AT := 3
const GOOD_FRAC := 0.5
const GOOD_COPY := 0.4
const SOCIAL_GO := 2
## The raffle prize's real worth -> points: [at least, points], best first.
const SOCIAL_PRIZE := [[600, 5], [300, 4], [150, 3], [60, 2], [1, 1]]
const SOCIAL_STORY_MIN := 60
const SOCIAL_CAP := 8
## The hall talks for a week: +1% browsers per SOCIAL_BOOST_PER of the prize's real worth, SOCIAL_BOOST_CAP at most.
const SOCIAL_BOOST_DAYS := 7
const SOCIAL_BOOST_PER := 60.0
const SOCIAL_BOOST_CAP := 0.06
const BOATS_GO := 1
const BOATS_MAX := 2
const BOATS_CAP := 7
const PARTNER_KEY := "festivals"

# =============================================================================================
# The calendar
# =============================================================================================
static func def(k: String) -> Dictionary:
	return FEST.get(k, {})

## The year of festival k that day d belongs to: today's if it's on, otherwise the NEXT one (the day after year 1's
## porch sale already counts toward year 2's: year_of(21, "porch") == 2). went()/result() on the day ask today's.
static func year_of(d: int, k: String) -> int:
	var first := int(def(k).get("first", 1))
	return 1 if d <= first else (d - first - 1) / EVERY + 2

static func day_of(k: String, y: int) -> int:
	return int(def(k).get("first", 1)) + (maxi(1, y) - 1) * EVERY

## The festival on day d ("" for none), whatever the year.
static func on(d := -1) -> String:
	if d < 0:
		d = GameState.day
	for k in ORDER:
		var first := int(FEST[k].first)
		if d >= first and (d - first) % EVERY == 0:
			return str(k)
	return ""

## The next festival on or after day d: {k, day} ({} never: there's always one within the year).
static func next_from(d := -1) -> Dictionary:
	if d < 0:
		d = GameState.day
	for i in range(0, EVERY + 1):
		var k := on(d + i)
		if k != "":
			return {"k": k, "day": d + i}
	return {}

static func _f() -> Dictionary:
	return GameState.flags

static func key(k: String, y: int) -> String:
	return "fs_%s_%d" % [k, y]

## What came of year y's festival k ({} if you didn't go).
static func result(k: String, y: int) -> Dictionary:
	var r = _f().get(key(k, y), null)
	return r if typeof(r) == TYPE_DICTIONARY else {}

static func went(k: String, y: int) -> bool:
	return _f().has(key(k, y))

## How many festivals you've been to (all years).
static func count() -> int:
	var n := 0
	for f in _f():
		if str(f).begins_with("fs_") and typeof(_f()[f]) == TYPE_DICTIONARY:
			n += 1
	return n

## Whether the town holds festivals for you on day d: in the season, or once you're playing on; not after
## a game over; not on the season's last weekend; not on a day a story beat already owns.
static func held_on(d := -1) -> bool:
	if d < 0:
		d = GameState.day
	var f := _f()
	if bool(f.get("game_over", false)):
		return false
	if bool(f.get("season_over", false)) and not bool(f.get("free_play", false)):
		return false
	if d > GameState.SEASON_DAYS and not bool(f.get("free_play", false)):
		return false
	if on(d) == "":
		return false
	# r2: CH.story_day asks this every frame the People page / a chat slip is built: remember the answer for this
	# frame and this state of the day (the clock, the flags)
	var ck := "%d|%d|%d|%d|%d" % [Engine.get_process_frames(), GameState.day, GameState.minute, d, f.size()]
	if _held_key == ck:
		return _held_val
	if _ch == null:
		_ch = load("res://autoload/chapters.gd")
	_held_val = not (str(_ch.story_day(d, false)) in ["beat", "finale"])
	_held_key = ck
	return _held_val

static var _ch: GDScript = null
static var _held_key := ""
static var _held_val := false

## Whether day d is the town's (CH.story_day's "town": friends' chapters and the like wait): a festival day ahead, or
## today while it's open (or once you went); not today before it opens (a morning chapter or the riverbank can
## still happen: the flyer says when), once it's over unvisited, or when you've said no.
static func blocks_day(d := -1) -> bool:
	if d < 0:
		d = GameState.day
	if not held_on(d):
		return false
	if d != GameState.day:
		return true
	var k := on(d)
	if went(k, year_of(d, k)) and int(result(k, year_of(d, k)).get("d", -1)) == d:
		return true
	if _f().get("fs_skip_%d" % d, 0):
		return false
	return enter_reason(k) == ""

## Today's festival if it's held ("" otherwise).
static func today() -> String:
	return on() if held_on() else ""

## Why you can't set off for today's festival now ("" = you can): "none", "done", "early", "late".
static func enter_reason(k := "") -> String:
	if k == "":
		k = today()
	if k == "" or k != today():
		return "none"
	if went(k, year_of(GameState.day, k)):
		return "done"
	var d := def(k)
	if GameState.minute < int(d.open):
		return "early"
	if GameState.minute > int(d.last) or GameState.minutes_left_today() < int(d.mins) / 2:
		return "late"
	return ""

## The flyer's lines: {k, title, when, status, can, tomorrow} or {} (nothing on today or tomorrow).
static func flyer() -> Dictionary:
	var k := today()
	var tomorrow := false
	if k == "":
		var t := on(GameState.day + 1)
		if t != "" and held_on(GameState.day + 1) and GameState.minutes_left_today() > 0:
			k = t
			tomorrow = true
	if k == "":
		return {}
	var d := def(k)
	var why := "" if tomorrow else enter_reason(k)
	var status := ""
	match why:
		"":
			status = "Tap to go · %s" % _hours_short(int(d.mins))
		"early":
			status = "From %s · %s" % [Palette.time_str(int(d.open)), _hours_short(int(d.mins))]
		"late":
			status = "Over for this year" if GameState.minute >= int(d.end) else "Too late to set off"
		"done":
			status = "You went this year"
	if tomorrow:
		status = "Tomorrow, %s" % str(d.when)
	return {"k": k, "title": str(d.name), "place": str(d.place), "when": str(d.when), "status": status, "can": why == "" and not tomorrow,
		"tomorrow": tomorrow, "why": why, "col": d.col}

## "2½ h", "1½ h", "2 h": the flyer's short form.
static func _hours_short(m: int) -> String:
	var h := m / 60
	var half := m % 60 >= 30
	return ("%d½ h" % h if h > 0 else "½ h") if half else "%d h" % h

static func _hours(m: int) -> String:
	if m % 60 == 0:
		return "%d hours" % (m / 60) if m > 60 else "an hour"
	return "%s hours" % ("%.1f" % (m / 60.0)).trim_suffix(".0") if m > 90 else "an hour and a half"

## The morning's word, once a day: the day before ("Tomorrow ...") and on the day. "" when there's nothing.
static func morning_line() -> String:
	var fl := flyer()
	if fl.is_empty() or _f().has("fs_told_%d" % GameState.day):
		return ""
	_f()["fs_told_%d" % GameState.day] = 1
	var d := def(str(fl.k))
	if bool(fl.tomorrow):
		return "Tomorrow: %s, %s, %s. It's pinned on your map." % [str(d.name), str(d.place), str(d.when)]
	if str(fl.why) in ["", "early"]:
		return "Today: %s, %s, %s. Tap the flyer on your map to go." % [str(d.name), str(d.place), str(d.when)]
	return ""

## rw22 (missing rent ends the game): what the festival's confirm and card say about the rent when it's due tonight or
## tomorrow night ("" otherwise), and what the till must keep (0 when rent's further off).
static func rent_keep() -> int:
	if GameState.days_until_rent() > 1:
		return 0
	return GameState.rent_for_week((GameState.day - 1) / 7 + 1)

## The rent line's colour: red while the till is within twice the rent, quiet ink when it's comfortably covered.
static func rent_col() -> Color:
	return Color("#b84a3a") if GameState.money < rent_keep() * 2 else Palette.INK_SOFT

static func rent_line() -> String:
	var k := rent_keep()
	if k <= 0:
		return ""
	var when := "tonight" if GameState.days_until_rent() == 0 else "tomorrow night"
	if GameState.money >= k:
		return "Rent %s is due %s; the till holds %s." % [Palette.money_str(k), when, Palette.money_str(GameState.money)]
	return "Rent %s is due %s and the till holds %s: %s short. A rent the till can't cover ends the lease." % [Palette.money_str(k), when, Palette.money_str(GameState.money), Palette.money_str(k - GameState.money)]

# =============================================================================================
# Porch Sale Saturday: the tables
# =============================================================================================
const PORCH_FOLK := ["The Hendersons", "Mrs. Pruitt", "The Ostrowski boys", "A house with a FREE box", "Mr. and Mrs. Vance",
	"A porch with a parrot", "The Kowalski twins", "The yellow house", "Mr. Oyelaran", "The Brandt sisters"]

static func _rng(k: String, y: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = absi(hash("%s|fest|%s|%d" % [str(GameState.stats.get("run_id", "")), k, y]))
	return r

## This year's tables: [{i, who, inst, price, theme, good}] (seeded by the save and the year; the same if you look
## twice). Nothing's appraised; a copy is priced like the real thing (as the thrift's stickers are). Table GOOD_AT is
## the good one: a rare piece at about half what it'd fetch as the real thing, and GOOD_COPY of the time a copy.
static func porch_tables(y := -1) -> Array:
	if y < 0:
		y = year_of(GameState.day, "porch")
	var rng := _rng("porch", y)
	var out: Array = []
	var folk: Array = PORCH_FOLK.duplicate()
	# a regular on first-name terms may have a table out (one of them, if any)
	var regs: Array = []
	var RG = load("res://autoload/regulars.gd")
	for cid in RG.ids():
		if RG.stage(str(cid)) >= 1:
			regs.append(str(cid))
	var reg_at := -1
	if not regs.is_empty():
		reg_at = [0, 1, 4][rng.randi() % 3]
	for i in PORCH_TABLES:
		var good := i == GOOD_AT
		var filters := {"min_rarity": 3, "max_rarity": 4, "no_story": true} if good else {"min_rarity": 2, "max_rarity": 3, "no_story": true}
		var inst: Dictionary = {}
		if i == 2:
			# one table has something of the town's own past on it (porches are where it turns up)
			var town: Array = []
			for id in FD.THEME_TOWN:
				var df: Dictionary = ItemDB.get_def(str(id))
				if not df.is_empty() and int(df.get("rarity", 1)) <= 3 and not str(id).begins_with("lpw_") and not str(id).begins_with("flood_"):
					town.append(str(id))
			if not town.is_empty():
				inst = ItemDB.make_instance(str(town[rng.randi() % town.size()]), "estate", rng)
		if inst.is_empty():
			for tries in 6:
				inst = ItemDB.roll_item("estate", rng, filters)
				if not inst.is_empty() and not LK.is_piece(str(inst.get("id", ""))) and str(ItemDB.get_def(str(inst.id)).get("set_id", "")) != "larkspur":
					break
				inst = {}
		if inst.is_empty():
			continue
		# the good table's piece is a copy GOOD_COPY of the time; the others are what the roll made them
		if good:
			inst["authentic"] = rng.randf() >= GOOD_COPY
		var basis := float(worth_as_real(inst))
		var price := maxi(2, BL.nice(basis * (rng.randf_range(GOOD_FRAC - 0.05, GOOD_FRAC + 0.05) if good else rng.randf_range(PORCH_LO, PORCH_HI))))
		var who := ""
		if i == reg_at:
			var cid: String = regs[rng.randi() % regs.size()]
			who = "%s's porch" % str(BL.cdef(cid).get("name", cid)).split(" ")[0]
		else:
			who = str(folk.pop_at(rng.randi() % folk.size()))
		inst["uid"] = "porch_%d_%d" % [y, i]
		inst["provenance"] = "Off a card table on the hill road, Porch Sale Saturday (%s)." % who.trim_suffix("'s porch")
		out.append({"i": i, "who": who, "inst": inst, "price": price, "theme": FD.theme_of(str(inst.id)), "good": good})
	return out

## What a piece would be worth as the real thing (a copy, priced the way porches and thrift stickers price them).
static func worth_as_real(inst: Dictionary) -> int:
	var g := inst.duplicate()
	g["authentic"] = true
	g.erase("hs_doc")
	return ItemDB.market_value(g)

## What you know a piece of yours to be worth: a copy you've caught at its copy price, an appraised piece at its
## estimate's middle, otherwise what it'd be worth as the real thing (never the hidden truth).
static func seen_value(it: Dictionary) -> int:
	if bool(it.get("repro_known", false)):
		return ItemDB.market_value(it)
	if bool(it.get("appraised", false)) and int(it.get("est_high", 0)) > 0:
		return BL.nice((int(it.est_low) + int(it.est_high)) * 0.5)
	return worth_as_real(it)

## A porch pick you can take: the till covers it, and (rent tonight or tomorrow night) leaves the rent in the till.
static func porch_affordable(spent_so_far: int, price: int) -> bool:
	return GameState.money - spent_so_far - price >= rent_keep()

## Buys the chosen tables' pieces (indexes into porch_tables()), never past the rent (porch_affordable). Returns
## {n, spent, names}. Porch prices aren't the market's: they stay out of the notebook.
static func porch_buy(tables: Array, pick: Array) -> Dictionary:
	var n := 0
	var spent := 0
	var names: Array = []
	for t in tables:
		if not pick.has(int(t.i)):
			continue
		if GameState.money < int(t.price) or GameState.money - int(t.price) < rent_keep():
			continue
		var inst: Dictionary = (t.inst as Dictionary).duplicate(true)
		inst.erase("uid")
		inst["paid"] = int(t.price)
		inst["source"] = "estate"
		if not GameState.spend(int(t.price), "Porch Sale Saturday: %s" % ItemDB.display_name(inst)):
			continue
		GameState.add_item(inst)
		n += 1
		spent += int(t.price)
		names.append(ItemDB.display_name(inst))
	return {"n": n, "spent": spent, "names": names}

# =============================================================================================
# The Harvest Social: the raffle
# =============================================================================================
## Pieces you could give as the raffle's top prize: your own stock that could go on show (FD._showable: not
## Larkspur, not listed, not on the bench, not set aside, not a story piece), never a keepsake, worth something as far
## as you know (seen_value: what the card shows and sorts by). "pts" is what you'd expect from what you know; attend()
## settles the real points from what it's really worth.
static func prize_candidates(n := 5) -> Array:
	var out: Array = []
	for it in GameState.inventory:
		if typeof(it) != TYPE_DICTIONARY or not FD._showable(it) or GameState.is_keepsake(it) or GameState.is_chapter_held(it):
			continue
		if BL.reserved_for_requests().has(str(it.get("uid", ""))):
			continue
		var v := seen_value(it)
		if v < 10:
			continue
		out.append({"kind": "piece", "ref": str(it.uid), "uids": [str(it.uid)], "id": str(it.id), "name": ItemDB.display_name(it),
			"value": v, "theme": FD.theme_of(str(it.id)), "keep": false, "pts": prize_points(v, FD.theme_of(str(it.id)))})
	out.sort_custom(func(a, b): return int(a.value) > int(b.value))
	# the priciest few, then the best storied one if it isn't among them
	var top: Array = out.slice(0, n)
	for c in out:
		if not top.has(c) and not (c.theme as Dictionary).is_empty() and int(c.value) >= SOCIAL_STORY_MIN:
			top[top.size() - 1] = c
			break
	return top

## A prize's points by its worth: the tiers, +1 if it tells a story and is worth SOCIAL_STORY_MIN or more (a postcard
## with a story is still a postcard).
static func prize_points(v: int, theme: Dictionary = {}) -> int:
	var p := 0
	for s in SOCIAL_PRIZE:
		if v >= int(s[0]):
			p = int(s[1])
			break
	return p + (1 if not theme.is_empty() and v >= SOCIAL_STORY_MIN else 0)

## The week after the Social, the hall talks: more browsers by the prize's real worth (BL.mall_factor).
static func social_boost(v: int) -> float:
	return minf(SOCIAL_BOOST_CAP, 0.01 * floorf(float(v) / SOCIAL_BOOST_PER))

static func factor(d := -1) -> float:
	if d < 0:
		d = GameState.day
	var b = _f().get("fs_boost", null)
	if typeof(b) != TYPE_DICTIONARY or d <= int(b.get("from", 0)) or d > int(b.get("from", 0)) + SOCIAL_BOOST_DAYS:
		return 1.0
	return 1.0 + float(b.get("x", 0.0))

static func regular_friends() -> int:
	var RG = load("res://autoload/regulars.gd")
	var n := 0
	for cid in RG.ids():
		if RG.is_friend(str(cid)):
			n += 1
	return n

static func social_points(prize: Dictionary) -> int:
	var n := SOCIAL_GO
	if not prize.is_empty():
		n += int(prize.get("pts", 0))
	if regular_friends() >= 2:
		n += 1
	return mini(SOCIAL_CAP, n)

# =============================================================================================
# Candle Boats: the table
# =============================================================================================
## Pieces of the town's or the pottery's past you could put on the landing's table (the riverbank's finds are the
## town's: FD.THEME_TOWN). A known copy stays home. Sorted by how strong the link is, then by worth as you know it.
static func table_candidates(n := 5) -> Array:
	var out: Array = []
	for it in GameState.inventory:
		if typeof(it) != TYPE_DICTIONARY or not FD._showable(it) or bool(it.get("repro_known", false)):
			continue
		var th := FD.theme_of(str(it.id))
		if th.is_empty() or not (str(th.kind) in ["town", "agnes"]):
			continue
		out.append({"kind": "piece", "ref": str(it.uid), "uids": [str(it.uid)], "id": str(it.id), "name": ItemDB.display_name(it),
			"value": seen_value(it), "theme": th, "keep": GameState.is_keepsake(it), "pts": boat_points(it), "papers": it.has("hs_doc")})
	out.sort_custom(func(a, b): return int(a.pts) > int(b.pts) or (int(a.pts) == int(b.pts) and int(a.value) > int(b.value)))
	return out.slice(0, n)

## How strong a piece's link to the river is: the town's past 1; the pottery's, or what the river itself gave back
## (the works' wares, the flood's leavings) 2; +1 with the Historical Society's papers on it.
static func boat_points(it: Dictionary) -> int:
	var id := str(it.get("id", ""))
	var th := FD.theme_of(id)
	var p := 2 if (str(th.get("kind", "")) == "agnes" or id.begins_with("lpw_") or id.begins_with("flood_")) else 1
	if typeof(it.get("hs_doc", null)) == TYPE_DICTIONARY and not bool(it.hs_doc.get("copy", false)):
		p += 1
	return p

static func boats_points(shown: Array) -> int:
	var n := BOATS_GO
	for c in shown.slice(0, BOATS_MAX):
		n += int(c.get("pts", 1))
	return mini(BOATS_CAP, n)

## Hazel writes up the FIRST piece you put on the table (if the Society's open to you and it's one she'd look up; else
## the next). A copy, she finds out. Returns the research result ({} when nothing was written up).
static func boats_hazel(shown: Array) -> Dictionary:
	var HS = load("res://autoload/society.gd")
	if not HS.unlocked():
		return {}
	for c in shown:
		var it := GameState.get_item(str(c.get("ref", "")))
		if it.is_empty() or str(HS.block_reason(it, "research")) != "":
			continue
		var r: Dictionary = HS.research(it, false)
		if bool(r.get("ok", false)):
			r["name"] = ItemDB.display_name(it)
			return r
	return {}

# =============================================================================================
# Going (pure logic: tests and the econ sim call attend() directly; the hub's go() plays it)
# =============================================================================================
## Records year y's festival k: standing to the partner row, the flags the scenes read. `pick` is the twist's
## choice: porch -> table indexes to buy; social -> [] or [prize candidate]; boats -> up to BOATS_MAX table
## candidates (Hazel writes up the first). Spends the clock unless `spend_time` is false. Returns {k, y, pts, ...}.
static func attend(k: String, pick: Array = [], spend_time := true) -> Dictionary:
	var y := year_of(GameState.day, k)
	var f := _f()
	if went(k, y):
		return {"k": k, "y": y, "pts": 0, "again": true}
	var r := {"k": k, "y": y, "d": GameState.day, "pts": 0}
	f["fs_year"] = y
	match k:
		"porch":
			var b := porch_buy(porch_tables(y), pick)
			r["n"] = int(b.n)
			r["spent"] = int(b.spent)
			f["fs_porch_n"] = int(b.n)
		"social":
			var prize: Dictionary = pick[0] if not pick.is_empty() else {}
			var real := 0
			if not prize.is_empty():
				var it := GameState.get_item(str(prize.ref))
				if it.is_empty():
					prize = {}
				else:
					# settled by what it's really worth (a copy nobody caught is a copy's prize), never what the card guessed
					real = ItemDB.market_value(it)
					prize = prize.duplicate()
					prize["pts"] = prize_points(real, FD.theme_of(str(it.id)))
					GameState.remove_item(str(prize.ref), "raffle", "the Harvest Social's raffle")
					GameState.stats["fs_given"] = int(GameState.stats.get("fs_given", 0)) + real
					var bx := social_boost(real)
					if bx > 0.0:
						f["fs_boost"] = {"from": GameState.day, "x": bx}
					r["boost"] = bx
			r["pts"] = social_points(prize)
			r["prize"] = str(prize.get("name", ""))
			r["value"] = real
			f["fs_prize"] = 0 if prize.is_empty() else (3 if real >= 150 else (2 if real >= 60 else 1))
			f["fs_prize_name"] = str(prize.get("name", ""))
		"boats":
			var shown: Array = []
			for c in pick.slice(0, BOATS_MAX):
				var it := GameState.get_item(str(c.get("ref", "")))
				if not it.is_empty():
					var cc: Dictionary = c.duplicate()
					cc["pts"] = boat_points(it)
					shown.append(cc)
			r["pts"] = boats_points(shown)
			r["shown"] = shown.size()
			var hz := boats_hazel(shown)
			r["hazel"] = str(hz.get("name", ""))
			r["copy"] = bool(hz.get("copy", false))
			f["fs_shown"] = shown.size()
			f["fs_hazel"] = 0 if hz.is_empty() else (2 if bool(hz.get("copy", false)) else 1)
	if int(r.pts) > 0:
		var d := MS.data()
		d.extra[PARTNER_KEY] = int(d.extra.get(PARTNER_KEY, 0)) + int(r.pts)
	f[key(k, y)] = r
	GameState.stats["fs_went"] = int(GameState.stats.get("fs_went", 0)) + 1
	if spend_time:
		GameState.advance_time(mini(int(def(k).mins), maxi(0, GameState.minutes_left_today())))
	return r

## What the scenes read besides the outcome: Hazel at the landing (the Society's open to you), Walt's stage.
static func _scene_flags() -> void:
	_f()["fs_hazel_on"] = 1 if load("res://autoload/society.gd").unlocked() else 0
	_f()["rg_walt"] = int(load("res://autoload/regulars.gd").stage("walt"))

## The hub's flyer tapped: ask, go, the scene, the twist, the outcome. Await it.
static func go() -> bool:
	var k := today()
	if k == "" or enter_reason(k) != "":
		return false
	Toast.clear_key("festival_morning", true)
	var d := def(k)
	var minding := bool(GameState.dot_minding.get("on", false))
	var body := "[b]%s[/b], %s. %s\n\nIt takes about [b]%s[/b]. %s" % [str(d.place).left(1).to_upper() + str(d.place).substr(1), str(d.when), str(d.what), _hours(int(d.mins)),
		"Dot minds the booth while you're out." if minding else "The booth's shut while you're out (Dot isn't minding it today)."]
	var rl := rent_line()
	if rl != "":
		body += "\n\n[color=#%s][b]%s[/b][/color]" % [rent_col().to_html(false), rl]
	var ok: bool = await ConfirmDialog.ask(str(d.name), body, "Go", "Not this year", "teal")
	if not ok:
		# said no: the day's the friends' again (blocks_day)
		_f()["fs_skip_%d" % GameState.day] = 1
		return false
	var y := year_of(GameState.day, k)
	_f()["fs_year"] = y
	_scene_flags()
	await Flourish.play(str(d.name), "%s  ·  %s" % [Palette.weekday(GameState.day), str(d.place)], 1.2)
	await VN.play(SCRIPT, k)
	var FC = load("res://scenes/hub/festival_card.gd")
	var pick: Array = await FC.present(k)
	var r := attend(k, pick)
	await VN.play(SCRIPT, k + "_end")
	var line := ""
	match k:
		"porch":
			line = "Porch Sale Saturday: %d piece%s home for %s." % [int(r.n), "" if int(r.n) == 1 else "s", Palette.money_str(int(r.spent))] if int(r.n) > 0 else "Porch Sale Saturday: a good walk, and nothing you couldn't leave."
		"social":
			line = "The Harvest Social: the Nest's name +%d" % int(r.pts)
			if float(r.get("boost", 0.0)) > 0.0:
				line += "  ·  the hall's talking: +%d%% browsers this week" % int(round(float(r.boost) * 100.0))
		"boats":
			line = "Candle Boats: the Nest's name +%d" % int(r.pts)
			if str(r.hazel) != "":
				line += "  ·  Hazel wrote up the %s" % str(r.hazel)
	Toast.show_toast(line, "good", "sparkle", 6.0, "festival")
	if GameState.autosave_enabled:
		GameState.autosave("festival")
	return true
