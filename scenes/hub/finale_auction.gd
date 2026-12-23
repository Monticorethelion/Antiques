extends Control
## THE FINALE (P8): the Unit 31C storage auction, played with the real auction mechanic.
## The story force-opens Pellerin Storage on day 83 (and holds the sale over to day 84). Tapping the
## auction pin (or the day-84 morning fallback) runs this instead of a normal sale day:
##   1. VN "finale:start"  the crowd, Gus, and the cash people press into your hands (war_chest hooks)
##   2. War chest card     what you can bid with, line by line, and who is on the rope today
##   3. Flashlight peek    P5's PeekView on a scripted unit with Karl Kessler's L.P.W. crate in it
##   4. Live bidding       P5's BidView with named rivals whose caps come from story flags:
##                           Vivian Thorne  $1200 if vivian_rival, $950 otherwise, not bidding if vivian_ally
##                           the man in the Panama hat (city dealer)  $1100, or $1250 against a partnership
##                           Hank, for the show  $380
##                         auction_nerve reads the tells; Vivian's tell is her pearl earring.
##   5. Settle-up          partnership stake split / envelopes returned; the unit's contents come home
##   6. VN result label    won | ally_won | ally_lost | lost_vivian | lost_panama
##   7. CG + VN "crate"    the vase unwrapped with Karl's note, then the full set if it is complete
## Sets flags: finale_done, finale_result, finale_price, finale_winner, vase_shared, larkspur_complete.
##   await FinaleAuction.run(host_node, travel_minutes)

const BidViewScript := preload("res://scenes/venues/auction/bid_view.gd")
const RivalBustScript := preload("res://scenes/venues/auction/rival_bust.gd")
const PeekView := preload("res://scenes/venues/auction/peek_view.gd")
const AData := preload("res://scenes/venues/auction/auction_data.gd")
const PieceReveal := preload("res://scenes/hub/piece_reveal.gd")

const PANAMA := {"name": "The man in the Panama hat", "short": "Panama", "budget": 5000, "style": "poised",
	"likes": [], "bluff": 0.3, "jump": 0.4, "acc": 0.1,
	"tell_near": "lowers his phone mid-sentence", "tell_bluff": "fans himself with the catalogue",
	"icon": "hat", "color": Color("#b8913a")}
const VIV_STAKE := 700
const OPEN_ASK := 300

## Finale-only rope-line lines (the rivals know what this unit is).
const LINES := {
	"vivian": {"bid": ["For Agnes.", "Mm. Yes.", "Do keep up, darling.", "I've waited longer than you have."],
		"jump": ["Let's not waste the town's afternoon.", "Shall we skip ahead?"],
		"out": ["...Fine. Take it home.", "Enjoy it. I mean that, God help me."]},
	"panama": {"bid": ["Yes. Still here.", "On behalf of my client.", "(into the phone) Still going."],
		"jump": ["Let's be serious, shall we?", "My client is impatient."],
		"out": ["(into the phone) No. Too rich. Tell them no.", "Provincial prices. Good day."]},
	"hank": {"bid": ["Just here for the show. Yep.", "Ten more. For fun."],
		"jump": ["Aw, heck."], "out": ["That's me done. Go get it, kid.", "Too rich for an old man."]},
}

var mode := "rival"            # "rival" | "ally"
var rivals: Array = []
var caps: Dictionary = {}
var unit: Dictionary = {}
var chest: Array = []          # [{who, label, amount}]
var start_cash := 0
var bid_speed := 0.75          # tracker #17: slower than the old 1.0; shot scripts may speed things up
var peek_seconds := 8.0
var result: Dictionary = {}
var current_view: Control
var auto_play := false         # shot scripts: bid automatically up to auto_cap
var auto_cap := 0
var _top: TopBar
var _stage: Control
var _after_toast := ""

signal phase_changed(phase: String)

## Runs the whole finale on top of `host` (the hub). Await it.
static func run(host: Node, travel := 60, opts := {}) -> Dictionary:
	var layer := CanvasLayer.new()
	layer.layer = 30
	host.add_child(layer)
	var fa = load("res://scenes/hub/finale_auction.gd").new()
	fa.bid_speed = float(opts.get("bid_speed", 0.75))
	fa.auto_play = bool(opts.get("auto_play", false))
	fa.auto_cap = int(opts.get("auto_cap", 0))
	layer.add_child(fa)
	var r: Dictionary = await fa.play(travel)
	layer.queue_free()
	return r

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := TextureRect.new()
	bg.texture = load("res://art/backgrounds/storage_facility.svg")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	_stage = Control.new()
	_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	_top = TopBar.new()
	_top.title = ""
	add_child(_top)

