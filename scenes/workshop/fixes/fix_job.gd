extends RefCounted
## One of the newer repair jobs, run inside the repair overlay (ws_repair.gd). `g` is that overlay: the item, its
## work masks, scoring (g._score) and drawing (g.fx over the item, g.under_fx under it) are all its.
## Subclasses override the hooks. After each scored step they set g.undo_fn, so a do-over can put it back.

const WS := preload("res://scenes/workshop/ws_common.gd")
const Fix := preload("res://scenes/workshop/ws_fix.gd")
const Look := preload("res://scenes/workshop/ws_look.gd")
const Seams := preload("res://scenes/workshop/ws_seams.gd")
const WSIcons := preload("res://scenes/workshop/ws_icons.gd")

var g
var t := 0.0

func setup() -> void:
	pass
func tick(d: float) -> void:
	t += d
func press(_p: Vector2) -> void:
	pass
func drag(_p: Vector2, _rel: Vector2) -> void:
	pass
func release(_p: Vector2) -> void:
	pass
func draw_under() -> void:
	pass
func draw() -> void:
	pass
## The gesture the player should make now, for the tutorial hand: {path: PackedVector2Array, hold: bool}. {} = none.
func demo() -> Dictionary:
	return {}
## The line of the mend, on screen, for the finishing pass.
func mend_line() -> PackedVector2Array:
	return PackedVector2Array()

## Free corner of the mat for something waiting to be picked up: the one farthest from `from`.
func corner(from: Vector2) -> Vector2:
	var best := Vector2.ZERO
	var bd := -1.0
	for c in [Vector2(400, 200), Vector2(880, 200), Vector2(400, 628), Vector2(880, 628)]:
		var d := from.distance_to(c)
		if d > bd:
			bd = d
			best = c
	return best

func wobble(amp: float) -> Vector2:
	return Vector2(sin(t * 7.7) + 0.5 * sin(t * 13.1 + 1.0), cos(t * 6.3) + 0.5 * sin(t * 11.7)) * amp

static func offset_line(line: PackedVector2Array, by: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var last := line.size() - 1
	for i in line.size():
		var n := (line[mini(last, i + 1)] - line[maxi(0, i - 1)]).orthogonal().normalized()
		out.append(line[i] + n * by)
	return out

static func ribbon(line: PackedVector2Array, half: float) -> PackedVector2Array:
	var out := offset_line(line, half)
	var back := offset_line(line, -half)
	back.reverse()
	out.append_array(back)
	return out

## A gauge floating clear of the finger: `level` 0..1.5, good between band.x and band.y.
func gauge(at: Vector2, level: float, band: Vector2, words: Array) -> void:
	var fx: Control = g.fx
	var w := 300.0
	var pos := Vector2(clampf(at.x - w * 0.5, 316.0, 964.0 - w), clampf(at.y - 190.0, 170.0, 560.0))
	var r := Rect2(pos, Vector2(w, 34))
	var x := func(v: float) -> float: return r.position.x + 3 + (r.size.x - 6) * clampf(v / 1.4, 0, 1)
	Palette.draw_round_rect(fx, Rect2(r.position + Vector2(-10, -36), r.size + Vector2(20, 46)), 14, Color(Palette.INK, 0.82))
	Palette.draw_round_rect(fx, r, 10, Palette.PAPER_DARK, Palette.INK, 2)
	fx.draw_rect(Rect2(x.call(band.x), r.position.y + 3, x.call(band.y) - x.call(band.x), 28), Color(Palette.MONEY, 0.85))
	fx.draw_rect(Rect2(r.position.x + 3, r.position.y + 9, maxf(0.0, x.call(level) - r.position.x - 3), 16), Palette.ROSE.lightened(0.25))
	fx.draw_line(Vector2(x.call(level), r.position.y - 4), Vector2(x.call(level), r.end.y + 4), Palette.INK, 3.0, true)
	var word := str(words[0]) if level < band.x else (str(words[1]) if level <= band.y else str(words[2]))
	fx.draw_string(Palette.font_ui_black, Vector2(r.position.x, r.position.y - 11), word, HORIZONTAL_ALIGNMENT_CENTER, w, 20, Palette.PAPER)

## Follows a line from its start; keeps how far off it you strayed.
class Trace extends RefCounted:
	var line: PackedVector2Array
	var length := 0.0
	var tol := 14.0
	var prog := 0.0
	var dev := 0.0
	var walked := 0.0
	var laid := PackedVector2Array()

	func _init(l: PackedVector2Array, tolerance: float) -> void:
		line = l
		tol = tolerance
		length = Seams.length(l)

	func head() -> Vector2:
		return Seams.at(line, prog)

	## True when the end is reached.
	func follow(p: Vector2) -> bool:
		var best := INF
		var at := 0.0
		var acc := 0.0
		# only the stretch just ahead counts, so a line that doubles back can't be jumped
		for i in range(1, line.size()):
			var a := line[i - 1]
			var b := line[i]
			var l := a.distance_to(b)
			if l > 0.0 and acc + l >= prog - 10.0 and acc <= prog + 60.0:
				var q := Geometry2D.get_closest_point_to_segment(p, a, b)
				var s := acc + a.distance_to(q)
				var d := p.distance_to(q)
				if d < best and s >= prog - 10.0 and s <= prog + 60.0:
					best = d
					at = s
			acc += l
		if best > tol * 3.0:
			return false
		if at > prog:
			dev += clampf(best / tol, 0.0, 2.0) * (at - prog)
			walked += at - prog
			prog = at
			laid.append(p)
		return prog >= length - 6.0

	func score() -> float:
		return Fix.score_trace(dev / maxf(1.0, walked))

	func done_line() -> PackedVector2Array:
		var out := PackedVector2Array()
		var s := 0.0
		while s < prog:
			out.append(Seams.at(line, s))
			s += 6.0
		out.append(head())
		return out

func draw_trace_head(tr: Trace) -> void:
	var fx: Control = g.fx
	var s := tr.prog + 18.0
	while s < tr.length:
		fx.draw_circle(Seams.at(tr.line, s), 2.6, Color(1, 1, 1, 0.65))
		s += 18.0
	var h := tr.head()
	fx.draw_circle(h, 12 + 3 * sin(g._pulse_t * 5.0), Color(Palette.MONEY, 0.45))
	fx.draw_circle(h, 7, Palette.MONEY)
	fx.draw_arc(h, tr.tol, 0, TAU, 28, Color(1, 1, 1, 0.35), 1.5, true)
