extends RefCounted
## Rework step 11: the town's two exhibitions at the Nest, and the Larkspur case by the front door.
##   const FD := preload("res://scenes/hub/founders_day.gd")
##
## Two days a year (EV), each the same shape: Dot's notice the Wednesday before, then on the day (the
## hub's first quiet entry: present_day(ev)) the case card (founders_card.gd: the Larkspur pieces you
## hold always go in; pick up to SHOWCASE_MAX finds or complete sets for the showcase beside them), the
## staged scene (data/story/rw11_founders.vn), and the standing: hold(picks, ev) ->
##   GameState.add_standing("exhibit", n, key(year, ev))   n = score(): the day's base + per Larkspur
##        piece shown + the showcase, up to the day's cap.
##   "window"    the Window Walk, the Sunday of week 7 (day 49; round 2): Main Street's shops dress their
##               front windows. The smaller, earlier showing: with three pieces and a good name, the
##               Nest is a Destination by week 8 or 9.
##   "founders"  Founders' Day, the Sunday of week 11 (day 77): the town's birthday, the bigger one.
## Both come round again every EVERY (84) days in continue mode (year 2: days 133 and 161).
##
## The showcase is a real choice (round 2):
##   - a piece that tells the town's story scores more than an expensive one (theme_of: Agnes Thorne and
##     the pottery THEME_AGNES, Larkspur Falls history THEME_TOWN, a regular's own story: something a
##     regular collects or is hunting). The card starts with your three priciest; the themed ones are
##     marked, and swapping them in is worth it.
##   - what's shown is out of the booth all day (BL.on_show: `fd_show_day`), and each piece draws a
##     visitor's offer (offers(): above its value; take it or keep the piece: founders_offers.gd).
##   - the town is at the Nest: more browsers (MS.event_factor), and Dot minds your booth while you're at
##     the case (mind_exhibition: her ledger tells it, "half the town came through").
##
## The whole set later: once you hold all five and they haven't been on show together, Dot offers to
## open the case on a Saturday or Sunday morning (whole_due / present_whole), never on the day the set
## was made whole (the finale's Saturday is the finale's: she asks on Sunday). Not taken by the season's
## end, it goes in the case on the end morning as part of the ending (season_end.gd: no separate scene).
## Shown after the season ended, the "set is whole" epilogue plays once a night later (late_due /
## play_late; after the Landmark scene if that's due: the hub defers it a morning).

const MS := preload("res://autoload/mall_standing.gd")
const LK := preload("res://autoload/larkspur.gd")
const BL := preload("res://scenes/booth/booth_logic.gd")

const FIRST_DAY := MS.FOUNDERS_FIRST
const EVERY := MS.FOUNDERS_EVERY
## The two days: first day, name, points (base, per Larkspur piece shown, cap), the hours it takes, the
## VN labels and the flag prefix the scenes read (fd_lark, fw_lark, ...).
const EV := {
	"founders": {"first": MS.FOUNDERS_FIRST, "name": "Founders' Day", "base": 4, "piece": 5, "cap": 40, "hours": 180,
		"scene": "day", "notice": "notice", "pre": "fd_", "title": "Founders' Day", "sub": "the town comes to the Nest"},
	"window": {"first": MS.WINDOW_FIRST, "name": "the Window Walk", "base": 2, "piece": 4, "cap": 30, "hours": 90,
		"scene": "window", "notice": "window_notice", "pre": "fw_", "title": "The Window Walk", "sub": "Main Street dresses its windows"},
}
## Dot's notice comes this many days before (the Wednesday).
const NOTICE_BEFORE := 4
## (kept for old callers: Founders' Day's numbers)
const BASE_PTS := 4
const PIECE_PTS := 5
const CAP := 40
const HOURS := 180
## The showcase: a fine piece (worth FINE_MIN or more) FINE_PTS, a plain one PLAIN_PTS, a complete set
## SET_PTS (+SET_THEME if its pieces tell a story); a themed piece its theme's points instead.
const FINE_PTS := 2
const PLAIN_PTS := 1
const SET_PTS := 4
const SET_THEME := 2
const FINE_MIN := 150
const SHOWCASE_MAX := 3
const CANDIDATES := 5
const WHOLE_PTS := 16
## Themes: what makes a visitor stop. Pieces from the old pottery and Agnes Thorne's hand; pieces with
## the town's own past in them (the flavour text says where); a regular's story (theme_of).
## rw21: the riverbank's masterworks (Agnes Thorne's charger, the works' urn) are the pottery's; its everyday finds
## (the works' seconds, the shard trays, the flood's leavings) are the town's history (autoload/riverbank.gd).
const THEME_AGNES := ["agnes_sketchbook", "postcard_mill", "river_landscape", "agnes_charger", "works_urn"]
const THEME_TOWN := ["souvenir_mug", "postcard_falls", "postcard_hotel", "postcard_riverboat", "postcard_mainstreet",
	"steamer_trunk", "crestline_oil_sign", "railway_lantern", "patchwork_quilt", "parlor_violin", "merriweather_vol2",
	"cloche_hat", "mahogany_secretary", "signet_ring", "dairy_enamel_sign",
	"lpw_test_tile", "lpw_jug", "lpw_bowl", "lpw_inkwell", "lpw_shard_tray", "flood_bottle", "flood_tin_boat"]
