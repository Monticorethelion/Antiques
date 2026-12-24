extends Control
## P6 Swapline pickup: the 45-minute drive, then a VN scene at the seller's place: a porch, a strip-mall
## parking lot or an apartment lobby (painted backgrounds in art/pickup/). The seller (an illustrated bust per
## personality, art/sellers/) stands at the left and reacts; the piece waits on a bench / in the open trunk at the
## right; choices are VN paper cards in the middle column so they never cover either.
## Look it over before paying (swap_inspect.gd): tap the brass rings to check surface, mark, base and joints,
## compare the listing photo with reality, then Pay / Ask for less (citing what you found) / Walk away.
## Or the seller never shows.
##   var p := Pickup.new(); p.setup(listing, chat); add_child(p); var res: Dictionary = await p.finished
##   res = {outcome: "bought"|"walked"|"noshow", paid:int, found:Array[String] (verdicts)}

signal finished(result: Dictionary)
signal _advance()
signal _chosen(i: int)

const Kit := preload("res://scenes/venues/thrift/p6_kit.gd")
const SData := preload("res://scenes/venues/online/swap_data.gd")
const Bust := preload("res://scenes/venues/online/seller_bust.gd")
const ItemNode := preload("res://scenes/venues/thrift/p6_item.gd")
const Inspect := preload("res://scenes/venues/online/swap_inspect.gd")
const Bubble := preload("res://scenes/venues/thrift/p6_bubble.gd")

## Where the piece stands in each place (bottom-centre on the surface) and how big it may be.
const STAND := {"porch": Vector2(1006, 476), "lot": Vector2(978, 466), "lobby": Vector2(1006, 480)}
const BUST_POS := Vector2(-14, 118)

var listing: Dictionary = {}
var chat: Dictionary = {}
var rng := RandomNumberGenerator.new()
var kind := "porch"
var _bg: TextureRect
## The seller, the talk and the inspection on a 1280x720 board that stays at the bottom middle of any screen.
var _desk: Control
var _bust: Control
var _item: Control
var _box: Control
var _name := ""
var _name_col := Palette.INK
var _text: RichTextLabel
var _typing: Tween
var _choices: VBoxContainer
var _bubble: Control
var _waiting := false
var _t := 0.0
var _top: TopBar
var _ins: Control
var price := 0
var _found: Array = []
var _asked := false   # money off is asked for once, however often you look it over

func setup(l: Dictionary, c: Dictionary) -> void:
	listing = l
	chat = c
	kind = str(l.get("place_kind", "porch"))
	if not STAND.has(kind):
		kind = "porch"
	rng.seed = hash(str(l.id)) + GameState.minute

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_to_group("chat_quiet")
	var bgk := "lot_empty" if kind == "lot" else kind
	_bg = Kit.bg(SData.PICKUP_BG % bgk)
	add_child(_bg)
	_item = ItemNode.new()
	var id := str(listing.inst.id)
	var big := str(ItemDB.get_def(id).get("size", "m")) == "l"
	var px := Kit.fit_px(id, 280 if big else 220, 250 if big else 190)
	_item.setup(listing.inst, px, false)
	_item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_item.visible = false
	add_child(_item)
	resized.connect(_stand)
	_stand()
	_desk = Control.new()
	_desk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_desk)
	ScreenFit.centre(_desk, true)
	_bust = Bust.new()
	_bust.setup(listing.seller, str(listing.persona))
	_bust.position = BUST_POS + Vector2(-460, 0)
	_bust.modulate.a = 0.0
	_desk.add_child(_bust)
	_build_box()
	_choices = VBoxContainer.new()
	_choices.add_theme_constant_override("separation", 10)
	_choices.alignment = BoxContainer.ALIGNMENT_END
	_choices.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_choices.position = Vector2(404, 120)
	_choices.size = Vector2(470, 420)
	_desk.add_child(_choices)
	_bubble = Bubble.new()
	_bubble.max_w = 300.0
	_desk.add_child(_bubble)
	_top = TopBar.new()
	_top.title = ""
	add_child(_top)
	price = int(chat.agreed)
	_run()

## The piece stands on the bench (or in the open boot) wherever the picture has it. A tall screen cuts the bench off
## at the side, so there it stands nearer.
func _stand() -> void:
	var at := ScreenFit.on_art(STAND[kind], size)
	at.x = minf(at.x, size.x - _item.visible_rect().size.x * 0.5 - 12.0)
	_item.place(at)

