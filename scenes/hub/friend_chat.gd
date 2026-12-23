extends CanvasLayer
## Rework step 12: friendship as you play. GameState adds one of these to the root at start-up.
##   * Chats are a choice. Arriving where a friend is today (FR.friends_at: Dot at the booth, Ike at the
##     thrift, June at Albright's, Marisol at her sales, Gus and Vivian at the auction, Benny on Swapline),
##     once the arrival's own dialogue is over and the scene has settled (no VN, no pop-up, SETTLE seconds
##     running), their cameo waits in a corner (a 74 px brass cameo with a speech bubble; a "Chat with Ike"
##     tag beside it for the first few seconds). Tap it and the chat slip opens there.
##     Nothing is booked until the slip has been on screen, with no story scene over it, for COMMIT_SECS
##     (FR.commit_chat); a slip cut short by a VN leaves the chat for later and the cameo comes back.
##   * Placement (ANCHORS): bottom-left just above a venue's nav bar by default; under the top bar at the
##     booth (its bottom-left is the Dot toggle); a narrower slip on Swapline (the phone is in the middle).
##     Never while you're bidding, peeking, digging, loading, haggling or minding the counter: the cameos
##     go, the clocks above stop and an open slip folds away until you're done (_hands_full).
##   * GameState.friendship_tier_up: a celebration card (their laughing cameo, the new tier, the brass
##     buttons, a chime) queued until no VN or pop-up is up. From the hub, or the booth between shifts, a
##     tap opens their People page (Back returns there); anywhere else it just closes.
##   * Rework step 13: visits. Where a friend has time to sit (their spot's `visit`: Ike sorting out back,
##     June at her bench, Marisol at her sale...), the slip carries a brass "Sit with Ike a while · 1 h"
##     button (an hour of the clock, a scene by tier: scenes/hub/visits.gd). Once today's chat is done
##     the cameo stays while a visit is still open, its tag reading "SIT WITH Ike"; tapping it opens a slip
##     with their offer line and the button. Cameos only wait where and when the friend really is (their
##     weekly schedule: FR.here reads the time of day too).
##   * Rework step 14: gifts. A friend here with a piece set aside for them (GF.can_give: in person, not
##     over the phone, once a day) gets a teal "Give it to June" button (the piece named over it) on the slip, with what you know
##     of their taste pencilled over it; after the day's chat (and any visit) their cameo stays tagged
##     "A GIFT FOR" until you've given it. Giving plays their reaction (scenes/hub/set_aside.gd present).
##     A day or evening visit hands the piece over at the end of the visit by itself (visits.gd).
##   * Rework step 15: a friend whose next provenance chapter is ready to play here (CH.ready_here: their
##     chapter, set at the spot they're at, and an hour to sit) carries a little sealed letter on their
##     cameo, the tag reads "ON HIS MIND · 1 H" once today's chat is done, and the slip's visit button reads
##     "Something's on Ike's mind · 1 h" (the note says "a chapter of his story"). The visit plays the
##     chapter (scenes/hub/visits.gd). Round 2: a chapter that can start in place (CH "chat": Ike at the
##     till, where there's no time to sit) keeps their cameo up with the letter after the chat, tagged "ON
##     HIS MIND" (mode "story"); the slip's button plays it there (Visits.play_here). A chapter that starts
##     on arrival (CH "enter") plays once the venue has settled, before any chat (once per arrival).
## `enabled` (default true) lets a probe switch the prompts off; `shown` keeps the chats that were booked;
## `toasts` the tier-ups that were announced (tests).

