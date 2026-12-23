extends Control
## Rework step 20: bidding on one lot in Hartwell's saleroom (rules: autoload/hartwells.gd "HW"). The storage
## auction's live bidding (scenes/venues/auction/bid_view.gd) moved to a city room and laid out for any width
## (1280 to 1560 and up): its call (once / twice / sold on the same clock, T_ONCE etc.), its rival styles
## (steady / aggressive jump-bidder / sniper / poised) and tells (a bluffer may look calm near the limit, or
## fake the tic early; the auction_nerve perk reads them), with the house's own rules on top:
##   the buyer's premium: every amount on the buttons and the board says what it costs you all in
##   (HW.total_for); you can't bid past what you can pay with the premium;
##   the reserve: under it the lot is passed (bought in), even if you hold the bid; a lamp says when it's met;
##   the room: the telephone, the book of commission bids, the dealers (cards along the middle, each with its
##   state always shown: no hover), the freshest tell in a strip under them, Pip at the rostrum on the right.
## Left: the lot's card (art, the house's estimate, your own read if you viewed it, your cash).
##   setup(lot)    signal finished({winner: "you" | bidder id | "", price: hammer})
## Tests / shots: speed (the clock), auto_max (bid for you up to this hammer), hold_open (no auto-close).

signal finished(result: Dictionary)

const HW := preload("res://autoload/hartwells.gd")
const T_ONCE := 2.7
const T_TWICE := 4.5
const T_SOLD := 6.3
const LEFT_W := 320.0
const PIP_W := 286.0
const CARD_H := 176.0

var lot: Dictionary = {}
var speed := 1.0
var auto_max := 0
var hold_open := false

var bid := 0
var leader := ""
var ask := 0
var t := 0.0
var call_stage := 0
var lowered := 0
var done := false
var sold_to := ""
var rng := RandomNumberGenerator.new()
var R: Dictionary = {}
var order: Array = []
var _you_out := false
var _flash := 0.0
var _sold_a := 0.0
var _t_anim := 0.0
var _last_drop := -9.0
var _tell_id := ""
var _patter := ""
var _pip_expr := ""

var _bg: TextureRect
var _pip: TextureRect
var _room: Control
var _card: PaperPanel
var _card_box: VBoxContainer
var _cash_l: Label
var _bid_btn: BrassButton
var _jump_btn: BrassButton
var _drop_btn: BrassButton
var _strip: PaperPanel
var _faces := {}

func setup(l: Dictionary) -> void:
	lot = l

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_to_group("chat_quiet")
	add_to_group("toasts_wait")   # nor a message over the board while the hammer's coming down
	Toast.make_way()
	rng.seed = hash("hwbid|%d|%d|%s" % [int(lot.get("sale", 0)), int(lot.get("n", 0)), str(GameState.stats.get("run_id", ""))])
	_build()
	_init_rivals()
	resized.connect(_layout)
	_layout()
	await get_tree().create_timer(0.5).timeout
	_open_bidding()

# ------------------------------------------------------------------------------------------- build
func _build() -> void:
	_bg = TextureRect.new()
	_bg.texture = load("res://art/backgrounds/%s.svg" % HW.BG)
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg)
	var dim := ColorRect.new()
	dim.color = Color(Palette.NIGHT, 0.45)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	_pip = TextureRect.new()
	_pip.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pip.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	_pip.flip_h = true
	_pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_pip)
	_set_pip("smile")
	# everything drawn: the rostrum, the board, the patter, the bidders, the tell strip, the line over the buttons
	_room = Control.new()
	_room.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_room.draw.connect(_draw_room)
	add_child(_room)
	_build_card()
	_strip = PaperPanel.new()
	_strip.look = "plain"
	_strip.padding = 12
	_strip.seed = 20
	add_child(_strip)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	_strip.add_child(row)
	_drop_btn = BrassButton.make("Drop out", "rose", 150, 76)
	_drop_btn.pressed.connect(_on_drop)
	row.add_child(_drop_btn)
	_jump_btn = BrassButton.make("Jump", "wood", 170, 76)
	_jump_btn.font_size = 20
	_jump_btn.pressed.connect(_on_jump)
	row.add_child(_jump_btn)
	_bid_btn = BrassButton.make("Bid", "teal", 230, 76)
	_bid_btn.icon_name = "coin"
	_bid_btn.font_size = 22
	_bid_btn.pressed.connect(_on_bid)
	row.add_child(_bid_btn)
	_refresh_buttons()

