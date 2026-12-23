extends Control
## Title screen: golden-hour exterior of The Magpie's Nest, animated sky & light, the Patina logo,
## and the main menu (New Game -> name entry, Continue, Settings, Credits). Owner: P1.

const EXTERIOR := "res://art/backgrounds/mall_exterior.svg"
const NameEntry := preload("res://scenes/title/name_entry.gd")
const Credits := preload("res://scenes/title/credits.gd")

var _own_art := true
var _sky: TextureRect
var _clouds: Control
var _cloud_tex: Texture2D
var _cloud_x := 0.0
var _fg: TextureRect
var _fx: Control
var _left: Control
var _logo: Control
var _menu: VBoxContainer
var _t := 0.0
var _birds: Array = []
var _motes: Array = []
var _rng := RandomNumberGenerator.new()
var _continue_b: BrassButton

func _ready() -> void:
	_rng.seed = 2024
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var base := ColorRect.new()
	base.color = Color("#f4b47a")
	base.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(base)
	_own_art = not ResourceLoader.exists(EXTERIOR) or OS.get_environment("PATINA_TITLE_OWN_ART") == "1" \
		or bool(Engine.get_meta("patina_title_own_art", false))
	if _own_art:
		_sky = _tex_rect(load("res://scenes/title/title_sky.svg"))
		add_child(_sky)
		_cloud_tex = load("res://scenes/title/title_clouds.svg")
		_clouds = Control.new()
		_clouds.set_anchors_preset(Control.PRESET_FULL_RECT)
		_clouds.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_clouds.draw.connect(_draw_clouds)
		add_child(_clouds)
		_fg = _tex_rect(load("res://scenes/title/title_fg.svg"))
		add_child(_fg)
		var sign := _SignText.new()
		sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fg.add_child(sign)
	else:
		_fg = _tex_rect(load(EXTERIOR))
		# shift the shared exterior right so the mall sits beside the menu sheet
		_fg.offset_left = 250
		_fg.offset_right = 250
		add_child(_fg)
		# the shared exterior's sign board is blank: letter it (on a fresh enamel plate)
		var sign2 := _SignText.new()
		sign2.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sign2.cx = 504.0
		sign2.baseline = 351.0
		sign2.font_px = 25.0
		sign2.spacing_px = 3.5
		sign2.plate = Rect2(314, 320, 380, 46)
		_fg.add_child(sign2)
	_fx = Control.new()
	_fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx.draw.connect(_draw_fx)
	add_child(_fx)
	for i in 5:
		_birds.append({"x": _rng.randf_range(480, 1200), "y": _rng.randf_range(90, 230) if _own_art else _rng.randf_range(20, 70), "s": _rng.randf_range(0.7, 1.15), "v": _rng.randf_range(22, 38), "ph": _rng.randf() * TAU})
	for i in 46:
		_motes.append({"x": _rng.randf_range(0, 700), "y": _rng.randf_range(80, 640), "r": _rng.randf_range(1.0, 2.8), "v": _rng.randf_range(4, 14), "ph": _rng.randf() * TAU})
	if not _own_art:
		var sheet := _Sheet.new()
		sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
		sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(sheet)
	PSfx.music("title")
	tree_exiting.connect(func(): PSfx.music(""))
	_build_cast()
	_build_left()
	_build_logo()
	_build_menu()
	_intro()
	# rw11: "Start over" on the season's end card comes here to sign a new bequest
	if Router.current_key == "title" and bool(Router.params.get("new_game", false)):
		Router.params = {}
		open_name_entry.call_deferred()

func _tex_rect(t: Texture2D) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = t
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr

# --- cast key art ---------------------------------------------------------------
## Dot and Benny out front of the mall, Vivian hanging back in the doorway's shadow.
## Uses the VN portraits (idle bob & breathing included); silhouette placeholders if art is missing.
const CAST_LINEUP := [
	# id, expr, x centre, scale, facing, shade
	["vivian", "neutral", 670.0, 0.48, 1.0, Color(0.7, 0.68, 0.74)],
	["dot", "smile", 876.0, 0.54, 1.0, Color(1, 1, 1)],
	["benny", "smile", 1132.0, 0.54, -1.0, Color(1, 1, 1)],
]
var _cast: Array = []

