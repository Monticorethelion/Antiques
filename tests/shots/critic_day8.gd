extends "res://tests/shots/integration_playthrough.gd"
## Critic probe: day 8 morning, nearly broke ($24): what blocks the hub / the thrift trip?

func run() -> void:
	PatinaSettings.text_speed = 1.0
	VN.line_shown.connect(_on_line)
	GameState.load_preset("new")
	GameState.set_flag("intro_done")
	GameState.set_flag("met_dot"); GameState.set_flag("met_benny")
	GameState.day = 8
	GameState.minute = 480
	GameState.money = 24
	await goto("hub")
	for i in 12:
		await wait(1.5)
		await shot("d8_hub_%02d" % i)
		plog("hub_ready=%s vn=%s modals=%d key=%s line=%s" % [str(hub_ready()), str(VN.active), tree.get_nodes_in_group("patina_modal").size(), Router.current_key, last_line])
		if hub_ready():
			break
		if _choice_open():
			VN._choice._on_pick(0)
		elif VN.active:
			await tap(Vector2(640, 660))
	var ok := await drive("thrift")
	plog("drive thrift ok=%s" % str(ok))
	for i in 10:
		await wait(1.0)
		await shot("d8_thrift_%02d" % i)
		plog("key=%s vn=%s choice=%s line=%s" % [Router.current_key, str(VN.active), str(_choice_open()), last_line])
		if not VN.active and at("venue_thrift"):
			break
		if _choice_open():
			VN._choice._on_pick(0)
		elif VN.active:
			await tap(Vector2(640, 660))
	var s = scene()
	if at("venue_thrift"):
		s._on_back()
		await wait(1.0)
		await shot("d8_after_back")
		plog("after back key=%s modals=%d" % [Router.current_key, tree.get_nodes_in_group("patina_modal").size()])
		if at("venue_thrift"):
			s._on_back()
			await wait(1.0)
	await shot("d8_end")
	plog("done key=%s" % Router.current_key)