## rw20 r2: "star": a star lot from Hartwell's (people come a long way to see one).
const THEME_PTS := {"agnes": 5, "town": 4, "regular": 3, "star": 4}
const THEME_NAMES := {"agnes": "Agnes Thorne & the pottery", "town": "Larkspur Falls history", "regular": "a regular's story", "star": "a star lot from the city"}
## The ribbon on the card's tile (short: a tile is 164 px wide).
const THEME_SHORT := {"agnes": "AGNES THORNE", "town": "TOWN HISTORY", "regular": "FOR %s", "star": "STAR LOT"}
## A Founders' Day visitor's offer for a piece in the showcase: its value times OFFER_LO..OFFER_HI.
const OFFER_LO := 1.15
const OFFER_HI := 1.4

# =============================================================================================
# The calendar
# =============================================================================================
static func _ev(ev: String) -> Dictionary:
	return EV.get(ev, EV.founders)

static func year_of(d := -1, ev := "founders") -> int:
	if d < 0:
		d = GameState.day
	var first := int(_ev(ev).first)
	return 1 if d <= first else (d - first - 1) / EVERY + 2

static func day_of(y: int, ev := "founders") -> int:
	return int(_ev(ev).first) + (maxi(1, y) - 1) * EVERY

## The next showing of `ev` on or after day d.
static func next_day(d := -1, ev := "founders") -> int:
	if d < 0:
		d = GameState.day
	return day_of(year_of(d, ev), ev)

static func key(y: int, ev := "founders") -> String:
	return ("founders_%d" if ev == "founders" else "window_%d") % y

static func _done_flag(y: int, ev: String) -> String:
	return str(_ev(ev).pre) + "done_%d" % y

static func done(y: int, ev := "founders") -> bool:
	return GameState.flags.has(_done_flag(y, ev))

static func _blocked() -> bool:
	return bool(GameState.flags.get("game_over", false))

## Today is `ev`'s day and it hasn't been held yet.
static func due_today(ev := "founders") -> bool:
	var d := GameState.day
	return not _blocked() and d == next_day(d, ev) and not done(year_of(d, ev), ev)

## Which of the two is due today ("" for neither).
static func due_event() -> String:
	for ev in ["founders", "window"]:
		if due_today(ev):
			return ev
	return ""

## Dot's notice: from the Wednesday before until the Saturday, once a year.
static func notice_due(ev := "founders") -> bool:
	var d := GameState.day
	var fd := next_day(d, ev)
	var y := year_of(d, ev)
	return not _blocked() and fd - d <= NOTICE_BEFORE and fd - d >= 1 and not GameState.flags.has(str(_ev(ev).pre) + "notice_%d" % y) and not done(y, ev)

static func notice_event() -> String:
	for ev in ["founders", "window"]:
		if notice_due(ev):
			return ev
	return ""

# =============================================================================================
# What goes in the case
# =============================================================================================
## The Larkspur pieces you hold (genuine, the registry's "yours"): always in the case.
static func larkspur_shown() -> Array:
	var out: Array = []
	for id in LK.PIECES:
		if LK.state(str(id)) == "yours":
			out.append(str(id))
	return out

