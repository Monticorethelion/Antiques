extends "res://tools/shot_script_base.gd"
## Rework step 15: Ike's provenance chapters ("Four Minutes Fast"). At 1280 and 1560 wide:
## - the thrift on a Monday afternoon (today's chat had): Ike's cameo with its little sealed letter and the
##   rose "ON HIS MIND · 1 H" tag; the slip's "Something's on Ike's mind · 1 h" button and its note
## - chapter 1 in play: the menu card, the choice ("For forty?"), the end; the chapter toast after
## - his People page: the Story section (chapter 1 told, chapter 2 "once we're closer"); the list row
## - later (chapters 1-2 told, Close): the evening ledger on a Thursday with the "ON HIS MIND" tag on
##   his button; chapter 3 at the evening (the clock in the box, the choice); the clock at the workshop
##   bench (its art, its provenance); the Story row "needs mending first"
## - the clock mended: chapter 4 at supper (Nora at the table, the choice of time); the People page with
##   the lasting About line and the whole Story told; the framed menu (a keepsake) at the workshop
## Weekly market cards are marked seen so only this step's things show. VN choices via VN._choice._on_pick.

const FR := preload("res://autoload/friendship.gd")
const CH := preload("res://autoload/chapters.gd")
const MT := preload("res://scenes/hub/market_trends.gd")
const SD := preload("res://scenes/hub/story_director.gd")

var W := 1280

func _setup(d: int, hh: int, mm := 0, rel := 5) -> void:
	tree.root.size = Vector2i(W, 720)
	await wait(0.3)
	GameState.load_preset("midgame")
	GameState.day = d
	GameState.minute = hh * 60 + mm
	GameState.money = 3000
	GameState.foot_traffic = {}
	GameState.dot_minding = {}
	GameState.pending_events = []
	GameState.set_flag("dot_offer_seen", true)
	GameState.set_flag("ws_intro_done", true)
	for b in SD.beats():
		GameState.set_flag("beat_" + str(b.id), true)
	GameState.flags.erase("beat_w9_vivian_truce")
	GameState.flags.erase("beat_rw9_sketchbook_dot")
	GameState.flags.erase("beat_w12_eve")
	GameState.flags["p6_met_ike"] = true
	GameState.flags["p6_antique"] = {"met": true, "backroom": true, "week_told": 4, "topup_told": 24, "find_told": 4}
	GameState.flags["p5_met_marisol_estate"] = true
	GameState.flags["p5_met_gus"] = true
	GameState.market = {"seed": 20261217}
	MT.mark_card_seen()
	MT.mark_rumour_seen()
	GameState.relationships["ike"] = rel
	GameState.relationships["dot"] = 6
	GameState.relationships["benny"] = 5
	GameState.relationships["june"] = 3
	GameState.relationships["vivian"] = -2
	FR.reset_best()
	for npc in FR.friends():
		var e := FR.entry(str(npc))
		e["chat_day"] = -1
		e["visit_day"] = -1
		e["vis_seen"] = {}
	FR.entry("ike")["vis_seen"] = {"ike_d0": 1, "ike_d1": 1, "ike_d2": 1, "ike_e0": 1, "ike_e2": 1}
	GameState.friendship.erase("eve")
	var fc = GameState.friend_chat()
	if fc:
		fc.enabled = false
		fc._queue.clear()
	Toast.clear_all(true)

func _dismiss_cards() -> void:
	for lbl in ["Good to know", "Got it", "Not now"]:
		if find_button(lbl):
			await press_button(lbl)
			await wait(0.4)

## A story close-up up (call show_piece): screenshot it once it has faded in, then close it. True if one was.
func _reveal_step() -> bool:
	for c in tree.root.get_children():
		if c.get_script() and str(c.get_script().resource_path).ends_with("piece_reveal.gd") and not c.closing:
			await wait(1.3)
			await shot("rw15_%d_reveal_%s" % [W, str(c.kind)])
			c._can_close = true
			c._close()
			await wait(0.5)
			return true
	return false

## Advances the VN until a line containing `needle` is on screen (or a choice comes up). Choices are
## answered with `pick` unless stop_at_choice.
func _vn_until(needle: String, pick := 0, stop_at_choice := false, max_taps := 80) -> bool:
	for i in max_taps:
		if await _reveal_step():
			continue
		if not VN.active:
			return false
		if VN._choice.visible:
			if stop_at_choice:
				return true
			VN._choice._on_pick(pick)
			await wait(0.5)
			continue
		if needle != "" and _line_has(needle):
			return true
		await advance_dialogue(1, 0.3)
	return false

