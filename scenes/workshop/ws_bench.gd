extends Control
## "On the bench" board: one row per bench slot with a progress clock around the item, what it's
## doing and when it's ready; locked slots advertise the upgrade. Tap a row to wait it out.

signal job_tapped(job: Dictionary)
signal locked_tapped()
signal empty_tapped()

const WS := preload("res://scenes/workshop/ws_common.gd")
const ROW_H := 86.0
const ROW_GAP := 8.0
const TOP := 58.0

var _thumbs: Dictionary = {}
var _rows: Array = []        # [{rect, job|null, kind:"job"|"empty"|"locked"}]
var _minute := -1            # the clock when it was last drawn

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	refresh()

func refresh() -> void:
	for k in _thumbs:
		_thumbs[k].queue_free()
	_thumbs.clear()
	_rows.clear()
	var jobs := WS.jobs()
	var slots := WS.bench_slots()
	for i in WS.BENCH_MAX:
		var r := Rect2(12, TOP + i * (ROW_H + ROW_GAP), size.x - 24, ROW_H)
		if i < jobs.size():
			var j: Dictionary = jobs[i]
			_rows.append({"rect": r, "job": j, "kind": "job"})
			var inst := GameState.get_item(str(j.uid))
			var tr := WS.art_rect(inst, 54)
			tr.position = r.position + Vector2(12, (ROW_H - 54) * 0.5)
			add_child(tr)
			_thumbs[str(j.uid)] = tr
		elif i < slots:
			_rows.append({"rect": r, "job": null, "kind": "empty"})
		elif i == maxi(slots, jobs.size()):
			# only the next purchasable slot is advertised; further ones stay out of the way
			_rows.append({"rect": r, "job": null, "kind": "locked"})
	queue_redraw()

func _process(_delta: float) -> void:
	if _minute != GameState.abs_minute():
		_minute = GameState.abs_minute()
		queue_redraw()

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
		for row in _rows:
			if row.rect.has_point(e.position):
				PSfx.play("click", 1.0, -5.0)
				match str(row.kind):
					"job":
						job_tapped.emit(row.job)
					"locked":
						locked_tapped.emit()
					"empty":
						empty_tapped.emit()
				accept_event()
				return

func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	Palette.draw_paper(self, r, 23, Palette.PAPER, {"amp": 3.0, "shadow": 1.3})
	# header
	var f: Font = Palette.font_title_bold
	draw_string(f, Vector2(18, 38), "On the Bench", HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Palette.INK)
	var used := WS.jobs().size()
	var cap := "%d / %d" % [used, WS.bench_slots()]
	var cw := Palette.font_ui_black.get_string_size(cap, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	Palette.draw_round_rect(self, Rect2(size.x - cw - 30, 18, cw + 16, 24), 12, Palette.WOOD, Palette.INK, 1)
	draw_string(Palette.font_ui_black, Vector2(size.x - cw - 22, 36), cap, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.PAPER)
	draw_line(Vector2(18, 48), Vector2(size.x - 18, 48), Color(Palette.INK, 0.25), 1.5)
	for row in _rows:
		var rr: Rect2 = row.rect
		match str(row.kind):
			"job":
				_draw_job(rr, row.job)
			"empty":
				_dashed(rr, Color(Palette.INK, 0.35))
				draw_string(Palette.font_ui_black, rr.position + Vector2(16, 36), "Free slot", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.INK_SOFT)
				draw_string(Palette.font_ui_semibold, rr.position + Vector2(16, 58), "Clean or repair to fill it", HORIZONTAL_ALIGNMENT_LEFT, rr.size.x - 24, 16, Color(Palette.INK_SOFT, 0.8))
			"locked":
				Palette.draw_round_rect(self, rr, 10, Color(Palette.PAPER_DARK, 0.6))
				_dashed(rr, Color(Palette.INK, 0.2))
				var WSIcons := preload("res://scenes/workshop/ws_icons.gd")
				WSIcons.draw(self, "lock", rr.position + Vector2(34, rr.size.y * 0.5), 34)
				draw_string(Palette.font_ui_black, rr.position + Vector2(62, 36), "Extra space", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(Palette.INK_SOFT, 0.85))
				var idx := _rows.find(row)
				var price: int = WS.BENCH_COST[clampi(idx, 0, WS.BENCH_COST.size() - 1)] if idx == WS.bench_slots() else 0
				var sub := "Clear a corner: %s" % Palette.money_str(price) if price > 0 else "Unlock the slot above first"
				draw_string(Palette.font_ui_semibold, rr.position + Vector2(62, 58), sub, HORIZONTAL_ALIGNMENT_LEFT, rr.size.x - 70, ScreenFit.text_size(Palette.font_ui_semibold, sub, rr.size.x - 70, 16), Color(Palette.INK_SOFT, 0.8))

func _draw_job(rr: Rect2, j: Dictionary) -> void:
	var rem := WS.remaining(j)
	var ready := rem <= 0
	var bg := Palette.PAPER_LIGHT if not ready else Color("#e3efd9")
	Palette.draw_round_rect(self, rr, 10, bg, Color(Palette.INK, 0.55), 2)
	var c := rr.position + Vector2(39, rr.size.y * 0.5)
	draw_circle(c, 35, Color(Palette.INK, 0.12))
	draw_arc(c, 33, 0, TAU, 48, Color(Palette.INK, 0.2), 5, true)
	var p := WS.progress(j)
	var col := Palette.TEAL if str(j.get("kind", "")) == "clean" else Palette.ROSE
	draw_arc(c, 33, -PI * 0.5, -PI * 0.5 + TAU * p, 48, col, 5, true)
	# clock hand sweeping
	var hand := Vector2.from_angle(-PI * 0.5 + TAU * p) * 33
	draw_circle(c + hand, 5, Palette.INK)
	draw_circle(c + hand, 3.5, Palette.BRASS_LIGHT)
	var x := rr.position.x + 82
	var w := rr.size.x - 88
	var inst := GameState.get_item(str(j.uid))
	var nm := ItemDB.display_name(inst) if not inst.is_empty() else str(j.get("name", "Item"))
	draw_string(Palette.font_ui_black, Vector2(x, rr.position.y + 26), ScreenFit.shorten(Palette.font_ui_black, nm, 16, w - 4), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.INK)
	draw_string(Palette.font_ui_bold, Vector2(x, rr.position.y + 46), WS.kind_label(str(j.get("kind", ""))).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, w, ScreenFit.text_size(Palette.font_ui_bold, WS.kind_label(str(j.get("kind", ""))).to_upper(), w, 16), col.darkened(0.1))
	var tl := ItemDB.duration_label(rem) + " left" if not ready else "Ready!"
	draw_string(Palette.font_ui_black, Vector2(x, rr.position.y + 70), tl, HORIZONTAL_ALIGNMENT_LEFT, w, 18, Palette.TEAL.darkened(0.2) if not ready else Palette.ink(Palette.MONEY))
	var sub := WS.ready_label(j) if not ready else ""
	if sub != "":
		var sw := Palette.font_ui_semibold.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		if sw < w - 4 - Palette.font_ui_black.get_string_size(tl, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x - 8:
			draw_string(Palette.font_ui_semibold, Vector2(rr.end.x - sw - 10, rr.position.y + 69), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.INK_SOFT)

func _dashed(r: Rect2, col: Color) -> void:
	var pts := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]
	for i in 4:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var L := a.distance_to(b)
		var d := 0.0
		while d < L:
			draw_line(a.lerp(b, d / L), a.lerp(b, minf(d + 8.0, L) / L), col, 1.5)
			d += 14.0
