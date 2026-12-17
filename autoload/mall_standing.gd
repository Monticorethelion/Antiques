extends RefCounted
## Rework step 10: Mall Standing. Not an autoload: a static helper over GameState.standing (saved).
##   const MS := preload("res://autoload/mall_standing.gd")
##
## The stake is the mall's name, not only yours. A shared standing for The Magpie's Nest, separate from
## your own reputation, in four tiers: Sleepy -> Talked about -> Destination -> Landmark. The mall never
## closes because of it: a low standing is a quiet mall and (step 11) a quieter ending.
##
## Points (points(), breakdown()):
##   Larkspur pieces   PIECE_HELD a piece you hold now, PIECE_GONE one you held once and let go. A piece
##                     counts from the FIRST day it was yours (found, given or recovered: `credit`, read
##                     from the registry's history and lk_back_<piece> too). It's a function of the state,
##                     not of events: selling a piece and buying it back again earns nothing (no farming).
##   Good trading      your best reputation (REP_STEPS), lifetime sales (SALES_STEPS), requests you
##                     fulfilled for regulars (REQ_PTS each, up to REQ_CAP) and complete sets sold
##                     (stats.sets_sold, SET_PTS each, up to SET_CAP). All lifetime highs, never lost.
##   Exhibitions       add_standing(kind, n, key): one entry per key (the same key twice counts once, at
##                     its best). Step 11 (Founders' Day) calls add_standing("exhibit", n, "founders_<year>")
##                     and add_standing("exhibit", n, FULL_SET_KEY) for the whole set on show.
## Tiers (tier_for()): Talked about at TALKED points (two pieces held, or a strong first month of
## trading plus Rosalind's sugar bowl); Destination at DEST points with DEST_MIN_PIECES pieces held and an
## exhibition, or, until step 11 builds the exhibition, DEST_ALT points (about four pieces and a good
## name); Landmark: the whole set held and exhibited (FULL_SET_KEY) at LANDMARK points.
## A tier once reached is kept (word sticks): refresh() raises GameState.standing.tier, never lowers it.
## Each new tier plays a scene the next morning at the hub (scene_due(); standing_scenes.gd).
##
## What a tier brings, to everyone at the mall (all modest: rw6's guardrails still hold):
##   visitor_factor(d)  more browsers through the mall (weekends more so): booth shifts and Dot's trickle
##   swapline_factor()  Benny's Swapline following grows: new buyers find your listings more often
##   walkin_weight()    Ike sends shoppers over from Second Chances: more walk-ins in the booth's mix
##                      (ike_sent(cid) names a few of them "sent over by Ike")
##   dot_rate_off()     Dot hires help (Pearl, from Destination): her cut comes down a little
##   dealers()          empty stalls fill with new dealers (mall_view.gd draws the floor)
##   the Gazette's feature at Destination (standing_feature.gd), the heritage listing at Landmark

const LK := preload("res://autoload/larkspur.gd")

const TIER_NAMES := ["Sleepy", "Talked about", "Destination", "Landmark"]
const TIER_IDS := ["sleepy", "talked", "destination", "landmark"]
const TIER_LINES := [
	"A sleepy mall: regulars, old-timers and a lot of empty stalls.",
	"People in town are talking about the Nest again.",
	"Folks drive in from the next county to walk the aisles.",
	"A Larkspur Falls landmark, on the county's heritage register.",
]
## Points to reach each tier (index = tier).
const TALKED := 36
const DEST := 70
const DEST_ALT := 95
const LANDMARK := 110
const DEST_MIN_PIECES := 3
## TODO(step 11): once Founders' Day exists, set this false: Destination then needs an exhibition.
const DEST_ALT_ON := true
const FULL_SET_KEY := "full_set"

const PIECE_HELD := 18
const PIECE_GONE := 9
const REP_STEPS := [30, 50, 70, 90]
const REP_PTS := 6
const SALES_STEPS := [2000, 6000, 15000]
const SALES_PTS := 4
const REQ_PTS := 2
const REQ_CAP := 10
const SET_PTS := 4
const SET_CAP := 12

