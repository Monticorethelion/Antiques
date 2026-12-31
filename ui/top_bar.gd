class_name TopBar
extends Control
## HUD strip: a wooden shelf with paper chips for money (animated count + floating +/-),
## day & weekday, clock, reputation and the weekly-rent countdown. Bound to GameState signals.
##   var bar := TopBar.make(self, "Workshop", func(): Router.goto("hub"))
## It anchors itself to the top of its parent (height 88). Call refresh() after editing GameState
## fields directly (signals cover money/time). Chip widths are reserved from sample strings so the
## row never jitters; with a title, the title takes all the free room. The bar is in the group
## "vn_hide_under", so it fades out while a VN overlay is up.

signal back_pressed()

const H := 88.0

@export var title: String = "":
	set(v):
		title = v
		if _title_l:
			_title_l.text = v
			_title_l.visible = v != ""
			_fit_title.call_deferred()
		if _spacer:
			_spacer.visible = v == ""
## The clock chip's small line ("" = "Closes 9 PM"): a place with its own hours says them (rw19: the
## Historical Society, "Closes 3 PM").
var close_note := ""
@export var show_back := false:
	set(v):
		show_back = v
		if _back:
			_back.visible = v

var _row: HBoxContainer
var _title_l: Label
var _spacer: Control
var _back: BrassButton
## Opens Settings, next to Back. A screen with its own Settings button hides it.
var gear: SettingsGear
var _money_chip: _Chip
var _day_chip: _Chip
var _clock_chip: _Chip
var _rep_chip: _Chip
var _rent_chip: _Chip
var _shown_money := 0.0
var _money_tw: Tween
var _last_rep := -999
var _poll := 0.0

## A bar on top of `screen`, with a Back button if `on_back` is given; `note` is its close_note.
static func make(screen: Control, heading := "", on_back := Callable(), note := "") -> TopBar:
	var bar := TopBar.new()
	bar.title = heading
	bar.close_note = note
	if on_back.is_valid():
		bar.show_back = true
		bar.back_pressed.connect(on_back)
	screen.add_child(bar)
	return bar

