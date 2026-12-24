extends "res://tests/lib/visits.gd"
## The teapot hunt shows some of the day's ordinary Swapline listings too: what you bought or spoiled there is bought
## or spoiled on Swapline, and the other way round.
## Run: tools/test.sh tests/teapot_hunt_listings_test.gd

func run() -> void:
	day(44)
	GameState.flags["p6_swap"] = {"intro": true}
	var enc = await _hunt()
	var bought := str(enc.listings[2].id)
	var spoiled := str(enc.listings[3].id)
	enc.app.chat_for(enc.listings[2]).status = "done"
	enc.app.chat_for(enc.real).status = "open"
	enc._closed.emit("none")
	await until("the phone put down", func(): return GameState.flag("teapot_hunt_result") == "none" and not VN.active)
	await goto("venue_online")
	var s = scene()
	await until("Swapline", func(): return not s._busy and not VN.active)
	var on_feed := func(id): return s.listings.filter(func(l): return str(l.id) == id)[0]
	eq(s.app.status_of(on_feed.call(bought)), "done", "bought in the hunt: sold on Swapline")
	eq(s.app.chats.keys(), [bought], "the teapots stay in the hunt")
	s.app.chat_for(on_feed.call(spoiled)).status = "blocked"
	enc = await _hunt()
	eq([enc.listings[2].id, enc.listings[3].id], [bought, spoiled], "the same listings again")
	eq(enc.app.status_of(enc.listings[3]), "blocked", "blocked on Swapline: blocked in the hunt")
	eq(enc.app.status_of(enc.listings[2]), "done", "...and still sold")
	eq(enc.app.status_of(enc.real), "open", "Doreen's still talking to you")
	Engine.time_scale = 1.0

func _hunt():
	var enc = await set_piece("res://scenes/hub/enc_teapot.gd", "w7_teapot_hunt")
	await until("the phone", func(): return enc.app != null and not VN.active)
	return enc
