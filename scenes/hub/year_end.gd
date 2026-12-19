extends RefCounted
## Rework step 22: the free-play year (Continue mode) as a year, not an afterthought.
##   const YE := preload("res://scenes/hub/year_end.gd")
##
## Dot's list (the free-play year's sink): three things the Nest could use, each a one-off spend that lifts the
## whole mall (success lifts everyone at the Nest, not just your booth): a few more browsers through the doors
## (PROJECTS[].factor, in BL.mall_factor via factor(d)) and a row on the Mall Standing (MS.PARTNERS "projects").
## Priced for a $15-60k bank: they pay back slowly, if at all, in booth trade (a sink with a reason, not an
## investment); the standing is the point. Offered:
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
const PROJECTS := {
	"glass": {"name": "New glass for the front doors and the skylight", "cost": 3500, "pts": 3, "factor": 1.03, "weekend": 1.0,
		"blurb": "The old panes are yellow with forty years of smoke. Clear glass and the aisle's full of daylight: people stay longer.",
		"effect": "+3% browsers every day"},
	"sign": {"name": "The Nest's sign re-gilded and lit", "cost": 5000, "pts": 3, "factor": 1.02, "weekend": 1.0,
		"blurb": "The magpie on the sign lost its gold leaf in 1989. A sign-writer from the city, and a lamp so it reads after dark.",
		"effect": "+2% browsers every day"},
	"tearoom": {"name": "A tea corner by the stairs, with Rhoda's pies", "cost": 8000, "pts": 4, "factor": 1.0, "weekend": 1.06,
		"blurb": "Four tables, a counter and Rhoda's cherry pie on Saturdays and Sundays. Families make a day of it, and every stall feels it.",
		"effect": "+6% browsers at weekends"},
}
const ORDER := ["glass", "sign", "tearoom"]
const PARTNER_KEY := "projects"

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
		"fs": int(GameState.stats.get("fs_went", 0)), "from": GameState.day}

## The card's figures for year y (from its snapshot; an older save without one counts from the beginning).
static func year_stats(y: int) -> Dictionary:
	var sn = _f().get("ye_snap", {})
	if typeof(sn) != TYPE_DICTIONARY or int(sn.get("y", -1)) != y:
		sn = {"sold": 0, "n": 0, "fs": 0}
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
		"best": int(GameState.stats.get("best_sale", 0)), "best_name": str(GameState.stats.get("best_sale_name", "")),
		"pieces": MS.pieces_held(), "tier": MS.tier(), "tier_name": MS.tier_name(), "kindred": friends, "regulars": regs,
		"money": GameState.money}

# =============================================================================================
# Dot's list: the projects
# =============================================================================================
static func funded(id: String) -> bool:
	return _f().has("proj_" + id)

static func can_fund(id: String) -> String:
	if not PROJECTS.has(id):
		return "Not on Dot's list."
	if funded(id):
		return "Done."
	if not playing_on():
		return "After the season."
	if GameState.money < int(PROJECTS[id].cost):
		return "Not enough in the till yet."
	return ""

static func fund(id: String) -> bool:
	if can_fund(id) != "":
		return false
	var p: Dictionary = PROJECTS[id]
	if not GameState.spend(int(p.cost), "Dot's list: %s" % str(p.name)):
		return false
	_f()["proj_" + id] = GameState.day
	var d := MS.data()
	d.extra[PARTNER_KEY] = int(d.extra.get(PARTNER_KEY, 0)) + int(p.pts)
	GameState.stats["proj_spent"] = int(GameState.stats.get("proj_spent", 0)) + int(p.cost)
	return true

## More browsers through the Nest's doors on day d from what's been done (BL.mall_factor).
static func factor(d := -1) -> float:
	if d < 0:
		d = GameState.day
	var x := 1.0
	var weekend := GameState.weekday_index(d) >= 5
	for id in ORDER:
		var fd := int(_f().get("proj_" + str(id), -1))
		if fd < 0 or d < fd:
			continue
		x *= float(PROJECTS[id].factor)
		if weekend:
			x *= float(PROJECTS[id].weekend)
	return x

# =============================================================================================
# At the hub
# =============================================================================================
static func present(kind: String) -> void:
	var YC = load("res://scenes/hub/year_card.gd")
	if kind == "end":
		var y := ended_year()
		_f()["ye_end_%d" % y] = GameState.day
		_f()["ye_tier"] = MS.tier()
		_f()["ye_year"] = y
		var st := year_stats(y)
		await Flourish.play("Year %d at the Nest" % y, "%s  ·  breakfast at the diner" % Palette.weekday(GameState.day), 1.3)
		await VN.play(SCRIPT, "ye_end")
		await YC.present("end", st)
		snapshot(y + 1)
	else:
		_f()["ye_list"] = GameState.day
		await VN.play(SCRIPT, "ye_list")
		await YC.present("list", {})
	if GameState.autosave_enabled:
		GameState.autosave("year")
