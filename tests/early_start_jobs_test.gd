extends "res://tools/test_base.gd"
## The evening ledger counts the bench jobs that are done when the next day starts, which is 7:30 with Dawn Patrol.
## Run: tools/test.sh tests/early_start_jobs_test.gd

const Evening := preload("res://scenes/hub/evening_summary.gd")

func run() -> void:
	for early in [false, true]:
		GameState.load_preset("midgame")
		GameState.autosave_enabled = false
		GameState.day = 23
		GameState.minute = 1200
		GameState.perks = ["dawn_patrol"] if early else []
		GameState.workshop_jobs = []
		for i in 2:   # one done at 7:20, one at 7:50
			GameState.workshop_jobs.append({"uid": str(GameState.inventory[i].uid), "kind": "clean", "done_at_abs_minute": 24 * 1440 + 440 + 30 * i})
		var m = Evening.new()
		PModal.root_add(m)
		await frames(2)
		var said := 0
		for l in m.find_children("*", "RichTextLabel", true, false):
			if l.get_parsed_text().contains("done by morning"):
				said = l.get_parsed_text().strip_edges().to_int()
		m.close(null)
		await wait(0.4)
		GameState.end_day()
		eq(GameState.minute, 450 if early else 480, "the day's start")
		eq(said, 2 - GameState.workshop_jobs.size(), "jobs promised by morning, early start %s" % early)
