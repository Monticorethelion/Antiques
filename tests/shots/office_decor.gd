extends "res://tools/shot_script_base.gd"
## Every office decoration in its spot, at 1280 wide and at phone width, empty room first.

const ROUNDS := [
	{},
	{"wall_left": "travel_poster", "shelf_top": "magpie_figure", "window_sill": "geranium", "desk_left": "radio", "floor_right": "fern"},
	{"wall_left": "cuckoo_clock", "shelf_top": "ship_bottle", "window_sill": "sun_bottles", "desk_left": "percolator", "floor_right": "floor_lamp"},
	{"wall_left": "tool_rack", "shelf_top": "brass_bell", "window_sill": "geranium", "desk_left": "magnifier_lamp", "floor_right": "armchair"},
	{"wall_left": "travel_poster", "shelf_top": "ship_bottle", "window_sill": "sun_bottles", "desk_left": "radio", "floor_right": "gramophone"},
]

func run() -> void:
	GameState.load_preset("rich")
	GameState.set_flag("office_intro_done")
	for sz in [Vector2i(1280, 720), Vector2i(1600, 720), Vector2i(1680, 720), Vector2i(1280, 960), Vector2i(1280, 1153)]:
		tree.root.size = sz
		await wait(0.3)
		GameState.minute = 720
		GameState.decor = {}
		await goto("office")
		await wait(0.6)
		var sc = scene()
		for i in ROUNDS.size():
			if sz.x == 1680 or sz.y == 960:
				if i not in [1, 3]:
					continue
			_dress(i)
			await wait(0.5)
			await shot("%dx%d_%d" % [sz.x, sz.y, i])
			_check_room(sc)
		if sz.x != 1600:
			continue
		sc._set_editing(true)
		await wait(0.3)
		await shot("%d_decorating" % sz.x)
		sc._set_editing(false)
		for m in [1110, 1260]:
			GameState.minute = m
			GameState.time_changed.emit(GameState.day, GameState.minute)
			for i in [1, 2, 3]:
				_dress(i)
				await wait(0.4)
				await shot("%d_at_%d_%d" % [sz.x, m, i])

func _dress(i: int) -> void:
	GameState.decor = (ROUNDS[i] as Dictionary).duplicate()
	GameState.decor_changed.emit()

## Every piece's foot is on its surface, inside its tap area and on screen, and clear of the top bar.
func _check_room(sc) -> void:
	var view: Rect2 = sc.get_viewport().get_visible_rect()
	for s in sc._pieces:
		var p: TextureRect = sc._pieces[s]
		var slot: Dictionary = sc.SLOTS[s]
		var id := str(GameState.decor[s])
		if slot.on != "wall":
			var d := GameState.decor_def(id)
			check(d.has("stand"), "%s says where it stands" % id)
			var foot: float = p.position.y + float(d.stand[2]) * sc._art_scale(p)
			check(absf(foot - slot.at.y) < 0.6, "%s stands on its surface" % id)
		var r: Rect2 = p.get_global_rect()
		check(r.position.y >= 78.0 and r.end.y <= view.end.y and r.position.x >= 0.0 and r.end.x <= view.end.x, "%s is wholly on screen, below the top bar %s" % [id, r])
		check((slot.hit as Rect2).grow(14).encloses(Rect2(p.position, p.size)), "%s fits its spot %s" % [id, Rect2(p.position, p.size)])
