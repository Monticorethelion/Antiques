extends "res://tools/shot_script_base.gd"
## A real shift with a guest on their way who finds nothing to buy: they come in, say who sent them, and aren't lumped
## in with the lookers. Also: something only being tried on is taken down when the booth opens.

const BL := preload("res://scenes/booth/booth_logic.gd")
const WD := preload("res://scenes/booth/word.gd")
const STY := preload("res://scenes/booth/booth_style.gd")

func run() -> void:
	tree.root.size = Vector2i(1560, 720)
	await wait(0.2)
	GameState.load_preset("midgame")
	BL.ensure_booth()
	WD.data()["due"] = [{"day": GameState.day, "slot": "walkin_f", "from": "Theo", "rel": "coworker", "cat": "glass_ceramics", "styles": ["floral"]}]
	await goto("booth")
	await wait(1.0)
	for m in tree.get_nodes_in_group("patina_modal"):
		m.close("")
	await wait(0.4)
	var b = scene()
	b.open_panel("dress")
	await wait(0.3)
	b.dress_panel.wanted = "wall:gingham"
	STY.preview["wall"] = "gingham"
	b.start_shift(["walkin_f"])
	await wait(0.2)
	print("WS preview after opening: ", STY.preview, " wanted '", b.dress_panel.wanted, "'")
	print("WS preset guest not marked, so arrive(): ", WD.arrive(GameState.day, []))
	print("WS preview result: ", b._preview("walkin_f"))
	for i in 40:
		await wait(0.5)
		if VN.active:
			await wait(1.0)
			await shot("vn_%d" % i)
			await tap(Vector2(780, 640))
		if tree.get_nodes_in_group("patina_modal").size() > 0:
			await wait(1.0)
			await shot("modal")
			break
	print("WS report ", b.report)
