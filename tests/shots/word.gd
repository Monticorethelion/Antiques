extends "res://tools/shot_script_base.gd"
## Word of mouth: the lookers' slip, "Not for me, but...", the guest's hello, the shift report, and the looks sheet.

const BL := preload("res://scenes/booth/booth_logic.gd")
const WD := preload("res://scenes/booth/word.gd")
const KF := preload("res://scenes/booth/known_for.gd")

func run() -> void:
	tree.root.size = Vector2i(1560, 720)
	await wait(0.2)
	GameState.load_preset("midgame")
	BL.ensure_booth()
	KF.data().lv["toys"] = 0.5
	await goto("booth")
	await wait(1.0)
	for m in tree.get_nodes_in_group("patina_modal"):
		m.close("")
	await wait(0.4)
	Toast.clear_all(true)
	var b = scene()
	var e := {"day": GameState.day + 2, "slot": "walkin_f", "from": "Theo", "rel": "grandma", "cat": "glass_ceramics", "styles": ["floral"], "cid": "walkin_d"}
	var slip = b._lookers_slip(["walkin_d", "walkin_c"], "Two folks just browsed", "Theo: \"I'm not much for glass and china, but my grandma is. Pretty booth.\"", "walkin_d")
	slip.z_index = 50
	b.fx_layer.add_child(slip)
	await wait(0.8)
	await shot("slip")
	if is_instance_valid(slip):
		slip.queue_free()
	var m = load("res://scenes/booth/shift_report.gd").new()
	m.report = {"start": 600, "end": 720, "sales": [], "visitors": ["walkin_d", "walkin_c"], "new_regulars": [], "requests": [], "fulfilled": [], "word": [e], "walkouts": 0, "money0": GameState.money, "appeal": 60, "day": GameState.day}
	m.set_meta("r", m.report)
	PModal.root_add(m)
	await wait(1.6)
	await shot("report")
	for x in tree.get_nodes_in_group("patina_modal"):
		x.queue_free()
	await wait(0.4)
	for w in [1280, 1560]:
		tree.root.size = Vector2i(w, 720)
		await wait(0.3)
		var m2 = load("res://scenes/booth/shift_report.gd").new()
		m2.report = m.get_meta("r").duplicate()
		m2.report["word"] = [e, {"from": "Mabel", "rel": "granddaughter", "cat": "toys"}]
		PModal.root_add(m2)
		await wait(1.4)
		await shot("report_%d" % w)
		m2.queue_free()
		await wait(0.3)
	var s = load("res://scenes/booth/looks_sheet.gd").new()
	PModal.root_add(s)
	await wait(0.8)
	await shot("sheet")