func _build_card() -> void:
	_card = PaperPanel.new()
	_card.look = "card"
	_card.tape = true
	_card.padding = 18
	_card.seed = int(lot.get("n", 3)) * 7
	_card.rotation = -0.01
	add_child(_card)
	_card_box = VBoxContainer.new()
	_card_box.add_theme_constant_override("separation", 6)
	_card.add_child(_card_box)
	var v := _card_box
	var kind := str(lot.get("kind", ""))
	var kick: String = {"star": "LOT %d  ·  A STAR LOT", "set": "LOT %d  ·  A WHOLE SET", "lark": "LOT %d  ·  LARKSPUR", "yours": "LOT %d  ·  YOURS", "wreck": "LOT %d  ·  A RESTORER'S LOT"}.get(kind, "LOT %d") % int(lot.get("n", 0))
	v.add_child(Palette.label(kick, Palette.font_ui_black, 16, Palette.ink(Palette.ROSE)))
	var nm := Palette.label(str(lot.get("name", "")), Palette.font_title_bold, 24, Palette.INK)
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nm.custom_minimum_size.x = LEFT_W - 40
	v.add_child(nm)
	var art := TextureRect.new()
	art.texture = ItemDB.art(_art_id())
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.custom_minimum_size = Vector2(LEFT_W - 40, 150)
	# the art takes what height the card has spare (no empty band under a small picture)
	art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(art)
	v.add_child(Palette.label("THE HOUSE'S ESTIMATE", Palette.font_ui_black, 16, Palette.ink(Palette.BRASS_DARK)))
	v.add_child(Palette.label("%s – %s" % [Palette.money_str(int(lot.get("lo", 0))), Palette.money_str(int(lot.get("hi", 0)))], Palette.font_title_bold, 26, Palette.INK))
	v.add_child(Palette.label("YOUR OWN READ", Palette.font_ui_black, 16, Palette.ink(Palette.MONEY)))
	if HW.viewed(lot) or kind == "lark":
		var rd := HW.read(lot) if kind != "lark" else {"lo": int(lot.lo), "hi": int(lot.hi)}
		var t2 := "%s – %s" % [Palette.money_str(int(rd.lo)), Palette.money_str(int(rd.hi))]
		if kind == "lark":
			t2 = "Rosalind's. Worth whatever it takes."
		var rl := Palette.label(t2, Palette.font_hand, 24 if kind != "lark" else 20, Palette.ink(Palette.MONEY))
		rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rl.custom_minimum_size.x = LEFT_W - 40
		v.add_child(rl)
	else:
		v.add_child(Palette.label("You didn't view it. The estimate's all you have.", Palette.font_hand, 19, Palette.INK_SOFT))
	var cond := Palette.label(HW.condition_line(lot) if HW.viewed(lot) else "", Palette.font_hand, 18, Color("#34527a"))
	cond.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cond.custom_minimum_size.x = LEFT_W - 40
	v.add_child(cond)
	var prem := Palette.label("Buyer's premium %d%%: you pay the hammer and %d%% on top." % [int(HW.PREMIUM * 100), int(HW.PREMIUM * 100)], Palette.font_ui_bold, 16, Palette.INK_SOFT)
	prem.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	prem.custom_minimum_size.x = LEFT_W - 40
	v.add_child(prem)
	_cash_l = Palette.label("", Palette.font_ui_black, 16, Palette.INK)
	v.add_child(_cash_l)

func _art_id() -> String:
	var insts: Array = lot.get("insts", [])
	if not insts.is_empty():
		return str((insts[0] as Dictionary).get("id", lot.get("id", "")))
	return str(lot.get("id", ""))

# ------------------------------------------------------------------------------------------- layout
func _W() -> float:
	return maxf(size.x, 1280.0)

func _mid() -> Vector2:
	# the room's middle: between the lot card and Pip
	return Vector2(16.0 + LEFT_W + 18.0, _W() - PIP_W - 10.0)

## Where the card and the board start: an open foldable's extra height goes above them, so the bid and its
## buttons stay together.
func _top() -> float:
	return 72.0 + maxf(0.0, size.y - 720.0)

func _layout() -> void:
	var W := _W()
	var H := maxf(size.y, 720.0)
	_card.position = Vector2(16, _top())
	_card.custom_minimum_size = Vector2(LEFT_W, H - _top() - 14)
	_card.size = _card.custom_minimum_size
	var pw := PIP_W + 40.0
	var pr := PersonArt.figure_rect(Vector2(W - pw + 10.0, H - pw * 1.5 - 50.0), pw / PersonArt.BUST.size.x)
	_pip.size = pr.size
	_pip.position = pr.position
	var m := _mid()
	_strip.custom_minimum_size = Vector2(m.y - m.x, 100)
	_strip.size = _strip.custom_minimum_size
	_strip.position = Vector2(m.x, H - 100 - 14)
	_room.queue_redraw()

## The rects the room is drawn in (also read by the shots' overlap check).
func board_rect() -> Rect2:
	var m := _mid()
	return Rect2(m.x, _top(), m.y - m.x, 132)

