extends Control
## Live bidding on one storage unit (P5). Gus calls it from the right, the rivals stand along the rope line
## in the middle, your hint card (unit facts + what your flashlight caught + your gut range) on the left,
## the chalk board shows the bid, who holds it and the going-once / going-twice / sold lamps.
##
## Rivals are little state machines: a private max for this unit (their own noisy estimate x appetite,
## capped by what's left of their budget), a style that sets WHEN they bid (steady / aggressive jump-bidder /
## sniper who waits for "going twice" / poised / volume buyer) and tells: when near their max they show
## their nervous tic... unless they're a bluffer, who may look calm instead, or fake the tic early.
## The auction_nerve perk adds a "read" line that says what a tell really means.
##   setup(unit, rivals:Array[id], rival_state:Dictionary, hint:Dictionary)
##   signal finished(result: {winner:String ("you"|rival id|""), price:int})

signal finished(result: Dictionary)

const AData := preload("res://scenes/venues/auction/auction_data.gd")
const RivalBust := preload("res://scenes/venues/auction/rival_bust.gd")
const Bubble := preload("res://scenes/venues/auction/bubble.gd")

const T_ONCE := 2.7
const T_TWICE := 4.5
const T_SOLD := 6.3

var unit: Dictionary = {}
var rival_ids: Array = []
var rival_state: Dictionary = {}    # id -> {budget_left:int}
var hint: Dictionary = {}           # {notes:[String], gut_lo, gut_hi, unseen:int}
var speed := 1.0                    # shot scripts may speed things up

var bid := 0
var leader := ""
var ask := 0
var t := 0.0
var call_stage := 0
var lowered := 0
var done := false
var rng := RandomNumberGenerator.new()
var R: Dictionary = {}              # id -> runtime rival dict
var busts: Dictionary = {}
## Small enough that a raised hand clears the podium and hanging arms stay behind it.
const GUS_Y := 32.0
var _gus_tex: TextureRect
var _gus_expr := ""
var _gus_bubble
var _bubbles: Dictionary = {}
var _board: Control
var _fg: Control
var _bid_btn: BrassButton
var _jump_btn: BrassButton
var _drop_btn: BrassButton
var _status: Label
var _you_out := false
var _sold_a := 0.0
var _flash := 0.0
var _t_anim := 0.0
var _history: Array = []
var _last_drop := -9.0
var _reset_a := 0.0
var _tell_focus := ""

func setup(u: Dictionary, rivals: Array, rstate: Dictionary, h: Dictionary) -> void:
	unit = u
	rival_ids = rivals
	rival_state = rstate
	hint = h

func _ready() -> void:
	ScreenFit.centre(self, true)
	add_to_group("chat_quiet")
	add_to_group("toasts_wait")   # nor a message over the board while the hammer's coming down
	Toast.make_way()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	rng.seed = int(unit.get("seed", 7)) + 31
	_build()
	_init_rivals()
	await get_tree().create_timer(0.6).timeout
	_open_bidding()

