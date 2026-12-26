extends CanvasLayer
## Haggling with a booth customer (P7). The customer stands on the left (live VN portrait whose
## expression follows the conversation), the conversation runs in a VN dialogue box beneath them, and
## the right-hand card holds the piece, an offer track (your tag, their offer, your counter, earlier
## offers as ticks), their patience & mood, conversation moves (tell its story / point out the
## condition / "someone else asked") and the actions. Every counter costs patience; an insulting
## counter can end it; out of patience they make a final offer.
##   var h := HaggleView.new(); h.setup(cid, inst, neg); add_child(h); var r = await h.finished
##   r = {outcome: "sold"|"walked"|"declined", price:int}

signal finished(result: Dictionary)

const BL := preload("res://scenes/booth/booth_logic.gd")
const BOX := Rect2(14, 548, 764, 166)
const StackArt := preload("res://scenes/booth/stack_art.gd")

const HOWTO := """Each price you ask uses up one brass dot of patience. With none left, their next offer is the last. Ask far too much and they may leave.

[b]Its story[/b] wins over collectors, decorators and the nostalgic. Bargain hunters don't care.
[b]Condition[/b] helps when the piece is clean and sound. If it isn't, their price drops.
[b]Rival[/b] can push them higher, or cost you patience.
[b]Read them[/b] shows about how high they'd go.

Each of the four works once per haggle."""

var cid := ""
var inst: Dictionary = {}
var neg: Dictionary = {}
var rng := RandomNumberGenerator.new()
var counter := 0
var busy := true
var _tapped := false
var history: Array = []     # [{who:"them"|"you", p:int}]
var _portrait: VNPortrait
var _box: VNDialogueBox
var _root: Control
var _desk: Control
var _card: PaperPanel
var _track: Control
var _counter_l: Label
var _pips: Control
var _mood_l: Label
var _btn_accept: BrassButton
var _btn_counter: BrassButton
var _btn_walk: BrassButton
var _tactic_btns := {}
var _minus: IconButton
var _plus: IconButton
var _dragging := false
var _done := false
var _cont: BrassButton
var _crow: Control
var _finishing := false
var _result: Dictionary = {}
var _read_l: Label

var _paid_l: Label

func setup(c: String, it: Dictionary, n: Dictionary, seed_v: int = 0) -> void:
	cid = c
	inst = it
	neg = n
	counter = int(n.get("ask", 0))
	rng.seed = seed_v if seed_v != 0 else GameState.abs_minute() * 31 + str(it.get("uid", "")).hash()

func _ready() -> void:
	layer = 60
	add_to_group("chat_quiet")
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed:
			if _box.typing:
				_box.finish()
			else:
				_tapped = true)
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(Palette.NIGHT, 0.0)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dim)
	# the customer, what they say and the card: a 1280x720 board, in the middle of any screen
	_desk = Control.new()
	_desk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_desk)
	ScreenFit.centre(_desk, true)
	var vign := Control.new()
	vign.set_anchors_preset(Control.PRESET_FULL_RECT)
	vign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vign.draw.connect(func():
		# warm pool behind the customer
		Palette.draw_glow(vign, Vector2(250, 470), 360, Color(Palette.GLOW, 0.22))
		var floor_pts := PackedVector2Array()
		for i in 25:
			var a := PI + PI * i / 24.0
			floor_pts.append(Vector2(260, 720) + Vector2(cos(a) * 300, sin(a) * 40))
		vign.draw_colored_polygon(floor_pts, Color(0, 0, 0, 0.25)))
	_desk.add_child(vign)
	_portrait = VNPortrait.new()
	_portrait.setup(cid, "neutral")
	_desk.add_child(_portrait)
	_portrait.stage_scale = 1.04
	_portrait.base_x = 30.0
	_portrait.position.x = 30.0
	_portrait.base_y = 720.0 + 20.0 - _portrait.size.y
	_portrait.set_focus("speaking", true)
	_portrait.modulate.a = 0.0
	_box = VNDialogueBox.new()
	_box.base_h = BOX.size.y
	_box.position = BOX.position
	_box.size = BOX.size
	# a long line: the paper grows upward
	_box.extra_changed.connect(func(extra: float):
		_box.position.y = BOX.position.y - extra
		_box.size.y = BOX.size.y + extra)
	_desk.add_child(_box)
	_build_card()
	var tw := create_tween().set_parallel(true)
	tw.tween_property(dim, "color:a", 0.62, 0.25)
	tw.tween_property(_portrait, "modulate:a", 1.0, 0.3)
	_card.modulate.a = 0.0
	_card.position.x += 60
	tw.tween_property(_card, "modulate:a", 1.0, 0.3).set_delay(0.08)
	tw.tween_property(_card, "position:x", _card.position.x - 60, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.08)
	_open.call_deferred()

