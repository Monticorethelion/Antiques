extends "res://scenes/workshop/fixes/fix_job.gd"
## Quick fix for wood: rub the wax stick over each gouge until it's full. Off the gouge it only smears.

const RUB_PX := 460.0        # rubbing that fills one gouge

var on := 0.0
var tip := Vector2.INF
var smears: Array = []       # [p, r]
var cur := -1

func setup() -> void:
	g._setup_fill()
	g.gouge_hints = false
	g.fill_q = 0.35
	for gg in g.gouges:
		gg["on"] = 0.0
		gg["off"] = 0.0
	g._set_info("Rub the wax back and forth over a gouge.")

func _near(p: Vector2) -> int:
	for i in g.gouges.size():
		var gg: Dictionary = g.gouges[i]
		if not gg.done and p.distance_to(gg.c) < gg.len * 0.5 + 62.0:
			return i
	return -1

func press(p: Vector2) -> void:
	tip = p + Vector2(0, -g.touch_lift)
	cur = _near(tip)
	if cur < 0 and not g.complete:
		g.float_text("Rub over one of the gouges", p, Palette.PAPER, 20)

func drag(p: Vector2, rel: Vector2) -> void:
	tip = p + Vector2(0, -g.touch_lift)
	if g.complete:
		return
	if cur < 0 or g.gouges[cur].done:
		cur = _near(tip)
	if cur < 0:
		return
	var gg: Dictionary = g.gouges[cur]
	var q: Vector2 = (tip - gg.c).rotated(-gg.a)
	var l := rel.length()
	if absf(q.x) < gg.len * 0.5 + 12.0 and absf(q.y) < gg.w * 0.5 + 14.0:
		gg.on += l
		gg.fill = minf(1.0, gg.on / RUB_PX)
	elif g.on_item(tip):
		gg.off += l
		if smears.is_empty() or smears[-1][0].distance_to(tip) > 9.0:
			smears.append([tip, randf_range(4.0, 7.0)])
	g._set_info("This gouge: %d%% full" % int(gg.fill * 100.0))
	if gg.fill >= 1.0:
		gg.done = true
		gg.sand = 0.45
		cur = -1
		var v := clampf(1.05 - 1.4 * gg.off / (gg.on + gg.off), 0.4, 1.0)
		g._score(v, "Filled" if v >= 0.8 else ("Bit smeary" if v >= 0.55 else "Wax everywhere"), gg.c)
		PSfx.play("pop", 0.7, -6.0)
		if g.gouges.all(func(x): return x.done):
			g._complete("Both gouges are full. Give the wax half an hour to go hard.")

func release(_p: Vector2) -> void:
	tip = Vector2.INF
	cur = -1

func draw() -> void:
	var fx: Control = g.fx
	for s in smears:
		fx.draw_circle(s[0], s[1], Color("#e9d6ab", 0.4))
	g._fill_draw()
	if g.capturing or g.complete:
		return
	for i in g.gouges.size():
		var gg: Dictionary = g.gouges[i]
		if gg.done:
			continue
		fx.draw_arc(gg.c, gg.len * 0.6 + 10, 0, TAU, 40, Color(Palette.GLOW if i == cur else Color.WHITE, 0.3 + 0.2 * sin(g._pulse_t * 4.0)), 2.5, true)
		if gg.fill > 0.0:
			fx.draw_arc(gg.c, gg.len * 0.6 + 16, -PI * 0.5, -PI * 0.5 + TAU * gg.fill, 40, Palette.MONEY, 5.0, true)
	if tip != Vector2.INF:
		WSIcons.draw(fx, "wax", tip + Vector2(20, -20), 64)

func demo() -> Dictionary:
	for gg in g.gouges:
		if not gg.done:
			var d: Vector2 = Vector2.from_angle(gg.a) * gg.len * 0.5
			return {"path": PackedVector2Array([gg.c - d, gg.c + d, gg.c - d, gg.c + d]), "hold": false}
	return {}
