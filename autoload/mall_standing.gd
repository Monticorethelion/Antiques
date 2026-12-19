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
## Tiers (tier_for()): Talked about at TALKED points (two pieces held, or a couple of weeks' fair trading
## plus Rosalind's sugar bowl, or a month or so of trading alone); Destination at DEST points with
## DEST_MIN_PIECES pieces held and an exhibition (step 11: the Window Walk in week 7 or Founders' Day in
## week 11; the old no-exhibition route, DEST_ALT, is off); Landmark: the whole set held and exhibited
## (FULL_SET_KEY) at LANDMARK points, which takes the season's exhibitions and a big year's trade too.
## Typical reach days (rw11 round 2 sims): Destination expert day 50 (week 8), average day 59 (week 9);
## Landmark expert day 85 (the season's end morning), average in the free-play year, careless (whole
## set back by week 19) at year 2's Founders' Day.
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
## Round 2 (seen outside the card): night_news() -> the morning toast ("The Nest's name grows: +18
## (Larkspur creamer) · 12 to Talked about"); pin_badge() on the hub's mall pin; next_door() for the
## booth's neighbour sign; mall_remark() for a customer's line in the booth; Pearl in Dot's ledger
## (pearl_helps()); dot_pct_at(t) for every place Dot's cut is said.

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
## (round 2: Talked about at 30 with finer trading steps: an average trader gets there in week 2, a
## careless one around week 5, from trading alone; two pieces held still do it on their own.)
const TALKED := 30
## Step 11 round 2: Destination and Landmark ask more than a few pieces and one showing. Destination
## (DEST) is about three or four pieces, a good name and an exhibition (the Window Walk in week 7 or
## Founders' Day): a strong trader lands it in week 8, a steady one in week 9. Landmark (LANDMARK) is
## the whole set on show plus the season's exhibitions and a big year's trade (the top SALES_BIG
## steps): an expert gets there at the season's end, an average trader in the free-play year.
const DEST := 118
const DEST_ALT := 95
const LANDMARK := 208
const DEST_MIN_PIECES := 3
## Step 11: Founders' Day exists (scenes/hub/founders_day.gd), so Destination needs an exhibition; the
## pre-step-11 route (DEST_ALT points, no exhibition) is off. (Kept as a switch for the sims.)
const DEST_ALT_ON := false
const FULL_SET_KEY := "full_set"
## Step 11: Founders' Day, the Sunday of week 11, and every 84 days after in continue mode (the next
## year's). founders_day.gd owns the day; the standing only names it in what the next tier needs.
const FOUNDERS_FIRST := 77
const FOUNDERS_EVERY := 84
## Step 11 round 2: the Window Walk, the Sunday of week 7 (and every 84 days after): Main Street's
## shops dress their front windows and the town walks them after supper. The earlier, smaller
## exhibition (founders_day.gd owns it too: key "window_<year>").
const WINDOW_FIRST := 49
## More people through the mall on Founders' Day (booth shifts and Dot's trickle): half the town. (The
## Window Walk's crowd stays on Main Street, at the windows, after the mall has closed.)
const EVENT_VISIT := {"founders": 1.5}

const PIECE_HELD := 18
const PIECE_GONE := 9
## Good trading in small steps, so the standing moves often (the nightly toast): 8 x 3 and 6 x 2, the
## same totals as round 1's coarser steps.
const REP_STEPS := [15, 25, 35, 45, 55, 65, 75, 90]
const REP_PTS := 3
const SALES_STEPS := [750, 2000, 4000, 7000, 12000, 25000]
const SALES_PTS := 2
## Step 11 round 2: a big year's trade, worth more each (what tells an expert's season from a steady
## one by the end: Landmark's points).
const SALES_BIG := [40000, 60000, 85000]
const SALES_BIG_PTS := 5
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
## The mall floor drawn on the card is one aisle of the Nest's forty-two booths: the river-side aisle,
## booths 12 to 20 (Rosalind's 14 and the half-booth 15 among them; ch1_intro.vn: "Forty-two booths.
## Thirty-one tenants."). Yours, two old-timers, and five empty ones: the new dealers fill four of them in
## order (16, 13, 18, 20); the fifth, Ezra Bloom, takes a booth on the front aisle (never drawn). Booth
## nineteen under the river window keeps its FOR LEASE card until Vivian takes it (rw18 round 2: Dot holds it
## "for somebody"; scenes/hub/vivian_booth.gd); the other six empty booths are elsewhere in the building.
const AISLE := "the river-side aisle"
## How many of the new dealers take a stall on the drawn aisle (the rest go to the front aisle).
const AISLE_DEALERS := 4
const VIV_BOOTH := "booth nineteen"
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
	snapshot()

