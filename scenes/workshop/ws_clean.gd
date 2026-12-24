extends "res://scenes/workshop/ws_game.gd"
## CLEAN: pick a cleaner that suits the material, then scrub with your finger. Grime lifts locally
## where you scrub (a cleaner render of the piece shows through a painted mask); the wrong cleaner
## scratches gilt, lifts paint or cockles paper. Each cleaner can only lift so much grime from a
## given material, so a soft brush leaves a dusty film where soapy water would get it spotless.
## Result: {kind:"clean", dirt_new, damage, coverage, cleaner}

const ToolCard := preload("res://scenes/workshop/ws_tool_card.gd")
const REVEAL := preload("res://scenes/workshop/shaders/reveal.gdshader")
const MASK_PX := 128

var cleaners: Array = []
var cards: Array = []
var cur: Dictionary = {}
var mask: Image
var mvals := PackedFloat32Array()
var mask_tex: ImageTexture
var reveal: TextureRect
var sv: SubViewport
var item_px_mask: PackedByteArray      # 1 where the silhouette is (in mask px)
var item_count := 1
var coverage := 0.0
var damage := 0.0
var brush_r := 34.0
var strength := 0.09
var lifted_meter
var damage_meter
var scratches: Array = []      # [p0, p1]
var rubs: Array = []           # [p0, p1, width]: finish worn through to the body underneath
var rub_col := Color(0.93, 0.9, 0.82)
var parts: Array = []          # {p, v, life, kind}
var cursor := Vector2(-999, -999)
var _dirty_mask := false
var _snd := 0.0
var _warned := {}
var _stroke_len := 0.0
var _known: Dictionary = {}

func _pre_build() -> void:
	title_text = "Cleaning"
	accent = Palette.TEAL
	film = 1.0   # under the work lamp every bit of grime shows

func _after_art() -> void:
	# a "clean" render of the same piece, revealed through the scrub mask
	sv = SubViewport.new()
	sv.size = Vector2i(512, 512)
	sv.transparent_bg = true
	sv.disable_3d = true
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var tr := TextureRect.new()
	tr.texture = ItemDB.art(str(inst.id))
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.size = Vector2(512, 512)
	var clean_copy := inst.duplicate()
	clean_copy["dirt"] = 0
	ItemDB.apply_look(tr, clean_copy)
	sv.add_child(tr)
	add_child(sv)
	mask = Image.create(MASK_PX, MASK_PX, false, Image.FORMAT_L8)
	mask.fill(Color(0, 0, 0))
	mvals.resize(MASK_PX * MASK_PX)
	mvals.fill(0.0)
	mask_tex = ImageTexture.create_from_image(mask)
	reveal = TextureRect.new()
	reveal.texture = sv.get_texture()
	reveal.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	reveal.stretch_mode = TextureRect.STRETCH_SCALE
	reveal.position = item_rect.position
	reveal.size = item_rect.size
	reveal.pivot_offset = item_rect.size * 0.5
	reveal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = REVEAL
	m.set_shader_parameter("mask_tex", mask_tex)
	reveal.material = m
	add_child(reveal)
	# silhouette in mask space
	item_px_mask = PackedByteArray()
	item_px_mask.resize(MASK_PX * MASK_PX)
	item_count = 0
	for y in MASK_PX:
		for x in MASK_PX:
			var a := WS.alpha_at(alpha_img, Vector2((x + 0.5) / MASK_PX, (y + 0.5) / MASK_PX))
			var v := 1 if a > 0.5 else 0
			item_px_mask[y * MASK_PX + x] = v
			item_count += v
	item_count = maxi(1, item_count)

