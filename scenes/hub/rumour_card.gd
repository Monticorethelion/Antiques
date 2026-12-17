extends PModal
## Rework step 4, round 2: Thursday's rumour. From Thursday, word gets round about NEXT week's hot
## category (market_trends.gd rumour(): Gus at the sale barn on odd weeks, Benny's Swapline watchlists
## on even ones). A note card with their portrait, what they said, and what it means: dealers' tags
## only follow the paper on Monday, so there's time to source the coming category at the old prices.
##   await RumourCard.present_if_due()   # the hub's morning flow: once a week, from Thursday
##   await RumourCard.present()          # any time (the hub chip)

const MT := preload("res://scenes/hub/market_trends.gd")
const TrendCard := preload("res://scenes/hub/trend_card.gd")
const WS := preload("res://scenes/workshop/ws_common.gd")

const NAMES := {"gus": "Gus Pellerin", "benny": "Benny Okafor"}

var r: Dictionary = {}

static func present_if_due() -> void:
	if not MT.rumour_due():
		return
	MT.mark_rumour_seen()
	await present()
	if GameState.autosave_enabled:
		GameState.autosave("rumour_card")

static func present() -> void:
	var rr := MT.rumour()
	if rr.is_empty():
		return
	var m = load("res://scenes/hub/rumour_card.gd").new()
	m.r = rr
	PModal.root_add(m)
	await m.closed

func _init() -> void:
	super()
	panel_size = Vector2(860, 0)
	dismissable = true
	dismiss_result = "ok"

func _build() -> void:
	panel.padding = 28
	body.add_theme_constant_override("separation", 12)
	var who := str(r.who)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 22)
	body.add_child(top)
	top.add_child(WS.portrait_bust(who, "thinking" if who == "gus" else "smile", 150))
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 6)
	top.add_child(v)
	var kick := Palette.label("WORD FOR NEXT WEEK", Palette.font_ui_black, 16, Palette.INK_SOFT)
	v.add_child(kick)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	v.add_child(head)
	var ar := Control.new()
	ar.custom_minimum_size = Vector2(34, 44)
	ar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ar.draw.connect(func(): TrendCard.draw_arrow(ar, Vector2(16, 24), 14.0, true, TrendCard.UP_COL))
	head.add_child(ar)
	var nm := Palette.label(MT.cat_name(str(r.up)) + "?", Palette.font_title_bold, 34, Palette.INK)
	head.add_child(nm)
	var said := Palette.label("“%s”" % str(r.line), Palette.font_hand, 25, Color("#2b4a7a"))
	said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	said.custom_minimum_size.x = 600
	v.add_child(said)
	v.add_child(Palette.label("— %s" % str(NAMES.get(who, who.capitalize())), Palette.font_ui_bold, 17, Palette.INK_SOFT))
	var tip := Palette.label(str(r.tip) + " Monday's paper will say for sure.", Palette.font_ui_semibold, 18, Palette.INK)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.custom_minimum_size.x = 800
	body.add_child(tip)
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_END
	body.add_child(foot)
	var where := Palette.label("Noted in your notebook under Market.", Palette.font_ui_semibold, 16, Palette.INK_SOFT)
	where.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	where.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	foot.add_child(where)
	var ok := BrassButton.make("Good to know", "wood", 240, 66)
	ok.icon_name = "check"
	ok.pressed.connect(func(): close("ok"))
	foot.add_child(ok)
