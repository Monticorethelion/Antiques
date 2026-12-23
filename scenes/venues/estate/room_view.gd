extends Control
## One room of the estate sale (P5): the background, Marisol's sale table, the things for sale with paper
## tags, and the OTHER SHOPPERS — small full-body walkers drawn at room scale. They stand in a lane behind
## the sale table (the table and the pieces on it are in front of them, the walls behind), spaced along it
## in slots so they never clump. When one sets their heart on a piece they walk to it, a red "!" and a
## progress ring appear on that piece's tag, and when the ring closes it's theirs (they carry it out the
## door). Tap the tag first and they reach for it... and find your name on it.
## The doorway fills with a background crowd as the sale heats up (set_crowd()).
##   setup(room_id, entries, n_shoppers)   entries from EstateData.stock(): {inst, spot, attached, price, state}
##   signal item_tapped(entry); signal snatch_done(entry, got_it, shopper_name)

signal item_tapped(entry: Dictionary)
signal snatch_done(entry: Dictionary, got_it: bool, who: String)

const EData := preload("res://scenes/venues/estate/estate_data.gd")

const REACH_SECS := 2.8
const WALK_SPEED := 150.0
const TAG_SCALE := 0.64

## Estate-sale regulars: their own crowd, not the auction rope. Each is drawn procedurally, full body.
const ROSTER := [
	{"id": "bev", "name": "Bev", "coat": "#9b7bb0", "trim": "#efe6f3", "pants": "#4b4552", "skin": "#f1c9a5", "hair": "#ece7de",
		"style": "curl", "hat": "visor", "bag": true, "glasses": true, "long": false,
		"line": "Ooh, that's coming home with me!", "beaten": "Oh! Well, good for you, dear."},
	{"id": "lyle", "name": "Lyle", "coat": "#3f6b5a", "trim": "#b8423a", "pants": "#5a4a3a", "skin": "#c58c62", "hair": "#3b2a20",
		"style": "short", "hat": "cap", "bag": false, "glasses": false, "long": false,
		"line": "Mine. Sorry, friend.", "beaten": "Huh. Quick hands."},
	{"id": "priya", "name": "Priya", "coat": "#c99a2e", "trim": "#a8463a", "pants": "#3b3340", "skin": "#a86f4c", "hair": "#1d1512",
		"style": "bun", "hat": "", "bag": true, "glasses": false, "long": true,
		"line": "Perfect for a client!", "beaten": "Ugh. I had my eye on that."},
	{"id": "ollie", "name": "Ollie", "coat": "#5f7f9e", "trim": "#d9d2c3", "pants": "#2f3a4a", "skin": "#e0b48e", "hair": "#b0603e",
		"style": "messy", "hat": "beanie", "bag": false, "glasses": false, "long": false, "phone": true,
		"line": "Already listed it. Basically.", "beaten": "Aw, man."},
	{"id": "ingrid", "name": "Ingrid", "coat": "#7b3f3a", "trim": "#e6d5b5", "pants": "#3a3030", "skin": "#f3d2b8", "hair": "#9a8d7e",
		"style": "bob", "hat": "", "bag": true, "glasses": true, "long": true,
		"line": "I've hunted one of these for years.", "beaten": "Hmph. Enjoy it."},
]

## Where people stand in each room. y = feet line (hidden behind the table cloth), h = figure height,
## x0..x1 = the aisle behind the sale table, exit = where they leave through, door = the doorway the
## background crowd gathers in (feet line + figure height for those far-off silhouettes).
const LANES := {
	"parlour": {"y": 668.0, "h": 318.0, "x0": 492.0, "x1": 790.0, "exit": 1060.0,
		"door": Rect2(1084, 236, 132, 330), "door_feet": 560.0, "door_h": 230.0, "door_col": Color("#3b2c2c")},
	"attic": {"y": 690.0, "h": 322.0, "x0": 520.0, "x1": 762.0, "exit": 300.0,
		"door": Rect2(560, 330, 230, 160), "door_feet": 492.0, "door_h": 150.0, "door_col": Color("#4a3426")},
}

var room_id := ""
var room: Dictionary = {}
var lane: Dictionary = {}
var entries: Array = []
var nodes: Dictionary = {}          # entry eid -> {holder, art, tag, e}
var shoppers: Array = []
var crowd := 0.0                    # 0..1, set by the estate scene: how packed the house feels
var _crowd_shown := 0.0
var _t := 0.0
var _bg: RoomArt
var _world: Control
var _crowd_layer: Control
var _shop_layer: Control
var _dress: Control
var _items_layer: Control
var _fx: Control
var _slots: Array = []
var _bench: Array = []              # roster members not currently in the room
var rng := RandomNumberGenerator.new()

func setup(rid: String, list: Array, n_shoppers: int) -> void:
	room_id = rid
	room = EData.ROOMS[rid]
	lane = LANES.get(rid, LANES.parlour)
	entries = list
	rng.seed = rid.hash() + GameState.day
	var n_slots := 4
	for i in n_slots:
		_slots.append(lerpf(float(lane.x0), float(lane.x1), float(i) / (n_slots - 1)))
	var order: Array = range(ROSTER.size())
	var off := (GameState.day + rid.length()) % ROSTER.size()
	for i in ROSTER.size():
		_bench.append(order[(i + off) % ROSTER.size()])
	n_shoppers = clampi(n_shoppers, 1, 3)
	var slot_order := [1, 3, 0, 2]
	for i in n_shoppers:
		var s := _new_shopper(_bench.pop_front())
		s.slot = slot_order[i]
		s.x = float(_slots[s.slot]) + rng.randf_range(-8, 8)
		s.tx = s.x
		shoppers.append(s)

