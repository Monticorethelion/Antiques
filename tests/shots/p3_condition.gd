extends "res://tools/shot_script_base.gd"
## P3: condition / dirt presentation layer (ItemDB.make_art / condition.gdshader): the same
## piece in four states, every material style, the Larkspur vase as found vs after the bench.

var layer: CanvasLayer

func _bg(root: Control) -> void:
	var bg := ColorRect.new()
	bg.color = Color("#efe3c8")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)

func _fresh() -> Control:
	if layer:
		layer.queue_free()
	layer = CanvasLayer.new()
	layer.layer = 50
	tree.root.add_child(layer)
	var root := Control.new()
	root.size = Vector2(1280, 720)
	layer.add_child(root)
	_bg(root)
	return root

func _label(t: String, size: int, col := Color("#3b2a20"), font: Font = null) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", font if font else Palette.font_hand)
	l.add_theme_font_size_override("font_size", size + 4)
	l.add_theme_constant_override("line_spacing", -4)
	l.add_theme_color_override("font_color", col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

func run() -> void:
	GameState.load_preset("midgame")
	await wait(0.5)
	# --- condition / dirt presentation layer: same piece, four states ----------------------------
	var states := [
		{"t": "Filthy & broken", "condition": 18, "dirt": 95},
		{"t": "Grimy & worn", "condition": 48, "dirt": 62},
		{"t": "Dusty, good", "condition": 78, "dirt": 22},
		{"t": "Cleaned & repaired", "condition": 100, "dirt": 0},
	]
	var cond_sets := [["larkspur_teapot", "typewriter", "postcard_mill", "chore_jacket"], ["larkspur_vase", "pocket_watch", "river_landscape", "tube_radio"],
		["mahogany_secretary", "tin_robot", "enamel_coffee_pot", "marguerite_brooch"],
		["crestline_oil_sign", "merriweather_vol2", "duck_decoy", "hollis_bluebird_teacup"]]
	for cs in cond_sets.size():
		var root5 := _fresh()
		for si in states.size():
			var hl := _label(states[si].t, 18)
			hl.position = Vector2(170 + si * 276, 4)
			hl.size = Vector2(260, 28)
			root5.add_child(hl)
		for ri in cond_sets[cs].size():
			var id5: String = cond_sets[cs][ri]
			var nl := _label(str(ItemDB.get_def(id5).name), 15)
			nl.position = Vector2(4, 40 + ri * 170 + 60)
			nl.size = Vector2(160, 60)
			root5.add_child(nl)
			for si in states.size():
				var inst5 := {"uid": "shot_%s_%d" % [id5, si], "id": id5, "condition": states[si].condition, "dirt": states[si].dirt}
				var tr5 := ItemDB.make_art(inst5, 168)
				tr5.position = Vector2(220 + si * 276, 36 + ri * 170)
				tr5.custom_minimum_size = Vector2(168, 168)
				tr5.size = Vector2(168, 168)
				root5.add_child(tr5)
		await wait(0.6)
		await shot("condition_states_%d" % (cs + 1))
	# a big close-up of the dirty vs clean Larkspur vase
	var root6 := _fresh()
	for k in 2:
		var inst6 := {"uid": "shot_vase", "id": "larkspur_vase", "condition": 30 if k == 0 else 100, "dirt": 88 if k == 0 else 0}
		var tr6 := ItemDB.make_art(inst6, 512)
		tr6.position = Vector2(64 + k * 640, 30)
		tr6.custom_minimum_size = Vector2(540, 540)
		tr6.size = Vector2(540, 540)
		root6.add_child(tr6)
		var l6 := _label("As found: %s, %s" % [ItemDB.condition_label(inst6), ItemDB.dirt_label(inst6)] if k == 0 else "After the bench: %s, %s" % [ItemDB.condition_label(inst6), ItemDB.dirt_label(inst6)], 20)
		l6.position = Vector2(20 + k * 640, 610)
		l6.size = Vector2(600, 60)
		root6.add_child(l6)
	await wait(0.8)
	await shot("condition_vase_before_after")
	layer.queue_free()
