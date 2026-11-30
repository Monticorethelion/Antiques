extends "res://tools/test_base.gd"
## Bug tracker #19: "Fill the shelves" keeps pieces for regulars' requests in the stockroom.

const BL := preload("res://scenes/booth/booth_logic.gd")

func run() -> void:
	GameState.load_preset("midgame")
	var r := RandomNumberGenerator.new()
	r.seed = 19
	var st := BL.cstate("mabel")
	st.purchases = 3
	st.regular = true
	st.request = BL.make_request("mabel", r)
	check(not st.request.is_empty(), "mabel has a request")
	var want := str(st.request.id)
	var inst: Dictionary = ItemDB.make_instance(want, "estate", r)
	inst.condition = 95
	inst.dirt = 2
	inst.authentic = true
	GameState.add_item(inst)
	var held := BL.reserved_for_requests()
	check(held.has(str(inst.uid)), "requested piece is reserved")
	for i in GameState.booth.size():
		GameState.booth[i] = ""
	var booth = load("res://scenes/booth/booth.gd").new()
	tree.root.add_child(booth)
	await tree.process_frame
	await tree.process_frame
	booth.fill_shelves()
	check(BL.slot_of(str(inst.uid)) < 0, "fill left the requested %s off the shelves" % want)
	var shown := 0
	for u in GameState.booth:
		if str(u) != "":
			shown += 1
	check(shown > 0, "fill still put other stock out (%d)" % shown)
	booth.queue_free()
	print("bug19 done, failures: ", failures)
