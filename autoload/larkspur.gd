extends RefCounted
## Rework step 7: the Larkspur registry. The five genuine Larkspur pieces are one-of-one: each exists
## exactly once in the world, and the registry always knows where (or at least whose rumour) it is.
## Not an autoload: a static helper over GameState.larkspur (saved with the game). GameState.lark()
## returns this script.
##
## GameState.larkspur = {"v": 1, "pieces": {<id>: entry}}, entry =
##   state    "unknown" | "rumoured" | "located" | "yours" | "elsewhere"
##   holder   who has it (or is said to): "player", "reyes_family", "june", "vivian", "swapline_seller",
##            "city_buyer", "kessler_unit", "panama_dealer", "rosalind_hatbox", "unknown",
##            "customer:<cid>", "swapline:<handle>", "collector:<branch>", "buyer" (a sale we can't name)
##   uid      the instance uid while it's yours (or was, last)
##   since    day of the last move
##   moves    how many times it passed between OTHER holders (step 8 prices off this; your own sale or
##            buy-back doesn't count)  ;  sold: how many times it left your stock
##   history  [{day, state, holder, note}] newest last (capped)
##
## Who calls what:
##   GameState.add_item      -> on_added(inst): the GATE. A genuine piece is accepted only while the registry
##       hasn't placed it yet (unknown / rumoured / located), or when it carries lk_from == the registry's
##       holder (story_give with a `from`, June's back room, the set pieces, step 9's ways back set it via
##       mark_from()). Anything else is a stray: demoted to a later copy with a warning. Two genuine copies
##       in your stock: the story's own piece wins, the other is demoted.
##   GameState.remove_item(uid, to) -> on_removed(inst, to): elsewhere with the buyer as holder
##   GameState.refresh_story_flags -> sync(): reconciles with the inventory and the story's flags
##     (who won the cake stand, the creamer left with the Reyes family, the teapot gone to the city...),
##     which is also how an old save builds its registry on load (migrate()).
## Random loot never makes a genuine piece (ItemDB.roll_item turns them into later copies), June offers
## the real thing only while the registry says she holds it (june_piece()).
##
## Step 8 (holder chains) plugs in at move(): an "elsewhere" piece moves on to the next holder (Vivian is
## the catch-all) and gets pricier per move (entry.moves / entry.price).

const PIECES := ["larkspur_teapot", "larkspur_creamer", "larkspur_sugar_bowl", "larkspur_cake_stand", "larkspur_vase"]
const SHORT := {"larkspur_teapot": "Teapot", "larkspur_creamer": "Creamer", "larkspur_sugar_bowl": "Sugar bowl",
	"larkspur_cake_stand": "Cake stand", "larkspur_vase": "Iris vase"}
const STATES := ["unknown", "rumoured", "located", "yours", "elsewhere"]
const EARLY := ["unknown", "rumoured", "located"]
const HISTORY_CAP := 16

## Named holders: how Rosalind's notebook (and you) write them down.
const HOLDERS := {
	"player": "you",
	"reyes_family": "the Reyes family",
	"june": "June Albright",
	"vivian": "Vivian Thorne",
	"swapline_seller": "Doreen P., a Swapline seller on Mill Road",
	"city_buyer": "someone from the city",
	"kessler_unit": "Karl Kessler's old storage unit",
	"hill_estate": "an old family up on the hill",
	"panama_dealer": "the man in the Panama hat",
	"rosalind_hatbox": "Rosalind's hatbox",
	"reyes_cousin": "Marisol's cousin Lucía",
	"ines": "Marisol's cousin Lucía",   # round-1 id (step 8 before the critic fixes)
	"unknown": "nobody knows who",
	"buyer": "whoever bought it",
	"hartwells": "Hartwell's, the auction house in the city",   # rw20
}

## Rumours, by piece: where the talk says it is, and who says so.
const RUMOURS := {
	"larkspur_teapot": ["swapline_seller", "Benny swears one turns up on Swapline, blurry photo and all."],
	"larkspur_creamer": ["reyes_family", "June thinks a family on the east side has it."],
	"larkspur_sugar_bowl": ["rosalind_hatbox", "Rosalind kept it close. Somewhere in her things."],
	"larkspur_cake_stand": ["hill_estate", "June heard it went to a wedding house up on the hill."],
	"larkspur_vase": ["kessler_unit", "Gus remembers a crate stencilled 'LPW' in a storage unit."],
}

