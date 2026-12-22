extends RefCounted
## Rework step 4, round 2: re-tagging for this week's market.
##
## A tag the market set (`tag_auto`: Put out new stock / dragging an untagged piece out (BL.auto_tag),
## the price sheet's Market button, a Swapline listing posted at the suggestion) can follow the
## Gazette each Monday in one tap. A tag you set by hand is yours and stays put, but if it's on show
## (or listed) in a category that's moved this week or last, and it's now well over or under this
## week's market, it's listed so you can fix it with one tap each.
##   const Retag := preload("res://scenes/booth/retag.gd")
##   Retag.plan() -> {auto: [row], hand: [row]}
##        row = {uid, name, id, where: "booth"|"stock"|"swapline", from, to, heat: "up"|"down"|""}
##   Retag.apply(row)       one piece to its week's tag (it becomes a market tag)
##   Retag.apply_auto()     every market tag at once; returns how many moved
## The hub's Monday Gazette card (trend_card.gd) offers it; retag_sheet.gd is the sheet.

const BL := preload("res://scenes/booth/booth_logic.gd")
const SA := preload("res://scenes/booth/stock_age.gd")
const SW := preload("res://scenes/booth/swapline_market.gd")
const MT := preload("res://scenes/hub/market_trends.gd")

## A hand-set tag this far over / under this week's market (on show or listed) gets a row.
const OVER := 1.15
const UNDER := 0.87
## ...and at least this many dollars out (a $5 mug isn't worth a row).
const MIN_GAP := 4

## The tag a piece would get this week: Swapline's suggestion for a listing, the auto tag otherwise.
static func week_tag(it: Dictionary, listing: Dictionary = {}) -> int:
	if not listing.is_empty():
		return SW.suggested(it)
	return BL.default_ask(it)

## The categories whose prices moved this Monday: this week's hot and cold, and last week's.
static func moved_cats() -> Dictionary:
	var out := {}
	var cur := MT.current()
	if cur.is_empty():
		return out
	for t in [cur, MT.week_trend(int(cur.week) - 1)]:
		if not (t as Dictionary).is_empty():
			out[str(t.up)] = true
			out[str(t.down)] = true
	return out

static func plan() -> Dictionary:
	var auto: Array = []
	var hand: Array = []
	var moved := moved_cats()
	for it in GameState.inventory:
		var uid := str(it.get("uid", ""))
		if uid == "" or not MT.applies(it) or BL.on_bench(uid):
			continue
		var l: Dictionary = SW.listing_for(uid)
		var where := "swapline" if not l.is_empty() else ("booth" if BL.slot_of(uid) >= 0 else "stock")
		var from := int(l.price) if not l.is_empty() else int(it.get("ask_price", 0))
		if from <= 0:
			continue   # untagged: it gets this week's tag when it goes out
		var to := week_tag(it, l)
		if to == from:
			continue
		var is_auto: bool = bool(l.get("auto", false)) if not l.is_empty() else bool(it.get("tag_auto", false))
		var row := {"uid": uid, "id": str(it.get("id", "")), "name": ItemDB.display_name(it), "where": where,
			"from": from, "to": to, "heat": MT.heat(it)}
		if is_auto:
			auto.append(row)
		elif where != "stock" and moved.has(MT.cat_of(it)):
			var r := float(from) / float(maxi(1, to))
			if (r > OVER or r < UNDER) and absi(to - from) >= MIN_GAP:
				row["off"] = "over" if r > OVER else "under"
				hand.append(row)
	# the biggest gaps first
	hand.sort_custom(func(a, b): return absi(int(a.to) - int(a.from)) > absi(int(b.to) - int(b.from)))
	auto.sort_custom(func(a, b): return absi(int(a.to) - int(a.from)) > absi(int(b.to) - int(b.from)))
	return {"auto": auto, "hand": hand}

## How many tags the one-tap re-tag would move (the Gazette card's button).
static func auto_count() -> int:
	return (plan().auto as Array).size()

## Moves one piece to this week's tag; from then on it's a market tag (it follows next Monday too).
static func apply(row: Dictionary) -> bool:
	var it: Dictionary = GameState.get_item(str(row.get("uid", "")))
	if it.is_empty():
		return false
	var l: Dictionary = SW.listing_for(str(it.uid))
	var to := week_tag(it, l)
	if not l.is_empty():
		var was := int(l.price)
		SW.reprice(l, to, true)
		SA.note_retag(it, was, to)
	else:
		var was2 := BL.piece_ask(it)
		it["ask_price"] = to
		it["tag_auto"] = true
		SA.note_retag(it, was2, to)
	return true

static func apply_auto() -> int:
	var n := 0
	for row in plan().auto:
		if apply(row):
			n += 1
	if n > 0:
		GameState.inventory_changed.emit()
	return n
