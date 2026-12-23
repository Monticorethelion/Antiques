extends CanvasLayer
## Map tour spotlight (P8): during the ch1 tour (`bg town_map`), `call spotlight <pin>` rings the pin Dot is
## talking about with a pulsing brass halo, a warm light pool and a name plate, above the VN stage (the
## dialogue box sits lower than every pin). `call spotlight off` clears it; it also clears itself when the
## VN script ends. Coordinates are the town_map.svg pin tips (art/backgrounds/README.md), full-screen bg.

const PINS := {
	"mall": [Vector2(640, 312), "The Magpie's Nest"], "thrift": [Vector2(300, 428), "Second Chances"],
	"antique": [Vector2(930, 198), "Albright's Antiques"], "estate": [Vector2(330, 128), "Estate sales"],
	"auction": [Vector2(1060, 480), "Pellerin Storage"],
}

static var _inst: CanvasLayer

var key := ""
var _c: Control
var _t := 0.0
var _a := 0.0

static func spotlight(k: String) -> void:
	if k == "off" or not PINS.has(k):
		if _inst and is_instance_valid(_inst):
			_inst.queue_free()
		_inst = null
		return
	if _inst == null or not is_instance_valid(_inst):
		_inst = load("res://scenes/hub/map_spotlight.gd").new()
		(Engine.get_main_loop() as SceneTree).root.add_child(_inst)
	_inst.key = k
	_inst._a = 0.0
	PSfx.play("blip", 1.1, -8.0)

func _ready() -> void:
	layer = 51
	_c = Control.new()
	_c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_c.draw.connect(_draw_spot)
	add_child(_c)
	if VN.has_signal("finished"):
		VN.finished.connect(func(_id): if is_instance_valid(self): queue_free(), CONNECT_ONE_SHOT)

func _process(d: float) -> void:
	_t = PatinaSettings.loop_time(_t + d)
	_a = minf(1.0, _a + d * 3.0)
	_c.queue_redraw()

func _draw_spot() -> void:
	if not PINS.has(key):
		return
	var p: Vector2 = PINS[key][0] + Vector2(0, -14)
	var k := 0.5 + 0.5 * sin(_t * 4.0)
	Palette.draw_glow(_c, p, 92.0, Color(1.0, 0.86, 0.5, 0.28 * _a), 10)
	for i in 2:
		var r := 46.0 + i * 16.0 + k * 8.0
		_c.draw_arc(p, r, 0, TAU, 48, Color(Palette.BRASS, (0.9 - i * 0.4) * _a), 4.0 - i * 1.5, true)
	# a little bouncing arrow above the pin
	var ay := p.y - 78.0 - k * 8.0
	_c.draw_colored_polygon(PackedVector2Array([Vector2(p.x - 13, ay), Vector2(p.x + 13, ay), Vector2(p.x, ay + 16)]), Color(Palette.ROSE, _a))
	_c.draw_polyline(PackedVector2Array([Vector2(p.x - 13, ay), Vector2(p.x + 13, ay), Vector2(p.x, ay + 16), Vector2(p.x - 13, ay)]), Color(Palette.INK, _a), 2.0, true)
	var name: String = PINS[key][1]
	var f := Palette.font_ui_black
	var w := f.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 28.0
	var r2 := Rect2(Vector2(clampf(p.x - w * 0.5, 12, 1268 - w), p.y + 34), Vector2(w, 34))
	Palette.draw_round_rect(_c, Rect2(r2.position + Vector2(2, 4), r2.size), 10, Color(0, 0, 0, 0.3 * _a))
	Palette.draw_round_rect(_c, r2, 10, Color(Palette.PAPER_LIGHT, _a), Color(Palette.BRASS_DARK, _a), 2)
	_c.draw_string(f, r2.position + Vector2(14, 24), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(Palette.INK, _a))