# =============================================================================================
# Data
# =============================================================================================
static func data() -> Dictionary:
	var d = GameState.larkspur
	if typeof(d) != TYPE_DICTIONARY:
		d = {}
		GameState.larkspur = d
	if not d.has("pieces") or typeof(d.pieces) != TYPE_DICTIONARY:
		d["pieces"] = {}
	var old_v := int(d.get("v", 0))
	d["v"] = 2
	for id in PIECES:
		if not (d.pieces as Dictionary).has(id) or typeof(d.pieces[id]) != TYPE_DICTIONARY:
			d.pieces[id] = _blank()
		var e: Dictionary = d.pieces[id]
		for k in _blank():
			if not e.has(k):
				e[k] = _blank()[k]
		if old_v == 1:
			# v1 counted your own sale / buy-back as moves: recount from the log (other holders only)
			e["moves"] = _recount_moves(e.history)
	return d

static func _recount_moves(h: Array) -> int:
	var n := 0
	var prev := ""
	for x in h:
		var w := str(x.get("holder", "")) if str(x.get("state", "")) == "elsewhere" else ""
		if prev != "" and w != "" and w != prev:
			n += 1
		prev = w
	return n

static func _blank() -> Dictionary:
	return {"state": "unknown", "holder": "", "uid": "", "since": 0, "moves": 0, "sold": 0, "history": []}

static func entry(id: String) -> Dictionary:
	return data().pieces.get(id, {})

static func state(id: String) -> String:
	return str(entry(id).get("state", "unknown"))

static func holder(id: String) -> String:
	return str(entry(id).get("holder", ""))

static func is_piece(id: String) -> bool:
	return PIECES.has(id)

## A genuine Larkspur piece (the one-of-one), as opposed to a later copy or a known reproduction.
## A later copy is never genuine, even if some path set authentic back to true.
static func is_genuine(inst: Dictionary) -> bool:
	return is_piece(str(inst.get("id", ""))) and bool(inst.get("authentic", true)) and not bool(inst.get("later_copy", false))

## How many genuine pieces the player holds (the registry is the truth; sync() keeps it honest).
static func count_yours() -> int:
	var n := 0
	for id in PIECES:
		if state(id) == "yours":
			n += 1
	return n

## Moves a piece in the registry. Same state and holder: nothing to log.
## rw8: every move re-plans the piece's chain (lark_chains.gd: its recovery price and next holder);
## prev_price / prev_moves: what it cost before a scheduled move (a move never makes it cheaper).
static func move(id: String, st: String, who: String, note := "", uid := "", prev_price := -1, prev_moves := -1) -> void:
	if not is_piece(id) or not STATES.has(st):
		return
	var e := entry(id)
	if str(e.state) == st and str(e.holder) == who and (uid == "" or str(e.uid) == uid):
		return
	if prev_price < 0:
		prev_price = int(e.get("price", 0))
		prev_moves = int(e.get("moves", 0)) if str(e.state) == "elsewhere" else -1
	# moves: only a pass between two other holders (step 8's price steps); your own sale is "sold"
	var changed_hands := str(e.state) == "elsewhere" and st == "elsewhere" and str(e.holder) != who
	var you_sold := str(e.state) == "yours" and st == "elsewhere"
	e["state"] = st
	e["holder"] = who
	if uid != "":
		e["uid"] = uid
	e["since"] = GameState.day
	if changed_hands:
		e["moves"] = int(e.get("moves", 0)) + 1
	if you_sold:
		e["sold"] = int(e.get("sold", 0)) + 1
	if st == "yours":
		# rw10: Mall Standing counts a piece from the first day it's yours (once: no farming)
		load("res://autoload/mall_standing.gd").credit(id)
	var h: Array = e.history
	h.append({"day": GameState.day, "state": st, "holder": who, "note": note})
	if h.size() > HISTORY_CAP:
		e["history"] = h.slice(h.size() - HISTORY_CAP)
	chains().plan(id, prev_price, prev_moves)

## rw8: the holder chains (autoload/lark_chains.gd), loaded once.
static var _lc: GDScript = null
static func chains() -> GDScript:
	if _lc == null:
		_lc = load("res://autoload/lark_chains.gd")
	return _lc