func play(travel: int) -> Dictionary:
	if travel > 0:
		GameState.advance_time(travel)
	GameState.set_flag("war_chest", [])
	GameState.refresh_story_flags()
	start_cash = GameState.money
	mode = "ally" if GameState.flag("vivian_ally") else "rival"
	_setup_rivals()
	unit = make_unit_31c()
	await get_tree().create_timer(0.3).timeout
	phase_changed.emit("intro")
	await VN.play("finale", "start")
	chest = _read_chest()
	_top.refresh()
	# the war chest card: who gave what, and who you're up against
	phase_changed.emit("chest")
	var wc := WarChest.new()
	wc.fa = self
	PModal.root_add(wc)
	await wc.closed
	# the peek
	_top.visible = false
	var pv = PeekView.new()
	pv.setup(unit, peek_seconds + (1.5 if GameState.has_perk("keen_eye") else 0.0))
	_swap(pv)
	phase_changed.emit("peek")
	var spotted: Array = await pv.finished
	# live bidding
	_top.visible = true
	var bv = FinaleBid.new()
	bv.speed = bid_speed
	bv.caps = caps
	bv.fa = self
	bv.setup(unit, rivals, {}, make_hint(spotted))
	_swap(bv)
	phase_changed.emit("bid")
	if auto_play:
		_auto_bidder(bv)
	result = await bv.finished
	GameState.advance_time(20)
	_top.refresh()
	var label := _settle(str(result.winner), int(result.price))
	_swap(null)
	phase_changed.emit("result")
	await VN.play("finale", label)
	if label in ["won", "ally_won"]:
		phase_changed.emit("crate")
		await PieceReveal.present("vase")
		await VN.play("finale", "crate")
		GameState.refresh_story_flags()
		if GameState.larkspur_count() >= 5:
			GameState.set_flag("larkspur_complete", 1)
			await PieceReveal.present("set")
			await VN.play("finale", "complete")
			GameState.add_reputation(10)
	GameState.set_flag("finale_done", 1)
	GameState.set_flag("p5_auction_done_day", GameState.day)
	_top.refresh()
	if _after_toast != "":
		Toast.show_toast(_after_toast, "good", "bag", 4.0)
	return {"result": label, "price": int(result.price), "winner": str(result.winner)}

func _swap(v: Control) -> void:
	if current_view and is_instance_valid(current_view):
		current_view.queue_free()
	current_view = v
	if v:
		_stage.add_child(v)

func _setup_rivals() -> void:
	if mode == "ally":
		rivals = ["hank", "panama"]
		caps = {"hank": 380, "panama": 1250}
	else:
		rivals = ["hank", "vivian", "panama"]
		caps = {"hank": 380, "vivian": 1200 if GameState.flag("vivian_rival") else 950, "panama": 1100}

func _read_chest() -> Array:
	var out: Array = []
	var wc = GameState.flag("war_chest")
	if typeof(wc) == TYPE_ARRAY:
		for e in wc:
			out.append(e)
	return out

func chest_total() -> int:
	var t := 0
	for e in chest:
		t += int(e.amount)
	return t

func stake_of(who: String) -> int:
	for e in chest:
		if str(e.who) == who:
			return int(e.amount)
	return 0

## Who pays what once the hammer falls. Returns the VN label to play.
func _settle(winner: String, price: int) -> String:
	GameState.set_flag("finale_price", price)
	GameState.set_flag("finale_winner", winner)
	var viv := stake_of("vivian")
	var lbl := ""
	if winner == "you":
		var my_share := price
		if mode == "ally":
			var vshare := mini(viv, int(round(price * 0.5 / 25.0)) * 25)
			my_share = price - vshare
			GameState.spend(price, "Unit 31C (Kessler) with Vivian")
			if viv - vshare > 0:
				GameState.spend(viv - vshare, "Returned the rest of Vivian's stake")
			GameState.set_flag("vase_shared", 1)
			GameState.set_flag("finale_viv_share", vshare)
			lbl = "ally_won"
		else:
			GameState.spend(price, "Unit 31C (Kessler)")
			lbl = "won"
		_bring_home(my_share)
	else:
		# the envelopes go back: they were for the vase
		for e in chest:
			var amt := mini(int(e.amount), GameState.money)
			if amt > 0:
				GameState.spend(amt, "Returned %s" % str(e.label))
		if mode == "ally":
			lbl = "ally_lost"
		elif winner == "vivian":
			lbl = "lost_vivian"
			GameState.set_flag("vase_with_vivian", 1)
		else:
			lbl = "lost_panama"
	GameState.set_flag("finale_result", lbl)
	return lbl

