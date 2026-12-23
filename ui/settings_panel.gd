class_name SettingsPanel
extends PModal
## Settings pop-up (text speed with live preview, larger story text, auto-play pace, music & sound volume).
## Values persist to user://settings.cfg via PatinaSettings.
##   await SettingsPanel.open()

const SAMPLE := "The bell over the door gives a small, polite cough as you step inside."

var _preview: RichTextLabel
var _speed_word: Label
var _t := 0.0
var _chars := 0.0

static func open() -> void:
	var p := SettingsPanel.new()
	PModal.root_add(p)
	await p.closed

func _build() -> void:
	PatinaSettings.ensure_loaded()
	panel_size = Vector2(680, 0)
	panel.custom_minimum_size = panel_size
	panel.padding = 28
	body.add_theme_constant_override("separation", 14)
	body.add_child(heading("Settings", 36))
	body.add_child(ornament())
	_speed_word = Palette.label(PatinaSettings.speed_label(), Palette.font_ui_bold, 17, Palette.TEAL)
	_row("Text speed", PatinaSettings.text_speed, _on_speed, _speed_word)
	var pv := PaperPanel.new()
	pv.paper_color = Palette.PAPER_LIGHT
	pv.padding = 16
	pv.shadow = 0.4
	pv.custom_minimum_size = Vector2(0, 78)
	_preview = RichTextLabel.new()
	_preview.bbcode_enabled = false
	_preview.fit_content = true
	_preview.scroll_active = false
	_preview.text = SAMPLE
	# lay the whole sentence out first and reveal it in place, so words never jump lines while
	# typing and the card never changes size (tracker #3)
	_preview.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview.add_theme_font_size_override("normal_font_size", PatinaSettings.story_size(21))
	pv.add_child(_preview)
	body.add_child(pv)
	var large := Switch.new()
	large.text = "Larger story text"
	large.button_pressed = PatinaSettings.large_text
	large.toggled.connect(_on_large)
	body.add_child(large)
	_row("Auto-play pace", PatinaSettings.auto_delay, func(v): PatinaSettings.auto_delay = v, Palette.label("quick ↔ unhurried", Palette.font_ui_bold, 18, Palette.INK_SOFT))
	# the two volume sliders share a row, which keeps the card's vertical rhythm relaxed
	var vol := HBoxContainer.new()
	vol.add_theme_constant_override("separation", 36)
	body.add_child(vol)
	_row("Music", PatinaSettings.music_volume, _on_music, null, vol)
	_row("Sound effects", PatinaSettings.sfx_volume, _on_sfx, null, vol)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 2)
	body.add_child(gap)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(row)
	var done := BrassButton.make("Done", "teal", 220)
	done.icon_name = "check"
	done.pressed.connect(func(): close(true))
	row.add_child(done)

func _on_speed(v: float) -> void:
	PatinaSettings.text_speed = v
	_speed_word.text = PatinaSettings.speed_label()
	_chars = 0.0

func _on_large(on: bool) -> void:
	PatinaSettings.large_text = on
	PatinaSettings.apply()
	_preview.add_theme_font_size_override("normal_font_size", PatinaSettings.story_size(21))

func _on_music(v: float) -> void:
	PatinaSettings.music_volume = v
	PatinaSettings.apply()

func _on_sfx(v: float) -> void:
	PatinaSettings.sfx_volume = v
	PatinaSettings.apply()

func _row(cap: String, v: float, on_change: Callable, extra: Control = null, parent: Control = null) -> void:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 0)
	var top := HBoxContainer.new()
	var l := Palette.label(cap, Palette.font_ui_bold, 20, Palette.INK)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(l)
	if extra:
		top.add_child(extra)
	box.add_child(top)
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.01
	s.value = v
	s.custom_minimum_size = Vector2(0, 44)
	s.focus_mode = Control.FOCUS_NONE
	s.value_changed.connect(on_change)
	box.add_child(s)
	(parent if parent else body).add_child(box)

func _process(delta: float) -> void:
	if _preview == null:
		return
	var cps := PatinaSettings.chars_per_second()
	var total := SAMPLE.length()
	if cps <= 0.0:
		_preview.visible_characters = -1
		return
	if _chars < total:
		_chars += cps * delta
		_t = 0.0
	else:
		_t += delta
		if _t > 1.2:
			_chars = 0.0
	_preview.visible_characters = int(_chars)

func close(result: Variant = null) -> void:
	PatinaSettings.save()
	super.close(result)

## An on/off row: its name on the left, a pill switch on the right. The whole row takes the tap, and so
## does the gap above and below it, which makes 84 units.
class Switch extends FaceButton:
	const PILL := Vector2(92, 36)
	func _init() -> void:
		super._init()
		hide_text = true
		toggle_mode = true
		custom_minimum_size = Vector2(0, 56)
	func _has_point(p: Vector2) -> bool:
		return Rect2(Vector2.ZERO, size).grow_individual(0, 14, 0, 14).has_point(p)
	func _draw_face(f: Control, r: Rect2, _state: String) -> void:
		var on := button_pressed
		var mid := r.size.y * 0.5
		f.draw_string(Palette.font_ui_bold, Vector2(0, mid + 7), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Palette.INK)
		var pill := Rect2(Vector2(r.size.x - PILL.x, mid - PILL.y * 0.5), PILL)
		Palette.draw_round_rect(f, pill, PILL.y * 0.5, Palette.TEAL if on else Palette.PAPER_DARK, Palette.INK_SOFT, 2)
		var fnt: Font = Palette.font_ui_black
		var word := "ON" if on else "OFF"
		var w := fnt.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		f.draw_string(fnt, Vector2(pill.position.x + 15 if on else pill.end.x - 13 - w, mid + 6), word, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Palette.PAPER_LIGHT if on else Palette.INK)
		var knob := Vector2(pill.end.x - 18 if on else pill.position.x + 18, mid)
		f.draw_circle(knob, 20, Palette.INK)
		f.draw_circle(knob, 17, Palette.BRASS_LIGHT)
