class_name Toast
extends Control
## Small paper slips that slide in at the top-right, under the top bar, right edges aligned,
## and fade away. Tap to dismiss early.
##   Toast.show_toast("Sold the teacup for $45!", "money")
## kind: "info" | "good" | "money" | "bad" | "story". Optional icon name overrides the default glyph.
## Long messages wrap (up to 3 lines, shrinking the type a little) and never run off the screen.
##   Toast.show_toast(msg, kind, icon, secs, key)   a non-empty `key` replaces any live toast with that key
##   Toast.clear_all(immediate := false)            dismiss every toast on screen (any host)
##   Toast.clear_key(key, immediate := false)       dismiss only the toasts with that key
##   Toast.show_toast(...).tapped.connect(cb)      run something when the player taps the slip (it still closes)
## Scenes with their own toast host can `Toast.new()`, set fields (incl. `key`) and add it to any
## container; it still joins the group "patina_toast", so clear_all()/clear_key() reach it.

const KINDS := {
	"info": {"color": Color("#2f6f73"), "icon": "info"},
	"good": {"color": Color("#6f8a6a"), "icon": "check"},
	"money": {"color": Color("#4f8a4b"), "icon": "coin"},
	"bad": {"color": Color("#b84a3a"), "icon": "close"},
	"story": {"color": Color("#6b4a6e"), "icon": "sparkle"},
}

## Emitted when the player taps the slip (before it fades).
signal tapped

var message := ""
var kind := "info"
var icon := ""
var duration := 2.8
var key := ""
var _seed := randi() % 999
var _gone := false

const GROUP := "patina_toast"
const MAX_LINES := 3

static func show_toast(msg: String, k: String = "info", icon_name: String = "", secs: float = 2.8, key_name: String = "") -> Toast:
	if key_name != "":
		clear_key(key_name, true)
	var t := Toast.new()
	t.message = msg
	t.kind = k
	t.icon = icon_name
	t.duration = secs
	t.key = key_name
	var tree := Engine.get_main_loop() as SceneTree
	# while a modal (PModal) is open, toasts drop to a bottom-centre stack so they never cover it
	var low := not tree.get_nodes_in_group("patina_modal").is_empty()
	_host(low).add_child(t)
	return t

## Move the top-right stack in from the screen edge (px from the right), e.g. the hub keeps toasts off
## its day planner column. Call with 24.0 (the default) to restore.
static func set_right_inset(px: float = 24.0) -> void:
	var box := _host(false)
	box.offset_right = -px
	box.offset_left = -px

## Dismiss every toast on screen. immediate = true frees them now (no fade), e.g. before a scene swap.
static func clear_all(immediate := false) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	for t in tree.get_nodes_in_group(GROUP):
		if t is Toast:
			(t as Toast)._drop(immediate)

## Dismiss the toasts that were shown with this key.
static func clear_key(key_name: String, immediate := false) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or key_name == "":
		return
	for t in tree.get_nodes_in_group(GROUP):
		if t is Toast and (t as Toast).key == key_name:
			(t as Toast)._drop(immediate)

func _drop(immediate: bool) -> void:
	if immediate:
		_gone = true
		remove_from_group(GROUP)
		if get_parent():
			get_parent().remove_child(self)
		queue_free()
	else:
		dismiss()

static func _host(low := false) -> VBoxContainer:
	var tree := Engine.get_main_loop() as SceneTree
	if low:
		return _low_host(tree)
	var layer: CanvasLayer = tree.root.get_node_or_null("PatinaToasts")
	if layer == null:
		layer = CanvasLayer.new()
		layer.name = "PatinaToasts"
		layer.layer = 85
		layer.process_mode = Node.PROCESS_MODE_ALWAYS
		var box := VBoxContainer.new()
		box.name = "Stack"
		box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		box.offset_top = 100
		box.offset_right = -24
		box.offset_left = -24
		box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		box.alignment = BoxContainer.ALIGNMENT_BEGIN
		box.add_theme_constant_override("separation", 10)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(box)
		tree.root.add_child(layer)
	return layer.get_node("Stack")

