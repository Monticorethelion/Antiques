extends RefCounted
## What the booth is known for (2026-12-22). Keep a booth mostly to one kind of thing, or one style, and over about three
## weeks the town starts to say so, faster for a beautiful booth. The people who love that thing then come more often.
## It fades slowly: a few days sold out cost little; changing theme takes a couple of weeks.
##
## GameState.flags["known"] = {lv: {"toys": 0..1, "style:floral": 0..1}, told: {"toys": highest step told}, news: [String]}

const KEY := "known"
## Level from which people say it.
const KNOWN := 0.33
const WELL := 0.7
## A clear theme at three hearts takes this many days to be known all over.
const DAYS := 21.0
const FADE := 1.0 / 18.0
const FADE_EMPTY := 1.0 / 90.0
## Share of what's out before a category or a style reads as the theme, and at which it's all anyone sees.
const CAT := [0.3, 0.65]
const STYLE := [0.4, 0.75]
## How much more often someone who loves it drops in, at full renown.
const PULL := 3.0
const MIN_OUT := 5

static func data() -> Dictionary:
	var d = GameState.flags.get(KEY, null)
	if typeof(d) != TYPE_DICTIONARY:
		d = {"lv": {}, "told": {}, "news": []}
		GameState.flags[KEY] = d
	return d

static func level(k: String) -> float:
	return float((data().lv as Dictionary).get(k, 0.0))

## The one or two things the booth is best known for: [[key, level], ...], best first.
static func top() -> Array:
	var lv: Dictionary = data().lv
	var out: Array = []
	for k in lv:
		if float(lv[k]) >= 0.08:
			out.append([str(k), float(lv[k])])
	out.sort_custom(func(a, b): return a[1] > b[1] or (a[1] == b[1] and str(a[0]) < str(b[0])))
	return out.slice(0, 2)

static func words(k: String) -> String:
	return BE().things(k.trim_prefix("style:"))

static func _ramp(x: float, r: Array) -> float:
	return clampf((x - float(r[0])) / (float(r[1]) - float(r[0])), 0.0, 1.0)

static var _be: GDScript
static func BE() -> GDScript:
	if _be == null:
		_be = load("res://scenes/booth/beauty.gd")
	return _be

## What's on show today and how strongly it says it: {key: 0..1}.
static func showing() -> Dictionary:
	var ds: Array = BE().displays()
	var out := {}
	if ds.size() < MIN_OUT:
		return out
	var n := {}
	for d in ds:
		n[str(d.cat)] = int(n.get(str(d.cat), 0)) + 1
		for s in d.styles:
			n["style:" + str(s)] = int(n.get("style:" + str(s), 0)) + 1
	for k in n:
		var v := _ramp(float(n[k]) / ds.size(), STYLE if str(k).begins_with("style:") else CAT)
		if v > 0.0:
			out[k] = v
	# a toy booth is known for its toys, not also for "childhood things": a style counts by what of it isn't that category
	for k in out.keys():
		if str(k).begins_with("style:"):
			for c in out.keys():
				if not str(c).begins_with("style:") and float(out[c]) >= 0.4:
					var same := ds.filter(func(d): return str(d.cat) == str(c) and (d.styles as Array).has(str(k).substr(6))).size()
					out[k] = float(out[k]) * (1.0 - float(same) / float(n[k]))
			if float(out[k]) < 0.05:
				out.erase(k)
	return out

## People are looking round now (BL.draw_visitors): what's out counts for today, even if the best of it sells by closing.
static func seen() -> void:
	var d := data()
	var h := hash(GameState.booth)
	if int(d.get("at", 0)) == h:
		return
	d["at"] = h
	var best: Dictionary = d.get("today", {})
	var sh := showing()
	for k in sh:
		best[k] = maxf(float(sh[k]), float(best.get(k, 0.0)))
	d["today"] = best

## Overnight (GameState.end_day). Returns what's new to say about it.
static func night() -> Array:
	var d := data()
	var lv: Dictionary = d.lv
	seen()
	var sh: Dictionary = d.get("today", {})
	d["today"] = {}
	d["at"] = 0
	var out_n: int = BE().displays().size()
	var quick := 1.0 + 0.15 * float(int(BE().hearts()) - 3)
	for k in sh:
		lv[k] = minf(1.0, float(lv.get(k, 0.0)) + float(sh[k]) * quick / DAYS)
	for k in lv.keys():
		if sh.has(k):
			continue
		lv[k] = float(lv[k]) - (FADE if out_n >= MIN_OUT else FADE_EMPTY)
		if float(lv[k]) <= 0.0:
			lv.erase(k)
	var said: Array = []
	for t in top():
		var step := 2 if float(t[1]) >= WELL else (1 if float(t[1]) >= KNOWN else 0)
		if step > int((d.told as Dictionary).get(t[0], 0)):
			d.told[t[0]] = step
			said.append("Word's getting round: you're the one with the %s." % words(str(t[0])) if step == 1 else "Ask anybody in town about %s, and they'll send them to you." % words(str(t[0])))
	(d.news as Array).append_array(said)
	return said

## How much more often someone with these tastes comes by: 1.0 or more.
static func pull(favourites: Array, styles: Array) -> float:
	var m := 1.0
	for t in top():
		var k := str(t[0])
		if favourites.has(k) or (k.begins_with("style:") and styles.has(k.substr(6))):
			m *= 1.0 + PULL * float(t[1])
	return m

## "Starting to be known for toys", "Known for toys and books and paper", "".
static func line() -> String:
	var t := top()
	if t.is_empty():
		return ""
	var well: Array = t.filter(func(e): return float(e[1]) >= KNOWN)
	if well.is_empty():
		return "Starting to be known for %s." % words(str(t[0][0]))
	return ("Known all over town for %s." if float(well[0][1]) >= WELL else "Known for %s.") % " and for ".join(well.map(func(e): return words(str(e[0]))))
