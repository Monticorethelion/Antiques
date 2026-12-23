class_name SettingsPanel
extends PModal
## Settings pop-up (text speed with live preview, auto-play pace, music & sound volume).
## Values persist to user://settings.cfg via PatinaSettings.
##   await SettingsPanel.open()                 from the title and from a conversation
##   await SettingsPanel.open_in_game()         from the hub and the Office: "Title screen" is in here too

const SAMPLE := "The bell over the door gives a small, polite cough as you step inside."

var can_leave := false
var _preview: RichTextLabel
var _speed_word: Label
var _t := 0.0
var _chars := 0.0

static func open(can_leave := false) -> Variant:
	var p := SettingsPanel.new()
	p.can_leave = can_leave
	PModal.root_add(p)
	return await p.closed

## The same panel with a way back to the title screen (asked first, and saved on the way out). Done,
## Back or a tap outside just closes it.
static func open_in_game() -> void:
	if str(await open(true)) != "title":
		return
	if await ConfirmDialog.ask("Back to the title?", "The day's saved just as it stands, and Continue picks it up from there.", "Save & quit", "Stay", "rose"):
		GameState.save_game(0)
		Router.goto("title")

func _build() -> void:
	PatinaSettings.ensure_loaded()
	panel_size = Vector2(680, 0)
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
	_preview.add_theme_font_size_override("normal_font_size", 21)
	pv.add_child(_preview)
	body.add_child(pv)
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