# ------------------------------------------------------------------------------------------- build
func _build() -> void:
	var bg := TextureRect.new()
	bg.texture = load("res://art/backgrounds/storage_facility.svg")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var dim := Control.new()
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# the yard and the dusk fill the screen behind the rope and Gus
	var fill := func():
		for c in [bg, dim]:
			var w := ScreenFit.whole(self)
			c.position = w.position
			c.size = w.size
	fill.call()
	get_viewport().size_changed.connect(fill)
	dim.draw.connect(func():
		# dusk wash so the UI reads: darker at the top and bottom, warm in the middle
		var c := PackedColorArray([Color(Palette.NIGHT, 0.62), Color(Palette.NIGHT, 0.62), Color(Palette.NIGHT, 0.3), Color(Palette.NIGHT, 0.3)])
		dim.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(dim.size.x, 0), Vector2(dim.size.x, dim.size.y - 320), Vector2(0, dim.size.y - 320)]), c)
		var c2 := PackedColorArray([Color(Palette.NIGHT, 0.3), Color(Palette.NIGHT, 0.3), Color(Palette.NIGHT, 0.7), Color(Palette.NIGHT, 0.7)])
		dim.draw_polygon(PackedVector2Array([Vector2(0, dim.size.y - 320), Vector2(dim.size.x, dim.size.y - 320), dim.size, Vector2(0, dim.size.y)]), c2))
	add_child(dim)
	# Gus on the right, at his podium
	var gclip := Control.new()
	gclip.clip_contents = true
	gclip.position = Vector2(848, 150)
	# (starts well left of the podium for his raised hand, and runs past 1280 for his shoulder on a wider phone)
	gclip.size = Vector2(500, 570)
	# (Gus stands a little lower than the clip top so his whole hat is in frame; his patter sits above it)
	gclip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(gclip)
	_gus_tex = TextureRect.new()
	_gus_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_gus_tex.stretch_mode = TextureRect.STRETCH_SCALE
	var gr := PersonArt.figure_rect(Vector2(112, GUS_Y), 0.53)
	_gus_tex.size = gr.size
	_gus_tex.flip_h = true
	_gus_tex.position = gr.position
	_gus_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gclip.add_child(_gus_tex)
	_set_gus("smile")
	var podium := Control.new()
	podium.mouse_filter = Control.MOUSE_FILTER_IGNORE
	podium.position = Vector2(960, 560)
	podium.size = Vector2(320, 160)
	podium.draw.connect(func():
		var top := Rect2(0, 0, 320, 26)
		podium.draw_rect(Rect2(14, 20, 300, 160), Palette.WOOD)
		podium.draw_rect(Rect2(14, 20, 300, 160), Palette.INK, false, 3.0)
		podium.draw_rect(Rect2(40, 46, 248, 120), Palette.WOOD_DARK)
		podium.draw_rect(Rect2(40, 46, 248, 120), Palette.INK, false, 2.0)
		podium.draw_rect(top, Palette.WOOD_LIGHT)
		podium.draw_rect(top, Palette.INK, false, 3.0)
		podium.draw_line(Vector2(4, 5), Vector2(316, 5), Color(Palette.GLOW, 0.5), 2.0)
		podium.draw_string(Palette.font_title_bold, Vector2(78, 120), "PELLERIN", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Palette.BRASS)
		podium.draw_string(Palette.font_ui_black, Vector2(92, 146), "AUCTIONS · EST. 1979", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Palette.BRASS_LIGHT)
		# gavel
		podium.draw_line(Vector2(210, -6), Vector2(270, 8), Palette.WOOD_DARK, 6.0)
		podium.draw_rect(Rect2(194, -20, 30, 22), Palette.WOOD_DARK)
		podium.draw_rect(Rect2(194, -20, 30, 22), Palette.INK, false, 2.0))
	add_child(podium)
	# rivals along the rope line
	var n := rival_ids.size()
	var x0 := 336.0
	var x1 := 944.0
	var gap := (x1 - x0 - n * RivalBust.W) / maxf(1.0, n - 1.0) if n > 1 else 0.0
	gap = minf(gap, 30.0)
	var total := n * RivalBust.W + (n - 1) * gap
	var start := x0 + (x1 - x0 - total) * 0.5
	var paddles := [12, 7, 33, 21, 48]
	for i in n:
		var b := RivalBust.new()
		b.setup(str(rival_ids[i]), paddles[i % paddles.size()])
		b.position = Vector2(start + i * (RivalBust.W + gap), 236)
		b.plate_w = minf(b.plate_w, RivalBust.W + gap - 4.0)
		add_child(b)
		busts[rival_ids[i]] = b
	# foreground: plates/tells/paddles, board
	_fg = Control.new()
	_fg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fg.draw.connect(_draw_fg)
	add_child(_fg)
	_board = Control.new()
	_board.position = Vector2(336, 96)
	_board.size = Vector2(564, 140)
	_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board.draw.connect(_draw_board)
	add_child(_board)
	_build_hint_card()
	_build_controls()
	# bubbles on top of everything
	for id in rival_ids:
		var bb = Bubble.new()
		bb.max_w = 240
		bb.min_x = 340.0
		bb.min_y = 212.0   # under the figures on the board
		bb.font_size = 17
		bb.speed = 140.0
		add_child(bb)
		_bubbles[id] = bb
	_gus_bubble = Bubble.new()
	_gus_bubble.max_w = 372
	_gus_bubble.min_x = 900.0
	_gus_bubble.font_size = 19
	_gus_bubble.speed = 280.0
	add_child(_gus_bubble)

