extends Control
## SET PIECE: Benny's goose alarm (P8, w7_teapot_hunt). The real Swapline app (P6: SwapPhone/SwapApp,
## sellers who answer in character, offers, the 45-minute pickup with the hands-on SwapInspect) with two
## "Larkspur teapot" listings at the top of today's feed:
##   * Gloria R., a picker from Millbrook: "LARKSPUR POTTERY 'Falls' Teapot, 1920s - excellent", a crisp
##     photo, $180, an honest seller who believes it. It's a heavy reproduction with a printed blue stamp.
##   * Doreen P., out on Mill Road: "old green teapot w flowers", one dark blurry photo, $120 OBO. Real.
## Ask either seller for a photo of the base, or about damage, and they describe exactly what's there;
## Rosalind's notes (left) and Benny (right) tell you what that means. Agree a price, drive out, inspect.
## Short of cash at Doreen's? Benny lends it: a real debt (flags.benny_debt) added to the week-10 rent.
## Leaving without the real one keeps the window open (the beat replays on the phone, days 44-46).
## Outcome -> VN label: got_real | got_both | fake_only | none (none_last on the last day)

const Phone := preload("res://scenes/venues/online/swap_phone.gd")
const Pickup := preload("res://scenes/venues/online/swap_pickup.gd")
const SData := preload("res://scenes/venues/online/swap_data.gd")
const Kit := preload("res://scenes/venues/thrift/p6_kit.gd")
const SP := preload("res://scenes/hub/set_pieces.gd")

const DECOY_ID := "STORY_teapot_gloria"
const REAL_ID := "STORY_teapot_doreen"

## What the two sellers say about their teapot (added to their real replies).
const TALK := {
	DECOY_ID: {"photo": "Here's the base! Gorgeous crisp blue maker's stamp, LPW and the little flower, not a scratch on it.",
		"damage": "None at all. It's a very solid piece, heavy, you can feel the quality. Looks like it was never used."},
	REAL_ID: {"photo": "Grandson says the flower on the bottom is pushed INTO the clay, with letters. LPW? And the knob on the lid is a little closed-up flower bud.",
		"damage": "A tiny chip inside the lid, and the glaze has fine lines. It's light as anything, I always worried I'd drop it."},
}
const BENNY := {
	"start": ["Two Larkspur teapots in one morning. One of these is a goose. One is a decoy.", "surprised"],
	"open_decoy": ["Gorgeous photo. Like, *catalogue* gorgeous. Ask her about the base.", "thinking"],
	"open_real": ["That photo is 90% thumb. I respect it. Ask her for the bottom.", "laugh"],
	"decoy_photo": ["\"Crisp blue stamp.\" Printed, then. Rosalind's note says pressed. Hmm.", "worried"],
	"decoy_damage": ["\"Heavy.\" Real Larkspur is light. That's a reproduction, or I'm a pigeon.", "annoyed"],
	"real_photo": ["Pushed INTO the clay. Closed bud. That's it. THAT'S THE GOOSE.", "surprised"],
	"real_damage": ["Light as anything, fine crazing. That's river clay. Don't lowball her, she's lovely.", "smile"],
	"agreed": ["Deal's done. Cash on pickup, no deposits. Rule one. Go go go.", "laugh"],
	"fake_bought": ["Okay. That's... a very heavy doorstop. Doreen's is still up. Message her?", "worried"],
	"walked": ["Walking away is a skill. Rosalind walked out of more deals than she made.", "smile"],
}

signal _closed(outcome: String)

var script_id := "w7_teapot_hunt"
var opts := {}
## Put the phone down now and there's no coming back to it (set_pieces.gd).
var last_day := false
var phone: Control
var app: Control
var listings: Array = []
var decoy: Dictionary = {}
var real: Dictionary = {}
var chats := {}
var outcome := ""
var _top: TopBar
var _side: Control   # the notes either side of the phone, on the same centred board
var _notes: Control
var _benny: Control
var _benny_face: Control
var _benny_l: Label
var _seen := {}
var _busy := false
var _last_benny := ""
var _done_b: BrassButton

