extends RefCounted
## Rework step 4: weekly market trends. Each Monday the Larkspur Falls Gazette's market column names
## one category UP (hot) and one DOWN (cold) for the week, each with an in-world reason
## (data/trends.json). Week 1 has no trend: the column starts on the Monday of week 2.
##
## The one place prices meet the trend: ItemDB.trend_factor(inst, kind) / ItemDB.street_value(inst)
## read sell_factor() / buy_factor() from here.
##   - what buyers pay ("sell"): customers at the booth (BL.valuation, so Dot's sales too), Swapline
##     buyers, the appeal card's fair-price check, and the auto tag (BL.default_ask): hot +25..40%,
##     cold -15..25%;
##   - what sellers ask ("buy"): dealers who read the paper pass on BUY_SHARE of it: June's tickets,
##     Marisol's estate tags, Swapline's savvy sellers, and the auction rivals' bids. Ike's thrift
##     prices by the look of a thing and never reads the paper, so sleepers stay sleepers.
##   - browsers' eyes: a hot piece is picked up more often (eye(): x1.3), a cold one less (x0.85).
## Story pieces (Larkspur, anything marked story) never move with the trend.
##
## Deterministic per save: the roll for week w is seeded by (GameState.market.seed, w), and a week
## never repeats last week's hot category (nor its cold one). A week, once read, is kept in
## GameState.market.weeks so it can't change under the player. Story weeks can fix a trend through
## data/trends.json "forced" or GameState.flags.trend_force ({"<week>": {up, down, ...}}).
##   const MT := preload("res://scenes/hub/market_trends.gd")
##   MT.current() -> {week, up, down, up_pct, down_pct, up_head, up_text, down_head, down_text} | {}
##
## Round 2:
##   - lead time: from Thursday (RUMOUR_DAY) word gets round about NEXT week's hot category (Gus at the
##     sale barn on odd weeks, Benny's Swapline watchlists on even ones). The roll is already fixed by
##     the seed, so the rumour is right: rumour() / rumour_due() / mark_rumour_seen(); the hub shows it
##     once a week (rumour_card.gd), the chip and the notebook keep it. Sellers' tags only follow the
##     paper on Monday, so the days in between are the time to source the coming category.
##   - a batch of selling settled for an earlier day (Dot's catch-up) reads that day's week:
##     at_day(d) ... at_day(-1) around it (current() follows).
##   - re-tagging for the week: scenes/booth/retag.gd.

const FIRST_WEEK := 2
const CATS := ["furniture", "art", "glass_ceramics", "trinkets", "jewelry", "clothing", "toys",
	"books_paper", "clocks_tech", "kitchenware", "tools_signs"]
## What buyers pay for the hot category: one of these (%) each week; and less for the cold one.
const HOT_PCTS := [25, 30, 35, 40]
const COLD_PCTS := [15, 20, 25]
## Sellers who price by the market (June, Marisol, Swapline's savvy sellers, auction rivals) pass on
## this share of the trend: sourcing the hot category costs a little more, the cold one a little less.
const BUY_SHARE := 0.4
## Browsers favour the hot category (BL.pick_item weight) and pass over the cold one a little.
const EYE_HOT := 1.3
const EYE_COLD := 0.85
## From this weekday (0 = Monday) word gets round about next week's hot category.
const RUMOUR_DAY := 3
## Who passes the word on: odd weeks Gus (the sale barn), even weeks Benny (Swapline).
const RUMOUR_WHO := ["gus", "benny"]

## The day prices are being read for (-1 = today): set around a batch of selling settled for an
## earlier day, so it sells at that day's week's prices (dot_minder._mind).
static var _at_day := -1

static func at_day(d: int) -> void:
	_at_day = d

static func _week_now() -> int:
	if _at_day < 1:
		return GameState.week()
	return (_at_day - 1) / 7 + 1

static var _data: Dictionary = {}

static func data() -> Dictionary:
	if _data.is_empty():
		var f := FileAccess.open("res://data/trends.json", FileAccess.READ)
		if f:
			var d = JSON.parse_string(f.get_as_text())
			if typeof(d) == TYPE_DICTIONARY:
				_data = d
	return _data

