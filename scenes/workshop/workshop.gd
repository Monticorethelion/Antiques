extends Control
## WORKSHOP (P4) — Router key "workshop".
## The bench under the lamp: pick a piece from the drawer, appraise it with loupe / blacklight /
## reference books, clean it, repair it; cleaned & repaired pieces then sit on the bench for real
## game time (GameState.workshop_jobs) before they can go anywhere. Tool upgrades in the corner.
## Router params (optional): {"uid": item uid to put on the bench first}
##
## Repair opens the choice card first (ws_choice.gd: quick fix, better fix or the restorer), then the job.
##
## Dev hooks for screenshot scripts: select(uid), open_game(kind, method) -> overlay, last_overlay,
## open_shop(), wait_job(job)

const WS := preload("res://scenes/workshop/ws_common.gd")
const CHP := preload("res://autoload/chapters.gd")
const Tray := preload("res://scenes/workshop/ws_tray.gd")
const Bench := preload("res://scenes/workshop/ws_bench.gd")
const AppraiseGame := preload("res://scenes/workshop/ws_appraise.gd")
const CleanGame := preload("res://scenes/workshop/ws_clean.gd")
const RepairGame := preload("res://scenes/workshop/ws_repair.gd")
const Fix := preload("res://scenes/workshop/ws_fix.gd")
const ChoiceCard := preload("res://scenes/workshop/ws_choice.gd")
const ResultCard := preload("res://scenes/workshop/ws_result.gd")
const AppraisalCard := preload("res://scenes/workshop/ws_appraisal_card.gd")
const Shop := preload("res://scenes/workshop/ws_shop.gd")
## rw21: masterworks (autoload/riverbank.gd): restored over days, stage by stage (ws_masterwork.gd)
const RB := preload("res://autoload/riverbank.gd")
const MasterworkCard := preload("res://scenes/workshop/ws_masterwork.gd")

const STAGE_C := Vector2(609, 300)
const STAGE_PX := 300.0
const BENCH_Y := 462.0

var sel_uid := ""
var bg: RoomArt
## Holds the piece on show: it stays on the painted bench top on every screen shape.
var spot: Control
var stage: Control
var art: TextureRect
var stage_fx: Control
var top_bar: TopBar
var tray
var bench
var info: PaperPanel
var info_box: VBoxContainer
var info_scroll: ScrollContainer
var info_foot: VBoxContainer
var info_uid := ""
## The width of a line on the card, with room for its scroll bar.
const INFO_W := 258.0
var btn_appraise: BrassButton
var btn_clean: BrassButton
var btn_repair: BrassButton
var btn_tools: BrassButton
var overlay_host: Control
var last_overlay: Control = null
var busy := false
var _pending_toasts: Array = []   # "ready" news that arrived while a card or minigame was up
var _t := 0.0
var _art_bounds := Rect2(0.2, 0.2, 0.6, 0.6)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	WS.tools()
	bg = RoomArt.make("res://art/backgrounds/workshop.svg")
	bg.off_top = 0.5
	add_child(bg)
	spot = Control.new()
	spot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spot.size = ScreenFit.BASE
	add_child(spot)
	_place_spot()
	resized.connect(_place_spot)
	stage = Control.new()
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.draw.connect(_draw_stage)
	spot.add_child(stage)
	art = TextureRect.new()
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.size = Vector2(STAGE_PX, STAGE_PX)
	art.pivot_offset = Vector2(STAGE_PX * 0.5, STAGE_PX)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spot.add_child(art)
	stage_fx = Control.new()
	stage_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage_fx.draw.connect(_draw_stage_fx)
	spot.add_child(stage_fx)
	_build_actions()
	_build_bench()
	_build_info()
	tray = Tray.new()
	tray.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	tray.offset_top = -114
	tray.picked.connect(_on_pick)
	add_child(tray)
	overlay_host = Control.new()
	overlay_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay_host)
	top_bar = TopBar.new()
	top_bar.title = ""
	top_bar.show_back = true
	top_bar.back_pressed.connect(_leave)
	add_child(top_bar)
	GameState.job_finished.connect(_on_job_finished)
	GameState.time_changed.connect(_on_time)
	GameState.inventory_changed.connect(_on_inventory)
	# pick something to show
	var p: Dictionary = Router.params if Router.current_key == "workshop" else {}
	var want := str(p.get("uid", ""))
	if want == "" or GameState.get_item(want).is_empty():
		want = _default_pick()
	_refresh_tray()
	select(want, false)
	_announce_finished_while_away()
	_intro.call_deferred()

func _exit_tree() -> void:
	if GameState.job_finished.is_connected(_on_job_finished):
		GameState.job_finished.disconnect(_on_job_finished)
	if GameState.time_changed.is_connected(_on_time):
		GameState.time_changed.disconnect(_on_time)
	if GameState.inventory_changed.is_connected(_on_inventory):
		GameState.inventory_changed.disconnect(_on_inventory)

func _process(delta: float) -> void:
	_t = PatinaSettings.loop_time(_t + delta)
	stage_fx.queue_redraw()

func _place_spot() -> void:
	var r := ScreenFit.room(get_viewport_rect().size, bg.off_top)
	var at := Vector2(STAGE_C.x, BENCH_Y)
	spot.position = (r.position + at * r.size.x / ScreenFit.BASE.x - at).round()

