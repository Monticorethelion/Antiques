extends Control
## The stockroom crate on the right of the booth: every piece you own as a little card.
## Vertical drags scroll it, sideways drags (handled by booth.gd) pull a card out onto the shelves.
## Cards on display / listed on Swapline / on the workshop bench carry a badge.

const BL := preload("res://scenes/booth/booth_logic.gd")
const CHP := preload("res://autoload/chapters.gd")
const SA := preload("res://scenes/booth/stock_age.gd")
const BE := preload("res://scenes/booth/beauty.gd")
const StackArt := preload("res://scenes/booth/stack_art.gd")
const TILE_H := 122.0
const ART := 62.0
const GAP := 6.0
const HEAD := 76.0
const FOOT := 154.0
const ROW := 72.0
const BTN_H := 66.0
## Two columns of cards, three where the screen has room (booth.gd sets the width).
var cols := 2
var TILE := Vector2(118, TILE_H)

signal fill_pressed
## rw3: "Rest N stale" (shown over the cards while stale pieces are on show); right after resting
## them, the same spot offers "Fill N gaps with new stock" (booth.gd sets refill_n).
signal rotate_pressed
signal refill_pressed
## Undo and Done sit in the header; the two rows under the cards are what you can do with the piece
## you've picked, or with the whole booth.
signal undo_pressed
signal done_pressed
signal arrange_pressed
signal turn_pressed
signal tag_pressed
signal only_pressed
signal away_pressed
const ROTATE_H := 64.0
var rotate_btn: BrassButton
var refill_btn: BrassButton
var n_stale := 0
var refill_n := 0

## Tracker #24: "Put out new stock" can skip pieces below a chosen condition. Cycles on tap.
const FILL_LEVELS := [[0, "Any"], [65, "Good+"], [82, "Exc+"]]
var qual_btn: BrassButton

var content: Control
var clip: Control
var scroll := 0.0
var max_scroll := 0.0
var tiles: Array = []          # [{uid, node}]
var selected := ""
var _vel := 0.0
var count_on_display := 0
var fill_btn: BrassButton
var turn_btn: BrassButton
var tag_btn: BrassButton
var only_btn: BrassButton
var away_btn: BrassButton
var arrange_btn: BrassButton
var undo_btn: BrassButton
var done_btn: BrassButton
var can_undo := false:
	set(v):
		can_undo = v
		if undo_btn:
			undo_btn.disabled = not v

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip = Control.new()
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.position = Vector2(8, HEAD)
	clip.size = Vector2(size.x - 16, size.y - HEAD - FOOT)
	add_child(clip)
	content = Control.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.add_child(content)
	var qw := 86.0
	fill_btn = BrassButton.make("New stock", "teal", size.x - 26 - qw, BTN_H)
	fill_btn.icon_name = "sparkle"
	fill_btn.font_size = 18
	fill_btn.position = Vector2(10, size.y - FOOT + 10)
	fill_btn.pressed.connect(func(): fill_pressed.emit())
	add_child(fill_btn)
	qual_btn = BrassButton.make(fill_level_label(), "paper", qw, BTN_H)
	qual_btn.font_size = 16
	qual_btn.position = Vector2(size.x - 10 - qw, size.y - FOOT + 10)
	qual_btn.tooltip_text = "Lowest condition Put out new stock will use"
	qual_btn.pressed.connect(_cycle_fill_level)
	add_child(qual_btn)
	var y1 := size.y - FOOT + 10.0
	var hw := (size.x - 26.0) * 0.5
	turn_btn = _foot_btn("Turn", "paper", 10, y1, hw, turn_pressed)
	tag_btn = _foot_btn("Price", "wood", 16 + hw, y1, hw, tag_pressed)
	only_btn = _foot_btn("Display only", "paper", 10, y1 + ROW, hw, only_pressed)
	away_btn = _foot_btn("Put away", "paper", 16 + hw, y1 + ROW, hw, away_pressed)
	arrange_btn = _foot_btn("Rearrange everything", "paper", 10, y1 + ROW, size.x - 20, arrange_pressed)
	undo_btn = _foot_btn("Undo", "paper", size.x - 174, 5, 80, undo_pressed)
	undo_btn.disabled = true
	done_btn = _foot_btn("Done", "money", size.x - 90, 5, 84, done_pressed)
	rotate_btn = BrassButton.make("Rest stale", "paper", size.x - 20, ROTATE_H)
	rotate_btn.icon_name = "stow"
	rotate_btn.font_size = 18
	rotate_btn.position = Vector2(10, HEAD - 2)
	rotate_btn.visible = false
	rotate_btn.pressed.connect(func(): rotate_pressed.emit())
	add_child(rotate_btn)
	refill_btn = BrassButton.make("Fill gaps: new stock", "teal", size.x - 20, ROTATE_H)
	refill_btn.icon_name = "sparkle"
	refill_btn.font_size = 18
	refill_btn.position = Vector2(10, HEAD - 2)
	refill_btn.visible = false
	refill_btn.pressed.connect(func(): refill_pressed.emit())
	add_child(refill_btn)
	_place()
	refresh()

