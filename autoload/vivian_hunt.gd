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
##    holds it, up to LC.ceiling. Her spending moves it: for DIP_DAYS after she pays out for a piece (any
##    piece reaching her: note_purchase), she's short of cash and her prices dip VDIP (the Gazette: "Thorne
##    Fine Antiques had a quiet month, and Vivian has just paid out for..."), never under 1.2x what you sold
##    it for, nor under what she paid (plus a little: a move never makes a piece cheaper). Letting her take
##    one piece can make the others cheaper for a week: the clock is a decision.
## 3. Ways back from her. Getting there first is always the cheapest: every way back from Vivian that costs
##    money costs more than the holder she bought from was asking (her price, or the wager's deal at what
##    she paid plus WIN_MARKUP, plus any stakes lost). Never for a piece you sold yourself (entry.sold_for
##    > 0: you had your price, buying it back costs at least 1.2x that), so no sale-and-win-back loop pays:
##      trade   Agnes Thorne's sketchbook (not Larkspur: paper, her hand; a keepsake you can't sell). A
##              side hunt: Dot's word (beat rw9_sketchbook_dot) -> June's note: the Bellweather cottage
##              (rw9_sketchbook_june) -> the Gazette names the sale -> found at a Bellweather estate sale
##              (Fri/Sat, family rotation; turned down, Marisol keeps it back for the next sale), or kept
##              back at any sale after SK_KEPT days, or dropped at the mall after SK_DROP days ($25, owed
##              if you're short). Traded for one piece of your choice (flags.sk_stage 4). Free, once.
##      wager   the dealer's wager at Pellerin's, once a week: you stake STAKE_SHARE of her price in cash or
##              stock (she keeps it if she wins), look at Gus's unlisted lot under the loupe (the workshop's
##              appraise game), then write a figure: one of four brackets on Gus's sheet, your notes beside
##              them (a careful look narrows your notes; a copy you didn't catch pulls them off the sheet).
##              Closest to Gus's paperwork wins. Win: she sells the piece at what she paid plus WIN_MARKUP
##              (entry.v_deal: pay now or later). Lose: the stake, and she loosens (LOSS_SLACK a loss).
##      proof   her window creamer (a gift-shop copy with Agnes's name on the card). Dot points it out
##              (beat rw9_dot_window); with appraisal evidence (any Larkspur piece or copy under your loupe)
##              you tell her, quietly: she lets one piece go, free. Told in front of the gate: she keeps her
##              word coldly (the piece at what she paid, the deal price) and likes you less. Once.
##      partner the w9 partnership (vivian_ally): one piece for the case with both names on it. Once.
##    trade / proof / partner go through LC.recover at 0 (entry.free_back: each piece at most once).
##    Vivian's table (table(), once a week at Pellerin's) offers all of it: buy, trade, wager, proof,
##    partner. The notebook writes her asks per piece (asks_lines()).

const LK := preload("res://autoload/larkspur.gd")
const EData := preload("res://scenes/venues/estate/estate_data.gd")

## Days Vivian takes to reach a piece once it's with a holder of this kind (0 = she doesn't race it).
## Long enough that a holder's own move often comes first (the chains play out: Lucía, the city buyer,
## June's back room), short enough that she's a real deadline. No clock on the man in the Panama hat
## (the design sends him to Hartwell's, step 20).
const VCLOCK := {
	"customer": [10, 18], "june": [11, 18], "reyes_family": [9, 15], "reyes_cousin": [9, 16],
	"swapline": [6, 11], "city_buyer": [9, 16], "collector": [8, 14], "other": [7, 12],
}
## Her price climbs this share of what she set a week while she holds a piece.
const VCLIMB := 0.05
## Short of cash: for DIP_DAYS after she pays out for a piece (any piece reaching her is a purchase) her
## prices dip by this share (never under the floor). The Gazette says so.
const VDIP := 0.8
const DIP_DAYS := 10
## The sketchbook hunt: Marisol keeps it back for you after this many days of June's note (or at once if
## you turned the box down); drops it at your booth after SK_DROP.
const SK_KEPT := 21
const SK_DROP := 35
const SK_PRICE := 25
## The dealer's wager: Vivian's eye, her tools.
const V_SKILL := 0.72
const V_TOOLS := 2
## Each loss in a row loosens her ("winning makes her sloppy").
const LOSS_SLACK := 0.35
## Your stake: this share of her price today, in cash or in stock of that book value (she keeps it if
## she wins).
const STAKE_SHARE := 0.4
## Win, and she sells it at what she paid for it plus this (her trouble). Never a gift: letting her take a
## piece always costs more than getting there first.
const WIN_MARKUP := 1.1
## What she paid where the story put a piece in her hands without a holder's price (the sugar bowl you
## sold her in week two, June's counter in week six, her bid on Unit 31C...).
const STORY_PAID := {"larkspur_teapot": 640, "larkspur_creamer": 400, "larkspur_sugar_bowl": 650,
	"larkspur_cake_stand": 620, "larkspur_vase": 1000}
