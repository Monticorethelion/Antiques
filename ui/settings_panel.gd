class_name SettingsPanel
extends PModal
## Settings pop-up (text speed with live preview, auto-play pace, music & sound volume; beside them the switches:
## larger story text and the comfort ones).
## Values persist to user://settings.cfg via PatinaSettings.
##   await SettingsPanel.open()                 from the title and from a conversation
##   await SettingsPanel.open_in_game()         from the Office (and the map's gear): "Title screen" is in here too

const SAMPLE := "The bell over the door gives a small, polite cough as you step inside."

var can_leave := false
var _preview: RichTextLabel
var _speed_word: Label
var _t := 0.0
var _chars := 0.0
var _left := VBoxContainer.new()

static func open(can_leave := false) -> Variant:
	var p := SettingsPanel.new()
	p.can_leave = can_leave
	PModal.root_add(p)
	return await p.closed

## The same panel with a way back to the title screen (asked first, and saved on the way out). Done,
## Back or a tap outside just closes it.
static func open_in_game() -> void:
	if str(await open(true)) == "title":
		await leave_to_title()

static func leave_to_title() -> void:
	if await ConfirmDialog.ask("Back to the title?", "The day's saved just as it stands, and Continue picks it up from there.", "Save & quit", "Stay", "rose"):
		GameState.save_game(0)
		Router.goto("title")

func _build() -> void:
	PatinaSettings.ensure_loaded()
	panel_size = Vector2(1052, 0)
	panel.custom_minimum_size = panel_size
	panel.padding = 28
	body.add_theme_constant_override("separation", 8)
	body.add_child(heading("Settings", 36))
	body.add_child(ornament())
	_speed_word = Palette.label(PatinaSettings.speed_label(), Palette.font_ui_bold, 17, Palette.ink(Palette.TEAL))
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
	_left.add_child(pv)
	_row("Auto-play pace", PatinaSettings.auto_delay, func(v): PatinaSettings.auto_delay = v, Palette.label("quick ↔ unhurried", Palette.font_ui_bold, 18, Palette.INK_SOFT))
	# the two volume sliders share a row, which keeps the card's vertical rhythm relaxed
	var vol := HBoxContainer.new()
	vol.add_theme_constant_override("separation", 36)
	_left.add_child(vol)
	_row("Music", PatinaSettings.music_volume, _on_music, null, vol)
	_row("Sound effects", PatinaSettings.sfx_volume, _on_sfx, null, vol)
	# the switches stand beside the sliders, so the card fits a 720-high screen at full size
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 36)
	body.add_child(cols)
	_left.custom_minimum_size.x = 624
	_left.add_theme_constant_override("separation", 14)
	cols.add_child(_left)
	var comfort := VBoxContainer.new()
	comfort.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	comfort.add_theme_constant_override("separation", 14)
	cols.add_child(comfort)
	comfort.add_child(ComfortSwitch.make("Larger story text", "Dialogue, choices and what friends say", PatinaSettings.large_text, _on_large))
	comfort.add_child(ComfortSwitch.make("Less motion", "No shaking, zooming or pulsing", PatinaSettings.less_motion, func(on): PatinaSettings.less_motion = on))
	comfort.add_child(ComfortSwitch.make("Relaxed timers", "More time at auctions, sales and the workbench", PatinaSettings.relaxed_timers, func(on): PatinaSettings.relaxed_timers = on))
	comfort.add_child(ComfortSwitch.make("Vibration", "A short buzz on a special find", PatinaSettings.vibration, func(on): PatinaSettings.vibration = on))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 2)
	body.add_child(gap)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 22)
	body.add_child(row)
	if can_leave:
		var leave := BrassButton.make("Title screen", "paper", 220)
		leave.pressed.connect(func(): close("title"))
		row.add_child(leave)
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
	s.custom_minimum_size = Vector2(0, 72)   # the whole height takes the finger
	s.focus_mode = Control.FOCUS_NONE
	s.value_changed.connect(on_change)
	box.add_child(s)
	(parent if parent else _left).add_child(box)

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

## A paper slip with a name, what it does, and an ON / OFF switch. The whole slip takes the tap.
class ComfortSwitch extends FaceButton:
	var note := ""

	static func make(cap: String, what: String, on: bool, on_change: Callable) -> ComfortSwitch:
		var s := ComfortSwitch.new()
		s.hide_text = true
		s.toggle_mode = true
		s.text = cap
		s.note = what
		s.set_pressed_no_signal(on)
		s.toggled.connect(on_change)
		s.custom_minimum_size = Vector2(0, 92)
		s.size_flags_vertical = Control.SIZE_EXPAND_FILL
		return s

	func _draw_face(f: Control, r: Rect2, state: String) -> void:
		var on := state == "toggled"
		Palette.draw_round_rect(f, r, 10, Palette.PAPER_LIGHT, Color(Palette.INK, 0.55), 2)
		var sw := Rect2(r.end.x - 82, r.get_center().y - 14, 68, 28)
		var w := sw.position.x - r.position.x - 28
		var lines := Palette.font_ui_semibold.get_multiline_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, w, 16).y
		var y := r.get_center().y - (24.0 + lines) * 0.5
		f.draw_string(Palette.font_ui_bold, Vector2(r.position.x + 14, y + 18), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Palette.INK)
		f.draw_multiline_string(Palette.font_ui_semibold, Vector2(r.position.x + 14, y + 41), note, HORIZONTAL_ALIGNMENT_LEFT, w, 16, -1, Palette.INK_SOFT)
		Palette.draw_round_rect(f, sw, 14, Palette.TEAL if on else Color(Palette.INK, 0.2), Palette.INK, 2)
		var knob := Vector2(sw.end.x - 14 if on else sw.position.x + 14, sw.get_center().y)
		f.draw_circle(knob, 15, Palette.PAPER_LIGHT)
		f.draw_arc(knob, 15, 0, TAU, 28, Palette.INK, 2.0, true)
		var lab := "ON" if on else "OFF"
		var lw := Palette.font_ui_black.get_string_size(lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		f.draw_string(Palette.font_ui_black, Vector2(sw.position.x + 10 if on else sw.end.x - 9 - lw, sw.position.y + 19), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Palette.PAPER_LIGHT if on else Palette.INK)