## Talk of a piece: only moves an unknown (or differently rumoured) piece; never undoes better knowledge.
static func rumour(id: String, who := "", note := "") -> void:
	if not is_piece(id):
		return
	if who == "":
		who = str(RUMOURS[id][0])
		if note == "":
			note = str(RUMOURS[id][1])
	if state(id) in ["unknown", "rumoured"]:
		move(id, "rumoured", who, note)

## Seen with your own eyes: unknown / rumoured / located pieces only.
static func locate(id: String, who: String, note := "") -> void:
	if is_piece(id) and state(id) in EARLY:
		move(id, "located", who, note)

# =============================================================================================
# Inventory hooks
# =============================================================================================
## A genuine piece arrives in your stock: the gate. Returns true if it stays genuine.
## Accepted when the registry hasn't placed the piece yet (unknown / rumoured / located: a find), or when
## the instance carries lk_from == the registry's holder (it came from whoever has it: mark_from()).
## Anything else would teleport a piece the registry says is elsewhere: it is demoted to a later copy.
## Two genuine instances in your stock: the story's own piece (story / lk_from) wins, the other is demoted.
static func on_added(inst: Dictionary) -> bool:
	if not is_genuine(inst):
		return true
	var id := str(inst.id)
	var e := entry(id)
	var from := str(inst.get("lk_from", ""))
	inst.erase("lk_from")
	var vouched := from != "" and from == str(e.holder)
	var other := {}
	for it in GameState.inventory:
		if it is Dictionary and str(it.get("uid", "")) != str(inst.get("uid", "")) and is_genuine(it) and str(it.id) == id:
			other = it
			break
	if not other.is_empty():
		# two genuine instances: keep the story's piece, demote the other
		var new_story := bool(inst.get("story", false)) or vouched
		if new_story and not bool(other.get("story", false)):
			push_warning("Larkspur: %s %s replaces stray %s (story piece wins)" % [id, str(inst.get("uid", "")), str(other.get("uid", ""))])
			make_later_copy(other)
		else:
			push_warning("Larkspur: second genuine %s (%s) demoted to a later copy" % [id, str(inst.get("uid", ""))])
			make_later_copy(inst)
			return false
	elif not (str(e.state) in EARLY or vouched or str(e.state) == "yours"):
		push_warning("Larkspur: %s arrived but the registry says %s has it: demoted to a later copy" % [id, str(e.holder)])
		make_later_copy(inst)
		return false
	move(id, "yours", "player", "Into your stock" + (" (%s)" % _src_label(str(inst.get("source", ""))) if str(inst.get("source", "")) != "" else ""), str(inst.get("uid", "")))
	return true

## Vouches for an instance: it comes from `who` (the registry's holder), so the gate lets it in. Story
## gives with a `from`, June selling the piece she holds, the set pieces, step 9's buy-back / trade.
static func mark_from(inst: Dictionary, who: String) -> Dictionary:
	if who != "":
		inst["lk_from"] = who
	return inst

## A genuine piece leaves your stock: never deleted, it moves to whoever took it.
static func on_removed(inst: Dictionary, to := "", note := "") -> void:
	if not is_genuine(inst):
		return
	var id := str(inst.id)
	var e := entry(id)
	if str(e.state) == "yours" and str(e.uid) != "" and str(e.uid) != str(inst.get("uid", "")):
		return   # a stray copy (shouldn't exist); the registered one is still yours
	if to == "":
		to = "buyer"
	# rw8 round 2: what you sold it for (the sale sites stamp `sold_for` on the instance): the new holder
	# won't part with it for less than that plus a margin (lark_chains.gd plan)
	e["sold_for"] = maxi(0, int(inst.get("sold_for", 0)))
	# rw10: Mall Standing's "sales" leave Larkspur sales out (selling a piece to buy it back is no trading)
	if int(e.sold_for) > 0:
		GameState.stats["lk_sold_total"] = int(GameState.stats.get("lk_sold_total", 0)) + int(e.sold_for)
	move(id, "elsewhere", to,note if note != "" else "Left your stock: " + holder_label(to))