## Gus's sheet for his lot: four brackets, these multiples of his house estimate.
const BRACKETS := [0.7, 0.85, 1.0, 1.15, 1.3]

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
## Her clock starts when the holder got the piece, or (an older save re-planned on load: entry.v_from)
## today, so a save never wakes up to find she's already there.
static func fold(id: String, who: String, moves: int, nx: String, at: int) -> Array:
	var e := LK.entry(id)
	e["v_clock"] = nx == "vivian"   # she's the next stop (racing you to it)
	e["v_beat"] = false             # ...and her clock beat the holder's own move
	e["v_told"] = 0
	if nx == "" or LC().kind_of(who) == "vivian":
		return [nx, at]
	var vd := clock_days(id, who, moves)
	if vd <= 0:
		return [nx, at]
	var start := maxi(int(e.get("since", GameState.day)), int(e.get("v_from", 0)))
	var vat := start + vd
	if vat < at:
		e["v_clock"] = true
		e["v_beat"] = true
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
	var p := int(LK.entry(id).get("price", 0))
	var cost := (" %s now; hers will cost more." % Palette.money_str(p)) if p > 0 else ""
	if left <= 3:
		return "Vivian's been asking after it: any day now, unless I get there first.%s" % cost
	return "Vivian's been asking after it: %s before she has it, unless I get there first.%s" % [days_word(left), cost]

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
				return {"until": 38, "line": "Vivian's been up the hill asking after it too. June thinks she'll have it by week six (%s)." % ("this week" if d >= 38 else ("about a day" if d == 37 else "about %d days" % (38 - d))),
					"news": "Word from June: Vivian Thorne was seen up on the hill, asking after a Larkspur cake stand."}
		"larkspur_vase":
			if d <= 84 and not bool(f().get("finale_done", false)) and st == "located":
				return {"until": 83, "line": "Vivian means to bid on Unit 31C: Pellerin's, %s." % ("today" if d > 83 else "the last Saturday (%s)" % ("today" if d == 83 else ("tomorrow" if d == 82 else "about %d days" % (83 - d)))),
					"news": "Word from Gus: Vivian Thorne has been asking about Unit 31C. She means to bid."}
	return {}

# =============================================================================================
# 2. Her price
# =============================================================================================
## The day she last paid out for a piece (any piece reaching her is a purchase: lark_chains.plan calls
## note_purchase), and which.
static func spent_day() -> int:
	return int(f().get("v9_spent_day", 0))

static func note_purchase(id: String, d: int) -> void:
	if d >= spent_day():
		f()["v9_spent_day"] = d
		f()["v9_spent_id"] = id

## She's just paid out for a piece: short of cash for DIP_DAYS, and pricing to move.
static func short_of_cash(d := -1) -> bool:
	if d < 0:
		d = GameState.day
	var s := spent_day()
	return s > 0 and d >= s and d < s + DIP_DAYS

## Her prices are down on this piece today: she's short of cash, and it isn't the piece she just paid
## out for (she won't sell that one at a loss the week she bought it).
static func dipped(id: String) -> bool:
	if not short_of_cash():
		return false
	return not (str(f().get("v9_spent_id", "")) == id and int(LK.entry(id).get("since", -1)) == spent_day())

## Kept for old callers: "a quiet month" is now her real spending (short_of_cash).
static func bad_month(_w := -1) -> bool:
	return short_of_cash()

## Never under 1.2x what you sold it for, nor under what she paid (plus a little).
static func floor_price(id: String) -> int:
	var e := LK.entry(id)
	var fl := _r10(float(e.get("sold_for", 0)) * LC().HOLDER_MARGIN)
	var hp := her_cost(id)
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
	if dipped(id):
		p = mini(p, maxi(_r10(p * VDIP), floor_price(id)))
	var deal := int(e.get("v_deal", 0))
	if deal > 0:
		p = mini(p, deal)
	return p

## The price she started at (for "up $X since she got it").
static func base_price(id: String) -> int:
	return int(LK.entry(id).get("v_base", 0))

## What she paid for it: the last holder's price, what you sold it to her for, or the story's figure.
static func her_cost(id: String) -> int:
	var e := LK.entry(id)
	var hp := int(e.get("holder_paid", 0))
	if hp <= 0:
		hp = int(e.get("sold_for", 0))
	return hp if hp > 0 else int(STORY_PAID.get(id, 600))

## A win at her wager (or the proof told in public): she sells at what she paid plus her trouble. Never
## more than her price today.
static func deal_quote(id: String) -> int:
	var d := int(LK.entry(id).get("v_deal", 0))
	if d > 0:
		return d
	var p := price_now(id)
	var q := _r10(her_cost(id) * WIN_MARKUP)
	return mini(q, p) if p > 0 else q

static func has_deal(id: String) -> bool:
	return int(LK.entry(id).get("v_deal", 0)) > 0

## Locks the deal price on a piece (it waits on her table at that price until you pay).
static func set_deal(id: String) -> int:
	var q := deal_quote(id)
	LK.entry(id)["v_deal"] = q
	f()["v9_deal"] = q
	if GameState.money >= q:
		f()["v9_deal_afford"] = 1
	else:
		f().erase("v9_deal_afford")
	return q

