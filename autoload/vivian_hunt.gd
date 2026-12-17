extends RefCounted
## Rework step 9: Vivian hunts on her own clock, and the ways back from her.
## Not an autoload: a static helper over the Larkspur registry (larkspur.gd) and its holder chains
## (lark_chains.gd). LK.chains().vivian() returns this script.
##
## 1. Vivian's clock. Whenever a Larkspur piece lands with someone who isn't Vivian (a regular, June,
##    Lucía, the city buyer...), Vivian starts asking after it: she has it in VCLOCK days (seeded per save,
##    piece, holder and move) unless you get there first. lark_chains.plan() folds the clock into the chain:
##    if she'd get there before the holder's own next move, the next hop becomes Vivian, on her day
##    (entry.v_clock). The morning after, the hub says so ("Vivian Thorne was seen asking ... about N days")
##    and the notebook keeps the countdown. A piece she buys is a legitimate purchase (LK.move): no
##    stealing. The authored races keep their own scripts: the cake stand on the hill (w6, June's counter)
##    and Unit 31C (the finale) only get a line and a countdown here (story_clock), never a second script.
## 2. Her price (price_now): what she set when she got it (entry.v_base) climbs VCLIMB a week while she
##    holds it, up to LC.ceiling; in a "quiet month" (bad_month(): weeks 8, 14, 20...; the Gazette says
##    "Thorne Fine Antiques had a quiet month") it dips VDIP, but never under 1.2x what you sold it for,
##    nor under what she paid (plus a little: a move never makes a piece cheaper).
## 3. Cashless ways back (cashless(), listed by LC.routes after the buy-back; price 0), each through
##    LC.recover (the registry's gate takes the piece in as the genuine one) and each at most ONCE per
##    piece (entry.free_back: a piece that came back free and was sold again is only ever for sale), and
##    never for a piece you sold yourself (entry.sold_for > 0: you had your price; buying it back costs at
##    least 1.2x that), so no sale-and-win-back loop pays:
##      trade   Agnes Thorne's sketchbook (not Larkspur: paper, her hand). A side hunt: Dot's word (beat
##              rw9_sketchbook_dot) -> June's note: the Bellweather cottage (rw9_sketchbook_june) -> the
##              Gazette names the sale -> found at a Bellweather estate sale (Fri/Sat, family rotation), or
##              Marisol keeps it back for you at any sale after SK_KEPT days, or drops it at the booth
##              after SK_DROP days. Traded for one piece of your choice (flags.sk_stage 4).
##      wager   the dealer's wager at Pellerin's: Gus's unlisted lot, both of you appraise it (the
##              workshop's loupe game), closest to his paperwork wins. Once a week (flags.v9_wager_week);
##              losing costs the room's coffee ($20, if you have it) and her pride; each loss in a row
##              loosens her (she plays it fast and loose when she's winning), so it's never hopeless.
##      proof   her window creamer (a gift-shop copy with Agnes's name on the card). Dot points it out
##              (beat rw9_dot_window); with appraisal evidence (any Larkspur piece or copy under your loupe)
##              you tell her, quietly, and she deals: one piece. Once.
##      partner the w9 partnership (vivian_ally): one piece for the case with both names on it. Once.
##    Vivian's table (table(), once a week at Pellerin's) offers all of it: buy, trade, wager, proof,
##    partner. The notebook writes her asks per piece (asks_lines()).

const LK := preload("res://autoload/larkspur.gd")
const EData := preload("res://scenes/venues/estate/estate_data.gd")

## Days Vivian takes to reach a piece once it's with a holder of this kind (0 = she doesn't race it).
const VCLOCK := {
	"customer": [8, 12], "june": [8, 11], "reyes_family": [9, 13], "reyes_cousin": [7, 10],
	"swapline": [7, 10], "city_buyer": [7, 10], "collector": [6, 9], "panama_dealer": [5, 8], "other": [5, 8],
}
## Her price climbs this share of what she set a week while she holds a piece.
const VCLIMB := 0.05
## A quiet month: her prices dip by this share (never under the floor).
const VDIP := 0.8
const BAD_FIRST := 8
const BAD_EVERY := 6
## The sketchbook hunt: Marisol keeps it back for you after this many days of June's note; drops it at
## your booth after SK_DROP.
const SK_KEPT := 21
const SK_DROP := 35
const SK_PRICE := 25
## The dealer's wager: Vivian's eye, her tools, her coffee.
const V_SKILL := 0.72
const V_TOOLS := 2
const COFFEE := 20
const LOSS_SLACK := 0.35

