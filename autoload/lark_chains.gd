extends RefCounted
## Rework step 8: holder chains. No Larkspur piece is ever unrecoverable.
## Not an autoload: a static helper over the Larkspur registry (autoload/larkspur.gd, GameState.larkspur).
##
## A piece that's "elsewhere" sits with a holder for a while, then moves on along a short authored chain;
## Vivian Thorne is the catch-all at the end of every chain (step 9 gives her a clock and richer ways back).
##   creamer:     Reyes family -> Marisol's cousin Lucía -> Vivian (Abuela was Inés Reyes; w9: Agnes gave it to her)
##   teapot:      Doreen P. -> someone from the city -> Hartwell's (rw20, once the room's open to you) -> Vivian
##   cake stand / sugar bowl sold to Vivian: Vivian (already at the end)
##   vase:        whoever wins Unit 31C (Vivian; the Panama hat -> Hartwell's -> Vivian; a customer -> Vivian)
##   sold from the booth: a regular keeps it a while (ask them when they come by), then sells it to Vivian
##   an unnamed sale ("buyer", a passing shopper): June hears who has it within days and buys it for her
##       back room (or Vivian, if June already holds a piece)
##   a Swapline buyer -> someone from the city -> (Hartwell's ->) Vivian ; a phone collector -> Vivian ; June -> Vivian
## rw20: Hartwell's (autoload/hartwells.gd "HW"): the city buyer and the Panama hat consign to the city's auction
## house; the piece is a lot at its next sale (kind "lot", where "hartwells": bid in the room), never more than
## the chain's price all in; not won, it goes to Vivian the morning after the sale (or that day, in the room).
## Each move is scheduled when the piece arrives with a holder (deterministic per save: the run id and
## the piece's move count seed the hold), and every move raises the recovery price (never lowers it).
##
## Entry fields (on top of larkspur.gd's): price (what getting it back costs now, $), next (the holder
## it's headed to, "" at the end of a chain), next_at (the day it moves; 0 = it stays), heard (the next
## hop has been talked about: the notebook shows the hint), plan_v, sold_for (what you last sold it for:
## its first holder's floor and the ceiling's floor), holder_paid (what the current holder paid for it),
## pitched (unasked buy-back offers this holder has made), warned (the "any day now" news was given for
## this next_at).
##
## Round 2 (critic fixes): price = base x holder x moves, at least 1.2x what the holder paid (so selling
## a piece high and buying it back is never a profit), never above CEIL (or 1.2x what you sold it for, if
## that's higher); the chase is visible (morning_news(): moves and "any day now" at the hub; clock_line()
## in the notebook and on the offer card); Vivian pitches once a week at most, as an opt-in "Vivian's
## table" topic at Pellerin's (vivian_table()); a regular comes by your booth twice at most per hold, then
## June asks them for you; unasked pitches skip a price you can't pay.
##
## Ways back (routes(id)): one or more {kind, where, who, price, label}. kind "buy" is a buy-back offer
## played by offer_scene() where the holder (or their go-between) is: the booth (a customer holder comes
## by during your shift), Albright's (June: her back room for a piece she holds, her finder service for a
## sale nobody named), an estate sale (Marisol, for the Reyes family and cousin Lucía), Swapline (Benny's
## contact, for Swapline buyers and the city buyer), Pellerin's (Gus, for collectors and the Panama hat;
## Vivian, who never misses a sale day). kind "promised": the story will hand it over (Marisol's letter).
## Every recovery goes through recover(), which vouches for the instance (LK.mark_from) so the
## registry's gate accepts it as the genuine piece.

const LK := preload("res://autoload/larkspur.gd")

## 3 (rw9): Vivian's clock folded into the chain (vivian_hunt.gd fold), her own price base (v_base).
const PLAN_V := 3

## rw9: Vivian's clock, her price, the cashless ways back (autoload/vivian_hunt.gd), loaded once.
static var _vh: GDScript = null
static func vivian() -> GDScript:
	if _vh == null:
		_vh = load("res://autoload/vivian_hunt.gd")
	return _vh

## What getting a piece back starts at (with a holder who'll part with it at a fair price, before any moves):
## a little over a genuine piece's book value (a one-of-one with a story is worth more to its holder).
const BASE := {"larkspur_teapot": 480, "larkspur_creamer": 300, "larkspur_sugar_bowl": 360,
	"larkspur_cake_stand": 560, "larkspur_vase": 800}
## Vivian's own prices (before moves): more than she paid (the sugar bowl went to her for $650 in week
## two) and in line with the story (w9: "Nine hundred" for the cake stand). Step 9 gives her a clock.
const VIVIAN := {"larkspur_teapot": 950, "larkspur_creamer": 600, "larkspur_sugar_bowl": 750,
	"larkspur_cake_stand": 900, "larkspur_vase": 1500}

## The most getting a piece back ever costs (Vivian's own price or ~2x BASE, whichever is higher), unless
## you sold it for more yourself (then 1.2x that: see HOLDER_MARGIN). A careless player's week-12 bank
## covers any one piece at its ceiling (tests/rw8_holder_chains_test.gd affordability()); step 9 adds the
## cashless ways back (Agnes's sketchbook trade, the dealer's wager, proving a fake: cashless_routes()).
const CEIL := {"larkspur_teapot": 960, "larkspur_creamer": 600, "larkspur_sugar_bowl": 750,
	"larkspur_cake_stand": 1120, "larkspur_vase": 1600}
## Nobody sells a piece back for less than they paid plus this share (closes the sell-high-buy-back loop).
const HOLDER_MARGIN := 1.2
## A regular who holds a piece comes by your booth this many times per hold to offer it unasked; after
## that June asks them for you (Albright's).
const BOOTH_PITCHES := 2

