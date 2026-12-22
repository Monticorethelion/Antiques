extends Control
## "How it looks" (left of the booth, under the appeal card): one to five hearts and a word (beauty.gd). They change as
## you move things. Tap: what people notice, and one idea (looks_sheet.gd).

signal tapped()

const BE := preload("res://scenes/booth/beauty.gd")

var data: Dictionary = {"hearts": 1}
var _pop := 0.0
var _old := 1

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	refresh(true)

func refresh(instant := false) -> void:
	_old = int(data.hearts)
	data = BE.look()
	if not instant and int(data.hearts) != _old:
		_pop = 1.0
		if int(data.hearts) > _old and is_visible_in_tree():
			PSfx.play("chime", 1.1, -12.0)
	queue_redraw()

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		PSfx.play("click")
		tapped.emit()
		accept_event()

func _process(delta: float) -> void:
	if _pop > 0.0:
		_pop = maxf(0.0, _pop - delta * 1.6)
		queue_redraw()

func _draw() -> void:
	Palette.draw_paper(self, Rect2(Vector2.ZERO, size), 41, Palette.PAPER, {"amp": 1.6})
	draw_string(Palette.font_ui_black, Vector2(0, 21), "How it looks", HORIZONTAL_ALIGNMENT_CENTER, size.x, 14, Palette.INK_SOFT)
	var h := int(data.hearts)
	for i in 5:
		var s := 15.5
		if _pop > 0.0 and i < h and i >= mini(_old, h) - int(_old > h):
			s *= 1.0 + 0.45 * sin(_pop * PI)
		BE.draw_heart(self, Vector2(size.x * 0.5 + (i - 2) * 18.0, 42), s, 1.0 if i < h else 0.0)
	draw_string(Palette.font_title_italic, Vector2(0, 76), BE.word(h), HORIZONTAL_ALIGNMENT_CENTER, size.x, 21, Palette.ROSE.darkened(0.3))
