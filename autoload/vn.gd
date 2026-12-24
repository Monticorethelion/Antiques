extends CanvasLayer
## Visual novel runner. API contract in DESIGN.md §2.3. Owner: P1.
##
##   await VN.play("ch1_intro")                 # runs res://data/story/ch1_intro.vn from the top (or a label)
##   await VN.say("dot", "Mind the step.", "smile")
##   var i: int = await VN.ask("Take the deal?", ["Yes", "No"], "june")
##   VN.show_char("benny", "laugh", "right"); VN.hide_char("benny"); VN.set_bg("mall_interior")
##   VN.close()                                 # tear down an overlay opened by say()/ask()/show_char()
##
## Stage directions (also usable as .vn commands, see vn/vn_parser.gd):
##   show vivian smile center close   # depth: close (steps toward camera) | far | normal
##   shake dot [1.0]  /  shake screen [0.5]      VN.shake("dot", 1.0)
##   hop benny [1.0]                             VN.hop("benny")
##   lean vivian [1.0] [hold_s]  (negative = recoil)   VN.lean("vivian", 1.0, 1.2)
##   zoom 1.12 vivian  /  zoom 1                  VN.zoom(1.12, "vivian")
## Expression changes react on their own: laugh -> hop, surprised -> pop + shake, annoyed / worried -> lean back.
## Focus: the speaker is full value with a cast-colour back-glow; listeners drop ~22% darker, warm,
## slightly desaturated, scale 0.95 and step back.
##
## The overlay opens itself when needed and closes after play() ends, or a couple of frames after
## the last say()/ask() when used from gameplay code (so consecutive awaited lines don't flicker).

signal line_shown(speaker: String, text: String)
signal finished(script_id: String)
signal hook(name: String, args: Array)
signal sfx_requested(name: String)
signal choice_made(index: int, text: String)
signal _advance_req()

## Nominal stage positions. They set the left-to-right *order* of characters; the actual x is
## re-laid out by head-count (see _layout_fracs) so busts never pile into one clump.
const POSITIONS := {"farleft": 0.14, "left": 0.3, "center": 0.5, "right": 0.7, "farright": 0.86}
## Bust scale by number of characters on stage (crowded scenes shrink a touch to stay apart).
const CROWD_SCALE := [1.0, 1.0, 1.0, 0.92, 0.84, 0.78]
## Dialogue box geometry at 1280x720 (paper is BOX_H - VNDialogueBox.PAPER_TOP tall).
const BOX_H := VNDialogueBox.BASE_H
const BOX_MARGIN_X := 118.0
## How far the head-and-chest box (PersonArt.BUST) tucks under the top of the dialogue paper.
const BUST_TUCK := 50.0

var active := false
var auto_mode := false
var skip_mode := false
var ui_hidden := false
var history: Array = []          # [{who, name, color, text}] or {choice:true, text}
var current_script := ""

var _root: Control
var _bg: VNBackground
var _scrim: VNStageScrim
var _floor: VNStageFloor
## "Camera": holds the background and the busts so `zoom` can punch in and `shake screen` can rattle.
var _cam: Control
var _cam_shake := 0.0
var _cam_t := 0.0
var zoom_level := 1.0
var _zoom_id := ""
var _chars_layer: Control
var _box: VNDialogueBox
var _tabs: HBoxContainer      # == _box.quick_bar
var _tab_auto: VNTab
var _tab_skip: VNTab
var _choice: VNChoiceMenu
var _history_panel: VNHistory
var _hidden_cover: Control
var _hidden_hint: Control
var _chars: Dictionary = {}
var _cache: Dictionary = {}
var _state := 0                  # 0 idle, 1 typing, 2 waiting
var _wait_t := 0.0
var _cmd_serial := 0
var _depth := 0                  # >0 while play() is running
var _box_shown := false
var _modal := false
var _join := 0
## true while choice cards are docked on the right: busts re-lay into the left half (see _relayout).
var _aside := false
## Bust x-fractions are squeezed into this range while choices are up, and scaled by ASIDE_SCALE.
const ASIDE_RANGE := Vector2(0.02, 0.56)
const ASIDE_SCALE := 0.92

