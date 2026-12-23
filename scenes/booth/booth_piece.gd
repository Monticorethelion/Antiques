extends Node2D
## One display in the booth at its real size (2026-12-22): a piece or a stack, drawn in inches with its foot at the
## node's origin, plus how it looks while a browser studies it (gaze ring, lifted off its spot). Its tag, NEW ribbon,
## dust chip and count are drawn by booth_stage.gd at a steady, readable size whatever the distance.

const BL := preload("res://scenes/booth/booth_logic.gd")
const LY := preload("res://scenes/booth/layout.gd")
const SA := preload("res://scenes/booth/stock_age.gd")
const StackArt := preload("res://scenes/booth/stack_art.gd")

var slot := -1
var uid := ""
var inst: Dictionary = {}
var uids: Array = []        # everything on the spot, bottom to top
var whole := false          # the stack sells only as a set
var place: Dictionary = {}
var w := 6.0
var h := 6.0
var art: Node2D             # scaled about its foot
var parts: Array = []       # what carries the condition look
var gaze := 0.0
var lifted := 0.0
var sold := false
var age_state := ""
## 0..1 how far it has faded back (a front-row piece while something behind it is picked)
var faded := 0.0
var dim := false:
	set(v):
		dim = v
		modulate.a = 0.35 if v else 1.0
var _t := randf() * 10.0
var _pop := 0.0

static var _tex := {}

## An item's art with mipmaps, so a teacup stays clean when it's 25 px across.
static func texture(id: String, px: int) -> Texture2D:
	var key := "%s@%d" % [id, px]
	if _tex.has(key):
		return _tex[key]
	var t: Texture2D = ItemDB.art(id)
	if t == null:
		return null
	var img := t.get_image()
	if img == null:
		return t
	img = img.duplicate()
	if img.is_compressed():
		img.decompress()
	if img.get_width() != px:
		img.resize(px, px, Image.INTERPOLATE_LANCZOS)
	img.generate_mipmaps()
	_tex[key] = ImageTexture.create_from_image(img)
	return _tex[key]

func setup(slot_i: int, it: Dictionary) -> void:
	slot = slot_i
	inst = it
	uid = str(it.get("uid", ""))
	uids = BL.ST.uids_at(slot_i)
	place = LY.pos_of(slot_i)
	w = float(place.get("w", 6.0))
	h = float(place.get("h", 6.0))
	var insts: Array = uids.map(func(u): return GameState.get_item(str(u)))
	whole = insts.size() > 1 and bool(BL.ST.at(slot_i).get("whole", false))
	var flip := bool(place.get("flip", false))
	art = Node2D.new()
	add_child(art)
	if insts.size() > 1:
		var sa = StackArt.new()
		var u := 256.0
		sa.setup(insts, u)
		sa.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var b := StackArt.box(insts)
		sa.scale = Vector2(w / (b.size.x * u), h / (b.size.y * u))
		sa.position = Vector2(-b.get_center().x * u * sa.scale.x, -b.end.y * u * sa.scale.y)
		art.add_child(sa)
		parts = sa.parts
	else:
		var id := str(it.get("id", ""))
		var px := 256 if maxf(w, h) <= 11.0 else 512
		var sp := Sprite2D.new()
		sp.texture = texture(id, px)
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		sp.centered = false
		sp.region_enabled = true
		var bx := LY.box_of(id)
		sp.region_rect = Rect2(bx.position * px, bx.size * px)
		sp.scale = Vector2(w / (bx.size.x * px), h / (bx.size.y * px))
		sp.position = Vector2(-w * 0.5, -h)
		ItemDB.apply_look(sp, it)
		if str(place.get("on", "")) == "wall":
			# it hangs a finger off the wall: a soft shadow down and to the right
			var sd := Sprite2D.new()
			sd.texture = sp.texture
			sd.texture_filter = sp.texture_filter
			sd.centered = false
			sd.region_enabled = true
			sd.region_rect = sp.region_rect
			sd.scale = sp.scale
			sd.position = sp.position + Vector2(0.7, 0.9)
			sd.modulate = Color(0.12, 0.06, 0.03, 0.28)
			sd.flip_h = flip
			art.add_child(sd)
		art.add_child(sp)
		parts = [sp]
	if flip:
		art.scale.x = -1.0
	set_age_state(SA.state_of(it))
	set_process(false)

