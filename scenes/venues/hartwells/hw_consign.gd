extends PModal
## Rework step 20: what goes to the consignment desk at Hartwell's (autoload/hartwells.gd "HW").
##   var r: Dictionary = await HWConsign.pick()   # {uid, k (the reserve: a share of the low estimate)} or {}
## Two columns of cards: your best pieces (HW.candidates), each with its art, its name, what you think it's
## worth (BL.known_value: never the house's figure, which comes after the specialist's look) and, greyed, why
## the desk won't take it (HW.consign_reason; tap for the whole reason). Then the reserve: none, 80% of the
## low estimate, or the low estimate (house rules: never above it), with what each means if it isn't reached.

const HW := preload("res://autoload/hartwells.gd")
const BL := preload("res://scenes/booth/booth_logic.gd")
const CELL := Vector2(430, 84)

var _grid: GridContainer
var _list: VBoxContainer
var _res: VBoxContainer
var _uid := ""

static func pick() -> Dictionary:
	var p = load("res://scenes/venues/hartwells/hw_consign.gd").new()
	PModal.root_add(p)
	var r = await p.closed
	return r if r is Dictionary else {}

func _init() -> void:
	super()
	panel_size = Vector2(920, 0)
	dismiss_result = {}

func _build() -> void:
	panel.padding = 26
	body.add_theme_constant_override("separation", 10)
	body.add_child(Palette.label("HARTWELL & SONS  ·  THE CONSIGNMENT DESK", Palette.font_ui_black, 16, Palette.ink(Palette.BRASS_DARK)))
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 10)
	body.add_child(_list)
	_list.add_child(heading("What goes in the next sale?", 30))
	var nx := HW.consign_sale()
	var sub := Palette.label("For %s's sale (day %d). The specialists look first: a copy goes home with you and their fee (%d%% of its low estimate as the real thing, %s at least). The real thing sells to the best bid at or over your reserve; the house keeps %d%%." % [
		Palette.weekday(nx), nx, int(HW.COPY_FEE * 100), Palette.money_str(HW.COPY_FEE_MIN), int(HW.COMMISSION * 100)], Palette.font_body, 17, Palette.INK_SOFT)
	if not HW.in_season(nx):
		# r2: nothing goes in a sale after the season's end (unless you play on)
		sub.text = "The next sale is %s (day %d), after the season's end. Pip won't take anything for a sale you'd never see: sell it at the Nest." % [Palette.weekday(nx), nx]
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.custom_minimum_size.x = 868
	_list.add_child(sub)
	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 10)
	_list.add_child(_grid)
	var cands := HW.candidates()
	var ok: Array = []
	var no: Array = []
	for it in cands:
		(ok if HW.consign_reason(it) == "" else no).append(it)
	var shown := (ok + no).slice(0, 8)
	if shown.is_empty():
		var none := Palette.label("Nothing in your stock the city would bid on. Big pieces, good pieces: the better furniture, art, a whole set.", Palette.font_body_italic, 18, Palette.INK_SOFT)
		none.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		none.custom_minimum_size = Vector2(860, 60)
		_grid.add_child(none)
	for it in shown:
		_grid.add_child(_cell(it))
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_END
	var cancel := BrassButton.make("Not today", "paper", 200, 64)
	cancel.pressed.connect(func(): close({}))
	foot.add_child(cancel)
	_list.add_child(foot)
	_res = VBoxContainer.new()
	_res.add_theme_constant_override("separation", 12)
	_res.visible = false
	body.add_child(_res)