const FR := preload("res://autoload/friendship.gd")
const PA := preload("res://scenes/notebook/people_art.gd")
const ChatSlip := preload("res://scenes/hub/chat_slip.gd")
const Visits := preload("res://scenes/hub/visits.gd")
const GF := preload("res://autoload/gifts.gd")
const SetAside := preload("res://scenes/hub/set_aside.gd")
const CH := preload("res://autoload/chapters.gd")
const FV := preload("res://autoload/favours.gd")
const FavourUI := preload("res://scenes/hub/favour_ui.gd")
## Scenes where nobody chats (menus and the notebook).
const QUIET := ["title", "hub", "notebook", "office", "workshop"]
const ARRIVE_DELAY := 0.9
const SETTLE := 0.8
const COMMIT_SECS := 1.0
const CARD_SECS := 5.0
const PROMPT_SIZE := Vector2(74, 74)
## The "Chat with ..." tag beside a cameo folds away after this long (the cameo stays).
const TAG_SECS := 4.0
## Where the cameo prompts sit: pos = the first prompt's top-left (y from the bottom when "up"), slip = its
## width. Keys are Router scene keys; "" is the default.
const ANCHORS := {
	"": {"x": 16.0, "bottom": 90.0, "up": true, "slip": 440.0},
	"booth": {"x": 212.0, "top": 88.0, "up": false, "slip": 440.0},
	"venue_auction": {"x": 16.0, "bottom": 206.0, "up": true, "slip": 440.0, "board": true},   # beside Gus's sheet, clear of its buttons
	"venue_online": {"x": 16.0, "bottom": 96.0, "up": true, "slip": 312.0},
}

var enabled := true
var shown: Array = []
var toasts: Array = []
var _key := ""
var _since := 0.0
var _calm := 0.0
var _prompts: Dictionary = {}
var _poll := 0.0
var _slip: Control = null
var _slip_c: Dictionary = {}
var _slip_seen := 0.0
var _queue: Array = []
var _card: Control = null
var _card_t := 0.0
## rw13: a day visit is playing (no prompts meanwhile); `visits` keeps the visits played (tests, shots)
var visiting := false
var visits: Array = []
## rw15 round 2: this arrival's "enter" chapter has been looked for
var _enter_tried := false
## rw14: gifts handed over from the slip (tests, shots)
var given: Array = []
## rw17: this arrival's waiting favour (Ike's held piece, June's find) has been looked for; favours offered
## from the slip (tests, shots)
var _fav_tried := false
var favours: Array = []

func _ready() -> void:
	layer = 45   # above the scenes, under the VN (50), modals (70) and toasts (85)
	process_mode = Node.PROCESS_MODE_ALWAYS
	Router.scene_changed.connect(_on_scene)
	GameState.friendship_tier_up.connect(_on_tier_up)

# ============================================================================================
# arriving
# ============================================================================================
func _on_scene(key: String) -> void:
	_key = key
	if key == "notebook" and _card != null:
		_close_card()
	_enter_tried = false
	_fav_tried = false
	_since = 0.0
	_calm = 0.0
	_clear_prompts()
	if _slip and is_instance_valid(_slip):
		_slip.dismiss()
	_slip = null
	_slip_c = {}
	if _card and is_instance_valid(_card):
		_card.queue_free()
	_card = null

func _scene_calm() -> bool:
	if VN.active:
		return false
	if not get_tree().get_nodes_in_group("patina_modal").is_empty():
		return false
	if Router._busy:
		return false
	var sc := get_tree().current_scene
	if sc and "busy" in sc and bool(sc.get("busy")):
		return false
	return not _hands_full()

## Bidding, peeking, digging, loading the truck, haggling, minding the counter: no cameo offers a chat
## over it, and an open slip folds away (its chat isn't used up; the cameo is back afterwards). A view
## that needs the quiet joins the group "chat_quiet"; a scene that does it all in one place has a
## chat_quiet() of its own.
func _hands_full() -> bool:
	if not get_tree().get_nodes_in_group("chat_quiet").is_empty():
		return true
	var sc := get_tree().current_scene
	return sc != null and sc.has_method("chat_quiet") and bool(sc.call("chat_quiet"))

func _process(dt: float) -> void:
	_since += dt
	var calm := _scene_calm()
	_calm = _calm + dt if calm else 0.0
	if not calm and _slip != null and is_instance_valid(_slip) and _hands_full():
		_slip.dismiss()
	_tick_card(dt, calm)
	_tick_slip(dt, calm)
	_tick_prompts(dt, calm)