## An old save has no `stats.lk_sold_total` (booked by LK.on_removed from step 10 on), so its earlier
## Larkspur sales would count toward the sales steps: rebuild it, per piece, from the larger of what
## customers' records say they paid for it (a later copy of the same piece may be among them: that only
## keeps a little more out) and the registry's last sale price times the times you sold it (the registry
## forgets the price once a piece is back with you). Called by load_game before migrate().
static func migrate_sales() -> void:
	if GameState.stats.has("lk_sold_total"):
		return
	var by_cust := {}
	for cid in GameState.customers:
		var c = GameState.customers[cid]
		if typeof(c) != TYPE_DICTIONARY:
			continue
		for b in c.get("bought", []):
			if typeof(b) == TYPE_DICTIONARY and LK.is_piece(str(b.get("id", ""))):
				by_cust[str(b.id)] = int(by_cust.get(str(b.id), 0)) + int(b.get("price", 0))
	var n := 0
	for id in LK.PIECES:
		var e := LK.entry(id)
		var reg := maxi(0, int(e.get("sold_for", 0))) * maxi(1, int(e.get("sold", 0)))
		n += maxi(reg, int(by_cust.get(str(id), 0)))
	GameState.stats["lk_sold_total"] = n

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
## GameState.end_day calls it each night (a new tier's scene plays the next morning). load_game calls it
## with raise_tier false: a tier only rises overnight, never in the middle of a loaded day (the points and
## credits are brought up to date; the night does the rest).
static func refresh(raise_tier := true) -> int:
	var d := data()
	_credit_all()
	var p := points()
	d["best"] = maxi(int(d.best), p)
	var t := tier_for()
	if raise_tier and t > int(d.tier):
		for i in range(int(d.tier) + 1, t + 1):
			if not d.tier_day.has(str(i)):
				d.tier_day[str(i)] = GameState.day
		d["tier"] = t
	return int(d.tier)

# =============================================================================================
# The nightly word (round 2): the standing moves between tier-ups where you can see it
# =============================================================================================
## What the standing is made of right now, by source: kept each night (standing.last) so the morning can
## say what moved it.
static func _snap() -> Dictionary:
	var rows := trading_rows()
	var held: Array = []
	for id in LK.PIECES:
		if LK.state(str(id)) == "yours":
			held.append(str(id))
	return {"pts": points(), "credited": (data().credit as Dictionary).keys(), "held": held,
		"rep": int(rows[0][1]), "sales": int(rows[1][1]), "req": int(rows[2][1]), "sets": int(rows[3][1]),
		"extra": exhibit_points(), "partner": partner_points(), "partners": _partner_snap()}

static func _partner_snap() -> Dictionary:
	var out := {}
	for k in PARTNERS:
		out[k] = int(data().extra.get(k, 0))
	return out

## Takes tonight's standing as the baseline for tomorrow night's word (no toast for what it holds).
static func snapshot() -> void:
	data()["last"] = _snap()

static func _piece_name(id: String) -> String:
	return "Larkspur " + str(LK.SHORT.get(id, id.trim_prefix("larkspur_").replace("_", " "))).to_lower()

