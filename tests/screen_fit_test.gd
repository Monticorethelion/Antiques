extends "res://tools/test_base.gd"
## Small buttons take taps 84 units across without covering a neighbour, and layouts drawn for 1280x720
## land where they should on a wide phone, an open foldable and beside a camera cutout.

func run() -> void:
	await _tall_popup()
	await _tall_popup_folds()
	await _touch()
	await _fold()
	await _fit()
	print("screen fit: every section ran (%d failures)" % failures)

## Unfolded and folded again with a tall pop-up open, or its rows changed: it still fits.
func _tall_popup_folds() -> void:
	var was := tree.root.size
	var m := PModal.new()
	m.panel_size = Vector2(620, 800)
	tree.root.add_child(m)
	await wait(0.6)
	for vs in [Vector2i(1280, 720), Vector2i(1280, 1153), Vector2i(1600, 720), Vector2i(1280, 720)]:
		tree.root.size = vs
		await frames(4)
		var r := m.panel.get_global_rect()
		check(tree.root.get_visible_rect().encloses(r), "a tall pop-up stays on a %d x %d screen: %s" % [vs.x, vs.y, r])
		check(absf(r.get_center().y - tree.root.get_visible_rect().size.y * 0.5) < 2.0, "and in its middle")
	# what's in it is made anew, like the tools shop's rows after you buy something
	for i in 2:
		for c in m.body.get_children():
			c.queue_free()
		var rows := Control.new()
		rows.custom_minimum_size = Vector2(300, 760)
		m.body.add_child(rows)
		await frames(4)
		var r := m.panel.get_global_rect()
		check(tree.root.get_visible_rect().encloses(r), "nor does it outgrow the screen when its rows change: %s" % r)
	m.close()
	await wait(0.4)
	tree.root.size = was

func _touch() -> void:
	var box := Control.new()
	box.size = Vector2(600, 400)
	tree.root.add_child(box)
	var a := _button(box, Rect2(100, 100, 120, 50))
	var b := _button(box, Rect2(100, 170, 120, 50))
	var tile := Button.new()
	tile.position = Vector2(230, 90)
	tile.size = Vector2(80, 80)
	box.add_child(tile)
	await frames()
	check(a._has_point(Vector2(60, 25)), "a tap on the button counts")
	check(a._has_point(Vector2(60, -15)), "a tap just above a 50-high button counts")
	check(not a._has_point(Vector2(60, -20)), "past 84 units it doesn't")
	check(a._has_point(Vector2(60, 58)) and not b._has_point(Vector2(60, -12)), "the near half of a gap is the nearer button's")
	check(not a._has_point(Vector2(60, 62)) and b._has_point(Vector2(60, -8)), "...and the far half the other's")
	check(not a._has_point(Vector2(135, 25)), "a wide button gains nothing sideways")
	a.size.x = 40
	a.position.x = 195
	await frames()
	check(a._has_point(Vector2(-15, 25)), "a narrow one does, on its free side")
	check(not a._has_point(Vector2(50, 25)), "...but never over a plain button beside it")
	a.disabled = true
	check(not a._has_point(Vector2(-15, 25)), "a disabled button keeps to its own size")
	box.queue_free()

func _button(box: Control, r: Rect2) -> FaceButton:
	var b := FaceButton.new()
	b.position = r.position
	b.size = r.size
	box.add_child(b)
	return b

## Unfolding while somebody talks: the line wraps again, and its last row stays on the paper.
func _fold() -> void:
	var box := VNDialogueBox.new()
	box.size = Vector2(1500, VNDialogueBox.BASE_H)
	tree.root.add_child(box)
	await frames()
	for t in ["Yes.", "Welcome to Second Chances. I'm Ike. I run the place, which mostly means I sweep it.",
			"Rules are simple. Door goes up, you get a look from the doorway. No stepping in, no touching. Then we bid, and whoever is left standing owns the lot, mice and all, and has it out of there by Sunday night."]:
		box.size = Vector2(1500, VNDialogueBox.BASE_H)
		box.show_line("Ike", Color.WHITE, t)
		await frames(3)
		for w in [1060.0, 700.0, 1500.0]:
			box.size.x = w
			await frames(3)
			var end: float = box.text_label.position.y + box.text_label.get_content_height()
			check(end <= box.base_h + box.extra - 3.0, "%d rows at %d wide stay on the paper" % [box.text_label.get_line_count(), int(w)])
	box.queue_free()