## Pays the deal (VN: call rw9 pay_deal): through LC.recover at her price today (the deal or less).
static func pay_deal(id: String) -> Dictionary:
	if not vivian_holds(id):
		return {}
	var p := price_now(id)
	if GameState.money < p:
		return {}
	var inst: Dictionary = LC().recover(id, p, "auction")
	if not inst.is_empty():
		inst["provenance"] = "Bought back from Vivian Thorne at what she paid for it: the dealer's wager at Pellerin's. The real one."
	return inst

# =============================================================================================
# 3. The ways back
# =============================================================================================
static func vivian_holds(id: String) -> bool:
	return LK.state(id) == "elsewhere" and LC().kind_of(LK.holder(id)) == "vivian"

## The piece came back free once already: only her price from now on (no farming).
static func free_used(id: String) -> bool:
	return int(LK.entry(id).get("free_back", 0)) > 0

## A piece you sold yourself (for money: entry.sold_for) gets no favours: you had your price, now you
## pay hers. (Otherwise selling a piece high and winning it back would be a profit.)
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

# ---------------------------------------------------------------------------------------- the stake
## Your cash stake on a piece: STAKE_SHARE of her price today.
static func stake_cash(id: String) -> int:
	return maxi(10, _r10(price_now(id) * STAKE_SHARE))

## Stock she'd take as a stake: yours to lose (not a story piece, a keepsake, Larkspur, on the bench or
## listed on Swapline).
static func stake_candidates() -> Array:
	var out: Array = []
	var BL = load("res://scenes/booth/booth_logic.gd")
	for it in GameState.inventory:
		if not it is Dictionary:
			continue
		var uid := str(it.get("uid", ""))
		if bool(it.get("story", false)) or GameState.not_for_sale(it) or LK.is_piece(str(it.get("id", ""))) \
				or GameState.is_on_bench(uid) or BL.is_listed(uid):
			continue
		out.append(it)
	return out

## The stock she'd take for a piece's stake: the cheapest single piece worth the stake, else your best
## few (at most four) that add up to it. [] if your stock can't cover it.
static func stake_stock(id: String) -> Array:
	var need := stake_cash(id)
	var c := stake_candidates()
	c.sort_custom(func(a, b): return ItemDB.market_value(a) < ItemDB.market_value(b))
	for it in c:
		if ItemDB.market_value(it) >= need:
			return [it]
	var out: Array = []
	var tot := 0
	for i in range(c.size() - 1, -1, -1):
		out.append(c[i])
		tot += ItemDB.market_value(c[i])
		if tot >= need:
			return out
		if out.size() >= 4:
			break
	return []

static func stock_value(items: Array) -> int:
	var t := 0
	for it in items:
		t += ItemDB.market_value(it)
	return t

static func stock_names(items: Array) -> String:
	var n: Array = []
	for it in items:
		n.append(ItemDB.display_name(it))
	if n.size() <= 2:
		return " and ".join(n)
	return "%s and %d more" % [str(n[0]), n.size() - 1]

static func can_stake(id: String) -> bool:
	return GameState.money >= stake_cash(id) or not stake_stock(id).is_empty()

## Cash if you have it, else stock ({} if neither).
static func default_stake(id: String) -> Dictionary:
	var cash := stake_cash(id)
	if GameState.money >= cash:
		return {"kind": "cash", "amount": cash, "label": Palette.money_str(cash)}
	var st := stake_stock(id)
	if st.is_empty():
		return {}
	return stock_stake(st)

static func stock_stake(st: Array) -> Dictionary:
	var uids: Array = []
	for it in st:
		uids.append(str(it.uid))
	return {"kind": "stock", "uids": uids, "amount": stock_value(st), "label": "the " + stock_names(st)}

## Pieces she'll put up at the wager this week: eligible, no deal agreed yet, and a stake you can cover.
static func wager_pieces(need_stake := true) -> Array:
	var out: Array = []
	for id in eligible_pieces():
		if not has_deal(str(id)) and (not need_stake or can_stake(str(id))):
			out.append(id)
	return out

static func wager_open(id: String = "") -> bool:
	if int(f().get("v9_wager_week", 0)) == week():
		return false
	if id != "":
		return eligible(id) and not has_deal(id)
	return not wager_pieces().is_empty()

# ------------------------------------------------------------------------------------- proof, partner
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

## (If she holds the genuine creamer herself, the scene says so: she never put the two side by side.)
static func can_prove(id: String) -> bool:
	return eligible(id) and bool(f().get("lk_window_hint", false)) and not f().has("lk_proof_done") and evidence()

static func can_partner(id: String) -> bool:
	return eligible(id) and bool(f().get("vivian_ally", false)) and not f().has("lk_partner_done")

static func route_label(kind: String, id: String) -> String:
	match kind:
		"trade": return "Trade her Agnes Thorne's sketchbook for it. Vivian's table, Pellerin's (Wed & Sat)."
		"wager": return "Her dealer's wager at Pellerin's, once a week: stake %s (or stock); win and she sells it at what she paid, %s." % [Palette.money_str(stake_cash(id)), Palette.money_str(deal_quote(id))]
		"proof": return "Tell her, quietly, that her window creamer is a later copy. She'll deal."
		"partner": return "Partners: she'll lend it to the case with both names on the card."
	return ""

