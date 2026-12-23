extends Control
## SET PIECE: the Reyes house sale (P8, ch2_marisol_sale). Staged on P5's real estate-sale parts:
## RoomView (two rooms, other shoppers who grab things) and HaggleView (Marisol's table, family-piece floor).
## The brothers found TWO green creamers. The pretty one is in the china cabinet with Abuela's $220 tag;
## it's a 1970s gift-shop copy (decal mark). The real one is wrapped in the attic with the Christmas things,
## tagged $35 as "old green jug". Examine (4 min) compares a piece with Rosalind's sketch of the tells.
## Showing Marisol the real one opens the VN family beat: re-tag it fair, or leave it with the family.
## Bagging it quietly at $35 is possible, and remembered. Checkout is the real haggle; then the payoff label.
##   outcome -> VN label: bought_real | sleeper | bought_fake | kept | walked | nothing

const RoomView := preload("res://scenes/venues/estate/room_view.gd")
const HaggleView := preload("res://scenes/venues/estate/haggle_view.gd")
const EData := preload("res://scenes/venues/estate/estate_data.gd")
const SP := preload("res://scenes/hub/set_pieces.gd")

const FAMILY := {"who": "Inés Reyes", "short": "the Reyes house", "years": "1931–2025", "first": "Abuela"}
const STORIES := [
	"Abuela kept this {thing} on the kitchen sill, between the saints and the salt.",
	"Her husband Tomás brought this {thing} home from the river barge the year they married.",
	"Marisol's brothers fought over this {thing} as boys. Now neither of them wants it.",
	"Every First Communion in the family has this {thing} in the background of the photo.",
	"Abuela bought this {thing} with her first pay packet from the pottery. Twelve cents.",
	"Abuela said this {thing} was ugly for sixty years and dusted it every Sunday.",
	"This {thing} came with the house in 1952. Abuela never found out whose it was.",
	"The grandkids learned to count on this {thing}. Some of them still can't.",
]
const MOVE_MIN := 5
const EXAMINE_MIN := 4

signal _closed(outcome: String)

var script_id := "ch2_marisol_sale"
var opts := {}
var rooms := {}
var room_order := ["parlour", "attic"]
var current := ""
var all: Array = []
var basket: Array = []
var real_e: Dictionary = {}
var fake_e: Dictionary = {}
var browsing := false
var outcome := ""
var rng := RandomNumberGenerator.new()
var _top: TopBar
var _stage: Control
var _hud: Control
var _sketch: Control
var _basket_l: Label
var _basket_sub: Label
var _checkout: BrassButton
var _room_btns := {}
var _clock_t := 0.0
var _snatch_t := 14.0
var _t := 0.0
var _haggle: Control

signal phase_changed(phase: String)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Palette.NIGHT
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_stage = Control.new()
	_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	_top = TopBar.new()
	_top.title = ""
	_top.show_back = true
	_top.back_pressed.connect(_on_back)
	add_child(_top)
	rng.seed = 3301 + GameState.day

func play(travel: int) -> String:
	if travel > 0:
		GameState.advance_time(travel)
	_top.refresh()
	_stock()
	for rid in room_order:
		var rv = RoomView.new()
		rv.setup(rid, _room_list(rid), 2)
		rv.visible = false
		rv.item_tapped.connect(_on_item)
		rv.snatch_done.connect(_on_snatch)
		_stage.add_child(rv)
		rooms[rid] = rv
	_build_hud()
	_go(room_order[0], true)
	_hud.visible = false
	await get_tree().create_timer(0.3).timeout
	phase_changed.emit("intro")
	await VN.play(script_id, "start")
	_hud.visible = true
	browsing = true
	phase_changed.emit("browse")
	var res: String = await _closed
	outcome = res
	browsing = false
	GameState.set_flag("p5_estate_done_day", GameState.day)
	GameState.set_flag("reyes_outcome", outcome)
	_hud.visible = false
	phase_changed.emit("payoff")
	await VN.play(script_id, outcome)
	return ""