func _new_shopper(ri: int) -> Dictionary:
	return {"ri": ri, "x": 0.0, "tx": 0.0, "slot": -1, "t": rng.randf() * 5.0, "target": null, "state": "browse",
		"wait": rng.randf_range(2.0, 5.0), "scale": rng.randf_range(0.95, 1.04), "dy": rng.randf_range(-4, 4),
		"dir": 1.0 if rng.randf() < 0.5 else -1.0, "carry": null, "say": "", "say_t": 0.0, "speed": 70.0, "reach": 0.0,
		"alpha": 1.0, "node": null}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg = RoomArt.make("res://art/backgrounds/%s.svg" % room.bg)
	_bg.flip = bool(room.get("flip", false))
	_bg.modulate = room.get("tint", Color.WHITE)
	add_child(_bg)
	# everything in the room is placed on the 1280x720 picture and moves and scales with it
	_world = Control.new()
	_world.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_world.size = ScreenFit.BASE
	add_child(_world)
	_place_world()
	resized.connect(_place_world)
	_crowd_layer = _layer(_draw_crowd)
	_shop_layer = _layer(Callable())
	_dress = _layer(_draw_dressing)
	_items_layer = _layer(Callable())
	for e in entries:
		_add_item(e)
	_add_slips()
	_fx = _layer(_draw_fx)

func _place_world() -> void:
	var r := ScreenFit.room(get_viewport_rect().size)
	_world.position = r.position
	_world.scale = Vector2.ONE * (r.size.x / ScreenFit.BASE.x)

func _layer(cb: Callable) -> Control:
	var c := Control.new()
	c.size = ScreenFit.BASE
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if cb.is_valid():
		c.draw.connect(cb)
	_world.add_child(c)
	return c

func _item_px(e: Dictionary) -> float:
	var sz := str(ItemDB.get_def(str(e.inst.id)).get("size", "m"))
	var px: float = {"s": 104.0, "m": 150.0, "l": 236.0}.get(sz, 140.0)
	return px * float(e.spot.get("s", 1.0))

func _add_item(e: Dictionary) -> void:
	var px := _item_px(e)
	# small shelf pieces still get a finger-sized tap area (the art stays its real size, bottom-centred)
	var hit := maxf(px, 80.0)
	var holder := Control.new()
	holder.position = Vector2(float(e.spot.x) - hit * 0.5, float(e.spot.y) - hit)
	holder.size = Vector2(hit, hit)
	holder.pivot_offset = Vector2(hit * 0.5, hit)
	holder.mouse_filter = Control.MOUSE_FILTER_STOP
	holder.gui_input.connect(_on_item_input.bind(e))
	_items_layer.add_child(holder)
	holder.draw.connect(func():
		var c := Vector2(hit * 0.5, hit - 3)
		holder.draw_set_transform(c, 0, Vector2(1.0, 0.16))
		for i in 4:
			holder.draw_circle(Vector2.ZERO, px * (0.42 - i * 0.08), Color(0.1, 0.06, 0.03, 0.08))
		holder.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		if str(e.state) == "basket":
			Palette.draw_glow(holder, Vector2(hit * 0.5, hit - px * 0.45), px * 0.62, Color(Palette.GLOW, 0.4), 6))
	var art := ItemDB.make_art(e.inst, 256)
	holder.add_child(art)
	art.custom_minimum_size = Vector2.ZERO
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.position = Vector2((hit - px) * 0.5, hit - px)
	art.size = Vector2(px, px)
	art.set_deferred("size", Vector2(px, px))
	var tag := PriceTag.make(int(e.price))
	tag.scale = Vector2(TAG_SCALE, TAG_SCALE)
	# the tag hangs off the side of the piece on its string, so it never hides what it labels
	var tsz := Vector2(112, 128) * TAG_SCALE
	var art_l := (hit - px) * 0.5
	var art_t := hit - px
	if float(e.spot.x) + px * 0.5 + tsz.x > 1270.0:
		tag.position = Vector2(art_l - tsz.x + 12, art_t + px * 0.12)
	else:
		tag.position = Vector2(art_l + px - 12, art_t + px * 0.12)
	tag.tapped.connect(func(): _tap(e))
	holder.add_child(tag)
	nodes[int(e.eid)] = {"holder": holder, "art": art, "tag": tag, "e": e}
	refresh(e)

## The background art has a few little paper slips on books and bric-a-brac. Give each a real
## handwritten price and a finger-sized tap area, so nothing in the room reads as a blank tag.
func _add_slips() -> void:
	for sl in room.get("slips", []):
		var b := Control.new()
		b.position = Vector2(sl.x, sl.y) - Vector2(34, 34)
		b.size = Vector2(68, 68)
		b.mouse_filter = Control.MOUSE_FILTER_STOP
		var msg: String = sl.msg
		b.gui_input.connect(func(ev):
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				Toast.show_toast(msg, "info", "tag"))
		_items_layer.add_child(b)

func _on_item_input(ev: InputEvent, e: Dictionary) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed:
		_tap(e)