# ---------------------------------------------------------------------------------------- state
## The save's trend seed: made at new game; an old save (before rw4) gets one from its run id, so it
## is stable for that save from then on.
static func seed_of() -> int:
	var m: Dictionary = GameState.market
	if not m.has("seed"):
		m["seed"] = absi(hash("trend_" + str(GameState.stats.get("run_id", GameState.player_name)))) % 1000000007
	return int(m.seed)

static func _weeks() -> Dictionary:
	var m: Dictionary = GameState.market
	if not (m.get("weeks", null) is Dictionary):
		m["weeks"] = {}
	return m.weeks

static func _forced(w: int) -> Dictionary:
	var fl = GameState.flags.get("trend_force", {})
	if fl is Dictionary and (fl as Dictionary).has(str(w)):
		return fl[str(w)]
	var df: Dictionary = data().get("forced", {})
	return df.get(str(w), {})

## The trend for week `w` ({} for week 1). Weeks up to this one are kept once read.
static func week_trend(w: int) -> Dictionary:
	if w < FIRST_WEEK:
		return {}
	var ws := _weeks()
	if ws.has(str(w)):
		return ws[str(w)]
	var prev := week_trend(w - 1)
	var t := _roll(w, prev)
	if w <= GameState.week():
		ws[str(w)] = t
	return t

static func _roll(w: int, prev: Dictionary) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = hash([seed_of(), w, "patina_trend"])
	var forced := _forced(w)
	var up := str(forced.get("up", ""))
	if not CATS.has(up):
		var pool: Array = CATS.filter(func(c): return c != str(prev.get("up", "")))
		up = str(pool[r.randi() % pool.size()])
	else:
		r.randi()
	var down := str(forced.get("down", ""))
	if not CATS.has(down) or down == up:
		var pool2: Array = CATS.filter(func(c): return c != up and c != str(prev.get("down", "")))
		down = str(pool2[r.randi() % pool2.size()])
	else:
		r.randi()
	var ups: Array = data().get("up", {}).get(up, [])
	var downs: Array = data().get("down", {}).get(down, [])
	var ui := int(forced.get("up_reason", r.randi() % maxi(1, ups.size())))
	var di := int(forced.get("down_reason", r.randi() % maxi(1, downs.size())))
	var t := {"week": w, "up": up, "down": down,
		"up_pct": int(forced.get("up_pct", HOT_PCTS[r.randi() % HOT_PCTS.size()])),
		"down_pct": int(forced.get("down_pct", COLD_PCTS[r.randi() % COLD_PCTS.size()])),
		"up_reason": ui, "down_reason": di}
	return t

## This week's trend ({} in week 1).
static func current() -> Dictionary:
	return week_trend(_week_now())

## The text of a trend: {up_head, up_text, down_head, down_text}.
static func words(t: Dictionary) -> Dictionary:
	if t.is_empty():
		return {}
	var ups: Array = data().get("up", {}).get(str(t.up), [])
	var downs: Array = data().get("down", {}).get(str(t.down), [])
	var u: Dictionary = ups[int(t.up_reason) % ups.size()] if not ups.is_empty() else {"head": "Buyers want it", "text": ""}
	var d: Dictionary = downs[int(t.down_reason) % downs.size()] if not downs.is_empty() else {"head": "Too much of it about", "text": ""}
	return {"up_head": str(u.head), "up_text": str(u.text), "down_head": str(d.head), "down_text": str(d.text)}

## Past weeks, newest first, at most `n`: [{week, up, down, up_pct, down_pct}].
static func history(n: int = 6) -> Array:
	var out: Array = []
	var w := GameState.week() - 1
	while w >= FIRST_WEEK and out.size() < n:
		out.append(week_trend(w))
		w -= 1
	return out

# ---------------------------------------------------------------------------------------- effects
static func cat_of(x) -> String:
	if x is Dictionary:
		return str(ItemDB.get_def(str(x.get("id", ""))).get("category", ""))
	var s := str(x)
	if CATS.has(s):
		return s
	return str(ItemDB.get_def(s).get("category", ""))

## Story pieces don't follow the market (Larkspur's price is the story's).
static func applies(inst: Dictionary) -> bool:
	return not bool(inst.get("story", false)) and not str(inst.get("id", "")).begins_with("larkspur_")

