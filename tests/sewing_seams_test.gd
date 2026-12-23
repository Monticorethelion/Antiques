extends "res://tools/test_base.gd"
## Tracker #25: the split, the stitches and the loose beads sit on the item's own picture.
## Every sewn piece has a hand-placed seam (ws_seams.gd) that stays on the item, the stitches follow
## that seam, and sewing it shut finishes the job.

const WS := preload("res://scenes/workshop/ws_common.gd")
const Seams := preload("res://scenes/workshop/ws_seams.gd")
const Repair := preload("res://scenes/workshop/ws_repair.gd")

func run() -> void:
	GameState.load_preset("midgame")
	GameState.set_flag("ws_intro_done")
	var sewn := 0
	for id in ItemDB.all_ids():
		var kind := WS.repair_kind({"id": id})
		if kind == "stitch":
			sewn += 1
			await _check_seam(str(id))
		elif kind == "restring":
			sewn += 1
			_check_beads(str(id))
	check(sewn >= 23, "found the sewn pieces (%d)" % sewn)
	for id in Seams.SEAMS:
		eq(WS.repair_kind({"id": id}), "stitch", "%s has a seam and is a stitch job" % id)
	# a piece with no seam of its own yet still tears on the item
	for id in ["ringmaster_tailcoat", "gossip_bench", "western_boots", "flying_helmet"]:
		var img := WS.alpha_image(id)
		_on_item(img, Seams.smooth(Seams.fallback(img, WS.bounds(img))), "%s fallback seam" % id)

func _on_item(img: Image, pts: PackedVector2Array, what: String) -> void:
	for p in pts:
		if not WS.inside(img, p / Seams.ART, 0.016):
			check(false, "%s leaves the item at %s" % [what, str(p)])
			return
	check(true, what + " stays on the item")

func _check_seam(id: String) -> void:
	check(Seams.SEAMS.has(id), "%s has a hand-placed seam" % id)
	var img := WS.alpha_image(id)
	var line := Seams.smooth(Seams.seam(id, img, WS.bounds(img)).path)
	_on_item(img, line, id + " seam")
	check(Seams.length(line) >= 110.0, "%s seam is long enough to sew (%d)" % [id, int(Seams.length(line))])
	var g = Repair.new()
	g.setup({"id": id, "uid": "t_" + id, "condition": 45, "dirt": 0})
	tree.root.add_child(g)
	await frames(2)
	eq(g.method, "stitch", id + " is stitched")
	for i in g.stitch_pts.size():
		var off := 1e9
		for k in range(1, g.seam_pts.size()):
			off = minf(off, g.stitch_pts[i].distance_to(Geometry2D.get_closest_point_to_segment(g.stitch_pts[i], g.seam_pts[k - 1], g.seam_pts[k])))
		check(off < 1.0, "%s stitch %d is on the split (%.1f px off)" % [id, i + 1, off])
	g._stitch_press(Vector2(640, 300))   # ready
	while g.stitch_idx < g.stitch_pts.size():
		g.ring_t = 1.0
		g._stitch_press(g.stitch_pts[g.stitch_idx])
	check(g.complete, id + " sews shut")
	for k in 20:
		check(g._seam_open(g.seam_len * k / 19.0 * 0.999) == 0.0, "%s closed at %d/19" % [id, k])
	g.queue_free()
	await frames(1)

func _check_beads(id: String) -> void:
	check(Seams.BEADS.has(id), "%s has its beads placed" % id)
	var img := WS.alpha_image(id)
	for p in Seams.BEADS[id].at:
		check(WS.alpha_at(img, p / Seams.ART) > 0.9, "%s bead at %s is on the item" % [id, str(p)])
