extends RefCounted
## Rework step 8: holder chains. No Larkspur piece is ever unrecoverable.
## Not an autoload: a static helper over the Larkspur registry (autoload/larkspur.gd, GameState.larkspur).
##
## A piece that's "elsewhere" sits with a holder for a while, then moves on along a short authored chain;
## Vivian Thorne is the catch-all at the end of every chain (step 9 gives her a clock and richer ways back).
##   creamer:     Reyes family -> Marisol's cousin Ines -> Vivian
##   teapot:      Doreen P. -> someone from the city -> Vivian   (step 20: Hartwell's consignment first)
##   cake stand / sugar bowl sold to Vivian: Vivian (already at the end)
##   vase:        whoever wins Unit 31C (Vivian; the Panama hat -> Vivian; a customer -> Vivian)
##   sold from the booth: a regular keeps it a while (ask them when they come by), then sells it to Vivian
##   an unnamed sale ("buyer", a passing shopper): June hears who has it within days and buys it for her
##       back room (or Vivian, if June already holds a piece)
##   a Swapline buyer -> someone from the city -> Vivian ; a phone collector -> Vivian ; June -> Vivian
## Each move is scheduled when the piece arrives with a holder (deterministic per save: the run id and
## the piece's move count seed the hold), and every move raises the recovery price (never lowers it).
##
## Entry fields (on top of larkspur.gd's): price (what getting it back costs now, $), next (the holder
## it's headed to, "" at the end of a chain), next_at (the day it moves; 0 = it stays), heard (the next
## hop has been talked about: the notebook shows the hint), plan_v.
##
## Ways back (routes(id)): one or more {kind, where, who, price, label}. kind "buy" is a buy-back offer
## played by offer_scene() where the holder (or their go-between) is: the booth (a customer holder comes
## by during your shift), Albright's (June: her back room for a piece she holds, her finder service for a
## sale nobody named), an estate sale (Marisol, for the Reyes family and cousin Ines), Swapline (Benny's
## contact, for Swapline buyers and the city buyer), Pellerin's (Gus, for collectors and the Panama hat;
## Vivian, who never misses a sale day). kind "promised": the story will hand it over (Marisol's letter).
## Every recovery goes through recover(), which vouches for the instance (LK.mark_from) so the
## registry's gate accepts it as the genuine piece.

const LK := preload("res://autoload/larkspur.gd")

const PLAN_V := 1

## What getting a piece back starts at (with a holder who'll part with it at a fair price, before any moves):
## a little over a genuine piece's book value (a one-of-one with a story is worth more to its holder).
const BASE := {"larkspur_teapot": 480, "larkspur_creamer": 300, "larkspur_sugar_bowl": 360,
	"larkspur_cake_stand": 560, "larkspur_vase": 800}
## Vivian's own prices (before moves): more than she paid (the sugar bowl went to her for $650 in week
## two) and in line with the story (w9: "Nine hundred" for the cake stand). Step 9 gives her a clock.
const VIVIAN := {"larkspur_teapot": 950, "larkspur_creamer": 600, "larkspur_sugar_bowl": 750,
	"larkspur_cake_stand": 900, "larkspur_vase": 1500}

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
	"ines": {"k": 1.1, "hold": [10, 14], "where": "estate", "who": "marisol"},
	"swapline": {"k": 1.3, "hold": [6, 9], "where": "online", "who": "benny"},
	"swapline_seller": {"k": 1.0, "hold": [3, 4], "where": "online", "who": "benny"},
	"city_buyer": {"k": 1.5, "hold": [10, 14], "where": "online", "who": "benny"},
	"collector": {"k": 1.5, "hold": [8, 12], "where": "auction", "who": "gus"},
	"panama_dealer": {"k": 1.8, "hold": [7, 10], "where": "auction", "who": "gus"},
	"vivian": {"k": 1.3, "hold": [0, 0], "where": "auction", "who": "vivian"},
	"other": {"k": 1.4, "hold": [7, 9], "where": "auction", "who": "vivian"},
}

## The day the Reyes creamer stops being "kept for when it's needed": Marisol's letter (beats.json
## w10_marisol_letter, day 68, until 70) brings it if you left it with the family.
const LETTER_DAY := 68
const LETTER_UNTIL := 70

const WHERE_LABEL := {"booth": "your booth", "antique": "Albright's", "estate": "an estate sale (Fri & Sat)",
	"online": "Swapline", "auction": "Pellerin's (Wed & Sat)"}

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
			return "ines"
		"swapline", "swapline_seller":
			return "city_buyer"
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
	return int(round(p / 10.0)) * 10

