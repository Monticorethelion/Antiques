extends "res://tools/test_base.gd"
## However a haggle ends in a sale, the line under the piece shows the price agreed and what it clears.
## Run: tools/test.sh tests/haggle_end_test.gd

const BL := preload("res://scenes/booth/booth_logic.gd")
const HaggleView := preload("res://scenes/booth/haggle_view.gd")
const PAID := 15

func run() -> void:
	GameState.load_preset("midgame")
	GameState.autosave_enabled = false
	BL.register_cast()
	Engine.time_scale = 8.0
	for c in ["mine", "theirs", "less", "final", "instant", "loss", "declined", "walked"]:
		var it: Dictionary = GameState.get_item(str(BL.booth_uids()[0]))
		it["paid"] = 80 if c == "loss" else PAID
		var r := RandomNumberGenerator.new()
		r.seed = 3
		var neg: Dictionary = BL.neg_start("walt", it, 60, r)
		neg.merge({"ask": 60, "offer": 41, "max": 55, "patience": 1, "min_rounds": 0, "state": {"final": "final", "instant": "instant"}.get(c, "open")}, true)
		var v = HaggleView.new()
		v.setup("walt", it, neg, 5)
		tree.root.add_child(v)
		await _till(v, func(): return not v.busy and v.history.size() > 0)
		if c in ["mine", "less", "walked", "loss"]:
			v.counter = {"mine": 46, "less": 38, "walked": 400, "loss": 46}[c]
			if c == "walked":
				neg.mood = 0.0
			v._on_counter()
		elif c == "declined":
			v._on_walk()
		else:
			v._on_accept()
		await _till(v, func(): return v._done)
		var price: int = {"mine": 46, "less": 38, "theirs": 41, "final": 41, "instant": 60, "loss": 46}.get(c, 0)
		eq(int(v._result.price), price, c + ": the price")
		if price > 0:
			var d := price - int(it.paid)
			eq(v._paid_l.text, "You paid $%d  ·  $%d %s$%d" % [it.paid, price, "clears +" if d >= 0 else "would LOSE ", absi(d)], c)
		v.queue_free()
		await frames(2)
	Engine.time_scale = 1.0

func _till(v, ready: Callable) -> void:
	for i in 2000:
		if ready.call():
			return
		v._box.finish()
		v._tapped = true
		await frames(1)
	check(false, "waited too long")