func _anchor() -> Dictionary:
	var a: Dictionary = ANCHORS.get(_key, ANCHORS[""])
	if bool(a.get("board", false)):
		# measured on a board that stays in the middle of a tall screen
		a = a.duplicate()
		a.bottom += ScreenFit.margin(get_viewport().get_visible_rect().size).y
	return a

## The friends waiting for a tap here, right now (none while a slip is open or the scene is busy).
func waiting() -> Array:
	return _prompts.keys()

func _tick_prompts(dt: float, calm: bool) -> void:
	var ready := enabled and not visiting and not (_key in QUIET) and _key != "" and _since >= ARRIVE_DELAY and _calm >= SETTLE and _slip == null
	if not ready:
		for p in _prompts.values():
			if is_instance_valid(p):
				p.visible = false
		return
	# rw17: something a favour left waiting for you here (Ike's piece at the till, June's find) comes
	# first, once per arrival
	if not _fav_tried:
		_fav_tried = true
		if FavourUI.arrival_due(_key):
			_fav_arrive()
			return
	# rw15 round 2: a chapter that starts as you arrive (CH "enter") plays first, once per arrival
	if not _enter_tried:
		_enter_tried = true
		var en: Dictionary = CH.entering(_key)
		if not en.is_empty():
			tell_here(str(en.npc), "enter")
			return
	_poll -= dt
	if _poll <= 0.0:
		_poll = 0.5
		var want := FR.friends_at(_key)
		# rw13: after today's chat, the cameo stays while you could still sit with them
		for npc in FR.visitable_at(_key):
			if not want.has(npc):
				want.append(npc)
		# rw14: and while there's a piece set aside for them to give
		for npc in GF.giftable_at(_key):
			if not want.has(npc):
				want.append(npc)
		# rw15 round 2: and while their chapter can be told right here (in place)
		for npc in CH.in_place_at(_key):
			if not want.has(npc):
				want.append(npc)
		# rw17: and while they've a favour to offer you
		for npc in FV.offer_at(_key):
			if not want.has(npc):
				want.append(npc)
		for npc in _prompts.keys():
			# gone, or its tag no longer says the right thing (chat done: "SIT WITH")
			if not want.has(npc) or str(_prompts[npc].get_meta("mode", "")) != _mode(str(npc)):
				_prompts[npc].queue_free()
				_prompts.erase(npc)
		for npc in want:
			if not _prompts.has(npc):
				_prompts[npc] = _make_prompt(str(npc))
		_layout_prompts()
	var sc := get_tree().current_scene
	var folded := sc != null and sc.has_method("chat_tag_folded") and bool(sc.call("chat_tag_folded"))
	for p in _prompts.values():
		if is_instance_valid(p):
			p.get_node("Tag").visible = not folded
			if not p.visible:
				_reveal(p)

func _layout_prompts() -> void:
	var a := _anchor()
	var vp := get_viewport().get_visible_rect().size
	var i := 0
	for npc in _prompts.keys():
		var p: Control = _prompts[npc]
		if bool(a.up):
			# stacked upward from just above the nav bar
			# beside Gus's sheet on a screen no wider than the design the tag has no room at its side: under the cameo
			var under := bool(a.get("board", false)) and vp.x < 1440.0
			p.position = Vector2(float(a.x) + ScreenFit.safe_sides().x, vp.y - float(a.bottom) - PROMPT_SIZE.y - i * (PROMPT_SIZE.y + (58 if under else 10)))
			p.get_node("Tag").position = Vector2(-12, PROMPT_SIZE.y - 4) if under else Vector2(PROMPT_SIZE.x - 6, 12)
		else:
			p.position = Vector2(float(a.x) + ScreenFit.safe_sides().x, float(a.top) + i * (PROMPT_SIZE.y + 10))
		i += 1