## New size (the screen changed shape): the crate, its buttons and the columns of cards follow.
func fit_to(sz: Vector2) -> void:
	if sz == size and clip != null:
		return
	size = sz
	if clip != null:
		_place()
		refresh()

func _place() -> void:
	cols = 3 if size.x >= 400.0 else 2
	TILE = Vector2(floorf((size.x - 26.0 - GAP * (cols - 1)) / cols), TILE_H)
	clip.size = Vector2(size.x - 16, size.y - clip.position.y - FOOT)
	var y1 := size.y - FOOT + 10.0
	var hw := (size.x - 26.0) * 0.5
	for b in [[fill_btn, 10.0, y1, size.x - 112.0], [qual_btn, size.x - 96.0, y1, 86.0], [turn_btn, 10.0, y1, hw], [tag_btn, 16.0 + hw, y1, hw],
			[only_btn, 10.0, y1 + ROW, hw], [away_btn, 16.0 + hw, y1 + ROW, hw], [arrange_btn, 10.0, y1 + ROW, size.x - 20.0],
			[undo_btn, size.x - 164.0, 5.0, 76.0], [done_btn, size.x - 86.0, 5.0, 80.0], [rotate_btn, 10.0, HEAD - 2.0, size.x - 20.0], [refill_btn, 10.0, HEAD - 2.0, size.x - 20.0]]:
		var btn: BrassButton = b[0]
		btn.position = Vector2(b[1], b[2])
		btn.custom_minimum_size.x = b[3]
		btn.size = Vector2(b[3], btn.custom_minimum_size.y)

func _foot_btn(txt: String, variant: String, x: float, y: float, w: float, sig: Signal) -> BrassButton:
	var b := BrassButton.make(txt, variant, w, BTN_H)
	b.font_size = 17
	b.position = Vector2(x, y)
	b.pressed.connect(func(): sig.emit())
	add_child(b)
	return b

## The rows change with what's picked: a piece on show can be turned, priced, kept for show or put away.
func _refresh_foot() -> void:
	var out := selected != "" and BL.slot_of(selected) >= 0
	for b in [turn_btn, only_btn, away_btn]:
		b.visible = out
	tag_btn.visible = selected != ""
	tag_btn.position.x = 16 + (size.x - 26.0) * 0.5 if out else 10.0
	tag_btn.custom_minimum_size.x = (size.x - 26.0) * 0.5 if out else size.x - 20
	tag_btn.size.x = tag_btn.custom_minimum_size.x
	fill_btn.visible = selected == ""
	qual_btn.visible = selected == ""
	arrange_btn.visible = not out
	if out:
		var only := bool(GameState.get_item(selected).get("display_only", false))
		only_btn.text = "For sale" if only else "Display only"

