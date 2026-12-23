extends PModal
## Rework step 20: today's catalogue at Hartwell's (autoload/hartwells.gd "HW").
##   await HWCatalogue.open(day)     # closes with {} (the venue redraws its card)
## The list: two columns of lot cards (art, number and kind, name, the house's estimate, and its state, always
## written out: viewed with your own read, marked to bid, yours, or how it went once the sale's done). Tap a
## lot for its page: the art large, the catalogue's note, the condition report and your read if you viewed it,
## and the two things to do before the sale: View it (HW.VIEW_MIN on the clock) and Mark it to bid (free).
## Your own lots can't be marked (no bids on your own lot). A greyed button says why on tap.

const HW := preload("res://autoload/hartwells.gd")
const CELL := Vector2(452, 84)

var day := 0
var _list: Control
var _detail: VBoxContainer
var _grid: GridContainer
var _sub: Label
var _open_n := 0

static func open(d: int) -> Dictionary:
	var p = load("res://scenes/venues/hartwells/hw_catalogue.gd").new()
	p.day = d
	PModal.root_add(p)
	var r = await p.closed
	return r if r is Dictionary else {}

func _init() -> void:
	super()
	panel_size = Vector2(960, 0)
	dismiss_result = {}

func _pre() -> bool:
	return not HW.sale_done(day) and GameState.minute < HW.SALE_AT

func _build() -> void:
	panel.padding = 26
	body.add_theme_constant_override("separation", 10)
	body.add_child(Palette.label("HARTWELL & SONS, AUCTIONEERS  ·  %s, DAY %d" % [Palette.weekday(day).to_upper(), day], Palette.font_ui_black, 16, Palette.ink(Palette.BRASS_DARK)))
	_list = VBoxContainer.new()
	(_list as VBoxContainer).add_theme_constant_override("separation", 10)
	body.add_child(_list)
	_list.add_child(heading("The catalogue" if not HW.sale_done(day) else "How the sale went", 30))
	_sub = Palette.label("", Palette.font_body, 18, Palette.INK_SOFT)
	_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sub.custom_minimum_size.x = 900
	_list.add_child(_sub)
	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 10)
	_list.add_child(_grid)
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_END
	var done_b := BrassButton.make("Close the catalogue", "paper", 260, 64)
	done_b.pressed.connect(func(): close({}))
	foot.add_child(done_b)
	_list.add_child(foot)
	_detail = VBoxContainer.new()
	_detail.add_theme_constant_override("separation", 10)
	_detail.visible = false
	body.add_child(_detail)
	_fill()

func _fill() -> void:
	for c in _grid.get_children():
		c.queue_free()
	var lots := HW.catalogue(day)
	var nm := 0
	for l in lots:
		if HW.marked(l):
			nm += 1
	if HW.sale_done(day):
		_sub.text = "The hammer's down on every lot. Your consignments for the next sale go in at the desk."
	elif _pre():
		_sub.text = "%d lots. Viewing closes at two, when the sale starts. Mark the lots you mean to bid on (%d marked): the rest sell without you. Every price here is the hammer; the buyer's premium of %d%% goes on top." % [lots.size(), nm, int(HW.PREMIUM * 100)]
	else:
		_sub.text = "The sale's under way."
	var rows: Array = HW.sale(day).get("rows", [])
	for l in lots:
		_grid.add_child(_cell(l, rows))

func _row_for(rows: Array, n: int) -> Dictionary:
	for r in rows:
		if typeof(r) == TYPE_DICTIONARY and int(r.get("n", 0)) == n:
			return r
	return {}

func _state(l: Dictionary, rows: Array) -> Array:
	var kind := str(l.kind)
	var r := _row_for(rows, int(l.n))
	if not r.is_empty():
		return [str(r.get("line", "")), Color("#2f6f73") if str(r.get("winner", "")) == "you" else Palette.INK_SOFT]
	if kind == "yours":
		return ["Your lot. Reserve %s." % (Palette.money_str(int(l.reserve)) if int(l.reserve) > 0 else "none"), Color("#6b4a6e")]
	var bits: Array = []
	if HW.viewed(l):
		var rd := HW.read(l)
		bits.append("Viewed: you'd say %s–%s" % [Palette.money_str(int(rd.lo)), Palette.money_str(int(rd.hi))])
	elif kind != "lark":
		bits.append("Not viewed")
	if kind == "lark":
		bits.append("Rosalind's set  ·  yours to bid on in the room")
	elif HW.marked(l):
		bits.append("MARKED to bid")
	return ["  ·  ".join(bits), Color("#a3383a") if HW.marked(l) else Color("#34527a")]

static func _fs(font: Font, t: String, w: float, fs: int, lo := 13) -> int:
	while fs > lo and font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
		fs -= 1
	return fs