func patter_rect() -> Rect2:
	var b := board_rect()
	return Rect2(b.position.x, b.end.y + 8, b.size.x, 48)

func cards_rect() -> Rect2:
	var p := patter_rect()
	return Rect2(p.position.x, p.end.y + 12, p.size.x, CARD_H)

func tell_rect() -> Rect2:
	var c := cards_rect()
	return Rect2(c.position.x, c.end.y + 10, c.size.x, 54)

func card_rect(i: int) -> Rect2:
	var c := cards_rect()
	var n := maxi(1, order.size())
	var gap := 10.0
	var w := minf(190.0, (c.size.x - gap * (n - 1)) / n)
	var total := w * n + gap * (n - 1)
	return Rect2(c.position.x + (c.size.x - total) * 0.5 + i * (w + gap), c.position.y, w, c.size.y)

func rostrum_rect() -> Rect2:
	var W := _W()
	var H := maxf(size.y, 720.0)
	return Rect2(W - PIP_W - 4, H - 150, PIP_W, 150)

# ------------------------------------------------------------------------------------------- rivals
func _init_rivals() -> void:
	var lim := HW.limits(lot)
	for id in lot.get("bidders", []):
		var sid := str(id)
		if not lim.has(sid) or not HW.BIDDERS.has(sid):
			continue
		R[sid] = {"id": sid, "d": HW.BIDDERS[sid], "max": int(lim[sid]), "out": false, "drop_at": -1.0, "bid_at": -1.0, "bid_amt": 0, "tell": "", "tell_text": "", "read": ""}
		order.append(sid)

func _next_amount() -> int:
	return ask if bid == 0 else bid + HW.increment(bid)

func _jump_amount() -> int:
	var b := maxi(bid, ask)
	var j := b + HW.increment(b) * 3
	# a Larkspur lot: never a jump past its top (the chain's price all in)
	if int(lot.get("top", 0)) > 0 and j > int(lot.top):
		j = maxi(int(lot.top), _next_amount())
	return j

## The reserve, when you hold the bid under it (0 = nothing to meet): one bid of exactly the reserve buys it.
func meet_amount() -> int:
	if done or leader != "you":
		return 0
	return HW.meet_reserve(lot, bid)

func _open_bidding() -> void:
	ask = HW._nice(maxf(10.0, float(lot.get("lo", 100)) * 0.5))
	if str(lot.get("kind", "")) == "lark":
		ask = HW._nice(float(lot.get("reserve", 100)) * 0.6)
	var nm := str(lot.get("name", ""))
	_say("Lot %d, the %s. I'll start at %s. %s, anywhere?" % [int(lot.get("n", 0)), nm, Palette.money_str(ask), Palette.money_str(ask)], "smile")
	_schedule_all()
	_refresh_buttons()

func _parties() -> int:
	var n := 0 if _you_out else 1
	for id in R:
		if not R[id].out:
			n += 1
	return n

func _schedule_all() -> void:
	var nxt := _next_amount()
	for id in R:
		var r: Dictionary = R[id]
		r.bid_at = -1.0
		r.drop_at = -1.0
		if r.out or leader == id:
			continue
		if nxt <= int(r.max):
			var room := clampf((float(r.max) - float(nxt)) / maxf(1.0, float(r.max)), 0.0, 1.0)
			var hes := lerpf(1.5, 0.45, room)
			var dl := 1.0
			match str(r.d.style):
				"aggressive":
					dl = rng.randf_range(0.3, 0.8) * hes
				"sniper":
					dl = rng.randf_range(T_ONCE + 0.5, T_SOLD - 0.6) if (bid > 0 and room < 0.5) else rng.randf_range(0.8, 1.8) * hes
				"poised":
					dl = rng.randf_range(0.8, 1.9) * hes
				_:
					dl = rng.randf_range(0.7, 1.5) * hes
			if _parties() <= 3 and bid > 0:
				dl = maxf(dl * 1.5, rng.randf_range(1.4, T_ONCE + 0.9))
			r.bid_at = dl
			var amt := nxt
			if bid > 0 and rng.randf() < float(r.d.jump) * (1.0 if room > 0.4 else 0.3):
				var j := bid + HW.increment(bid) * rng.randi_range(2, 3)
				if j <= int(r.max):
					amt = j
			r.bid_amt = amt
		elif bid > 0 or lowered >= 2:
			r.drop_at = rng.randf_range(1.8, 3.0) if _parties() <= 3 else rng.randf_range(0.9, 2.3)
		_update_tell(id)

