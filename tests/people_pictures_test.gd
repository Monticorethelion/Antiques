extends "res://tools/test_base.gd"
## Small pictures of people, measured against the drawings: the whole head, from the crown or hat to the chin, is in.

const MOODS := ["neutral", "smile", "laugh", "worried", "annoyed", "surprised", "thinking"]
## The mouth (with the lower lip) and the chin on a face as art/characters/_src/face.py draws it.
const LIP := Vector2(325, 448)
const MOUTH := [Vector2(301, 432), LIP, Vector2(342, 432)]
const CHIN := Vector2(325, 470)

func run() -> void:
	faces()
	seller_circles()
	tell_cards()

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

## Swapline's round seller pictures: five kinds of seller, three looks each.
func seller_circles() -> void:
	var app = load("res://scenes/venues/online/swap_app.gd").new()
	for persona in app.SData.FIRST:
		for i in 3:
			var seller := {"name": app.SData.FIRST[persona][i] + " K.", "persona": persona, "color": "#6b4a6e", "initials": "K"}
			var id: String = app.SData.art_dir(seller)
			var pic: Control = app._avatar(seller, 72.0)
			var m: ShaderMaterial = pic.get_child(0).material
			var at := head_at(id, "neutral")
			for spot in [crown(id), at * LIP, at * CHIN]:
				var off: Vector2 = (spot / PersonArt.CANVAS - param(m, "center")) / param(m, "win")
				check(off.length() < 0.5, "%s: %s in the round picture (%.2f of 0.5 from its middle)" % [id, spot, off.length()])
			check(param(m, "win").x < 0.5, "%s: the face fills the round picture" % id)
			pic.free()
	app.free()

## At the rope line, the card with a rival's sign and its tail leave their mouth free, and the name on the plate too.
func tell_cards() -> void:
	var AData := load("res://scenes/venues/auction/auction_data.gd")
	var Finale := load("res://scenes/hub/finale_auction.gd")
	var who: Dictionary = AData.RIVALS.duplicate()
	who["panama"] = Finale.PANAMA
	for rid in who:
		var bust: Control = (Finale.PanamaBust if rid == "panama" else load("res://scenes/venues/auction/rival_bust.gd")).new()
		tree.root.add_child(bust)
		bust.setup(rid, 7)
		var id: String = rid if who[rid].get("cast", false) else "rv_" + rid
		for tic in [who[rid].tell_near, who[rid].tell_bluff]:
			if tic == "":
				continue
			bust.set_tell("%s %s." % [who[rid].short, tic])
			var card: Rect2 = bust.tell_card()
			var tail := PackedVector2Array(bust.TELL_TAIL.map(func(p): return p + Vector2(card.get_center().x, card.position.y)))
			var figure := Transform2D(0, Vector2.ONE * bust.SC, 0, Vector2(bust.W * 0.5 - 6 - 450 * bust.SC, bust.TOP))
			for mood in MOODS:
				if FileAccess.file_exists(art(id) % mood):
					for spot in MOUTH:
						var at: Vector2 = figure * head_at(id, mood) * spot
						check(at.y < card.position.y - 4.0 and not Geometry2D.is_point_in_polygon(at, tail), "%s %s: mouth %s clear of the card %s and its tail" % [rid, mood, at, card])
			check(card.end.y < bust.PORTRAIT_H, "%s: the card ends at %.0f, on the name plate's top edge at most" % [rid, card.end.y])
		bust.free()

## A material's setting, or the shader's own number when it has none.
func param(m: ShaderMaterial, key: String) -> Vector2:
	var v = m.get_shader_parameter(key)
	if v is Vector2:
		return v
	var n := RegEx.create_from_string("vec2 %s = vec2\\(([^,]+), ([^)]+)\\)" % key).search(m.shader.code)
	return Vector2(float(n.get_string(1)), float(n.get_string(2)))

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