func _ready() -> void:
	layer = 50
	_root = Control.new()
	_root.name = "Stage"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.gui_input.connect(_on_stage_input)
	_root.visible = false
	add_child(_root)
	_scrim = VNStageScrim.new()
	_root.add_child(_scrim)
	_cam = Control.new()
	_cam.name = "Camera"
	_cam.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cam.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_cam)
	_bg = VNBackground.new()
	_cam.add_child(_bg)
	_floor = VNStageFloor.new()
	_floor.portraits = func(): return _stage_order()
	_cam.add_child(_floor)
	_chars_layer = Control.new()
	_chars_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_chars_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cam.add_child(_chars_layer)
	_choice = VNChoiceMenu.new()
	_choice.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_choice)
	_choice.chosen.connect(func(i): _on_choice(i))

	_box = VNDialogueBox.new()
	_box.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_box.offset_left = BOX_MARGIN_X
	_box.offset_right = -BOX_MARGIN_X
	_box.offset_top = -BOX_H - 10
	_box.offset_bottom = -10
	_box.modulate.a = 0.0
	_root.add_child(_box)
	_box.typing_finished.connect(_on_typing_done)
	_box.extra_changed.connect(_on_box_extra)

	# icon-only quick menu, pinned along the box's top-right edge (never floating over the scene)
	_tabs = _box.quick_bar
	_tab_auto = _mk_tab("Auto", "auto", true, func(on): set_auto(on))
	_tab_skip = _mk_tab("Skip", "skip", true, func(on): set_skip(on))
	_mk_tab("Log", "history", false, func(_x): open_history())
	_mk_tab("Hide", "eye_off", false, func(_x): set_ui_hidden(true))
	_mk_tab("Options", "gear", false, func(_x): _open_options())

	_history_panel = VNHistory.new()
	_root.add_child(_history_panel)
	_history_panel.closed.connect(func(): _modal = false)

	# over the cards and tabs while they're hidden, so a tap can't press one unseen
	_hidden_cover = Control.new()
	_hidden_cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hidden_cover.visible = false
	_hidden_cover.gui_input.connect(_on_stage_input)
	_root.add_child(_hidden_cover)
	_hidden_hint = Control.new()
	_hidden_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hidden_hint.offset_left = -150
	_hidden_hint.offset_right = 150
	_hidden_hint.offset_top = -92
	_hidden_hint.offset_bottom = -20
	_hidden_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hidden_hint.visible = false
	_hidden_hint.draw.connect(_draw_hidden_hint)
	_root.add_child(_hidden_hint)
	_root.resized.connect(_on_stage_resized)
	_on_stage_resized()

## y of the top of the dialogue paper: the floor line the busts stand behind.
func _paper_y() -> float:
	return _stage_size().y - 10.0 - BOX_H + VNDialogueBox.PAPER_TOP

func _stage_size() -> Vector2:
	return _root.size if _root.size.x > 0 else get_viewport().get_visible_rect().size

func _bust_y(p: VNPortrait) -> float:
	return _paper_y() + BUST_TUCK - p.size.y

## A long line makes the paper taller; the choice cards above it move up by as much.
func _on_box_extra(extra: float) -> void:
	_box.offset_top = -BOX_H - 10 - extra
	_choice.lift = extra

## The screen changed shape (a foldable opening or closing mid-scene): everyone on stage goes back to
## standing behind the box, in their slots, and a zoomed camera looks at the same face again.
func _on_stage_resized() -> void:
	_floor.floor_y = _paper_y()
	for p in _stage_order():
		p.base_y = _bust_y(p)
	_relayout()
	if zoom_level > 1.001:
		_cam.pivot_offset = _zoom_focus(_zoom_id)
		_cam.position = Vector2.ZERO

## "Tap to show text" pill shown while the UI is hidden (the whole screen is the tap target).
func _draw_hidden_hint() -> void:
	var h := _hidden_hint
	var pulse := 0.5 + 0.5 * sin(_cam_t * 3.0)
	var r := Rect2(Vector2.ZERO, h.size)
	var rad := r.size.y * 0.5
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(Palette.PAPER_LIGHT, 0.9)
	sb.set_corner_radius_all(int(rad))
	sb.border_color = Color(Palette.BRASS, 0.7 + 0.3 * pulse)
	sb.set_border_width_all(3)
	sb.shadow_color = Color(Palette.INK, 0.3)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0, 3)
	h.draw_style_box(sb, r)
	var c := Vector2(rad + 4, rad)
	h.draw_circle(c, rad - 10, Palette.BRASS)
	h.draw_circle(c, rad - 15, Palette.PAPER_LIGHT)
	PIcons.draw(h, "eye", c, 30, Palette.INK)
	var f: Font = Palette.font_ui_bold
	h.draw_string(f, Vector2(rad * 2 + 10, rad + 9), "Tap to show text", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Palette.INK)