func _cell(l: Dictionary, rows: Array) -> Control:
	var c := Control.new()
	c.custom_minimum_size = CELL
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	var insts: Array = l.get("insts", [])
	var aid := str((insts[0] as Dictionary).get("id", l.id)) if not insts.is_empty() else str(l.get("art", l.id))
	var tex: Texture2D = ItemDB.thumb(aid, 128) if ItemDB.has_method("thumb") else ItemDB.art(aid)
	var kind := str(l.kind)
	var tag: String = {"star": "STAR LOT", "set": "WHOLE SET", "lark": "LARKSPUR", "yours": "YOURS", "fine": "", "wreck": "RESTORER'S LOT"}.get(kind, "")
	var st := _state(l, rows)
	var marked := HW.marked(l)
	c.draw.connect(func():
		var r := Rect2(Vector2.ZERO, CELL)
		Palette.draw_round_rect(c, Rect2(r.position + Vector2(2, 4), r.size), 12, Color(Palette.INK, 0.18))
		Palette.draw_round_rect(c, r, 12, Palette.PAPER_LIGHT, Color("#a3383a") if marked else Color(Palette.INK, 0.5), 3.0 if marked else 2.0)
		c.draw_rect(Rect2(0, 8, 6, CELL.y - 16), Color("#2c3a5c") if kind != "lark" else Color("#5d8a6a"))
		var ar := Rect2(14, 8, 68, 68)
		c.draw_rect(ar, Color("#efe4cc"))
		if tex:
			c.draw_texture_rect(tex, ar, false)
		c.draw_rect(ar, Color(Palette.INK, 0.35), false, 1.0)
		var x := 94.0
		var w := CELL.x - x - 12
		var head := "%d." % int(l.n)
		c.draw_string(Palette.font_ui_black, Vector2(x, 26), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Palette.ink(Palette.BRASS_DARK))
		var hx := x + Palette.font_ui_black.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 8
		var tw := 0.0
		if tag != "":
			tw = Palette.font_ui_black.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 14
			var tr := Rect2(CELL.x - tw - 10, 37, tw, 18)   # beside the estimate: the name has the whole first line
			Palette.draw_round_rect(c, tr, 9, Color("#a3383a") if kind == "star" else (Color("#5d8a6a") if kind == "lark" else Color("#6b4a6e")))
			c.draw_string(Palette.font_ui_black, tr.position + Vector2(7, 13), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.PAPER_LIGHT)
		var nmw := CELL.x - hx - 12
		var nm := str(l.name)
		c.draw_string(Palette.font_ui_black, Vector2(hx, 26), nm, HORIZONTAL_ALIGNMENT_LEFT, nmw, _fs(Palette.font_ui_black, nm, nmw, 18), Palette.INK)
		var est := "Estimate %s–%s" % [Palette.money_str(int(l.lo)), Palette.money_str(int(l.hi))]
		c.draw_string(Palette.font_ui_bold, Vector2(x, 50), est, HORIZONTAL_ALIGNMENT_LEFT, w, 16, Palette.INK)
		var s0 := str(st[0])
		c.draw_string(Palette.font_hand, Vector2(x, 74), s0, HORIZONTAL_ALIGNMENT_LEFT, w, _fs(Palette.font_hand, s0, w, 19), st[1]))
	var n := int(l.n)
	c.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			c.accept_event()
			PSfx.play("click")
			_show(n))
	return c

# ------------------------------------------------------------------------------------------- a lot's page
func _lot(n: int) -> Dictionary:
	for l in HW.catalogue(day):
		if int(l.n) == n:
			return l
	return {}