func _build() -> void:
	var lvl := WS.tool_level("cleaning")
	brush_r = 32.0 + 5.0 * lvl + (10.0 if GameState.has_perk("elbow_grease") else 0.0)
	strength = 0.075 * (1.0 + 0.15 * lvl) * (1.3 if GameState.has_perk("elbow_grease") else 1.0) * (1.0 + GameState.bonus("clean_speed"))
	_known = GameState.flags.get("ws_cleaner_known", {})
	rub_col = Color(ItemDB.art_layers(inst).chip)
	cleaners = WS.cleaners_available()
	rail_header("Cleaners")
	for c in WS.CLEANERS:
		var owned := int(c.lvl) <= lvl
		var card = ToolCard.make(str(c.id), str(c.name), str(c.desc) if owned else "Cleaning kit level %d" % int(c.lvl))
		card.locked = not owned
		var k := _know_key(c)
		if _known.has(k):
			_chip(card, str(_known[k]))
		card.pressed.connect(_pick.bind(c, card))
		rail.add_child(card)
		cards.append(card)
	var gilt := " with gilt" if WS.is_gilt(inst) else ""
	set_note("[b]Material:[/b] %s%s\nPick a cleaner on the left, then scrub the grime off with your finger." % [WS.material_name(inst), gilt])
	lifted_meter = add_meter("Grime lifted", Palette.TEAL)
	damage_meter = add_meter("Damage", Palette.DANGER)
	damage_meter.visible = false
	btn_primary.text = "Done"
	btn_primary.disabled = true
	get_tree().create_timer(0.5).timeout.connect(capture_before)

func _know_key(c: Dictionary) -> String:
	return WS.material(inst) + ("_gilt" if WS.is_gilt(inst) else "") + ":" + str(c.id)

func _chip(card, fit: String) -> void:
	match fit:
		"best":
			card.chip = "GREAT"
			card.chip_col = Palette.MONEY
		"ok":
			card.chip = "OK"
			card.chip_col = Palette.TEAL
		"weak":
			card.chip = "WEAK"
			card.chip_col = Palette.INK_SOFT
		"harmful":
			card.chip = "HARMFUL"
			card.chip_col = Palette.DANGER
	card.queue_redraw()

func _pick(c: Dictionary, card) -> void:
	if card.locked:
		WS.toast("Upgrade the cleaning kit in Tools to get the %s." % str(c.name).to_lower(), "info", "info")
		return
	cur = c
	for cc in cards:
		cc.selected = cc == card
	PSfx.play("pop", 1.1, -8.0)
	set_note("[b]%s[/b] on %s.\nScrub back and forth over the grime." % [str(c.name), WS.material_name(inst).to_lower()])

func _press(p: Vector2) -> void:
	if cur.is_empty():
		float_text("Pick a cleaner first", p, Palette.PAPER, 20)
		PSfx.play("error", 1.0, -10.0)
		return
	cursor = p
	_stroke_len = 0.0

func _drag(p: Vector2, rel: Vector2) -> void:
	if cur.is_empty():
		return
	cursor = p
	var from := p - rel
	var L := rel.length()
	var steps := maxi(1, int(L / 6.0))
	var on := false
	for i in steps:
		var q := from.lerp(p, float(i + 1) / steps)
		if _stamp(q, L / steps):
			on = true
	if on:
		_stroke_len += L
		var dmg := WS.cleaner_dmg(cur, inst) * (0.5 if WS.tool_level("cleaning") >= 3 else 1.0) * (0.7 if GameState.has_perk("elbow_grease") else 1.0)
		if dmg > 0.0:
			var before := damage
			# harm compounds: once the surface is broken, every pass takes more of it with it
			damage = minf(30.0, damage + dmg * L / 3200.0 * (1.0 + damage / 8.0))
			if int(damage) > int(before):
				_scratch(p)
				_rub(p, rel)
			if not _warned.has(cur.id) and damage > 1.0:
				_warned[cur.id] = true
				_learn("harmful")
				shake_art(4.0)
				PSfx.play("error", 1.0, -6.0)
				float_text(_harm_word(), p + Vector2(0, -50), Palette.ROSE, 24)
				set_note("[color=#a8443a][b]Careful![/b] %s[/color]\nSwitch cleaners before you do real damage." % _harm_line())
			damage_meter.visible = true
			damage_meter.value = clampf(damage / 25.0, 0, 1)
			damage_meter.word = "-%d condition" % int(round(damage))
			damage_meter.queue_redraw()
		_spawn(p, rel)
		_snd -= L
		if _snd <= 0.0:
			_snd = 90.0
			PSfx.play("blip", randf_range(0.5, 0.7), -18.0)