## Called by LK.move whenever a piece changes state or holder: an "elsewhere" piece gets its price and
## its next stop; anything else has no chain (yours, or not traced yet: a find, not a recovery).
static func plan(id: String, prev_price := 0, prev_moves := -1) -> void:
	var e := LK.entry(id)
	e["plan_v"] = PLAN_V
	if str(e.get("state", "")) != "elsewhere":
		e["next"] = ""
		e["next_at"] = 0
		e["heard"] = false
		return
	var who := str(e.holder)
	var moves := int(e.get("moves", 0))
	var p := price_for(id, who, moves, int(e.get("sold", 0)))
	if prev_moves >= 0 and moves > prev_moves:
		# later is pricier: a move never makes a piece cheaper, whoever has it now
		p = maxi(p, int(round(prev_price * 1.1 / 10.0)) * 10)
	e["price"] = p
	var nx := next_of(id, who)
	e["next"] = nx
	e["heard"] = false
	if nx == "":
		e["next_at"] = 0
		return
	var at := int(e.get("since", GameState.day)) + hold_days(id, who, moves)
	if id == "larkspur_creamer" and who == "reyes_family" and bool(GameState.flags.get("creamer_left_with_family", false)) \
			and not bool(GameState.flags.get("beat_w10_marisol_letter", false)):
		# kept "for when it's needed": the family holds it at least until Marisol's letter has had its day
		at = maxi(at, LETTER_UNTIL + 1)
	e["next_at"] = maxi(at, GameState.day + 1)

## Saves from before step 8 (and entries never planned): give every elsewhere piece its price and stop.
static func ensure() -> void:
	for id in LK.PIECES:
		var e := LK.entry(id)
		if str(e.get("state", "")) == "elsewhere" and int(e.get("plan_v", 0)) < PLAN_V:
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
	return out

# =============================================================================================
# Words: the history note, the next-hop hint, the way back
# =============================================================================================
static func move_note(id: String, from: String, to: String) -> String:
	var fl := LK.cap(LK.holder_label(from))
	match to:
		"june": return "June bought it off %s for her back room." % LK.holder_label(from)
		"ines": return "The Reyes family gave it to Marisol's cousin Inés."
		"city_buyer": return "%s sold it on to someone from the city." % fl
		"vivian": return "%s sold it to Vivian Thorne." % fl
	return "%s passed it on to %s." % [fl, LK.holder_label(to)]

## Who'd know where a piece goes next (the person the notebook says to ask).
static func hint_source(id: String) -> String:
	var who := LK.holder(id)
	match kind_of(who):
		"customer": return who.substr(9)
		"buyer", "june": return "june"
		"reyes_family", "ines": return "marisol"
		"swapline", "swapline_seller", "city_buyer": return "benny"
		"collector", "panama_dealer": return "gus"
	return "june"

static func source_name(src: String) -> String:
	if src in ["june", "marisol", "benny", "gus", "vivian", "dot"]:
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
			return "Marisol says her cousin Inés wants Abuela's creamer for her new place." if not promised(id) else "Marisol says Abuela kept it \"for when it's needed\"."
		"ines":
			return "Inés mentioned Vivian has asked about it. Twice."
		"swapline", "swapline_seller":
			return "Benny says that buyer flips everything to someone in the city."
		"city_buyer":
			return "Benny heard the city buyer sells his Larkspur on to Vivian."
		"collector":
			return "Gus says %s trades with Vivian." % hl
		"panama_dealer":
			return "Gus says the Panama hat sells his country finds to Vivian before he goes home."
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
			return "Abuela's creamer is safe, hon. It's waiting for when it's needed." if promised(id) else "My cousin Inés has her eye on Abuela's creamer. For her new place."
		"ines":
			return "Inés says Vivian's asked about the creamer. Twice. My cousin is not subtle about being flattered."
		"swapline", "swapline_seller":
			return "That %s buyer? Flips everything to some guy in the city. Just saying." % short
		"city_buyer":
			return "Word is the city guy sells his Larkspur on to Vivian. Clock's ticking on that %s." % short
		"collector":
			return "%s trades with Vivian, you know. I wouldn't sit on that %s." % [LK.cap(LK.holder_label(who)), short]
		"panama_dealer":
			return "The Panama hat sells his country finds to Vivian before he drives home. Thought you'd want to know."
	return next_hint(id)

