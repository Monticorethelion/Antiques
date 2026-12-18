extends PModal
## Rework step 13: "Who's where this week" (from the hub's who's-around slip). One row per friend you've
## met, one column per day of this week (today's in brass): their morning spot over their afternoon
## spot, each a little pill in the colour of the place (the Nest rose, Second Chances brass, Albright's
## plum, the sales sage, Pellerin's and Swapline teal); a dashed pencil pill where you can't drop in
## (doing the books, a day off). A mug marks the spots where they've time to sit with you for an hour;
## a moon and a word under the pills marks their evening spot that night. Read from FR's schedules, so
## story days (the Reyes sale, the last auction) show where they'll really be.
##   await WeekCard.present()

const FR := preload("res://autoload/friendship.gd")
const PA := preload("res://scenes/notebook/people_art.gd")

const NAME_W := 150.0
const COL_W := 126.0
const ROW_H := 64.0
const HEAD_H := 30.0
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
	panel_size = Vector2(NAME_W + COL_W * 7 + 20, 0)
	panel.custom_minimum_size = panel_size
	panel.padding = 24
	body.add_theme_constant_override("separation", 8)
	var head := HBoxContainer.new()
	var title := Palette.label("Who's where this week", Palette.font_title_bold, 30, Palette.INK)
	head.add_child(title)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	var sub := Palette.label("mornings until 1 PM · afternoons · evenings after six", Palette.font_hand, 21, Palette.INK_SOFT)
	sub.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(sub)
	body.add_child(head)
	var ppl := people()
	var grid := Control.new()
	grid.custom_minimum_size = Vector2(NAME_W + COL_W * 7, HEAD_H + ROW_H * maxi(ppl.size(), 1))
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.draw.connect(_draw_grid.bind(grid, ppl))
	body.add_child(grid)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 16)
	var legend := Control.new()
	legend.custom_minimum_size = Vector2(NAME_W + COL_W * 7 - 220, 64)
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
		var x := NAME_W + i * COL_W
		var d := d0 + i
		var today := d == GameState.day
		if today:
			Palette.draw_round_rect(g, Rect2(x + 2, 0, COL_W - 4, HEAD_H + ROW_H * ppl.size()), 8, Color(Palette.BRASS, 0.16), Color(Palette.BRASS, 0.7), 2)
		var t := "%s %d" % [FR.WD[i], d] if not today else "TODAY"
		var tw := Palette.font_ui_black.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		g.draw_string(Palette.font_ui_black, Vector2(x + (COL_W - tw) * 0.5, 21), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Palette.BRASS_DARK if today else Palette.INK_SOFT)
	for r in ppl.size():
		var npc := str(ppl[r])
		var y := HEAD_H + r * ROW_H
		g.draw_line(Vector2(0, y), Vector2(g.size.x, y), Color(Palette.INK, 0.12), 1.0)
		PA.draw_cameo(g, Vector2(28, y + ROW_H * 0.5), 19, 23, npc, "smile", false, Color("#efe3cc"), 1.15)
		g.draw_string(Palette.font_hand, Vector2(58, y + 40), FR.name_of(npc), HORIZONTAL_ALIGNMENT_LEFT, NAME_W - 60, 25, Palette.INK)
		for i in 7:
			var c := cell(npc, d0 + i)
			var x := NAME_W + i * COL_W + 8
			_pill(g, Rect2(x, y + 5, COL_W - 16, 20), c.am, FR.tier(npc) >= 0)
			_pill(g, Rect2(x, y + 27, COL_W - 16, 20), c.pm, FR.tier(npc) >= 0)
			var ev: Dictionary = c.eve
			if not ev.is_empty():
				HubGlyphs.draw(g, "moon", Vector2(x + 7, y + 56), 11, Palette.NIGHT)
				g.draw_string(Palette.font_ui_bold, Vector2(x + 16, y + 61), str(ev.get("short", "")), HORIZONTAL_ALIGNMENT_LEFT, COL_W - 30, 12, Palette.NIGHT)

## A spot pill: the place's colour, its short name; dashed pencil when you can't drop in; a mug when
## they've time to sit (and you're not rivals).
func _pill(g: Control, r: Rect2, s: Dictionary, friendly: bool) -> void:
	var venue := str(s.get("venue", ""))
	var lbl := str(s.get("short", ""))
	if venue == "":
		var pts := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]
		for k in 4:
			g.draw_dashed_line(pts[k], pts[k + 1], Color(PA.PENCIL, 0.45), 1.2, 4.0)
		g.draw_string(Palette.font_ui_bold, Vector2(r.position.x + 7, r.position.y + 15), lbl, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 10, 12, Color(PA.PENCIL, 0.8))
		return
	var col: Color = VENUE_COLS.get(venue, Palette.WOOD)
	Palette.draw_round_rect(g, r, 9, Color(col, 0.22), Color(col, 0.75), 1)
	g.draw_string(Palette.font_ui_black, Vector2(r.position.x + 7, r.position.y + 15), lbl, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 26, 12, col.darkened(0.35))
	if bool(s.get("visit", false)) and friendly:
		_mug(g, Vector2(r.end.x - 10, r.position.y + 10))

func _mug(g: Control, c: Vector2) -> void:
	g.draw_rect(Rect2(c + Vector2(-5, -5), Vector2(8, 10)), Palette.PLUM)
	g.draw_arc(c + Vector2(4, 0), 3.0, -PI * 0.5, PI * 0.5, 8, Palette.PLUM, 1.6, true)

func _draw_legend(l: Control) -> void:
	var y := 26.0
	var x := 4.0
	Palette.draw_round_rect(l, Rect2(x, y - 14, 46, 18), 9, Color(Palette.ROSE, 0.22), Color(Palette.ROSE, 0.75), 1)
	l.draw_string(Palette.font_hand, Vector2(x + 54, y), "where you can find them", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Palette.INK)
	x += 260
	_mug(l, Vector2(x + 6, y - 5))
	l.draw_string(Palette.font_hand, Vector2(x + 20, y), "time to sit (an hour)", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Palette.INK)
	x += 210
	HubGlyphs.draw(l, "moon", Vector2(x + 6, y - 5), 13, Palette.NIGHT)
	l.draw_string(Palette.font_hand, Vector2(x + 20, y), "evening visit (ends the day)", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Palette.INK)
	l.draw_string(Palette.font_hand, Vector2(4, y + 30), "Dashed: somewhere you can't drop in. One evening visit a night, before eight.", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Palette.INK_SOFT)
