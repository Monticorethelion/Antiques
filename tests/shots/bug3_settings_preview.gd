extends "res://tools/shot_script_base.gd"
## Bug tracker #3: the text-speed preview types in place; the card never changes size.

func run():
	PatinaSettings.ensure_loaded()
	PatinaSettings.text_speed = 0.35
	await goto("title")
	await wait(0.8)
	SettingsPanel.open()
	await wait(0.6)
	var p = tree.get_nodes_in_group("patina_modal")[-1]
	var sizes := {}
	var lines := {}
	for i in 40:
		await wait(0.1)
		sizes[p.panel.size] = true
		lines[p._preview.get_line_count()] = true
		if i == 18:
			await shot("settings_mid_typing")
	await shot("settings_typed")
	print("panel sizes seen: ", sizes.keys(), " line counts: ", lines.keys())
	check(sizes.size() == 1, "settings card kept one size while typing (%s)" % [sizes.keys()])
	check(lines.size() == 1, "preview kept its line breaks while typing (%s)" % [lines.keys()])
	return failures
