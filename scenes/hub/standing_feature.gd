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
	await PModal.result_of(m)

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
	body.add_child(TrendCard.masthead(96, "%s, %s" % [Palette.weekday(GameState.day).to_upper(), str(load("res://scenes/hub/season_end.gd").week_name()).to_upper()], "WEEKEND FEATURE"))
	Make.centred("The comeback by the river", Palette.font_title_black, 36, Palette.INK, body)
	Make.centred("How a sleepy antique mall became the county's favourite Saturday drive", Palette.font_title_italic, 21, Palette.INK_SOFT, body)
	var mv = MallView.new()
	mv.tier = MS.tier()
	mv.printed = true
	mv.custom_minimum_size = Vector2(948, 170)
	body.add_child(mv)
	var cols := Make.row(0, body)
	var held := MS.pieces_held()
	var nd: Array = MS.dealers()
	var names: Array = []
	for d in nd:
		names.append(str(d.name))
	var who := GameState.player_name
	var a := "At the start of the season most of the river-side aisle at the Magpie's Nest stood empty. These days there's a queue at the door on a Saturday morning. Much of the credit goes to %s, who inherited Rosalind Hale's stall-and-a-half this season and set about bringing her Larkspur set home: %s back in Larkspur Falls hands." % [who, _pieces_phrase(held)]
	var b := "New dealers have followed the crowds: %s. Manager Dorothea Kessler has taken on help at the till. \"We've had people in from three counties this month,\" she told the Gazette. \"I've had to buy a second coffee pot.\"" % _join(names)
	cols.add_child(_col_text(a))
	cols.add_child(TrendCard.vrule())
	cols.add_child(_col_text(b))
	var foot := Make.row(16, body)
	var info := Make.wrapped("Dot pinned the clipping up by the till. More browsers come through the Nest, for everyone.", Palette.font_ui_semibold, 16, Palette.INK_SOFT, 660)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	foot.add_child(info)
	var ok := BrassButton.make("Got it", "wood", 220, 66, "check")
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
	var l := Make.wrapped(t, Palette.font_body, 18, Color("#3f3328"), 460)
	l.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	return l
