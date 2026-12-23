extends "res://tools/shot_script_base.gd"
## The comfort switches: the Settings card at a small phone, a wide phone and an unfolded one, from the title
## and from a conversation, and the switches answering a tap.

const SIZES := [Vector2i(1280, 720), Vector2i(1600, 720), Vector2i(1280, 1153)]

func look(where: String) -> void:
	for sz in SIZES:
		tree.root.size = sz
		await wait(0.5)
		var name := "%s_%dx%d" % [where, sz.x, sz.y]
		var p = tree.get_nodes_in_group("patina_modal")[-1]
		var view := tree.root.get_visible_rect()
		var card: Rect2 = p.panel.get_global_rect()
		var k: float = p.panel.get_global_transform_with_canvas().get_scale().y
		check(view.encloses(card), "%s: the card is on the screen (%s in %s)" % [name, card, view])
		for cap in ["Less motion", "Relaxed timers", "Vibration"]:
			var b := find_button(cap, p)
			check(b.size.y * k >= 84.0, "%s: %s is %.0f high" % [name, cap, b.size.y * k])
			check(card.encloses(b.get_global_rect()), "%s: %s is on the card" % [name, cap])
		await shot(name)
	tree.root.size = SIZES[0]
	await wait(0.3)

func run():
	PatinaSettings.ensure_loaded()
	await goto("title")
	await wait(0.8)
	SettingsPanel.open()
	await wait(0.8)
	await look("title")
	var p = tree.get_nodes_in_group("patina_modal")[-1]
	for cap in ["Less motion", "Relaxed timers", "Vibration"]:
		await tap(find_button(cap, p).get_global_rect().get_center())
	await wait(0.4)
	eq_([PatinaSettings.less_motion, PatinaSettings.relaxed_timers, PatinaSettings.vibration], [true, true, false], "a tap turns each switch over")
	await shot("title_switched")
	for cap in ["Less motion", "Relaxed timers", "Vibration"]:
		await tap(find_button(cap, p).get_global_rect().get_center())
	eq_([PatinaSettings.less_motion, PatinaSettings.relaxed_timers, PatinaSettings.vibration], [false, false, true], "...and back")
	await p.close()
	await wait(0.4)
	GameState.load_preset("midgame")
	await goto("office")
	await wait(0.8)
	VN.show_char("dot", "smile", "center")
	await wait(0.8)
	VN._open_options()
	await wait(0.8)
	await look("in_game")
	return failures

func eq_(a, b, msg: String) -> void:
	check(a == b, "%s (%s, wanted %s)" % [msg, a, b])
