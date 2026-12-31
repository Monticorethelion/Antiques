extends Node
## Shared colours, fonts, theme & drawing helpers. Owner: P1. See DESIGN.md §3 and ui/README.md.
##
## The global Theme (fonts, brass buttons, paper panels, sliders...) is applied to the root
## Window in _ready(), so every Control in the game inherits it automatically.

signal settings_changed()

# --- palette (DESIGN.md §3) -------------------------------------------------
const INK := Color("#3b2a20")
const PAPER := Color("#f4ead7")
const PAPER_DARK := Color("#e6d5b5")
const WOOD := Color("#8a5a3b")
const WOOD_DARK := Color("#5e3b26")
const BRASS := Color("#c9a24a")
const SAGE := Color("#8fa58a")
const TEAL := Color("#2f6f73")
const ROSE := Color("#c46a5a")
const PLUM := Color("#6b4a6e")
const NIGHT := Color("#24303f")
const MONEY := Color("#4f8a4b")
const DANGER := Color("#b84a3a")

# --- extended tints ---------------------------------------------------------
const INK_SOFT := Color("#6e5646")
const PAPER_LIGHT := Color("#fbf6ea")
const PAPER_SHADE := Color("#d9c49e")
const MANILA := Color("#efdcae")
const BRASS_LIGHT := Color("#ecd07e")
const BRASS_DARK := Color("#8c6b26")
const WOOD_LIGHT := Color("#a8754f")
const GLOW := Color("#ffd98a")
## How wide a scroll bar is. A list that shows one leaves this much room beside what it holds.
const SCROLL_W := 28

static var _inks: Dictionary = {}

## An accent colour for words on paper: the same hue, only as much darker as small print needs to be read
## (4.5 to 1, also on the darker paper). Brass, rose and money green are too pale for that as they are; keep
## those for shapes, stripes and big faces. Not for words on wood, night or a coloured button.
static func ink(c: Color) -> Color:
	var key := c.to_html(false)
	if not _inks.has(key):
		var d := Color(c, 1.0)
		var k := 0.0
		while k < 0.6 and contrast(d, PAPER_DARK) < 4.5:
			k += 0.02
			d = Color(c, 1.0).darkened(k)
		_inks[key] = d
	return Color(_inks[key], c.a)

## How far apart two colours are to the eye (WCAG: 1 to 21).
static func contrast(a: Color, b: Color) -> float:
	var la := a.srgb_to_linear().get_luminance()
	var lb := b.srgb_to_linear().get_luminance()
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)

const WEEKDAYS := ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]

# --- fonts --------------------------------------------------------------------
var font_title: Font = _font("res://fonts/PlayfairDisplay-Variable.ttf")
var font_body: Font = _font("res://fonts/Lora-Variable.ttf")
var font_ui: Font = _font("res://fonts/Nunito-Variable.ttf")
var font_hand: Font = _font("res://fonts/PatrickHand-Regular.ttf")
## Weighted / styled variations of the variable fonts.
var font_title_bold: FontVariation
var font_title_black: FontVariation
var font_title_italic: FontVariation
var font_body_medium: FontVariation
var font_body_bold: FontVariation
var font_body_italic: FontVariation
var font_ui_semibold: FontVariation
var font_ui_bold: FontVariation
var font_ui_black: FontVariation

var theme: Theme
var cast: Dictionary = {}

func _init() -> void:
	font_title_bold = _var(font_title, 700)
	font_title_black = _var(font_title, 900)
	font_title_italic = _var(font_title, 500, 0.18)
	font_body_medium = _var(font_body, 500)
	font_body_bold = _var(font_body, 700)
	font_body_italic = _var(font_body, 450, 0.2)
	font_ui_semibold = _var(font_ui, 600)
	font_ui_bold = _var(font_ui, 800)
	font_ui_black = _var(font_ui, 950)

func _ready() -> void:
	_load_cast()
	theme = build_theme()
	# Controls under CanvasLayers don't inherit the root Window's theme, so also fold our theme
	# into the engine default theme (the last fallback for every Control).
	var dt := ThemeDB.get_default_theme()
	if dt:
		dt.merge_with(theme)
		dt.default_font = theme.default_font
		dt.default_font_size = theme.default_font_size
	ThemeDB.fallback_font = theme.default_font
	ThemeDB.fallback_font_size = theme.default_font_size
	get_tree().root.theme = theme
	PatinaSettings.ensure_loaded()
	PatinaSettings.apply()