## Each move adds this share of the base price (and a price never goes down with a move).
const PER_MOVE := 0.25
## Selling a piece you once got back again: each sale after the first adds this share.
const PER_RESALE := 0.15

## Holder kinds: price factor, days held [min, max], where you get it back, the go-between.
const KINDS := {
	"customer": {"k": 1.2, "hold": [10, 16], "where": "booth"},
	"buyer": {"k": 1.3, "hold": [2, 4], "where": "antique", "who": "june"},
	"june": {"k": 1.25, "hold": [12, 16], "where": "antique", "who": "june"},
	"reyes_family": {"k": 1.0, "hold": [8, 12], "where": "estate", "who": "marisol"},
	"reyes_cousin": {"k": 1.1, "hold": [10, 14], "where": "estate", "who": "marisol"},
	"swapline": {"k": 1.3, "hold": [6, 9], "where": "online", "who": "benny"},
	"swapline_seller": {"k": 1.0, "hold": [3, 4], "where": "online", "who": "benny"},
	"city_buyer": {"k": 1.5, "hold": [10, 14], "where": "online", "who": "benny"},
	"collector": {"k": 1.5, "hold": [8, 12], "where": "auction", "who": "gus"},
	"panama_dealer": {"k": 1.8, "hold": [7, 10], "where": "auction", "who": "gus"},
	"vivian": {"k": 1.3, "hold": [0, 0], "where": "auction", "who": "vivian"},
	"other": {"k": 1.4, "hold": [7, 9], "where": "auction", "who": "vivian"},
	# rw20: Hartwell's in the city: held until its sale (plan(): the lot's sale day + 1), then Vivian
	"hartwells": {"k": 1.6, "hold": [7, 14], "where": "hartwells", "who": "pip"},
}

## rw20: Hartwell's rules (autoload/hartwells.gd), loaded once.
static var _hw: GDScript = null
static func hw() -> GDScript:
	if _hw == null:
		_hw = load("res://autoload/hartwells.gd")
	return _hw

## The day the Reyes creamer stops being "kept for when it's needed": Marisol's letter (beats.json
## w10_marisol_letter, day 68, until 70) brings it if you left it with the family.
const LETTER_DAY := 68
const LETTER_UNTIL := 70

const WHERE_LABEL := {"booth": "your booth", "antique": "Albright's", "estate": "an estate sale (Fri & Sat)",
	"online": "Swapline", "auction": "Pellerin's (Wed & Sat)", "hartwells": "Hartwell's (Thursdays)"}

# =============================================================================================
# Holders and chains
# =============================================================================================
static func kind_of(who: String) -> String:
	if who.begins_with("customer:"):
		return "buyer" if who.substr(9).begins_with("walkin_") else "customer"
	if who.begins_with("swapline:"):
		return "swapline"
	if who.begins_with("collector:"):
		return "collector"
	if who == "ines":
		return "reyes_cousin"   # an early round-1 id for Marisol's cousin
	if KINDS.has(who):
		return who
	return "other"

## The creamer you left with the Reyes family: Marisol's letter is on its way (week 10).
static func promised(id: String) -> bool:
	if id != "larkspur_creamer" or LK.holder(id) != "reyes_family" or LK.state(id) != "elsewhere":
		return false
	var f: Dictionary = GameState.flags
	return bool(f.get("creamer_left_with_family", false)) and not bool(f.get("beat_w10_marisol_letter", false)) \
		and GameState.day <= LETTER_UNTIL

## Where a piece goes after `who` ("" = it stays: the end of the chain).
static func next_of(id: String, who: String) -> String:
	match kind_of(who):
		"vivian":
			return ""
		"buyer":
			var jp := LK.june_piece()
			return "june" if jp == "" or jp == id else "vivian"
		"reyes_family":
			return "reyes_cousin"
		"swapline", "swapline_seller":
			return "city_buyer"
		"city_buyer":
			# rw20: the city buyer consigns to Hartwell's, once the room's open to you (never before Vivian's truce;
			# plan() sends it to Vivian instead when its lot would fall after the season's last sale: HW.hop_ok)
			return "hartwells" if hw().unlocked() else "vivian"
		"panama_dealer":
			# rw20: the Panama hat leaves town: the only way back is Hartwell's (the room opens for it)
			return "hartwells"
	return "vivian"

## Days a holder keeps a piece: seeded by the save (run id), the piece, the holder and its move count,
## so a save always replays the same schedule.
static func hold_days(id: String, who: String, moves: int) -> int:
	var h: Array = KINDS[kind_of(who)].hold
	var lo := int(h[0])
	var hi := int(h[1])
	if hi <= lo:
		return lo
	var s := absi(("%s|%s|%s|%d" % [str(GameState.stats.get("run_id", "")), id, who, moves]).hash())
	return lo + s % (hi - lo + 1)

static func price_for(id: String, who: String, moves: int, sold: int) -> int:
	var base := float(BASE.get(id, 400)) * float(KINDS[kind_of(who)].k)
	if kind_of(who) == "vivian":
		base = float(VIVIAN.get(id, 1000))
	var p := base * (1.0 + PER_MOVE * moves + PER_RESALE * maxi(0, sold - 1))
	return _r10(p)

static func _r10(x: float) -> int:
	return int(round(x / 10.0)) * 10

## The most a piece can cost to get back: CEIL, or 1.2x what you last sold it for if that's more (you had
## that money in hand: buying it back is never a profit).
static func ceiling(id: String) -> int:
	return maxi(int(CEIL.get(id, 1600)), _r10(float(LK.entry(id).get("sold_for", 0)) * HOLDER_MARGIN))