func _flip() -> float:
	return -1.0 if bool(place.get("flip", false)) else 1.0

func set_age_state(st: String) -> void:
	age_state = st
	for a in parts:
		a.self_modulate = Color(0.86, 0.81, 0.74) if st == "stale" else Color.WHITE
		if a.material is ShaderMaterial:
			(a.material as ShaderMaterial).set_shader_parameter("stale", 1.0 if st == "stale" else 0.0)

func refresh_price() -> void:
	pop()

func set_sold() -> void:
	sold = true

func pop() -> void:
	_pop = 1.0
	set_process(true)

func stir() -> void:
	set_process(true)

func _process(delta: float) -> void:
	_t = PatinaSettings.loop_time(_t + delta)
	_pop = maxf(0.0, _pop - delta * 3.0)
	var s := 1.0 + 0.07 * sin(_pop * PI) + 0.08 * lifted
	art.scale = Vector2(s * _flip(), s)
	art.position.y = -(minf(5.0, h * 0.35 + 1.0) * lifted + sin(_t * 3.0) * 0.4 * lifted)
	queue_redraw()
	if _pop <= 0.0 and gaze <= 0.001 and lifted <= 0.001:
		set_process(false)

func _draw() -> void:
	var on := str(place.get("on", ""))
	if on == "wall":
		# a nail and its wire
		var top := Vector2(0, -h - minf(2.2, h * 0.12))
		draw_line(top, Vector2(-w * 0.22, -h + 0.4), Color(Palette.INK, 0.55), 0.22, true)
		draw_line(top, Vector2(w * 0.22, -h + 0.4), Color(Palette.INK, 0.55), 0.22, true)
		draw_circle(top, 0.5, Palette.BRASS_DARK)
		draw_circle(top - Vector2(0.1, 0.1), 0.25, Palette.BRASS_LIGHT)
	else:
		var sh := Color(0.16, 0.09, 0.05, 0.3 * (1.0 - 0.5 * lifted))
		var ry := clampf(w * 0.045, 0.22, 1.3)
		draw_colored_polygon(_oval(Vector2(w * 0.03, 0.05), Vector2(w * 0.5, ry)), sh)
		draw_colored_polygon(_oval(Vector2(w * 0.02, 0.05), Vector2(w * 0.36, ry * 0.6)), sh)
		if maxf(w, h) < LY.TINY:
			# small treasures get a velvet pad
			var pw := maxf(w * 0.5 + 0.5, 1.6)
			draw_colored_polygon(PackedVector2Array([Vector2(-pw + 0.3, -0.35), Vector2(pw - 0.3, -0.35), Vector2(pw, 0.4), Vector2(-pw, 0.4)]), Color("#5b2f45"))
			draw_polyline(PackedVector2Array([Vector2(-pw + 0.3, -0.35), Vector2(pw - 0.3, -0.35), Vector2(pw, 0.4), Vector2(-pw, 0.4), Vector2(-pw + 0.3, -0.35)]), Palette.INK, 0.1, true)
	if gaze > 0.01:
		var c := Vector2(0, -h * 0.5 + art.position.y)
		var r := maxf(w, h) * 0.56 + 1.0 + sin(_t * 5.0) * 0.3
		draw_arc(c, r + 0.5, 0, TAU, 56, Color(Palette.GLOW, 0.35 * gaze), maxf(0.5, r * 0.12), true)
		draw_arc(c, r, 0, TAU, 56, Color(Palette.BRASS_LIGHT, 0.95 * gaze), maxf(0.2, r * 0.035), true)

static func _oval(c: Vector2, r: Vector2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 24:
		pts.append(c + Vector2(cos(TAU * i / 24.0) * r.x, sin(TAU * i / 24.0) * r.y))
	return pts