var _last_line := ""
func _on_line(_sp, t) -> void:
	_last_line = str(t)

func _line_has(needle: String) -> bool:
	return _last_line.find(needle) >= 0

func _skip_vn(pick := 0, max_taps := 120) -> void:
	for i in max_taps:
		if await _reveal_step():
			continue
		if not VN.active:
			return
		if VN._choice.visible:
			VN._choice._on_pick(pick)
			await wait(0.4)
		else:
			await advance_dialogue(1, 0.25)

func _cameo(npc: String) -> Control:
	var fc = GameState.friend_chat()
	for i in 40:
		if VN.active:
			await _skip_vn()
		await _dismiss_cards()
		if fc._prompts.has(npc) and fc._prompts[npc].visible:
			return fc._prompts[npc]
		await wait(0.25)
	return null

func _people(tag: String, scrolls: Array) -> void:
	await goto("notebook", {"tab": "people", "person": "ike"})
	await wait(1.0)
	await shot("rw15_%d_people_%s_top" % [W, tag])
	for i in scrolls.size():
		scene().scroll_right(float(scrolls[i]))   # an absolute scroll position
		await wait(0.5)
		await shot("rw15_%d_people_%s_%d" % [W, tag, i + 1])

## Chapter 1 at the thrift, a Monday afternoon (day 22), today's chat already had.
func _chapter1() -> void:
	await _setup(22, 14, 0, 5)
	FR.chat("ike", "venue_thrift")
	check(CH.status("ike") == "ready", "chapter 1 ready (%s)" % CH.status("ike"))
	var fc = GameState.friend_chat()
	fc.enabled = true
	await goto("venue_thrift", {"no_travel": true})
	await wait(1.0)
	var p := await _cameo("ike")
	check(p != null and str(p.get_meta("mode")) == "sit+story", "Ike's cameo carries the story letter (%s)" % (str(p.get_meta("mode")) if p else "none"))
	await wait(0.6)
	await shot("rw15_%d_thrift_cameo_on_his_mind" % W)
	if p == null:
		fc.enabled = false
		return
	await wait(4.2)
	await shot("rw15_%d_thrift_cameo_tag_folded" % W)
	await tap(p.get_global_rect().get_center())
	await wait(0.7)
	check(fc.slip_open() and str(fc._slip.visit_txt).begins_with("Something's on Ike's mind"), "the slip's button: something's on his mind")
	await shot("rw15_%d_thrift_slip_story" % W)
	var btn: BaseButton = find_button("Something's on Ike's mind · 1 h")
	check(btn != null, "the story button")
	if btn == null:
		fc.enabled = false
		return
	VN.line_shown.connect(_on_line)
	await tap(btn.get_global_rect().get_center())
	for i in 20:
		await wait(0.2)
		if VN.active:
			break
	await wait(1.0)
	await shot("rw15_%d_c1_open" % W)
	check(await _vn_until("FOR FORTY"), "chapter 1: the menu card")
	await wait(0.6)
	await shot("rw15_%d_c1_menu_card" % W)
	check(await _vn_until("", 0, true), "chapter 1: the choice")
	await wait(0.8)
	await shot("rw15_%d_c1_choice" % W)
	VN._choice._on_pick(0)
	await wait(0.6)
	check(await _vn_until("not today"), "his answer")
	await wait(0.5)
	await shot("rw15_%d_c1_not_today" % W)
	await _skip_vn()
	VN.line_shown.disconnect(_on_line)
	await wait(1.2)
	check(CH.is_done("ike_1"), "chapter 1 told")
	await shot("rw15_%d_c1_after_toast" % W)
	fc.enabled = false
	await _people("after_c1", [420, 820, 1220])

