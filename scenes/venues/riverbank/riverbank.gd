extends Control
## Rework step 21: the riverbank below the falls, where the Larkspur Pottery Works stood (rules:
## autoload/riverbank.gd "RB"; scenes: data/story/rw21_riverbank.vn; art: art/backgrounds/riverbank.svg).
## Two views on one screen:
##   The bank: a card on the right (the river today and the light left, four stretches of bank to dig, each with
##     how much it still holds and the story's mark on it; the charger's trail and what the bank's given, at the
##     foot). A stretch dug today is done for the day (the grid wouldn't change; the bank's not a slot machine).
##   A sitting: the stretch as a 6 x 3 grid of squares (RB.sit_begin), each with its sign on the surface (a glint,
##     a dark stain, plain silt); the trowel (quick, may chip), the brush (slow, safe) or the probe (r2: a few
##     minutes, a few a sitting: solid / gritty / soft marked on the square), each a 64 px+ toggle with its
##     minutes on it; tap a square to dig (RB.dig) or probe it (RB.probe). What came out is drawn in the hole and
##     said in the line under the grid; a dug square's walls point (amber chevrons) at neighbours with a whole find
##     in them (RB.hints). On a rising day the water creeps up the bottom row (RB.creep), then covers it, then the
##     sitting's over. "Climb out" ends the sitting (RB.sit_end); so do the light and the water. Under the third
##     window (the charger's trail) its columns are washed gold and labelled. Coming back the same day resumes the
##     sitting (its card says so).
## Arrival: the drive (RB.TRAVEL, unless Router.params.no_travel), waiting for the light till eight if early; the
## first time, the "first" scene. Closed (high water, the finale, too late, the night): a line on the bridge, back
## to the hub, no drive charged. r2: on a rising day nobody tells you the minute: you can drive down and find the
## water up ("water": the drive's spent, back you go). The background's third window is lit from the charger
## trail's third stage (riverbank_lit.svg).
## Back returns to the hub (ending any sitting).

const RB := preload("res://autoload/riverbank.gd")
const HS := preload("res://autoload/society.gd")
const CARD := Vector2(560, 92)
## r2: the tool toggles (three now, and Climb out, in the grid's width)
const TOOL_W := 172
const SQ := Vector2(120, 104)
const GAP := 8.0
const GREEN := Color("#3e5a3a")

var busy := false
var _top: TopBar
var _bg: TextureRect
## the bank's card
var _panel: PaperPanel
var _clock_l: Label
var _river_l: Label
var _foot_l: RichTextLabel
var _cards: Dictionary = {}
## the sitting
var _dig: PaperPanel
var _dig_title: Label
var _dig_clock: Label
var _grid: Control
var _tools: Dictionary = {}
var _out_btn: BrassButton
var _say_l: RichTextLabel
var _tally_l: Label
var tool := "trowel"
## what just happened (the card's foot, or the line under the grid)
var _last := ""
## shots / tests: {"skip_arrival": true, "no_travel": true, "stay": true (leaving sets `left` instead of going to the hub)}
var opts: Dictionary = {}
var left := false

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg = TextureRect.new()
	_bg.texture = load("res://art/backgrounds/%s.svg" % RB.bg_name())
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg)
	_build_panel()
	_build_dig()
	_top = TopBar.new()
	_top.title = "The Riverbank"
	_top.show_back = true
	_top.close_note = _close_note()
	_top.back_pressed.connect(_on_back)
	add_child(_top)
	var p: Dictionary = Router.params if Router.current_key == "venue_riverbank" else {}
	opts = p
	# r2: a sitting from an earlier day is over before anything else (it never outlives its day)
	RB.settle()
	var arrive := GameState.minute + (0 if bool(p.get("no_travel", false)) else RB.TRAVEL)
	var why := RB.enter_reason(arrive)
	if why != "":
		_refresh()
		_closed(why)
		return
	if not bool(p.get("no_travel", false)):
		GameState.advance_time(RB.TRAVEL)
	if GameState.minute < RB.OPEN:
		GameState.advance_time(RB.OPEN - GameState.minute)
	if RB.water_up():
		# r2: a rising day, and you came down too late to see it (the drive's spent)
		_refresh()
		_closed("water")
		return
	RB.data()["visits"] = int(RB.data().visits) + 1
	_refresh()
	if not bool(p.get("skip_arrival", false)):
		_arrive.call_deferred()

