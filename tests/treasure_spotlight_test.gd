extends "res://tools/test_base.gd"
## The auction's dig: every treasure gets the light to itself, with its name and its price counted up in full,
## however quickly the next one is opened; and the dig goes on after.
## Run: tools/test.sh tests/treasure_spotlight_test.gd

const Uncover := preload("res://scenes/venues/auction/uncover_view.gd")
const AData := preload("res://scenes/venues/auction/auction_data.gd")

var uv
var turns: Array = []      # uids in the order they had the light
var full := {}             # uid -> its card stood there, whole, with the whole price
var _layer: CanvasLayer

func run() -> void:
	GameState.load_preset("midgame")
	GameState.autosave_enabled = false
	Engine.time_scale = 6.0
	# two in one box, and a third opened meanwhile
	var three := _dig()
	uv._on_opened(uv.objs[0], three.slice(0, 2))
	await wait(1.0)
	uv._on_opened(uv.objs[1], three.slice(2))
	await _over("one box and a tap")
	_each("one box and a tap", three)
	# opened by a tap, then the rest of the layer ripped through
	three = _dig()
	uv._on_opened(uv.objs[0], three.slice(0, 1))
	uv._on_opened(uv.objs[1], three.slice(1))
	uv.open_all()
	await _over("ripped through")
	_each("ripped through", three)
	check(uv._deep_btn.visible or uv._load_btn.visible, "the way on is there")
	# gone while one has the light and two wait
	three = _dig()
	uv._on_opened(uv.objs[0], three)
	await wait(2.0)
	uv.queue_free()
	uv = null
	await wait(12.0)
	Engine.time_scale = 1.0
	print("treasure_spotlight_test done, failures=", failures)

## A fresh dig, and three of its finds made into treasures (taken out of their boxes).
func _dig() -> Array:
	if _layer:
		_layer.queue_free()
	_layer = CanvasLayer.new()
	tree.root.add_child(_layer)
	var unit: Dictionary = AData.make_day(12).units[0]
	var three: Array = unit.items.slice(0, 3)
	for it in unit.items:
		it["standout"] = false
	for o in unit.objects:
		o["items"] = (o.get("items", []) as Array).filter(func(i): return int(i) > 2)
	uv = Uncover.new()
	uv.setup(unit, 300, false)
	for i in 3:
		three[i]["standout"] = true
		uv.gut[str(three[i].uid)] = 300 + i
	_layer.add_child(uv)
	turns.clear()
	full.clear()
	return three

func _over(what: String) -> void:
	for i in 20000:
		if uv._spot.has("inst"):
			var u := str(uv._spot.inst.uid)
			if turns.is_empty() or turns[-1] != u:
				turns.append(u)
			if uv._spot.a > 0.99 and int(uv._spot.shown) == uv.gut[u] and uv._dimmer.color.a > 0.7:
				full[u] = true
		if uv._pending == 0 and not uv._slowmo and not uv._busy:
			await wait(1.0)
			eq(uv._dimmer.color.a, 0.0, what + ": the light's back on")
			return
		await frames(1)
	check(false, what + ": it hangs")

func _each(what: String, three: Array) -> void:
	var want: Array = three.map(func(it): return str(it.uid))
	eq(turns.filter(func(u): return want.has(u)), want, what + ": one turn each, in order")
	for u in want:
		check(full.has(u), "%s: %s with its whole price" % [what, u])
	for it in three:
		eq(uv.found.count(it), 1, what + ": in the tray")
