extends "res://tools/shot_script_base.gd"
## P8: the office — decor (placed pieces, edit mode, picker, buying), perk tree (both tabs, buying),
## the ledger board, and the first-visit intro.

func _close_modals() -> void:
	for m in tree.get_nodes_in_group("patina_modal"):
		if m.has_method("close"):
			m.close(null)
	await wait(0.45)

func run() -> void:
	# first visit with the intro (new game)
	GameState.load_preset("new")
	GameState.minute = 600
	await goto("office")
	await wait(1.4)
	await shot("office_first_visit_dot")
	VN.close()
	await wait(0.6)
	await shot("office_empty_newgame")
	# midgame: fern + radio placed
	GameState.load_preset("midgame")
	GameState.set_flag("office_intro_done")
	await goto("office")
	await wait(0.6)
	await shot("office_midgame")
	press_button("Decorate")
	await wait(0.5)
	await shot("office_decorate_mode")
	# open the wall slot picker
	await tap(Vector2(412, 176))
	await wait(0.8)
	await shot("decor_picker_wall")
	press_button("Buy $120")
	await wait(1.0)
	await shot("bought_poster")
	# the window sill
	await tap(Vector2(936, 300))
	await wait(0.8)
	await shot("decor_picker_sill")
	press_button("Buy $60")
	await wait(0.8)
	await wait(2.4)
	await tap(Vector2(1182, 250))
	await wait(0.7)
	press_button("Buy $95")
	await wait(0.8)
	press_button("Decorate")
	await wait(0.5)
	GameState.minute = 1110
	GameState.time_changed.emit(GameState.day, GameState.minute)
	await wait(0.4)
	await shot("office_decorated_evening")
	await wait(2.6)
	# perks
	press_button("Perks")
	await wait(0.9)
	await shot("perks_skills")
	press_button("Learn")
	await wait(0.6)
	await shot("perks_bought_keen_eye")
	var pt = null
	for m in tree.get_nodes_in_group("patina_modal"):
		if m.has_method("_set_tab"):
			pt = m
	if pt:
		pt.sel = "people_person"
		pt._refresh()
		await wait(0.3)
		await shot("perks_locked_detail")
		pt._set_tab("specialties")
		await wait(0.5)
		await shot("perks_specialties")
	await _close_modals()
	press_button("Ledger")
	await wait(0.9)
	await shot("ledger_board")
	await _close_modals()
	# rich preset: a fully decorated office
	GameState.load_preset("rich")
	GameState.set_flag("office_intro_done")
	GameState.decor_owned.append_array(["armchair", "gramophone", "cuckoo_clock", "tool_rack", "geranium", "sun_bottles", "magnifier_lamp", "ship_bottle"])
	GameState.decor = {"floor_right": "gramophone", "desk_left": "magnifier_lamp", "wall_left": "cuckoo_clock", "shelf_top": "ship_bottle", "window_sill": "geranium"}
	GameState.minute = 1235
	await goto("office")
	await wait(0.6)
	await tap(Vector2(1166, 560))
	await wait(1.0)
	await shot("office_rich_gramophone_playing")
	GameState.decor = {"floor_right": "armchair", "desk_left": "percolator", "wall_left": "tool_rack", "shelf_top": "brass_bell", "window_sill": "sun_bottles"}
	GameState.decor_changed.emit()
	await wait(0.5)
	await shot("office_rich_alt_layout")
	GameState.decor = {"floor_right": "floor_lamp", "desk_left": "radio", "wall_left": "travel_poster", "shelf_top": "magpie_figure", "window_sill": "sun_bottles"}
	GameState.decor_changed.emit()
	await wait(0.5)
	await shot("office_rich_lamp_layout")
	await tap(Vector2(1166, 500))
	await wait(0.4)
	await shot("lamp_toggled_off")
	check(GameState.decor_bonus("early_start") >= 0.0, "decor bonus readable")