## Called by LK.move whenever a piece changes state or holder: an "elsewhere" piece gets its price and
## its next stop; anything else has no chain (yours, or not traced yet: a find, not a recovery).
static func plan(id: String, prev_price := 0, prev_moves := -1) -> void:
	var e := LK.entry(id)
	e["plan_v"] = PLAN_V
	e["v_deal"] = 0   # rw9: a wager's deal is for that stay with Vivian only
	if str(e.get("state", "")) != "elsewhere":
		e["next"] = ""
		e["next_at"] = 0
		e["heard"] = false
		e["holder_paid"] = 0
		e["v_clock"] = false
		e["v_beat"] = false
		e["v_base"] = 0
		if str(e.get("state", "")) == "yours":
			e["sold_for"] = 0
		return
	var who := str(e.holder)
	var moves := int(e.get("moves", 0))
	var p := price_for(id, who, moves, int(e.get("sold", 0)))
	# what the holder paid: you (a sale: sold_for, set by LK.on_removed), the last holder (a move: its
	# price), or nothing known (the story placed it)
	if prev_moves >= 0 and moves > prev_moves:
		e["holder_paid"] = prev_price
	elif prev_moves < 0:
		e["holder_paid"] = int(e.get("sold_for", 0))
	var paid := int(e.get("holder_paid", 0))
	if prev_moves >= 0 and moves > prev_moves:
		# later is pricier: a move never makes a piece cheaper, whoever has it now
		p = maxi(p, _r10(prev_price * 1.1))
	# nobody lets it go for less than they paid, plus a margin
	p = maxi(p, _r10(paid * HOLDER_MARGIN))
	p = mini(p, ceiling(id))
	if prev_moves >= 0:
		p = maxi(p, prev_price)   # ...and never cheaper than before, even at the ceiling
	e["price"] = p
	e["pitched"] = 0
	e["warned"] = 0
	# rw9: what Vivian set when she got it (her weekly climb and quiet-month dips start from here)
	e["v_base"] = p if kind_of(who) == "vivian" else 0
	if kind_of(who) == "vivian":
		# rw9: she paid out for it: short of cash for a week or so (her prices dip)
		vivian().note_purchase(id, int(e.get("since", GameState.day)))
	var nx := next_of(id, who)
	e["next"] = nx
	e["heard"] = false
	if nx == "":
		e["next_at"] = 0
		e["v_clock"] = false
		e["v_beat"] = false
		return
	var at := int(e.get("since", GameState.day)) + hold_days(id, who, moves)
	if nx == "hartwells" and not (kind_of(who) == "panama_dealer" and GameState.day >= 83) and not hw().hop_ok(at):
		# rw20 r2: a hop that would put the piece in a sale after the season's last one goes to Vivian instead
		# (her table's open to you every week); never a piece shut away where the season can't reach it. (The
		# Panama hat's, from the finale on, is for Continue mode: Hartwell's is its only way back, as ever.)
		nx = "vivian"
		e["next"] = nx
	if kind_of(who) == "hartwells":
		# rw20: a lot at the first sale after the catalogue's printed; it goes the morning after
		at = int(hw().lark_sale(int(e.get("since", GameState.day)))) + 1
	var kept := id == "larkspur_creamer" and who == "reyes_family" and bool(GameState.flags.get("creamer_left_with_family", false)) \
			and not bool(GameState.flags.get("beat_w10_marisol_letter", false))
	if not kept:
		# rw9: Vivian's own clock: she reaches the piece first if she's quicker than the holder's next move
		var fv: Array = vivian().fold(id, who, moves, nx, at)
		nx = str(fv[0])
		at = int(fv[1])
		e["next"] = nx
	else:
		# kept "for when it's needed": the family holds it at least until Marisol's letter has had its day
		e["v_clock"] = false
		e["v_beat"] = false
		at = maxi(at, LETTER_UNTIL + 1)
	e["next_at"] = maxi(at, GameState.day + 1)

## Saves from before step 8 (and entries never planned): give every elsewhere piece its price and stop.
static func ensure() -> void:
	for id in LK.PIECES:
		var e := LK.entry(id)
		if str(e.get("state", "")) == "elsewhere" and int(e.get("plan_v", 0)) < PLAN_V:
			# rw9: an older save wakes up with Vivian's clock starting today, not back when the holder got it
			e["v_from"] = GameState.day
			if int(e.get("plan_v", 0)) >= 2:
				# a step-8 save (rw9 re-plan: Vivian's clock): never cheaper than it was
				plan(id, int(e.get("price", 0)), int(e.get("moves", 0)))
			else:
				plan(id)

## Moves pieces whose time is up, hop by hop (several hops if days went by). Runs at every new morning
## (GameState.end_day) and on load. Returns the moves made [{id, from, to, day}].
static func tick() -> Array:
	ensure()
	var out: Array = []
	for id in LK.PIECES:
		var guard := 0
		while guard < 8:
			guard += 1
			var e := LK.entry(id)
			if str(e.get("state", "")) != "elsewhere":
				break
			var at := int(e.get("next_at", 0))
			var nx := str(e.get("next", ""))
			if at <= 0 or nx == "" or GameState.day < at:
				break
			if promised(id):
				break
			var from := str(e.holder)
			# June can only keep one piece in the back room: if she's got another by now, Vivian buys it
			if nx == "june" and LK.june_piece() != "" and LK.june_piece() != id:
				nx = "vivian"
			var prev_price := int(e.get("price", 0))
			var prev_moves := int(e.get("moves", 0))
			var saved_day := GameState.day
			GameState.day = at   # the move happened on its day (since / history read it)
			LK.move(id, "elsewhere", nx, move_note(id, from, nx), "", prev_price, prev_moves)
			GameState.day = saved_day
			out.append({"id": id, "from": from, "to": nx, "day": at})
			if nx == "vivian" and id == "larkspur_cake_stand":
				GameState.flags["vivian_has_stand"] = 1
		# rw9: Vivian's price climbs weekly while she holds it (dips in a quiet month)
		if str(LK.entry(id).get("state", "")) == "elsewhere" and kind_of(LK.holder(id)) == "vivian":
			LK.entry(id)["price"] = vivian().price_now(id)
	return out