func _process(delta: float) -> void:
	_t = PatinaSettings.loop_time(_t + delta)
	if _waiting:
		_box.queue_redraw()

# ------------------------------------------------------------------------------------------ flow
func _run() -> void:
	await get_tree().create_timer(0.5).timeout
	GameState.advance_time(SData.PICKUP_MIN)
	_top.refresh()
	await say("", "Forty-five minutes later you pull up at %s. %s." % [str(listing.place), Palette.time_str(GameState.minute)])
	var shows := SData.shows_up(listing, chat, rng)
	if not shows:
		await say("", "Nobody's here. You message \"Here! Grey car out front.\" It sits on *Delivered*.")
		var c := await choose(["Wait 15 more minutes", "Give up and head back"])
		if c == 0:
			GameState.advance_time(15)
			_top.refresh()
			if str(listing.persona) == "flaky" and rng.randf() < 0.5:
				await say("", "A door bangs somewhere. Someone wanders over, yawning.")
				shows = true
		if not shows:
			if int(chat.deposit) > 0:
				await say("", "You refresh the app. The listing is gone. So is the account. So is your $%d deposit." % int(chat.deposit))
				Toast.show_toast("Scammed out of a $%d deposit." % int(chat.deposit), "bad")
			elif str(listing.persona) == "scammer":
				await say("", "Your phone buzzes: \"sorry someone else sent deposit first. better luck next time!!\"")
			else:
				await say("", "Your phone buzzes: \"omg sorry!! forgot i sold it this morning lol\"")
			finished.emit({"outcome": "noshow", "paid": 0, "found": []})
			return
	# the seller arrives (in the lot: their hatchback pulls in)
	if kind == "lot":
		var nb := Kit.bg(SData.PICKUP_BG % "lot")
		nb.modulate.a = 0.0
		add_child(nb)
		move_child(nb, _bg.get_index() + 1)
		var tb := create_tween()
		tb.tween_property(nb, "modulate:a", 1.0, 0.35)
		await tb.finished
		_bg.queue_free()
		_bg = nb
	_item.visible = true
	_item.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_bust, "position", BUST_POS, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_bust, "modulate:a", 1.0, 0.3)
	tw.tween_property(_item, "modulate:a", 1.0, 0.4)
	_name = str(listing.seller.name)
	_name_col = Color(str(listing.seller.color))
	var hello: Array = SData.PICKUP_HELLO[listing.persona]
	await say(_name, hello[0], hello[1])
	while true:
		var opts: Array = ["Look it over first", _pay_label(), "Walk away"]
		var pick := await choose(opts)
		if pick == 0:
			var res: String = await _inspect()
			if res == "pay":
				if await _pay():
					return
			elif res == "walk":
				await _walk()
				return
		elif pick == 1:
			if await _pay():
				return
		else:
			await _walk()
			return

func _pay_label() -> String:
	var due := maxi(0, price - int(chat.deposit))
	return ("Pay %s" % Palette.money_str(due)) if int(chat.deposit) == 0 else ("Pay the rest (%s)" % Palette.money_str(due))

func _pay() -> bool:
	var due := maxi(0, price - int(chat.deposit))
	if GameState.money < due:
		await say("", "You don't have $%d on you." % due)
		return false
	GameState.spend(due, "Swapline: " + str(ItemDB.get_def(str(listing.inst.id)).get("name", "")))
	listing.inst["paid"] = price
	listing.inst["source"] = "online"
	listing.inst["ask_price"] = 0
	GameState.add_item(listing.inst)
	ItemDB.record_price(str(listing.inst.id), price, "online")
	# with the money, not after the goodbye: the app can be closed in between
	chat.status = "done"
	chat.agreed = price
	(chat.msgs as Array).append({"from": "sys", "text": "Picked up · paid $%d" % price})
	PSfx.play("coin", 1.0, -4.0)
	_top.refresh()
	var bye: Array = SData.PICKUP_BYE[listing.persona]
	await say(_name, bye[0], bye[1])
	finished.emit({"outcome": "bought", "paid": price, "found": _found})
	return true

