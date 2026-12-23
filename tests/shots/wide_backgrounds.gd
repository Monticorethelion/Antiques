extends "res://tests/shots/p4_workshop.gd"
## Backgrounds that are drawn in code run to the right edge on phones, which are wider than 1280 at this
## height: the workshop's hands-on screens, the night, the thrift's stations, Albright's displays, the auction.
## Each picture at 1560 wide is also checked for a seam where the 1280 stage ends (a cabinet or Gus standing
## there changes up to half the rows; a background that stops there changes nearly all of them).

var W := 1280

## A picture, and at phone width a check that the picture doesn't change all the way down x = 1280.
func bg_shot(name: String) -> void:
	await shot("%d_%s" % [W, name])
	if W <= 1280:
		return
	var img := tree.root.get_viewport().get_texture().get_image()
	var n := 0
	for y in range(100, 700, 4):
		var a := img.get_pixel(1278, y)
		var b := img.get_pixel(1282, y)
		if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > 0.03:
			n += 1
	print("SEAM %s: %d of 150" % [name, n])
	check(n < 100, "%s: the background stops short of the screen's edge (%d of 150 rows change at 1280)" % [name, n])

func _skip_vn() -> void:
	for i in 40:
		if not VN.active:
			return
		if VN._choice != null and VN._choice.visible:
			VN._choice._on_pick(0)
		await advance_dialogue(1, 0.2)

func _workshop() -> void:
	give("kiln_street_plate", 55, 60)
	await goto("workshop")
	await _skip_vn()
	var ws = scene()
	ws.select(find_uid("kiln_street_plate"))
	for k in ["appraise", "clean", "repair"]:
		await wait(0.4)
		ws.open_game(k)
		await wait(0.9)
		check(is_instance_valid(ws.last_overlay), "the %s screen opened" % k)
		await bg_shot("workshop_" + k)
		ws.last_overlay.cancel()
		await wait(0.6)

func _night() -> void:
	await goto("hub", {"skip_flow": true})
	var n = load("res://scenes/hub/night_layer.gd").new()
	n.day_ending = 7
	tree.root.add_child(n)
	await n.shown
	n.show_events([{"type": "rent_paid", "week": 1, "amount": 200}])
	await wait(1.6)
	await bg_shot("night")
	n.queue_free()

func _venues() -> void:
	await goto("venue_thrift")
	await wait(1.0)
	await _skip_vn()
	for st in ["shelves", "rack", "bin"]:
		scene().open_station(st)
		await wait(0.9)
		await bg_shot("thrift_" + st)
	await goto("venue_antique")
	await wait(1.0)
	await _skip_vn()
	for d in ["vitrine", "wall", "case", "floor"]:
		scene().open_display(d)
		await wait(0.9)
		await bg_shot("albrights_" + d)
	await goto("venue_auction")
	await wait(1.0)
	await _skip_vn()
	await wait(0.6)
	scene().peek_current()
	await wait(0.25)
	await bg_shot("auction_door")
	for i in 400:
		var v = scene().current_view
		if v and is_instance_valid(v) and "leader" in v:
			break
		await wait(0.1)
	await wait(1.2)
	await bg_shot("auction_bidding")

func run():
	for w in [1280, 1560]:
		W = w
		tree.root.size = Vector2i(w, 720)
		GameState.load_preset("midgame")
		GameState.day = 17   # a Wednesday: the auction's on
		await _workshop()
		await _night()
		await _venues()
	return failures