func _mk_tab(cap: String, icon: String, toggle: bool, cb: Callable) -> VNTab:
	var t := VNTab.new()
	t.text = cap
	t.icon_name = icon
	t.toggle_mode = toggle
	if toggle:
		t.toggled.connect(cb)
	else:
		t.pressed.connect(cb.bind(false))
	_tabs.add_child(t)
	return t

# ============================================================================
# Public API
# ============================================================================

## Runs a .vn script (res://data/story/<script_id>.vn, or a full res:// path), optionally from a label.
func play(script_id: String, label: String = "") -> void:
	var data := _load_script(script_id)
	if data.is_empty():
		push_error("VN: script not found: " + script_id)
		await get_tree().process_frame
		finished.emit(script_id)
		return
	var held: bool = GameState.begin_scene()
	_depth += 1
	var prev_script := current_script
	current_script = script_id
	_open()
	var cmds: Array = data.cmds
	var labels: Dictionary = data.labels
	var pc := 0
	if label != "":
		if labels.has(label):
			pc = labels[label]
		else:
			push_warning("VN: label '%s' not in %s" % [label, script_id])
	while pc < cmds.size():
		var c: Dictionary = cmds[pc]
		pc += 1
		_cmd_serial += 1
		match c.t:
			"label":
				pass
			"say":
				await _say_line(c.who, c.text, c.expr)
			"bg":
				_hide_box()
				set_bg(c.id, c.time)
				await _wait(c.time * (0.2 if skip_mode else 0.85))
			"show":
				show_char(c.id, c.expr if c.expr != "" else "", c.pos, c.get("depth", ""))
				await _wait(0.04)
			"shake":
				shake(c.id, c.amount)
				await _wait(0.04)
			"hop":
				hop(c.id, c.amount)
				await _wait(0.04)
			"lean":
				lean(c.id, c.amount, c.get("hold", 1.2))
				await _wait(0.04)
			"zoom":
				zoom(c.amount, c.id, c.get("time", 0.45))
				await _wait(0.04)
			"hide":
				if c.id == "all":
					for k in _chars.keys():
						hide_char(k)
				else:
					hide_char(c.id)
				await _wait(0.04)
			"choice":
				var vis: Array = []
				for o in c.options:
					var ok := true
					for cond in o.conds:
						if not VNParser.eval_cond(cond):
							ok = false
					if ok:
						vis.append(o)
				if vis.is_empty():
					continue
				var texts: Array[String] = []
				for o in vis:
					texts.append(_interp(o.text))
				var idx: int = await _ask_internal(c.prompt, texts, c.speaker)
				var picked: Dictionary = vis[idx]
				for e in picked.effects:
					_exec_effect(e)
				if picked.target != "":
					if labels.has(picked.target):
						pc = labels[picked.target]
					else:
						push_warning("VN: unknown label " + picked.target)
						break
			"jump":
				if labels.has(c.target):
					pc = labels[c.target]
				else:
					push_warning("VN: unknown label " + c.target)
					break
			"if":
				if VNParser.eval_cond(c.cond):
					if labels.has(c.target):
						pc = labels[c.target]
					else:
						push_warning("VN: unknown label " + c.target)
						break
			"set", "rel", "money", "call", "sfx":
				_exec_effect(c)
				if c.t == "call":
					await get_tree().process_frame
			"wait":
				await _wait(c.sec if not skip_mode else 0.02)
			"end":
				break
	_depth -= 1
	current_script = prev_script
	if _depth <= 0:
		_depth = 0
		await close()
	GameState.end_scene(held)
	finished.emit(script_id)

## Shows one line and waits for the player to advance. speaker: cast id, "you", "" / "narrator".
func say(speaker: String, text: String, expr: String = "") -> void:
	_open()
	_cmd_serial += 1
	await _say_line(speaker, text, expr)
	_schedule_autoclose()

## Shows a prompt (optional) and choice cards; returns the chosen index.
func ask(prompt: String, options: Array, speaker: String = "") -> int:
	_open()
	_cmd_serial += 1
	var texts: Array[String] = []
	for o in options:
		texts.append(str(o))
	var i: int = await _ask_internal(prompt, texts, speaker)
	_schedule_autoclose()
	return i