func _set_gus(e: String) -> void:
	if e == _gus_expr:
		return
	_gus_expr = e
	_gus_tex.texture = load("res://art/characters/gus/%s.svg" % e)

func _build_hint_card() -> void:
	var card := PaperPanel.new()
	card.look = "card"
	card.tape = true
	card.padding = 18
	card.seed = int(unit.get("seed", 3)) % 50
	card.position = Vector2(14, 98)
	card.custom_minimum_size = Vector2(306, 604)
	card.size = card.custom_minimum_size
	card.rotation = -0.012
	add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	card.add_child(v)
	var cap := Palette.label(str(unit.get("size_label", "")).to_upper(), Palette.font_ui_black, 16, Palette.ink(Palette.ROSE))
	v.add_child(cap)
	v.add_child(Palette.label("Unit " + str(unit.get("label", "")), Palette.font_title_bold, 32, Palette.INK))
	var facts := RichTextLabel.new()
	facts.bbcode_enabled = true
	facts.fit_content = true
	facts.scroll_active = false
	facts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	facts.custom_minimum_size.x = 268
	facts.add_theme_font_override("normal_font", Palette.font_ui_semibold)
	facts.add_theme_font_override("bold_font", Palette.font_ui_black)
	facts.add_theme_font_size_override("normal_font_size", 16)
	facts.add_theme_font_size_override("bold_font_size", 16)
	facts.add_theme_color_override("default_color", Palette.INK_SOFT)
	facts.text = "Rent unpaid since [b]%s[/b] · [color=#b84a3a]%d mo.[/color]\nTenant since: [b]%d[/b]" % [unit.paid_month, unit.behind, unit.since]
	v.add_child(facts)
	var quote := RichTextLabel.new()
	quote.bbcode_enabled = true
	quote.fit_content = true
	quote.scroll_active = false
	quote.mouse_filter = Control.MOUSE_FILTER_IGNORE
	quote.custom_minimum_size.x = 268
	quote.add_theme_font_override("normal_font", Palette.font_body_italic)
	quote.add_theme_font_size_override("normal_font_size", 16)
	quote.add_theme_color_override("default_color", Palette.INK)
	quote.add_theme_constant_override("line_separation", 1)
	quote.text = "“%s” [font_size=16][color=#94622e]— Gus[/color][/font_size]" % str(unit.gus)
	v.add_child(quote)
	v.add_child(_rule())
	var notes: Array = hint.get("notes", [])
	var tot := int(hint.get("total", notes.size() + int(hint.get("unseen", 0))))
	v.add_child(Palette.label("YOUR FLASHLIGHT CAUGHT %d OF %d" % [notes.size(), tot], Palette.font_ui_black, 14, Palette.ink(Palette.TEAL)))
	var shown := 0
	var cap_n := 6 if notes.size() <= 6 else 5
	for nt in notes:
		if shown >= cap_n:
			break
		var l := Palette.label("• " + str(nt), Palette.font_hand, ScreenFit.text_size(Palette.font_hand, "• " + str(nt), 268, 19, 15), Color("#3a2c22"))
		l.clip_text = true
		l.custom_minimum_size.x = 268
		v.add_child(l)
		shown += 1
	if notes.size() > shown:
		v.add_child(Palette.label("  …plus %d more you noted" % (notes.size() - shown), Palette.font_hand, 18, Palette.INK_SOFT))
	if notes.is_empty():
		v.add_child(Palette.label("Nothing. You saw nothing.", Palette.font_hand, 19, Palette.INK_SOFT))
	var unseen := tot - notes.size()
	if unseen > 0:
		v.add_child(Palette.label("+ %d thing%s you never got the light on" % [unseen, "" if unseen == 1 else "s"], Palette.font_ui_bold, 14, Palette.ink(Palette.ROSE)))
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(sp)
	v.add_child(_rule())
	v.add_child(Palette.label("YOUR GUT SAYS IT'S WORTH", Palette.font_ui_black, 16, Palette.ink(Palette.MONEY)))
	var gut := Palette.label("%s – %s" % [Palette.money_str(int(hint.get("gut_lo", 0))), Palette.money_str(int(hint.get("gut_hi", 0)))], Palette.font_title_bold, 30, Palette.ink(Palette.MONEY))
	v.add_child(gut)
	_status = Palette.label("", Palette.font_ui_bold, 16, Palette.INK_SOFT)
	v.add_child(_status)
	_update_status()