## "up" | "down" | "" for a category, piece or item id this week.
static func heat(x) -> String:
	var t := current()
	if t.is_empty():
		return ""
	if x is Dictionary and not applies(x):
		return ""
	var c := cat_of(x)
	if c == str(t.up):
		return "up"
	if c == str(t.down):
		return "down"
	return ""

## What buyers pay this week, as a factor on market value.
static func sell_factor(x) -> float:
	match heat(x):
		"up": return 1.0 + float(current().up_pct) / 100.0
		"down": return 1.0 - float(current().down_pct) / 100.0
	return 1.0

## What sellers who follow the market ask this week, as a factor on what they'd ask.
static func buy_factor(x) -> float:
	return 1.0 + BUY_SHARE * (sell_factor(x) - 1.0)

static func eye(x) -> float:
	match heat(x):
		"up": return EYE_HOT
		"down": return EYE_COLD
	return 1.0

# ---------------------------------------------------------------------------------------- words
static func cat_name(c: String) -> String:
	return Palette.category_name(c)

static func icon_id(c: String) -> String:
	return str(data().get("icons", {}).get(c, ""))

## A word for a specialist whose category is in the news this week ("" if none).
static func perk_note(t: Dictionary = {}) -> String:
	if t.is_empty():
		t = current()
	if t.is_empty():
		return ""
	for side in ["up", "down"]:
		var c := str(t[side])
		var pid := "spec_" + c
		if GameState.has_perk(pid):
			var pname := str(GameState.perk_def(pid).get("name", cat_name(c) + " specialist"))
			if side == "up":
				return "Your week: as a %s you already read %s better than anyone in town. Bring them in." % [pname, cat_name(c).to_lower()]
			return "Your specialty's in a slump (%s). Keep the good pieces in the stockroom; it'll pass." % pname
	return ""

## One line for notes and toasts: "Hot: Clocks & Tech +30% · Cold: Furniture -20%".
static func short_line(t: Dictionary = {}) -> String:
	if t.is_empty():
		t = current()
	if t.is_empty():
		return ""
	return "Hot: %s +%d%% · Cold: %s −%d%%" % [cat_name(str(t.up)), int(t.up_pct), cat_name(str(t.down)), int(t.down_pct)]

## Has this week's card been seen? (the hub shows it once a week, on the first morning there)
static func card_due() -> bool:
	return not current().is_empty() and int(GameState.market.get("card_week", 0)) < GameState.week()

static func mark_card_seen() -> void:
	GameState.market["card_week"] = GameState.week()

# ---------------------------------------------------------------------------------------- rumour
## Has word got round about next week yet? (Thursday on)
static func rumour_known() -> bool:
	return GameState.weekday_index() >= RUMOUR_DAY and GameState.week() + 1 >= FIRST_WEEK

## Next week's hot category, as word has it: {week, up, up_pct, who, line, tip} | {} (before Thursday).
## The roll is fixed by the seed, so the word is right; the cold category and the numbers wait for
## Monday's paper.
static func rumour() -> Dictionary:
	if not rumour_known():
		return {}
	var w := GameState.week() + 1
	var t := week_trend(w)
	if t.is_empty():
		return {}
	var who: String = RUMOUR_WHO[w % 2]
	var c := cat_name(str(t.up)).to_lower()
	var line := ""
	if who == "gus":
		line = "Heard it at the sale barn: the city buyers were all asking after %s. Come Monday they'll be wanted, you mark my words." % c
	else:
		line = "My watchlists are lighting up for %s. Everyone's saving searches. Next week's their week, I'd put money on it." % c
	var tip := "June and Marisol only change their tags when Monday's paper comes out, so until then they still price %s the old way." % c
	return {"week": w, "up": str(t.up), "who": who, "line": line, "tip": tip}

## The rumour card is shown once a week, on the first morning at the hub from Thursday.
static func rumour_due() -> bool:
	return rumour_known() and int(GameState.market.get("rumour_week", 0)) < GameState.week()

static func mark_rumour_seen() -> void:
	GameState.market["rumour_week"] = GameState.week()