## depth: "" keeps the current mark, "close" steps toward the camera, "far" steps back, "normal" resets.
func show_char(id: String, expr: String = "neutral", pos: String = "center", depth: String = "") -> void:
	_open()
	var p: VNPortrait = _chars.get(id)
	if p and not is_instance_valid(p):
		p = null
	if p:
		if expr != "":
			p.set_expr(expr)
		if depth != "":
			p.set_depth("" if depth == "normal" else depth)
		if pos != "" and pos != p.get_meta("pos", ""):
			p.set_meta("pos", pos)
			_relayout()
		return
	if pos == "":
		pos = "center"
	p = VNPortrait.new()
	p.name = "char_" + id
	p.setup(id, expr if expr != "" else "neutral")
	_chars_layer.add_child(p)
	_chars[id] = p
	p.set_meta("pos", pos)
	_update_scrim()
	_join += 1
	p.set_meta("join", _join)
	var vs := _stage_size()
	# bottom of the bust tucks just under the dialogue paper: head to mid-chest stays visible
	p.base_y = _bust_y(p)
	var targets := _relayout(p)
	var frac: float = targets.get(id, 0.5)
	var target := vs.x * frac - p.size.x * 0.5
	var from := target + (-70.0 if frac < 0.5 else 70.0)
	p.position = Vector2(from, p.base_y)
	p.base_x = from
	p.modulate.a = 0.0
	p.set_focus("neutral", true)
	if depth != "" and depth != "normal":
		p.set_depth(depth, true)
	var tw := p.create_tween().set_parallel(true)
	var dur := 0.08 if skip_mode else 0.38
	tw.tween_property(p, "base_x", target, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(p, "modulate:a", 1.0, dur * 0.8)

func hide_char(id: String) -> void:
	var p: VNPortrait = _chars.get(id)
	_chars.erase(id)
	if active:
		_update_scrim()
	if p == null or not is_instance_valid(p):
		return
	var vs := _stage_size()
	var dir := -50.0 if p.position.x + p.size.x * 0.5 < vs.x * 0.5 else 50.0
	var tw := p.create_tween().set_parallel(true)
	tw.tween_property(p, "modulate:a", 0.0, 0.25)
	tw.tween_property(p, "base_x", p.base_x + dir, 0.3)
	tw.chain().tween_callback(p.queue_free)
	# the others close ranks
	_relayout()

## Stage directions ------------------------------------------------------------------------------

## Shake a character (or the whole stage with "" / "screen"). strength 1 = normal.
func shake(id: String = "", strength: float = 1.0) -> void:
	if skip_mode:
		return
	if id == "" or id == "screen" or id == "all":
		if PatinaSettings.less_motion:
			return
		_cam_shake = maxf(_cam_shake, strength)
		return
	var p: VNPortrait = _chars.get(id)
	if p and is_instance_valid(p):
		p.shake(strength)

## A springy hop (laughs, excitement).
func hop(id: String, strength: float = 1.0) -> void:
	var p: VNPortrait = _chars.get(id)
	if p and is_instance_valid(p) and not skip_mode:
		p.hop(strength)

## Lean toward stage centre (positive) or recoil away from it (negative), held for `hold` seconds.
func lean(id: String, amount: float = 1.0, hold: float = 1.2) -> void:
	var p: VNPortrait = _chars.get(id)
	if p and is_instance_valid(p) and not skip_mode:
		p.lean(amount, hold)

## Camera punch-in. factor 1 resets. With a character id the camera pushes toward their face.
## With Less motion the camera stays where it is.
func zoom(factor: float, id: String = "", time: float = 0.45) -> void:
	if PatinaSettings.less_motion:
		factor = 1.0
	_open()
	_zoom_id = id
	var focus := _zoom_focus(id)
	if factor > 1.001:
		# re-pivot without a visible jump: keep the current on-screen mapping, then tween
		var cur := _cam.scale.x
		var old_pivot := _cam.pivot_offset
		_cam.pivot_offset = focus
		_cam.position += (old_pivot - focus) * (1.0 - cur)
	zoom_level = factor
	var tw := create_tween().set_parallel(true)
	var t := 0.05 if skip_mode else time
	tw.tween_property(_cam, "scale", Vector2(factor, factor), t).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if factor <= 1.001:
		tw.tween_property(_cam, "position", Vector2.ZERO, t).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

## Where the camera looks: a character's face, or just above the middle of the stage.
func _zoom_focus(id: String) -> Vector2:
	var p: VNPortrait = _chars.get(id)
	if p and is_instance_valid(p):
		return Vector2(p.base_x + p.size.x * 0.5, p.base_y + p.size.y * 0.36)
	return Vector2(_stage_size().x * 0.5, _stage_size().y * 0.4)

## id -> res://art/backgrounds/<id>.svg ("none" clears to the underlying scene).
func set_bg(id: String, time: float = 0.6) -> void:
	_open()
	_bg.set_bg(id, 0.1 if skip_mode else time)
	_update_scrim()

func set_auto(on: bool) -> void:
	auto_mode = on
	if on and skip_mode:
		set_skip(false)
	_tab_auto.set_pressed_no_signal(on)
	_tab_auto.queue_redraw()
	_box.mode_tag = "AUTO" if on else ("SKIP" if skip_mode else "")
	_wait_t = 0.0

func set_skip(on: bool) -> void:
	skip_mode = on
	if on and auto_mode:
		set_auto(false)
	_tab_skip.set_pressed_no_signal(on)
	_tab_skip.queue_redraw()
	_box.mode_tag = "SKIP" if on else ("AUTO" if auto_mode else "")
	_wait_t = 0.0

func set_ui_hidden(on: bool) -> void:
	ui_hidden = on
	var a := 0.0 if on else 1.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_box, "modulate:a", a if _box_shown else 0.0, 0.2)
	_hidden_cover.visible = on
	_hidden_hint.visible = on
	_hidden_hint.queue_redraw()
	_choice.modulate.a = a