## The night's change in the standing since the last snapshot, then a new snapshot:
## {delta, why:[...], line} (line "" when nothing moved). GameState.end_day queues the line as a
## "standing_news" event; the hub shows it as a quiet toast in the morning:
##   "The Nest's name grows: +18 (Larkspur creamer) · 12 to Talked about"
static func night_news() -> Dictionary:
	var d := data()
	if not d.has("last") or typeof(d["last"]) != TYPE_DICTIONARY:
		snapshot()
		return {"delta": 0, "why": [], "line": ""}
	var a: Dictionary = d["last"]
	var b := _snap()
	var why: Array = []
	var cred_a: Array = a.get("credited", [])
	var held_a: Array = a.get("held", [])
	for id in b.credited:
		if not cred_a.has(id):
			why.append(_piece_name(str(id)))
	for id in b.held:
		if cred_a.has(id) and not held_a.has(id):
			why.append(_piece_name(str(id)) + " back")
	for id in held_a:
		if not (b.held as Array).has(id):
			why.append("the " + _piece_name(str(id)) + " left your hands")
	for e in [["rep", "your good name"], ["sales", "sales over the counter"], ["req", "a regular's request"], ["sets", "a complete set sold"], ["extra", "an exhibition"]]:
		if int(b[e[0]]) > int(a.get(e[0], 0)):
			why.append(str(e[1]))
	# (rw19: each partner by name: Thorne at the Nest, the Historical Society; an older snapshot has the sum only)
	var pa = a.get("partners", null)
	for k in PARTNERS:
		var was := int(pa.get(k, 0)) if typeof(pa) == TYPE_DICTIONARY else (int(a.get("partner", 0)) if k == "vivian_booth" else 0)
		if int(b.partners[k]) > was:
			why.append(str(PARTNERS[k]) if not (k in ["society", "festivals", "projects"]) else str(PARTNERS[k]).substr(0, 1).to_lower() + str(PARTNERS[k]).substr(1))
	var delta := int(b.pts) - int(a.get("pts", 0))
	d["last"] = b
	if delta == 0:
		return {"delta": 0, "why": why, "line": ""}
	var head := "The Nest's name grows: +%d" % delta if delta > 0 else "The Nest's name slips: −%d" % -delta
	if not why.is_empty():
		head += " (%s)" % ", ".join(why.slice(0, 2))
	var tail := next_hint()
	return {"delta": delta, "why": why, "line": head + ("  ·  " + tail if tail != "" else "")}

## The short "what's next" for the nightly toast and the booth's sign: "12 to Talked about",
## "Destination needs 3 Larkspur pieces in hand", "" at Landmark.
static func next_hint() -> String:
	var ng := next_goal()
	if ng.is_empty():
		return ""
	var left := int(ng.goal) - int(ng.have)
	if int(ng.tier) >= 2 and pieces_held() < (DEST_MIN_PIECES if int(ng.tier) == 2 else 5):
		return "%s needs %s in hand" % [str(ng.name), ("%d Larkspur pieces" % DEST_MIN_PIECES) if int(ng.tier) == 2 else "the whole Larkspur set"]
	# (round 2: the whole set on show first: it's the next thing to do, and worth WHOLE_PTS itself)
	if int(ng.tier) == 3 and not has_exhibit(FULL_SET_KEY):
		return "%s needs the whole set on show" % str(ng.name)
	if left > 0:
		return "%d to %s" % [left, str(ng.name)]
	if not DEST_ALT_ON and not has_exhibit():
		return "%s needs an exhibition: %s" % [str(ng.name), exhibit_when()]
	return "%s by morning" % str(ng.name)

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
	for s in SALES_BIG:
		if sold >= int(s):
			sales += SALES_BIG_PTS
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

## Rework step 18: a dealer who shares in the mall's success and adds to its name (not an exhibition):
## Vivian Thorne's booth nineteen (scenes/hub/vivian_booth.gd adds it, key "vivian_booth"). key -> label.
## Rework step 19: the Historical Society's share (autoload/society.gd: loans and gifts to its case, the plaque
## at the works, the glass negatives; key "society", HS.SOCIETY_MAX at most). A partner row, never an exhibition.
## Rework step 21: Agnes Thorne's charger in the case by the front door (autoload/riverbank.gd charger("case"),
## key "charger", RB.CASE_PTS).
## Rework step 22: two rows more that aren't exhibitions: the town's festivals (scenes/hub/festivals.gd: the
## Harvest Social's raffle, the Candle Boats table; added up, once per festival a year) and the Nest's own
## improvements (scenes/hub/year_end.gd: the projects on Dot's list, a free-play year's sink).
const PARTNERS := {"vivian_booth": "Thorne at the Nest", "society": "The Historical Society", "charger": "Agnes Thorne's charger",
	"festivals": "The town's festivals", "projects": "The Nest's improvements"}

static func partner_points() -> int:
	var n := 0
	for k in PARTNERS:
		n += int(data().extra.get(k, 0))
	return n

