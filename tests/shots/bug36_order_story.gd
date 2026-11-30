extends "res://tests/shots/p1_vn.gd"
## Tracker #36: the Order of the Quiet Lantern. Rosalind's gavel, then Ambrose at the booth.

func run():
	GameState.load_preset("midgame")
	VN.line_shown.connect(_count)
	PatinaSettings.text_speed = 1.0
	VN.play("w4_lantern_find")
	await wait(1.6)
	for k in 3:
		await next()
	await shot("dot_gavel")
	for k in 4:
		await next()
		if VN._choice.visible:
			break
	await press_button("Read the note.")
	for k in 6:
		await next()
		if not VN.active:
			break
	GameState.refresh_story_flags()
	check(int(GameState.flag("lantern_count")) >= 1, "the gavel is in the stockroom")
	await wait(1.0)
	VN.play("w5_lantern_envoy")
	await wait(1.6)
	await shot("ambrose_arrives")
	for k in 6:
		await next()
		if VN._choice.visible:
			break
	await shot("ambrose_choice")
	await press_button("Rosalind said to make you earn it.")
	await next()
	await shot("ambrose_laughs")
	for k in 8:
		await next()
		if not VN.active:
			break
	check(bool(GameState.flag("lantern_met")), "Ambrose now shops at the booth")
	return failures