## "chat" while today's chat is still to come, else "sit" (a visit is open), else "gift" (rw14: a piece
## set aside for them to give).
func _mode(npc: String) -> String:
	# rw15: "+story" while their chapter is ready here (the cameo's letter badge): as a visit, or in place
	var here_ch := CH.ready_here(npc, _key) or not CH.in_place(npc, _key).is_empty()
	var st := "+story" if here_ch else ""
	if FR.can_chat(npc):
		return "chat" + st
	if FR.can_visit(npc, _key):
		return "sit" + st
	if here_ch:
		return "story+story"
	# rw17: a favour to offer (after today's chat, nothing else to do with them here)
	if FV.offer_at(_key).has(npc) and not GF.can_give(npc, _key):
		return "fav"
	return "gift"

func _clear_prompts() -> void:
	for p in _prompts.values():
		if is_instance_valid(p):
			p.queue_free()
	_prompts.clear()

## The cameo you tap to chat: a brass cameo (74 px, the only part that takes taps) with a speech-bubble
## badge, and a paper tag "Chat with Ike" beside it that folds away after TAG_SECS so the cameo alone
## waits in the corner without covering the scene.
func _make_prompt(npc: String) -> Control:
	var b := Control.new()
	b.size = PROMPT_SIZE
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.visible = false
	b.set_meta("npc", npc)
	var mode_full := _mode(npc)
	var story := mode_full.ends_with("+story")
	var mode := mode_full.trim_suffix("+story")
	b.set_meta("mode", mode_full)
	b.tooltip_text = {"chat": "Chat with ", "sit": "Sit with ", "gift": "A gift for ", "story": "On the mind of ", "fav": "A favour from "}.get(mode, "") + FR.name_of(npc)
	b.draw.connect(func():
		var c := PROMPT_SIZE * 0.5
		PA.draw_cameo(b, c, 29, 31, npc, "smile", false, Color("#e9dcc4"), 1.2)
		# a little speech bubble on the frame
		var bc := c + Vector2(26, -26)
		b.draw_circle(bc + Vector2(1, 2), 13, Color(0, 0, 0, 0.25))
		b.draw_circle(bc, 13, Palette.PAPER_LIGHT)
		b.draw_arc(bc, 13, 0, TAU, 20, Palette.INK, 1.6, true)
		b.draw_colored_polygon(PackedVector2Array([bc + Vector2(-7, 9), bc + Vector2(-12, 16), bc + Vector2(-1, 11)]), Palette.PAPER_LIGHT)
		for k in 3:
			b.draw_circle(bc + Vector2(-5 + k * 5, 0), 1.8, Palette.INK)
		if story:
			# rw15: a little sealed letter at the cameo's foot: a chapter of their story is waiting
			var lc := c + Vector2(-24, 26)
			var lr := Rect2(lc - Vector2(15, 10), Vector2(30, 21))
			b.draw_rect(Rect2(lr.position + Vector2(1, 2), lr.size), Color(0, 0, 0, 0.25))
			b.draw_rect(lr, Palette.PAPER_LIGHT)
			b.draw_rect(lr, Palette.INK, false, 1.6)
			b.draw_polyline(PackedVector2Array([lr.position, lc + Vector2(0, 3), Vector2(lr.end.x, lr.position.y)]), Palette.INK, 1.6, true)
			b.draw_circle(lc + Vector2(0, 4), 4.6, Color("#a8443a"))
			b.draw_circle(lc + Vector2(0, 4), 2.2, Color("#d9786a")))
	# mouse buttons only: a touch arrives as both a touch and an emulated click, and the slip that opens
	# under the finger mustn't take the second one as "close"
	b.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			b.accept_event()
			open_chat(npc))
	var tag := Control.new()
	tag.name = "Tag"
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.position = Vector2(PROMPT_SIZE.x - 6, 12)
	tag.size = Vector2(136, 50)
	var nm := FR.name_of(npc)
	tag.draw.connect(func():
		Palette.draw_paper(tag, Rect2(Vector2.ZERO, tag.size), 7 + npc.length(), Palette.PAPER, {"amp": 1.5, "shadow": 1.0})
		var cap: String = {"chat": "CHAT WITH", "sit": "SIT WITH · 1 H", "gift": "A GIFT FOR", "fav": "A FAVOUR FROM"}.get(mode, "")
		var red := story and mode != "chat"
		if red:
			# (round 2: short enough to sit inside the tag: "ON HIS MIND")
			cap = "ON %s MIND" % CH.pron(npc).to_upper()
		tag.draw_string(Palette.font_ui_black, Vector2(14, 20), cap, HORIZONTAL_ALIGNMENT_LEFT, tag.size.x - 20, ScreenFit.text_size(Palette.font_ui_black, cap, tag.size.x - 20, 16), Palette.ink(Palette.DANGER) if red else Color(Palette.INK, 0.7))
		tag.draw_string(Palette.font_hand, Vector2(14, 42), nm, HORIZONTAL_ALIGNMENT_LEFT, tag.size.x - 20, 24, Palette.INK))
	b.add_child(tag)
	add_child(b)
	return b

