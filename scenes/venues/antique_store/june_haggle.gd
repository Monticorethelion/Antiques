extends Control
## P6 Albright's: haggling with June at her counter. June stands on the left (live portrait + speech
## bubble); the right-hand card holds the piece, her price, her patience (brooch gems), three talking
## points (admire it / point out a flaw / mention Rosalind), and your offer (steppers + slider).
## Every counter-offer costs patience; insults cost more; at zero she names her final price.
## Relationship and silver_tongue make her more flexible.
##   setup(entry, rel)  then  await finished -> {outcome:"bought"|"walked", price:int}

signal finished(result: Dictionary)

const Kit := preload("res://scenes/venues/thrift/p6_kit.gd")
const AData := preload("res://scenes/venues/antique_store/antique_data.gd")
const Bubble := preload("res://scenes/venues/thrift/p6_bubble.gd")

var entry: Dictionary = {}
var rel := 0
var ticket := 0
var ask := 0
var offer := 0
var floor_price := 0
var patience := 3
var max_patience := 3
var state := "open"          # open | final | done
var used_points: Dictionary = {}
var log_lines: Array = []
var rng := RandomNumberGenerator.new()
var _portrait: VNPortrait
var _bubble
var _ask_l: Label
var _ask_old: Label
var _offer_l: Label
var _slider: HSlider
var _offer_b: BrassButton
var _pay_b: BrassButton
var _walk_b: BrassButton
var _minus: IconButton
var _plus: IconButton
var _pat: Control
var _log: RichTextLabel
var _points: Dictionary = {}
var _mood_l: Label
## June and her card, side by side on a 1280x720 board that stays in the middle of any screen.
var desk: Control

func setup(e: Dictionary, relationship: int) -> void:
	entry = e
	rel = relationship
	ticket = int(e.price)
	ask = ticket
	rng.seed = hash(str(e.key)) + GameState.day
	var ff := AData.floor_frac(rel)
	# better pieces, firmer June
	ff += 0.04 * clampf(float(e.inst.get("quality", 0.5)) - 0.5, -0.5, 0.5)
	floor_price = Kit.nice(ticket * ff)
	max_patience = AData.patience()
	patience = max_patience
	# start the offer at a sensible anchor: a respectable opening, never down at the slider's floor
	offer = _clamp(maxi(Kit.nice(ticket * 0.74), Kit.nice(floor_price * 0.9)))

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_to_group("chat_quiet")
	add_child(Kit.bg("res://art/backgrounds/antique_store.svg", Color(0.62, 0.55, 0.6)))
	var wash := ColorRect.new()
	wash.color = Color(Palette.NIGHT, 0.3)
	Kit.full_rect(wash)
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(wash)
	desk = Control.new()
	desk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(desk)
	ScreenFit.centre(desk, true)
	_portrait = VNPortrait.new()
	_portrait.setup("june", "neutral")
	desk.add_child(_portrait)
	_portrait.stage_scale = 1.02
	_portrait.position.x = 20
	_portrait.base_y = 720.0 + 30.0 - _portrait.size.y
	_portrait.set_focus("speaking", true)
	_build_card()
	_bubble = Bubble.new()
	_bubble.max_w = 290
	desk.add_child(_bubble)
	var l: Array = AData.H_OPEN[rng.randi() % AData.H_OPEN.size()]
	_say(l[0], l[1])
	_refresh()

func _clamp(v: int) -> int:
	return clampi(v, maxi(1, int(ticket * 0.3)), ask)

func _step() -> int:
	return Kit.step_for(ticket)

func _say(t: String, expr: String) -> void:
	_portrait.set_expr(expr)
	_bubble.say(t, Vector2(250, 226), "down_left", Palette.cast_color("june"))