signal phase_changed(phase: String)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(Kit.bg("res://art/backgrounds/booth.svg", Color(0.48, 0.45, 0.44)))
	var dim := ColorRect.new()
	dim.color = Color(0.08, 0.05, 0.04, 0.35)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Kit.full_rect(dim)
	add_child(dim)

func play(_travel: int) -> String:
	_make_listings()
	var hunt: Dictionary = GameState.flags.get("teapot_hunt", {}) if typeof(GameState.flags.get("teapot_hunt", {})) == TYPE_DICTIONARY else {}
	chats = hunt.get("chats", {}) if typeof(hunt.get("chats", {})) == TYPE_DICTIONARY else {}
	# the day's ordinary listings are Swapline's own: bought or blocked in one place is so in the other
	var feed: Dictionary = SData.feed_state().chats
	chats.merge(feed, true)
	await get_tree().create_timer(0.2).timeout
	phase_changed.emit("intro")
	if not bool(hunt.get("intro", false)):
		await VN.play(script_id, "start")
	else:
		await VN.play(script_id, "again")
	hunt["intro"] = true
	GameState.flags["teapot_hunt"] = hunt
	_build()
	phase_changed.emit("feed")
	_benny_say("start")
	outcome = await _closed
	GameState.set_flag("teapot_hunt_result", outcome)
	hunt["chats"] = {}
	for id in chats:
		var to: Dictionary = hunt.chats if id in [DECOY_ID, REAL_ID] else feed
		to[id] = chats[id]
	GameState.flags["teapot_hunt"] = hunt
	phase_changed.emit("payoff")
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.3)
	await tw.finished
	await VN.play(script_id, "none_last" if outcome == "none" and last_day else outcome)
	return ""

# ------------------------------------------------------------------------------------------ listings
func _make_listings() -> void:
	var di := SP.story_inst("larkspur_teapot", "online", 440117, false)
	di["condition"] = 96
	di["dirt"] = 6
	di["provenance"] = "From a Swapline listing by Gloria R.: \"LARKSPUR POTTERY 'Falls' Teapot, 1920s - excellent\"."
	decoy = _listing(DECOY_ID, di, "savvy", "Gloria R.", 180, "Larkspur 'Falls' Teapot, 1920s - excellent",
		"Larkspur Pottery Works teapot with the iris spikes. Clear maker's stamp on base. Excellent, no damage. From a collection in Millbrook. Price is firm-ish, serious buyers only.",
		{"bg": "table", "blur": 0.05, "rot": 0.02, "zoom": 1.0, "off": Vector2(0, 0.02), "tint": 0, "dark": 0.0, "glare": false, "thumb": false,
			"stock": false, "seed": 11, "clutter": 0, "flash": false, "crop": false, "stamp": false}, "lot", "the strip mall on Mill Road", 9.4, "35 min ago", "#4f6b8a")
	var ri := SP.story_inst("larkspur_teapot", "online", 440118, true)
	ri["dirt"] = 38
	ri["condition"] = mini(int(ri.get("condition", 80)), 84)
	ri["provenance"] = "From Doreen P. on Mill Road: \"was my great grandmas\". She has a goat. The goat was unmoved."
	real = _listing(REAL_ID, ri, "sentimental", "Doreen P.", 120, "old green teapot w flowers - $120 OBO",
		"Was my great grandmas. Green with blue flower spikes. Lid fits real tight, it sort of sighs. Some fine lines in the glaze. Has a little flower in the bottom. Goat not included.",
		{"bg": "dark", "blur": 0.85, "rot": -0.3, "zoom": 1.3, "off": Vector2(0.12, -0.1), "tint": 1, "dark": 0.42, "glare": true, "thumb": true,
			"stock": false, "seed": 12, "clutter": 2, "flash": true, "crop": false, "stamp": true}, "porch", "a farmhouse off Mill Road", 11.2, "11 min ago", "#b0507a")
	listings = [real, decoy]
	var extra: Array = SData.listings(GameState.day)
	for i in mini(4, extra.size()):
		listings.append(extra[i])

