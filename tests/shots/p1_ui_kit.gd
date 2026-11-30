extends "res://tools/shot_script_base.gd"
## P1 UI kit gallery: every widget, plus Toasts, ConfirmDialog, ItemCard, SettingsPanel and the Flourish.

func run() -> void:
	GameState.load_preset("midgame")
	tree.change_scene_to_file("res://ui/gallery/gallery.tscn")
	await wait(1.2)
	await shot("gallery")
	var bar: TopBar = scene().top_bar
	GameState.add_money(275, "test")
	Toast.show_toast("Sold the Hollis teacup for $45!", "money")
	await wait(0.25)
	Toast.show_toast("Dot left a note in the notebook.", "story")
	await wait(0.2)
	Toast.show_toast("Not enough cash for that.", "bad")
	await wait(0.45)
	await shot("toasts_and_money_count")
	await wait(2.8)
	ConfirmDialog.ask("Sell the mantel clock?", "Ike offered [b]$40[/b]. Your notebook says these go for $55–$70.", "Sell", "Keep")
	await wait(0.6)
	await shot("confirm_dialog")
	Toast.show_toast("Toasts drop below an open dialog.", "info")
	await wait(0.5)
	await shot("toast_with_modal_open")
	await press_button("Keep")
	await wait(0.4)
	# real catalogue items, so the card shows ItemDB.art(id) art and ItemDB.get_def() data
	var inst := {"uid": "i_demo", "id": "mantel_clock", "condition": 64, "dirt": 52, "authentic": true, "appraised": true,
		"est_low": 55, "est_high": 80, "provenance": "Wound every Sunday by a retired stationmaster, or so the tag says.",
		"paid": 18, "ask_price": 75}
	ItemCard.present(inst, {"title": "New find!", "actions": ["List it", "Clean it", "Keep"]})
	await wait(0.9)
	await shot("item_card")
	await press_button("Keep")
	await wait(0.4)
	var inst2 := {"uid": "i_demo2", "id": "larkspur_vase", "condition": 92, "dirt": 8, "appraised": false}
	ItemCard.present(inst2)
	await wait(0.9)
	await shot("item_card_unappraised")
	await press_button("Close")
	await wait(0.4)
	# a specialist's read: plum stamp by the estimate + their note in hand
	var inst3 := {"uid": "i_demo3", "id": "mantel_clock", "condition": 81, "dirt": 22, "authentic": true, "appraised": true,
		"est_low": 140, "est_high": 165, "spec_read": {"perk": "spec_clocks", "stamp": "CLOCK WHISPERER",
		"note": "Original movement, the bushings are honest. Someone loved this one.", "day": 4}}
	ItemCard.present(inst3, {"title": "Specialist's read"})
	await wait(0.9)
	await shot("item_card_spec_read")
	await press_button("Close")
	await wait(0.4)
	# long toasts wrap (and shrink a little) instead of running off the screen; keyed toasts replace
	Toast.show_toast("This toast has far too much to say: the clock you left drying on the bench is done, Dot wants a word about rent, and Benny found a sleeper on Swapline.", "info", "", 2.8, "demo")
	Toast.show_toast("Short and keyed: replaces nothing yet.", "good", "", 2.8, "demo2")
	await wait(0.6)
	await shot("toast_long_wrapped")
	Toast.show_toast("A keyed toast replaced the old one.", "info", "", 2.8, "demo")
	await wait(0.5)
	check(tree.get_nodes_in_group("patina_toast").size() == 2, "keyed toast replaced its predecessor")
	Toast.clear_all(true)
	check(tree.get_nodes_in_group("patina_toast").is_empty(), "Toast.clear_all clears every toast")
	SettingsPanel.open()
	await wait(1.0)
	await shot("settings_panel")
	await press_button("Done")
	await wait(0.4)
	Flourish.play("Day 19", "Friday", 1.0)
	await wait(1.25)
	await shot("flourish_page_tearing_early")
	await wait(0.2)
	await shot("flourish_page_tearing")
	await wait(0.6)
	await shot("flourish")
	await wait(1.6)
	check(bar != null, "top bar exists")