func _close_note() -> String:
	if RB.river() == "rising":
		return RB.rise_word()
	return "Light till 6 PM"

# ---------------------------------------------------------------------------------------- the bank's card
## Friends don't ask for a chat while you're down in the dig (friend_chat.gd).
func chat_quiet() -> bool:
	return _dig != null and _dig.visible

func _build_panel() -> void:
	_panel = PaperPanel.new()
	_panel.look = "card"
	_panel.padding = 20
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.offset_left = -24 - 604
	_panel.offset_right = -24
	_panel.offset_top = 96
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_panel.add_child(v)
	v.add_child(Palette.label("THE RIVERBANK  ·  BELOW THE FALLS, WHERE THE WORKS STOOD", Palette.font_ui_black, 16, Palette.ink(Palette.BRASS_DARK)))
	var hrow := HBoxContainer.new()
	var h := Palette.label("Where to dig", Palette.font_title_bold, 30, Palette.INK)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hrow.add_child(h)
	_clock_l = Palette.label("", Palette.font_hand, 22, Color("#6e3226"))
	_clock_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hrow.add_child(_clock_l)
	v.add_child(hrow)
	_river_l = Palette.label("", Palette.font_hand, 20, GREEN)
	_river_l.custom_minimum_size = Vector2(CARD.x, 0)
	_river_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_river_l)
	for pid in RB.PLOT_ORDER:
		var c := _card(str(pid))
		_cards[pid] = c
		v.add_child(c)
	_foot_l = RichTextLabel.new()
	_foot_l.bbcode_enabled = true
	_foot_l.fit_content = true
	_foot_l.scroll_active = false
	_foot_l.custom_minimum_size = Vector2(CARD.x, 0)
	_foot_l.add_theme_font_override("normal_font", Palette.font_hand)
	_foot_l.add_theme_font_size_override("normal_font_size", 19)
	_foot_l.add_theme_color_override("default_color", Color("#34527a"))
	_foot_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_foot_l)

## A stretch of bank: {title, chip, line, ok, mark (the story's)}.
func _card_info(pid: String) -> Dictionary:
	var pd: Dictionary = RB.PLOTS[pid]
	var why := RB.plot_reason(pid)
	var note := RB.plot_note(pid)
	var line := "%s. %s" % [RB.plot_state(pid), note if note != "" else str(pd.get("hint", pd.blurb))]
	if why != "":
		line = why
	return {"title": str(pd.name), "chip": "Dug today" if RB.dug_today(pid) else _rich_word(pid), "line": line, "ok": why == "", "mark": note != ""}

func _rich_word(pid: String) -> String:
	var r := RB.richness(pid)
	if r >= 0.8:
		return "Rich"
	if r >= 0.55:
		return "Fair"
	if r >= 0.35:
		return "Thin"
	return "Picked over"

func _card(pid: String) -> Control:
	var c := Control.new()
	c.custom_minimum_size = CARD
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	c.draw.connect(func():
		var inf := _card_info(pid)
		var ok := bool(inf.get("ok", false)) and not busy
		var r := Rect2(Vector2.ZERO, CARD)
		Palette.draw_round_rect(c, Rect2(r.position + Vector2(2, 4), r.size), 12, Color(Palette.INK, 0.18))
		Palette.draw_round_rect(c, r, 12, Palette.PAPER_LIGHT if ok else Palette.PAPER_DARK, Color(Palette.INK, 0.5), 2.0)
		c.draw_rect(Rect2(0, 8, 6, CARD.y - 16), Color("#5f7d55") if ok else Color("#5f7d55", 0.35))
		var ic := Vector2(40, CARD.y * 0.5)
		c.draw_circle(ic, 24, Color("#5f7d55") if ok else Color("#5f7d55", 0.4))
		_draw_plot_icon(c, pid, ic)
		if bool(inf.get("mark", false)):
			# the story's mark: a violet in the corner of the icon
			c.draw_circle(ic + Vector2(17, -17), 8, Color("#7a5a9a"))
			c.draw_circle(ic + Vector2(17, -17), 8, Palette.PAPER_LIGHT, false, 2.0)
		var x := 76.0
		c.draw_string(Palette.font_ui_black, Vector2(x, 30), str(inf.get("title", "")), HORIZONTAL_ALIGNMENT_LEFT, CARD.x - x - 130, 20, Palette.INK if ok else Palette.INK_SOFT)
		var chip := str(inf.get("chip", ""))
		var cw := Palette.font_ui_black.get_string_size(chip, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 24
		var cr := Rect2(Vector2(CARD.x - cw - 12, 12), Vector2(cw, 26))
		Palette.draw_round_rect(c, cr, 13, Color("#2f6f73") if ok else Color("#8a7d6c"))
		c.draw_string(Palette.font_ui_black, cr.position + Vector2(12, 19), chip, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.PAPER_LIGHT)
		var y := 56.0
		for ln in _wrap(str(inf.get("line", "")), CARD.x - x - 16, 19):
			c.draw_string(Palette.font_hand, Vector2(x, y), str(ln), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color("#34527a") if ok else Palette.INK_SOFT)
			y += 21.0)
	c.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			c.accept_event()
			if busy or VN.active:
				return
			var inf := _card_info(pid)
			if not bool(inf.get("ok", false)):
				PSfx.play("click", 0.7, -8.0)
				Toast.show_toast(str(inf.get("line", "")), "info", "info", 3.0)
				return
			PSfx.play("click")
			_begin(pid))
	return c