func _rule() -> Control:
	var r := Control.new()
	r.custom_minimum_size = Vector2(0, 10)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.draw.connect(func(): r.draw_line(Vector2(0, 5), Vector2(r.size.x, 5), Color(Palette.BRASS_DARK, 0.6), 1.5))
	return r

func _build_controls() -> void:
	var strip := PaperPanel.new()
	strip.look = "plain"
	strip.padding = 12
	strip.seed = 77
	strip.position = Vector2(336, 600)
	strip.custom_minimum_size = Vector2(608, 104)
	strip.size = strip.custom_minimum_size
	add_child(strip)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	strip.add_child(row)
	_drop_btn = BrassButton.make("Drop out", "rose", 150, 76)
	_drop_btn.pressed.connect(_on_drop)
	row.add_child(_drop_btn)
	_jump_btn = BrassButton.make("Jump", "wood", 180, 76)
	_jump_btn.pressed.connect(_on_jump)
	row.add_child(_jump_btn)
	_bid_btn = BrassButton.make("Bid", "teal", 238, 76)
	_bid_btn.icon_name = "coin"
	_bid_btn.font_size = 24
	_bid_btn.pressed.connect(_on_bid)
	row.add_child(_bid_btn)
	_refresh_buttons()

# ------------------------------------------------------------------------------------------- rivals
func _init_rivals() -> void:
	# rivals bid on what they can see from the doorway (a standout boxed at the back is anyone's guess)
	var tv := float(unit.get("visible_value", unit.get("true_value", 100)))
	for id in rival_ids:
		var d: Dictionary = AData.RIVALS[id]
		var acc := float(d.acc)
		var est := tv * (1.0 + rng.randf_range(-acc, acc * 0.7))
		var like := 1.15 if d.likes.has(unit.theme) else 0.85
		if d.style == "volume" and str(unit.size) in ["10x10", "10x15"]:
			like *= 1.15
		# rivals leave room for their own margin: they stop around half of what they can see, so a won
		# unit pays ~1.5-2x on average (the standout, when there is one, is on top)
		var app := rng.randf_range(0.38, 0.64)
		if id == "vivian" and bool(unit.get("jackpot", false)):
			# Vivian has a nose for a standout: she pushes harder than what she can see justifies
			app = 0.8
			est = tv * rng.randf_range(1.0, 1.15)
		var budget := int(rival_state.get(id, {}).get("budget_left", int(d.budget)))
		var mx := mini(int(est * like * app), budget)
		R[id] = {"id": id, "d": d, "max": AData.nice(float(mx)), "out": false, "drop_at": -1.0, "bid_at": -1.0,
			"bid_amt": 0, "tell": ""}

func _next_amount() -> int:
	return ask if bid == 0 else bid + AData.increment(bid)

func _open_bidding() -> void:
	var tv := float(unit.get("visible_value", unit.get("true_value", 100)))
	ask = AData.nice(maxf(20.0, tv * rng.randf_range(0.12, 0.2)))
	_gus_say(AData.gus_open(rng, ask), "smile")
	_schedule_all()
	_refresh_buttons()

