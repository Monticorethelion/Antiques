extends Control
## P6 Swapline (buying) — the app on the phone. Screens: Browse feed, Listing, Chat, Messages, Sell (stub).
## Sellers answer in character (see swap_data.gd); every message costs a few minutes of game time.
## Signals out to the scene: pickup_requested(listing), time_spent(minutes), sell_pressed().
## Dev hooks for shot scripts: listings, chats, open_feed(), open_listing(l), open_chat(l), send(kind, offer).

signal pickup_requested(listing: Dictionary)
signal time_spent(minutes: int)
signal sell_pressed()
signal changed()

const SData := preload("res://scenes/venues/online/swap_data.gd")
const StockDrawer := preload("res://scenes/booth/stock_drawer.gd")
const Photo := preload("res://scenes/venues/online/swap_photo.gd")
const Scroll := preload("res://scenes/venues/online/swap_scroll.gd")
const Kit := preload("res://scenes/venues/thrift/p6_kit.gd")

const W := 592.0
const H := 616.0
const CORAL := Color("#e8735a")
const CORAL_D := Color("#c95a43")
const DEEP := Color("#1f5f63")
const CREAM := Color("#fbf6ee")
const TXT := Color("#2a221c")
const MUTED := Color("#8a7e72")
const LINE := Color("#e6dccd")
const STATUS_TOP := 34.0
const BAR_H := 66.0
const NAV_H := 80.0

var listings: Array = []
var chats: Dictionary = {}
var saved: Array = []
var screen := "feed"
var current: Dictionary = {}
var busy := false
var rng := RandomNumberGenerator.new()
var _root: Control
var _typing := false
var _offer_mode := false
var _offer := 0
var _chat_scroll
var _feed_scroll_pos := 0.0
var _photo_variant := 0
var _strip: Control

func setup(ls: Array, ch: Dictionary, sv: Array) -> void:
	listings = ls
	chats = ch
	saved = sv
	rng.seed = GameState.day * 31 + GameState.minute

func _ready() -> void:
	size = Vector2(W, H)
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_root = Control.new()
	_root.size = size
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	open_feed()

func _draw() -> void:
	draw_rect(Rect2(0, 0, W, H), CREAM)

# ------------------------------------------------------------------------------------------ helpers
func _clear() -> void:
	for c in _root.get_children():
		c.queue_free()
	_offer_mode = false

func _lbl(t: String, font: Font, s: int, col: Color, wrap_w := 0.0) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", s)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrap_w > 0.0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = wrap_w
		l.size.x = wrap_w
	return l

func _btn(t: String, col: Color, r: Rect2, cb: Callable, font_size := 18, text_col := Color.WHITE) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.position = r.position
	b.size = r.size
	b.custom_minimum_size = r.size
	var n := Palette.sb_flat(col, Color.TRANSPARENT, 0, 14)
	var p := Palette.sb_flat(col.darkened(0.15), Color.TRANSPARENT, 0, 14)
	var d := Palette.sb_flat(Color("#cfc6b8"), Color.TRANSPARENT, 0, 14)
	if col == Color.WHITE or col.v > 0.95:
		n = Palette.sb_flat(col, LINE, 2, 14)
		p = Palette.sb_flat(col.darkened(0.06), LINE, 2, 14)
	for k in ["normal", "hover", "focus"]:
		b.add_theme_stylebox_override(k, n)
	b.add_theme_stylebox_override("pressed", p)
	b.add_theme_stylebox_override("hover_pressed", p)
	b.add_theme_stylebox_override("disabled", d)
	b.add_theme_font_override("font", Palette.font_ui_black)
	b.add_theme_font_size_override("font_size", font_size)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, text_col)
	b.add_theme_color_override("font_disabled_color", Color.WHITE)
	b.clip_text = true
	b.pressed.connect(func():
		PSfx.play("click", 1.3, -6.0)
		cb.call())
	_root.add_child(b)
	b.size = r.size
	return b

func _status_bar(dark := false) -> void:
	var c := Control.new()
	c.size = Vector2(W, STATUS_TOP)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col := Color.WHITE if dark else TXT
	c.draw.connect(func():
		if dark:
			c.draw_rect(Rect2(0, 0, W, STATUS_TOP), DEEP)
		var t := Palette.time_str(GameState.minute)
		c.draw_string(Palette.font_ui_black, Vector2(30, 25), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, col)
		for i in 4:
			c.draw_rect(Rect2(W - 112 + i * 8, 22 - i * 4, 5, 5 + i * 4), col)
		c.draw_rect(Rect2(W - 66, 10, 34, 15), col, false, 2.0)
		c.draw_rect(Rect2(W - 63, 13, 22, 9), col)
		c.draw_rect(Rect2(W - 31, 14, 3, 7), col))
	var tk := Timer.new()
	tk.wait_time = 1.0
	tk.autostart = true
	tk.timeout.connect(c.queue_redraw)
	c.add_child(tk)
	_root.add_child(c)