# ------------------------------------------------------------------------------------------- stock
func _stock() -> void:
	var cats := ["glass_ceramics", "kitchenware", "trinkets", "clothing", "art", "books_paper", "jewelry"]
	var used: Array = ["larkspur_creamer"]
	var stories: Array = STORIES.duplicate()
	var k := 0
	for rid in room_order:
		var r: Dictionary = EData.ROOMS[rid]
		for sp in r.spots:
			var on := str(sp.on)
			var e := {}
			if rid == "parlour" and on == "cabinet":
				var inst := SP.story_inst("larkspur_creamer", "estate", 77031, false)
				inst["condition"] = 94
				inst["dirt"] = 10
				inst["provenance"] = "Found in Abuela's china cabinet by her grandsons, who were sure it was 'the one'. (from the Reyes house)"
				e = {"inst": inst, "spot": sp, "attached": true, "price": 220, "story": "The boys found this one in the cabinet and decided it was Abuela's famous creamer.", "kind": "fake"}
				fake_e = e
			elif rid == "attic" and on == "dresser":
				var inst2 := SP.story_inst("larkspur_creamer", "estate", 77032, true)
				inst2["dirt"] = 46
				inst2["provenance"] = "Wrapped in a 1946 newspaper in the attic, in the box with the Christmas saints. (from the Reyes house)"
				e = {"inst": inst2, "spot": sp, "attached": false, "price": 35, "story": "Old green jug from the Christmas box. The boys put thirty-five on it so they wouldn't have to carry it down.", "kind": "real"}
				real_e = e
			else:
				var f := {"size": EData._sizes_up_to(str(sp.max)), "exclude": used.duplicate(), "no_story": true, "category": cats}
				var inst3: Dictionary = ItemDB.roll_item("estate", rng, f)
				if inst3.is_empty():
					inst3 = ItemDB.roll_item("estate", rng, {"size": EData._sizes_up_to(str(sp.max)), "no_story": true})
				if inst3.is_empty():
					continue
				used.append(str(inst3.id))
				var st: String = stories[k % stories.size()]
				k += 1
				var story := st.replace("{thing}", EData.thing_word(inst3))
				inst3["provenance"] = story + " (from the Reyes house)"
				var price := ItemDB.suggested_price(inst3, "estate")
				inst3["ask_price"] = price
				e = {"inst": inst3, "spot": sp, "attached": false, "price": price, "story": story, "kind": "other"}
			e["eid"] = all.size()
			e["room"] = rid
			e["state"] = "free"
			e["detail"] = "She watched her telenovelas with the sound off, so she could make up her own dialogue. She said hers were better."
			e["who"] = "Abuela"
			(e.inst as Dictionary)["ask_price"] = int(e.price)
			all.append(e)

func _room_list(rid: String) -> Array:
	var out: Array = []
	for e in all:
		if str(e.room) == rid:
			out.append(e)
	return out

func _free(rid := "") -> Array:
	var out: Array = []
	for e in all:
		if str(e.state) == "free" and (rid == "" or str(e.room) == rid):
			out.append(e)
	return out

# ------------------------------------------------------------------------------------------- hud
func _build_hud() -> void:
	_hud = Control.new()
	_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hud)
	move_child(_hud, _top.get_index())
	# Rosalind's sketch of the creamer: what to look for
	_sketch = Control.new()
	_sketch.position = Vector2(16, 92)
	_sketch.size = Vector2(316, 196)
	_sketch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sketch.draw.connect(_draw_sketch)
	_hud.add_child(_sketch)
	var tabs := HBoxContainer.new()
	tabs.position = Vector2(16, 638)
	tabs.add_theme_constant_override("separation", 10)
	_hud.add_child(tabs)
	for rid in room_order:
		var b := BrassButton.make(str(EData.ROOMS[rid].name), "paper", 168, 66)
		var r: String = rid
		b.pressed.connect(func(): _go(r))
		tabs.add_child(b)
		_room_btns[rid] = b
	ScreenFit.to_bottom(tabs)
	var card := PaperPanel.new()
	card.look = "card"
	card.padding = 12
	card.seed = 9
	card.position = Vector2(792, 606)
	card.custom_minimum_size = Vector2(472, 100)
	card.size = card.custom_minimum_size
	_hud.add_child(card)
	ScreenFit.to_bottom(card)
	ScreenFit.to_right(card)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	card.add_child(h)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	_basket_l = Palette.label("", Palette.font_ui_black, 16, Palette.INK)
	v.add_child(_basket_l)
	_basket_sub = Palette.label("", Palette.font_hand, 19, Palette.INK_SOFT)
	_basket_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_basket_sub.custom_minimum_size.x = 260
	v.add_child(_basket_sub)
	_checkout = BrassButton.make("Checkout", "money", 172, 72)
	_checkout.icon_name = "coin"
	_checkout.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_checkout.pressed.connect(checkout)
	h.add_child(_checkout)
	_refresh()