## After any change of the high bid, every rival still in decides what to do this round.
func _schedule_all() -> void:
	var nxt := _next_amount()
	for id in R:
		var r: Dictionary = R[id]
		r.bid_at = -1.0
		r.drop_at = -1.0
		if r.out or leader == id:
			continue
		if nxt <= int(r.max):
			var st := str(r.d.style)
			var dl := 1.0
			# far from their limit they snap back fast; close to it they hesitate (a tell in itself)
			var room := clampf((float(r.max) - float(nxt)) / maxf(1.0, float(r.max)), 0.0, 1.0)
			var hes := lerpf(1.5, 0.45, room)
			match st:
				"aggressive":
					dl = rng.randf_range(0.3, 0.8) * hes
				"sniper":
					dl = rng.randf_range(T_ONCE + 0.5, T_SOLD - 0.6) if (bid > 0 and room < 0.5) else rng.randf_range(0.8, 1.8) * hes
				"poised":
					dl = rng.randf_range(0.8, 1.9) * hes
				"volume":
					dl = rng.randf_range(0.6, 1.5) * hes
				_:
					dl = rng.randf_range(0.7, 1.5) * hes
			# a two-way war slows right down: they let Gus get into his call before answering, so the
			# countdown climbs, then snaps back on every fresh bid
			if _parties() <= 3 and bid > 0:
				dl = maxf(dl * 1.5, rng.randf_range(1.4, T_ONCE + 0.9))
			r.bid_at = dl
			var amt := nxt
			if rng.randf() < float(r.d.jump) + (0.3 if room > 0.55 else 0.0) and bid > 0:
				var j := bid + AData.increment(bid) * rng.randi_range(2, 4)
				if j <= int(r.max):
					amt = j
			r.bid_amt = amt
		elif bid > 0:
			# they mull it over (with their tic showing) before they fold
			r.drop_at = rng.randf_range(1.8, 3.0) if _parties() <= 3 else rng.randf_range(0.9, 2.3)
		_update_tell(id)

## Everyone still in this unit, you included.
func _parties() -> int:
	var n := 0 if _you_out else 1
	for id in R:
		if not R[id].out:
			n += 1
	return n

func _update_tell(id: String) -> void:
	var r: Dictionary = R[id]
	var b = busts[id]
	if r.out:
		b.set_tell("")
		return
	var mx := float(r.max)
	var room := (mx - float(_next_amount())) / maxf(mx, 1.0)
	var bluff := float(r.d.bluff)
	var war := _parties() <= 2 and bid > 0
	var kind := ""
	if room < 0.22:
		kind = "bluff_calm" if (rng.randf() < bluff and str(r.d.tell_bluff) != "") else "near"
	elif bid > 0 and rng.randf() < (maxf(bluff, 0.35) + 0.2 if war else bluff * 0.3):
		kind = "bluff_near"
	if kind == r.tell:
		return
	r.tell = kind
	if kind != "":
		_tell_focus = id
	var nerve := GameState.has_perk("auction_nerve")
	var who := str(r.d.short)
	match kind:
		"near":
			b.set_tell("%s %s." % [who, r.d.tell_near], "Read: near limit" if nerve else "", Palette.DANGER, kind)
			b.set_expr("worried")
		"bluff_near":
			b.set_tell("%s %s." % [who, r.d.tell_near], "Read: bluff, has room" if nerve else "", Palette.PLUM, kind)
			b.set_expr("worried")
		"bluff_calm":
			b.set_tell("%s %s." % [who, r.d.tell_bluff], "Read: bluff, tapped" if nerve else "", Palette.TEAL, kind)
			b.set_expr("smile")
		_:
			b.set_tell("")
			if b.expr != "neutral" and b.expr != "thinking":
				b.set_expr("thinking" if rng.randf() < 0.5 else "neutral")

## One full tell card at a time (the freshest); the others wear a "!" badge until it's their turn.
func _apply_focus() -> void:
	if _tell_focus == "" or not busts.has(_tell_focus) or busts[_tell_focus].tell_text == "" or busts[_tell_focus].out:
		_tell_focus = tell_showing()
	for id in busts:
		busts[id].focus = (id == _tell_focus)

## Shot/test helper: the first rival currently showing a tell ("" if none).
func tell_showing() -> String:
	for id in busts:
		if busts[id].tell_text != "" and not busts[id].out:
			return str(id)
	return ""

func _rival_bid(id: String, amt: int) -> void:
	var jumped := amt > _next_amount()
	_place_bid(id, amt)
	var b = busts[id]
	b.raise_paddle()
	if jumped:
		_rival_says(id, AData.banter(rng, id, "jump"))
	elif rng.randf() < 0.35:
		_rival_says(id, AData.banter(rng, id, "bid"))

