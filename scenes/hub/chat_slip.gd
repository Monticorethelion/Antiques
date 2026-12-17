extends Control
## Rework step 12: the daily chat slip. A paper card that slides in at the top left, under the top bar:
## the friend's face in a brass cameo, their name on a ribbon, what they said (Lora), and a pencilled
## foot: "noted in People" when it was a hint, "+ friendship" otherwise, or their new tier for a tier-up
## line. Non-blocking: it fades on its own (SECS) or when tapped, and steps aside while a VN scene runs.
##   ChatSlip.make(chat_dict) -> the slip (FriendChat adds it to its layer)

const PA := preload("res://scenes/notebook/people_art.gd")
const FR := preload("res://autoload/friendship.gd")
const W := 540.0
const SECS := 5.5

signal closed

var data: Dictionary = {}
var _lines: Array = []
var _t := 0.0
var _gone := false
var _h := 120.0

static func make(d: Dictionary):
	var s = load("res://scenes/hub/chat_slip.gd").new()
	s.data = d
	return s

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_lines = _wrap(str(data.get("text", "")), W - 150.0)
	_h = maxf(118.0, 58.0 + _lines.size() * 24.0 + 30.0)
	size = Vector2(W, _h)
	custom_minimum_size = size
	modulate.a = 0.0
	position.x -= 30.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "modulate:a", 1.0, 0.25)
	tw.tween_property(self, "position:x", position.x + 30.0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _wrap(t: String, w: float) -> Array:
	var f: Font = Palette.font_body
	var out: Array = []
	var cur := ""
	for word in t.split(" "):
		var tryl := word if cur == "" else cur + " " + word
		if f.get_string_size(tryl, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x > w and cur != "":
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
	if _t >= SECS:
		dismiss()

func _gui_input(e: InputEvent) -> void:
	if (e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed):
		accept_event()
		dismiss()

func dismiss() -> void:
	if _gone:
		return
	_gone = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.22)
	tw.tween_callback(func():
		closed.emit()
		queue_free())

func _draw() -> void:
	var npc := str(data.get("npc", ""))
	var r := Rect2(Vector2.ZERO, size)
	Palette.draw_paper(self, r, 31 + npc.length(), Palette.PAPER, {"amp": 2.0, "shadow": 1.0})
	var col := Color(str(Palette.cast_info(npc).get("color", "#6b4a6e")))
	PA.draw_cameo(self, Vector2(62, _h * 0.5), 40, 48, npc, "laugh" if str(data.get("kind", "")) == "tierup" else "smile")
	# name ribbon
	var nm := str(data.get("name", npc.capitalize()))
	var f: Font = Palette.font_ui_black
	var nw := f.get_string_size(nm.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 26
	var rb := Rect2(122, 12, nw, 28)
	draw_colored_polygon(PackedVector2Array([rb.position, Vector2(rb.end.x + 10, rb.position.y), Vector2(rb.end.x, rb.position.y + 14),
		Vector2(rb.end.x + 10, rb.end.y), Vector2(rb.position.x, rb.end.y)]), col)
	draw_string(f, Vector2(rb.position.x + 12, rb.position.y + 20), nm.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.PAPER_LIGHT)
	var y := 64.0
	for ln in _lines:
		draw_string(Palette.font_body, Vector2(126, y), str(ln), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Palette.INK)
		y += 24.0
	# the pencilled foot
	var foot := "+ friendship"
	var fcol := Color(PA.PENCIL, 0.9)
	match str(data.get("kind", "")):
		"hint":
			foot = "noted in People"
			fcol = Color("#34527a")
		"tierup":
			foot = FR.tier_name(npc, int(data.get("tier", 0)))
			fcol = PA.THREAD
	draw_string(Palette.font_hand, Vector2(126, _h - 14), foot, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, fcol)
	if str(data.get("kind", "")) == "hint":
		# a little pencil tick by the note
		var x := 126.0 + Palette.font_hand.get_string_size(foot, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 8
		draw_polyline(PackedVector2Array([Vector2(x, _h - 22), Vector2(x + 6, _h - 15), Vector2(x + 17, _h - 30)]), fcol, 2.4, true)
	else:
		PA.draw_button(self, Vector2(W - 30, _h - 22), 9, true)