## The whole unit comes home in Benny's van; the vase carries most of the price.
func _bring_home(paid: int) -> void:
	var others: int = unit.items.size() - 1
	var vase_paid := paid if others <= 0 else int(paid * 0.8)
	var rest := paid - vase_paid
	var n := 0
	for it in unit.items:
		if str(it.id) == "larkspur_vase":
			it["paid"] = vase_paid
		else:
			it["paid"] = rest / maxi(1, others)
		it["source"] = "auction"
		GameState.add_item(it)
		ItemDB.record_price(str(it.id), ItemDB.market_value(it))
		n += 1
	_after_toast = "The rest of 31C is in the stockroom: %d more items." % (n - 1)

## Unit 31C: a parlour-ish unit with Karl Kessler's stencilled crate somewhere in the pile.
static func make_unit_31c() -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 31031
	var u: Dictionary = AData.make_unit(rng, "31C", "10x10", "parlour")
	var vase: Dictionary = ItemDB.make_instance("larkspur_vase", "auction", rng, 0.35)
	vase["authentic"] = true
	vase["condition"] = maxi(int(vase.get("condition", 80)), 84)
	vase["dirt"] = 38
	vase["story"] = true
	vase["lk_from"] = "kessler_unit"   # rw7: the registry's holder (larkspur.gd gate)
	vase["provenance"] = "Unit 31C, Pellerin Storage. Packed in Karl Kessler's L.P.W. crate and locked away for thirty years."
	u.items.append(vase)
	var vi: int = u.items.size() - 1
	# the crate sits in the front wave (the only part you can see from the doorway), not stacked under anything
	var pick := -1
	var best := -999
	for i in u.objects.size():
		var o: Dictionary = u.objects[i]
		if int(o.get("wave", 0)) != 0 or not (str(o.kind) in ["crate", "box", "tub"]):
			continue
		var sc := (30 if str(o.kind) == "crate" else 0) + int(o.get("row", 0)) * 10 - int(o.get("tier", 0)) * 4
		if sc > best:
			best = sc
			pick = i
	if pick < 0:
		pick = 0
	var ob: Dictionary = u.objects[pick]
	ob["kind"] = "crate"
	ob["label"] = "L.P.W."
	ob["glint"] = true
	(ob.items as Array).append(vi)
	u["since"] = 1995
	u["behind"] = 7
	u["paid_month"] = "April"
	u["jackpot"] = true
	u["gus"] = "Thirty years of autopay, folks. Fella never missed a month. Then he did."
	var tv := 0
	for it in u.items:
		tv += ItemDB.market_value(it)
	u["true_value"] = tv
	return u

func make_hint(spotted: Array) -> Dictionary:
	var lo := 0.0
	var hi := 0.0
	var nts: Array = []
	var unseen := 0
	for o in unit.objects:
		var its: Array = o.get("items", [])
		var seen := spotted.has(int(o.ci))
		if seen:
			nts.append(AData.peek_note(o, unit.items))
		else:
			unseen += 1
		for i in its:
			var g := float(AData.gut_value(unit.items[int(i)]))
			if seen:
				lo += g * 0.45 + 2.0
				hi += g * 1.6 + 10.0
			else:
				lo += minf(g, 6.0)
				hi += 26.0 + g * 0.3
	if spotted.is_empty():
		nts.append("(you were watching Vivian, not the unit)")
	nts = tidy_notes(nts)
	return {"notes": nts, "gut_lo": AData.nice(lo), "gut_hi": AData.nice(hi), "unseen": unseen}