func _listing(id: String, inst: Dictionary, persona: String, nm: String, price: int, title: String, desc: String, photo: Dictionary,
		pk: String, place: String, dist: float, posted: String, col: String) -> Dictionary:
	var first := nm.get_slice(" ", 0)
	var seller := {"name": nm, "initials": first.substr(0, 1) + nm.get_slice(" ", 1).substr(0, 1), "persona": persona, "color": col,
		"joined": "Joined 2016" if persona == "savvy" else "Joined 2023", "rating": 4.9 if persona == "savvy" else 4.7,
		"reviews": 212 if persona == "savvy" else 3, "reply": "Usually replies in minutes" if persona == "savvy" else "Usually replies within a few hours",
		"skin": 1 if persona == "savvy" else 0, "hair": 2, "hair_col": 1 if persona == "savvy" else 4, "shirt": col,
		"glasses": persona == "sentimental", "cap": false, "beard": false, "age": 0.5 if persona == "savvy" else 0.85}
	return {"id": id, "inst": inst, "shown_id": "larkspur_teapot", "persona": persona, "price": price, "title": title, "desc": desc,
		"dist": dist, "posted": posted, "seller": seller, "photo": photo, "place_kind": pk, "place": place, "is_new": true, "story": true}

# ------------------------------------------------------------------------------------------ build
func _build() -> void:
	phone = Phone.new()
	add_child(phone)
	app = phone.app
	app.setup(listings, chats, [])
	app.open_feed()
	app.time_spent.connect(func(m: int): GameState.advance_time(m); _top.refresh(); _check_time())
	app.pickup_requested.connect(_pickup)
	app.sell_pressed.connect(func(): Toast.show_toast("Not now. Teapot first.", "info", "phone"))
	_side = Control.new()
	_side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_side)
	ScreenFit.centre(_side, true)
	_build_notes()
	_build_benny()
	_top = TopBar.new()
	_top.title = ""
	add_child(_top)
	_done_b = BrassButton.make("Put the phone down", "rose", 290, 66)
	_done_b.position = Vector2(974, 640)
	_done_b.pressed.connect(_on_done)
	_side.add_child(_done_b)

func _build_notes() -> void:
	_notes = Control.new()
	_notes.position = Vector2(14, 100)
	_notes.size = Vector2(304, 430)
	_notes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notes.draw.connect(_draw_notes)
	_side.add_child(_notes)

func _draw_notes() -> void:
	var c := _notes
	var r := Rect2(Vector2.ZERO, c.size)
	Palette.draw_paper(c, r, 81, Color("#f3ead2"), {"amp": 2.0, "shadow": true, "rule": true})
	c.draw_rect(Rect2(110, -8, 80, 20), Color(Palette.BRASS, 0.5))
	c.draw_string(Palette.font_ui_black, Vector2(16, 30), "ROSALIND'S NOTES · THE TEAPOT", HORIZONTAL_ALIGNMENT_LEFT, 280, 16, Palette.PLUM)
	var lines := [["Spur mark PRESSED under the foot", true], ["Lid finial: a closed larkspur bud", true], ["Glaze pools darker in the cracks", true],
		["Light in the hand. River clay.", true], ["Copies: PRINTED stamp,", false], ["heavy, cold body, too perfect", false]]
	var y := 66.0
	for l in lines:
		var col: Color = Palette.INK if l[1] else Palette.DANGER.darkened(0.1)
		c.draw_string(Palette.font_hand, Vector2(18, y), ("· " if l[1] else "✗ ") + str(l[0]), HORIZONTAL_ALIGNMENT_LEFT, 276, 20, col)
		y += 30.0
	c.draw_line(Vector2(18, y - 8), Vector2(286, y - 8), Color(Palette.INK, 0.2), 1.0)
	c.draw_string(Palette.font_hand, Vector2(18, y + 20), "\"Photos lie. Clay doesn't.\"", HORIZONTAL_ALIGNMENT_LEFT, 276, 21, Palette.ink(Palette.ROSE))
	# what each seller has told you so far
	y += 54.0
	c.draw_string(Palette.font_ui_black, Vector2(18, y), "WHAT THE SELLERS SAID", HORIZONTAL_ALIGNMENT_LEFT, 276, 16, Palette.ink(Palette.TEAL))
	y += 22.0
	for pair in [[REAL_ID, "Doreen"], [DECOY_ID, "Gloria"]]:
		var k: Dictionary = _seen.get(pair[0], {})
		var bits: Array = []
		if k.has("photo"):
			bits.append("mark pressed in" if pair[0] == REAL_ID else "printed stamp")
		if k.has("damage"):
			bits.append("light, crazed" if pair[0] == REAL_ID else "heavy")
		var t := "%s: %s" % [pair[1], ", ".join(bits) if not bits.is_empty() else "ask about the base"]
		c.draw_string(Palette.font_hand, Vector2(18, y), t, HORIZONTAL_ALIGNMENT_LEFT, 276, 19, Palette.INK if not bits.is_empty() else Palette.INK_SOFT)
		y += 26.0

