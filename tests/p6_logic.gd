extends "res://tools/test_base.gd"
## P6 logic checks: thrift stock & deals, art bounds.

const Kit := preload("res://scenes/venues/thrift/p6_kit.gd")
const TData := preload("res://scenes/venues/thrift/thrift_data.gd")

const ALL := [
	"res://scenes/venues/thrift/thrift.gd", "res://scenes/venues/thrift/thrift_bin_view.gd",
	"res://scenes/venues/thrift/thrift_rack_view.gd", "res://scenes/venues/thrift/thrift_shelf_view.gd",
	"res://scenes/venues/antique_store/antique_store.gd", "res://scenes/venues/antique_store/june_haggle.gd",
	"res://scenes/venues/antique_store/antique_display.gd",
	"res://scenes/venues/online/online.gd",
	"res://scenes/venues/online/swap_app.gd",
	"res://scenes/venues/online/swap_phone.gd",
	"res://scenes/venues/online/swap_data.gd",
	"res://scenes/venues/online/swap_photo.gd",
	"res://scenes/venues/online/swap_pickup.gd",
	"res://scenes/venues/online/swap_scroll.gd",
	"res://scenes/venues/online/seller_bust.gd",
	"res://scenes/venues/thrift/thrift_clues.gd", "res://scenes/venues/thrift/thrift_inspect.gd",
	"res://scenes/venues/thrift/thrift_lookup.gd",
]

func run() -> void:
	for p in ALL:
		var sc = load(p)
		check(sc != null and sc.can_instantiate(), "script compiles: " + p)
	GameState.load_preset("midgame")
	for id in ["tin_mouse", "merriweather_vol1", "paint_by_number", "leather_satchel", "box_camera"]:
		print(id, " bounds=", Kit.art_bounds(id), " fit=", Kit.fit_px(id, 130, 100))
	var st := TData.stock(17)
	check(st.shelves.size() >= 6, "shelves stocked")
	check(st.rack.size() >= 1, "rack stocked")
	check(st.bin.size() >= 4, "bin stocked")
	var plan := TData.checkout_plan(st.bin.slice(0, 4), {"kind": "bag"})
	print("bag plan ", plan.total, " plain ", plan.plain_total)
	check(plan.total <= plan.plain_total, "bag never costs more")
	# --- reading pieces at Second Chances: clues, never answers --------------------------------
	var Clues = load("res://scenes/venues/thrift/thrift_clues.gd")
	var Lookup = load("res://scenes/venues/thrift/thrift_lookup.gd")
	var fakes := 0
	var sleepers := 0
	var lures := 0
	for d in range(1, 29):
		var sd: Dictionary = TData.stock(d)
		for stn in TData.STATIONS:
			for e in sd[stn]:
				var cl: Dictionary = e.clues
				var nm := str(ItemDB.get_def(str(e.inst.id)).name)
				check(str(cl.label).to_lower() != nm.to_lower(), "label is not the catalogue name: " + nm)
				check(not str(cl.mark.note).contains(nm), "mark note doesn't name the piece")
				if not bool(e.inst.authentic):
					fakes += 1
					check(not bool(e.sleeper), "a fake is never a sleeper")
					check(str(cl.mark.style) != "soft", "a fake never has a soft genuine mark")
				if bool(e.sleeper):
					sleepers += 1
				if bool(e.lure):
					lures += 1
	print("28 days: fakes ", fakes, " sleepers ", sleepers, " lures ", lures)
	check(fakes >= 20, "reproductions turn up most days")
	check(lures > sleepers, "keen-eye glints also land on reproductions")
	# verdicts: unflipped genuine and unflipped fake read the same (no leak before the workshop)
	var rng2 := RandomNumberGenerator.new()
	rng2.seed = 5
	var g := ItemDB.make_instance("tin_mouse", "thrift", rng2)
	g.authentic = true
	var f2 := ItemDB.make_instance("tin_mouse", "thrift", rng2)
	f2.authentic = false
	var eg := {"inst": g, "sleeper": false, "flipped": false, "clues": Clues.read(g)}
	var ef := {"inst": f2, "sleeper": false, "flipped": false, "clues": Clues.read(f2)}
	eq(Lookup.verdict(eg).text, Lookup.verdict(ef).text, "unchecked pieces get the same verdict")
	eq(Clues.misspell("HOLLIS & WREN", 0) != "HOLLIS & WREN", true, "misspell changes the stamp")
	await _bought_piece_leaves_the_floor()

## A piece you paid for is off the floor for the rest of the visit: no second sale of the same piece.
func _bought_piece_leaves_the_floor() -> void:
	GameState.autosave_enabled = false
	GameState.load_preset("midgame")
	GameState.day = 9
	GameState.minute = 540
	GameState.money = 5000
	GameState.flags["p6_met_ike"] = true
	Engine.time_scale = 8.0
	await goto("venue_thrift", {"no_travel": true})
	var s = scene()
	await _talk_until(func(): return not s.busy and not VN.active)
	var picked: Array = []
	for st in TData.STATIONS:
		picked.append(s._free(st)[0])
		s.add_to_basket(picked[-1])
	var owned := GameState.inventory.size()
	var paid := [false]
	var pay := func():
		await s.checkout()
		paid[0] = true
	pay.call()
	await _talk_until(func(): return paid[0])
	check(paid[0], "Ike rang up the basket")
	eq(GameState.inventory.size(), owned + picked.size(), "every piece was bought")
	for e in picked:
		s.open_station(e.station)
		check(not s.view.entries.any(func(x): return x.key == e.key), "the paid piece is gone from the " + str(e.station))
	Engine.time_scale = 1.0

## Taps through the talk and the look-up card until `done` says so.
func _talk_until(done: Callable) -> void:
	for i in 600:
		if done.call():
			return
		var back := find_button("Back inside")
		if back:
			back.pressed.emit()
		elif VN.active:
			VN._tap()
		await wait(0.1)
