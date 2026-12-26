extends "res://tools/test_base.gd"
## "Spent on stock" in the office ledger, and the icon of a line in the evening ledger: what you pay for pieces is
## stock, whatever they're called; decorations, loans, the restorer and the Society aren't.
## Run: tools/test.sh tests/spent_on_stock_test.gd

const KINDS := {
	"stock": ["Second Chances: Meadowlark Coffee Canister", "Second Chances: Walnut Tambour Mantel Clock", "Swapline: Speckled Enamel Coffee Pot",
		"Storage unit 24D", "Unit 31C (Kessler)", "Estate sale: The Okafors", "Porch Sale Saturday: Railway Lantern", "Porch Sale Sunday: Railway Lantern",
		"Hartwell's lot 3: Meadowlark Coffee Canister (hammer $40 + 15% premium)", "Picker: Mantel Clock", "Bought from Priya", "Bought back: Larkspur Creamer",
		"Ike's call", "Ike's call (he'll drop it round)", "Marisol: Ruth Bellweather's box", "Albright's: Larkspur cake stand", "Story: Railway Lantern"],
	"upgrade": ["Booth decor: Fairy Lights", "Decor: Cathedral Radio", "Booth expansion", "Workshop: loupe", "Workshop: bench space", "Dot's list: The sign"],
	"costs": ["Paid Benny back: the teapot loan", "Paid Dot back: her loan", "Restorer", "Restoring the Charger: cleaning", "The Historical Society: the glass negatives",
		"Staked and lost: Vivian's wager", "Coffee for the room (Vivian's wager)", "Returned the rest of Vivian's stake", "Returned Dot's sherry money",
		"Refund: 'barn find' sign reported", "Dot's cut: Coffee Pot", "Swapline listing fee", "Hauling, unit 24D",
		"Hartwell's specialist's fee: Mantel Clock", "Hartwell's bought-in fee: Mantel Clock"],
	"rent": ["Rent: week 5", "Rent: week 5 (part)", "Rent: arrears"],
}

func run() -> void:
	GameState.new_game()
	GameState.autosave_enabled = false
	GameState.money = 100000
	for kind in KINDS:
		for why in KINDS[kind]:
			var before := int(GameState.stats.spent_items)
			GameState.add_money(-10, why)
			eq(int(GameState.stats.spent_items) - before, 10 if kind == "stock" else 0, "spent on stock: " + why)
			eq(GameState.ledger_kind(GameState.ledger[-1]), kind, "the line's kind: " + why)
	# a deposit is the first part of a piece's price
	var had := int(GameState.stats.spent_items)
	GameState.add_money(-10, "Swapline deposit")
	eq(int(GameState.stats.spent_items) - had, 10, "a deposit counts towards the piece")
	eq(GameState.ledger_kind({"amount": 40, "reason": "Sold Meadowlark Coffee Canister"}), "sale", "a sale")