# =============================================================================================
# Words: the history note, the next-hop hint, the way back
# =============================================================================================
static func move_note(id: String, from: String, to: String) -> String:
	var fl := LK.cap(LK.holder_label(from))
	if from == "hartwells" and to == "vivian":
		return "Vivian Thorne bought it at Hartwell's."
	match to:
		"hartwells": return "%s consigned it to Hartwell's, the auction house in the city." % fl
		"june": return "June bought it off %s for her back room." % LK.holder_label(from)
		"reyes_cousin": return "The Reyes family gave it to Marisol's cousin Lucía."
		"city_buyer": return "%s sold it on to someone from the city." % fl
		"vivian": return "%s sold it to Vivian Thorne." % fl
	return "%s passed it on to %s." % [fl, LK.holder_label(to)]

## Who'd know where a piece goes next (the person the notebook says to ask).
static func hint_source(id: String) -> String:
	var who := LK.holder(id)
	match kind_of(who):
		"customer": return who.substr(9)
		"buyer", "june": return "june"
		"reyes_family", "reyes_cousin": return "marisol"
		"swapline", "swapline_seller", "city_buyer": return "benny"
		"collector", "panama_dealer": return "gus"
		"hartwells": return "pip"
	return "june"

static func source_name(src: String) -> String:
	if src in ["june", "marisol", "benny", "gus", "vivian", "dot", "pip"]:
		return Palette.cast_name(src)
	return LK.holder_label("customer:" + src)

## The rumour about the next hop ("" at the end of a chain).
static func next_hint(id: String) -> String:
	var e := LK.entry(id)
	var nx := str(e.get("next", ""))
	var who := str(e.get("holder", ""))
	if str(e.get("state", "")) != "elsewhere" or nx == "":
		return ""
	var hl := LK.cap(LK.holder_label(who))
	match kind_of(who):
		"customer":
			return "%s mentioned Vivian has asked about it." % hl
		"buyer":
			return "June's heard who bought it. She means to buy it for her back room." if nx == "june" else "June says Vivian's already asking after it."
		"june":
			return "June says Vivian looks at it every time she's in."
		"reyes_family":
			return "Marisol says her cousin Lucía wants Abuela's creamer for her new place." if not promised(id) else "Marisol says Abuela kept it \"for when it's needed\"."
		"reyes_cousin":
			return "Lucía mentioned Vivian has asked about it. Twice."
		"swapline", "swapline_seller":
			return "Benny says that buyer flips everything to someone in the city."
		"collector":
			return "Gus says %s trades with Vivian." % hl
		"panama_dealer":
			return "Gus says the Panama hat sends his country finds to Hartwell's, the auction house in the city." if nx == "hartwells" else "Gus says the Panama hat sells his country finds to Vivian before he goes home."
		"city_buyer":
			return "Benny heard the city buyer sends his Larkspur to Hartwell's, the auction house." if nx == "hartwells" else "Benny heard the city buyer sells his Larkspur on to Vivian."
		"hartwells":
			return "A lot at Hartwell's on %s. Not won in the room, it goes to Vivian." % hw().day_text(lark_day(id))
	return "Sooner or later, everything Larkspur ends up with Vivian."

## The same rumour, as the person who knows it tells you (June, Marisol, Benny, Gus).
static func told_line(id: String) -> String:
	var e := LK.entry(id)
	var who := str(e.get("holder", ""))
	var short := str(LK.SHORT.get(id, "piece")).to_lower()
	match kind_of(who):
		"buyer":
			return "I know who bought your %s, dear. If she won't sell it to you, she'll sell it to me." % short
		"june":
			return "Vivian looks at that %s every time she's in. I can't hold it for ever, dear." % short
		"reyes_family":
			return "Abuela's creamer is safe, hon. It's waiting for when it's needed." if promised(id) else "My cousin Lucía has her eye on Abuela's creamer. For her new place."
		"reyes_cousin":
			return "Lucía says Vivian's asked about the creamer. Twice. My cousin is not subtle about being flattered."
		"swapline", "swapline_seller":
			return "That %s buyer? Flips everything to some guy in the city. Just saying." % short
		"city_buyer":
			if str(e.get("next", "")) == "hartwells":
				return "Word is the city guy sends his Larkspur to Hartwell's, the big auction house. Watch their catalogue for that %s." % short
			return "Word is the city guy sells his Larkspur on to Vivian. Clock's ticking on that %s." % short
		"collector":
			return "%s trades with Vivian, you know. I wouldn't sit on that %s." % [LK.cap(LK.holder_label(who)), short]
		"panama_dealer":
			if str(e.get("next", "")) == "hartwells":
				return "The Panama hat sends his country finds to Hartwell's in the city. Watch their catalogue, friend."
			return "The Panama hat sells his country finds to Vivian before he drives home. Thought you'd want to know."
		"hartwells":
			if not bool(hw().data().get("toured", false)):
				# (Pip hasn't heard about Rosalind yet: her card is still addressed to her)
				return "Dear Rosalind, a piece of your Larkspur is lot %d, %s. You asked me to write. Do come up. P." % [lark_lot_n(id), hw().day_text(lark_day(id))]
			return "Lot %d, %s. I promised Rosalind I'd tell her if a piece of that set ever came through my room. I'm telling you." % [lark_lot_n(id), hw().day_text(lark_day(id))]
	return next_hint(id)

