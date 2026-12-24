extends PModal
## Rework step 19: which piece goes to the Historical Society (autoload/society.gd "HS").
##   var r: Dictionary = await SocietyPick.pick("research")   # {uid} or {} (closed)
##   var r: Dictionary = await SocietyPick.pick("case")       # {uid, give: bool} or {}
## Two columns of cards (CELL, 92 px tall), the eight best (six in the case picker, under its switch) pieces in your stock with a where-from (HS.candidates):
## the piece's art, its name, what you think it's worth (BL.known_value), where its where-from comes from
## (Larkspur Falls history, Agnes Thorne, a family's piece from an estate sale) and, for the case, what it
## does for the Nest's name. A piece the Society can't take is greyed with the reason (HS.block_reason). The
## case picker has a Lend / Give switch at the top (Lend first: it comes back); giving asks once more.

const HS := preload("res://autoload/society.gd")
const BL := preload("res://scenes/booth/booth_logic.gd")
const CELL := Vector2(404, 92)
const MAX_CELLS := 8

var mode := "research"
var give := false
var cells: Dictionary = {}
var _grid: GridContainer
var _lend_b: BrassButton
var _give_b: BrassButton
var _sub: Label

static func pick(m: String) -> Dictionary:
	var p = load("res://scenes/venues/society/society_pick.gd").new()
	p.mode = m
	PModal.root_add(p)
	var r = await p.closed
	return r if r is Dictionary else {}

func _init() -> void:
	super()
	panel_size = Vector2(880, 0)
	dismiss_result = {}

func _build() -> void:
	panel.padding = 26
	body.add_theme_constant_override("separation", 10)
	var kick := Palette.label("THE HISTORICAL SOCIETY  ·  THE READING ROOM", Palette.font_ui_black, 16, Palette.ink(Palette.BRASS_DARK))
	body.add_child(kick)
	if mode == "research":
		body.add_child(heading("What shall we look up?", 30))
		_sub = Palette.label("A sitting is %s%s. A real piece comes back with its papers: worth more, and you'll know what. A copy gets found out." % [
			_dur(HS.research_minutes()), " (Dez is in: Saturdays go quicker)" if HS.dez_in() else ""], Palette.font_body, 18, Palette.INK_SOFT)
	else:
		body.add_child(heading("What goes in the case?", 30))
		var sw := HBoxContainer.new()
		sw.add_theme_constant_override("separation", 12)
		_lend_b = BrassButton.make("Lend · %d days" % HS.LOAN_DAYS, "teal", 240, 64)
		_lend_b.pressed.connect(func(): _set_give(false))
		_give_b = BrassButton.make("Give it for good", "paper", 240, 64)
		_give_b.pressed.connect(func(): _set_give(true))
		sw.add_child(_lend_b)
		sw.add_child(_give_b)
		body.add_child(sw)
		_sub = Palette.label("", Palette.font_body, 18, Palette.INK_SOFT)
	_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sub.custom_minimum_size.x = 828
	body.add_child(_sub)
	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 10)
	body.add_child(_grid)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 16)
	var note := Palette.label("Not the Larkspur pieces: Hazel says the set belongs in the case by the Nest's front door. The Society letters its card.", Palette.font_hand, 20, Color("#34527a"))
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	foot.add_child(note)
	var cancel := BrassButton.make("Not now", "paper", 170, 64)
	cancel.pressed.connect(func(): close({}))
	foot.add_child(cancel)
	body.add_child(foot)
	_fill()

func _set_give(g: bool) -> void:
	give = g
	_fill()

func _kind() -> String:
	return "research" if mode == "research" else ("give" if give else "lend")

func _fill() -> void:
	if mode != "research":
		_lend_b.variant = "paper" if give else "teal"
		_give_b.variant = "plum" if give else "paper"
		var room := HS.gift_room()
		if give:
			_sub.text = "For good: the Society keeps it and the Nest's name grows twice what a loan does (%d more points can come from the case). No money back." % room
		else:
			_sub.text = "It goes in the reading-room case for %d days, out of your stock (ask for it back any open day), and comes home shown at the Historical Society. %s" % [
				HS.LOAN_DAYS, ("The Nest's name: up to %d more points from the case." % room) if room > 0 else "The Nest's share from the case is full: it's for the town now."]
	for c in _grid.get_children():
		c.queue_free()
	cells.clear()
	var list: Array = HS.candidates("research" if mode == "research" else "lend")
	# the ones it can take first, then the rest (greyed, with the reason), the most valuable first in each
	var ok: Array = []
	var no: Array = []
	for it in list:
		(ok if HS.block_reason(it, _kind()) == "" else no).append(it)
	# (the case's Lend / Give switch takes a row: six cards there, so the card stays inside 720)
	list = (ok + no).slice(0, MAX_CELLS if mode == "research" else MAX_CELLS - 2)
	if list.is_empty():
		var none := Palette.label("Nothing in your stock with a where-from yet. Larkspur Falls history (old postcards of the town, the hotel trunk, the dairy sign...) or a family's piece from one of Marisol's estate sales.", Palette.font_body_italic, 18, Palette.INK_SOFT)
		none.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		none.custom_minimum_size = Vector2(820, 80)
		_grid.add_child(none)
		return
	for it in list:
		var c := _cell(it)
		cells[str(it.uid)] = c
		_grid.add_child(c)

