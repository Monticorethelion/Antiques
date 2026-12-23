extends RefCounted
## Rework step 22: the free-play year (Continue mode) as a year, not an afterthought.
##   const YE := preload("res://scenes/hub/year_end.gd")
##
## Dot's list (the free-play years' sink): each year three things the Nest could use (year 2: the glass, the sign, the
## tea corner; year 3: the upstairs gallery, the lamps, the mural; from year 4 a yearly three whose browsers last the
## year: the city paper, the county fair, the roof fund), plus anything done-for-good still waiting. Each lifts the whole
## mall: a few more browsers (PROJECTS[].factor, in BL.mall_factor via factor(d)) and a row on the Mall Standing
## (MS.PARTNERS "projects"). Priced for a $15-60k bank, never past the next rent (keep_back). In a free-play year the
## Nest's name past its tier brings people too (name_factor: +1% per 25 points over the next tier's mark, +8% at most),
## so points still do something when the set (and so the tier) is out of reach.
## Always open while you play on: the Office's books ("Dot's list" button, office/ledger_board.gd), and the hub
## planner's note while something's affordable. Besides, Dot brings it to you:
##   "list"  the first morning after you choose Continue (not the ending's own morning): Dot's scene
##           (rw22_festivals.vn ye_list) and the card (year_card.gd, list mode)
##   "end"   each free-play year's end: the morning after its last day (day 169, 253, ...; or the first morning
##           you play within the week after): Dot buys breakfast at the diner (ye_end, by the Nest's tier) and the
##           year card: the year in the ledger (what you sold this year, the best sale, the Larkspur pieces, the
##           Nest's tier, the town's days you went to, your friends), then her list again.
## Flags: ye_list (day), ye_end_<y> (day), ye_snap ({y, sold, n, fs, from}: the year's starting figures),
## proj_<id> (day funded).

const MS := preload("res://autoload/mall_standing.gd")
const LK := preload("res://autoload/larkspur.gd")

const SCRIPT := "rw22_festivals"
const YEAR := 84
## Days after a year's end that its card still waits for you (a save loaded a little late still gets it).
const GRACE := 6
## Every project: name, cost, the Nest's name (pts), browsers (factor every day, weekend at weekends), Dot's blurb, what
## it does in words. "year" is the free-play year whose list it's on (2, 3; 0 = the yearly list from year 4 on), "lasts"
## "always" (done for good) or "year" (a yearly one: its browsers last the year it's paid for; next year it's back on
## the list, so the late years keep a sink with a reason).
const PROJECTS := {
	"glass": {"year": 2, "lasts": "always", "name": "New glass for the front doors and the skylight", "cost": 3500, "pts": 3, "factor": 1.03, "weekend": 1.0,
		"blurb": "The old panes are yellow with forty years of smoke. Clear glass and the aisle's full of daylight: people stay longer.",
		"effect": "+3% browsers every day"},
	"sign": {"year": 2, "lasts": "always", "name": "The Nest's sign re-gilded and lit", "cost": 5000, "pts": 3, "factor": 1.02, "weekend": 1.0,
		"blurb": "The magpie on the sign lost its gold leaf in 1989. A sign-writer from the city, and a lamp so it reads after dark.",
		"effect": "+2% browsers every day"},
	"tearoom": {"year": 2, "lasts": "always", "name": "A tea corner by the stairs, with Rhoda's pies", "cost": 8000, "pts": 4, "factor": 1.0, "weekend": 1.06,
		"blurb": "Four tables, a counter and Rhoda's cherry pie on Saturdays and Sundays. Families make a day of it, and every stall feels it.",
		"effect": "+6% browsers at weekends"},
	"upstairs": {"year": 3, "lasts": "always", "name": "The back stairs mended and the upstairs gallery opened", "cost": 9000, "pts": 4, "factor": 1.03, "weekend": 1.0,
		"blurb": "Eleven stalls under the roof, shut since the stairs failed an inspection in 2003. Open them and the aisle becomes a loop.",
		"effect": "+3% browsers every day"},
	"lamps": {"year": 3, "lasts": "always", "name": "Brass lamps down the aisle, like the 1952 photograph", "cost": 4500, "pts": 2, "factor": 1.02, "weekend": 1.0,
		"blurb": "Hazel has the photograph: the aisle lit like a station concourse. A foundry in the city still casts the same shade.",
		"effect": "+2% browsers every day"},
	"mural": {"year": 3, "lasts": "always", "name": "Larkspur painted on the river wall", "cost": 7000, "pts": 4, "factor": 1.0, "weekend": 1.05,
		"blurb": "The blank wall that faces the falls, and Agnes's flower on it, ten feet high. People walk down from the bridge to see it.",
		"effect": "+5% browsers at weekends"},
	"paper": {"year": 0, "lasts": "year", "name": "A quarter page in the city paper, every Saturday", "cost": 3000, "pts": 1, "factor": 1.04, "weekend": 1.0,
		"blurb": "Dot writes the advert herself. It always mentions the pie. City people come for the pie and leave with a sideboard.",
		"effect": "+4% browsers every day, this year"},
	"fair": {"year": 0, "lasts": "year", "name": "The county antiques fair in the Nest's car park", "cost": 6000, "pts": 2, "factor": 1.0, "weekend": 1.08,
		"blurb": "Thirty trestle tables, a marquee and a man who sells kettle corn. The fair's crowd walks straight in out of the rain.",
		"effect": "+8% browsers at weekends, this year"},
	"roof": {"year": 0, "lasts": "year", "name": "The roof fund (it is always the roof)", "cost": 5000, "pts": 4, "factor": 1.0, "weekend": 1.0,
		"blurb": "Slates, flashing and the skylight's leading. Nobody comes to see a roof. Everybody notices when it isn't there.",
		"effect": "the Nest's name, and a dry aisle"},
}
const LIST_Y2 := ["glass", "sign", "tearoom"]
const LIST_Y3 := ["upstairs", "lamps", "mural"]
const LIST_YEARLY := ["paper", "fair", "roof"]
## (kept for old callers: year 2's list)
const ORDER := LIST_Y2
const PARTNER_KEY := "projects"
## rw22 r2: in a free-play year, the Nest's name past what its tier needs still brings people in: every NAME_STEP
## points over the next tier's mark (Landmark's own, once there) is NAME_PER more browsers, NAME_CAP at most.
const NAME_STEP := 25
const NAME_PER := 0.01
const NAME_CAP := 0.08