const SKETCHBOOK := "agnes_sketchbook"

static func LC() -> GDScript:
	return LK.chains()

static func week() -> int:
	return (GameState.day - 1) / 7 + 1

static func _r10(x: float) -> int:
	return int(round(x / 10.0)) * 10

static func f() -> Dictionary:
	return GameState.flags

# =============================================================================================
# 1. The clock
# =============================================================================================
## Days Vivian needs to reach a piece with `who` (0: she doesn't race this holder). Seeded like hold_days.
static func clock_days(id: String, who: String, moves: int) -> int:
	var kd: String = LC().kind_of(who)
	if not VCLOCK.has(kd):
		return 0
	var h: Array = VCLOCK[kd]
	var s := absi(("v|%s|%s|%s|%d" % [str(GameState.stats.get("run_id", "")), id, who, moves]).hash())
	return int(h[0]) + s % (int(h[1]) - int(h[0]) + 1)

## lark_chains.plan(): fold her clock into the chain. Returns [next, next_at] (maybe unchanged).
static func fold(id: String, who: String, moves: int, nx: String, at: int) -> Array:
	var e := LK.entry(id)
	e["v_clock"] = nx == "vivian"
	e["v_told"] = 0
	if nx == "" or LC().kind_of(who) == "vivian":
		return [nx, at]
	var vd := clock_days(id, who, moves)
	if vd <= 0:
		return [nx, at]
	var vat := int(e.get("since", GameState.day)) + vd
	if vat < at:
		e["v_clock"] = true
		return ["vivian", vat]
	return [nx, at]

## The piece Vivian is racing you to (her next stop), and the day she gets there (0 if none).
static func racing(id: String) -> int:
	var e := LK.entry(id)
	if str(e.get("state", "")) != "elsewhere" or str(e.get("next", "")) != "vivian" or LC().promised(id):
		return 0
	return int(e.get("next_at", 0))

static func days_word(n: int) -> String:
	if n <= 1:
		return "a day or so"
	if n <= 3:
		return "any day now"
	return "about %d days" % n

## The notebook's countdown for a piece Vivian is racing you to.
static func clock_line(id: String) -> String:
	var at := racing(id)
	if at <= 0:
		return ""
	var left := maxi(0, at - GameState.day)
	if left <= 3:
		return "Vivian's been asking after it: any day now, unless I get there first."
	return "Vivian's been asking after it: %s before she has it, unless I get there first." % days_word(left)

## The authored races (one line and a countdown, never a second script): the cake stand on the hill
## (w6: June's counter, days 38-41) and Unit 31C (the finale, day 83). {} when none.
static func story_clock(id: String) -> Dictionary:
	var st := LK.state(id)
	if not st in ["rumoured", "located"]:
		return {}
	var d := GameState.day
	match id:
		"larkspur_cake_stand":
			if d <= 41 and not bool(f().get("beat_w6_vivian_june", false)):
				return {"until": 38, "line": "Vivian's been up the hill asking after it too. June thinks she'll have it by week six (%s)." % ("about %d days" % (38 - d) if d < 38 else "this week"),
					"news": "Word from June: Vivian Thorne was seen up on the hill, asking after a Larkspur cake stand."}
		"larkspur_vase":
			if d <= 84 and not bool(f().get("finale_done", false)) and st == "located":
				return {"until": 83, "line": "Vivian means to bid on Unit 31C: Pellerin's, the last Saturday (%s)." % ("about %d days" % (83 - d) if d < 83 else "today"),
					"news": "Word from Gus: Vivian Thorne has been asking about Unit 31C. She means to bid."}
	return {}

# =============================================================================================
# 2. Her price
# =============================================================================================
static func bad_month(w := -1) -> bool:
	if w < 0:
		w = week()
	return w >= BAD_FIRST and (w - BAD_FIRST) % BAD_EVERY == 0

## Never under 1.2x what you sold it for, nor under what she paid (plus a little).
static func floor_price(id: String) -> int:
	var e := LK.entry(id)
	var fl := _r10(float(e.get("sold_for", 0)) * LC().HOLDER_MARGIN)
	var hp := int(e.get("holder_paid", 0))
	if hp > 0:
		fl = maxi(fl, maxi(_r10(hp * 1.05), hp + 10))
	return mini(fl, LC().ceiling(id))

