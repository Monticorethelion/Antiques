extends Control
## HUB (P8) — the morning screen and the day loop.
## The town map of Larkspur Falls lies on the desk: tap a pin to plan a trip (travel time, opening
## days, today's teaser), use the dock for the places at the mall (booth, workshop, notebook, office)
## or the phone for Swapline. The light over the map follows the clock. "End day" opens the evening
## ledger, then a night scene (rent is collected every 7th night) and the next morning's title card.
## Story beats (data/story/beats.json via story_director.gd) play here in the morning or on the way out.
## Router params (optional): {"skip_flow": true} skips the morning flow (screenshots).

const HV := preload("res://scenes/hub/hub_venues.gd")
const VR := preload("res://scenes/hub/venue_rhythm.gd")
const SD := preload("res://scenes/hub/story_director.gd")
const TripCard := preload("res://scenes/hub/trip_card.gd")
const FavourUI := preload("res://scenes/hub/favour_ui.gd")
const EveningSummary := preload("res://scenes/hub/evening_summary.gd")
const NightLayer := preload("res://scenes/hub/night_layer.gd")
const RentWarning := preload("res://scenes/hub/rent_warning.gd")
const EndCard := preload("res://scenes/hub/end_card.gd")
const Planner := preload("res://scenes/hub/planner.gd")
const MapPin := preload("res://scenes/hub/map_pin.gd")
const FinaleAuction := preload("res://scenes/hub/finale_auction.gd")
const ContactCall := preload("res://scenes/hub/contact_call.gd")
const SetPieces := preload("res://scenes/hub/set_pieces.gd")
const DotLedger := preload("res://scenes/booth/dot_ledger.gd")
const TrendCard := preload("res://scenes/hub/trend_card.gd")
const TrendChip := preload("res://scenes/hub/trend_chip.gd")
const RumourCard := preload("res://scenes/hub/rumour_card.gd")
const StandingScenes := preload("res://scenes/hub/standing_scenes.gd")
const VB := preload("res://scenes/hub/vivian_booth.gd")
const StandingChip := preload("res://scenes/hub/standing_chip.gd")
const FD := preload("res://scenes/hub/founders_day.gd")
const SE := preload("res://scenes/hub/season_end.gd")
const MSRef := preload("res://autoload/mall_standing.gd")
const AroundChip := preload("res://scenes/hub/around_chip.gd")
const Visits := preload("res://scenes/hub/visits.gd")
const HS := preload("res://autoload/society.gd")
const HW := preload("res://autoload/hartwells.gd")
const FRh := preload("res://autoload/friendship.gd")
const RB := preload("res://autoload/riverbank.gd")
const FS := preload("res://scenes/hub/festivals.gd")
const FestivalFlyer := preload("res://scenes/hub/festival_flyer.gd")
const YE := preload("res://scenes/hub/year_end.gd")

const MAP_SIZE := Vector2(1280, 720) * HV.MAP_SCALE

var busy := false
var top: TopBar
var desk: Control
var map_root: Control
var map_tex: TextureRect
var tint: ColorRect
var light: Control
var pins := {}
var van: Control
var van_pos := Vector2.ZERO
var planner
var dock := {}
var phone: Control
var _swap_new := 0   # rw5: listings in a Swapline wave you haven't looked at (the phone's badge)
var end_btn: BrassButton
var hint_l: Label
## rw4: this week's hot/cold chip, a Gazette clipping on the map's top-left corner (tap: the column)
var trend_chip
## rw10: the Mall Standing chip, bottom-left of the map (tap: the Mall Standing card)
var standing_chip
## rw13: who's around this morning / afternoon (and who's expecting you tonight); tap: the week card
var around_chip
## rw22: a festival's flyer pinned to the map's top-right corner (the day before and on the day)
var fest_flyer
var _t := 0.0
var _clouds: Array = []

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_center_on_wide_screens()
	get_viewport().size_changed.connect(_center_on_wide_screens)
	_build_desk()
	_build_map()
	_build_side()
	_build_phone()
	trend_chip = TrendChip.new()
	# on the map's left edge, under the Estate Sale pin and above Second Chances (clear of both)
	trend_chip.position = Vector2(HV.MAP_ORIGIN.x + 12, HV.MAP_ORIGIN.y + 144)
	add_child(trend_chip)
	standing_chip = StandingChip.new()
	# on the map's bottom-left, under Second Chances, clear of the phone
	standing_chip.position = Vector2(HV.MAP_ORIGIN.x + 150, HV.MAP_ORIGIN.y + 478)
	add_child(standing_chip)
	around_chip = AroundChip.new()
	# on the map's bottom edge, right of the Mall Standing chip, under Pellerin's tag (bottom at the map's
	# edge, clear of the hint line)
	around_chip.position = Vector2(HV.MAP_ORIGIN.x + 404, HV.MAP_ORIGIN.y + 446)
	add_child(around_chip)
	# behind the pins' tags, so Pellerin's third line (when the units open) stays readable
	move_child(around_chip, (pins[HV.order()[0]] as Node).get_index())
	fest_flyer = FestivalFlyer.new()
	# over the compass rose on the map's top right: clear of the title ribbon, Albright's pin and its badge
	fest_flyer.position = Vector2(HV.MAP_ORIGIN.x + 818, HV.MAP_ORIGIN.y + 6)
	fest_flyer.go.connect(_on_festival)
	add_child(fest_flyer)
	top = TopBar.new()
	top.title = ""
	add_child(top)
	# the map is where you can stop for the day: its Settings also leads to the title
	top.gear.can_leave = func(): return not busy and not VN.active
	_center_on_wide_screens.call_deferred()
	GameState.time_changed.connect(_on_time_changed)
	_refresh_all()
	var p: Dictionary = Router.params if Router.current_key == "hub" else {}
	if not p.get("skip_flow", false):
		_enter_flow.call_deferred()

# ------------------------------------------------------------------------------------------ build
func _build_desk() -> void:
	desk = Control.new()
	desk.set_anchors_preset(Control.PRESET_FULL_RECT)
	desk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	desk.draw.connect(_draw_desk)
	add_child(desk)