## The other ways back open for a piece today ({kind, where, who, price, holder, label}). trade / proof /
## partner cost nothing (each once: free_back); the wager's price is what she'd sell at if you win.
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
			out.append({"kind": kind, "where": "auction", "who": "vivian", "price": deal_quote(id) if kind == "wager" else 0,
				"holder": "vivian", "label": route_label(kind, id)})
	return out

const PROV := {
	"trade": "Traded back from Vivian Thorne for Agnes Thorne's sketchbook. The real one: it never left the registry.",
	"proof": "Vivian Thorne let it go after you told her, quietly, about her window creamer. The real one.",
	"partner": "Lent back by Vivian Thorne, your partner: for the case, with both names on the card. The real one.",
}

## Takes a piece back from Vivian without money (trade / proof / partner). Through LC.recover, so the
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
	_log(id, kind)
	return inst

static func _log(id: String, kind: String) -> void:
	var lg: Array = f().get("v9_log", []) if f().get("v9_log", []) is Array else []
	lg.append({"day": GameState.day, "id": id, "kind": kind})
	f()["v9_log"] = lg

static func trade(id: String) -> Dictionary:
	var sk := sketchbook()
	if sk.is_empty() or not eligible(id):
		return {}
	GameState.remove_item(str(sk.uid), "vivian", "Traded to Vivian Thorne")
	var inst := take_back(id, "trade")
	f()["sk_stage"] = 4
	f()["sk_traded_for"] = id
	GameState.add_rel("vivian", 2, "traded Agnes's sketchbook")
	return inst

## Proof. Quietly: she lets the piece go (free, and she likes you a little better). In front of the gate
## (public): she keeps her word, coldly: the piece at what she paid for it (the deal price), and she
## likes you a good deal less.
static func prove(id: String, public := false) -> Dictionary:
	if not can_prove(id):
		return {}
	if public:
		f()["lk_proof_done"] = GameState.day
		f()["lk_proof_public"] = GameState.day
		var q := set_deal(id)
		GameState.add_rel("vivian", -2, "proved her piece a fake, in public")
		_log(id, "proof_public")
		return {"public": true, "deal": q}
	var inst := take_back(id, "proof")
	if not inst.is_empty():
		f()["lk_proof_done"] = GameState.day
		GameState.add_rel("vivian", 1, "proved a fake, quietly")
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

## A figure as a dealer writes it: to the dollar under $100, to $5 under $200, else to $10.
static func _fig(v: float) -> int:
	if v < 100.0:
		return int(round(v))
	if v < 200.0:
		return int(round(v / 5.0)) * 5
	return int(round(v / 10.0)) * 10

static func _estimate(truth: float, skill: float, tools: int, r: RandomNumberGenerator) -> int:
	var half := ItemDB.appraisal_spread(skill, tools)
	var c := truth * (1.0 + clampf(r.randfn(0.0, half * 0.5), -half * 1.5, half * 1.5))
	return maxi(5, _r10(c) if c >= 50 else int(round(c)))

## What you know after the loupe (perf = the appraise game's result) and what's on Gus's sheet:
##   read: your notes' range (lo, hi) around your eye's centre: narrower with each tell found, the UV
##         lamp and the books; centred on the genuine value if the lot is a copy you didn't catch
##   brackets: the four figures you can write down (Gus's house estimate x BRACKETS), mid = your figure;
##         fits[i] where your notes overlap a bracket; hunch = the bracket your notes' centre falls in
##   her: Vivian's figure (her eye, her tools; written inside Gus's sheet); truth: Gus's paperwork
## Seeded per save and week (no re-rolls).
static func wager_read(lot: Dictionary, perf: Dictionary, w := -1) -> Dictionary:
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
	var skill := clampf(GameState.appraisal_skill() + 0.12 * int(perf.get("n_found", 0)) + 0.04 * int(tl.get("loupe", 0)) + (0.08 if bool(perf.get("used_uv", false)) else 0.0), 0.0, 0.95)
	var tools_n := mini(3, 1 + (1 if bool(perf.get("used_uv", false)) else 0) + (1 if bool(perf.get("used_books", false)) else 0))
	var ry := RandomNumberGenerator.new()
	ry.seed = absi(("you|" + seed_s).hash())
	var rv := RandomNumberGenerator.new()
	rv.seed = absi(("her|" + seed_s).hash())
	var rg := RandomNumberGenerator.new()
	rg.seed = absi(("gus|" + seed_s).hash())
	var you_caught := fake and bool(perf.get("caught_fake", false))
	var her_caught := fake and rv.randf() < 0.25 + 0.5 * V_SKILL + 0.08 * V_TOOLS
	# your notes
	var half := ItemDB.appraisal_spread(skill, tools_n)
	var seen := truth if (not fake or you_caught) else genuine_v
	var centre := seen * (1.0 + clampf(ry.randfn(0.0, half * 0.5), -half * 1.5, half * 1.5))
	var lo := maxi(1, _fig(centre * (1.0 - half)))
	var hi := maxi(lo + 1, _fig(centre * (1.0 + half)))
	# Gus's sheet: his house estimate (somewhere near the truth) and four brackets around it
	var est := truth / rg.randf_range(0.8, 1.2)
	var edges: Array = []
	for k in BRACKETS:
		var v := _fig(est * float(k))
		if not edges.is_empty() and v <= int(edges.back()) + 1:
			v = int(edges.back()) + 2
		edges.append(v)
	var brackets: Array = []
	var fits: Array = []
	var hunch := -1
	for i in 4:
		var b0 := int(edges[i])
		var b1 := int(edges[i + 1])
		brackets.append({"lo": b0, "hi": b1, "mid": clampi(_fig((b0 + b1) * 0.5), b0 + 1, b1 - 1)})
		fits.append(not (hi < b0 or lo > b1))
		if centre >= b0 and centre <= b1:
			hunch = i
	if hunch < 0:
		hunch = 0 if centre < float(edges[0]) else 3
	var her := _estimate(truth if (not fake or her_caught) else genuine_v, V_SKILL, V_TOOLS, rv)
	her = clampi(her, int(edges[0]), int(edges[4]))
	return {"truth": int(truth), "fake": fake, "you_caught": you_caught, "her_caught": her_caught, "skill": skill,
		"lo": lo, "hi": hi, "centre": int(centre), "brackets": brackets, "fits": fits, "hunch": hunch, "her": her}