## What Vivian asks today for a piece she holds (0 if she doesn't hold it).
static func price_now(id: String) -> int:
	var e := LK.entry(id)
	if str(e.get("state", "")) != "elsewhere" or LC().kind_of(str(e.get("holder", ""))) != "vivian":
		return 0
	var base := int(e.get("v_base", 0))
	if base <= 0:
		base = int(e.get("price", 0))
		e["v_base"] = base
	var weeks := maxi(0, (GameState.day - int(e.get("since", GameState.day))) / 7)
	var p := mini(_r10(base * (1.0 + VCLIMB * weeks)), LC().ceiling(id))
	p = maxi(p, mini(base, LC().ceiling(id)))
	if bad_month():
		p = mini(p, maxi(_r10(p * VDIP), floor_price(id)))
	return p

## The price she started at (for "up $X since she got it").
static func base_price(id: String) -> int:
	return int(LK.entry(id).get("v_base", 0))

# =============================================================================================
# 3. Cashless ways back
# =============================================================================================
static func vivian_holds(id: String) -> bool:
	return LK.state(id) == "elsewhere" and LC().kind_of(LK.holder(id)) == "vivian"

## The piece came back free once already: only her price from now on (no farming).
static func free_used(id: String) -> bool:
	return int(LK.entry(id).get("free_back", 0)) > 0

## A piece you sold yourself (for money: entry.sold_for) gets no favours: you had your price, now you
## pay hers. (Otherwise selling a piece high and winning it back free would be a profit.)
static func sold_by_you(id: String) -> bool:
	return int(LK.entry(id).get("sold_for", 0)) > 0

static func eligible(id: String) -> bool:
	return vivian_holds(id) and not free_used(id) and not sold_by_you(id)

static func eligible_pieces() -> Array:
	var out: Array = []
	for id in LK.PIECES:
		if eligible(id):
			out.append(id)
	return out

static func sketchbook() -> Dictionary:
	for it in GameState.inventory:
		if it is Dictionary and str(it.get("id", "")) == SKETCHBOOK:
			return it
	return {}

static func sk_stage() -> int:
	return int(f().get("sk_stage", 0))

static func can_trade(id: String) -> bool:
	return eligible(id) and not sketchbook().is_empty()

static func wager_open(id: String = "") -> bool:
	if int(f().get("v9_wager_week", 0)) == week():
		return false
	return eligible(id) if id != "" else not eligible_pieces().is_empty()

## You know a later copy when you see one: a Larkspur piece (or a copy) has been under your loupe, or
## the w7 teapot taught you the hard way.
static func evidence() -> bool:
	if bool(f().get("lk_copy_caught", false)):
		return true
	if str(f().get("teapot_hunt_result", "")) in ["fake_only", "got_both"] or bool(f().get("teapot_asked_real", false)):
		return true
	for id in LK.PIECES:
		var nb: Dictionary = GameState.notebook.get(id, {})
		if int(nb.get("tells_known", 0)) >= 1 or bool(nb.get("researched", false)):
			return true
	for it in GameState.inventory:
		if it is Dictionary and LK.is_piece(str(it.get("id", ""))) and bool(it.get("repro_known", false)):
			return true
	return false

static func can_prove(id: String) -> bool:
	return eligible(id) and bool(f().get("lk_window_hint", false)) and not f().has("lk_proof_done") and evidence()

static func can_partner(id: String) -> bool:
	return eligible(id) and bool(f().get("vivian_ally", false)) and not f().has("lk_partner_done")

const ROUTE_LABEL := {
	"trade": "Trade her Agnes Thorne's sketchbook for it. Vivian's table, Pellerin's (Wed & Sat).",
	"wager": "Take her dealer's wager at Pellerin's: out-appraise her on Gus's mystery lot. Once a week.",
	"proof": "Tell her, quietly, that her window creamer is a later copy. She'll deal.",
	"partner": "Partners: she'll lend it to the case with both names on the card.",
}

## The cashless ways back open for a piece today ({kind, where, who, price 0, holder, label}).
static func cashless(id: String) -> Array:
	var out: Array = []
	if not eligible(id):
		return out
	for kind in ["trade", "wager", "proof", "partner"]:
		var ok := false
		match kind:
			"trade": ok = can_trade(id)
			"wager": ok = wager_open(id)
			"proof": ok = can_prove(id)
			"partner": ok = can_partner(id)
		if ok:
			out.append({"kind": kind, "where": "auction", "who": "vivian", "price": 0, "holder": "vivian", "label": str(ROUTE_LABEL[kind])})
	return out