func _draw_sketch() -> void:
	var c := _sketch
	var r := Rect2(Vector2.ZERO, c.size)
	Palette.draw_paper(c, r, 57, Color("#f3ead2"), {"amp": 2.0, "shadow": true, "rule": true})
	c.draw_rect(Rect2(r.size.x - 70, -6, 52, 18), Color(Palette.BRASS, 0.55))
	c.draw_string(Palette.font_ui_black, Vector2(16, 26), "ROSALIND'S SKETCH · THE CREAMER", HORIZONTAL_ALIGNMENT_LEFT, 296, 15, Palette.PLUM)
	# a little ink drawing of a creamer
	var o := Vector2(52, 92)
	var ink := Color(Palette.INK, 0.8)
	var body := PackedVector2Array([o + Vector2(-26, -30), o + Vector2(24, -30), o + Vector2(28, -6), o + Vector2(20, 22), o + Vector2(-20, 22), o + Vector2(-28, -6), o + Vector2(-26, -30)])
	c.draw_colored_polygon(body, Color("#9fc2a8", 0.55))
	c.draw_polyline(body, ink, 2.0, true)
	c.draw_line(o + Vector2(-26, -30), o + Vector2(-38, -40), ink, 2.0)
	c.draw_arc(o + Vector2(30, -6), 12, -PI * 0.5, PI * 0.5, 10, ink, 2.0)
	for i in 3:
		var x := -14.0 + i * 13.0
		c.draw_line(o + Vector2(x, 14), o + Vector2(x, -12), Color(Palette.PLUM, 0.8), 2.0)
		for j in 3:
			c.draw_circle(o + Vector2(x + (2 if j % 2 == 0 else -2), -8 + j * 7), 2.2, Color(Palette.PLUM, 0.7))
	c.draw_circle(o + Vector2(-36, -38), 4, Color(Palette.ROSE, 0.0))
	c.draw_arc(o + Vector2(-36, -38), 7, 0, TAU, 12, Color(Palette.ROSE, 0.85), 1.5)
	var lines := ["thumb-dent in the spout", "gilt rim worn thin", "spur mark PRESSED in", "river green, not bottle"]
	for i in lines.size():
		c.draw_string(Palette.font_hand, Vector2(104, 54 + i * 26), "· " + lines[i], HORIZONTAL_ALIGNMENT_LEFT, 206, 18, Palette.INK)
	c.draw_string(Palette.font_hand, Vector2(16, 182), "\"Ask the painters' families.\"  — R.", HORIZONTAL_ALIGNMENT_LEFT, 290, 18, Palette.ink(Palette.ROSE))

func _refresh() -> void:
	if _basket_l == null:
		return
	var tot := 0
	for e in basket:
		tot += int(e.price)
	_basket_l.text = ("YOUR BASKET · %d · tags %s" % [basket.size(), Palette.money_str(tot)]) if not basket.is_empty() else "YOUR BASKET IS EMPTY"
	var hint := "Two rooms. Somewhere in this house is the creamer Rosalind drew."
	if not real_e.is_empty() and str(real_e.state) == "basket":
		hint = "Abuela's creamer is in your basket."
	elif bool(fake_e.get("examined", false)) and not bool(real_e.get("examined", false)):
		hint = "The cabinet one's a copy. Then where's the real one?"
	_basket_sub.text = hint
	_checkout.disabled = basket.is_empty()
	for k in _room_btns:
		(_room_btns[k] as BrassButton).variant = "teal" if k == current else "paper"

func _go(rid: String, free := false) -> void:
	if rid == current:
		return
	if current != "" and rooms.has(current):
		rooms[current].visible = false
	current = rid
	rooms[rid].visible = true
	if not free:
		GameState.advance_time(MOVE_MIN)
		_top.refresh()
		if rid == "attic" and not GameState.flag("reyes_attic_seen"):
			GameState.set_flag("reyes_attic_seen")
			Toast.show_toast("The attic: Christmas boxes, a dressmaker's dummy, and dust older than you.", "story", "search", 3.0)
	phase_changed.emit("room_" + rid)
	_refresh()
	_check_time()