# ------------------------------------------------------------------------------------------ build
func _build_card() -> void:
	var card := PaperPanel.new()
	card.look = "card"
	card.padding = 22
	card.seed = 71
	card.position = Vector2(524, 92)
	card.custom_minimum_size = Vector2(744, 620)
	card.size = card.custom_minimum_size
	desk.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	card.add_child(v)
	v.add_child(Kit.lbl("THE COUNTER · HAGGLING WITH JUNE", Palette.font_ui_black, 16, Palette.PLUM))
	# item row
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	v.add_child(row)
	var fr := Panel.new()
	fr.custom_minimum_size = Vector2(84, 84)
	fr.add_theme_stylebox_override("panel", Palette.sb_flat(Palette.PAPER_LIGHT, Palette.PAPER_SHADE, 2, 10))
	row.add_child(fr)
	var a := ItemDB.make_art(entry.inst, 128)
	a.custom_minimum_size = Vector2.ZERO
	a.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	a.offset_left = 4
	a.offset_top = 4
	a.offset_right = -4
	a.offset_bottom = -4
	fr.add_child(a)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info)
	var def := ItemDB.get_def(str(entry.inst.id))
	var nm := Kit.lbl(ItemDB.display_name(entry.inst), Palette.font_title_bold, 26, Palette.INK)
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nm.custom_minimum_size.x = 590
	info.add_child(nm)
	info.add_child(Kit.lbl("%s · %s · %s" % [ItemDB.category_label(str(def.get("category", ""))), str(def.get("era", "")), str(def.get("maker", ""))], Palette.font_ui_semibold, 16, Palette.INK_SOFT))
	info.add_child(Kit.lbl("Condition %d/100   ·   Grime %d/100   ·   June's ticket $%d" % [int(entry.inst.get("condition", 100)), int(entry.inst.get("dirt", 0)), ticket], Palette.font_ui_semibold, 16, Palette.INK_SOFT))
	v.add_child(_rule())
	# price + patience
	var pr := HBoxContainer.new()
	v.add_child(pr)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 0)
	pv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pr.add_child(pv)
	pv.add_child(Kit.lbl("JUNE'S PRICE", Palette.font_ui_black, 16, Palette.INK_SOFT))
	var ph := HBoxContainer.new()
	ph.add_theme_constant_override("separation", 12)
	pv.add_child(ph)
	_ask_l = Kit.lbl("", Palette.font_title_bold, 42, Palette.INK)
	ph.add_child(_ask_l)
	_ask_old = Kit.lbl("", Palette.font_hand, 26, Palette.INK_SOFT)
	_ask_old.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ph.add_child(_ask_old)
	var patv := VBoxContainer.new()
	patv.add_theme_constant_override("separation", 2)
	pr.add_child(patv)
	patv.add_child(Kit.lbl("HER PATIENCE", Palette.font_ui_black, 16, Palette.INK_SOFT))
	_pat = Control.new()
	_pat.custom_minimum_size = Vector2(250, 40)
	_pat.draw.connect(_draw_patience)
	patv.add_child(_pat)
	_mood_l = Kit.lbl("", Palette.font_hand, 22, Palette.PLUM)
	patv.add_child(_mood_l)
	v.add_child(_rule())
	# talking points
	v.add_child(Kit.lbl("SAY SOMETHING", Palette.font_ui_black, 16, Palette.TEAL))
	var tp := HBoxContainer.new()
	tp.add_theme_constant_override("separation", 8)
	v.add_child(tp)
	for p in [["admire", "Admire it", "star"], ["flaw", "Point out a flaw", "search"], ["rosalind", "Mention Rosalind", "note"]]:
		var b := BrassButton.make(p[1], "paper", 226, 62)
		b.font_size = 18
		b.icon_name = p[2]
		b.pressed.connect(_talk.bind(p[0]))
		tp.add_child(b)
		_points[p[0]] = b
	# offer
	var oh := HBoxContainer.new()
	oh.add_theme_constant_override("separation", 18)
	oh.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(oh)
	var ol := Kit.lbl("YOUR OFFER", Palette.font_ui_black, 16, Palette.TEAL)
	ol.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	oh.add_child(ol)
	_minus = IconButton.make("minus", "", 56)
	_minus.pressed.connect(func(): _nudge(-1))
	oh.add_child(_minus)
	_offer_l = Kit.lbl("", Palette.font_title_bold, 40, Palette.TEAL, HORIZONTAL_ALIGNMENT_CENTER)
	_offer_l.custom_minimum_size.x = 170
	oh.add_child(_offer_l)
	_plus = IconButton.make("plus", "", 56)
	_plus.pressed.connect(func(): _nudge(1))
	oh.add_child(_plus)
	_slider = HSlider.new()
	_slider.custom_minimum_size = Vector2(0, 34)
	_slider.value_changed.connect(func(val):
		offer = _clamp(int(round(val / _step())) * _step())
		_refresh_offer())
	v.add_child(_slider)
	_log = Kit.rich("", 17, 690, Palette.INK_SOFT)
	_log.custom_minimum_size.y = 24
	v.add_child(_log)
	var br := HBoxContainer.new()
	br.add_theme_constant_override("separation", 12)
	v.add_child(br)
	_walk_b = BrassButton.make("Walk away", "rose", 210, 70)
	_walk_b.pressed.connect(_walk)
	br.add_child(_walk_b)
	_pay_b = BrassButton.make("", "money", 236, 70)
	_pay_b.icon_name = "coin"
	_pay_b.pressed.connect(_pay)
	br.add_child(_pay_b)
	_offer_b = BrassButton.make("", "teal", 236, 70)
	_offer_b.icon_name = "speech"
	_offer_b.pressed.connect(make_offer)
	br.add_child(_offer_b)

