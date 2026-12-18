extends RefCounted
## Rework step 17: playing the favours (static). The rules live in autoload/favours.gd (FV); this plays them.
##   * tell(npc, scene_key, bg): the friend offers their favour (data/story/rw17_favours.vn <npc>_f<level>,
##     every level they've come to and not offered yet, in order), then a toast. From the chat slip ("Dot
##     has a favour to offer", FriendChat) or at the end of a day or evening visit (scenes/hub/visits.gd).
##   * ike_call_flow(): Ike's morning call (the hub, after the morning's other calls): the piece on a card,
##     "Hold it for me" (Kindred: "Drop it round · $N") or "Not this time".
##   * arrive(scene_key): what's waiting for you where you've just arrived: Ike's held piece at the till
##     (Second Chances), June's finds (Albright's). Asked, paid at the sticker / her ticket.
##   * marisol_preview(): preview day (the estate sale's trip card, the day before a sale): an hour round the
##     house with Marisol, then the pieces she'll hold.
##   * june_request(): the People page's "Ask June to find something": what she can look for, on a card.
##   * gus_tip(units): Gus's word before the sale (the auction's intro); his nod on the run sheet after;
##     gus_after(results): his line at the wrap-up about how his word turned out.
##   * viv_look(inst): Vivian's second opinion from a piece's price sheet (a toast with her words).
##   const FavourUI := preload("res://scenes/hub/favour_ui.gd")

const FV := preload("res://autoload/favours.gd")
const FR := preload("res://autoload/friendship.gd")
const FavourPick := preload("res://scenes/hub/favour_pick.gd")
const BL := preload("res://scenes/booth/booth_logic.gd")

const BG := {"booth": "mall_interior", "venue_thrift": "thrift_store", "venue_antique": "antique_store",
	"venue_estate": "estate_house", "venue_auction": "storage_facility"}

## The scenes played (tests, shots): [{npc, lvl}]
static var told_log: Array = []

# ============================================================================================
# the offer
# ============================================================================================
## npc offers their favour here: every level the friendship has reached and they haven't offered yet.
## Returns the level now offered (0 if there was nothing to offer).
static func tell(npc: String, scene_key := "", bg := "") -> int:
	var lv := FV.pending(npc)
	if lv <= 0:
		return 0
	var top := FV.unlocked(npc)
	if bg == "":
		bg = str(BG.get(scene_key, ""))
	GameState.flags["fv_at"] = scene_key
	for l in range(lv, top + 1):
		if bg != "":
			VN.set_bg(bg, 0.4)
		await VN.play(FV.SCRIPT, FV.label_for(npc, l))
		FV.tell(npc, l)
		told_log.append({"npc": npc, "lvl": l})
	GameState.flags.erase("fv_at")
	Toast.clear_key("visit", true)
	Toast.show_toast("A favour from %s: %s." % [FR.name_of(npc), FV.toast_line(npc, top)], "good", "people", 5.5, "favour")
	return top

## The slip's words when they've a favour to offer.
static func offer_line(npc: String) -> String:
	return str(FV.def(npc).get("offer", "Got a minute?"))

# ============================================================================================
# Ike: the morning call
# ============================================================================================
const IKE_CALL := [
	"Came in at the back door last night. Thought of you before I thought of the price gun.",
	"Lady dropped off a box. Most of it's what you'd expect. This isn't.",
	"Don't make a habit of me ringing. But this one's yours if you want it.",
]

## Ike's call this morning, if he's ringing: the piece on a card and your answer. True if a call played.
static func ike_call_flow() -> bool:
	var c := FV.ike_call()
	if c.is_empty() or str(c.get("state", "")) != "offer":
		return false
	var lv := int(c.get("lvl", 1))
	var note: String = ["", "held till closing tomorrow", "held for three days", "in your stockroom by morning"][clampi(lv, 0, 3)]
	var line := str(IKE_CALL[GameState.day % IKE_CALL.size()])
	var ok_txt := ("Drop it round · %s" % Palette.money_str(int(c.price))) if lv >= 3 else "Hold it for me"
	PSfx.play("page", 0.9, -4.0)
	var picks: Array = await FavourPick.open({"npc": "ike", "cap": "Ike on the phone · a morning call", "title": "Something good in at the back door",
		"line": line, "entries": [{"inst": c.inst, "price": int(c.price), "note": note}], "max": 1, "ok": ok_txt, "no": "Not this time",
		"pay": lv >= 3})
	var res := FV.ike_answer(not picks.is_empty())
	var nm := str(ItemDB.get_def(str(c.inst.get("id", ""))).get("name", "piece"))
	match res:
		"held":
			var by := "closing tomorrow" if int(c.until) == GameState.day + 1 else "closing on " + Palette.weekday(int(c.until))
			Toast.show_toast("Ike's keeping the %s behind the counter for you until %s (%s)." % [nm, by, Palette.money_str(int(c.price))], "good", "people", 4.5, "favour")
		"sent":
			Toast.show_toast("Ike will drop the %s round on his way home tonight (%s, paid): in your stockroom by morning." % [nm, Palette.money_str(int(c.price))], "good", "people", 4.5, "favour")
		"short":
			Toast.show_toast("Not enough in the till for the %s. Ike says no rush: maybe next time." % nm, "info", "people", 4.0, "favour")
			c["state"] = "declined"
	return true

