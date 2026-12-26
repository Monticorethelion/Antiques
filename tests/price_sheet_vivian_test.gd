extends "res://tools/test_base.gd"
## The booth's price sheet when Vivian finds out that the piece on it is a copy.
## Run: tools/test.sh tests/price_sheet_vivian_test.gd

const BL := preload("res://scenes/booth/booth_logic.gd")
const FR := preload("res://autoload/friendship.gd")

func run() -> void:
	GameState.autosave_enabled = false
	GameState.load_preset("midgame")
	GameState.flags["dot_offer_seen"] = true
	GameState.relationships["vivian"] = 0
	var FV = load("res://autoload/favours.gd")
	FR.entry("vivian")["met"] = true
	FR.entry("vivian")["warm"] = 400
	FV.ent("vivian")["told"] = 3
	var r := RandomNumberGenerator.new()
	r.seed = 9
	await goto("booth")
	await wait(0.6)
	# [what is pressed after her answer, a tag set by hand (0: the booth's own)]
	for c in [[["Done"], 0], [["Market", "Done"], 0], [["Done"], 90], [["Market", "Done"], 90]]:
		var it: Dictionary = ItemDB.make_instance("mantel_clock", "estate", r)
		it.authentic = false
		it.paid = 5
		it.erase("ask_price")
		GameState.add_item(it)
		it = GameState.get_item(str(it.uid))
		BL.auto_tag(it)
		if c[1] > 0:
			it.ask_price = c[1]
			it.erase("tag_auto")
		var before := int(it.ask_price)
		scene()._open_piece(str(it.uid))
		await wait(0.5)
		check(await press_button("Ask Vivian"), "she can be asked")
		await wait(0.3)
		check(bool(it.get("repro_known", false)), "she sees that it's a copy")
		for b in c[0]:
			await press_button(b)
			await wait(0.3)
		await wait(0.4)
		var own: bool = c[1] > 0 and c[0].size() == 1
		eq(int(it.ask_price), before if own else BL.default_ask(it), "tagged $%d, %s: the tag (a copy's is $%d)" % [before, " and ".join(c[0]), BL.default_ask(it)])