## Shows a prompt (fading in, its tag out for TAG_SECS then folding away).
func _reveal(p: Control) -> void:
	p.visible = true
	p.modulate.a = 0.0
	create_tween().tween_property(p, "modulate:a", 1.0, 0.25)
	var tag: Control = p.get_node_or_null("Tag")
	if tag:
		tag.modulate.a = 1.0
		var tw := create_tween()
		tw.tween_interval(TAG_SECS)
		tw.tween_property(tag, "modulate:a", 0.0, 0.4)

# ============================================================================================
# the chat
# ============================================================================================
## Opens npc's chat slip here (the cameo's tap; shot scripts call it too). Returns the previewed chat.
func open_chat(npc: String) -> Dictionary:
	if _slip != null or visiting:
		return {}
	var c := FR.chat_preview(npc, _key)
	var can_gift := GF.can_give(npc, _key)
	if c.is_empty():
		# rw13: today's chat is done, but there's time to sit: their offer and the button
		var inpl: Dictionary = CH.in_place(npc, _key)
		if FR.can_visit(npc, _key):
			# rw15: with their chapter ready here, its own line ("Something on the back step this morning.")
			var cho: Dictionary = CH.ready_at(npc, FR.spot_key(npc))
			c = {"npc": npc, "name": FR.name_of(npc), "kind": "offer", "points": 0, "tier": FR.tier(npc),
				"text": CH.offer(cho) if CH.offer(cho) != "" else str(FR.spot_now(npc).get("offer", "Stay a while?"))}
		elif not inpl.is_empty():
			# rw15 round 2: no time to sit, but their chapter can be told right here
			c = {"npc": npc, "name": FR.name_of(npc), "kind": "offer", "points": 0, "tier": FR.tier(npc),
				"text": CH.offer(inpl) if CH.offer(inpl) != "" else "Got a minute?"}
		elif can_gift:
			# rw14: you've brought something: their hello and the gift button
			c = {"npc": npc, "name": FR.name_of(npc), "kind": "gift", "points": 0, "tier": FR.tier(npc),
				"text": FR._text(npc, str(GF.gift_def(npc).get("hello", "Hello again.")))}
		elif FV.offer_at(_key).has(npc):
			# rw17: today's chat is done, but they've a favour to offer
			c = {"npc": npc, "name": FR.name_of(npc), "kind": "favour", "points": 0, "tier": FR.tier(npc), "text": FavourUI.offer_line(npc)}
		else:
			return {}
	PSfx.play("page", 1.1, -6.0)
	var a := _anchor()
	var vp := get_viewport().get_visible_rect().size
	var s = ChatSlip.make(c, float(a.slip))
	if FR.can_visit(npc, _key):
		s.visit_txt = "%s · 1 h" % (CH.on_mind(npc) if CH.ready_here(npc, _key) else FR.visit_text(npc))
		s.visit_note = FR.visit_note(npc) + (Visits.gift_note(npc) if not can_gift and not CH.ready_here(npc, _key) else "")
	elif not CH.in_place(npc, _key).is_empty():
		# rw15 round 2: told in place (the till): the chapter's own warmth and time
		var ipc: Dictionary = CH.in_place(npc, _key)
		var w := int(ipc.get("results", {}).get("warm", 0))
		s.visit_txt = "%s · %s" % [CH.on_mind(npc), "1 h" if CH.mins(ipc) == 60 else "%d min" % CH.mins(ipc)]
		s.visit_note = "a chapter of %s story" % CH.pron(npc) + (" · +%d warmth" % w if w > 0 else "")
	# rw17: a favour to offer: the visit plays it at its end (said on the note); with no visit or chapter
	# here, the slip's button is theirs: "Dot has a favour to offer"
	var fav := FV.offer_at(_key).has(npc)
	if fav:
		if s.visit_txt == "":
			s.visit_txt = "%s has a favour to offer" % FR.name_of(npc)
			s.visit_note = "a few minutes · %s" % FV.fav_name(npc).to_lower()
		elif FR.can_visit(npc, _key) and not CH.ready_here(npc, _key):
			s.visit_note += " · and a favour to offer"
	if can_gift:
		var gi := GF.waiting_for(npc)
		s.gift_txt = "Give it to %s" % FR.name_of(npc)
		s.gift_note = "the %s · %s" % [str(ItemDB.get_def(str(gi.id)).get("name", "piece")), GF.note_for(npc, gi)]
	if bool(a.up):
		s.grow_up = true
		s.position = Vector2(float(a.x), vp.y - float(a.bottom))
	else:
		s.position = Vector2(float(a.x), float(a.top))
	_slip = s
	_slip_c = c
	_slip_seen = 0.0
	for p in _prompts.values():
		if is_instance_valid(p):
			p.visible = false
	add_child(s)
	s.closed.connect(_on_slip_closed.bind(s))
	s.visit.connect(_on_visit.bind(npc))
	s.gift.connect(_on_gift.bind(npc))
	return c

