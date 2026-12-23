extends PModal
## Rework step 22 (Monti's rule: missing rent ends the game): Dot's note on the hub the morning before rent night
## and on rent day itself, while the till is short of the rent. A rent ledger strip (rent due, in the till, short
## by), what happens if it isn't covered at closing, and three plain things that move money today. Shown once a
## morning (flags.rent_warn_<day>); the planner keeps a red "Rent $X due ... · $Y short" line all day after.
##   await RentWarning.present_if_due()

const FS := preload("res://scenes/hub/festivals.gd")

var rent := 0
var dl := 0

## The card is due this morning: rent tonight or tomorrow night and the till is short of it.
static func due() -> bool:
	var d := GameState.days_until_rent()
	if d > 1 or GameState.flag("game_over") or GameState.minutes_left_today() <= 0:
		return false
	if GameState.flags.has("rent_warn_%d" % GameState.day):
		return false
	return GameState.money < GameState.rent_for_week((GameState.day - 1) / 7 + 1)

static func present_if_due() -> bool:
	if not due():
		return false
	GameState.flags["rent_warn_%d" % GameState.day] = 1
	var m = load("res://scenes/hub/rent_warning.gd").new()
	m.dl = GameState.days_until_rent()
	m.rent = GameState.rent_for_week((GameState.day - 1) / 7 + 1)
	PModal.root_add(m)
	await m.closed
	return true

func _init() -> void:
	super()
	panel_size = Vector2(760, 0)
	dismissable = false

func _build() -> void:
	panel.padding = 26
	body.add_theme_constant_override("separation", 10)
	var night := "TONIGHT" if dl == 0 else "TOMORROW NIGHT"
	var kick := Palette.label("A NOTE FROM DOT  ·  RENT %s" % night, Palette.font_ui_black, 16, Palette.ink(Palette.DANGER))
	kick.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(kick)
	body.add_child(heading("The rent's due %s" % ("tonight" if dl == 0 else "tomorrow night"), 32))
	body.add_child(_strip())
	var fest := FS.on(GameState.day) if FS.held_on(GameState.day) else ""
	var lines := "[center]Rent comes out of the till at closing, after Dot's last sale. [b]If the till can't cover it, the lease ends and this run is over.[/b] No grace and no IOUs: I can't, kiddo.[/center]"
	body.add_child(para(lines, 19, 700))
	var tips := "[center][i]Money moves when stock moves. Open the booth in a rush hour, mark down what's gone stale, list a piece on Swapline, and leave me in charge when you're out.%s[/i][/center]" % (
		("  And mind the %s: it takes hours, and it's your money." % str(FS.def(fest).get("short", "festival"))) if fest != "" else "")
	body.add_child(para(tips, 17, 700))
	var sig := Palette.label("— D.K.", Palette.font_hand, 24, Palette.INK_SOFT)
	sig.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	body.add_child(sig)
	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(btns)
	var ok := BrassButton.make("I'll find it", "teal", 260)
	ok.pressed.connect(func(): close(true))
	btns.add_child(ok)

func _strip() -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(700, 92)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cells := [["RENT DUE", Palette.money_str(rent), Palette.INK], ["IN THE TILL", Palette.money_str(GameState.money), Palette.MONEY.darkened(0.1)],
		["SHORT BY", Palette.money_str(maxi(0, rent - GameState.money)), Palette.DANGER]]
	c.draw.connect(func():
		var w := c.size.x / 3.0
		for i in 3:
			var r := Rect2(Vector2(i * w + 6, 4), Vector2(w - 12, c.size.y - 8))
			var col: Color = cells[i][2]
			Palette.draw_round_rect(c, r, 10, Color(col, 0.07), Color(col, 0.45), 2)
			c.draw_string(Palette.font_ui_black, r.position + Vector2(0, 28), str(cells[i][0]), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 16, Palette.INK_SOFT)
			c.draw_string(Palette.font_ui_black, r.position + Vector2(0, 68), str(cells[i][1]), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 30, col))
	return c
