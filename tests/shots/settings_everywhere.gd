extends "res://tests/settings_everywhere_test.gd"
## Pictures of the Settings gear on every screen, with the panel open over the timed ones.
## SHOT_W and SHOT_H give the screen's size (1280 x 720 if unset).

func run() -> void:
	var w := OS.get_environment("SHOT_W")
	var h := OS.get_environment("SHOT_H")
	tree.root.size = Vector2i(int(w) if w != "" else 1280, int(h) if h != "" else 720)
	await wait(0.3)
	await tour()

func on_screen(name: String, clock: Callable) -> void:
	var tag := name.replace(",", "").replace("'", "").replace(" ", "_").to_lower()
	check(gear() != null, "%s: a gear" % name)
	await shot(tag)
	if clock.call() == null or gear() == null:
		return
	gear().open()
	await wait(0.7)
	await shot(tag + "_settings")
	Router.handle_back()
	await wait(0.4)
