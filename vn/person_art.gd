class_name PersonArt
## The drawings of people. Each one is a single flat 900x1400 picture, crown to mid-thigh: body, clothes, arms and
## face together, one file per mood (made by art/characters/_src/people.py). Screens that show a person use this
## to put the figure on stage, or to cut the face out for a small picture.

const CANVAS := Vector2(900, 1400)
## The part of the drawing that shows head and chest. Screens lay a person out by this box; the arms may reach out
## of its sides and the legs carry on below it, off the bottom of the screen or behind the furniture.
const BUST := Rect2(150, 0, 600, 900)

static var _faces: Dictionary = {}

## The square round a person's face, on the 900x1400 drawing (data/faces.json).
static func face_box(id: String) -> Rect2:
	if _faces.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/faces.json"))
		_faces = d if d is Dictionary else {"": []}
	var b = _faces.get(id, [])
	return Rect2(b[0], b[1], b[2], b[3]) if b is Array and b.size() == 4 else Rect2(312, 118, 270, 270)

## The same square in the pixels of `tex`.
static func face_rect(id: String, tex: Texture2D) -> Rect2:
	var k := tex.get_width() / CANVAS.x
	var b := face_box(id)
	return Rect2(b.position * k, b.size * k)

## Just the face of `tex`, as a square texture.
static func face(id: String, tex: Texture2D) -> AtlasTexture:
	var a := AtlasTexture.new()
	a.atlas = tex
	a.region = face_rect(id, tex)
	return a

## The square of the drawing that a round frame shows: the face with a little air, so that a circle keeps hat and chin.
static func round_box(id: String) -> Rect2:
	var b := face_box(id)
	return Rect2(b.position - b.size * Vector2(0.07, 0.11), b.size * 1.14)

## The face of `tex` in a round frame, drawn straight onto `ci` (for a _draw or a draw signal).
static func draw_face(ci: CanvasItem, id: String, tex: Texture2D, c: Vector2, r: float, tint := Color.WHITE) -> void:
	var b := round_box(id)
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	for i in 40:
		var d := Vector2.from_angle(TAU * i / 40.0)
		pts.append(c + d * r)
		uvs.append((b.get_center() + d * b.size * 0.5) / CANVAS)
	ci.draw_colored_polygon(pts, tint, uvs, tex)

## Where the whole drawing goes so that its head-and-chest box sits at `pos`, `k` screen pixels to a drawing pixel.
static func figure_rect(pos: Vector2, k: float) -> Rect2:
	return Rect2(pos - BUST.position * k, CANVAS * k)