static func _f() -> Dictionary:
	return GameState.flags

static func playing_on() -> bool:
	return bool(_f().get("free_play", false)) and not bool(_f().get("game_over", false))

## The year a day is in (1 = the season, 2 = the first free-play year ...): the same count as SE.week_name().
static func year_of(d := -1) -> int:
	if d < 0:
		d = GameState.day
	return (maxi(1, d) - 1) / YEAR + 1

## The year that just ended, if today is within GRACE days of a free-play year's end (0 otherwise). Year 1's end
## is the season's own ending.
static func ended_year(d := -1) -> int:
	if d < 0:
		d = GameState.day
	var y := year_of(d) - 1
	if y < 2:
		return 0
	var start := y * YEAR + 1
	return y if d >= start and d <= start + GRACE else 0

## What's due this morning: "end", "list" or "".
static func due() -> String:
	if not playing_on() or GameState.minutes_left_today() <= 0:
		return ""
	var y := ended_year()
	if y >= 2 and not _f().has("ye_end_%d" % y):
		return "end"
	if not _f().has("ye_list") and GameState.day > int(_f().get("free_play_from", GameState.day)):
		return "list"
	return ""

## The year's starting figures, for its card at the end (SE.continue_year takes the first; each year's end the next).
static func snapshot(y := -1) -> void:
	if y < 0:
		y = year_of()
	_f()["ye_snap"] = {"y": y, "sold": int(GameState.stats.get("sold_total", 0)), "n": int(GameState.stats.get("sold_count", 0)),
		"fs": int(GameState.stats.get("fs_went", 0)), "from": GameState.day, "proj_n": int(GameState.stats.get("proj_n", 0)),
		"proj_spent": int(GameState.stats.get("proj_spent", 0))}

## The card's figures for year y (from its snapshot; an older save without one counts from the beginning).
static func year_stats(y: int) -> Dictionary:
	var sn = _f().get("ye_snap", {})
	if typeof(sn) != TYPE_DICTIONARY or int(sn.get("y", -1)) != y:
		sn = {"sold": 0, "n": 0, "fs": 0, "proj_n": 0, "proj_spent": 0}
	var friends := 0
	var FR = load("res://autoload/friendship.gd")
	for npc in FR.friends():
		if GameState.friend_tier(str(npc)) >= 4:
			friends += 1
	var RG = load("res://autoload/regulars.gd")
	var regs := 0
	for cid in RG.ids():
		if RG.is_friend(str(cid)):
			regs += 1
	return {"y": y, "sold": int(GameState.stats.get("sold_total", 0)) - int(sn.get("sold", 0)),
		"n": int(GameState.stats.get("sold_count", 0)) - int(sn.get("n", 0)),
		"fs": int(GameState.stats.get("fs_went", 0)) - int(sn.get("fs", 0)),
		"proj_n": int(GameState.stats.get("proj_n", 0)) - int(sn.get("proj_n", 0)),
		"proj_spent": int(GameState.stats.get("proj_spent", 0)) - int(sn.get("proj_spent", 0)),
		"best": int(GameState.stats.get("best_sale", 0)), "best_name": str(GameState.stats.get("best_sale_name", "")),
		"pieces": MS.pieces_held(), "tier": MS.tier(), "tier_name": MS.tier_name(), "kindred": friends, "regulars": regs,
		"money": GameState.money}

# =============================================================================================
# Dot's list: the projects
# =============================================================================================
## A project's flag: proj_<id> for one done for good, proj_<id>_<year> for a yearly one.
static func flag_key(id: String, y := -1) -> String:
	if str(PROJECTS.get(id, {}).get("lasts", "always")) == "year":
		return "proj_%s_%d" % [id, year_of() if y < 0 else y]
	return "proj_" + id