static func _showable(it: Dictionary) -> bool:
	var id := str(it.get("id", ""))
	if id == "" or LK.is_piece(id) or bool(it.get("repro_known", false)):
		return false
	if str(ItemDB.get_def(id).get("set_id", "")) == "larkspur":
		return false
	var u := str(it.get("uid", ""))
	if BL.is_listed(u) or BL.reserved_for_requests().has(u) or GameState.is_on_bench(u) or GameState.is_set_aside(it):
		return false
	# rw21 r2: a masterwork still in pieces isn't a show piece; Agnes's charger on its stand by the case already
	# counts for the Nest's name (a partner row): never shown twice (autoload/riverbank.gd)
	var RBf = load("res://autoload/riverbank.gd")
	if RBf.in_pieces(it) or RBf.on_stand(it):
		return false
	# a keepsake (Agnes's sketchbook) can go on show, it just isn't for sale
	return GameState.is_keepsake(it) or not bool(it.get("story", false))

## The regulars who'd stop at a piece: one who collects its set or is hunting it. {cid, name} or {}.
static func _regular_for(id: String) -> Dictionary:
	var sid := str(ItemDB.get_def(id).get("set_id", ""))
	for cid in GameState.customers:
		if not BL.is_regular(str(cid)):
			continue
		var cd: Dictionary = BL.cdef(str(cid))
		var want = cd.get("want", {})
		var wants: Array = (want.get("ids", []) if typeof(want) == TYPE_DICTIONARY else [])
		if (sid != "" and (cd.get("collects", []) as Array).has(sid)) or wants.has(id):
			return {"cid": str(cid), "name": str(cd.get("name", cid))}
	return {}

## What story a piece tells a Founders' Day crowd: {kind, label, pts, who} or {} for none.
static func theme_of(id: String) -> Dictionary:
	if THEME_AGNES.has(id):
		return {"kind": "agnes", "label": THEME_NAMES.agnes, "short": THEME_SHORT.agnes, "pts": int(THEME_PTS.agnes), "who": ""}
	if THEME_TOWN.has(id):
		return {"kind": "town", "label": THEME_NAMES.town, "short": THEME_SHORT.town, "pts": int(THEME_PTS.town), "who": ""}
	if (load("res://autoload/hartwells.gd").STAR as Array).has(id):
		return {"kind": "star", "label": THEME_NAMES.star, "short": THEME_SHORT.star, "pts": int(THEME_PTS.star), "who": ""}
	var r := _regular_for(id)
	if not r.is_empty():
		return {"kind": "regular", "label": "%s's story" % str(r.name), "short": THEME_SHORT.regular % str(r.name).to_upper(), "pts": int(THEME_PTS.regular), "who": str(r.name)}
	return {}

## The showcase's candidates: your three priciest (sets and single pieces), then the best of the pieces
## that tell a story. Each {kind: "set"|"piece", ref: set id or uid, uids, id (for its art), name, value,
## pts, theme ({} or theme_of), keep (a keepsake: shown, never sold)}.
static func showcase_candidates(n := CANDIDATES) -> Array:
	var all: Array = []
	var in_sets := {}
	for sid in ItemDB.sets():
		if str(sid) == "larkspur":
			continue
		var pr: Dictionary = ItemDB.set_progress(str(sid))
		if not bool(pr.get("complete", false)):
			continue
		var ok := true
		var uids: Array = []
		var th := {}
		for p in pr.owned:
			if LK.is_piece(str(p)):
				ok = false
			if th.is_empty():
				th = theme_of(str(p))
		if not ok:
			continue
		for p in pr.uids:
			in_sets[str(pr.uids[p])] = true
			uids.append(str(pr.uids[p]))
		var sd: Dictionary = ItemDB.get_set(str(sid))
		all.append({"kind": "set", "ref": str(sid), "uids": uids, "id": str((pr.owned as Array)[0]), "name": str(sd.get("name", sid)) + " (the set)",
			"value": int(pr.get("value_complete", 0)), "pts": SET_PTS + (SET_THEME if not th.is_empty() else 0), "theme": th, "keep": false})
	for it in GameState.inventory:
		if not _showable(it) or in_sets.has(str(it.get("uid", ""))):
			continue
		var v := ItemDB.market_value(it)
		var th2 := theme_of(str(it.id))
		var pts := int(th2.pts) if not th2.is_empty() else (FINE_PTS if v >= FINE_MIN else PLAIN_PTS)
		all.append({"kind": "piece", "ref": str(it.uid), "uids": [str(it.uid)], "id": str(it.id), "name": ItemDB.display_name(it),
			"value": v, "pts": pts, "theme": th2, "keep": GameState.is_keepsake(it)})
	var by_value := all.duplicate()
	by_value.sort_custom(func(a, b): return int(a.value) > int(b.value))
	var out: Array = by_value.slice(0, mini(SHOWCASE_MAX, n))
	var themed: Array = []
	for c in by_value:
		if not out.has(c) and not (c.theme as Dictionary).is_empty():
			themed.append(c)
	themed.sort_custom(func(a, b): return int(a.pts) > int(b.pts) or (int(a.pts) == int(b.pts) and int(a.value) > int(b.value)))
	for c in themed:
		if out.size() >= n:
			break
		out.append(c)
	for c in by_value:
		if out.size() >= n:
			break
		if not out.has(c):
			out.append(c)
	return out