func _build_cast() -> void:
	var layer := Control.new()
	layer.name = "Cast"
	layer.add_to_group("vn_hide_under")   # VN overlay fades our key art out (no double Benny)
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layer)
	for row in CAST_LINEUP:
		var p := VNPortrait.new()
		p.setup(row[0], row[1])
		layer.add_child(p)
		p.stage_scale = float(row[3]) / VNPortrait.DISPLAY_SCALE
		p.set_facing(row[4], true)
		p.position.x = float(row[2]) - p.size.x * 0.5
		# bottom of the bust sits well below the screen edge, so every head stays under the
		# mall's sign board (the shop name must read in full)
		p.set_meta("low", (96.0 if _own_art else 104.0) - p.size.y)
		p.set_focus("speaking", true)
		p._shade = row[5]
		if row[0] == "vivian":
			p._desat = 0.2
		p.modulate.a = 0.0
		_cast.append(p)
	_place_cast()
	resized.connect(_place_cast)

## They stand on the bottom edge of the screen, however tall it is.
func _place_cast() -> void:
	for p in _cast:
		p.base_y = get_viewport_rect().size.y + float(p.get_meta("low"))

func _intro_cast() -> void:
	var i := 0
	for p in _cast:
		var tw := create_tween().set_parallel(true)
		var d := 0.7 + i * 0.22
		p._focus_dy = 60.0
		tw.tween_property(p, "modulate:a", 1.0, 0.5).set_delay(d)
		tw.tween_property(p, "_focus_dy", 0.0, 0.7).set_delay(d).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		i += 1

# --- logo & menu -------------------------------------------------------------
## The logo and the menu, one block in the middle of the sheet's height (all of it at 1280x720).
func _build_left() -> void:
	_left = Control.new()
	_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_left.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	_left.offset_right = 640
	_left.offset_top = -360
	_left.offset_bottom = 360
	add_child(_left)

func _build_logo() -> void:
	_logo = _Logo.new()
	_logo.on_paper = not _own_art
	_logo.position = Vector2(64, 46)
	_logo.size = Vector2(560, 250)
	_left.add_child(_logo)

func _build_menu() -> void:
	_menu = VBoxContainer.new()
	_menu.position = Vector2(92, 300)
	_menu.add_theme_constant_override("separation", 14)
	_left.add_child(_menu)
	var ng := BrassButton.make("New Game", "teal", 320, 70)
	ng.icon_name = "play"
	ng.pressed.connect(_on_new_game)
	_menu.add_child(ng)
	_continue_b = BrassButton.make("Continue", "wood", 320, 70)
	_continue_b.icon_name = "play"
	_continue_b.disabled = not GameState.has_save()
	_continue_b.pressed.connect(_on_continue)
	_menu.add_child(_continue_b)
	var st := BrassButton.make("Settings", "wood", 320, 70)
	st.icon_name = "gear"
	st.pressed.connect(func(): SettingsPanel.open())
	_menu.add_child(st)
	var cr := BrassButton.make("Credits", "wood", 320, 70)
	cr.icon_name = "note"
	cr.pressed.connect(func(): PModal.root_add(Credits.new()))
	_menu.add_child(cr)
	if _continue_b.disabled and _own_art:
		var note := Palette.label("No saved booth yet", Palette.font_ui_bold, 16, Color(Palette.PAPER, 0.85) if _own_art else Palette.INK_SOFT)
		note.add_theme_color_override("font_shadow_color", Color(Palette.INK, 0.7 if _own_art else 0.0))
		note.add_theme_constant_override("shadow_offset_y", 1)
		note.position = Vector2(92 + 330, 300 + 84 + 24) if _own_art else Vector2(150, 300 + 84 + 62)
		_left.add_child(note)
		note.modulate.a = 0.0
		create_tween().tween_property(note, "modulate:a", 1.0, 0.4).set_delay(1.2)
	if not _continue_b.disabled:
		# what Continue picks up: the day and the till, right on the button
		var inf := GameState.save_info(0)
		if not inf.is_empty():
			_continue_b.text = "Continue · Day %d" % int(inf.day)
	var foot := Palette.label("v0.1  ·  Larkspur Falls  ·  Season One", Palette.font_ui_bold, 16, Color(Palette.PAPER, 0.8) if _own_art else Palette.INK_SOFT)
	foot.add_theme_color_override("font_shadow_color", Color(Palette.INK, 0.6 if _own_art else 0.0))
	foot.add_theme_constant_override("shadow_offset_y", 1)
	foot.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	foot.offset_left = 96
	foot.offset_top = -46
	foot.offset_bottom = -22
	add_child(foot)