func _tick_slip(dt: float, calm: bool) -> void:
	if _slip == null or _slip_c.is_empty() or bool(_slip_c.get("_booked", false)) or str(_slip_c.get("kind", "")) in ["offer", "gift", "favour"]:
		return
	if not calm:
		return
	_slip_seen += dt
	if _slip_seen >= COMMIT_SECS:
		var r := FR.commit_chat(_slip_c)
		_slip_c["_booked"] = true
		if not r.is_empty():
			shown.append(r)
			if _prompts.has(str(r.npc)):
				_prompts[str(r.npc)].queue_free()
				_prompts.erase(str(r.npc))

func _on_slip_closed(s: Control) -> void:
	if _slip == s:
		_slip = null
		_slip_c = {}
		_calm = 0.0

## rw13: the slip's "Sit with ... · 1 h": the chat on it counts as read, the slip goes, the visit plays
## (an hour of the clock), then the prompts come back as they are.
func _on_visit(npc: String) -> void:
	if FR.can_visit(npc, _key):
		await sit_with(npc)
	elif not CH.in_place(npc, _key).is_empty():
		await tell_here(npc)
	elif FV.offer_at(_key).has(npc):
		await hear_favour(npc)

## rw17: npc offers their favour here (the slip's "Dot has a favour to offer"; shot scripts call it too):
## the chat on the slip counts as read, the scene plays, a few minutes pass. Returns the level offered.
func hear_favour(npc: String) -> int:
	if visiting or not FV.offer_at(_key).has(npc):
		return 0
	if not _slip_c.is_empty() and not str(_slip_c.get("kind", "")) in ["offer", "favour"] and not bool(_slip_c.get("_booked", false)):
		var r := FR.commit_chat(_slip_c)
		_slip_c["_booked"] = true
		if not r.is_empty():
			shown.append(r)
	if _slip and is_instance_valid(_slip):
		_slip.dismiss()
	visiting = true
	_clear_prompts()
	var lv: int = await FavourUI.tell(npc, _key)
	if lv > 0:
		GameState.advance_time(10)
		favours.append({"npc": npc, "lvl": lv})
	visiting = false
	_calm = 0.0
	return lv