## The flashlight list on the bid card is ~30 handwritten characters wide: merge repeats ("2 x postcard")
## and say the long ones shorter, so nothing is clipped or listed twice.
static func tidy_notes(nts: Array) -> Array:
	var counts := {}
	var order: Array = []
	for n in nts:
		var t := str(n)
		for pr in [[" — a ", ": "], [" edge pokes out", " edge"], ["a lumpy tarp", "lumpy tarp"], ["something ", ""], [" glints under a ", " glint under a "],
				["junk on top: ", "on top: "], ["a sheeted dresser, drawers too", "sheeted dresser"], ["a plastic tub", "plastic tub"]]:
			t = t.replace(pr[0], pr[1])
		if t.length() > 30:
			var cut := t.substr(0, 30)
			t = cut.substr(0, maxi(cut.rfind(" "), 18)).trim_suffix(",")
		if not counts.has(t):
			order.append(t)
			counts[t] = 0
		counts[t] = int(counts[t]) + 1
	var out: Array = []
	for t in order:
		out.append(t if int(counts[t]) == 1 else "%s (x%d)" % [t, int(counts[t])])
	return out

## Shot-script helper: bids the minimum whenever outbid, up to auto_cap, then drops out.
func _auto_bidder(bv) -> void:
	while is_instance_valid(bv) and not bv.done:
		await get_tree().create_timer(0.35).timeout
		if not is_instance_valid(bv) or bv.done:
			return
		if bv.leader != "you" and bv.bid > 0 and not bv._you_out:
			if bv._next_amount() <= auto_cap:
				bv._on_bid()
			else:
				bv._on_drop()
				return