func _rival_drop(id: String) -> void:
	var r: Dictionary = R[id]
	r.out = true
	r.bid_at = -1.0
	r.drop_at = -1.0
	busts[id].set_out(true)
	busts[id].set_expr("annoyed")
	_rival_says(id, AData.banter(rng, id, "out"))
	PSfx.play("page", 0.7, -8.0)

func _rival_says(id: String, txt: String) -> void:
	if txt == "":
		return
	var b = busts[id]
	# one rival talks at a time, so bubbles never stack on top of each other
	for k in _bubbles:
		if k != id:
			_bubbles[k].clear()
	_bubbles[id].say(txt, b.head_point() - _bubbles[id].global_position + Vector2(-30, -6), 1.8, "down_right", Palette.INK)

# ------------------------------------------------------------------------------------------- bidding
func _place_bid(who: String, amt: int) -> void:
	if call_stage > 0 or t > 1.4:
		_reset_a = 1.0
	bid = amt
	leader = who
	t = 0.0
	call_stage = 0
	_flash = 1.0
	_history.append([who, amt])
	for id in busts:
		busts[id].leading = (id == who)
	var nm := "the newcomer" if who == "you" else str(R[who].d.short)
	_gus_say(AData.gus_call(rng, bid, _next_amount(), nm), "laugh" if rng.randf() < 0.3 else "smile")
	PSfx.play("blip", 1.0 + minf(0.6, bid / 2000.0), -6.0)
	_schedule_all()
	_refresh_buttons()
	_update_status()

func _on_bid() -> void:
	if done or leader == "you" or _you_out:
		return
	var nxt := _next_amount()
	if nxt > GameState.money:
		Toast.show_toast("Not enough cash for %s." % Palette.money_str(nxt), "bad")
		return
	_place_bid("you", nxt)

func _on_jump() -> void:
	if done or leader == "you" or _you_out or bid == 0:
		return
	var j := _jump_amount()
	if j > GameState.money:
		Toast.show_toast("Not enough cash to jump to %s." % Palette.money_str(j), "bad")
		return
	_place_bid("you", j)
	# a confident jump rattles the steadier bidders a little
	for id in R:
		var r: Dictionary = R[id]
		if not r.out and str(r.d.style) in ["steady", "sniper", "volume"]:
			r.max = AData.nice(float(r.max) * 0.94)
	_schedule_all()

func _jump_amount() -> int:
	var base_b := maxi(bid, ask)
	return base_b + AData.increment(base_b) * 4

func _on_drop() -> void:
	if done:
		return
	_you_out = true
	_refresh_buttons()
	if leader == "":
		# nobody bid yet and you walked away: let the rivals settle it
		pass
	_gus_say("The newcomer's out! %s, do I hear %s?" % [Palette.money_str(maxi(bid, ask)), Palette.money_str(_next_amount())], "neutral")

func _refresh_buttons() -> void:
	if _bid_btn == null:
		return
	var nxt := _next_amount()
	if done:
		_bid_btn.text = "Sold!"
		_bid_btn.disabled = true
		_jump_btn.text = "Jump"
		_jump_btn.disabled = true
		_drop_btn.disabled = true
		return
	if _you_out:
		_bid_btn.text = "You're out"
		_bid_btn.disabled = true
		_jump_btn.text = "Jump"
		_jump_btn.disabled = true
		_drop_btn.disabled = true
		_drop_btn.text = "Out"
		return
	if leader == "you":
		_bid_btn.text = "You're high!"
		_bid_btn.disabled = true
		_jump_btn.text = "Jump"
		_jump_btn.disabled = true
	else:
		_bid_btn.text = "Bid %s" % Palette.money_str(nxt)
		_bid_btn.disabled = nxt > GameState.money
		_jump_btn.text = "Jump %s" % Palette.money_str(_jump_amount())
		_jump_btn.disabled = bid == 0 or _jump_amount() > GameState.money
	_drop_btn.disabled = leader == "you"

func _update_status() -> void:
	if _status == null:
		return
	var s := "Cash on hand: %s" % Palette.money_str(GameState.money)
	_status.text = s

func _gus_say(txt: String, e := "") -> void:
	if e != "":
		_set_gus(e)
	_gus_bubble.say(txt, Vector2(1112, 182), 3.2, "down_right", Palette.cast_color("gus"))