func _tap(e: Dictionary) -> void:
	if str(e.state) == "sold":
		Toast.show_toast("Somebody beat you to it.", "bad")
		return
	var n: Dictionary = nodes.get(int(e.eid), {})
	if n:
		var h: Control = n.holder
		var tw := create_tween()
		tw.tween_property(h, "scale", Vector2(1.06, 0.95), 0.07)
		tw.tween_property(h, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK)
	item_tapped.emit(e)

## Update an item's look after its state changed (free / eyed / basket / sold / bought).
func refresh(e: Dictionary) -> void:
	var n: Dictionary = nodes.get(int(e.eid), {})
	if n.is_empty():
		return
	var tag: PriceTag = n.tag
	var art: TextureRect = n.art
	match str(e.state):
		"sold":
			tag.text = "SOLD"
			tag.tag_color = Color("#e9b8ac")
			tag.ink = Palette.DANGER
			var tw := create_tween()
			tw.tween_property(art, "modulate:a", 0.0, 0.35)
			n.holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		"bought":
			tag.text = "PAID"
			tag.tag_color = Color("#cfe0c4")
			tag.ink = Palette.MONEY.darkened(0.2)
			var tw2 := create_tween()
			tw2.tween_property(art, "modulate:a", 0.0, 0.35)
			n.holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		"basket":
			tag.text = "MINE"
			tag.tag_color = Color("#cfe0c4")
			tag.ink = Palette.MONEY.darkened(0.2)
			art.modulate = Color(1, 1, 1, 0.55)
		_:
			tag.text = ""
			tag.price = int(e.price)
			tag.tag_color = Palette.MANILA
			tag.ink = Palette.INK
			art.modulate = Color.WHITE
	tag.queue_redraw()
	n.holder.queue_redraw()

func set_sold_instant(e: Dictionary) -> void:
	e.state = "sold"
	var n: Dictionary = nodes.get(int(e.eid), {})
	if n:
		n.art.modulate.a = 0.0
	refresh(e)

func entry_center(e: Dictionary) -> Vector2:
	var n: Dictionary = nodes.get(int(e.eid), {})
	if n.is_empty():
		return Vector2(640, 500)
	var h: Control = n.holder
	return h.get_global_transform() * (h.size * 0.5)

func tag_center(e: Dictionary) -> Vector2:
	var n: Dictionary = nodes.get(int(e.eid), {})
	if n.is_empty():
		return Vector2(640, 500)
	var tg: PriceTag = n.tag
	return n.holder.position + tg.position + Vector2(56, 82) * TAG_SCALE

## Is somebody in this room walking to / reaching for a piece right now?
func active_snatch() -> bool:
	for s in shoppers:
		if s.target != null and (s.state == "go" or s.state == "reach"):
			return true
	return false

## The highest reach progress of any shopper in the room (0..1): the estate HUD pulses on it.
func reach_progress() -> float:
	var p := 0.0
	for s in shoppers:
		if s.state == "reach":
			p = maxf(p, float(s.reach))
		elif s.state == "go":
			p = maxf(p, 0.05)
	return p

func set_crowd(v: float) -> void:
	crowd = clampf(v, 0.0, 1.0)

## A shopper makes for this entry. Emits snatch_done(entry, got_it, name) when they get there.
func send_snatcher(e: Dictionary) -> void:
	var best := -1
	var bd := 99999.0
	var want := clampf(float(e.spot.x), float(lane.x0), float(lane.x1))
	for i in shoppers.size():
		var s: Dictionary = shoppers[i]
		if s.target == null and (s.state == "browse"):
			var d := absf(float(s.x) - want)
			if d < bd:
				bd = d
				best = i
	if best < 0:
		var ri: int = _bench.pop_front() if not _bench.is_empty() else rng.randi() % ROSTER.size()
		var ns := _new_shopper(ri)
		ns.x = float(lane.exit)
		shoppers.append(ns)
		best = shoppers.size() - 1
	var s: Dictionary = shoppers[best]
	s.target = e
	s.state = "go"
	s.speed = WALK_SPEED
	s.slot = _nearest_slot(want)
	s.tx = want
	s.reach = 0.0
	s.say = ROSTER[s.ri].line
	s.say_t = 3.4
	# anyone standing where they need to be shuffles aside to a free spot
	for o in shoppers:
		if o != s and o.state == "browse" and absf(float(o.tx) - want) < 100.0:
			_move_to_free_slot(o, want)
	e.state = "eyed"
	refresh(e)
	PSfx.play("blip", 0.7)

func _nearest_slot(x: float) -> int:
	var bi := 0
	for i in _slots.size():
		if absf(float(_slots[i]) - x) < absf(float(_slots[bi]) - x):
			bi = i
	return bi

func _slot_taken(i: int, me: Dictionary) -> bool:
	for o in shoppers:
		if o != me and o.state != "leave" and o.state != "gone":
			if int(o.slot) == i or absf(float(o.tx) - float(_slots[i])) < 90.0:
				return true
	return false

func _move_to_free_slot(s: Dictionary, avoid_x := -9999.0) -> void:
	var cands: Array = []
	for i in _slots.size():
		if not _slot_taken(i, s) and absf(float(_slots[i]) - avoid_x) >= 100.0:
			cands.append(i)
	if cands.is_empty():
		return
	var pick: int = cands[rng.randi() % cands.size()]
	s.slot = pick
	s.tx = float(_slots[pick]) + rng.randf_range(-10, 10)
	s.speed = rng.randf_range(60, 85)