# =============================================================================================
# Layout
# =============================================================================================
func _build_actions() -> void:
	var row := HBoxContainer.new()
	row.position = Vector2(290, 514)
	row.size = Vector2(640, 72)
	row.add_theme_constant_override("separation", 14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(row)
	ScreenFit.to_bottom(row)
	ScreenFit.to_middle(row)
	# midway between the bench and the info card, which a camera cutout pushes inward
	ScreenFit.to_between(row)
	var bw := 202.0 - ScreenFit.squeeze(3, 40)
	btn_appraise = BrassButton.make("Appraise", "plum", bw, 68)
	btn_appraise.icon_name = "search"
	btn_appraise.pressed.connect(func(): open_game("appraise"))
	row.add_child(btn_appraise)
	btn_clean = BrassButton.make("Clean", "teal", bw, 68)
	btn_clean.icon_name = "sparkle"
	btn_clean.pressed.connect(func(): open_game("clean"))
	row.add_child(btn_clean)
	btn_repair = BrassButton.make("Repair", "rose", bw, 68)
	btn_repair.icon_name = "plus"
	btn_repair.pressed.connect(func(): open_game("repair"))
	row.add_child(btn_repair)

func _build_bench() -> void:
	bench = Bench.new()
	bench.position = Vector2(12, 98)
	bench.size = Vector2(252, 418)
	bench.job_tapped.connect(_on_job_tapped)
	bench.locked_tapped.connect(open_shop)
	bench.empty_tapped.connect(func(): WS.toast("Clean or repair something and it'll sit here while it sets.", "info", "info"))
	add_child(bench)
	ScreenFit.to_bottom(bench)
	ScreenFit.to_left(bench)
	btn_tools = BrassButton.make("Tools & Upgrades", "wood", 252, 66)
	btn_tools.icon_name = "gear"
	btn_tools.font_size = 19
	btn_tools.position = Vector2(12, 528)
	btn_tools.pressed.connect(open_shop)
	add_child(btn_tools)
	ScreenFit.to_bottom(btn_tools)
	ScreenFit.to_left(btn_tools)

func _build_info() -> void:
	info = PaperPanel.new()
	info.look = "card"
	info.padding = 18
	info.seed = 3
	info.position = Vector2(958, 98)
	info.custom_minimum_size = Vector2(310, 496)
	info.size = Vector2(310, 496)
	info.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(info)
	ScreenFit.to_bottom(info)
	ScreenFit.to_right(info)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	info.add_child(col)
	# a piece with a lot to say scrolls inside the card (it never runs down behind the drawer), and what to
	# do next stays put at its foot
	info_scroll = ScrollContainer.new()
	info_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	info_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(info_scroll)
	info_box = VBoxContainer.new()
	info_box.add_theme_constant_override("separation", 4)
	info_box.mouse_filter = Control.MOUSE_FILTER_PASS
	info_box.child_entered_tree.connect(func(c: Node):
		if c is Control:
			c.mouse_filter = Control.MOUSE_FILTER_PASS)
	info_scroll.add_child(info_box)
	preload("res://ui/scroll_fade.gd").on(info_scroll)
	info_foot = VBoxContainer.new()
	col.add_child(info_foot)

func _refresh_info() -> void:
	for c in info_box.get_children() + info_foot.get_children():
		c.queue_free()
	if info_uid != sel_uid:
		info_uid = sel_uid
		info_scroll.scroll_vertical = 0
	var inst := GameState.get_item(sel_uid)
	if inst.is_empty():
		var l := Palette.label("Nothing on the bench", Palette.font_title_bold, 24, Palette.INK)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = INFO_W
		info_box.add_child(l)
		var t := _hand("Pick something from the drawer below to work on.", 21)
		info_box.add_child(t)
		return
	var def := ItemDB.get_def(str(inst.id))
	var nm := Palette.label(ItemDB.display_name(inst), Palette.font_title_bold, 23, Palette.INK)
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nm.custom_minimum_size.x = INFO_W
	nm.max_lines_visible = 2
	info_box.add_child(nm)
	var meta := Palette.label("%s · %s" % [ItemDB.category_label(str(def.get("category", ""))), str(def.get("era", ""))], Palette.font_ui_bold, 16, Palette.INK_SOFT)
	info_box.add_child(meta)
	if ItemDB.styles_text(str(inst.id)) != "":
		var sty := Palette.label("Style: " + ItemDB.styles_text(str(inst.id)), Palette.font_ui_semibold, 16, Palette.TEAL.darkened(0.15))
		sty.clip_text = true
		sty.custom_minimum_size.x = INFO_W
		info_box.add_child(sty)
	var mk := Palette.label(str(def.get("maker", "")), Palette.font_body_italic, 16, Palette.INK_SOFT)
	mk.clip_text = true
	mk.custom_minimum_size.x = INFO_W
	info_box.add_child(mk)
	var mat := Palette.label("Material: %s%s" % [WS.material_name(inst), " · gilt" if WS.is_gilt(inst) else ""], Palette.font_ui_semibold, 16, Palette.TEAL.darkened(0.15))
	info_box.add_child(mat)
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 4)
	info_box.add_child(sp)
	var cb := WS.stat("Condition", float(inst.condition))
	cb.custom_minimum_size = Vector2(INFO_W, 46)
	info_box.add_child(cb)
	var gb := WS.stat("Grime", float(inst.dirt), true)
	gb.custom_minimum_size = Vector2(INFO_W, 46)
	info_box.add_child(gb)
	# estimate box
	var eb := PaperPanel.new()
	eb.look = "plain"
	eb.padding = 12
	eb.seed = 11
	eb.paper_color = Palette.MANILA
	var ev := VBoxContainer.new()
	ev.add_theme_constant_override("separation", 0)
	eb.add_child(ev)
	ev.add_child(Palette.label("ESTIMATE", Palette.font_ui_black, 16, Palette.INK_SOFT))
	if bool(inst.get("appraised", false)):
		var e := Palette.label(WS.shown_value(inst), Palette.font_title_black, 28, Palette.ink(Palette.MONEY))
		ev.add_child(e)
		if bool(inst.get("repro_known", false)):
			ev.add_child(Palette.label("Reproduction: priced as one", Palette.font_ui_black, 16, Palette.ink(Palette.DANGER)))
	else:
		ev.add_child(Palette.label("Not appraised", Palette.font_title_bold, 24, Palette.INK_SOFT))
		ev.add_child(Palette.label("Have a proper look first.", Palette.font_hand, 19, Palette.INK_SOFT))
	info_box.add_child(eb)
	var paid := int(inst.get("paid", 0))
	var bits := PackedStringArray()
	if paid > 0:
		bits.append("Paid %s" % Palette.money_str(paid))
	if bool(inst.get("repaired", false)) and not GameState.is_keepsake(inst):
		# rw16 round 2: a keepsake comes as it was given (nothing was mended), so no "Repaired"
		bits.append("Repaired")
	if load("res://scenes/booth/booth_logic.gd").slot_of(sel_uid) >= 0:
		bits.append("On a booth shelf (comes down while it's on the bench)")
	elif load("res://scenes/booth/booth_logic.gd").is_listed(sel_uid):
		bits.append("Listed on Swapline (comes off while it's on the bench)")
	if not bits.is_empty():
		var bl := Palette.label("  ·  ".join(bits), Palette.font_ui_bold, 16, Palette.INK_SOFT)
		bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bl.custom_minimum_size.x = INFO_W
		info_box.add_child(bl)
	# (rw21 r2: a masterwork's time is its stages', on the Restore card: no clean / repair estimate)
	if WS.job_for(sel_uid).is_empty() and not RB.is_mw(inst):
		var th := WS.time_hint(inst)
		if th != "":
			var tl0 := Palette.label(th, Palette.font_ui_bold, 16, Palette.TEAL.darkened(0.15))
			tl0.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			tl0.custom_minimum_size.x = INFO_W
			info_box.add_child(tl0)
	var tf: Array = inst.get("tells_found", [])
	if not tf.is_empty():
		var lines := PackedStringArray()
		for i in mini(tf.size(), 2 if load("res://scenes/booth/booth_logic.gd").slot_of(sel_uid) >= 0 else 3):
			lines.append("• " + str(tf[i]))
		var tl := _hand("\n".join(lines), 17)
		tl.add_theme_color_override("default_color", Palette.INK_SOFT)
		info_box.add_child(tl)
	# rw21: a masterwork's progress (and what it is once it's done)
	if RB.is_mw(inst) and RB.mw_done(inst):
		var ml := Palette.label(RB.mw_line(inst), Palette.font_ui_bold, 16, Palette.ink(Palette.ROSE))
		ml.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ml.custom_minimum_size.x = INFO_W
		info_box.add_child(ml)
	info_foot.add_child(_hand(_status_line(inst), 20))