## Exhibitions' points (the extras that aren't a partner's).
static func exhibit_points() -> int:
	return extra_points() - partner_points()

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
	out.append(["Exhibitions", exhibit_points()])
	for k in PARTNERS:
		if data().extra.has(k):
			out.append([str(PARTNERS[k]), int(data().extra[k])])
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
				needs.append("an exhibition at the mall: %s" % exhibit_when())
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

## The next Founders' Day (step 11), in words: "Sunday, day 77" / "today".
static func founders_next(d := -1) -> int:
	if d < 0:
		d = GameState.day
	if d <= FOUNDERS_FIRST:
		return FOUNDERS_FIRST
	return FOUNDERS_FIRST + ((d - FOUNDERS_FIRST - 1) / FOUNDERS_EVERY + 1) * FOUNDERS_EVERY

static func founders_when() -> String:
	var fd := founders_next()
	if fd == GameState.day:
		return "today"
	return "%s, day %d" % [Palette.weekday(fd), fd]

## The next Window Walk (step 11 round 2) on or after day d.
static func window_next(d := -1) -> int:
	if d < 0:
		d = GameState.day
	if d <= WINDOW_FIRST:
		return WINDOW_FIRST
	return WINDOW_FIRST + ((d - WINDOW_FIRST - 1) / FOUNDERS_EVERY + 1) * FOUNDERS_EVERY

## The town's day on day d: "founders", "window" or "".
static func event_on(d := -1) -> String:
	if d < 0:
		d = GameState.day
	if d == founders_next(d):
		return "founders"
	if d == window_next(d):
		return "window"
	return ""

## The next exhibition, in words: "the Window Walk, Sunday, day 49" / "Founders' Day, today".
static func exhibit_when() -> String:
	var w := window_next()
	var f := founders_next()
	var d := mini(w, f)
	var nm := "the Window Walk" if d == w else "Founders' Day"
	return "%s, %s" % [nm, "today" if d == GameState.day else "%s, day %d" % [Palette.weekday(d), d]]

## More browsers on the town's days (EVENT_VISIT), on top of the tier's visitor_factor.
static func event_factor(d := -1) -> float:
	return float(EVENT_VISIT.get(event_on(d), 1.0))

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

## rw18 round 2: Vivian's booth nineteen on the aisle (flags.vivian_booth; scenes/hub/vivian_booth.gd).
static func vivian_in() -> bool:
	return int(GameState.flags.get("vivian_booth", 0)) > 0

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
		return ["Weekday regulars and a few strangers. Five empty stalls on %s." % AISLE,
			"Raise it with Larkspur pieces back in your hands, good trading and regulars' requests."]
	var out: Array = []
	out.append("More browsers: +%d%% weekdays, +%d%% weekends" % [int(round((VISIT[t] - 1.0) * 100)), int(round((WEEKEND_VISIT[t] - 1.0) * 100))])
	out.append("Benny's Swapline: buyers find you %d%% more often" % int(round((SWAP[t] - 1.0) * 100)))
	out.append("Ike sends shoppers over from Second Chances")
	var n := dealer_count(t)
	var viv := vivian_in()
	var on_aisle := mini(n, AISLE_DEALERS)
	if on_aisle >= AISLE_DEALERS:
		var l := ("Every stall on %s is let" % AISLE) if viv else ("Every stall on %s is let but %s" % [AISLE, VIV_BOOTH])
		if n > on_aisle:
			l += ", and %d more dealer%s out front" % [n - on_aisle, "" if n - on_aisle == 1 else "s"]
		out.append(l)
	else:
		out.append("%d new dealer%s on %s" % [n, "" if n == 1 else "s", AISLE])
	if viv:
		out.append("Vivian Thorne in %s: Thorne at the Nest" % VIV_BOOTH)
	if t >= 2:
		out.append("Pearl helps Dot out: her cut is down to %d%%" % dot_pct_at(t))
		out.append("The Gazette ran a feature on the Nest")
	if t >= 3:
		out.append("Heritage listed: a brass plaque by the door")
	return out

## Dot's cut at tier t, in whole percent (her favour rate, if any, less Pearl's help): the card, the
## scenes ({dot_cut:<t>} in VN text) and the ledger all read it, so nothing is hard-coded.
static func dot_pct_at(t: int) -> int:
	var DM = load("res://scenes/booth/dot_minder.gd")
	return int(round(clampf(float(DM.base_rate()) - float(DOT_OFF[clampi(t, 0, 3)]), 0.05, 0.5) * 100.0))