func _build_benny() -> void:
	_benny = Control.new()
	_benny.position = Vector2(966, 100)
	_benny.size = Vector2(300, 250)
	_benny.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_benny.draw.connect(func():
		var r := Rect2(Vector2(0, 30), _benny.size - Vector2(0, 30))
		Palette.draw_paper(_benny, r, 17, Color("#f7e48a"), {"amp": 1.5, "shadow": true})
		_benny.draw_multiline_string(Palette.font_ui_black, Vector2(100, 54), "BENNY, OVER YOUR SHOULDER", HORIZONTAL_ALIGNMENT_LEFT, 190, 15, 2, Palette.WOOD_DARK))
	_side.add_child(_benny)
	_benny_face = SP.medallion("benny", "smile", 84)
	_benny_face.position = Vector2(8, 0)
	_benny.add_child(_benny_face)
	_benny_l = Palette.label("", Palette.font_hand, 22, Palette.INK)
	_benny_l.position = Vector2(16, 92)
	_benny_l.size = Vector2(270, 150)
	_benny_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_benny.add_child(_benny_l)

func _benny_say(key: String) -> void:
	if key == _last_benny or not BENNY.has(key):
		return
	_last_benny = key
	var l: Array = BENNY[key]
	_benny_l.text = str(l[0])
	SP.set_medallion_expr(_benny_face, "benny", str(l[1]))
	_benny_face.pivot_offset = _benny_face.size * 0.5
	var tw := create_tween()
	tw.tween_property(_benny_face, "scale", Vector2(1.12, 1.12), 0.1)
	tw.tween_property(_benny_face, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK)
	PSfx.play("blip", 1.3, -10.0)

# ------------------------------------------------------------------------------------------ watching the chats
func _process(_d: float) -> void:
	if app == null or _busy:
		return
	var cur = app.current if "current" in app else null
	if app.screen == "listing" and typeof(cur) == TYPE_DICTIONARY:
		if str(cur.get("id", "")) == DECOY_ID:
			_benny_say("open_decoy")
		elif str(cur.get("id", "")) == REAL_ID:
			_benny_say("open_real")
	for id in [DECOY_ID, REAL_ID]:
		if not chats.has(id):
			continue
		var ch: Dictionary = chats[id]
		var msgs: Array = ch.msgs
		var seen: Dictionary = _seen.get(id, {})
		# after the seller's own reply to "Another photo?" / "Any damage?", they add what they actually see
		for kind in ["photo", "damage"]:
			if seen.has(kind) or not (ch.asked as Dictionary).has(kind):
				continue
			if msgs.is_empty() or str(msgs.back().get("from", "")) == "me" or bool(app._typing):
				continue
			# the seller's generic answer becomes what they actually see (keeps the photo bubble after it)
			var swapped := false
			for mi in range(msgs.size() - 1, -1, -1):
				var mm: Dictionary = msgs[mi]
				if str(mm.get("from", "")) == "them" and mm.has("text"):
					mm["text"] = str(TALK[id][kind])
					swapped = true
					break
				if str(mm.get("from", "")) == "me":
					break
			if not swapped:
				msgs.append({"from": "them", "text": str(TALK[id][kind])})
			seen[kind] = true
			_seen[id] = seen
			_benny_say(("decoy_" if id == DECOY_ID else "real_") + kind)
			GameState.set_flag("teapot_asked_" + ("decoy" if id == DECOY_ID else "real"), 1)
			_notes.queue_redraw()
			if app.screen == "chat" and typeof(cur) == TYPE_DICTIONARY and str(cur.get("id", "")) == id:
				app._render_messages()
		if str(ch.get("status", "")) == "agreed":
			_benny_say("agreed")

