extends Control
## P6 Swapline: the seller at a pickup — an illustrated bust (art/sellers/<persona>/<expr>.svg, drawn with the
## cast portrait pipeline so they match Ike and June), one per seller personality.
## set_expr("neutral"|"smile"|"worried"|"annoyed"|"surprised") cross-fades to the new face with a little reaction
## (pop for surprise, lean back for worry/annoyance, nod otherwise). Idle breathing.
##   var b := SellerBust.new(); b.setup(listing.seller, listing.persona); add_child(b); b.set_expr("smile")

const SData := preload("res://scenes/venues/online/swap_data.gd")
const SCALE := 0.68

var persona := "savvy"
var art_dir := "savvy"
var expr := "neutral"
var _a: TextureRect
var _b: TextureRect
var _t := 0.0
var _react := 0.0
var _react_kind := ""

func setup(_seller: Dictionary, p := "savvy") -> void:
	persona = p
	var sd := _seller.duplicate()
	if not sd.has("persona"):
		sd["persona"] = p
	art_dir = SData.art_dir(sd)
	size = PersonArt.BUST.size * SCALE
	pivot_offset = Vector2(size.x * 0.5, size.y)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _ready() -> void:
	_a = _mk()
	_b = _mk()
	_b.modulate.a = 0.0
	_a.texture = _tex(expr)

func _mk() -> TextureRect:
	var t := TextureRect.new()
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	var r := PersonArt.figure_rect(Vector2.ZERO, SCALE)
	t.position = r.position
	t.size = r.size
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(t)
	return t

func _tex(e: String) -> Texture2D:
	var p := SData.SELLER_ART % [art_dir, e]
	if not ResourceLoader.exists(p):
		p = SData.SELLER_ART % [art_dir, "neutral"]
	return load(p) if ResourceLoader.exists(p) else null

func set_expr(e: String) -> void:
	if e == "" or e == expr:
		_react = 0.6
		_react_kind = "nod"
		return
	expr = e
	_b.texture = _tex(e)
	_b.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_b, "modulate:a", 1.0, 0.16)
	tw.tween_callback(func():
		_a.texture = _b.texture
		_b.modulate.a = 0.0)
	_react = 1.0
	_react_kind = {"surprised": "pop", "worried": "back", "annoyed": "back", "smile": "hop"}.get(e, "nod")

func _process(delta: float) -> void:
	_t = PatinaSettings.loop_time(_t + delta)
	_react = maxf(0.0, _react - delta * 2.4)
	var breathe := sin(_t * 1.7) * 0.006
	var k := _react
	var sx := 1.0
	var sy := 1.0 + breathe
	var rot := 0.0
	var dy := 0.0
	match _react_kind:
		"pop":
			sx += 0.05 * k * k
			sy += 0.05 * k * k
			dy = -10.0 * sin(k * PI)
		"back":
			rot = -0.04 * sin(k * PI)
		"hop":
			dy = -14.0 * absf(sin(k * PI * 2.0)) * k
		_:
			dy = 5.0 * sin(k * PI * 2.0) * k
	scale = Vector2(sx, sy)
	rotation = rot
	for t in [_a, _b]:
		if t:
			t.position.y = dy
