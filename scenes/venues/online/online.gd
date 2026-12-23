extends Control
## P6 Swapline (buying) — venue_online. Your phone, held up close in both hands over the dimmed office: the
## phone is the hero (about half the screen, 18-32 px text). Browse today's local listings (imperfect photos,
## vague titles), message sellers in character, agree a price, drive out for the pickup (45 min) and look the
## piece over before paying. Listings refresh daily. Selling lives in the booth (P7): the Sell tab routes there.
## Benny's sticky note (top right) starts nearly empty and collects lessons as you learn them the hard way
## (lost deposit, ghosting, a fake...), so it teaches instead of spoiling. Tap it to open/close.
## Persistent: GameState.flags.p6_swap = {day, chats, saved, intro, lessons:[ids]}.
## Dev hooks for shot scripts: phone, app, listings, start_pickup(listing), toggle_note(), learn(id).

const VR := preload("res://scenes/hub/venue_rhythm.gd")
const VenueGate := preload("res://scenes/hub/venue_gate.gd")
const Kit := preload("res://scenes/venues/thrift/p6_kit.gd")
const SData := preload("res://scenes/venues/online/swap_data.gd")
const Phone := preload("res://scenes/venues/online/swap_phone.gd")
const Pickup := preload("res://scenes/venues/online/swap_pickup.gd")

## Lessons Benny's note can hold, in the order they're usually learned. The first two are there from the start.
const LESSONS := {
	"photos": "Photos lie. Ask for another one.",
	"inspect": "Look it over before you pay. You can always walk.",
	"deposit": "\"Deposit to hold it\" = gone. Cash on pickup ONLY.",
	"newacct": "Brand-new account + perfect photo + too cheap? Nope.",
	"ghost": "Flaky sellers ghost. Have a backup listing.",
	"fake": "Turn it over. Check the mark. Fakes look great in photos.",
	"lowball": "Lowball the clueless, not the grieving.",
}

var phone: Control
var app: Control
var listings: Array = []
var st: Dictionary = {}
var note_open := false
var _top: TopBar
var _bg: TextureRect
var _note: Control
var _note_btn: Button
var _hint: Label
var _busy := false
var _leaving := false
var _note_k := 0.0
var _new_lesson := ""

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg = Kit.bg("res://art/backgrounds/office.svg", Color(0.5, 0.47, 0.45))
	add_child(_bg)
	var dim := ColorRect.new()
	dim.color = Color(0.08, 0.05, 0.04, 0.4)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Kit.full_rect(dim)
	add_child(dim)
	st = Kit.state("p6_swap")
	# rw5: the feed is the latest wave of listings; chats and saves last as long as the wave does
	var wave: int = VR.wave_now()
	if int(st.get("wave", -1)) != wave:
		st["day"] = GameState.day
		st["wave"] = wave
		st["chats"] = {}
		st["saved"] = []
	if not st.has("chats"):
		st["chats"] = {}
	if not st.has("saved"):
		st["saved"] = []
	if not st.has("lessons"):
		st["lessons"] = ["photos", "inspect"]
	VenueGate.note_trip("online")
	listings = SData.listings(GameState.day)
	phone = Phone.new()
	add_child(phone)
	app = phone.app
	app.setup(listings, st.chats, st.saved)
	app.open_feed()
	app.time_spent.connect(_on_time)
	app.pickup_requested.connect(start_pickup)
	app.sell_pressed.connect(_on_sell)
	app.changed.connect(_on_app_changed)
	# Benny's sticky note (collapsible), to the right of the phone (on the same centred 1280x720 board)
	var side := Control.new()
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(side)
	ScreenFit.centre(side, true)
	_note = Control.new()
	_note.position = Vector2(972, 108)
	_note.size = Vector2(290, 470)
	_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_note.draw.connect(_draw_note)
	side.add_child(_note)
	_note_btn = Button.new()
	_note_btn.flat = true
	_note_btn.focus_mode = Control.FOCUS_NONE
	var e := StyleBoxEmpty.new()
	for k in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		_note_btn.add_theme_stylebox_override(k, e)
	_note_btn.pressed.connect(toggle_note)
	side.add_child(_note_btn)
	_layout_note()
	_hint = Kit.lbl("Drag to scroll · tap a listing", Palette.font_ui_bold, 17, Color(1, 1, 1, 0.75), HORIZONTAL_ALIGNMENT_CENTER)
	_hint.position = Vector2(4, 632)
	_hint.size = Vector2(244, 28)
	side.add_child(_hint)
	_top = TopBar.new()
	_top.title = ""
	_top.show_back = true
	_top.back_pressed.connect(_on_back)
	add_child(_top)
	if GameState.minutes_left_today() <= 0:
		_day_over()
		return
	# entered directly on a story day (Two Larkspur teapots): the set piece runs here
	if await VenueGate.gate(self, "online", false):
		return
	if not bool(st.get("intro", false)):
		await _intro()
	# rw8: Benny's Swapline contacts: word on who a Swapline buyer / the city buyer sells to, and a way back
	_busy = true
	await GameState.lark().chains().venue_offers("online", self)
	_busy = false

