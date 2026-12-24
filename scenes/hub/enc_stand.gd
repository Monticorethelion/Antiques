extends Control
## SET PIECE: the Larkspur cake stand at Albright's (P8, w6_vivian_june). P6's real counter haggle with
## June (JuneHaggle: patience gems, talking points, offer steppers), with Vivian Thorne as a live
## counter-bidder standing at the vitrine:
##   * June won't sell for less than Vivian's standing bid plus a margin ("I don't sell to the loudest by a
##     hair"). The margin starts at $60 and shrinks as June warms to you (talking points that land, her
##     friendship). Her own floor still applies underneath.
##   * Every offer June turns down, and every 16 seconds you stall, Vivian raises ($20-40).
##   * At Vivian's ceiling June stops dancing: her ticket ($800), or the door. Vivian never pays asking.
##   * Walk away (or run out of cash) and Vivian takes it home at her bid.
## Outcome -> VN label: won | won_asking | let | cant_match

const JuneHaggle := preload("res://scenes/venues/antique_store/june_haggle.gd")
const AData := preload("res://scenes/venues/antique_store/antique_data.gd")
const Kit := preload("res://scenes/venues/thrift/p6_kit.gd")
const SP := preload("res://scenes/hub/set_pieces.gd")

const TICKET := 800
const VIV_START := 680
const IDLE_RAISE_S := 16.0

const VIV_RAISE := [["Seven-oh-five... no. Let's say %s, June.", "smile"], ["%s. I can do this all afternoon, darling.", "smile"],
	["Mm. %s. My grandmother would want it in my window.", "thinking"], ["%s, June. Cash. In an envelope that smells of Chanel.", "laugh"]]
const VIV_IDLE := [["Shall I take the silence as a no? %s.", "smile"], ["Tick tock, heir. %s.", "laugh"], ["While you think: %s.", "thinking"]]
const VIV_LOST := [["...You're paying THAT? At Albright's?", "annoyed"], ["Well. Well, well, well.", "annoyed"]]
const VIV_CAP := [["%s. That's my last word, June. I don't pay asking. It's a matter of principle.", "annoyed"]]

signal _closed(outcome: String)

var script_id := "w6_vivian_june"
var opts := {}
var hv: Control
var inst: Dictionary = {}
var viv_bid := VIV_START
var viv_cap := 790
var margin := 60
var base_floor := 0
var outcome := ""
var price_paid := 0
var _idle := 0.0
var _strip: Control
var _viv_face: Control
var _viv_bid_l: Label
var _viv_line: Label
var _cash_l: Label
var _margin_l: Label
var _raise_k := 0
var _flash := 0.0

signal phase_changed(phase: String)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Palette.NIGHT
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

func play(travel: int) -> String:
	if travel > 0:
		GameState.advance_time(travel)
	inst = SP.story_inst("larkspur_cake_stand", "antique", 380838, true)
	inst["provenance"] = "From an estate on the hill, by way of June Albright's back room. Vivian Thorne wanted it too."
	ItemDB.record_price("larkspur_cake_stand", TICKET, "antique")
	# rw12: Vivian starts a new game at GameState.VIVIAN_START (the rival band); her bite is how far below that
	var vr := GameState.rel("vivian") - GameState.VIVIAN_START
	viv_cap = 770 + clampi(-vr * 8, 0, 20) + (20 if GameState.flag("vivian_grandmother_hint") else 0)
	viv_cap = mini(viv_cap, TICKET - 10)
	margin = clampi(60 - maxi(GameState.rel("june"), 0) * 6 - (15 if GameState.has_perk("silver_tongue") else 0), 10, 60)
	await get_tree().create_timer(0.2).timeout
	phase_changed.emit("intro")
	await VN.play(script_id, "start")
	if GameState.money < viv_bid + 10:
		outcome = "cant_match"
	else:
		_build_haggle()
		phase_changed.emit("haggle")
		outcome = await _closed
	if outcome.begins_with("won"):
		SP.buy(inst, price_paid, "antique", "Albright's: Larkspur cake stand")
		GameState.add_rel("june", 2, "won the cake stand at her table")
		GameState.set_flag("player_has_stand", 1)
		GameState.set_flag("stand_price", price_paid)
	else:
		GameState.set_flag("vivian_has_stand", 1)
		GameState.set_flag("stand_price", viv_bid)
	if is_instance_valid(hv):
		var tw := hv.create_tween()
		tw.tween_property(hv, "modulate:a", 0.0, 0.25)
		await tw.finished
		hv.queue_free()
	if is_instance_valid(_strip):
		_strip.queue_free()
	_strip = null
	phase_changed.emit("payoff")
	await VN.play(script_id, outcome)
	return "venue_antique"

