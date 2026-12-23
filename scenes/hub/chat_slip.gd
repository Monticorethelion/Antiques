extends Control
## Rework step 12: the chat slip. A paper card that opens where you tapped a friend's cameo (FriendChat
## places it: bottom-left above a venue's nav bar, or under the booth's top bar): their face in a brass
## cameo, their name on a ribbon, what they said (Lora), and a pencilled foot: "written in People" for a
## hint, their new tier for a tier-up line, or a small warm note otherwise.
## Taps pass through everywhere but the cameo (tap it to close early). It fades on its own (SECS) and
## steps aside the moment a story scene starts (FriendChat only books the chat once it's been read).
##   ChatSlip.make(chat_dict, width) -> the slip; `grow_up`: the slip's bottom edge stays at `position.y`.
## Rework step 13: `visit_txt` ("Sit with Ike a while · 1 h") adds a brass button along the slip's foot
## (64 px, the only other part that takes taps; `visit` fires) and the slip stays up longer (VISIT_SECS).
## kind "offer" is a slip with no chat, just their offer to sit (today's chat was already had).
## `visit_note` (FR.visit_note: "+5 warmth · she waives her cut on today's sales", or "just company this
## week · ..." once their week's visits are spent) is pencilled over the button, so you know what the
## hour brings before you spend it.
## Rework step 14: `gift_txt` ("Give it to June") adds a teal button above the visit button
## (`gift` fires), with `gift_note` (GF.note_for: what you know of their taste, a repeat, the week)
## pencilled over it. kind "gift" is a slip with no chat, just their hello (you've brought something).

const PA := preload("res://scenes/notebook/people_art.gd")
const FR := preload("res://autoload/friendship.gd")
const SECS := 6.0
const VISIT_SECS := 10.0
const BTN_H := 64.0
const NOTE_FS := 19
const NOTE_LH := 23.0
const CAM_X := 54.0

signal closed
signal visit
signal gift

var data: Dictionary = {}
var W := 440.0
var grow_up := false
var visit_txt := ""
var visit_note := ""
var gift_txt := ""
var gift_note := ""
var _note_lines: Array = []
var _gift_lines: Array = []
var _btn: Control
var _gbtn: Control
var _lines: Array = []
var _fs := 17
var _lh := 23.0
var _t := 0.0
var _gone := false
var _h := 110.0
var _cam: Control