## The phone's Back (Router): puts the Log away, or brings the text back. False when there's nothing to undo.
func on_back_request() -> bool:
	if _history_panel.visible:
		_history_panel.close()
		return true
	if ui_hidden:
		set_ui_hidden(false)
		return true
	return false

func open_history() -> void:
	_modal = true
	_history_panel.open(history)

## Tears down the overlay (characters, background, box).
func close() -> void:
	if not active:
		return
	active = false
	_box_shown = false
	_fade_under(false)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_root, "modulate:a", 0.0, 0.25)
	await tw.finished
	if active:
		return  # reopened meanwhile
	_root.visible = false
	for k in _chars.keys():
		if is_instance_valid(_chars[k]):
			_chars[k].queue_free()
	_chars.clear()
	_bg.clear()
	_chars_layer.position.y = 0.0
	_cam.scale = Vector2.ONE
	_cam.position = Vector2.ZERO
	_cam_shake = 0.0
	zoom_level = 1.0
	_scrim.snap_off()
	_floor.strength = 0.0
	_box.modulate.a = 0.0
	_choice.close()
	_aside = false
	set_skip(false)
	set_auto(false)
	if ui_hidden:
		set_ui_hidden(false)

# ============================================================================
# Internals
# ============================================================================

func _open() -> void:
	if active and _root.visible and _root.modulate.a > 0.99:
		return
	active = true
	Toast.make_way()   # off the speaker's face
	_root.visible = true
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 1.0, 0.2)
	_update_scrim()
	_fade_under(true)

## Scenes can put their own on-screen characters (key art, NPC sprites) in the group
## "vn_hide_under"; they fade out while the VN overlay is up so nobody appears twice.
func _fade_under(hide: bool) -> void:
	for n in get_tree().get_nodes_in_group("vn_hide_under"):
		if n is CanvasItem:
			var tw: Tween = n.create_tween()
			tw.tween_property(n, "modulate:a", 0.0 if hide else 1.0, 0.25)

## Inline mode (no VN background, i.e. the overlay sits on a live gameplay scene): fade in the
## stage scrim (blur + desaturate + night/ink gradient) and the floor pools under the busts.
## Full strength with portraits on stage, medium for a narration-only box, light for a bare
## choice prompt. Tweened over 0.25 s alongside the dialogue box.
func _update_scrim(time := 0.25) -> void:
	if not is_instance_valid(_scrim):
		return
	var inline := _bg.current == "" or _bg.current == "none"
	var target := 0.0
	var heavy := 1.0
	var n := _chars.size()
	if inline and active:
		target = 1.0
		if n > 0:
			heavy = 1.0
		elif _box_shown:
			heavy = 0.8
		else:
			heavy = 0.55
	_scrim.go(target, heavy, time)
	var fl := target if n > 0 else 0.0
	var tw := create_tween()
	tw.tween_property(_floor, "strength", fl, time).set_trans(Tween.TRANS_SINE)

func _schedule_autoclose() -> void:
	if _depth > 0 or _hold > 0:
		return
	var serial := _cmd_serial
	# Grace period so gameplay code can await a toast / short pause between inline lines
	# without the stage being torn down and rebuilt (flicker).
	await get_tree().create_timer(0.6).timeout
	if serial == _cmd_serial and _depth == 0 and _hold == 0 and _state == 0:
		close()

## Inline conversation sessions: wrap a run of VN.say()/VN.ask() calls from gameplay code in
## VN.begin() ... VN.finish() so the cast and background persist between lines regardless of
## how long the code awaits in between. Calls nest.
var _hold: int = 0

