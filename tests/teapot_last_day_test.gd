extends "res://tests/lib/visits.gd"
## The Swapline teapot hunt, left without the teapot: Doreen holds it only while the hunt goes on.
## Run: tools/test.sh tests/teapot_last_day_test.gd

const SD := preload("res://scenes/hub/story_director.gd")
const SP := preload("res://scenes/hub/set_pieces.gd")
const ENC := preload("res://scenes/hub/enc_teapot.gd")

func run() -> void:
	var beat: Dictionary = SD.beats().filter(func(b): return str(b.id) == "w7_teapot_hunt")[0]
	for d in [44, 45, 46]:
		day(d)
		GameState.set_flag("teapot_alert", 1)
		for it in GameState.inventory.duplicate():
			if str(it.id) == "larkspur_teapot":
				GameState.remove_item(str(it.uid))
		await goto("hub", {"skip_flow": true})
		var said: Array[String] = []
		var note := func(_who: String, t: String): said.append(t)
		var back := [false]
		var go := func():
			await SP.run(scene(), beat)
			back[0] = true
		go.call()
		var enc: Array = [null]
		await until("the phone", func():
			for n in scene().find_children("*", "", true, false):
				if n.get_script() == ENC and n.app != null:
					enc[0] = n
			return enc[0] != null and not VN.active)
		VN.line_shown.connect(note)
		enc[0]._on_done()
		await frames(3)
		var ask: ConfirmDialog = tree.get_nodes_in_group("patina_modal").filter(func(m): return m is ConfirmDialog)[0]
		var asked := ask.body_text
		ask.close(true)
		await until("the hub again", func(): return back[0])
		VN.line_shown.disconnect(note)
		var talk := " ".join(said)
		var comes_back := not SD.seen(beat)
		eq(comes_back, d < 46, "day %d: whether there's another go" % d)
		eq("a little longer" in asked, comes_back, "day %d: the phone asks: %s" % [d, asked])
		eq("a couple of days" in talk, comes_back, "day %d: Benny says: %s" % [d, talk])
		eq("comes down tonight" in talk, not comes_back, "day %d: ...and when it's over" % d)
	Engine.time_scale = 1.0