## The showcase a player who doesn't fuss would pick: the three priciest (the card starts with these).
static func auto_picks() -> Array:
	return showcase_candidates().slice(0, SHOWCASE_MAX)

## The showcase that does most for the mall's name: the candidates with the most points.
static func best_picks() -> Array:
	var c := showcase_candidates()
	c.sort_custom(func(a, b): return int(a.pts) > int(b.pts) or (int(a.pts) == int(b.pts) and int(a.value) > int(b.value)))
	return c.slice(0, SHOWCASE_MAX)

## Standing points for a showing: the base, each Larkspur piece in the case, the showcase; capped.
static func score(lark_n: int, picks: Array, ev := "founders") -> int:
	var e := _ev(ev)
	var n := int(e.base) + int(e.piece) * mini(lark_n, 5)
	for p in picks.slice(0, SHOWCASE_MAX):
		n += int(p.get("pts", PLAIN_PTS))
	return mini(int(e.cap), n)

## Holds this year's showing of `ev` with this showcase (pure logic: sims and tests call it directly).
## The showcase's pieces are out of the booth today (fd_show_day). Returns {year, ev, points, lark, fine,
## sets, themed, whole, offers}.
static func hold(picks: Array, ev := "founders") -> Dictionary:
	GameState.refresh_story_flags()
	var y := year_of(-1, ev)
	var lark := larkspur_shown()
	picks = picks.slice(0, SHOWCASE_MAX)
	var pts := score(lark.size(), picks, ev)
	GameState.add_standing("exhibit", pts, key(y, ev))
	var fine := 0
	var sets := 0
	var themed := 0
	var names: Array = []
	for p in picks:
		if str(p.get("kind", "")) == "set":
			sets += 1
		else:
			fine += 1
		if not (p.get("theme", {}) as Dictionary).is_empty():
			themed += 1
		names.append(str(p.get("name", "")))
		for u in p.get("uids", [p.get("ref", "")]):
			var it := GameState.get_item(str(u))
			if not it.is_empty():
				it["fd_show_day"] = GameState.day
	var f := GameState.flags
	var pre := str(_ev(ev).pre)
	f[_done_flag(y, ev)] = pts
	f[pre + "year"] = y
	f[pre + "lark"] = lark.size()
	f[pre + "fine"] = fine
	f[pre + "set"] = sets
	f[pre + "show"] = picks.size()
	f[pre + "themed"] = themed
	f[pre + "pts"] = pts
	f[pre + "names"] = names
	var whole := lark.size() >= 5
	if whole:
		show_whole()
	return {"year": y, "ev": ev, "points": pts, "lark": lark.size(), "fine": fine, "sets": sets, "themed": themed,
		"whole": whole, "offers": offers(picks, ev)}