# ---------------------------------------------------------------------------------------------
# card
# ---------------------------------------------------------------------------------------------
func _build_card() -> void:
	_card = PaperPanel.new()
	_card.look = "card"
	_card.padding = 20
	_card.position = Vector2(794, 94)
	_card.size = Vector2(474, 622)
	_card.custom_minimum_size = Vector2(474, 622)
	_desk.add_child(_card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_card.add_child(v)
	# header: who + traits
	var hrow := HBoxContainer.new()
	hrow.add_theme_constant_override("separation", 8)
	var ht := Palette.label("HAGGLING WITH %s" % BL.cname(cid).to_upper(), Palette.font_ui_black, 16, BL.ccolor(cid).darkened(0.1))
	ht.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hrow.add_child(ht)
	var help := BrassButton.make("?", "paper", 48, 44)
	help.custom_minimum_size = Vector2(48, 44)
	help.pressed.connect(func(): ConfirmDialog.ask("How haggling goes", HOWTO, "Got it", ""))
	hrow.add_child(help)
	v.add_child(hrow)
	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 6)
	chips.add_theme_constant_override("v_separation", 4)
	if BL.traits_known(cid):
		for t in BL.cdef(cid).get("traits", []):
			chips.add_child(_chip(str(BL.TRAITS[t].name), str(BL.TRAITS[t].icon)))
	else:
		chips.add_child(_chip("First visit — traits unknown", "info"))
	v.add_child(chips)
	# item row
	var irow := HBoxContainer.new()
	irow.add_theme_constant_override("separation", 12)
	# (a stack sold only as a set: the whole of it is on the table)
	var lot := BL.bundle(inst)
	var art: Control = BL.art(inst, 92) if lot.is_empty() else StackArt.fit(lot, 92)
	art.custom_minimum_size = Vector2(92, 92)
	irow.add_child(art)
	var ic := VBoxContainer.new()
	ic.add_theme_constant_override("separation", 0)
	var nm := Palette.label(ItemDB.display_name(inst) if lot.is_empty() else BL.ST.title(lot.map(func(i): return str(i.uid))), Palette.font_title_bold, 22, Palette.INK)
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nm.custom_minimum_size.x = 330
	ic.add_child(nm)
	var kv: Dictionary = BL.known_value(inst) if lot.is_empty() else BL.bundle_known(lot)
	ic.add_child(Palette.label("Your tag %s   ·   %s ≈ %s" % [Palette.money_str(int(neg.ask)), "Appraised" if str(kv.src) == "appraised" else "Guide", Palette.money_str(int(kv.value))], Palette.font_ui_semibold, 16, Palette.INK_SOFT))
	var paid := BL.paid_of(inst)
	if paid > 0:
		_paid_l = Palette.label("You paid %s" % Palette.money_str(paid), Palette.font_ui_bold, 17, Palette.INK_SOFT)
		ic.add_child(_paid_l)
	_read_l = Palette.label("", Palette.font_hand, 19, BL.ccolor(cid).darkened(0.3))
	_read_l.visible = false
	ic.add_child(_read_l)
	irow.add_child(ic)
	v.add_child(irow)
	# offer track
	_track = Control.new()
	_track.custom_minimum_size = Vector2(430, 112)
	_track.mouse_filter = Control.MOUSE_FILTER_STOP
	_track.draw.connect(_draw_track)
	_track.gui_input.connect(_track_input)
	v.add_child(_track)
	# counter stepper
	var crow := HBoxContainer.new()
	crow.alignment = BoxContainer.ALIGNMENT_CENTER
	crow.add_theme_constant_override("separation", 18)
	_minus = IconButton.make("minus", "", 58)
	_minus.show_caption = false
	_minus.pressed.connect(func(): _set_counter(counter - BL.step_for(counter)))
	_plus = IconButton.make("plus", "", 58)
	_plus.show_caption = false
	_plus.pressed.connect(func(): _set_counter(counter + BL.step_for(counter)))
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", -6)
	var cap := Palette.label("YOUR PRICE", Palette.font_ui_black, 16, Palette.ink(Palette.TEAL))
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(cap)
	_counter_l = Palette.label("$0", Palette.font_title_black, 40, Palette.ink(Palette.TEAL))
	_counter_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_counter_l.custom_minimum_size.x = 170
	cv.add_child(_counter_l)
	crow.add_child(_minus)
	crow.add_child(cv)
	crow.add_child(_plus)
	v.add_child(crow)
	_crow = crow
	# patience + mood
	var prow := HBoxContainer.new()
	prow.add_theme_constant_override("separation", 10)
	prow.add_child(Palette.label("PATIENCE", Palette.font_ui_black, 16, Palette.INK_SOFT))
	_pips = Control.new()
	_pips.custom_minimum_size = Vector2(170, 26)
	_pips.draw.connect(_draw_pips)
	prow.add_child(_pips)
	_mood_l = Palette.label("", Palette.font_title_italic, 19, Palette.INK)
	prow.add_child(_mood_l)
	v.add_child(prow)
	# tactics
	var trow := HBoxContainer.new()
	trow.add_theme_constant_override("separation", 4)
	# text-only moves with fitted widths (sum 422 + gaps = the card's inner 434), never clipped
	var tw_map := {"story": 98, "condition": 124, "rival": 84, "read": 116}
	var tl_map := {"story": "Its story", "condition": "Condition", "rival": "Rival", "read": "Read them"}
	for t in ["story", "condition", "rival", "read"]:
		var b := BrassButton.make(str(tl_map[t]), "paper", tw_map[t], 64)
		b.font_size = 16
		b.custom_minimum_size = Vector2(tw_map[t], 64)
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		b.pressed.connect(_on_tactic.bind(t))
		trow.add_child(b)
		_tactic_btns[t] = b
	v.add_child(trow)
	# actions
	var arow := HBoxContainer.new()
	arow.add_theme_constant_override("separation", 6)
	# fixed widths that add up to the card's inner width (434): the labels change ("Ask $1,250")
	# but the row never grows past the parchment
	_btn_walk = BrassButton.make("No deal", "danger", 108, 66)
	_btn_walk.font_size = 17
	_btn_walk.pressed.connect(_on_walk)
	_btn_counter = BrassButton.make("Counter", "teal", 154, 66)
	_btn_counter.font_size = 17
	_btn_counter.pressed.connect(_on_counter)
	_btn_accept = BrassButton.make("Accept", "money", 160, 66)
	_btn_accept.font_size = 17
	_btn_accept.pressed.connect(_on_accept)
	for b in [_btn_walk, _btn_counter, _btn_accept]:
		b.clip_text = true
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		arow.add_child(b)
	v.add_child(arow)
	_cont = BrassButton.make("Continue", "teal", 300, 68)
	_cont.icon_name = "play"
	_cont.visible = false
	_cont.pressed.connect(func(): _finish())
	v.add_child(_cont)