const PROV := {
	"trade": "Traded back from Vivian Thorne for Agnes Thorne's sketchbook. The real one: it never left the registry.",
	"wager": "Won back from Vivian Thorne: the dealer's wager at Pellerin's, Gus judging. The real one.",
	"proof": "Vivian Thorne let it go after you told her, quietly, about her window creamer. The real one.",
	"partner": "Lent back by Vivian Thorne, your partner: for the case, with both names on the card. The real one.",
}

## Takes a piece back from Vivian without money (one of the cashless routes). Through LC.recover, so the
## gate vouches for it. Returns the instance ({} if it can't).
static func take_back(id: String, kind: String) -> Dictionary:
	if not eligible(id):
		return {}
	var inst: Dictionary = LC().recover(id, 0, "auction")
	if inst.is_empty():
		return {}
	LK.entry(id)["free_back"] = GameState.day
	inst["provenance"] = str(PROV.get(kind, PROV.trade))
	GameState.stats["lk_cashless"] = int(GameState.stats.get("lk_cashless", 0)) + 1
	var log: Array = f().get("v9_log", []) if f().get("v9_log", []) is Array else []
	log.append({"day": GameState.day, "id": id, "kind": kind})
	f()["v9_log"] = log
	return inst

static func trade(id: String) -> Dictionary:
	var sk := sketchbook()
	if sk.is_empty() or not eligible(id):
		return {}
	GameState.remove_item(str(sk.uid), "vivian", "Traded to Vivian Thorne")
	var inst := take_back(id, "trade")
	f()["sk_stage"] = 4
	f()["sk_traded_for"] = id
	GameState.add_rel("vivian", 2)
	return inst

static func prove(id: String) -> Dictionary:
	if not can_prove(id):
		return {}
	var inst := take_back(id, "proof")
	if not inst.is_empty():
		f()["lk_proof_done"] = GameState.day
		GameState.add_rel("vivian", 1)
	return inst

static func partner(id: String) -> Dictionary:
	if not can_partner(id):
		return {}
	var inst := take_back(id, "partner")
	if not inst.is_empty():
		f()["lk_partner_done"] = GameState.day
	return inst

# ---------------------------------------------------------------------------------------- the wager
## Gus's unlisted lot this week: one piece off a consignment (seeded by the save and the week).
static func wager_lot(w := -1) -> Dictionary:
	if w < 0:
		w = week()
	var r := RandomNumberGenerator.new()
	r.seed = absi(("wager|%s|%d" % [str(GameState.stats.get("run_id", "")), w]).hash())
	var inst: Dictionary = {}
	for i in 6:
		inst = ItemDB.roll_item("auction", r, {"min_rarity": 2, "max_rarity": 4, "no_story": true, "min_value": 150, "quality_bias": 0.2})
		if not inst.is_empty() and not LK.is_piece(str(inst.get("id", ""))):
			break
	if inst.is_empty():
		inst = ItemDB.roll_item("auction", r, {"no_story": true})
	# a consignment worth arguing over: cleaned up for the sale
	inst["condition"] = maxi(int(inst.get("condition", 80)), 80)
	inst["dirt"] = mini(int(inst.get("dirt", 10)), 15)
	inst["uid"] = "wager_%d" % w
	inst["appraised"] = false
	inst["provenance"] = "Consigned to Pellerin's this morning. Gus has the paperwork in his shirt pocket."
	return inst

static func _estimate(inst: Dictionary, truth: float, skill: float, tools: int, r: RandomNumberGenerator) -> int:
	var half := ItemDB.appraisal_spread(skill, tools)
	var c := truth * (1.0 + clampf(r.randfn(0.0, half * 0.5), -half * 1.5, half * 1.5))
	return maxi(5, _r10(c) if c >= 50 else int(round(c)))

