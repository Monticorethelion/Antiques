extends "res://tools/shot_script_base.gd"
## P6 Swapline: the seller line-up. Each persona has three looks (picked by first name), so two sellers of
## the same kind don't share a face. One row per persona: the three busts, plus their round chat avatars.

const Bust := preload("res://scenes/venues/online/seller_bust.gd")
const SData := preload("res://scenes/venues/online/swap_data.gd")

func run() -> void:
	GameState.load_preset("midgame")
	await goto("venue_online")
	await wait(1.0)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var layer := CanvasLayer.new()
	layer.layer = 90
	(Engine.get_main_loop() as SceneTree).root.add_child(layer)
	layer.add_child(root)
	var bg := ColorRect.new()
	bg.color = Color("#e9dcc3")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var personas := ["clueless", "savvy", "flaky", "scammer", "sentimental"]
	for pi in personas.size():
		var p: String = personas[pi]
		for v in 3:
			var first: String = SData.FIRST[p][v]
			var holder := Control.new()
			holder.clip_contents = true
			holder.position = Vector2(14 + pi * 254, 8 + v * 238)
			holder.size = Vector2(240, 226)
			root.add_child(holder)
			var card := ColorRect.new()
			card.color = Color("#f6efe0")
			card.size = holder.size
			holder.add_child(card)
			var sc := Control.new()
			sc.scale = Vector2(0.5, 0.5)
			sc.position = Vector2(18, 6)
			holder.add_child(sc)
			var b = Bust.new()
			b.setup({"name": first + " Q.", "persona": p}, p)
			sc.add_child(b)
			var l := Palette.label("%s (%s)" % [first, p], Palette.font_ui_black, 15, Palette.INK)
			l.position = Vector2(8, 200)
			holder.add_child(l)
	await wait(0.8)
	await shot("seller_lineup")