## Effects by tier (index = tier). Kept modest: a Landmark mall is busier, not a different game.
const VISIT := [1.0, 1.04, 1.08, 1.12]
const WEEKEND_VISIT := [1.0, 1.08, 1.15, 1.22]
const SWAP := [1.0, 1.1, 1.2, 1.3]
const WALKIN := [1.0, 1.3, 1.5, 1.7]
const DOT_OFF := [0.0, 0.0, 0.02, 0.03]
## How many of the new dealers have taken a stall, by tier.
const DEALERS_AT := [0, 1, 3, 5]
## The mall floor: eight stalls. Yours, two old-timers, and five empty ones the new dealers fill in order.
const OLD_TIMERS := [
	{"name": "Earl Mott", "short": "Earl", "what": "fishing tackle", "col": "#5f7a8a"},
	{"name": "Gladys Pruitt", "short": "Gladys", "what": "buttons & notions", "col": "#a8708a"},
]
const DEALERS := [
	{"name": "Hal & Bev Tomczak", "short": "Tomczak", "what": "railroad lanterns", "col": "#7a5a3a"},
	{"name": "Odalys Fuentes", "short": "Fuentes", "what": "quilts & textiles", "col": "#b0573f"},
	{"name": "Winston Pryce", "short": "Pryce", "what": "clocks & watches", "col": "#3f6a5a"},
	{"name": "the Lindqvist sisters", "short": "Lindqvist", "what": "enamel & kitchenware", "col": "#4f6f9a"},
	{"name": "Ezra Bloom", "short": "Bloom", "what": "maps & old paper", "col": "#6b4a6e"},
]
## Dot's help from Destination on.
const HELPER := "Pearl Ashby"

# =============================================================================================
# State
# =============================================================================================
## GameState.standing: {v, credit:{piece_id: day first yours}, tier, tier_day:{"1": day, ...},
##  seen (highest tier whose scene has played), extra:{key: points}, exhibits:{key: day}, best}
static func data() -> Dictionary:
	var d = GameState.standing
	if typeof(d) != TYPE_DICTIONARY:
		d = {}
		GameState.standing = d
	if not d.has("v"):
		d["v"] = 1
	for k in ["credit", "tier_day", "extra", "exhibits"]:
		if not d.has(k) or typeof(d[k]) != TYPE_DICTIONARY:
			d[k] = {}
	for k in ["tier", "seen", "best"]:
		if not d.has(k):
			d[k] = 0
	return d

## A save from before Mall Standing: credit what it already did (pieces in the registry's history and
## lk_back_<piece>, its trading), set the tier silently and let the current tier's scene play once
## (the tiers below it are taken as told).
static func migrate() -> void:
	GameState.standing = {}
	data()
	_credit_all()
	var t := tier_for()
	var d := data()
	d["tier"] = t
	for i in range(1, t + 1):
		d.tier_day[str(i)] = GameState.day
	d["seen"] = maxi(0, t - 1)
	d["best"] = points()
	d["migrated"] = GameState.day

## Credits a Larkspur piece the first time it's yours (LK.move calls this; also read from the registry's
## history and lk_back_<piece>). The day is kept: the first one only.
static func credit(id: String, d := -1) -> void:
	if not LK.is_piece(id):
		return
	var c: Dictionary = data().credit
	if d < 0:
		d = GameState.day
	if not c.has(id) or int(c[id]) > d:
		c[id] = d

static func _credit_all() -> void:
	for id in LK.PIECES:
		var e := LK.entry(id)
		for h in e.get("history", []):
			if str(h.get("state", "")) == "yours":
				credit(id, int(h.get("day", GameState.day)))
		var fk := "lk_back_" + str(id).trim_prefix("larkspur_")
		if GameState.flags.has(fk):
			credit(id, int(GameState.flags[fk]))
		if LK.state(id) == "yours":
			credit(id, int(e.get("since", GameState.day)) if int(e.get("since", 0)) > 0 else GameState.day)