## Judges the wager: your figure (your eye + what the loupe found: perf = the appraise game's result),
## hers, and Gus's paperwork (the lot's true value). Seeded per save and week (no re-rolls).
static func wager_judge(lot: Dictionary, perf: Dictionary, w := -1) -> Dictionary:
	if w < 0:
		w = week()
	var seed_s := "%s|%d" % [str(GameState.stats.get("run_id", "")), w]
	var fake := not bool(lot.get("authentic", true))
	var truth := float(ItemDB.market_value(lot))
	var genuine_v := truth
	if fake:
		var g := lot.duplicate(true)
		g["authentic"] = true
		g.erase("later_copy")
		genuine_v = float(ItemDB.market_value(g))
	var tl: Dictionary = load("res://scenes/workshop/ws_common.gd").tools()
	var skill := clampf(GameState.appraisal_skill() + 0.09 * int(perf.get("n_found", 0)) + 0.04 * int(tl.get("loupe", 0)) + (0.05 if bool(perf.get("used_uv", false)) else 0.0), 0.0, 0.95)
	var tools_n := mini(3, 1 + (1 if bool(perf.get("used_uv", false)) else 0) + (1 if bool(perf.get("used_books", false)) else 0))
	var ry := RandomNumberGenerator.new()
	ry.seed = absi(("you|" + seed_s).hash())
	var rv := RandomNumberGenerator.new()
	rv.seed = absi(("her|" + seed_s).hash())
	var you_caught := fake and bool(perf.get("caught_fake", false))
	var her_caught := fake and rv.randf() < 0.25 + 0.5 * V_SKILL + 0.08 * V_TOOLS
	var you := _estimate(lot, truth if (not fake or you_caught) else genuine_v, skill, tools_n, ry)
	var her := _estimate(lot, truth if (not fake or her_caught) else genuine_v, V_SKILL, V_TOOLS, rv)
	var losses := int(f().get("v9_wager_losses", 0))
	var you_err := absf(you - truth)
	var her_err := absf(her - truth) * (1.0 + LOSS_SLACK * losses)
	return {"you": you, "her": her, "truth": int(truth), "win": you_err <= her_err + 1.0, "fake": fake,
		"you_caught": you_caught, "her_caught": her_caught, "skill": skill, "losses": losses}

## Settles this week's wager on a piece. Win: she hands it over. Lose: coffee for the room, her pride, a
## week to wait (and she gets a little careless: LOSS_SLACK).
static func wager_settle(id: String, win: bool) -> Dictionary:
	if not wager_open(id):
		return {}
	f()["v9_wager_week"] = week()
	f()["v9_wagers"] = int(f().get("v9_wagers", 0)) + 1
	if win:
		f()["v9_wager_losses"] = 0
		var inst := take_back(id, "wager")
		GameState.add_rel("vivian", 1)
		return inst
	f()["v9_wager_losses"] = int(f().get("v9_wager_losses", 0)) + 1
	if GameState.money >= COFFEE:
		GameState.add_money(-COFFEE, "Coffee for the room (Vivian's wager)")
	return {}

# =============================================================================================
# The sketchbook hunt, the window hint, the morning's word
# =============================================================================================
## The next Bellweather cottage sale (Fri/Sat, Marisol's family rotation) from day `from` (0 if none soon).
static func next_bellweather(from: int) -> int:
	for d in range(from, from + 60):
		var wd := (d - 1) % 7
		if (wd == 4 or wd == 5) and str(EData.family_for_day(d).get("id", "")) == "bellweather":
			return d
	return 0

static func bellweather_today() -> bool:
	return GameState.venue_open("estate") and str(EData.family_for_day(GameState.day).get("id", "")) == "bellweather"

## Where the hunt stands (the notebook's line; "" before Dot's word).
static func hunt_line() -> String:
	match sk_stage():
		1: return "Agnes Thorne's sketchbook: Dot says June knows where Agnes lodged in 1927. Waiting on her note."
		2:
			var nb := next_bellweather(GameState.day)
			var when := (" Next sale there: %s, day %d." % [Palette.weekday(nb), nb]) if nb > 0 else ""
			if GameState.day >= int(f().get("sk_day", 0)) + SK_KEPT:
				return "Agnes Thorne's sketchbook: Marisol's keeping it back for me. Any estate sale."
			return "Agnes Thorne's sketchbook: June says the Bellweather cottage by the falls, the sewing room.%s" % when
		3: return "Agnes Thorne's sketchbook: mine. Vivian would trade for it."
		4: return "Agnes Thorne's sketchbook: with Vivian now. She keeps it in her coat."
	return ""