## rw20: the sale a piece at Hartwell's is lotted for, and its lot number there.
static func lark_day(id: String) -> int:
	return int(hw().lark_sale(int(LK.entry(id).get("since", GameState.day))))

static func lark_lot_n(id: String) -> int:
	for l in hw().catalogue(lark_day(id)):
		if str(l.get("kind", "")) == "lark" and str(l.get("id", "")) == id:
			return int(l.n)
	return 0

## Ways back, best first. Each: {kind: "buy" | "back_room" | "promised", where, who, price, holder, label}.
## Never empty for an "elsewhere" piece (the guarantee test walks every day of the season and after).
static func routes(id: String) -> Array:
	var e := LK.entry(id)
	if str(e.get("state", "")) != "elsewhere":
		return []
	ensure()
	var who := str(e.holder)
	var kd := kind_of(who)
	var price := int(e.get("price", 0))
	if price <= 0:
		price = price_for(id, who, int(e.get("moves", 0)), int(e.get("sold", 0)))
	if kd == "vivian":
		# rw9: her price today (climbs weekly, dips in a quiet month)
		price = vivian().price_now(id)
		e["price"] = price
	var k: Dictionary = KINDS[kd]
	var r := {"kind": "buy", "where": str(k.where), "who": str(k.get("who", "")), "price": price, "holder": who}
	match kd:
		"customer":
			var nm := LK.holder_label(who)
			if int(e.get("pitched", 0)) >= BOOTH_PITCHES:
				# they've come by twice already: now June puts the word to them for you (once a day, asked)
				r["where"] = "antique"
				r["who"] = "june"
				r["label"] = "%s has offered it twice. June can still ask for you at Albright's." % nm
			else:
				r["who"] = who.substr(9)
				r["label"] = "Ask %s next time they're in the booth." % nm
		"buyer":
			r["label"] = "June can find out who has it. Ask her at Albright's."
		"june":
			if backroom_open():
				r["kind"] = "back_room"
				r["label"] = "On the table in June's back room."
			else:
				# the back room isn't open to you yet: she keeps it behind the counter and offers it there
				r["label"] = "June keeps it behind the counter. Ask her about the Larkspur set at Albright's."
		"reyes_family":
			if promised(id):
				return [{"kind": "promised", "where": "letter", "who": "marisol", "price": 0, "holder": who,
					"label": "Marisol's keeping it for you, \"for when it's needed\". Week ten, she says."}]
			r["label"] = "Ask Marisol at an estate sale (Fri & Sat)."
		"reyes_cousin":
			r["label"] = "Marisol can ask her cousin Lucía. Estate sales, Fri & Sat."
		"swapline", "swapline_seller", "city_buyer":
			r["label"] = "Benny knows the buyer. Ask him on Swapline."
		"collector", "panama_dealer":
			r["label"] = "Gus can pass on an offer. Pellerin's, Wed & Sat."
		"hartwells":
			# rw20: a lot at the next sale: bid for it in the room (premium included, never over this price)
			r["kind"] = "lot"
			r["sale"] = lark_day(id)
			r["label"] = "Lot %d at Hartwell's, %s (day %d). Bid in the room." % [lark_lot_n(id), Palette.weekday(lark_day(id)), lark_day(id)]
		_:
			r["who"] = "vivian"
			r["label"] = "Vivian's table at Pellerin's (Wed & Sat), once a week. Her price, no haggling."
	var out: Array = [r]
	out.append_array(cashless_routes(id))
	return out

static func route(id: String) -> Dictionary:
	var rs := routes(id)
	return rs[0] if not rs.is_empty() else {}

## Step 9 hook: the cashless ways back (Agnes Thorne's sketchbook traded to Vivian, the dealer's wager,
## proving a fake / provenance leverage, partnership). Each a route {kind: "trade" | "wager" | "proof",
## where, who, price: 0, holder, label}; routes() lists them after the buy-back. None yet.
static func cashless_routes(id: String) -> Array:
	return vivian().cashless(id)

## June's back room is open to you (antique_store.gd: spend or friendship).
static func backroom_open() -> bool:
	var st = GameState.flags.get("p6_antique", {})
	return st is Dictionary and bool(st.get("backroom", false))

## The rough clock on a piece's next move: "any day now" (3 days or fewer), "another week or so" (9 or
## fewer), "a couple of weeks yet"; "" when it stays put (the end of a chain, or Marisol's promise).
static func clock_word(id: String) -> String:
	var e := LK.entry(id)
	if str(e.get("state", "")) != "elsewhere" or str(e.get("next", "")) == "" or int(e.get("next_at", 0)) <= 0 or promised(id):
		return ""
	var left := int(e.next_at) - GameState.day
	if left <= 3:
		return "any day now"
	if left <= 9:
		return "another week or so"
	return "a couple of weeks yet"

## The clock as a sentence about the holder (notebook, offer card).
static func clock_line(id: String) -> String:
	var w := clock_word(id)
	if w == "":
		return ""
	# rw9: Vivian's racing you to it: her countdown
	var vl: String = vivian().clock_line(id)
	if vl != "":
		return vl
	var who := LK.holder(id)
	if kind_of(who) == "hartwells":
		return "Under the hammer at Hartwell's on %s." % hw().day_text(lark_day(id))
	var hl := "June" if who == "june" else LK.cap(LK.holder_label(who))
	match w:
		"any day now":
			return "%s could let it go any day now." % hl
		"another week or so":
			return "%s is holding it another week or so." % hl
	return "%s means to keep it a couple of weeks yet." % hl