## The hand font's size (from fs down to 14) at which `t` fits `w`.
static func _size_for(t: String, w: float, fs: int) -> int:
	while fs > 14 and Palette.font_hand.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
		fs -= 1
	return fs

static func _dur(m: int) -> String:
	if m % 60 == 0:
		return "%d hours" % (m / 60) if m > 60 else "an hour"
	return "%d h %02d" % [m / 60, m % 60] if m > 60 else "%d minutes" % m

func _where(it: Dictionary) -> String:
	match HS.local_kind(it):
		"agnes": return "Agnes Thorne & the pottery"
		"town": return "Larkspur Falls history"
		"family": return "from %s" % HS.family_of(it)
	if it.has("hs_doc"):
		return "documented"
	return ""

func _cell(it: Dictionary) -> Control:
	var c := Control.new()
	c.custom_minimum_size = CELL
	var why := HS.block_reason(it, _kind())
	var ok := why == ""
	var def := ItemDB.get_def(str(it.get("id", "")))
	var nm := str(def.get("name", "piece"))
	var kv: Dictionary = BL.known_value(it)
	var line2 := "%s  ·  about %s" % [_where(it), Palette.money_str(int(kv.get("value", 0)))]
	var line3 := ""
	if not ok:
		line3 = why
	elif mode == "research":
		line3 = "+%d%% if it's real (%s at most)" % [int(HS.DOC_LIFT * 100), Palette.money_str(HS.DOC_CAP)]
	else:
		var p := HS.points_for(it, give)
		line3 = ("The Nest's name +%d" % p) if p > 0 else ("for the town (the case's share is full)" if HS.gift_room() <= 0 else "for the town (the case has shown it before)")
		# r2: reputation only while it adds to the Nest's name, and only so much from the Society
		var rp := mini(HS.REP_GIFT if give else HS.REP_LOAN, maxi(0, HS.REP_MAX - int(HS.data().get("rep", 0)))) if p > 0 else 0
		if rp > 0:
			line3 += "  ·  reputation +%d%s" % [rp, "" if give else " when it's back"]
		# r2: a town day inside the loan's fortnight: it'd miss a crowd it has a story for
		var miss := "" if give else HS.misses_town_day(it)
		if miss != "":
			line3 = "It would miss %s (in the case till day %d)" % [miss, GameState.day + HS.LOAN_DAYS]
	var tex: Texture2D = ItemDB.thumb(str(it.get("id", "")), 128) if ItemDB.has_method("thumb") else ItemDB.art(str(it.get("id", "")))
	c.draw.connect(func():
		var r := Rect2(Vector2.ZERO, CELL)
		Palette.draw_round_rect(c, Rect2(r.position + Vector2(2, 4), r.size), 12, Color(Palette.INK, 0.18))
		Palette.draw_round_rect(c, r, 12, Palette.PAPER_LIGHT if ok else Palette.PAPER_DARK, Color(Palette.INK, 0.5), 2.0)
		c.draw_rect(Rect2(0, 8, 6, CELL.y - 16), Color("#a8503c") if ok else Color("#a8503c", 0.35))
		var ar := Rect2(14, 10, 72, 72)
		c.draw_rect(ar, Color("#efe4cc"))
		if tex:
			c.draw_texture_rect(tex, ar, false, Color(1, 1, 1, 1.0 if ok else 0.55))
		c.draw_rect(ar, Color(Palette.INK, 0.35), false, 1.0)
		var x := 98.0
		var w := CELL.x - x - 10
		# a long name steps its type down rather than lose its last letters
		var fs := 18
		while fs > 14 and Palette.font_ui_black.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
			fs -= 1
		c.draw_string(Palette.font_ui_black, Vector2(x, 28), nm, HORIZONTAL_ALIGNMENT_LEFT, w, fs, Palette.INK if ok else Palette.INK_SOFT)
		c.draw_string(Palette.font_hand, Vector2(x, 52), line2, HORIZONTAL_ALIGNMENT_LEFT, w, _size_for(line2, w, 19), Color("#34527a") if ok else Palette.INK_SOFT)
		# a reason too long for one line takes two
		var fs3 := _size_for(line3, w, 18)
		var over := Palette.font_hand.get_string_size(line3, HORIZONTAL_ALIGNMENT_LEFT, -1, fs3).x > w
		c.draw_multiline_string(Palette.font_hand, Vector2(x, 67 if over else 76), line3, HORIZONTAL_ALIGNMENT_LEFT, w, fs3, 2, Color("#6e3226") if ok else Palette.INK_SOFT))
	if ok:
		c.mouse_filter = Control.MOUSE_FILTER_STOP
		var uid := str(it.uid)
		c.gui_input.connect(func(e: InputEvent):
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				c.accept_event()
				PSfx.play("click")
				_chosen(uid))
	else:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

func _chosen(uid: String) -> void:
	if mode == "research":
		close({"uid": uid})
		return
	if give:
		var it := GameState.get_item(uid)
		var nm := str(ItemDB.get_def(str(it.get("id", ""))).get("name", "piece"))
		var kv: Dictionary = BL.known_value(it)
		var yes: bool = await ConfirmDialog.ask("Give it to the Society?", "The [b]%s[/b] goes in the Society's collection for good, with your name in the accession register. It's worth about [b]%s[/b], and there's no money back." % [nm, Palette.money_str(int(kv.get("value", 0)))], "Give it", "Keep it", "plum")
		if not yes:
			return
	close({"uid": uid, "give": give})