func _var(base: Font, wght: int, slant: float = 0.0) -> FontVariation:
	var fv := FontVariation.new()
	fv.base_font = base
	var ts := TextServerManager.get_primary_interface()
	fv.variation_opentype = {ts.name_to_tag("wght"): wght}
	if slant != 0.0:
		# Oblique per the FontVariation docs: Transform2D(1, slant, 0, 1, 0, 0).
		fv.variation_transform = Transform2D(Vector2(1.0, slant), Vector2(0.0, 1.0), Vector2.ZERO)
	return fv

## Fonts are loaded at runtime (not preload()ed) so the autoload still compiles on a fresh
## checkout before the editor has imported fonts/; falls back to reading the raw .ttf.
func _font(path: String) -> Font:
	if ResourceLoader.exists(path):
		var f = load(path)
		if f is Font:
			return f
	var ff := FontFile.new()
	if ff.load_dynamic_font(path) == OK:
		return ff
	return ThemeDB.fallback_font

## The colour of the light at `minute`, blended between the [minute, Color] rows either side of it.
static func at_time(rows: Array, minute: float) -> Color:
	if minute <= rows[0][0]:
		return rows[0][1]
	for i in rows.size() - 1:
		if minute <= rows[i + 1][0]:
			return (rows[i][1] as Color).lerp(rows[i + 1][1], (minute - rows[i][0]) / (rows[i + 1][0] - rows[i][0]))
	return rows[-1][1]

# --- cast -----------------------------------------------------------------
func _load_cast() -> void:
	cast = Stored.json("res://data/cast.json", cast)
	_load_customers()

## Booth customers (data/customers.json) join the cast at startup so they can speak in .vn
## scripts, show up in the VN log and anywhere else, not only inside the booth. The story cast
## wins on an id clash. Portraits: res://art/customers/<id>/<expr>.svg (see PersonArt).
func _load_customers() -> void:
	var custs = Stored.json("res://data/customers.json").get("customers", {})
	if typeof(custs) != TYPE_DICTIONARY:
		return
	for cid in custs:
		if cast.has(cid) or typeof(custs[cid]) != TYPE_DICTIONARY:
			continue
		var c: Dictionary = custs[cid]
		cast[cid] = {"name": c.get("name", str(cid).capitalize()), "full_name": c.get("full_name", ""),
			"color": c.get("color", "#6b5a50"),
			"portrait_dir": "res://art/customers/%s/" % cid, "customer": true,
			"expressions": ["neutral", "smile", "laugh", "worried", "annoyed", "surprised", "thinking"]}

func cast_info(id: String) -> Dictionary:
	return cast.get(id, {})

func cast_color(id: String) -> Color:
	var c = cast_info(id).get("color", "")
	if c is String and c != "":
		return Color(c)
	return INK_SOFT

## Display name for a speaker id. "you" -> the player's name. Unknown ids are shown capitalised.
func cast_name(id: String) -> String:
	if id == "you":
		return str(GameState.player_name) if GameState.player_name != "" else "You"
	var info := cast_info(id)
	if info.has("name"):
		return info.name
	return id.capitalize()

# --- formatting helpers ---------------------------------------------------
const CATEGORY_NAMES := {
	"furniture": "Furniture", "art": "Art", "glass_ceramics": "Glass & Ceramics", "trinkets": "Trinkets",
	"jewelry": "Jewelry", "clothing": "Clothing & Linens", "toys": "Toys & Games", "books_paper": "Books & Paper",
	"clocks_tech": "Clocks & Tech", "kitchenware": "Kitchenware", "tools_signs": "Tools & Signs",
}

func category_name(cat: String) -> String:
	return CATEGORY_NAMES.get(cat, cat.replace("_", " ").capitalize())

func money_str(v: int) -> String:
	var neg := v < 0
	var s := str(absi(v))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-$" if neg else "$") + s + out

func weekday(d: int) -> String:
	return WEEKDAYS[(maxi(d, 1) - 1) % 7]

func weekday_short(d: int) -> String:
	return weekday(d).substr(0, 3)