## The notebook's lines for an elsewhere piece: [next-hop line + the clock, way-back line] ("" when none).
static func notebook_lines(id: String) -> Array:
	if LK.state(id) != "elsewhere":
		# rw9: an authored race (the cake stand on the hill, Unit 31C): Vivian's countdown, in pencil
		var sc: Dictionary = vivian().story_clock(id)
		return [str(sc.get("line", "")), "", []]
	var e := LK.entry(id)
	var nx := ""
	if str(e.get("next", "")) != "":
		nx = "Next: " + next_hint(id) if bool(e.get("heard", false)) else "Where next? %s would know." % source_name(hint_source(id))
		var cl := clock_line(id)
		if cl != "":
			nx += " " + cl
	var r := route(id)
	var back := ""
	if not r.is_empty():
		back = "Way back: " + str(r.label)
		if int(r.price) > 0:
			var mv := int(e.get("moves", 0))
			back += "  %s%s" % [Palette.money_str(int(r.price)), "" if mv <= 0 else (" (moved on once)" if mv == 1 else " (moved on %d times)" % mv)]
	# rw9: Vivian's asks (her price and the cashless ways back) for a piece she holds
	var asks: Array = vivian().asks_lines(id)
	if not asks.is_empty():
		back = "Way back: Vivian's table at Pellerin's (Wed & Sat), once a week."
	return [nx, back, asks]

## Someone told you where a piece is headed: the notebook writes the hint down.
static func hear(id: String) -> void:
	var e := LK.entry(id)
	if str(e.get("state", "")) == "elsewhere" and str(e.get("next", "")) != "":
		e["heard"] = true

## Everyone at a place who knows something about a piece's next hop tells you (June, Marisol, Benny, Gus).
static func hear_at(src: String) -> Array:
	var out: Array = []
	for id in LK.PIECES:
		if LK.state(id) == "elsewhere" and hint_source(id) == src and str(LK.entry(id).get("next", "")) != "":
			if not bool(LK.entry(id).get("heard", false)):
				hear(id)
				out.append(id)
	return out

# =============================================================================================
# Morning news: the chase, out loud
# =============================================================================================
## Who brings word of a move away from a holder of this kind.
static func news_source(kd: String) -> String:
	match kd:
		"customer": return "dot"
		"reyes_family", "reyes_cousin": return "marisol"
		"swapline", "swapline_seller", "city_buyer": return "benny"
		"collector", "panama_dealer": return "gus"
		"hartwells": return "pip"
	return "june"

## The hub's morning word for the night's moves (from tick()) and for a piece that's about to move (once
## per scheduled move). GameState.end_day queues them as a "lark_news" event; the hub shows them.
static func morning_news(moves: Array) -> Array:
	var out: Array = []
	for m in moves:
		out.append(news_line(str(m.id), str(m.from), str(m.to)))
	for id in LK.PIECES:
		var e := LK.entry(id)
		if clock_word(id) != "any day now" or int(e.get("warned", 0)) == int(e.next_at):
			continue
		e["warned"] = int(e.next_at)
		out.append(warn_line(id))
	# rw9: Vivian seen asking (her clock), the authored races, her quiet month, the sketchbook hunt
	out.append_array(vivian().morning_news())
	return out

static func _piece(id: String) -> String:
	return "Larkspur " + str(LK.SHORT.get(id, "piece")).to_lower()

static func news_line(id: String, from: String, to: String) -> String:
	var src := Palette.cast_name(news_source(kind_of(from)))
	var fl := LK.cap(LK.holder_label(from))
	var pc := _piece(id)
	if from == "june":
		return "Word from June: she had to let the %s go to %s." % [pc, "Vivian Thorne" if to == "vivian" else LK.holder_label(to)]
	if from == "hartwells":
		return "Word from Pip Hartwell: the %s sold at Hartwell's. Vivian Thorne has it now." % pc
	match to:
		"june":
			return "Word from June: she's bought the %s off %s. It's in her back room now." % [pc, LK.holder_label(from)]
		"reyes_cousin":
			return "Word from Marisol: the family gave Abuela's creamer to her cousin Lucía."
		"city_buyer":
			return "Word from %s: %s sold the %s on to someone from the city." % [src, fl, pc]
		"hartwells":
			return "Word from %s: %s consigned the %s to Hartwell's in the city. It's lot %d on %s (day %d)." % [src, fl, pc, lark_lot_n(id), Palette.weekday(lark_day(id)), lark_day(id)]
		"vivian":
			return "Word from %s: %s sold the %s to Vivian Thorne." % [src, fl, pc]
	return "Word from %s: %s passed the %s on to %s." % [src, fl, pc, LK.holder_label(to)]

static func warn_line(id: String) -> String:
	var e := LK.entry(id)
	var who := str(e.holder)
	var kd := kind_of(who)
	var src := Palette.cast_name(news_source(kd))
	var pc := _piece(id)
	var nx := str(e.get("next", ""))
	var after := " Vivian's been asking." if nx == "vivian" else (" Someone from the city's been asking." if nx == "city_buyer" else "")
	match kd:
		"buyer":
			return "Word from June: she's found who bought your %s. She means to buy it any day now." % pc
		"june":
			return "Word from June: she can't hold the %s much longer. Any day now.%s" % [pc, after]
		"hartwells":
			return "Word from Pip Hartwell: the %s is lot %d on %s. In the room or not, it sells that day." % [pc, lark_lot_n(id), hw().day_text(lark_day(id))]
	return "Word from %s: %s could let the %s go any day now.%s" % [src, LK.cap(LK.holder_label(who)), pc, after]