func _intro() -> void:
	_intro_cast()
	_logo.modulate.a = 0.0
	_logo.position.y -= 18
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_logo, "modulate:a", 1.0, 0.7).set_delay(0.15)
	tw.tween_property(_logo, "position:y", _logo.position.y + 18, 0.9).set_delay(0.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if _fg:
		_fg.pivot_offset = Vector2(640, 500)
		_fg.scale = Vector2(1.03, 1.03)
		if PatinaSettings.less_motion:
			_fg.scale = Vector2.ONE
		tw.tween_property(_fg, "scale", Vector2.ONE, 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await get_tree().process_frame
	var i := 0
	for b in _menu.get_children():
		b.modulate.a = 0.0
		var t2 := create_tween()
		t2.tween_property(b, "modulate:a", 1.0, 0.3).set_delay(0.55 + i * 0.09)
		i += 1

# --- actions -----------------------------------------------------------------
func _on_new_game() -> void:
	if GameState.has_save():
		var ok := await ConfirmDialog.ask("Start a new season?", "Your saved booth will be overwritten the next time you save.", "Start fresh", "Cancel", "rose")
		if not ok:
			return
	open_name_entry()

func open_name_entry() -> PModal:
	var ne: PModal = NameEntry.new()
	PModal.root_add(ne)
	return ne

func _on_continue() -> void:
	if GameState.load_game():
		Router.goto("hub")
	else:
		Toast.show_toast("That save couldn't be opened.", "bad")

# --- ambient animation ------------------------------------------------------------
func _process(delta: float) -> void:
	if PatinaSettings.less_motion:
		return   # clouds, birds and light rest where they are
	_t += delta
	_cloud_x += delta * 9.0
	for b in _birds:
		b.x += b.v * delta
		if b.x > 1340:
			b.x = _rng.randf_range(380, 520)
			b.y = _rng.randf_range(90, 230) if _own_art else _rng.randf_range(20, 70)
	for m in _motes:
		m.y -= m.v * delta
		m.x += sin(_t * 0.6 + m.ph) * 6.0 * delta
		if m.y < 60:
			m.y = 650
			m.x = _rng.randf_range(0, 700)
	if _clouds:
		_clouds.queue_redraw()
	_fx.queue_redraw()

## The art covers the screen: its scale, and where its top-left corner lands.
func _art_xf() -> Array:
	return [ScreenFit.cover_scale(size), ScreenFit.on_art(Vector2.ZERO, size)]

func _draw_clouds() -> void:
	if _cloud_tex == null:
		return
	var xf := _art_xf()
	var k: float = xf[0]
	var off: Vector2 = xf[1]
	var w := 1600.0 * k
	var x := -fmod(_cloud_x, 1600.0) * k
	var col := Color(1, 1, 1, 0.9)
	_clouds.draw_texture_rect(_cloud_tex, Rect2(x + off.x, off.y - 10, w, 420 * k), false, col)
	_clouds.draw_texture_rect(_cloud_tex, Rect2(x + w + off.x, off.y - 10, w, 420 * k), false, col)

func _draw_fx() -> void:
	var xf := _art_xf()
	var k: float = xf[0]
	var off: Vector2 = xf[1]
	var sun := Vector2(330, 462) * k + off
	# legibility scrim on the left (behind logo & menu)
	var w := _fx.size.x
	var h := _fx.size.y
	if _own_art:
		var scrim := PackedVector2Array([Vector2(0, 0), Vector2(620, 0), Vector2(620, h), Vector2(0, h)])
		_fx.draw_polygon(scrim, PackedColorArray([Color(Palette.NIGHT, 0.42), Color(Palette.NIGHT, 0.0), Color(Palette.NIGHT, 0.0), Color(Palette.NIGHT, 0.5)]))
	if _own_art:
		# slow sun rays
		for i in 9:
			var a := -PI * 0.95 + i * 0.22 + sin(_t * 0.15 + i) * 0.03
			var len := 900.0 * k
			var spread := 0.035 + 0.02 * sin(_t * 0.4 + i * 1.7)
			var p1 := sun + Vector2(cos(a - spread), sin(a - spread)) * len
			var p2 := sun + Vector2(cos(a + spread), sin(a + spread)) * len
			var alpha := 0.045 + 0.025 * sin(_t * 0.5 + i)
			_fx.draw_polygon(PackedVector2Array([sun, p1, p2]), PackedColorArray([Color(1, 0.95, 0.75, alpha * 2.0), Color(1, 0.9, 0.7, 0), Color(1, 0.9, 0.7, 0)]))
		Palette.draw_glow(_fx, sun, (110 + sin(_t * 1.1) * 6) * k, Color(1, 0.96, 0.8, 0.5), 8)
		# street lamp & window glow
		var lamp := Vector2(590, 458) * k + off
		Palette.draw_glow(_fx, lamp, (46 + sin(_t * 3.1) * 2.0) * k, Color(1, 0.9, 0.6, 0.55), 7)
		for i in 6:
			var c := Vector2(703 + i * 88, 400) * k + off
			var fl := 0.18 + 0.05 * sin(_t * (1.3 + i * 0.37) + i)
			Palette.draw_glow(_fx, c, 46 * k, Color(1, 0.85, 0.5, fl), 5)
		# festoon bulbs twinkle
		for i in 14:
			var t := float(i * 3) / 40.0
			var bx := (640 + 14 + (1215 - 640 - 28) * t) * k + off.x
			var by := (466 + 10 * absf(sin(t * PI * 4))) * k + off.y
			var tw := 0.35 + 0.3 * sin(_t * 2.4 + i * 1.3)
			_fx.draw_circle(Vector2(bx, by), 9 * k, Color(1, 0.92, 0.6, 0.18 * tw))
			_fx.draw_circle(Vector2(bx, by), 5 * k, Color(1, 0.95, 0.75, 0.3 * tw))
	# dust motes drifting in the light
	for m in _motes:
		var tw := 0.5 + 0.5 * sin(_t * 1.7 + m.ph)
		_fx.draw_circle(Vector2(m.x, m.y) * k + off, m.r, Color(1, 0.95, 0.8, 0.25 + 0.35 * tw))
	# birds
	for b in _birds:
		var flap := sin(_t * 7.0 * b.s + b.ph)
		var p := Vector2(b.x, b.y + sin(_t * 0.8 + b.ph) * 6) * k + off
		var s: float = 10.0 * b.s * k
		var lift := 0.15 + 0.5 * flap
		var pts := PackedVector2Array([p + Vector2(-s, -s * lift * 0.6), p + Vector2(-s * 0.45, -s * lift), p + Vector2(0, s * 0.12),
			p + Vector2(s * 0.45, -s * lift), p + Vector2(s, -s * lift * 0.6)])
		_fx.draw_polyline(pts, Color(Palette.NIGHT, 0.65), 2.0, true)


## Lettering on the mall's sign board (only over our own art).
class _SignText extends Control:
	## Layout in the art's 1280x720 space.
	var cx := 925.0
	var baseline := 319.0
	var font_px := 30.0
	var spacing_px := 5.0
	## Optional enamel plate painted behind the letters (zero size = none).
	var plate := Rect2()
	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		resized.connect(queue_redraw)
	func _draw() -> void:
		var k := ScreenFit.cover_scale(size)
		var at := ScreenFit.on_art(Vector2.ZERO, size)   # the art's corner: the letters stay on its board
		var txt := "THE MAGPIE'S NEST"
		var f: Font = Palette.font_title_black
		var fs := int(font_px * k)
		if fs <= 0:
			return
		if plate.size.x > 0.0:
			var pr := Rect2(at + plate.position * k, plate.size * k)
			var c0 := Color("#2f3943")
			var c1 := Color("#463c46")
			draw_polygon(PackedVector2Array([pr.position, Vector2(pr.end.x, pr.position.y), pr.end, Vector2(pr.position.x, pr.end.y)]),
				PackedColorArray([c0, c0, c1, c1]))
			draw_rect(pr.grow(-4 * k), Color(Palette.BRASS, 0.55), false, 1.5 * k)
			for q in [Vector2(pr.position.x + 12 * k, pr.get_center().y), Vector2(pr.end.x - 12 * k, pr.get_center().y)]:
				var d := 4.5 * k
				draw_colored_polygon(PackedVector2Array([q + Vector2(0, -d), q + Vector2(d, 0), q + Vector2(0, d), q + Vector2(-d, 0)]), Palette.BRASS)
		var spacing := spacing_px * k
		var total := 0.0
		for ch in txt:
			total += f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + spacing
		total -= spacing
		var x := at.x + cx * k - total * 0.5
		var y := at.y + baseline * k
		for ch in txt:
			draw_string(f, Vector2(x + 1.5 * k, y + 2 * k), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, 0.45))
			draw_string(f, Vector2(x, y), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Palette.BRASS_LIGHT)
			x += f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + spacing


## "Patina" wordmark with a brass flourish and subtitle.
class _Logo extends Control:
	var _t := 0.0
	var on_paper := false
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _process(delta: float) -> void:
		_t = PatinaSettings.loop_time(_t + delta)
		queue_redraw()
	## A little magpie perched on the bowl of the "P" (the mall's namesake). Bobs and tail-flicks.
	func _magpie(p: Vector2) -> void:
		var bob := sin(_t * 2.2) * 1.2
		var flick := maxf(0.0, sin(_t * 1.3)) * 0.18
		var ink := Palette.INK
		var black := Color("#1f2530")
		var sheen := Color("#2f6f73")
		var white := Color("#f6f1e6")
		draw_set_transform(p + Vector2(0, bob), 0, Vector2.ONE)
		# tail (long, iridescent), pivoting at the rump
		var tail := PackedVector2Array([Vector2(-6, 2), Vector2(-46, -6 - flick * 60), Vector2(-50, 0 - flick * 60), Vector2(-4, 10)])
		draw_colored_polygon(tail, sheen.darkened(0.25))
		tail.append(tail[0])
		draw_polyline(tail, ink, 2.0, true)
		# body
		var body := PackedVector2Array()
		for i in 25:
			var a := TAU * i / 24.0
			body.append(Vector2(6, 2) + Vector2(cos(a) * 20, sin(a) * 12))
		draw_colored_polygon(body, black)
		# white belly + wing patch
		var belly := PackedVector2Array()
		for i in 13:
			var a := lerpf(0.05, PI * 0.95, i / 12.0)
			belly.append(Vector2(8, 3) + Vector2(cos(a) * 16, sin(a) * 9))
		draw_colored_polygon(belly, white)
		draw_colored_polygon(PackedVector2Array([Vector2(-6, -2), Vector2(10, -6), Vector2(4, 2)]), white)
		body.append(body[0])
		draw_polyline(body, ink, 2.0, true)
		# head + beak + eye
		draw_circle(Vector2(26, -8), 9, black)
		draw_arc(Vector2(26, -8), 9, 0, TAU, 20, ink, 2.0, true)
		draw_colored_polygon(PackedVector2Array([Vector2(33, -11), Vector2(44, -7), Vector2(33, -5)]), ink)
		draw_circle(Vector2(28, -10), 1.8, white)
		# legs gripping the letter
		draw_line(Vector2(4, 13), Vector2(2, 20), ink, 2.0)
		draw_line(Vector2(12, 13), Vector2(14, 20), ink, 2.0)
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

	func _draw() -> void:
		var f: Font = Palette.font_title_black
		var fs := 132
		var txt := "Patina"
		var base := Vector2(6, 132)
		# soft shadow + ink outline, then paper fill with a brass sheen sweeping across
		if on_paper:
			# gilded sign-painter lettering: drop shade, ink keyline, brass body with a bevel
			draw_string_outline(f, base + Vector2(5, 7), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 12, Color(Palette.INK, 0.25))
			draw_string(f, base + Vector2(5, 7), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(Palette.INK, 0.25))
			draw_string_outline(f, base, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 12, Palette.INK)
			draw_string(f, base, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Palette.BRASS_DARK)
			draw_string(f, base + Vector2(-1.5, -2.5), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Palette.BRASS)
			var shine := Palette.BRASS_LIGHT.lerp(Color(1, 0.97, 0.85), clampf(1.0 - absf(fmod(_t * 0.25, 1.6) - 0.8) * 3.0, 0, 1) * 0.8)
			draw_string_outline(f, base + Vector2(-2.5, -4), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 1, Color(shine, 0.8))
			_magpie(base + Vector2(50, -114))
		else:
			draw_string_outline(f, base + Vector2(4, 7), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 14, Color(Palette.INK, 0.35))
			draw_string_outline(f, base, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 12, Palette.INK)
			draw_string(f, base, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Palette.PAPER_LIGHT)
		var w := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var sheen := fmod(_t * 0.25, 1.6) - 0.3
		var col := Palette.BRASS_LIGHT.lerp(Color(1, 0.97, 0.85), clampf(1.0 - absf(sheen - 0.5) * 3.0, 0, 1) * 0.7)
		# flourish rule
		var y := base.y + 30
		draw_line(Vector2(10, y), Vector2(w - 10, y), Palette.INK, 6.0, true)
		draw_line(Vector2(10, y), Vector2(w - 10, y), Palette.BRASS, 3.0, true)
		var c := Vector2(w * 0.5, y)
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -11), c + Vector2(13, 0), c + Vector2(0, 11), c + Vector2(-13, 0)]), Palette.INK)
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -7), c + Vector2(8, 0), c + Vector2(0, 7), c + Vector2(-8, 0)]), col)
		for s in [Vector2(10, y), Vector2(w - 10, y)]:
			draw_circle(s, 6, Palette.INK)
			draw_circle(s, 3.5, Palette.BRASS)
		# subtitle
		var f2: Font = Palette.font_body_italic
		var sub := "An Antique Mall Story"
		var sw := f2.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 31).x
		var sp := Vector2((w - sw) * 0.5, y + 48)
		if on_paper:
			draw_string(f2, sp, sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 31, Palette.INK_SOFT)
		else:
			draw_string_outline(f2, sp + Vector2(0, 2), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 31, 6, Color(Palette.INK, 0.55))
			draw_string(f2, sp, sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 31, Palette.PAPER_LIGHT)


