extends "res://scenes/venues/place_room.gd"
## Rework step 20: Hartwell's, the auction house in the city, a late-game place (rules: autoload/hartwells.gd
## "HW"; scenes: data/story/rw20_hartwells.vn; host: Philippa "Pip" Hartwell, data/cast.json "pip").
## The saleroom (art/backgrounds/hartwells_saleroom.svg), Pip on the left, and on the right the room's card: the
## clock (the sale at two, the desk till half past four), and three things to do, each with what it costs in time
## and what it would do now (a 64 px+ card, greyed with the reason when it can't; a tap on a greyed card says
## why):
##   The catalogue (hw_catalogue.gd: view a lot, HW.VIEW_MIN; mark the ones you'll bid on; afterwards, how
##   the sale went), The consignment desk (hw_consign.gd, HW.consign: HW.DESK_MIN a piece, for the next sale),
##   Take your seat (the sale: hw_bid.gd for every lot you marked, the rest as the room has it, HW.sit_sale).
## The foot: what just happened, and what's on your account here (HW.record_line).
## Arrival: the drive (HW.TRAVEL unless Router.params.no_travel), waiting for the doors (HW.DOORS) if early;
## closed (no sale today, too late for the first lot, the night, not open to you yet): Pip's note on the door,
## back to the hub, no drive charged. Back: the drive home (HW.RETURN), then the hub.

const HW := preload("res://autoload/hartwells.gd")
const HWCatalogue := preload("res://scenes/venues/hartwells/hw_catalogue.gd")
const HWConsign := preload("res://scenes/venues/hartwells/hw_consign.gd")
const HWBid := preload("res://scenes/venues/hartwells/hw_bid.gd")
## the bid view while a lot's being sold (shots look at it)
var bid_view: Control

func _ready() -> void:
	rules = HW
	accent = Color("#2c3a5c")
	card = Vector2(560, 96)
	title_gap = 150.0
	line_y = 58.0
	_build_room(HW.BG, "pip")
	var v := _build_panel("HARTWELL & SONS, AUCTIONEERS  ·  EST. 1931", "The saleroom", Color("#2c3a5c"))
	_add_cards(v, ["catalogue", "desk", "seat"])
	_top = TopBar.make(self, "Hartwell's", _on_back)
	if not _drive_in("venue_hartwells", HW.DOORS):
		return
	HW.fix_catalogue(GameState.day)
	_settle_in()

func _card_info(k: String) -> Dictionary:
	var d := GameState.day
	match k:
		"catalogue":
			var lots := HW.catalogue(d)
			if HW.sale_done(d):
				var won := (HW.sale(d).won as Array).size()
				return {"title": "The catalogue", "cost": "free", "ok": true, "icon": "note",
					"line": "How the sale went: %s." % ("you won %d lot%s" % [won, "" if won == 1 else "s"] if won > 0 else "nothing came home with you this time")}
			var nv := (HW.sale(d).viewed as Array).size()
			var nm := (HW.sale(d).marks as Array).size()
			var stars := 0
			var lark := false
			for l in lots:
				if str(l.kind) == "star":
					stars += 1
				if str(l.kind) == "lark":
					lark = true
			var line := "%d lots%s, %d star lot%s. Viewed %d, marked %d to bid." % [lots.size(), " (one of them Rosalind's Larkspur)" if lark else "", stars, "" if stars == 1 else "s", nv, nm]
			return {"title": "The catalogue", "cost": "%d min a look" % HW.VIEW_MIN, "line": line, "ok": true, "icon": "note"}
		"desk":
			var nx := HW.consign_sale()
			var pend := HW.pending(nx).size()
			var any := false
			for it in HW.candidates():
				if HW.consign_reason(it) == "":
					any = true
					break
			var line2 := "Up to %d pieces for %s's sale (day %d): %d in so far. The house keeps %d%%." % [HW.CONSIGN_MAX, Palette.weekday(nx), nx, pend, int(HW.COMMISSION * 100)]
			var ok := any and pend < HW.CONSIGN_MAX and GameState.minute + HW.DESK_MIN <= HW.DESK_CLOSE and not _sale_running()
			if not HW.in_season(nx):
				line2 = "The next sale's day %d, after the season's end: nothing to consign for it." % nx
				ok = false
			elif pend >= HW.CONSIGN_MAX:
				line2 = "The next catalogue has your %d lots: that's the most from any one consignor." % HW.CONSIGN_MAX
			elif not any:
				line2 = "Nothing in your stock the desk would take today. Tap for why."
			elif GameState.minute + HW.DESK_MIN > HW.DESK_CLOSE:
				line2 = "The desk closes at half past four."
			elif GameState.minute < HW.SALE_AT and GameState.minute + HW.DESK_MIN > HW.SALE_AT:
				line2 = "The desk takes half an hour: you'd be late for your seat. After the sale, then."
				ok = false
			return {"title": "The consignment desk", "cost": "%d min a piece" % HW.DESK_MIN, "line": line2, "ok": ok, "icon": "tag"}
		"seat":
			var lots2 := HW.catalogue(d)
			var marks := (HW.sale(d).marks as Array).size()
			if HW.sale_done(d):
				return {"title": "Take your seat", "cost": "done", "ok": false, "icon": "people",
					"line": "The hammer's down for today. The desk's open till half past four; the next sale's %s." % HW.day_text(HW.next_sale(d + 1))}
			var mins := HW.LOT_MIN * lots2.size()
			var line3 := "The sale at two: %d lots, about %d minutes. You bid on the %d you marked; the rest sell without you." % [lots2.size(), mins, marks]
			if marks == 0:
				line3 = "The sale at two: %d lots, about %d minutes. Nothing marked: you'd just watch." % [lots2.size(), mins]
			return {"title": "Take your seat", "cost": "%d min" % mins, "line": line3, "ok": GameState.minute <= HW.SALE_AT, "icon": "people"}
	return {}