func _process(delta: float) -> void:
	_t_anim += delta
	_flash = maxf(0.0, _flash - delta * 2.5)
	_reset_a = maxf(0.0, _reset_a - delta * 0.9)
	_apply_focus()
	_gus_tex.position.y = GUS_Y + sin(PatinaSettings.loop_time(_t_anim) * 2.2) * 2.0
	if done:
		_sold_a = minf(1.0, _sold_a + delta * 3.0)
		_board.queue_redraw()
		_fg.queue_redraw()
		return
	# Relaxed timers slows the whole call, rivals included, so they bid just as they would have
	var slow := 1.0 if _you_out else PatinaSettings.extra_time()
	var dt := delta * speed * (2.6 if _you_out else 1.0) / slow
	t += dt
	# rivals act
	var first := ""
	var first_t := 999.0
	for id in R:
		var r: Dictionary = R[id]
		if r.out:
			continue
		if float(r.drop_at) >= 0.0 and t >= float(r.drop_at):
			if _t_anim - _last_drop < 1.3 * slow:
				r.drop_at = t + 0.7
			else:
				_last_drop = _t_anim
				_rival_drop(id)
			continue
		if float(r.bid_at) >= 0.0 and t >= float(r.bid_at) and float(r.bid_at) < first_t:
			first = id
			first_t = float(r.bid_at)
	if first != "":
		_rival_bid(first, int(R[first].bid_amt))
	# Gus calls it
	if bid == 0:
		if t > 3.4:
			if _you_out or lowered >= 2:
				_finish("", 0)
				return
			lowered += 1
			ask = AData.nice(float(ask) * 0.7)
			t = 0.0
			_gus_say("Come on, folks! %s, then. %s to open!" % [Palette.money_str(ask), Palette.money_str(ask)], "annoyed")
			_schedule_all()
			_refresh_buttons()
	else:
		if call_stage == 0 and t >= T_ONCE:
			call_stage = 1
			_gus_say("%s going once..." % Palette.money_str(bid), "thinking")
			PSfx.play("click", 0.7, -4.0)
		elif call_stage == 1 and t >= T_TWICE:
			call_stage = 2
			_gus_say("Going twice! Last call at %s!" % Palette.money_str(bid), "surprised")
			PSfx.play("click", 0.6, -2.0)
		elif call_stage == 2 and t >= T_SOLD:
			_finish(leader, bid)
			return
	_board.queue_redraw()
	_fg.queue_redraw()

func _finish(who: String, price: int) -> void:
	done = true
	_refresh_buttons()
	for id in busts:
		busts[id].set_tell("")
	if who == "":
		_gus_say("No takers? Unit %s goes back to the bank. Moving on!" % unit.label, "annoyed")
		PSfx.play("error", 1.0, -6.0)
	elif who == "you":
		_gus_say("SOLD! To the newcomer, %s! Enjoy it, friend!" % Palette.money_str(price), "laugh")
		PSfx.play("coin", 1.0, 0.0)
		for id in busts:
			busts[id].set_expr("annoyed" if rng.randf() < 0.5 else "surprised")
		if R.has("vivian") and rng.randf() < 0.8:
			_rival_says("vivian", AData.banter(rng, "vivian", "lose_to_you"))
		else:
			var any: String = rival_ids[rng.randi() % rival_ids.size()]
			_rival_says(any, AData.banter(rng, any, "lose_to_you"))
	else:
		_gus_say("SOLD! %s takes it for %s!" % [str(R[who].d.short), Palette.money_str(price)], "laugh")
		PSfx.play("chime", 0.8, -4.0)
		busts[who].set_expr("smile")
		_rival_says(who, AData.banter(rng, who, "win"))
	await get_tree().create_timer(2.6).timeout
	finished.emit({"winner": who, "price": price})

# ------------------------------------------------------------------------------------------- drawing
func _draw_fg() -> void:
	for id in busts:
		if id != _tell_focus:
			busts[id].draw_overlay(_fg, busts[id].position)
	if busts.has(_tell_focus):
		busts[_tell_focus].draw_overlay(_fg, busts[_tell_focus].position)