func _release(_p: Vector2) -> void:
	cursor = Vector2(-999, -999)
	if not cur.is_empty() and _stroke_len > 200.0:
		var fit := WS.cleaner_fit(cur, inst)
		if fit != "harmful":
			_learn(fit)

func _learn(fit: String) -> void:
	var k := _know_key(cur)
	if _known.get(k, "") == fit:
		return
	_known[k] = fit
	GameState.flags["ws_cleaner_known"] = _known
	for i in cards.size():
		if WS.CLEANERS[i].id == cur.id:
			_chip(cards[i], fit)

func _harm_word() -> String:
	if WS.is_gilt(inst) and cur.id == "polish":
		return "Scratching the gilt!"
	match WS.material(inst):
		"painted":
			return "Lifting the paint!"
		"paper":
			return "The paper's cockling!"
		"wood":
			return "Water marks!"
		"textile":
			return "Fibres pilling!"
	return "That's doing damage!"

func _harm_line() -> String:
	if WS.is_gilt(inst) and cur.id == "polish":
		return "Polish is an abrasive: it's taking the gilt off with the grime."
	match WS.material(inst):
		"painted":
			return "That's taking the printed paint off along with the dirt."
		"paper":
			return "Paper hates moisture and grit. It's starting to ripple."
		"wood":
			return "The finish is going cloudy where it's wet."
		"textile":
			return "The fibres are roughing up and losing colour."
	return "This cleaner isn't right for this material."

## Paint the mask around q. Returns true if it touched the piece.
func _stamp(q: Vector2, _seg: float) -> bool:
	var uv := screen_to_uv(q)
	var cx := uv.x * MASK_PX
	var cy := uv.y * MASK_PX
	var r := brush_r / ITEM_PX * MASK_PX
	var cap := WS.cleaner_eff(cur, inst)
	var touched := false
	for y in range(int(cy - r), int(cy + r) + 1):
		if y < 0 or y >= MASK_PX:
			continue
		for x in range(int(cx - r), int(cx + r) + 1):
			if x < 0 or x >= MASK_PX:
				continue
			var d := Vector2(x - cx, y - cy).length() / r
			if d > 1.0:
				continue
			var idx := y * MASK_PX + x
			if item_px_mask[idx] == 0:
				continue
			touched = true
			var v := mvals[idx]
			if v >= cap:
				continue
			var add := strength * (1.0 - d * d)
			var nv := minf(cap, v + add)
			mvals[idx] = nv
			mask.set_pixel(x, y, Color(nv, nv, nv))
			coverage += (nv - v) / float(item_count)
	if touched:
		_dirty_mask = true
	return touched

## A worn-through streak along the stroke (gilt or paint rubbed off, showing the body beneath).
func _rub(p: Vector2, rel: Vector2) -> void:
	var dir := rel.normalized() if rel.length() > 0.5 else Vector2.RIGHT
	for k in 1:
		var q := p + Vector2(randf_range(-brush_r, brush_r), randf_range(-brush_r, brush_r)) * 0.5
		var L := randf_range(7, 14) * (1.0 + damage / 25.0)
		var a0 := q + dir * L
		var a1 := q - dir * L
		if on_item(a0, 0.95) and on_item(a1, 0.95):
			rubs.append([a0, a1, randf_range(3.0, 6.5)])
	if rubs.size() > 160:
		rubs.pop_front()

func _scratch(p: Vector2) -> void:
	for k in 3:
		var q := p + Vector2(randf_range(-brush_r, brush_r), randf_range(-brush_r, brush_r)) * 0.7
		var a := randf() * PI
		var L := randf_range(4, 9)
		var a0 := q + Vector2.from_angle(a) * L
		var a1 := q - Vector2.from_angle(a) * L
		if on_item(a0, 0.95) and on_item(a1, 0.95):
			scratches.append([a0, a1])
	if scratches.size() > 120:
		scratches.pop_front()

func _spawn(p: Vector2, rel: Vector2) -> void:
	if parts.size() > 90:
		return
	var n := 2
	for i in n:
		var kind := str(cur.id)
		var v := Vector2(randf_range(-40, 40), randf_range(-70, -10)) - rel * 0.5
		parts.append({"p": p + Vector2(randf_range(-brush_r, brush_r), randf_range(-brush_r, brush_r)) * 0.6, "v": v, "life": 1.0, "kind": kind, "s": randf_range(3, 8)})