# ------------------------------------------------------------------------------------------ haggle
func _build_haggle() -> void:
	hv = JuneHaggle.new()
	hv.setup({"key": "larkspur_cake_stand_story", "price": TICKET, "inst": inst, "display": "back"}, GameState.rel("june"))
	add_child(hv)
	base_floor = int(hv.floor_price)
	# June won't let it go under Vivian's standing bid plus her margin
	_apply_floor()
	hv.offer = Kit.nice(viv_bid + 10)
	hv._refresh()
	# take over the offer button so Vivian can answer every offer June turns down
	if hv._offer_b.pressed.is_connected(hv.make_offer):
		hv._offer_b.pressed.disconnect(hv.make_offer)
	hv._offer_b.pressed.connect(_on_offer)
	for k in hv._points:
		(hv._points[k] as BrassButton).pressed.connect(_after_talk.bind(k))
	hv.finished.connect(_on_haggle_done)
	hv._log.custom_minimum_size.x = 690
	_build_strip()
	hv._say("Miss Thorne has bid %s. I am not an auction house, but I'm not deaf either. Your offer?" % Palette.money_str(viv_bid), "thinking")

func _needed() -> int:
	return Kit.nice(viv_bid + margin)

func _apply_floor() -> void:
	hv.floor_price = mini(TICKET, maxi(base_floor, _needed()))
	if str(hv.state) == "open":
		hv.ask = maxi(int(hv.ask), mini(TICKET, _needed()))

func _on_offer() -> void:
	if str(hv.state) != "open":
		return
	_idle = 0.0
	var o := int(hv.offer)
	_apply_floor()
	var beat_viv := o > viv_bid
	hv.make_offer()
	if str(hv.state) == "deal":
		_viv_say(VIV_LOST[randi() % VIV_LOST.size()], false)
		return
	if beat_viv and o < _needed():
		# over Vivian, but only by a hair: June says so
		get_tree().create_timer(1.6).timeout.connect(func():
			if is_instance_valid(hv) and str(hv.state) == "open":
				hv._say("Ten dollars over Miss Thorne is a tip, dear, not an offer. Impress me.", "annoyed"))
	_raise(VIV_RAISE)

func _after_talk(kind: String) -> void:
	_idle = 0.0
	if not is_instance_valid(hv):
		return
	var last := str((hv.log_lines as Array).back()) if not (hv.log_lines as Array).is_empty() else ""
	if last.find("#4f8a4b") >= 0:
		# June warmed to you: she'll take less of a lead over Vivian
		margin = maxi(10, margin - 20)
		_apply_floor()
		hv._refresh()
		_update_strip()
		if kind == "rosalind":
			_viv_say(["Using Rosalind. Bold. I'd have done the same.", "thinking"], false)
		else:
			_viv_say(["Oh, she likes you. How tiresome.", "annoyed"], false)

## Vivian ups her bid (to her ceiling); at the ceiling June names her ticket.
func _raise(lines: Array) -> void:
	if str(hv.state) not in ["open"] or viv_bid >= viv_cap:
		return
	var step: int = [20, 30, 40][_raise_k % 3]
	_raise_k += 1
	viv_bid = mini(viv_cap, Kit.nice(viv_bid + step))
	_flash = 1.0
	PSfx.play("blip", 0.8, -6.0)
	if viv_bid >= viv_cap:
		_viv_say([str(VIV_CAP[0][0]) % Palette.money_str(viv_bid), str(VIV_CAP[0][1])], true)
		hv.state = "final"
		hv.ask = TICKET
		get_tree().create_timer(1.8).timeout.connect(func():
			if is_instance_valid(hv) and str(hv.state) == "final":
				hv._say("Miss Thorne is at %s and won't pay asking. I will take asking. %s, or the door." % [Palette.money_str(viv_bid), Palette.money_str(TICKET)], "annoyed")
				hv._refresh())
	else:
		var l: Array = lines[randi() % lines.size()]
		_viv_say([str(l[0]) % Palette.money_str(viv_bid), str(l[1])], true)
	_apply_floor()
	hv._refresh()
	_update_strip()

func _on_haggle_done(res: Dictionary) -> void:
	if str(res.outcome) == "bought":
		price_paid = int(res.price)
		_closed.emit("won_asking" if price_paid >= TICKET else "won")
	else:
		_viv_say(["Thank you, June. %s, as we discussed." % Palette.money_str(viv_bid), "laugh"], false)
		await get_tree().create_timer(1.0).timeout
		_closed.emit("let")

