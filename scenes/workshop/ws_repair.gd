extends "res://scenes/workshop/ws_game.gd"
## REPAIR: a different hands-on job per material family. The damage is part of the piece's own art:
## a real break cut out of the illustration (its shards are the item's own pixels), gouges coloured
## from the wood they sit in, tarnish painted into the metal through the look shader's work mask,
## and a tear / split seam cut through the paper or cloth. Fixing it repaints that same art.
##   glue   (ceramic & glass)   drag each real shard back into the gap; your hand wobbles, so let go
##                              when it sits true. The seam shows as much as the fit was off.
##   fill   (wood)              hold to pack filler (stop in the band), then sand it flush: the putty
##                              blends into the wood colour as you sand. Racing the paper scores it.
##   polish (metal)             rub slow circles: the tarnish lifts under the cloth and a burnished
##                              sheen spreads. Too fast leaves swirl marks.
##   mend   (paper & canvas)    trace the tear with archival tape; the tear closes behind the tape.
##   stitch (fabric)            rhythm: tap each point along the split as the ring closes; that stretch
##                              is drawn shut and sewn. Where each piece splits is set in ws_seams.gd.
##   restring (beads & pearls)  the snapped run is cut out of the art: drag each loose bead home in
##                              order, then hold to pull the knot behind it and let go in the green.
## Each material has a quick fix and a better one; which are which, how hard and how good is in ws_fix.gd. The jobs
## above are drawn and judged here; the newer ones (iron, wax, rub, tissue, epoxy) live in fixes/, run through `job`.
## Better fixes get a do-over from repair kit 2 and a finishing pass from kit 3.
## Valuable pieces can be sent out to a restorer instead (money + days, no botch risk).
## Quality 0..1 drives the new condition; a botched better fix lowers it. steady_hands & the repair kit help.
## Set `method` before adding it to the tree (default: the piece's older job, WS.repair_kind).
## Result: {kind:"repair", quality, cond_new, botched, method, cap}

const ToolCard := preload("res://scenes/workshop/ws_tool_card.gd")
const Seams := preload("res://scenes/workshop/ws_seams.gd")
const Fix := preload("res://scenes/workshop/ws_fix.gd")
const WSIcons := preload("res://scenes/workshop/ws_icons.gd")
const JOBS := {
	"iron": preload("res://scenes/workshop/fixes/iron.gd"), "wax": preload("res://scenes/workshop/fixes/wax.gd"),
	"rub": preload("res://scenes/workshop/fixes/rub.gd"), "tissue": preload("res://scenes/workshop/fixes/tissue.gd"),
	"epoxy": preload("res://scenes/workshop/fixes/epoxy.gd")}
const WEAR_K := 0.3        # generic wear (random chips/scratches) is muted here: the authored damage is what you fix

var method := ""
var job = null                # fixes/fix_job.gd for the newer jobs
var ez := 1.0
var undo_fn: Callable         # puts the last scored step back
var do_over_used := false
var btn_over: BrassButton
var show_hand := false        # the tutorial hand shows each gesture until you make it
var _idle := 0.0
# the finishing pass: keep the cloth under a gleam as it runs along the mend
const PASS_SEC := 3.6
const PASS_R := 46.0
var pass_on := false
var pass_t := 0.0
var pass_hit := 0.0
var pass_q := -1.0
var pass_line: PackedVector2Array
var pass_at := Vector2.INF
var pass_fade: Tween
var scores: Array = []
var stage := 0
var complete := false
var grade_meter
var info_lbl: RichTextLabel
var chip_col := Color("#efe6d6")
var _t2 := 0.0
var _pulse_t := 0.0
var inside_px: PackedByteArray
var under_fx: Control
var cure_k := 0.0             # snapshot only: 0 = the work as it's fresh, 1 = as it looks once cured on the bench
var fresh_tex: Texture2D      # glue: the fresh seam (the reveal fades it to the cured one)

# glue
var pieces: Array = []        # {node, poly_uv, edges_uv:[PackedVector2Array], target, rest, rest_rot, pos, want, rot, placed, v, err}
var hole_edge_uv: PackedVector2Array
var drag_i := -1
var grab_off := Vector2.ZERO
## Tracker #14: on a touch screen the shard you hold rides this far above your fingertip, so you can
## see the edge you're lining up instead of the back of your finger.
## #8/#14: on touch screens the held piece / mend point sits this far above the finger.
## Scripted test runs place things exactly, so they skip it unless the flag ws_touch_force is set.
var touch_lift := _touch_lift()

static func _touch_lift() -> float:
	if not DisplayServer.is_touchscreen_available():
		return 0.0
	if GameState.flag("ws_touch_force"):
		return 96.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shotscript") or a.begins_with("--testscript"):
			return 0.0
	return 96.0
var mend_cursor := Vector2.INF
var shard_root: Node2D
var tex_w := 512.0
var trem_amp := 8.0
var piece_mat: ShaderMaterial

# fill & sand
var gouges: Array = []        # {c, a, len, w, shape:PackedVector2Array(local), fill, done, sand, proud, wood, cav}
var filling := -1
var sand_phase := false
var sand_bad := 0.0
var sand_total := 0.0
var dust: Array = []
var fill_q := 1.0
var gouge_hints := true

# polish
var spots: Array = []         # {c, r, uv, idx:PackedInt32Array, init, left, done}
var swirl: Array = []         # [centre, radius, a0, patch]
var tarnish0: Image           # the work mask as found, for a do-over
var speed_meter
var _ang_last := 0.0
var _ang_spot := -1
var _ang_speed := 0.0
var _ang_t := 0
var _ang_idle := 0.0

# mend
var tear: PackedVector2Array
var tear_len := 0.0
var tape_prog := 0.0
var closed_upto := 0.0
var tape_pts: PackedVector2Array
var dev_sum := 0.0
var dev_n := 0
var wrinkles: Array = []
var fibres: Array = []        # [p, dir, len]

# stitch
const STITCHES := 7           # taps along the split; each one sews its own stretch shut
const WHIPS := 3              # little stitches drawn per tap
var stitch_pts: Array = []    # where to tap (stitch) / the beads' homes (restring), on screen
var seam_pts: PackedVector2Array   # the split, on screen
var seam_len := 0.0
var seam_lips: Array = []     # per seam point: [normal, half gap, upper fray, lower fray]
var seam_in := Color.BLACK    # what shows through the split
var seam_lip := Color.WHITE   # the raw edge of the cloth
var cloth_col := Color.WHITE
var thread_col := Color.WHITE
var stitch_idx := 0
var ring_t := 0.0
var stitch_armed := false   # tracker #20: the needle waits for the player's go
var ring_period := 1.4
var stitch_res: Array = []
var beads_loose: Array = []   # {p, home, col, placed, off, slot}
var bead_def: Dictionary = {} # this piece's entry in ws_seams.gd BEADS

# restring (beads & pearls): thread each bead home in order, then pull a knot to the right tension
var rs_phase := "thread"      # "thread" | "knot"
var rs_next := 0              # index of the home slot to fill next
var rs_drag := -1             # loose bead being carried
var rs_place_v := 1.0
var tension := 0.0
var tension_on := false
var knots: Array = []         # [pos, v]
var tension_meter

func _pre_build() -> void:
	title_text = "Repair"
	accent = Palette.ROSE

func _after_art() -> void:
	under_fx = Control.new()
	under_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	under_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	under_fx.draw.connect(_draw_under)
	add_child(under_fx)
	var tex: Texture2D = art.texture
	if tex:
		tex_w = float(tex.get_width())
	shard_root = Node2D.new()
	shard_root.position = item_rect.position
	shard_root.scale = Vector2.ONE * (ITEM_PX / tex_w)
	add_child(shard_root)

func _build() -> void:
	if method == "":
		method = WS.repair_kind(inst)
	var rl := Fix.kit()
	ez = Fix.ease_of(method)
	show_hand = not GameState.flag("ws_learned_" + method)
	chip_col = ItemDB.art_layers(inst).chip
	inside_px = Look.silhouette(alpha_img, MASK_N)
	# mute the generic random wear so the damage you see is the damage you fix
	wm.fill_channel(2, WEAR_K)
	var info: Dictionary = WS.REPAIRS[method]
	title_text = str(info.title)
	note_title.text = str(info.title)
	rail_header("On the bench")
	var c1 = ToolCard.make(str(Fix.INFO[method].glyph), str(Fix.INFO[method].name), WS.tool_def("repair").levels[rl])
	c1.selected = true
	rail.add_child(c1)
	if Fix.steady():
		rail.add_child(ToolCard.make("bench", "Steady hands", "Perk: less wobble, wider sweet spots"))
	if Fix.tier(method) == "better" and rl >= Fix.DO_OVER_KIT:
		btn_over = BrassButton.make("Do that over (1)", "teal", 262, 64)
		btn_over.icon_name = "back"
		btn_over.font_size = 18
		btn_over.disabled = true
		btn_over.pressed.connect(do_over)
		rail.add_child(btn_over)
	var hb := BrassButton.make("How it works", "paper", 262, 64)
	hb.icon_name = "info"
	hb.font_size = 18
	hb.pressed.connect(func():
		show_hand = true
		howto_asked.emit())
	rail.add_child(hb)
	# (every other piece is offered the restorer on the choice card)
	if WS.is_beads(inst) and pro_available(inst):
		var pb := BrassButton.make("Send to a restorer", "plum", 262, 64)
		pb.icon_name = "coin"
		pb.font_size = 18
		pb.disabled = WS.free_slots() <= 0   # (as on the choice card)
		pb.pressed.connect(_send_out)
		rail.add_child(pb)
	dot_tip({"iron": "\"Cover the hole, press it, done. Nobody ever framed an iron-on patch, mind.\"",
		"wax": "\"Wax stick's a fib, love, but a polite one. Stay on the scratch.\"",
		"rub": "\"One pass, edge to edge. That cloth dries out faster than Gus at a wedding.\"",
		"tissue": "\"Thin as breath, that tissue. Lay it like you're tucking it in.\"",
		"epoxy": "\"True first, tidy second, pretty last. Epoxy doesn't take apologies.\"",
		"glue": "\"Glue's forgiving for about four seconds. After that it remembers every mistake.\"",
		"fill": "\"Little at a time, then sand with the grain. You're not planing a door.\"",
		"polish": "\"Small circles, slow and even. Rush it and you'll see every swirl in the light.\"",
		"mend": "\"Paper forgives nothing. Breathe out before you lay the tape.\"",
		"stitch": "\"Let the needle set the rhythm. You just follow it.\"",
		"restring": "\"A knot between every pearl, love. Snug, not strangled, or they'll grind each other to dust.\""}[method], "thinking")
	set_note(str(info.blurb))
	grade_meter = add_meter("Workmanship", Palette.MONEY)
	grade_meter.word = "—"
	info_lbl = RichTextLabel.new()
	info_lbl.bbcode_enabled = true
	info_lbl.fit_content = true
	info_lbl.scroll_active = false
	info_lbl.custom_minimum_size.x = NOTE.size.x - 44
	info_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_lbl.add_theme_font_override("normal_font", Palette.font_hand)
	info_lbl.add_theme_font_size_override("normal_font_size", 19)
	info_lbl.add_theme_color_override("default_color", Palette.INK_SOFT)
	note_extra.add_child(info_lbl)
	btn_primary.text = "Leave it to set" if Fix.tier(method) == "quick" else "Finish" if WS.INSTANT_METHODS.has(method) else "Set it to cure"
	btn_primary.icon_name = "clock"
	btn_primary.disabled = true
	if JOBS.has(method):
		job = JOBS[method].new()
		job.g = self
		job.setup()
	match method:
		"glue":
			_setup_glue()
		"fill":
			_setup_fill()
		"polish":
			_setup_polish()
		"mend":
			_setup_mend()
		"stitch":
			_setup_stitch()
		"restring":
			_setup_restring()
	get_tree().create_timer(0.55 if pieces.is_empty() else 1.25).timeout.connect(capture_before)