# =============================================================================================
# Getting it back
# =============================================================================================
## Pieces with a buy-back offer at `where` today. A customer holder only offers at the booth when it's
## them (cid); an offer you turned down today isn't made again until tomorrow. Vivian's pieces aren't
## pitched one by one: they're on her table (vivian_table). unasked: an offer nobody asked for (a venue's
## arrival, a booth visit) skips a price you can't pay; June's Larkspur talk (asked) doesn't.
static func offers_at(where: String, cid := "", unasked := true) -> Array:
	var out: Array = []
	for id in LK.PIECES:
		var r := route(id)
		if r.is_empty() or str(r.kind) != "buy" or str(r.where) != where:
			continue
		if where == "booth" and str(r.who) != cid:
			continue
		if str(r.who) == "vivian":
			continue
		if int(LK.entry(id).get("declined", -1)) == GameState.day:
			continue
		if unasked and GameState.money < int(r.price):
			continue
		out.append(id)
	return out

## Customer holders who'd come by the booth today to offer a piece back (named regulars only, twice at
## most per hold, and only when you could pay).
static func booth_callers() -> Array:
	var out: Array = []
	for id in LK.PIECES:
		for_booth(id, out)
	return out

static func for_booth(id: String, out: Array) -> void:
	var r := route(id)
	if r.is_empty() or str(r.where) != "booth" or str(r.kind) != "buy":
		return
	if int(LK.entry(id).get("declined", -1)) == GameState.day or GameState.money < int(r.price):
		return
	if not out.has(str(r.who)):
		out.append(str(r.who))

## Buys a piece back from whoever holds it. Pays the price, adds a genuine instance vouched for by the
## holder (LK.mark_from), so the registry's gate takes it in: `inst` when the venue has the instance on
## show (June's back-room table), else a fresh one (story_give's `from`). Returns the instance ({} if the
## money's short or the piece isn't elsewhere). lk_back_<piece> keeps the day of the FIRST recovery only
## (step 10's Mall Standing reads it: selling and buying back again earns nothing new).
static func recover(id: String, price := -1, source := "", inst: Dictionary = {}) -> Dictionary:
	var e := LK.entry(id)
	if str(e.get("state", "")) != "elsewhere":
		return {}
	var who := str(e.holder)
	var p := int(e.get("price", 0)) if price < 0 else price
	if GameState.money < p:
		return {}
	var nm := str(ItemDB.get_def(id).get("name", id))
	if p > 0:
		GameState.add_money(-p, "Bought back: " + nm)
	var where := str(route(id).get("where", KINDS[kind_of(who)].where))
	var src: String = source if source != "" else str({"booth": "booth", "antique": "antique", "estate": "estate", "online": "online", "auction": "auction"}.get(where, "estate"))
	if inst.is_empty():
		inst = GameState.story_give(id, src, p, who)
		if not inst.is_empty():
			inst["provenance"] = "Bought back from %s. The real one: it never left the registry." % LK.holder_label(who)
	else:
		inst["paid"] = p
		inst["source"] = src
		inst["ask_price"] = 0
		inst["authentic"] = true
		inst["story"] = true
		LK.mark_from(inst, who)
		GameState.add_item(inst)
		ItemDB.record_price(id, p, src)
	if inst.is_empty() or LK.state(id) != "yours":
		return {}
	var fk := "lk_back_" + id.trim_prefix("larkspur_")
	if not GameState.flags.has(fk):
		GameState.flags[fk] = GameState.day
	GameState.stats["lk_buybacks"] = int(GameState.stats.get("lk_buybacks", 0)) + 1
	if id == "larkspur_cake_stand" and who == "vivian":
		GameState.flags["stand_from_vivian"] = 1
	GameState.refresh_story_flags()
	return inst

static func decline(id: String) -> void:
	LK.entry(id)["declined"] = GameState.day

## Who had a piece before its current holder (the history's last other holder; "" if none).
static func prev_holder(id: String) -> String:
	var h: Array = LK.entry(id).get("history", [])
	var cur := LK.holder(id)
	for i in range(h.size() - 1, -1, -1):
		var w := str(h[i].get("holder", ""))
		if w != cur and w != "":
			return w
	return ""

## June's ticket for a piece she holds: why it's over her estimate (the chain price).
static func ticket_note(id: String) -> String:
	var pv := prev_holder(id)
	var came := "It came to me from %s" % LK.holder_label(pv) if pv != "" and pv != "player" else "It came to me the long way round"
	return "Over my estimate, I know. %s, and every pair of hands a Larkspur passes through adds to it. I'd ask Vivian the same. — J.A." % came

