extends PModal
## New Game, step 2: sign Rosalind's bequest with your name. Calls GameState.new_game(),
## sets GameState.player_name and routes to the hub.

const SUGGEST := ["Sam", "Robin", "Alex", "Jo", "Morgan", "Kit"]
const MAX_LEN := 14

var edit: LineEdit
var _sig: Control
var _x_mark: Label

func _build() -> void:
	panel_size = Vector2(900, 0)
	panel.custom_minimum_size = panel_size
	panel.look = "card"
	panel.paper_color = Color("#f6eedc")
	panel.padding = 34
	panel.tape = true
	body.add_theme_constant_override("separation", 12)
	dismissable = false
	var cap := Palette.label("FROM THE DESK OF ROSALIND MARCH", Palette.font_ui_black, 14, Palette.ROSE.darkened(0.15))
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(cap)
	body.add_child(heading("A Bequest", 34))
	body.add_child(ornament())
	var letter := para("[i]If you're reading this, the old girl finally ran out of time. My corner of The Magpie's Nest is yours now: booth 14½, every chipped teacup and stubborn clock in it, the rent, and the notebook. Be kind to Dot. Don't trust anyone who calls you \"darling.\"[/i]\n[right][i]Sign below, dear.  — R.[/i][/right]", 21, 820)
	letter.add_theme_font_override("normal_font", Palette.font_hand)
	letter.add_theme_font_override("italics_font", Palette.font_hand)
	letter.add_theme_font_size_override("italics_font_size", 25)
	letter.add_theme_constant_override("line_separation", -2)
	letter.add_theme_color_override("default_color", Palette.INK)
	body.add_child(letter)
	var sig_row := HBoxContainer.new()
	sig_row.add_theme_constant_override("separation", 12)
	sig_row.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(sig_row)
	edit = LineEdit.new()
	edit.placeholder_text = "your name"
	edit.max_length = MAX_LEN
	edit.text = ""
	edit.custom_minimum_size = Vector2(520, 72)
	edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	edit.add_theme_font_size_override("font_size", 42)
	var flat := StyleBoxFlat.new()
	flat.bg_color = Color(0, 0, 0, 0)
	flat.border_color = Palette.INK
	flat.border_width_bottom = 3
	flat.content_margin_left = 56
	flat.content_margin_right = 56
	edit.add_theme_stylebox_override("normal", flat)
	edit.add_theme_stylebox_override("focus", flat)
	edit.add_theme_color_override("font_placeholder_color", Color(Palette.INK, 0.28))
	edit.add_theme_color_override("font_color", Palette.INK)
	edit.text_submitted.connect(func(_t): _begin())
	sig_row.add_child(edit)
	# the signature "x" sits on the line itself, like a real form
	var x := Palette.label("✕", Palette.font_title_bold, 30, Palette.INK_SOFT)
	x.position = Vector2(10, 18)
	x.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_x_mark = x
	edit.add_child(x)
	var dice := IconButton.make("sparkle", "Random", 52)
	dice.pressed.connect(func():
		edit.text = SUGGEST[randi() % SUGGEST.size()]
		dice.bump())
	sig_row.add_child(dice)
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 14)
	chips.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(chips)
	for n in SUGGEST:
		var cw := Palette.font_ui_black.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 52.0
		var b := BrassButton.make(n, "paper", maxf(96.0, cw), 64)
		b.font_size = 20
		b.pressed.connect(func(): edit.text = n)
		chips.add_child(b)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 8)
	body.add_child(gap)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 28)
	body.add_child(row)
	var back := BrassButton.make("Back", "paper", 180)
	back.icon_name = "back"
	back.pressed.connect(func(): close(null))
	row.add_child(back)
	var go := BrassButton.make("Sign & Begin", "teal", 280)
	go.icon_name = "check"
	go.pressed.connect(_begin)
	row.add_child(go)

func _begin() -> void:
	var n := edit.text.strip_edges()
	if n == "":
		_shake()
		# inline nudge on the letter itself (a toast would land on top of this card)
		edit.placeholder_text = "sign here, dear"
		edit.add_theme_color_override("font_placeholder_color", Color(Palette.ROSE, 0.85))
		_x_mark.add_theme_color_override("font_color", Palette.ROSE)
		edit.grab_focus()
		return
	GameState.new_game()
	GameState.player_name = n.substr(0, MAX_LEN)
	close(n)
	Router.goto("hub")

func _shake() -> void:
	var tw := create_tween()
	var x := edit.position.x
	for i in 4:
		tw.tween_property(edit, "position:x", x + (8 if i % 2 == 0 else -8), 0.05)
	tw.tween_property(edit, "position:x", x, 0.05)