# ============================================================================================
# arriving: what's waiting for you
# ============================================================================================
## Something waiting for you at this scene (Ike's held piece at the thrift, June's finds at Albright's).
static func arrival_due(scene_key: String) -> bool:
	match scene_key:
		"venue_thrift":
			return not FV.ike_waiting().is_empty()
		"venue_antique":
			return not FV.june_found().is_empty()
	return false

## Plays what's waiting here (asked, paid). True if anything played.
static func arrive(scene_key: String) -> bool:
	match scene_key:
		"venue_thrift":
			return await _ike_handover()
		"venue_antique":
			return await _june_handover()
	return false

static func _ike_handover() -> bool:
	var c := FV.ike_waiting()
	if c.is_empty():
		return false
	var inst: Dictionary = c.inst
	var nm := str(ItemDB.get_def(str(inst.get("id", ""))).get("name", "piece"))
	var price := int(c.price)
	VN.begin()
	VN.show_char("ike", "smile", "center")
	await VN.say("ike", ["Behind the till. Like I said.", "Kept it under the counter. Linda wanted to put it out. I said it was spoken for."][GameState.day % 2], "smile")
	var can := GameState.money >= price
	var opts: Array = (["Pay %s and take it" % Palette.money_str(price)] if can else ["Come back for it (you're short)"]) + ["Let it go out on the floor"]
	var i: int = await VN.ask("The %s, %s on the sticker." % [nm, Palette.money_str(price)], opts, "")
	if i == 0 and can and FV.ike_collect():
		await VN.say("ike", "Good. It'll do better with you than in my dig bin.", "smile")
		Toast.show_toast("From Ike's call: the %s, %s. In your stockroom." % [nm, Palette.money_str(price)], "good", "people", 4.0, "favour")
	elif i == 0:
		await VN.say("ike", "It'll keep. Till %s, anyway." % ("closing tomorrow" if int(c.until) == GameState.day + 1 else ("closing" if int(c.until) == GameState.day else Palette.weekday(int(c.until)))), "neutral")
	else:
		c["state"] = "declined"
		await VN.say("ike", "Fair enough. Somebody'll be glad of it.", "neutral")
	await VN.finish()
	return true

static func _june_handover() -> bool:
	var found := FV.june_found()
	if found.is_empty():
		return false
	VN.begin()
	VN.show_char("june", "smile", "center")
	await VN.say("june", "There you are. I found it. Of course I found it.", "smile")
	for q in found:
		var nm := str(ItemDB.get_def(str(q.id)).get("name", "piece"))
		var price := int(q.get("price", 0))
		var can := GameState.money >= price
		var opts: Array = (["Pay %s and take it" % Palette.money_str(price)] if can else ["Come back for it (you're short)"]) + ["Tell her to keep it"]
		var i: int = await VN.ask("The %s, ticketed and certified. %s." % [nm, Palette.money_str(price)], opts, "june")
		if i == 0 and can and FV.june_collect(q):
			await VN.say("june", "Mind the box. It's older than you are.", "smile")
			Toast.show_toast("June's find: the %s, %s. In your stockroom." % [nm, Palette.money_str(price)], "good", "people", 4.0, "favour")
		elif i == 0:
			await VN.say("june", "I'll keep it till the week's out. After that it goes in my window, and my window doesn't wait.", "thinking")
		else:
			q["state"] = "lapsed"
			await VN.say("june", "Hmph. Then somebody with taste will have it.", "neutral")
	await VN.finish()
	return true