# ------------------------------------------------------------------------------------------- items
func _on_item(e: Dictionary) -> void:
	if not browsing or _haggle != null:
		return
	ItemDB.record_price(str(e.inst.id), int(e.price), "estate")
	if str(e.state) == "eyed":
		_into_basket(e)
		return
	if str(e.state) == "family":
		Toast.show_toast("It stays with the Reyes family.", "info", "heart")
		return
	browsing = false
	await _card(e)
	browsing = true
	_check_time()

func _card(e: Dictionary) -> void:
	while true:
		var cap := "Marisol's tag · %s" % Palette.money_str(int(e.price))
		if bool(e.attached):
			cap += " · family piece"
		var acts: Array = []
		if str(e.state) == "basket":
			acts = ["Keep it", "Put it back"]
		else:
			if str(e.kind) != "other" and not bool(e.get("examined", false)):
				acts.append("Examine it")
			if str(e.kind) == "real" and bool(e.get("examined", false)) and not bool(e.get("shown", false)):
				acts.append("Show Marisol")
			if str(e.kind) == "fake" and bool(e.get("examined", false)) and not bool(e.get("shown", false)):
				acts.append("Tell Marisol")
			acts.append("Into basket")
			acts.append("Leave it")
		var act: String = await ItemCard.present(e.inst.duplicate(), {"title": cap, "actions": acts, "show_price": true})
		if not is_instance_valid(self):
			return
		match act:
			"Examine it":
				await examine(e)
				continue
			"Show Marisol":
				await show_marisol(e)
				return
			"Tell Marisol":
				await tell_fake(e)
				continue
			"Into basket":
				if str(e.state) == "sold":
					Toast.show_toast("Too slow. Somebody already paid for it.", "bad")
				else:
					_into_basket(e)
			"Put it back":
				basket.erase(e)
				e.state = "free"
				rooms[str(e.room)].refresh(e)
				_refresh()
		return

func _into_basket(e: Dictionary) -> void:
	e.state = "basket"
	if not basket.has(e):
		basket.append(e)
	rooms[str(e.room)].refresh(e)
	PSfx.play("coin", 1.3, -6.0)
	if str(e.kind) == "real" and not bool(e.get("shown", false)):
		GameState.set_flag("creamer_quiet", 1)
		Toast.show_toast("Into the basket, at the brothers' $35 tag. Marisol hasn't looked up.", "story", "bag", 3.0)
	else:
		Toast.show_toast("Into the basket.", "good", "bag")
	_refresh()

## Rosalind's tells, checked against the piece in your hand. Deterministic: the sketch tells you what to look for.
func examine(e: Dictionary) -> void:
	GameState.advance_time(EXAMINE_MIN)
	_top.refresh()
	e["examined"] = true
	var m := ExamineCard.new()
	m.entry = e
	PModal.root_add(m)
	phase_changed.emit("examine_" + str(e.kind))
	await m.closed
	if str(e.kind) == "real":
		GameState.set_flag("reyes_found_real", 1)
	_refresh()

func show_marisol(e: Dictionary) -> void:
	e["shown"] = true
	phase_changed.emit("family")
	await VN.play(script_id, "found")
	if GameState.flag("creamer_left_with_family"):
		e.state = "family"
		basket.erase(e)
		rooms[str(e.room)].refresh(e)
		var n: Dictionary = rooms[str(e.room)].nodes.get(int(e.eid), {})
		if n:
			(n.tag as PriceTag).text = "FAMILY"
			(n.tag as PriceTag).tag_color = Color("#e7c9d6")
			(n.tag as PriceTag).queue_redraw()
	else:
		# Marisol re-tags it fair and keeps a floor under it: it's the family's piece now
		e.price = 220
		e.attached = true
		(e.inst as Dictionary)["ask_price"] = 220
		_into_basket(e)
	_refresh()

func tell_fake(e: Dictionary) -> void:
	e["shown"] = true
	phase_changed.emit("tell_fake")
	await VN.play(script_id, "fake_told")
	e.price = 15
	e.attached = false
	(e.inst as Dictionary)["ask_price"] = 15
	(e.inst as Dictionary)["repro_known"] = true
	GameState.add_rel("marisol", 1, "told her the truth about a fake")
	rooms[str(e.room)].refresh(e)
	_refresh()

