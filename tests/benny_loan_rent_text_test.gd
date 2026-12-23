extends "res://tools/test_base.gd"
## While Benny's teapot loan is owed, every place that names the rent means the rent alone: only that ends the
## lease. The loan is named beside it, and waits when the till can't cover both.
## Run: tools/test.sh tests/benny_loan_rent_text_test.gd

const Evening := preload("res://scenes/hub/evening_summary.gd")
const RENT := 550
const LOAN := 200

func _ledger_line() -> String:
	var m = Evening.new()
	PModal.root_add(m)
	await frames(2)
	var out := ""
	for l in m.find_children("*", "RichTextLabel", true, false):
		if l.get_parsed_text().strip_edges().begins_with("Rent "):
			out = l.get_parsed_text().strip_edges()
	m.close(null)
	await wait(0.4)
	return out

func run() -> void:
	GameState.load_preset("midgame")
	GameState.autosave_enabled = false
	GameState.day = 70
	GameState.minute = 1200
	GameState.flags["benny_debt"] = LOAN
	GameState.stats["pace_log"] = []
	eq(GameState.rent_for_week(10), RENT, "week 10's rent")
	await goto("hub", {"skip_flow": true})
	var hub = scene()

	# the till covers the rent, not the loan
	GameState.money = RENT + 50
	var t := await _ledger_line()
	check(t.contains("$550") and not t.contains("short") and not t.contains("lease"), "the rent's covered: " + t)
	check(t.contains("Benny") and t.contains("$200") and t.contains("waits"), "Benny's loan waits: " + t)
	var p := str(hub.planner.pace_text()[0])
	check(p.contains("$50 to spare") and p.contains("Benny's $200 waits"), "the planner: " + p)
	GameState.stats["pace_log"] = [0]
	GameState.stats["worth_morning"] = GameState.book_worth()
	p = str(hub.planner.pace_text()[0])
	check(p.contains("$50 spare") and p.contains("Benny's $200 waits") and not p.contains("short"), "the planner's pace: " + p)

	# both
	GameState.money = RENT + LOAN + 30
	t = await _ledger_line()
	check(t.contains("$550") and t.contains("covered") and t.contains("$200") and not t.contains("waits"), "both covered: " + t)

	# short of the rent itself
	GameState.money = RENT - 40
	t = await _ledger_line()
	check(t.contains("$550") and t.contains("$40 short") and t.contains("ends the lease"), "short by what the rent needs: " + t)

	# the days before, and the morning's headline
	GameState.day = 67
	GameState.money = RENT + 50
	t = await _ledger_line()
	check(t.contains("Rent $550") and t.contains("$200") and t.contains("in 3 days"), "three days out: " + t)
	GameState.day = 70
	GameState.flags["venue_events"] = {}
	t = hub.morning_headline()
	check(t.contains("Rent of $550") and t.contains("Benny's $200"), "the morning's headline: " + t)

	# paid back: no word of it
	GameState.flags["benny_debt"] = 0
	t = await _ledger_line()
	check(t.contains("You're covered.") and not t.contains("Benny"), "no loan: " + t)