## Judges the wager: your figure (the bracket you wrote down: pick, or your notes' hunch when -1), hers,
## and Gus's paperwork. Each loss in a row loosens her (LOSS_SLACK).
static func wager_judge(lot: Dictionary, perf: Dictionary, w := -1, pick := -1) -> Dictionary:
	var rd := wager_read(lot, perf, w)
	if pick < 0 or pick > 3:
		pick = int(rd.hunch)
	var you := int(rd.brackets[pick].mid)
	var truth := float(rd.truth)
	var losses := int(f().get("v9_wager_losses", 0))
	var you_err := absf(you - truth)
	var her_err := absf(int(rd.her) - truth) * (1.0 + LOSS_SLACK * losses)
	rd["you"] = you
	rd["pick"] = pick
	rd["losses"] = losses
	rd["win"] = you_err <= her_err + 1.0
	return rd

## Settles this week's wager on a piece, with your stake ({kind: cash, amount} or {kind: stock, uids};
## {} = cash if you have it, else stock). Win: your stake stays yours, and she'll sell you the piece at
## what she paid plus her trouble (the deal: pay now or later). Lose: she keeps the stake, a week to
## wait, and she gets a little careless (LOSS_SLACK). Returns {win, deal | lost} ({} if no wager).
static func wager_settle(id: String, win: bool, stake: Dictionary = {}) -> Dictionary:
	if not wager_open(id):
		return {}
	if stake.is_empty():
		var fs = f().get("v9_stake", {})
		stake = fs if fs is Dictionary and str(fs.get("id", id)) == id else {}
	if stake.is_empty():
		stake = default_stake(id)
	if stake.is_empty():
		return {}
	f()["v9_wager_week"] = week()
	f()["v9_wagers"] = int(f().get("v9_wagers", 0)) + 1
	f().erase("v9_stake")
	if win:
		f()["v9_wager_losses"] = 0
		f()["v9_wager_wins"] = int(f().get("v9_wager_wins", 0)) + 1
		var q := set_deal(id)
		GameState.add_rel("vivian", 1, "won the dealer's wager")
		_log(id, "wager_won")
		return {"win": true, "deal": q}
	f()["v9_wager_losses"] = int(f().get("v9_wager_losses", 0)) + 1
	var lost := 0
	if str(stake.get("kind", "")) == "cash":
		lost = mini(int(stake.get("amount", 0)), GameState.money)
		GameState.add_money(-lost, "Staked and lost: Vivian's wager")
	else:
		for u in stake.get("uids", []):
			var it := GameState.get_item(str(u))
			if it.is_empty():
				continue
			lost += ItemDB.market_value(it)
			GameState.remove_item(str(u), "vivian", "Staked and lost: Vivian's wager")
	GameState.stats["v9_stakes_lost"] = int(GameState.stats.get("v9_stakes_lost", 0)) + lost
	_log(id, "wager_lost")
	return {"win": false, "lost": lost}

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

## Marisol is keeping the box back for you: you turned it down once (sk_kept), or it's been SK_KEPT days.
static func sk_kept() -> bool:
	return sk_stage() == 2 and (bool(f().get("sk_kept", false)) or GameState.day >= int(f().get("sk_day", 0)) + SK_KEPT)

## Where the hunt stands (the notebook's line; "" before Dot's word).
static func hunt_line() -> String:
	match sk_stage():
		1: return "Agnes Thorne's sketchbook: Dot says June knows where Agnes lodged. Waiting on her note."
		2:
			var nb := next_bellweather(GameState.day)
			var when := (" Next sale there: %s, day %d." % [Palette.weekday(nb), nb]) if nb > 0 else ""
			if sk_kept():
				return "Agnes Thorne's sketchbook: Marisol's keeping it back for me. Any estate sale."
			return "Agnes Thorne's sketchbook: June says the Bellweather cottage by the falls, the sewing room.%s" % when
		3:
			var owed := int(f().get("sk_owed", 0))
			return "Agnes Thorne's sketchbook: mine, a keepsake (not for sale). Vivian would trade for it.%s" % ((" I owe Marisol %s for the box." % Palette.money_str(owed)) if owed > 0 else "")
		4: return "Agnes Thorne's sketchbook: with Vivian now. She keeps it in her coat."
	return ""