func time_str(minute: int) -> String:
	var h := (minute / 60) % 24
	var m := minute % 60
	var h12 := h % 12
	if h12 == 0:
		h12 = 12
	return "%d:%02d %s" % [h12, m, "AM" if h < 12 else "PM"]

## Rent for a 1-based week.
func rent_for_week(w: int) -> int:
	return int(GameState.call("rent_for_week", w))

## Days until rent is due, counted from today whatever `_d` says. 0 = due today.
func days_until_rent(_d: int) -> int:
	return int(GameState.call("days_until_rent"))

# --- quick node builders ----------------------------------------------------
func label(text: String, font: Font = null, size: int = 20, color: Color = INK) -> Label:
	var l := Label.new()
	l.text = text
	if font:
		l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

func sb_flat(bg: Color, border: Color = Color.TRANSPARENT, bw: int = 0, radius: int = 8, shadow: int = 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.anti_aliasing = true
	if shadow > 0:
		s.shadow_color = Color(INK, 0.3)
		s.shadow_size = shadow
		s.shadow_offset = Vector2(0, shadow * 0.5)
	return s

func _sb_margin(s: StyleBox, h: float, v: float) -> StyleBox:
	s.content_margin_left = h
	s.content_margin_right = h
	s.content_margin_top = v
	s.content_margin_bottom = v
	return s

var _round_box: StyleBoxFlat

## Draws the line round a shape, back to where it began.
func outline(ci: CanvasItem, pts: PackedVector2Array, col: Color, w: float) -> void:
	var ring := pts.duplicate()
	ring.append(pts[0])
	ci.draw_polyline(ring, col, w, true)

## Draw a filled rounded rectangle on any CanvasItem (anti-aliased). Drawing copies the box's shape, so one
## style box serves every call.
func draw_round_rect(ci: CanvasItem, r: Rect2, radius: float, col: Color, border: Color = Color.TRANSPARENT, bw: int = 0) -> void:
	if _round_box == null:
		_round_box = StyleBoxFlat.new()
		_round_box.anti_aliasing = true
		_round_box.corner_detail = 10
	var s := _round_box
	s.bg_color = col
	s.set_corner_radius_all(int(radius))
	s.set_border_width_all(maxi(bw, 0))
	if bw > 0:
		s.border_color = border
	ci.draw_style_box(s, r)

# --- paper drawing (shared look for every paper surface) ---------------------
## Deckled (torn) rectangle outline, deterministic for a given seed.
func paper_polygon(r: Rect2, seed: int, amp: float = 4.0, step: float = 9.0) -> PackedVector2Array:
	var rng := Make.rng(seed)
	var pts := PackedVector2Array()
	# a zero-size or sliver rect (mid-tween, before layout) would give NaN / self-crossing edges and
	# "triangulation failed" errors: keep the deckle inside a third of the short side
	if r.size.x < 1.0 or r.size.y < 1.0:
		return PackedVector2Array()
	amp = minf(amp, minf(r.size.x, r.size.y) * 0.3)
	step = maxf(step, 1.0)
	var ph := rng.randf() * TAU
	var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	var inward := [Vector2(0, 1), Vector2(-1, 0), Vector2(0, -1), Vector2(1, 0)]
	var c := minf(amp * 0.9, 4.0)
	for e in 4:
		var a: Vector2 = corners[e]
		var b: Vector2 = corners[(e + 1) % 4]
		var dir: Vector2 = (b - a)
		var length := dir.length()
		dir = dir / length
		var n := maxi(2, int(length / step))
		for i in n:
			var t := float(i) / n
			var p := a + dir * (c + (length - 2.0 * c) * t)
			var low := 0.5 + 0.5 * sin(ph + (p.x + p.y) * 0.021)
			var d := amp * (0.35 * low + 0.65 * rng.randf())
			# taper the deckle into the corners so neighbouring edges can never cross (self-crossing
			# outlines are what made the engine's triangulation fail on big sheets)
			var s_along := c + (length - 2.0 * c) * t
			d = minf(d, 0.8 * minf(s_along, length - s_along))
			pts.append(p + inward[e] * d)
	return pts

## A paper sheet's geometry, worked out once: the torn edge, its triangles and the specks depend only on
## what draw_paper is given, and paper is redrawn far more often than it changes.
class Sheet:
	var poly := PackedVector2Array()
	var tris := PackedInt32Array()
	var cols := PackedColorArray()
	var shadows: Array[PackedVector2Array] = []
	var shadow_cols := PackedColorArray()
	var outline := PackedVector2Array()
	var fibres := PackedVector2Array()        # from, to, from, to...
	var specks: Array[Rect2] = []
	var marks := PackedByteArray()            # draw order: 1 a fibre, 0 a speck

const SHEETS_KEPT := 128
var _sheets := {}

func _make_sheet(r: Rect2, seed: int, col: Color, amp: float, alpha: float, sh: float, step: float, shadow_scale: float) -> Sheet:
	var s := Sheet.new()
	var poly := paper_polygon(r, seed, amp, step)
	if poly.size() < 3:
		return s
	# triangulate once ourselves: the engine's draw_polygon re-triangulates every call and, for a long
	# deckled edge with near-collinear runs at some sub-pixel offsets, fails with "triangulation failed".
	# Snapping the points to a quarter pixel fixes those; a plain rectangle is the last resort.
	var tris := Geometry2D.triangulate_polygon(poly)
	if tris.is_empty():
		for i in poly.size():
			poly[i] = poly[i].snapped(Vector2(0.25, 0.25))
		tris = Geometry2D.triangulate_polygon(poly)
	if tris.is_empty():
		poly = PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
		tris = PackedInt32Array([0, 1, 2, 0, 2, 3])
	s.poly = poly
	s.tris = tris
	if sh > 0.0:
		for k in 3:
			var off := Vector2(1.5 + k * 1.5, 2.5 + k * 2.5) * shadow_scale
			var sp := PackedVector2Array()
			for p in poly:
				sp.append(p + off)
			s.shadows.append(sp)
		s.shadow_cols.resize(poly.size())
		s.shadow_cols.fill(Color(INK, 0.11 * sh * alpha))
	var top := col.lightened(0.06)
	var bot := col.darkened(0.045)
	top.a = alpha
	bot.a = alpha
	for p in poly:
		var t := clampf((p.y - r.position.y) / maxf(r.size.y, 1.0), 0.0, 1.0)
		s.cols.append(top.lerp(bot, t))
	s.outline = poly.duplicate()
	s.outline.append(poly[0])
	var rng := Make.rng(seed * 31 + 7)
	var inner := r.grow(-amp - 2.0)
	for i in clampi(int(inner.get_area() * 0.00035), 6, 220):
		var p := Vector2(rng.randf_range(inner.position.x, inner.end.x), rng.randf_range(inner.position.y, inner.end.y))
		var fibre := rng.randf() < 0.3
		s.marks.append(1 if fibre else 0)
		if fibre:
			var ang := rng.randf() * TAU
			var l := rng.randf_range(4, 11)
			s.fibres.append(p)
			s.fibres.append(p + Vector2(cos(ang), sin(ang)) * l)
		else:
			var w := rng.randf_range(1.0, 2.2)
			s.specks.append(Rect2(p, Vector2(w, w)))
	return s

## Draws a paper sheet: soft shadow, gradient fill, torn edge, fibres & specks.
## opts: amp (deckle), shadow (float 0..1), alpha, rule (inner printed border), specks (bool), edge (Color)
func draw_paper(ci: CanvasItem, r: Rect2, seed: int, col: Color = PAPER, opts: Dictionary = {}) -> void:
	var amp: float = opts.get("amp", 4.0)
	var alpha: float = opts.get("alpha", 1.0)
	var sh: float = opts.get("shadow", 1.0)
	var step := float(opts.get("step", 9.0))
	var shadow_scale := float(opts.get("shadow_scale", 1.0))
	var key := [r, seed, col, amp, alpha, sh, step, shadow_scale]
	var s: Sheet = _sheets.get(key)
	if s == null:
		if _sheets.size() >= SHEETS_KEPT:
			_sheets.clear()   # (a sheet that grows or slides makes a new one every frame)
		s = _make_sheet(r, seed, col, amp, alpha, sh, step, shadow_scale)
		_sheets[key] = s
	if s.poly.is_empty():
		return
	var rid := ci.get_canvas_item()
	for sp in s.shadows:
		RenderingServer.canvas_item_add_triangle_array(rid, s.tris, sp, s.shadow_cols)
	RenderingServer.canvas_item_add_triangle_array(rid, s.tris, s.poly, s.cols)
	var edge: Color = opts.get("edge", col.darkened(0.16))
	edge.a = 0.9 * alpha
	ci.draw_polyline(s.outline, edge, 1.4, true)
	if opts.get("rule", false):
		var inset := r.grow(-amp - 9.0)
		ci.draw_rect(inset, Color(col.darkened(0.2), 0.55 * alpha), false, 1.5)
		ci.draw_rect(inset.grow(-4), Color(col.darkened(0.2), 0.3 * alpha), false, 1.0)
	if opts.get("specks", true):
		var fibre_col := Color(col.darkened(0.25), 0.12 * alpha)
		var speck_col := Color(col.darkened(0.3), 0.13 * alpha)
		var f := 0
		var k := 0
		for fibre in s.marks:
			if fibre:
				ci.draw_line(s.fibres[f], s.fibres[f + 1], fibre_col, 1.0, true)
				f += 2
			else:
				ci.draw_rect(s.specks[k], speck_col)
				k += 1

## Soft radial glow made of concentric translucent circles.
func draw_glow(ci: CanvasItem, c: Vector2, radius: float, col: Color, rings: int = 10) -> void:
	for i in rings:
		var t := 1.0 - float(i) / rings
		ci.draw_circle(c, radius * t, Color(col, col.a * (1.0 / rings) * 1.4))

# --- theme --------------------------------------------------------------------
func _circle_tex(d: int, fill: Color, border: Color, bw: float, hi: Color = Color(1, 1, 1, 0.35)) -> ImageTexture:
	var img := Image.create(d, d, false, Image.FORMAT_RGBA8)
	var c := Vector2(d, d) * 0.5
	var rr := d * 0.5 - 1.0
	for y in d:
		for x in d:
			var p := Vector2(x + 0.5, y + 0.5)
			var dist := p.distance_to(c)
			var a := clampf(rr - dist + 0.5, 0.0, 1.0)
			var col := border
			if dist < rr - bw:
				col = fill
				var hd := p.distance_to(c + Vector2(-d * 0.12, -d * 0.14))
				if hd < d * 0.22:
					col = col.lerp(Color(hi, 1.0), hi.a * (1.0 - hd / (d * 0.22)))
			elif dist < rr - bw + 1.0:
				col = border.lerp(fill, clampf(rr - bw + 1.0 - dist, 0, 1) * 0.0)
			col.a *= a
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)