func _cell(it: Dictionary) -> Control:
	var c := Control.new()
	c.custom_minimum_size = CELL
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	var why := HW.consign_reason(it)
	var ok := why == ""
	var nm := str(ItemDB.get_def(str(it.get("id", ""))).get("name", "piece"))
	var kv: Dictionary = BL.known_value(it)
	var line2 := "You'd say about %s%s" % [Palette.money_str(int(kv.get("value", 0))), "  ·  with its papers" if HW.documented(it) else ""]
	var line3 := why if not ok else ("Fresh to the city's bidders." if int(it.get("hw_from", 0)) <= 0 else "Bought here: the room's seen it before.")
	var tex: Texture2D = ItemDB.thumb(str(it.get("id", "")), 128) if ItemDB.has_method("thumb") else ItemDB.art(str(it.get("id", "")))
	c.draw.connect(func():
		var r := Rect2(Vector2.ZERO, CELL)
		Palette.draw_round_rect(c, Rect2(r.position + Vector2(2, 4), r.size), 12, Color(Palette.INK, 0.18))
		Palette.draw_round_rect(c, r, 12, Palette.PAPER_LIGHT if ok else Palette.PAPER_DARK, Color(Palette.INK, 0.5), 2.0)
		c.draw_rect(Rect2(0, 8, 6, CELL.y - 16), Color("#2c3a5c") if ok else Color("#2c3a5c", 0.35))
		var ar := Rect2(14, 8, 68, 68)
		c.draw_rect(ar, Color("#efe4cc"))
		if tex:
			c.draw_texture_rect(tex, ar, false, Color(1, 1, 1, 1.0 if ok else 0.55))
		c.draw_rect(ar, Color(Palette.INK, 0.35), false, 1.0)
		var x := 94.0
		var w := CELL.x - x - 10
		c.draw_string(Palette.font_ui_black, Vector2(x, 26), nm, HORIZONTAL_ALIGNMENT_LEFT, w, _fs(Palette.font_ui_black, nm, w, 18), Palette.INK if ok else Palette.INK_SOFT)
		c.draw_string(Palette.font_hand, Vector2(x, 50), line2, HORIZONTAL_ALIGNMENT_LEFT, w, _fs(Palette.font_hand, line2, w, 19), Color("#34527a") if ok else Palette.INK_SOFT)
		c.draw_string(Palette.font_hand, Vector2(x, 74), line3, HORIZONTAL_ALIGNMENT_LEFT, w, _fs(Palette.font_hand, line3, w, 18), Color("#6e3226") if ok else Palette.INK_SOFT))
	var uid := str(it.get("uid", ""))
	c.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			c.accept_event()
			if not ok:
				PSfx.play("click", 0.7, -8.0)
				Toast.show_toast(why, "info", "info", 3.4)
				return
			PSfx.play("click")
			_reserve(uid))
	return c

static func _fs(font: Font, t: String, w: float, fs: int, lo := 13) -> int:
	while fs > lo and font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
		fs -= 1
	return fs

func _reserve(uid: String) -> void:
	_uid = uid
	var it := GameState.get_item(uid)
	var nm := str(ItemDB.get_def(str(it.get("id", ""))).get("name", "piece"))
	_list.visible = false
	_res.visible = true
	for c in _res.get_children():
		c.queue_free()
	_res.add_child(heading("The %s: a reserve?" % nm, 28))
	var t := Palette.label("The specialists set the estimate when they've looked at it. Your reserve is a share of their low figure, never above it. Under the reserve the lot's passed: it comes home with you, less a bought-in fee of %d%% of the reserve (%s at least)." % [int(HW.BOUGHT_IN * 100), Palette.money_str(HW.BOUGHT_IN_MIN)], Palette.font_body, 18, Palette.INK_SOFT)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size.x = 860
	_res.add_child(t)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_res.add_child(row)
	for opt in [[0.0, "No reserve", "It sells, whatever it makes."], [0.8, "80% of the low", "A floor under it."], [1.0, "The low estimate", "It sells well or comes home."]]:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 6)
		var b := BrassButton.make(str(opt[1]), "teal" if float(opt[0]) == 0.8 else "wood", 270, 72)
		var k := float(opt[0])
		b.pressed.connect(func(): close({"uid": _uid, "k": k}))
		col.add_child(b)
		var l := Palette.label(str(opt[2]), Palette.font_hand, 19, Color("#34527a"))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.custom_minimum_size.x = 270
		col.add_child(l)
		row.add_child(col)
	var back := BrassButton.make("Choose another", "paper", 220, 64)
	back.pressed.connect(func():
		_res.visible = false
		_list.visible = true)
	_res.add_child(back)