func begin() -> void:
	_hold += 1
	_open()

func finish() -> void:
	_hold = max(0, _hold - 1)
	if _hold == 0 and _depth == 0:
		await close()

func _load_script(script_id: String) -> Dictionary:
	if _cache.has(script_id):
		return _cache[script_id]
	var p := script_id if script_id.begins_with("res://") or script_id.begins_with("user://") else "res://data/story/%s.vn" % script_id
	if not FileAccess.file_exists(p):
		return {}
	var d := VNParser.parse(FileAccess.get_file_as_string(p))
	for e in d.errors:
		push_warning("VN %s: %s" % [script_id, e])
	_cache[script_id] = d
	return d

## Forget cached scripts (e.g. after editing .vn files at runtime).
func clear_cache() -> void:
	_cache.clear()

func _interp(t: String) -> String:
	return _fill(t).replace("{name}", str(GameState.player_name))

## Everything but the player's name, which goes in last: it is shown as typed, never read as markup.
func _fill(t: String) -> String:
	t = t.replace("{player}", "{name}")
	t = t.replace("{money}", Palette.money_str(GameState.money))
	# rw8: {lk_price:<piece id>} = what getting that Larkspur piece back costs now (the registry's price)
	if t.contains("{lk_price:"):
		var re := RegEx.create_from_string("\\{lk_price:([a-z_]+)\\}")
		for m in re.search_all(t):
			t = t.replace(m.get_string(0), Palette.money_str(int(GameState.lark().chains().route(m.get_string(1)).get("price", 0))))
	# rw9: {v_piece} = the Larkspur piece on the table in a Vivian scene (flags.v9_piece), lower case
	if t.contains("{v_piece}"):
		var vp := str(GameState.flags.get("v9_piece", ""))
		t = t.replace("{v_piece}", str(GameState.lark().SHORT.get(vp, "piece")).to_lower())
	# rw9: {v_deal} = what Vivian sells it at after a wager win / a public proof (what she paid, plus her
	# trouble); {v_stake} = what you put up at her wager
	# rw20: {hw_sale} = the next Hartwell's sale (flags.hw_first_sale), as the hub says it
	if t.contains("{hw_sale}"):
		var hd := int(GameState.flags.get("hw_first_sale", 0))
		t = t.replace("{hw_sale}", "%s, day %d" % [Palette.weekday(hd), hd] if hd > 0 else "a Thursday")
	# rw21: {cg_price} = what Vivian pays for Agnes Thorne's charger (flags.cg_price: RB.cg_price)
	if t.contains("{cg_price}"):
		t = t.replace("{cg_price}", Palette.money_str(int(GameState.flags.get("cg_price", 0))))
	# rw22: {fs_prize} = the Harvest Social's raffle prize from the Nest, lower case after "the"
	if t.contains("{fs_prize}"):
		var pz := str(GameState.flags.get("fs_prize_name", "piece"))
		t = t.replace("{fs_prize}", pz.trim_prefix("The ").trim_prefix("A ") if pz != "" else "piece")
	if t.contains("{v_deal}"):
		t = t.replace("{v_deal}", Palette.money_str(int(GameState.flags.get("v9_deal", 0))))
	if t.contains("{v_stake}"):
		t = t.replace("{v_stake}", str(GameState.flags.get("v9_stake_label", "your stake")))
	# rw10: {dot_cut:<tier>} = Dot's cut (whole percent) at that Mall Standing tier, with any favour rate
	if t.contains("{dot_cut:"):
		var re2 := RegEx.create_from_string("\\{dot_cut:([0-3])\\}")
		for m in re2.search_all(t):
			t = t.replace(m.get_string(0), str(load("res://autoload/mall_standing.gd").dot_pct_at(int(m.get_string(1)))))
	# rw17: {dot_fav:<level>} = Dot's cut (whole percent) with her favour at that level, at today's Mall
	# Standing ({dot_fav:0}: without it): her favour scenes never hard-code a number
	if t.contains("{dot_fav:"):
		var re3 := RegEx.create_from_string("\\{dot_fav:([0-3])\\}")
		for m in re3.search_all(t):
			t = t.replace(m.get_string(0), str(load("res://autoload/favours.gd").dot_pct(int(m.get_string(1)))))
	return t

func _to_bb(t: String) -> String:
	# *emphasis* -> italics
	var re := RegEx.create_from_string("\\*([^*]+)\\*")
	return re.sub(_fill(t), "[i]$1[/i]", true).replace("{name}", str(GameState.player_name).replace("[", "[lb]"))

