extends Control
## Checkout at Marisol's table (P5): a real back-and-forth over your basket. Marisol stands on the left
## (portrait with live expressions and a speech bubble), the basket, her price, her patience and your offer
## on the right. Every counter-offer costs patience; lowballs insult her and cost more; family pieces have
## a high floor she won't go under; bundles of 3+ get a little off. silver_tongue gives you more room and
## more patience. When patience runs out she names a last price: pay it or walk.
##   setup(entries)   then await finished -> {outcome: "bought"|"walked", paid:int, entries:[...], left:[...]}

signal finished(result: Dictionary)

const EData := preload("res://scenes/venues/estate/estate_data.gd")
const Bubble := preload("res://scenes/venues/auction/bubble.gd")

var entries: Array = []
var rng := RandomNumberGenerator.new()
var tags_total := 0
var floor_total := 0
var ask := 0
var offer := 0
var patience := 4
var max_patience := 4
var insulted := false
var offers_made := 0
var state := "open"            # open | final | done
var history: Array = []
var _portrait: VNPortrait
var _bubble
var _items_row: HBoxContainer
var _ask_l: Label
var _ask_old: Label
var _offer_l: Label
var _ladder: Control
var _chips: HBoxContainer
var _leave_panel: Control
var _leave_offered := false
var left_with_family: Array = []
var _leave_amt := 0
var _leave_first := 0          # what she first asked for the rest,
var _leave_from := 0           # when everything cost this
var _leave_l: Label
var _leave_btn: BrassButton
var _offer_btn: BrassButton
var _pay_btn: BrassButton
var _walk_btn: BrassButton
var _minus: IconButton
var _plus: IconButton
var _pat: Control
var _log: RichTextLabel
var _bundle_l: Label
var _tags_l: Label
var _shake := 0.0
## Marisol and the checkout card on a 1280x720 board that stays in the middle of any screen.
var desk: Control

func setup(list: Array) -> void:
	entries = list.duplicate()
	rng.seed = GameState.day * 13 + entries.size()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_to_group("chat_quiet")
	max_patience = 4 + (1 if GameState.has_perk("silver_tongue") else 0) + (1 if int(GameState.relationships.get("marisol", 0)) >= 5 else 0) + int(GameState.bonus("haggle_patience"))
	patience = max_patience
	var bg := TextureRect.new()
	bg.texture = load("res://art/backgrounds/estate_house.svg")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.modulate = Color(0.72, 0.66, 0.62)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var wash := ColorRect.new()
	wash.color = Color(Palette.NIGHT, 0.35)
	wash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(wash)
	desk = Control.new()
	desk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(desk)
	ScreenFit.centre(desk, true)
	_portrait = VNPortrait.new()
	_portrait.setup("marisol", "smile")
	desk.add_child(_portrait)
	_portrait.stage_scale = 1.02
	_portrait.position.x = 10
	_portrait.base_y = 720.0 + 40.0 - _portrait.size.y
	_portrait.set_focus("speaking", true)
	_build_card()
	_bubble = Bubble.new()
	_bubble.max_w = 250
	_bubble.font_size = 20
	_bubble.speed = 120.0
	desk.add_child(_bubble)
	_recalc(true)
	_say(EData.line(rng, "open"), "smile")
	if _has_attached():
		await get_tree().create_timer(2.6).timeout
		if state == "open" and offers_made == 0:
			_say(_attached_line(), "thinking")

func _first_attached() -> Dictionary:
	for e in entries:
		if bool(e.attached):
			return e
	return {}

func _piece_name(e: Dictionary) -> String:
	return ItemDB.display_name(e.inst)

## Marisol names the family piece she's guarding, and why.
func _attached_line() -> String:
	var e := _first_attached()
	if e.is_empty():
		return ""
	var ln := EData.line(rng, "attached")
	return ln.replace("{piece}", _piece_name(e)).replace("{story}", "%s loved it." % str(e.get("who", "The family")))

