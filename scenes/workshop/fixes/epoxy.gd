extends "res://scenes/workshop/fixes/fix_job.gd"
## Better fix for china and glass: fit the pieces true, wipe the squeeze-out before it sets, paint over the seam.
## The pieces themselves are the glue job's (ws_repair.gd).

const BLOBS := 6
const SET_SEC := 7.0
const WIPE_PX := 95.0

var phase := "fit"
var seam := PackedVector2Array()
var blobs: Array = []         # {p, left}
var clock := 0.0
var running := false          # the clock starts with your first wipe
var paint: Trace
var brush := Vector2.INF
var fresh_touch := true      # painting waits for a new touch, not the end of a wipe
var hidden := 0.0             # how much of the seam the paint covers
var meter

func setup() -> void:
	g._setup_glue()
	# the outer join, where it's on the piece
	for q in g.hole_edge_uv:
		if WS.alpha_at(g.alpha_img, q) > 0.5:
			seam.append(g.uv_to_screen(q))
	g._set_info("Three pieces. Fit each one true: the epoxy holds them exactly where you leave them.")

## Called by the glue job once the last piece is in.
func fitted() -> void:
	_start_wipe()

## A do-over took the last piece out again.
func unfit() -> void:
	phase = "fit"
	blobs.clear()
	if meter != null:
		meter.visible = false

func _start_wipe() -> void:
	phase = "wipe"
	running = false
	clock = SET_SEC * (0.6 + 0.4 * g.ez)
	blobs.clear()
	var l := Seams.length(seam)
	for i in BLOBS:
		blobs.append({"p": Seams.at(seam, l * (i + 0.5) / BLOBS), "left": 1.0})
	if meter == null:
		meter = g.add_meter("Until it sets", Palette.TEAL)
		g.note_extra.move_child(meter, 0)
	meter.visible = true
	meter.value = 1.0
	g.set_note("Epoxy has squeezed out along the seam. Rub every bead of it away before it sets. The clock starts when you do.")
	g._set_info("Rub away the beads of epoxy.")

func tick(d: float) -> void:
	super.tick(d)
	if phase == "wipe" and running:
		clock -= d
		meter.value = clampf(clock / (SET_SEC * (0.6 + 0.4 * g.ez)), 0.0, 1.0)
		meter.col = Palette.TEAL if meter.value > 0.3 else Palette.DANGER
		meter.queue_redraw()
		if clock <= 0.0:
			_wiped()

func press(p: Vector2) -> void:
	match phase:
		"fit":
			g._glue_press(p)
		"wipe":
			brush = p
			running = true
		"paint":
			fresh_touch = true
			brush = p + Vector2(0, -g.touch_lift)
			_paint()

func drag(p: Vector2, rel: Vector2) -> void:
	match phase:
		"fit":
			g._glue_drag(p)
		"wipe":
			brush = p
			var left := 0.0
			for b in blobs:
				if Geometry2D.get_closest_point_to_segment(b.p, p - rel, p).distance_to(b.p) < 24.0:
					b.left = maxf(0.0, b.left - rel.length() / WIPE_PX)
				left += b.left
			if left <= 0.0:
				_wiped()
		"paint":
			if fresh_touch:
				brush = p + Vector2(0, -g.touch_lift)
				_paint()

func release(_p: Vector2) -> void:
	brush = Vector2.INF
	if phase == "fit":
		g._glue_release()

func _wiped() -> void:
	var left := 0.0
	for b in blobs:
		left += b.left
	var v := clampf(1.0 - left / BLOBS, 0.05, 1.0)
	g._score(v, "Clean as a whistle" if v >= 0.98 else ("Nearly all" if v >= 0.6 else "It's set hard"), Seams.at(seam, Seams.length(seam) * 0.5))
	g.undo_fn = _start_wipe
	meter.visible = false
	_start_paint()

func _start_paint() -> void:
	phase = "paint"
	hidden = 0.0
	fresh_touch = false
	brush = Vector2.INF
	paint = Trace.new(seam, Fix.trace_tol("epoxy", g.ez))
	g.set_note("Now touch in the color. Start at the green dot and paint along the seam with a fine brush. Stay on the line.")
	g._set_info("Paint along the seam.")

func _paint() -> void:
	if not paint.follow(brush):
		g._set_info("Painted %d%%" % int(paint.prog / paint.length * 100.0))
		return
	var v := paint.score()
	hidden = v
	phase = "done"
	g._score(v, "Can't see it" if v >= 0.85 else ("Close match" if v >= 0.55 else "Wandered off"), paint.head())
	g.undo_fn = _start_paint
	g._complete("Fitted, wiped and touched in. Clamp it and let the epoxy cure on the bench.")

func draw_under() -> void:
	g._glue_draw_under()

func draw() -> void:
	g._glue_draw()
	var fx: Control = g.fx
	for b in blobs:
		if b.left > 0.02:
			var r: float = 4.0 + 7.0 * b.left
			fx.draw_circle(b.p + Vector2(1, 2), r, Color(0, 0, 0, 0.3))
			fx.draw_circle(b.p, r, Color("#d9a648", 0.95))
			fx.draw_circle(b.p + Vector2(-r, -r) * 0.3, r * 0.3, Color(1, 1, 1, 0.7))
	if paint != null and phase == "paint" and paint.laid.size() > 1:
		fx.draw_polyline(paint.laid, Color(g.chip_col.lightened(0.15), 0.55), 5.0, true)
	if g.capturing or phase == "done":
		return
	if phase == "wipe":
		for b in blobs:
			if b.left > 0.02:
				fx.draw_arc(b.p, 20 + 3 * sin(g._pulse_t * 5.0), 0, TAU, 24, Color(Palette.GLOW, 0.5), 2.0, true)
		if brush != Vector2.INF:
			WSIcons.draw(fx, "polishcloth", brush, 58)
	elif phase == "paint":
		draw_trace_head(paint)
		if brush != Vector2.INF:
			WSIcons.draw(fx, "brush", brush + Vector2(-20, -20), 52)

func demo() -> Dictionary:
	match phase:
		"fit":
			for pc in g.pieces:
				if not pc.placed:
					return {"path": PackedVector2Array([pc.rest, pc.target]), "hold": false}
		"wipe":
			for b in blobs:
				if b.left > 0.02:
					return {"path": PackedVector2Array([b.p + Vector2(-26, 0), b.p + Vector2(26, 0), b.p + Vector2(-26, 0), b.p + Vector2(26, 0)]), "hold": false}
		"paint":
			return {"path": seam, "hold": false}
	return {}

func mend_line() -> PackedVector2Array:
	return seam