## The morning's word (lark_chains.morning_news calls this at each new morning): Vivian seen asking, the
## authored races' countdown, her quiet month, the hunt's Gazette line. Also raises the due flags the
## hunt's beats wait on (beats.json rw9_*).
static func morning_news() -> Array:
	var out: Array = []
	var d := GameState.day
	var any_v := false
	for id in LK.PIECES:
		if vivian_holds(id):
			any_v = true
		var e := LK.entry(id)
		var at := racing(id)
		if at > 0 and int(e.get("v_told", 0)) != at:
			e["v_told"] = at
			if at - d > 3:   # (closer than that, the chain's own "any day now" word says it)
				var who := str(e.holder)
				out.append("Word from %s: Vivian Thorne was seen asking %s about the Larkspur %s. She'll have it in %s, unless you get there first." % [
					Palette.cast_name(LC().news_source(LC().kind_of(who))), "June" if who == "june" else LK.holder_label(who),
					str(LK.SHORT[id]).to_lower(), days_word(at - d)])
		var sc := story_clock(id)
		if not sc.is_empty() and not f().has("v9_story_" + id):
			f()["v9_story_" + id] = d
			out.append(str(sc.news))
	if any_v and not f().has("v9_first_day"):
		f()["v9_first_day"] = d
	# her quiet month (the Monday of it)
	if bad_month() and int(f().get("v9_bad_told", 0)) != week():
		f()["v9_bad_told"] = week()
		out.append("The Gazette: Thorne Fine Antiques had a quiet month.%s" % (" Word is Vivian's pricing to move." if any_v else ""))
	# the sketchbook left your stock some other way (sold by hand): Marisol tracks it down and keeps it
	# back for you again, so the trade can't be lost
	if sk_stage() == 3 and sketchbook().is_empty():
		f()["sk_stage"] = 2
		f()["sk_day"] = d - SK_KEPT
		out.append("Word from Marisol: she's tracked down Agnes Thorne's sketchbook again, and she's keeping it back for you.")
	# the hunt's beats
	var first := int(f().get("v9_first_day", 0))
	if first > 0 and sk_stage() == 0 and d >= maxi(10, first + 1):
		f()["sk_dot_due"] = 1
	if sk_stage() == 1 and d >= int(f().get("sk_day", d)) + 2:
		f()["sk_june_due"] = 1
	if sk_stage() == 2:
		var nb := next_bellweather(d)
		if nb > 0 and nb - d <= 6 and int(f().get("sk_gazette", 0)) != nb:
			f()["sk_gazette"] = nb
			out.append("The Gazette's estate notices: Marisol Reyes opens the Bellweather cottage by the falls on %s. Ruth Bellweather, seamstress, 1928–2024." % Palette.weekday(nb))
		if d >= int(f().get("sk_day", d)) + SK_DROP:
			f()["sk_drop_due"] = 1
	if first > 0 and d >= first + 7 and not f().has("lk_window_hint"):
		f()["lk_window_due"] = 1
	return out

## VN hook: call rw9 <what> [arg]
static func hook(args: Array) -> void:
	if args.is_empty():
		return
	var what := str(args[0])
	var piece := str(f().get("v9_piece", ""))
	match what:
		"sk_stage":
			var st := int(str(args[1])) if args.size() > 1 else sk_stage() + 1
			if st > sk_stage():
				f()["sk_stage"] = st
				f()["sk_day"] = GameState.day
			f().erase("sk_dot_due")
			f().erase("sk_june_due")
		"sk_give":
			give_sketchbook(int(str(args[1])) if args.size() > 1 else 0)
		"window_hint":
			f()["lk_window_hint"] = GameState.day
			f().erase("lk_window_due")
		"trade":
			trade(piece)
		"wager_win":
			wager_settle(piece, true)
		"wager_lose":
			wager_settle(piece, false)
		"proof":
			prove(piece)
		"partner":
			partner(piece)

## The sketchbook, found: into your stock (a keepsake; paid what Marisol's box asks, or what you have).
static func give_sketchbook(price: int) -> Dictionary:
	if not sketchbook().is_empty() or sk_stage() >= 3:
		return {}
	var p := maxi(0, price) if GameState.money >= price else 0   # short today: "pay me next time"
	if p > 0:
		GameState.add_money(-p, "Estate sale: Ruth Bellweather's box")
	var inst := GameState.story_give(SKETCHBOOK, "estate", p)
	inst["provenance"] = "From Ruth Bellweather's sewing room: a box of her mother's things. Agnes Thorne lodged over it in 1926-28. A.T. 1927 inside the cover."
	inst["keepsake"] = true
	f()["sk_stage"] = 3
	f()["sk_day"] = GameState.day
	f().erase("sk_drop_due")
	Toast.show_toast("Agnes Thorne's sketchbook: in your stock", "story", "star", 3.5)
	return inst

## The estate sale's intro (estate.gd): on a Bellweather day, or once Marisol has kept it back for you.
static func estate_find(_host = null) -> void:
	if sk_stage() != 2:
		return
	var kept := GameState.day >= int(f().get("sk_day", 0)) + SK_KEPT
	if not bellweather_today() and not kept:
		return
	if int(f().get("sk_seen_day", 0)) == GameState.day:
		return
	f()["sk_seen_day"] = GameState.day
	await VN.play("rw9_sketchbook", "find_bellweather" if bellweather_today() else "find_kept")

