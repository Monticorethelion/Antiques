extends CanvasLayer
## A pinned index card that sits beside the VN choice buttons while the player decides on a
## customer's request, a request hand-over or a collector's whole-set bid. It carries the facts
## (item, condition, reward, deadline, set maths) so the customers never have to read them out.
##   var c := PinCard.show_card(self, {...}); ... ; c.dismiss()
## spec keys: cid, header, ids:Array (item art), title, lines:Array[String] (handwritten),
##   money:int, money_label:String, foot:String, foot_bad:bool,
##   center:bool (rw9: pinned mid-screen between two people at the far sides, and left there)

const BL := preload("res://scenes/booth/booth_logic.gd")

var spec: Dictionary = {}
var _card: Control
var _tex: Array = []

static func show_card(host: Node, s: Dictionary) -> CanvasLayer:
	var c = load("res://scenes/booth/pin_card.gd").new()
	c.spec = s
	host.add_child(c)
	return c

func _ready() -> void:
	layer = 55
	for id in spec.get("ids", []):
		_tex.append(ItemDB.thumb(str(id), 128))
	_card = Control.new()
	# taller for more than two handwritten lines (rw9: the wager's figures, stake and a caught copy)
	_card.size = Vector2(262, 360 + 24.0 * maxi(0, (spec.get("lines", []) as Array).size() - 2))
	# (rw18 round 2: a foot that wraps to two lines gets its own room under the money, never over it)
	if Palette.font_ui_semibold.get_string_size(str(spec.get("foot", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x > _card.size.x - 24:
		_card.size.y += 20.0
	_card.position = Vector2(992, 150)
	if bool(spec.get("center", false)):
		_card.position.x = get_viewport().get_visible_rect().size.x * 0.5 - _card.size.x * 0.5
	_card.pivot_offset = Vector2(131, 0)
	_card.rotation = 0.03
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.draw.connect(_draw_card)
	add_child(_card)
	_card.modulate.a = 0.0
	_card.position.y -= 40
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_card, "modulate:a", 1.0, 0.2)
	_drop = create_tween()
	_drop.tween_property(_card, "position:y", 150.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	PSfx.play("pop", 0.8, -10)

var _drop: Tween
var _docked := false
const TOP_MARGIN := 84.0   # clear of the booth's top bar
const CLEAR := 24.0

## Tracker #16: the card used to sit on top of the docked choice buttons. Once the choices are up it
## goes into the space above them, right-aligned with the column. Where that space is too low for it at
## full size, it stands between the speaker and the choices if there's room (a wide phone), or shrinks.
func _process(_d: float) -> void:
	if _card == null or bool(spec.get("center", false)):
		return
	var ch = VN.get("_choice")
	if ch == null or not ch.visible or (ch._cards as Array).is_empty():
		return
	var top: float = ch._strip.position.y + 24.0
	# (rw18 round 2: the choice cards' paper and the card's own shadow reach ~20 px past their rects: keep a
	# clear gap above the first choice, measured at 1280 and 1560)
	var gap := 14.0 + CLEAR
	var room := top - gap - TOP_MARGIN
	var sc := clampf(room / _card.size.y, 0.5, 1.0)
	var right: float = (ch._dock_x + VNChoiceMenu.DOCK_W) if ch.docked else ch.size.x - 24.0
	var want_pos := Vector2(right - _card.size.x * sc - 4.0, maxf(TOP_MARGIN, top - gap - _card.size.y * sc))
	if sc < 1.0 and ch.docked:
		var side: float = ch._dock_x - 28.0 - _card.size.x
		if side >= _speakers_edge(ch.size.x) + 12.0:
			sc = 1.0
			want_pos = Vector2(side, clampf(ch.size.y - VNChoiceMenu.STACK_BOTTOM - ch.lift - _card.size.y, TOP_MARGIN, 150.0))
	_card.pivot_offset = Vector2.ZERO
	if not _docked:   # it drops in where it stays, never over the choices first
		_docked = true
		if _drop:
			_drop.kill()
		_card.rotation = 0.0
		_card.scale = Vector2.ONE * sc
		_card.position = want_pos - Vector2(0, 40)
	# (rw18 round 2: eased by time, not by frame, so a slow frame rate still settles it clear of the choices)
	var k := 1.0 - exp(-14.0 * _d)
	_card.rotation = lerpf(_card.rotation, 0.0, k)
	_card.scale = _card.scale.lerp(Vector2.ONE * sc, k)
	_card.position = _card.position.lerp(want_pos, k)

## How far right the people on stage reach once they've stepped aside for the choices.
static func _speakers_edge(screen_w: float) -> float:
	var ps: Array = VN._stage_order()
	if ps.is_empty():
		return 0.0
	var fr: Array = VN._layout_fracs(ps.size(), str(ps[0].get_meta("pos", "center")))
	return screen_w * lerpf(VN.ASIDE_RANGE.x, VN.ASIDE_RANGE.y, fr[-1]) + ps[-1].size.x * VN.ASIDE_SCALE * 0.42

func dismiss() -> void:
	if not is_inside_tree():
		return
	var tw := create_tween()
	tw.tween_property(_card, "modulate:a", 0.0, 0.18)
	tw.tween_callback(queue_free)

func _draw_card() -> void:
	var c := _card
	var w := c.size.x
	var col := BL.ccolor(str(spec.get("cid", "")))
	c.draw_rect(Rect2(Vector2(6, 9), c.size), Color(0, 0, 0, 0.28))
	c.draw_rect(Rect2(Vector2.ZERO, c.size), Color("#fbf3dc"))
	c.draw_rect(Rect2(0, 0, w, 40), Color(col, 0.2))
	c.draw_line(Vector2(0, 40), Vector2(w, 40), Color(col, 0.75), 2.0)
	for k in 7:
		c.draw_line(Vector2(10, 200 + k * 26), Vector2(w - 10, 200 + k * 26), Color(Palette.TEAL, 0.1), 1)
	# brass pin
	c.draw_circle(Vector2(w * 0.5, 8), 10, Palette.ROSE)
	c.draw_circle(Vector2(w * 0.5 - 3, 5), 3.5, Color(1, 1, 1, 0.6))
	c.draw_string(Palette.font_ui_black, Vector2(0, 32), str(spec.get("header", "")).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, w, ScreenFit.text_size(Palette.font_ui_black, str(spec.get("header", "")).to_upper(), w, 16), col.darkened(0.35))
	# art
	var n := _tex.size()
	if n == 1:
		c.draw_texture_rect(_tex[0], Rect2(w * 0.5 - 50, 48, 100, 100), false)
	elif n > 1:
		var sz := minf(64.0, (w - 24) / n)
		var x0 := (w - sz * n) * 0.5
		for i in n:
			c.draw_texture_rect(_tex[i], Rect2(x0 + i * sz, 70 + (i % 2) * 8, sz, sz), false)
	var y := 172.0
	var title := str(spec.get("title", ""))
	var tf: Font = Palette.font_title_bold
	var th := tf.get_multiline_string_size(title, HORIZONTAL_ALIGNMENT_CENTER, w - 24, 19).y
	c.draw_multiline_string(tf, Vector2(12, y), title, HORIZONTAL_ALIGNMENT_CENTER, w - 24, 19, 2, Palette.INK)
	y += minf(th, 52.0) + 10.0
	for l in spec.get("lines", []):
		c.draw_string(Palette.font_hand, Vector2(12, y), str(l), HORIZONTAL_ALIGNMENT_CENTER, w - 24, 20, Color("#2b4a7a"))
		y += 24.0
	if spec.has("money"):
		y += 8.0
		c.draw_string(Palette.font_ui_bold, Vector2(12, y), str(spec.get("money_label", "Reward")).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, w - 24, 16, Palette.INK_SOFT)
		c.draw_string(Palette.font_title_bold, Vector2(12, y + 34), Palette.money_str(int(spec.money)), HORIZONTAL_ALIGNMENT_CENTER, w - 24, 34, Palette.ink(Palette.MONEY))
	var foot := str(spec.get("foot", ""))
	if foot != "":
		var fc := Palette.DANGER if bool(spec.get("foot_bad", false)) else Palette.INK_SOFT
		if Palette.font_ui_semibold.get_string_size(foot, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x > w - 24:
			c.draw_multiline_string(Palette.font_ui_semibold, Vector2(12, c.size.y - 31), foot, HORIZONTAL_ALIGNMENT_CENTER, w - 24, 16, 2, fc)
		else:
			c.draw_string(Palette.font_ui_semibold, Vector2(12, c.size.y - 14), foot, HORIZONTAL_ALIGNMENT_CENTER, w - 24, ScreenFit.text_size(Palette.font_ui_semibold, foot, w - 24, 16), fc)
