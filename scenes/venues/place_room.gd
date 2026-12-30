extends Control
## What the late-game places (the Historical Society, Hartwell's, the riverbank) have in common: a painted room,
## the host standing on the left (while nobody's talking), and on the right the room's card: a clock, a list of
## things to do and a line at the foot. Each thing to do is a 64 px+ card with what it costs, greyed when it can't
## be done now; a tap on a greyed card says why. Also the way in: the drive, waiting for the doors, the greeting.
## A place sets `rules` (its autoload/*.gd) and `accent`, and fills in the functions at the end.

## The place's own rules: TRAVEL, SCRIPT, enter_reason(), data().
var rules
## The colour of its cards, and the size of one.
var accent := Palette.TEAL
var card := Vector2(560, 92)
## On a card: the width kept clear beside the title, where the line under it starts, a clock on the price or not.
var title_gap := 110.0
var line_y := 56.0
var chip_clock := true

var busy := false
## The drive here took time (it wasn't opened with no_travel).
var travelled := false
## shots / tests: {"skip_arrival": true, "no_travel": true}
var opts: Dictionary = {}
var _top: TopBar
var _bg: TextureRect
var _host: TextureRect
var _host_name := ""
var _panel: PaperPanel
var _clock_l: Label
var _foot_l: RichTextLabel
var _cards: Dictionary = {}
## what just happened, in a line at the card's foot
var _last := ""

# ---------------------------------------------------------------------------------------- building it
func _build_room(background: String, host := "") -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg = Make.backdrop(load("res://art/backgrounds/%s.svg" % background), self)
	_host_name = host
	if host == "":
		return
	_host = Make.picture(load("res://art/characters/%s/smile.svg" % host), null, TextureRect.STRETCH_KEEP_ASPECT)
	_host.anchor_top = 1.0
	_host.anchor_bottom = 1.0
	var fr := PersonArt.figure_rect(Vector2(24, -630), 0.7)
	_host.offset_left = fr.position.x
	_host.offset_right = fr.end.x
	_host.offset_top = fr.position.y
	_host.offset_bottom = fr.end.y
	add_child(_host)

## The card on the right, with its heading and clock. Returns the column to add the rest to.
func _build_panel(kicker: String, heading: String, clock_col: Color, top := 92.0) -> VBoxContainer:
	_panel = Make.paper("card", 20)
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.offset_left = -24 - 604
	_panel.offset_right = -24
	_panel.offset_top = top
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel)
	var v := Make.col(8, _panel)
	v.add_child(Palette.label(kicker, Palette.font_ui_black, 16, Palette.ink(Palette.BRASS_DARK)))
	var hrow := HBoxContainer.new()
	var h := Palette.label(heading, Palette.font_title_bold, 30, Palette.INK)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hrow.add_child(h)
	_clock_l = Palette.label("", Palette.font_hand, 22, clock_col)
	_clock_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hrow.add_child(_clock_l)
	v.add_child(hrow)
	return v

func _add_cards(v: VBoxContainer, keys: Array, foot_size := 20) -> void:
	for k in keys:
		_cards[k] = _card(k)
		v.add_child(_cards[k])
	_foot_l = Make.rich(Palette.font_hand, foot_size, Color("#34527a"), card.x)
	v.add_child(_foot_l)

func _card(k: String) -> Control:
	var c := Make.block(card)
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	c.draw.connect(_draw_card.bind(c, k))
	c.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			c.accept_event()
			if busy or VN.active:
				return
			if not bool(_card_info(k).get("ok", false)):
				PSfx.play("click", 0.7, -8.0)
				_refuse(k)
				return
			PSfx.play("click")
			_do(k))
	return c