func _update_tell(id: String) -> void:
	var r: Dictionary = R[id]
	if r.out:
		r.tell = ""
		r.tell_text = ""
		return
	var mx := float(r.max)
	var room := (mx - float(_next_amount())) / maxf(mx, 1.0)
	var bluff := float(r.d.bluff)
	var kind := ""
	if str(r.d.tell_near) == "":
		return
	if room < 0.2:
		kind = "bluff_calm" if (rng.randf() < bluff and str(r.d.tell_bluff) != "") else "near"
	elif bid > 0 and rng.randf() < bluff * (0.9 if _parties() <= 2 else 0.3):
		kind = "bluff_near"
	if kind == r.tell:
		return
	r.tell = kind
	var nerve := GameState.has_perk("auction_nerve")
	match kind:
		"near":
			r.tell_text = "%s." % r.d.tell_near
			r.read = "Read: near the limit" if nerve else ""
		"bluff_near":
			r.tell_text = "%s." % r.d.tell_near
			r.read = "Read: a bluff, there's room" if nerve else ""
		"bluff_calm":
			r.tell_text = "%s." % r.d.tell_bluff
			r.read = "Read: a bluff, nearly done" if nerve else ""
		_:
			r.tell_text = ""
			r.read = ""
	if kind != "":
		_tell_id = id

## Shot / test helper: who's showing a tell ("" if nobody).
func tell_showing() -> String:
	if _tell_id != "" and R.has(_tell_id) and str(R[_tell_id].tell_text) != "" and not R[_tell_id].out:
		return _tell_id
	for id in order:
		if str(R[id].tell_text) != "" and not R[id].out:
			return str(id)
	return ""

func _who(id: String) -> String:
	if id == "you":
		return "the Nest"
	match id:
		"phone":
			return "the telephone"
		"book":
			return "the book"
	return str(R[id].d.short) if R.has(id) else id

func _rival_bid(id: String, amt: int) -> void:
	_place_bid(id, amt)

func _rival_drop(id: String) -> void:
	var r: Dictionary = R[id]
	r.out = true
	r.bid_at = -1.0
	r.drop_at = -1.0
	r.tell = ""
	r.tell_text = ""
	PSfx.play("page", 0.7, -8.0)
	if id == "phone":
		_say("The telephone's out. Thank you, Margaret.", "neutral")

# ------------------------------------------------------------------------------------------- bidding
func _place_bid(who: String, amt: int) -> void:
	var was := bid
	bid = amt
	leader = who
	t = 0.0
	call_stage = 0
	_flash = 1.0
	var res := int(lot.get("reserve", 0))
	var where: String = {"you": "with you at the front", "phone": "on the telephone", "book": "with me on the book"}.get(who, "with %s" % _who(who))
	var line := "%s, %s. %s?" % [Palette.money_str(bid), where, Palette.money_str(_next_amount())]
	if was < res and bid >= res and res > 0:
		line = "%s, %s, and I'm selling. %s?" % [Palette.money_str(bid), where, Palette.money_str(_next_amount())]
	elif who == "you" and bid < res:
		line = "%s, with you at the front. I can't sell under %s. Will you meet it?" % [Palette.money_str(bid), Palette.money_str(res)]
	_say(line, "smile" if rng.randf() < 0.7 else "laugh")
	PSfx.play("blip", 1.0 + minf(0.6, bid / 6000.0), -6.0)
	_schedule_all()
	_refresh_buttons()

func can_pay(hammer: int) -> bool:
	return HW.total_for(hammer) <= GameState.money

func _on_bid() -> void:
	if done or _you_out:
		return
	if leader == "you":
		# you hold it under the reserve: meet it
		var mr := meet_amount()
		if mr <= 0:
			return
		if not can_pay(mr):
			Toast.show_toast("Not enough cash: %s with the premium." % Palette.money_str(HW.total_for(mr)), "bad")
			return
		_place_bid("you", mr)
		return
	var nxt := _next_amount()
	if not can_pay(nxt):
		Toast.show_toast("Not enough cash: %s with the premium." % Palette.money_str(HW.total_for(nxt)), "bad")
		return
	_place_bid("you", nxt)

func _on_jump() -> void:
	if done or leader == "you" or _you_out or bid == 0:
		return
	var j := _jump_amount()
	if not can_pay(j):
		Toast.show_toast("Not enough cash: %s with the premium." % Palette.money_str(HW.total_for(j)), "bad")
		return
	_place_bid("you", j)

func _on_drop() -> void:
	if done or (leader == "you" and meet_amount() <= 0):
		return
	_you_out = true
	_refresh_buttons()
	_say("The Nest shakes its head. %s, then: do I hear %s?" % [Palette.money_str(maxi(bid, ask)), Palette.money_str(_next_amount())], "neutral")

