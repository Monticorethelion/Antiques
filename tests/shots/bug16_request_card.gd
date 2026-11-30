extends "res://tools/shot_script_base.gd"
## Bug tracker #16: the special-request card must not cover the choice buttons.

const BL := preload("res://scenes/booth/booth_logic.gd")

func run():
	GameState.load_preset("midgame")
	await goto("booth")
	await wait(1.0)
	for i in 10:
		if not VN.active:
			break
		await advance_dialogue(1, 0.4)
	var b = scene()
	var st := BL.cstate("mabel")
	st.purchases = 3
	st.regular = true
	st.request = {}
	VN.begin()
	b._maybe_request("mabel", true)
	for i in 20:
		if VN._choice.visible:
			break
		await advance_dialogue(1, 0.4)
	await wait(1.4)
	await shot("request_with_choices")
	var pins := []
	for c in b.get_children():
		if c is CanvasLayer and c.has_method("dismiss") and c.get("_card") != null:
			pins.append(c)
	check(not pins.is_empty(), "pin card is showing")
	if not pins.is_empty():
		var card: Control = pins[0]._card
		var cr := Rect2(card.position, card.size * card.scale)
		for k in VN._choice._cards:
			var kr: Rect2 = k.get_global_rect()
			check(not cr.intersects(kr), "pin card %s clear of choice %s" % [cr, kr])
	return failures