func _check_time() -> void:
	if GameState.minutes_left_today() <= 0 and not _busy:
		_busy = true
		Toast.show_toast("It's dark out. Doreen's goat has gone to bed.", "info", "clock")
		await get_tree().create_timer(1.0).timeout
		_closed.emit(_result())

# ------------------------------------------------------------------------------------------ pickup
func _pickup(l: Dictionary) -> void:
	if _busy:
		return
	_busy = true
	app.busy = true
	var chat: Dictionary = app.chat_for(l)
	var due := maxi(0, int(chat.agreed) - int(chat.deposit))
	if str(l.id) == REAL_ID and GameState.money < due:
		phase_changed.emit("loan")
		await VN.play(script_id, "loan")
		if GameState.flag("teapot_loan_ok"):
			var amt := Kit.nice(due - GameState.money + 20)
			GameState.add_money(amt, "Loan from Benny (due with week 10 rent)")
			GameState.flags["benny_debt"] = int(GameState.flags.get("benny_debt", 0)) + amt
			GameState.set_flag("teapot_loan_ok", null)
			_top.refresh()
	var tw := create_tween()
	tw.tween_property(phone, "modulate:a", 0.0, 0.25)
	await tw.finished
	for n in [phone, _notes, _benny, _top, _done_b]:
		n.visible = false
	var p = Pickup.new()
	p.setup(l, chat)
	add_child(p)
	phase_changed.emit("pickup_" + ("real" if str(l.id) == REAL_ID else ("decoy" if str(l.id) == DECOY_ID else "other")))
	var res: Dictionary = await p.finished
	var msgs: Array = chat.msgs
	match str(res.outcome):
		"bought":
			pass   # (the pickup's _pay has it in the chat)
		"walked":
			chat.status = "walked"
			msgs.append({"from": "sys", "text": "You walked away"})
		_:
			chat.status = "noshow"
			msgs.append({"from": "sys", "text": "Seller didn't show"})
	var out := create_tween()
	out.tween_property(p, "modulate:a", 0.0, 0.3)
	await out.finished
	p.queue_free()
	for n in [phone, _notes, _benny, _top, _done_b]:
		n.visible = true
	_top.refresh()
	app.busy = false
	_busy = false
	if str(res.outcome) == "bought" and str(l.id) == REAL_ID:
		GameState.set_flag("teapot_found", 1)
		_closed.emit(_result())
		return
	if str(res.outcome) == "bought" and str(l.id) == DECOY_ID:
		GameState.set_flag("teapot_fake_bought", 1)
		_benny_say("fake_bought")
	elif str(res.outcome) == "walked":
		_benny_say("walked")
	app.open_chat(l)
	phone.modulate.a = 1.0
	_check_time()

func _result() -> String:
	var got_real := _owns(true)
	var got_fake := _owns(false)
	if got_real:
		return "got_both" if got_fake else "got_real"
	if got_fake:
		return "fake_only"
	return "none"

func _owns(genuine: bool) -> bool:
	for it in GameState.inventory:
		if str(it.get("id", "")) == "larkspur_teapot" and bool(it.get("authentic", true)) == genuine:
			return true
	return false

func _on_done() -> void:
	if _busy:
		return
	var how_long := "Doreen's listing comes down tonight." if last_day else "Doreen's listing will stay up a little longer."
	var ok: bool = await ConfirmDialog.ask("Put the phone down?", how_long + " Benny will not stop texting you about it.", "Let it go" if last_day else "Later", "Keep looking", "rose")
	if ok and not _busy:
		_busy = true
		_closed.emit(_result())