## Ways back, best first. Each: {kind: "buy" | "back_room" | "promised", where, who, price, label}.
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
	var k: Dictionary = KINDS[kd]
	var r := {"kind": "buy", "where": str(k.where), "who": str(k.get("who", "")), "price": price, "holder": who}
	match kd:
		"customer":
			var nm := LK.holder_label(who)
			r["who"] = who.substr(9)
			r["label"] = "Ask %s next time they're in the booth." % nm
		"buyer":
			r["label"] = "June can find out who has it. Ask her at Albright's."
		"june":
			r["kind"] = "back_room"
			r["label"] = "On the table in June's back room (friends of the shop)."
		"reyes_family":
			if promised(id):
				return [{"kind": "promised", "where": "letter", "who": "marisol", "price": 0, "holder": who,
					"label": "Marisol's keeping it for you, \"for when it's needed\". Week ten, she says."}]
			r["label"] = "Ask Marisol at an estate sale (Fri & Sat)."
		"ines":
			r["label"] = "Marisol can ask her cousin. Estate sales, Fri & Sat."
		"swapline", "swapline_seller", "city_buyer":
			r["label"] = "Benny knows the buyer. Ask him on Swapline."
		"collector", "panama_dealer":
			r["label"] = "Gus can pass on an offer. Pellerin's, Wed & Sat."
		_:
			r["who"] = "vivian"
			r["label"] = "Vivian sells, at her price. She never misses a sale at Pellerin's (Wed & Sat)."
	return [r]

static func route(id: String) -> Dictionary:
	var rs := routes(id)
	return rs[0] if not rs.is_empty() else {}

## The notebook's lines for an elsewhere piece: [next-hop line, way-back line] ("" when none).
static func notebook_lines(id: String) -> Array:
	if LK.state(id) != "elsewhere":
		return ["", ""]
	var e := LK.entry(id)
	var nx := ""
	if str(e.get("next", "")) != "":
		nx = "Next: " + next_hint(id) if bool(e.get("heard", false)) else "Where next? %s would know." % source_name(hint_source(id))
	var r := route(id)
	var back := ""
	if not r.is_empty():
		back = "Way back: " + str(r.label)
		if int(r.price) > 0:
			var mv := int(e.get("moves", 0))
			back += "  %s%s" % [Palette.money_str(int(r.price)), "" if mv <= 0 else (" (moved on once)" if mv == 1 else " (moved on %d times)" % mv)]
	return [nx, back]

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
# Getting it back
# =============================================================================================
## Pieces with a buy-back offer at `where` today. A customer holder only offers at the booth when it's
## them (cid); an offer you turned down today isn't made again until tomorrow.
static func offers_at(where: String, cid := "") -> Array:
	var out: Array = []
	for id in LK.PIECES:
		var r := route(id)
		if r.is_empty() or str(r.kind) != "buy" or str(r.where) != where:
			continue
		if where == "booth" and str(r.who) != cid:
			continue
		if int(LK.entry(id).get("declined", -1)) == GameState.day:
			continue
		out.append(id)
	return out

## Customer holders who'd come by the booth today to offer a piece back (named regulars only).
static func booth_callers() -> Array:
	var out: Array = []
	for id in LK.PIECES:
		var r := route(id)
		if not r.is_empty() and str(r.where) == "booth" and str(r.kind) == "buy" and int(LK.entry(id).get("declined", -1)) != GameState.day:
			if not out.has(str(r.who)):
				out.append(str(r.who))
	return out

## Buys a piece back from whoever holds it. Pays the price, adds a fresh genuine instance vouched for by
## the holder (LK.mark_from via story_give's `from`), so the registry's gate takes it in. Returns the
## instance ({} if the money's short or the piece isn't elsewhere).
static func recover(id: String, price := -1, source := "") -> Dictionary:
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
	var src: String = source if source != "" else str({"booth": "estate", "antique": "antique", "estate": "estate", "online": "online", "auction": "auction"}.get(str(KINDS[kind_of(who)].where), "estate"))
	var inst := GameState.story_give(id, src, p, who)
	if inst.is_empty() or LK.state(id) != "yours":
		return {}
	inst["provenance"] = "Bought back from %s. %s" % [LK.holder_label(who), "The real one: it never left the registry."]
	GameState.flags["lk_back_" + id.trim_prefix("larkspur_")] = GameState.day
	if id == "larkspur_cake_stand" and who == "vivian":
		GameState.flags["stand_from_vivian"] = 1
	GameState.refresh_story_flags()
	return inst