func _walk() -> void:
	var lines := {"clueless": "oh. ok. guess ill keep it in the garage another year", "savvy": "Your call. Drive safe.", "flaky": "k",
		"scammer": "Waste of my time.", "sentimental": "Oh. Well. I understand. It's not for everyone."}
	await say(_name, str(lines[listing.persona]), "annoyed" if str(listing.persona) != "sentimental" else "worried")
	if int(chat.deposit) > 0:
		Toast.show_toast("Your $%d deposit stays with them." % int(chat.deposit), "bad")
	finished.emit({"outcome": "walked", "paid": 0, "found": _found})

## The hands-on look. Returns "pay" | "walk".
func _inspect() -> String:
	_box.visible = false
	var spots := SData.inspect_spots(listing, rng)
	listing.inst["ask_price"] = 0
	_ins = Inspect.new()
	_ins.setup(listing, spots, price, int(chat.deposit))
	_ins.asked = _asked
	_desk.add_child(_ins)
	_desk.move_child(_ins, _bust.get_index())
	var it := create_tween()
	it.tween_property(_item, "modulate:a", 0.0, 0.2)
	_ins.spot_checked.connect(func(s: Dictionary):
		_top.refresh()
		_found.append(str(s.verdict))
		var r: Array = SData.react(str(listing.persona), str(s.verdict))
		_bust.set_expr(str(r[1]))
		_bubble.say(str(r[0]), Vector2(250, 214), "down_right", _name_col))
	while true:
		var act: String = await _ins.action
		if act == "ask":
			_asked = true
			var d := SData.discount(listing, price, _ins.bad_findings())
			_bust.set_expr(str(d.expr))
			_bubble.say(str(d.text), Vector2(250, 214), "down_right", _name_col)
			if not bool(d.refused):
				price = int(d.price)
				PSfx.play("chime", 1.1, -8.0)
			_ins.set_price(price)
			continue
		var out := create_tween()
		out.tween_property(_ins, "modulate:a", 0.0, 0.2)
		out.parallel().tween_property(_item, "modulate:a", 1.0, 0.2)
		await out.finished
		_ins.queue_free()
		_ins = null
		_bubble.say("", Vector2.ZERO)
		_bubble.visible = false
		_box.visible = true
		return act
	return "walk"

# ------------------------------------------------------------------------------------------ talk
func say(who: String, text: String, expr := "") -> void:
	if expr != "" and _bust:
		_bust.set_expr(expr)
	_name = who if who != "" else ""
	_box.queue_redraw()
	var bb := text
	var re := RegEx.create_from_string("\\*([^*]+)\\*")
	bb = re.sub(bb, "[i]$1[/i]", true)
	_text.text = ("[color=#5a4536][i]%s[/i][/color]" % bb) if who == "" else bb
	_text.visible_ratio = 0.0
	_typing = create_tween()
	var cps := maxf(PatinaSettings.chars_per_second(), 0.0)
	var dur := 0.0 if cps <= 0.0 else float(text.length()) / cps
	_typing.tween_property(_text, "visible_ratio", 1.0, dur)
	_waiting = true
	await _advance
	_waiting = false
	_box.queue_redraw()

## VN-style paper choice cards in the middle column (clear of the seller and the piece).
func choose(opts: Array) -> int:
	for c in _choices.get_children():
		c.queue_free()
	var cards: Array = []
	for i in opts.size():
		var b := VNChoiceMenu.ChoiceCard.new()
		b.idx = i
		b.seed = 300 + i * 17
		b.text = str(opts[i])
		b.custom_minimum_size = Vector2(_choices.size.x, b.height_at(_choices.size.x))
		b.pressed.connect(func():
			if _choices.has_meta("busy"):
				return
			_choices.set_meta("busy", true)
			b.picked = true
			b.queue_redraw()
			_chosen.emit(i))
		b.modulate.a = 0.0
		_choices.add_child(b)
		cards.append(b)
	_choices.remove_meta("busy")
	for i in cards.size():
		var tw := create_tween()
		tw.tween_interval(0.06 * i)
		tw.tween_property(cards[i], "modulate:a", 1.0, 0.18)
	var r: int = await _chosen
	PSfx.play("chime", 1.0, -8.0)
	await get_tree().create_timer(0.18).timeout
	for c in _choices.get_children():
		c.queue_free()
	return r