func _sale_running() -> bool:
	return bid_view != null and is_instance_valid(bid_view)

func _refuse(k: String) -> void:
	Toast.show_toast(_desk_why() if k == "desk" else str(_card_info(k).get("line", "")), "info", "info", 3.4)

## The desk's whole reason, on a tap (the card's line is short).
func _desk_why() -> String:
	var why := str(_card_info("desk").get("line", ""))
	for it in HW.candidates():
		var r := HW.consign_reason(it)
		if r != "":
			return "%s The %s: %s" % [why.trim_suffix(" Tap for why."), str(ItemDB.get_def(str(it.get("id", ""))).get("name", "piece")), r]
	return why

func _refresh() -> void:
	var m := GameState.minute
	if HW.sale_done():
		_clock_l.text = "Desk till 4:30" if m < HW.DESK_CLOSE else "Closing up"
	elif m < HW.SALE_AT:
		_clock_l.text = "The sale at 2  ·  %d min" % (HW.SALE_AT - m)
	else:
		_clock_l.text = "The sale's on"
	for k in _cards:
		(_cards[k] as Control).queue_redraw()
	var bits: Array = []
	if _last != "":
		bits.append(_last)
	var rl := HW.record_line()
	if rl != "":
		bits.append(rl)
	if bits.is_empty():
		bits.append("No reputation here and no favours: what you win is what you take home.")
	_foot_l.text = "\n".join(bits)
	if _top:
		_top.close_note = "Desk till 4:30" if HW.sale_done() else "Sale at 2 PM"
		_top.refresh()

# ---------------------------------------------------------------------------------------- talk
const HELLO := [
	"Good afternoon. Catalogue's on the table by the door, coffee's in the back for anyone who looks like they'll bid.",
	"You found us again. The bridge was kind, then.",
	"Viewing's open. Gloves for the silver, please; the furniture can take your fingerprints.",
	"Mrs. Kaur's already in the front row. She's been there since the doors opened.",
	"Look at everything twice. Bid on it once.",
]

func _arrive() -> void:
	busy = true
	_refresh()
	await get_tree().create_timer(0.35).timeout
	var d := HW.data()
	var f := GameState.flags
	f["hw_partner"] = 1 if HW.vivian_partner() else 0
	if not bool(d.get("toured", false)):
		d["toured"] = true
		await _play("first")
	else:
		await _say([HELLO[GameState.day % HELLO.size()]])
	var lark := HW.lark_lots(GameState.day)
	if not lark.is_empty() and not bool(f.get("hw_lark_seen_%d" % GameState.day, false)):
		f["hw_lark_seen_%d" % GameState.day] = true
		await _play("lark")
	elif HW.vivian_in(GameState.day) and not bool(d.get("viv_met", false)):
		d["viv_met"] = true
		await _play("vivian")
	if HW.panama_in() and not bool(d.get("panama_met", false)):
		d["panama_met"] = true
		await _play("panama")
	busy = false
	_refresh()

func _closed(why: String) -> void:
	busy = true
	_panel.visible = false
	await get_tree().create_timer(0.4).timeout
	var t := ""
	match why:
		"day":
			t = "A card on the door at Hartwell's: no sale today. The next is %s, viewing from half past twelve." % HW.day_text(HW.next_sale())
		"late":
			t = "You'd get to the city after two, and the doors close when the first lot's called. Next time, set off by half past twelve."
		"done":
			t = "The sale's over for today. The next is %s." % HW.day_text(HW.next_sale(GameState.day + 1))
		"night":
			t = "It's too late to drive to the city today."
		_:
			t = "Hartwell's is a city auction house. You've no catalogue from them yet."
	await _say([["", t, ""]])
	busy = false
	Router.goto("hub")