func _draw_board() -> void:
	var r := Rect2(Vector2.ZERO, _board.size)
	# wooden frame + chalk slate
	Palette.draw_round_rect(_board, Rect2(r.position + Vector2(0, 5), r.size), 10, Color(0, 0, 0, 0.35))
	Palette.draw_round_rect(_board, r, 10, Palette.WOOD, Palette.INK, 3)
	var s := r.grow(-12)
	Palette.draw_round_rect(_board, s, 6, Color("#2c3a33"), Palette.INK, 2)
	_board.draw_line(s.position + Vector2(8, 6), s.position + Vector2(s.size.x - 8, 6), Color(1, 1, 1, 0.06), 6.0)
	var chalk := Color("#f1ede2")
	_board.draw_string(Palette.font_ui_black, s.position + Vector2(18, 28), "UNIT %s · CURRENT BID" % unit.label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(chalk, 0.7))
	var amt := bid if bid > 0 else ask
	var amt_s := Palette.money_str(amt)
	var big := 62
	var col := chalk.lerp(Palette.GLOW, _flash)
	if bid == 0:
		col = Color(chalk, 0.55)
	_board.draw_string(Palette.font_hand, s.position + Vector2(18, 92), amt_s, HORIZONTAL_ALIGNMENT_LEFT, -1, big, col)
	var aw := Palette.font_hand.get_string_size(amt_s, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
	var who := ""
	if bid == 0:
		who = "asking to open"
	elif leader == "you":
		who = "— YOU hold it"
	else:
		who = "— %s" % str(R[leader].d.short)
	_board.draw_string(Palette.font_hand, s.position + Vector2(30 + aw, 88), who, HORIZONTAL_ALIGNMENT_LEFT, 250, 28, Palette.GLOW if leader == "you" else Color(chalk, 0.85))
	# lamps: once / twice / sold
	var labels := ["ONCE", "TWICE", "SOLD"]
	for i in 3:
		var c := s.position + Vector2(s.size.x - 160 + i * 54, 40)
		var on := (call_stage > i) or (done and bid > 0)
		if i == 2:
			on = done and bid > 0
		var lc := Palette.DANGER if i == 2 else Palette.GLOW
		if on:
			Palette.draw_glow(_board, c, 26, Color(lc, 0.5), 6)
		_board.draw_circle(c, 13, lc if on else Color(0.25, 0.27, 0.25))
		_board.draw_arc(c, 13, 0, TAU, 24, Palette.INK, 2.0, true)
		var ts := Palette.font_ui_black.get_string_size(labels[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		_board.draw_string(Palette.font_ui_black, c + Vector2(-ts * 0.5, 32), labels[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(chalk, 0.85 if on else 0.45))
	# countdown chalk line
	if bid > 0 and not done:
		var frac := clampf(t / T_SOLD, 0.0, 1.0)
		var bar := Rect2(s.position + Vector2(s.size.x - 178, 92), Vector2(160, 8))
		_board.draw_rect(bar, Color(chalk, 0.15))
		_board.draw_rect(Rect2(bar.position, Vector2(bar.size.x * frac, bar.size.y)), Color(Palette.DANGER.lightened(0.2) if frac > 0.7 else chalk, 0.8))
		if _reset_a > 0.0:
			var rs := "CLOCK RESET!"
			var rw := Palette.font_ui_black.get_string_size(rs, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			_board.draw_string(Palette.font_ui_black, bar.position + Vector2(bar.size.x * 0.5 - rw * 0.5, -4), rs, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(Palette.GLOW, minf(1.0, _reset_a * 1.6)))
	if done:
		var sold_txt := "SOLD!" if bid > 0 else "NO SALE"
		_board.draw_set_transform(s.get_center() + Vector2(120, 0), -0.12, Vector2.ONE * (1.4 - 0.4 * _sold_a))
		var ts2 := Palette.font_ui_black.get_string_size(sold_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 46)
		var sr := Rect2(-ts2.x * 0.5 - 16, -36, ts2.x + 32, 56)
		_board.draw_rect(sr, Color(Palette.DANGER, 0.9 * _sold_a), false, 5.0)
		_board.draw_string(Palette.font_ui_black, Vector2(-ts2.x * 0.5, 10), sold_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 46, Color(Palette.DANGER.lightened(0.15), _sold_a))
		_board.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