## rw17: what a favour left waiting for you here (Ike's piece at the till, June's find), as you arrive.
func _fav_arrive() -> void:
	visiting = true
	_clear_prompts()
	await FavourUI.arrive(_key)
	visiting = false
	_calm = 0.0

## rw15 round 2: plays npc's chapter in place here (the slip's "Something's on Ike's mind" where there's no
## time to sit; shot scripts call it too). Returns the result ({} if none was ready).
func tell_here(npc: String, way := "chat") -> Dictionary:
	if visiting:
		return {}
	if not _slip_c.is_empty() and str(_slip_c.get("kind", "")) != "offer" and not bool(_slip_c.get("_booked", false)):
		var r := FR.commit_chat(_slip_c)
		_slip_c["_booked"] = true
		if not r.is_empty():
			shown.append(r)
	if _slip and is_instance_valid(_slip):
		_slip.dismiss()
	visiting = true
	_clear_prompts()
	var v: Dictionary = await Visits.play_here(npc, _key, way)
	visiting = false
	_calm = 0.0
	if not v.is_empty():
		visits.append(v)
	return v

## Plays a day visit with npc here (the slip's button; shot scripts call it too). Returns the visit.
func sit_with(npc: String) -> Dictionary:
	if visiting or not FR.can_visit(npc, _key):
		return {}
	if not _slip_c.is_empty() and str(_slip_c.get("kind", "")) != "offer" and not bool(_slip_c.get("_booked", false)):
		var r := FR.commit_chat(_slip_c)
		_slip_c["_booked"] = true
		if not r.is_empty():
			shown.append(r)
	if _slip and is_instance_valid(_slip):
		_slip.dismiss()
	visiting = true
	_clear_prompts()
	var key := _key
	var v: Dictionary = await Visits.play_day(npc, key)
	visiting = false
	_calm = 0.0
	if not v.is_empty():
		visits.append(v)
	return v

## rw14: the slip's "Give June the ...": the chat on it counts as read, the slip goes, the gift's handed
## over and their reaction plays; then the prompts come back as they are.
func _on_gift(npc: String) -> void:
	await give_gift(npc)

## Gives npc the piece set aside for them, here (the slip's button; shot scripts call it too).
func give_gift(npc: String) -> Dictionary:
	if visiting or not GF.can_give(npc, _key):
		return {}
	if not _slip_c.is_empty() and not str(_slip_c.get("kind", "")) in ["offer", "gift"] and not bool(_slip_c.get("_booked", false)):
		var r := FR.commit_chat(_slip_c)
		_slip_c["_booked"] = true
		if not r.is_empty():
			shown.append(r)
	if _slip and is_instance_valid(_slip):
		_slip.dismiss()
	visiting = true
	_clear_prompts()
	var g: Dictionary = await SetAside.present(npc)
	visiting = false
	_calm = 0.0
	if not g.is_empty():
		given.append(g)
	return g

## True while a chat slip is open (tests, shots).
func slip_open() -> bool:
	return _slip != null

## rw17: true when a screen point lands on something of ours that takes taps (the slip's buttons, its
## cameo, a waiting cameo): scenes that read raw input (the booth's shelves) leave that tap to us.
func covers(p: Vector2) -> bool:
	if not enabled:
		return false
	if _slip and is_instance_valid(_slip):
		for c in [_slip._btn, _slip._gbtn, _slip._cam]:
			if c and is_instance_valid(c) and c.is_visible_in_tree() and c.get_global_rect().has_point(p):
				return true
	for pr in _prompts.values():
		if is_instance_valid(pr) and pr.is_visible_in_tree() and pr.get_global_rect().has_point(p):
			return true
	return false

# ============================================================================================
# tier-ups
# ============================================================================================
func _on_tier_up(npc: String, t: int) -> void:
	var msg := FR.toast_text(npc, t)
	toasts.append({"npc": npc, "tier": t, "text": msg})
	_queue.append({"npc": npc, "tier": t, "text": msg})