static func funded(id: String, y := -1) -> bool:
	return _f().has(flag_key(id, y))

## This year's list (year y, default now): its own three, then anything done-for-good from an earlier year's list
## still waiting. Years 4 on: the yearly three. Empty outside free play.
static func list(y := -1) -> Array:
	if y < 0:
		y = year_of()
	var out: Array = []
	if y >= 4:
		out.append_array(LIST_YEARLY)
	elif y == 3:
		out.append_array(LIST_Y3)
	else:
		out.append_array(LIST_Y2)
	if y >= 3:
		for id in LIST_Y2 + (LIST_Y3 if y >= 4 else []):
			if not funded(str(id)):
				out.append(str(id))
	return out

## How many on this year's list are still to do.
static func open_count() -> int:
	var n := 0
	if not playing_on():
		return 0
	for id in list():
		if not funded(str(id)):
			n += 1
	return n

## What the till must keep back: the next rent (and anything collected with it), so a project never costs the lease.
static func keep_back() -> int:
	return GameState.next_rent() + int(_f().get("dot_loan", 0))

static func can_fund(id: String) -> String:
	if not PROJECTS.has(id):
		return "Not on Dot's list."
	if funded(id):
		return "Done." if str(PROJECTS[id].lasts) == "always" else "Done this year."
	if not playing_on():
		return "After the season."
	if not list().has(id):
		return "Not on this year's list."
	if GameState.money - int(PROJECTS[id].cost) < keep_back():
		return "Keep %s for rent." % Palette.money_str(keep_back()) if GameState.money >= int(PROJECTS[id].cost) else "Not enough in the till yet."
	return ""

static func fund(id: String) -> bool:
	if can_fund(id) != "":
		return false
	var p: Dictionary = PROJECTS[id]
	if not GameState.spend(int(p.cost), "Dot's list: %s" % str(p.name)):
		return false
	_f()[flag_key(id)] = GameState.day
	var d := MS.data()
	d.extra[PARTNER_KEY] = int(d.extra.get(PARTNER_KEY, 0)) + int(p.pts)
	GameState.stats["proj_spent"] = int(GameState.stats.get("proj_spent", 0)) + int(p.cost)
	GameState.stats["proj_n"] = int(GameState.stats.get("proj_n", 0)) + 1
	return true

## More browsers through the Nest's doors on day d from what's been done (BL.mall_factor), times the Nest's name past
## its tier (name_factor).
static func factor(d := -1) -> float:
	if d < 0:
		d = GameState.day
	var x := 1.0
	var weekend := GameState.weekday_index(d) >= 5
	for id in PROJECTS:
		var fd := -1
		if str(PROJECTS[id].lasts) == "year":
			fd = int(_f().get("proj_%s_%d" % [id, year_of(d)], -1))
		else:
			fd = int(_f().get("proj_" + str(id), -1))
		if fd < 0 or d < fd:
			continue
		x *= float(PROJECTS[id].factor)
		if weekend:
			x *= float(PROJECTS[id].weekend)
	return x * name_factor()

## The Nest's name past its tier, in a free-play year: points over the next tier's mark (or Landmark's, once there).
static func name_over() -> int:
	if not playing_on():
		return 0
	var marks := [MS.TALKED, MS.DEST, MS.LANDMARK, MS.LANDMARK]
	return maxi(0, MS.points() - int(marks[clampi(MS.tier(), 0, 3)]))

static func name_factor() -> float:
	return 1.0 + minf(NAME_CAP, NAME_PER * float(name_over() / NAME_STEP))

# =============================================================================================
# At the hub
# =============================================================================================
## The year's-end morning's state, before its scene: marks it seen, sets the scene's flags, returns the card's
## figures (present("end") runs open_end, the scene, the card, then close_end; tests drive the same two).
static func open_end() -> Dictionary:
	var y := ended_year()
	_f()["ye_end_%d" % y] = GameState.day
	_f()["ye_tier"] = MS.tier()
	_f()["ye_year"] = y
	return year_stats(y)

## After the year's card: the new year's figures start from here.
static func close_end(st: Dictionary) -> void:
	snapshot(int(st.get("y", ended_year())) + 1)

## Dot's list morning's state (the free-play year's first morning).
static func open_list() -> void:
	_f()["ye_list"] = GameState.day

static func present(kind: String) -> void:
	var YC = load("res://scenes/hub/year_card.gd")
	var held: bool = GameState.begin_scene()
	if kind == "end":
		var st := open_end()
		var y := int(st.y)
		await Flourish.play("Year %d at the Nest" % y, "%s  ·  breakfast at the diner" % Palette.weekday(GameState.day), 1.3)
		await VN.play(SCRIPT, "ye_end")
		await YC.present("end", st)
		close_end(st)
	elif kind == "list":
		open_list()
		await VN.play(SCRIPT, "ye_list")
		await YC.present("list", {})
	else:
		# "open": Dot's list any day you're playing on (the Office's books, the planner's note)
		await YC.present("list", {})
	GameState.end_scene(held)
	if GameState.autosave_enabled:
		GameState.autosave("year")