func _rule() -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, 6)
	c.draw.connect(func(): c.draw_line(Vector2(0, 3), Vector2(c.size.x, 3), Color(Palette.BRASS_DARK, 0.5), 1.5))
	return c

## Always max_patience + 1 slots, so the row never changes length: the last one is a dashed "bonus" setting
## that only gets a gem when admiring a good piece warms her up.
func _draw_patience() -> void:
	for i in max_patience + 1:
		var c := Vector2(22 + i * 46, 20)
		var lit := i < patience
		if i == max_patience and not lit:
			for k in 12:
				var a0 := float(k) / 12.0 * TAU
				_pat.draw_arc(c, 13, a0, a0 + TAU / 24.0, 4, Color(Palette.BRASS_DARK, 0.7), 2.0)
			_pat.draw_string(Palette.font_ui_bold, c + Vector2(-5, 6), "+", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(Palette.BRASS_DARK, 0.7))
			continue
		_pat.draw_circle(c + Vector2(1, 2), 15, Color(Palette.INK, 0.25))
		_pat.draw_circle(c, 15, Palette.INK)
		_pat.draw_circle(c, 13, Palette.BRASS if lit else Color("#9c8f82"))
		var gem := Color("#2f8a86") if lit else Color("#6e6660")
		_pat.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -9), c + Vector2(8, 0), c + Vector2(0, 9), c + Vector2(-8, 0)]), gem)
		if lit:
			_pat.draw_line(c + Vector2(-3, -4), c + Vector2(1, -7), Color(1, 1, 1, 0.8), 2)

# ------------------------------------------------------------------------------------------ logic
func _refresh() -> void:
	_ask_l.text = Palette.money_str(ask)
	_ask_old.text = ("was $%d" % ticket) if ask < ticket else ""
	var keep := offer
	_slider.set_block_signals(true)
	_slider.max_value = maxi(ask, 2)
	_slider.min_value = maxi(1, int(ticket * 0.3))
	_slider.step = _step()
	_slider.set_block_signals(false)
	offer = _clamp(keep)
	_slider.set_value_no_signal(offer)
	_pat.queue_redraw()
	var moods := ["Done with you", "Bristling", "Wary", "Listening", "Amused", "Charmed"]
	_mood_l.text = moods[clampi(patience + (1 if state == "open" and patience >= max_patience else 0), 0, 5)] if state != "final" else "Final word"
	var shown: Array = log_lines.slice(-2)
	var parts: Array = []
	for i in shown.size():
		var latest: bool = i == shown.size() - 1
		parts.append(str(shown[i]) if latest else "[color=#a89a8a]earlier: %s[/color]" % str(shown[i]))
	_log.text = "     |     ".join(parts)
	var final := state == "final"
	for k in _points:
		(_points[k] as BrassButton).disabled = final or used_points.has(k) or state == "done"
	_minus.disabled = final
	_plus.disabled = final
	_slider.editable = not final
	_refresh_offer()

func _refresh_offer() -> void:
	_offer_l.text = Palette.money_str(offer)
	_offer_b.text = "Offer %s" % Palette.money_str(offer)
	_offer_b.disabled = state != "open" or offer >= ask
	_pay_b.text = "Pay %s" % Palette.money_str(ask)
	_pay_b.disabled = GameState.money < ask or state == "done"

func _nudge(d: int) -> void:
	offer = _clamp(offer + d * _step())
	_slider.set_value_no_signal(offer)
	_refresh_offer()