func build_theme() -> Theme:
	var t := Theme.new()
	t.default_font = font_ui_semibold
	t.default_font_size = 18

	t.set_color("font_color", "Label", INK)
	t.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0))

	# Buttons: wood face with brass rim.
	var bn := _sb_margin(sb_flat(WOOD, BRASS, 3, 12, 4), 18, 10)
	var bh := _sb_margin(sb_flat(WOOD_LIGHT, BRASS_LIGHT, 3, 12, 4), 18, 10)
	var bp := _sb_margin(sb_flat(WOOD_DARK, BRASS_DARK, 3, 12, 1), 18, 10)
	var bd := _sb_margin(sb_flat(Color("#a39484"), Color("#8d8174"), 3, 12, 0), 18, 10)
	t.set_stylebox("normal", "Button", bn)
	t.set_stylebox("hover", "Button", bh)
	t.set_stylebox("pressed", "Button", bp)
	t.set_stylebox("hover_pressed", "Button", bp)
	t.set_stylebox("disabled", "Button", bd)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_font("font", "Button", font_ui_bold)
	t.set_font_size("font_size", "Button", 20)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(k, "Button", PAPER)
	t.set_color("font_disabled_color", "Button", Color(PAPER, 0.7))
	t.set_color("font_outline_color", "Button", Color(INK, 0.0))

	# Panels: paper card.
	var pp := _sb_margin(sb_flat(PAPER, PAPER_SHADE, 2, 10, 8), 16, 14)
	t.set_stylebox("panel", "Panel", pp)
	t.set_stylebox("panel", "PanelContainer", pp)

	# LineEdit: paper slip with ink underline.
	var le := sb_flat(PAPER_LIGHT, INK_SOFT, 0, 8)
	le.border_width_bottom = 3
	_sb_margin(le, 14, 10)
	var lef := le.duplicate() as StyleBoxFlat
	lef.border_color = BRASS_DARK
	t.set_stylebox("normal", "LineEdit", le)
	t.set_stylebox("focus", "LineEdit", lef)
	t.set_stylebox("read_only", "LineEdit", le)
	t.set_color("font_color", "LineEdit", INK)
	t.set_color("font_placeholder_color", "LineEdit", Color(INK, 0.4))
	t.set_color("caret_color", "LineEdit", INK)
	t.set_color("selection_color", "LineEdit", Color(BRASS, 0.45))
	t.set_font("font", "LineEdit", font_hand)
	t.set_font_size("font_size", "LineEdit", 30)

	# Sliders: inked groove, brass fill, brass knob.
	var groove := sb_flat(PAPER_DARK, INK_SOFT, 2, 8)
	groove.content_margin_top = 6
	groove.content_margin_bottom = 6
	var fill := sb_flat(BRASS, BRASS_DARK, 2, 8)
	fill.content_margin_top = 6
	fill.content_margin_bottom = 6
	t.set_stylebox("slider", "HSlider", groove)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	var knob := _circle_tex(40, BRASS, INK, 3.0)
	var knob_h := _circle_tex(40, BRASS_LIGHT, INK, 3.0)
	t.set_icon("grabber", "HSlider", knob_h)
	t.set_icon("grabber_highlight", "HSlider", knob_h)
	t.set_icon("grabber_disabled", "HSlider", knob)
	t.set_constant("center_grabber", "HSlider", 1)

	# Progress bars.
	t.set_stylebox("background", "ProgressBar", sb_flat(PAPER_DARK, INK_SOFT, 2, 6))
	t.set_stylebox("fill", "ProgressBar", sb_flat(SAGE, Color(0, 0, 0, 0), 0, 6))
	t.set_color("font_color", "ProgressBar", INK)

	# Scrollbars: wood, wide enough for a thumb (SCROLL_W) and never shorter than twice that.
	for sbn in ["VScrollBar", "HScrollBar"]:
		var sc := sb_flat(Color(INK, 0.08), Color(0, 0, 0, 0), 0, 10)
		_sb_margin(sc, SCROLL_W * 0.5 if sbn == "VScrollBar" else 2.0, SCROLL_W * 0.5 if sbn == "HScrollBar" else 2.0)
		t.set_stylebox("scroll", sbn, sc)
		for g in [["grabber", Color(WOOD, 0.75)], ["grabber_highlight", WOOD], ["grabber_pressed", WOOD_DARK]]:
			# a clear border: the wood is drawn slimmer than what takes the touch
			var gb := sb_flat(g[1], Color(g[1], 0.0), 4, 10)
			_sb_margin(gb, SCROLL_W * 0.5 if sbn == "VScrollBar" else float(SCROLL_W), SCROLL_W * 0.5 if sbn == "HScrollBar" else float(SCROLL_W))
			t.set_stylebox(g[0], sbn, gb)

	# Rich text (dialogue/body copy).
	t.set_color("default_color", "RichTextLabel", INK)
	t.set_font("normal_font", "RichTextLabel", font_body)
	t.set_font("bold_font", "RichTextLabel", font_body_bold)
	t.set_font("italics_font", "RichTextLabel", font_body_italic)
	t.set_font("bold_italics_font", "RichTextLabel", font_body_italic)
	t.set_font_size("normal_font_size", "RichTextLabel", 20)
	t.set_font_size("bold_font_size", "RichTextLabel", 20)
	t.set_font_size("italics_font_size", "RichTextLabel", 20)

	# Check boxes / buttons.
	for cb in ["CheckBox", "CheckButton"]:
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			t.set_color(k, cb, INK)
		t.set_stylebox("normal", cb, StyleBoxEmpty.new())
		t.set_stylebox("pressed", cb, StyleBoxEmpty.new())
		t.set_stylebox("hover", cb, StyleBoxEmpty.new())
		t.set_stylebox("hover_pressed", cb, StyleBoxEmpty.new())
		t.set_stylebox("focus", cb, StyleBoxEmpty.new())

	# Tooltips (not relied upon; touch-first).
	t.set_stylebox("panel", "TooltipPanel", _sb_margin(sb_flat(PAPER_LIGHT, INK, 2, 6), 10, 6))
	t.set_color("font_color", "TooltipLabel", INK)
	return t