# =============================================================================================
# Vivian's table (Pellerin's, once a week): buy, trade, wager, prove, partner
# =============================================================================================
static func any_cashless() -> bool:
	for id in LK.PIECES:
		if not cashless(id).is_empty():
			return true
	return false

static func table_due() -> bool:
	return int(f().get("lk_vtable_week", 0)) != week() and (not LC().vivian_pieces(true).is_empty() or any_cashless())

## The table's menu today: [[label, action]] (action: buy / trade / wager / proof / partner / done).
static func table_options() -> Array:
	var out: Array = []
	if not LC().vivian_pieces(true).is_empty():
		out.append(["See what's for sale", "buy"])
	var e := eligible_pieces()
	if not e.is_empty():
		if not sketchbook().is_empty():
			out.append(["Show her Agnes's sketchbook", "trade"])
		if wager_open():
			out.append(["Take her wager: out-appraise her", "wager"])
		if can_prove(str(e[0])):
			out.append(["About the creamer in your window...", "proof"])
		if can_partner(str(e[0])):
			out.append(["Partners: the case needs a piece", "partner"])
	out.append(["That's all, thank you", "done"])
	return out

static func _names(ids: Array) -> String:
	var n: Array = []
	for id in ids:
		n.append(str(LK.SHORT[str(id)]).to_lower())
	return " and ".join(n) if n.size() <= 2 else ", ".join(n.slice(0, n.size() - 1)) + " and " + str(n[-1])

## Asks which of her pieces (only one: no question). Returns "" if you change your mind.
static func pick_piece(prompt: String, ids: Array) -> String:
	if ids.size() == 1:
		return str(ids[0])
	var opts: Array = []
	for id in ids:
		opts.append("The %s (her price %s)" % [str(LK.SHORT[str(id)]).to_lower(), Palette.money_str(price_now(str(id)))])
	opts.append("Never mind")
	var ch: int = await VN.ask(prompt, opts, "")
	return "" if ch >= ids.size() else str(ids[ch])

## The table's prompt: what's on it and her prices today (a quiet month says so).
static func table_prompt(again := false) -> String:
	var parts: Array = []
	for id in LK.PIECES:
		if vivian_holds(id):
			parts.append("%s %s" % [str(LK.SHORT[id]).to_lower(), Palette.money_str(price_now(id))])
	if parts.is_empty():
		return "Vivian's table."
	var t := ("Still on Vivian's table: " if again else "On Vivian's table: ") + ", ".join(parts) + "."
	if bad_month():
		t += " A quiet month: her prices are down."
	return t

static func table(host = null) -> void:
	if not table_due():
		return
	f()["lk_vtable_week"] = week()
	VN.begin()
	VN.hide_char("gus")
	await VN.play("rw9_vivian", "table_quiet" if bad_month() else "table_open")
	var first := true
	while true:
		var opts := table_options()
		if opts.size() <= 1 and not first:
			break
		var labels: Array = []
		for o in opts:
			labels.append(str(o[0]))
		VN.hide_char("gus")
		VN.show_char("vivian", "smile", "center")
		var ch: int = await VN.ask(table_prompt(not first), labels, "")
		first = false
		var act := str(opts[ch][1])
		if act == "done":
			await VN.say("vivian", "Next week, then. Don't expect the prices to wait for you.", "smile")
			break
		await _act(act, host)
		var held := false
		for id in LK.PIECES:
			if vivian_holds(id):
				held = true
		if not held:
			await VN.say("vivian", "And that's my table cleared. I'll have to go and find more of her, won't I.", "smile")
			break
	await VN.finish()

