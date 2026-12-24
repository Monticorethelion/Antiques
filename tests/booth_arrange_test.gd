extends "res://tools/test_base.gd"
## Arranging the booth: what Undo brings back, stacks that need more room, and the mall's tables taken out,
## swapped and dressed. Every test_ function runs, on the real booth.
## Run: tools/test.sh tests/booth_arrange_test.gd

const BL := preload("res://scenes/booth/booth_logic.gd")
const LY := preload("res://scenes/booth/layout.gd")
const ST := preload("res://scenes/booth/stacks.gd")
const SW := preload("res://scenes/booth/swapline_market.gd")
const GF := preload("res://autoload/gifts.gd")

var rng := RandomNumberGenerator.new()
var b
var U := {}

func run() -> void:
	GameState.autosave_enabled = false
	for m in get_method_list():
		if str(m.name).begins_with("test_"):
			print("- ", m.name)
			await call(m.name)
	print("booth_arrange_test: %d failed" % failures)

## The booth with nothing on show, the mall's first furniture, and these in the stockroom.
func fresh(ids: Array, ft := 12) -> void:
	GameState.load_preset("midgame")
	GameState.flags["dot_offer_seen"] = true
	GameState.flags.erase(LY.KEY)
	GameState.flags.erase(ST.KEY)
	GameState.booth.fill("")
	GameState.inventory.clear()
	GameState.listings.clear()
	GameState.workshop_jobs.clear()
	GameState.booth_size = 8 + ft - 10
	rng.seed = 5
	U.clear()
	for id in ids:
		var it: Dictionary = ItemDB.make_instance(id, "estate", rng)
		it.condition = 90
		it.authentic = true
		GameState.add_item(it)
		U[id] = str(it.uid)
	BL.DC.check()
	BL.DC.data().news.clear()
	BL.KF.data().news.clear()
	await goto("booth")
	b = scene()
	check(not b._blocked(), "nothing is open over the booth")

func at(id: String) -> int:
	return BL.slot_of(U[id])

func on(id: String) -> String:
	return str(LY.pos_of(at(id)).get("on", ""))

func turned(id: String) -> bool:
	return bool(LY.pos_of(at(id)).get("flip", false))

func mall(kind: String) -> String:
	for f in LY.data().fix:
		if str(LY.data().fix[f].kind) == kind:
			return str(f)
	return ""

func stand_ins() -> Array:
	return LY.data().fix.keys().filter(func(f): return bool(LY.data().fix[f].get("fill", false)))

## Puts a piece out: on "floor", "front", or a holder, `x` inches from the booth's left wall or the holder's middle.
func put(id: String, where: String, x := 0.0) -> void:
	var h := LY.holder(where)
	var p := LY.snap(LY.scene(), [id], where, x + (float(h.x) if not h.is_empty() else 0.0))
	check(not p.is_empty() and b.place(U[id], p), "%s goes on %s" % [id, where])

func tap_stage(p: Vector2) -> void:
	b._on_down(p)
	b._on_up(p)

## Someone you've met, who can be given things.
func _friend() -> String:
	return str(GameState.FR.friends().filter(func(n): return GF.friend_block(n) == "")[0])

func on_fixture(f: String) -> Vector2:
	var r: Rect2 = b.stage._fixture_rect(f)
	return Vector2(r.get_center().x, r.end.y - r.size.y * 0.25)

# ---------------------------------------------------------------------------------------- Undo and pieces that left
func test_undo_leaves_what_is_no_longer_for_sale() -> void:
	var ways := {
		"listed on Swapline": func(u): SW.list_item(GameState.get_item(u), 20),
		"on the bench": func(u): GameState.workshop_jobs.append({"uid": u, "kind": "clean"}),
		"set aside as a gift": func(u): eq(GF.set_aside(u, _friend()), "", "set aside"),
		"sold or given away": func(u): GameState.remove_item(u),
	}
	for way in ways:
		await fresh(["tin_robot", "music_box"])
		b.open_panel("stock")
		put("tin_robot", mall("table") + ":0", -10.0)
		put("music_box", mall("table") + ":0", 10.0)
		b.take_down(U.music_box)
		b.take_down(U.tin_robot)
		ways[way].call(U.tin_robot)
		b._refresh_all()
		b.undo()
		eq(at("tin_robot"), -1, "%s: Undo doesn't put it back on show" % way)
		b.undo()
		check(at("music_box") >= 0, "%s: Undo still brings back the other one" % way)
		eq(at("tin_robot"), -1, "%s: nor does the next Undo" % way)

func test_undo_of_a_listed_table_keeps_what_stood_on_it() -> void:
	await fresh(["pemberton_sideboard", "tin_robot"], 16)
	b.open_panel("stock")
	put("pemberton_sideboard", "floor", 100.0)
	put("tin_robot", "s%d:0" % at("pemberton_sideboard"))
	var was := LY.rect_of_slot(at("tin_robot"))
	b.take_down(U.pemberton_sideboard)
	SW.list_item(GameState.get_item(U.pemberton_sideboard), 200)
	b.undo()
	eq(at("pemberton_sideboard"), -1, "the listed sideboard stays off show")
	check(LY.rect_of_slot(at("tin_robot")).is_equal_approx(was), "the robot stands where it stood")

# ---------------------------------------------------------------------------------------- trying on a cloth
func test_no_cloth_for_sale_without_a_table_to_put_it_on() -> void:
	var ways := {
		"table removed": func(f): b.remove_mall(f),
		"Choose another": func(_f): find_button("Choose another", b.dress_panel).pressed.emit(),
		"tap on the shelves": func(_f): tap_stage(on_fixture(mall("shelves"))),
		"tap beside everything": func(_f): tap_stage(b.stage.to_screen(Vector2(60.0, 8.0))),
	}
	for way in ways:
		await fresh([])
		b.open_panel("dress")
		b.stage.aim(true)
		var dp = b.dress_panel
		var f := mall("table")
		tap_stage(on_fixture(f))
		eq(dp.selected, f, "the table is picked")
		for e in dp.STY.list("cloth"):
			if not dp.DC.has("cloth", str(e[0])) and int((dp.DC.entry("cloth", str(e[0]))["get"] as Dictionary).get("buy", 0)) > 0:
				dp.wanted = "cloth:" + str(e[0])
				break
		dp.refresh()
		check(find_button("Buy it", dp) != null, "a cloth can be bought for the table")
		ways[way].call(f)
		await frames(2)
		check(dp.selected != f, "%s: the table isn't picked any more" % way)
		check(find_button("Buy it", dp) == null, "%s: no cloth is offered" % way)