func _build_box() -> void:
	_box = Control.new()
	_box.position = Vector2(110, 556)
	_box.size = Vector2(1060, 156)
	_box.mouse_filter = Control.MOUSE_FILTER_STOP
	_box.draw.connect(_draw_box)
	_box.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_tap())
	_desk.add_child(_box)
	_text = RichTextLabel.new()
	_text.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	_text.bbcode_enabled = true
	_text.scroll_active = false
	_text.position = Vector2(50, 46)
	_text.size = Vector2(960, 100)
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text.add_theme_color_override("default_color", Palette.INK)
	_size_text()
	Palette.settings_changed.connect(_size_text)
	_text.add_theme_font_override("normal_font", Palette.font_body)
	_text.add_theme_font_override("italics_font", Palette.font_body_italic)
	_box.add_child(_text)

func _size_text() -> void:
	for k in ["normal_font_size", "italics_font_size", "bold_font_size"]:
		_text.add_theme_font_size_override(k, PatinaSettings.story_size(26))

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		_tap()

func _tap() -> void:
	if not _waiting:
		return
	if _text.visible_ratio < 1.0:
		_typing.kill()
		_text.visible_ratio = 1.0
		return
	PSfx.play("page", 1.0, -10.0)
	_advance.emit()

func _draw_box() -> void:
	var r := Rect2(Vector2(0, 22), _box.size - Vector2(0, 22))
	Palette.draw_paper(_box, r, 41, Palette.PAPER, {"amp": 4.0, "alpha": 0.97, "shadow": 1.6, "shadow_scale": 1.6})
	var inner := r.grow(-10)
	if _name != "":
		_box.draw_line(inner.position, Vector2(inner.end.x, inner.position.y), Color(_name_col, 0.75), 3.0)
	_box.draw_rect(inner, Color(Palette.PAPER_SHADE, 0.5), false, 1.5)
	for c in [inner.position, Vector2(inner.end.x, inner.position.y), inner.end, Vector2(inner.position.x, inner.end.y)]:
		_box.draw_circle(c, 3.0, Color(Palette.BRASS_DARK, 0.6))
	if _name != "":
		# ribbon tab in the seller's colour with swallow tails + stitching (VN house style)
		var f := Palette.font_title_bold
		var w := f.get_string_size(_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x + 52
		var x0 := 30.0
		var h := 40.0
		var dark := _name_col.darkened(0.35)
		_box.draw_colored_polygon(PackedVector2Array([Vector2(x0 - 18, 12), Vector2(x0 + 8, 12), Vector2(x0 + 8, h + 6), Vector2(x0 - 18, h + 6), Vector2(x0 - 8, 12 + (h - 6) * 0.5)]), dark)
		_box.draw_colored_polygon(PackedVector2Array([Vector2(x0 + w - 8, 12), Vector2(x0 + w + 18, 12), Vector2(x0 + w + 8, 12 + (h - 6) * 0.5), Vector2(x0 + w + 18, h + 6), Vector2(x0 + w - 8, h + 6)]), dark)
		_box.draw_rect(Rect2(x0 + 3, 4, w, h), Color(Palette.INK, 0.25))
		_box.draw_rect(Rect2(x0, 0, w, h), _name_col)
		_box.draw_rect(Rect2(x0, 0, w, 6), Color(1, 1, 1, 0.14))
		var x := x0 + 8.0
		while x < x0 + w - 12:
			_box.draw_line(Vector2(x, 6), Vector2(x + 6, 6), Color(1, 1, 1, 0.35), 1.2)
			_box.draw_line(Vector2(x, h - 6), Vector2(x + 6, h - 6), Color(1, 1, 1, 0.35), 1.2)
			x += 11.0
		_box.draw_string(f, Vector2(x0 + 27, 30), _name, HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Color(0, 0, 0, 0.3))
		_box.draw_string(f, Vector2(x0 + 26, 28), _name, HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Palette.PAPER_LIGHT)
	if _waiting and _text and _text.visible_ratio >= 1.0:
		var b := absf(sin(_t * 4.0)) * 6.0
		var p := Vector2(_box.size.x - 40, _box.size.y - 26 - b)
		var pts := PackedVector2Array([p + Vector2(-10, -7), p + Vector2(10, -7), p + Vector2(0, 7)])
		_box.draw_colored_polygon(pts, Palette.BRASS)
		pts.append(pts[0])
		_box.draw_polyline(pts, Palette.BRASS_DARK, 2.0, true)