# ============================================================================================
# Marisol: preview day
# ============================================================================================
## The drive out and an hour round the house the day before a sale, then the pieces she'll hold (15% / 20%
## off the tag at Friend / Close, at her floor at Kindred). Returns the pieces you took home ([] if none;
## the time's spent either way once you've gone).
static func marisol_preview() -> Array:
	var pv := FV.preview_today()
	if pv.is_empty():
		return []
	var lv := FV.level("marisol")
	var ents: Array = FV.preview_stock(int(pv.sale_day))
	ents.sort_custom(func(a, b): return int(BL.known_value(a.inst).value) > int(BL.known_value(b.inst).value))
	GameState.advance_time(FV.PREVIEW_DRIVE)
	VN.begin()
	VN.set_bg("estate_house", 0.5)
	VN.show_char("marisol", "smile", "center")
	var hi: Array = [
		["Come in, come in. Mind the boxes, hon, the family's done the hard part. I'm just putting tickets on it.", "Doors open at nine tomorrow. Tonight it's just us and the tickets. Have a wander."],
		["You made it. Shoes on, the floors are older than the house. I've done the kitchen; the rest is still a mystery.", "Look at whatever you like. If you pick it up twice, I'm putting it in your van."],
		["Hon! Grab that end. No, the other end. Okay. Welcome to tomorrow's sale.", "Have a proper look. Open the drawers. Families always leave the best bit in a drawer."],
	]
	var pair: Array = hi[GameState.day % hi.size()]
	await VN.say("marisol", str(pair[0]), "smile")
	await VN.say("marisol", str(pair[1]), "laugh")
	await VN.finish()
	GameState.advance_time(FV.PREVIEW_MINS)
	var entries: Array = []
	for e in ents.slice(0, 12):
		var inst: Dictionary = e.inst
		var cond := "%s, %s" % [ItemDB.condition_label(inst).to_lower(), ItemDB.dirt_label(inst).to_lower()]
		entries.append({"inst": inst, "price": int(e.fav_price), "was": int(e.price), "note": "%s · %s" % [str(e.get("room", "")).capitalize(), cond], "e": e})
	var how: String = ["", "15% off the ticket", "20% off the ticket", "at the price she'd come down to"][clampi(lv, 0, 3)]
	var picks: Array = await FavourPick.open({"npc": "marisol", "cap": "Preview day · %s's sale · %s" % [Palette.weekday(int(pv.sale_day)), how],
		"title": "Pick %d to hold" % int(pv.picks) if int(pv.picks) > 1 else "Pick one to hold",
		"line": "Paid today, in your van tonight, off the floor tomorrow. The family pieces stay out for the sale; they've earned their morning.",
		"entries": entries, "max": int(pv.picks), "ok": "Hold these", "no": "Just looking"})
	var sel: Array = picks.map(func(p): return p.e)
	var got: Array = FV.preview_take(int(pv.sale_day), sel)
	if got.is_empty():
		Toast.show_toast("A wander round tomorrow's sale with Marisol. Nothing held.", "info", "people", 3.5, "favour")
	else:
		var names: Array = got.map(func(i): return str(ItemDB.get_def(str(i.id)).get("name", "piece")))
		Toast.show_toast("Marisol held the %s for you: in your stockroom." % " and the ".join(names), "good", "people", 4.5, "favour")
	return got

# ============================================================================================
# June: the finder
# ============================================================================================
## What June can look for, on a card; your picks become requests. True if any were placed.
static func june_request() -> bool:
	if GameState.flag("game_over") or FV.level("june") <= 0:
		return false
	if not FV.story_quiet():
		Toast.show_toast("June's busy today, like the rest of town. Ask her tomorrow.", "info", "people", 3.5)
		return false
	var free := FV.june_free()
	if free <= 0:
		Toast.show_toast("June's already looking for something for you.", "info", "people", 3.0)
		return false
	var opts := FV.june_options()
	if opts.is_empty():
		Toast.show_toast("Nothing to ask June for yet: start a set, or take a regular's request.", "info", "people", 4.0)
		return false
	var entries: Array = []
	for o in opts.slice(0, 18):
		var r := RandomNumberGenerator.new()
		r.seed = hash(str(o.id))
		var inst := ItemDB.make_instance(str(o.id), "antique", r, 0.2)
		if inst.is_empty():
			continue
		inst["authentic"] = true
		entries.append({"inst": inst, "price": FV.june_price(inst), "note": str(o.why), "id": str(o.id)})
	var days := int(FV.JUNE_DAYS[FV.level("june")])
	var picks: Array = await FavourPick.open({"npc": "june", "cap": "June's finder · about %d days" % days, "title": "What shall I look for?",
		"line": "Name it and I'll find it. What it's worth, and ten percent for my trouble: I'm a finder, not a charity. Larkspur, I don't hunt for anybody.",
		"entries": entries, "max": free, "ok": "Ask June", "no": "Not now", "pay": false})
	var n := 0
	for p in picks:
		if not FV.june_place(str(p.id)).is_empty():
			n += 1
			Toast.show_toast("June's looking for the %s. She'll ring when she has it, in about %d days." % [str(ItemDB.get_def(str(p.id)).get("name", "piece")), days], "good", "people", 4.0, "favour")
	return n > 0

