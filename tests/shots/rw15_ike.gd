extends "res://tools/shot_script_base.gd"
## Rework step 15 (round 2): Ike's provenance chapters ("Four Minutes Fast"). At 1280 and 1560 wide:
## - chapter 1 in place: the thrift on a Tuesday (rack day) morning, Ike at the till, today's chat had: his
##   cameo with the little sealed letter and the rose "ON HIS MIND" tag; the slip's "Something's on Ike's
##   mind · 1 h" button and its note; the till opening (Linda), the back room, the menu card close-up, the
##   choice, "not today"; the one toast after; his People page with the Story section at the top
## - chapter 2 as a day visit out back (Close): the photograph close-up, the choice, Nora at the door
## - chapter 3 from the evening ledger ("ON HIS MIND" tag): Emil at the back door, the clock close-up, the
##   choice (supper); the clock at the workshop bench ("FOR IKE" badge, the status line); the Story row
##   "needs mending first"
## - chapter 4 at supper, mended roughly and not cleaned (the glued crack, Emil at the table, the choice
##   of time, the framed menu); the People page told; the framed menu (a keepsake) at the workshop
## - chapter 4 the other way (chapter 3 "alone", the restorer's mend): the phone held up to the clock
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

## Chapter 1 in place at the till, a Tuesday (rack day) morning (day 23), today's chat already had.
func _chapter1() -> void:
	await _setup(23, 10, 0, 5)
	FR.chat("ike", "venue_thrift")
	check(CH.status("ike") == "ready", "chapter 1 ready (%s)" % CH.status("ike"))
	check(not CH.in_place("ike", "venue_thrift").is_empty(), "in place at the till")
	var fc = GameState.friend_chat()
	fc.enabled = true
	await goto("venue_thrift", {"no_travel": true})
	await wait(1.0)
	var p := await _cameo("ike")
	check(p != null and str(p.get_meta("mode")) == "story+story", "Ike's cameo carries the story letter, in place (%s)" % (str(p.get_meta("mode")) if p else "none"))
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
	await shot("rw15_%d_c1_till" % W)
	check(await _vn_until("Out back, one box"), "chapter 1: the back room")
	await wait(0.8)
	await shot("rw15_%d_c1_back_room" % W)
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
	await _people("after_c1", [420, 820])

## Chapter 2 as a day visit out back (Close), a Monday afternoon (day 29).
func _chapter2() -> void:
	await _setup(29, 14, 0, 9)
	GameState.flags["ch_ike_1"] = 23
	GameState.flags["ike_c1_asked"] = 1
	FR.chat("ike", "venue_thrift")
	check(CH.status("ike") == "ready" and CH.ready_here("ike", "venue_thrift"), "chapter 2 ready as a visit (%s)" % CH.status("ike"))
	var fc = GameState.friend_chat()
	fc.enabled = true
	await goto("venue_thrift", {"no_travel": true})
	await wait(1.0)
	var p := await _cameo("ike")
	if p == null:
		check(false, "Ike's cameo")
		fc.enabled = false
		return
	await tap(p.get_global_rect().get_center())
	await wait(0.7)
	await shot("rw15_%d_c2_slip" % W)
	var btn: BaseButton = find_button("Something's on Ike's mind · 1 h")
	if btn == null:
		check(false, "the story button (visit)")
		fc.enabled = false
		return
	VN.line_shown.connect(_on_line)
	await tap(btn.get_global_rect().get_center())
	for i in 20:
		await wait(0.2)
		if VN.active:
			break
	check(await _vn_until("A ship's galley at Christmas"), "chapter 2: the photograph")
	await wait(0.6)
	await shot("rw15_%d_c2_photo_said" % W)
	check(await _vn_until("", 0, true), "chapter 2: the choice")
	await wait(0.8)
	await shot("rw15_%d_c2_choice" % W)
	VN._choice._on_pick(1)
	await wait(0.5)
	check(await _vn_until("You're Mendel"), "chapter 2: Nora")
	await wait(0.6)
	await shot("rw15_%d_c2_nora" % W)
	await _skip_vn()
	VN.line_shown.disconnect(_on_line)
	await wait(1.4)
	check(CH.is_done("ike_2"), "chapter 2 told")
	await shot("rw15_%d_c2_after_toast" % W)
	fc.enabled = false

