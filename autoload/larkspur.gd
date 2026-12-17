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
##   since    day of the last move ; moves: how many times it changed hands (step 8 prices off this)
##   history  [{day, state, holder, note}] newest last (capped)
##
## Who calls what:
##   GameState.add_item      -> on_added(inst): yours (or a duplicate genuine is demoted to a later copy)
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
	"unknown": "nobody knows who",
	"buyer": "whoever bought it",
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
	d["v"] = 1
	for id in PIECES:
		if not (d.pieces as Dictionary).has(id) or typeof(d.pieces[id]) != TYPE_DICTIONARY:
			d.pieces[id] = _blank()
		var e: Dictionary = d.pieces[id]
		for k in _blank():
			if not e.has(k):
				e[k] = _blank()[k]
	return d

static func _blank() -> Dictionary:
	return {"state": "unknown", "holder": "", "uid": "", "since": 0, "moves": 0, "history": []}

static func entry(id: String) -> Dictionary:
	return data().pieces.get(id, {})

static func state(id: String) -> String:
	return str(entry(id).get("state", "unknown"))

static func holder(id: String) -> String:
	return str(entry(id).get("holder", ""))

static func is_piece(id: String) -> bool:
	return PIECES.has(id)

## A genuine Larkspur piece (the one-of-one), as opposed to a later copy or a known reproduction.
static func is_genuine(inst: Dictionary) -> bool:
	return is_piece(str(inst.get("id", ""))) and bool(inst.get("authentic", true))

## How many genuine pieces the player holds (the registry is the truth; sync() keeps it honest).
static func count_yours() -> int:
	var n := 0
	for id in PIECES:
		if state(id) == "yours":
			n += 1
	return n

## Moves a piece in the registry. Same state and holder: nothing to log.
static func move(id: String, st: String, who: String, note := "", uid := "") -> void:
	if not is_piece(id) or not STATES.has(st):
		return
	var e := entry(id)
	if str(e.state) == st and str(e.holder) == who and (uid == "" or str(e.uid) == uid):
		return
	var was_elsewhere_holder := str(e.holder)
	var changed_hands := str(e.state) in ["yours", "elsewhere"] and was_elsewhere_holder != who and st in ["yours", "elsewhere"]
	e["state"] = st
	e["holder"] = who
	if uid != "":
		e["uid"] = uid
	e["since"] = GameState.day
	if changed_hands:
		e["moves"] = int(e.get("moves", 0)) + 1
	var h: Array = e.history
	h.append({"day": GameState.day, "state": st, "holder": who, "note": note})
	if h.size() > HISTORY_CAP:
		e["history"] = h.slice(h.size() - HISTORY_CAP)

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
## A genuine piece arrives in your stock. Returns false if it was a second genuine copy of a piece
## you already hold: that one is demoted to a later copy (the one-of-one rule beats any stray path).
static func on_added(inst: Dictionary) -> bool:
	if not is_genuine(inst):
		return true
	var id := str(inst.id)
	for it in GameState.inventory:
		if it is Dictionary and str(it.get("uid", "")) != str(inst.get("uid", "")) and is_genuine(it) and str(it.id) == id:
			make_later_copy(inst)
			return false
	move(id, "yours", "player", "Into your stock" + (" (%s)" % _src_label(str(inst.get("source", ""))) if str(inst.get("source", "")) != "" else ""), str(inst.get("uid", "")))
	return true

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
	move(id, "elsewhere", to, note if note != "" else "Left your stock: " + holder_label(to))

## Turns an instance into a later copy (a gift-shop / 1980s reproduction): what random loot makes of
## a Larkspur roll. Still a red herring: it looks the part until the mark is checked.
static func make_later_copy(inst: Dictionary) -> void:
	inst["authentic"] = false
	inst["later_copy"] = true
	inst.erase("story")
	inst.erase("jackpot")
	var k := absi((str(inst.get("uid", "")) + str(inst.get("id", ""))).hash()) % COPY_NOTES.size()
	inst["provenance"] = str(COPY_NOTES[k])

