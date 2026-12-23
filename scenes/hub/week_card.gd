extends PModal
## Rework step 13: "Who's where this week" (from the hub's who's-around slip). One row per friend you've
## met, one column per day of this week (today's in brass): their morning spot over their afternoon
## spot, each a little pill in the colour of the place (the Nest rose, Second Chances brass, Albright's
## plum, the sales sage, Pellerin's and Swapline teal); a dashed pencil pill where you can't drop in
## (doing the books, a day off). A mug marks the spots where they've time to sit with you for an hour;
## a moon and a word under the pills marks their evening spot that night. Read from FR's schedules, so
## story days (the Reyes sale, the last auction) show where they'll really be. The day columns widen with
## the screen (min(viewport - 80, ...)), and every word on it is 15 px or more.
##   await WeekCard.present()

const FR := preload("res://autoload/friendship.gd")
const PA := preload("res://scenes/notebook/people_art.gd")
const FV := preload("res://autoload/favours.gd")

const NAME_W := 150.0
const ROW_H := 70.0
const HEAD_H := 30.0
const PILL_H := 23.0
const FS := 16
## a day column: wider on a wider screen
var col_w := 130.0
const VENUE_COLS := {
	"booth": Color("#c46a5a"), "venue_thrift": Color("#c9a24a"), "venue_antique": Color("#6b4a6e"),
	"venue_estate": Color("#6f8a6a"), "venue_auction": Color("#2f6f73"), "venue_online": Color("#2f6f73"),
}

static func present() -> void:
	var m = load("res://scenes/hub/week_card.gd").new()
	PModal.root_add(m)
	await m.closed

## The friends shown (met ones, in the People order).
static func people() -> Array:
	return FR.friends().filter(func(n): return FR.met(str(n)))

## Monday of this week.
static func week_start() -> int:
	return GameState.day - GameState.weekday_index()

## One cell: {am: spot, pm: spot, eve: evening entry or {}} for npc on day d.
static func cell(npc: String, d: int) -> Dictionary:
	var out := {"am": FR.spot(npc, FR.spot_key(npc, d, "am")), "pm": FR.spot(npc, FR.spot_key(npc, d, "pm")), "eve": {}}
	var wd: String = FR.WD[GameState.weekday_index(d)]
	if FR.tier(npc) >= 0:
		for ev in FR.def(npc).get("evening", []):
			if (ev.get("days", []) as Array).has(wd) and FR.gate_open(ev.get("flag", null)):
				out.eve = ev
				break
	return out

func _build() -> void:
	var vw := get_viewport().get_visible_rect().size.x if get_viewport() else 1280.0
	col_w = clampf((minf(vw - 80.0, 1500.0) - 2 * 24 - 20 - NAME_W) / 7.0, 126.0, 190.0)
	panel_size = Vector2(NAME_W + col_w * 7 + 20, 0)
	panel.custom_minimum_size = panel_size
	panel.padding = 24
	body.add_theme_constant_override("separation", 8)
	var head := HBoxContainer.new()
	var title := Palette.label("Who's where this week", Palette.font_title_bold, 30, Palette.INK)
	head.add_child(title)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	var sub := Palette.label("mornings until 1 PM · afternoons · evenings: set off 4-6 PM", Palette.font_hand, 21, Palette.INK_SOFT)
	sub.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(sub)
	body.add_child(head)
	var ppl := people()
	var grid := Control.new()
	grid.custom_minimum_size = Vector2(NAME_W + col_w * 7, HEAD_H + ROW_H * maxi(ppl.size(), 1))
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.draw.connect(_draw_grid.bind(grid, ppl))
	body.add_child(grid)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 16)
	var legend := Control.new()
	legend.custom_minimum_size = Vector2(NAME_W + col_w * 7 - 220, 64 if FV.level("marisol") <= 0 else 92)
	legend.mouse_filter = Control.MOUSE_FILTER_IGNORE
	legend.draw.connect(_draw_legend.bind(legend))
	foot.add_child(legend)
	var ok := BrassButton.make("Got it", "wood", 200, 64)
	ok.pressed.connect(func(): close(null))
	foot.add_child(ok)
	body.add_child(foot)