func _on_back() -> void:
	if busy or VN.active:
		return
	if not HW.sale_done() and GameState.minute <= HW.SALE_AT:
		var lark := HW.lark_lots(GameState.day)
		var msg := "The sale's at two. Leave now and everything sells without you."
		if not lark.is_empty():
			msg = "The sale's at two, and the Larkspur lot is in it. Leave now and it goes to Vivian Thorne."
		var yes: bool = await ConfirmDialog.ask("Leave before the sale?", msg, "Drive home", "Stay", "rose")
		if not yes:
			return
	if travelled and GameState.minutes_left_today() > 0:
		GameState.advance_time(mini(HW.RETURN, GameState.minutes_left_today()))
	GameState.autosave("hartwells")
	Router.goto("hub")

# ---------------------------------------------------------------------------------------- doing things
func _do(k: String) -> void:
	busy = true
	_refresh()
	match k:
		"catalogue":
			await HWCatalogue.open(GameState.day)
		"desk":
			await _desk()
		"seat":
			await _sale()
	busy = false
	_refresh()

func _desk() -> void:
	var r: Dictionary = await HWConsign.pick()
	if r.is_empty():
		return
	var it := GameState.get_item(str(r.uid))
	if it.is_empty():
		return
	var nm := str(ItemDB.get_def(str(it.get("id", ""))).get("name", "piece"))
	var res := HW.consign(it, float(r.get("k", 0.8)))
	if bool(res.get("copy", false)):
		GameState.flags["hw_copy_seen"] = int(GameState.flags.get("hw_copy_seen", 0)) + 1
		await _play("copy")
		_last = "Just now: the %s is a later copy. Back to you, marked a known copy; the specialist's fee %s." % [nm, Palette.money_str(int(res.get("fee", 0)))]
		return
	if not bool(res.get("ok", false)):
		Toast.show_toast(str(res.get("why", "")), "info", "info", 3.0)
		return
	await _say([["pip", "The %s. We'll say %s to %s in the catalogue%s. %s, lot to be numbered." % [nm, Palette.money_str(int(res.lo)), Palette.money_str(int(res.hi)),
		(", reserve %s" % Palette.money_str(int(res.reserve))) if int(res.reserve) > 0 else ", no reserve", Palette.weekday(int(res.sale))], "thinking"]])
	_last = "Just now: the %s consigned for day %d, estimate %s–%s, reserve %s." % [nm, int(res.sale), Palette.money_str(int(res.lo)), Palette.money_str(int(res.hi)),
		Palette.money_str(int(res.reserve)) if int(res.reserve) > 0 else "none"]

func _sale() -> void:
	var d := GameState.day
	if GameState.minute < HW.SALE_AT:
		GameState.advance_time(HW.SALE_AT - GameState.minute)
	_refresh()
	var played := {}
	var won_lark := false
	var lots := HW.catalogue(d)
	for lot in lots:
		if str(lot.kind) == "yours" or not HW.marked(lot):
			continue
		var res: Dictionary = await _bid(lot)
		if str(res.get("winner", "")) == "you":
			var got := HW.win(lot, int(res.price))
			if got.is_empty():
				Toast.show_toast("You couldn't cover it with the premium. Pip offers it to the underbidder.", "bad", "", 3.4)
				played[int(lot.n)] = HW.resolve(lot)
			else:
				played[int(lot.n)] = {"winner": "you", "hammer": int(res.price)}
				if str(lot.kind) == "lark":
					won_lark = true
		else:
			played[int(lot.n)] = {"winner": str(res.get("winner", "")), "hammer": int(res.get("price", 0))}
		_refresh()
	var rows := HW.sit_sale(d, played, lots)
	if won_lark:
		await _play("lark_won")
	var won := 0
	var spent := 0
	var sold := 0
	var net := 0
	for r in rows:
		if str(r.kind) == "yours":
			if str(r.winner) != "":
				sold += 1
				net += HW.net_for(int(r.hammer))
		elif str(r.winner) == "you":
			won += 1
			spent += HW.total_for(int(r.hammer))
	var bits: Array = []
	if won > 0:
		bits.append("won %d lot%s for %s all in" % [won, "" if won == 1 else "s", Palette.money_str(spent)])
	if sold > 0:
		bits.append("sold %d of yours, %s to you" % [sold, Palette.money_str(net)])
	_last = "The sale: %s." % (", ".join(bits) if not bits.is_empty() else "you watched it all go")
	_refresh()
	await HWCatalogue.open(d)
	GameState.autosave("hartwells_sale")

func _bid(lot: Dictionary) -> Dictionary:
	var v = HWBid.new()
	v.setup(lot)
	bid_view = v
	add_child(v)
	var res: Dictionary = await v.finished
	v.queue_free()
	bid_view = null
	return res