static func make(d: Dictionary, width := 440.0):
	var s = load("res://scenes/hub/chat_slip.gd").new()
	s.data = d
	s.W = width
	return s

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var words := _measure(PatinaSettings.story_size(17))
	_h = words
	if visit_txt != "":
		if visit_note != "":
			_note_lines = _wrap(visit_note, W - 128.0, Palette.font_hand, NOTE_FS).slice(0, 2)
		_h += _visit_h()
	if gift_txt != "":
		if gift_note != "":
			_gift_lines = _wrap(gift_note, W - 128.0, Palette.font_hand, NOTE_FS).slice(0, 3)
		_h += _gift_h()
	# larger text on a narrow slip with both buttons can be too tall for the screen: the usual size, then
	if _h > get_viewport_rect().size.y - 190.0:
		_h += _measure(17) - words
	size = Vector2(W, _h)
	custom_minimum_size = size
	if grow_up:
		position.y -= _h
	# only the cameo takes taps (close early); the rest of the slip lets the scene through
	_cam = Control.new()
	_cam.position = Vector2(CAM_X - 44, _text_h() * 0.5 - 46)
	_cam.size = Vector2(88, 92)
	_cam.mouse_filter = Control.MOUSE_FILTER_STOP
	_cam.gui_input.connect(_on_cam_input)
	add_child(_cam)
	if visit_txt != "":
		var b := BrassButton.make(visit_txt, "plum", W - 124.0, BTN_H)
		b.font_size = 18
		b.position = Vector2(108, _h - BTN_H - 12.0)
		b.size = Vector2(W - 124.0, BTN_H)
		b.pressed.connect(func():
			if not _gone and _t >= 0.35:
				visit.emit())
		add_child(b)
		_btn = b
	if gift_txt != "":
		var g := BrassButton.make(gift_txt, "teal", W - 124.0, BTN_H)
		g.icon_name = "gift"
		g.font_size = 18
		g.position = Vector2(108, _text_h() + _gift_h() - BTN_H - 4.0)
		g.size = Vector2(W - 124.0, BTN_H)
		g.pressed.connect(func():
			if not _gone and _t >= 0.35:
				gift.emit())
		add_child(g)
		_gbtn = g
	modulate.a = 0.0
	position.x -= 24.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "modulate:a", 1.0, 0.22)
	tw.tween_property(self, "position:x", position.x + 24.0, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## Lays out what they said at that font size; returns the height of the words part.
func _measure(fs: int) -> float:
	_fs = fs
	_lh = fs + 6.0
	_lines = _wrap(str(data.get("text", "")), W - 128.0, null, fs)
	return maxf(108.0, 52.0 + _lines.size() * _lh + 30.0)

## The visit part's height: the pencilled note (if any) and the button.
## rw14 UI: with a gift part above, a dashed rule and a little room keep the two apart.
func _visit_h() -> float:
	return BTN_H + 10.0 + _note_lines.size() * NOTE_LH + (GAP_GV if gift_txt != "" else 0.0)

## rw14: the gift part's height (above the visit part).
const GAP_GV := 12.0

func _gift_h() -> float:
	return BTN_H + 10.0 + _gift_lines.size() * NOTE_LH if gift_txt != "" else 0.0

func _wrap(t: String, w: float, f: Font = null, fs := 17) -> Array:
	if f == null:
		f = Palette.font_body
	var out: Array = []
	var cur := ""
	for word in t.split(" "):
		var tryl := word if cur == "" else cur + " " + word
		if f.get_string_size(tryl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w and cur != "":
			out.append(cur)
			cur = word
		else:
			cur = tryl
	if cur != "":
		out.append(cur)
	return out

func _process(dt: float) -> void:
	if _gone:
		return
	# a story scene took the stage: get out of its way
	if VN.active:
		dismiss()
		return
	_t += dt
	if _t >= (VISIT_SECS if visit_txt != "" or gift_txt != "" else SECS) * PatinaSettings.extra_time():
		dismiss()

func _on_cam_input(e: InputEvent) -> void:
	# a moment's grace: the tap that opened the slip (touch + emulated click) mustn't close it
	if _t < 0.35:
		return
	if e is InputEventMouseButton and e.pressed:
		_cam.accept_event()
		dismiss()

func dismiss() -> void:
	if _gone:
		return
	_gone = true
	if _cam:
		_cam.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _btn:
		_btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _gbtn:
		_gbtn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.22)
	tw.tween_callback(func():
		closed.emit()
		queue_free())

## The height of the words part (the slip above the gift and visit buttons).
func _text_h() -> float:
	return _h - (_visit_h() if visit_txt != "" else 0.0) - _gift_h()

## The foot line under what they said.
static func foot_text(d: Dictionary) -> String:
	var npc := str(d.get("npc", ""))
	match str(d.get("kind", "")):
		"hint":
			return "written in People"
		"tierup":
			return FR.tier_name(npc, int(d.get("tier", 0)))
		"offer":
			return "an hour, if you can spare it"
		"gift":
			return "you've brought something"
		"favour":
			return "between friends"
	if FR.is_rival(npc):
		return "keeping score"
	var p := int(d.get("points", 0))
	if p <= 0:
		return "good company"
	return "a little closer" if p == 1 else "glad you stopped by"

func _draw() -> void:
	var npc := str(data.get("npc", ""))
	var r := Rect2(Vector2.ZERO, size)
	Palette.draw_paper(self, r, 31 + npc.length(), Palette.PAPER, {"amp": 2.0, "shadow": 1.0})
	var col := Color(str(Palette.cast_info(npc).get("color", "#6b4a6e")))
	var kind := str(data.get("kind", ""))
	# a taller oval than the face is wide, so the hair (and Ike's glasses up on it) stay in
	PA.draw_cameo(self, Vector2(CAM_X, _text_h() * 0.5), 36, 46, npc, "laugh" if kind == "tierup" else "smile", false, Color("#e9dcc4"), 1.25)
	# name ribbon
	var nm := str(data.get("name", npc.capitalize()))
	var f: Font = Palette.font_ui_black
	var nw := f.get_string_size(nm.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 24
	var rb := Rect2(108, 10, nw, 26)
	draw_colored_polygon(PackedVector2Array([rb.position, Vector2(rb.end.x + 10, rb.position.y), Vector2(rb.end.x, rb.position.y + 13),
		Vector2(rb.end.x + 10, rb.end.y), Vector2(rb.position.x, rb.end.y)]), col)
	draw_string(f, Vector2(rb.position.x + 11, rb.position.y + 19), nm.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.PAPER_LIGHT)
	var y := 58.0
	for ln in _lines:
		draw_string(Palette.font_body, Vector2(112, y), str(ln), HORIZONTAL_ALIGNMENT_LEFT, -1, _fs, Palette.INK)
		y += _lh
	# the pencilled foot
	var foot := foot_text(data)
	var fcol := Color(PA.PENCIL, 0.9)
	match kind:
		"hint":
			fcol = Color("#34527a")
		"tierup":
			fcol = PA.THREAD
	var fy := _text_h() - 12.0
	draw_string(Palette.font_hand, Vector2(112, fy), foot, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, fcol)
	var x := 112.0 + Palette.font_hand.get_string_size(foot, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 8
	if kind == "hint":
		# a little pencil tick by the note
		draw_polyline(PackedVector2Array([Vector2(x, fy - 8), Vector2(x + 6, fy - 1), Vector2(x + 17, fy - 16)]), fcol, 2.4, true)
	elif kind == "tierup":
		PA.draw_button(self, Vector2(x + 10, fy - 7), 9, true)
	# rw14: what you know of their taste, over the gift button (in the button's teal)
	var gy := _text_h() + 16.0
	for ln in _gift_lines:
		draw_string(Palette.font_hand, Vector2(112, gy), str(ln), HORIZONTAL_ALIGNMENT_LEFT, W - 124.0, NOTE_FS, Palette.TEAL.darkened(0.35))
		gy += NOTE_LH
	# rw13: what the hour brings, over the button (in the button's plum; below a dashed rule when the
	# gift part is above, so neither note reads as the other button's)
	var ny := _text_h() + _gift_h() + 16.0
	if gift_txt != "" and visit_txt != "":
		var ry := _text_h() + _gift_h() + 4.0
		draw_dashed_line(Vector2(112, ry), Vector2(W - 16.0, ry), Color(PA.PENCIL, 0.55), 1.5, 7.0)
		ny += GAP_GV
	for ln in _note_lines:
		draw_string(Palette.font_hand, Vector2(112, ny), str(ln), HORIZONTAL_ALIGNMENT_LEFT, W - 124.0, NOTE_FS, Palette.PLUM.darkened(0.25) if gift_txt != "" else Color("#34527a"))
		ny += NOTE_LH