static func _low_host(tree: SceneTree) -> VBoxContainer:
	var layer: CanvasLayer = tree.root.get_node_or_null("PatinaToastsLow")
	if layer == null:
		layer = CanvasLayer.new()
		layer.name = "PatinaToastsLow"
		layer.layer = 85
		layer.process_mode = Node.PROCESS_MODE_ALWAYS
		var box := VBoxContainer.new()
		box.name = "Stack"
		box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		box.offset_bottom = -6
		box.offset_top = -6
		box.grow_horizontal = Control.GROW_DIRECTION_BOTH
		box.grow_vertical = Control.GROW_DIRECTION_BEGIN
		box.alignment = BoxContainer.ALIGNMENT_END
		box.add_theme_constant_override("separation", 8)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(box)
		tree.root.add_child(layer)
	return layer.get_node("Stack")

func _ready() -> void:
	match kind:
		"money":
			PSfx.play("coin", 1.0, -6.0)
		"bad":
			PSfx.play("error", 1.0, -8.0)
		"story":
			PSfx.play("chime", 0.9, -10.0)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_to_group(GROUP)
	_layout()
	var low := get_parent() != null and get_parent().get_parent() != null and get_parent().get_parent().name == "PatinaToastsLow"
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER if low else Control.SIZE_SHRINK_END
	modulate.a = 0.0
	pivot_offset = Vector2(custom_minimum_size.x, custom_minimum_size.y * 0.5)
	scale = Vector2(0.92, 0.92)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "modulate:a", 1.0, 0.2)
	tw.tween_property(self, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	get_tree().create_timer(duration).timeout.connect(dismiss)

var _fs := 21
var _lines := 1

## Size the slip: a common minimum width so a stack reads as one tidy column with a flush right
## edge; long text wraps (shrinking 21 -> 17 px) and the slip never gets wider than the screen.
func _layout() -> void:
	var f: Font = Palette.font_ui_bold
	var vw := 1280.0
	if is_inside_tree():
		vw = get_viewport().get_visible_rect().size.x
	var max_w := minf(700.0, vw - 48.0)
	var one := f.get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
	var w := clampf(one + 110, minf(470.0, max_w), max_w)
	var text_w := w - 86.0
	_fs = 21
	_lines = 1
	if one > text_w:
		for fs in [21, 19, 17]:
			_fs = fs
			_lines = _count_lines(f, text_w, fs)
			if _lines <= 2:
				break
		_lines = mini(_lines, MAX_LINES)
	var h := maxf(66.0, _lines * f.get_height(_fs) + 24.0)
	custom_minimum_size = Vector2(w, h)
	size = custom_minimum_size

func _count_lines(f: Font, width: float, fs: int) -> int:
	var sz := f.get_multiline_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, width, fs)
	return maxi(1, int(round(sz.y / f.get_height(fs))))

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		if not _gone:
			tapped.emit()
		dismiss()

func dismiss() -> void:
	if _gone or not is_inside_tree():
		return
	_gone = true
	remove_from_group(GROUP)
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.25)
	tw.tween_callback(queue_free)

func _draw() -> void:
	var info: Dictionary = KINDS.get(kind, KINDS.info)
	var col: Color = info.color
	var r := Rect2(Vector2.ZERO, size)
	Palette.draw_paper(self, r, _seed, Palette.PAPER_LIGHT, {"amp": 2.0, "shadow": 1.3})
	# coloured spine down the left edge ties the slip to its kind
	draw_rect(Rect2(3, 6, 4, size.y - 12), Color(col, 0.75))
	# coloured stamp on the left
	var c := Vector2(36, size.y * 0.5)
	draw_circle(c + Vector2(1, 2), 21, Color(Palette.INK, 0.2))
	draw_circle(c, 21, col)
	draw_arc(c, 17, 0, TAU, 28, Color(Palette.PAPER, 0.5), 1.5, true)
	PIcons.draw(self, icon if icon != "" else info.icon, c, 22, Palette.PAPER)
	var f: Font = Palette.font_ui_bold
	if _lines <= 1:
		draw_string(f, Vector2(70, size.y * 0.5 + 8), message, HORIZONTAL_ALIGNMENT_LEFT, size.x - 86, _fs, Palette.INK)
	else:
		var lh := f.get_height(_fs)
		var top := (size.y - lh * _lines) * 0.5
		draw_multiline_string(f, Vector2(70, top + f.get_ascent(_fs)), message, HORIZONTAL_ALIGNMENT_LEFT,
			size.x - 86, _fs, _lines, Palette.INK, TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND,
			TextServer.JUSTIFICATION_NONE)