## The morning's word (lark_chains.morning_news calls this at each new morning): Vivian seen asking, the
## authored races' countdown, her spending (and the dip that follows), the hunt's Gazette line. Also
## raises the due flags the hunt's beats wait on (beats.json rw9_*).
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
	# she's just paid out for a piece: short of cash, pricing to move (once per purchase)
	if short_of_cash() and int(f().get("v9_spent_told", 0)) != spent_day():
		f()["v9_spent_told"] = spent_day()
		var sid := str(f().get("v9_spent_id", ""))
		var what := ("the Larkspur %s" % str(LK.SHORT[sid]).to_lower()) if LK.SHORT.has(sid) else "a Larkspur piece"
		# (rw18 round 2: with booth nineteen she shares in the Nest's crowds: no "quiet month" then)
		if int(f().get("vivian_booth", 0)) > 0:
			out.append("The Gazette's dealer column: Vivian Thorne (Thorne Fine Antiques, and booth nineteen at the Nest) has just paid out for %s. Word is she's pricing to move for a week or so." % what)
		else:
			out.append("The Gazette's dealer column: Thorne Fine Antiques had a quiet month, and Vivian Thorne has just paid out for %s. Word is she's pricing to move for a week or so." % what)
	# the box from Ruth's sewing room: paid when you have it
	var owed := int(f().get("sk_owed", 0))
	if owed > 0 and GameState.money >= owed + 50:
		GameState.add_money(-owed, "Marisol: Ruth Bellweather's box")
		f().erase("sk_owed")
		out.append("You settled up with Marisol: %s for Ruth Bellweather's box." % Palette.money_str(owed))
	# a sketchbook that left your stock some other way than the trade (it's a keepsake: no shop, Dot or
	# Swapline sells it, so only an old save): Marisol tracks it down, at a dealer's price, never free
	if sk_stage() == 3 and sketchbook().is_empty():
		f()["sk_stage"] = 2
		f()["sk_kept"] = 1
		f()["sk_price"] = maxi(SK_PRICE, _r10(float(ItemDB.get_def(SKETCHBOOK).get("base_value", 140)) * LC().HOLDER_MARGIN * 2.0))
		out.append("Word from Marisol: she's tracked down Agnes Thorne's sketchbook again. The dealer who had it wants %s." % Palette.money_str(int(f().sk_price)))
	# the hunt's beats
	var first := int(f().get("v9_first_day", 0))
	if first > 0 and sk_stage() == 0 and d >= maxi(10, first + 1):
		f()["sk_dot_due"] = 1
	if sk_stage() == 1 and d >= int(f().get("sk_day", d)) + 2:
		f()["sk_june_due"] = 1
	if sk_stage() == 2:
		var nb := next_bellweather(d)
		if nb > 0 and nb - d <= 6 and int(f().get("sk_gazette", 0)) != nb and not sk_kept():
			f()["sk_gazette"] = nb
			out.append("The Gazette's estate notices: Marisol Reyes opens the Bellweather cottage by the falls on %s. Ruth Bellweather, seamstress, 1928–2024." % Palette.weekday(nb))
		if d >= int(f().get("sk_day", d)) + SK_DROP and not f().has("sk_price"):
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
			give_sketchbook(int(str(args[1])) if args.size() > 1 else SK_PRICE)
		"sk_keep":
			# turned the box down: Marisol keeps it back for you at the next sale (any family's)
			f()["sk_kept"] = 1
		"window_hint":
			f()["lk_window_hint"] = GameState.day
			f().erase("lk_window_due")
		"trade":
			trade(piece)
		"wager_win":
			wager_settle(piece, true)
		"wager_lose":
			wager_settle(piece, false)
		"pay_deal":
			pay_deal(piece)
		"proof":
			prove(piece)
		"proof_public":
			prove(piece, true)
		"partner":
			partner(piece)

## The sketchbook, found: into your stock, a keepsake (never for sale: booth, Dot, Swapline and the
## collectors all leave it be). Marisol's box costs `price`; short today, you owe her (paid at a morning
## when you have it), never free.
static func give_sketchbook(price: int) -> Dictionary:
	if not sketchbook().is_empty() or sk_stage() >= 3:
		return {}
	var p := maxi(price, int(f().get("sk_price", 0)))
	if GameState.money >= p:
		if p > 0:
			GameState.add_money(-p, "Estate sale: Ruth Bellweather's box")
	else:
		f()["sk_owed"] = p   # "pay me next time"
	var inst := GameState.story_give(SKETCHBOOK, "estate", p)
	inst["provenance"] = "From Ruth Bellweather's sewing room: a box of her mother's things. Agnes Thorne lodged over it from 1926 and kept the room to paint in for years after. A.T. 1927 inside the cover; the last pages are from 1945."
	inst["keepsake"] = true
	f()["sk_stage"] = 3
	f()["sk_day"] = GameState.day
	f().erase("sk_drop_due")
	f().erase("sk_kept")
	f().erase("sk_price")
	Toast.show_toast("Agnes Thorne's sketchbook: a keepsake, kept in the office", "story", "star", 3.5)
	return inst