func _score(v: float, word: String, at: Vector2) -> void:
	scores.append(clampf(v, 0, 1))
	var col := Palette.MONEY.lightened(0.35) if v >= 0.85 else (Palette.BRASS_LIGHT if v >= 0.55 else Palette.ROSE.lightened(0.2))
	float_text(word, at + Vector2(0, -46), col, 26)
	_update_grade()
	_idle = 0.0
	undo_fn = Callable()   # (the step's own code sets it after this)
	_offer_over.call_deferred()
	if Fix.tier(method) == "quick":
		return
	if v < 0.3:
		dot_tip("\"Ooh. That one'll show. Steady, love.\"", "worried")
	elif v >= 0.95 and scores.size() == 1:
		dot_tip("\"There you go. Like it never left.\"", "smile")

func _quality() -> float:
	if scores.is_empty():
		return 0.0
	var s := 0.0
	for v in scores:
		s += v
	return s / scores.size()

func _update_grade() -> void:
	var q := _quality()
	grade_meter.value = q
	grade_meter.word = _word(q)
	grade_meter.col = Palette.MONEY if q >= 0.7 else (Palette.BRASS if q >= 0.45 else Palette.DANGER)
	grade_meter.queue_redraw()

## A quick fix can't be botched, and is never invisible.
func _word(q: float) -> String:
	if Fix.tier(method) == "quick":
		return "Tidy" if q >= 0.8 else ("Holds" if q >= 0.5 else "Rough")
	return _grade_word(q)

# ---- do-over (repair kit 2) -----------------------------------------------------------------
func _offer_over() -> void:
	if btn_over == null or do_over_used:
		return
	var can := undo_fn.is_valid() and not scores.is_empty() and float(scores[-1]) < 0.95 and not pass_on
	if can and btn_over.disabled and float(scores[-1]) < 0.6:
		float_text("You can do that one over", ITEM_C + Vector2(0, -210), Palette.BRASS_LIGHT, 22)
		if not GameState.flag("ws_learned_over"):
			GameState.set_flag("ws_learned_over")
			dot_tip("\"That new kit buys you a second go. One a job, so spend it on the worst of it.\"", "smile")
	btn_over.disabled = not can

func do_over() -> void:
	if do_over_used or not undo_fn.is_valid() or scores.is_empty() or _finishing or pass_on:
		return
	do_over_used = true
	scores.pop_back()
	complete = false
	pass_q = -1.0
	btn_primary.disabled = true
	after_tex = null
	fresh_tex = null
	if pass_fade != null:
		pass_fade.kill()
	fx.modulate.a = 1.0
	var f := undo_fn
	undo_fn = Callable()
	f.call()
	btn_over.text = "Do-over used"
	btn_over.disabled = true
	PSfx.play("page", 0.9, -8.0)
	if scores.is_empty():
		grade_meter.value = 0.0
		grade_meter.word = "—"
		grade_meter.queue_redraw()
	else:
		_update_grade()
	dot_tip("\"Everyone gets one. Rosalind took two, but don't tell her I said.\"", "smile")

# ---- the finishing pass (repair kit 3) ------------------------------------------------------
func _mend_line() -> PackedVector2Array:
	match method:
		"stitch":
			return seam_pts
		"fill":
			var a: Vector2 = gouges[0].c
			var b: Vector2 = gouges[gouges.size() - 1].c
			var d := (b - a).normalized() * 50.0
			return PackedVector2Array([a - d, b + d])
		"polish":
			var out := PackedVector2Array()
			var c := uv_to_screen(item_bounds.get_center())
			for i in 29:
				out.append(c + Vector2.from_angle(TAU * i / 28.0 - PI) * item_bounds.size * ITEM_PX * 0.27)
			return out
	return job.mend_line() if job != null else PackedVector2Array()

func _start_pass() -> void:
	pass_line = _mend_line()
	if pass_line.size() < 2:
		return
	pass_on = true
	pass_t = 0.0
	pass_hit = 0.0
	set_note("One last thing: the finishing pass. Put the cloth on the gleam and stay with it as it runs along the mend. It can only help.")
	_set_info("Touch the gleam to start.")
	if not GameState.flag("ws_learned_pass"):
		dot_tip("\"This is the bit you pay a restorer for. Follow the light, and the mend goes quiet.\"", "smile")

func _pass_point() -> Vector2:
	# it eases off, hurries and lingers, so you have to watch it
	var k := clampf(pass_t / PASS_SEC, 0.0, 1.0)
	return Seams.at(pass_line, Seams.length(pass_line) * clampf(k + 0.045 * sin(k * TAU * 2.0), 0.0, 1.0))

func _pass_tick(d: float) -> void:
	if pass_t <= 0.0:
		if pass_at == Vector2.INF or pass_at.distance_to(_pass_point()) > PASS_R + 20.0:
			return
		_set_info("Stay with it.")
	pass_t += d
	if pass_at != Vector2.INF and pass_at.distance_to(_pass_point()) <= PASS_R:
		pass_hit += d
	if pass_t >= PASS_SEC:
		_end_pass()

func _end_pass() -> void:
	pass_on = false
	pass_q = clampf((pass_hit / PASS_SEC - 0.25) / 0.65, 0.0, 1.0)
	GameState.set_flag("ws_learned_pass")
	float_text("It's gone" if pass_q >= 0.85 else ("Hard to find now" if pass_q >= 0.45 else "A little better"), pass_line[pass_line.size() - 1] + Vector2(0, -46), Palette.BRASS_LIGHT, 26)
	PSfx.play("chime", 1.3, -6.0)
	set_note("That's as far as a pair of hands can take it.")
	_set_info("")
	pass_fade = create_tween()
	pass_fade.tween_property(fx, "modulate:a", 1.0 - 0.85 * pass_q, 0.6)
	pop_art()
	_offer_over()

func _snap_draw_fx(c: Control) -> void:
	c.modulate.a = 1.0 - 0.85 * maxf(pass_q, 0.0)
	super._snap_draw_fx(c)

# ---- the tutorial hand ----------------------------------------------------------------------
func _demo() -> Dictionary:
	if pass_on:
		return {"path": pass_line, "hold": false} if pass_t <= 0.0 else {}
	if complete:
		return {}
	if job != null:
		return job.demo()
	match method:
		"glue":
			for pc in pieces:
				if not pc.placed:
					return {"path": PackedVector2Array([pc.rest, pc.target]), "hold": false}
		"mend":
			return {"path": tear, "hold": false}
		"fill":
			for g in gouges:
				if not sand_phase and not g.done:
					return {"path": PackedVector2Array([g.c]), "hold": true}
				if sand_phase and g.sand < 1.0:
					var d: Vector2 = Vector2.from_angle(g.a) * g.len * 0.7
					return {"path": PackedVector2Array([g.c - d, g.c + d, g.c - d, g.c + d]), "hold": false}
		"polish":
			for sp in spots:
				if not sp.done:
					var ring := PackedVector2Array()
					for i in 37:
						ring.append(sp.c + Vector2.from_angle(TAU * i / 18.0) * sp.r * 0.6)
					return {"path": ring, "hold": false}
		"stitch":
			if not stitch_armed:
				return {"path": PackedVector2Array([stitch_pts[0]]), "hold": true}
	return {}

func _draw_top() -> void:
	if not show_hand or _pressing or _idle < 0.7:
		return
	var dm := _demo()
	if dm.is_empty():
		return
	var path: PackedVector2Array = dm.path
	var cyc := fmod(_idle - 0.7, 2.6)
	var k := clampf(cyc / 2.0, 0.0, 1.0)
	var p: Vector2 = path[0]
	if path.size() > 1:
		p = Seams.at(path, Seams.length(path) * smoothstep(0.0, 1.0, k))
	var a := clampf(minf(cyc / 0.25, (2.6 - cyc) / 0.4), 0.0, 1.0)
	if bool(dm.hold):
		top_fx.draw_arc(p, 26.0 + 10.0 * k, 0, TAU, 32, Color(1, 1, 1, 0.7 * a * (1.0 - k * 0.5)), 4.0, true)
	WSIcons.draw(top_fx, "finger", p + Vector2(14, 28), 84, Color(1, 1, 1, a))

static func _grade_word(q: float) -> String:
	if q >= 0.9: return "Invisible"
	if q >= 0.72: return "Neat"
	if q >= 0.5: return "Decent"
	if q >= 0.32: return "Visible"
	return "Botched"

func _complete(msg: String) -> void:
	complete = true
	btn_primary.disabled = false
	GameState.set_flag("ws_learned_" + method)
	set_note(msg)
	_set_info("")
	PSfx.play("chime", 1.1, -6.0)
	var q := _quality()
	if Fix.tier(method) == "quick":
		dot_tip("\"That'll hold. Nobody's going to write home about it, but it'll sell.\"", "neutral")
	elif q >= 0.72:
		dot_tip("\"Now that's tidy work. Rosalind would've nodded at that.\"", "smile")
	elif q >= 0.45:
		dot_tip("\"Honest job. A sharp eye'll spot it, but most won't.\"", "neutral")
	else:
		dot_tip("\"Well. We've all had one of those days. Price it honestly.\"", "worried")
	if method != "glue" and method != "epoxy":
		pop_art()
	if Fix.tier(method) == "better" and Fix.kit() >= Fix.PASS_KIT and q >= Fix.BOTCH_BELOW and pass_q < 0.0:
		_start_pass()
	get_tree().create_timer(1.05).timeout.connect(capture_after)

func _set_info(s: String) -> void:
	info_lbl.text = s

func _primary() -> void:
	if not complete or _finishing:
		return
	_finishing = true
	pass_on = false
	await capture_after()   # (again: a do-over or the finishing pass may have changed it since)
	var q := _quality()
	var r := Fix.outcome(method, int(inst.get("condition", 100)), q, maxf(pass_q, 0.0))
	var out := {"kind": "repair", "quality": q, "cond_new": int(r.cond), "botched": bool(r.botched), "method": method, "cap": Fix.cap(method)}
	if fresh_tex != null:
		out["after_fresh_tex"] = fresh_tex
	finish(out)

## The finished work photographed for the reveal. Glue gets two photos: the fresh seam and the cured one
## (a good joint all but vanishes once the glue clears; squeeze-out from a gappy one stays).
func capture_after() -> void:
	var tex := await _snap()
	if tex == null:
		return
	after_tex = tex
	if method == "glue" or method == "epoxy":
		fresh_tex = tex
		cure_k = 1.0
		var t2 := await _snap()
		cure_k = 0.0
		if t2 != null:
			after_tex = t2

func _snap_draw_under(c: Control) -> void:
	var keep := under_fx
	under_fx = c
	_draw_under()
	under_fx = keep

func _snap_extra(parent: Node) -> void:
	if (method == "glue" or method == "epoxy") and shard_root != null:
		parent.add_child(shard_root.duplicate())