## Pearl Ashby minds the till with Dot from Destination on (her name in Dot's ledger).
static func pearl_helps() -> bool:
	return tier() >= 2

# =============================================================================================
# Out in the world (round 2): the standing where you can see it, not only on the card
# =============================================================================================
## The booth's neighbour sign (scenes/booth/neighbour_sign.gd), top-right of the booth: the booth next
## to yours (16) is the first to fill. {name, line, col, more, tip}.
static func next_door() -> Dictionary:
	var ds := dealers()
	var viv := vivian_in()
	if ds.is_empty():
		return {"name": "For lease", "line": "the sign's been up for years", "col": "#9a8a74", "more": 0,
			"tip": "Booth 16 next door is for lease. New dealers come as the Nest's name grows (Mall Standing: %s%s)." % [tier_name(), ("  ·  " + next_hint()) if next_hint() != "" else ""]}
	var first: Dictionary = DEALERS[0]
	var more := ds.size() - 1 + (1 if viv else 0)
	var what := str(first.what)
	what = what.substr(0, 1).to_upper() + what.substr(1)
	var names: Array = []
	for x in ds.slice(1, AISLE_DEALERS):
		names.append(str(x.name))
	if viv:
		names.append("Vivian Thorne, in %s" % VIV_BOOTH)
	var tip := "%s took booth 16 next door: %s." % [str(first.name), str(first.what)]
	if not names.is_empty():
		tip += " New on the aisle too: %s." % ", ".join(names)
	if ds.size() > AISLE_DEALERS:
		var front: Array = []
		for x in ds.slice(AISLE_DEALERS):
			front.append(str(x.name))
		tip += " Out front: %s." % ", ".join(front)
	tip += " (Mall Standing: %s%s)" % [tier_name(), ("  ·  " + next_hint()) if next_hint() != "" else ""]
	return {"name": str(first.name), "line": (what + (" · +%d more" % more if more > 0 else "")), "col": str(first.col), "more": more, "tip": tip}

## The mall pin's ribbon on the hub map: the tier, and the dealers who've come ("" when Sleepy).
static func pin_badge() -> String:
	var t := tier()
	if t <= 0:
		return ""
	var n := dealer_count(t)
	return "%s · %d NEW DEALER%s" % [tier_name(t).to_upper(), n, "" if n == 1 else "S"]

const REMARKS_WALKIN := {
	1: ["Somebody posted this place on the Larkspur Falls page. I had to come and see.",
		"My neighbour says the Nest's worth a look again. Thought I'd find out.",
		"I didn't know this place was still open. Everybody's talking about it."],
	2: ["We drove in from the next county. My wife read about you in the Gazette.",
		"\"The comeback by the river,\" the paper said. So here I am.",
		"Is it always this busy in here? I had to park round the back."],
	3: ["Is this the place with the brass plaque by the door? My aunt said not to miss it.",
		"We came for the heritage listing and stayed for the booths.",
		"First time here. Won't be the last, by the look of it."],
}
const REMARKS_IKE := ["Ike at Second Chances drew me a map on the back of a receipt. Thrift first, then the Nest, he said."]
const REMARKS_REGULAR := {
	1: ["Busier in here than it's been in years. Good for you.", "Had to wait for a parking spot today. At the Nest!"],
	2: ["I saw the Nest in the Gazette! Dot's pinned it by the till, of course.", "New faces every time I come in now."],
	3: ["A plaque by the door. Rosalind would have polished it every morning.", "Hardly an empty stall in the place. I never thought I'd see it."],
}

## Now and then a customer remarks on the mall's growing name (booth.gd, after their greeting): a
## walk-in about one time in three, a known face about one in seven. Stable per customer and day; no
## dice drawn (the booth's rng order is unchanged). "" when Sleepy or not today.
static func mall_remark(cid: String, who := "", walkin := false, d := -1) -> String:
	var t := tier()
	if t <= 0:
		return ""
	if d < 0:
		d = GameState.day
	var h := absi(hash("%s|%d|mall" % [cid, d]))
	if h % 100 >= (34 if walkin else 14):
		return ""
	if walkin and who.contains("Ike"):
		return str(REMARKS_IKE[0])
	var arr: Array = (REMARKS_WALKIN if walkin else REMARKS_REGULAR)[t]
	return str(arr[(h / 100) % arr.size()])
