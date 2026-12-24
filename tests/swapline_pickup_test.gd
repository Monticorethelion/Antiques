extends "res://tests/lib/visits.gd"
## At a Swapline seller's place.
## Run: tools/test.sh tests/swapline_pickup_test.gd

const Pickup := preload("res://scenes/venues/online/swap_pickup.gd")

func run() -> void:
	day(12, 600, 3)
	GameState.flags["p6_swap"] = {"intro": true}
	await goto("venue_online")
	var s = scene()
	await until("Swapline", func(): return not s._busy)
	await _ask_once()
	Engine.time_scale = 1.0

## Out at an honest seller's place, with a price agreed.
func _at(kind := "porch", condition := 90) -> Control:
	var l: Dictionary = scene().listings.filter(func(x): return str(x.persona) == "savvy")[0]
	l.place_kind = kind
	l.inst.condition = condition
	var p = Pickup.new()
	p.setup(l, {"agreed": 200, "deposit": 0, "status": "agreed", "msgs": []})
	scene().add_child(p)
	return p

func _talk(p, what: String, ready: Callable) -> void:
	for i in 600:
		if ready.call():
			return
		if p._waiting:
			p._advance.emit()
		await wait(0.05)
	check(false, "waited too long for " + what)

## A crack is worth money off once, however often you look the piece over.
func _ask_once() -> void:
	var p = _at("porch", 40)
	await _look(p)
	p._ins.check(p._ins.spots[0])
	await _talk(p, "the first ring", func(): return find_button("Ask for less", p) != null)
	find_button("Ask for less", p).pressed.emit()
	await wait(0.3)
	var price: int = p.price
	check(price < 200, "money off for the crack: $%d" % price)
	find_button("Pay", p._ins).pressed.emit()   # with $3 on you
	await _look(p)
	p._ins.check(p._ins.spots[0])
	await _talk(p, "the first ring again", func(): return find_button("Pay", p._ins) != null)
	eq(find_button("Ask for less", p), null, "the same crack again: nothing more to ask for")
	eq(p.price, price, "...and the price stands")
	p.queue_free()

func _look(p) -> void:
	await _talk(p, "the choices", func(): return p._ins == null and p._choices.get_child_count() == 3)
	await wait(0.3)
	p._chosen.emit(0)
	await _talk(p, "the mat", func(): return p._ins != null)
	await wait(0.5)