static func fill_min_condition() -> int:
	return int(GameState.flags.get("booth_fill_min", 0))

static func fill_level_label() -> String:
	var m := fill_min_condition()
	for l in FILL_LEVELS:
		if int(l[0]) == m:
			return str(l[1])
	return "Any"

func _cycle_fill_level() -> void:
	var m := fill_min_condition()
	var k := 0
	for i in FILL_LEVELS.size():
		if int(FILL_LEVELS[i][0]) == m:
			k = i
	var nxt: Array = FILL_LEVELS[(k + 1) % FILL_LEVELS.size()]
	GameState.flags["booth_fill_min"] = int(nxt[0])
	qual_btn.text = str(nxt[1])
	PSfx.play("click", 1.0, -6.0)
	BL.note("Put out new stock: %s" % ("any condition" if int(nxt[0]) == 0 else "only %s or better" % ("Good" if int(nxt[0]) == 65 else "Excellent")), "info", "sparkle")
	fill_pressed_filter_changed.emit()

signal fill_pressed_filter_changed

func _sorted() -> Array:
	var free: Array = []
	var shown: Array = []
	var n_shown := 0
	for it in GameState.inventory:
		var u := str(it.get("uid", ""))
		var s := BL.slot_of(u)
		if s >= 0:
			n_shown += 1
			if str(GameState.booth[s]) == u:   # a stack is one card, its face's
				shown.append(it)
		else:
			free.append(it)
	free.sort_custom(func(a, b):
		var la := 1 if (BL.is_listed(str(a.uid)) or BL.on_bench(str(a.uid)) or GameState.is_set_aside(a) or GameState.is_chapter_held(a)) else 0
		var lb := 1 if (BL.is_listed(str(b.uid)) or BL.on_bench(str(b.uid)) or GameState.is_set_aside(b) or GameState.is_chapter_held(b)) else 0
		if la != lb:
			return la < lb
		return ItemDB.market_value(a) > ItemDB.market_value(b))
	count_on_display = n_shown
	return free + shown

func refresh() -> void:
	# rw3: stale pieces on show get a button above the cards to take them all down to rest
	n_stale = int(SA.summary().stale)
	var show_refill := n_stale == 0 and refill_n > 0
	var top := HEAD + (ROTATE_H + 6.0 if n_stale > 0 or show_refill else 0.0)
	clip.position.y = top
	clip.size.y = size.y - top - FOOT
	if rotate_btn:
		rotate_btn.visible = n_stale > 0
		rotate_btn.text = "Rest %d stale" % n_stale if n_stale > 1 else "Rest 1 stale"
	if refill_btn:
		refill_btn.visible = show_refill
		refill_btn.text = "Fill %d gap%s: new stock" % [refill_n, "" if refill_n == 1 else "s"]
	for t in tiles:
		t.node.queue_free()
	tiles.clear()
	var list := _sorted()
	var i := 0
	for it in list:
		var n := _make_tile(it)
		n.position = Vector2((i % cols) * (TILE.x + GAP) + 2, int(i / cols) * (TILE.y + GAP) + 4)
		content.add_child(n)
		tiles.append({"uid": str(it.uid), "node": n})
		i += 1
	var rows := ceili(list.size() / float(cols))
	max_scroll = maxf(0.0, rows * (TILE.y + GAP) + 8 - clip.size.y)
	scroll = clampf(scroll, 0.0, max_scroll)
	content.position.y = -scroll
	_refresh_foot()
	queue_redraw()