# =============================================================================================
# The visitors' offers (round 2): each piece in the showcase draws one
# =============================================================================================
## {name, id, uids, price, value, who} per piece or set shown (keepsakes never: they're not for sale).
static func offers(picks: Array, ev := "founders") -> Array:
	const WHO_FD := ["A couple from the next county", "A man in a Founders' Day sash", "A collector who drove up from the city",
		"Two sisters with a picnic basket", "A woman with a camera round her neck", "The bandleader, between songs"]
	const WHO_WW := ["A couple who stopped at the window", "A man walking his dog past the Nest", "A collector in town for the Walk",
		"Two sisters with ice-cream cones", "A woman with a camera round her neck", "The man from the hardware store"]
	var WHO: Array = WHO_WW if ev == "window" else WHO_FD
	var out: Array = []
	for p in picks:
		if bool(p.get("keep", false)):
			continue
		var h := absi(hash("%s|%d|offer" % [str(p.get("ref", "")), GameState.day]))
		var mult := OFFER_LO + (OFFER_HI - OFFER_LO) * float(h % 1000) / 1000.0
		var price := int(round(float(p.get("value", 0)) * mult / 5.0)) * 5
		if price <= 0:
			continue
		out.append({"name": str(p.get("name", "")), "id": str(p.get("id", "")), "uids": p.get("uids", [p.get("ref", "")]),
			"price": price, "value": int(p.get("value", 0)), "who": str(WHO[(h / 1000) % WHO.size()])})
	return out

## Takes a visitor's offer: the piece (or the set) goes, the money comes in as a sale.
static func accept_offer(o: Dictionary) -> bool:
	for u in o.get("uids", []):
		if GameState.get_item(str(u)).is_empty():
			return false
	for u in o.get("uids", []):
		GameState.remove_item(str(u), "customer:founders")
	GameState.add_money(int(o.price), "Sold %s (Founders' Day)" % str(o.name))
	GameState.flags["fd_offers_taken"] = int(GameState.flags.get("fd_offers_taken", 0)) + 1
	return true

# =============================================================================================
# Dot minds the booth while you're at the case (round 2)
# =============================================================================================
## The showing takes `minutes` of the clock; Dot keeps your booth open meanwhile (switched on for the
## day's showing if she wasn't minding already, and off again after). Her log notes the day, so her
## ledger says what the crowd did.
static func mind_exhibition(minutes: int, ev := "founders") -> void:
	var DM = load("res://scenes/booth/dot_minder.gd")
	var was: bool = DM.is_on()
	if not was:
		DM.set_on(true)
	DM.catch_up(true)
	DM._log()["event"] = ev
	GameState.flags["fd_minding"] = ev
	if minutes > 0:
		GameState.advance_time(minutes)
	DM.catch_up(true)
	GameState.flags.erase("fd_minding")
	DM._log()["event"] = ev
	if not was:
		DM.set_on(false)

# =============================================================================================
# The whole set on show (any weekend after it's complete)
# =============================================================================================
static func whole_ready() -> bool:
	return not _blocked() and MS.pieces_held() >= 5 and not MS.has_exhibit(MS.FULL_SET_KEY)

## The day the set was last made whole (the latest of the five pieces' arrivals).
static func whole_since() -> int:
	var d := 0
	for id in LK.PIECES:
		d = maxi(d, int(LK.entry(str(id)).get("since", 0)))
	return d

## Dot's offer: a Saturday or Sunday morning with all five in hand and never shown together, not the
## day the set was made whole (that day has its own story: the finale's Saturday), nor a town's day.
static func whole_due() -> bool:
	if not whole_ready() or due_event() != "":
		return false
	if not (Palette.weekday_short(GameState.day) in ["Sat", "Sun"]):
		return false
	if whole_since() >= GameState.day:
		return false
	return int(GameState.flags.get("fd_whole_ask", -1)) != GameState.day

## The whole set in the case: Landmark's exhibition (MS.FULL_SET_KEY).
## (The first showing's day is kept: a later Window Walk or Founders' Day with all five doesn't move it.)
static func show_whole() -> void:
	if not MS.has_exhibit(MS.FULL_SET_KEY):
		GameState.flags["fd_whole_day"] = GameState.day
	GameState.add_standing("exhibit", WHOLE_PTS, MS.FULL_SET_KEY)