## The estate sale's intro (estate.gd): on a Bellweather day, or once Marisol has kept it back for you.
static func estate_find(_host = null) -> void:
	if sk_stage() != 2:
		return
	if not bellweather_today() and not sk_kept():
		return
	if int(f().get("sk_seen_day", 0)) == GameState.day:
		return
	var held: bool = GameState.begin_scene()
	f()["sk_seen_day"] = GameState.day
	await VN.play("rw9_sketchbook", "find_kept" if sk_kept() else "find_bellweather")
	GameState.end_scene(held)

# =============================================================================================
# Vivian's table (Pellerin's, once a week): buy, trade, wager, prove, partner
# =============================================================================================
static func any_cashless() -> bool:
	for id in LK.PIECES:
		if not cashless(id).is_empty():
			return true
	return false

static func table_due() -> bool:
	return int(f().get("lk_vtable_week", 0)) != week() and (not LC().vivian_pieces(true).is_empty() or any_way_open())

## Something on her table you can do this week (not just look at): a trade, a stakeable wager, a proof,
## a partner's favour.
static func any_way_open() -> bool:
	if not wager_pieces().is_empty() and wager_open():
		return true
	for id in eligible_pieces():
		if can_trade(str(id)) or can_prove(str(id)) or can_partner(str(id)):
			return true
	return false

## The table's menu today: [[label, action]] (action: buy / trade / wager / proof / partner / done).
static func table_options() -> Array:
	var out: Array = []
	if not LC().vivian_pieces(true).is_empty():
		out.append(["See what's for sale", "buy"])
	var e := eligible_pieces()
	if not e.is_empty():
		if not sketchbook().is_empty():
			out.append(["Show her Agnes's sketchbook", "trade"])
		if wager_open() and not wager_pieces().is_empty():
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
static func pick_piece(prompt: String, ids: Array, wager := false) -> String:
	if ids.size() == 1:
		return str(ids[0])
	var opts: Array = []
	for id in ids:
		var nm := str(LK.SHORT[str(id)]).to_lower()
		if wager:
			opts.append("The %s (stake %s; win: %s)" % [nm, Palette.money_str(stake_cash(str(id))), Palette.money_str(deal_quote(str(id)))])
		else:
			opts.append("The %s (her price %s)" % [nm, Palette.money_str(price_now(str(id)))])
	opts.append("Never mind")
	var ch: int = await VN.ask(prompt, opts, "")
	return "" if ch >= ids.size() else str(ids[ch])

## The table's prompt: what's on it and her prices today (short of cash says so).
static func table_prompt(again := false) -> String:
	var parts: Array = []
	for id in LK.PIECES:
		if vivian_holds(id):
			parts.append("%s %s" % [str(LK.SHORT[id]).to_lower(), Palette.money_str(price_now(id))])
	if parts.is_empty():
		return "Vivian's table."
	var t := ("Still on Vivian's table: " if again else "On Vivian's table: ") + ", ".join(parts) + "."
	if short_of_cash():
		var sid := str(f().get("v9_spent_id", ""))
		var any_down := false
		for id in LK.PIECES:
			if vivian_holds(id) and dipped(id):
				any_down = true
		if any_down:
			t += " She's just paid out for %s: the rest is marked down." % (("the " + str(LK.SHORT[sid]).to_lower()) if LK.SHORT.has(sid) else "a piece")
	return t

static func table(host = null) -> void:
	if not table_due():
		return
	var saves_held: bool = GameState.begin_scene()
	f()["lk_vtable_week"] = week()
	VN.begin()
	VN.hide_char("gus")
	await VN.play("rw9_vivian", "table_quiet" if short_of_cash() else "table_open")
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
	GameState.end_scene(saves_held)

static func _act(act: String, host) -> void:
	f()["v9_piece"] = ""
	match act:
		"buy":
			for id in LC().vivian_pieces(true):
				if LK.state(str(id)) == "elsewhere" and GameState.money >= price_now(str(id)):
					await LC().offer_scene(str(id), host)
		"trade":
			var id := await pick_piece("Which piece for Agnes's sketchbook?", eligible_pieces())
			if id == "":
				return
			f()["v9_piece"] = id
			GameState.advance_time(15)
			await VN.play("rw9_vivian", "trade")
		"wager":
			var id := await pick_piece("What's she putting up?", wager_pieces(), true)
			if id == "":
				return
			f()["v9_piece"] = id
			await run_wager(id, host)
		"proof":
			var id := await pick_piece("She'll let one go. Which?", eligible_pieces())
			if id == "":
				return
			f()["v9_piece"] = id
			# she holds the genuine creamer herself: the scene owns up to never comparing the two
			if vivian_holds("larkspur_creamer"):
				f()["v9_has_creamer"] = 1
			else:
				f().erase("v9_has_creamer")
			f()["v9_deal"] = deal_quote(id)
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

