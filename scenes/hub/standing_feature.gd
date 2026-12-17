extends PModal
## Rework step 10: the Gazette's feature on The Magpie's Nest, when the mall's standing reaches
## Destination (standing_scenes.gd, after the tier's scene). Reuses the Monday market column's look
## (trend_card.gd: newsprint, the masthead and its falls flourish), with the mall floor as a printed
## engraving (mall_view.gd, printed) and a short article: the Larkspur set coming home, the new dealers,
## Dot's quote.
##   await StandingFeature.present()

const MS := preload("res://autoload/mall_standing.gd")
const TrendCard := preload("res://scenes/hub/trend_card.gd")
const MallView := preload("res://scenes/hub/mall_view.gd")

static func present() -> void:
	var m = load("res://scenes/hub/standing_feature.gd").new()
	PModal.root_add(m)
	await m.closed

func _init() -> void:
	super()
	panel_size = Vector2(1000, 0)
	dismissable = true
	dismiss_result = "ok"

func _build() -> void:
	panel.padding = 24
	panel.paper_color = TrendCard.NEWSPRINT
	panel.deckle = 7.0
	panel.look = "plain"
	body.add_theme_constant_override("separation", 8)
	body.add_child(_masthead())
	var hl := Palette.label("The comeback by the river", Palette.font_title_black, 36, Palette.INK)
	hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(hl)
	var sub := Palette.label("How a sleepy antique mall became the county's favourite Saturday drive", Palette.font_title_italic, 21, Palette.INK_SOFT)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(sub)
	var mv = MallView.new()
	mv.tier = MS.tier()
	mv.printed = true
	mv.custom_minimum_size = Vector2(948, 170)
	body.add_child(mv)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 0)
	body.add_child(cols)
	var held := MS.pieces_held()
	var nd: Array = MS.dealers()
	var names: Array = []
	for d in nd:
		names.append(str(d.name))
	var who := GameState.player_name
	var a := "At the start of the season most of the river-side aisle at the Magpie's Nest stood empty. These days there's a queue at the door on a Saturday morning. Much of the credit goes to %s, who inherited Rosalind Hale's stall-and-a-half this season and set about bringing her Larkspur set home: %s back in Larkspur Falls hands." % [who, _pieces_phrase(held)]
	var b := "New dealers have followed the crowds: %s. Manager Dorothea Kessler has taken on help at the till. \"We've had people in from three counties this month,\" she told the Gazette. \"I've had to buy a second coffee pot.\"" % _join(names)
	cols.add_child(_col_text(a))
	cols.add_child(_vrule())
	cols.add_child(_col_text(b))
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 16)
	body.add_child(foot)
	var info := Palette.label("Dot pinned the clipping up by the till. More browsers come through the Nest, for everyone.", Palette.font_ui_semibold, 16, Palette.INK_SOFT)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.custom_minimum_size.x = 660
	info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	foot.add_child(info)
	var ok := BrassButton.make("Got it", "wood", 220, 66)
	ok.icon_name = "check"
	ok.pressed.connect(func(): close("ok"))
	foot.add_child(ok)

static func _pieces_phrase(n: int) -> String:
	if n >= 5:
		return "all five of the pottery's painted pieces are"
	if n == 1:
		return "one of the pottery's five painted pieces is"
	return "%s of the pottery's five painted pieces are" % ["none", "one", "two", "three", "four"][clampi(n, 0, 4)]

static func _join(a: Array) -> String:
	if a.is_empty():
		return "a few new faces"
	if a.size() == 1:
		return str(a[0])
	return ", ".join(a.slice(0, a.size() - 1)) + " and " + str(a[-1])

func _col_text(t: String) -> Control:
	var l := Palette.label(t, Palette.font_body, 18, Color("#3f3328"))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	l.custom_minimum_size.x = 460
	return l

func _vrule() -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(28, 0)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		c.draw_line(Vector2(14, 6), Vector2(14, c.size.y - 6), Color(Palette.INK, 0.6), 1.5))
	return c

## THE LARKSPUR FALLS GAZETTE, as on Monday's market column, with the feature's kicker.
func _masthead() -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(948, 96)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var W := c.size.x
		var ink := Palette.INK
		c.draw_line(Vector2(0, 2), Vector2(W, 2), ink, 2.5)
		c.draw_line(Vector2(0, 7), Vector2(W, 7), ink, 1.0)
		var title := "The Larkspur Falls Gazette"
		var tw := Palette.font_title_black.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
		c.draw_string(Palette.font_title_black, Vector2((W - tw) * 0.5, 50), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, ink)
		for sx in [-1.0, 1.0]:
			TrendCard._flourish(c, Vector2(W * 0.5 + sx * (tw * 0.5 + 34.0), 36), sx)
		c.draw_line(Vector2(0, 62), Vector2(W, 62), ink, 1.0)
		var f: Font = Palette.font_ui_black
		c.draw_string(f, Vector2(4, 80), "%s, %s" % [Palette.weekday(GameState.day).to_upper(), str(load("res://scenes/hub/season_end.gd").week_name()).to_upper()], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Palette.INK_SOFT)
		var mid := "WEEKEND FEATURE"
		var mw := f.get_string_size(mid, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		c.draw_string(f, Vector2((W - mw) * 0.5, 80), mid, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Palette.INK_SOFT)
		var rt := "FIVE CENTS"
		var rw := f.get_string_size(rt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		c.draw_string(f, Vector2(W - rw - 4, 80), rt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Palette.INK_SOFT)
		c.draw_line(Vector2(0, 88), Vector2(W, 88), ink, 1.0)
		c.draw_line(Vector2(0, 92), Vector2(W, 92), ink, 2.5))
	return c