func _app_bar(title: String, back: bool, extra := "") -> void:
	var c := Control.new()
	c.position = Vector2(0, STATUS_TOP)
	c.size = Vector2(W, BAR_H)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		c.draw_rect(Rect2(0, 0, W, BAR_H), DEEP)
		if not back:
			_logo(c, Vector2(22, 13), 1.25)
			c.draw_string(Palette.font_ui_black, Vector2(74, 45), "Swapline", HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color.WHITE)
			var town := "Larkspur Falls"
			c.draw_string(Palette.font_ui_bold, Vector2(W - 24 - Palette.font_ui_bold.get_string_size(town, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x, 42), town, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(1, 1, 1, 0.8))
		else:
			c.draw_polyline(PackedVector2Array([Vector2(38, 20), Vector2(24, 33), Vector2(38, 46)]), Color.WHITE, 4.5, true)
			c.draw_string(Palette.font_ui_black, Vector2(66, 43), title, HORIZONTAL_ALIGNMENT_LEFT, W - 200, 26, Color.WHITE)
			if extra != "":
				c.draw_string(Palette.font_ui_bold, Vector2(W - 24 - Palette.font_ui_bold.get_string_size(extra, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x, 42), extra, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(1, 1, 1, 0.8)))
	_root.add_child(c)
	if back:
		var b := Button.new()
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.position = Vector2(0, STATUS_TOP - 6)
		b.size = Vector2(96, 76)
		var e := StyleBoxEmpty.new()
		for k in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			b.add_theme_stylebox_override(k, e)
		b.pressed.connect(_on_back)
		_root.add_child(b)

static func _logo(c: CanvasItem, p: Vector2, k := 1.0) -> void:
	Palette.draw_round_rect(c, Rect2(p, Vector2(32, 32) * k), 9 * k, CORAL)
	var ctr := p + Vector2(16, 16) * k
	c.draw_arc(ctr, 9 * k, PI * 1.1, PI * 2.05, 14, Color.WHITE, 3.2 * k, true)
	c.draw_arc(ctr, 9 * k, PI * 0.1, PI * 1.05, 14, Color("#ffd9cc"), 3.2 * k, true)
	c.draw_colored_polygon(PackedVector2Array([ctr + Vector2(9, -6) * k, ctr + Vector2(14, 2) * k, ctr + Vector2(4, 2) * k]), Color.WHITE)
	c.draw_colored_polygon(PackedVector2Array([ctr + Vector2(-9, 6) * k, ctr + Vector2(-14, -2) * k, ctr + Vector2(-4, -2) * k]), Color("#ffd9cc"))

const AVATAR_SHADER := """
shader_type canvas_item;
uniform vec2 center;
uniform vec2 win;
uniform vec4 bg : source_color = vec4(0.9, 0.85, 0.8, 1.0);
void fragment() {
	vec2 d = UV - vec2(0.5);
	if (length(d) > 0.5) discard;
	vec4 c = texture(TEXTURE, center + d * win);
	COLOR = vec4(mix(bg.rgb, c.rgb, c.a), 1.0);
}
"""
static var _av_shader: Shader

## Seller avatar: a round crop of their portrait's face (initials if there's no portrait).
func _avatar(seller: Dictionary, d: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(d, d)
	c.size = Vector2(d, d)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var path := SData.SELLER_ART % [SData.art_dir(seller), "neutral"]
	if seller.has("persona") and ResourceLoader.exists(path):
		if _av_shader == null:
			_av_shader = Shader.new()
			_av_shader.code = AVATAR_SHADER
		var t := TextureRect.new()
		t.texture = load(path)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.size = Vector2(d, d)
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var m := ShaderMaterial.new()
		m.shader = _av_shader
		var face := PersonArt.round_box(SData.art_dir(seller))
		m.set_shader_parameter("center", face.get_center() / PersonArt.CANVAS)
		m.set_shader_parameter("win", face.size / PersonArt.CANVAS)
		m.set_shader_parameter("bg", Color(str(seller.color)).lightened(0.35))
		t.material = m
		c.add_child(t)
		var ring := Control.new()
		ring.size = Vector2(d, d)
		ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ring.draw.connect(func(): ring.draw_arc(Vector2(d, d) * 0.5, d * 0.5 - 1, 0, TAU, 40, Color(str(seller.color)), 3.0, true))
		c.add_child(ring)
		return c
	c.draw.connect(func():
		c.draw_circle(Vector2(d, d) * 0.5, d * 0.5, Color(str(seller.color)))
		var t := str(seller.initials)
		var fs := int(d * 0.4)
		var w := Palette.font_ui_black.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		c.draw_string(Palette.font_ui_black, Vector2(d * 0.5 - w * 0.5, d * 0.5 + fs * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE))
	return c

func _bottom_nav(active: String) -> void:
	var c := Control.new()
	c.position = Vector2(0, H - NAV_H)
	c.size = Vector2(W, NAV_H)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var unread := 0
	for id in chats:
		if str(chats[id].status) in ["open", "agreed", "deposit"]:
			unread += 1
	c.draw.connect(func():
		c.draw_rect(Rect2(0, 0, W, NAV_H), Color.WHITE)
		c.draw_line(Vector2(0, 0), Vector2(W, 0), LINE, 2)
		var tabs := [["feed", "Browse", "search"], ["inbox", "Messages", "speech"], ["sell", "Sell", "tag"]]
		for i in 3:
			var x := W / 3.0 * (i + 0.5)
			var on: bool = tabs[i][0] == active
			var col := CORAL if on else MUTED
			if on:
				Palette.draw_round_rect(c, Rect2(x - 56, 8, 112, 36), 18, Color(CORAL, 0.14))
			PIcons.draw(c, tabs[i][2], Vector2(x, 26), 28, col)
			var tw := Palette.font_ui_bold.get_string_size(tabs[i][1], HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
			c.draw_string(Palette.font_ui_bold, Vector2(x - tw * 0.5, 66), tabs[i][1], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, col)
			if tabs[i][0] == "inbox" and unread > 0:
				c.draw_circle(Vector2(x + 20, 14), 12, CORAL)
				var us := str(unread)
				c.draw_string(Palette.font_ui_black, Vector2(x + 20 - Palette.font_ui_black.get_string_size(us, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x * 0.5, 20), us, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE))
	_root.add_child(c)
	for i in 3:
		var key: String = ["feed", "inbox", "sell"][i]
		var b := Button.new()
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.position = Vector2(W / 3.0 * i, H - NAV_H)
		b.size = Vector2(W / 3.0, NAV_H)
		var e := StyleBoxEmpty.new()
		for k in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			b.add_theme_stylebox_override(k, e)
		b.pressed.connect(func():
			if busy:
				return
			PSfx.play("click", 1.3, -8.0)
			if key == "feed":
				open_feed()
			elif key == "inbox":
				open_inbox()
			else:
				open_sell()
				sell_pressed.emit())
		_root.add_child(b)

func chat_for(l: Dictionary) -> Dictionary:
	if not chats.has(l.id):
		chats[l.id] = SData.new_chat(l)
	return chats[l.id]

func status_of(l: Dictionary) -> String:
	if not chats.has(l.id):
		return "new"
	return str(chats[l.id].status)

# ------------------------------------------------------------------------------------------ feed
const PILL_H := 62.0
const ROW_H := 206.0

func open_feed() -> void:
	screen = "feed"
	_clear()
	_status_bar(true)
	_app_bar("", false)
	# search pill + caption
	var pill := Control.new()
	pill.position = Vector2(0, STATUS_TOP + BAR_H)
	pill.size = Vector2(W, PILL_H)
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var n_new := 0
	for l in listings:
		if bool(l.is_new):
			n_new += 1
	pill.draw.connect(func():
		pill.draw_rect(Rect2(0, 0, W, PILL_H), DEEP)
		Palette.draw_round_rect(pill, Rect2(18, 2, W - 200, 46), 23, Color.WHITE)
		PIcons.draw(pill, "search", Vector2(46, 25), 24, MUTED)
		pill.draw_string(Palette.font_ui_semibold, Vector2(70, 33), "Search antiques...", HORIZONTAL_ALIGNMENT_LEFT, W - 280, 19, MUTED)
		var nt := "%d new" % n_new
		Palette.draw_round_rect(pill, Rect2(W - 168, 6, 150, 38), 19, CORAL)
		pill.draw_string(Palette.font_ui_black, Vector2(W - 93 - Palette.font_ui_black.get_string_size(nt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x * 0.5, 32), nt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE))
	_root.add_child(pill)
	var sc = Scroll.new()
	sc.position = Vector2(0, STATUS_TOP + BAR_H + PILL_H)
	sc.size = Vector2(W, H - NAV_H - (STATUS_TOP + BAR_H + PILL_H))
	_root.add_child(sc)
	for i in listings.size():
		var l: Dictionary = listings[i]
		var card := _feed_card(l, W - 24, ROW_H - 12)
		card.position = Vector2(12, 12 + i * ROW_H)
		sc.content.add_child(card)
		sc.add_hit(card, open_listing.bind(l))
	sc.content_h = 12 + listings.size() * ROW_H + 8
	sc.scroll = clampf(_feed_scroll_pos, 0.0, sc.max_scroll())
	sc.content.position.y = -sc.scroll
	sc.tree_exiting.connect(func(): _feed_scroll_pos = sc.scroll)
	_bottom_nav("feed")
	changed.emit()

## One listing row: the seller's photo on the left, price / title / distance on the right.
func _feed_card(l: Dictionary, cw: float, ch: float) -> Control:
	var card := Control.new()
	card.size = Vector2(cw, ch)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pw := 222.0
	var ph = Photo.new()
	ph.setup(l, 0)
	ph.position = Vector2(0, 0)
	ph.size = Vector2(pw, ch)
	var st := status_of(l)
	card.draw.connect(func():
		Palette.draw_round_rect(card, Rect2(Vector2(1, 4), card.size), 16, Color(0, 0, 0, 0.1))
		Palette.draw_round_rect(card, Rect2(Vector2.ZERO, card.size), 16, Color.WHITE))
	card.add_child(ph)
	var info := Control.new()
	info.position = Vector2(pw + 18, 0)
	info.size = Vector2(cw - pw - 30, ch)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tw_ := cw - pw - 30
	info.draw.connect(func():
		info.draw_string(Palette.font_ui_black, Vector2(0, 40), "$%d" % int(l.price), HORIZONTAL_ALIGNMENT_LEFT, -1, 32, TXT)
		var lines := Kit.wrap(Palette.font_ui_bold, str(l.title), 22, tw_)
		for k in mini(3, lines.size()):
			var t: String = lines[k]
			if k == 2 and lines.size() > 3:
				t = t + "..."
			info.draw_string(Palette.font_ui_bold, Vector2(0, 74 + k * 28), t, HORIZONTAL_ALIGNMENT_LEFT, tw_, 22, TXT)
		info.draw_string(Palette.font_ui_semibold, Vector2(0, ch - 18), "%.1f mi · %s" % [float(l.dist), str(l.posted)], HORIZONTAL_ALIGNMENT_LEFT, tw_, 18, MUTED))
	card.add_child(info)
	# badges
	var badge := ""
	var bcol := CORAL
	match st:
		"agreed", "deposit":
			badge = "PENDING"
			bcol = Color("#c9a24a")
		"done":
			badge = "YOURS"
			bcol = Color("#4f8a4b")
		"blocked", "ghosted", "noshow", "walked", "closed":
			badge = "GONE"
			bcol = MUTED
		_:
			if bool(l.is_new):
				badge = "NEW"
	if badge != "":
		var b := Control.new()
		b.position = Vector2(10, 10)
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.draw.connect(func():
			var w := Palette.font_ui_black.get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 20
			Palette.draw_round_rect(b, Rect2(0, 0, w, 28), 14, bcol)
			b.draw_string(Palette.font_ui_black, Vector2(10, 21), badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE))
		card.add_child(b)
	if saved.has(l.id):
		var hrt := Control.new()
		hrt.position = Vector2(pw - 42, 10)
		hrt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hrt.draw.connect(func():
			hrt.draw_circle(Vector2(16, 16), 16, Color(1, 1, 1, 0.92))
			_heart(hrt, Vector2(16, 17), 9, CORAL))
		card.add_child(hrt)
	return card

static func _heart(c: CanvasItem, p: Vector2, r: float, col: Color) -> void:
	c.draw_circle(p + Vector2(-r * 0.5, -r * 0.2), r * 0.6, col)
	c.draw_circle(p + Vector2(r * 0.5, -r * 0.2), r * 0.6, col)
	c.draw_colored_polygon(PackedVector2Array([p + Vector2(-r * 1.05, 0), p + Vector2(r * 1.05, 0), p + Vector2(0, r * 1.1)]), col)

# ------------------------------------------------------------------------------------------ listing
func open_listing(l: Dictionary) -> void:
	screen = "listing"
	current = l
	_clear()
	_photo_variant = 0
	ItemDB.note_tag(str(l.shown_id), int(l.price), "online", int(l.get("wave", 0)) / 2)
	if not bool((l.inst as Dictionary).get("misdescribed", false)):
		GameState.specialist_peek(l.inst)   # a specialty reads even a blurry photo
	_status_bar(true)
	_app_bar("Listing", true, "%.1f mi away" % float(l.dist))
	var bar_h := 100.0
	var sc = Scroll.new()
	sc.position = Vector2(0, STATUS_TOP + BAR_H)
	sc.size = Vector2(W, H - bar_h - (STATUS_TOP + BAR_H))
	_root.add_child(sc)
	var chat: Dictionary = chats.get(l.id, {})
	var extra := bool(chat.get("extra_photo", false))
	var PH := 236.0
	var ph = Photo.new()
	ph.setup(l, 0)
	ph.size = Vector2(W, PH)
	sc.content.add_child(ph)
	var ph2 = null
	if extra:
		ph2 = Photo.new()
		ph2.setup(l, 1)
		ph2.size = Vector2(W, PH)
		ph2.visible = false
		sc.content.add_child(ph2)
	var dots := Control.new()
	dots.position = Vector2(0, PH - 44)
	dots.size = Vector2(W, 36)
	dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var n_ph := 2 if extra else 1
	dots.draw.connect(func():
		Palette.draw_round_rect(dots, Rect2(W - 92, 0, 76, 32), 16, Color(0, 0, 0, 0.5))
		dots.draw_string(Palette.font_ui_bold, Vector2(W - 78, 23), "%d / %d" % [_photo_variant + 1, n_ph], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE))
	sc.content.add_child(dots)
	sc.add_hit(ph, func():
		if ph2 == null:
			Toast.show_toast("Only one photo. Ask the seller for another.", "info", "eye")
			return
		_photo_variant = 1 - _photo_variant
		ph.visible = _photo_variant == 0
		ph2.visible = _photo_variant == 1
		dots.queue_redraw())
	var y := PH + 14.0
	var price := _lbl("$%d" % int(l.price), Palette.font_ui_black, 40, TXT)
	price.position = Vector2(24, y)
	sc.content.add_child(price)
	var heart := Control.new()
	heart.position = Vector2(W - 92, y)
	heart.size = Vector2(68, 64)
	heart.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heart.draw.connect(func():
		heart.draw_circle(Vector2(34, 32), 30, Color.WHITE)
		heart.draw_arc(Vector2(34, 32), 30, 0, TAU, 32, LINE, 2.5)
		if saved.has(l.id):
			_heart(heart, Vector2(34, 33), 14, CORAL)
		else:
			_heart(heart, Vector2(34, 33), 14, LINE))
	sc.content.add_child(heart)
	sc.add_hit(heart, func():
		if saved.has(l.id):
			saved.erase(l.id)
		else:
			saved.append(l.id)
			PSfx.play("pop", 1.4, -8.0)
		heart.queue_redraw())
	y += 60
	var title := _lbl(str(l.title), Palette.font_ui_bold, 26, TXT, W - 48)
	title.position = Vector2(24, y)
	sc.content.add_child(title)
	y += _text_h(str(l.title), Palette.font_ui_bold, 26, W - 48) + 6
	var meta := _lbl("Listed %s · %.1f mi away · pickup only" % [str(l.posted), float(l.dist)], Palette.font_ui_semibold, 18, MUTED)
	meta.position = Vector2(24, y)
	sc.content.add_child(meta)
	y += 40
	sc.content.add_child(_hr(y))
	y += 16
	var dh := _lbl("Description", Palette.font_ui_black, 21, TXT)
	dh.position = Vector2(24, y)
	sc.content.add_child(dh)
	y += 34
	var desc := _lbl(str(l.desc), Palette.font_ui_semibold, 20, TXT, W - 48)
	desc.position = Vector2(24, y)
	sc.content.add_child(desc)
	y += _text_h(str(l.desc), Palette.font_ui_semibold, 20, W - 48) + 18
	sc.content.add_child(_hr(y))
	y += 18
	var sel: Dictionary = l.seller
	var av := _avatar(sel, 72)
	av.position = Vector2(24, y)
	sc.content.add_child(av)
	var sn := _lbl(str(sel.name), Palette.font_ui_black, 24, TXT)
	sn.position = Vector2(112, y + 2)
	sc.content.add_child(sn)
	var stars := Control.new()
	stars.position = Vector2(112, y + 40)
	stars.size = Vector2(360, 28)
	stars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stars.draw.connect(func():
		var r := float(sel.rating)
		for k in 5:
			var col := Color("#e8b84a") if r >= k + 0.75 else (Color("#efd9a0") if r >= k + 0.25 else LINE)
			stars.draw_colored_polygon(Kit.star_points(Vector2(12 + k * 24, 13), 11, 4.8), col)
		var t := ("(%d reviews)" % int(sel.reviews)) if int(sel.reviews) > 0 else "No reviews yet"
		stars.draw_string(Palette.font_ui_bold, Vector2(134, 20), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, MUTED))
	sc.content.add_child(stars)
	y += 86
	var sj := _lbl("%s  ·  %s" % [str(sel.joined), str(sel.reply)], Palette.font_ui_semibold, 18, MUTED, W - 48)
	sj.position = Vector2(24, y)
	sc.content.add_child(sj)
	y += _text_h("%s  ·  %s" % [str(sel.joined), str(sel.reply)], Palette.font_ui_semibold, 18, W - 48) + 24
	sc.content_h = y
	# bottom action bar
	var bar := ColorRect.new()
	bar.color = Color.WHITE
	bar.position = Vector2(0, H - bar_h)
	bar.size = Vector2(W, bar_h)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(bar)
	var line := ColorRect.new()
	line.color = LINE
	line.position = Vector2(0, H - bar_h)
	line.size = Vector2(W, 2)
	_root.add_child(line)
	var st := status_of(l)
	var label := "Message seller"
	if st != "new":
		label = "Open chat"
	_btn(label, CORAL, Rect2(20, H - bar_h + 14, W - 40, 72), open_chat.bind(l), 26)
	changed.emit()

func _hr(y: float) -> Control:
	var c := ColorRect.new()
	c.color = LINE
	c.position = Vector2(24, y)
	c.size = Vector2(W - 48, 2)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

func _text_h(t: String, f: Font, s: int, w: float) -> float:
	return Kit.wrap(f, t, s, w).size() * (s * 1.36)

# ------------------------------------------------------------------------------------------ inbox
func open_inbox() -> void:
	screen = "inbox"
	_clear()
	_status_bar(true)
	_app_bar("", false)
	# "your deals" summary card: what's agreed, what's pending, time left today
	var head := Control.new()
	head.position = Vector2(0, STATUS_TOP + BAR_H)
	head.size = Vector2(W, 112)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var n_agreed := 0
	var n_open := 0
	var n_done := 0
	for id in chats:
		var stt := str(chats[id].status)
		if stt in ["agreed", "deposit"]:
			n_agreed += 1
		elif stt == "open":
			n_open += 1
		elif stt == "done":
			n_done += 1
	head.draw.connect(func():
		head.draw_rect(Rect2(0, 0, W, 112), DEEP)
		head.draw_string(Palette.font_ui_black, Vector2(24, 40), "Messages", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color.WHITE)
		var left := GameState.minutes_left_today()
		var lt := ("%dh %02dm left today" % [left / 60, left % 60]) if left >= 60 else "%dm left today" % maxi(0, left)
		head.draw_string(Palette.font_ui_bold, Vector2(W - 24 - Palette.font_ui_bold.get_string_size(lt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x, 38), lt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("#ffd9cc"))
		var chips := [["%d chatting" % n_open, Color("#2f7f84")], ["%d deal%s agreed" % [n_agreed, "" if n_agreed == 1 else "s"], Color("#c9a24a")],
			["%d bought" % n_done, Color("#4f8a4b")]]
		var x := 24.0
		for ch in chips:
			var t: String = ch[0]
			var w := Palette.font_ui_black.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 28
			Palette.draw_round_rect(head, Rect2(x, 58, w, 38), 19, ch[1])
			head.draw_string(Palette.font_ui_black, Vector2(x + 14, 84), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)
			x += w + 10)
	_root.add_child(head)
	var top := STATUS_TOP + BAR_H + 112
	var sc = Scroll.new()
	sc.position = Vector2(0, top)
	sc.size = Vector2(W, H - NAV_H - top)
	_root.add_child(sc)
	var y := 0.0
	var RH := 112.0
	# agreed deals first, then open chats, then the rest
	var order := {"agreed": 0, "deposit": 0, "open": 1, "new": 1, "done": 2}
	var rows: Array = []
	for l in listings:
		if chats.has(l.id):
			rows.append(l)
	rows.sort_custom(func(a, b): return int(order.get(str(chats[a.id].status), 3)) < int(order.get(str(chats[b.id].status), 3)))
	for l in rows:
		var c: Dictionary = chats[l.id]
		var row := Control.new()
		row.position = Vector2(0, y)
		row.size = Vector2(W, RH)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var msgs: Array = c.msgs
		var last := "" if msgs.is_empty() else str(msgs[-1].get("text", "Photo"))
		var st := str(c.status)
		row.draw.connect(func():
			if st in ["agreed", "deposit"]:
				row.draw_rect(Rect2(0, 0, W, RH), Color("#fff4dc"))
			row.draw_line(Vector2(108, RH - 1), Vector2(W, RH - 1), LINE, 2)
			row.draw_string(Palette.font_ui_black, Vector2(108, 36), str(l.seller.name), HORIZONTAL_ALIGNMENT_LEFT, W - 290, 22, TXT)
			row.draw_string(Palette.font_ui_bold, Vector2(108, 64), StockDrawer.fit(Palette.font_ui_bold, str(l.title), 18, W - 130), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, MUTED)
			row.draw_string(Palette.font_ui_semibold, Vector2(108, 94), StockDrawer.fit(Palette.font_ui_semibold, last, 19, W - 130), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, TXT)
			var tag: String = {"agreed": "Deal: $%d" % int(c.agreed), "deposit": "Wants deposit", "blocked": "Blocked", "ghosted": "No reply", "done": "Bought $%d" % int(c.agreed),
				"noshow": "No-show", "walked": "Passed", "closed": "Closed", "open": "Chatting"}.get(st, "")
			if tag != "":
				var tw := Palette.font_ui_black.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 22
				var tc: Color = {"agreed": Color("#4f8a4b"), "done": Color("#4f8a4b"), "deposit": Color("#c9a24a"), "open": DEEP}.get(st, MUTED)
				Palette.draw_round_rect(row, Rect2(W - tw - 18, 14, tw, 30), 15, tc)
				row.draw_string(Palette.font_ui_black, Vector2(W - tw - 7, 35), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE))
		var av := _avatar(l.seller, 72)
		av.position = Vector2(20, 20)
		row.add_child(av)
		sc.content.add_child(row)
		sc.add_hit(row, open_chat.bind(l))
		y += RH
	if y == 0.0:
		var e := _lbl("No conversations yet. Find something you like and message the seller.", Palette.font_ui_semibold, 21, MUTED, W - 80)
		e.position = Vector2(40, 40)
		sc.content.add_child(e)
	sc.content_h = y
	_bottom_nav("inbox")
	changed.emit()

func open_sell() -> void:
	screen = "sell"
	_clear()
	_status_bar(true)
	_app_bar("", false)
	var c := Control.new()
	c.position = Vector2(0, STATUS_TOP + BAR_H)
	c.size = Vector2(W, H - NAV_H - STATUS_TOP - BAR_H)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var ctr := Vector2(W * 0.5, 84)
		c.draw_circle(ctr, 70, Color("#ffe4da"))
		Palette.draw_round_rect(c, Rect2(ctr + Vector2(-44, -52), Vector2(88, 104)), 12, CORAL)
		c.draw_rect(Rect2(ctr + Vector2(-34, -42), Vector2(68, 52)), Color.WHITE)
		PIcons.draw(c, "tag", ctr + Vector2(0, -16), 36, CORAL)
		c.draw_string(Palette.font_ui_black, ctr + Vector2(-26, 40), "$$$", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE))
	_root.add_child(c)
	var t := _lbl("Sell on Swapline", Palette.font_ui_black, 30, TXT)
	t.position = Vector2(0, STATUS_TOP + BAR_H + 166)
	t.size.x = W
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_root.add_child(t)
	var d := _lbl("List pieces from your inventory, answer buyers and take offers. Same app, same account.", Palette.font_ui_semibold, 21, MUTED, W - 100)
	d.position = Vector2(50, STATUS_TOP + BAR_H + 210)
	d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_root.add_child(d)
	_btn("Manage my listings", CORAL, Rect2(40, H - NAV_H - 96, W - 80, 72), func(): sell_pressed.emit(), 24)
	_bottom_nav("sell")
	changed.emit()

func _on_back() -> void:
	if busy:
		return
	PSfx.play("click", 1.2, -8.0)
	match screen:
		"chat":
			if current.is_empty():
				open_inbox()
			else:
				open_listing(current)
		_:
			open_feed()

# ------------------------------------------------------------------------------------------ chat
const STRIP_H := 84.0

func open_chat(l: Dictionary) -> void:
	screen = "chat"
	current = l
	var chat := chat_for(l)
	_clear()
	_status_bar(true)
	# header with avatar
	var hdr := Control.new()
	hdr.position = Vector2(0, STATUS_TOP)
	hdr.size = Vector2(W, BAR_H)
	hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var online_txt: String = {"clueless": "Active 20 min ago", "savvy": "Active now", "flaky": "Active yesterday", "scammer": "Active now", "sentimental": "Active 2 hrs ago"}[l.persona]
	hdr.draw.connect(func():
		hdr.draw_rect(Rect2(0, 0, W, BAR_H), DEEP)
		hdr.draw_polyline(PackedVector2Array([Vector2(34, 20), Vector2(20, 33), Vector2(34, 46)]), Color.WHITE, 4.5, true)
		hdr.draw_string(Palette.font_ui_black, Vector2(120, 30), str(l.seller.name), HORIZONTAL_ALIGNMENT_LEFT, W - 140, 23, Color.WHITE)
		hdr.draw_string(Palette.font_ui_bold, Vector2(120, 55), online_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(1, 1, 1, 0.75)))
	_root.add_child(hdr)
	var av := _avatar(l.seller, 52)
	av.position = Vector2(56, STATUS_TOP + 7)
	_root.add_child(av)
	var bk := Button.new()
	bk.flat = true
	bk.focus_mode = Control.FOCUS_NONE
	bk.position = Vector2(0, STATUS_TOP - 6)
	bk.size = Vector2(112, 76)
	var em := StyleBoxEmpty.new()
	for k in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		bk.add_theme_stylebox_override(k, em)
	bk.pressed.connect(_on_back)
	_root.add_child(bk)
	# item strip
	var strip := Control.new()
	strip.position = Vector2(0, STATUS_TOP + BAR_H)
	strip.size = Vector2(W, STRIP_H)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.draw.connect(func():
		strip.draw_rect(Rect2(0, 0, W, STRIP_H), Color.WHITE)
		strip.draw_line(Vector2(0, STRIP_H - 1), Vector2(W, STRIP_H - 1), LINE, 2)
		strip.draw_string(Palette.font_ui_bold, Vector2(96, 34), StockDrawer.fit(Palette.font_ui_bold, str(l.title), 20, W - 112), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, TXT)
		var st := str(chat.status)
		var t := "Asking $%d" % int(chat.ask)
		var col := MUTED
		if st == "agreed" or st == "deposit":
			t = "Agreed: $%d" % int(chat.agreed)
			col = Color("#4f8a4b")
		elif st == "done":
			t = "Bought for $%d" % int(chat.agreed)
			col = Color("#4f8a4b")
		elif int(chat.ask) < int(l.price):
			t = "Asking $%d  (was $%d)" % [int(chat.ask), int(l.price)]
		strip.draw_string(Palette.font_ui_black, Vector2(96, 64), t, HORIZONTAL_ALIGNMENT_LEFT, W - 112, 21, col))
	_root.add_child(strip)
	_strip = strip
	var th = Photo.new()
	th.setup(l, 0)
	th.position = Vector2(14, STATUS_TOP + BAR_H + 8)
	th.size = Vector2(68, 68)
	_root.add_child(th)
	# messages
	_chat_scroll = Scroll.new()
	var top := STATUS_TOP + BAR_H + STRIP_H
	_chat_scroll.position = Vector2(0, top)
	_root.add_child(_chat_scroll)
	_render_messages()
	_render_composer()
	if is_instance_valid(_strip):
		_strip.queue_redraw()
	changed.emit()

const CHIP_H := 68.0

func _composer_h() -> float:
	if _offer_mode:
		return 196.0
	var n := chip_options().size()
	if n == 0:
		return 150.0
	if n <= 2:
		return 16.0 + n * (CHIP_H + 8)
	return 16.0 + ceil(n / 2.0) * (CHIP_H + 8)

func _render_messages() -> void:
	var sc = _chat_scroll
	if sc == null or not is_instance_valid(sc):
		return
	var top := STATUS_TOP + BAR_H + STRIP_H
	sc.size = Vector2(W, H - top - _composer_h())
	sc.clear()
	var chat := chat_for(current)
	var y := 14.0
	var day_l := _lbl("Today", Palette.font_ui_bold, 17, MUTED)
	day_l.position = Vector2(W * 0.5 - 22, y)
	sc.content.add_child(day_l)
	y += 34
	for m in chat.msgs:
		var b := _bubble(m)
		var mine := str(m.from) == "me"
		if str(m.from) == "sys":
			b.position = Vector2(W * 0.5 - b.size.x * 0.5, y)
		else:
			b.position = Vector2(W - b.size.x - 16 if mine else 16, y)
		sc.content.add_child(b)
		y += b.size.y + 10
	if _typing:
		var t := Control.new()
		t.position = Vector2(16, y)
		t.size = Vector2(92, 46)
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.draw.connect(func():
			Palette.draw_round_rect(t, Rect2(0, 0, 92, 46), 23, Color("#efe7da"))
			var ph := PatinaSettings.loop_time(Time.get_ticks_msec() / 160.0)
			for k in 3:
				t.draw_circle(Vector2(26 + k * 20, 23 + sin(ph - k) * 4), 6, MUTED))
		t.set_process(true)
		sc.content.add_child(t)
		var tk := Timer.new()
		tk.wait_time = 0.05
		tk.autostart = true
		tk.timeout.connect(t.queue_redraw)
		t.add_child(tk)
		y += 56
	sc.content_h = y + 8
	sc.scroll_to_end()

func _bubble(m: Dictionary) -> Control:
	var from := str(m.from)
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if m.has("photo"):
		var ph = Photo.new()
		ph.setup(current, int(m.photo))
		ph.size = Vector2(300, 240)
		ph.position = Vector2(6, 6)
		c.size = Vector2(312, 252)
		c.draw.connect(func(): Palette.draw_round_rect(c, Rect2(Vector2.ZERO, c.size), 18, Color("#efe7da")))
		c.add_child(ph)
		return c
	var text := str(m.text)
	if from == "sys":
		var w := Palette.font_ui_bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		c.size = Vector2(w + 32, 34)
		c.draw.connect(func():
			Palette.draw_round_rect(c, Rect2(Vector2.ZERO, c.size), 17, Color("#f0e8dc"))
			c.draw_string(Palette.font_ui_bold, Vector2(16, 24), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, MUTED))
		return c
	var maxw := 420.0
	var f := Palette.font_ui_semibold
	var fs := 20
	var lh := 27.0
	var lines := Kit.wrap(f, text, fs, maxw - 36)
	var w2 := 0.0
	for ln in lines:
		w2 = maxf(w2, f.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
	c.size = Vector2(w2 + 36, lines.size() * lh + 22)
	var mine := from == "me"
	var offer_tag := bool(m.get("offer", false))
	c.draw.connect(func():
		var bg := CORAL if mine else Color("#efe7da")
		if offer_tag:
			bg = DEEP
		Palette.draw_round_rect(c, Rect2(Vector2.ZERO, c.size), 22, bg)
		var col := Color.WHITE if (mine or offer_tag) else TXT
		for k in lines.size():
			c.draw_string(f, Vector2(18, 31 + k * lh), lines[k], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col))
	return c

func _render_composer() -> void:
	for n in get_tree().get_nodes_in_group("p6_composer"):
		n.queue_free()
	var ch := _composer_h()
	var y0 := H - ch
	var bg := ColorRect.new()
	bg.color = Color.WHITE
	bg.position = Vector2(0, y0)
	bg.size = Vector2(W, ch)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_to_group("p6_composer")
	_root.add_child(bg)
	var ln := ColorRect.new()
	ln.color = LINE
	ln.position = Vector2(0, y0)
	ln.size = Vector2(W, 2)
	ln.add_to_group("p6_composer")
	_root.add_child(ln)
	if _chat_scroll and is_instance_valid(_chat_scroll):
		_chat_scroll.size.y = H - (STATUS_TOP + BAR_H + STRIP_H) - ch
		_chat_scroll.scroll_to_end()
	var chat := chat_for(current)
	var st := str(chat.status)
	if _offer_mode:
		var cap := _lbl("Your offer (they're asking $%d)" % int(chat.ask), Palette.font_ui_bold, 19, MUTED)
		cap.position = Vector2(22, y0 + 12)
		cap.add_to_group("p6_composer")
		_root.add_child(cap)
		var step := Kit.step_for(int(chat.ask))
		var minus := _btn("-", Color.WHITE, Rect2(18, y0 + 44, 96, 68), func():
			_offer = maxi(1, _offer - step)
			_render_composer(), 38, TXT)
		minus.add_to_group("p6_composer")
		var val := _lbl("$%d" % _offer, Palette.font_ui_black, 44, DEEP)
		val.position = Vector2(124, y0 + 46)
		val.size.x = W - 248
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		val.add_to_group("p6_composer")
		_root.add_child(val)
		var plus := _btn("+", Color.WHITE, Rect2(W - 114, y0 + 44, 96, 68), func():
			_offer = mini(int(chat.ask), _offer + step)
			_render_composer(), 38, TXT)
		plus.add_to_group("p6_composer")
		var cancel := _btn("Cancel", Color.WHITE, Rect2(18, y0 + 120, 170, 68), func():
			_offer_mode = false
			_refresh_chat(), 22, TXT)
		cancel.add_to_group("p6_composer")
		var send_b := _btn("Send offer $%d" % _offer, DEEP, Rect2(200, y0 + 120, W - 218, 68), func(): send("offer", _offer), 23)
		send_b.add_to_group("p6_composer")
		return
	var opts: Array = chip_options()
	if opts.is_empty():
		var why: String = {"blocked": "%s blocked you." % str(current.seller.name), "ghosted": "They've stopped replying.",
			"done": "You bought this. Nice find.", "noshow": "They never showed.", "walked": "You passed on this one.",
			"closed": "Conversation closed."}.get(st, "")
		var l := _lbl(why, Palette.font_ui_bold, 21, MUTED, W - 60)
		l.position = Vector2(30, y0 + 16)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_to_group("p6_composer")
		_root.add_child(l)
		var more := _btn("Keep browsing", Color.WHITE, Rect2(16, y0 + 62, W - 32, CHIP_H), open_feed, 22, TXT)
		more.add_to_group("p6_composer")
		return
	var full := opts.size() <= 2
	var cw := (W - 40) / 2.0
	for i in opts.size():
		var o: Array = opts[i]
		var r := Rect2(16, y0 + 10 + i * (CHIP_H + 8), W - 32, CHIP_H) if full else Rect2(16 + (i % 2) * (cw + 8), y0 + 10 + (i / 2) * (CHIP_H + 8), cw, CHIP_H)
		if not full and i == opts.size() - 1 and opts.size() % 2 == 1:
			r = Rect2(16, r.position.y, W - 32, CHIP_H)
		var col: Color = o[2] if o.size() > 2 else Color.WHITE
		var b := _btn(str(o[0]), col, r, func(): _chip(str(o[1])), 20 if not full else 22, Color.WHITE if col != Color.WHITE else TXT)
		b.add_to_group("p6_composer")
		b.disabled = _typing

## [label, kind, colour?] options for the current chat.
func chip_options() -> Array:
	var chat := chat_for(current)
	var st := str(chat.status)
	var asked: Dictionary = chat.asked
	match st:
		"new", "open":
			var o: Array = []
			if not asked.has("avail"):
				o.append(["Still available?", "avail"])
			if not asked.has("damage"):
				o.append(["Any damage?", "damage"])
			if not asked.has("photo"):
				o.append(["Another photo?", "photo"])
			o.append(["Make an offer...", "offer_open", DEEP])
			o.append(["I'll take it at $%d" % int(chat.ask), "full", CORAL])
			return o
		"deposit":
			return [["Send $%d deposit" % SData.deposit_for(current), "deposit_yes", Color("#c9a24a")], ["Cash on pickup only", "deposit_no", DEEP]]
		"agreed":
			if GameState.minutes_left_today() < SData.PICKUP_MIN + 15:
				return [["Too late to drive out today", "late", Color("#cfc6b8")], ["Never mind, I'll pass", "cancel"]]
			return [["Head over now (45 min)", "pickup", CORAL], ["Never mind, I'll pass", "cancel"]]
	return []

func _chip(kind: String) -> void:
	if _typing or busy:
		return
	match kind:
		"offer_open":
			_offer_mode = true
			_offer = Kit.nice(int(chat_for(current).ask) * 0.7)
			_render_composer()
		"pickup":
			pickup_requested.emit(current)
		"late":
			Toast.show_toast("It's too late for a 45-minute round trip. Try tomorrow.", "info", "clock")
		_:
			send(kind)

## Send a message of `kind` and let the seller answer (async).
func send(kind: String, offer := 0) -> void:
	var l := current
	var chat := chat_for(l)
	_offer_mode = false
	var mine := ""
	match kind:
		"avail":
			mine = "Hi! Is this still available?"
		"damage":
			mine = "Any chips, cracks or repairs I should know about?"
		"photo":
			mine = "Could you send another photo? Maybe the base?"
		"offer":
			mine = "Would you take $%d?" % offer
		"full":
			mine = "I'll take it at $%d. When can I pick up?" % int(chat.ask)
		"deposit_yes":
			mine = "Okay, sending the $%d deposit now." % SData.deposit_for(l)
		"deposit_no":
			mine = "I don't send deposits. Cash when I pick it up?"
		"cancel":
			mine = "Actually, I'm going to pass. Thanks anyway!"
	if str(chat.status) == "new":
		chat.status = "open"
	if kind in ["avail", "damage", "photo"]:
		(chat.asked as Dictionary)[kind] = true
	(chat.msgs as Array).append({"from": "me", "text": mine, "offer": kind == "offer"})
	var mins := SData.MSG_MIN if not GameState.has_perk("swapline_pro") else 2
	time_spent.emit(mins)
	if kind == "deposit_yes":
		var d := SData.deposit_for(l)
		if not GameState.spend(d, "Swapline deposit"):
			(chat.msgs as Array).append({"from": "sys", "text": "Payment failed: not enough cash"})
			_refresh_chat()
			return
		chat.deposit = d
	if kind == "cancel":
		chat.status = "closed"
		_refresh_chat()
		await _reply_delay()
		(chat.msgs as Array).append({"from": "them", "text": "ok"})
		_typing = false
		_refresh_chat()
		return
	_typing = true
	_refresh_chat()
	await _reply_delay()
	_typing = false
	if not is_inside_tree():
		return
	if SData.ghosts(l, chat, rng):
		chat.status = "ghosted"
		(chat.msgs as Array).append({"from": "sys", "text": "Seen · no reply"})
		_refresh_chat()
		return
	var msgs: Array = chat.msgs
	match kind:
		"avail":
			msgs.append({"from": "them", "text": SData.reply_available(l, rng)})
		"damage":
			msgs.append({"from": "them", "text": SData.reply_damage(l, rng)})
		"photo":
			msgs.append({"from": "them", "text": SData.reply_photo(l, rng)})
			if str(l.persona) != "scammer":
				msgs.append({"from": "them", "photo": 1})
				chat["extra_photo"] = true
		"offer":
			var r := SData.reply_offer(l, chat, offer, rng)
			msgs.append({"from": "them", "text": str(r.text)})
			match str(r.kind):
				"accept":
					_agree(l, chat, int(r.price))
				"block":
					chat.status = "blocked"
					msgs.append({"from": "sys", "text": "%s blocked you" % str(l.seller.name)})
		"full":
			msgs.append({"from": "them", "text": "sounds good" if str(l.persona) != "sentimental" else "Oh, wonderful."})
			_agree(l, chat, int(chat.ask))
		"deposit_yes":
			msgs.append({"from": "them", "text": "Got it!! Meet me at %s, I'll be in a red hatchback." % str(l.place)})
			chat.status = "agreed"
		"deposit_no":
			if rng.randf() < 0.45:
				msgs.append({"from": "them", "text": "No deposit no deal. Too many buyers."})
				chat.status = "ghosted"
				msgs.append({"from": "sys", "text": "Seen · no reply"})
			else:
				msgs.append({"from": "them", "text": "ugh fine. Cash. %s, red hatchback." % str(l.place)})
				chat.status = "agreed"
	_refresh_chat()

func _agree(l: Dictionary, chat: Dictionary, price: int) -> void:
	chat.agreed = price
	chat.ask = price
	(chat.msgs as Array).append({"from": "them", "text": SData.reply_agreed(l)})
	chat.status = "deposit" if str(l.persona) == "scammer" else "agreed"
	PSfx.play("chime", 1.2, -8.0)

func _reply_delay() -> void:
	var t := rng.randf_range(0.9, 1.6)
	if str(current.get("persona", "")) == "flaky":
		t += 0.6
	if GameState.has_perk("swapline_pro"):
		t *= 0.5
	await get_tree().create_timer(t).timeout

func _refresh_chat() -> void:
	if screen != "chat":
		changed.emit()
		return
	_render_messages()
	_render_composer()
	if is_instance_valid(_strip):
		_strip.queue_redraw()
	changed.emit()