func _speaker_meta(who: String) -> Dictionary:
	if who == "":
		return {"name": "", "color": Palette.INK}
	return {"name": Palette.cast_name(who), "color": Palette.cast_color(who) if (Palette.cast.has(who)) else Palette.INK_SOFT}

func _focus(who: String) -> void:
	for k in _chars:
		var p: VNPortrait = _chars[k]
		if not is_instance_valid(p):
			continue
		if who == "" or not _chars.has(who):
			p.set_focus("neutral")
		elif k == who:
			p.set_focus("speaking")
		else:
			p.set_focus("dim")
	if _chars.has(who) and is_instance_valid(_chars[who]):
		_chars_layer.move_child(_chars[who], -1)

func _show_box() -> void:
	if _box_shown:
		return
	_box_shown = true
	_update_scrim()
	if ui_hidden:
		return
	var tw := create_tween().set_parallel(true)
	_box.position.y += 0.0
	tw.tween_property(_box, "modulate:a", 1.0, 0.2)

func _hide_box() -> void:
	if not _box_shown:
		return
	_box_shown = false
	_update_scrim()
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_box, "modulate:a", 0.0, 0.18)

func _say_line(who: String, text: String, expr: String) -> void:
	if who != "" and expr != "" and _chars.has(who):
		_chars[who].set_expr(expr)
	var meta := _speaker_meta(who)
	var bb := _to_bb(text)
	if who == "":
		bb = "[color=#5a4536][i]" + bb + "[/i][/color]"
	_show_box()
	_focus(who)
	_box.blip_pitch = 0.0 if skip_mode else _blip_pitch(who)
	_box.show_line(meta.name, meta.color, bb)
	_state = 1 if _box.typing else 2
	if _state == 2:
		_box.show_continue = true
	_wait_t = 0.0
	history.append({"who": who, "name": meta.name, "color": meta.color, "text": _to_bb(text)})
	if history.size() > 400:
		history.pop_front()
	line_shown.emit(who, _interp(text))
	await _advance_req
	_state = 0

## Each voice gets its own typewriter pitch (narration is a low, soft tick).
func _blip_pitch(who: String) -> float:
	match who:
		"", "narrator":
			return 0.8
		"you":
			return 1.0
	var h := absi(hash(who)) % 9
	return 0.85 + h * 0.06

func _ask_internal(prompt: String, options: Array[String], speaker: String) -> int:
	if skip_mode:
		set_skip(false)
	if prompt != "":
		var meta := _speaker_meta(speaker)
		_show_box()
		_focus(speaker)
		var bb := _to_bb(prompt)
		if speaker == "":
			bb = "[color=#5a4536][i]" + bb + "[/i][/color]"
		_box.show_line(meta.name, meta.color, bb)
		_box.finish()
		history.append({"who": speaker, "name": meta.name, "color": meta.color, "text": _to_bb(prompt)})
		line_shown.emit(speaker, _interp(prompt))
	_box.show_continue = false
	# with people on stage the cards dock on the right and the busts slide to the left half,
	# so the choices never cover a face or torso
	_choice.docked = not _stage_order().is_empty()
	if _choice.docked:
		_aside = true
		_relayout()
	_choice.open(options)
	var idx: int = await _choice.chosen
	if _aside:
		_aside = false
		if not _stage_order().is_empty():
			_relayout()
	history.append({"choice": true, "text": options[idx]})
	choice_made.emit(idx, options[idx])
	return idx

func _on_choice(_i: int) -> void:
	pass

func _exec_effect(c: Dictionary) -> void:
	match c.t:
		"set":
			GameState.set_flag(c.key, c.value)
		"rel":
			if GameState.has_method("add_rel"):
				GameState.add_rel(c.id, c.delta, "story:" + current_script)
			else:
				GameState.relationships[c.id] = int(GameState.relationships.get(c.id, 0)) + c.delta
		"money":
			GameState.add_money(int(c.delta), "story")
		"call":
			hook.emit(c.name, c.args)
		"sfx":
			if not skip_mode:
				PSfx.play(c.name)
			sfx_requested.emit(c.name)

func _wait(sec: float) -> void:
	if sec <= 0.0:
		return
	await get_tree().create_timer(sec).timeout

func _on_typing_done() -> void:
	if _state == 1:
		_state = 2
		_wait_t = 0.0
		_box.show_continue = true

func _advance() -> void:
	if _state == 1:
		_box.finish()
	elif _state == 2:
		_state = 0
		_box.show_continue = false
		if not skip_mode:
			PSfx.play("page", randf_range(0.9, 1.1), -12.0)
		_advance_req.emit()

