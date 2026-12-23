extends PModal
## The requests board: a little corkboard with an index card pinned up for each regular's request —
## their face, the piece they want (art), the condition they need, the deadline and the reward, and
## whether you already have one that fits in stock. Eight cards to a page, soonest deadline first.

const BL := preload("res://scenes/booth/booth_logic.gd")
const PER_PAGE := 8
const COLS := 4

var _cards: Array[Control] = []
var _page := 0
var _prev: BrassButton
var _next: BrassButton
var _page_label: Label

func _init() -> void:
	super()
	panel_size = Vector2(1000, 0)

static func face_texture(cid: String) -> Texture2D:
	var p := "res://art/customers/%s/neutral.svg" % cid
	if not ResourceLoader.exists(p):
		return null
	var t: Texture2D = load(p)
	var k := float(t.get_width()) / 600.0
	var head: Array = Palette.cast_info(cid).get("head", [165, 150, 290, 290])
	var a := AtlasTexture.new()
	a.atlas = t
	a.region = Rect2(float(head[0]) * k, float(head[1]) * k, float(head[2]) * k, float(head[3]) * k)
	return a

func _build() -> void:
	BL.register_cast()
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	var h := Palette.label("Requests", Palette.font_title_bold, 36, Palette.INK)
	head.add_child(h)
	var regs := 0
	for cid in BL.defs():
		if bool(BL.cstate(str(cid)).regular):
			regs += 1
	var sub := Palette.label("%d regular%s · regulars ask you to find things — fill them for a reward and a friend" % [regs, "" if regs == 1 else "s"], Palette.font_ui_semibold, 18, Palette.INK_SOFT)
	sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(sub)
	body.add_child(head)
	var board := Control.new()
	board.custom_minimum_size = Vector2(930, 420)
	board.draw.connect(func(): _draw_cork(board))
	body.add_child(board)
	var reqs := BL.active_requests()
	if reqs.is_empty():
		var note := Control.new()
		note.position = Vector2(250, 110)
		note.size = Vector2(430, 200)
		note.rotation = -0.03
		note.draw.connect(func():
			note.draw_rect(Rect2(Vector2(5, 7), note.size), Color(0, 0, 0, 0.25))
			note.draw_rect(Rect2(Vector2.ZERO, note.size), Color("#fbf3dc"))
			for k in 5:
				note.draw_line(Vector2(10, 58 + k * 30), Vector2(note.size.x - 10, 58 + k * 30), Color(Palette.TEAL, 0.15), 1)
			note.draw_circle(Vector2(note.size.x * 0.5, 10), 9, Palette.ROSE)
			note.draw_circle(Vector2(note.size.x * 0.5 - 3, 7), 3, Color(1, 1, 1, 0.6))
			note.draw_string(Palette.font_hand, Vector2(24, 52), "Nothing pinned up yet.", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Palette.INK)
			note.draw_multiline_string(Palette.font_hand, Vector2(24, 88), "Sell to someone two or three times and they become a regular. Regulars come in asking you to hunt things down.", HORIZONTAL_ALIGNMENT_LEFT, 390, 23, -1, Color("#2b4a7a")))
		board.add_child(note)
	for i in reqs.size():
		var card := _card(str(reqs[i].cid), reqs[i].req, i)
		var spot := i % PER_PAGE
		card.position = Vector2(22 + (spot % COLS) * 228, 18 + int(spot / COLS) * 202)
		board.add_child(card)
		_cards.append(card)
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 16)
	if _page_count() > 1:
		_add_pager(foot)
	var ok := BrassButton.make("Close", "teal", 200, 84)
	ok.icon_name = "check"
	ok.pressed.connect(func(): close(null))
	foot.add_child(ok)
	body.add_child(foot)

func _page_count() -> int:
	return ceili(_cards.size() / float(PER_PAGE))

func _add_pager(foot: HBoxContainer) -> void:
	_prev = BrassButton.make("Previous", "wood", 190, 84)
	_prev.pressed.connect(func(): _show_page(_page - 1))
	_page_label = Palette.label("", Palette.font_ui_bold, 20, Palette.INK)
	_page_label.custom_minimum_size.x = 130
	_page_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_page_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_next = BrassButton.make("Next", "wood", 190, 84)
	_next.pressed.connect(func(): _show_page(_page + 1))
	for n: Control in [_prev, _page_label, _next]:
		foot.add_child(n)
	_show_page(0)

func _show_page(p: int) -> void:
	_page = clampi(p, 0, _page_count() - 1)
	for i in _cards.size():
		_cards[i].visible = i / PER_PAGE == _page
	_page_label.text = "Page %d of %d" % [_page + 1, _page_count()]
	_prev.disabled = _page == 0
	_next.disabled = _page == _page_count() - 1