## The dealer's wager, played out: her terms and your stake, Gus's lot under your loupe (the workshop's
## appraise game), the figure you write down (four brackets on Gus's sheet, your notes beside them), the
## result.
static func run_wager(id: String, host) -> void:
	f()["v9_deal"] = deal_quote(id)
	await VN.play("rw9_vivian", "wager_intro")
	# the stake: cash, or stock of that book value
	var cash := stake_cash(id)
	var st := stake_stock(id)
	var opts: Array = []
	if GameState.money >= cash:
		opts.append(["Stake %s cash" % Palette.money_str(cash), {"kind": "cash", "amount": cash, "label": Palette.money_str(cash), "id": id}])
	if not st.is_empty():
		var sk := stock_stake(st)
		sk["id"] = id
		opts.append(["Stake stock: the %s (book %s)" % [stock_names(st), Palette.money_str(int(sk.amount))], sk])
	var labels: Array = []
	for o in opts:
		labels.append(str(o[0]))
	labels.append("Not today")
	var ch: int = await VN.ask("Her terms: your stake against the %s. Win, and she sells it to you at what she paid plus her petrol: %s (her price today %s). Lose, and she keeps your stake." % [
		str(LK.SHORT[id]).to_lower(), Palette.money_str(deal_quote(id)), Palette.money_str(price_now(id))], labels, "")
	if ch >= opts.size():
		await VN.say("vivian", "Cold feet. Another week, then. I'll still be here, and so will the %s." % str(LK.SHORT[id]).to_lower(), "smile")
		return
	var stake: Dictionary = opts[ch][1]
	f()["v9_stake"] = stake
	f()["v9_stake_label"] = str(stake.label)
	await VN.say("vivian", "%s on the crate, then. Gus, show us your mystery." % ("Your money" if str(stake.kind) == "cash" else "Your " + stock_names(st)), "smile")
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
	# your figure: one of Gus's four brackets, with your notes beside them
	var rd := wager_read(lot, perf)
	var bl: Array = []
	for i in 4:
		var b: Dictionary = rd.brackets[i]
		bl.append("%s to %s%s" % [Palette.money_str(int(b.lo)), Palette.money_str(int(b.hi)), "   (fits my notes)" if bool(rd.fits[i]) else ""])
	var nfit := (rd.fits as Array).count(true)
	var hint := "My notes: %s to %s." % [Palette.money_str(int(rd.lo)), Palette.money_str(int(rd.hi))]
	if nfit == 0:
		hint += " None of Gus's brackets fit. Something's off about this lot."
	var pick: int = await VN.ask("Write down your figure for Gus's lot. " + hint, bl, "")
	var j := wager_judge(lot, perf, -1, pick)
	f()["v9_last_wager"] = {"you": int(j.you), "her": int(j.her), "truth": int(j.truth), "win": bool(j.win)}
	var card: CanvasLayer = null
	if is_instance_valid(host):
		var PinCard = load("res://scenes/booth/pin_card.gd")
		var b: Dictionary = j.brackets[int(j.pick)]
		var ls := ["Your figure: %s (%s–%s)" % [Palette.money_str(int(j.you)), Palette.money_str(int(b.lo)), Palette.money_str(int(b.hi))], "Vivian's figure: %s" % Palette.money_str(int(j.her)), "Your stake: %s" % str(stake.label)]
		if bool(j.fake):
			ls.append("A later copy!" + (" You caught it." if bool(j.you_caught) else "") + (" So did she." if bool(j.her_caught) else ""))
		card = PinCard.show_card(host, {"header": "The dealer's wager", "ids": [str(lot.id)], "title": ItemDB.display_name(lot),
			"lines": ls, "money": int(j.truth), "money_label": "Gus's paperwork", "foot": "Closest wins: %s" % ("you!" if bool(j.win) else "Vivian"), "foot_bad": not bool(j.win),
			"center": true})
	await VN.play("rw9_vivian", "wager_win" if bool(j.win) else "wager_lose")
	if card:
		card.dismiss()
	# a win you can pay for: pay now or have her hold it (the card's down, the faces clear)
	if bool(j.win) and bool(f().get("v9_deal_afford", false)) and vivian_holds(id):
		VN.hide_char("gus")
		await VN.play("rw9_vivian", "win_pay")

# =============================================================================================
# The notebook
# =============================================================================================
## Vivian's asks for a piece she holds: her price (and why it moved), and the other ways back with what
## each still needs. [] for anyone else's piece.
static func asks_lines(id: String) -> Array:
	if not vivian_holds(id):
		return []
	var out: Array = []
	var p := price_now(id)
	var b := base_price(id)
	var why := ""
	if has_deal(id) and p <= int(LK.entry(id).v_deal):
		why = " (what she paid plus her petrol: I won her wager. Mine when I pay)"
	elif dipped(id):
		why = " (she's just paid out for another piece: down for a week or so)"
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
	if has_deal(id):
		pass
	elif wager_open(id):
		out.append("Wager: open this week. Stake %s (or stock); a win and she sells at %s." % [Palette.money_str(stake_cash(id)), Palette.money_str(deal_quote(id))])
	elif int(f().get("v9_wager_week", 0)) == week():
		out.append("Wager: had this week's. Next week.")
	# proof
	if not f().has("lk_proof_done"):
		if can_prove(id):
			out.append("Proof: her window creamer. I can show her. Quietly.")
		elif bool(f().get("lk_window_hint", false)):
			out.append("Proof: her window creamer is a copy. Put a Larkspur piece under my loupe first.")
	if can_partner(id):
		out.append("Partners: she'd lend it to the case.")
	return out