func _process(delta: float) -> void:
	var target := 1.0 if note_open else 0.0
	if absf(_note_k - target) > 0.001:
		_note_k = move_toward(_note_k, target, delta * 6.0)
		_note.queue_redraw()
		_layout_note()

func _intro() -> void:
	_busy = true
	st["intro"] = true
	await get_tree().create_timer(0.35).timeout
	VN.begin()
	VN.show_char("benny", "smile", "left")
	await VN.say("benny", "Ayy, Swapline! The whole county's garage, in your pocket.", "smile")
	await VN.say("benny", "Real talk: the photos are trash. Blurry, sideways, somebody's thumb. That's where the deals hide.", "laugh")
	await VN.say("benny", "Message, agree a price, drive out. Then LOOK at it before you hand over cash. You can always walk.", "neutral")
	await VN.say("benny", "I'll put tips on that sticky as you go. Some lessons you gotta learn the hard way, though.", "smile")
	await VN.finish()
	_busy = false

func _on_app_changed() -> void:
	_hint.visible = app.screen == "feed"
	_scan_lessons()

func _on_time(m: int) -> void:
	GameState.advance_time(m)
	_top.refresh()
	_check_time()

func _check_time() -> void:
	if _leaving or GameState.minutes_left_today() > 0:
		return
	_day_over()

## The day ran out: one narration line (no toast, the hub announces the end of the day itself), then home.
func _day_over() -> void:
	if _leaving:
		return
	_leaving = true
	_busy = true
	await get_tree().create_timer(0.5).timeout
	await VN.say("", "It's late. Sellers stop answering after dark. Swapline can wait till tomorrow.")
	Router.goto("hub")