## Parchment sheet down the left edge holding the logo & menu (used over the shared exterior art).
class _Sheet extends Control:
	func _draw() -> void:
		var h := size.y
		# dusk wash so the scene recedes a touch behind the sheet's edge
		draw_polygon(PackedVector2Array([Vector2(440, 0), Vector2(780, 0), Vector2(780, h), Vector2(440, h)]),
			PackedColorArray([Color(Palette.NIGHT, 0.28), Color(Palette.NIGHT, 0.0), Color(Palette.NIGHT, 0.0), Color(Palette.NIGHT, 0.32)]))
		# warm vellum: solid behind the logo & menu, then feathered into the street scene (no hard card edge)
		var core := Color(Palette.PAPER, 0.96)
		var clear := Color(Palette.PAPER, 0.0)
		draw_rect(Rect2(0, 0, 450, h), core)
		var steps := 12
		for i in steps:
			var t0 := float(i) / steps
			var t1 := float(i + 1) / steps
			var x0 := 450.0 + t0 * 190.0
			var x1 := 450.0 + t1 * 190.0
			var a0 := core.lerp(clear, smoothstep(0.0, 1.0, t0))
			var a1 := core.lerp(clear, smoothstep(0.0, 1.0, t1))
			draw_polygon(PackedVector2Array([Vector2(x0, 0), Vector2(x1, 0), Vector2(x1, h), Vector2(x0, h)]), PackedColorArray([a0, a1, a1, a0]))
		# golden-hour light spilling across the paper from the sunny street, shade pooling low-left
		Palette.draw_glow(self, Vector2(560, 150), 520, Color(1.0, 0.82, 0.52, 0.32), 14)
		draw_polygon(PackedVector2Array([Vector2(0, h * 0.55), Vector2(560, h * 0.75), Vector2(560, h), Vector2(0, h)]),
			PackedColorArray([Color(Palette.WOOD_DARK, 0.0), Color(Palette.WOOD_DARK, 0.0), Color(Palette.WOOD_DARK, 0.0), Color(Palette.WOOD_DARK, 0.22)]))
		# a faint magpie-feather watermark
		var c := Vector2(380, 560)
		for i in 9:
			var a := -0.9 + i * 0.06
			draw_line(c, c + Vector2(cos(a), sin(a) - 1.0) * (120 - abs(i - 4) * 10), Color(Palette.INK, 0.04), 3.0, true)