func _status_line(inst: Dictionary) -> String:
	var j := WS.job_for(sel_uid)
	if not j.is_empty():
		return "%s on the bench: %s left." % [WS.kind_label(str(j.kind)), ItemDB.duration_label(WS.remaining(j))]
	if GameState.minutes_left_today() <= 0:
		return "Lamp's off for tonight. Back at it tomorrow."
	# rw21: a masterwork in the making
	if _mw_open(inst):
		return "%s Tap Restore for the next stage." % RB.mw_line(inst)
	# rw15 round 2: a keepsake isn't stock; a friend's object is theirs once it's mended
	if GameState.is_keepsake(inst):
		return "A keepsake. It stays in the office, not on the booth."
	var held := GameState.is_chapter_held(inst)
	var todo := PackedStringArray()
	if not bool(inst.get("appraised", false)):
		todo.append("appraise")
	if int(inst.dirt) > 5:
		todo.append("clean")
	if Fix.worth_mending(inst) and not RB.mw_done(inst):
		todo.append("repair")
	if held:
		var who := Palette.cast_name(CHP.npc_of(str(inst.get("ch_hold", ""))))
		if not bool(inst.get("repaired", false)):
			return "%s's, not for sale. Mend it (repair), then take it back to %s." % [who, who]
		return ("Mended. Take it back to %s." % who) if int(inst.dirt) <= 15 else ("Mended. A clean wouldn't hurt, then take it back to %s." % who)
	if todo.is_empty():
		return "Nothing left to do. It's ready for the booth."
	return "Could use: " + ", ".join(todo) + "."

func _hand(txt: String, size: int) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.custom_minimum_size.x = INFO_W
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_font_override("normal_font", Palette.font_hand)
	r.add_theme_font_size_override("normal_font_size", size)
	r.add_theme_color_override("default_color", Color("#3d3a5c"))
	r.add_theme_constant_override("line_separation", -2)
	r.text = txt
	return r

# =============================================================================================
# Selection & stage
# =============================================================================================
func _default_pick() -> String:
	var best := ""
	var best_score := -1.0
	for it in GameState.inventory:
		if WS.on_bench(str(it.uid)):
			continue
		var s := float(it.get("dirt", 0)) + (100.0 - float(it.get("condition", 100))) + (40.0 if not it.get("appraised", false) else 0.0)
		s += float(ItemDB.get_def(str(it.id)).get("base_value", 0)) * 0.05
		if s > best_score:
			best_score = s
			best = str(it.uid)
	return best

