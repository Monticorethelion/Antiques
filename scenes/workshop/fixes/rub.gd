extends "res://scenes/workshop/fixes/fix_job.gd"
## Quick fix for metal: wipe the whole piece before the treated cloth runs dry. Going over the same place twice
## wastes it. Lifts the film and most of the blotches, never all of them.

const N := 40
const R := 44.0

var cells := PackedByteArray()   # 1 = metal still to wipe, 2 = wiped
var total := 0
var done := 0
var life := 0.0
var life0 := 1.0
var tip := Vector2.INF
var meter

func setup() -> void:
	g._setup_polish()
	g.speed_meter.queue_free()
	g.speed_meter = null
	var sil: PackedByteArray = Look.silhouette(g.alpha_img, N)
	cells = sil
	for c in sil:
		total += c
	var area: float = float(total) / float(N * N) * g.ITEM_PX * g.ITEM_PX
	# enough to cover it once with a fair margin for overlap and turning
	life0 = maxf(700.0, area / (R * 1.5) * 1.55 * (0.7 + 0.3 * g.ez) + 260.0)
	life = life0
	meter = g.add_meter("Cloth left", Palette.TEAL)
	g.note_extra.move_child(meter, 0)
	meter.value = 1.0
	g._set_info("Wipe all of it. The cloth won't last.")

func cover() -> float:
	return float(done) / maxf(1.0, total)

func press(p: Vector2) -> void:
	tip = p
	_wipe(p, 0.0)

func drag(p: Vector2, rel: Vector2) -> void:
	tip = p
	# a fast stroke still wipes everything it passes
	var steps := maxi(1, int(rel.length() / 18.0))
	for i in steps:
		_wipe(p - rel * (1.0 - float(i + 1) / steps), rel.length() / steps)

func release(_p: Vector2) -> void:
	tip = Vector2.INF

func _wipe(p: Vector2, l: float) -> void:
	if g.complete:
		return
	var uv: Vector2 = g.screen_to_uv(p)
	var r: float = R / g.ITEM_PX
	var hit := false
	for y in range(maxi(0, int((uv.y - r) * N)), mini(N - 1, int((uv.y + r) * N)) + 1):
		for x in range(maxi(0, int((uv.x - r) * N)), mini(N - 1, int((uv.x + r) * N)) + 1):
			if cells[y * N + x] == 0 or Vector2((x + 0.5) / N, (y + 0.5) / N).distance_to(uv) > r:
				continue
			hit = true
			if cells[y * N + x] == 1:
				cells[y * N + x] = 2
				done += 1
	if hit:
		life -= l
	g.wm.brush(uv, r * 1.15, 0, 0.84, 0.6, g.inside_px)
	g.wf.brush(uv, r, 0, 0.25, 0.2, g.inside_px)
	meter.value = clampf(life / life0, 0.0, 1.0)
	meter.word = "%d%% wiped" % int(cover() * 100.0)
	meter.col = Palette.TEAL if meter.value > 0.25 else Palette.DANGER
	meter.queue_redraw()
	if cover() >= 0.95 or life <= 0.0:
		var v := 1.0 if cover() >= 0.95 else clampf(cover(), 0.4, 1.0)
		g._score(v, "All of it" if v >= 0.95 else ("Most of it" if v >= 0.75 else "Patchy"), g.item_rect.get_center())
		g.look_mat.set_shader_parameter("shine", 0.5)
		g._complete("Wiped over. The deep tarnish is still there, but it looks cared for." if v >= 0.75 else "The cloth's dry. It'll have to do.")

func draw() -> void:
	if tip != Vector2.INF and not g.capturing and not g.complete:
		g.fx.draw_arc(tip, R, 0, TAU, 36, Color(1, 1, 1, 0.45), 2.0, true)
		WSIcons.draw(g.fx, "polishcloth", tip + Vector2(0, -g.touch_lift * 0.4), 72)

func demo() -> Dictionary:
	if g.complete:
		return {}
	var b := Rect2(g.uv_to_screen(g.item_bounds.position), g.item_bounds.size * g.ITEM_PX)
	var out := PackedVector2Array()
	for i in 4:
		var y := b.position.y + b.size.y * (0.1 + 0.267 * i)
		var xs := [b.position.x + b.size.x * 0.1, b.position.x + b.size.x * 0.9]
		if i % 2 == 1:
			xs.reverse()
		out.append(Vector2(xs[0], y))
		out.append(Vector2(xs[1], y))
	return {"path": out, "hold": false}