static func _act(act: String, host) -> void:
	match act:
		"buy":
			for id in LC().vivian_pieces(true):
				if LK.state(str(id)) == "elsewhere" and GameState.money >= int(LC().route(str(id)).get("price", 0)):
					await LC().offer_scene(str(id), host)
		"trade":
			var id := await pick_piece("Which piece for Agnes's sketchbook?", eligible_pieces())
			if id == "":
				return
			f()["v9_piece"] = id
			GameState.advance_time(15)
			await VN.play("rw9_vivian", "trade")
		"wager":
			var id := await pick_piece("What's she putting up?", eligible_pieces())
			if id == "":
				return
			f()["v9_piece"] = id
			await run_wager(id, host)
		"proof":
			var id := await pick_piece("She'll let one go. Which?", eligible_pieces())
			if id == "":
				return
			f()["v9_piece"] = id
			GameState.advance_time(10)
			await VN.play("rw9_vivian", "proof")
		"partner":
			var id := await pick_piece("Which piece for the case?", eligible_pieces())
			if id == "":
				return
			f()["v9_piece"] = id
			await VN.play("rw9_vivian", "partner")
	var got := str(f().get("v9_piece", ""))
	if got != "" and LK.state(got) == "yours" and act != "buy":
		Toast.show_toast("Larkspur %s: back in your stock" % str(LK.SHORT[got]).to_lower(), "story", "star", 3.0)

## Shot scripts can skip the loupe game (it's the workshop's own, tested there).
static var wager_perf_override: Dictionary = {}

## The dealer's wager, played out: Gus's lot, the loupe (the workshop's appraise game), the figures.
static func run_wager(id: String, host) -> void:
	await VN.play("rw9_vivian", "wager_intro")
	var lot := wager_lot()
	var perf: Dictionary = wager_perf_override
	if perf.is_empty() and is_instance_valid(host):
		var cl := CanvasLayer.new()
		cl.layer = 56
		host.add_child(cl)
		var g = load("res://scenes/workshop/ws_appraise.gd").new()
		g.setup(lot)
		cl.add_child(g)
		perf = await g.done
		if is_instance_valid(cl):
			cl.queue_free()
	GameState.advance_time(20)
	var j := wager_judge(lot, perf)
	var card: CanvasLayer = null
	if is_instance_valid(host):
		var PinCard = load("res://scenes/booth/pin_card.gd")
		var ls := ["Your figure: %s" % Palette.money_str(int(j.you)), "Vivian's figure: %s" % Palette.money_str(int(j.her))]
		if bool(j.fake):
			ls.append("A later copy!" + (" You caught it." if bool(j.you_caught) else "") + (" So did she." if bool(j.her_caught) else ""))
		card = PinCard.show_card(host, {"header": "The dealer's wager", "ids": [str(lot.id)], "title": ItemDB.display_name(lot),
			"lines": ls, "money": int(j.truth), "money_label": "Gus's paperwork", "foot": "Closest wins: %s" % ("you!" if bool(j.win) else "Vivian"), "foot_bad": not bool(j.win)})
	await VN.play("rw9_vivian", "wager_win" if bool(j.win) else "wager_lose")
	if card:
		card.dismiss()

# =============================================================================================
# The notebook
# =============================================================================================
## Vivian's asks for a piece she holds: her price (and why it moved), and the cashless ways back with
## what each still needs. [] for anyone else's piece.
static func asks_lines(id: String) -> Array:
	if not vivian_holds(id):
		return []
	var out: Array = []
	var p := price_now(id)
	var b := base_price(id)
	var why := ""
	if bad_month():
		why = " (a quiet month for her: down for now)"
	elif p > b and b > 0:
		why = " (up %s since she got it; climbs weekly)" % Palette.money_str(p - b)
	else:
		why = " (climbs weekly while she has it)"
	out.append("Her price: %s%s" % [Palette.money_str(p), why])
	if free_used(id):
		out.append("She's done me one favour on this piece. Her price only, now.")
		return out
	if sold_by_you(id):
		out.append("I sold it for %s. No favours on that one: I had my price, now I pay hers." % Palette.money_str(int(LK.entry(id).get("sold_for", 0))))
		return out
	# trade
	if not sketchbook().is_empty():
		out.append("Trade: Agnes's sketchbook. Ready when I am.")
	elif sk_stage() == 4:
		pass
	elif sk_stage() >= 1:
		out.append("Trade: she'd swap for Agnes's sketchbook. Still hunting it.")
	else:
		out.append("Trade: something of Agnes Thorne's that isn't Larkspur? Ask Dot.")
	# wager
	if wager_open(id):
		out.append("Wager: open this week (Pellerin's, Wed & Sat).")
	elif int(f().get("v9_wager_week", 0)) == week():
		out.append("Wager: had this week's. Next week.")
	# proof
	if not f().has("lk_proof_done"):
		if can_prove(id):
			out.append("Proof: her window creamer. I can show her.")
		elif bool(f().get("lk_window_hint", false)):
			out.append("Proof: her window creamer is a copy. Put a Larkspur piece under my loupe first.")
	if can_partner(id):
		out.append("Partners: she'd lend it to the case.")
	return out