## Turns an instance into a later copy (a gift-shop / 1980s reproduction): what random loot makes of
## a Larkspur roll. Still a red herring: it looks the part until the mark is checked.
static func make_later_copy(inst: Dictionary) -> void:
	var was_genuine := bool(inst.get("authentic", true)) and not bool(inst.get("later_copy", false))
	inst["authentic"] = false
	inst["later_copy"] = true
	inst.erase("story")
	inst.erase("jackpot")
	inst.erase("lk_from")
	if was_genuine and bool(inst.get("appraised", false)) and not bool(inst.get("repro_known", false)):
		# its estimate was for the real thing: it needs a fresh look now
		inst["appraised"] = false
		inst["est_low"] = 0
		inst["est_high"] = 0
	var k := absi((str(inst.get("uid", "")) + str(inst.get("id", ""))).hash()) % COPY_NOTES.size()
	inst["provenance"] = str(COPY_NOTES[k])

## Flavour for later copies: each carries a tell a careful eye can catch.
const COPY_NOTES := [
	"A printed spur mark under the foot, and a gold 'Souvenir of Larkspur Falls' line half rubbed away.",
	"Heavier than it looks. The glaze is one flat, even green.",
	"The violets are a bright, modern purple, and there are only two on each spike.",
	"A paper sticker under the base, mostly peeled: '...Gift Shop, Falls Rd'.",
]

## A venue's own line (a family story, a listing title) added after a later copy's tell, so the tell
## stays readable before you buy. Plain pieces just get the line.
static func with_tell(inst: Dictionary, line: String) -> String:
	var tell := str(inst.get("provenance", ""))
	if bool(inst.get("later_copy", false)) and tell != "" and not tell.contains(line):
		return tell + "  " + line
	return line

# =============================================================================================
# Reconciling with the inventory and the story (also the old-save migration)
# =============================================================================================
static func sync() -> void:
	data()
	dedupe()
	var f: Dictionary = GameState.flags
	for id in PIECES:
		var have := _held(id)
		var e := entry(id)
		if not have.is_empty():
			if str(e.state) != "yours" or str(e.uid) != str(have.uid):
				move(id, "yours", "player", "In your stock", str(have.uid))
			continue
		if str(e.state) == "yours":
			# gone from your stock without a recorded buyer (a story trade, an old save)
			var who := _gone_to(id)
			move(id, "elsewhere", who, "Gone from your stock: " + holder_label(who))
			continue
		if str(e.state) == "elsewhere":
			continue
		# not yours and never was, as far as the registry knows: what the story says
		_apply_fact(id, _story_fact(id, f))

static func _apply_fact(id: String, out: Array) -> void:
	if out.is_empty():
		return
	if str(out[0]) == "rumoured":
		rumour(id, str(out[1]), str(out[2]))
	elif str(out[0]) == "located":
		locate(id, str(out[1]), str(out[2]))
	else:
		move(id, str(out[0]), str(out[1]), str(out[2]))

## Two genuine instances of one piece in your stock (an old save: a June back-room roll on top of the
## story's; or any stray path): the story's own piece stays genuine (then the registry's uid, then the
## first found), the others become the later copies they must have been. Runs on every sync (every load).
static func dedupe() -> void:
	for id in PIECES:
		var all: Array = []
		for it in GameState.inventory:
			if it is Dictionary and is_genuine(it) and str(it.id) == id:
				all.append(it)
		if all.size() < 2:
			continue
		var reg_uid := str(entry(id).get("uid", ""))
		var keep: Dictionary = all[0]
		for it in all:
			var better := bool(it.get("story", false)) and not bool(keep.get("story", false))
			var tie := bool(it.get("story", false)) == bool(keep.get("story", false))
			if better or (tie and str(it.uid) == reg_uid and str(keep.uid) != reg_uid):
				keep = it
		for it in all:
			if it != keep:
				push_warning("Larkspur: duplicate genuine %s (%s) demoted to a later copy" % [id, str(it.get("uid", ""))])
				make_later_copy(it)

## Builds (or repairs) the registry for a save from before step 7. Order: the story's facts about who
## has a piece you don't hold (Vivian's sugar bowl, the Reyes creamer, the teapot gone to the city); then,
## only where the flags show you once held the genuine piece, it was sold (the ledger names the sale if it
## can; a ledger line alone isn't proof: it may have been a copy); then rumours and sightings.
static func migrate() -> void:
	var fresh := typeof(GameState.larkspur) != TYPE_DICTIONARY or not (GameState.larkspur as Dictionary).has("pieces")
	data()
	dedupe()
	if fresh:
		var f: Dictionary = GameState.flags
		for id in PIECES:
			if not _held(id).is_empty():
				continue
			var fact := _story_fact(id, f)
			if not fact.is_empty() and str(fact[0]) == "elsewhere":
				_apply_fact(id, fact)
			elif _owned_before(id, f):
				var sale := _ledger_sale(id)
				var note := "Sold before the notebook kept track" + (" (day %d)" % int(sale.day) if not sale.is_empty() else "")
				move(id, "elsewhere", _gone_to(id), note)
	sync()

