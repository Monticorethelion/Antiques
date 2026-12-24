extends "res://tests/lib/visits.gd"
## A piece of yours that comes home unsold from Hartwell's is back in your stock, and isn't counted as bought again.
## Run: tools/test.sh tests/hartwells_unsold_test.gd

const HW := preload("res://autoload/hartwells.gd")

func run() -> void:
	await _comes_home("under its reserve", func():
		HW.data().cons[0].reserve = 99999
		GameState.day = int(HW.data().cons[0].sale)
		HW.settle(GameState.day))
	await _comes_home("at the season's end", func():
		GameState.flags["season_over"] = true
		HW.night())
	Engine.time_scale = 1.0

func _comes_home(what: String, how: Callable) -> void:
	day(60)
	GameState.hartwells = {}
	HW.open_now()
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var inst := ItemDB.make_instance("mahogany_secretary", "antique", r, 0.3)
	inst.merge({"authentic": true, "condition": 85, "paid": 120, "source": "antique"}, true)
	GameState.add_item(inst)
	var books := [int(GameState.stats.bought_count), GameState.acquired_log.size()]
	var c := HW.consign(inst, 1.0, false)
	check(bool(c.ok), what + ": Pip takes it: " + str(c))
	check(GameState.get_item(str(inst.uid)).is_empty(), what + ": it's at the saleroom")
	how.call()
	check(not GameState.get_item(str(inst.uid)).is_empty(), what + ": it's back in your stock")
	check(HW.data().cons.is_empty(), what + ": ...and off Pip's desk")
	eq([int(GameState.stats.bought_count), GameState.acquired_log.size()], books, what + ": not bought a second time")
