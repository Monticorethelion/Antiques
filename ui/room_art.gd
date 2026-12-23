class_name RoomArt
extends Control
## A 1280x720 room picture that things stand in (the estate sale's rooms, the storage unit), kept in its
## own proportions on every screen. Scaled to the screen's width and resting on the bottom edge
## (ScreenFit.room). A tall screen shows more ceiling: the picture's top row carries on upward, falling
## into shadow, so there is no seam and no empty band.
## `ground` (a y on the picture, 0 = off) is for a pile laid out at its own size in the middle of the
## screen: the picture shifts so that line stays under the pile's feet.

var texture: Texture2D
var flip := false
var ground := 0.0
## On a wide phone: how much of the strip that doesn't fit comes off the top (ScreenFit.room).
var off_top := 1.0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

static func make(path: String, ground_y := 0.0) -> RoomArt:
	var r := RoomArt.new()
	r.texture = load(path)
	r.ground = ground_y
	return r

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)

func _draw() -> void:
	if texture == null:
		return
	var r := ScreenFit.room(size, off_top)
	if ground > 0.0:
		var want := size.y - ScreenFit.BASE.y + ground   # where the pile's feet are on screen
		var y := want - ground * r.size.y / ScreenFit.BASE.y
		r.position.y = clampf(y, size.y - r.size.y, maxf(0.0, size.y - r.size.y))
	if flip:
		r = Rect2(r.end.x, r.position.y, -r.size.x, r.size.y)
	draw_texture_rect(texture, r, false)
	if r.position.y > 0.0:
		var ts := texture.get_size()
		var h := r.position.y + 1.0
		draw_texture_rect_region(texture, Rect2(r.position.x, 0, r.size.x, h), Rect2(0, 0.5, ts.x, 1.0))
		draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(size.x, 0), Vector2(size.x, h), Vector2(0, h)]),
			PackedColorArray([Color(Palette.NIGHT, 0.45), Color(Palette.NIGHT, 0.45), Color(Palette.NIGHT, 0.0), Color(Palette.NIGHT, 0.0)]))
