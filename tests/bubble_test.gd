extends "res://tests/settings_everywhere_test.gd"
## Every line said in a paper bubble at a sale: the bubble stays on screen and off its own pointer.

const EData := preload("res://scenes/venues/estate/estate_data.gd")
const AData := preload("res://scenes/venues/auction/auction_data.gd")
const Uncover := preload("res://scenes/venues/auction/uncover_view.gd")

var _seen := {}   # who -> the most rows, and the lines that don't fit

func run() -> void:
	GameState.autosave_enabled = false
	await _marisol()
	await _auction_bubbles()
	_tell()
	print("bubbles: every section ran (%d failures)" % failures)

## `right`: what stands beside it; `low`: how far down the pointer may reach (a hat, a headscarf).
func _fits(b, who: String, right := 1280.0, low := 720.0) -> void:
	var r: Rect2 = b._rect
	var rows: int = b._lines.size()
	if not _seen.has(who):
		_seen[who] = {"rows": 0, "over": [], "off": []}
	_seen[who].rows = maxi(_seen[who].rows, rows)
	if r.end.y > b.tip.y - 10.0 or b.tip.y > low:
		_seen[who].over.append("%d rows to %d, the pointer's tip at %d: %s" % [rows, r.end.y, b.tip.y, b.text])
	if r.position.x < 0.0 or r.end.x > right or r.position.y < 78.0:
		_seen[who].off.append("%s: %s" % [str(r), b.text])

func _tell() -> void:
	for who in _seen:
		var d: Dictionary = _seen[who]
		print("%s: up to %d rows" % [who, d.rows])
		check(d.over.is_empty(), "%s: %d lines cover their own pointer, like %s" % [who, d.over.size(), d.over.slice(0, 1)])
		check(d.off.is_empty(), "%s: %d lines are out of place, like %s" % [who, d.off.size(), d.off.slice(0, 1)])

func _marisol() -> void:
	await _fresh()
	GameState.force_open("estate")
	await goto("venue_estate", {"no_travel": true})
	await settle(func(): return scene()._browsing)
	var s = scene()
	s.snatch_enabled = false
	s._put_in_basket(s._free_entries()[0])
	s.checkout()
	await wait(0.4)
	var hv: Node = s.haggle
	var names: Array = ItemDB.defs.keys().map(func(id): return str(ItemDB.get_def(str(id)).get("name", "")))
	names.sort_custom(func(a, b): return a.length() > b.length())
	var whos := []
	for d in range(1, 40):
		whos.append(str(EData.family_for_day(d).first))
	whos.sort_custom(func(a, b): return a.length() > b.length())
	for kind in EData.LINES:
		for l in EData.LINES[kind]:
			for nm in names.slice(0, 25):
				var t: String = str(l).replace("{piece}", nm).replace("{story}", whos[0] + " loved it.").replace("{n}", "6").replace("{amt}", "$1,480").replace("%s", "$1,480")
				hv._say(("You're taking a few, so I'll knock a little off. " if kind == "counter" else "") + t)
				_fits(hv._bubble, "Marisol", 520.0, 262.0)   # (the checkout card starts there)

func _auction_bubbles() -> void:
	await _fresh()
	GameState.force_open("auction")
	await goto("venue_auction", {"no_travel": true})
	await settle(func(): return scene().current_view != null)
	var s = scene()
	s._bid_current([])
	await wait(0.4)
	var bv = s.current_view
	for i in 60:
		bv.rng.seed = i
		bv._gus_say(AData.gus_call(bv.rng, 1250, 1300, "Dolores"))
		_fits(bv._gus_bubble, "Gus", 1280.0, 230.0)
		bv._gus_say(AData.gus_open(bv.rng, 1250))
		_fits(bv._gus_bubble, "Gus", 1280.0, 230.0)
	for id in bv.busts:
		for kind in AData.BANTER[id]:
			for l in AData.BANTER[id][kind]:
				bv._rival_says(id, l)
				_fits(bv._bubbles[id], id)
	s._uncover_current(100)
	await wait(0.4)
	for l in Uncover.GUS_STANDOUT + Uncover.GUS_DEEPER + Uncover.VIV_STANDOUT + Uncover.GUS_TREASURE + Uncover.VIV_TREASURE:
		s.current_view._say("gus", str(l).replace("%s", "$1,250"), 1.0)
		_fits(s.current_view._bubble, "at the unit")