# =========================================================================================== war chest card
class WarChest extends PModal:
	var fa

	func _init() -> void:
		super._init()
		panel_size = Vector2(820, 0)
		dismissable = false

	func _build() -> void:
		body.add_theme_constant_override("separation", 10)
		var cap := Palette.label("PELLERIN STORAGE · UNIT 31C · ONE LOT ONLY", Palette.font_ui_black, 16, Palette.ink(Palette.ROSE))
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		body.add_child(cap)
		var h := Palette.label("Your war chest", Palette.font_title_bold, 40, Palette.INK)
		h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		body.add_child(h)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 26)
		body.add_child(row)
		# left: the money, line by line
		var left := VBoxContainer.new()
		left.custom_minimum_size = Vector2(380, 0)
		left.add_theme_constant_override("separation", 6)
		row.add_child(left)
		left.add_child(_line("you", "Cash in your pocket", fa.start_cash, false))
		for e in fa.chest:
			left.add_child(_line(str(e.who), str(e.label), int(e.amount), true))
		var rule := Control.new()
		rule.custom_minimum_size = Vector2(0, 12)
		rule.draw.connect(func(): rule.draw_line(Vector2(0, 6), Vector2(rule.size.x, 6), Palette.INK, 2.0))
		left.add_child(rule)
		var tot := HBoxContainer.new()
		left.add_child(tot)
		var tl := Palette.label("You can bid up to", Palette.font_ui_black, 20, Palette.INK)
		tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tot.add_child(tl)
		tot.add_child(Palette.label(Palette.money_str(GameState.money), Palette.font_title_bold, 34, Palette.ink(Palette.MONEY)))
		var fine := ""
		if fa.mode == "ally":
			fine = "Partnership: Vivian covers up to half the price from her stake. Whatever's left goes back to her."
		elif not fa.chest.is_empty():
			fine = "If you lose, the envelopes go back. They were for the vase, not the rent."
		if fine != "":
			var fl := Label.new()
			fl.text = fine
			fl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			fl.custom_minimum_size = Vector2(380, 0)
			fl.add_theme_font_override("font", Palette.font_body_italic)
			fl.add_theme_font_size_override("font_size", 16)
			fl.add_theme_color_override("font_color", Palette.INK_SOFT)
			left.add_child(fl)
		# right: who's on the rope
		var right := VBoxContainer.new()
		right.custom_minimum_size = Vector2(330, 0)
		right.add_theme_constant_override("separation", 8)
		row.add_child(right)
		right.add_child(Palette.label("ON THE ROPE", Palette.font_ui_black, 16, Palette.INK_SOFT))
		for id in fa.rivals:
			right.add_child(_rival_row(str(id)))
		if GameState.has_perk("auction_nerve"):
			right.add_child(_note("Auction Nerve: you'll read what their tells really mean."))
		else:
			right.add_child(_note("Rosalind's notebook: \"V. twists an earring when she's near her limit. Sometimes she fakes it.\""))
		var go := BrassButton.make("Take your place on the rope", "teal", 420, 76)
		go.icon_name = "eye"
		go.pressed.connect(func(): close("go"))
		var c := CenterContainer.new()
		c.add_child(go)
		body.add_child(c)

	func _line(who: String, text: String, amount: int, plus: bool) -> Control:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		var face := Control.new()
		face.custom_minimum_size = Vector2(48, 48)
		if who != "you":
			var m := FinaleAuction_cast_medallion(who, 44)
			m.position = Vector2(2, 2)
			face.add_child(m)
			var ring := Control.new()
			ring.size = Vector2(48, 48)
			ring.draw.connect(func(): ring.draw_arc(Vector2(24, 24), 23, 0, TAU, 32, Palette.INK, 2.5, true))
			face.add_child(ring)
		else:
			face.draw.connect(func():
				face.draw_circle(Vector2(24, 24), 22, Palette.PAPER_DARK)
				face.draw_arc(Vector2(24, 24), 22, 0, TAU, 32, Palette.INK, 2.5, true)
				PIcons.draw(face, "coin", Vector2(24, 24), 24, Palette.MONEY.darkened(0.2)))
		h.add_child(face)
		var l := Palette.label(text, Palette.font_hand if plus else Palette.font_ui_bold, 22 if plus else 18, Palette.INK)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		h.add_child(l)
		var a := Palette.label(("+" if plus else "") + Palette.money_str(amount), Palette.font_ui_black, 22, Palette.ink(Palette.MONEY) if plus else Palette.INK)
		a.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		h.add_child(a)
		return h

	static func FinaleAuction_cast_medallion(id: String, d: float) -> Control:
		var m := Control.new()
		m.custom_minimum_size = Vector2(d, d)
		m.size = Vector2(d, d)
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		m.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		var col := Palette.cast_color(id)
		m.draw.connect(func(): m.draw_circle(Vector2(d, d) * 0.5, d * 0.5, col.lightened(0.45)))
		var hb: Array = Palette.cast_info(id).get("head", [150, 150, 300, 300])
		var at := AtlasTexture.new()
		at.atlas = load("res://art/characters/%s/smile.svg" % id)
		var sc := float(at.atlas.get_width()) / 600.0
		at.region = Rect2(float(hb[0]) * sc, float(hb[1]) * sc, float(hb[2]) * sc, float(hb[3]) * sc)
		var tr := TextureRect.new()
		tr.texture = at
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_SCALE
		tr.size = Vector2(d, d)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		m.add_child(tr)
		return m

	func _rival_row(id: String) -> Control:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		var face := Control.new()
		face.custom_minimum_size = Vector2(56, 56)
		if id == "panama":
			face.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
			face.draw.connect(func(): face.draw_circle(Vector2(28, 28), 27, Color("#e8d6a0")))
			var at := AtlasTexture.new()
			at.atlas = load("res://scenes/hub/art/panama_neutral.svg")
			at.region = Rect2(170, 110, 300, 300)
			var tr := TextureRect.new()
			tr.texture = at
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_SCALE
			tr.size = Vector2(56, 56)
			face.add_child(tr)
		else:
			var m := AData.face_medallion(id, 56)
			face.add_child(m)
		var ring := Control.new()
		ring.size = Vector2(56, 56)
		ring.draw.connect(func(): ring.draw_arc(Vector2(28, 28), 27, 0, TAU, 32, Palette.INK, 2.5, true))
		h.add_child(face)
		face.add_child(ring)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", -2)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(col)
		var nm := ""
		var sub := ""
		match id:
			"vivian":
				nm = "Vivian Thorne"
				sub = "Wants it for Agnes. Badly." if GameState.flag("vivian_rival") else "Wants it. Says it's business."
			"panama":
				nm = "The Panama hat"
				sub = "City dealer. On the phone to a museum."
			"hank":
				nm = "Hank Dobrowski"
				sub = "Here for the show, mostly."
		col.add_child(Palette.label(nm, Palette.font_ui_black, 18, Palette.INK))
		var s := Palette.label(sub, Palette.font_body_italic, 16, Palette.INK_SOFT)
		s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		s.custom_minimum_size = Vector2(250, 0)
		col.add_child(s)
		return h

	func _note(t: String) -> Control:
		var l := Label.new()
		l.text = t
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(320, 0)
		l.add_theme_font_override("font", Palette.font_hand)
		l.add_theme_font_size_override("font_size", 19)
		l.add_theme_color_override("font_color", Palette.TEAL.darkened(0.2))
		return l