func _process(delta: float) -> void:
	_t = PatinaSettings.loop_time(_t + delta)
	_crowd_shown = lerpf(_crowd_shown, crowd, minf(1.0, delta * 1.5))
	var leaving: Array = []
	for s in shoppers:
		s.t = PatinaSettings.loop_time(float(s.t) + delta)
		if float(s.say_t) > 0.0:
			s.say_t = float(s.say_t) - delta
		if s.state == "leave":
			s.alpha = maxf(0.0, float(s.alpha) - delta * 0.6)
			if float(s.alpha) <= 0.0:
				s.state = "gone"
				s.carry = null
				s.wait = rng.randf_range(5.0, 9.0)
				continue
		elif s.state != "gone":
			s.alpha = minf(1.0, float(s.alpha) + delta * 0.8)
		if s.state == "gone":
			s.wait = float(s.wait) - delta
			if s.wait <= 0.0:
				leaving.append(s)
			continue
		var dx := float(s.tx) - float(s.x)
		if absf(dx) > 3.0:
			s.dir = signf(dx)
			# on the way to grab something, they're racing you
			var pace := delta / PatinaSettings.extra_time() if s.state == "go" else delta
			s.x = float(s.x) + signf(dx) * minf(absf(dx), float(s.speed) * pace)
			continue
		match str(s.state):
			"go":
				s.state = "reach"
				s.reach = 0.0
				var e0: Dictionary = s.target
				s.dir = signf(float(e0.spot.x) - float(s.x)) if absf(float(e0.spot.x) - float(s.x)) > 20.0 else s.dir
			"reach":
				var e: Dictionary = s.target
				if str(e.state) != "eyed":
					# you got there first: the tag already says MINE
					_beaten(s)
				else:
					s.reach = float(s.reach) + delta / (REACH_SECS * PatinaSettings.extra_time())
				if s.state == "reach" and float(s.reach) >= 1.0:
					e.state = "sold"
					refresh(e)
					s.carry = ItemDB.thumb(str(e.inst.id), 96)
					s.target = null
					s.state = "leave"
					s.tx = float(lane.exit)
					s.speed = 80.0
					s.slot = -1
					s.say = "Got it!"
					s.say_t = 1.6
					PSfx.play("whoosh", 0.8)
					snatch_done.emit(e, true, str(ROSTER[s.ri].name))
			"beaten":
				s.wait = float(s.wait) - delta
				if s.wait <= 0.0:
					s.state = "browse"
					s.wait = rng.randf_range(2.0, 4.0)
					_move_to_free_slot(s)
			"leave":
				# out the door with their prize; somebody new wanders in a little later
				s.state = "gone"
				s.carry = null
				s.wait = rng.randf_range(5.0, 9.0)
			"enter", "browse":
				s.state = "browse"
				s.wait = float(s.wait) - delta
				if s.wait <= 0.0:
					s.wait = rng.randf_range(3.0, 6.0)
					if rng.randf() < 0.55:
						_move_to_free_slot(s)
					else:
						s.dir = -float(s.dir)
	for s in leaving:
		# replace the shopper who left with a fresh face from the bench
		_bench.append(int(s.ri))
		var ri: int = _bench.pop_front()
		s.ri = ri
		s.state = "enter"
		s.x = float(lane.exit)
		s.alpha = 0.0
		s.carry = null
		s.wait = 2.0
		_move_to_free_slot(s)
		if int(s.slot) < 0:
			s.tx = float(_slots[rng.randi() % _slots.size()])
	# eyed tags wobble
	for k in nodes:
		var n: Dictionary = nodes[k]
		if str(n.e.state) == "eyed":
			n.tag.rotation = sin(_t * 18.0) * 0.12
		else:
			n.tag.rotation = 0.0
	_crowd_layer.queue_redraw()
	_sync_shopper_nodes()
	_fx.queue_redraw()

func _beaten(s: Dictionary) -> void:
	var e: Dictionary = s.target
	s.target = null
	s.state = "beaten"
	s.wait = 2.2
	s.reach = 0.0
	s.say = ROSTER[s.ri].beaten
	s.say_t = 2.4
	snatch_done.emit(e, false, str(ROSTER[s.ri].name))

