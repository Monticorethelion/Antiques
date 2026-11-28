class_name FaceButton
extends Button
## Base for the kit's custom-drawn buttons. Draws its "face" on a child that renders *behind*
## the Button (so the Button's own text sits on top), and gives every press a squash & spring.
## Subclasses override _draw_face(face: Control, r: Rect2, state: String) where state is
## "normal" | "pressed" | "disabled".

var _face: Control
var _squash_tw: Tween
var hide_text := false: set = _set_hide_text

func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var empty := StyleBoxEmpty.new()
	for s in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(s, empty)
	_face = Control.new()
	_face.show_behind_parent = true
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.set_anchors_preset(Control.PRESET_FULL_RECT)
	_face.draw.connect(_on_face_draw)
	add_child(_face, false, Node.INTERNAL_MODE_FRONT)
	button_down.connect(_on_down)
	button_up.connect(_on_up)
	resized.connect(_on_resized)
	toggled.connect(func(_b): _face.queue_redraw())

func _set_hide_text(v: bool) -> void:
	hide_text = v
	var c := Color(0, 0, 0, 0)
	if v:
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "font_disabled_color"]:
			add_theme_color_override(k, c)

func _on_resized() -> void:
	pivot_offset = size * 0.5
	_face.queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAW:
		_face.queue_redraw()

func face_state() -> String:
	if disabled:
		return "disabled"
	if is_pressed() and toggle_mode:
		return "toggled"
	if get_draw_mode() == DRAW_PRESSED or get_draw_mode() == DRAW_HOVER_PRESSED:
		return "pressed"
	return "normal"

func _on_face_draw() -> void:
	_draw_face(_face, Rect2(Vector2.ZERO, size), face_state())

func _draw_face(_f: Control, _r: Rect2, _state: String) -> void:
	pass

## Click sound played on press ("" for silent).
var press_sound := "click"

func _on_down() -> void:
	if press_sound != "":
		PSfx.play(press_sound, randf_range(0.95, 1.06), -5.0)
	if _squash_tw:
		_squash_tw.kill()
	_squash_tw = create_tween()
	_squash_tw.tween_property(self, "scale", Vector2(1.05, 0.9), 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_face.queue_redraw()

func _on_up() -> void:
	if _squash_tw:
		_squash_tw.kill()
	_squash_tw = create_tween()
	_squash_tw.tween_property(self, "scale", Vector2(0.97, 1.04), 0.08).set_trans(Tween.TRANS_QUAD)
	_squash_tw.tween_property(self, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_face.queue_redraw()

## Plays the squash without a real press (e.g. when activated from code).
func bump() -> void:
	_on_down()
	await get_tree().create_timer(0.08).timeout
	_on_up()