## Each stretch's little picture in its card's disc.
func _draw_plot_icon(c: CanvasItem, pid: String, p: Vector2) -> void:
	var pc := Palette.PAPER_LIGHT
	match pid:
		"tip":
			for k in 4:
				var o := p + Vector2(-12 + k * 7, 6 - (k % 2) * 6)
				c.draw_colored_polygon(PackedVector2Array([o, o + Vector2(8, -4), o + Vector2(10, 3), o + Vector2(2, 5)]), pc)
			c.draw_line(p + Vector2(-16, 12), p + Vector2(16, 12), pc, 2.0)
		"kiln":
			c.draw_rect(Rect2(p + Vector2(-12, -4), Vector2(24, 16)), pc, false, 2.5)
			c.draw_arc(p + Vector2(0, -4), 12, PI, TAU, 12, pc, 2.5)
			c.draw_rect(Rect2(p + Vector2(-4, -20), Vector2(8, 8)), pc)
		"steps":
			for k in 4:
				c.draw_line(p + Vector2(-14 + k * 7, -12 + k * 7), p + Vector2(14, -12 + k * 7), pc, 2.5)
		"race":
			for k in 3:
				var y := -8.0 + k * 8
				c.draw_polyline(PackedVector2Array([p + Vector2(-15, y), p + Vector2(-7, y - 4), p + Vector2(1, y), p + Vector2(9, y - 4), p + Vector2(15, y)]), pc, 2.5, true)

static func _wrap(t: String, w: float, fs: int, n := 2) -> Array:
	var out: Array = []
	var cur := ""
	for word in t.split(" "):
		var tryl := word if cur == "" else cur + " " + word
		if Palette.font_hand.get_string_size(tryl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w and cur != "":
			out.append(cur)
			cur = word
		else:
			cur = tryl
	if cur != "":
		out.append(cur)
	return out.slice(0, n)

static func _dur(m: int) -> String:
	if m < 60:
		return "%d min" % m
	if m % 60 == 0:
		return "%d h" % (m / 60)
	return "%d h %02d" % [m / 60, m % 60]

# ---------------------------------------------------------------------------------------- the sitting
func _build_dig() -> void:
	_dig = PaperPanel.new()
	_dig.look = "card"
	_dig.padding = 18
	_dig.anchor_left = 0.5
	_dig.anchor_right = 0.5
	_dig.offset_left = -410
	_dig.offset_right = 410
	_dig.offset_top = 96
	_dig.mouse_filter = Control.MOUSE_FILTER_STOP
	_dig.visible = false
	add_child(_dig)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_dig.add_child(v)
	var hrow := HBoxContainer.new()
	_dig_title = Palette.label("", Palette.font_title_bold, 28, Palette.INK)
	_dig_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hrow.add_child(_dig_title)
	_dig_clock = Palette.label("", Palette.font_hand, 22, Color("#6e3226"))
	_dig_clock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hrow.add_child(_dig_clock)
	v.add_child(hrow)
	_grid = Control.new()
	_grid.custom_minimum_size = Vector2(RB.COLS * SQ.x + (RB.COLS - 1) * GAP, RB.ROWS * SQ.y + (RB.ROWS - 1) * GAP)
	_grid.mouse_filter = Control.MOUSE_FILTER_STOP
	_grid.draw.connect(_draw_grid)
	_grid.gui_input.connect(_grid_input)
	v.add_child(_grid)
	_say_l = RichTextLabel.new()
	_say_l.bbcode_enabled = true
	_say_l.fit_content = true
	_say_l.scroll_active = false
	_say_l.custom_minimum_size = Vector2(_grid.custom_minimum_size.x, 52)
	_say_l.add_theme_font_override("normal_font", Palette.font_hand)
	_say_l.add_theme_font_size_override("normal_font_size", 21)
	_say_l.add_theme_color_override("default_color", Color("#34527a"))
	_say_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_say_l)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	for t in ["trowel", "brush", "probe"]:
		var b := BrassButton.make("", "paper", TOOL_W, 68)
		b.font_size = 18
		b.pressed.connect(func():
			if busy or VN.active:
				return
			tool = t
			PSfx.play("click")
			_refresh())
		_tools[t] = b
		row.add_child(b)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sp)
	_out_btn = BrassButton.make("Climb out", "wood", 196, 68)
	_out_btn.pressed.connect(func():
		if busy or VN.active:
			return
		_climb_out())
	row.add_child(_out_btn)
	_tally_l = Palette.label("", Palette.font_hand, 19, GREEN)
	v.add_child(_tally_l)