static func decline(id: String) -> void:
	LK.entry(id)["declined"] = GameState.day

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
	VN.begin()
	VN.show_char(who, "thinking", "center")
	var lines: Array = []
	match kd:
		"customer":
			lines = ["You know that Larkspur %s you sold me? I've loved having it. But I keep thinking it belongs with the rest of the set." % short,
				"I'd let it go back to you. %s, and it's yours." % Palette.money_str(price)]
		"buyer":
			lines = ["That Larkspur %s that went out of your booth? I found out who bought it. A nice woman from the river road." % short,
				"She'll sell it, through me. %s, and I'll have it wrapped by closing." % Palette.money_str(price)]
		"reyes_family":
			lines = ["Abuela's creamer's still here, hon. The boys still need the roof.", "%s. The family would rather it went to you than anyone." % Palette.money_str(price)]
		"ines":
			lines = ["My cousin Inés has the creamer now. She's got it on a shelf with her cactus.", "I asked. For you she'd take %s. She says the cactus will cope." % Palette.money_str(price)]
		"swapline", "swapline_seller", "city_buyer":
			lines = ["Yo. That Larkspur %s? I tracked the buyer down. %s." % [short, LK.cap(hl)],
				"They'll flip it back to you for %s. Cash, porch pickup, no funny business. I checked." % Palette.money_str(price)]
		"collector":
			lines = ["%s asked me to pass something on. About a Larkspur %s." % [LK.cap(hl), short], "%s and it comes back to you. Collectors. They always want a little more than they paid." % Palette.money_str(price)]
		"panama_dealer":
			lines = ["The fella in the Panama hat left me his card. He's not sentimental about that %s." % short, "%s, he says, before he takes it to the city for good." % Palette.money_str(price)]
		_:
			lines = ["The %s? Yes, darling, I have it. Of course I have it." % short, "%s. That's my price. I don't haggle with my grandmother's work." % Palette.money_str(price)]
	for l in lines:
		await VN.say(who, l, "smile" if kd != "vivian" else "thinking")
	hear(id)
	var card: CanvasLayer = null
	if host != null and is_instance_valid(host):
		var PinCard = load("res://scenes/booth/pin_card.gd")
		var mv := int(e.get("moves", 0))
		card = PinCard.show_card(host, {"cid": who if not who in ["june", "marisol", "benny", "gus", "vivian"] else "", "header": "The real one, back", "ids": [id],
			"title": str(LK.SHORT[id]), "lines": ["Held by %s" % hl, ("Changed hands %d time%s" % [mv, "" if mv == 1 else "s"]) if mv > 0 else "Hasn't moved on yet"],
			"money": price, "money_label": "Their price", "foot": "Later is pricier: it moves on if you wait." if str(e.get("next", "")) != "" else "She won't sell it to anyone else.", "foot_bad": false})
	var opts := ["Buy it back — %s" % Palette.money_str(price), "Not today"]
	var ch: int = await VN.ask("Larkspur %s, the genuine one. One of each in the world." % short, opts, "")
	if card:
		card.dismiss()
	var got := false
	if ch == 0:
		if GameState.money < price:
			await VN.say(who, "No rush. Come back when you've got it together." if kd != "vivian" else "Come back when you can afford it, darling.", "neutral")
			decline(id)
		else:
			GameState.advance_time(15)
			got = not recover(id, price).is_empty()
			if got:
				VN.show_char(who, "laugh", "center")
				await VN.say(who, "There. Back where it belongs." if kd != "vivian" else "Look after it. She painted every one of those violets.", "smile")
				Toast.show_toast("Larkspur %s: back in your stock" % short, "story", "star", 3.0)
	else:
		decline(id)
		await VN.say(who, "It'll keep. For a while, anyway." if str(e.get("next", "")) != "" else "You know where to find me.", "neutral")
	await VN.finish()
	return got

## Plays every buy-back offer waiting at a venue (once a day each), and passes on the next-hop rumours its
## person knows. Await it from the venue's arrival.
static func venue_offers(where: String, host: Node = null) -> void:
	var src := str({"antique": "june", "estate": "marisol", "online": "benny", "auction": "gus"}.get(where, ""))
	var heard := hear_at(src) if src != "" else []
	var offers := offers_at(where)
	if heard.is_empty() and offers.is_empty():
		return
	VN.begin()
	for id in heard:
		VN.show_char(src, "thinking", "center")
		await VN.say(src, told_line(str(id)), "thinking")
	for id in offers:
		await offer_scene(str(id), host)
	await VN.finish()