func _show(n: int) -> void:
	_open_n = n
	var l := _lot(n)
	if l.is_empty():
		return
	_list.visible = false
	_detail.visible = true
	for c in _detail.get_children():
		c.queue_free()
	var kind := str(l.kind)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	_detail.add_child(row)
	var art := TextureRect.new()
	var insts: Array = l.get("insts", [])
	art.texture = ItemDB.art(str((insts[0] as Dictionary).get("id", l.id)) if not insts.is_empty() else str(l.get("art", l.id)))
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.custom_minimum_size = Vector2(300, 300)
	row.add_child(art)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.custom_minimum_size.x = 560
	row.add_child(v)
	v.add_child(Palette.label("LOT %d%s" % [n, {"star": "  ·  A STAR LOT", "set": "  ·  A WHOLE SET", "lark": "  ·  LARKSPUR", "yours": "  ·  YOUR CONSIGNMENT", "wreck": "  ·  A RESTORER'S LOT"}.get(kind, "")], Palette.font_ui_black, 16, Palette.ink(Palette.ROSE)))
	var nm := Palette.label(str(l.name), Palette.font_title_bold, 28, Palette.INK)
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nm.custom_minimum_size.x = 560
	v.add_child(nm)
	v.add_child(Palette.label("The house's estimate: %s – %s" % [Palette.money_str(int(l.lo)), Palette.money_str(int(l.hi))], Palette.font_ui_black, 19, Palette.INK))
	var note := Palette.label(str(l.get("note", "")), Palette.font_body_italic, 18, Palette.INK)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.x = 560
	v.add_child(note)
	if kind == "set":
		var names: Array = []
		for it in insts:
			names.append(str(ItemDB.get_def(str(it.get("id", ""))).get("name", "")))
		var sl := Palette.label("In the lot: " + ", ".join(names) + ".", Palette.font_hand, 18, Color("#34527a"))
		sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sl.custom_minimum_size.x = 560
		v.add_child(sl)
	var read := ""
	if kind == "yours":
		read = "Yours: no bids from you on it. Reserve %s. It sells to the best bid at or over it." % (Palette.money_str(int(l.reserve)) if int(l.reserve) > 0 else "none")
	elif kind == "lark":
		read = "From the registry: the house has its receipts. With the premium, the top of what it'll cost you is what getting it back would cost anywhere: %s." % Palette.money_str(int(HW.lark_terms(str(l.id)).price))
	elif HW.viewed(l):
		var rd := HW.read(l)
		read = "You've had it in your hands. %s You'd say it's worth %s – %s." % [HW.condition_line(l), Palette.money_str(int(rd.lo)), Palette.money_str(int(rd.hi))]
	else:
		read = "You haven't viewed it. A look takes %d minutes: the condition report, and your own idea of what it's worth." % HW.VIEW_MIN
	if kind == "star":
		read += " Too dear for the booth's customers. On your shelves it brings people in to see it, Pip's collectors may ring to buy it, and Founders' Day shows it off. It can't come back under this hammer for %d days." % HW.FRESH_DAYS
	elif kind == "wreck":
		# rw21: a masterwork in the making (autoload/riverbank.gd)
		read += " A masterwork for the workshop: three stages over about five days on the bench, and the materials. Restored, it's a star piece on your shelves."
	elif kind in ["set", "fine"] and int(l.hi) > 1500:
		read += " More than the booth's customers have to spend: Founders' Day's visitors, or this room again in %d days." % HW.FRESH_DAYS
	var rl := Palette.label(read, Palette.font_hand, 21, Color("#34527a"))
	rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rl.custom_minimum_size.x = 560
	v.add_child(rl)
	var r := _row_for(HW.sale(day).get("rows", []), n)
	if not r.is_empty():
		v.add_child(Palette.label(str(r.get("line", "")), Palette.font_ui_black, 18, Color("#6e3226")))
	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 12)
	_detail.add_child(btns)
	var back := BrassButton.make("All the lots", "paper", 200, 64)
	back.pressed.connect(func():
		_detail.visible = false
		_list.visible = true
		_fill())
	btns.add_child(back)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btns.add_child(sp)
	var view_why := _view_reason(l)
	var vb := BrassButton.make("View it · %d min" % HW.VIEW_MIN if not HW.viewed(l) else "Viewed", "teal", 230, 64)
	vb.icon_name = "search"
	vb.disabled = view_why != ""
	vb.pressed.connect(func():
		HW.view(l)
		_show(n))
	btns.add_child(_why_wrap(vb, view_why))
	var mark_why := _mark_reason(l)
	var mb := BrassButton.make("Unmark" if HW.marked(l) else "Mark to bid", "plum" if not HW.marked(l) else "paper", 210, 64)
	mb.icon_name = "tag"
	mb.disabled = mark_why != ""
	mb.pressed.connect(func():
		HW.mark(l, not HW.marked(l))
		_show(n))
	btns.add_child(_why_wrap(mb, mark_why))

## A greyed button still answers a tap: with the reason, in a toast (no hover-only information).
func _why_wrap(b: BrassButton, why: String) -> Control:
	if why == "":
		return b
	var w := Control.new()
	w.custom_minimum_size = b.custom_minimum_size
	w.mouse_filter = Control.MOUSE_FILTER_STOP
	w.add_child(b)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	w.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			w.accept_event()
			Toast.show_toast(why, "info", "info", 3.0))
	return w

func _view_reason(l: Dictionary) -> String:
	if str(l.kind) in ["yours", "lark"]:
		return "You know this one." if str(l.kind) == "yours" else "Rosalind's notebook already says all there is to know."
	if HW.viewed(l):
		return "You've viewed it."
	if not _pre():
		return "Viewing closed at two."
	if GameState.minute + HW.VIEW_MIN > HW.SALE_AT:
		return "No time: the sale starts at two."
	return ""

func _mark_reason(l: Dictionary) -> String:
	if str(l.kind) == "yours":
		return "Your own lot: no bids from you. House rules."
	if str(l.kind) == "lark":
		return "Pip brings Rosalind's piece to you in the room, marked or not. Drop out there if you must."
	if not _pre():
		return "The sale's begun."
	return ""