static func _held(id: String) -> Dictionary:
	for it in GameState.inventory:
		if it is Dictionary and str(it.get("id", "")) == id and is_genuine(it):
			return it
	return {}

## Did the player once hold the genuine piece (the story's flags; never the ledger alone)?
static func _owned_before(id: String, f: Dictionary) -> bool:
	match id:
		"larkspur_sugar_bowl":
			return bool(f.get("rosalind_sugar_bowl", false)) or bool(f.get("intro_done", false))
		"larkspur_creamer":
			return str(f.get("reyes_outcome", "")) in ["bought_real", "sleeper"] or bool(f.get("creamer_gift", false)) or bool(f.get("creamer_mailed", false))
		"larkspur_cake_stand":
			return bool(f.get("player_has_stand", false)) or bool(f.get("stand_from_vivian", false)) \
				or (bool(f.get("vivian_has_stand", false)) and bool(f.get("promised_agnes", false)) and bool(f.get("vivian_rival", false)))
		"larkspur_teapot":
			return bool(f.get("teapot_found", false))
		"larkspur_vase":
			return str(f.get("finale_result", "")) in ["won", "ally_won"]
	return false

## The ledger line of a sale of this piece, newest ({} if none).
static func _ledger_sale(id: String) -> Dictionary:
	var nm := str(ItemDB.get_def(id).get("name", "~"))
	for i in range(GameState.ledger.size() - 1, -1, -1):
		var l = GameState.ledger[i]
		if l is Dictionary and str(l.get("reason", "")).contains("Sold " + nm):
			return l
	return {}

## Where a piece went when it left your stock without a named buyer.
static func _gone_to(id: String) -> String:
	var f: Dictionary = GameState.flags
	if id == "larkspur_sugar_bowl" and bool(f.get("sold_bowl_to_vivian", false)):
		return "vivian"
	return "buyer"

## The w7 teapot window's last day (beats.json w7_teapot_hunt "until"): after it, a hunt left at "none"
## means Doreen's nephew drove the teapot to the city.
const TEAPOT_UNTIL := 46

## What the story's flags say about a piece you don't hold: [state, holder, note] or [].
static func _story_fact(id: String, f: Dictionary) -> Array:
	match id:
		"larkspur_creamer":
			if _owned_before(id, f):
				return []   # you had it (bought at the sale, the mailed parcel, Marisol's gift)
			if bool(f.get("creamer_left_with_family", false)):
				return ["elsewhere", "reyes_family", "Left with the Reyes family. Inés's creamer, by rights."]
			if f.get("reyes_outcome") != null:
				return ["elsewhere", "reyes_family", "Still somewhere in the Reyes house."]
			if bool(f.get("beat_ch2_marisol_sale", false)):
				return ["located", "reyes_family", "The Reyes house sale, Marisol's family."]
			if bool(f.get("june_creamer_hint", false)):
				return ["rumoured", "reyes_family", str(RUMOURS[id][1])]
		"larkspur_cake_stand":
			if _owned_before(id, f):
				return []
			if bool(f.get("vivian_has_stand", false)):
				return ["elsewhere", "vivian", "Vivian outbid you at June's counter."]
			if bool(f.get("beat_w6_vivian_june", false)):
				return ["located", "june", "On a velvet riser in June's back room."]
		"larkspur_teapot":
			if _owned_before(id, f):
				return []
			if bool(f.get("teapot_lost", false)) or str(f.get("teapot_hunt_result", "")) == "fake_only":
				return ["elsewhere", "city_buyer", "Doreen's teapot went to someone from the city. Paid cash."]
			if str(f.get("teapot_hunt_result", "")) == "none" and GameState.day > TEAPOT_UNTIL:
				return ["elsewhere", "city_buyer", "Doreen's listing came down. Her nephew drove the teapot to the city."]
			if f.get("teapot_hunt") != null or bool(f.get("beat_w7_teapot_hunt", false)):
				return ["located", "swapline_seller", "Doreen P.'s blurry listing: 'old green teapot w flowers'."]
			if bool(f.get("beat_w7_benny_teapot", false)):
				return ["rumoured", "swapline_seller", str(RUMOURS[id][1])]
		"larkspur_vase":
			var w := str(f.get("finale_winner", ""))
			if _owned_before(id, f):
				return []
			if bool(f.get("finale_done", false)) and w != "" and w != "you":
				var who := "vivian" if w == "vivian" else ("panama_dealer" if w == "panama" else ("customer:" + w))
				return ["elsewhere", who, "Unit 31C went to %s at Pellerin's." % holder_label(who)]
			if bool(f.get("read_rosalind_letter", false)) or bool(f.get("gus_preview", false)) or bool(f.get("beat_finale", false)):
				return ["located", "kessler_unit", "Unit 31C at Pellerin's: Karl Kessler's L.P.W. crate."]
			var leads = f.get("p6_larkspur_leads", [])
			if leads is Array and (leads as Array).has("auction"):
				return ["rumoured", "kessler_unit", str(RUMOURS[id][1])]
		"larkspur_sugar_bowl":
			if bool(f.get("sold_bowl_to_vivian", false)):
				return ["elsewhere", "vivian", "Sold to Vivian Thorne, week two. Six-fifty."]
	return []