func _draw_grid(g: Control, ppl: Array) -> void:
	var d0 := week_start()
	# day heads, today in brass
	for i in 7:
		var x := NAME_W + i * col_w
		var d := d0 + i
		var today := d == GameState.day
		if today:
			Palette.draw_round_rect(g, Rect2(x + 2, 0, col_w - 4, HEAD_H + ROW_H * ppl.size()), 8, Color(Palette.BRASS, 0.16), Color(Palette.BRASS, 0.7), 2)
		var t := "%s %d" % [FR.WD[i], d] if not today else "TODAY"
		var tw := Palette.font_ui_black.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		g.draw_string(Palette.font_ui_black, Vector2(x + (col_w - tw) * 0.5, 21), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.ink(Palette.BRASS_DARK) if today else Palette.INK_SOFT)
	for r in ppl.size():
		var npc := str(ppl[r])
		var y := HEAD_H + r * ROW_H
		g.draw_line(Vector2(0, y), Vector2(g.size.x, y), Color(Palette.INK, 0.12), 1.0)
		PA.draw_cameo(g, Vector2(28, y + ROW_H * 0.5), 19, 23, npc, "smile", false, Color("#efe3cc"), 1.15)
		g.draw_string(Palette.font_hand, Vector2(58, y + 40), FR.name_of(npc), HORIZONTAL_ALIGNMENT_LEFT, NAME_W - 60, 25, Palette.INK)
		for i in 7:
			var c := cell(npc, d0 + i)
			var x := NAME_W + i * col_w + 8
			_pill(g, Rect2(x, y + 3, col_w - 16, PILL_H), c.am, FR.tier(npc) >= 0)
			_pill(g, Rect2(x, y + 5 + PILL_H, col_w - 16, PILL_H), c.pm, FR.tier(npc) >= 0)
			var ev: Dictionary = c.eve
			# rw17: Marisol's preview day (her favour): the day before a sale, a plum PREVIEW tag
			if npc == "marisol" and FV.preview_on(d0 + i) and d0 + i >= GameState.day:
				var pr := Rect2(x, y + 50, mini(int(col_w - 16), 96), 19)
				Palette.draw_round_rect(g, pr, 9, Palette.PLUM, Palette.INK, 1)
				g.draw_string(Palette.font_ui_black, Vector2(pr.position.x + 8, pr.position.y + 15), "PREVIEW", HORIZONTAL_ALIGNMENT_LEFT, pr.size.x - 10, FS, Palette.PAPER_LIGHT)
			elif not ev.is_empty():
				HubGlyphs.draw(g, "moon", Vector2(x + 8, y + 59), 16, Palette.NIGHT)
				g.draw_string(Palette.font_ui_bold, Vector2(x + 20, y + 65), str(ev.get("short", "")), HORIZONTAL_ALIGNMENT_LEFT, col_w - 34, FS, Palette.NIGHT)

## A spot pill: the place's colour, its short name; dashed pencil when you can't drop in; a mug when
## they've time to sit (and you're not rivals).
func _pill(g: Control, r: Rect2, s: Dictionary, friendly: bool) -> void:
	var venue := str(s.get("venue", ""))
	var lbl := str(s.get("short", ""))
	if venue == "":
		var pts := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]
		for k in 4:
			g.draw_dashed_line(pts[k], pts[k + 1], Color(PA.PENCIL, 0.45), 1.2, 4.0)
		g.draw_string(Palette.font_ui_bold, Vector2(r.position.x + 7, r.position.y + 17), lbl, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 10, FS, Color(PA.PENCIL, 0.85))
		return
	var col: Color = VENUE_COLS.get(venue, Palette.WOOD)
	Palette.draw_round_rect(g, r, 9, Color(col, 0.22), Color(col, 0.75), 1)
	g.draw_string(Palette.font_ui_black, Vector2(r.position.x + 7, r.position.y + 17), lbl, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 28, FS, col.darkened(0.35))
	if bool(s.get("visit", false)) and friendly:
		_mug(g, Vector2(r.end.x - 12, r.position.y + r.size.y * 0.5))

func _mug(g: Control, c: Vector2) -> void:
	g.draw_rect(Rect2(c + Vector2(-6, -6), Vector2(10, 12)), Palette.PLUM)
	g.draw_arc(c + Vector2(5, 0), 3.6, -PI * 0.5, PI * 0.5, 8, Palette.PLUM, 1.8, true)

func _draw_legend(l: Control) -> void:
	var y := 26.0
	var x := 4.0
	Palette.draw_round_rect(l, Rect2(x, y - 14, 46, 18), 9, Color(Palette.ROSE, 0.22), Color(Palette.ROSE, 0.75), 1)
	l.draw_string(Palette.font_hand, Vector2(x + 54, y), "where you can find them", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Palette.INK)
	x += 260
	_mug(l, Vector2(x + 6, y - 5))
	l.draw_string(Palette.font_hand, Vector2(x + 20, y), "time to sit (an hour)", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Palette.INK)
	x += 210
	HubGlyphs.draw(l, "moon", Vector2(x + 7, y - 6), 18, Palette.NIGHT)
	l.draw_string(Palette.font_hand, Vector2(x + 22, y), "evening visit (ends the day)", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Palette.INK)
	l.draw_string(Palette.font_hand, Vector2(4, y + 30), "Dashed: somewhere you can't drop in. One evening visit a night: set off between four and six.", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Palette.INK_SOFT)
	if FV.level("marisol") > 0:
		Palette.draw_round_rect(l, Rect2(4, y + 42, 76, 19), 9, Palette.PLUM, Palette.INK, 1)
		l.draw_string(Palette.font_ui_black, Vector2(11, y + 57), "PREVIEW", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.PAPER_LIGHT)
		l.draw_string(Palette.font_hand, Vector2(90, y + 58), "Marisol walks you round before her sale: tap the estate sale on the map that day.", HORIZONTAL_ALIGNMENT_LEFT, l.size.x - 94, 19, Palette.PLUM.darkened(0.2))