# ============================================================================================
# Gus: a word before the sale
# ============================================================================================
## Gus's tip, said aside before the bidding (inside the auction's intro VN). Marks it given.
static func gus_tip(units: Array) -> Dictionary:
	if FV.level("gus") <= 0 or int(FV.ent("gus").get("tip_day", -1)) == GameState.day:
		return {}
	var tip := FV.gus_tip(units)
	if tip.is_empty():
		return {}
	FV.gus_tip_given(tip)
	VN.show_char("gus", "thinking", "right")
	await VN.say("", "Before the first door, Gus steps over and leans on the rope beside you, clipboard over his mouth.")
	if int(tip.i) < 0:
		await VN.say("gus", "Nothing's hiding today, friend. What you see is what you get. Bid on the doorway and not a dollar past it.", "neutral")
	elif (tip.get("labels", []) as Array).size() == 2:
		# level 1: narrowed to two doors; the reading's yours
		var lb: Array = tip.labels
		await VN.say("gus", "Unit %s or Unit %s. One of those two's got more in it than the doorway lets on. Which one, I couldn't rightly say. Reading doors is your half of the job." % [str(lb[0]), str(lb[1])], "smile")
	else:
		var what := str(tip.get("what", ""))
		var t := "Unit %s. The doorway's selling it short." % str(tip.label)
		if what != "":
			t += " There's %s at the back, boxed up proper. That's all I'm saying." % _a(what)
		else:
			t += " That's all I'm saying, and I didn't say it."
		await VN.say("gus", t, "smile")
	VN.show_char("gus", "smile", "right")
	return tip

## Gus at the wrap-up, about how his word turned out (results: the auction's per-unit {status, winner}).
## Returns [line, expression] or [] (no word today).
static func gus_after(results: Array) -> Array:
	var e := FV._e("gus")
	if FV.level("gus") <= 0 or int(e.get("tip_day", -1)) != GameState.day:
		return []
	var tp: Dictionary = e.get("tip", {})
	var i := int(tp.get("i", -1))
	var won_any := false
	for r in results:
		if typeof(r) == TYPE_DICTIONARY and str(r.get("status", "")) == "won":
			won_any = true
	if i < 0:
		if won_any:
			return ["Told you nothing was hiding. You bid on the doorways like I said? Good. That's how you sleep at night.", "smile"]
		return ["Nothing hiding, nothing bought, money still in your pocket. That's a good day too, friend. Don't let anybody tell you different.", "smile"]
	var r: Dictionary = results[i] if i < results.size() and typeof(results[i]) == TYPE_DICTIONARY else {}
	if str(r.get("status", "")) == "won" and str(r.get("winner", "")) == "you":
		return ["Well, now. How was the weather in the back of that one? Don't tell me. I like a mystery.", "laugh"]
	# (at level 1, the other door of the two)
	for k in FV.gus_nods():
		if int(k) != i and int(k) < results.size() and typeof(results[int(k)]) == TYPE_DICTIONARY and str(results[int(k)].get("status", "")) == "won":
			return ["You picked the other door, huh? Can't win 'em all. Tell you what, that's why I only said two.", "laugh"]
	if str(r.get("status", "")) == "lost":
		return ["Somebody else read the weather on that one. Happens. You set your number and you kept it. That's the job.", "neutral"]
	return ["You let it go by? Your call, partner. I only talk about the weather. The bidding's all yours.", "neutral"]

static func _a(what: String) -> String:
	var w := what.strip_edges()
	if w == "":
		return "something"
	# "glass & ceramics" reads "some good glass & ceramics"; one thing reads "a good clock"
	return "some good " + w

# ============================================================================================
# Vivian: a second opinion
# ============================================================================================
## Asks Vivian about a piece (the price sheet): her words in a toast. Returns FV.viv_opinion's result.
static func viv_look(inst: Dictionary) -> Dictionary:
	var why := FV.viv_block(inst)
	if why != "":
		Toast.show_toast(why, "info", "people", 3.5)
		return {}
	var res := FV.viv_opinion(inst)
	if res.is_empty():
		return {}
	Toast.show_toast("Vivian: “%s” (%d more this week)" % [str(res.line), FV.viv_left()], "info" if bool(res.get("copy", false)) else "good", "people", 6.5, "favour")
	return res