# =============================================================================================
# Venues
# =============================================================================================
## The genuine piece June holds right now, if the registry says she has one ("" if not). Step 8/9 move
## pieces to her ("located" with June is the cake stand's own set piece, which runs at her counter).
static func june_piece() -> String:
	for id in PIECES:
		if holder(id) == "june" and state(id) == "elsewhere":
			return id
	return ""

## June's later copy for the back room: labelled honestly, priced as what it is.
static func june_copy(inst: Dictionary) -> void:
	make_later_copy(inst)
	inst["repro_known"] = true
	inst["provenance"] = "June's ticket: 'LATER COPY. Gift-shop Larkspur, 1980s. Printed mark. Priced as what it is. — J.A.'"

# =============================================================================================
# Words
# =============================================================================================
static var _bl: GDScript = null   # booth_logic, loaded once (customer names)

static func holder_label(who: String) -> String:
	if HOLDERS.has(who):
		return str(HOLDERS[who])
	if who.begins_with("customer:"):
		var cid := who.substr(9)
		if _bl == null:
			_bl = load("res://scenes/booth/booth_logic.gd")
		var nm := str(_bl.cdef(cid).get("name", "")) if _bl else ""
		if cid.begins_with("walkin_"):
			return "a passing shopper"
		return nm if nm != "" else "a customer"
	if who.begins_with("swapline:"):
		return "a Swapline buyer (%s)" % who.substr(9)
	if who.begins_with("collector:"):
		var cd: Dictionary = GameState.contact_def(who.substr(10))
		return str(cd.get("name", "a collector"))
	return who.replace("_", " ") if who != "" else "nobody knows who"

## What the player can tell about a piece from their own stock, without giving away authenticity:
##   mark "mine"  a piece in your stock you have reason to trust (the story's own piece, or an appraisal
##                said so) while nobody else is known to have it
##   mark "real?" a piece in your stock you haven't had looked at, or one you hold while you know someone
##                else has (had) the piece: which one is real? (genuine or copy: it reads the same)
##   mark ""      nothing in your stock (known reproductions don't count)
## inst: the instance the notebook shows (the trusted one first).
static func player_view(id: String) -> Dictionary:
	var best := {}
	for it in GameState.inventory:
		if not (it is Dictionary) or str(it.get("id", "")) != id or bool(it.get("repro_known", false)):
			continue
		if best.is_empty() or (_trusted(it) and not _trusted(best)):
			best = it
	if best.is_empty():
		return {"mark": "", "inst": {}}
	var elsewhere := state(id) in ["elsewhere", "located"]
	return {"mark": "mine" if _trusted(best) and not elsewhere else "real?", "inst": best}

## The player's own reason to trust a piece: the story's piece, or an appraisal that didn't flag it.
static func _trusted(inst: Dictionary) -> bool:
	return bool(inst.get("story", false)) or bool(inst.get("appraised", false))