func _refresh_buttons() -> void:
	if _bid_btn == null:
		return
	var nxt := _next_amount()
	if done or _you_out:
		_bid_btn.text = "Sold" if (done and sold_to != "") else ("You're out" if _you_out else "Passed")
		_bid_btn.disabled = true
		_jump_btn.disabled = true
		_drop_btn.disabled = true
		_jump_btn.text = "Jump"
	elif leader == "you" and meet_amount() > 0:
		_bid_btn.text = "Meet the reserve %s" % Palette.money_str(meet_amount())
		_bid_btn.disabled = not can_pay(meet_amount())
		_jump_btn.text = "Jump"
		_jump_btn.disabled = true
		_drop_btn.disabled = false
	elif leader == "you":
		_bid_btn.text = "You hold it"
		_bid_btn.disabled = true
		_jump_btn.text = "Jump"
		_jump_btn.disabled = true
		_drop_btn.disabled = true
	else:
		_bid_btn.text = "Bid %s" % Palette.money_str(nxt)
		_bid_btn.disabled = not can_pay(nxt)
		_jump_btn.text = "Jump to %s" % Palette.money_str(_jump_amount())
		_jump_btn.disabled = bid == 0 or not can_pay(_jump_amount())
		_drop_btn.disabled = false
	if _cash_l:
		_cash_l.text = "Cash on hand: %s" % Palette.money_str(GameState.money)
	_room.queue_redraw()

func _say(txt: String, e := "") -> void:
	_patter = txt
	if e != "":
		_set_pip(e)
	_room.queue_redraw()

func _set_pip(e: String) -> void:
	if e == _pip_expr:
		return
	_pip_expr = e
	_pip.texture = load("res://art/characters/pip/%s.svg" % e)

func _process(delta: float) -> void:
	_t_anim += delta
	_flash = maxf(0.0, _flash - delta * 2.5)
	if done:
		_sold_a = minf(1.0, _sold_a + delta * 3.0)
		_room.queue_redraw()
		return
	# Relaxed timers slows the whole call, rivals included, so they bid just as they would have
	var slow := 1.0 if _you_out else PatinaSettings.extra_time()
	var dt := delta * speed * (2.6 if _you_out else 1.0) / slow
	t += dt
	# tests / shots: bid for the player up to auto_max
	if auto_max > 0 and not _you_out and t > 0.4:
		if leader != "you":
			var nxt := _next_amount()
			if nxt <= auto_max and can_pay(nxt):
				_place_bid("you", nxt)
			else:
				_on_drop()
		elif meet_amount() > 0 and meet_amount() <= auto_max and can_pay(meet_amount()):
			_place_bid("you", meet_amount())
	var first := ""
	var first_t := 999.0
	for id in R:
		var r: Dictionary = R[id]
		if r.out:
			continue
		if float(r.drop_at) >= 0.0 and t >= float(r.drop_at):
			if _t_anim - _last_drop < 1.1 * slow / maxf(1.0, speed):
				r.drop_at = t + 0.6
			else:
				_last_drop = _t_anim
				_rival_drop(id)
			continue
		if float(r.bid_at) >= 0.0 and t >= float(r.bid_at) and float(r.bid_at) < first_t:
			first = id
			first_t = float(r.bid_at)
	if first != "":
		_rival_bid(first, int(R[first].bid_amt))
	if bid == 0:
		if t > 3.4:
			if lowered >= 2:
				_finish("", 0)
				return
			lowered += 1
			ask = HW._nice(float(ask) * 0.75)
			t = 0.0
			_say("Nobody? %s, then. %s to start me." % [Palette.money_str(ask), Palette.money_str(ask)], "thinking")
			_schedule_all()
			_refresh_buttons()
	else:
		if call_stage == 0 and t >= T_ONCE:
			call_stage = 1
			_say("At %s, %s. Fair warning..." % [Palette.money_str(bid), {"you": "with you", "phone": "on the telephone", "book": "on the book"}.get(leader, "with " + _who(leader))], "thinking")
			PSfx.play("click", 0.7, -4.0)
		elif call_stage == 1 and t >= T_TWICE:
			call_stage = 2
			_say("All done at %s? Last time..." % Palette.money_str(bid), "surprised")
			PSfx.play("click", 0.6, -2.0)
		elif call_stage == 2 and t >= T_SOLD:
			if bid >= int(lot.get("reserve", 0)):
				_finish(leader, bid)
			else:
				_finish("", bid)
			return
	_room.queue_redraw()