func _fit() -> void:
	var p := Vector2(1000, 400)
	eq(ScreenFit.on_art(p, Vector2(1280, 720)), p, "a point on the art at the base size")
	eq(ScreenFit.on_art(Vector2(640, 360), Vector2(1600, 720)), Vector2(800, 360), "the middle stays the middle on a wide phone")
	eq(ScreenFit.on_art(Vector2(0, 360), Vector2(1600, 720)), Vector2(0, 360), "the art's left edge is the screen's")
	eq(ScreenFit.margin(Vector2(1280, 1153)), Vector2(0, 216), "room above a board on an open foldable")
	eq(ScreenFit.margin(Vector2(1280, 720)), Vector2.ZERO, "none at the base size")
	for vs in [Vector2(1280, 720), Vector2(1600, 720), Vector2(1280, 1153)]:
		var r := ScreenFit.room(vs)
		check(r.position.x <= 0.0 and r.end.x >= vs.x and absf(r.end.y - vs.y) < 0.5, "a room reaches both sides and stands on the bottom edge at %s" % vs)
	var f: Font = Palette.font_ui_bold
	var line := "A woman with a camera round her neck offers $935."
	var full := f.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	eq(ScreenFit.text_size(f, line, full + 1.0, 16), 16, "a line that fits keeps its size")
	var fs := ScreenFit.text_size(f, line, full * 0.85, 16)
	check(fs < 16 and f.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= full * 0.85, "a long one shrinks until all of it shows")
	Engine.set_meta("patina_safe_sides", Vector2(50, 0))
	var c := Control.new()
	c.position = Vector2(20, 20)
	c.size = Vector2(100, 40)
	tree.root.add_child(c)
	ScreenFit.to_left(c)
	eq(c.position, Vector2(70, 20), "a control by the left edge clears a cutout there")
	eq(ScreenFit.squeeze(4, 30), 5.0, "a row of buttons gives up what the cutout takes beyond the gap")
	eq(ScreenFit.squeeze(4, 60), 0.0, "and nothing while the gap is wide enough")
	var r := Control.new()
	r.position = Vector2(1000, 20)
	r.size = Vector2(200, 40)
	tree.root.add_child(r)
	ScreenFit.to_right(r)
	var bar := TopBar.new()
	tree.root.add_child(bar)
	var at := Vector2(c.offset_left, r.offset_left)
	Engine.set_meta("patina_safe_sides", Vector2(0, 50))
	await wait(0.7)
	eq(Vector2(c.offset_left, r.offset_left), at - Vector2(50, 50), "the phone turned round: both sides follow the camera")
	eq(Vector2(bar._row.offset_left, bar._row.offset_right), Vector2(14, -64), "and so does the top bar")
	Engine.remove_meta("patina_safe_sides")
	await wait(0.7)
	eq(c.offset_left, 20.0, "no cutout, back where it was placed")
	c.queue_free()
	r.queue_free()
	bar.queue_free()

## A pop-up taller than the screen shrinks to fit and stays in the middle.
func _tall_popup() -> void:
	var m := PModal.new()
	tree.root.add_child(m)
	var tall := Control.new()
	var h := tree.root.get_visible_rect().size.y
	tall.custom_minimum_size = Vector2(300, h + 200.0)
	m.body.add_child(tall)
	await wait(0.6)
	var r := m.panel.get_global_rect()
	check(r.position.y >= 0.0 and r.end.y <= h, "a tall pop-up is all on screen (%s of %d)" % [r, h])
	check(absf(r.get_center().y - h * 0.5) < 2.0, "and in the middle")
	m.close()
	await wait(0.4)