## Chapters 1-2 told, Close: a Thursday evening (day 25), chapter 3 from the ledger.
func _chapter3() -> void:
	await _setup(25, 17, 0, 9)
	GameState.flags["ch_ike_1"] = 15
	GameState.flags["ike_c1_asked"] = 1
	GameState.flags["ch_ike_2"] = 19
	GameState.flags["ike_c2_read"] = 1
	FR.entry("ike")["vis_seen"]["ike_d3"] = 1
	check(CH.status("ike") == "ready", "chapter 3 ready (%s)" % CH.status("ike"))
	await goto("hub", {"skip_flow": true})
	await wait(1.0)
	await _dismiss_cards()
	Toast.clear_all(true)
	scene()._on_end_day()
	await wait(1.2)
	await shot("rw15_%d_ledger_on_his_mind" % W)
	var b: BaseButton = null
	for n in tree.root.find_children("*", "Button", true, false):
		if n.has_meta("npc") and str(n.get_meta("npc")) == "ike" and n.is_visible_in_tree():
			b = n
	check(b != null and bool(b.get_meta("story", false)), "Ike's evening button is his chapter")
	if b == null:
		return
	VN.line_shown.connect(_on_line)
	await tap(b.get_global_rect().get_center())
	for i in 30:
		await wait(0.2)
		if VN.active:
			break
	check(await _vn_until("A brass ship's clock"), "chapter 3: the clock in the box")
	await wait(0.6)
	await shot("rw15_%d_c3_clock" % W)
	check(await _vn_until("", 0, true), "chapter 3: the choice")
	await wait(0.8)
	await shot("rw15_%d_c3_choice" % W)
	VN._choice._on_pick(0)
	await wait(0.5)
	await _skip_vn()
	VN.line_shown.disconnect(_on_line)
	for i in 40:
		await wait(0.25)
		if GameState.day == 26 and not VN.active:
			break
	await wait(2.5)
	await _dismiss_cards()
	check(GameState.day == 26 and CH.is_done("ike_3"), "chapter 3 told, the evening ended the day")
	var clock := CH.held_for("ike_4")
	check(not clock.is_empty(), "the clock's in your stock")
	await shot("rw15_%d_c3_next_morning" % W)
	# the clock at the workshop bench
	await goto("workshop")
	await wait(1.2)
	await _dismiss_cards()
	if not clock.is_empty():
		scene().select(str(clock.uid), false)
	await wait(0.8)
	await shot("rw15_%d_workshop_clock" % W)
	await _people("waiting_mend", [820, 1220])

## The clock mended: chapter 4 at supper, a Monday evening (day 29).
func _chapter4() -> void:
	await _setup(29, 17, 0, 9)
	GameState.flags["ch_ike_1"] = 15
	GameState.flags["ike_c1_asked"] = 1
	GameState.flags["ch_ike_2"] = 19
	GameState.flags["ike_c2_read"] = 1
	FR.entry("ike")["vis_seen"]["ike_d3"] = 1
	GameState.flags["ike_c3_nora"] = 1
	GameState.day = 25
	CH.complete("ike", "ike_3")
	GameState.day = 29
	var clock := CH.held_for("ike_4")
	clock["repaired"] = true
	clock["condition"] = 92
	clock["dirt"] = 4
	check(CH.status("ike") == "ready", "chapter 4 ready (%s)" % CH.status("ike"))
	await goto("hub", {"skip_flow": true})
	await wait(1.0)
	await _dismiss_cards()
	Toast.clear_all(true)
	scene()._on_end_day()
	await wait(1.2)
	var b: BaseButton = null
	for n in tree.root.find_children("*", "Button", true, false):
		if n.has_meta("npc") and str(n.get_meta("npc")) == "ike" and n.is_visible_in_tree():
			b = n
	if b == null:
		check(false, "Ike's evening button")
		return
	VN.line_shown.connect(_on_line)
	await tap(b.get_global_rect().get_center())
	for i in 30:
		await wait(0.2)
		if VN.active:
			break
	check(await _vn_until("That's the sound"), "chapter 4: the tick")
	await wait(0.6)
	await shot("rw15_%d_c4_the_sound" % W)
	check(await _vn_until("Nora Strand comes in"), "chapter 4: Nora at supper")
	await wait(0.6)
	await shot("rw15_%d_c4_nora" % W)
	check(await _vn_until("", 0, true), "chapter 4: the choice")
	await wait(0.8)
	await shot("rw15_%d_c4_choice" % W)
	VN._choice._on_pick(0)
	await wait(0.5)
	check(await _vn_until("Your office"), "chapter 4: the menu, framed")
	await wait(0.6)
	await shot("rw15_%d_c4_menu_gift" % W)
	await _skip_vn()
	VN.line_shown.disconnect(_on_line)
	for i in 40:
		await wait(0.25)
		if GameState.day == 30 and not VN.active:
			break
	await wait(2.5)
	await _dismiss_cards()
	check(CH.finished("ike"), "Ike's story told")
	await _people("told", [420, 820, 1220, 1620])
	var menu := GameState._find_by_id("marguerite_menu")
	await goto("workshop")
	await wait(1.2)
	await _dismiss_cards()
	if not menu.is_empty():
		scene().select(str(menu.uid), false)
	await wait(0.8)
	await shot("rw15_%d_workshop_menu_keepsake" % W)

func run() -> void:
	for w in [1280, 1560]:
		W = w
		await _chapter1()
		await _chapter3()
		await _chapter4()