func _has_attached() -> bool:
	for e in entries:
		if bool(e.attached):
			return true
	return false

func _recalc(reset_ask: bool) -> void:
	tags_total = 0
	var fl := 0
	for e in entries:
		tags_total += int(e.price)
		fl += EData.item_floor(e)
	floor_total = EData.basket_floor(entries)
	if reset_ask:
		ask = _nice(EData.basket_ask(entries))
		offer = _clamp_offer(_nice(ask * 0.75))
	_refresh()

func _step() -> int:
	if ask < 60:
		return 1
	if ask < 200:
		return 5
	if ask < 1000:
		return 10
	return 25

func _nice(v: float) -> int:
	var st := _step()
	return int(maxf(1.0, round(v / st) * st))

func _clamp_offer(v: int) -> int:
	var lo := maxi(1, int(ask * 0.3))
	return clampi(v, lo, mini(ask, GameState.money))

# ------------------------------------------------------------------------------------------- build
func _build_card() -> void:
	var card := PaperPanel.new()
	card.look = "card"
	card.padding = 18
	card.seed = 64
	card.position = Vector2(520, 92)
	card.custom_minimum_size = Vector2(744, 620)
	card.size = card.custom_minimum_size
	desk.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	card.add_child(v)
	v.add_child(Palette.label("CHECKOUT · MARISOL'S TABLE", Palette.font_ui_black, 16, Palette.ink(Palette.ROSE)))
	_items_row = HBoxContainer.new()
	_items_row.add_theme_constant_override("separation", 8)
	_items_row.custom_minimum_size = Vector2(0, 112)
	v.add_child(_items_row)
	_fill_items()
	var tl := HBoxContainer.new()
	v.add_child(tl)
	_tags_l = Palette.label("", Palette.font_ui_bold, 17, Palette.INK_SOFT)
	_tags_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tl.add_child(_tags_l)
	_bundle_l = Palette.label("", Palette.font_ui_black, 16, Palette.SAGE.darkened(0.35))
	_ladder = Control.new()
	_ladder.custom_minimum_size = Vector2(372, 34)
	_ladder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ladder.draw.connect(_draw_ladder)
	tl.add_child(_ladder)
	v.add_child(_rule())
	# her price + patience
	var mid := HBoxContainer.new()
	mid.add_theme_constant_override("separation", 20)
	v.add_child(mid)
	var pc := VBoxContainer.new()
	pc.add_theme_constant_override("separation", -4)
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_child(pc)
	pc.add_child(Palette.label("MARISOL'S PRICE", Palette.font_ui_black, 16, Palette.INK_SOFT))
	var ph := HBoxContainer.new()
	ph.add_theme_constant_override("separation", 12)
	pc.add_child(ph)
	_ask_l = Palette.label("", Palette.font_title_bold, 44, Palette.INK)
	ph.add_child(_ask_l)
	_ask_old = Palette.label("", Palette.font_hand, 26, Palette.INK_SOFT)
	_ask_old.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ph.add_child(_ask_old)
	_pat = Control.new()
	_pat.custom_minimum_size = Vector2(270, 62)
	_pat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pat.draw.connect(_draw_patience)
	mid.add_child(_pat)
	v.add_child(_rule())
	# your offer
	var orow := HBoxContainer.new()
	orow.alignment = BoxContainer.ALIGNMENT_CENTER
	orow.add_theme_constant_override("separation", 18)
	v.add_child(orow)
	_minus = IconButton.make("minus", "Less", 58)
	_minus.pressed.connect(func(): _nudge(-1))
	orow.add_child(_minus)
	var ov := VBoxContainer.new()
	ov.add_theme_constant_override("separation", -6)
	orow.add_child(ov)
	var yo := Palette.label("YOUR OFFER", Palette.font_ui_black, 16, Palette.ink(Palette.TEAL))
	yo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ov.add_child(yo)
	_offer_l = Palette.label("", Palette.font_title_bold, 50, Palette.TEAL.darkened(0.1))
	_offer_l.custom_minimum_size = Vector2(220, 0)
	_offer_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ov.add_child(_offer_l)
	_plus = IconButton.make("plus", "More", 58)
	_plus.pressed.connect(func(): _nudge(1))
	orow.add_child(_plus)
	# say it like a person: quick lines that set the number and make the offer in one tap
	_chips = HBoxContainer.new()
	_chips.alignment = BoxContainer.ALIGNMENT_CENTER
	_chips.add_theme_constant_override("separation", 10)
	v.add_child(_chips)
	for ch in [["\"Round it down?\"", 0.9], ["\"Bundle me?\"", 0.8], ["\"Cheeky offer\"", 0.58]]:
		var b := BrassButton.make(str(ch[0]), "paper", 200, 64)
		b.font_size = 18
		var f: float = ch[1]
		var said: String = ch[0]
		b.pressed.connect(func(): _say_offer(said, f))
		_chips.add_child(b)
	_log = RichTextLabel.new()
	_log.bbcode_enabled = true
	_log.fit_content = true
	_log.scroll_active = false
	_log.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_log.add_theme_font_override("normal_font", Palette.font_body_italic)
	_log.add_theme_font_size_override("normal_font_size", 16)
	_log.add_theme_color_override("default_color", Palette.INK_SOFT)
	_log.custom_minimum_size = Vector2(690, 24)
	v.add_child(_log)
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(sp)
	var brow := HBoxContainer.new()
	brow.alignment = BoxContainer.ALIGNMENT_CENTER
	brow.add_theme_constant_override("separation", 14)
	v.add_child(brow)
	_walk_btn = BrassButton.make("Walk away", "rose", 190, 72)
	_walk_btn.pressed.connect(_on_walk)
	brow.add_child(_walk_btn)
	_pay_btn = BrassButton.make("Pay", "money", 230, 72)
	_pay_btn.icon_name = "coin"
	_pay_btn.pressed.connect(_on_pay)
	brow.add_child(_pay_btn)
	_offer_btn = BrassButton.make("Offer", "teal", 230, 72)
	_offer_btn.icon_name = "speech"
	_offer_btn.pressed.connect(_on_offer)
	brow.add_child(_offer_btn)

