extends "res://scenes/workshop/fixes/fix_job.gd"
## Quick fix for cloth: drag a patch over the split, then hold the iron on it and lift in the green.

var phase := "place"
var held := false
var at := Vector2.ZERO        # the patch's centre
var home := Vector2.ZERO
var rest := Vector2.ZERO
var grab := Vector2.ZERO
var shape := PackedVector2Array()   # round its own centre
var hem := PackedVector2Array()
var col := Color.WHITE
var heat := 0.0
var ironing := false
var pressed := 0.0            # how flat it lies, 0..1
var scorch := 0.0

func setup() -> void:
	g._setup_stitch()
	home = Seams.at(g.seam_pts, g.seam_len * 0.5)
	rest = corner(home)
	at = rest
	var k: float = g.ITEM_PX / Seams.ART
	# pinked edges, following the split so the whole of it is covered
	var d0: Vector2 = (g.seam_pts[0] - g.seam_pts[2]).normalized()
	var last: int = g.seam_pts.size() - 1
	var d1: Vector2 = (g.seam_pts[last] - g.seam_pts[last - 2]).normalized()
	var line := PackedVector2Array([g.seam_pts[0] + d0 * 10.0 * k])
	line.append_array(g.seam_pts)
	line.append(g.seam_pts[last] + d1 * 10.0 * k)
	var up := offset_line(line, 15.0 * k)
	var dn := offset_line(line, -15.0 * k)
	dn.reverse()
	var edge := up
	edge.append_array(dn)
	var ring := edge.duplicate()
	ring.append(edge[0])
	var n := int(Seams.length(ring) / 7.0)
	for i in n:
		var s := Seams.length(ring) * i / n
		var out := Seams.dir(ring, s).orthogonal()
		shape.append(Seams.at(ring, s) - home + out * (1.8 if i % 2 == 0 else -1.8))
	var up2 := offset_line(line, 11.0 * k)
	var dn2 := offset_line(line, -11.0 * k)
	dn2.reverse()
	up2.append_array(dn2)
	up2.append(up2[0])
	for p in up2:
		hem.append(p - home)
	# off the same bolt, near enough
	col = g.cloth_col.darkened(0.16) if g.cloth_col.get_luminance() > 0.45 else g.cloth_col.lightened(0.16)
	col.a = 1.0
	g._set_info("Drag the patch over the split.")

func tick(d: float) -> void:
	super.tick(d)
	if ironing:
		heat = minf(1.4, heat + d * 0.8)

func press(p: Vector2) -> void:
	if phase == "place":
		if p.distance_to(at) < 130.0:
			held = true
			grab = Vector2(0, -g.touch_lift) if g.touch_lift > 0.0 else at - p
			at = p + grab
			PSfx.play("blip", 1.4, -12.0)
		else:
			g.float_text("Pick up the patch", p, Palette.PAPER, 20)
	elif phase == "iron":
		if p.distance_to(home) < 150.0:
			ironing = true
			heat = 0.0
		else:
			g.float_text("Hold the iron on the patch", p, Palette.PAPER, 20)

func drag(p: Vector2, _rel: Vector2) -> void:
	if held:
		at = p + grab + wobble(Fix.tremble("iron", g.ez) * 0.6)

func release(_p: Vector2) -> void:
	if held:
		held = false
		var off := at.distance_to(home)
		var tol := Fix.place_tol("iron", g.ez)
		if off > tol:
			at = rest
			if off < tol * 3.0:
				g.float_text("Not quite over the split", home + Vector2(0, -40), Palette.PAPER, 20)
			return
		at = home + (at - home) * 0.4
		phase = "iron"
		var v := Fix.score_place(off, tol)
		g._score(v, "Right over it" if v >= 0.85 else ("Good enough" if v >= 0.5 else "A bit skew"), home)
		g.set_note("Now the iron. Press and hold on the patch, and lift when the heat is in the green.")
		g._set_info("Hold the iron on the patch.")
	elif ironing:
		ironing = false
		var band := Fix.press_band(g.ez)
		if heat < 0.3:
			g.float_text("Longer than that", home + Vector2(0, -40), Palette.PAPER, 20)
			return
		var v := Fix.score_hold(heat, band.x, band.y)
		pressed = clampf(heat / band.x, 0.4, 1.0)
		scorch = clampf(heat - band.y, 0.0, 0.4)
		phase = "done"
		g._score(v, "Stuck fast" if v >= 1.0 else ("Lifting at the edge" if heat < band.x else "Scorched it"), home)
		PSfx.play("whoosh", 0.7, -8.0)
		g._complete("The patch is on. Let it cool flat before anyone wears it.")

func draw() -> void:
	g._follow_art()
	var fx: Control = g.fx
	g._draw_split()
	var pts := PackedVector2Array()
	var sh := PackedVector2Array()
	var lift := 1.0 if held else (0.35 if phase == "place" else 0.12 * (1.0 - pressed))
	for p in shape:
		pts.append(at + p)
		sh.append(at + p + Vector2(4, 7) * lift)
	fx.draw_colored_polygon(sh, Color(0, 0, 0, 0.28))
	fx.draw_colored_polygon(pts, col.darkened(scorch).lerp(Color("#7a4a24"), scorch))
	pts.append(pts[0])
	fx.draw_polyline(pts, Color(Palette.INK, 0.75), 1.8, true)
	var line := PackedVector2Array()
	for p in hem:
		line.append(at + p)
	var s := 0.0
	var total := Seams.length(line)
	while s < total - 4.0:
		fx.draw_line(Seams.at(line, s), Seams.at(line, s + 5.0), Color(g.thread_col, 0.9), 1.6, true)
		s += 10.0
	if g.capturing or phase == "done":
		return
	if phase == "place":
		if held:
			fx.draw_arc(home, Fix.place_tol("iron", g.ez), 0, TAU, 40, Color(Palette.GLOW, 0.5), 2.0, true)
			fx.draw_circle(home, 4, Color(Palette.GLOW, 0.9))
		else:
			fx.draw_arc(at, 60 + 4 * sin(g._pulse_t * 4.0), 0, TAU, 36, Color(Palette.GLOW, 0.35), 2.0, true)
	else:
		WSIcons.draw(fx, "iron", home + (Vector2(0, -6) if ironing else Vector2(70, -70)), 96)
		if ironing:
			gauge(home, heat, Fix.press_band(g.ez), ["Lift in the green", "NOW!", "Too hot!"])

func demo() -> Dictionary:
	if phase == "place":
		return {"path": PackedVector2Array([rest, home]), "hold": false}
	return {"path": PackedVector2Array([home]), "hold": true} if phase == "iron" else {}