func _draw_cork(b: Control) -> void:
	var r := Rect2(Vector2.ZERO, b.custom_minimum_size)
	Palette.draw_round_rect(b, r, 10, Palette.WOOD, Palette.INK, 3)
	var inner := r.grow(-12)
	b.draw_rect(inner, Color("#b98a5a"))
	var rr := RandomNumberGenerator.new()
	rr.seed = 99
	for k in 700:
		var p := inner.position + Vector2(rr.randf() * inner.size.x, rr.randf() * inner.size.y)
		b.draw_circle(p, rr.randf_range(1.0, 2.6), Color("#8e6238") if k % 3 else Color("#d4a878"))
	b.draw_rect(inner, Color(Palette.INK, 0.6), false, 2)

func _card(cid: String, req: Dictionary, idx: int) -> Control:
	var c := Control.new()
	c.size = Vector2(212, 188)
	c.pivot_offset = c.size * 0.5
	c.rotation = [-0.035, 0.025, -0.015, 0.03][idx % 4]
	var have := BL.request_match_uid(req) != ""
	var dl := BL.days_left(req)
	var urgent := dl <= 1
	var col := BL.ccolor(cid)
	var face := TextureRect.new()
	face.texture = face_texture(cid)
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	face.position = Vector2(10, 16)
	face.size = Vector2(62, 62)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(face)
	var art := BL.art({"id": str(req.id), "uid": "req", "condition": 100, "dirt": 0}, 78)
	art.position = Vector2(124, 30)
	c.add_child(art)
	var nm := str(ItemDB.get_def(str(req.id)).get("name", req.id))
	c.draw.connect(func():
		c.draw_rect(Rect2(Vector2(4, 6), c.size), Color(0, 0, 0, 0.3))
		c.draw_rect(Rect2(Vector2.ZERO, c.size), Color("#fdfaf2"))
		c.draw_rect(Rect2(0, 0, c.size.x, 8), col)
		c.draw_rect(Rect2(Vector2.ZERO, c.size), Color(Palette.INK, 0.35), false, 1.2)
		# face frame
		c.draw_rect(Rect2(9, 15, 64, 64), Color(Palette.INK, 0.6), false, 1.5)
		c.draw_string(Palette.font_hand, Vector2(10, 98), BL.cname(cid) + " wants:", HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Palette.INK)
		var lines := _wrap_lines(nm, 190, 18)
		var y := 118.0
		for ln in lines:
			c.draw_string(Palette.font_ui_bold, Vector2(10, y), ln, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.INK)
			y += 17.0
		var cond := "condition %d+" % int(req.get("min_condition", 0))
		if int(req.get("max_dirt", 100)) <= 15:
			cond += ", spotless"
		c.draw_string(Palette.font_ui_semibold, Vector2(10, y + 1), cond, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.INK_SOFT)
		# reward + deadline
		c.draw_string(Palette.font_hand, Vector2(10, c.size.y - 10), BL.deadline_text(req), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Palette.DANGER if urgent else Palette.INK_SOFT)
		var rw := Palette.money_str(int(req.get("reward", 0)))
		c.draw_string(Palette.font_title_black, Vector2(c.size.x - 92, c.size.y - 10), rw, HORIZONTAL_ALIGNMENT_RIGHT, 84, 22, Palette.MONEY)
		# pin
		c.draw_circle(Vector2(c.size.x * 0.5 + 2, 4), 9, Color(0, 0, 0, 0.3))
		c.draw_circle(Vector2(c.size.x * 0.5, 2), 9, col.lightened(0.1))
		c.draw_circle(Vector2(c.size.x * 0.5 - 3, -1), 3, Color(1, 1, 1, 0.6))
		if have:
			c.draw_set_transform(Vector2(160, 20), 0.2, Vector2.ONE)
			Palette.draw_round_rect(c, Rect2(-46, -12, 92, 24), 4, Color(Palette.MONEY, 0.15), Color(Palette.MONEY, 0.9), 2)
			c.draw_string(Palette.font_ui_black, Vector2(-46, 6), "IN STOCK", HORIZONTAL_ALIGNMENT_CENTER, 92, 16, Palette.MONEY)
			c.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE))
	return c

static func _wrap_lines(t: String, w: float, fs: int) -> Array:
	var out: Array = []
	var cur := ""
	for word in t.split(" "):
		var test := (cur + " " + word).strip_edges()
		if Palette.font_ui_bold.get_string_size(test, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w and cur != "":
			out.append(cur)
			cur = word
		else:
			cur = test
	if cur != "":
		out.append(cur)
	return out.slice(0, 2)