func _chip(t: String, icon: String) -> Control:
	var c := Control.new()
	var f: Font = Palette.font_ui_bold
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 38
	c.custom_minimum_size = Vector2(w, 28)
	c.draw.connect(func():
		Palette.draw_round_rect(c, Rect2(Vector2.ZERO, c.custom_minimum_size), 14, Color(BL.ccolor(cid), 0.16), Color(BL.ccolor(cid), 0.7), 1.5)
		PIcons.draw(c, icon, Vector2(15, 14), 15, BL.ccolor(cid).darkened(0.2))
		c.draw_string(f, Vector2(28, 20), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.INK))
	return c

# ---------------------------------------------------------------------------------------------
# offer track
# ---------------------------------------------------------------------------------------------
func _range() -> Vector2:
	var lo := float(mini(int(neg.offer), int(history[0].p) if not history.is_empty() else int(neg.offer))) * 0.85
	var hi := float(maxi(int(neg.ask), counter)) * 1.12
	if neg.has("read"):
		hi = maxf(hi, float(neg.read.hi) * 1.06)
	return Vector2(maxf(0.0, lo), maxf(hi, lo + 10.0))

func _x_of(p: float) -> float:
	var r := _range()
	return 22.0 + (p - r.x) / (r.y - r.x) * (_track.size.x - 44.0)