## Tier-ups still waiting for a quiet moment.
func queued() -> Array:
	return _queue

func _tappable() -> bool:
	if _key == "hub":
		return true
	if _key == "booth":
		var sc := get_tree().current_scene
		return sc != null and "mode" in sc and str(sc.get("mode")) == "curate"
	return false

func _tick_card(dt: float, calm: bool) -> void:
	if _card != null:
		# your hands are full: the card steps aside, and has its time once they're free
		_card.visible = not _hands_full()
		if not _card.visible:
			return
		_card_t += dt
		if _card_t >= CARD_SECS * PatinaSettings.extra_time():
			_close_card()
		return
	# rw22: never over the notebook (it sat on the People page's header and the friend's name); it waits for the next scene
	if _queue.is_empty() or not calm or _key == "title" or _key == "notebook" or _key == "" or _since < 0.6:
		return
	# the first morning's map is new enough: the card waits for the first stop instead of covering the pins
	if _key == "hub" and GameState.day == 1:
		return
	var q: Dictionary = _queue.pop_front()
	_show_card(q)

func _show_card(q: Dictionary) -> void:
	var npc := str(q.npc)
	var t := int(q.tier)
	var tap := _tappable()
	var vp := get_viewport().get_visible_rect().size
	var c := Control.new()
	c.size = Vector2(470, 124)
	c.position = Vector2((vp.x - c.size.x) * 0.5, 88)
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	c.set_meta("npc", npc)
	var col := Color(str(Palette.cast_info(npc).get("color", "#6b4a6e")))
	var head := "Not rivals any more" if t == 0 else FR.tier_name(npc, t)
	var line: String = {0: "We've put it behind us.", 1: "On friendly terms now.", 2: "We're Friends now.", 3: "Close friends now.", 4: "Kindred spirits."}.get(t, "")
	c.draw.connect(func():
		Palette.draw_paper(c, Rect2(Vector2.ZERO, c.size), 77 + npc.length(), Palette.PAPER_LIGHT, {"amp": 2.0, "shadow": 1.4})
		# a ribbon of their colour across the top-left corner
		c.draw_rect(Rect2(0, 0, c.size.x, 6), col)
		PA.draw_cameo(c, Vector2(62, 64), 38, 46, npc, "laugh", false, Color("#efe3cc"), 1.2)
		c.draw_string(Palette.font_ui_black, Vector2(124, 32), FR.name_of(npc).to_upper() + " & YOU", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.ink(col))
		c.draw_string(Palette.font_hand, Vector2(122, 66), head, HORIZONTAL_ALIGNMENT_LEFT, 330, 34, PA.THREAD)
		c.draw_string(Palette.font_body, Vector2(124, 90), line, HORIZONTAL_ALIGNMENT_LEFT, 200, 16, Palette.INK)
		PA.draw_buttons(c, Vector2(338, 84), maxi(t, 0), 0.0, 9.0, 26.0)
		if tap:
			c.draw_string(Palette.font_hand, Vector2(124, 114), "tap to see their page", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(PA.PENCIL, 0.85)))
	c.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed:
			c.accept_event()
			var go := tap and _tappable() and _scene_calm()
			var back := _key
			_close_card()
			if go:
				Router.goto("notebook", {"tab": "people", "person": npc, "back": back}))
	add_child(c)
	_card = c
	_card_t = 0.0
	c.scale = Vector2(0.9, 0.9)
	c.pivot_offset = c.size * 0.5
	c.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(c, "modulate:a", 1.0, 0.2)
	tw.tween_property(c, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	PSfx.play("chime", 1.0, -2.0)

func _close_card() -> void:
	if _card and is_instance_valid(_card):
		var c := _card
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tw := create_tween()
		tw.tween_property(c, "modulate:a", 0.0, 0.2)
		tw.tween_callback(c.queue_free)
	_card = null

## The celebration card on screen (tests, shots), or null.
func card() -> Control:
	return _card
