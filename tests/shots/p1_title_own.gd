extends "res://tools/shot_script_base.gd"
## Title screen rendered with P1's own fallback exterior (used when art/backgrounds/mall_exterior.svg
## is absent). Forced via Engine meta "patina_title_own_art" (or env PATINA_TITLE_OWN_ART=1).

func run() -> void:
	Engine.set_meta("patina_title_own_art", true)
	await goto("title")
	await wait(3.0)
	await shot("title_own_art")
	await press_button("New Game")
	await wait(0.8)
	await shot("title_own_art_name_entry")
	Engine.set_meta("patina_title_own_art", false)