# ------------------------------------------------------------------------------------------- drawing
func _draw_dressing() -> void:
	# the sale table with a cloth
	var t: Rect2 = room.table
	var cloth: Color = room.cloth
	var top := t.position.y
	for lx in [t.position.x + 26, t.end.x - 34]:
		_dress.draw_rect(Rect2(lx, top + 30, 12, t.size.y), Palette.WOOD_DARK)
		_dress.draw_rect(Rect2(lx, top + 30, 12, t.size.y), Palette.INK, false, 2.0)
	var surf := PackedVector2Array([Vector2(t.position.x + 18, top - 14), Vector2(t.end.x - 18, top - 14), Vector2(t.end.x, top + 6), Vector2(t.position.x, top + 6)])
	_dress.draw_colored_polygon(surf, cloth.lightened(0.08))
	var drop := 92.0
	var pts := PackedVector2Array([Vector2(t.position.x, top + 6), Vector2(t.end.x, top + 6)])
	var n := 14
	for i in range(n, -1, -1):
		var x := lerpf(t.position.x, t.end.x, float(i) / n)
		pts.append(Vector2(x, top + drop + (6.0 if i % 2 == 0 else 0.0)))
	_dress.draw_colored_polygon(pts, cloth)
	for i in range(1, n):
		var x := lerpf(t.position.x, t.end.x, float(i) / n)
		if i % 2 == 1:
			_dress.draw_colored_polygon(PackedVector2Array([Vector2(x - 6, top + 16), Vector2(x + 6, top + 16), Vector2(x + 16, top + drop), Vector2(x - 14, top + drop)]), Color(cloth.darkened(0.12), 0.7))
	var outline := pts.duplicate()
	outline.append(pts[0])
	_dress.draw_polyline(outline, Palette.INK, 3.0, true)
	_dress.draw_polyline(PackedVector2Array([Vector2(t.position.x, top + 6), Vector2(t.position.x + 18, top - 14), Vector2(t.end.x - 18, top - 14), Vector2(t.end.x, top + 6)]), Palette.INK, 3.0, true)
	_dress.draw_line(Vector2(t.position.x + 4, top + 10), Vector2(t.end.x - 4, top + 10), Color(1, 1, 1, 0.35), 3.0)
	# Marisol's hand-lettered card on the cloth
	var card := Rect2(t.get_center().x - 70, top + 30, 140, 40)
	_dress.draw_set_transform(card.get_center(), -0.03, Vector2.ONE)
	var cr := Rect2(-card.size * 0.5, card.size)
	_dress.draw_rect(Rect2(cr.position + Vector2(2, 3), cr.size), Color(0, 0, 0, 0.2))
	_dress.draw_rect(cr, Palette.PAPER_LIGHT)
	_dress.draw_rect(cr, Palette.INK, false, 1.5)
	var msg := "Ask me! — M."
	var w := Palette.font_hand.get_string_size(msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	_dress.draw_string(Palette.font_hand, Vector2(-w * 0.5, 7), msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Palette.ink(Palette.ROSE))
	_dress.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	# the background's little paper slips get real handwritten prices
	for sl in room.get("slips", []):
		var p := Vector2(sl.x, sl.y)
		_dress.draw_set_transform(p, float(sl.get("rot", 0.0)), Vector2.ONE)
		var r := Rect2(-17, -11, 36, 23)
		_dress.draw_rect(Rect2(r.position + Vector2(1, 2), r.size), Color(0, 0, 0, 0.22))
		_dress.draw_rect(r, Color("#f6eedc"))
		_dress.draw_rect(r, Palette.INK, false, 1.5)
		var s: String = sl.p
		var sw := Palette.font_hand.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
		_dress.draw_string(Palette.font_hand, Vector2(-sw * 0.5 + 1, 7), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Palette.ROSE.darkened(0.25))
		_dress.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

## The background crowd: far-off silhouettes filling the doorway as the sale heats up.
func _draw_crowd() -> void:
	var dr: Rect2 = lane.door
	var n_max := 6
	var fill := _crowd_shown * n_max
	var col: Color = lane.door_col
	for i in n_max:
		var a := clampf(fill - i, 0.0, 1.0)
		if a <= 0.01:
			continue
		# spread them across the doorway, back row first
		var fx := fmod(0.17 + i * 0.37, 1.0)
		var row := 0 if i % 2 == 0 else 1
		var x := dr.position.x + 14 + fx * (dr.size.x - 28)
		var feet := float(lane.door_feet) - row * 14.0
		var h := float(lane.door_h) * (0.9 + 0.12 * ((i * 7) % 3) / 2.0) * (1.0 - row * 0.08)
		var sway := sin(_t * 1.3 + i * 1.7) * 3.0
		var c := Color(col.lightened(0.08 * row), 0.9 * a)
		var hr := h * 0.075
		var head := Vector2(x + sway, feet - h + hr)
		var sw := h * 0.15
		var top := feet - h + hr * 2.4
		# rounded shoulders, a coat that tapers and flares, a neck
		var body := PackedVector2Array()
		body.append(Vector2(x - sw * 0.35 + sway, top - 2))
		body.append(Vector2(x + sw * 0.35 + sway, top - 2))
		body.append(Vector2(x + sw * 0.95 + sway * 0.7, top + h * 0.06))
		body.append(Vector2(x + sw * 1.02 + sway * 0.5, top + h * 0.16))
		body.append(Vector2(x + sw * 0.86, feet - h * 0.42))
		body.append(Vector2(x + sw * 1.0, feet))
		body.append(Vector2(x - sw * 1.0, feet))
		body.append(Vector2(x - sw * 0.86, feet - h * 0.42))
		body.append(Vector2(x - sw * 1.02 + sway * 0.5, top + h * 0.16))
		body.append(Vector2(x - sw * 0.95 + sway * 0.7, top + h * 0.06))
		_crowd_layer.draw_colored_polygon(body, c)
		_crowd_layer.draw_line(head + Vector2(0, hr * 0.5), Vector2(x + sway, top + 2), c, hr * 0.9)
		_crowd_layer.draw_circle(head, hr, c)
		if i % 3 == 1:
			# a hat brim
			_crowd_layer.draw_line(head + Vector2(-hr * 1.6, -hr * 0.4), head + Vector2(hr * 1.6, -hr * 0.4), c, 3.0)
			_crowd_layer.draw_rect(Rect2(head.x - hr * 0.9, head.y - hr * 1.3, hr * 1.8, hr * 0.9), c)
		elif i % 3 == 2:
			# a tote on the shoulder
			_crowd_layer.draw_rect(Rect2(x + sw * 0.9, top + h * 0.22, sw * 0.7, h * 0.16), c)
		# warm rim from the room's light
		_crowd_layer.draw_arc(head, hr, -PI * 0.95, -PI * 0.35, 8, Color(Palette.GLOW, 0.5 * a), 2.0)
		_crowd_layer.draw_line(body[9], body[7], Color(Palette.GLOW, 0.35 * a), 2.0)

func _sync_shopper_nodes() -> void:
	for s in shoppers:
		if s.node == null:
			var n := Control.new()
			n.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			n.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var sd: Dictionary = s
			n.draw.connect(func(): _draw_shopper(n, sd))
			_shop_layer.add_child(n)
			s.node = n
		var nd: Control = s.node
		nd.visible = s.state != "gone" and float(s.alpha) > 0.01
		nd.modulate.a = float(s.alpha)
		nd.queue_redraw()
	# nearer (larger dy) shoppers draw on top
	var list := shoppers.duplicate()
	list.sort_custom(func(a, b): return float(a.dy) < float(b.dy))
	for i in list.size():
		_shop_layer.move_child(list[i].node, i)

func _c(v) -> Color:
	return Color(str(v))

## A full-body shopper, drawn at room scale with the warm ink outline. Feet at (x, lane.y).
func _draw_shopper(cv: Control, s: Dictionary) -> void:
	var R: Dictionary = ROSTER[int(s.ri)]
	var k := float(lane.h) / 250.0 * float(s.scale)
	var walking := absf(float(s.tx) - float(s.x)) > 3.0
	var t := float(s.t)
	var bob := absf(sin(t * 8.0)) * 4.0 if walking else sin(t * 1.6) * 1.2
	var base := Vector2(float(s.x), float(lane.y) + float(s.dy))
	cv.draw_set_transform(base, 0, Vector2(k, k))
	var d := float(s.dir)
	var ink := Palette.INK
	var coat := _c(R.coat)
	var trim := _c(R.trim)
	var pants := _c(R.pants)
	var skin := _c(R.skin)
	var hair := _c(R.hair)
	var st := str(s.state)
	var slump := 8.0 if st == "beaten" else 0.0
	var y0 := -bob
	# legs
	var swing := sin(t * 8.0) * 16.0 if walking else 0.0
	for side in [-1.0, 1.0]:
		var hip := Vector2(side * 9.0, y0 - 104)
		var foot := Vector2(side * 9.0 + swing * side, 0)
		cv.draw_line(hip, foot, ink, 21.0)
		cv.draw_line(hip, foot, pants, 15.0)
		cv.draw_circle(foot + Vector2(d * 5, -2), 9.0, ink)
		cv.draw_circle(foot + Vector2(d * 5, -2), 6.5, Color("#3a2a22"))
	# bag on the far shoulder, behind the body
	if bool(R.bag):
		var bx := -d * 30.0
		cv.draw_line(Vector2(-d * 16, y0 - 186), Vector2(bx, y0 - 118), ink, 3.0)
		var br := Rect2(bx - 15, y0 - 122, 30, 36)
		Palette.draw_round_rect(cv, br, 4, trim.darkened(0.15), ink, 2.5)
		cv.draw_line(br.position + Vector2(5, 10), br.position + Vector2(25, 10), Color(ink, 0.35), 2.0)
	# coat
	var hem := 62.0 if bool(R.long) else 92.0
	var body := PackedVector2Array([Vector2(-26, y0 - 192 + slump), Vector2(26, y0 - 192 + slump), Vector2(33, y0 - hem), Vector2(-33, y0 - hem)])
	cv.draw_colored_polygon(body, coat)
	# shading on the side away from the window light
	cv.draw_colored_polygon(PackedVector2Array([Vector2(8, y0 - 190 + slump), Vector2(26, y0 - 192 + slump), Vector2(33, y0 - hem), Vector2(14, y0 - hem)]), Color(coat.darkened(0.25), 0.6))
	var bo := body.duplicate()
	bo.append(body[0])
	cv.draw_polyline(bo, ink, 3.0, true)
	cv.draw_line(Vector2(0, y0 - 184 + slump), Vector2(0, y0 - hem), Color(ink, 0.45), 2.0)
	# scarf / collar
	Palette.draw_round_rect(cv, Rect2(-22, y0 - 198 + slump, 44, 14), 6, trim, ink, 2.5)
	# arms
	var sh_y := y0 - 184 + slump
	for side in [-1.0, 1.0]:
		var sh := Vector2(side * 25.0, sh_y)
		var hand := Vector2(side * 31.0 + (sin(t * 8.0 + (PI if side > 0 else 0.0)) * 10.0 if walking else 0.0), y0 - 108)
		var front := signf(side) == signf(d)
		if st == "reach" and front:
			var rp := float(s.reach)
			hand = Vector2(d * (54 + 16 * rp), y0 - 150 - 14 * sin(t * 6.0) * (1.0 - rp))
		elif st == "go" and front:
			hand = Vector2(d * 50, y0 - 168)      # pointing at it
		elif st == "beaten":
			hand = Vector2(side * 24.0, y0 - 104)
		elif bool(R.get("phone", false)) and front and not walking:
			hand = Vector2(d * 18, y0 - 196)
		if s.carry != null and not front:
			hand = Vector2(side * 22.0, y0 - 206)
		cv.draw_line(sh, hand, ink, 16.0)
		cv.draw_line(sh, hand, coat.darkened(0.08), 11.0)
		cv.draw_circle(hand, 7.5, ink)
		cv.draw_circle(hand, 5.5, skin)
		if bool(R.get("phone", false)) and front and not walking and st == "browse":
			Palette.draw_round_rect(cv, Rect2(hand.x - 7, hand.y - 20, 14, 22), 3, Color("#2b2f36"), ink, 2.0)
			cv.draw_rect(Rect2(hand.x - 4, hand.y - 17, 8, 14), Color("#9fd0e0"))
	# head
	var hc := Vector2(d * 2.0, y0 - 220 + slump * 1.4)
	var hr := 21.0
	if str(R.style) == "curl" or str(R.style) == "bob" or str(R.style) == "messy":
		cv.draw_circle(hc + Vector2(-d * 4, -2), hr + 6, ink)
		cv.draw_circle(hc + Vector2(-d * 4, -2), hr + 4, hair)
	cv.draw_line(hc + Vector2(0, 14), hc + Vector2(0, 26), ink, 12.0)
	cv.draw_line(hc + Vector2(0, 14), hc + Vector2(0, 26), skin.darkened(0.1), 8.0)
	cv.draw_circle(hc, hr + 2.5, ink)
	cv.draw_circle(hc, hr, skin)
	# hair on top
	match str(R.style):
		"short":
			cv.draw_arc(hc, hr - 2, PI * 1.05, PI * 1.95, 14, hair, 9.0)
		"bun":
			cv.draw_circle(hc + Vector2(-d * 8, -hr - 6), 11, ink)
			cv.draw_circle(hc + Vector2(-d * 8, -hr - 6), 9, hair)
			cv.draw_arc(hc, hr - 3, PI * 1.0, PI * 2.0, 16, hair, 10.0)
		"curl":
			for i in 5:
				cv.draw_circle(hc + Vector2(-16 + i * 8, -hr + 2 + absf(i - 2) * 2.0), 7, hair)
		"bob":
			cv.draw_arc(hc, hr - 3, PI * 0.95, PI * 2.05, 16, hair, 10.0)
		"messy":
			cv.draw_arc(hc, hr - 3, PI * 1.0, PI * 2.0, 16, hair, 9.0)
	# face, turned toward where they're facing
	var fx := d * 7.0
	var look_up := -3.0 if st == "reach" or st == "go" else 0.0
	cv.draw_circle(hc + Vector2(fx - 6, -2 + look_up), 2.6, ink)
	cv.draw_circle(hc + Vector2(fx + 6, -2 + look_up), 2.6, ink)
	if bool(R.glasses):
		cv.draw_arc(hc + Vector2(fx - 6, -2 + look_up), 6, 0, TAU, 12, ink, 1.8)
		cv.draw_arc(hc + Vector2(fx + 6, -2 + look_up), 6, 0, TAU, 12, ink, 1.8)
	cv.draw_line(hc + Vector2(fx + d * 3, 2), hc + Vector2(fx + d * 6, 7), Color(ink, 0.6), 2.0)
	if st == "beaten":
		cv.draw_arc(hc + Vector2(fx, 15), 5, PI * 1.15, PI * 1.85, 8, ink, 2.0)
	elif st == "reach" or st == "go":
		cv.draw_circle(hc + Vector2(fx, 12), 3.2, ink)
	else:
		cv.draw_arc(hc + Vector2(fx, 9), 5, PI * 0.15, PI * 0.85, 8, ink, 2.0)
	cv.draw_circle(hc + Vector2(fx - 12, 6), 4, Color(Palette.ROSE, 0.35))
	# hats
	match str(R.hat):
		"visor":
			cv.draw_arc(hc, hr + 1, PI * 1.1, PI * 1.9, 12, Color("#e9d27a"), 6.0)
			cv.draw_colored_polygon(PackedVector2Array([hc + Vector2(d * 4, -hr + 2), hc + Vector2(d * 34, -hr + 8), hc + Vector2(d * 4, -hr + 10)]), Color("#e9d27a"))
			cv.draw_polyline(PackedVector2Array([hc + Vector2(d * 4, -hr + 2), hc + Vector2(d * 34, -hr + 8), hc + Vector2(d * 4, -hr + 10)]), ink, 2.0)
		"cap":
			var cap := PackedVector2Array()
			for i in 13:
				var a := PI + PI * i / 12.0
				cap.append(hc + Vector2(cos(a) * (hr + 2), sin(a) * (hr + 2) + 3))
			cv.draw_colored_polygon(cap, Color("#b8423a"))
			cv.draw_polyline(cap, ink, 2.5)
			cv.draw_colored_polygon(PackedVector2Array([hc + Vector2(d * 6, -4), hc + Vector2(d * 36, -1), hc + Vector2(d * 34, 4), hc + Vector2(d * 4, 2)]), Color("#8f2f29"))
			cv.draw_line(hc + Vector2(d * 6, -4), hc + Vector2(d * 36, -1), ink, 2.0)
		"beanie":
			var bn := PackedVector2Array()
			for i in 13:
				var a := PI + PI * i / 12.0
				bn.append(hc + Vector2(cos(a) * (hr + 3), sin(a) * (hr + 5) - 2))
			cv.draw_colored_polygon(bn, Color("#c96f4a"))
			cv.draw_polyline(bn, ink, 2.5)
			Palette.draw_round_rect(cv, Rect2(hc.x - hr - 3, hc.y - 8, (hr + 3) * 2, 9), 4, Color("#a85a3a"), ink, 2.0)
			cv.draw_circle(hc + Vector2(0, -hr - 8), 6, ink)
			cv.draw_circle(hc + Vector2(0, -hr - 8), 4.5, Color("#efe6d2"))
	# carrying their prize out over their head
	if s.carry != null:
		var tex: Texture2D = s.carry
		cv.draw_texture_rect(tex, Rect2(-d * 30 - 45, y0 - 318, 90, 90), false)
	cv.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func head_pos(s: Dictionary) -> Vector2:
	var k := float(lane.h) / 250.0 * float(s.scale)
	return Vector2(float(s.x), float(lane.y) + float(s.dy) - (242.0 + (70.0 if s.carry != null else 0.0)) * k)

## Over the pieces: the snatch ring on the tag being reached for, the beeline, and the shoppers' lines.
func _draw_fx() -> void:
	for s in shoppers:
		if s.target == null or not nodes.has(int(s.target.eid)):
			continue
		var tc := tag_center(s.target)
		var hp := head_pos(s)
		var hand := hp + Vector2(float(s.dir) * 40.0, 70.0)
		# dashed beeline from their hand to the tag
		var seg := 12.0
		var dist := hand.distance_to(tc)
		var dirv := (tc - hand) / maxf(dist, 1.0)
		var dd := fmod(_t * 40.0, seg * 2.0)
		while dd < dist - 40.0:
			_fx.draw_line(hand + dirv * dd, hand + dirv * minf(dd + seg, dist - 40.0), Color(Palette.DANGER, 0.55), 3.0)
			dd += seg * 2.0
		# ring around the tag: fills as they reach for it
		var p := float(s.reach) if s.state == "reach" else 0.0
		var pulse := 1.0 + 0.06 * sin(_t * 12.0)
		var rr := 44.0 * pulse
		_fx.draw_arc(tc, rr, 0, TAU, 40, Color(Palette.INK, 0.35), 9.0)
		_fx.draw_arc(tc, rr, 0, TAU, 40, Color(Palette.PAPER_LIGHT, 0.7), 5.0)
		if p > 0.0:
			_fx.draw_arc(tc, rr, -PI * 0.5, -PI * 0.5 + TAU * p, 40, Palette.DANGER, 7.0)
		# "!" badge on the tag
		var bc := tc + Vector2(30, -40)
		var bump := absf(sin(_t * 9.0)) * 4.0
		_fx.draw_circle(bc + Vector2(0, -bump), 17, Palette.INK)
		_fx.draw_circle(bc + Vector2(0, -bump), 14.5, Palette.DANGER)
		var fw := Palette.font_ui_black.get_string_size("!", HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		_fx.draw_string(Palette.font_ui_black, bc + Vector2(-fw * 0.5, 9 - bump), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Palette.PAPER_LIGHT)
	# speech: one slip per talking shopper, nudged upward so they never overlap
	var placed: Array = []
	var talkers: Array = []
	for s in shoppers:
		if s.state != "gone" and float(s.alpha) > 0.3 and float(s.say_t) > 0.0 and str(s.say) != "":
			talkers.append(s)
	talkers.sort_custom(func(a, b): return float(a.x) < float(b.x))
	for s in talkers:
		var nm := "%s: %s" % [ROSTER[int(s.ri)].name, s.say]
		var fs := 18
		var tw := Palette.font_ui_bold.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 26
		var hp := head_pos(s)
		var r := Rect2(hp.x - tw * 0.5, hp.y - 50, tw, 34)
		r.position.x = clampf(r.position.x, 330, 1272 - tw)
		var guard := 0
		var hit := true
		while hit and guard < 6:
			hit = false
			for q in placed:
				if (q as Rect2).grow(4).intersects(r):
					r.position.y = (q as Rect2).position.y - r.size.y - 8
					hit = true
			guard += 1
		placed.append(r)
		var a := clampf(float(s.say_t) * 3.0, 0.0, 1.0)
		var edge := Palette.DANGER if s.target != null else Palette.INK_SOFT
		Palette.draw_round_rect(_fx, Rect2(r.position + Vector2(2, 3), r.size), 14, Color(0, 0, 0, 0.25 * a))
		Palette.draw_round_rect(_fx, r, 14, Color(Palette.PAPER_LIGHT, a), Color(edge, a), 2)
		var tip := Vector2(clampf(hp.x, r.position.x + 16, r.end.x - 16), r.end.y)
		_fx.draw_colored_polygon(PackedVector2Array([tip + Vector2(-8, -1), tip + Vector2(8, -1), Vector2(hp.x, minf(hp.y - 4, r.end.y + 12))]), Color(edge, a))
		_fx.draw_string(Palette.font_ui_bold, r.position + Vector2(13, 23), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(Palette.INK, a))
