extends "res://tools/test_base.gd"
## The notebook's Folks page tells what happened: how often somebody came by, the days they bought something and
## the day they were last in. Nothing on it is guessed.
## Run: tools/test.sh tests/notebook_folks_test.gd

const BL := preload("res://scenes/booth/booth_logic.gd")
const DM := preload("res://scenes/booth/dot_minder.gd")

var nb

func run() -> void:
	GameState.new_game()
	GameState.autosave_enabled = false
	# one visit, one sale, a day ago
	GameState.day = 2
	visit("mabel")
	BL.record_sale("mabel", piece(), 30)
	# four visits, two sales on one of them and one on another, then a look round
	for d in [5, 9, 12, 20]:
		GameState.day = d
		visit("hank")
		for i in {5: 2, 12: 1}.get(d, 0):
			BL.record_sale("hank", piece(), 40 + d)
	# only ever served by Dot, a set of two among it
	GameState.day = 14
	DM.sell("priya", piece(), 25)
	DM.sell("priya", piece(), 25)
	DM.sell("priya", piece(), 25, true)
	GameState.day = 21
	await goto("notebook")
	nb = scene()
	nb.open_tab(2)
	await wait(1.0)
	await page("mabel", "1 purchase · 1 visit", [2], [2])
	await page("hank", "3 purchases · 4 visits", [5, 12, 20], [5, 12])
	await page("priya", "2 purchases · 1 visit", [14], [14])

func visit(cid: String) -> void:
	var st := BL.cstate(cid)
	st.visits = int(st.visits) + 1
	st["last_visit"] = GameState.day

func piece() -> Dictionary:
	var it := ItemDB.make_instance("cast_iron_skillet", "estate", RandomNumberGenerator.new())
	GameState.add_item(it)
	return it

func page(cid: String, meta: String, days: Array, bought: Array) -> void:
	nb.select_customer(cid)
	await wait(0.6)
	var said: Array = nb.right_root.find_children("*", "Label", true, false).filter(func(l): return "purchase" in l.text).map(func(l): return l.text)
	check(said.has(meta), "%s: %s, and the page says %s" % [cid, meta, said])
	var c: Dictionary = nb._customer_list().filter(func(x): return x.id == cid)[0]
	eq(nb._days_in(c), days, "%s: the days we know they were in" % cid)
	eq(nb._days_bought(c), bought, "%s: the days they bought something" % cid)