func _sorted_items() -> Array:
	var a: Array = []
	var b: Array = []
	for it in GameState.inventory:
		if WS.on_bench(str(it.uid)):
			b.append(it)
		else:
			a.append(it)
	return a + b

func _refresh_tray() -> void:
	tray.set_items(_sorted_items(), sel_uid)

func select(uid: String, animate := true) -> void:
	sel_uid = uid
	var inst := GameState.get_item(uid)
	tray.selected_uid = uid
	tray.scroll_to_uid(uid)
	if inst.is_empty():
		art.texture = null
		art.material = null
	else:
		art.texture = ItemDB.art(str(inst.id))
		ItemDB.apply_look(art, inst)
		_art_bounds = WS.bounds(WS.alpha_image(str(inst.id)))
		# sit the piece's base on the bench top
		var bottom_uv := _art_bounds.end.y
		art.position = Vector2(STAGE_C.x - STAGE_PX * 0.5, BENCH_Y - STAGE_PX * bottom_uv + 4)
		art.pivot_offset = Vector2(STAGE_PX * 0.5, STAGE_PX * bottom_uv)
		art.modulate = Color(1, 1, 1) if not WS.on_bench(uid) else Color(0.86, 0.84, 0.82)
		if animate:
			art.scale = Vector2(0.6, 0.6)
			art.modulate.a = 0.0
			var tw := create_tween().set_parallel(true)
			tw.tween_property(art, "scale", Vector2.ONE, 0.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(art, "modulate:a", 1.0, 0.15)
			PSfx.play("pop", 1.0, -8.0)
	_refresh_info()
	_refresh_buttons()
	stage.queue_redraw()

func _refresh_buttons() -> void:
	var inst := GameState.get_item(sel_uid)
	var has := not inst.is_empty()
	var free := has and not WS.on_bench(sel_uid)
	var day_ok := GameState.minutes_left_today() > 0
	btn_appraise.text = "Re-appraise" if has and bool(inst.get("appraised", false)) else "Appraise"
	# rw21: a masterwork in the making is restored, stage by stage, not repaired
	btn_repair.text = "Restore" if has and _mw_open(inst) else "Repair"
	for b in [btn_appraise, btn_clean, btn_repair]:
		b.modulate = Color(1, 1, 1, 1)
	if not has or not free or not day_ok:
		for b in [btn_appraise, btn_clean, btn_repair]:
			b.modulate = Color(1, 1, 1, 0.55)
		return
	if int(inst.dirt) <= 3 or _mw_open(inst):
		btn_clean.modulate = Color(1, 1, 1, 0.55)
	if (int(inst.condition) >= 95 and not _mw_open(inst)) or RB.mw_done(inst):
		btn_repair.modulate = Color(1, 1, 1, 0.55)
	if WS.free_slots() <= 0:
		btn_clean.modulate = Color(1, 1, 1, 0.55)
		btn_repair.modulate = Color(1, 1, 1, 0.55)

func _draw_stage() -> void:
	# warm pool of lamplight on the bench and a soft contact shadow under the piece
	Palette.draw_glow(stage, Vector2(STAGE_C.x - 40, BENCH_Y - 70), 330, Color(Palette.GLOW, 0.11), 10)
	var inst := GameState.get_item(sel_uid)
	if inst.is_empty():
		var f: Font = Palette.font_hand
		var tt := "Pick something from the drawer"
		var w := f.get_string_size(tt, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
		stage.draw_string(f, Vector2(STAGE_C.x - w * 0.5, BENCH_Y - 60), tt, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(Palette.PAPER, 0.85))
		return
	var cx := art.position.x + STAGE_PX * _art_bounds.get_center().x
	var wid := STAGE_PX * _art_bounds.size.x * 0.56
	var pts := PackedVector2Array()
	for i in 28:
		var a := i * TAU / 28.0
		pts.append(Vector2(cx + cos(a) * wid, BENCH_Y + 2 + sin(a) * 9))
	stage.draw_colored_polygon(pts, Color(0.12, 0.07, 0.03, 0.32))

func _draw_stage_fx() -> void:
	var j := WS.job_for(sel_uid)
	if j.is_empty() or GameState.get_item(sel_uid).is_empty():
		return
	# a hanging "curing" tag on the piece
	var c := Vector2(STAGE_C.x + 130, BENCH_Y - 150)
	var sway := sin(_t * 1.6) * 0.05
	stage_fx.draw_set_transform(c + Vector2(0, -40), sway, Vector2.ONE)
	stage_fx.draw_line(Vector2(0, 0), Vector2(0, 30), Palette.INK, 2)
	var r := Rect2(-70, 30, 140, 74)
	Palette.draw_round_rect(stage_fx, r, 8, Palette.MANILA, Palette.INK, 2)
	stage_fx.draw_circle(Vector2(0, 40), 4, Palette.INK)
	var col := Palette.TEAL if str(j.kind) == "clean" else Palette.ROSE
	var t1 := WS.kind_label(str(j.kind)).to_upper()
	var w := Palette.font_ui_black.get_string_size(t1, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	stage_fx.draw_string(Palette.font_ui_black, Vector2(-w * 0.5, 64), t1, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, col)
	var t2 := ItemDB.duration_label(WS.remaining(j))
	var w2 := Palette.font_hand.get_string_size(t2, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	stage_fx.draw_string(Palette.font_hand, Vector2(-w2 * 0.5, 92), t2, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Palette.INK)
	stage_fx.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

# =============================================================================================
# Actions
# =============================================================================================
func _on_pick(uid: String) -> void:
	if busy:
		return
	if uid == sel_uid:
		return
	select(uid)

## Why an action can't happen right now ("" = it can).
func blocked_reason(kind: String) -> String:
	var inst := GameState.get_item(sel_uid)
	if inst.is_empty():
		return "Pick something from the drawer first."
	if GameState.minutes_left_today() <= 0:
		return "It's past nine. The lamp's off until tomorrow."
	var j := WS.job_for(sel_uid)
	if not j.is_empty():
		return "Still %s on the bench: %s to go." % [WS.kind_label(str(j.kind)).to_lower(), ItemDB.duration_label(WS.remaining(j))]
	if kind == "clean" and _mw_open(inst):
		return "A masterwork: its restoration's first stage washes it. Tap Restore."
	if kind == "repair" and _mw_open(inst):
		return RB.mw_reason(inst)
	# rw21 r2: a finished masterwork isn't patched over again (the finish is the finish: honest stays honest)
	if kind == "repair" and RB.repair_block(inst) != "":
		return RB.repair_block(inst)
	if kind == "clean" and int(inst.dirt) <= 3:
		return "It's already spotless."
	if kind == "repair" and int(inst.condition) >= 95:
		return "Nothing to fix. Leave well alone."
	var strung := kind == "repair" and _strung(inst)
	if strung and not RepairGame.pro_helps(inst):
		return "It's strung as well as your kit allows."
	if kind != "appraise" and WS.free_slots() <= 0 and not (kind == "repair" and _can_sew(inst) and not strung):
		return "Bench is full. Wait, or buy space in Tools."
	return ""

## Beads your kit can't better: only the restorer can.
func _strung(inst: Dictionary) -> bool:
	return WS.is_beads(inst) and Fix.blocked(inst, "restring") != ""

## Sewing and restringing need no room on the bench.
func _can_sew(inst: Dictionary) -> bool:
	var id := Fix.better_for(inst)
	return WS.INSTANT_METHODS.has(id) and Fix.owns(id)

func open_game(kind: String, method := "") -> Control:
	if busy:
		return null
	var why := blocked_reason(kind)
	if why != "":
		PSfx.play("error", 1.0, -8.0)
		WS.toast(why, "info", "info")
		return null
	var inst := GameState.get_item(sel_uid)
	if kind == "repair" and _mw_open(inst):
		_masterwork(inst)
		return null
	if kind == "repair" and method == "" and (not WS.is_beads(inst) or _strung(inst)):
		_choose_fix(inst)
		return null
	busy = true
	WS.clear_toasts()
	var g: Control
	match kind:
		"appraise":
			g = AppraiseGame.new()
		"clean":
			g = CleanGame.new()
		_:
			g = RepairGame.new()
			g.method = method
			g.howto_asked.connect(func():
				g.set_process(false)   # (the epoxy doesn't set while you read)
				await _howto(g.method)
				if is_instance_valid(g):
					g.set_process(true))
	g.setup(inst)
	overlay_host.add_child(g)
	last_overlay = g
	g.done.connect(_on_game_done.bind(kind), CONNECT_ONE_SHOT)
	var how := kind if kind != "repair" else str(g.method)
	if kind != "repair":   # (a repair has its own "How it works" button on the rail)
		g.howto_asked.connect(_howto.bind(how))
	g.btn_help.visible = kind != "repair" and HOWTO.has(how)
	_first_time_howto(how)
	return g

## Which way to mend it: the card, then the job it names (or the restorer).
func _choose_fix(inst: Dictionary) -> void:
	busy = true
	var uid := str(inst.uid)
	if not GameState.flag("ws_fix_intro") and (not _harness_running() or GameState.flag("ws_tut_force")):
		await _fix_intro()
	var pick := str(await ChoiceCard.choose(inst))
	busy = false
	_refresh_info()
	if pick == "" or uid != sel_uid or not is_inside_tree():
		return
	if pick == "pro":
		busy = true
		var r: Dictionary = await RepairGame.pro_offer(inst)
		if r.is_empty():
			busy = false
		else:
			_on_game_done(r, "repair")
		return
	open_game("repair", pick)

## Dot explains the two ways to mend, once, before the first card.
func _fix_intro() -> void:
	GameState.set_flag("ws_fix_intro")
	VN.begin()
	VN.show_char("dot", "neutral", "left")
	await VN.say("dot", "Two ways to mend anything, love. The quick way, and the way Rosalind did it.", "neutral")
	await VN.say("dot", "Quick is ten minutes and a bit of tape. It holds, it sells, and nobody frames it. You can't get it wrong.", "smile")
	await VN.say("dot", "The better way takes the right tools, a steady hand and a good half hour. You can botch it. But do it well and folks pay like it never broke.", "thinking")
	await VN.say("dot", "The tools come one trade at a time, so start with whatever you sell most of. And if you're short on time? Quick's no sin.", "smile")
	await VN.finish()

## Tracker #13 / #20: the first time you try each kind of job, a short how-to card explains it
## before you start (the job waits underneath). Each card shows by itself once per save; the "?" on the note
## brings it back.
const HOWTO := {
	"appraise": ["How to appraise", "1. Drag the loupe slowly across the piece.\n2. Hold it still where something glints: that's a tell (a mark, wear, a repair).\n3. More tells, a tighter estimate. The UV torch and reference books help once you own them."],
	"clean": ["How to clean", "1. Pick a cleaner on the left. How well it works depends on the material.\n2. Scrub back and forth over the grime with your finger.\n3. The wrong cleaner can do damage: if you get a warning, switch."],
	"iron": ["How to iron on a patch", "1. Drag the patch over the split and let go.\n2. Press and hold the iron on it.\n3. Lift when the heat gauge is in the green. Too long scorches it."],
	"wax": ["How to wax a gouge", "1. Rub the wax stick back and forth over a gouge.\n2. Stay on the gouge: off it, the wax only smears.\n3. When the ring closes, it's full. Do the other one."],
	"rub": ["How to wipe over metal", "1. The treated cloth dries out as you rub.\n2. Wipe the whole piece once, edge to edge.\n3. Going back over the same place wastes the cloth."],
	"tissue": ["How to mend with tissue", "1. Drag each strip of tissue onto the glowing stretch of the tear.\n2. Brush paste along the tear from the green dot, staying in the middle.\n3. Hold to press the page flat. Let go in the green."],
	"epoxy": ["How to epoxy a break", "1. Fit each piece as true as you can. Epoxy shows every slip.\n2. Rub off the beads that squeeze out, before they set. The clock starts with your first wipe.\n3. Paint along the seam from the green dot, staying on the line."],
	"glue": ["How to glue a break", "1. Drag a loose shard to the gap it came from.\n2. Your hand wobbles a little: let go when the edges sit true.\n3. Then it cures on the bench for a while."],
	"fill": ["How to fill & sand", "1. Press and hold on a gouge to pack in filler.\n2. Let go when the gauge is in the green band.\n3. Then sand along the grain with long, even strokes."],
	"polish": ["How to polish", "1. Rub slow, even circles over the dark tarnish.\n2. Going too fast leaves swirl marks.\n3. Keep going until the metal shines through."],
	"mend": ["How to mend a tear", "1. Start at the green dot.\n2. Drag along the tear to lay the tape, staying on the line.\n3. Then it's pressed under weights on the bench."],
	"stitch": ["How to stitch", "1. Tap anywhere when you're ready: nothing starts until you do.\n2. A ring closes on each stitch hole in turn.\n3. Tap the hole as the ring meets it. Sewing needs no bench time."],
	"restring": ["How to re-string", "1. Drag each loose bead back onto the silk, in order.\n2. Hold to pull the knot behind it, and let go when the tension is in the green.\n3. No bench time needed afterwards."],
}

func _howto(key: String) -> void:
	if HOWTO.has(key):
		await ConfirmDialog.ask(str(HOWTO[key][0]), str(HOWTO[key][1]), "Got it", "")

func _first_time_howto(key: String) -> void:
	if not HOWTO.has(key) or GameState.flag("ws_tut_" + key):
		return
	if _harness_running() and not GameState.flag("ws_tut_force"):
		return
	GameState.set_flag("ws_tut_" + key)
	await get_tree().create_timer(0.35, false).timeout   # (not while Settings is open)
	_howto(key)

static func _harness_running() -> bool:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shotscript") or a.begins_with("--testscript"):
			return true
	return false

func _on_game_done(result: Dictionary, kind: String) -> void:
	last_overlay = null
	var inst := GameState.get_item(sel_uid)
	if result.is_empty() or inst.is_empty():
		busy = false
		return
	match kind:
		"appraise":
			await _finish_appraise(inst, result)
		"clean":
			await _finish_clean(inst, result)
		"repair":
			await _finish_repair(inst, result)
	busy = false
	_refresh_tray()
	select(sel_uid, false)
	bench.refresh()
	_flush_pending()

func _flush_pending() -> void:
	if not _pending_toasts.is_empty():
		var msg: String = _pending_toasts[-1] if _pending_toasts.size() == 1 else "%d pieces finished on the bench." % _pending_toasts.size()
		_pending_toasts.clear()
		WS.toast(msg, "good", "check")
		PSfx.play("chime", 1.0, -6.0)

func _finish_appraise(inst: Dictionary, r: Dictionary) -> void:
	var tl := WS.tools()
	var books := int(tl.books) if r.get("used_books", false) else 0
	# GameState.appraisal_skill() = reputation + keen_eye / Dot's protege perks + office decor (magnifier lamp);
	# what you found at the bench (tells, books, loupe, UV) adds on top
	var skill := clampf(GameState.appraisal_skill() + 0.09 * int(r.get("n_found", 0)) + 0.06 * books + 0.04 * int(tl.loupe) + (0.05 if r.get("used_uv", false) else 0.0), 0.0, 0.95)
	var tools_n := mini(3, 1 + (1 if r.get("used_uv", false) else 0) + (1 if books > 0 else 0))
	var fake := not bool(inst.get("authentic", true))
	var res: Dictionary
	if fake and (r.get("caught_fake", false) or inst.get("repro_known", false)):
		inst["repro_known"] = true
		res = ItemDB.appraise(inst, skill, tools_n)
		load("res://scenes/booth/booth_logic.gd").copy_found_out(inst)   # (its tag; the estimate is the bench's)
	elif fake:
		# not caught at the bench: it gets written up as the real thing — that's the risk
		inst["authentic"] = true
		res = ItemDB.appraise(inst, skill, tools_n)
		inst["authentic"] = false
		res["repro_detected"] = false
	else:
		res = ItemDB.appraise(inst, skill, tools_n)
	# (rw21 r2: a masterwork's time is its stages', on the Restore card: no clean / repair estimate)
	if WS.job_for(sel_uid).is_empty() and not RB.is_mw(inst):
		var th := WS.time_hint(inst)
		if th != "":
			var tl0 := Palette.label(th, Palette.font_ui_bold, 16, Palette.TEAL.darkened(0.15))
			tl0.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			tl0.custom_minimum_size.x = INFO_W
			info_box.add_child(tl0)
	var tf: Array = inst.get("tells_found", [])
	for s in r.get("found", []):
		if not tf.has(s):
			tf.append(s)
	inst["tells_found"] = tf
	ItemDB.record_price(str(inst.id), int((int(res.low) + int(res.high)) / 2), "workshop")
	GameState.advance_time(int(r.get("minutes", 15)))
	GameState.inventory_changed.emit()
	select(sel_uid, false)
	await AppraisalCard.show_card(inst, res, r)
	await _dot_comment(inst, res)

func _dot_comment(inst: Dictionary, res: Dictionary) -> void:
	if VN.active:
		return
	var line := ""
	var expr := "smile"
	var hi := int(res.get("high", 0))
	if res.get("repro_detected", false):
		line = "Hm. That's a copy, love. Better we find out at this bench than a customer finds out at the till."
		expr = "worried"
	elif hi >= 300:
		line = "Now *that* is a proper find. Keep it out of Vivian's sight until it's priced."
		expr = "surprised"
	elif hi < 20:
		line = "Some things are worth what they're worth. Price it to move and don't fall in love with it."
		expr = "neutral"
	elif int(inst.dirt) > 40:
		line = "Not bad at all. Get that grime off and it'll earn its shelf space."
		expr = "smile"
	else:
		line = "Good honest piece. Rosalind would've put it front and centre."
		expr = "smile"
	VN.begin()
	VN.show_char("dot", expr, "left")
	await VN.say("dot", line, expr)
	await VN.finish()

func _finish_clean(inst: Dictionary, r: Dictionary) -> void:
	var before := inst.duplicate(true)
	var mv0 := ItemDB.market_value(inst)
	var mins := WS.bench_minutes(inst, "clean")
	inst["dirt"] = int(r.get("dirt_new", inst.dirt))
	inst["condition"] = maxi(1, int(inst.condition) - int(r.get("damage", 0)))
	inst["cleaned"] = true
	WS.rescale_estimate(inst, mv0)
	var mv1 := ItemDB.market_value(inst)
	GameState.advance_time(15)
	r["off_booth"] = _pull_from_booth(str(inst.uid))
	WS.add_job(inst, "clean", mins)
	mins = GameState.bench_time(inst, mins)
	GameState.inventory_changed.emit()
	_refresh_info()
	await ResultCard.show_result(before, inst.duplicate(true), r, mins, mv0, mv1)
	_tween_look(before, inst)
	WS.toast("%s is drying on the bench (%s)." % [ItemDB.display_name(inst), ItemDB.duration_label(mins)], "info", "clock")

func _finish_repair(inst: Dictionary, r: Dictionary) -> void:
	var before := inst.duplicate(true)
	var mv0 := ItemDB.market_value(inst)
	var id := str(r.get("method", ""))
	var pro := bool(r.get("pro", false))
	var mins := int(r.get("minutes", 2880)) if pro else Fix.bench_minutes(inst, id)
	# tracker #30: thread and silk need no cure time, so sewing and restringing are ready at once
	var instant := WS.repair_is_instant(r)
	if instant:
		mins = 0
	inst["condition"] = clampi(int(r.get("cond_new", inst.condition)), 1, 100)
	inst["repaired"] = true
	inst["repair_quality"] = snappedf(float(r.get("quality", 0.0)) if pro else Fix.recorded_quality(id, float(r.get("quality", 0.0))), 0.01)
	if not pro and not bool(r.get("botched", false)):
		Fix.log_done(inst, id)
	# rw15 round 2: how it was mended (a friend's chapter can tell: the restorer's job, or a botch)
	inst["repair_pro"] = bool(r.get("pro", false))
	inst["repair_botched"] = bool(r.get("botched", false))
	WS.rescale_estimate(inst, mv0)
	var mv1 := ItemDB.market_value(inst)
	GameState.advance_time(20 if pro else Fix.work_minutes(id))
	r["off_booth"] = _pull_from_booth(str(inst.uid))
	if not instant:
		WS.add_job(inst, "repair", mins)
		mins = GameState.bench_time(inst, mins)
	GameState.inventory_changed.emit()
	_refresh_info()
	await ResultCard.show_result(before, inst.duplicate(true), r, mins, mv0, mv1)
	_tween_look(before, inst)
	if r.get("botched", false):
		WS.toast("That repair will show. Lesson learned.", "bad")
	elif instant:
		WS.toast("%s is mended and ready to sell." % ItemDB.display_name(inst), "good", "check")
	else:
		WS.toast("%s is curing on the bench (%s)." % [ItemDB.display_name(inst), ItemDB.duration_label(mins)], "info", "clock")

## A piece can't sit on a booth shelf and on the bench at once: working on it takes it off the shelf.
func _pull_from_booth(uid: String) -> bool:
	var hit: bool = GameState.stacks().remove(uid) >= 0
	# ...and off Swapline: a listing can't sell a piece that's curing on the bench
	for l in GameState.listings:
		if str(l.get("uid", "")) == uid and not bool(l.get("sold", false)) and not bool(l.get("closed", false)):
			l["closed"] = true
			hit = true
	# rw3: it's come down today: start its rest now (stock_age.gd), not at the next clock tick
	GameState.dot_minder().stamp_shelf(GameState.day)
	return hit

## Fade the bench art from the old look to the new one.
func _tween_look(before: Dictionary, after: Dictionary) -> void:
	select(sel_uid, false)
	var m: ShaderMaterial = art.material
	if m == null:
		return
	var L0 := ItemDB.art_layers(before)
	var L1 := ItemDB.art_layers(after)
	m.set_shader_parameter("dirt", L0.dirt)
	m.set_shader_parameter("wear", L0.wear)
	var tw := create_tween().set_parallel(true)
	tw.tween_method(func(x): m.set_shader_parameter("dirt", x), L0.dirt, L1.dirt, 0.8)
	tw.tween_method(func(x): m.set_shader_parameter("wear", x), L0.wear, L1.wear, 0.8)

# =============================================================================================
# Bench jobs & time
# =============================================================================================
func _on_job_tapped(job: Dictionary) -> void:
	if busy:
		return
	select(str(job.uid))
	await wait_job(job)

func wait_job(job: Dictionary) -> void:
	var rem := WS.remaining(job)
	if rem <= 0:
		GameState.advance_time(0)
		return
	var left := GameState.minutes_left_today()
	var nm := ItemDB.display_name(GameState.get_item(str(job.uid)))
	if rem > left or rem > 240:
		WS.toast("Can't rush it. %s." % WS.ready_label(job), "info", "clock")
		return
	busy = true
	var ok := await ConfirmDialog.ask("Work through it?", "Tidy the bench, sort screws and sweep up while [b]%s[/b] finishes.\nThe clock moves on [b]%s[/b]." % [nm, ItemDB.duration_label(rem)], "Wait %s" % ItemDB.duration_label(rem), "Not now", "teal")
	busy = false
	if ok:
		PSfx.play("whoosh", 0.8, -8.0)
		GameState.advance_time(rem)

## rw21: a masterwork with a stage still to do
static func _mw_open(inst: Dictionary) -> bool:
	return not inst.is_empty() and RB.is_mw(inst) and not RB.mw_done(inst)

## rw21: the Restore button on a masterwork: the next stage's card, then onto the bench.
func _masterwork(inst: Dictionary) -> void:
	busy = true
	# r2: nothing over the card's title while it's up (a stage that comes off the bench meanwhile waits)
	WS.clear_toasts()
	var k: String = await MasterworkCard.open(inst)
	busy = false
	if k == "":
		_flush_pending()
		return
	var stage_t := RB.stage_title(inst)
	var r := RB.mw_start(inst, k)
	if not bool(r.ok):
		WS.toast(str(r.why), "info", "info")
		return
	PSfx.play("chime", 0.9, -8.0)
	_pending_toasts.clear()
	WS.toast("%s: %s. On the bench for %s." % [RB._name(inst), stage_t.to_lower(), ItemDB.duration_label(GameState.bench_time(inst, int(r.job.minutes)))], "good", "check")
	bench.refresh()
	_refresh_tray()
	select(sel_uid, false)

func _on_job_finished(job: Dictionary) -> void:
	var inst := GameState.get_item(str(job.get("uid", "")))
	WS.forget_log(str(job.get("uid", "")))
	if inst.is_empty():
		return
	var msg := "%s is ready: off the bench!" % ItemDB.display_name(inst)
	# rw21 r2: a masterwork's stage: which one's done and what's next (it isn't "ready" till the last)
	if str(job.get("kind", "")) == "masterwork" and RB.is_mw(inst):
		msg = RB.stage_news(inst)
	if busy:
		_pending_toasts.append(msg)
	else:
		WS.toast(msg, "good", "check")
		PSfx.play("chime", 1.0, -6.0)
	call_deferred("_after_jobs_changed")

func _after_jobs_changed() -> void:
	bench.refresh()
	_refresh_tray()
	select(sel_uid, false)

func _announce_finished_while_away() -> void:
	var names: Array = []
	for e in WS.pop_finished_log():
		var inst := GameState.get_item(str(e.get("uid", "")))
		if not inst.is_empty():
			names.append(ItemDB.display_name(inst))
	if names.size() == 1:
		WS.toast("While you were out: %s finished on the bench." % names[0], "good", "check")
	elif names.size() > 1:
		WS.toast("While you were out: %d pieces finished on the bench." % names.size(), "good", "check")

func _on_time(_d: int, _m: int) -> void:
	bench.queue_redraw()
	_refresh_buttons()
	if not busy:
		_refresh_info()

func _on_inventory() -> void:
	if busy:
		return
	_refresh_tray()
	if GameState.get_item(sel_uid).is_empty():
		select(_default_pick(), false)

func open_shop() -> void:
	if busy:
		return
	busy = true
	var n: int = await Shop.open()
	busy = false
	if n > 0:
		bench.refresh()
		_refresh_buttons()

func _leave() -> void:
	if last_overlay and is_instance_valid(last_overlay):
		last_overlay.cancel()   # a piece in your hands: Back puts it down, like the button on the note
		return
	if busy:
		return
	Router.goto("hub")

func _intro() -> void:
	if GameState.flag("ws_intro_done") or VN.active:
		return
	GameState.set_flag("ws_intro_done")
	busy = true
	VN.begin()
	VN.show_char("dot", "smile", "left")
	await VN.say("dot", "Rosalind's bench. She'd have your hide for leaving a ring on it, so use a coaster.", "smile")
	VN.show_char("dot", "neutral", "left")
	await VN.say("dot", "Look before you scrub, scrub before you glue, and give everything time to set. The bench does half the work if you let it.", "neutral")
	await VN.finish()
	busy = false