## Flavour for later copies: each carries a tell a careful eye can catch.
const COPY_NOTES := [
	"A printed spur mark under the foot, and a gold 'Souvenir of Larkspur Falls' line half rubbed away.",
	"Heavier than it looks. The glaze is one flat, even green.",
	"The violets are a bright, modern purple, and there are only two on each spike.",
	"A paper sticker under the base, mostly peeled: '...Gift Shop, Falls Rd'.",
]

# =============================================================================================
# Reconciling with the inventory and the story (also the old-save migration)
# =============================================================================================
static func sync() -> void:
	data()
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
		var out := _story_fact(id, f)
		if not out.is_empty():
			if str(out[0]) == "rumoured":
				rumour(id, str(out[1]), str(out[2]))
			elif str(out[0]) == "located":
				locate(id, str(out[1]), str(out[2]))
			else:
				move(id, str(out[0]), str(out[1]), str(out[2]))

## Builds (or repairs) the registry for a save from before step 7.
static func migrate() -> void:
	var fresh := typeof(GameState.larkspur) != TYPE_DICTIONARY or not (GameState.larkspur as Dictionary).has("pieces")
	data()
	if fresh:
		for id in PIECES:
			if _held(id).is_empty() and _sold_before(id):
				move(id, "elsewhere", _gone_to(id), "Sold before the notebook kept track")
	# two genuine copies of one piece in an old save (a June back-room roll on top of the story's):
	# the better-documented one stays genuine, the other becomes the later copy it must have been
	for id in PIECES:
		var keep := {}
		for it in GameState.inventory:
			if it is Dictionary and is_genuine(it) and str(it.id) == id:
				if keep.is_empty() or (bool(it.get("story", false)) and not bool(keep.get("story", false))):
					if not keep.is_empty():
						make_later_copy(keep)
					keep = it
				else:
					make_later_copy(it)
	sync()

static func _held(id: String) -> Dictionary:
	for it in GameState.inventory:
		if it is Dictionary and str(it.get("id", "")) == id and bool(it.get("authentic", true)):
			return it
	return {}

## Did the player once hold this piece and sell it (old saves: flags and the ledger)?
static func _sold_before(id: String) -> bool:
	var f: Dictionary = GameState.flags
	var got := false
	match id:
		"larkspur_sugar_bowl":
			got = bool(f.get("rosalind_sugar_bowl", false)) or bool(f.get("intro_done", false))
		"larkspur_creamer":
			got = str(f.get("reyes_outcome", "")) in ["bought_real", "sleeper"] or bool(f.get("creamer_gift", false))
		"larkspur_cake_stand":
			got = bool(f.get("player_has_stand", false))
		"larkspur_teapot":
			got = bool(f.get("teapot_found", false))
		"larkspur_vase":
			got = str(f.get("finale_result", "")) in ["won", "ally_won"]
	if got:
		return true
	var nm := str(ItemDB.get_def(id).get("name", "~"))
	for l in GameState.ledger:
		if l is Dictionary and str(l.get("reason", "")).contains("Sold " + nm):
			return true
	return false

## Where a piece went when it left your stock without a named buyer.
static func _gone_to(id: String) -> String:
	var f: Dictionary = GameState.flags
	if id == "larkspur_sugar_bowl" and bool(f.get("sold_bowl_to_vivian", false)):
		return "vivian"
	return "buyer"