func _process(delta: float) -> void:
	_flash = maxf(0.0, _flash - delta * 1.5)
	if is_instance_valid(_strip):
		_strip.queue_redraw()
	if hv == null or not is_instance_valid(hv) or str(hv.state) != "open" or VN.active:
		return
	_idle += delta
	if _idle >= IDLE_RAISE_S * PatinaSettings.extra_time():
		_idle = 0.0
		_raise(VIV_IDLE)

# ------------------------------------------------------------------------------------------ Vivian's strip
func _build_strip() -> void:
	_strip = Control.new()
	_strip.position = Vector2(524, 6)
	_strip.size = Vector2(744, 82)
	_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_strip.draw.connect(_draw_strip)
	hv.desk.add_child(_strip)
	_viv_face = SP.medallion("vivian", "smile", 70)
	_viv_face.position = Vector2(8, 6)
	_strip.add_child(_viv_face)
	var col := VBoxContainer.new()
	col.position = Vector2(90, 4)
	col.add_theme_constant_override("separation", -4)
	_strip.add_child(col)
	col.add_child(Palette.label("VIVIAN THORNE · STANDING BID", Palette.font_ui_black, 14, Color("#f3d9d2")))
	_viv_bid_l = Palette.label("", Palette.font_title_bold, 34, Palette.PAPER_LIGHT)
	col.add_child(_viv_bid_l)
	_viv_line = Palette.label("", Palette.font_hand, 21, Color("#f6e8c8"))
	_viv_line.position = Vector2(230, 24)
	_viv_line.size = Vector2(326, 56)
	_viv_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_viv_line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_strip.add_child(_viv_line)
	var rv := VBoxContainer.new()
	rv.position = Vector2(566, 6)
	rv.add_theme_constant_override("separation", -2)
	_strip.add_child(rv)
	_cash_l = Palette.label("", Palette.font_ui_black, 16, Color("#cfe0c4"))
	rv.add_child(_cash_l)
	_margin_l = Palette.label("", Palette.font_hand, 19, Color("#f6e8c8"))
	_margin_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_margin_l.custom_minimum_size = Vector2(170, 0)
	rv.add_child(_margin_l)
	_update_strip()
	_viv_say(["Go on, then. Let's see what Rosalind taught you.", "smile"], false)

func _update_strip() -> void:
	if _viv_bid_l == null:
		return
	_viv_bid_l.text = Palette.money_str(viv_bid)
	_cash_l.text = "YOUR CASH  %s" % Palette.money_str(GameState.money)
	var warm := "June wants a clear lead" if margin >= 40 else ("June's warming to you" if margin > 15 else "June's on your side")
	_margin_l.text = "%s. She raises if you stall." % warm if viv_bid < viv_cap else "At her ceiling. She won't pay asking."

func _viv_say(l: Array, _raised: bool) -> void:
	if _viv_line:
		_viv_line.text = "“%s”" % str(l[0])
	if _viv_face:
		SP.set_medallion_expr(_viv_face, "vivian", str(l[1]))
		var tw := create_tween()
		_viv_face.pivot_offset = _viv_face.size * 0.5
		tw.tween_property(_viv_face, "scale", Vector2(1.1, 1.1), 0.1)
		tw.tween_property(_viv_face, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK)

func _draw_strip() -> void:
	var r := Rect2(Vector2.ZERO, _strip.size)
	var base := Color("#6a2e2e").lerp(Color("#b8493c"), _flash * 0.6)
	Palette.draw_round_rect(_strip, Rect2(r.position + Vector2(3, 5), r.size), 14, Color(0, 0, 0, 0.3))
	Palette.draw_round_rect(_strip, r, 14, base, Palette.BRASS, 2)
	_strip.draw_circle(Vector2(43, 41), 38, Palette.BRASS)
	_strip.draw_circle(Vector2(43, 41), 36, Color("#3b2424"))
	_strip.draw_line(Vector2(240, 12), Vector2(240, 70), Color(Palette.BRASS, 0.5), 1.5)
	_strip.draw_line(Vector2(556, 12), Vector2(556, 70), Color(Palette.BRASS, 0.5), 1.5)
	# a tiny pearl earring: her tell
	_strip.draw_circle(Vector2(76, 62), 5, Color("#f4efe6"))
	_strip.draw_circle(Vector2(75, 61), 2, Color(1, 1, 1, 0.9))