class _Chip extends Control:
	var icon := "coin"
	var main := ""
	var sub := ""
	var accent := Palette.INK
	var meter := -1.0      # 0..1 draws a small bar under the text (reputation)
	var seed := 0
	var flash := 0.0
	var flash_col := Palette.MONEY
	var urgent := false
	## Fixed width reserved from sample strings, so a ticking clock / counting cash never makes
	## the row jitter. The chip only grows past it for unusually long text.
	var reserve_w := 0.0

	func reserve(samples_main: Array, samples_sub: Array) -> void:
		var f: Font = Palette.font_ui_black
		var w := 0.0
		for m in samples_main:
			w = maxf(w, f.get_string_size(str(m), HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x)
		for t in samples_sub:
			w = maxf(w, Palette.font_ui_bold.get_string_size(str(t).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x)
		reserve_w = ceilf(w + 60)
		custom_minimum_size.x = maxf(custom_minimum_size.x, reserve_w)

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(150, 64)

	var _shown: Array = []

	func set_text(m: String, s: String = "") -> void:
		if _shown == [m, s, meter, urgent]:
			return
		_shown = [m, s, meter, urgent]
		main = m
		sub = s
		var f: Font = Palette.font_ui_black
		var w := f.get_string_size(m, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		var w2 := Palette.font_ui_bold.get_string_size(s.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		var need := ceilf(maxf(w, w2) + 60)
		if need > custom_minimum_size.x or custom_minimum_size.x > maxf(need, reserve_w):
			custom_minimum_size.x = maxf(need, reserve_w)
		queue_redraw()

	func _process(delta: float) -> void:
		if flash > 0.0:
			flash = maxf(0.0, flash - delta * 1.6)
			queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2(0, 2), size - Vector2(0, 4))
		var paper := Palette.PAPER.lerp(flash_col.lightened(0.55), flash * 0.6)
		if urgent:
			paper = paper.lerp(Color("#f3c9b8"), 0.6)
		Palette.draw_paper(self, r, seed, paper, {"amp": 2.5, "shadow": 1.2, "specks": false})
		# brass tack
		draw_circle(Vector2(size.x * 0.5, 6), 3.5, Palette.BRASS_DARK)
		draw_circle(Vector2(size.x * 0.5 - 0.8, 5.2), 1.8, Palette.BRASS_LIGHT)
		var c := Vector2(26, size.y * 0.5 + 1)
		draw_circle(c, 19, Color(accent, 0.15))
		PIcons.draw(self, icon, c, 24, accent)
		var x := 48.0
		var f: Font = Palette.font_ui_black
		if sub != "":
			draw_string(Palette.font_ui_bold, Vector2(x, 25), sub.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.INK_SOFT.darkened(0.15))
			draw_string(f, Vector2(x, 48), main, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Palette.ink(Palette.DANGER) if urgent else Palette.INK)
		else:
			draw_string(f, Vector2(x, size.y * 0.5 + 8), main, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Palette.INK)
		if meter >= 0.0:
			var mr := Rect2(x + f.get_string_size(main, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 8, 38, 40, 8)
			Palette.draw_round_rect(self, mr, 4, Palette.PAPER_DARK, Color(Palette.INK, 0.5), 1)
			Palette.draw_round_rect(self, Rect2(mr.position + Vector2(1.5, 1.5), Vector2((mr.size.x - 3) * meter, 5)), 3, Palette.BRASS)

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# fades out while a VN overlay is up, so the HUD never ghosts through the blurred stage scrim
	add_to_group("vn_hide_under")

func _ready() -> void:
	set_anchors_preset(Control.PRESET_TOP_WIDE)
	offset_bottom = H
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	_row = row
	refit()
	add_to_group("patina_refit")
	row.offset_top = 6
	row.offset_bottom = -10
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	_back = BrassButton.make("Back", "wood", 116, 64, "back", 20)
	_back.visible = show_back
	_back.pressed.connect(func(): back_pressed.emit())
	row.add_child(_back)
	gear = SettingsGear.new()
	row.add_child(gear)
	_title_l = Palette.label(title, Palette.font_title_bold, 30, Palette.PAPER)
	_title_l.add_theme_color_override("font_shadow_color", Color(Palette.INK, 0.8))
	_title_l.add_theme_constant_override("shadow_offset_y", 2)
	# some places have a pale sky behind the bar
	_title_l.add_theme_constant_override("outline_size", 10)
	_title_l.add_theme_color_override("font_outline_color", Palette.INK)
	_title_l.visible = title != ""
	_title_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title_l.size_flags_vertical = Control.SIZE_FILL
	_title_l.clip_text = true
	_title_l.add_theme_constant_override("line_spacing", -4)
	_title_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title_l.custom_minimum_size.x = 80
	_title_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_l.resized.connect(_fit_title)
	row.add_child(_title_l)
	_fit_title()
	# the spacer only pushes the chips right when there's no title; with a title, the title label
	# takes all the free room (two EXPAND_FILL siblings would split it and cut the title short)
	_spacer = Make.still()
	_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_spacer.visible = title == ""
	row.add_child(_spacer)
	_money_chip = _mk_chip("coin", Palette.MONEY, 11)
	_day_chip = _mk_chip("calendar", Palette.PLUM, 12)
	_clock_chip = _mk_chip("clock", Palette.TEAL, 13)
	_rep_chip = _mk_chip("star", Palette.BRASS_DARK, 14)
	_rent_chip = _mk_chip("rent", Palette.ROSE.darkened(0.15), 15)
	for ch in [_money_chip, _day_chip, _clock_chip, _rep_chip, _rent_chip]:
		row.add_child(ch)
	_money_chip.reserve(["$8,888"], ["Cash"])
	_day_chip.reserve(["Day 88"], ["Wed · Week 12"])
	_clock_chip.reserve(["12:00 PM", "10:00 AM"], ["Closes 9 PM"])
	_rep_chip.reserve(["100"], ["Reputation"])
	_rent_chip.reserve(["$888"], ["Rent in 6 days"])
	GameState.money_changed.connect(_on_money)
	GameState.time_changed.connect(func(_d, _m): refresh())
	GameState.day_started.connect(func(_d): refresh())
	GameState.reputation_changed.connect(func(_v): refresh())
	_shown_money = GameState.money
	refresh()

## The strip runs to both edges; Back and the chips clear a camera.
func refit() -> void:
	var cut := ScreenFit.safe_sides()
	_row.offset_left = 14 + cut.x
	_row.offset_right = -14 - cut.y

## Shrink the title type (30 -> 22 px) before it would need an ellipsis.
func _fit_title() -> void:
	if _title_l == null or _title_l.text == "":
		return
	# never squeeze the title below what its longest word needs at the smallest size (capped, so a long
	# title still ellipsises instead of pushing the chips off screen)
	var need := 0.0
	for word in _title_l.text.split(" "):
		need = maxf(need, ceilf(Palette.font_title_bold.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x) + 4.0)
	var mw := clampf(need, 80.0, 220.0)
	if not is_equal_approx(_title_l.custom_minimum_size.x, mw):
		_title_l.custom_minimum_size.x = mw
	var avail := _title_l.size.x
	var fs := 30
	while fs > 22 and Palette.font_title_bold.get_string_size(_title_l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > avail:
		fs -= 2
	if _title_l.get_theme_font_size("font_size") != fs:
		_title_l.add_theme_font_size_override("font_size", fs)
	# a name of several words that still does not fit goes on two lines
	var one_line := Palette.font_title_bold.get_string_size(_title_l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= avail
	_title_l.autowrap_mode = TextServer.AUTOWRAP_OFF if one_line else TextServer.AUTOWRAP_WORD

func _mk_chip(icon: String, col: Color, s: int) -> _Chip:
	var c := _Chip.new()
	c.icon = icon
	c.accent = col
	c.seed = s
	return c

func refresh() -> void:
	_money_chip.set_text(Palette.money_str(int(round(_shown_money))), "Cash")
	var dd := GameState.day
	# rw11: after the season, the free-play year counts its own weeks (matches the hub planner)
	var wk: String = load("res://scenes/hub/season_end.gd").week_name(dd)
	_day_chip.set_text("Day %d" % dd, "%s · %s" % [Palette.weekday_short(dd), wk])
	_clock_chip.set_text(Palette.time_str(GameState.minute), close_note if close_note != "" else "Closes 9 PM")
	_last_rep = GameState.reputation
	_rep_chip.meter = clampf(GameState.reputation / 100.0, 0, 1)
	_rep_chip.set_text(str(GameState.reputation), "Reputation")
	var dl := Palette.days_until_rent(GameState.day)
	var amt := Palette.rent_for_week((GameState.day - 1) / 7 + 1)
	var when := "Rent due today" if dl == 0 else ("Rent tomorrow" if dl == 1 else "Rent in %d days" % dl)
	_rent_chip.urgent = dl <= 1
	_rent_chip.set_text(Palette.money_str(amt), when)

func _process(delta: float) -> void:
	_poll += delta
	if _poll > 0.5:
		_poll = 0.0
		if GameState.reputation != _last_rep:
			refresh()
		# belt and braces: if anything wrote money / the clock without the signal, catch up
		if (_money_tw == null or not _money_tw.is_running()) and int(round(_shown_money)) != GameState.money:
			_on_money(GameState.money)
		if _clock_chip and _seen_minute != GameState.minute + GameState.day * 1440:
			_seen_minute = GameState.minute + GameState.day * 1440
			refresh()

var _seen_minute := -1

func _on_money(v: int) -> void:
	var diff := v - int(round(_shown_money))
	if diff == 0:
		return
	if _money_tw:
		_money_tw.kill()
	_money_tw = create_tween()
	_money_tw.tween_method(_set_shown_money, _shown_money, float(v), 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_money_chip.flash = 1.0
	_money_chip.flash_col = Palette.MONEY if diff > 0 else Palette.DANGER
	_float_delta(diff)

func _set_shown_money(x: float) -> void:
	_shown_money = x
	_money_chip.set_text(Palette.money_str(int(round(x))), "Cash")

func _float_delta(diff: int) -> void:
	# a solid green/red pill with light text so the delta pops on both wood and paper
	var col := Palette.MONEY if diff > 0 else Palette.DANGER
	var l := Palette.label(("+" if diff > 0 else "") + Palette.money_str(diff), Palette.font_ui_black, 24, Palette.PAPER_LIGHT)
	var pill := Palette.sb_flat(col.darkened(0.08), Palette.PAPER_LIGHT, 2, 16, 4)
	pill.content_margin_left = 12
	pill.content_margin_right = 12
	pill.content_margin_top = 2
	pill.content_margin_bottom = 3
	l.add_theme_stylebox_override("normal", pill)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.3))
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.z_index = 60
	add_child(l)
	await get_tree().process_frame
	l.position = _money_chip.global_position - global_position + Vector2(52, 52)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y + 34, 1.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 1.1).set_delay(0.4)
	tw.chain().tween_callback(l.queue_free)

func _draw() -> void:
	# wooden shelf strip with grain and a brass lip
	var w := size.x
	var plank := Rect2(0, 0, w, H - 12)
	draw_rect(plank, Palette.WOOD_DARK)
	draw_rect(Rect2(0, 0, w, 6), Color(Palette.WOOD_DARK.darkened(0.25)))
	var rng := Make.rng(77)
	for i in 14:
		var y := rng.randf_range(8, H - 18)
		var pts := PackedVector2Array()
		var ph := rng.randf() * TAU
		for k in 33:
			var x := w * k / 32.0
			pts.append(Vector2(x, y + sin(ph + x * 0.012) * 2.5))
		draw_polyline(pts, Color(Palette.WOOD, 0.45 if i % 2 == 0 else 0.25), rng.randf_range(1.0, 2.5), true)
	draw_rect(Rect2(0, H - 14, w, 5), Palette.BRASS)
	draw_rect(Rect2(0, H - 14, w, 1.5), Palette.BRASS_LIGHT)
	draw_rect(Rect2(0, H - 9, w, 2), Palette.BRASS_DARK)
	for i in 6:
		draw_rect(Rect2(0, H - 7 + i, w, 1), Color(Palette.INK, 0.25 * (1.0 - i / 6.0)))
