extends "res://tools/test_base.gd"
## The requests board shows every request you've taken on, however many: 1, 8, 9 and all 11 regulars asking
## at once, at each screen shape. Everything you can tap is at least 84 units and on screen.

const BL := preload("res://scenes/booth/booth_logic.gd")
const RequestsBoard := preload("res://scenes/booth/requests_board.gd")
const SHAPES := [Vector2i(1280, 720), Vector2i(1600, 720), Vector2i(1280, 1153)]
const TAP_MIN := 84.0

func run() -> void:
	GameState.autosave_enabled = false
	for shape in SHAPES:
		tree.root.size = shape
		await frames(2)
		for n in [1, 8, 9, 11]:
			await _board(shape, n)
	tree.root.size = Vector2i(1280, 720)

## Pins up `n` requests, soonest first in the order returned.
func pin(n: int) -> Array:
	GameState.load_preset("midgame")
	BL.register_cast()
	var cids: Array = BL.defs().keys().slice(0, n)
	for cid in BL.defs():
		BL.cstate(str(cid)).request = null
	for i in cids.size():
		var st := BL.cstate(str(cids[i]))
		st.regular = true
		st.request = {"id": ItemDB.all_ids()[i * 7], "min_condition": 60, "max_dirt": 15 if i % 2 else 100,
			"deadline": GameState.day + i, "reward": 90 + i * 45}
	return cids

func _board(shape: Vector2i, n: int) -> void:
	var what := "%dx%d, %d requests" % [shape.x, shape.y, n]
	var cids := pin(n)
	eq(cids.size(), n, what + ": that many regulars exist")
	var m := RequestsBoard.new()
	PModal.root_add(m)
	await wait(0.6)
	var seen := faces(m)
	_check_buttons(m, what)
	var guard := 0
	while can_go_on(m) and guard < 10:
		guard += 1
		await press_button("Next")
		var page := faces(m)
		check(page.size() > 0, what + ": no empty page")
		seen.append_array(page)
		_check_buttons(m, what)
	eq(seen, cids, what + ": each one shown once, soonest deadline first")
	if guard > 0:
		await press_button("Previous")
		check(can_go_on(m), what + ": and back again")
	await press_button("Close")
	await wait(0.4)
	check(not is_instance_valid(m), what + ": Close closes it")

func can_go_on(m: Node) -> bool:
	var b := find_button("Next", m)
	return b != null and not b.disabled

## Whose cards can be seen now, by the portrait on each.
func faces(m: Node) -> Array:
	var out: Array = []
	for t: TextureRect in m.find_children("*", "TextureRect", true, false):
		if t.is_visible_in_tree() and t.texture is AtlasTexture:
			var path: String = (t.texture as AtlasTexture).atlas.resource_path
			if path.contains("/customers/"):
				out.append(path.get_base_dir().get_file())
	return out

func _check_buttons(m: Node, what: String) -> void:
	var screen := tree.root.get_visible_rect()
	check(screen.encloses((m as PModal).panel.get_global_rect()), what + ": the whole board is on screen")
	for b: BaseButton in m.find_children("*", "BaseButton", true, false):
		if b.is_visible_in_tree():
			var r := b.get_global_transform() * Rect2(Vector2.ZERO, b.size)
			check(r.size.x >= TAP_MIN - 0.5 and r.size.y >= TAP_MIN - 0.5, "%s: '%s' is easy to tap (%s)" % [what, str(b.get("text")), str(r.size)])