## Tracker #9: the map desk is laid out on a 1280-wide stage. On wider phones (Pixel 6, Galaxy S24:
## about 1560-1600 px at this height) and taller ones (an open foldable) centre the stage and let the
## desk run to every screen edge.
func _stage_offset() -> Vector2:
	return ScreenFit.margin(get_viewport().get_visible_rect().size)

func _center_on_wide_screens() -> void:
	var off := _stage_offset()
	offset_left = off.x
	offset_right = off.x
	offset_top = off.y
	offset_bottom = off.y
	# toasts land over the map, clear of the day planner column, wherever the stage sits
	_place_toasts()
	if top:
		# the HUD strip stays full width, like on every other screen
		top.offset_left = -off.x
		top.offset_right = -off.x
		top.offset_top = -off.y
		top.offset_bottom = TopBar.H - off.y
	if desk:
		desk.queue_redraw()

func _place_toasts() -> void:
	var off := _stage_offset()
	# and under the festival flyer while it's up
	var y: float = off.y + fest_flyer.position.y + fest_flyer.size.y + 4.0 if fest_flyer and fest_flyer.visible else 100.0
	Toast.set_right_inset(262.0 + off.x, y)

func _draw_desk() -> void:
	var off := _stage_offset()
	var vs := get_viewport().get_visible_rect().size
	var dx := -off.x - 4.0
	var dw := vs.x + 8.0
	desk.draw_rect(Rect2(dx, -off.y, dw, vs.y), Color("#5a3a26"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var above := ceili(off.y / 84.0)
	for n in 9 + above * 2:
		# the nine planks of the 720 desk first, then the extra ones above and below them
		var i := n if n < 9 else (8 - n if n < 9 + above else n - above)
		var y := i * 84.0
		var c := Color("#6a4630").lerp(Color("#5e3b26"), rng.randf())
		desk.draw_rect(Rect2(dx, y, dw, 82), c)
		desk.draw_line(Vector2(dx, y + 82), Vector2(dx + dw, y + 82), Color("#3b2a20", 0.6), 2.0)
		for k in 6:
			var gy := y + rng.randf_range(10, 72)
			var pts := PackedVector2Array()
			var x0 := rng.randf_range(-100, 1100)
			for s in 12:
				pts.append(Vector2(x0 + s * 24, gy + sin(s * 0.7 + k) * 2.5))
			desk.draw_polyline(pts, Color("#3b2a20", 0.14), 1.2, true)
	# map shadow
	var mr := Rect2(HV.MAP_ORIGIN, MAP_SIZE)
	for k in 4:
		desk.draw_rect(Rect2(mr.position + Vector2(3 + k * 2, 5 + k * 3), mr.size), Color(0, 0, 0, 0.09))
	# a pencil and a coffee ring on the desk
	desk.draw_set_transform(Vector2(1120, 703), -0.06, Vector2.ONE)
	desk.draw_rect(Rect2(-110, -7, 200, 14), Color("#e0b43a"))
	desk.draw_rect(Rect2(-110, -7, 200, 4), Color("#f0cd6a"))
	desk.draw_rect(Rect2(90, -7, 18, 14), Color("#c9a24a"))
	desk.draw_rect(Rect2(108, -7, 14, 14), Color("#e88a8a"))
	desk.draw_colored_polygon(PackedVector2Array([Vector2(-110, -7), Vector2(-136, 0), Vector2(-110, 7)]), Color("#f0d6a8"))
	desk.draw_colored_polygon(PackedVector2Array([Vector2(-128, -2), Vector2(-136, 0), Vector2(-128, 2)]), Color("#3b2a20"))
	desk.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func _build_map() -> void:
	map_root = Control.new()
	map_root.position = HV.MAP_ORIGIN
	map_root.size = MAP_SIZE
	map_root.clip_contents = true
	map_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(map_root)
	map_tex = TextureRect.new()
	if ResourceLoader.exists("res://art/backgrounds/town_map.svg"):
		map_tex.texture = load("res://art/backgrounds/town_map.svg")
	map_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	map_tex.stretch_mode = TextureRect.STRETCH_SCALE
	map_tex.size = MAP_SIZE
	map_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_root.add_child(map_tex)
	# drifting cloud shadows
	var rng := RandomNumberGenerator.new()
	rng.seed = GameState.day
	for i in 4:
		_clouds.append({"x": rng.randf_range(-200, 1000), "y": rng.randf_range(40, 520), "s": rng.randf_range(0.7, 1.3), "v": rng.randf_range(6, 12)})
	light = Control.new()
	light.size = MAP_SIZE
	light.mouse_filter = Control.MOUSE_FILTER_IGNORE
	light.draw.connect(_draw_light)
	map_root.add_child(light)
	tint = ColorRect.new()
	tint.size = MAP_SIZE
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	tint.material = mat
	map_root.add_child(tint)
	# the van (where you are)
	van = Control.new()
	van.mouse_filter = Control.MOUSE_FILTER_IGNORE
	van.size = Vector2(60, 40)
	van.pivot_offset = Vector2(30, 34)
	van.draw.connect(_draw_van)
	add_child(van)
	van_pos = HV.pin_screen("mall") + Vector2(-46, 26)
	van.position = van_pos - van.pivot_offset
	# pins
	for k in HV.order():
		_add_pin(k)
	# hint under the map
	hint_l = Palette.label("", Palette.font_hand, 22, Color("#f4ead7"))
	hint_l.position = Vector2(150, 676)
	hint_l.size = Vector2(860, 36)
	hint_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	hint_l.add_theme_constant_override("shadow_offset_y", 2)
	add_child(hint_l)

func _add_pin(k: String) -> void:
	var pin = MapPin.new()
	pin.key = k
	pin.title = str(HV.VENUES[k].name)
	pin.tag_offset = HV.VENUES[k].get("tag", Vector2(30, -10))
	pin.tag_max_w = float(HV.VENUES[k].get("tag_w", pin.tag_max_w))
	# rw21 r2: a tag that makes room for the riverbank's once it's on the map
	if HV.VENUES[k].has("tag_rb") and load("res://autoload/riverbank.gd").unlocked():
		pin.tag_offset = HV.VENUES[k].tag_rb
		pin.tag_max_w = float(HV.VENUES[k].get("tag_w_rb", 262))
	pin.tag_exact = bool(HV.VENUES[k].get("tag_exact", false))
	pin.painted = bool(HV.VENUES[k].get("painted", false))
	pin.position = HV.pin_screen(k)
	var st: Array = HV.status(k)
	pin.status_text = st[0]
	pin.status_col = st[1]
	pin.open = _pin_open(k)
	pin.pressed.connect(_on_pin)
	add_child(pin)
	pins[k] = pin

func _pin_open(k: String) -> bool:
	if k == "mall":
		return true
	if k == "society":
		# rw19: three days a week, ten till three
		return HS.enter_reason() == ""
	if k == "hartwells":
		# rw20: a sale day, and you'd be there before the first lot
		return HW.enter_reason() == ""
	if k == "riverbank":
		# rw21: the river's low enough, and there's light (or dry bank) left
		return RB.enter_reason() == ""
	return GameState.venue_open(k) and GameState.minutes_left_today() > 0 and not HV.done_today(k)

func _draw_light() -> void:
	# soft cloud shadows drifting over the countryside
	for c in _clouds:
		var p := Vector2(fmod(c.x + _t * c.v + 1400.0, 1400.0) - 200.0, c.y) * HV.MAP_SCALE
		for k in 3:
			Palette.draw_glow(light, p + Vector2(k * 40, sin(k) * 12) * c.s * HV.MAP_SCALE, 70 * c.s * HV.MAP_SCALE, Color(0.3, 0.22, 0.12, 0.07), 8)
	# low sun: a warm wash from the left in the late afternoon
	var m := GameState.minute
	var warm := clampf((m - 960.0) / 180.0, 0.0, 1.0) * (1.0 - clampf((m - 1200.0) / 60.0, 0.0, 1.0))
	if warm > 0.01:
		var pts := PackedVector2Array([Vector2(0, 0), Vector2(MAP_SIZE.x * 0.7, 0), Vector2(MAP_SIZE.x * 0.4, MAP_SIZE.y), Vector2(0, MAP_SIZE.y)])
		light.draw_polygon(pts, PackedColorArray([Color(1, 0.75, 0.35, 0.22 * warm), Color(1, 0.75, 0.35, 0.0), Color(1, 0.75, 0.35, 0.0), Color(1, 0.7, 0.3, 0.16 * warm)]))
	var morning := 1.0 - clampf((m - 480.0) / 120.0, 0.0, 1.0)
	if morning > 0.01:
		light.draw_rect(Rect2(Vector2.ZERO, MAP_SIZE), Color(1, 0.95, 0.85, 0.08 * morning))

func _draw_van() -> void:
	var c := Vector2(30, 24)
	van.draw_circle(c + Vector2(2, 12), 18, Color(0, 0, 0, 0.0))
	van.draw_rect(Rect2(c + Vector2(-22, 10), Vector2(46, 5)), Color(0, 0, 0, 0.22))
	var body := PackedVector2Array([c + Vector2(-22, 8), c + Vector2(-22, -10), c + Vector2(8, -10), c + Vector2(16, -2), c + Vector2(22, 0), c + Vector2(22, 8)])
	var outline := body.duplicate()
	outline.append(body[0])
	van.draw_colored_polygon(body, Palette.TEAL)
	van.draw_rect(Rect2(c + Vector2(-20, -8), Vector2(26, 6)), Color(1, 1, 1, 0.18))
	van.draw_colored_polygon(PackedVector2Array([c + Vector2(9, -8), c + Vector2(15, -2), c + Vector2(9, -2)]), Color("#cfe6ea"))
	van.draw_rect(Rect2(c + Vector2(-20, 0), Vector2(40, 3)), Palette.PAPER)
	van.draw_polyline(outline, Palette.INK, 2.0, true)
	for wx in [-12.0, 12.0]:
		van.draw_circle(c + Vector2(wx, 9), 5, Palette.INK)
		van.draw_circle(c + Vector2(wx, 9), 2, Color("#b8b4ae"))

func _build_side() -> void:
	planner = Planner.new()
	planner.position = Vector2(1036, 104)
	planner.size = Vector2(232, 370)
	add_child(planner)
	var grid := GridContainer.new()
	grid.columns = 2
	# rw1: the planner grew for the foot-traffic chart; the dock buttons are a little shorter (still >= 64)
	grid.position = Vector2(1036, 480)
	grid.size = Vector2(232, 144)
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 0)
	add_child(grid)
	for d in [["booth", "booth", "Booth", Palette.ROSE.darkened(0.1)], ["workshop", "wrench", "Workshop", Palette.WOOD], ["notebook", "book", "Notebook", Palette.PLUM], ["office", "door", "Office", Palette.TEAL]]:
		var b := HubGlyphs.GlyphButton.mk(d[1], d[2], 46)
		b.face_color = d[3]
		b.caption_color = Palette.PAPER
		b.custom_minimum_size = Vector2(114, 72)
		var key: String = d[0]
		b.pressed.connect(func(): _go_place(key))
		grid.add_child(b)
		dock[key] = b
	end_btn = BrassButton.make("End day", "night", 232, 72)
	end_btn.icon_name = ""
	end_btn.position = Vector2(1036, 628)
	end_btn.pressed.connect(_on_end_day)
	add_child(end_btn)
	var moon := Control.new()
	moon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	moon.position = Vector2(26, 18)
	moon.size = Vector2(40, 36)
	moon.draw.connect(func(): HubGlyphs.draw(moon, "moon", Vector2(16, 17), 26, Palette.PAPER))
	end_btn.add_child(moon)

func _build_phone() -> void:
	phone = Button.new()
	phone.flat = true
	phone.focus_mode = Control.FOCUS_NONE
	var empty := StyleBoxEmpty.new()
	for s in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		phone.add_theme_stylebox_override(s, empty)
	phone.position = Vector2(30, 534)
	phone.size = Vector2(110, 160)
	phone.pivot_offset = Vector2(55, 80)
	phone.rotation = -0.1
	phone.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	phone.draw.connect(_draw_phone)
	phone.pressed.connect(func(): PSfx.play("blip", 1.2, -4.0); _on_pin("online"))
	phone.button_down.connect(func(): phone.scale = Vector2(0.95, 0.95))
	phone.button_up.connect(func(): phone.scale = Vector2.ONE)
	add_child(phone)

func _draw_phone() -> void:
	var r := Rect2(Vector2(8, 4), Vector2(94, 152))
	Palette.draw_round_rect(phone, Rect2(r.position + Vector2(5, 7), r.size), 16, Color(0, 0, 0, 0.3))
	Palette.draw_round_rect(phone, r, 16, Color("#2a2522"), Palette.INK, 2)
	var sc := r.grow(-7)
	sc.position.y += 6
	sc.size.y -= 14
	Palette.draw_round_rect(phone, sc, 8, Color("#f4ead7"))
	phone.draw_rect(Rect2(sc.position, Vector2(sc.size.x, 26)), Color("#1f5f63"))
	# the Swapline mark (same tile + arrows as the app itself)
	load("res://scenes/venues/online/swap_app.gd")._logo(phone, sc.position + Vector2(4, 4), 0.56)
	phone.draw_string(Palette.font_ui_black, sc.position + Vector2(25, 18), "Swapline", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)
	for i in 2:
		for j in 2:
			var cr := Rect2(sc.position + Vector2(5 + i * 37, 32 + j * 50), Vector2(33, 44))
			Palette.draw_round_rect(phone, cr, 4, Color("#e6d5b5"))
			phone.draw_rect(Rect2(cr.position + Vector2(3, 3), Vector2(27, 24)), Color("#b8a888"))
			phone.draw_rect(Rect2(cr.position + Vector2(3, 31), Vector2(18, 4)), Color(Palette.INK, 0.4))
			phone.draw_rect(Rect2(cr.position + Vector2(3, 37), Vector2(12, 4)), Palette.MONEY)
	# rw5: the badge counts a Swapline batch you haven't looked at yet (new listings come in waves)
	if _swap_new > 0:
		phone.draw_circle(Vector2(r.end.x - 4, r.position.y + 6), 12, Palette.INK)
		phone.draw_circle(Vector2(r.end.x - 4, r.position.y + 6), 10.5, Palette.ROSE)
		phone.draw_string(Palette.font_ui_black, Vector2(r.end.x - 8, r.position.y + 11), str(mini(_swap_new, 9)), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.PAPER)
	var lbl := "SWAPLINE"
	var ev := GameState.venue_event("online")
	if not ev.is_empty() and GameState.minutes_left_today() > 0:
		# a story event on Swapline: the phone glows and says so
		var k := 0.5 + 0.5 * sin(_t * 4.0)
		Palette.draw_round_rect(phone, r.grow(5 + 3 * k), 20, Color(Palette.GLOW, 0.0), Color(Palette.BRASS, 0.55 + 0.4 * k), 3)
		lbl = str(ev.get("short", ev.title)).to_upper()
	var lw := Palette.font_ui_black.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	if lbl != "SWAPLINE":
		Palette.draw_round_rect(phone, Rect2(55 - lw * 0.5 - 8, 158, lw + 16, 20), 10, Palette.ROSE.darkened(0.1))
	phone.draw_string(Palette.font_ui_black, Vector2(55 - lw * 0.5, 172), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.PAPER)

func _on_time_changed(_d: int, _m: int) -> void:
	_refresh_light()
	# the caption, pins and dock follow the clock even while you stay on the map
	if not _time_refresh_queued:
		_time_refresh_queued = true
		_time_refresh.call_deferred()

var _time_refresh_queued := false
func _time_refresh() -> void:
	_time_refresh_queued = false
	if is_inside_tree():
		_refresh_all()

# ------------------------------------------------------------------------------------------ state
func _refresh_all() -> void:
	SD.sync_events()
	# rw19: the Historical Society's pin appears the morning Hazel asks you up
	for k in HV.order():
		if not pins.has(k):
			_add_pin(k)
	var first := HV.first_morning()
	for c in [phone, standing_chip, around_chip]:
		c.modulate = HV.QUIET if first else Color.WHITE
	for k in pins:
		var pin = pins[k]
		var st: Array = HV.status(k)
		pin.status_text = st[0]
		pin.status_col = st[1]
		pin.open = _pin_open(k)
		pin.highlight = not GameState.venue_event(k).is_empty()
		pin.teaser = HV.pin_teaser(k)
		# rw21 r2: the Estate Sale's tag makes room the moment the riverbank's pin goes on the map
		if HV.VENUES.has(k) and HV.VENUES[k].has("tag_rb") and pins.has("riverbank"):
			pin.tag_offset = HV.VENUES[k].tag_rb
			pin.tag_max_w = float(HV.VENUES[k].get("tag_w_rb", 262))
		var bd: Array = HV.badge(k)
		pin.badge = str(bd[0])
		pin.badge_col = bd[1]
		pin.guide = first and k == "thrift"
		pin.quiet = first and not k in ["thrift", "mall"]
		pin.refresh()
	for t in SD.teasers():
		var at := str(t.get("at", ""))
		if pins.has(at):
			pins[at].highlight = true
	if GameState.venue_open("estate") and GameState.minutes_left_today() > 0 and not HV.done_today("estate"):
		pins["estate"].highlight = true
	if GameState.venue_open("auction") and GameState.minutes_left_today() > 0 and not HV.done_today("auction"):
		pins["auction"].highlight = true
	planner.rebuild()
	if trend_chip:
		trend_chip.refresh()
	if standing_chip:
		standing_chip.refresh()
	if around_chip:
		around_chip.refresh()
	if fest_flyer:
		fest_flyer.refresh()
		_place_toasts()
	dock["office"].badge = GameState.perk_points()
	dock["office"].queue_redraw()
	_swap_new = 0
	if VR.wave_unseen() and GameState.minutes_left_today() > 0 and not first:
		var sd := HV._try("res://scenes/venues/online/swap_data.gd")
		if sd:
			var l = sd.call("listings", GameState.day)
			if typeof(l) == TYPE_ARRAY:
				_swap_new = (l as Array).size()
	_refresh_light()
	if top:
		top.refresh()
	_update_hint()
	phone.queue_redraw()

func _update_hint() -> void:
	var left := GameState.minutes_left_today()
	if left <= 0:
		hint_l.text = "Night's falling over Larkspur Falls. Time to lock up."
	elif GameState.minute < 600:
		hint_l.text = "Morning. Tap a pin to plan a trip; every drive costs time."
	elif GameState.minute < 720:
		hint_l.text = "Late morning. Still time for a proper trip out."
	elif Visits.evening_block() == "":
		# rw13: from four until six, someone's expecting you for the evening (it costs the after-work rush)
		var who: Array = Visits.evening_options().map(func(o): return str(o.name))
		hint_l.text = "%s expecting you tonight: set off by six (End day)." % (
			("%s is" % who[0]) if who.size() == 1 else ("%s and %s are" % [", ".join(who.slice(0, who.size() - 1)), who[-1]]))
	elif left < 150:
		hint_l.text = "Getting late. Maybe one more stop, then home."
	else:
		hint_l.text = "Afternoon. The booth won't stock itself."
	end_btn.variant = "rose" if left <= 0 else "night"

## Multiply tint over the map, following the clock: pale morning, clear noon, gold afternoon, blue dusk.
func _refresh_light() -> void:
	var m := float(GameState.minute)
	var keys := [[420.0, Color(0.86, 0.86, 0.95)], [480.0, Color(1.0, 0.96, 0.9)], [690.0, Color(1, 1, 1)], [900.0, Color(1, 0.98, 0.94)],
		[1020.0, Color(1.0, 0.9, 0.74)], [1110.0, Color(1.0, 0.76, 0.56)], [1170.0, Color(0.92, 0.62, 0.56)], [1230.0, Color(0.62, 0.52, 0.72)], [1260.0, Color(0.46, 0.48, 0.74)], [1400.0, Color(0.36, 0.4, 0.66)]]
	var col: Color = keys[0][1]
	for i in keys.size() - 1:
		if m >= keys[i][0] and m <= keys[i + 1][0]:
			col = (keys[i][1] as Color).lerp(keys[i + 1][1], (m - keys[i][0]) / (keys[i + 1][0] - keys[i][0]))
			break
		if m > keys[keys.size() - 1][0]:
			col = keys[keys.size() - 1][1]
	if tint:
		tint.color = col
	if light:
		light.queue_redraw()
	if planner:
		planner.queue_redraw()

func _process(d: float) -> void:
	_t = PatinaSettings.loop_time(_t + d)
	if light:
		light.queue_redraw()
	if van:
		van.position.y = van_pos.y - van.pivot_offset.y + sin(_t * 2.0) * 0.6
	if phone and not GameState.venue_event("online").is_empty():
		phone.queue_redraw()

# ------------------------------------------------------------------------------------------ flow
## The next thing waits while Settings is open.
func _pause(secs: float) -> SceneTreeTimer:
	return get_tree().create_timer(secs, false)

func _enter_flow() -> void:
	busy = true
	await _pause(0.35).timeout
	await _present_events()
	if GameState.flag("game_over") or _leaving:
		return
	for b in SD.morning_beats():
		if await _play_beat(b, 0, str(b.get("when", "")) == "arrival"):
			return
		_refresh_all()
		await _pause(0.2).timeout
	await _flush_quiet_toasts()
	# rw22 (missing rent ends the game): Dot's note the morning before rent night and on the day, while the till is short
	if await RentWarning.present_if_due():
		_refresh_all()
	# rw22: a festival today or tomorrow: a word in the morning (the flyer on the map has the rest)
	var fl := FS.morning_line()
	if fl != "":
		Toast.show_toast(fl, "story", "sparkle", 5.0, "festival_morning")
	# rw10: the mall's standing rose overnight: the tier's scene, the card (and the Gazette's feature)
	var tier_morning := false
	if GameState.minutes_left_today() > 0 and await StandingScenes.present_if_due():
		tier_morning = true
		_refresh_all()
	elif _standing_news != "":
		# rw10 round 2: what moved the mall's name overnight (the card says it on a tier morning)
		Toast.show_toast(_standing_news, "good" if _standing_delta > 0 else "info", "sparkle", 5.0, "standing_news")
	_standing_news = ""
	# rw11: Founders' Day or the Window Walk (the case by the door), Dot's weekend offer to show the whole
	# set, the late "set is whole" epilogue, or a notice: one at most, and the Gazette waits. Round 2: not
	# on a morning the standing's scene played (one big moment a morning): the next hub entry, or the
	# day's end, brings it.
	if not tier_morning and await _founders_flow():
		tier_morning = true
		_refresh_all()
		if _leaving:
			return
	# rw18: Vivian takes booth nineteen (the Nest a Destination, and she a close friend): one big moment a
	# morning, so not on a morning the standing's scene or a town day played
	# rw22: the free-play year's end (Dot's year at the Nest, her list for next year), and the first morning of
	# the free-play year (her list): one big moment a morning
	if not tier_morning and not _leaving and YE.due() != "":
		await YE.present(YE.due())
		tier_morning = true
		_refresh_all()
	if not tier_morning and not _leaving and VB.due():
		await VB.present()
		tier_morning = true
		_refresh_all()
	# rw19: Hazel Kowalczyk comes to the Nest and asks you up to the Historical Society (once; a quiet morning)
	if not tier_morning and not _leaving and HS.intro_due():
		await HS.present_intro()
		tier_morning = true
		_refresh_all()
	# rw20: Hartwell's catalogue comes to the Nest, still addressed to Rosalind (once; a quiet morning after the
	# truce, or whenever a Larkspur piece is bound for the room)
	if not tier_morning and not _leaving and HW.intro_due():
		await HW.present_intro()
		tier_morning = true
		_refresh_all()
	# rw21: Hazel's card for the riverbank (once; a quiet morning after the truce); Vivian with Agnes's diary (the
	# charger's trail, after the kiln book); the charger restored: what becomes of it. One a morning.
	if not tier_morning and not _leaving and RB.intro_due():
		await RB.present_intro()
		tier_morning = true
		_refresh_all()
	if not tier_morning and not _leaving and RB.vivian_due():
		await RB.present_vivian()
		tier_morning = true
		_refresh_all()
	if not tier_morning and not _leaving and RB.payoff_due():
		await RB.present_payoff()
		tier_morning = true
		_refresh_all()
	# rw4: Monday's Gazette: this week's hot and cold categories (once a week, from week 2), with the
	# re-tag offer; from Thursday, word about next week's hot category (once a week). Round 2: not on a
	# morning the standing's scene played (one big moment a morning): they wait for the next hub entry.
	if GameState.minutes_left_today() > 0 and not tier_morning:
		await TrendCard.present_if_due()
		await RumourCard.present_if_due()
		_refresh_all()
	await _present_call()
	# rw17: Ike rings about something good in at the back door (his favour, a Wednesday morning)
	if GameState.minutes_left_today() > 0 and not GameState.flag("game_over") and not skip_call:
		if await FavourUI.ike_call_flow():
			_refresh_all()
	# rw2: what Dot sold while you were out: a toast (tap it for her ledger); the card itself only when
	# someone walked out over a tag, with "Go to booth" to fix the tag
	var dr := await DotLedger.arrive("hub", _dot_go_booth)
	busy = false
	_refresh_all()
	if dr == "booth":
		_go_place("booth")
		return
	if GameState.minutes_left_today() <= 0:
		Toast.show_toast("The day is over. Time to lock up.", "info", "clock", 3.0)
		busy = true   # nothing else opens before the ledger
		await _pause(0.6).timeout
		busy = false
		_on_end_day()

## Rent / game-over / season-end events queued by GameState.end_day().
func _present_events() -> void:
	var evs: Array = GameState.pending_events.duplicate()
	if evs.is_empty():
		return
	var held := GameState.begin_scene()
	GameState.pending_events.clear()
	var season := false
	for e in evs:
		match str(e.get("type", "")):
			"rent_paid":
				if not GameState.flag("seen_rent_first"):
					GameState.set_flag("seen_rent_first")
					await VN.play("rent_scenes", "paid_first")
				else:
					_quiet_toasts.append(["Rent paid: %s for week %d" % [Palette.money_str(int(e.amount)), int(e.week)], "money", "rent"])
			"loan_repaid":
				# only from a save made before rw22 (back rent turned into a debt to Dot)
				_quiet_toasts.append(["Paid Dot back %s. She tore up the page." % Palette.money_str(int(e.amount)), "good", "coin"])
			"debt_paid":
				_quiet_toasts.append(["Paid Benny back %s for the teapot. He bought the suit." % Palette.money_str(int(e.amount)), "good", "coin"])
			"standing_news":
				# rw10 round 2: the night's change in the Mall Standing (shown after the morning's scenes)
				_standing_news = str(e.get("line", ""))
				_standing_delta = int(e.get("delta", 0))
			"favour_news":
				# rw17: Benny's page sold something overnight; June found what you asked for
				for l in e.get("lines", []):
					_quiet_toasts.append([str(l), "good", "people"])
			"hartwells_news":
				# rw20: your lots sold (or came home) at a sale you weren't in the room for; the next catalogue
				for l in e.get("lines", []):
					_quiet_toasts.append([str(l), "good", "note"])
			"hartwells_call":
				# rw20 r2: a collector rings through Pip for a star lot on your shelves: sell it, or keep it
				var hc: Dictionary = HW.call_open()
				if not hc.is_empty():
					var net := int(hc.price) - int(hc.fee)
					var yes: bool = await ConfirmDialog.ask("A call from the city", HW.call_line(hc) + " Keep it, and it stays on your shelves drawing people in.", "Sell it · %s" % Palette.money_str(net), "Keep it", "teal")
					if yes and HW.take_call():
						_quiet_toasts.append(["Sold privately through Hartwell's: %s to you." % Palette.money_str(net), "good", "coin"])
					elif not yes:
						HW.decline_call()
			"friend_buyer":
				# a buyer a Close friend or Kindred spirit sent for one piece you hold: sell it, or keep it
				var fb: Dictionary = FRh.buyer_open()
				if not fb.is_empty():
					var fyes: bool = await ConfirmDialog.ask("A buyer from a friend", FRh.buyer_line(fb), "Sell it · %s" % Palette.money_str(int(fb.price)), "Keep it", "teal")
					if fyes and FRh.buyer_take():
						_quiet_toasts.append(["Sold to the buyer %s sent: %s." % [FRh.name_of(str(fb.npc)), Palette.money_str(int(fb.price))], "good", "coin"])
					elif not fyes:
						FRh.buyer_decline()
			"riverbank_news":
				# rw21: a masterwork off the bench overnight
				for l in e.get("lines", []):
					_quiet_toasts.append([str(l), "good", "sparkle"])
			"society_news":
				# rw19: a loan home from the Historical Society's case; the plaque up at the works
				for l in e.get("lines", []):
					_quiet_toasts.append([str(l), "good", "sparkle"])
			"lark_news":
				# rw8: the Larkspur chase out loud: who sold a piece to whom overnight, a piece about to move
				for l in e.get("lines", []):
					_lark_news.append(str(l))
			"hustle_report":
				if not GameState.flag("seen_hustle_report"):
					GameState.set_flag("seen_hustle_report")
					await VN.play("rent_scenes", "hustle_report")
				_quiet_toasts.append(["Refunded %s for a 'barn find' sign. Reputation -3." % Palette.money_str(int(e.amount)), "bad", "rent"])
			"game_over":
				await VN.play("rent_scenes", "gameover")
				GameState.end_scene(held)
				await _end_run("game_over")
				return
			"season_end":
				# round 2: the rest of the morning's events first (a refund, the rent), then the ending
				season = true
	GameState.end_scene(held)
	# the morning autosave kept these events in case the app died; now they've been seen
	if GameState.autosave_enabled and not GameState.flag("game_over"):
		GameState.save_game(0)
	if season:
		await _season_end()

## A trade-network contact rings (tier-2 specialties): a premium buyer or a picker's lead.
func _present_call() -> void:
	if GameState.minutes_left_today() <= 0 or GameState.flag("game_over") or skip_call:
		return
	var c := GameState.todays_call()
	if str(c.get("kind", "")) == "" or bool(c.get("done", true)):
		return
	await _pause(0.3).timeout
	await ContactCall.present(c)
	_refresh_all()

var skip_call := false
var _leaving := false   # rw11: the end card sent us to the title (Start over) or back to a saved morning

## rw11: Founders' Day and the whole set at the hub (scenes/hub/founders_day.gd). True when one played.
func _founders_flow() -> bool:
	if GameState.flag("game_over"):
		return false
	if FD.late_due():
		await FD.play_late()
		await _end_run("late")
		return true
	var ev := FD.due_event()
	if ev != "":
		await FD.present_day(ev)
		return true
	if GameState.minutes_left_today() <= 0:
		return false
	if FD.whole_due():
		await FD.present_whole()
		return true
	var nv := FD.notice_event()
	if nv != "":
		await FD.present_notice(nv)
		return true
	return false

## rw11: the season's end (season_end.gd): a whole set not yet shown goes in the case, the standing's
## scenes catch up, then the epilogue by pieces, finale and the mall's tier, then Continue or Start over.
func _season_end() -> void:
	# round 2: the whole set goes in the case as part of the ending (no scene of its own), a lower tier's
	# scene still plays, and a Landmark reached overnight is told inside the ending
	var held := GameState.begin_scene()
	SE.begin_end()
	while MSRef.scene_due() > 0 and MSRef.scene_due() < 3:
		await StandingScenes.present_if_due()
	SE.fold_landmark()
	SE.prepare()
	await VN.play("ending")
	GameState.end_scene(held)
	await _end_run("season")

func _end_run(kind: String) -> void:
	var verdict := ""
	if kind == "season" or kind == "late":
		verdict = str(GameState.flag("ending_verdict") if GameState.flag("ending_verdict") != null else "")
	var r := await EndCard.present(kind, verdict)
	if r == "start_over":
		var ok: bool = await ConfirmDialog.ask("Start over?", SE.start_over_text(), "Start over", "Keep this booth", "rose")
		if not ok:
			await _end_run(kind)
			return
		SE.start_over()
		_leaving = true
		Router.goto("title", {"new_game": true})
		return
	match r:
		"load", "load_rent", "load_auto":
			var slot := GameState.RENT_DAY_SLOT if r == "load_rent" else GameState.MORNING_SLOT
			if r == "load_auto":
				slot = 0
			if not GameState.has_save(slot):
				slot = 0
			if GameState.load_game(slot):
				GameState.flags.erase("game_over")
				_leaving = true   # the loaded morning is the next map's to play
				Router.goto("hub")
			else:
				Router.goto("title")
		"continue":
			SE.continue_year()
			if GameState.autosave_enabled:
				GameState.save_game(0)
			_refresh_all()
		_:
			Router.goto("title")

func _on_pin(key: String) -> void:
	if busy or VN.active:
		return
	if key == "mall":
		_go_place("booth")
		return
	var go := await TripCard.open_for(key)
	if not go:
		# rw17: a preview with Marisol may have spent the hour and filled the van
		_refresh_all()
		return
	busy = true
	if key != "online":
		await _drive_to(key)
	var b := SD.arrival_beat(key)
	if not b.is_empty():
		if b.get("auction", false) or str(b.get("encounter", "")) != "":
			# the story's own set piece replaces the visit (the finale runs the real bidding here;
			# the Larkspur pieces run the real estate rooms / June's counter / Swapline)
			var gone := await _play_beat(b, 0 if key == "online" else int(HV.VENUES[key].travel))
			if not gone:
				busy = false
				_refresh_all()
			return
		await SD.play(b)
	Router.goto(str(HV.VENUES[key].route))

## rw22: the festival flyer tapped (it only asks when you can go): festivals.gd go() plays it.
func _on_festival() -> void:
	if busy or VN.active:
		return
	busy = true
	await FS.go()
	busy = false
	_refresh_all()
	if GameState.minutes_left_today() <= 0 and not GameState.flag("game_over"):
		Toast.show_toast("The day is over. Time to lock up.", "info", "clock", 3.0)

## Plays a story beat. Beats flagged "auction" are staged as a real storage auction (FinaleAuction);
## beats with an "encounter" run a Larkspur set piece (set_pieces.gd). `morning` = the window's last
## day caught the beat at the hub: the set piece offers to go now or falls back. Returns true when the
## set piece sent the player on to a venue (the hub is being left).
func _play_beat(b: Dictionary, travel: int, morning := false) -> bool:
	# a sale staged here is saved before it and after it, never half way (money gone, nothing bought, and
	# the day marked as played): the app closed in the middle, it starts over
	if b.get("auction", false):
		var held := GameState.begin_scene()
		SD.mark(b)
		await FinaleAuction.run(self, travel, finale_opts)
		GameState.end_scene(held)
		top.refresh()
		return false
	if str(b.get("encounter", "")) != "":
		var held := GameState.begin_scene()
		SD.mark(b)
		var next := await SetPieces.run(self, b, travel, morning, enc_opts)
		GameState.end_scene(held)
		top.refresh()
		if next != "":
			busy = true
			Router.goto(next, {"no_travel": true})
			return true
		return false
	await SD.play(b)
	return false

var enc_opts := {}         # shot scripts

var _quiet_toasts: Array = []
var finale_opts := {}      # shot scripts: {bid_speed, auto_play, auto_cap}

var _standing_news := ""     # rw10 round 2: "The Nest's name grows: +18 (...) · 12 to Talked about"
var _standing_delta := 0
var _lark_news: Array = []   # rw8: "Word from June: ..." lines from the night's holder-chain moves

## Toasts held back while the morning's story scenes play, so nothing lands on a character's face.
## The Larkspur news stays up longer (it's the chase's clock).
func _flush_quiet_toasts() -> void:
	for t in _quiet_toasts:
		Toast.show_toast(str(t[0]), str(t[1]), str(t[2]), 3.5)
		await _pause(0.25).timeout
	_quiet_toasts.clear()
	for l in _lark_news:
		Toast.show_toast(str(l), "story", "speech", 7.0)
		await _pause(0.25).timeout
	_lark_news.clear()

func _go_place(key: String) -> void:
	if busy or VN.active:
		return
	var b := SD.arrival_beat(key)
	if not b.is_empty():
		busy = true
		await SD.play(b)
	busy = true
	Router.goto(key)

## Little van trundles along a curve from the mall to the pin.
func _drive_to(key: String) -> void:
	var a := van_pos
	var bpos := HV.pin_screen(key) + Vector2(0, 18)
	var mid := (a + bpos) * 0.5 + (bpos - a).orthogonal().normalized() * 40.0
	PSfx.play("whoosh", 0.7, -10.0)
	var tw := create_tween()
	tw.tween_method(func(t: float):
		var p := a.lerp(mid, t).lerp(mid.lerp(bpos, t), t)
		van.scale.x = -1.0 if bpos.x < a.x else 1.0
		van_pos = p
		van.position = p - van.pivot_offset, 0.0, 1.0, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	await _pause(0.15).timeout

func _on_end_day() -> void:
	if busy or VN.active:
		return
	busy = true
	# rw11 round 2: the town's day was put off this morning (a tier scene played): it happens now
	if FD.due_event() != "":
		await FD.present_day(FD.due_event())
		_refresh_all()
	var left := GameState.minutes_left_today()
	# rw22: rent night and the till is short: say so before the day's thrown away (the lease ends if it can't cover it)
	var short := GameState.rent_short_tonight()
	var asked_rent := short > 0 and left > 0
	if asked_rent:
		var minding := bool(GameState.dot_minding.get("on", false))
		var stay: bool = await ConfirmDialog.ask("The till's short of tonight's rent",
			"Rent is [b]%s[/b] at closing and the till holds [b]%s[/b]: [b]%s short[/b]. If it can't cover it, the lease ends and this run is over.\n\nThere are still [b]%s[/b] of today left. %s" % [
				Palette.money_str(GameState.rent_for_week((GameState.day - 1) / 7 + 1)), Palette.money_str(GameState.money), Palette.money_str(short),
				("%d hours" % int(round(left / 60.0))) if left >= 90 else ("%d minutes" % left),
				"Dot's sales until nine still count." if minding else "Open the booth, mark something down or list it on Swapline."],
			"Keep selling", "Lock up anyway", "teal")
		if stay:
			busy = false
			return
	# (rw13: from four, when someone's expecting you for the evening, going early is the point)
	if not asked_rent and left > 240 and Visits.evening_block() != "":
		var hrs := int(round(left / 60.0))
		# say what's actually still open today (the map shows the estate / auction days)
		var open_names: Array = []
		for k in ["thrift", "antique", "estate", "auction"]:
			if GameState.venue_open(k) and not HV.done_today(k) and pins.has(k) and bool(pins[k].open):
				open_names.append(str(HV.VENUES[k].get("name", k)))
		var open_txt := "the booth is waiting"
		if open_names.size() == 1:
			open_txt = "[b]%s[/b] is still open" % open_names[0]
		elif open_names.size() > 1:
			open_txt = "[b]%s[/b] and [b]%s[/b] are still open" % [", ".join(open_names.slice(0, open_names.size() - 1)), open_names[-1]]
		var ok: bool = await ConfirmDialog.ask("Call it a day already?",
			"It's only [b]%s[/b]. There are about [b]%d hours[/b] of daylight left, and %s. Ending now skips the rest of today." % [Palette.time_str(GameState.minute), hrs, open_txt],
			"Skip to evening", "Keep going", "rose")
		if not ok:
			busy = false
			return
	var r := await EveningSummary.present()
	if r.begins_with("visit:"):
		# rw13: the one evening visit (it ends the day)
		await _night(r.substr(6))
		return
	if r != "sleep":
		busy = false
		return
	await _night()

## One line for the next-morning card: the day's biggest news (story event, rent, sale days).
func morning_headline() -> String:
	var wd := "%s  ·  %s" % [Palette.weekday(GameState.day), SE.week_name()]
	for k in ["auction", "estate", "thrift", "antique", "online"]:
		var ev := GameState.venue_event(k)
		if not ev.is_empty():
			return "%s  ·  %s" % [wd, str(ev.title)]
	var dr := GameState.days_until_rent()
	if dr == 0:
		var w := (GameState.day - 1) / 7 + 1
		var debt := GameState.debt_due(w)
		return "%s  ·  Rent of %s%s due tonight" % [wd, Palette.money_str(GameState.rent_for_week(w)), "" if debt <= 0 else " and Benny's %s" % Palette.money_str(debt)]
	if GameState.venue_open("estate") and GameState.venue_open("auction"):
		return "%s  ·  Estate sale and auction today" % wd
	if GameState.venue_open("estate"):
		return "%s  ·  Estate sale today" % wd
	if GameState.venue_open("auction"):
		return "%s  ·  Storage auction at ten" % wd
	return "%s  ·  Rent in %d days" % [wd, dr]

## "Go to booth" on Dot's ledger card (rw2).
func _dot_go_booth() -> void:
	busy = false
	_refresh_all()
	_go_place("booth")

## visit = a friend you're spending the evening with (rw13): the clock runs on to nine while you're out
## (with Dot, the booth shuts as you leave: she's with you), Dot's ledger first (she locks up as ever),
## then the evening at their spot, then the night as usual.
func _night(visit := "") -> void:
	busy = true
	var held := GameState.begin_scene()   # closed on an evening out: it's still the hour you set off
	if visit != "":
		Visits.set_off(visit)
	if visit != "" and GameState.minute < GameState.DAY_END:
		GameState.advance_time(GameState.DAY_END - GameState.minute)
	# rw2: Dot keeps the booth open until nine, then hands over the day's ledger
	if bool(GameState.dot_minding.get("on", false)):
		GameState.dot_minder().close_day()
		if await DotLedger.present("night") != "":
			_refresh_all()
	if visit != "":
		await Visits.play_evening(visit)
	for b in SD.evening_beats():
		await SD.play(b)
	var n = NightLayer.new()
	n.day_ending = GameState.day
	PModal.root_add(n)
	await n.shown
	GameState.end_scene(held)
	GameState.end_day()
	await n.show_events(GameState.pending_events)
	var f := await Flourish.cover("Day %d" % GameState.day, morning_headline())
	n.queue_free()
	van_pos = HV.pin_screen("mall") + Vector2(-46, 26)
	van.position = van_pos - van.pivot_offset
	van.scale = Vector2.ONE
	_refresh_all()
	await f.reveal()
	await _enter_flow()

func _exit_tree() -> void:
	Toast.set_right_inset(24.0)