## The "set is whole" epilogue, once: the whole set went on show after the season's ending (which had
## fewer than five), and a night has passed. A save from before step 11 has no end_pieces: SE.on_load
## fills it in from the pieces held then; without it, no epilogue (round 2).
static func late_due() -> bool:
	var f := GameState.flags
	if _blocked() or not bool(f.get("season_over", false)) or bool(f.get("late_ending_seen", false)):
		return false
	if not f.has("end_pieces"):
		return false
	if not MS.has_exhibit(MS.FULL_SET_KEY) or int(f.get("end_pieces", 0)) >= 5:
		return false
	return GameState.day > int(f.get("fd_whole_day", 1 << 30))

# =============================================================================================
# At the hub
# =============================================================================================
static func present_notice(ev := "founders") -> void:
	var y := year_of(-1, ev)
	var held: bool = GameState.begin_scene()
	GameState.flags[str(_ev(ev).pre) + "notice_%d" % y] = GameState.day
	if y <= 1:
		await VN.play("rw11_founders", str(_ev(ev).notice))
	elif ev == "founders":
		Toast.show_toast("Founders' Day is %s: Dot's clearing the case by the door. Your Larkspur pieces go in, and your best finds." % Palette.weekday(next_day(-1, ev)), "story", "sparkle", 6.0, "fd_notice")
	else:
		Toast.show_toast("The Window Walk is %s: Main Street dresses its windows again. Dot's saved the Nest's for you." % Palette.weekday(next_day(-1, ev)), "story", "sparkle", 6.0, "fd_notice")
	GameState.end_scene(held)

static func present_day(ev := "founders") -> void:
	var FC = load("res://scenes/hub/founders_card.gd")
	var e := _ev(ev)
	await Flourish.play(str(e.title), "%s  ·  %s" % [Palette.weekday(GameState.day), str(e.sub)], 1.3)
	var picks: Array = await FC.present(showcase_candidates(), larkspur_shown(), ev)
	var held: bool = GameState.begin_scene()
	var r := hold(picks, ev)
	await VN.play("rw11_founders", str(e.scene))
	# you're at the case; Dot has the booth (her ledger tells what the crowd did)
	mind_exhibition(mini(int(e.hours), maxi(0, GameState.minutes_left_today())), ev)
	# Dot's ledger straight away: what half the town did at your booth while you were at the case
	await load("res://scenes/booth/dot_ledger.gd").present("hub")
	if not (r.offers as Array).is_empty():
		var FO = load("res://scenes/hub/founders_offers.gd")
		await FO.present(r.offers, ev)
	Toast.show_toast("%s: the Nest's name +%d%s" % [str(e.title), int(r.points) + (WHOLE_PTS if bool(r.whole) else 0), ("  ·  " + MS.next_hint()) if MS.next_hint() != "" else ""], "good", "sparkle", 6.0, "standing_news")
	GameState.end_scene(held)
	if GameState.autosave_enabled:
		GameState.autosave("founders")

## Dot's weekend offer to show the whole set.
static func present_whole() -> bool:
	await VN.play("rw11_founders", "whole_offer")
	if not bool(GameState.flags.get("fd_whole_yes", false)):
		GameState.flags["fd_whole_ask"] = GameState.day
		return false
	GameState.flags.erase("fd_whole_yes")
	show_whole()
	if GameState.minutes_left_today() > 0:
		mind_exhibition(mini(120, GameState.minutes_left_today()), "whole")
	Toast.show_toast("The whole Larkspur set on show: the Nest's name +%d%s" % [WHOLE_PTS, ("  ·  " + MS.next_hint()) if MS.next_hint() != "" else ""], "good", "sparkle", 6.0, "standing_news")
	if GameState.autosave_enabled:
		GameState.autosave("founders")
	return true

## The late epilogue (then the hub shows the end card: hub.gd _end_run("late")).
static func play_late() -> void:
	var held: bool = GameState.begin_scene()
	GameState.flags["late_ending_seen"] = GameState.day
	var SE = load("res://scenes/hub/season_end.gd")
	SE.prepare(true)
	await Flourish.play("The Set is Whole", "%s  ·  all five, home" % Palette.weekday(GameState.day), 1.3)
	await VN.play("ending", "late_whole")
	GameState.end_scene(held)