func _make_tile(it: Dictionary) -> Control:
	var c := Control.new()
	c.size = TILE
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var uid := str(it.uid)
	var badge := ""
	var badge_col := Palette.SAGE
	if BL.slot_of(uid) >= 0:
		badge = "ON SHOW"
		badge_col = Palette.SAGE.darkened(0.25)
		# rw3: how fresh it is on the shelf
		match SA.state_of(it):
			"new":
				badge = "NEW"
				badge_col = Palette.TEAL
			"stale":
				badge = "STALE %dd" % SA.age(it)
				badge_col = Color("#8a7d6c")
	elif BL.is_listed(uid):
		badge = "SWAPLINE"
		badge_col = Color("#e2704f")
	elif BL.on_bench(uid):
		badge = "ON BENCH"
		badge_col = Palette.WOOD
	# rw14: set aside as a gift: who for, in their colour, with a ribbon across the card
	var aside := str(it.get("aside", ""))
	if aside != "" and badge == "":
		badge = "FOR " + Palette.cast_name(aside).to_upper()
		badge_col = Color(str(Palette.cast_info(aside).get("color", "#6b4a6e"))).darkened(0.15)
	# rw15 round 2: a friend's object held for their chapter (Ike's galley clock): theirs, not stock
	var held := GameState.is_chapter_held(it)
	if held and badge == "":
		var hn := CHP.npc_of(str(it.get("ch_hold", "")))
		badge = ("FOR %s · TO MEND" if not bool(it.get("repaired", false)) else "FOR %s") % Palette.cast_name(hn).to_upper()
		badge_col = Color(str(Palette.cast_info(hn).get("color", "#a8443a"))).darkened(0.15)
	var faded := badge != ""
	if badge == "" and SA.rest_left(it) > 0 and SA.is_stale(it):
		# rw3: taken down stale, resting until it can go back up as new
		badge = "REST %dd" % SA.rest_left(it)
		badge_col = Color("#8a7d6c")
	var on: Array = BL.ST.uids_at(BL.slot_of(uid)) if BL.slot_of(uid) >= 0 else []
	var stacked := on.size() > 1
	var art: Control = StackArt.fit(on.map(func(u): return GameState.get_item(str(u))), ART) if stacked else BL.art(it, ART)
	art.position = Vector2((TILE.x - ART) * 0.5, 6)
	if faded:
		# rw14: a gift set aside stays clearly visible (it's the piece you chose); the rest fade back
		art.modulate = Color(1, 1, 1, 0.85 if aside != "" or held else 0.55)
	c.add_child(art)
	if stacked:
		var cnt := Control.new()
		cnt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cnt.draw.connect(func():
			var ct := "×%d" % on.size()
			var cw := Palette.font_ui_black.get_string_size(ct, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 12.0
			Palette.draw_round_rect(cnt, Rect2(6, 46, cw, 20), 10, Palette.WOOD_DARK, Palette.PAPER_LIGHT, 1.5)
			cnt.draw_string(Palette.font_ui_black, Vector2(12, 61), ct, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.PAPER_LIGHT))
		c.add_child(cnt)
	var def: Dictionary = ItemDB.get_def(str(it.id))
	var kv: Dictionary = BL.known_value(it)
	var ask := int(it.get("ask_price", 0))
	var whole := stacked and bool(BL.ST.of(uid).get("whole", false))
	if whole:
		ask = BL.ask_of(it)
	c.draw.connect(func():
		var r := Rect2(Vector2.ZERO, TILE)
		var sel := selected == uid
		c.draw_rect(Rect2(r.position + Vector2(2, 4), r.size), Color(Palette.INK, 0.25))
		Palette.draw_round_rect(c, r, 9, Palette.PAPER_LIGHT if not faded else Palette.PAPER_DARK, Palette.BRASS_DARK if sel else Color(Palette.INK, 0.55), 3.5 if sel else 2.0)
		if sel:
			Palette.draw_round_rect(c, r.grow(4), 12, Color(0, 0, 0, 0), Color(Palette.GLOW, 0.9), 3.0)
		# what state it's in, in the workshop drawer's words and colours: condition beside the price, and
		# grime (when it needs a clean) in the corner, under the badge if that's there
		var cw := _word(c, Vector2(TILE.x - 7.0, TILE.y - 13.0), {"Excellent": "Fine"}.get(ItemDB.condition_label(it), ItemDB.condition_label(it)), ItemDB.condition_color(it), true)
		if int(it.get("dirt", 0)) > 25 and not held:
			_word(c, Vector2(7.0, 38.0 if badge != "" else 15.0), ItemDB.dirt_label(it), ItemDB.dirt_color(it), false)
		# its color tags, for finding things that go together
		if not stacked:
			BE.draw_dots(c, str(it.id), TILE.x - 8.0, 61.0)
		var nm := str(def.get("name", "?")) if not stacked else BL.ST.title(on)
		var f: Font = Palette.font_ui_bold
		# the full name on up to two lines (phone-readable 15 px). Too long: the front goes, not the end,
		# so "...Bluebird Teacup" and "...Bluebird Teapot" still differ
		var nl := wrap2_tail(f, nm, 15, TILE.x - 14)
		var ny := 95.0 if nl.size() == 1 else 82.0
		for ln in nl:
			c.draw_string(f, Vector2(8, ny), ln, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Palette.INK)
			ny += 16.0
		# price line
		var pt := ("%s %s" % ["Set tag" if whole else ("Top tag" if stacked else "Tag"), Palette.money_str(ask)]) if ask > 0 else ("≈ %s" % Palette.money_str(int(kv.value)))
		if held:
			pt = "not for sale"
		elif ask > 0 and Palette.font_hand.get_string_size(pt, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x > TILE.x - 16 - cw:
			pt = Palette.money_str(ask)   # green already says it's the tag
		c.draw_string(Palette.font_hand, Vector2(8, TILE.y - 7.0), pt, HORIZONTAL_ALIGNMENT_LEFT, TILE.x - 16 - cw, 19, Palette.ink(Palette.MONEY) if ask > 0 else Palette.INK_SOFT)
		if aside != "" or held:
			# a ribbon round the parcel: the card's edge in their colour (clear of the art)
			Palette.draw_round_rect(c, r.grow(-4), 7, Color(0, 0, 0, 0), Color(badge_col, 0.9), 3.0)
		if badge != "":
			var bfs := 13
			var bw := Palette.font_ui_black.get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, bfs).x + 14
			var br := Rect2(Vector2(TILE.x - bw - 6, 6), Vector2(bw, bfs + 7))
			Palette.draw_round_rect(c, br, 9, badge_col)
			c.draw_string(Palette.font_ui_black, br.position + Vector2(7, bfs + 2), badge, HORIZONTAL_ALIGNMENT_LEFT, -1, bfs, Palette.PAPER_LIGHT)
		)
	return c

static func wrap2(f: Font, t: String, fs: int, w: float) -> Array:
	if f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= w:
		return [t]
	var words := t.split(" ")
	var first := ""
	var i := 0
	while i < words.size():
		var cand := (first + " " + words[i]).strip_edges()
		if first != "" and f.get_string_size(cand, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
			break
		first = cand
		i += 1
	if i >= words.size():
		return [fit(f, first, fs, w)]
	return [fit(f, first, fs, w), fit(f, " ".join(words.slice(i)), fs, w)]

## The same, but a name too long for two lines loses its first words instead of its last.
static func wrap2_tail(f: Font, t: String, fs: int, w: float) -> Array:
	var words := t.split(" ")
	for k in words.size():
		var out := wrap2(f, ("…" if k > 0 else "") + " ".join(words.slice(k)), fs, w)
		if not str(out[-1]).ends_with("…"):
			return out
	return wrap2(f, t, fs, w)

## A little coloured word ("Good", "Grimy"), its middle at y: right-aligned to at.x, or starting there.
## Returns its width.
static func _word(c: CanvasItem, at: Vector2, txt: String, col: Color, right: bool) -> float:
	var w := Palette.font_ui_black.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 12.0
	var r := Rect2(at.x - w if right else at.x, at.y - 9.0, w, 18.0)
	Palette.draw_round_rect(c, r, 8, col.darkened(0.22))
	c.draw_string(Palette.font_ui_black, r.position + Vector2(6, 14), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Palette.PAPER_LIGHT)
	return w

static func fit(f: Font, t: String, fs: int, w: float) -> String:
	if f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= w:
		return t
	while t.length() > 1 and f.get_string_size(t + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
		t = t.substr(0, t.length() - 1)
	return t.strip_edges() + "…"

func set_selected(uid: String) -> void:
	selected = uid
	_refresh_foot()
	for t in tiles:
		t.node.queue_redraw()

func scroll_by(dy: float) -> void:
	scroll = clampf(scroll + dy, 0.0, max_scroll)
	content.position.y = -scroll

func fling(v: float) -> void:
	_vel = v

func _process(delta: float) -> void:
	if absf(_vel) > 5.0:
		scroll_by(_vel * delta)
		_vel = lerpf(_vel, 0.0, delta * 5.0)
	else:
		_vel = 0.0

## uid of the card under a point in this drawer's parent's coordinates, or "".
func tile_at(p: Vector2) -> String:
	var local := p - position - clip.position
	if local.x < 0 or local.y < 0 or local.x > clip.size.x or local.y > clip.size.y:
		return ""
	local.y += scroll
	for t in tiles:
		if Rect2(t.node.position, TILE).has_point(local):
			return str(t.uid)
	return ""

func scroll_to(uid: String) -> void:
	var n := tile_node(uid)
	if n:
		scroll = clampf(n.position.y - 8.0, 0.0, max_scroll)
		content.position.y = -scroll
		queue_redraw()

func tile_node(uid: String) -> Control:
	for t in tiles:
		if str(t.uid) == uid:
			return t.node
	return null

## Is this point over the cards (not the buttons)?
func in_cards(p: Vector2) -> bool:
	return Rect2(position + clip.position, clip.size).has_point(p)

func contains(p: Vector2) -> bool:
	return Rect2(position, size).has_point(p)

func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	# wooden crate
	draw_rect(Rect2(r.position + Vector2(-4, 6), r.size), Color(0, 0, 0, 0.25))
	Palette.draw_round_rect(self, r, 12, Palette.WOOD_DARK, Palette.INK, 3.0)
	Palette.draw_round_rect(self, Rect2(6, HEAD - 6, size.x - 12, size.y - HEAD - FOOT + 12), 8, Color("#4a2f1f"), Color(Palette.INK, 0.6), 2.0)
	for i in 5:
		var y := 8.0 + i * 13.0
		draw_line(Vector2(10, y + 4), Vector2(size.x - 10, y + 2), Color(Palette.WOOD, 0.45), 2.0)
	# stencilled header
	draw_string(Palette.font_title_bold, Vector2(12, 34), "Stockroom", HORIZONTAL_ALIGNMENT_LEFT, -1, 23, Palette.PAPER)
	var n := GameState.inventory.size()
	draw_string(Palette.font_ui_semibold, Vector2(13, 57), "%d · %d on show" % [n, count_on_display], HORIZONTAL_ALIGNMENT_LEFT, size.x - 178, 16, Color(Palette.PAPER, 0.85))
	# scroll indicator
	if max_scroll > 0:
		var track_h := clip.size.y - 8
		var th := maxf(30.0, track_h * clip.size.y / (clip.size.y + max_scroll))
		var ty := clip.position.y + 4 + (track_h - th) * (scroll / max_scroll)
		Palette.draw_round_rect(self, Rect2(size.x - 7, ty, 4, th), 2, Color(Palette.BRASS_LIGHT, 0.8))
	if GameState.inventory.is_empty():
		draw_string(Palette.font_hand, Vector2(20, HEAD + 60), "Nothing in stock.\nGo sourcing!", HORIZONTAL_ALIGNMENT_LEFT, size.x - 30, 24, Palette.PAPER)
