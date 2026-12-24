extends "res://tools/test_base.gd"
## The evening ledger's visit buttons say all of their words, and only what the evening brings.
## Run: tools/test.sh tests/evening_buttons_test.gd

const Evening := preload("res://scenes/hub/evening_summary.gd")
const Visits := preload("res://scenes/hub/visits.gd")
const FR := preload("res://autoload/friendship.gd")
const GF := preload("res://autoload/gifts.gd")
const CH := preload("res://autoload/chapters.gd")

func run() -> void:
	GameState.load_preset("midgame")
	GameState.autosave_enabled = false
	GameState.flags["p6_met_ike"] = true
	GameState.flags["p6_antique"] = {"met": true}
	GameState.flags["p5_met_gus"] = true
	GameState.flags["p5_met_marisol_estate"] = true
	for b in load("res://scenes/hub/story_director.gd").beats():
		GameState.set_flag("beat_" + str(b.id), true)
	GameState.day = 38
	GameState.minute = 16 * 60 + 30
	for n in ["june", "gus", "marisol"]:
		GameState.relationships[n] = 8
		var it := ItemDB.make_instance("cast_iron_skillet", "estate", RandomNumberGenerator.new())
		it["authentic"] = true
		GameState.add_item(it)
		eq(GF.set_aside(str(it.uid), n), "", "a gift for " + n)
	FR.reset_best()
	eq(Visits.evening_options().size(), 3, "three friends expect you")
	await _buttons(3, true)
	# the gift is given: nothing more is promised tonight
	for n in ["june", "gus", "marisol"]:
		FR.entry(n)["gift_day"] = GameState.day
	await _buttons(3, false)
	# Dot's chapter in the office on a Sunday: the evening is the chapter, and no gift is given in it
	GameState.day = 28
	GameState.money = 50000
	GameState.relationships["dot"] = 8
	FR.entry("dot")["vis_seen"] = {"dot_d2": 1, "dot_e2": 1}
	CH.complete("dot", "dot_1")
	for sunday in range(35, 78, 7):
		GameState.day = sunday
		if CH.ready_tonight("dot"):
			break
	var hen := ItemDB.make_instance("cast_iron_skillet", "estate", RandomNumberGenerator.new())
	hen["authentic"] = true
	GameState.add_item(hen)
	for n in ["june", "gus", "marisol"]:
		for it in GF.asides(n).duplicate():
			GF.unset(str(it.uid))
	eq(GF.set_aside(str(hen.uid), "dot"), "", "a gift for dot")
	var o: Dictionary = Visits.evening_options().filter(func(x): return str(x.npc) == "dot")[0]
	check(CH.ready_tonight("dot"), "Dot's chapter is ready tonight (day %d, %s: %s)" % [GameState.day, o.spot, CH.unmet("dot", CH.current("dot"))])
	await _buttons(-1, false)

func _buttons(count: int, gift: bool) -> void:
	var m = Evening.new()
	PModal.root_add(m)
	await wait(0.6)
	var seen := 0
	for b in m.find_children("*", "Button", true, false):
		if not b.has_meta("npc"):
			continue
		seen += 1
		var npc := str(b.get_meta("npc"))
		var note := FR.visit_note(npc, true) + Visits.gift_note(npc, true)
		# the words under the visit, line by line, and the room each line has
		var foot: Array = b.get_meta("foot", ["ends the day · " + note])
		var all := " ".join(foot)
		for i in foot.size():
			var wide := Palette.font_hand.get_string_size(foot[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
			check(wide <= b.custom_minimum_size.x - (108.0 if i == 0 else 84.0), "%s: \"%s\" is %d wide, too wide for the button" % [npc, foot[i], wide])
		eq(all.contains("your gift for"), gift, "%s, about the gift: %s" % [npc, all])
		if not bool(b.get_meta("story")):
			check(all.contains("warmth") or all.contains("just company"), "%s: what it brings (%s)" % [npc, all])
	if count >= 0:
		eq(seen, count, "visit buttons")
	else:
		check(seen > 0, "visit buttons")
	m.close(null)
	await wait(0.4)
