class_name PModal
extends CanvasLayer
## Base for modal pop-ups: dims the screen, centres a PaperPanel, pops it in, and frees itself
## on close. Subclasses fill `body` (a VBoxContainer inside the panel) in _build().
##   var m := PModal.new(); m.panel_size = Vector2(640, 0)
##   var result = await PModal.result_of(m)
## Tapping the dimmed backdrop closes with `dismiss_result` when `dismissable` is true.

signal closed(result: Variant)

var panel: PaperPanel
var body: VBoxContainer
var dimmer: ColorRect
var panel_size := Vector2(620, 0):
	set(v):
		panel_size = v
		if panel:
			panel.custom_minimum_size = v
var dismissable := true
var dismiss_result: Variant = null
var _wrap: Control
var _closing := false
var _opened := false
## Shrinks a panel that would not fit the screen, so its buttons can never be pushed off the edge.
var _fit_scale := 1.0

func _init() -> void:
	layer = 70
	add_to_group("patina_modal")
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	Toast.make_way()
	dimmer = ColorRect.new()
	dimmer.color = Color(Palette.NIGHT, 0.0)
	dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	dimmer.gui_input.connect(_on_dimmer_input)
	add_child(dimmer)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# a panel taller than the screen makes this box grow: both ways, or the shrunk panel hangs off the bottom
	cc.grow_horizontal = Control.GROW_DIRECTION_BOTH
	cc.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(cc)
	_wrap = Make.still(Vector2.ZERO, cc)
	panel = Make.paper("card", 34)
	panel.custom_minimum_size = panel_size
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_wrap.add_child(panel)
	body = Make.col(14, panel)
	_build()
	panel.minimum_size_changed.connect(_fit)
	_wrap.modulate.a = 0.0
	await get_tree().process_frame
	_fit()
	_wrap.pivot_offset = _wrap.size * 0.5
	_wrap.scale = Vector2.ONE * 0.92 * _fit_scale
	var tw := create_tween().set_parallel(true)
	tw.tween_property(dimmer, "color:a", 0.55, 0.22)
	tw.tween_property(_wrap, "modulate:a", 1.0, 0.18)
	tw.tween_property(_wrap, "scale", Vector2.ONE * _fit_scale, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.finished.connect(func():
		_opened = true
		# late layout (wrapped text, fit_content) can grow the panel after the first fit
		_fit())
	get_viewport().size_changed.connect(_fit)

func _fit() -> void:
	if not is_instance_valid(_wrap):
		return
	_wrap.custom_minimum_size = panel.get_combined_minimum_size()
	panel.size = _wrap.custom_minimum_size
	_wrap.pivot_offset = _wrap.custom_minimum_size * 0.5
	var vp := get_viewport().get_visible_rect().size
	var need := _wrap.custom_minimum_size
	_fit_scale = 1.0
	if need.x > 0 and need.y > 0:
		_fit_scale = minf(1.0, minf((vp.x - 24.0) / need.x, (vp.y - 24.0) / need.y))
	if _opened and not _closing:
		_wrap.scale = Vector2.ONE * _fit_scale

## Override to add content to `body`.
func _build() -> void:
	pass

func _on_dimmer_input(e: InputEvent) -> void:
	if dismissable and e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		close(dismiss_result)

func close(result: Variant = null) -> void:
	if _closing:
		return
	_closing = true
	var tw := create_tween().set_parallel(true)
	tw.tween_property(dimmer, "color:a", 0.0, 0.18)
	tw.tween_property(_wrap, "modulate:a", 0.0, 0.16)
	tw.tween_property(_wrap, "scale", Vector2.ONE * 0.95 * _fit_scale, 0.16)
	await tw.finished
	closed.emit(result)
	queue_free()

# --- shared builders for subclasses ---------------------------------------------
func heading(txt: String, size: int = 34) -> Label:
	var l := Palette.label(txt, Palette.font_title_bold, size, Palette.INK)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

## Adds `n` to the body, kept to the middle.
func middle(n: Control) -> void:
	var r := HBoxContainer.new()
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(r)
	r.add_child(n)

func ornament() -> Control:
	var o := Make.still(Vector2(0, 14))
	o.draw.connect(func():
		var c := Vector2(o.size.x * 0.5, 7)
		o.draw_line(c - Vector2(120, 0), c - Vector2(12, 0), Palette.BRASS_DARK, 1.5, true)
		o.draw_line(c + Vector2(12, 0), c + Vector2(120, 0), Palette.BRASS_DARK, 1.5, true)
		o.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -6), c + Vector2(7, 0), c + Vector2(0, 6), c + Vector2(-7, 0)]), Palette.BRASS)
		o.draw_circle(c - Vector2(126, 0), 2.5, Palette.BRASS_DARK)
		o.draw_circle(c + Vector2(126, 0), 2.5, Palette.BRASS_DARK))
	return o

func para(txt: String, size: int = 21, width: float = 0.0) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.text = txt
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_font_size_override("normal_font_size", size)
	r.add_theme_font_size_override("italics_font_size", size)
	r.add_theme_font_size_override("bold_font_size", size)
	r.add_theme_constant_override("line_separation", 4)
	if width > 0:
		r.custom_minimum_size.x = width
	return r

## Shows `m` over everything; what it was closed with.
static func result_of(m: PModal) -> Variant:
	root_add(m)
	return await m.closed

static func root_add(n: Node) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	tree.root.add_child(n)
