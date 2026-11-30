extends "res://tools/shot_script_base.gd"
## P8: a new game from the hub — Chapter One card, the opening scene (Rosalind's letter, Dot, Benny,
## Vivian, the notebook and the sugar bowl, the map tour), then the first morning on the map.

var last := ""
var choices := {}   # substring of option text -> pick

func _on_line(_s, t) -> void:
	last = str(t)

## Tap through dialogue until a line containing `needle` is on screen. Picks choices from `choices`.
func until(needle: String, max_taps: int = 60) -> void:
	for i in max_taps:
		if needle != "" and needle in last and VN._state != 1:
			await wait(0.5)
			return
		if VN._choice.visible:
			var picked := false
			for k in choices:
				if find_button(k):
					await press_button(k)
					picked = true
					break
			if not picked:
				VN._choice._on_pick(0)
			await wait(0.5)
			continue
		await tap(Vector2(640, 660))
		await wait(0.12)
		if not VN.active:
			printerr("until: VN ended before ", needle, " last=", last)
			return
	printerr("until: not reached: ", needle)

func _reveal():
	for c in tree.root.get_children():
		if c.get_script() and str(c.get_script().resource_path).ends_with("piece_reveal.gd") and not c.closing:
			return c
	return null

func choice_wait() -> void:
	for i in 60:
		if VN._choice.visible:
			await wait(0.7)
			return
		await tap(Vector2(640, 660))
		await wait(0.15)

func run() -> void:
	PatinaSettings.text_speed = 1.0
	VN.line_shown.connect(_on_line)
	GameState.new_game()
	GameState.player_name = "Robin"
	Router.goto("hub")
	await Router.scene_changed
	await wait(1.5)
	await shot("chapter_one_card")
	await wait(2.5)
	await until("lawyer's envelope")
	await shot("intro_letter_night")
	await until("Larkspur Falls. A river")
	await wait(0.6)
	await shot("intro_mall_exterior")
	await choice_wait()
	await shot("intro_first_choice_dot")
	choices = {"Hi. You must be Dot": true, "I'm not going anywhere": true, "Nice to meet you, Benny": true, "keep it in mind": true, "Is it valuable": true, "Open the notebook": true, "finish what she started": true}
	await until("Forty-two booths")
	await shot("intro_mall_interior_dot")
	await until("Booth thirty")
	await shot("intro_benny")
	await until("camel coat")
	await wait(0.4)
	await until("Even the little notebook")
	await shot("intro_vivian_close")
	await until("Rosalind's office is a narrow")
	await shot("intro_office")
	await until("LARKSPUR")
	await shot("intro_notebook_larkspur")
	# tap through to the close-up, but poll between taps so a tap never lands on (and closes) the reveal
	for i in 80:
		if _reveal() != null:
			break
		if VN._choice.visible:
			VN._choice._on_pick(0)
		else:
			await tap(Vector2(640, 660))
		for k in 12:
			await wait(0.05)
			if _reveal() != null:
				break
	await wait(1.6)
	await shot("intro_sugar_bowl_closeup")
	check(_reveal() != null, "sugar bowl close-up shown")
	for i in 20:
		if _reveal() == null:
			break
		await tap(Vector2(640, 360))
		await wait(0.3)
	await wait(0.3)
	await until("smells of cedar")
	await shot("intro_sugar_bowl")
	await until("lay of the land")
	await until("Your booth's there")
	await shot("intro_map_tour_mall")
	await until("Second Chances")
	await shot("intro_map_tour")
	await until("hardest haggle")
	await shot("intro_map_tour_albrights")
	await until("Spend it learning", 80)
	await wait(0.3)
	await tap(Vector2(640, 660))
	await wait(2.0)
	await shot("first_morning_hub")
	check(GameState.flag("intro_done") == 1 or GameState.flag("intro_done") == true, "intro done")
	check(GameState.larkspur_count() == 1, "sugar bowl given (%d)" % GameState.larkspur_count())
	# Day 2: Benny's Swapline beat plays after sleeping
	await press_button("End day")
	await wait(0.9)
	await shot("day1_early_warning")
	await press_button("Skip to evening")
	await wait(0.9)
	await shot("day1_evening_ledger")
	await press_button("Lock up")
	await wait(9.0)
	await shot("day2_benny_beat")
	await until("Swapline. Little teal icon", 40)
	await shot("day2_benny_end")
