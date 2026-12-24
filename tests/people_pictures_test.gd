extends "res://tools/test_base.gd"
## Small pictures of people, measured against the drawings: the whole head, from the crown or hat to the chin, is in.

const MOODS := ["neutral", "smile", "laugh", "worried", "annoyed", "surprised", "thinking"]
## The lower lip and the chin on a face as art/characters/_src/face.py draws it.
const LIP := Vector2(325, 448)
const CHIN := Vector2(325, 470)

func run() -> void:
	faces()

## Notes, medallions and the log cut the face out by data/faces.json.
func faces() -> void:
	for id in JSON.parse_string(FileAccess.get_file_as_string("res://data/faces.json")):
		var b := PersonArt.face_box(id)
		var top := crown(id)
		check(b.has_point(top), "%s: crown or hat %s in the small picture %s" % [id, top, b])
		for mood in MOODS:
			if FileAccess.file_exists(art(id) % mood):
				var at := head_at(id, mood)
				check(b.has_point(at * LIP), "%s %s: mouth %s in the small picture %s" % [id, mood, at * LIP, b])
				check(b.has_point(at * CHIN), "%s %s: chin %s in the small picture %s" % [id, mood, at * CHIN, b])

# --------------------------------------------------------------------------------------------- the drawings
## Path of a person's drawings, with %s for the mood.
func art(id: String) -> String:
	for p in ["res://art/characters/%s/", "res://art/customers/%s/", "res://scenes/venues/online/art/sellers/%s/"]:
		if FileAccess.file_exists(p % id + "neutral.svg"):
			return p % id + "%s.svg"
	if id == "rv_panama":
		return "res://scenes/hub/art/panama_%s.svg"
	return "res://scenes/venues/auction/rivals/" + id.trim_prefix("rv_") + "_%s.svg"

## The highest point of the neutral drawing: hair or hat.
func crown(id: String) -> Vector2:
	var im := Image.new()
	im.load_svg_from_string(FileAccess.get_file_as_string(art(id) % "neutral"), 0.25)
	var y := im.get_used_rect().position.y
	return Vector2(im.get_region(Rect2i(0, y, im.get_width(), 1)).get_used_rect().get_center().x, y) * 4.0

## From the face as it was designed to the 900x1400 drawing: the figure's transform, then the head's.
func head_at(id: String, mood: String) -> Transform2D:
	var svg := FileAccess.get_file_as_string(art(id) % mood)
	var head := RegEx.create_from_string("<g transform=\"([^\"]* scale\\(0\\.93\\) [^\"]*)\">").search(svg)
	var body := RegEx.create_from_string("<g transform=\"([^\"]*)\">").search(svg)
	var t := Transform2D.IDENTITY
	for m in RegEx.create_from_string("(\\w+)\\(([^)]*)\\)").search_all(body.get_string(1) + " " + head.get_string(1)):
		var n := m.get_string(2).split_floats(" ")
		match m.get_string(1):
			"translate":
				t = t.translated_local(Vector2(n[0], n[1]))
			"scale":
				t = t.scaled_local(Vector2(n[0], n[n.size() - 1]))
			"rotate":
				var c := Vector2(n[1], n[2])
				t = t.translated_local(c).rotated_local(deg_to_rad(n[0])).translated_local(-c)
	return t