## What the story's flags say about a piece you don't hold: [state, holder, note] or [].
static func _story_fact(id: String, f: Dictionary) -> Array:
	match id:
		"larkspur_creamer":
			if f.get("reyes_outcome") != null or bool(f.get("creamer_left_with_family", false)):
				if bool(f.get("creamer_left_with_family", false)):
					return ["elsewhere", "reyes_family", "Left with the Reyes family. Inés's creamer, by rights."]
				return ["elsewhere", "reyes_family", "Still somewhere in the Reyes house."]
			if bool(f.get("beat_ch2_marisol_sale", false)):
				return ["located", "reyes_family", "The Reyes house sale, Marisol's family."]
			if bool(f.get("june_creamer_hint", false)):
				return ["rumoured", "reyes_family", str(RUMOURS[id][1])]
		"larkspur_cake_stand":
			if bool(f.get("vivian_has_stand", false)):
				return ["elsewhere", "vivian", "Vivian outbid you at June's counter."]
			if bool(f.get("beat_w6_vivian_june", false)):
				return ["located", "june", "On a velvet riser in June's back room."]
		"larkspur_teapot":
			if bool(f.get("teapot_lost", false)) or str(f.get("teapot_hunt_result", "")) == "fake_only":
				return ["elsewhere", "city_buyer", "Doreen's teapot went to someone from the city. Paid cash."]
			if f.get("teapot_hunt") != null or bool(f.get("beat_w7_teapot_hunt", false)):
				return ["located", "swapline_seller", "Doreen P.'s blurry listing: 'old green teapot w flowers'."]
			if bool(f.get("beat_w7_benny_teapot", false)):
				return ["rumoured", "swapline_seller", str(RUMOURS[id][1])]
		"larkspur_vase":
			var w := str(f.get("finale_winner", ""))
			if bool(f.get("finale_done", false)) and w != "" and w != "you":
				var who := "vivian" if w == "vivian" else ("panama_dealer" if w == "panama" else ("customer:" + w))
				return ["elsewhere", who, "Unit 31C went to %s at Pellerin's." % holder_label(who)]
			if bool(f.get("read_rosalind_letter", false)) or bool(f.get("gus_preview", false)) or bool(f.get("beat_finale", false)):
				return ["located", "kessler_unit", "Unit 31C at Pellerin's: Karl Kessler's L.P.W. crate."]
			var leads = f.get("p6_larkspur_leads", [])
			if leads is Array and (leads as Array).has("auction"):
				return ["rumoured", "kessler_unit", str(RUMOURS[id][1])]
		"larkspur_sugar_bowl":
			pass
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
static func holder_label(who: String) -> String:
	if HOLDERS.has(who):
		return str(HOLDERS[who])
	if who.begins_with("customer:"):
		var cid := who.substr(9)
		var BL = load("res://scenes/booth/booth_logic.gd")
		var nm := str(BL.cdef(cid).get("name", "")) if BL else ""
		if cid.begins_with("walkin_"):
			return "a passing shopper"
		return nm if nm != "" else "a customer"
	if who.begins_with("swapline:"):
		return "a Swapline buyer (%s)" % who.substr(9)
	if who.begins_with("collector:"):
		var cd: Dictionary = GameState.contact_def(who.substr(10))
		return str(cd.get("name", "a collector"))
	return who.replace("_", " ") if who != "" else "nobody knows who"

## The notebook's line for a piece, in Rosalind's pencil (unknown / rumoured) or your pen (the rest).
static func note_line(id: String) -> String:
	var e := entry(id)
	var who := str(e.holder)
	var hl := holder_label(who)
	match str(e.state):
		"yours":
			return "Mine. In my stock, safe."
		"rumoured":
			var r := _last_note(e)
			return r if r != "" else "Talk says %s has it?" % hl
		"located":
			match who:
				"reyes_family": return "In the Reyes house. Marisol's family sale."
				"june": return "June has it, in her back room."
				"swapline_seller": return "On Swapline: Doreen P., Mill Road. Blurry photo."
				"kessler_unit": return "Unit 31C, Pellerin's. Karl Kessler's crate."
			return "Seen: %s has it." % hl
		"elsewhere":
			match who:
				"reyes_family": return "With the Reyes family. Inés has it?"
				"vivian": return "Vivian Thorne has it. Of course she does."
				"city_buyer": return "Gone to someone from the city. Paid cash."
				"panama_dealer": return "The man in the Panama hat. Left town?"
				"buyer": return "Sold. Didn't catch who bought it."
				"june": return "Back with June."
			if who.begins_with("customer:"):
				return "Sold to %s, at the booth." % hl
			if who.begins_with("swapline:"):
				return "Sold on Swapline, to %s." % who.substr(9)
			if who.begins_with("collector:"):
				return "Sold to %s, over the phone." % hl
			return "%s has it." % cap(hl)
	return "Not a trace yet."

## Rosalind's (pencil) or yours (pen): whose hand the line is in.
static func note_hand(id: String) -> String:
	return "rosalind" if state(id) in ["unknown", "rumoured"] else "you"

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