# ------------------------------------------------------------------------------------------- shoppers + clock
func _process(delta: float) -> void:
	_t += delta
	if not browsing or _haggle != null or VN.active:
		return
	_clock_t += delta
	if _clock_t >= 14.0 * PatinaSettings.extra_time():
		_clock_t = 0.0
		GameState.advance_time(5)
		_top.refresh()
		_check_time()
	var rv = rooms.get(current)
	if rv == null or rv.active_snatch():
		return
	rv.set_crowd(0.25 + 0.4 * (1.0 - float(_free().size()) / maxf(1.0, all.size())))
	_snatch_t -= delta / PatinaSettings.extra_time()
	if _snatch_t <= 0.0:
		_snatch_t = rng.randf_range(12.0, 18.0)
		# the crowd goes for the ordinary things; nobody on the lawn is looking for an old green jug
		var pool: Array = []
		for e in _free(current):
			if str(e.kind) == "other":
				pool.append(e)
		if pool.size() > 1:
			rv.send_snatcher(pool[rng.randi() % pool.size()])

func _on_snatch(e: Dictionary, got: bool, who: String) -> void:
	if got and browsing:
		Toast.show_toast("%s walks off with the %s." % [who, ItemDB.display_name(e.inst)], "bad")
	elif browsing:
		Toast.show_toast("%s reaches for it... and finds your name on it." % who, "good", "bag")
	_refresh()

func _check_time() -> void:
	if GameState.minutes_left_today() <= 0 and browsing:
		browsing = false
		if basket.is_empty():
			_closed.emit(_outcome_without_buying())
		else:
			checkout()

# ------------------------------------------------------------------------------------------- checkout
func checkout() -> void:
	if basket.is_empty() or _haggle != null:
		return
	browsing = false
	_hud.visible = false
	_top.show_back = false
	for rid in rooms:
		rooms[rid].visible = false
	var hv = HaggleView.new()
	hv.setup(basket)
	_haggle = hv
	_stage.add_child(hv)
	phase_changed.emit("haggle")
	var res: Dictionary = await hv.finished
	if not is_instance_valid(self):
		return
	GameState.advance_time(10)
	var got: Array = res.get("entries", []) if str(res.outcome) == "bought" else []
	var paid := int(res.get("paid", 0))
	if str(res.outcome) == "bought" and not got.is_empty():
		if not GameState.spend(paid, "Estate sale: the Reyes house"):
			got = []
		else:
			var tags := 0
			for e in got:
				tags += int(e.price)
			var left := paid
			for i in got.size():
				var e: Dictionary = got[i]
				var share := int(round(float(paid) * int(e.price) / maxf(1.0, tags)))
				if i == got.size() - 1:
					share = left
				left -= share
				var inst: Dictionary = e.inst
				inst["paid"] = maxi(0, share)
				inst["source"] = "estate"
				inst.erase("ask_price")
				GameState.add_item(inst)
				e.state = "bought"
	for nm in res.get("left", []):
		if str(nm).find("creamer") >= 0 and not real_e.is_empty() and str(real_e.state) != "bought":
			GameState.set_flag("creamer_left_with_family", 1)
	hv.queue_free()
	_haggle = null
	_top.refresh()
	var has_real: bool = not real_e.is_empty() and str(real_e.state) == "bought"
	var has_fake: bool = not fake_e.is_empty() and str(fake_e.state) == "bought"
	var oc := ""
	if has_real:
		oc = "sleeper" if GameState.flag("creamer_quiet") and not bool(real_e.get("shown", false)) else "bought_real"
		if oc == "bought_real":
			GameState.set_flag("marisol_creamer_sold", 1)
	elif has_fake and not bool(fake_e.get("shown", false)):
		oc = "bought_fake"
	elif got.is_empty() and str(res.outcome) != "bought":
		oc = _outcome_without_buying(true)
	else:
		oc = _outcome_without_buying()
	_closed.emit(oc)

func _outcome_without_buying(walked := false) -> String:
	if GameState.flag("creamer_left_with_family"):
		return "kept"
	return "walked" if walked else "nothing"

