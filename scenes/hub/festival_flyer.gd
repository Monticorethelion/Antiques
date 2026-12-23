extends Button
## Rework step 22: a festival's paper flyer pinned to the hub's town map (top right, over the compass rose), the day
## before and on the day (festivals.gd flyer()). A strip of bunting across the top in the festival's colour, its
## name, where and when, and a status line ("Tap to go · about 2 hours", "From 5:00 PM", "Tomorrow, 1 till 6",
## "You went"). The whole flyer is the tap target (196 x 112). Tapping it when it can go asks the hub to go
## (signal go); any other time it says why in a toast.

signal go

const FS := preload("res://scenes/hub/festivals.gd")
const SIZE := Vector2(200, 112)

var info: Dictionary = {}

func _init() -> void:
	flat = true
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = SIZE
	size = SIZE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	pressed.connect(_on_tap)

func refresh() -> void:
	info = FS.flyer()
	visible = not info.is_empty()
	queue_redraw()

func _on_tap() -> void:
	if info.is_empty():
		return
	# the morning's word sits over the flyer at 1280: it's been read once the flyer's tapped
	Toast.clear_key("festival_morning", true)
	Toast.clear_key("festival_flyer", true)
	if bool(info.get("can", false)):
		go.emit()
		return
	PSfx.play("click", 0.9, -8.0)
	var d := FS.def(str(info.k))
	var t := ""
	if bool(info.get("tomorrow", false)):
		t = "%s is tomorrow, %s, %s. %s" % [str(d.name), str(d.place), str(d.when), str(d.what)]
	else:
		match str(info.get("why", "")):
			"early":
				t = "%s starts at %s. Come back to the map then." % [str(d.name), Palette.time_str(int(d.open))]
			"late":
				t = "%s is winding down. Next year's on the calendar." % str(d.name)
			"done":
				t = "You've been to %s this year." % str(d.name)
	if t != "":
		Toast.show_toast(t, "info", "sparkle", 5.0, "festival_flyer")

func _draw() -> void:
	if info.is_empty():
		return
	var col: Color = info.get("col", Palette.ROSE)
	var down := button_pressed or (is_hovered() and false)
	var r := Rect2(Vector2(2, 6 + (2 if down else 0)), size - Vector2(4, 10))
	# the paper, slightly askew, with a drawing pin
	draw_set_transform(r.get_center(), deg_to_rad(-1.6), Vector2.ONE)
	var rr := Rect2(-r.size * 0.5, r.size)
	Palette.draw_paper(self, rr, 11, Palette.PAPER_LIGHT if bool(info.can) else Palette.PAPER, {"amp": 2.0, "shadow": 1.4, "specks": false})
	# bunting
	var n := 7
	for i in n:
		var x0 := rr.position.x + 10 + i * (rr.size.x - 20) / n
		var x1 := x0 + (rr.size.x - 20) / n
		var tri := PackedVector2Array([Vector2(x0 + 2, rr.position.y + 8), Vector2(x1 - 2, rr.position.y + 8), Vector2((x0 + x1) * 0.5, rr.position.y + 22)])
		draw_colored_polygon(tri, col if i % 2 == 0 else Palette.BRASS)
	draw_line(rr.position + Vector2(8, 8), rr.position + Vector2(rr.size.x - 8, 8), Color(Palette.INK, 0.5), 1.4, true)
	var kick := "TOMORROW" if bool(info.tomorrow) else "TODAY"
	draw_string(Palette.font_ui_black, rr.position + Vector2(0, 40), kick, HORIZONTAL_ALIGNMENT_CENTER, rr.size.x, ScreenFit.text_size(Palette.font_ui_black, kick, rr.size.x, 16), col.darkened(0.2))
	draw_string(Palette.font_title, rr.position + Vector2(0, 62), str(info.title), HORIZONTAL_ALIGNMENT_CENTER, rr.size.x, 19, Palette.INK)
	draw_string(Palette.font_ui_bold, rr.position + Vector2(0, 80), str(info.place), HORIZONTAL_ALIGNMENT_CENTER, rr.size.x, ScreenFit.text_size(Palette.font_ui_bold, str(info.place), rr.size.x, 16), Palette.INK_SOFT)
	var st_col: Color = Palette.TEAL.darkened(0.15) if bool(info.can) else Palette.INK_SOFT
	# r2: the status line shrinks to fit the flyer rather than running off its edge (both widths)
	var st := str(info.status)
	var fs := 18
	while fs > 12 and Palette.font_hand.get_string_size(st, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > rr.size.x - 14:
		fs -= 1
	draw_string(Palette.font_hand, rr.position + Vector2(7, 98), st, HORIZONTAL_ALIGNMENT_CENTER, rr.size.x - 14, fs, st_col)
	draw_circle(rr.position + Vector2(rr.size.x * 0.5, 2), 5, Palette.ROSE.darkened(0.1))
	draw_circle(rr.position + Vector2(rr.size.x * 0.5 - 1, 1), 2, Color(1, 1, 1, 0.6))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