func _talk(kind: String) -> void:
	if state != "open" or used_points.has(kind):
		return
	used_points[kind] = true
	GameState.advance_time(2)
	var inst: Dictionary = entry.inst
	match kind:
		"admire":
			var good := float(inst.get("quality", 0.5)) >= 0.55 or int(ItemDB.get_def(str(inst.id)).get("rarity", 1)) >= 4
			if good:
				patience = mini(max_patience + 1, patience + 1)
				var l: Array = AData.H_ADMIRE_OK[rng.randi() % AData.H_ADMIRE_OK.size()]
				_say(l[0], l[1])
				log_lines.append("[color=#4f8a4b]she warmed to you[/color]")
			else:
				var l: Array = AData.H_ADMIRE_BAD[rng.randi() % AData.H_ADMIRE_BAD.size()]
				_say(l[0], l[1])
				log_lines.append("she saw through it")
		"flaw":
			var real := int(inst.get("condition", 100)) < 85 or int(inst.get("dirt", 0)) > 22
			if real:
				floor_price = Kit.nice(floor_price * 0.94)
				ask = maxi(floor_price, Kit.nice(ask * 0.96))
				var l: Array = AData.H_FLAW_OK[rng.randi() % AData.H_FLAW_OK.size()]
				_say(l[0], l[1])
				log_lines.append("[color=#4f8a4b]she conceded the wear: now $%d[/color]" % ask)
			else:
				_lose(1)
				var l: Array = AData.H_FLAW_BAD[rng.randi() % AData.H_FLAW_BAD.size()]
				_say(l[0], l[1])
				log_lines.append("[color=#b84a3a]no flaw to find[/color]")
		"rosalind":
			if rel >= 1:
				floor_price = Kit.nice(floor_price * 0.96)
				var l: Array = AData.H_ROS_OK[rng.randi() % AData.H_ROS_OK.size()]
				_say(l[0], l[1])
				log_lines.append("[color=#4f8a4b]she softened[/color]")
			else:
				_lose(1)
				var l: Array = AData.H_ROS_BAD[0]
				_say(l[0], l[1])
				log_lines.append("[color=#b84a3a]too soon[/color]")
	_refresh()

func _lose(n: int) -> void:
	patience = maxi(0, patience - n)
	if patience <= 0 and state == "open":
		state = "final"
		ask = maxi(ask, floor_price)
		var l: Array = AData.H_FINAL[rng.randi() % AData.H_FINAL.size()]
		get_tree().create_timer(0.1).timeout.connect(func(): _say(l[0] % Palette.money_str(ask), l[1]))

func make_offer() -> void:
	if state != "open":
		return
	GameState.advance_time(2)
	PSfx.play("click", 1.1, -6.0)
	var said := "You offered $%d" % offer
	if offer >= floor_price or offer >= ask - _step():
		var l: Array = AData.H_ACCEPT[rng.randi() % AData.H_ACCEPT.size()]
		_say(l[0], l[1])
		_portrait.hop(0.6)
		ask = offer
		log_lines.append(said + " · [color=#4f8a4b]she took it[/color]")
		state = "deal"
		_refresh()
		_offer_b.disabled = true
		_pay_b.text = "Shake on %s" % Palette.money_str(ask)
		_pay_b.disabled = GameState.money < ask
		return
	if offer < floor_price * 0.72:
		_lose(2)
		_portrait.shake(0.8)
		if state == "open":
			var l: Array = AData.H_INSULT[rng.randi() % AData.H_INSULT.size()]
			_say(l[0], l[1])
		log_lines.append(said + " · [color=#b84a3a]she's insulted[/color]")
		_refresh()
		return
	var conc := 0.3 + (0.12 if GameState.has_perk("silver_tongue") else 0.0) + minf(rel, 6) * 0.015
	var new_ask := maxi(floor_price, Kit.nice(ask - (ask - offer) * conc))
	if new_ask >= ask:
		new_ask = maxi(floor_price, ask - _step())
	ask = new_ask
	_lose(1)
	if state == "open":
		var l: Array = AData.H_COUNTER[rng.randi() % AData.H_COUNTER.size()]
		_say(l[0] % Palette.money_str(ask), l[1])
		log_lines.append(said + " · she came down to $%d" % ask)
	_refresh()

func _pay() -> void:
	if GameState.money < ask:
		Toast.show_toast("You can't cover that.", "bad")
		return
	state = "done"
	finished.emit({"outcome": "bought", "price": ask})

func _walk() -> void:
	if state == "done":
		return
	state = "done"
	var l: Array = AData.H_WALK[rng.randi() % AData.H_WALK.size()]
	_say(l[0], l[1])
	_refresh()
	await get_tree().create_timer(1.4).timeout
	finished.emit({"outcome": "walked", "price": 0})