## How many pieces the notebook / office board tick, and how many sit in stock waiting for a look.
static func view_counts() -> Dictionary:
	var mine := 0
	var check := 0
	for id in PIECES:
		var m := str(player_view(id).mark)
		if m == "mine":
			mine += 1
		elif m == "real?":
			check += 1
	return {"mine": mine, "check": check}

## The notebook's line for a piece, in Rosalind's pencil (unknown / rumoured / "real?") or your pen.
static func note_line(id: String) -> String:
	var e := entry(id)
	var who := str(e.holder)
	var hl := holder_label(who)
	var v := player_view(id)
	var st := str(e.state)
	if str(v.mark) == "mine":
		return "Mine. In my stock, safe."
	if str(v.mark) == "real?" and not st in ["elsewhere", "located"]:
		return "In my stock – real? Haven't had it looked at yet."
	var also := "  One in my stock too... so which is the real one?" if str(v.mark) == "real?" else ""
	match st:
		"yours":
			return "In my stock – real? Haven't had it looked at yet."
		"rumoured":
			var r := _last_note(e)
			return r if r != "" else "Talk says %s has it?" % hl
		"located":
			match who:
				"reyes_family": return "In the Reyes house. Marisol's family sale." + also
				"june": return "June has it, in her back room." + also
				"swapline_seller": return "On Swapline: Doreen P., Mill Road. Blurry photo." + also
				"kessler_unit": return "Unit 31C, Pellerin's. Karl Kessler's crate." + also
			return "Seen: %s has it." % hl + also
		"elsewhere":
			var t := ""
			match who:
				"reyes_family": t = "With the Reyes family, in Abuela's Christmas box."
				"reyes_cousin", "ines": t = "Marisol's cousin Lucía has it now. On a shelf in her new place."
				"vivian": t = "Vivian Thorne has it. Of course she does."
				"city_buyer": t = "Gone to someone from the city. Paid cash."
				"panama_dealer": t = "The man in the Panama hat. Left town?"
				"hartwells":
					# rw20: a lot at the city auction house's next sale
					var lc: GDScript = chains()
					t = "At Hartwell's in the city: lot %d, %s." % [int(lc.lark_lot_n(id)), Palette.weekday(int(lc.lark_day(id))) + " (day %d)" % int(lc.lark_day(id))]
				"buyer": t = "Sold. Didn't catch who bought it."
				"june": t = "Back with June."
				_:
					if who.begins_with("customer:"):
						t = "Sold to %s, at the booth." % hl
					elif who.begins_with("swapline:"):
						t = "Sold on Swapline, to %s." % who.substr(9)
					elif who.begins_with("collector:"):
						t = "Sold to %s, over the phone." % hl
					else:
						t = "%s has it." % cap(hl)
			return t + also
	return "Not a trace yet."

## Rosalind's (pencil) or yours (pen): whose hand the line is in. A "real?" line is pencil too.
static func note_hand(id: String) -> String:
	if state(id) in ["unknown", "rumoured"]:
		return "rosalind"
	return "rosalind" if str(player_view(id).mark) == "real?" and not state(id) in ["elsewhere", "located"] else "you"

## The little stamp beside a piece's name: MINE / REAL? / the registry state.
static func stamp_label(id: String) -> String:
	var m := str(player_view(id).mark)
	if m == "mine":
		return "Mine"
	if m == "real?" and not state(id) in ["elsewhere", "located"]:
		return "Real?"
	var st := state(id)
	return "No trace" if st == "yours" else state_label(st)

static func _last_note(e: Dictionary) -> String:
	var h: Array = e.get("history", [])
	for i in range(h.size() - 1, -1, -1):
		if str(h[i].get("state", "")) == str(e.state) and str(h[i].get("note", "")) != "":
			return str(h[i].note)
	return ""

## First letter up, the rest as written ("the Reyes family" -> "The Reyes family").
static func cap(t: String) -> String:
	return t.substr(0, 1).to_upper() + t.substr(1) if t != "" else t

static func state_label(st: String) -> String:
	return {"unknown": "No trace", "rumoured": "Rumoured", "located": "Found it", "yours": "Mine", "elsewhere": "Elsewhere"}.get(st, st.capitalize())

static func _src_label(src: String) -> String:
	return {"estate": "an estate sale", "antique": "Albright's", "online": "Swapline", "auction": "Pellerin's", "thrift": "Second Chances"}.get(src, src)