func _process(delta: float) -> void:
	if not active:
		return
	_cam_t = PatinaSettings.loop_time(_cam_t + delta)
	if _cam_shake > 0.0:
		_cam_shake = maxf(0.0, _cam_shake - delta * 2.5)
		var base := Vector2.ZERO if zoom_level <= 1.001 else _cam.position
		if zoom_level <= 1.001:
			_cam.position = base + Vector2(sin(_cam_t * 63.0) * 12.0, cos(_cam_t * 47.0) * 6.0) * _cam_shake
	if _hidden_hint.visible:
		_hidden_hint.queue_redraw()
	if _modal or _choice.visible or ui_hidden:
		return
	if skip_mode:
		if _state == 1:
			_box.finish()
		elif _state == 2:
			_wait_t += delta
			if _wait_t > 0.07:
				_advance()
	elif auto_mode and _state == 2:
		_wait_t += delta
		if _wait_t > PatinaSettings.auto_wait(_box.text_label.get_total_character_count()):
			_advance()

func _on_stage_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		_root.accept_event()
		_tap()

func _tap() -> void:
	if _modal:
		return
	if ui_hidden:
		set_ui_hidden(false)
		return
	if _choice.visible:
		return
	if skip_mode:
		set_skip(false)
		return
	_advance()

func _unhandled_input(e: InputEvent) -> void:
	if not active or not _root.visible:
		return
	if e.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_tap()

func _open_options() -> void:
	_modal = true
	await SettingsPanel.open()
	_modal = false

## Screen-x fractions for n characters, left to right.
static func _layout_fracs(n: int, single_pos: String = "center") -> Array:
	match n:
		0:
			return []
		1:
			return [float(POSITIONS.get(single_pos, 0.5))]
		2:
			return [0.28, 0.72]
		3:
			return [0.2, 0.5, 0.8]
	var out := []
	for i in n:
		out.append(lerpf(0.13, 0.87, float(i) / (n - 1)))
	return out

## Characters on stage, ordered by nominal position then by when they arrived.
func _stage_order() -> Array:
	var ps: Array = []
	for k in _chars:
		if is_instance_valid(_chars[k]):
			ps.append(_chars[k])
	ps.sort_custom(func(a, b):
		var pa := float(POSITIONS.get(a.get_meta("pos", "center"), 0.5))
		var pb := float(POSITIONS.get(b.get_meta("pos", "center"), 0.5))
		if not is_equal_approx(pa, pb):
			return pa < pb
		return int(a.get_meta("join", 0)) < int(b.get_meta("join", 0)))
	return ps

## Re-stages everyone by head-count: tweens busts to their slots, turns them to face the centre and
## shrinks crowded scenes slightly. `fresh` (a portrait that is just sliding in) is only assigned
## a slot; the caller animates its entrance. Returns {id: x_fraction}.
func _relayout(fresh: VNPortrait = null) -> Dictionary:
	var vs := _stage_size()
	var ps := _stage_order()
	var n := ps.size()
	if n == 0:
		return {}
	var fr := _layout_fracs(n, ps[0].get_meta("pos", "center") if n == 1 else "center")
	var sc: float = CROWD_SCALE[mini(n, CROWD_SCALE.size() - 1)]
	if _aside:
		for i in n:
			fr[i] = lerpf(ASIDE_RANGE.x, ASIDE_RANGE.y, fr[i])
		sc *= ASIDE_SCALE
	var out := {}
	var dur := 0.1 if skip_mode else 0.45
	for i in n:
		var p: VNPortrait = ps[i]
		var f: float = fr[i]
		out[p.id] = f
		var fac := -1.0 if f > 0.5 + 0.001 else 1.0
		if p == fresh:
			p.set_facing(fac, true)
			p.stage_scale = sc
			continue
		p.set_facing(fac)
		var tw := p.create_tween().set_parallel(true)
		tw.tween_property(p, "base_x", vs.x * f - p.size.x * 0.5, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(p, "stage_scale", sc, dur).set_trans(Tween.TRANS_SINE)
	return out

## Portraits are drawn facing right; mirror the ones on the right half so they face the centre.
func _facing_for(pos: String) -> float:
	return -1.0 if float(POSITIONS.get(pos, 0.5)) > 0.5 else 1.0

func _slot_x(pos: String, p: Control) -> float:
	var vs := _stage_size()
	return vs.x * float(POSITIONS.get(pos, 0.5)) - p.size.x * 0.5