func _p_of(x: float) -> int:
	var r := _range()
	return int(round(r.x + (x - 22.0) / (_track.size.x - 44.0) * (r.y - r.x)))

func _draw_track() -> void:
	var t := _track
	var y := 68.0
	var x0 := 22.0
	var x1 := t.size.x - 22.0
	# ruler
	Palette.draw_round_rect(t, Rect2(x0 - 6, y - 8, x1 - x0 + 12, 16), 8, Palette.PAPER_DARK, Color(Palette.INK, 0.5), 1.5)
	# what reading them told you: a hatched band where their limit probably is
	if neg.has("read"):
		var bx0 := _x_of(float(neg.read.lo))
		var bx1 := _x_of(float(neg.read.hi))
		var bc := BL.ccolor(cid)
		t.draw_rect(Rect2(bx0, y - 14, bx1 - bx0, 28), Color(bc, 0.14))
		var hx := bx0
		while hx < bx1:
			t.draw_line(Vector2(hx, y + 14), Vector2(minf(hx + 10, bx1), y - 14), Color(bc, 0.35), 1.5)
			hx += 9.0
		t.draw_rect(Rect2(bx0, y - 14, bx1 - bx0, 28), Color(bc, 0.6), false, 1.5)
	# zone between their offer and your counter
	var xo := _x_of(float(neg.offer))
	var xc := _x_of(float(counter))
	if xc > xo:
		Palette.draw_round_rect(t, Rect2(xo, y - 6, xc - xo, 12), 6, Color(Palette.BRASS, 0.45))
	for i in 11:
		var xx := lerpf(x0, x1, i / 10.0)
		t.draw_line(Vector2(xx, y + 8), Vector2(xx, y + (14 if i % 5 == 0 else 11)), Color(Palette.INK, 0.4), 1.2)
	# history ticks
	for h in history:
		var hx := _x_of(float(h.p))
		t.draw_circle(Vector2(hx, y), 4, Color(Palette.TEAL if h.who == "you" else BL.ccolor(cid), 0.55))
	# your tag (manila flag)
	var xt := _x_of(float(neg.ask))
	t.draw_line(Vector2(xt, y - 8), Vector2(xt, y - 46), Palette.INK, 2)
	var tag_txt := "tag " + Palette.money_str(int(neg.ask))
	var tag_w := Palette.font_hand.get_string_size(tag_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 14
	# the flag sits above the counter handle's reach and flips left near the right end
	var tagr := Rect2(xt - 2, y - 66, tag_w, 22)
	if xt + tag_w > t.size.x:
		tagr.position.x = xt - tag_w + 2
	t.draw_colored_polygon(PackedVector2Array([tagr.position, tagr.position + Vector2(tagr.size.x, 0), tagr.end, tagr.position + Vector2(0, tagr.size.y)]), Palette.MANILA)
	t.draw_rect(tagr, Palette.INK, false, 1.5)
	t.draw_string(Palette.font_hand, tagr.position + Vector2(7, 18), tag_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Palette.INK)
	# their offer (pin in their colour, label below)
	var col := BL.ccolor(cid)
	t.draw_circle(Vector2(xo, y), 13, Palette.INK)
	t.draw_circle(Vector2(xo, y), 10.5, col)
	t.draw_circle(Vector2(xo - 3, y - 3), 3, Color(1, 1, 1, 0.6))
	var lab := "%s %s" % [BL.cname(cid), Palette.money_str(int(neg.offer))]
	var lw := Palette.font_ui_black.get_string_size(lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	var lx := clampf(xo - lw * 0.5, 0, t.size.x - lw)
	t.draw_string(Palette.font_ui_black, Vector2(lx, y + 34), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, col.darkened(0.2))
	# your counter handle
	if not _done and str(neg.state) == "open":
		t.draw_line(Vector2(xc, y - 22), Vector2(xc, y + 22), Palette.INK, 3)
		t.draw_circle(Vector2(xc, y - 26), 15, Palette.INK)
		t.draw_circle(Vector2(xc, y - 26), 12.5, Palette.TEAL)
		PIcons.draw(t, "tag", Vector2(xc, y - 26), 14, Palette.PAPER_LIGHT)
		if absf(xc - xo) > 70:
			t.draw_string(Palette.font_ui_black, Vector2(xc - 40, y + 34), "you", HORIZONTAL_ALIGNMENT_CENTER, 80, 16, Palette.ink(Palette.TEAL))

func _track_input(e: InputEvent) -> void:
	if busy or _done or str(neg.state) != "open":
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_dragging = e.pressed
		if e.pressed:
			_set_counter(_p_of(e.position.x), true)
	elif e is InputEventMouseMotion and _dragging:
		_set_counter(_p_of(e.position.x), true)

func _set_counter(p: int, from_drag := false) -> void:
	var lo := int(neg.offer) + 1
	p = clampi(p, lo, maxi(lo, int(round(neg.ask * 1.5))))
	if from_drag:
		var st := BL.step_for(p)
		p = maxi(lo, int(round(float(p) / st)) * st)
	counter = p
	_refresh()

func _draw_pips() -> void:
	var n := int(neg.max_patience)
	var have := int(neg.patience)
	for i in n:
		var c := Vector2(12 + i * 26, 13)
		var on := i < have
		_pips.draw_circle(c + Vector2(1, 2), 10, Color(Palette.INK, 0.2))
		_pips.draw_circle(c, 10, Palette.INK)
		_pips.draw_circle(c, 8, Palette.BRASS if on else Palette.PAPER_DARK)
		if on:
			_pips.draw_circle(c - Vector2(2.5, 2.5), 3, Palette.BRASS_LIGHT)

## "You paid $25": the deal on the table against what the piece cost you, in red when it loses money.
func _refresh_paid() -> void:
	if _paid_l == null:
		return
	var paid := BL.paid_of(inst)
	var on_table := int(neg.ask) if str(neg.state) == "instant" else int(neg.offer)
	var d := on_table - paid
	if d < 0:
		_paid_l.text = "You paid %s  ·  %s would LOSE %s" % [Palette.money_str(paid), Palette.money_str(on_table), Palette.money_str(-d)]
		_paid_l.add_theme_color_override("font_color", Palette.ink(Palette.DANGER))
	else:
		_paid_l.text = "You paid %s  ·  %s clears +%s" % [Palette.money_str(paid), Palette.money_str(on_table), Palette.money_str(d)]
		_paid_l.add_theme_color_override("font_color", Palette.ink(Palette.MONEY))

func _refresh() -> void:
	_refresh_paid()
	_counter_l.text = Palette.money_str(counter)
	_mood_l.text = BL.mood_word(float(neg.mood))
	var m := float(neg.mood)
	_mood_l.add_theme_color_override("font_color", Palette.ink(Palette.MONEY) if m >= 0.6 else (Palette.ink(Palette.BRASS_DARK) if m >= 0.35 else Palette.ink(Palette.DANGER)))
	var final := str(neg.state) == "final"
	var open := str(neg.state) == "open"
	_btn_accept.text = "Accept %s" % Palette.money_str(int(neg.offer))
	_btn_counter.text = "Ask %s" % Palette.money_str(counter)
	_btn_counter.visible = open
	_minus.disabled = busy or not open
	_plus.disabled = busy or not open
	for t in _tactic_btns:
		var b: BrassButton = _tactic_btns[t]
		var why := BL.tactic_available(neg, t, inst)
		b.disabled = busy or not open   # a move that's spent is dimmed, and a tap says why
		b.modulate.a = 0.5 if why != "" else 1.0
		b.visible = not final and str(neg.state) != "instant"
	_crow.visible = str(neg.state) != "instant" and not _done
	_btn_accept.disabled = busy or _done
	_btn_counter.disabled = busy or _done
	_btn_walk.disabled = busy or _done
	_track.queue_redraw()
	_pips.queue_redraw()

# ---------------------------------------------------------------------------------------------
# conversation
# ---------------------------------------------------------------------------------------------
func _say(who: String, text: String, expr: String = "") -> void:
	text = BL.emph(text)
	if who == cid:
		if expr != "" and expr != _portrait.expr:
			_portrait.set_expr(expr)
		_portrait.set_focus("speaking")
		_box.blip_pitch = 1.0 + float(abs(cid.hash()) % 5) * 0.08
		_box.show_line(BL.cname(cid), BL.ccolor(cid), text)
	elif who == "narr":
		# what you notice about them: narration, no speaker ribbon
		_portrait.set_focus("speaking")
		_box.blip_pitch = 0.8
		_box.show_line("", Palette.INK, "[i]%s[/i]" % text)
	else:
		_portrait.set_focus("dim")
		_box.blip_pitch = 0.9
		_box.show_line(Palette.cast_name("you"), Palette.cast_color("you"), text)
	if _box.typing:
		await _box.typing_finished
	# hold the line long enough to read (a tap anywhere on the scene moves on sooner)
	_tapped = false
	var hold := clampf(0.4 + 0.028 * float(_box.text_label.get_parsed_text().length()), 0.7, 2.2)
	var t0 := Time.get_ticks_msec()
	while not _tapped and float(Time.get_ticks_msec() - t0) < hold * 1000.0 and is_inside_tree():
		await get_tree().process_frame

func _subs(p: int) -> Dictionary:
	var s := BL.words_of(inst)
	s["price"] = Palette.money_str(p)
	return s

func _open() -> void:
	busy = true
	_refresh()
	# let the portrait, dim and card finish arriving before anyone speaks
	await get_tree().create_timer(0.45).timeout
	history.append({"who": "them", "p": int(neg.offer)})
	var notes: Array = neg.get("notes", [])
	var pick_expr := "smile" if float(neg.mood) >= 0.5 else "thinking"
	await _say(cid, BL.line(cid, "pick", rng, _subs(int(neg.offer))), pick_expr)
	if notes.has("memory"):
		var stories: Dictionary = BL.cdef(cid).get("stories", {})
		await _say(cid, str(stories.get(str(inst.id), stories.get("_default", ""))), "worried")
	if str(neg.state) == "instant":
		await _say(cid, "%s? I'll take it, no haggling." % Palette.money_str(int(neg.ask)), "laugh")
		_set_counter(int(neg.ask))
		_btn_counter.visible = false
		for t in _tactic_btns:
			_tactic_btns[t].visible = false
		_minus.visible = false
		_plus.visible = false
		busy = false
		_refresh()
		_btn_accept.text = "Sell it — %s" % Palette.money_str(int(neg.ask))
		return
	if float(neg.mood) < 0.3:
		await _say(cid, "Goodness, %s for this? Well..." % Palette.money_str(int(neg.ask)), "surprised")
	await _say(cid, BL.line(cid, "open", rng, _subs(int(neg.offer))), "thinking" if float(neg.mood) < 0.5 else "neutral")
	_set_counter(BL.round_offer(lerpf(float(neg.offer), float(neg.ask), 0.7)))
	busy = false
	_refresh()

func _on_counter() -> void:
	if busy or _done:
		return
	busy = true
	_refresh()
	history.append({"who": "you", "p": counter})
	var mine := ["Could you do %s?", "I'd need %s for it.", "How about %s?", "Meet me at %s?"]
	await _say("you", mine[rng.randi() % mine.size()] % Palette.money_str(counter))
	var res: Dictionary = BL.neg_counter(neg, counter, rng)
	match str(res.result):
		"accept":
			await _say(cid, BL.line(cid, "accept", rng, _subs(int(res.offer))), str(res.expr))
			_deal(int(res.offer))
			return
		"walk":
			_portrait.shake(0.8)
			var key := "insult" if str(res.get("key", "insult")) == "insult" else "walk"
			await _say(cid, BL.line(cid, key, rng, _subs(counter)), "annoyed")
			_end({"outcome": "walked", "price": 0})
			return
		"final":
			history.append({"who": "them", "p": int(res.offer)})
			await _say(cid, "That's it, I'm done going back and forth. %s — final offer." % Palette.money_str(int(res.offer)), str(res.expr))
		_:
			history.append({"who": "them", "p": int(res.offer)})
			await _say(cid, BL.line(cid, "counter", rng, _subs(int(res.offer))), str(res.expr))
			if str(res.get("tell", "")) != "":
				await _say("narr", str(res.tell))
			if counter <= int(neg.offer):
				_set_counter(int(neg.offer) + BL.step_for(int(neg.offer)))
	busy = false
	_refresh()

func _on_tactic(t: String) -> void:
	if busy or _done:
		return
	var why := BL.tactic_available(neg, t, inst)
	if why != "":
		busy = true
		_refresh()
		await _say("narr", "You've already tried that one." if why == "used" else "You don't know this piece's story, so there's nothing to tell.")
		busy = false
		_refresh()
		return
	busy = true
	_refresh()
	if t == "read":
		var rd: Dictionary = BL.neg_read(neg, inst, rng)
		_track.queue_redraw()
		_read_l.text = "Your read: they'd go to %s–%s" % [Palette.money_str(int(rd.lo)), Palette.money_str(int(rd.hi))]
		_read_l.visible = true
		await _say("narr", str(rd.tell))
		busy = false
		_refresh()
		return
	var res: Dictionary = BL.neg_tactic(neg, t, inst, rng)
	await _say("you", str(res.player))
	if bool(res.get("moved", false)) and str(res.get("first", "")) != "":
		# it lands: a beat, a wobble in the voice, then who it reminds them of
		_portrait.set_expr("surprised")
		await get_tree().create_timer(0.35).timeout
		await _say(cid, str(res.first), "worried")
	await _say(cid, str(res.reply), str(res.expr))
	if res.expr == "surprised":
		_portrait.hop(0.6)
	busy = false
	_refresh()

func _on_accept() -> void:
	if busy or _done:
		return
	busy = true
	_refresh()
	var p := int(neg.offer)
	if str(neg.state) == "instant":
		p = int(neg.ask)
		await _say("you", "It's all yours.")
	else:
		await _say("you", "Alright — %s it is." % Palette.money_str(p))
		await _say(cid, BL.line(cid, "accept", rng, _subs(p)), "smile")
	_deal(p)

func _on_walk() -> void:
	if busy or _done:
		return
	busy = true
	_refresh()
	await _say("you", "Sorry — I can't let it go for that.")
	await _say(cid, BL.line(cid, "walk", rng, _subs(int(neg.offer))), "worried" if float(neg.mood) > 0.4 else "annoyed")
	_end({"outcome": "declined", "price": 0})

func _deal(p: int) -> void:
	_portrait.set_expr("laugh" if p < int(neg.max) else "smile")
	PSfx.play("coin")
	_end({"outcome": "sold", "price": p})

func _end(r: Dictionary) -> void:
	_done = true
	busy = false
	_result = r
	for b in [_btn_accept, _btn_counter, _btn_walk, _minus, _plus]:
		b.visible = false
	for t in _tactic_btns:
		_tactic_btns[t].visible = false
	_cont.visible = true
	_crow.visible = false
	if r.outcome == "sold":
		_refresh_paid()
	_cont.text = "Wrap it up · %s" % Palette.money_str(int(r.price)) if r.outcome == "sold" else "Let them go"
	_track.queue_redraw()
	_pips.queue_redraw()
	_mood_l.text = "Sold!" if r.outcome == "sold" else ("Offended" if r.outcome == "walked" else "No sale")

func _finish() -> void:
	if not _done or _finishing:
		return
	_finishing = true
	var tw := create_tween().set_parallel(true)
	for c in _root.get_children():
		tw.tween_property(c, "modulate:a", 0.0, 0.2)
	await tw.finished
	finished.emit(_result)
	queue_free()