## Chapters 1-2 told, Close: a Thursday evening (day 32), chapter 3 from the ledger.
func _chapter3() -> void:
	await _setup(32, 17, 0, 9)
	GameState.flags["ch_ike_1"] = 23
	GameState.flags["ike_c1_asked"] = 1
	GameState.flags["ch_ike_2"] = 29
	GameState.flags["ike_c2_his"] = 1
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
	check(await _vn_until("You got older"), "chapter 3: Emil")
	await wait(0.6)
	await shot("rw15_%d_c3_emil" % W)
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
		if GameState.day == 33 and not VN.active:
			break
	await wait(2.5)
	await _dismiss_cards()
	check(GameState.day == 33 and CH.is_done("ike_3"), "chapter 3 told, the evening ended the day")
	var clock := CH.held_for("ike_4")
	check(not clock.is_empty(), "the clock's in your stock")
	await shot("rw15_%d_c3_next_morning" % W)
	# the clock at the workshop bench: the FOR IKE badge on the strip, the status line
	await goto("workshop")
	await wait(1.2)
	await _dismiss_cards()
	if not clock.is_empty():
		scene().select(str(clock.uid), false)
	await wait(0.8)
	await shot("rw15_%d_workshop_clock" % W)
	# the booth's stock drawer: the clock sorted with the pieces that aren't for sale, "FOR IKE · TO MEND"
	await goto("booth")
	await wait(1.0)
	await _dismiss_cards()
	Toast.clear_all(true)
	var bo = scene()
	if not clock.is_empty() and bo and "drawer" in bo:
		bo.drawer.scroll_to(str(clock.uid))
		bo.set_selected(str(clock.uid))
	await wait(0.5)
	await shot("rw15_%d_booth_drawer_clock" % W)
	await _people("waiting_mend", [])

## The clock mended roughly (a botch), not cleaned: chapter 4 at supper, a Monday evening (day 36).
func _chapter4() -> void:
	await _setup(36, 17, 0, 9)
	GameState.flags["ch_ike_1"] = 23
	GameState.flags["ike_c1_asked"] = 1
	GameState.flags["ch_ike_2"] = 29
	GameState.flags["ike_c2_his"] = 1
	GameState.flags["ike_c3_supper"] = 1
	GameState.day = 32
	CH.complete("ike", "ike_3")
	GameState.day = 36
	var clock := CH.held_for("ike_4")
	clock["repaired"] = true
	clock["condition"] = 62
	clock["repair_quality"] = 0.25
	clock["repair_botched"] = true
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
	check(await _vn_until("pale scar"), "chapter 4: the rough mend shows")
	await wait(0.6)
	await shot("rw15_%d_c4_rough_mend" % W)
	check(await _vn_until("That's the sound"), "chapter 4: the tick")
	await wait(0.6)
	await shot("rw15_%d_c4_the_sound" % W)
	check(await _vn_until("Four minutes fast?"), "chapter 4: Emil at supper")
	await wait(0.6)
	await shot("rw15_%d_c4_emil" % W)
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
		if GameState.day == 37 and not VN.active:
			break
	await wait(2.5)
	await _dismiss_cards()
	check(CH.finished("ike"), "Ike's story told")
	await _people("told", [420, 820, 1220])
	var menu := GameState._find_by_id("marguerite_menu")
	await goto("workshop")
	await wait(1.2)
	await _dismiss_cards()
	if not menu.is_empty():
		scene().select(str(menu.uid), false)
	await wait(0.8)
	await shot("rw15_%d_workshop_menu_keepsake" % W)

## Chapter 4 the other way: chapter 3 "alone", the restorer's mend, cleaned: the phone (a Thursday, day 39).
func _chapter4_alone() -> void:
	await _setup(39, 17, 0, 9)
	for i in range(1, 3):
		GameState.flags["ch_ike_%d" % i] = 20 + i
	GameState.flags["ike_c3_alone"] = 1
	GameState.day = 30
	CH.complete("ike", "ike_3")
	GameState.day = 39
	var clock := CH.held_for("ike_4")
	clock["repaired"] = true
	clock["condition"] = 93
	clock["repair_quality"] = 0.93
	clock["repair_pro"] = true
	clock["dirt"] = 2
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
		check(false, "Ike's evening button (alone)")
		return
	VN.line_shown.connect(_on_line)
	await tap(b.get_global_rect().get_center())
	for i in 30:
		await wait(0.2)
		if VN.active:
			break
	check(await _vn_until("set for two"), "chapter 4 alone: a table for two")
	await wait(0.6)
	await shot("rw15_%d_c4alone_table" % W)
	check(await _vn_until("", 0, true), "chapter 4 alone: the choice")
	VN._choice._on_pick(1)
	await wait(0.5)
	check(await _vn_until("doesn't say anything for a whole minute"), "chapter 4 alone: the phone to the clock")
	await wait(0.6)
	await shot("rw15_%d_c4alone_phone" % W)
	await _skip_vn()
	VN.line_shown.disconnect(_on_line)
	for i in 40:
		await wait(0.25)
		if GameState.day == 40 and not VN.active:
			break
	# let the night's flow finish (the morning's cards) before the next set-up
	await wait(2.5)
	await _dismiss_cards()
	await goto("notebook", {"tab": "people", "person": "ike"})
	await wait(1.0)

func run() -> void:
	for w in [1280, 1560]:
		W = w
		await _chapter1()
		await _chapter2()
		await _chapter3()
		await _chapter4()
		await _chapter4_alone()