## The buy-back conversation: whoever has it (or their go-between) offers it back at the registry price.
## host: a Node for the item card (optional). Returns true if you bought it.
static func offer_scene(id: String, host: Node = null) -> bool:
	var r := route(id)
	if r.is_empty() or str(r.kind) != "buy":
		return false
	var who := str(r.who)
	var e := LK.entry(id)
	var price := int(r.price)
	var short := str(LK.SHORT[id]).to_lower()
	var hl := LK.holder_label(str(e.holder))
	var kd := kind_of(str(e.holder))
	if kd == "customer" and str(r.where) == "booth":
		e["pitched"] = int(e.get("pitched", 0)) + 1
	VN.begin()
	VN.show_char(who, "thinking", "center")
	var lines: Array = []
	var pm := Palette.money_str(price)
	match kd:
		"customer":
			if who == "june":
				lines = ["I had a word with %s about your Larkspur %s, dear. They'll let it go, through me." % [hl, short],
					"%s. That's their price, not mine, and they'd like it to go back to you." % pm]
			else:
				lines = ["You know that Larkspur %s you sold me? I've loved having it. But I keep thinking it belongs with the rest of the set." % short,
					"I'd let it go back to you. %s, and it's yours." % pm]
		"buyer":
			lines = ["That Larkspur %s that went out of your booth? I found out who bought it. A nice woman from the river road." % short,
				"She'll sell it, through me. %s, and I'll have it wrapped by closing." % pm]
		"june":
			var pv := prev_holder(id)
			lines = ["I've something behind the counter for you, dear. The Larkspur %s. The real one.%s" % [short, (" I had it off %s." % LK.holder_label(pv)) if pv != "" and pv != "player" else ""],
				"%s. I'm not haggling with myself about it, and I'd ask Vivian the same." % pm]
		"reyes_family":
			lines = ["Abuela's creamer's still here, hon. The boys still need the roof.", "%s. The family would rather it went to you than anyone." % pm]
		"reyes_cousin":
			lines = ["My cousin Lucía has Abuela's creamer now. She's got it on a shelf with her cactus.", "I asked. For you she'd take %s. She says the cactus will cope." % pm]
		"swapline", "swapline_seller", "city_buyer":
			lines = ["Yo. That Larkspur %s? I tracked the buyer down. %s." % [short, LK.cap(hl)],
				"They'll flip it back to you for %s. Cash, porch pickup, no funny business. I checked." % pm]
		"collector":
			lines = ["%s asked me to pass something on. About a Larkspur %s." % [LK.cap(hl), short], "%s and it comes back to you. Collectors. They always want a little more than they paid." % pm]
		"panama_dealer":
			lines = ["The fella in the Panama hat left me his card. He's not sentimental about that %s." % short, "%s, he says, before he takes it to the city for good." % pm]
		"vivian":
			lines = ["The %s? Yes, darling, I have it. Of course I have it." % short, "%s. That's my price. I don't haggle with my grandmother's work." % pm]
		_:
			lines = ["%s asked me to find the %s a good home, darling. I said I knew just the person." % [LK.cap(hl), short], "%s. Their price, and I'm not haggling over Agnes's work." % pm]
	var vv := who == "vivian"
	for l in lines:
		await VN.say(who, l, "smile" if not vv else "thinking")
	hear(id)
	var card: CanvasLayer = null
	if host != null and is_instance_valid(host):
		var PinCard = load("res://scenes/booth/pin_card.gd")
		var mv := int(e.get("moves", 0))
		var cw := clock_word(id)
		var foot := "She won't sell it to anyone else."
		if cw == "any day now":
			foot = "It moves on any day now, and later is pricier."
		elif cw == "another week or so":
			foot = "Another week or so, then it moves on, pricier."
		elif cw != "":
			foot = "A couple of weeks yet, then it moves on, pricier."
		card = PinCard.show_card(host, {"cid": who if not who in ["june", "marisol", "benny", "gus", "vivian"] else "", "header": "The real one, back", "ids": [id],
			"title": str(LK.SHORT[id]), "lines": ["Held by %s" % hl, ("Changed hands %d time%s" % [mv, "" if mv == 1 else "s"]) if mv > 0 else "Hasn't moved on yet"],
			"money": price, "money_label": "Their price", "foot": foot, "foot_bad": cw == "any day now"})
	var opts := ["Buy it back — %s" % pm, "Not today"]
	var ch: int = await VN.ask("Larkspur %s, the genuine one. One of each in the world." % short, opts, "")
	if card:
		card.dismiss()
	var got := false
	if ch == 0:
		if GameState.money < price:
			await VN.say(who, "No rush. Come back when you've got it together." if not vv else "Come back when you can afford it, darling.", "neutral")
			decline(id)
		else:
			GameState.advance_time(15)
			got = not recover(id, price).is_empty()
			if got:
				VN.show_char(who, "laugh", "center")
				await VN.say(who, "There. Back where it belongs." if not vv else "Look after it. She painted every one of those violets.", "smile")
				Toast.show_toast("Larkspur %s: back in your stock" % short, "story", "star", 3.0)
	else:
		decline(id)
		await VN.say(who, "It'll keep. For a while, anyway." if str(e.get("next", "")) != "" else "You know where to find me.", "neutral")
	await VN.finish()
	return got

# =============================================================================================
# Vivian's table (Pellerin's): her pieces, once a week, opt-in
# =============================================================================================
static func week() -> int:
	return (GameState.day - 1) / 7 + 1

## Pieces Vivian sells (hers, or held for someone else at the end of a chain), optionally only the ones
## you could pay for right now.
static func vivian_pieces(affordable := false) -> Array:
	var out: Array = []
	for id in LK.PIECES:
		var r := route(id)
		if r.is_empty() or str(r.kind) != "buy" or str(r.who) != "vivian":
			continue
		if affordable and GameState.money < int(r.price):
			continue
		out.append(id)
	return out

## Vivian sets out her table at most once a week, and only with something you could buy.
static func vivian_table_due() -> bool:
	return vivian().table_due()

## One opt-in topic for everything Vivian holds: "Vivian's table" or "Not today" (either way, that's the
## week's table). Step 9 adds her clock and the cashless ways back (cashless_routes) here.
static func vivian_table(host: Node = null) -> void:
	# rw9: her table now carries the cashless ways back too (vivian_hunt.gd table)
	await vivian().table(host)

## Plays every buy-back offer waiting at a venue (once a day each), and passes on the next-hop rumours its
## person knows; at Pellerin's, Vivian's table when it's due. Await it from the venue's arrival.
static func venue_offers(where: String, host: Node = null) -> void:
	var src := str({"antique": "june", "estate": "marisol", "online": "benny", "auction": "gus"}.get(where, ""))
	var heard := hear_at(src) if src != "" else []
	var offers := offers_at(where)
	var table := where == "auction" and vivian_table_due()
	if heard.is_empty() and offers.is_empty() and not table:
		return
	VN.begin()
	for id in heard:
		VN.show_char(src, "thinking", "center")
		await VN.say(src, told_line(str(id)), "thinking")
	for id in offers:
		await offer_scene(str(id), host)
	if table:
		await vivian_table(host)
	await VN.finish()