func _finish(who: String, price: int) -> void:
	done = true
	sold_to = who
	_refresh_buttons()
	for id in R:
		R[id].tell_text = ""
	if who == "":
		if price > 0:
			_say("I'm sorry, it's not quite there. Passed at %s." % Palette.money_str(price), "worried")
		else:
			_say("No interest at all? Then I'll pass it. Lot %d, passed." % int(lot.get("n", 0)), "annoyed")
		PSfx.play("error", 1.0, -6.0)
	elif who == "you":
		_say("Sold, to the Nest, %s. Thank you." % Palette.money_str(price), "laugh")
		PSfx.play("coin", 1.0, 0.0)
	else:
		_say("Sold, %s, %s." % [_who(who), Palette.money_str(price)], "smile")
		PSfx.play("chime", 0.8, -4.0)
	if hold_open:
		return
	await get_tree().create_timer(2.2 / maxf(1.0, speed * 0.5)).timeout
	finished.emit({"winner": who, "price": price if who != "" else 0})

# ------------------------------------------------------------------------------------------- drawing
func _draw_room() -> void:
	var c := _room
	var ink := Palette.INK
	var chalk := Color("#f1ede2")
	# the rostrum under Pip
	var rr := rostrum_rect()
	c.draw_rect(Rect2(rr.position + Vector2(0, 18), rr.size), Color("#5a2418"))
	c.draw_rect(Rect2(rr.position + Vector2(0, 18), rr.size), ink, false, 3.0)
	c.draw_rect(Rect2(rr.position + Vector2(-8, 0), Vector2(rr.size.x + 16, 22)), Color("#8e4430"))
	c.draw_rect(Rect2(rr.position + Vector2(-8, 0), Vector2(rr.size.x + 16, 22)), ink, false, 3.0)
	var crest := rr.position + Vector2(rr.size.x * 0.5, 80)
	c.draw_circle(crest, 26, Color("#c9a24a"))
	c.draw_arc(crest, 26, 0, TAU, 32, ink, 2.0)
	var hs := "H&S"
	var hw := Palette.font_title_bold.get_string_size(hs, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	c.draw_string(Palette.font_title_bold, crest + Vector2(-hw * 0.5, 7), hs, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("#4e1f15"))
	# the gavel on the ledge
	c.draw_line(rr.position + Vector2(30, -4), rr.position + Vector2(84, 4), Color("#e2c08a"), 6.0)
	c.draw_rect(Rect2(rr.position + Vector2(14, -18), Vector2(26, 20)), Color("#e2c08a"))
	c.draw_rect(Rect2(rr.position + Vector2(14, -18), Vector2(26, 20)), ink, false, 2.0)
	# the board: green felt in a brass frame
	var b := board_rect()
	Palette.draw_round_rect(c, Rect2(b.position + Vector2(0, 5), b.size), 10, Color(0, 0, 0, 0.35))
	Palette.draw_round_rect(c, b, 10, Color("#c9a24a"), ink, 3)
	var s := b.grow(-10)
	Palette.draw_round_rect(c, s, 6, Color("#24392e"), ink, 2)
	var head := "LOT %d  ·  %s" % [int(lot.get("n", 0)), "THE BID" if bid > 0 else "TO OPEN"]
	c.draw_string(Palette.font_ui_black, s.position + Vector2(16, 26), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(chalk, 0.75))
	var amt := bid if bid > 0 else ask
	var amt_s := Palette.money_str(amt)
	var col := chalk.lerp(Palette.GLOW, _flash)
	if bid == 0:
		col = Color(chalk, 0.6)
	c.draw_string(Palette.font_hand, s.position + Vector2(16, 84), amt_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 56, col)
	var aw := Palette.font_hand.get_string_size(amt_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 56).x
	var who := "asking" if bid == 0 else ("YOU hold it" if leader == "you" else _who(leader))
	c.draw_string(Palette.font_hand, s.position + Vector2(28 + aw, 64), who, HORIZONTAL_ALIGNMENT_LEFT, maxf(60.0, s.size.x - aw - 230), 24, Palette.GLOW if leader == "you" else Color(chalk, 0.9))
	var allin := "all in %s" % Palette.money_str(HW.total_for(amt))
	c.draw_string(Palette.font_ui_bold, s.position + Vector2(28 + aw, 90), allin, HORIZONTAL_ALIGNMENT_LEFT, maxf(60.0, s.size.x - aw - 230), 16, Color(chalk, 0.7))
	# lamps: once / twice / sold, and the reserve
	var labels := ["ONCE", "TWICE", "SOLD"]
	for i in 3:
		var lc := s.position + Vector2(s.size.x - 176 + i * 54, 36)
		var on := call_stage > i
		if i == 2:
			on = done and sold_to != ""
		var lcol := Palette.DANGER if i == 2 else Palette.GLOW
		if on:
			Palette.draw_glow(c, lc, 24, Color(lcol, 0.5), 6)
		c.draw_circle(lc, 12, lcol if on else Color(0.25, 0.27, 0.25))
		c.draw_arc(lc, 12, 0, TAU, 24, ink, 2.0, true)
		var ts := Palette.font_ui_black.get_string_size(labels[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		c.draw_string(Palette.font_ui_black, lc + Vector2(-ts * 0.5, 30), labels[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(chalk, 0.85 if on else 0.45))
	var res := int(lot.get("reserve", 0))
	var met := bid >= res and bid > 0
	var rtxt := "RESERVE MET" if met else ("NO RESERVE" if res <= 0 else "RESERVE NOT MET")
	if res <= 0:
		met = true
	var rw := Palette.font_ui_black.get_string_size(rtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 20
	var rrc := Rect2(s.position + Vector2(s.size.x - 176 - 14, 84), Vector2(rw, 22))
	Palette.draw_round_rect(c, rrc, 11, Color("#2f6f73") if met else Color("#6e3226"))
	c.draw_string(Palette.font_ui_black, rrc.position + Vector2(10, 16), rtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, chalk)
	if bid > 0 and not done:
		var frac := clampf(t / T_SOLD, 0.0, 1.0)
		var bar := Rect2(s.position + Vector2(16, s.size.y - 12), Vector2(s.size.x - 32, 5))
		c.draw_rect(bar, Color(chalk, 0.15))
		c.draw_rect(Rect2(bar.position, Vector2(bar.size.x * frac, bar.size.y)), Color(Palette.DANGER.lightened(0.2) if frac > 0.7 else chalk, 0.8))
	if done:
		var st := "SOLD" if sold_to != "" else "PASSED"
		c.draw_set_transform(s.get_center() + Vector2(60, 0), -0.1, Vector2.ONE * (1.4 - 0.4 * _sold_a))
		var ts2 := Palette.font_ui_black.get_string_size(st, HORIZONTAL_ALIGNMENT_LEFT, -1, 44)
		c.draw_rect(Rect2(-ts2.x * 0.5 - 14, -34, ts2.x + 28, 52), Color(Palette.DANGER, 0.9 * _sold_a), false, 5.0)
		c.draw_string(Palette.font_ui_black, Vector2(-ts2.x * 0.5, 8), st, HORIZONTAL_ALIGNMENT_LEFT, -1, 44, Color(Palette.DANGER.lightened(0.15), _sold_a))
		c.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	# Pip's patter, on a paper slip under the board (her colour down the side)
	var p := patter_rect()
	Palette.draw_round_rect(c, p, 8, Color("#fbf5e8", 0.96), Color(ink, 0.4), 1.5)
	c.draw_rect(Rect2(p.position + Vector2(0, 6), Vector2(6, p.size.y - 12)), Palette.cast_color("pip"))
	c.draw_string(Palette.font_ui_black, p.position + Vector2(16, 20), "PIP", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.ink(Palette.cast_color("pip")))
	var fs := 19
	while fs > 14 and Palette.font_body_medium.get_string_size(_patter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > p.size.x - 70:
		fs -= 1
	c.draw_string(Palette.font_body_medium, p.position + Vector2(52, 31), _patter, HORIZONTAL_ALIGNMENT_LEFT, p.size.x - 62, fs, ink)
	# the bidders
	for i in order.size():
		_draw_bidder(c, card_rect(i), str(order[i]))
	# the freshest tell, in full
	var tr := tell_rect()
	var tid := tell_showing()
	Palette.draw_round_rect(c, tr, 8, Color(Palette.NIGHT, 0.75), Color(chalk, 0.25), 1.0)
	if tid != "":
		var r: Dictionary = R[tid]
		var tcol := Palette.DANGER.lightened(0.3)
		c.draw_string(Palette.font_ui_black, tr.position + Vector2(14, 22), "WATCH", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(chalk, 0.6))
		var tx := 26.0 + Palette.font_ui_black.get_string_size("WATCH", HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		var tw := tr.size.x - tx - 14.0
		c.draw_string(Palette.font_hand, tr.position + Vector2(tx, 24), str(r.tell_text), HORIZONTAL_ALIGNMENT_LEFT, tw, ScreenFit.text_size(Palette.font_hand, str(r.tell_text), tw, 21, 16), chalk)
		if str(r.read) != "":
			c.draw_string(Palette.font_ui_bold, tr.position + Vector2(tx, 46), str(r.read), HORIZONTAL_ALIGNMENT_LEFT, tw, ScreenFit.text_size(Palette.font_ui_bold, str(r.read), tw, 16), tcol)
	else:
		var q := "The room's quiet. Watch the bidders: a tell shows here." if not done else ""
		c.draw_string(Palette.font_hand, tr.position + Vector2(14, 34), q, HORIZONTAL_ALIGNMENT_LEFT, tr.size.x - 28, 20, Color(chalk, 0.55))
	# what the next bid costs you, over the buttons
	var nx := _next_amount()
	var line := ""
	if not done and not _you_out and leader != "you":
		line = "Your next bid: %s, %s with the premium. Cash %s." % [Palette.money_str(nx), Palette.money_str(HW.total_for(nx)), Palette.money_str(GameState.money)]
	elif leader == "you" and not done and meet_amount() > 0:
		line = "Under the reserve: meet it at %s (%s all in), or it's passed." % [Palette.money_str(meet_amount()), Palette.money_str(HW.total_for(meet_amount()))]
	elif leader == "you" and not done:
		line = "You hold it at %s: %s all in if it falls to you." % [Palette.money_str(bid), Palette.money_str(HW.total_for(bid))]
	var ly := _strip.position.y - 12.0
	c.draw_string(Palette.font_ui_bold, Vector2(tr.position.x, ly), line, HORIZONTAL_ALIGNMENT_CENTER, tr.size.x, 17, chalk)

## Kept for the whole sale: a texture nobody holds is freed before the frame shows, and the face is blank.
func _face(art: String, e: String) -> Texture2D:
	var p := art % e
	if not _faces.has(p):
		_faces[p] = load(p) if ResourceLoader.exists(p) else load(art % "neutral")
	return _faces[p]

func _draw_bidder(c: Control, r: Rect2, id: String) -> void:
	var st: Dictionary = R[id]
	var d: Dictionary = st.d
	var ink := Palette.INK
	var lead := leader == id
	var out := bool(st.out)
	var col := Color(str(d.get("color", "#6b4a6e")))
	Palette.draw_round_rect(c, Rect2(r.position + Vector2(2, 4), r.size), 10, Color(0, 0, 0, 0.3))
	Palette.draw_round_rect(c, r, 10, Palette.PAPER_LIGHT if not out else Palette.PAPER_DARK, Palette.GLOW if lead else Color(ink, 0.5), 4.0 if lead else 2.0)
	# the face: a portrait for the cast, a painted disc with an icon for the rest
	var face := Rect2(r.position + Vector2((r.size.x - 84) * 0.5, 10), Vector2(84, 84))
	var art := str(d.get("art", ""))
	c.draw_circle(face.get_center(), 44, col.darkened(0.2) if not out else Color(col, 0.35))
	if art != "":
		var e := "smile" if lead else ("annoyed" if out else ("worried" if str(st.tell) in ["near", "bluff_near"] else "neutral"))
		var tex := _face(art, e)
		if tex:
			PersonArt.draw_face(c, "rv_panama" if id == "panama" else id, tex, face.get_center(), 43.0, Color(1, 1, 1, 0.45 if out else 1.0))
	else:
		PIcons.draw(c, str(d.get("icon", "people")), face.get_center(), 42, Color(Palette.PAPER_LIGHT, 0.5 if out else 1.0))
	c.draw_arc(face.get_center(), 44, 0, TAU, 40, ink, 2.0, true)
	# the paddle (raised while they hold the bid)
	var pn := int(d.get("paddle", 0))
	if pn > 0:
		var pc := face.position + Vector2(face.size.x + 4, 8 - (10 if lead else 0))
		c.draw_circle(pc + Vector2(0, 12), 15, Color("#f2ead6"))
		c.draw_arc(pc + Vector2(0, 12), 15, 0, TAU, 24, ink, 2.0, true)
		var ps := str(pn)
		var pw := Palette.font_ui_black.get_string_size(ps, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		c.draw_string(Palette.font_ui_black, pc + Vector2(-pw * 0.5, 17), ps, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ink)
	var nm := str(d.get("short", id))
	var y := face.end.y + 22
	c.draw_string(Palette.font_ui_black, Vector2(r.position.x + 6, y), nm, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 12, 17, ink if not out else Palette.INK_SOFT)
	var sub := str(d.get("who", ""))
	# the line about who they are, whole: a size down (to 11) rather than cut off on a narrow card
	var sfs := 15
	while sfs > 11 and Palette.font_hand.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs).x > r.size.x - 12:
		sfs -= 1
	c.draw_string(Palette.font_hand, Vector2(r.position.x + 6, y + 20), sub, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 12, sfs, Palette.INK_SOFT)
	# state chip
	var chip := "HOLDS THE BID" if lead else ("OUT" if out else ("WATCH!" if str(st.tell_text) != "" else "IN"))
	var cc := Palette.GLOW.darkened(0.35) if lead else (Color("#8a7d6c") if out else (Palette.DANGER if chip == "WATCH!" else Color("#2f6f73")))
	var cw := Palette.font_ui_black.get_string_size(chip, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 18
	var crr := Rect2(Vector2(r.get_center().x - cw * 0.5, r.end.y - 32), Vector2(cw, 22))
	Palette.draw_round_rect(c, crr, 11, cc)
	c.draw_string(Palette.font_ui_black, crr.position + Vector2(9, 16), chip, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.PAPER_LIGHT)