## The Sell tab: Swapline's selling screens (P7's seller phone) open right here over the buying app,
## same app chrome, no trip to the mall. Its Browse tab (or "Back to browsing") returns to the feed.
var _sell_phone: CanvasLayer
func _on_sell() -> void:
	if _sell_phone != null or _leaving:
		return
	_busy = true
	var SP = load("res://scenes/booth/swapline_phone.gd")
	_sell_phone = SP.new()
	_sell_phone.from_buy = true
	_sell_phone.add_to_group("swapline_phone")
	var tw := create_tween().set_parallel(true)
	tw.tween_property(phone, "position:y", 760.0, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(_note, "modulate:a", 0.0, 0.2)
	tw.tween_property(_note_btn, "modulate:a", 0.0, 0.2)
	_hint.visible = false
	get_tree().root.add_child(_sell_phone)
	await _sell_phone.closed
	_sell_phone = null
	_top.refresh()
	if not is_inside_tree():
		return
	app.open_feed()
	var tw2 := create_tween().set_parallel(true)
	tw2.tween_property(phone, "position:y", 0.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw2.tween_property(_note, "modulate:a", 1.0, 0.25)
	tw2.tween_property(_note_btn, "modulate:a", 1.0, 0.25)
	await tw2.finished
	_busy = false
	_check_time()

func _on_back() -> void:
	if _busy:
		return
	if app.screen != "feed":
		app._on_back()
		return
	Router.goto("hub")

# ------------------------------------------------------------------------------------------ lessons
## Add a lesson to Benny's note (pops the note open briefly the first time).
func learn(id: String) -> void:
	var ls: Array = st.lessons
	if ls.has(id) or not LESSONS.has(id):
		return
	ls.append(id)
	_new_lesson = id
	_note.queue_redraw()
	_fresh.append(id)
	if _fresh.size() == 1:
		_announce.call_deferred()

## One short toast per batch of lessons; the full text lives on the note (marked NEW).
var _fresh: Array = []
func _announce() -> void:
	if _fresh.is_empty():
		return
	PSfx.play("page", 1.2, -6.0)
	# no toast (it would sit over the phone's header): the note itself wears a NEW badge and gives a little hop
	_fresh.clear()
	if _note and not PatinaSettings.less_motion:
		_note.pivot_offset = Vector2(145, 0)
		var tw := _note.create_tween()
		tw.tween_property(_note, "rotation", 0.05, 0.12)
		tw.tween_property(_note, "rotation", -0.04, 0.14)
		tw.tween_property(_note, "rotation", 0.0, 0.2).set_trans(Tween.TRANS_BACK)

func _scan_lessons() -> void:
	for l in listings:
		if not st.chats.has(l.id):
			continue
		var s := str(st.chats[l.id].status)
		match s:
			"ghosted":
				learn("ghost")
			"blocked":
				if str(l.persona) == "sentimental":
					learn("lowball")
			"noshow":
				if int(st.chats[l.id].get("deposit", 0)) > 0:
					learn("deposit")
					learn("newacct")

func toggle_note() -> void:
	note_open = not note_open
	_new_lesson = ""
	PSfx.play("page", 1.3 if note_open else 1.0, -8.0)

func _note_size() -> Vector2:
	var closed := Vector2(236, 132)
	var fs := _note_fs()
	var lines := 0
	for id in st.lessons:
		lines += Kit.wrap(Palette.font_hand, str(LESSONS[id]), fs, 230).size()
	var open := Vector2(290, 120 + lines * (fs + 5) + (st.lessons as Array).size() * 10)
	return closed.lerp(open, ease(_note_k, -2.0))

## Biggest hand-lettering size that still keeps the open note on screen (it grows as Benny's tips pile up).
func _note_fs() -> int:
	for fs in [24, 22, 20, 19, 18]:
		var lines := 0
		for id in st.lessons:
			lines += Kit.wrap(Palette.font_hand, str(LESSONS[id]), fs, 230).size()
		if 120 + lines * (fs + 5) + (st.lessons as Array).size() * 10 <= 600:
			return fs
	return 18

func _layout_note() -> void:
	var s := _note_size()
	_note_btn.position = _note.position
	_note_btn.size = Vector2(maxf(s.x, 96), maxf(s.y, 96))

func _draw_note() -> void:
	var c := _note
	var s := _note_size()
	var r := Rect2(Vector2.ZERO, s)
	c.draw_set_transform(Vector2.ZERO, 0.02, Vector2.ONE)
	Palette.draw_paper(c, r, 61, Color("#fff4a8"), {"shadow": 1.2})
	c.draw_rect(Rect2(r.size.x * 0.5 - 44, -12, 88, 24), Color(1, 1, 1, 0.45))
	c.draw_string(Palette.font_hand, Vector2(22, 46), "BENNY'S TIPS", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color("#2f6f73"))
	c.draw_line(Vector2(22, 56), Vector2(196, 58), Color("#2f6f73", 0.6), 2.5)
	var n: int = (st.lessons as Array).size()
	if _note_k < 0.5:
		var a := 1.0 - _note_k * 2.0
		c.draw_string(Palette.font_hand, Vector2(22, 92), "%d tip%s · tap to read" % [n, "" if n == 1 else "s"], HORIZONTAL_ALIGNMENT_LEFT, -1, 23, Color(Palette.INK, a))
		if _new_lesson != "":
			Palette.draw_round_rect(c, Rect2(s.x - 70, 64, 56, 28), 14, Color("#e8735a", a))
			c.draw_string(Palette.font_ui_black, Vector2(s.x - 59, 84), "NEW", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1, a))
	else:
		var a := (_note_k - 0.5) * 2.0
		var y := 94.0
		var fs := _note_fs()
		for i in n:
			var id: String = st.lessons[i]
			var lines := Kit.wrap(Palette.font_hand, str(LESSONS[id]), fs, 230)
			c.draw_string(Palette.font_hand, Vector2(20, y), "%d." % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#e8735a", a))
			for k in lines.size():
				c.draw_string(Palette.font_hand, Vector2(46, y + k * (fs + 5)), lines[k], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(Palette.INK, a))
			y += lines.size() * (fs + 5) + 10
		var tip := "Msg ~%d min · pickup %d min" % [SData.MSG_MIN if not GameState.has_perk("swapline_pro") else 2, SData.PICKUP_MIN]
		c.draw_string(Palette.font_hand, Vector2(20, s.y - 20), tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color("#8a5a3b", a))
	c.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

# ------------------------------------------------------------------------------------------ pickup
## Drive out to the seller and run the pickup scene; updates the chat afterwards.
func start_pickup(l: Dictionary) -> void:
	if _busy:
		return
	_busy = true
	app.busy = true
	var chat: Dictionary = app.chat_for(l)
	var tw := create_tween()
	tw.tween_property(phone, "modulate:a", 0.0, 0.25)
	await tw.finished
	for n in [phone, _note, _note_btn, _hint, _top]:
		n.visible = false
	var p = Pickup.new()
	p.setup(l, chat)
	add_child(p)
	var res: Dictionary = await p.finished
	var msgs: Array = chat.msgs
	match str(res.outcome):
		"bought":
			chat.status = "done"
			chat.agreed = int(res.paid)
			msgs.append({"from": "sys", "text": "Picked up · paid $%d" % int(res.paid)})
			Toast.show_toast("Bought %s for %s." % [ItemDB.display_name(l.inst), Palette.money_str(int(res.paid))], "good", "tag")
		"walked":
			chat.status = "walked"
			msgs.append({"from": "sys", "text": "You walked away"})
		_:
			chat.status = "noshow"
			msgs.append({"from": "sys", "text": "Seller didn't show"})
	var found: Array = res.get("found", [])
	if found.has("fake"):
		learn("fake")
	var out := create_tween()
	out.tween_property(p, "modulate:a", 0.0, 0.3)
	await out.finished
	p.queue_free()
	for n in [phone, _note, _note_btn, _top]:
		n.visible = true
	_top.refresh()
	app.busy = false
	app.open_chat(l)
	var tin := create_tween()
	tin.tween_property(phone, "modulate:a", 1.0, 0.25)
	_busy = false
	_check_time()
