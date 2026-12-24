extends "res://tests/lib/visits.gd"
## Haggling for the cake stand against Vivian: June never asks more than her ticket, however cold Vivian is.
## Run: tools/test.sh tests/cake_stand_ticket_test.gd

func run() -> void:
	for cold in [0, 1, 2]:
		day(38, 600, 2000)
		GameState.relationships["vivian"] = GameState.VIVIAN_START - cold
		GameState.relationships["june"] = 0
		var enc = await set_piece("res://scenes/hub/enc_stand.gd", "w6_vivian_june")
		await until("the counter", func(): return enc.hv != null and not VN.active)
		var h = enc.hv
		h._points["admire"].pressed.emit()
		var asked: Array = [h.ask]
		for i in 6:
			if str(h.state) != "open":
				break
			h.offer = h._clamp(mini(enc.viv_bid + 10, h.floor_price - 11))
			h._offer_b.pressed.emit()
			await wait(0.4)
			asked.append(h.ask)
		await wait(2.5)
		asked.append(h.ask)
		check(asked.max() <= enc.TICKET, "Vivian %d colder: June asks %s on an $%d ticket" % [cold, asked, enc.TICKET])
		eq(str(h.state), "final", "...and it's her last word")
	Engine.time_scale = 1.0