## Brings the standing up to date: credits pieces, raises the tier (never lowers it). Returns the tier.
## GameState.end_day calls it each night (a new tier's scene plays the next morning), load_game on load.
static func refresh() -> int:
	var d := data()
	_credit_all()
	var p := points()
	d["best"] = maxi(int(d.best), p)
	var t := tier_for()
	if t > int(d.tier):
		for i in range(int(d.tier) + 1, t + 1):
			if not d.tier_day.has(str(i)):
				d.tier_day[str(i)] = GameState.day
		d["tier"] = t
	return int(d.tier)

static func tier() -> int:
	return clampi(int(data().get("tier", 0)), 0, 3)

static func tier_name(t := -1) -> String:
	if t < 0:
		t = tier()
	return TIER_NAMES[clampi(t, 0, 3)]

static func tier_day(t: int) -> int:
	return int(data().tier_day.get(str(t), -1))

# =============================================================================================
# Points
# =============================================================================================
static func pieces_credited() -> int:
	return (data().credit as Dictionary).size()

static func pieces_held() -> int:
	return LK.count_yours()

static func piece_points() -> int:
	var n := 0
	for id in data().credit:
		n += PIECE_HELD if LK.state(str(id)) == "yours" else PIECE_GONE
	return n

static func requests_done() -> int:
	var n := 0
	for cid in GameState.customers:
		var c = GameState.customers[cid]
		if typeof(c) == TYPE_DICTIONARY:
			n += int(c.get("requests_done", 0))
	return n

static func trading_rows() -> Array:
	var br := maxi(int(GameState.stats.get("best_rep", 0)), GameState.reputation)
	var rep := 0
	for s in REP_STEPS:
		if br >= int(s):
			rep += REP_PTS
	# (Larkspur sales left out: selling a piece and buying it back is no trading)
	var sold := int(GameState.stats.get("sold_total", 0)) - int(GameState.stats.get("lk_sold_total", 0))
	var sales := 0
	for s in SALES_STEPS:
		if sold >= int(s):
			sales += SALES_PTS
	var req := mini(REQ_CAP, REQ_PTS * requests_done())
	var sets := mini(SET_CAP, SET_PTS * int(GameState.stats.get("sets_sold", 0)))
	return [["Your good name", rep], ["Sales over the counter", sales], ["Requests found for regulars", req], ["Complete sets sold", sets]]

static func trading_points() -> int:
	var n := 0
	for r in trading_rows():
		n += int(r[1])
	return n

static func extra_points() -> int:
	var n := 0
	for k in data().extra:
		n += int(data().extra[k])
	return n

static func points() -> int:
	return piece_points() + trading_points() + extra_points()

## Rows for the card: [label, points].
static func breakdown() -> Array:
	var out: Array = []
	var held := pieces_held()
	var gone := pieces_credited() - mini(held, pieces_credited())
	var lbl := "Larkspur pieces: %d of 5 held" % held
	if gone > 0:
		lbl += ", %d let go" % gone
	out.append([lbl, piece_points()])
	out.append_array(trading_rows())
	out.append(["Exhibitions", extra_points()])
	return out

# =============================================================================================
# Tiers
# =============================================================================================
static func has_exhibit(key := "") -> bool:
	var ex: Dictionary = data().exhibits
	return not ex.is_empty() if key == "" else ex.has(key)

## The tier the standing earns right now (refresh() keeps the highest ever reached).
static func tier_for() -> int:
	var p := points()
	var held := pieces_held()
	if p >= LANDMARK and held >= 5 and has_exhibit(FULL_SET_KEY):
		return 3
	if p >= DEST and held >= DEST_MIN_PIECES and (has_exhibit() or (DEST_ALT_ON and p >= DEST_ALT)):
		return 2
	if p >= TALKED:
		return 1
	return 0

