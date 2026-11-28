extends RefCounted
## Base class for screenshot scripts. Override run(). See DESIGN.md §2.5.

var tree: SceneTree
var harness: Node
var shot_count := 0
var failures := 0

func run() -> void:
	pass

## Switch scene via Router and wait for the fade to finish.
func goto(key: String, params: Dictionary = {}) -> void:
	Router.goto(key, params)
	await Router.scene_changed
	await wait(0.45)

func wait(seconds: float) -> void:
	await tree.create_timer(seconds).timeout

func frames(n: int = 2) -> void:
	for i in n:
		await tree.process_frame

## Save a PNG of the current frame as <shotdir>/<NN>_<name>.png
func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := tree.root.get_viewport().get_texture().get_image()
	shot_count += 1
	var path := "%s/%02d_%s.png" % [harness.shot_dir, shot_count, name]
	img.save_png(path)
	print("SHOT: ", path)

func scene() -> Node:
	return tree.current_scene

## Simulate a tap/click at a viewport position (1280x720 space).
func tap(pos: Vector2) -> void:
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = pos
		ev.global_position = pos
		Input.parse_input_event(ev)
		await tree.process_frame
	await tree.process_frame

## Drag (for minigames like scrubbing).
func drag(from: Vector2, to: Vector2, steps: int = 12) -> void:
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT; down.pressed = true; down.position = from; down.global_position = from
	Input.parse_input_event(down)
	await tree.process_frame
	for i in range(1, steps + 1):
		var mv := InputEventMouseMotion.new()
		var p := from.lerp(to, float(i) / steps)
		mv.position = p; mv.global_position = p; mv.button_mask = MOUSE_BUTTON_MASK_LEFT
		mv.relative = (to - from) / steps
		Input.parse_input_event(mv)
		await tree.process_frame
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT; up.pressed = false; up.position = to; up.global_position = to
	Input.parse_input_event(up)
	await tree.process_frame

## Find the first visible BaseButton whose text contains `text` and press it. Returns true if found.
func press_button(text: String) -> bool:
	var b := find_button(text)
	if b == null:
		printerr("press_button: not found: ", text)
		failures += 1
		return false
	b.pressed.emit()
	await frames(2)
	return true

func find_button(text: String, root: Node = null) -> BaseButton:
	if root == null:
		root = tree.root
	for c in root.get_children():
		if c is BaseButton and c.is_visible_in_tree() and ("text" in c) and text in str(c.text):
			return c
		var r := find_button(text, c)
		if r:
			return r
	return null

## Advance VN dialogue by tapping the centre-bottom of the screen n times.
func advance_dialogue(n: int = 1, delay: float = 0.35) -> void:
	for i in n:
		await tap(Vector2(640, 640))
		await wait(delay)

func check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		printerr("CHECK FAILED: ", msg)