func _on_back() -> void:
	if not browsing or _haggle != null:
		return
	browsing = false
	var body := "Marisol will put your basket back on the tables." if not basket.is_empty() else "The sale's still going. The line on the lawn is not getting shorter."
	var ok: bool = await ConfirmDialog.ask("Leave the Reyes house?", body, "Head home", "Keep looking", "rose")
	if not is_instance_valid(self):
		return
	if ok:
		basket.clear()
		_closed.emit(_outcome_without_buying())
	else:
		browsing = true

# ------------------------------------------------------------------------------------------- examine card
## A closer look: the piece large, Rosalind's tells on the left, what you actually see on the right.
class ExamineCard extends PModal:
	var entry: Dictionary

	func _init() -> void:
		super._init()
		panel_size = Vector2(900, 0)

	func _build() -> void:
		var inst: Dictionary = entry.inst
		var real := bool(inst.get("authentic", true))
		heading("A closer look")
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 22)
		body.add_child(row)
		var fr := Panel.new()
		fr.custom_minimum_size = Vector2(240, 240)
		fr.add_theme_stylebox_override("panel", Palette.sb_flat(Palette.PAPER_LIGHT, Palette.PAPER_SHADE, 2, 12))
		row.add_child(fr)
		var a := ItemDB.make_art(inst, 256)
		a.custom_minimum_size = Vector2.ZERO
		a.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		a.offset_left = 12
		a.offset_top = 12
		a.offset_right = -12
		a.offset_bottom = -12
		fr.add_child(a)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 8)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(v)
		v.add_child(Palette.label("ROSALIND'S SKETCH SAYS   ·   IN YOUR HAND", Palette.font_ui_black, 16, Palette.PLUM))
		var rows: Array
		if real:
			rows = [["Thumb-dent in the spout", "There. A potter's thumb, pressed in wet clay.", true],
				["Gilt rim worn thin", "Worn to nothing where lips touched it.", true],
				["Spur mark pressed in", "Under eighty years of dust: three petals and LPW, pressed deep.", true],
				["River green", "Darker in the crevices, like water over stones.", true]]
		else:
			rows = [["Thumb-dent in the spout", "None. The spout is moulded, smooth as a bar of soap.", false],
				["Gilt rim worn thin", "Bright and even. Nobody ever drank from this.", false],
				["Spur mark pressed in", "Printed on. A decal, slightly crooked. 'Souvenir of Larkspur Falls' underneath.", false],
				["River green", "Bottle green, flat, and it's heavy and cold in the hand.", false]]
		for r in rows:
			var h := HBoxContainer.new()
			h.add_theme_constant_override("separation", 10)
			v.add_child(h)
			var mk := Label.new()
			mk.text = "✓" if r[2] else "✗"
			mk.add_theme_font_override("font", Palette.font_ui_black)
			mk.add_theme_font_size_override("font_size", 24)
			mk.add_theme_color_override("font_color", Palette.ink(Palette.MONEY) if r[2] else Palette.ink(Palette.DANGER))
			mk.custom_minimum_size.x = 24
			h.add_child(mk)
			var tv := VBoxContainer.new()
			tv.add_theme_constant_override("separation", -2)
			h.add_child(tv)
			tv.add_child(Palette.label(str(r[0]), Palette.font_hand, 21, Palette.INK_SOFT))
			var t := Palette.label(str(r[1]), Palette.font_body, 17, Palette.INK)
			t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			t.custom_minimum_size.x = 500
			tv.add_child(t)
		var verdict := "This is Abuela's creamer. The one Rosalind drew." if real else "A gift-shop copy. 1970s, by the decal. Somebody's souvenir."
		var vl := Palette.label(verdict, Palette.font_title_bold, 24, Palette.ink(Palette.MONEY) if real else Palette.ink(Palette.DANGER))
		vl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vl.custom_minimum_size.x = 820
		body.add_child(vl)
		if GameState.has_perk("keen_eye") or GameState.has_perk("spec_glass_ceramics"):
			var mv := ItemDB.market_value(inst)
			body.add_child(Palette.label("Your eye says: worth about %s as it stands." % Palette.money_str(mv), Palette.font_hand, 20, Palette.ink(Palette.TEAL)))
		var b := BrassButton.make("Put it down", "teal", 260, 68)
		b.pressed.connect(func(): close(true))
		var cc := CenterContainer.new()
		cc.add_child(b)
		body.add_child(cc)