func uv_list_to_screen(a: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in a:
		out.append(uv_to_screen(p))
	return out

static func _rev(a: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(a.size() - 1, -1, -1):
		out.append(a[i])
	return out

static func _cat(parts: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in parts:
		if p is Vector2:
			out.append(p)
		else:
			out.append_array(p)
	return out

## Jagged break path from a to b (n segments).
static func _jag(a: Vector2, b: Vector2, n: int, amp: float, rng: RandomNumberGenerator) -> PackedVector2Array:
	var out := PackedVector2Array([a])
	var perp := (b - a).orthogonal().normalized()
	for i in range(1, n):
		var tt := float(i) / n
		out.append(a.lerp(b, tt) + perp * rng.randf_range(-amp, amp) + (b - a) * rng.randf_range(-0.06, 0.06))
	out.append(b)
	return out

# =============================================================================================
# GLUE — the break is cut out of the art; the shards are the art's own pixels
# =============================================================================================
func _top_at(x: float) -> Vector2:
	var y := item_bounds.position.y - 0.02
	while y < item_bounds.end.y:
		if WS.alpha_at(alpha_img, Vector2(x, y)) >= 0.6:
			return Vector2(x, y - 0.006)
		y += 0.003
	return Vector2(x, item_bounds.position.y)

func _setup_glue() -> void:
	var rng := WS.rng_for(inst, "crack")
	var b := item_bounds
	var sgn := -1.0 if rng.randf() < 0.5 else 1.0
	var x0 := b.get_center().x + sgn * b.size.x * rng.randf_range(0.08, 0.18)
	var w := b.size.x * 0.16
	var E := _top_at(x0)
	var A := _top_at(x0 - w)
	var B := _top_at(x0 + w)
	var D := b.size.y * 0.46
	var px := rng.randf_range(-0.35, 0.35) * w
	var P := E + Vector2(px, D)
	var tries := 0
	while not WS.inside(alpha_img, P, 0.025) and tries < 10:
		D *= 0.86
		P = E + Vector2(px, D)
		tries += 1
	var M := A.lerp(P, 0.52) + Vector2(rng.randf_range(-0.01, 0.01), 0)
	var N := B.lerp(P, 0.46) + Vector2(rng.randf_range(-0.01, 0.01), 0)
	var K := M.lerp(N, 0.5) + Vector2(rng.randf_range(-0.012, 0.012), -0.025)
	var amp := b.size.x * 0.016
	var AM := _jag(A, M, 3, amp, rng)
	var MP := _jag(M, P, 3, amp, rng)
	var PN := _jag(P, N, 3, amp, rng)
	var NB := _jag(N, B, 3, amp, rng)
	var MK := _jag(M, K, 2, amp * 0.8, rng)
	var KN := _jag(K, N, 2, amp * 0.8, rng)
	var KE := _jag(K, E, 3, amp * 0.8, rng)
	var up := Vector2(0, -0.08)
	var bottom := _cat([MP, PN.slice(1), _rev(KN).slice(1), _rev(MK).slice(1, MK.size() - 1)])
	var left := _cat([A + up, AM, MK.slice(1), KE.slice(1), E + up])
	var right := _cat([E + up, _rev(KE), KN.slice(1), NB.slice(1), B + up])
	var hole := _cat([A + up, AM, MP.slice(1), PN.slice(1), NB.slice(1), B + up])
	hole_edge_uv = _cat([AM, MP.slice(1), PN.slice(1), NB.slice(1)])
	wf.fill_poly(hole, 1, 1.0)
	var defs := [
		{"poly": bottom, "edges": [_cat([MP, PN.slice(1)]), _cat([MK, KN.slice(1)])]},
		{"poly": left, "edges": [_cat([AM, MK.slice(1)]), KE]},
		{"poly": right, "edges": [_rev(KE), _cat([KN, NB.slice(1)])]},
	]
	piece_mat = Look.material(inst)
	piece_mat.set_shader_parameter("wear", ItemDB.art_layers(inst).wear * WEAR_K)
	var rests := [Vector2(372, 580), Vector2(908, 318), Vector2(900, 560)]
	if sgn > 0:
		rests = [Vector2(372, 580), Vector2(380, 300), Vector2(904, 560)]
	for i in defs.size():
		var d: Dictionary = defs[i]
		var poly_uv: PackedVector2Array = d.poly
		# centroid of the part that is actually on the item (for a natural grab point)
		var cen := Vector2.ZERO
		var k := 0
		for q in poly_uv:
			if WS.alpha_at(alpha_img, q) > 0.5 or q.y > E.y:
				cen += q
				k += 1
		cen = cen / maxf(1.0, k)
		var holder := Node2D.new()
		var shadow := Polygon2D.new()
		var poly := Polygon2D.new()
		var local := PackedVector2Array()
		var uvs := PackedVector2Array()
		for q in poly_uv:
			local.append((q - cen) * tex_w)
			uvs.append(q * tex_w)
		for pg in [shadow, poly]:
			pg.texture = art.texture
			pg.polygon = local
			pg.uv = uvs
		shadow.color = Color(0, 0, 0, 0.5)
		shadow.position = Vector2(7, 11) * tex_w / ITEM_PX
		poly.material = piece_mat
		holder.add_child(shadow)
		holder.add_child(poly)
		# the exposed bisque along the fresh break
		var lines: Array = []
		for e in d.edges:
			var ln := Line2D.new()
			var lp := PackedVector2Array()
			for q in e:
				if WS.alpha_at(alpha_img, q) > 0.5:
					lp.append((q - cen) * tex_w)
			if lp.size() < 2:
				ln.free()
				continue
			lines.append(ln)
			ln.points = lp
			ln.width = 3.2 * tex_w / ITEM_PX
			ln.default_color = chip_col.lightened(0.1)
			ln.joint_mode = Line2D.LINE_JOINT_ROUND
			holder.add_child(ln)
		shard_root.add_child(holder)
		var target := uv_to_screen(cen)
		var rest: Vector2 = rests[i]
		var rr := rng.randf_range(0.5, 1.1) * (1.0 if i % 2 == 0 else -1.0)
		var pc := {"node": holder, "shadow": shadow, "lines": lines, "poly_uv": poly_uv, "edges_uv": d.edges, "cen_uv": cen,
			"target": target, "rest": rest, "rest_rot": rr, "pos": target, "want": rest, "rot": 0.0, "placed": false,
			"v": 0.0, "lift": 0.0}
		pieces.append(pc)
		_sync_piece(pc)
		# it falls off onto the mat
		var tw := create_tween()
		tw.tween_interval(0.35 + 0.12 * i)
		tw.tween_method(func(tt: float):
			pc.pos = target.lerp(rest, tt) + Vector2(0, -60.0 * sin(tt * PI))
			pc.rot = rr * tt
			_sync_piece(pc), 0.0, 1.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(func(): PSfx.play("pop", 1.5 + 0.1 * i, -12.0))
	trem_amp = Fix.tremble(method, ez)
	_set_info("Three pieces. Drag each one back into the gap.")

func _sync_piece(pc: Dictionary) -> void:
	var h: Node2D = pc.node
	h.position = (pc.pos - item_rect.position) * tex_w / ITEM_PX
	h.rotation = pc.rot
	var lift: float = pc.lift
	h.scale = Vector2.ONE * (1.0 + 0.06 * lift)
	var sh: Polygon2D = pc.shadow
	sh.visible = not pc.placed
	sh.position = Vector2(7, 11) * (1.0 + 1.6 * lift) * tex_w / ITEM_PX

func _glue_tick(_d: float) -> void:
	if drag_i < 0:
		return
	var pc: Dictionary = pieces[drag_i]
	var tr := Vector2(sin(_t2 * 7.7) + 0.5 * sin(_t2 * 13.1 + 1.0), cos(_t2 * 6.3) + 0.5 * sin(_t2 * 11.7)) * trem_amp
	pc.pos = pc.want + tr
	var dist: float = pc.pos.distance_to(pc.target)
	pc.rot = pc.rest_rot * clampf((dist - 18.0) / 220.0, 0.0, 1.0) + sin(_t2 * 5.3) * 0.035 / ez
	_sync_piece(pc)

func _glue_tol() -> float:
	return Fix.place_tol(method, ez)

func _glue_press(p: Vector2) -> void:
	var best := -1
	var bd := 90.0
	for i in pieces.size():
		var pc: Dictionary = pieces[i]
		if pc.placed:
			continue
		var d: float = p.distance_to(pc.pos)
		if d < bd:
			bd = d
			best = i
	if best < 0:
		float_text("Pick up a piece", p, Palette.PAPER, 20)
		return
	drag_i = best
	var pc2: Dictionary = pieces[best]
	grab_off = pc2.pos - p
	if touch_lift > 0.0:
		grab_off = Vector2(0, -touch_lift)
	pc2.want = p + grab_off
	pc2.lift = 1.0
	shard_root.move_child(pc2.node, -1)
	PSfx.play("blip", 1.4, -12.0)

func _glue_drag(p: Vector2) -> void:
	if drag_i >= 0:
		pieces[drag_i].want = p + grab_off

func _glue_release() -> void:
	if drag_i < 0:
		return
	var i := drag_i
	drag_i = -1
	var pc: Dictionary = pieces[i]
	pc.lift = 0.0
	var off: Vector2 = pc.pos - pc.target
	var d := off.length()
	var tol := _glue_tol()
	if d > tol:
		# not close enough: it goes back down on the mat
		var tw := create_tween()
		var from: Vector2 = pc.pos
		var r0: float = pc.rot
		tw.tween_method(func(tt: float):
			pc.pos = from.lerp(pc.rest, tt)
			pc.rot = lerpf(r0, pc.rest_rot, tt)
			_sync_piece(pc), 0.0, 1.0, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		if d < tol * 3.0:
			float_text("Not quite. Line it up with the gap", pc.target + Vector2(0, -30), Palette.PAPER, 20)
		return
	var v := Fix.score_place(d, tol)
	var word := "Perfect fit!" if v >= 0.85 else ("Snug" if v >= 0.6 else ("Off a bit" if v >= 0.35 else "Crooked!"))
	pc.placed = true
	pc.v = v
	for ln in pc.lines:
		ln.visible = false
	var final_pos: Vector2 = pc.target + off * 0.35
	var final_rot: float = pc.rot * 0.4 + (0.0 if v > 0.6 else 0.04 * signf(off.x + 0.01))
	var tw2 := create_tween()
	var p0: Vector2 = pc.pos
	var rr0: float = pc.rot
	tw2.tween_method(func(tt: float):
		pc.pos = p0.lerp(final_pos, tt)
		pc.rot = lerpf(rr0, final_rot, tt)
		_sync_piece(pc), 0.0, 1.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	PSfx.play("pop", 0.8 + v * 0.4, -4.0)
	_score(v, word, pc.target)
	undo_fn = func():
		tw2.kill()
		stage -= 1
		pc.placed = false
		pc.v = 0.0
		pc.pos = pc.rest
		pc.rot = pc.rest_rot
		for ln in pc.lines:
			ln.visible = true
		_sync_piece(pc)
		set_note(str(WS.REPAIRS[method].blurb))
		_set_info("%d of %d pieces in." % [stage, pieces.size()])
		if job != null:
			job.unfit()
	if v < 0.35:
		shake_art(3.0)
	stage += 1
	if stage >= pieces.size() and job != null:
		job.fitted()
	elif stage >= pieces.size():
		_complete("All the pieces are back in. Clamp it and let the glue cure on the bench.")
		_set_info("Glue lines: %s." % _word(_quality()).to_lower())
	else:
		_set_info("%d of %d pieces in." % [stage, pieces.size()])

func _piece_xform(pc: Dictionary, q_uv: Vector2) -> Vector2:
	var local: Vector2 = (q_uv - pc.cen_uv) * ITEM_PX
	return pc.pos + local.rotated(pc.rot) * (1.0 + 0.06 * float(pc.lift))

func _glue_draw_under() -> void:
	# the fresh break edge on the body (bisque showing, a hairline of shadow) where pieces are missing
	if hole_edge_uv.size() > 1 and stage < pieces.size():
		var pts := PackedVector2Array()
		for q in hole_edge_uv:
			if WS.alpha_at(alpha_img, q) > 0.5:
				pts.append(uv_to_screen(q))
		if pts.size() > 1:
			under_fx.draw_polyline(pts, Color(chip_col.lightened(0.1), 0.95), 4.0, true)
			var sh := PackedVector2Array()
			for p in pts:
				sh.append(p + Vector2(0, 2.5))
			under_fx.draw_polyline(sh, Color(Palette.INK, 0.55), 1.6, true)

func _glue_draw() -> void:
	# seams on seated pieces: hairline when the fit was perfect, a dark line and glue ooze when not
	for pc in pieces:
		if not pc.placed:
			continue
		var v: float = pc.v
		for e in pc.edges_uv:
			var pts := PackedVector2Array()
			for q in e:
				if WS.alpha_at(alpha_img, q) > 0.5:
					pts.append(_piece_xform(pc, q))
			if pts.size() > 1:
				if v < 0.6 and method == "glue":
					# dried glue squeezed out of a gappy joint
					var ooze := PackedVector2Array()
					for q2 in pts:
						ooze.append(q2 + Vector2(0, 1.5))
					fx.draw_polyline(ooze, Color(0.86, 0.72, 0.4, 0.5), 2.0 + 6.0 * (0.6 - v), true)
				var fade := 1.0 - cure_k * (0.35 + 0.6 * v)
				if job != null:
					fade *= 1.0 - 0.85 * job.hidden
				fx.draw_polyline(pts, Color(Palette.INK, (0.1 + 0.7 * (1.0 - v)) * fade), 0.8 + 2.2 * (1.0 - v), true)
	if capturing:
		return
	# the target ghost while carrying a piece
	if drag_i >= 0:
		var pc2: Dictionary = pieces[drag_i]
		var gpts := PackedVector2Array()
		for q in pc2.edges_uv[0]:
			gpts.append(uv_to_screen(q))
		fx.draw_polyline(gpts, Color(Palette.GLOW, 0.35 + 0.25 * sin(_pulse_t * 6.0)), 3.0, true)
		var d: float = pc2.pos.distance_to(pc2.target)
		var tol := _glue_tol()
		var col := Palette.MONEY if d < tol * 0.4 else (Palette.BRASS_LIGHT if d < tol else Color(1, 1, 1, 0.5))
		fx.draw_arc(pc2.target, tol, 0, TAU, 40, Color(col, 0.5), 2.0, true)
		fx.draw_circle(pc2.target, 4, Color(col, 0.8))
	elif not complete:
		# gentle pulse on the pieces waiting on the mat
		for pc3 in pieces:
			if not pc3.placed:
				fx.draw_arc(pc3.pos, 54 + 4 * sin(_pulse_t * 4.0), 0, TAU, 36, Color(Palette.GLOW, 0.28), 2.0, true)

# =============================================================================================
# FILL & SAND — gouges coloured from the wood they're in; filler blends to the wood as you sand
# =============================================================================================
func _setup_fill() -> void:
	var rng := WS.rng_for(inst, "gouge")
	var picks: Array = []
	var cands: Array = WS.scatter(alpha_img, rng, 10, 0.12, 0.07)
	# prefer flat, mid-tone wood surfaces (not ink linework, not highlights) with room for a whole gouge
	cands.sort_custom(func(a, b): return _surface_score(a) > _surface_score(b))
	for c in cands:
		var ok := true
		for q in picks:
			if q.distance_to(c) < 0.16:
				ok = false
		if ok:
			picks.append(c)
		if picks.size() >= 2:
			break
	var dirt_k := float(inst.get("dirt", 0)) / 100.0
	var grime: Color = ItemDB.art_layers(inst).grime
	for p in picks:
		var wood := Look.art_color_avg(alpha_img, p, 0.025)
		wood = wood.lerp(wood * grime * 2.0, dirt_k * 0.35)
		wood.a = 1.0
		var L := rng.randf_range(54, 74)
		var w := rng.randf_range(13, 17)
		var shape := PackedVector2Array()
		var n := 8
		for i in n + 1:
			var tt := float(i) / n
			shape.append(Vector2((tt - 0.5) * L, -w * 0.5 * pow(sin(tt * PI), 0.6) + rng.randf_range(-1.5, 1.5) * sin(tt * PI)))
		for i in range(n - 1, 0, -1):
			var tt := float(i) / n
			shape.append(Vector2((tt - 0.5) * L, w * 0.5 * pow(sin(tt * PI), 0.6) + rng.randf_range(-1.5, 1.5) * sin(tt * PI)))
		gouges.append({"c": uv_to_screen(p), "a": rng.randf_range(-0.22, 0.22), "len": L, "w": w, "shape": shape,
			"fill": 0.0, "done": false, "proud": 0.0, "sand": 0.0, "wood": wood, "cav": wood.darkened(0.62)})
	_set_info("Hold your finger on a gouge to pack filler in. Let go when it's just proud of the surface.")

func _surface_score(uv: Vector2) -> float:
	var c := Look.art_color(alpha_img, uv)
	var l := c.get_luminance()
	var ink := Vector3(c.r, c.g, c.b).distance_to(Vector3(0.231, 0.165, 0.125)) < 0.16
	var half := Vector2(40.0 / ITEM_PX, 0)
	var ends := WS.alpha_at(alpha_img, uv - half) > 0.5 and WS.alpha_at(alpha_img, uv + half) > 0.5
	return (0.0 if ink else 1.0) - absf(l - 0.45) + (0.3 if WS.inside(alpha_img, uv, 0.08) else 0.0) - (0.0 if ends else 2.0)

func _gpoly(g: Dictionary, sx := 1.0, sy := 1.0, dy := 0.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for q in g.shape:
		out.append(g.c + Vector2(q.x * sx, q.y * sy + dy).rotated(g.a))
	return out

func _fill_band() -> Vector2:
	return Fix.fill_band(ez)

func _fill_tick(d: float) -> void:
	if filling >= 0:
		var g: Dictionary = gouges[filling]
		g.fill = minf(1.6, g.fill + d * 0.55)
		if int(_t2 * 8.0) % 2 == 0 and randf() < 0.3:
			PSfx.play("blip", 0.4 + g.fill * 0.2, -20.0)
	for p in dust:
		p.life -= d * 1.4
		p.p += p.v * d
		p.v.y += 220.0 * d
	dust = dust.filter(func(p): return p.life > 0.0)

func _fill_press(p: Vector2) -> void:
	if sand_phase:
		return
	for i in gouges.size():
		var g: Dictionary = gouges[i]
		if not g.done and p.distance_to(g.c) < g.len * 0.6 + 26:
			filling = i
			return
	float_text("Hold on one of the gouges", p, Palette.PAPER, 20)

func _fill_release() -> void:
	if filling < 0:
		return
	var g: Dictionary = gouges[filling]
	filling = -1
	g.done = true
	var band := _fill_band()
	var v := 0.0
	var word := ""
	v = Fix.score_hold(g.fill, band.x, band.y)
	if v >= 1.0:
		word = "Just right"
	elif g.fill < band.x:
		word = "Underfilled" if g.fill < 0.8 else "Bit shy"
	else:
		word = "Too much!"
		g.proud = g.fill - band.y
	g["fq"] = v
	_score(v, word, g.c)
	undo_fn = func():
		g.done = false
		g.fill = 0.0
		g.proud = 0.0
		sand_phase = false
		set_note(str(WS.REPAIRS.fill.blurb))
		_set_info("Fill that one again.")
	PSfx.play("pop", 0.7, -6.0)
	var all_done := true
	for gg in gouges:
		if not gg.done:
			all_done = false
	if all_done:
		sand_phase = true
		set_note("Now sand it flush. Drag back and forth across the filler, along the grain. Easy pressure.")
		_set_info("Long, even strokes. Racing the paper gouges the wood.")

func _fill_drag(p: Vector2, rel: Vector2) -> void:
	if not sand_phase or complete:
		return
	var near := false
	for g in gouges:
		if p.distance_to(g.c) < g.len * 0.7 + 30:
			near = true
	if not near:
		return
	var spd := rel.length() / maxf(get_process_delta_time(), 0.001)
	var L := rel.length()
	sand_total += L
	undo_fn = Callable()   # sanding has started: the fill stays as it is
	if btn_over != null:
		btn_over.disabled = true
	var too_fast := spd > 2600.0 * ez
	if too_fast:
		sand_bad += L
		if randf() < 0.08:
			float_text("Too hard!", p + Vector2(0, -40), Palette.ROSE, 20)
			shake_art(2.0)
	for g in gouges:
		if p.distance_to(g.c) < g.len * 0.7 + 30:
			g.sand = minf(1.0, g.sand + L / (700.0 * (1.0 + g.proud * 2.0)))
	if randf() < 0.6:
		dust.append({"p": p + Vector2(randf_range(-20, 20), randf_range(-6, 6)), "v": Vector2(randf_range(-60, 60), randf_range(-80, -20)), "life": 1.0})
	var all_sanded := true
	for g in gouges:
		if g.sand < 1.0:
			all_sanded = false
	_set_info("Sanded %d%%" % int(_sand_progress() * 100))
	if all_sanded:
		var smooth := clampf(1.0 - sand_bad / maxf(1.0, sand_total) * 1.6, 0.15, 1.0)
		_score(smooth, "Flush" if smooth > 0.8 else ("Rough" if smooth > 0.5 else "Gouged"), gouges[0].c)
		fill_q = _quality()
		undo_fn = func():
			sand_bad = 0.0
			sand_total = 0.0
			fill_q = 1.0
			for g in gouges:
				g.sand = 0.0
			set_note("Sand it again. Drag back and forth across the filler, along the grain. Easy pressure.")
		_complete("Filled and sanded. A wipe of finish and it needs time to harden on the bench.")

func _sand_progress() -> float:
	var s := 0.0
	for g in gouges:
		s += g.sand
	return s / maxf(1.0, gouges.size())

## Tracker #8: while you hold a gouge your finger hides it and its little gauge, so a big copy of
## the gauge floats well above it with the "just right" band and a live level.
func _draw_big_fill_gauge(g: Dictionary, band: Vector2) -> void:
	var w := 300.0
	var h := 34.0
	var pos := Vector2(g.c.x - w * 0.5, g.c.y - g.w - 150.0)
	pos.x = clampf(pos.x, 40.0, size.x - w - 40.0)
	pos.y = clampf(pos.y, 110.0, size.y - h - 40.0)
	var r := Rect2(pos, Vector2(w, h))
	Palette.draw_round_rect(fx, r.grow_individual(8, 38, 8, 8), 14, Color(Palette.INK, 0.8))   # the words too: they lie over the piece
	Palette.draw_round_rect(fx, r, 10, Palette.PAPER_DARK, Palette.INK, 2)
	var to_x := func(v: float) -> float: return r.position.x + r.size.x * clampf(v / 1.6, 0, 1)
	fx.draw_rect(Rect2(to_x.call(band.x), r.position.y + 3, to_x.call(band.y) - to_x.call(band.x), h - 6), Color(Palette.MONEY, 0.85))
	var fxp: float = to_x.call(g.fill)
	fx.draw_rect(Rect2(r.position.x + 3, r.position.y + 7, fxp - r.position.x - 3, h - 14), Color("#e9d6ab"))
	fx.draw_line(Vector2(fxp, r.position.y - 4), Vector2(fxp, r.end.y + 4), Palette.INK, 3.0, true)
	var lab := "Let go in the green" if g.fill < band.x else ("NOW!" if g.fill <= band.y else "Too much")
	var col := Palette.PAPER if g.fill < band.x else (Palette.MONEY.lightened(0.4) if g.fill <= band.y else Palette.ROSE.lightened(0.3))
	fx.draw_string(Palette.font_ui_black, Vector2(r.position.x, r.position.y - 14), lab, HORIZONTAL_ALIGNMENT_CENTER, w, 20, col)

func _fill_draw() -> void:
	var band := _fill_band()
	for i in gouges.size():
		var g: Dictionary = gouges[i]
		var sand: float = g.sand
		var wood: Color = g.wood
		var hidden := 0.0     # how far the gouge has disappeared into the wood
		if g.fill > 0.0:
			hidden = clampf(minf(g.fill, 1.0) * sand, 0.0, 1.0)
		var vis := 1.0 - hidden * (0.55 + 0.45 * fill_q)
		# the gouge itself, shaded from the wood it's cut into
		var cav := _gpoly(g)
		fx.draw_colored_polygon(cav, g.cav)
		# lamp-lit raw wood on the lower inner wall + a splintery lip
		var wall := PackedVector2Array()
		var n: int = g.shape.size()
		var half := n / 2 + 1
		for k in range(half - 1, n):
			wall.append(cav[k])
		wall.append(cav[0])
		var inner := PackedVector2Array()
		for k in range(half - 1, n):
			var q: Vector2 = g.shape[k]
			inner.append(g.c + Vector2(q.x * 0.92, q.y * 0.25).rotated(g.a))
		inner.append(g.c + Vector2(g.shape[0].x * 0.92, 0).rotated(g.a))
		for k in range(inner.size() - 1, -1, -1):
			wall.append(inner[k])
		if wall.size() >= 3:
			fx.draw_colored_polygon(wall, chip_col.lerp(wood, 0.35))
		var top := PackedVector2Array()
		for k in range(0, half):
			top.append(cav[k] + Vector2(0, 2).rotated(g.a))
		fx.draw_polyline(top, Color(0, 0, 0, 0.45), 2.5, true)
		# filler
		if g.fill > 0.0:
			var f: float = minf(g.fill, 1.0)
			var mound := maxf(0.0, g.fill - 1.0) * (1.0 - sand)
			var sx := f * (1.0 + mound * 0.35)
			var sy := f * (1.0 + mound * 1.6)
			var putty := Color("#e9d6ab").lerp(wood, clampf(sand * (0.75 + 0.25 * fill_q), 0, 1))
			var fp := _gpoly(g, sx, sy, -mound * 2.0)
			fx.draw_colored_polygon(fp, putty)
			if mound > 0.01:
				var hl := PackedVector2Array()
				for k in range(1, half - 1):
					var q2: Vector2 = g.shape[k]
					hl.append(g.c + Vector2(q2.x * sx * 0.8, q2.y * sy * 0.55 - mound * 2.0).rotated(g.a))
				fx.draw_polyline(hl, Color(1, 1, 1, 0.55 * (1.0 - sand)), 2.0, true)
			# sanding scuffs along the grain
			if sand > 0.02 and sand < 0.995:
				for k in 4:
					var yy: float = (k - 1.5) * g.w * 0.18
					var a0: Vector2 = g.c + Vector2(-g.len * 0.42, yy).rotated(g.a)
					var a1: Vector2 = g.c + Vector2(g.len * 0.42, yy).rotated(g.a)
					fx.draw_line(a0, a1, Color(1, 0.97, 0.88, 0.35 * sin(sand * PI)), 1.0, true)
		# outline of the gouge fades out as it's filled & sanded flush
		var ol := cav.duplicate()
		ol.append(cav[0])
		fx.draw_polyline(ol, Color(Palette.INK, 0.85 * vis), 2.0, true)
		# tiny splinters at the ends while it's still open
		if g.fill < 0.2:
			for sgn in [-1.0, 1.0]:
				var e: Vector2 = g.c + Vector2(sgn * g.len * 0.5, 0).rotated(g.a)
				fx.draw_line(e, e + Vector2(sgn * 7, -3).rotated(g.a), Color(Palette.INK, 0.7), 1.5, true)
				fx.draw_line(e, e + Vector2(sgn * 6, 4).rotated(g.a), Color(chip_col, 0.9), 1.5, true)
		if capturing or not gouge_hints:
			continue
		if not g.done and not sand_phase:
			# fill gauge beside the gouge
			var gr := Rect2(g.c + Vector2(g.len * 0.5 + 22, -46), Vector2(16, 92))
			Palette.draw_round_rect(fx, gr.grow(3), 8, Color(Palette.INK, 0.6))
			Palette.draw_round_rect(fx, gr, 6, Palette.PAPER_DARK, Palette.INK, 2)
			var to_y := func(v: float) -> float: return gr.end.y - gr.size.y * clampf(v / 1.6, 0, 1)
			fx.draw_rect(Rect2(gr.position.x + 2, to_y.call(band.y), gr.size.x - 4, to_y.call(band.x) - to_y.call(band.y)), Color(Palette.MONEY, 0.85))
			var fy: float = to_y.call(g.fill)
			fx.draw_rect(Rect2(gr.position.x + 3, fy, gr.size.x - 6, gr.end.y - fy - 2), Color("#e9d6ab"))
			if filling == i:
				fx.draw_arc(g.c, g.len * 0.6 + 10, 0, TAU, 40, Color(Palette.GLOW, 0.7), 3.0, true)
				_draw_big_fill_gauge(g, band)
			else:
				fx.draw_arc(g.c, g.len * 0.6 + 10, 0, TAU, 40, Color(1, 1, 1, 0.25 + 0.2 * sin(_pulse_t * 4.0)), 2.0, true)
		elif sand_phase and sand < 1.0 and not complete:
			var a0: Vector2 = g.c + Vector2(-g.len * 0.7, g.w + 10).rotated(g.a)
			var a1: Vector2 = g.c + Vector2(g.len * 0.7, g.w + 10).rotated(g.a)
			fx.draw_line(a0, a1, Color(1, 1, 1, 0.3 + 0.2 * sin(_pulse_t * 4.0)), 2.0, true)
			for sgn2 in [-1.0, 1.0]:
				var tip: Vector2 = a1 if sgn2 > 0 else a0
				fx.draw_line(tip, tip + Vector2(-sgn2 * 9, -6).rotated(g.a), Color(1, 1, 1, 0.45), 2.0, true)
				fx.draw_line(tip, tip + Vector2(-sgn2 * 9, 6).rotated(g.a), Color(1, 1, 1, 0.45), 2.0, true)
	for p in dust:
		fx.draw_circle(p.p, 2.5, Color("#e3c48e", p.life))

# =============================================================================================
# POLISH — tarnish painted into the metal (work mask); rubbing lifts it and burnishes a sheen
# =============================================================================================
func _setup_polish() -> void:
	var rng := WS.rng_for(inst, "tarnish")
	var pts: Array = WS.scatter(alpha_img, rng, 3, 0.2, 0.05)
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi()
	noise.frequency = 0.09
	# an overall dull film, heavier blotches where it's really dark
	for y in MASK_N:
		for x in MASK_N:
			var i := y * MASK_N + x
			if inside_px[i] == 0:
				continue
			var c: Color = wm.img.get_pixel(x, y)
			c.r = 1.0 - clampf(0.42 + 0.22 * noise.get_noise_2d(x, y), 0.0, 1.0)
			wm.img.set_pixel(x, y, c)
	for p in pts:
		var r_px := rng.randf_range(36, 48)
		var r_uv := r_px / ITEM_PX
		var idx := PackedInt32Array()
		var init := 0.0
		var cx: float = p.x * MASK_N
		var cy: float = p.y * MASK_N
		var rr := r_uv * MASK_N * 1.25
		for y in range(maxi(0, int(cy - rr)), mini(MASK_N - 1, int(cy + rr)) + 1):
			for x in range(maxi(0, int(cx - rr)), mini(MASK_N - 1, int(cx + rr)) + 1):
				var i2 := y * MASK_N + x
				if inside_px[i2] == 0:
					continue
				var d := Vector2(x - cx, y - cy).length() / rr
				if d > 1.0:
					continue
				var t := (1.0 - d * d) * (0.75 + 0.5 * noise.get_noise_2d(x * 2.0, y * 2.0))
				var c: Color = wm.img.get_pixel(x, y)
				c.r = minf(c.r, 1.0 - clampf(0.3 + t * 1.1, 0.0, 1.0))
				wm.img.set_pixel(x, y, c)
				if d < 0.85:
					idx.append(i2)
					init += 1.0 - c.r
		spots.append({"good": 0.0, "total": 0.0, "c": uv_to_screen(p), "r": r_px, "uv": p, "idx": idx, "init": maxf(init, 1.0), "left": 1.0, "done": false, "work": 0.0, "time": 0.0})
	wm.dirty = true
	tarnish0 = wm.img.duplicate()
	speed_meter = add_meter("Rubbing speed", Palette.TEAL)
	speed_meter.marks = [[0.3, 0.7, Color(Palette.MONEY, 0.45)]]
	note_extra.move_child(speed_meter, 0)
	_set_info("Circle each dark patch until it shines. Keep the needle in the green.")

func _spot_left(s: Dictionary) -> float:
	var acc := 0.0
	for i in s.idx:
		acc += 1.0 - wm.img.get_pixel(i % MASK_N, i / MASK_N).r
	return acc / float(s.init)

## Nearest unfinished patch whose rub zone contains p (-1 if none).
func _polish_pick(p: Vector2) -> int:
	var best := -1
	var bd := INF
	for i in spots.size():
		var s: Dictionary = spots[i]
		if s.done:
			continue
		var d := p.distance_to(s.c)
		if d < s.r + 34.0 and d < bd:
			bd = d
			best = i
	return best

func _polish_press(p: Vector2) -> void:
	_ang_spot = _polish_pick(p)
	_ang_t = Time.get_ticks_usec()
	if _ang_spot >= 0:
		_ang_last = (p - spots[_ang_spot].c).angle()

## Work needed per patch, in radians of in-band circling (~3 slow turns; tools & perk shorten it).
func _polish_need() -> float:
	return TAU * 3.2 / ez

func _polish_drag(p: Vector2, _rel: Vector2) -> void:
	if complete:
		return
	# the cloth stays on the patch you started on until you lift it: neighbours can't steal the work
	if _ang_spot < 0 or spots[_ang_spot].done:
		var pick := _polish_pick(p)
		if pick < 0:
			return
		_ang_spot = pick
		_ang_last = (p - spots[pick].c).angle()
		_ang_t = Time.get_ticks_usec()
		return
	var best := _ang_spot
	var s2: Dictionary = spots[best]
	if p.distance_to(s2.c) > s2.r + 70.0:
		return   # wandered off the patch: no work, no swirls
	var ang: float = (p - s2.c).angle()
	var da := wrapf(ang - _ang_last, -PI, PI)
	_ang_last = ang
	# real elapsed time between strokes, so the speed reads true at any frame rate
	var now := Time.get_ticks_usec()
	var dt := clampf(float(now - _ang_t) / 1000000.0, 0.004, 0.25)
	_ang_t = now
	_ang_idle = 0.0
	_ang_speed = lerpf(_ang_speed, absf(da) / dt, 0.35)
	var lo := 2.5
	var hi := Fix.polish_hi(ez)
	s2.total += dt
	var good := _ang_speed >= lo and _ang_speed <= hi
	if good:
		s2.good += dt
	elif _ang_speed > hi and randf() < 0.25:
		swirl.append([s2.c + Vector2(randf_range(-10, 10), randf_range(-10, 10)), randf_range(8, s2.r), randf() * TAU, best])
		if swirl.size() > 50:
			swirl.pop_front()
	# effort on this patch: full credit in the band, partial when rushing or dawdling
	var credit := absf(da) * (1.0 if good else 0.45)
	s2.work = float(s2.work) + credit
	s2.time = float(s2.time) + dt
	# lift tarnish under the cloth and burnish a sheen there
	var uv := screen_to_uv(p)
	var rate := clampf(absf(da) * 0.5 * ez, 0.0, 0.35)
	wm.brush(uv, 30.0 / ITEM_PX, 0, 1.0, rate, inside_px)
	wf.brush(uv, 30.0 / ITEM_PX, 0, 0.75 if good else 0.4, rate * 0.6, inside_px)
	# the whole patch brightens with effort too, so no stray pixel outside the cloth can block it
	var prog := clampf(float(s2.work) / _polish_need(), 0.0, 1.0)
	if randf() < 0.5:
		wm.brush(s2.uv, s2.r * 1.25 / ITEM_PX, 0, 1.0, prog * 0.06, inside_px)
	s2.left = minf(_spot_left(s2) if Engine.get_process_frames() % 3 == 0 else float(s2.left), 1.0 - prog * 0.9)
	# done on effort, or once the mask is bright, or (fail-safe) after enough steady rubbing time
	if prog >= 1.0 or s2.left <= 0.12 or (float(s2.time) > 7.0 / ez and float(s2.work) > _polish_need() * 0.35):
		s2.done = true
		s2.left = 0.0
		wm.brush(s2.uv, s2.r * 1.25 / ITEM_PX, 0, 1.0, 1.0, inside_px)
		wf.brush(s2.uv, s2.r * 1.1 / ITEM_PX, 0, 0.6, 0.35, inside_px)
		PSfx.play("chime", 1.2 + 0.1 * best, -8.0)
		_ang_spot = -1
		var bad := swirl.filter(func(w): return int(w[3]) == best).size()
		var pq := Fix.score_polish(float(s2.good) / maxf(0.01, float(s2.total)), bad)
		_score(pq, "Mirror finish" if pq > 0.8 else ("Bright" if pq > 0.5 else "Swirly"), s2.c)
		undo_fn = _polish_undo.bind(best)
		var left := 0
		for ss in spots:
			if not ss.done:
				left += 1
		if left == 0:
			var q := _quality()
			# buff the whole piece: the dull film lifts everywhere, sheen to match the workmanship
			var sheen := 0.3 + 0.5 * q
			for y in MASK_N:
				for x in MASK_N:
					var i3 := y * MASK_N + x
					if inside_px[i3] == 0:
						continue
					var c: Color = wm.img.get_pixel(x, y)
					c.r = 1.0
					wm.img.set_pixel(x, y, c)
					var c2: Color = wf.img.get_pixel(x, y)
					c2.r = lerpf(c2.r, sheen, 0.6)
					wf.img.set_pixel(x, y, c2)
			wm.dirty = true
			wf.dirty = true
			look_mat.set_shader_parameter("shine", 1.0)
			_set_info("Every patch shining.")
			_complete("Polished and buffed. A coat of wax needs to set on the bench.")
		else:
			_set_info("%d patch%s to go." % [left, "" if left == 1 else "es"])
	else:
		_set_info("This patch: %d%% bright" % int(round(prog * 100.0)))

## A do-over brings the tarnish back on that patch and takes its swirls away.
func _polish_undo(i: int) -> void:
	var s: Dictionary = spots[i]
	s.done = false
	s.left = 1.0
	s.work = 0.0
	s.time = 0.0
	s.good = 0.0
	s.total = 0.0
	swirl = swirl.filter(func(w): return int(w[3]) != i)
	var c: Vector2 = s.uv * MASK_N
	var r: float = s.r * 1.3 / ITEM_PX * MASK_N
	for y in range(maxi(0, int(c.y - r)), mini(MASK_N - 1, int(c.y + r)) + 1):
		for x in range(maxi(0, int(c.x - r)), mini(MASK_N - 1, int(c.x + r)) + 1):
			if Vector2(x, y).distance_to(c) <= r:
				var px: Color = wm.img.get_pixel(x, y)
				px.r = tarnish0.get_pixel(x, y).r
				wm.img.set_pixel(x, y, px)
	wm.dirty = true
	set_note(str(WS.REPAIRS.polish.blurb))
	_set_info("That patch again, slow and even.")

func _polish_tick(d: float) -> void:
	# the needle only falls back once the cloth actually stops moving
	_ang_idle += d
	if _ang_idle > 0.18:
		_ang_speed = maxf(0.0, _ang_speed - d * 14.0)
	if speed_meter:
		speed_meter.value = clampf(_ang_speed / (Fix.polish_hi(ez) / 0.7), 0, 1)
		var w := "Steady"
		if _ang_speed < 2.5:
			w = "Slow"
		elif _ang_speed > Fix.polish_hi(ez):
			w = "Too fast!"
		speed_meter.word = w
		speed_meter.col = Palette.DANGER if w == "Too fast!" else Palette.TEAL
		speed_meter.queue_redraw()

func _polish_draw() -> void:
	for s in spots:
		if s.done or capturing:
			continue
		# circular arrow hint around each patch still to do
		fx.draw_arc(s.c, s.r + 14, _pulse_t * 2.0, _pulse_t * 2.0 + PI * 1.3, 24, Color(Palette.BRASS_LIGHT, 0.6), 3.0, true)
		var tip: Vector2 = s.c + Vector2.from_angle(_pulse_t * 2.0 + PI * 1.3) * (s.r + 14)
		var tang := Vector2.from_angle(_pulse_t * 2.0 + PI * 1.3 + PI * 0.5)
		fx.draw_colored_polygon(PackedVector2Array([tip + tang * 8, tip - tang * 2 + (tip - s.c).normalized() * 6, tip - tang * 2 - (tip - s.c).normalized() * 6]), Color(Palette.BRASS_LIGHT, 0.6))
	for w in swirl:
		fx.draw_arc(w[0], w[1], w[2], w[2] + 1.6, 12, Color(1, 1, 1, 0.3), 1.0, true)

# =============================================================================================
# MEND — the tear is cut through the paper; tape closes it as it goes
# =============================================================================================
func _setup_mend() -> void:
	var rng := WS.rng_for(inst, "tear")
	var b := item_bounds
	var y := b.position.y + b.size.y * rng.randf_range(0.4, 0.6)
	var pts := PackedVector2Array()
	var x0 := b.position.x + b.size.x * 0.12
	var x1 := b.end.x - b.size.x * 0.12
	var n := 9
	for i in n:
		var x := lerpf(x0, x1, float(i) / (n - 1))
		var yy := y + rng.randf_range(-0.03, 0.03) + sin(i * 1.3) * 0.018
		var uv := Vector2(x, yy)
		var tries := 0
		while not WS.inside(alpha_img, uv, 0.01) and tries < 10:
			uv.y += 0.02 * (1 if tries % 2 == 0 else -2)
			tries += 1
		pts.append(uv_to_screen(uv))
	tear = pts
	tear_len = 0.0
	for i in range(1, tear.size()):
		tear_len += tear[i].distance_to(tear[i - 1])
	# cut it: a ragged split through the art (a little wider in the middle, where it gapes)
	var fine := PackedVector2Array()
	var s := 0.0
	while s <= tear_len:
		var q := _tear_point(s)
		var nrm := Vector2(0, 1)
		fine.append(q + nrm * rng.randf_range(-1.6, 1.6))
		s += 6.0
	for i in range(1, fine.size()):
		var mid := 1.0 - absf(float(i) / fine.size() - 0.5) * 2.0
		wf.stroke(PackedVector2Array([screen_to_uv(fine[i - 1]), screen_to_uv(fine[i])]), (1.6 + 2.6 * mid) / ITEM_PX, 1, 1.0)
	# torn fibres along both lips
	for i in range(0, fine.size(), 1):
		for sgn in [-1.0, 1.0]:
			if rng.randf() < 0.75:
				var mid2 := 1.0 - absf(float(i) / fine.size() - 0.5) * 2.0
				fibres.append([fine[i] + Vector2(rng.randf_range(-3, 3), sgn * (1.5 + 2.6 * mid2)), Vector2(rng.randf_range(-0.6, 0.6), sgn).normalized(), rng.randf_range(2.0, 5.0)])
	_set_info("Start at the green dot and drag along the tear.")

func _mend_tol() -> float:
	return Fix.trace_tol("mend", ez)

## distance from p to the tear and arc-length position of the closest point
func _tear_proj(p: Vector2) -> Vector2:
	var best := 1e9
	var best_s := 0.0
	var acc := 0.0
	for i in range(1, tear.size()):
		var a := tear[i - 1]
		var b := tear[i]
		var ab := b - a
		var tt := clampf((p - a).dot(ab) / ab.length_squared(), 0, 1)
		var q := a + ab * tt
		var dd := p.distance_to(q)
		if dd < best:
			best = dd
			best_s = acc + ab.length() * tt
		acc += ab.length()
	return Vector2(best, best_s)

func _tear_point(s: float) -> Vector2:
	var acc := 0.0
	for i in range(1, tear.size()):
		var L := tear[i].distance_to(tear[i - 1])
		if acc + L >= s:
			return tear[i - 1].lerp(tear[i], (s - acc) / L)
		acc += L
	return tear[tear.size() - 1]

func _mend_drag(p: Vector2, _rel: Vector2) -> void:
	if complete:
		return
	var pr := _tear_proj(p)
	if pr.y < tape_prog - 10.0 or pr.y > tape_prog + 60.0:
		return
	var tol := _mend_tol()
	if pr.x > tol * 3.0:
		return
	if pr.y > tape_prog:
		var adv := pr.y - tape_prog
		tape_prog = pr.y
		dev_sum += clampf(pr.x / tol, 0, 2) * adv
		dev_n += int(adv)
		tape_pts.append(p)
		if pr.x > tol and randf() < 0.4:
			wrinkles.append(p)
		# the tear closes behind the tape
		var seg := PackedVector2Array()
		var s := closed_upto
		while s < tape_prog:
			seg.append(screen_to_uv(_tear_point(s)))
			s += 5.0
		seg.append(screen_to_uv(_tear_point(tape_prog)))
		if seg.size() > 1:
			wf.stroke(seg, 7.0 / ITEM_PX, 1, 0.0)
		closed_upto = tape_prog
		_set_info("Taped %d%%" % int(tape_prog / tear_len * 100))
		if tape_prog >= tear_len - 6.0:
			var avg := dev_sum / maxf(1.0, float(dev_n))
			var q := Fix.score_trace(avg)
			_score(q, "Dead straight" if q > 0.85 else ("Neat" if q > 0.6 else "Wrinkly"), tear[tear.size() - 1])
			_complete("Taped along the whole tear. It needs pressing under weights on the bench.")

## Fibres along the open part of the tear, from `from` on.
func _draw_fibres(from: float) -> void:
	for f in fibres:
		if _tear_proj(f[0]).y >= from:
			fx.draw_line(f[0], f[0] + f[1] * f[2], Color(0.98, 0.95, 0.86, 0.85), 1.2, true)

func _mend_draw() -> void:
	if tear.size() < 2:
		return
	if touch_lift > 0.0 and mend_cursor != Vector2.INF and not complete:
		# where the tape is going down (it sits above the finger on a phone)
		fx.draw_arc(mend_cursor, 14, 0, TAU, 24, Palette.PAPER, 3.0, true)
		fx.draw_circle(mend_cursor, 3.5, Palette.ROSE)
	_draw_fibres(closed_upto)
	if capturing and not complete:
		return
	# guide dots ahead
	var s := tape_prog + 18.0
	while s < tear_len and not complete:
		fx.draw_circle(_tear_point(s) + Vector2(0, -12), 2.5, Color(1, 1, 1, 0.5))
		s += 18.0
	# tape laid so far: translucent archival tissue
	if tape_pts.size() > 1:
		fx.draw_polyline(tape_pts, Color("#f6ecc8", 0.42), 24.0, true)
		var e1 := PackedVector2Array()
		var e2 := PackedVector2Array()
		for p in tape_pts:
			e1.append(p + Vector2(0, -12))
			e2.append(p + Vector2(0, 12))
		fx.draw_polyline(e1, Color(1, 1, 1, 0.35), 1.2, true)
		fx.draw_polyline(e2, Color(0.5, 0.42, 0.3, 0.3), 1.2, true)
	for w in wrinkles:
		fx.draw_line(w + Vector2(-6, -4), w + Vector2(6, 4), Color(Palette.INK, 0.35), 1.5)
	if not complete:
		var head := _tear_point(tape_prog)
		fx.draw_circle(head, 12 + 3 * sin(_pulse_t * 5.0), Color(Palette.MONEY, 0.45))
		fx.draw_circle(head, 7, Palette.MONEY)
		fx.draw_arc(head, _mend_tol(), 0, TAU, 28, Color(1, 1, 1, 0.3), 1.5, true)

# =============================================================================================
# STITCH — a seam has split: tap along it and each tap draws its stretch shut and sews it
# =============================================================================================
func _art_to_screen(p: Vector2) -> Vector2:
	return uv_to_screen(p / Seams.ART)

func _setup_stitch() -> void:
	var rng := WS.rng_for(inst, "stitch")
	var sd := Seams.seam(str(inst.get("id", "")), alpha_img, item_bounds)
	seam_pts = PackedVector2Array()
	for p in Seams.smooth(sd.path):
		seam_pts.append(_art_to_screen(p))
	seam_len = Seams.length(seam_pts)
	for i in STITCHES:
		stitch_pts.append(Seams.at(seam_pts, seam_len * (i + 0.5) / STITCHES))
	# the split gapes in the middle and closes to nothing at the ends
	var k := ITEM_PX / Seams.ART
	var last := seam_pts.size() - 1
	for i in seam_pts.size():
		var nrm := (seam_pts[mini(last, i + 1)] - seam_pts[maxi(0, i - 1)]).orthogonal().normalized()
		if nrm.y > 0.0 or (is_zero_approx(nrm.y) and nrm.x < 0.0):
			nrm = -nrm   # towards the top of the picture
		var half := 6.4 * k * pow(sin(PI * float(i) / last), 0.6) * rng.randf_range(0.8, 1.1)
		seam_lips.append([nrm, half, rng.randf_range(-0.6, 0.6), rng.randf_range(-0.6, 0.6)])
	# colours come from the cloth either side of the split
	var acc := Color(0, 0, 0, 1)
	var n := 0
	for i in range(0, seam_pts.size(), 3):
		for sgn in [-1.0, 1.0]:
			acc += Look.art_color_avg(alpha_img, screen_to_uv(seam_pts[i] + seam_lips[i][0] * sgn * 9.0 * k), 0.012)
			n += 1
	var cloth := Color(acc.r / n, acc.g / n, acc.b / n)
	seam_in = Color(str(sd.inside)) if sd.has("inside") else cloth.darkened(0.68)
	seam_lip = cloth.lightened(0.45)
	cloth_col = cloth
	thread_col = Color(str(sd.thread)) if sd.has("thread") else Seams.thread_for(cloth)
	_next_period()
	ring_t = -0.6
	stitch_armed = false
	_set_info("Tap anywhere when you're ready. Then tap each point as the ring closes on it.")

## The needle's pace: an unsteady hand never keeps quite the same one.
func _next_period() -> void:
	var uneven := clampf(0.3 * (1.35 - ez), 0.0, 0.2)
	ring_period = 1.5 * (1.0 + 0.3 * (ez - 1.0)) * randf_range(1.0 - uneven, 1.0 + uneven)

func _stitch_tick(d: float) -> void:
	if complete or stitch_idx >= stitch_pts.size() or not stitch_armed:
		return
	ring_t += d / ring_period
	if ring_t > 1.15:
		stitch_res.append(0.15)
		_score(0.15, "Missed", stitch_pts[stitch_idx])
		_stitch_next()

func _stitch_press(p: Vector2) -> void:
	if not stitch_armed and not complete:
		stitch_armed = true
		ring_t = -0.9
		PSfx.play("blip", 1.0, -8.0)
		_set_info("Here comes the first stitch. Tap it as the ring closes.")
		return
	if complete or stitch_idx >= stitch_pts.size() or ring_t < 0.0:
		return
	var target: Vector2 = stitch_pts[stitch_idx]
	if p.distance_to(target) > 70.0:
		return
	var v := Fix.score_tap(absf(ring_t - 1.0) * ring_period, ez)
	var word := "Perfect" if v >= 1.0 else ("Good" if v >= 0.6 else "Loose")
	stitch_res.append(v)
	PSfx.play("pop", 0.9 + v * 0.4, -6.0)
	_score(v, word, target)
	_stitch_next()

func _stitch_next() -> void:
	stitch_idx += 1
	ring_t = -0.15
	_next_period()
	undo_fn = func():
		stitch_idx -= 1
		stitch_res.pop_back()
		ring_t = -0.9
		_set_info("Unpicked. Stitch %d again." % (stitch_idx + 1))
	if stitch_idx >= stitch_pts.size():
		_complete("All stitched. Knot it off and it's ready.")
	else:
		_set_info("Stitch %d of %d" % [stitch_idx + 1, stitch_pts.size()])

## How far open the split still is at `s` (0 = drawn shut, 1 = as found). A loose stitch leaves a gap.
func _seam_open(s: float) -> float:
	var stretch := seam_len / STITCHES
	var i := int(s / stretch)
	if i < stitch_idx:
		return 0.0 if float(stitch_res[mini(i, stitch_res.size() - 1)]) >= 0.6 else 0.3
	# the cloth is pulled in towards the last stitch
	return 1.0 if stitch_idx == 0 else clampf(0.3 + (s - stretch * stitch_idx) / stretch, 0.0, 1.0)

## Draw in step with the art while it pops in, shakes or bounces, so the work never slides off it.
## (The snapshots draw the art at rest.)
func _follow_art() -> void:
	if capturing:
		fx.draw_set_transform(Vector2.ZERO)
		return
	var origin := art.position + art.pivot_offset * (Vector2.ONE - art.scale)
	fx.draw_set_transform(origin - item_rect.position * art.scale, 0.0, art.scale)

func _stitch_draw() -> void:
	_follow_art()
	_draw_split()
	_draw_stitches()

## The split as far as it's still open: what's behind the cloth, two raw edges, frayed threads.
func _draw_split() -> void:
	var k := ITEM_PX / Seams.ART
	# the split: what's behind the cloth, then the two raw edges
	var up := PackedVector2Array()
	var dn := PackedVector2Array()
	for i in seam_pts.size():
		var lip: Array = seam_lips[i]
		var o := _seam_open(seam_len * i / (seam_pts.size() - 1))
		up.append(seam_pts[i] + lip[0] * (lip[1] * o + lip[2]))
		dn.append(seam_pts[i] - lip[0] * (lip[1] * o + lip[3]))
	var ink := Color(Palette.INK, 0.85)
	fx.draw_polyline(seam_pts, Color(Palette.INK, 0.55), 1.8, true)   # the join once it's shut
	for i in range(1, seam_pts.size()):
		var gap := minf(up[i].distance_to(dn[i]), up[i - 1].distance_to(dn[i - 1]))
		if gap < 1.6:
			continue
		fx.draw_primitive(PackedVector2Array([up[i - 1], up[i], dn[i], dn[i - 1]]), PackedColorArray([seam_in, seam_in, seam_in, seam_in]), PackedVector2Array())
		fx.draw_line(up[i - 1].lerp(dn[i - 1], 0.18), up[i].lerp(dn[i], 0.18), Color(0, 0, 0, 0.28), gap * 0.3)
		fx.draw_line(up[i - 1], up[i], ink, 2.0, true)
		fx.draw_line(dn[i - 1], dn[i], ink, 2.0, true)
	# frayed threads standing off both edges
	for i in range(1, seam_pts.size() - 1, 2):
		if up[i].distance_to(dn[i]) < 5.0:
			continue
		var lip2: Array = seam_lips[i]
		var along := (seam_pts[i + 1] - seam_pts[i]).normalized()
		var l := (1.6 + 4.0 * absf(lip2[2])) * k
		if i % 4 == 1:
			fx.draw_line(up[i], up[i] - (lip2[0] + along * lip2[2] * 1.5).normalized() * l, seam_lip, 1.4, true)
		else:
			fx.draw_line(dn[i], dn[i] + (lip2[0] + along * lip2[3] * 1.5).normalized() * l, seam_lip, 1.4, true)
func _draw_stitches() -> void:
	var k := ITEM_PX / Seams.ART
	# the sewing: short slanted stitches across the join, neat or not as you made them
	var stretch := seam_len / STITCHES
	for i in mini(stitch_idx, stitch_res.size()):
		var v: float = stitch_res[i]
		for w in WHIPS:
			var s := stretch * (i + (w + 0.5) / WHIPS)
			var c := Seams.at(seam_pts, s)
			var along2 := Seams.dir(seam_pts, s)
			var lean := 0.45
			var reach := 5.4 * k
			if v < 0.6:   # loose: long and every which way
				lean = [1.1, -0.5, 0.9][w % 3]
				reach *= 1.25
			elif v < 0.9:
				lean = [0.7, 0.3, 0.55][w % 3]
			var h := (along2.orthogonal() + along2 * lean).normalized() * reach
			fx.draw_line(c - h + Vector2(0.8, 1.6), c + h + Vector2(0.8, 1.6), Color(0, 0, 0, 0.35), 3.2, true)
			fx.draw_line(c - h, c + h, thread_col.darkened(0.45), 3.6, true)
			fx.draw_line(c - h, c + h, thread_col, 2.2, true)
	if capturing or complete:
		return
	# where the needle goes next
	for i in range(stitch_idx, stitch_pts.size()):
		fx.draw_circle(stitch_pts[i], 4.6, Color(0.1, 0.07, 0.05, 0.6))
		fx.draw_circle(stitch_pts[i], 3.2, Color(Palette.GLOW, 1.0 if i == stitch_idx else 0.8))
	if stitch_idx < stitch_pts.size():
		var p2: Vector2 = stitch_pts[stitch_idx]
		var rt := clampf(ring_t, 0.0, 1.2)
		var rad := lerpf(90.0, 14.0, minf(rt, 1.0))
		var tol := Fix.tap_tol(ez) / ring_period
		fx.draw_arc(p2, 14.0, 0, TAU, 28, Color(Palette.MONEY, 0.85), 3.0 + 6.0 * tol, true)
		if ring_t >= 0.0:
			fx.draw_arc(p2, rad, 0, TAU, 40, Color(Palette.GLOW, 0.95), 4.0, true)
		WSIcons.draw(fx, "needle", p2 + Vector2(36, -36), 44)

# =============================================================================================
# dispatch
# =============================================================================================
func _tick(d: float) -> void:
	_pulse_t = PatinaSettings.loop_time(_pulse_t + d)
	if method != "polish" or pass_on:   # (polishing is judged on your speed, not against a clock; its finishing pass has one)
		d /= PatinaSettings.extra_time()
	_t2 += d
	_idle = 0.0 if _pressing else _idle + d
	if pass_on:
		_pass_tick(d)
	if job != null:
		job.tick(d)
		if method == "epoxy":
			_glue_tick(d)
		if method == "wax":
			_fill_tick(d)
	match method:
		"glue":
			_glue_tick(d)
		"fill":
			_fill_tick(d)
		"polish":
			_polish_tick(d)
		"stitch":
			_stitch_tick(d)
		"restring":
			_rs_tick(d)
	under_fx.queue_redraw()

func _press(p: Vector2) -> void:
	_idle = 0.0
	if pass_on:
		pass_at = p
		return
	if complete:
		return
	if job != null:
		job.press(p)
		return
	match method:
		"glue":
			_glue_press(p)
		"fill":
			_fill_press(p)
		"stitch":
			_stitch_press(p)
		"mend":
			# #8: on touch screens the tape goes down just above your fingertip, where you can see it
			mend_cursor = p + Vector2(0, -touch_lift)
			_mend_drag(mend_cursor, Vector2.ZERO)
		"polish":
			_polish_press(p)
		"restring":
			_rs_press(p)

func _drag(p: Vector2, rel: Vector2) -> void:
	if pass_on:
		pass_at = p
		return
	if complete:
		return
	if job != null:
		job.drag(p, rel)
		return
	match method:
		"glue":
			_glue_drag(p)
		"fill":
			_fill_drag(p, rel)
		"polish":
			_polish_drag(p, rel)
		"mend":
			mend_cursor = p + Vector2(0, -touch_lift)
			_mend_drag(mend_cursor, rel)
		"restring":
			_rs_drag(p)

func _release(_p: Vector2) -> void:
	pass_at = Vector2.INF
	if job != null:
		job.release(_p)
		return
	mend_cursor = Vector2.INF
	if method == "restring":
		_rs_release(_p)
	if method == "fill":
		_fill_release()
	elif method == "glue":
		_glue_release()
	_ang_spot = -1

func _draw_under() -> void:
	if job != null:
		job.draw_under()
	if method == "glue":
		_glue_draw_under()

func _draw_fx() -> void:
	if job != null:
		job.draw()
	match method:
		"glue":
			_glue_draw()
		"fill":
			_fill_draw()
		"polish":
			_polish_draw()
		"mend":
			_mend_draw()
		"stitch":
			_stitch_draw()
		"restring":
			_rs_draw()
	if pass_on and not capturing:
		fx.draw_set_transform(Vector2.ZERO)
		fx.draw_polyline(pass_line, Color(Palette.GLOW, 0.28), 3.0, true)
		var p := _pass_point()
		var on := pass_at != Vector2.INF and pass_at.distance_to(p) <= PASS_R
		Palette.draw_glow(fx, p, 62.0, Color(Palette.GLOW, 0.55 if on else 0.3), 7)
		fx.draw_arc(p, PASS_R, 0, TAU, 36, Color(Palette.MONEY.lightened(0.3) if on else Palette.PAPER, 0.8), 3.0, true)
		PIcons.draw(fx, "sparkle", p, 30.0 + 5.0 * sin(_pulse_t * 7.0), Palette.BRASS_LIGHT)
		if pass_at != Vector2.INF:
			WSIcons.draw(fx, "polishcloth", pass_at + Vector2(0, 34), 56)

# =============================================================================================
# RE-STRING — the strand snapped and the beads are loose on the mat: thread them home in order,
# knotting the silk behind each one. Placement and knot tension both show in the finished strand.
# =============================================================================================
func _setup_restring() -> void:
	var rng := WS.rng_for(inst, "restring")
	bead_def = Seams.BEADS[str(inst.get("id", ""))]
	var n: int = bead_def.at.size()
	var cols: Array = bead_def.cols
	for i in n:
		var home := _art_to_screen(bead_def.at[i])
		stitch_pts.append(home)
		if bead_def.cut:
			# this bead is off the strand: cut it out of the art
			var uv := screen_to_uv(home)
			wf.stroke(PackedVector2Array([uv, uv + Vector2(0.0005, 0)]), (float(bead_def.r) + 1.8) / Seams.ART, 1, 1.0)
		var lp := Vector2(lerpf(360, 920, (i + 0.5) / n) + rng.randf_range(-22, 22), rng.randf_range(622, 664))
		if i % 3 == 1:
			lp = Vector2(rng.randf_range(330, 356), (260.0 if i == 1 else 470.0) + rng.randf_range(-40, 40))
		beads_loose.append({"p": lp, "home": home, "placed": false, "off": Vector2.ZERO, "slot": -1, "col": Color(str(cols[i % cols.size()]))})
	tension_meter = add_meter("Knot tension", Palette.TEAL)
	note_extra.move_child(tension_meter, 0)
	_set_info("Bead 1 of %d: drag a loose bead to the glowing gap." % n)

func _rs_band() -> Vector2:
	var w := 0.25 * (1.0 + 0.4 * (ez - 1.0))
	return Vector2(0.675 - w * 0.5, 0.675 + w * 0.5)

func _rs_press(p: Vector2) -> void:
	if complete:
		return
	if rs_phase == "knot":
		tension_on = true
		tension = 0.0
		PSfx.play("blip", 0.8, -12.0)
		return
	var best := -1
	var bd := 80.0
	for i in beads_loose.size():
		var b: Dictionary = beads_loose[i]
		if b.placed:
			continue
		var d: float = p.distance_to(b.p)
		if d < bd:
			bd = d
			best = i
	if best < 0:
		float_text("Pick up a loose bead", p, Palette.PAPER, 20)
		return
	rs_drag = best
	PSfx.play("blip", 1.5, -12.0)

func _rs_drag(p: Vector2) -> void:
	if rs_drag >= 0:
		beads_loose[rs_drag].p = p + Vector2(0, -6)

func _rs_release(_p: Vector2) -> void:
	if complete:
		return
	if rs_phase == "knot":
		if not tension_on:
			return
		tension_on = false
		var band := _rs_band()
		var v := 1.0
		var word := "Snug knot"
		if tension < band.x:
			v = clampf(0.35 + 0.45 * tension / band.x, 0.2, 0.75)
			word = "Loose: it'll slip"
		elif tension > band.y:
			v = clampf(0.9 - (tension - band.y) * 2.5, 0.15, 0.7)
			word = "Too tight!"
		var home: Vector2 = stitch_pts[rs_next]
		var prev: Vector2 = stitch_pts[rs_next - 1] if rs_next > 0 else home + (home - stitch_pts[1]).normalized() * 22.0
		knots.append([home.lerp(prev, 0.5), v])
		var bd: Dictionary = beads_loose[_bead_at_home(rs_next)]
		if v < 0.6:
			# a loose knot lets the bead slide off its mark; a strangled one kinks the silk
			bd.off = (prev - home).normalized() * (-7.0 if tension < band.x else 4.0)
		_score((rs_place_v + v) * 0.5, word, home)
		PSfx.play("pop", 0.8 + 0.4 * v, -6.0)
		tension = 0.0
		rs_next += 1
		rs_phase = "thread"
		if rs_next >= stitch_pts.size():
			_complete("Re-strung and knotted. The silk needs to relax on the bench before it's worn.")
			_set_info("Every bead home.")
		else:
			_set_info("Bead %d of %d: drag a loose bead to the glowing gap." % [rs_next + 1, stitch_pts.size()])
		return
	if rs_drag < 0:
		return
	var i := rs_drag
	rs_drag = -1
	var b2: Dictionary = beads_loose[i]
	var home2: Vector2 = stitch_pts[rs_next]
	var d: float = (b2.p as Vector2).distance_to(home2)
	var tol := 34.0 * ez
	if d > tol:
		if d < tol * 3.0:
			float_text("Onto the next gap, in order", home2 + Vector2(0, -34), Palette.PAPER, 20)
		return
	rs_place_v = clampf(1.15 - d / tol, 0.3, 1.0)
	b2.placed = true
	b2.home = home2
	b2.slot = rs_next
	var from: Vector2 = b2.p
	var tw := create_tween()
	tw.tween_method(func(tt: float): b2.p = from.lerp(home2, tt), 0.0, 1.0, 0.12)
	PSfx.play("pop", 1.3, -8.0)
	rs_phase = "knot"
	_set_info("Now the knot: hold anywhere to pull the silk, let go in the green.")

func _bead_at_home(slot: int) -> int:
	for i in beads_loose.size():
		if beads_loose[i].placed and int(beads_loose[i].slot) == slot:
			return i
	return 0

func _rs_tick(d: float) -> void:
	if tension_on:
		tension = minf(1.15, tension + d / (1.5 * (1.0 + 0.25 * (ez - 1.0))))
	if tension_meter:
		var band := _rs_band()
		tension_meter.marks = [[band.x / 1.15, band.y / 1.15, Color(Palette.MONEY, 0.45)]]
		tension_meter.value = tension / 1.15
		tension_meter.word = "—" if tension <= 0.0 else ("Slack" if tension < band.x else ("Snug" if tension <= band.y else "Too tight!"))
		tension_meter.col = Palette.DANGER if tension > band.y else (Palette.MONEY if tension >= band.x else Palette.TEAL)
		tension_meter.queue_redraw()

func _draw_bead(c: CanvasItem, bp: Vector2, col: Color, home := false) -> void:
	if home and not bead_def.cut:
		# sewn back on to the cloth: the same flat bead as its neighbours
		c.draw_circle(bp, float(bead_def.r) * ITEM_PX / Seams.ART, col)
		c.draw_circle(bp - Vector2(1.6, 1.6), 1.6, Color(1, 1, 1, 0.55))
		return
	# the size it is in the art; seed beads a touch bigger so a finger can find them
	var r := maxf(float(bead_def.r) * ITEM_PX / Seams.ART, 8.5)
	c.draw_circle(bp + Vector2(2, 3), r, Color(0, 0, 0, 0.3))
	c.draw_circle(bp, r, Palette.INK)
	c.draw_circle(bp, r * 0.84, col)
	c.draw_circle(bp + Vector2(0.14, 0.18) * r, r * 0.6, col.darkened(0.1))
	c.draw_circle(bp + Vector2(-0.06, -0.08) * r, r * 0.55, col)
	c.draw_circle(bp - Vector2(0.28, 0.28) * r, r * 0.24, Color(1, 1, 1, 0.9))

func _rs_draw() -> void:
	_follow_art()
	if not bead_def.cut:
		# bare cloth where the missing beads were
		for h0 in stitch_pts:
			fx.draw_circle(h0, (float(bead_def.r) + 0.8) * ITEM_PX / Seams.ART, Color(str(bead_def.cloth)).darkened(0.45))
	# the silk through every bead that's home, with its knots, tied on to the beads that never came off
	var silk := PackedVector2Array()
	var ends: Array = bead_def.ends
	var threaded := mini(rs_next + (1 if rs_phase == "knot" else 0), stitch_pts.size())
	if threaded > 0 and ends.size() == 2:
		silk.append(_art_to_screen(ends[0]).lerp(stitch_pts[0], 0.5))
	for i in threaded:
		silk.append(stitch_pts[i])
	if threaded == stitch_pts.size() and ends.size() == 2:
		silk.append(_art_to_screen(ends[1]).lerp(stitch_pts[threaded - 1], 0.5))
	if silk.size() > 1 and (bead_def.cut or not complete):
		fx.draw_polyline(silk, Color(0, 0, 0, 0.25), 3.6, true)
		fx.draw_polyline(silk, Color("#e9dcc2"), 2.2, true)
	for k in knots:
		if complete and not bead_def.cut:
			break
		var v: float = k[1]
		fx.draw_circle(k[0], 4.0 if v >= 0.6 else 2.6, Color("#6b5a3e") if v >= 0.6 else Color("#9a3f36"))
	for bd in beads_loose:
		var bp: Vector2 = bd.p
		if bd.placed:
			bp += bd.off
		_draw_bead(fx, bp, bd.col, bd.placed)
	if capturing or complete:
		return
	if rs_next < stitch_pts.size():
		var h: Vector2 = stitch_pts[rs_next]
		if rs_phase == "thread":
			fx.draw_arc(h, 16 + 3 * sin(_pulse_t * 5.0), 0, TAU, 28, Color(Palette.GLOW, 0.85), 3.0, true)
			for j in range(rs_next + 1, stitch_pts.size()):
				fx.draw_circle(stitch_pts[j], 4, Color(Palette.GLOW, 0.45))
			if rs_drag < 0:
				for bd2 in beads_loose:
					if not bd2.placed:
						fx.draw_arc(bd2.p, 18 + 2 * sin(_pulse_t * 4.0), 0, TAU, 24, Color(Palette.GLOW, 0.3), 2.0, true)
		else:
			# tension gauge around the bead being knotted
			var band := _rs_band()
			var a0 := -PI * 1.25
			var span := PI * 1.5
			fx.draw_arc(h, 34, a0, a0 + span, 32, Color(0, 0, 0, 0.45), 10.0, true)
			fx.draw_arc(h, 34, a0 + span * band.x / 1.15, a0 + span * band.y / 1.15, 16, Color(Palette.MONEY, 0.95), 10.0, true)
			var tcol := Palette.DANGER if tension > band.y else Palette.GLOW
			if tension > 0.0:
				fx.draw_arc(h, 34, a0, a0 + span * clampf(tension, 0, 1.15) / 1.15, 32, tcol, 4.0, true)
				WSIcons.draw(fx, "needle", h + Vector2(44, -44), 44)

# =============================================================================================
# SEND IT OUT — valuable pieces (scarce and up) can go to a professional restorer instead:
# no risk of a botch and a better finish than a starter kit, but it costs money and days.
# =============================================================================================
const RESTORER := "Fenwick & Vale, two towns over"

static func pro_available(i: Dictionary) -> bool:
	var def := ItemDB.get_def(str(i.get("id", "")))
	return int(def.get("rarity", 1)) >= 3 or float(def.get("base_value", 0)) >= 150.0

## Would the restorer leave it better than it is? (They bring a piece back at 93.)
static func pro_helps(i: Dictionary) -> bool:
	return pro_available(i) and int(i.get("condition", 100)) < 93

static func pro_cost(i: Dictionary) -> int:
	var def := ItemDB.get_def(str(i.get("id", "")))
	var dmg := 1.0 - float(i.get("condition", 100)) / 100.0
	return maxi(25, WS._nice(float(def.get("base_value", 0)) * (0.1 + 0.25 * dmg) + 15.0))

static func pro_minutes(i: Dictionary) -> int:
	return maxi(1440 * 2, WS.bench_minutes(i, "repair") * 3)

## The restorer's terms, put to the player. Pays and returns the finished job, or {} if it's a no.
static func pro_offer(i: Dictionary) -> Dictionary:
	var cost := pro_cost(i)
	var mins := pro_minutes(i)
	var ok := await ConfirmDialog.ask("Send it to a restorer?",
		"%s will do it properly: back in [b]Fine[/b] condition with no risk of a botch.\nIt costs [b]%s[/b] and the piece is away for [b]%s[/b]. Your own hands would be cheaper, and quicker." % [RESTORER, Palette.money_str(cost), ItemDB.duration_label(GameState.bench_time(i, mins))],
		"Send it (%s)" % Palette.money_str(cost), "I'll do it myself", "plum")
	if not ok:
		return {}
	if not GameState.spend(cost, "Restorer"):
		PSfx.play("error", 1.0, -6.0)
		WS.toast("Not with what's in the till. Roll your sleeves up.", "bad")
		return {}
	return {"kind": "repair", "pro": true, "quality": 0.93, "cond_new": maxi(int(i.get("condition", 100)), 93), "botched": false, "method": "pro", "cap": 98, "cost": cost, "minutes": mins}

func _send_out() -> void:
	if complete or _finishing:
		return
	var r := await pro_offer(inst)
	if r.is_empty() or not is_inside_tree():
		return
	_finishing = true
	finish(r, true)