## Points needed for the next tier (the gauge's goal) and what else it asks, in plain words:
## {tier, name, goal, have, needs:[...]} or {} at Landmark.
static func next_goal() -> Dictionary:
	var t := tier()
	if t >= 3:
		return {}
	var p := points()
	var needs: Array = []
	var goal := TALKED
	match t + 1:
		1:
			goal = TALKED
			if p < TALKED:
				needs.append("%d more points: a Larkspur piece, a better name, more sales or a regular's request" % (TALKED - p))
		2:
			goal = DEST_ALT if (DEST_ALT_ON and not has_exhibit()) else DEST
			if pieces_held() < DEST_MIN_PIECES:
				needs.append("%d of the Larkspur pieces in your hands (you have %d)" % [DEST_MIN_PIECES, pieces_held()])
			if p < goal:
				needs.append("%d more points" % (goal - p))
			if not DEST_ALT_ON and not has_exhibit():
				needs.append("an exhibition at the mall")
		3:
			goal = LANDMARK
			if pieces_held() < 5:
				needs.append("the whole Larkspur set in your hands (%d of 5)" % pieces_held())
			if not has_exhibit(FULL_SET_KEY):
				needs.append("the whole set on show for the town")
			if p < LANDMARK:
				needs.append("%d more points" % (LANDMARK - p))
	return {"tier": t + 1, "name": tier_name(t + 1), "goal": goal, "have": p, "needs": needs}

## The exhibition hook (step 11: Founders' Day). One entry per key, at its best: calling it again with
## the same key never adds more. kind "exhibit" also records the exhibition (has_exhibit()).
static func add_standing(kind: String, n: int, key := "") -> void:
	var d := data()
	if key == "":
		key = kind
	d.extra[key] = maxi(int(d.extra.get(key, 0)), n)
	if kind.begins_with("exhibit") and not d.exhibits.has(key):
		d.exhibits[key] = GameState.day

# =============================================================================================
# Scenes
# =============================================================================================
## The lowest tier reached whose scene hasn't played yet (0 = none).
static func scene_due() -> int:
	var d := data()
	if int(d.seen) < int(d.tier):
		return int(d.seen) + 1
	return 0

static func mark_scene(t: int) -> void:
	var d := data()
	d["seen"] = maxi(int(d.seen), t)

# =============================================================================================
# Effects
# =============================================================================================
static func visitor_factor(d := -1) -> float:
	if d < 0:
		d = GameState.day
	var wkend := Palette.weekday_short(d) in ["Sat", "Sun"]
	return float((WEEKEND_VISIT if wkend else VISIT)[tier()])

static func swapline_factor() -> float:
	return float(SWAP[tier()])

static func walkin_weight() -> float:
	return float(WALKIN[tier()])

static func dot_rate_off() -> float:
	return float(DOT_OFF[tier()])

static func dealer_count(t := -1) -> int:
	if t < 0:
		t = tier()
	return int(DEALERS_AT[clampi(t, 0, 3)])

## The new dealers who've taken stalls by tier t (default: now).
static func dealers(t := -1) -> Array:
	return DEALERS.slice(0, dealer_count(t))

## A walk-in Ike sent over from Second Chances (about one in three, from Talked about on). Stable per
## walk-in and day.
static func ike_sent(key: String) -> bool:
	return tier() >= 1 and absi(hash(key + "|ike")) % 100 < 34

## What the current tier brings, as short lines for the card.
static func effect_lines(t := -1) -> Array:
	if t < 0:
		t = tier()
	if t <= 0:
		return ["Weekday regulars and a few strangers. Five empty stalls.",
			"Raise it with Larkspur pieces back in your hands, good trading and (soon) an exhibition."]
	var out: Array = []
	out.append("More browsers: +%d%% weekdays, +%d%% weekends" % [int(round((VISIT[t] - 1.0) * 100)), int(round((WEEKEND_VISIT[t] - 1.0) * 100))])
	out.append("Benny's Swapline: buyers find you %d%% more often" % int(round((SWAP[t] - 1.0) * 100)))
	out.append("Ike sends shoppers over from Second Chances")
	var n := dealer_count(t)
	out.append("%d new dealer%s in the empty stalls" % [n, "" if n == 1 else "s"])
	if t >= 2:
		out.append("Pearl helps Dot out: her cut is down to %d%%" % int(round((float(load("res://scenes/booth/dot_minder.gd").COMMISSION) - DOT_OFF[t]) * 100)))
		out.append("The Gazette ran a feature on the Nest")
	if t >= 3:
		out.append("Heritage listed: a brass plaque by the door")
	return out
