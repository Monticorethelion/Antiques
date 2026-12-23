extends PModal
## The requests board: a little corkboard with an index card pinned up for each regular's request —
## their face, the piece they want (art), the condition they need, the deadline and the reward, and
## whether you already have one that fits in stock. Two rows fit on screen; the cork scrolls for the rest.

const BL := preload("res://scenes/booth/booth_logic.gd")
const BOARD := Vector2(946, 436)
## The wooden frame around the cork.
const FRAME := 12.0
const COLS := 4
const PITCH := Vector2(228, 202)
## Where the first card hangs on the cork (its pin sticks out above it).
const FIRST := Vector2(10, 14)

var scroll: ScrollContainer
var cards: Array[Control] = []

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
	board.custom_minimum_size = BOARD
	board.draw.connect(func(): Palette.draw_round_rect(board, Rect2(Vector2.ZERO, BOARD), 10, Palette.WOOD, Palette.INK, 3))
	body.add_child(board)
	var reqs := BL.active_requests()
	var view := BOARD - Vector2.ONE * FRAME * 2.0
	var rows := ceili(float(reqs.size()) / COLS)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 12
	scroll.position = Vector2.ONE * FRAME
	scroll.size = view
	board.add_child(scroll)
	var cork := Control.new()
	cork.custom_minimum_size = Vector2(0, maxf(view.y, FIRST.y + rows * PITCH.y - 8.0))
	cork.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cork.mouse_filter = Control.MOUSE_FILTER_PASS
	cork.draw.connect(func(): _draw_cork(cork, Vector2(view.x, cork.custom_minimum_size.y)))
	scroll.add_child(cork)
	var edge := Control.new()
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	edge.draw.connect(func(): edge.draw_rect(Rect2(scroll.position, view), Color(Palette.INK, 0.6), false, 2))
	board.add_child(edge)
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
		card.position = FIRST + Vector2(i % COLS, i / COLS) * PITCH
		cork.add_child(card)
		cards.append(card)
	if cork.custom_minimum_size.y > view.y:
		var more := Palette.label("drag the board up to see all %d requests" % reqs.size(), Palette.font_hand, 19, Palette.INK_SOFT)
		more.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		body.add_child(more)
	var ok := BrassButton.make("Close", "teal", 200, 66)
	ok.icon_name = "check"
	ok.pressed.connect(func(): close(null))
	var c := CenterContainer.new()
	c.add_child(ok)
	body.add_child(c)

func _draw_cork(b: Control, sz: Vector2) -> void:
	b.draw_rect(Rect2(Vector2.ZERO, sz), Color("#b98a5a"))
	var rr := RandomNumberGenerator.new()
	rr.seed = 99
	for k in int(700.0 * sz.y / (BOARD.y - FRAME * 2.0)):
		var p := Vector2(rr.randf() * sz.x, rr.randf() * sz.y)
		b.draw_circle(p, rr.randf_range(1.0, 2.6), Color("#8e6238") if k % 3 else Color("#d4a878"))

func _card(cid: String, req: Dictionary, idx: int) -> Control:
	var c := Control.new()
	c.size = Vector2(212, 188)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE # so a drag that starts on a card scrolls the board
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
			c.draw_string(Palette.font_ui_bold, Vector2(10, y), ln, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Palette.INK)
			y += 17.0
		var cond := "condition %d+" % int(req.get("min_condition", 0))
		if int(req.get("max_dirt", 100)) <= 15:
			cond += ", spotless"
		c.draw_string(Palette.font_ui_semibold, Vector2(10, y + 1), cond, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Palette.INK_SOFT)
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
			c.draw_string(Palette.font_ui_black, Vector2(-46, 6), "IN STOCK", HORIZONTAL_ALIGNMENT_CENTER, 92, 13, Palette.MONEY)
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