func _tick(d: float) -> void:
	if _dirty_mask:
		_dirty_mask = false
		mask_tex.update(mask)
		lifted_meter.value = clampf(coverage, 0, 1)
		lifted_meter.word = "%d%%" % int(round(coverage * 100))
		lifted_meter.queue_redraw()
		if btn_primary.disabled and coverage > 0.05:
			btn_primary.disabled = false
	for pt in parts:
		pt.life -= d * (1.2 if pt.kind != "steam" else 0.8)
		pt.p += pt.v * d
		pt.v *= 0.94
		if pt.kind in ["brush", "sponge"]:
			pt.v.y += 260.0 * d
	parts = parts.filter(func(pt): return pt.life > 0.0)

func _primary() -> void:
	if _finishing:
		return
	_finishing = true
	var dirt0 := int(inst.get("dirt", 0))
	var dirt_new := clampi(int(round(float(dirt0) * (1.0 - clampf(coverage, 0, 1)))), 0, 100)
	if coverage > 0.92:
		dirt_new = mini(dirt_new, 2)
	btn_primary.disabled = true
	# let the rest of the grime settle to the new level
	var m: ShaderMaterial = art.material
	var tw := create_tween().set_parallel(true)
	tw.tween_method(func(v): m.set_shader_parameter("dirt", v), float(dirt0) / 100.0, float(dirt_new) / 100.0, 0.6)
	tw.tween_property(reveal, "modulate:a", 0.0, 0.6)
	await tw.finished
	# a clean studio photo of the result for the before/after reveal
	await capture_after()
	pop_art()
	PSfx.play("chime", 1.2, -6.0)
	await get_tree().create_timer(0.45).timeout
	finish({"kind": "clean", "dirt_new": dirt_new, "damage": int(round(damage)), "coverage": coverage, "cleaner": str(cur.get("name", ""))})

func _draw_fx() -> void:
	# worn-through patches: soft overlapping dabs, not hard bars
	for r in rubs:
		var n := 6
		for k in n + 1:
			var q: Vector2 = (r[0] as Vector2).lerp(r[1], float(k) / n)
			var w: float = r[2] * (0.55 + 0.45 * sin(PI * float(k) / n))
			fx.draw_circle(q, w, Color(rub_col, 0.16))
		fx.draw_line(r[0], r[1], Color(1, 1, 1, 0.12), 1.2, true)
	for s in scratches:
		fx.draw_line(s[0] + Vector2(0.8, 1.2), s[1] + Vector2(0.8, 1.2), Color(Palette.INK, 0.35), 1.2, true)
		fx.draw_line(s[0], s[1], Color(1, 0.97, 0.9, 0.6), 1.2, true)

func _draw_top() -> void:
	for pt in parts:
		var a: float = clampf(pt.life, 0, 1)
		match str(pt.kind):
			"soap":
				top_fx.draw_arc(pt.p, pt.s, 0, TAU, 14, Color(1, 1, 1, 0.8 * a), 1.6, true)
				top_fx.draw_circle(pt.p + Vector2(-pt.s * 0.3, -pt.s * 0.3), pt.s * 0.25, Color(1, 1, 1, 0.7 * a))
			"steam":
				Palette.draw_glow(top_fx, pt.p, pt.s * 4.0, Color(1, 1, 1, 0.18 * a), 4)
			"polish", "woodsoap":
				PIcons.draw(top_fx, "sparkle", pt.p, pt.s * 2.4, Color(Palette.BRASS_LIGHT, a))
			"sponge":
				top_fx.draw_circle(pt.p, pt.s * 0.5, Color("#6a5030", a))
			_:
				top_fx.draw_circle(pt.p, pt.s * 0.4, Color("#8a7a60", 0.8 * a))
	if cursor.x > -100 and not cur.is_empty():
		top_fx.draw_arc(cursor, brush_r, 0, TAU, 36, Color(1, 1, 1, 0.35), 2.0, true)
		var WSIcons := preload("res://scenes/workshop/ws_icons.gd")
		WSIcons.draw(top_fx, str(cur.id), cursor + Vector2(26, -30), 58)
