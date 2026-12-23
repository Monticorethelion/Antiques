extends "res://tools/shot_script_base.gd"
## Every piece that is mended with a needle (stitch / re-string), as it lies on the mat: damaged,
## then finished, then as photographed for the result card. Contact sheets of the work area, so a seam that misses its item is easy to spot.
## ONLY=<id>,<id> tools/shot.sh tests/shots/sewing_sheet.gd shoots just those.

const WS := preload("res://scenes/workshop/ws_common.gd")
const Repair := preload("res://scenes/workshop/ws_repair.gd")
const CROP := Rect2i(320, 120, 640, 580)
const CELL := Vector2i(426, 386)

var starts: Array = []
var ends: Array = []
var photos: Array = []

func sewn_ids() -> Array:
	var only := OS.get_environment("ONLY")
	if only != "":
		return Array(only.split(","))
	var out: Array = []
	for id in ItemDB.all_ids():
		if WS.repair_kind({"id": id}) in ["stitch", "restring"]:
			out.append(str(id))
	return out

func grab() -> Image:
	await RenderingServer.frame_post_draw
	var img := tree.root.get_viewport().get_texture().get_image()
	img = img.get_region(CROP)
	img.resize(CELL.x, CELL.y, Image.INTERPOLATE_LANCZOS)
	return img

func sheet(imgs: Array, name: String) -> void:
	for p in range(0, imgs.size(), 9):
		var page := imgs.slice(p, p + 9)
		var out := Image.create(CELL.x * 3, CELL.y * int(ceil(page.size() / 3.0)), false, page[0].get_format())
		for i in page.size():
			out.blit_rect(page[i], Rect2i(Vector2i.ZERO, CELL), Vector2i(i % 3, i / 3) * CELL)
		shot_count += 1
		out.save_png("%s/%02d_%s_%d.png" % [harness.shot_dir, shot_count, name, p / 9 + 1])

func run() -> void:
	GameState.load_preset("midgame")
	GameState.set_flag("ws_intro_done")
	var ids := sewn_ids()
	print("SEWN: ", ids.size(), " ", ids)
	var layer := CanvasLayer.new()
	layer.layer = 60
	tree.root.add_child(layer)
	for id in ids:
		var ov = Repair.new()
		ov.setup({"id": id, "uid": "sew_" + id, "condition": 45, "dirt": 0, "paid": 10})
		layer.add_child(ov)
		await wait(0.75)
		starts.append(await grab())
		if ov.method == "stitch":
			ov.stitch_armed = true
			while ov.stitch_idx < ov.stitch_pts.size():
				ov.ring_t = 1.0
				ov._stitch_press(ov.stitch_pts[ov.stitch_idx])
		else:
			while ov.rs_next < ov.stitch_pts.size():
				ov.rs_drag = ov.rs_next
				ov.beads_loose[ov.rs_next].p = ov.stitch_pts[ov.rs_next]
				ov._rs_release(Vector2.ZERO)
				ov.tension_on = true
				ov.tension = 0.68
				ov._rs_release(Vector2.ZERO)
		await wait(1.0)
		ends.append(await grab())
		await ov.capture_after()
		var ph := Image.create(CELL.x, CELL.y, false, ends[0].get_format())
		ph.fill(Color("#e9dcc2"))
		for k in 2:
			var im: Image = [ov.before_tex, ov.after_tex][k].get_image()
			im.resize(205, 205, Image.INTERPOLATE_LANCZOS)
			im.convert(Image.FORMAT_RGBA8)
			ph.convert(Image.FORMAT_RGBA8)
			ph.blend_rect(im, Rect2i(0, 0, 205, 205), Vector2i(4 + k * 212, 90))
		photos.append(ph)
		ov.queue_free()
		await frames(2)
	sheet(starts, "damaged")
	sheet(ends, "mended")
	sheet(photos, "photos")
	layer.queue_free()