func _sq_rect(i: int) -> Rect2:
	var cx := i % RB.COLS
	var cy := i / RB.COLS
	return Rect2(Vector2(cx * (SQ.x + GAP), cy * (SQ.y + GAP)), SQ)

func _draw_grid() -> void:
	var s := RB.sitting()
	if s.is_empty():
		return
	var c := _grid
	var ink := Palette.INK
	var win := RB.cg_stage() == 3 and str(s.plot) == "steps"
	# under the third window: a pale gold wash over its columns once Vivian's said so (drawn first, under the squares)
	if win:
		var a := _sq_rect(RB.WINDOW_COLS[0])
		var b := _sq_rect(RB.WINDOW_COLS[-1] + (RB.ROWS - 1) * RB.COLS)
		Palette.draw_round_rect(c, Rect2(a.position - Vector2(4, 4), b.end - a.position + Vector2(8, 8)), 12, Color("#f3d79a", 0.75), Color("#b08a3a"), 2.0)
	for i in (s.grid as Array).size():
		var g: Dictionary = s.grid[i]
		var r := _sq_rect(i)
		var dug := bool(g.dug)
		Palette.draw_round_rect(c, Rect2(r.position + Vector2(2, 3), r.size), 10, Color(0, 0, 0, 0.18))
		if not dug:
			Palette.draw_round_rect(c, r, 10, Color("#b3a68c"), Color(ink, 0.45), 2)
			# silt ripples
			for k in 3:
				var y := r.position.y + 26 + k * 26
				c.draw_polyline(PackedVector2Array([Vector2(r.position.x + 12, y), Vector2(r.position.x + 40, y - 4), Vector2(r.position.x + 70, y + 2), Vector2(r.end.x - 12, y - 2)]), Color("#8e8166"), 2.0, true)
			var ctr := r.get_center()
			match str(g.sign):
				"glint":
					c.draw_circle(ctr, 10, Color("#9bbf9a"))
					for a2 in 4:
						var d := Vector2.RIGHT.rotated(a2 * PI * 0.5 + PI * 0.25)
						c.draw_line(ctr + d * 12, ctr + d * 24, Color("#fffbe8"), 3.0, true)
					c.draw_circle(ctr + Vector2(-3, -3), 3, Color("#fffbe8"))
				"dark":
					c.draw_colored_polygon(PackedVector2Array([ctr + Vector2(-22, -6), ctr + Vector2(-6, -16), ctr + Vector2(16, -10), ctr + Vector2(22, 6), ctr + Vector2(4, 14), ctr + Vector2(-16, 10)]), Color("#6b4a2e", 0.75))
			# r2: the probe's answer, a tag along the square's foot
			var pr := str(g.get("probe", ""))
			if pr != "":
				_probe_tag(r, pr)
		else:
			Palette.draw_round_rect(c, r, 10, Color("#5c4f3c"), Color(ink, 0.45), 2)
			var ctr2 := r.get_center() + Vector2(0, -10)
			var lab := ""
			match str(g.c):
				"silt":
					lab = "silt"
				"shard":
					for k in 3:
						var o := ctr2 + Vector2(-16 + k * 12, (k % 2) * 6 - 4)
						c.draw_colored_polygon(PackedVector2Array([o, o + Vector2(12, -5), o + Vector2(14, 4), o + Vector2(3, 7)]), [Color("#efe6cf"), Color("#9bbf9a"), Color("#b07a4a")][k])
					lab = "shards"
				"piece":
					var tex: Texture2D = ItemDB.thumb(str(g.id), 128)
					if tex:
						c.draw_texture_rect(tex, Rect2(ctr2 - Vector2(32, 30), Vector2(64, 64)), false)
					lab = str(ItemDB.get_def(str(g.id)).get("name", "a find")).trim_prefix("Pottery Works ").trim_prefix("Larkspur ")
				"urn":
					var tex2: Texture2D = ItemDB.thumb("works_urn", 128)
					if tex2:
						c.draw_texture_rect(tex2, Rect2(ctr2 - Vector2(32, 30), Vector2(64, 64)), false)
					lab = "the urn"
				"frag":
					var o2 := ctr2 + Vector2(-20, -8)
					c.draw_colored_polygon(PackedVector2Array([o2, o2 + Vector2(40, -6), o2 + Vector2(44, 16), o2 + Vector2(6, 22)]), Color("#efe6cf"))
					c.draw_polyline(PackedVector2Array([o2, o2 + Vector2(40, -6), o2 + Vector2(44, 16), o2 + Vector2(6, 22), o2]), ink, 1.5, true)
					for k in 3:
						c.draw_circle(o2 + Vector2(16 + k * 6, 8 + (k % 2) * 4), 3.5, Color("#7a5a9a"))
					c.draw_line(o2 + Vector2(2, 2), o2 + Vector2(40, -4), Color("#c9a24a"), 2.0)
					lab = "Agnes's charger"
			if bool(g.get("chip", false)):
				lab += ", chipped"
			var fs := 16
			while fs > 13 and Palette.font_hand.get_string_size(lab, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > SQ.x - 10:
				fs -= 1
			var ls := _wrap(lab, SQ.x - 10, fs)
			var ly := r.end.y - 10 - (ls.size() - 1) * (fs + 1)
			for ln in ls:
				c.draw_string(Palette.font_hand, Vector2(r.position.x + 4, ly), str(ln), HORIZONTAL_ALIGNMENT_CENTER, SQ.x - 8, fs, Color("#f4ead7"))
				ly += fs + 1
	# r2: the scatter in a dug square's walls: an amber chevron on each side with a whole find next door (bright
	# while that square's undug)
	for i in (s.grid as Array).size():
		if not bool(s.grid[i].dug):
			continue
		for j in RB.hints(i):
			_chevron(i, int(j), not bool(s.grid[j].dug))
	if win:
		# the window's label across the top of its columns
		var a3 := _sq_rect(RB.WINDOW_COLS[0])
		var b3 := _sq_rect(RB.WINDOW_COLS[-1])
		var tr := Rect2(Vector2(a3.position.x + 10, a3.position.y - 2), Vector2(b3.end.x - a3.position.x - 20, 24))
		Palette.draw_round_rect(c, tr, 10, Color("#6b4a6e"))
		c.draw_string(Palette.font_ui_black, tr.position + Vector2(0, 17), "UNDER THE THIRD WINDOW", HORIZONTAL_ALIGNMENT_CENTER, tr.size.x, ScreenFit.text_size(Palette.font_ui_black, "UNDER THE THIRD WINDOW", tr.size.x - 8, 16), Palette.PAPER_LIGHT)
	# r2: the creeping water on a rising day: up the bottom row, then over it
	var cr := RB.creep()
	if cr > 0.0:
		var top := _sq_rect((RB.ROWS - 1) * RB.COLS)
		var h := (top.size.y + 6.0) * cr
		var y0 := top.end.y + 3.0 - h
		var w := float(RB.COLS) * (SQ.x + GAP) - GAP
		c.draw_rect(Rect2(Vector2(-4, y0), Vector2(w + 8, h + 2)), Color("#4f7f93", 0.42 + 0.3 * cr))
		var pts := PackedVector2Array()
		for k in 25:
			var x := -4.0 + (w + 8.0) * float(k) / 24.0
			pts.append(Vector2(x, y0 + sin(float(k) * 1.3 + float(GameState.minute) * 0.2) * 3.0))
		c.draw_polyline(pts, Color("#dceef2"), 2.5, true)
		if cr >= 1.0:
			c.draw_string(Palette.font_ui_black, Vector2(0, top.get_center().y + 6), "THE RIVER'S OVER THIS ROW", HORIZONTAL_ALIGNMENT_CENTER, w, 16, Palette.PAPER_LIGHT)

## A probe's answer on an undug square: a small tag along its foot (solid / gritty / soft), with its mark.
func _probe_tag(r: Rect2, pr: String) -> void:
	var c := _grid
	var col := Color("#2f6f73") if pr == "solid" else (Color("#8a6a3a") if pr == "gritty" else Color("#7d7566"))
	var tr := Rect2(Vector2(r.position.x + 8, r.end.y - 30), Vector2(r.size.x - 16, 24))
	Palette.draw_round_rect(c, tr, 10, col)
	var word: String = {"solid": "solid", "gritty": "gritty", "soft": "soft"}.get(pr, pr)
	c.draw_string(Palette.font_ui_black, tr.position + Vector2(0, 17), word.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, tr.size.x, ScreenFit.text_size(Palette.font_ui_black, word.to_upper(), tr.size.x, 16), Palette.PAPER_LIGHT)
	# the rod's mark: a little steel pin in the silt above the tag
	var p := Vector2(r.position.x + r.size.x - 18, r.position.y + 14)
	c.draw_line(p, p + Vector2(0, 22), Color("#5d6b6d"), 3.0)
	c.draw_circle(p, 4, Color("#c9a24a"))

## The chevron on square i's side towards neighbour j.
func _chevron(i: int, j: int, bright: bool) -> void:
	var a := _sq_rect(i).get_center()
	var b := _sq_rect(j).get_center()
	var d := (b - a).normalized()
	var half := (SQ.x * 0.5 if absf(d.x) > 0.5 else SQ.y * 0.5) + GAP * 0.5
	# (straddling the gap, its tip just into the neighbour: clear of the dug square's label)
	var tip := a + d * (half + 9.0)
	var n := Vector2(-d.y, d.x)
	var col := Color("#f0b13a") if bright else Color("#f0b13a", 0.35)
	var pts := PackedVector2Array([tip - d * 14 + n * 11, tip, tip - d * 14 - n * 11])
	_grid.draw_polyline(pts, Color(0, 0, 0, 0.35), 7.0, true)
	_grid.draw_polyline(pts, col, 4.5, true)

func _grid_input(e: InputEvent) -> void:
	if not (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT):
		return
	_grid.accept_event()
	if busy or VN.active:
		return
	for i in RB.COLS * RB.ROWS:
		if _sq_rect(i).has_point(e.position):
			_dig_at(i)
			return

func _dig_at(i: int) -> void:
	var why := RB.dig_reason(i, tool)
	if why != "":
		PSfx.play("click", 0.7, -8.0)
		_last = why
		_refresh()
		return
	busy = true
	PSfx.play("click")
	if tool == "probe":
		# r2: the probe: a few minutes, no digging; its answer's marked on the square
		var pr := RB.probe(i)
		if bool(pr.get("water", false)):
			_last = str(pr.why)
			_refresh()
			await _say([str(pr.why)])
			busy = false
			_climb_out()
			return
		_last = _probe_line(str(pr.get("probe", "")))
		busy = false
		_refresh()
		await _light_check()
		return
	var before := RB.cg_stage()
	var out := RB.dig(i, tool)
	if bool(out.get("water", false)):
		_last = str(out.why)
		_refresh()
		await _say([str(out.why)])
		busy = false
		_climb_out()
		return
	_last = _dig_line(out)
	_refresh()
	match str(out.get("c", "")):
		"urn":
			await _play("urn")
		"frag":
			var st := RB.cg_stage()
			if before == 0 and st == 1:
				await _play("shard")
			elif before == 3 and st == 4:
				await _play("pieces")
	busy = false
	_refresh()
	await _light_check()

func _probe_line(pr: String) -> String:
	var left := RB.PROBES - int(RB.sitting().get("probes", 0))
	var more := " %d %s left this sitting." % [left, "probe" if left == 1 else "probes"] if left > 0 else " That's your probes for this sitting."
	match pr:
		"solid":
			return "The rod stops on [b]something solid[/b]. A whole piece, or a stone.%s" % more
		"gritty":
			return "The rod grates: [b]gritty[/b], shards most likely.%s" % more
	return "The rod slides in: [b]soft[/b], silt all the way.%s" % more

## r2: what the scatter in a dug square's walls says (the chevrons, in words).
func _hint_line(out: Dictionary) -> String:
	var hs: Array = out.get("hints", [])
	if hs.is_empty() or str(out.get("c", "")) in ["urn", "frag"]:
		return ""
	var s := RB.sitting()
	var dirs: Array = []
	var i := int(out.get("i", -1))
	for j in hs:
		if i < 0 or bool(s.grid[j].dug):
			continue
		var d := int(j) - i
		dirs.append("left" if d == -1 else ("right" if d == 1 else ("up the bank" if d < 0 else "down the bank")))
	if dirs.is_empty():
		return ""
	return " The scatter in its walls points %s: something whole that way." % " and ".join(dirs)

func _dig_line(out: Dictionary) -> String:
	var line := _dig_line0(out)
	return line + _hint_line(out)

func _dig_line0(out: Dictionary) -> String:
	var chip := bool(out.get("chip", false))
	match str(out.get("c", "")):
		"silt":
			return "Silt, and a worm with somewhere to be." if tool == "trowel" else "Silt, brushed back with care. Nothing under it."
		"shard":
			return "%s for the tray (%d of %d toward the next)." % ["A shard" if int(out.shards) == 1 else "Two shards", int(RB.data().shards), RB.SHARDS_PER_TRAY]
		"piece":
			var inst: Dictionary = out.inst
			var nm := str(ItemDB.get_def(str(inst.get("id", ""))).get("name", "a piece"))
			var deep := " Deep down, where the silt kept it well." if bool(out.get("deep", false)) else ""
			return "[b]%s[/b], whole under the mud%s.%s It's in your stock." % [nm, ": the trowel caught it, a fresh chip" if chip else "", deep]
		"urn":
			return "[b]Something big[/b], green-glazed, in pieces%s." % (" (the trowel caught an edge)" if chip else "")
		"frag":
			var n := (RB.cg().frags as Array).size()
			if RB.cg_stage() <= 1:
				return "[b]A painted rim shard[/b]: violets in threes%s." % (" (chipped)" if chip else "")
			return "[b]A piece of Agnes's charger[/b]: %d of %d%s." % [n, RB.FRAGS, ", a fresh chip on its edge" if chip else ""]
	return ""

## r2: every square still to dig is under the creeping water.
func _only_under() -> bool:
	var s := RB.sitting()
	if s.is_empty():
		return false
	for i in (s.grid as Array).size():
		if not bool(s.grid[i].dug) and not RB.row_under(i):
			return false
	return true

func _nothing_left() -> bool:
	var s := RB.sitting()
	if s.is_empty():
		return true
	for g in s.grid:
		if not bool(g.dug):
			return false
	return true

## The light's going (or the water's due before a trowel's worth): out you climb.
func _light_check() -> void:
	var s := RB.sitting()
	if s.is_empty():
		return
	if _nothing_left():
		await _say(["You've turned over every square of it. The river can have the rest."])
		_climb_out()
		return
	if _only_under():
		await _say(["The river's over the bottom row, and you've done the rest. Up the steps."])
		_climb_out()
		return
	if RB.water_up():
		await _say(["The river's talking louder, and the bottom step's gone under. Time to be up the steps."])
		_climb_out()
	elif GameState.minute + RB.TROWEL_MIN > RB.LIGHT_END:
		await _say(["The light's going."])
		_climb_out()

func _begin(pid: String) -> void:
	tool = "trowel"
	var resumed := not RB.sitting().is_empty() and str(RB.sitting().plot) == pid
	RB.sit_begin(pid)
	_last = "Tap a square to dig. A glint's usually something. A dug square's walls point at whole finds next door." if not resumed else "Back where you left off: the squares you dug are as you left them."
	_panel.visible = false
	_dig.visible = true
	_refresh()

func _climb_out() -> void:
	var t := RB.sit_end()
	_dig.visible = false
	_panel.visible = true
	if not t.is_empty():
		var bits: Array = []
		var n := (t.got as Array).size()
		if n > 0:
			bits.append("%d %s" % [n, "find" if n == 1 else "finds"])
		if int(t.shards) > 0:
			bits.append("%d %s" % [int(t.shards), "shard" if int(t.shards) == 1 else "shards"])
		_last = ("Out of %s: %s." % [str(RB.PLOTS[str(t.plot)].short).to_lower(), ", ".join(bits)]) if not bits.is_empty() else ("Out of %s with muddy knees and nothing else." % str(RB.PLOTS[str(t.plot)].short).to_lower())
	_refresh()

# ---------------------------------------------------------------------------------------- refresh
func _refresh() -> void:
	var left := RB.left_today()
	var ends := "the light goes at 6" if RB.river() != "rising" else "the water comes some time after noon"
	_clock_l.text = (RB.rise_word() if RB.river() == "rising" and not RB.water_up() else "%s of light" % _dur(left)) if left > 0 and not RB.water_up() else "Done for today"
	_river_l.text = RB.river_line()
	for k in _cards:
		(_cards[k] as Control).queue_redraw()
	var bits: Array = []
	if _last != "" and not _dig.visible:
		bits.append(_last)
	var tl := RB.trail_line()
	if tl != "" and RB.cg_stage() < 6:
		bits.append("[color=#6b4a6e]%s[/color]" % tl)
	var rl := RB.record_line()
	if rl != "":
		bits.append(rl.substr(0, 1).to_upper() + rl.substr(1) + ".")
	if bits.is_empty():
		bits.append("Pick a stretch of bank. Every square takes minutes: %s." % ends)
	_foot_l.text = "\n".join(bits)
	var s := RB.sitting()
	if _dig.visible and not s.is_empty():
		_dig_title.text = str(RB.PLOTS[str(s.plot)].name)
		_dig_clock.text = ((("Water's creeping up" if RB.creep() > 0.0 else RB.rise_word()) if RB.river() == "rising" else "%s of light" % _dur(left))) if left > 0 else "Time to go"
		_say_l.text = _last
		for t in _tools:
			var b: BrassButton = _tools[t]
			var on: bool = str(t) == tool
			b.variant = "teal" if on else "paper"
			b.text = "%s · %d min" % [str(t).capitalize(), RB.tool_min(str(t))]
		var dugn := 0
		for g in s.grid:
			if bool(g.dug):
				dugn += 1
		var pl := RB.PROBES - int(s.get("probes", 0))
		_tally_l.text = "Trowel quick, may chip.  Brush slow, safe.  Probe: %d left.  %d of %d dug." % [pl, dugn, RB.COLS * RB.ROWS]
		_grid.queue_redraw()
	if _top:
		_top.refresh()

# ---------------------------------------------------------------------------------------- talk
func _say(lines: Array) -> void:
	VN.begin()
	for l in lines:
		await VN.say("", str(l))
	await VN.finish()

func _play(label: String) -> void:
	await VN.play(RB.SCRIPT, label)

func _arrive() -> void:
	busy = true
	_refresh()
	await get_tree().create_timer(0.35).timeout
	var d := RB.data()
	if not bool(d.get("toured", false)):
		var held := GameState.begin_scene()
		d["toured"] = true
		GameState.flags["rb_plaque"] = 1 if HS.sponsored("plaque") else 0
		await _play("first")
		GameState.end_scene(held)
	busy = false
	_refresh()

func _closed(why: String) -> void:
	busy = true
	_panel.visible = false
	await get_tree().create_timer(0.4).timeout
	var t := ""
	match why:
		"high":
			t = "From the bridge the bank's gone: brown water right up to the works' wall. Not today. %s, maybe." % Palette.weekday(RB.next_low(GameState.day + 1))
		"finale":
			t = "Not this weekend. The whole town's somewhere else."
		"late":
			t = "By the time you got down the steps there'd be no light left to dig by."
		"water":
			t = "The water's already over the bottom step, and climbing. You watch it from the wall for a while. Another day."
		"night":
			t = "It's dark, and the bank's no place to be in the dark."
		_:
			t = "A chain across the steps, and a county sign: no digging without the Historical Society's say-so."
	await _say([t])
	busy = false
	_leave()

func _on_back() -> void:
	if busy or VN.active:
		return
	if not RB.sitting().is_empty():
		RB.sit_end()
	_leave()

func _leave() -> void:
	left = true
	if not bool(opts.get("stay", false)):
		Router.goto("hub")