func _rule() -> Control:
	var r := Control.new()
	r.custom_minimum_size = Vector2(0, 8)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.draw.connect(func(): r.draw_line(Vector2(0, 4), Vector2(r.size.x, 4), Color(Palette.BRASS_DARK, 0.5), 1.5))
	return r

func _fill_items() -> void:
	for c in _items_row.get_children():
		c.queue_free()
	var n := entries.size()
	var show_hint := n <= 4
	var cw := clampf((696.0 - (130.0 if show_hint else 0.0)) / maxf(1.0, n) - 8.0, 60.0, 104.0)
	var ai := minf(cw - 16.0, 80.0)
	for e in entries:
		var cell := Control.new()
		cell.custom_minimum_size = Vector2(cw, 112)
		cell.mouse_filter = Control.MOUSE_FILTER_STOP
		var ee: Dictionary = e
		cell.gui_input.connect(func(ev):
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				_put_back(ee))
		cell.draw.connect(func():
			Palette.draw_round_rect(cell, Rect2(2, 2, cw - 4, 92), 8, Palette.PAPER_LIGHT, Color(Palette.INK, 0.25), 1)
			var ps := Palette.money_str(int(ee.price))
			var w := Palette.font_hand.get_string_size(ps, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
			cell.draw_string(Palette.font_hand, Vector2(cw * 0.5 - w * 0.5, 110), ps, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Palette.INK)
			if bool(ee.attached):
				# family piece: a little heart badge
				var c := Vector2(cw - 14, 14)
				cell.draw_circle(c, 12, Palette.ROSE)
				cell.draw_arc(c, 12, 0, TAU, 16, Palette.INK, 1.5)
				cell.draw_circle(c + Vector2(-3, -1), 3.4, Palette.PAPER)
				cell.draw_circle(c + Vector2(3, -1), 3.4, Palette.PAPER)
				cell.draw_colored_polygon(PackedVector2Array([c + Vector2(-6.2, 0), c + Vector2(6.2, 0), c + Vector2(0, 6.5)]), Palette.PAPER))
		var art := ItemDB.make_art(e.inst, 128)
		cell.add_child(art)
		art.custom_minimum_size = Vector2.ZERO
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art.position = Vector2((cw - ai) * 0.5, 6 + (84.0 - ai) * 0.5)
		art.size = Vector2(ai, ai)
		art.set_deferred("size", Vector2(ai, ai))
		_items_row.add_child(cell)
	if show_hint and n > 0:
		var hint := Palette.label("Tap a piece\nto put it back", Palette.font_hand, 18, Palette.INK_SOFT)
		hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_items_row.add_child(hint)

func _put_back(e: Dictionary) -> void:
	if state != "open" or offers_made > 0:
		Toast.show_toast("You're mid-haggle. Settle first.", "info")
		return
	if entries.size() <= 1:
		Toast.show_toast("That's your last piece. Walk away instead?", "info")
		return
	entries.erase(e)
	e.state = "free"
	_fill_items()
	_recalc(true)
	_say("Back on the table it goes. No harm done.", "smile")

# ------------------------------------------------------------------------------------------- actions
func _nudge(d: int) -> void:
	offer = _clamp_offer(offer + d * _step())
	_refresh()

func _say_offer(said: String, f: float) -> void:
	if state != "open":
		return
	offer = _clamp_offer(_nice(ask * f))
	history.append("you: %s" % said.replace("\"", ""))
	_refresh()
	_on_offer()

func set_offer(v: int) -> void:
	offer = _clamp_offer(v)
	_refresh()

func _on_offer() -> void:
	if state != "open":
		return
	offers_made += 1
	var o := offer
	history.append("You offered [b]%s[/b]" % Palette.money_str(o))
	if o >= ask:
		_accept(mini(o, ask))
		return
	if o < int(floor_total * 0.75):
		insulted = true
		patience -= 2
		_shake = 1.0
		var ln := EData.line(rng, "insult")
		if _has_attached() and rng.randf() < 0.6:
			ln = _attached_line()
		_say(ln, "annoyed")
		_portrait.shake(0.6)
		history.append("she bristled")
		if patience <= 0:
			_final()
		_refresh()
		return
	var mid := (floor_total + ask) * 0.5
	if o >= floor_total and (o >= mid or patience <= 1):
		_accept(o)
		return
	var old := ask
	var na := maxi(floor_total, _nice((ask + o) * 0.5 + _step()))
	if na >= ask:
		na = maxi(floor_total, ask - _step())
	ask = na
	patience -= 1
	_ask_old.text = Palette.money_str(old)
	history.append("she came down to [b]%s[/b]" % Palette.money_str(ask))
	if patience <= 0:
		_final()
	elif ask <= floor_total:
		_say(EData.line(rng, "close", ask), "thinking")
	else:
		var kind := "bundle" if entries.size() >= 3 and offers_made == 1 else "counter"
		var ln := EData.line(rng, kind, ask)
		if kind == "bundle":
			ln += " " + EData.line(rng, "counter", ask)
		_say(ln, "smile" if patience > 2 else "worried")
	offer = _clamp_offer(offer)
	_maybe_offer_leave()
	_refresh()

func _non_attached() -> Array:
	var out: Array = []
	for e in entries:
		if not bool(e.attached):
			out.append(e)
	return out

## The family pieces in the basket: all of them go back in "leave it", so all are named.
func _family() -> Array:
	return entries.filter(func(e): return bool(e.attached))

## "the Brass Bell", "the Brass Bell and the Sunburst Clock", "the A, the B and the C"
func _family_names() -> String:
	var names: Array = _family().map(func(e): return "the " + _piece_name(e))
	var last: String = names.pop_back()
	return last if names.is_empty() else ", ".join(names) + " and " + last

## With family pieces in the basket, Marisol offers a way out: leave those, take the rest cheaper.
func _maybe_offer_leave() -> void:
	if not _has_attached() or state == "done":
		return
	var rest := _non_attached()
	if rest.is_empty():
		return
	if not _leave_offered:
		_leave_first = _nice(EData.basket_ask(rest) * 0.88)
		_leave_from = ask
	# it follows her price for everything down, and is always a step below it
	_leave_amt = maxi(EData.basket_floor(rest), _nice(float(_leave_first) * ask / _leave_from))
	_leave_amt = maxi(1, mini(_leave_amt, mini(ask - _step(), _sum_tags(rest))))   # (nor above their tags)
	if _leave_offered:
		_word_leave_panel(rest)
		return
	_leave_offered = true
	var ln: String = EData.LINES.leave[rng.randi() % EData.LINES.leave.size()]
	if _family().size() > 1:
		ln = ln.replace("stays with me", "stay with me")
	ln = ln.replace("the {piece}", _family_names()).replace("{n}", str(rest.size())).replace("{amt}", Palette.money_str(_leave_amt))
	_say(ln, "smile")
	history.append("she offered the rest for [b]%s[/b]" % Palette.money_str(_leave_amt))
	_build_leave_panel(rest)

func _build_leave_panel(rest: Array) -> void:
	var pn := PaperPanel.new()
	pn.look = "card"
	pn.padding = 14
	pn.seed = 71
	pn.position = Vector2(22, 506)
	pn.custom_minimum_size = Vector2(480, 196)
	pn.size = pn.custom_minimum_size
	pn.resized.connect(func(): pn.position.y = 702.0 - pn.size.y)   # a long list of names: it grows upward
	desk.add_child(pn)
	_leave_panel = pn
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	pn.add_child(v)
	v.add_child(Palette.label("MARISOL'S COUNTER", Palette.font_ui_black, 16, Palette.ink(Palette.ROSE)))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	v.add_child(h)
	var hold := Control.new()
	hold.custom_minimum_size = Vector2(74, 74)
	hold.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fam := _family()
	var side := ceili(sqrt(fam.size()))   # one picture, or two or three to a row
	var px := 70.0 / side
	for i in fam.size():
		var art := ItemDB.make_art(fam[i].inst, 128)
		hold.add_child(art)
		art.custom_minimum_size = Vector2.ZERO
		art.position = Vector2(i % side, i / side + (side - ceilf(float(fam.size()) / side)) * 0.5) * px
		art.size = Vector2(px, px)
		art.set_deferred("size", Vector2(px, px))
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hold.draw.connect(func():
		Palette.draw_round_rect(hold, Rect2(0, 0, 74, 74), 8, Palette.PAPER, Color(Palette.INK, 0.3), 1)
		if side == 1:
			hold.draw_circle(Vector2(62, 12), 11, Palette.ROSE)
			hold.draw_string(Palette.font_ui_black, Vector2(56, 18), "♥", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.PAPER_LIGHT))
	h.add_child(hold)
	_leave_l = Palette.label("", Palette.font_body, 18 if fam.size() < 4 else 16, Palette.INK)
	_leave_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_leave_l.custom_minimum_size = Vector2(360, 0)
	h.add_child(_leave_l)
	_leave_btn = BrassButton.make("", "money", 440, 66)
	_leave_btn.icon_name = "coin"
	_leave_btn.pressed.connect(func(): take_leave_deal())
	v.add_child(_leave_btn)
	_word_leave_panel(rest)
	pn.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(pn, "modulate:a", 1.0, 0.3)

func _word_leave_panel(rest: Array) -> void:
	_leave_l.text = "Leave %s with the family.\nTake the other %d for %s (tags %s)." % [_family_names(), rest.size(), Palette.money_str(_leave_amt), Palette.money_str(_sum_tags(rest))]
	_leave_btn.text = "Deal: leave %s · %s" % ["it" if _family().size() == 1 else "them", Palette.money_str(_leave_amt)]

func _sum_tags(list: Array) -> int:
	var t := 0
	for e in list:
		t += int(e.price)
	return t

func take_leave_deal() -> void:
	if state == "done" or _leave_amt <= 0:
		return
	if _leave_amt > GameState.money:
		Toast.show_toast("Not enough cash for %s." % Palette.money_str(_leave_amt), "bad")
		return
	for e in entries.duplicate():
		if bool(e.attached):
			entries.erase(e)
			e.state = "free"
			left_with_family.append(e)
	_fill_items()
	_accept(_leave_amt)

func _final() -> void:
	state = "final"
	patience = 0
	_say(EData.line(rng, "final", ask), "annoyed" if insulted else "thinking")
	_refresh()

func _on_pay() -> void:
	if state == "done":
		return
	if ask > GameState.money:
		Toast.show_toast("Not enough cash for %s." % Palette.money_str(ask), "bad")
		return
	_accept(ask)

func _accept(price: int) -> void:
	state = "done"
	if _leave_panel:
		_leave_panel.visible = false
	var full := price >= int(tags_total * 0.95)
	_say(EData.line(rng, "accept_full" if full else "accept"), "laugh" if full else "smile")
	_portrait.hop(0.6)
	history.append("[b]deal at %s[/b]" % Palette.money_str(price))
	PSfx.play("coin")
	_refresh()
	if full:
		GameState.add_rel("marisol", 1, "paid her asking price", "shop")
	elif insulted:
		GameState.add_rel("marisol", -1, "a lowball offer stung", "shop")
	await get_tree().create_timer(2.4).timeout
	finished.emit({"outcome": "bought", "paid": price, "entries": entries, "left": left_with_family})

func _on_walk() -> void:
	if state == "done":
		return
	state = "done"
	_say(EData.line(rng, "walk"), "worried")
	_refresh()
	for e in entries:
		e.state = "free"
	await get_tree().create_timer(1.8).timeout
	finished.emit({"outcome": "walked", "paid": 0, "entries": []})

func _say(t: String, e := "") -> void:
	if e != "":
		_portrait.set_expr(e)
	_bubble.say(t, Vector2(286, 262), 99.0, "down_left", Palette.cast_color("marisol"))

# ------------------------------------------------------------------------------------------- refresh
func _refresh(move_slider := true) -> void:
	if _ask_l == null:
		return
	_tags_l.text = "%d piece%s · tags add up to %s" % [entries.size(), "" if entries.size() == 1 else "s", Palette.money_str(tags_total)]
	var nfam := entries.size() - _non_attached().size()
	if nfam > 0:
		_tags_l.text = "%d piece%s · tags %s · ♥ %d at tag" % [entries.size(), "" if entries.size() == 1 else "s", Palette.money_str(tags_total), nfam]
	_ladder.queue_redraw()
	_ask_l.text = Palette.money_str(ask)
	if offers_made == 0:
		_ask_old.text = Palette.money_str(tags_total) if ask < tags_total else ""
	_offer_l.text = Palette.money_str(offer)
	var open := state == "open"
	_offer_btn.text = "Offer %s" % Palette.money_str(offer)
	for b in _chips.get_children():
		(b as BrassButton).disabled = not open
	_offer_btn.disabled = not open
	_minus.disabled = not open
	_plus.disabled = not open
	_pay_btn.text = "Pay %s" % Palette.money_str(ask)
	_pay_btn.disabled = state == "done" or ask > GameState.money
	_walk_btn.disabled = state == "done"
	var log_t := ""
	var start := maxi(0, history.size() - 3)
	for i in range(start, history.size()):
		log_t += ("" if i == start else "  ·  ") + str(history[i])
	_log.text = log_t
	_pat.queue_redraw()

func _process(delta: float) -> void:
	_shake = maxf(0.0, _shake - delta * 2.0)

func _draw_patience() -> void:
	var c := _pat
	c.draw_string(Palette.font_ui_black, Vector2(0, 14), "HER PATIENCE", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.INK_SOFT)
	c.draw_set_transform(Vector2(0, -6), 0, Vector2.ONE)
	var words := ["Done", "Thin", "Wearing", "Patient", "Warm", "Sunny", "Sunny"]
	var frac := float(patience) / maxf(1.0, max_patience)
	var col := Palette.SAGE.lerp(Palette.DANGER, 1.0 - frac) if frac < 0.99 else Palette.SAGE
	for i in max_patience:
		var p := Vector2(16 + i * 40, 46)
		var on := i < patience
		# little teacups: full when she's patient, tipped over when spent
		var cup := Rect2(p - Vector2(13, 10), Vector2(26, 20))
		if on:
			c.draw_rect(cup, col)
		else:
			c.draw_rect(cup, Color(Palette.INK, 0.1))
		c.draw_rect(cup, Palette.INK, false, 2.0)
		c.draw_arc(p + Vector2(15, 0), 6, -PI * 0.5, PI * 0.5, 10, Palette.INK, 2.0)
		c.draw_line(p + Vector2(-17, 12), p + Vector2(17, 12), Palette.INK, 2.0)
		if on:
			c.draw_line(p + Vector2(-8, -6), p + Vector2(8, -6), Color(1, 1, 1, 0.4), 2.0)
	var w: String = words[clampi(patience, 0, words.size() - 1)]
	c.draw_string(Palette.font_hand, Vector2(16 + max_patience * 40, 56), w, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, col.darkened(0.2))
	c.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

## The bundle ladder: how much comes off for 2/4/6/8+ pieces (family pieces stay at their tag).
func _draw_ladder() -> void:
	var c := _ladder
	var n := _non_attached().size()
	c.draw_string(Palette.font_ui_black, Vector2(0, 22), "BUNDLE", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Palette.INK_SOFT)
	var steps: Array = EData.BUNDLE_STEPS
	var x := 66.0
	for i in steps.size():
		var need := int(steps[i][0])
		var nxt := int(steps[i + 1][0]) if i + 1 < steps.size() else 999
		var cur := n >= need and n < nxt
		var reached := n >= need
		var lab := "%s%d · %d%%" % ["" if i + 1 < steps.size() else "", need, int(round(float(steps[i][1]) * 100.0))]
		if i + 1 == steps.size():
			lab = "%d+ · %d%%" % [need, int(round(float(steps[i][1]) * 100.0))]
		var r := Rect2(x, 3, 72, 28)
		if cur:
			Palette.draw_round_rect(c, r.grow(2), 10, Palette.SAGE.darkened(0.2), Palette.INK, 2)
		elif reached:
			Palette.draw_round_rect(c, r, 10, Color(Palette.SAGE, 0.35), Color(Palette.INK, 0.3), 1)
		else:
			Palette.draw_round_rect(c, r, 10, Color(Palette.PAPER, 0.6), Color(Palette.INK, 0.25), 1)
		var fs := 15
		var w := Palette.font_ui_black.get_string_size(lab, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		c.draw_string(Palette.font_ui_black, Vector2(r.get_center().x - w * 0.5, 23), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Palette.PAPER_LIGHT if cur else Color(Palette.INK, 0.75 if reached else 0.45))
		x += 76.0
