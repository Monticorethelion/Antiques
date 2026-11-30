extends PModal
## Credits card.

func _build() -> void:
	panel_size = Vector2(660, 0)
	panel.custom_minimum_size = panel_size
	panel.tape = true
	body.add_child(heading("Credits", 38))
	body.add_child(ornament())
	var t := "[center][b]Patina: An Antique Mall Story[/b]\n[i]An original game about old things and the people who love them.[/i]\n\n"
	t += "Design, writing, art & code — the Patina team\nAll characters, places, art and story are original.\n\n"
	t += "[b]Typefaces[/b] (SIL Open Font License)\nPlayfair Display · Lora · Nunito · Patrick Hand\n\n"
	t += "Made with the Godot Engine (MIT)\n\n[i]For every great-aunt with a booth full of secrets.[/i][/center]"
	body.add_child(para(t, 20, 590))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(row)
	var b := BrassButton.make("Close", "teal", 200)
	b.pressed.connect(func(): close(null))
	row.add_child(b)
