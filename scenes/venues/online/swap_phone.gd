extends Control
## P6 Swapline: the phone, held in your hands. Draws the phone body (behind the app) and the hands /
## thumbs (in an overlay in front, mouse-ignored). The Swapline app (swap_app.gd) sits in the screen.
##   var ph := SwapPhone.new(); add_child(ph); ph.app.setup(listings, chats, saved)

const App := preload("res://scenes/venues/online/swap_app.gd")

const BODY := Rect2(330, 90, 620, 700)
const SCREEN := Rect2(344, 104, 592, 616)
const SKIN := Color("#e2b18f")
const SKIN_D := Color("#c58f6c")
const SLEEVE := Color("#6b4a6e")
const SLEEVE_D := Color("#4e3551")

var app: Control
var _over: Control
var _t := 0.0

func _ready() -> void:
	ScreenFit.centre(self, true)   # held up from the bottom edge, in the middle of any screen
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	app = App.new()
	app.position = SCREEN.position
	add_child(app)
	_over = Control.new()
	_over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.draw.connect(_draw_over)
	add_child(_over)

func _process(delta: float) -> void:
	_t += delta

func _draw() -> void:
	# soft shadow
	for i in 6:
		Palette.draw_round_rect(self, BODY.grow(10 - i * 2).grow_individual(0, 0, 0, 0), 52, Color(0, 0, 0, 0.05))
	# side buttons
	Palette.draw_round_rect(self, Rect2(BODY.end.x - 3, 230, 8, 80), 3, Color("#22262b"))
	Palette.draw_round_rect(self, Rect2(BODY.position.x - 5, 200, 8, 54), 3, Color("#22262b"))
	Palette.draw_round_rect(self, Rect2(BODY.position.x - 5, 266, 8, 54), 3, Color("#22262b"))
	# body
	Palette.draw_round_rect(self, BODY, 48, Color("#2b3036"))
	Palette.draw_round_rect(self, BODY.grow(-4), 44, Color("#14171a"))
	draw_arc(BODY.position + Vector2(48, 48), 46, PI, PI * 1.5, 12, Color(1, 1, 1, 0.12), 2.0, true)

func _draw_over() -> void:
	var c := _over
	# screen corner masks (round the top screen corners) — bezel colour
	var r := 34.0
	for side in [0, 1]:
		var x0 := SCREEN.position.x if side == 0 else SCREEN.end.x - r
		var pts := PackedVector2Array()
		var corner := Vector2(SCREEN.position.x + r, SCREEN.position.y + r) if side == 0 else Vector2(SCREEN.end.x - r, SCREEN.position.y + r)
		if side == 0:
			pts.append(Vector2(x0, SCREEN.position.y))
			for k in 9:
				var a := PI * 1.5 - (PI * 0.5) * k / 8.0
				pts.append(corner + Vector2(cos(a), sin(a)) * r)
		else:
			pts.append(Vector2(SCREEN.end.x, SCREEN.position.y))
			for k in 9:
				var a := PI * 2.0 - (PI * 0.5) * k / 8.0
				pts.append(corner + Vector2(cos(a), sin(a)) * r)
		c.draw_colored_polygon(pts, Color("#14171a"))
	# punch-hole camera
	c.draw_circle(Vector2(SCREEN.get_center().x, SCREEN.position.y + 13), 6, Color("#0b0c0e"))
	c.draw_circle(Vector2(SCREEN.get_center().x - 1.5, SCREEN.position.y + 11.5), 1.8, Color("#3a4a6a"))
	# hands: palms gripping the lower sides; sleeves off the bottom of the screen
	_hand(c, false)
	_hand(c, true)

func _hand(c: Control, right: bool) -> void:
	var sx := -1.0 if not right else 1.0
	var edge := BODY.position.x if not right else BODY.end.x
	var cx := edge + sx * 30.0
	# sleeve / cuff
	var sl := PackedVector2Array([Vector2(cx + sx * 10, 660), Vector2(cx + sx * 150, 690), Vector2(cx + sx * 170, 760), Vector2(cx - sx * 50, 760), Vector2(cx - sx * 40, 704)])
	c.draw_colored_polygon(sl, SLEEVE)
	c.draw_polyline(PackedVector2Array([Vector2(cx - sx * 40, 704), Vector2(cx + sx * 10, 660), Vector2(cx + sx * 150, 690)]), SLEEVE_D, 4, true)
	# palm behind the phone edge
	var palm := PackedVector2Array([Vector2(edge - sx * 6, 590), Vector2(cx + sx * 34, 598), Vector2(cx + sx * 60, 660),
		Vector2(cx + sx * 30, 720), Vector2(edge - sx * 10, 720)])
	c.draw_colored_polygon(palm, SKIN)
	c.draw_polyline(palm, SKIN_D, 3, true)
	# fingers curling round the far side edge (only knuckle tips visible on the bezel)
	for k in 3:
		var y := 470.0 + k * 40.0
		var fp := Vector2(edge, y)
		Palette.draw_round_rect(c, Rect2(fp + Vector2(-12, -14), Vector2(24, 30)), 11, SKIN)
		if right:
			c.draw_arc(fp, 12, -PI * 0.5, PI * 0.5, 8, SKIN_D, 2.0, true)
		else:
			c.draw_arc(fp, 12, PI * 0.5, PI * 1.5, 8, SKIN_D, 2.0, true)
	# thumb resting on the bezel near the bottom
	var tb := Vector2(edge - sx * 2, 660)
	var thumb := PackedVector2Array([tb + Vector2(sx * 22, 30), tb + Vector2(-sx * 10, -6), tb + Vector2(-sx * 18, -26),
		tb + Vector2(-sx * 8, -38), tb + Vector2(sx * 10, -22), tb + Vector2(sx * 34, 6)])
	c.draw_colored_polygon(thumb, SKIN)
	c.draw_polyline(thumb, SKIN_D, 2.5, true)
	c.draw_arc(tb + Vector2(-sx * 10, -28), 6, 0, TAU, 10, Color("#f2d2bd"), 2.0, true)