func _draw_card(c: Control, k: String) -> void:
	var inf := _card_info(k)
	var ok := bool(inf.get("ok", false)) and not busy
	var r := Rect2(Vector2.ZERO, card)
	Palette.draw_round_rect(c, Rect2(r.position + Vector2(2, 4), r.size), 12, Color(Palette.INK, 0.18))
	Palette.draw_round_rect(c, r, 12, Palette.PAPER_LIGHT if ok else Palette.PAPER_DARK, Color(Palette.INK, 0.5), 2.0)
	c.draw_rect(Rect2(0, 8, 6, card.y - 16), accent if ok else Color(accent, 0.35))
	var ic := Vector2(40, card.y * 0.5)
	c.draw_circle(ic, 24, accent if ok else Color(accent, 0.4))
	_draw_card_icon(c, k, inf, ic)
	var x := 76.0
	c.draw_string(Palette.font_ui_black, Vector2(x, 30), str(inf.get("title", "")), HORIZONTAL_ALIGNMENT_LEFT, card.x - x - title_gap, 20, Palette.INK if ok else Palette.INK_SOFT)
	# the cost, as a chip on the right
	var cost := str(inf.get("cost", ""))
	var pad := 28.0 if chip_clock else 12.0
	var cw := Palette.font_ui_black.get_string_size(cost, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + pad + 12
	var cr := Rect2(Vector2(card.x - cw - 12, 12), Vector2(cw, 26))
	Palette.draw_round_rect(c, cr, 13, Color("#2f6f73") if ok else Color("#8a7d6c"))
	if chip_clock:
		PIcons.draw(c, "clock", cr.position + Vector2(15, 13), 16, Palette.PAPER_LIGHT)
	c.draw_string(Palette.font_ui_black, cr.position + Vector2(pad, 19), cost, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.PAPER_LIGHT)
	var y := line_y
	for ln in ScreenFit.wrap(Palette.font_hand, str(inf.get("line", "")), 19, card.x - x - 16).slice(0, 2):
		c.draw_string(Palette.font_hand, Vector2(x, y), str(ln), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color("#34527a") if ok else Palette.INK_SOFT)
		y += 21.0

# ---------------------------------------------------------------------------------------- the way in
## The drive and the wait for the doors. False (and the closed scene) when there's no going in.
func _drive_in(venue: String, opens: int) -> bool:
	opts = Router.params if Router.current_key == venue else {}
	var driving := not bool(opts.get("no_travel", false))
	var why: String = rules.enter_reason(GameState.minute + (int(rules.TRAVEL) if driving else 0))
	if why != "":
		_refresh()
		_closed(why)
		return false
	if driving:
		GameState.advance_time(rules.TRAVEL)
		travelled = true
	if GameState.minute < opens:
		GameState.advance_time(opens - GameState.minute)
	return true

func _settle_in() -> void:
	rules.data()["visits"] = int(rules.data().visits) + 1
	_refresh()
	if not bool(opts.get("skip_arrival", false)):
		_arrive.call_deferred()

# ---------------------------------------------------------------------------------------- talk
func _say(lines: Array, who := _host_name, expr := "smile") -> void:
	_host.visible = false
	VN.begin()
	VN.show_char(who, expr, "center")
	for l in lines:
		if l is Array:
			await VN.say(str(l[0]), str(l[1]), str(l[2]) if (l as Array).size() > 2 else "")
		else:
			await VN.say(who, str(l), expr)
	await VN.finish()
	_host.visible = true

func _play(label: String) -> void:
	if _host:
		_host.visible = false
	await VN.play(rules.SCRIPT, label)
	if _host:
		_host.visible = true

static func _dur(m: int) -> String:
	if m < 60:
		return "%d min" % m
	if m % 60 == 0:
		return "%d h" % (m / 60)
	return "%d h %02d" % [m / 60, m % 60]

# ---------------------------------------------------------------------------------------- each place's own
## One of the things to do: {title, cost, line, ok, icon}.
func _card_info(_k: String) -> Dictionary:
	return {}

func _draw_card_icon(c: Control, _k: String, inf: Dictionary, at: Vector2) -> void:
	PIcons.draw(c, str(inf.get("icon", "note")), at, 26, Palette.PAPER_LIGHT)

## A tap on a greyed card.
func _refuse(k: String) -> void:
	Toast.show_toast(str(_card_info(k).get("line", "")), "info", "info", 3.0)

func _do(_k: String) -> void:
	pass

func _refresh() -> void:
	pass

func _arrive() -> void:
	pass

func _closed(_why: String) -> void:
	pass

func _on_back() -> void:
	pass