# =========================================================================================== rope-line bust for the Panama hat
class PanamaBust extends "res://scenes/venues/auction/rival_bust.gd":
	func setup(id: String, paddle_no: int) -> void:
		rid = id
		data = PANAMA
		paddle = paddle_no
		custom_minimum_size = Vector2(W, 350)
		size = custom_minimum_size
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_clip = Control.new()
		_clip.clip_contents = true
		_clip.size = Vector2(W, PORTRAIT_H)
		_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_clip)
		_tex = TextureRect.new()
		_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_tex.stretch_mode = TextureRect.STRETCH_SCALE
		_tex.size = Vector2(600, 900) * 0.38
		_tex.position = Vector2((W - _tex.size.x) * 0.5 - 6, -18)
		_tex.pivot_offset = _tex.size * 0.5
		_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_clip.add_child(_tex)
		set_expr("neutral", true)

	func set_expr(e: String, instant := false) -> void:
		if e == expr and not instant:
			return
		expr = e
		var p := "res://scenes/hub/art/panama_%s.svg" % ("smile" if e == "laugh" else e)
		_tex.texture = load(p) if ResourceLoader.exists(p) else load("res://scenes/hub/art/panama_neutral.svg")
		if not instant:
			_pop = 1.0

# =========================================================================================== live bidding, story rivals
class FinaleBid extends "res://scenes/venues/auction/bid_view.gd":
	var caps: Dictionary = {}
	var fa

	func _build() -> void:
		# P5's view builds busts from its rival table; stand Walt in for the Panama hat, then swap him out.
		var real: Array = rival_ids.duplicate()
		var stand: Array = []
		for id in real:
			stand.append("walt" if str(id) == "panama" else id)
		rival_ids = stand
		super._build()
		rival_ids = real
		if busts.has("walt"):
			var old = busts["walt"]
			var nb := PanamaBust.new()
			nb.setup("panama", 31)
			nb.position = old.position
			add_child(nb)
			move_child(nb, old.get_index())
			remove_child(old)
			old.queue_free()
			busts.erase("walt")
			busts["panama"] = nb
			_bubbles["panama"] = _bubbles["walt"]
			_bubbles.erase("walt")

	func _init_rivals() -> void:
		for id in rival_ids:
			var d: Dictionary = PANAMA if id == "panama" else AData.RIVALS[id]
			R[id] = {"id": id, "d": d, "max": int(caps.get(id, 300)), "out": false, "drop_at": -1.0, "bid_at": -1.0,
				"bid_amt": 0, "tell": ""}

	func _open_bidding() -> void:
		ask = OPEN_ASK
		_gus_say("One lot, folks! Unit 31C! Who'll start me at %s?" % Palette.money_str(ask), "laugh")
		_schedule_all()
		_refresh_buttons()

	func _rival_bid(id: String, amt: int) -> void:
		var jumped := amt > _next_amount()
		_place_bid(id, amt)
		busts[id].raise_paddle()
		if jumped:
			_rival_says(id, _line(id, "jump"))
		elif rng.randf() < 0.45:
			_rival_says(id, _line(id, "bid"))

	func _rival_drop(id: String) -> void:
		var r: Dictionary = R[id]
		r.out = true
		r.bid_at = -1.0
		r.drop_at = -1.0
		busts[id].set_out(true)
		busts[id].set_expr("annoyed" if id != "vivian" else "worried")
		_rival_says(id, _line(id, "out"))
		PSfx.play("page", 0.7, -8.0)

	func _line(id: String, kind: String) -> String:
		var arr: Array = LINES.get(id, {}).get(kind, [])
		if arr.is_empty():
			return ""
		return str(arr[rng.randi() % arr.size()])

	func _gus_say(txt: String, e := "") -> void:
		super._gus_say(txt.replace("the newcomer", "Rosalind's kin").replace("The newcomer", "Rosalind's kin"), e)

	func _update_status() -> void:
		if _status == null:
			return
		var extra := ""
		if fa and not fa.chest.is_empty():
			extra = " (+%s chest)" % Palette.money_str(fa.chest_total())
		_status.text = "Bidding power: %s%s" % [Palette.money_str(GameState.money), extra]
