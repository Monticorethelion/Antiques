extends "res://tools/test_base.gd"
## Headless tests for the VN parser, conditions and effects.

const FR := preload("res://autoload/friendship.gd")
const GF := preload("res://autoload/gifts.gd")

func run() -> void:
	var src := """
# a comment
label start
bg mall_exterior                 # set background
show dot smile left
show benny right
dot: Hello there.    # trailing comment
dot[worried]: With an expression.
"Plain narration."
Narration without quotes.
you: It's me, {name}.
choice "What now?"
  "Option one" -> a
  "Option two" -> b  [if flag:met_vivian]  [set flag:x=1]  [rel vivian+1]
  "Option three"  [money -5]
jump c
label a
set flag:met_vivian=1
rel dot+2
rel benny -1
money +50
if flag:met_vivian -> c
label b
call open_shop 1 two
wait 0.5
sfx bell
label c
hide dot
end
"""
	var d := VNParser.parse(src)
	eq(d.errors.size(), 0, "no errors " + str(d.errors))
	var cmds: Array = d.cmds
	eq(cmds[0].t, "label")
	eq(cmds[1].t, "bg"); eq(cmds[1].id, "mall_exterior")
	eq(cmds[2].t, "show"); eq(cmds[2].expr, "smile"); eq(cmds[2].pos, "left")
	eq(cmds[3].pos, "right"); eq(cmds[3].expr, "")
	eq(cmds[4].t, "say"); eq(cmds[4].who, "dot"); eq(cmds[4].text, "Hello there.")
	eq(cmds[5].expr, "worried")
	eq(cmds[6].who, ""); eq(cmds[6].text, "Plain narration.")
	eq(cmds[7].who, ""); eq(cmds[7].text, "Narration without quotes.")
	eq(cmds[8].who, "you")
	var ch: Dictionary = cmds[9]
	eq(ch.t, "choice"); eq(ch.prompt, "What now?"); eq(ch.options.size(), 3)
	eq(ch.options[1].target, "b"); eq(ch.options[1].conds, ["flag:met_vivian"])
	eq(ch.options[1].effects.size(), 2)
	eq(ch.options[1].effects[0].t, "set"); eq(ch.options[1].effects[0].key, "x"); eq(ch.options[1].effects[0].value, 1)
	eq(ch.options[1].effects[1].t, "rel"); eq(ch.options[1].effects[1].delta, 1)
	eq(ch.options[2].target, ""); eq(ch.options[2].effects[0].delta, -5)
	eq(cmds[10].t, "jump")
	check(d.labels.has("a") and d.labels.has("b") and d.labels.has("c"), "labels")
	var rels := cmds.filter(func(c): return c.t == "rel")
	eq(rels[0].delta, 2); eq(rels[1].delta, -1)
	var call: Dictionary = cmds.filter(func(c): return c.t == "call")[0]
	eq(call.name, "open_shop"); eq(call.args, ["1", "two"])
	# conditions
	GameState.new_game()
	check(not VNParser.eval_cond("flag:met_vivian"), "unset flag false")
	check(VNParser.eval_cond("!flag:met_vivian"), "neg")
	GameState.set_flag("met_vivian", 1)
	check(VNParser.eval_cond("flag:met_vivian"), "flag set")
	check(VNParser.eval_cond("flag:met_vivian=1"), "flag eq")
	check(VNParser.eval_cond("flag:met_vivian>=1"), "flag ge")
	GameState.relationships["dot"] = 3
	check(VNParser.eval_cond("rel:dot>=3"), "rel ge")
	check(not VNParser.eval_cond("rel:dot>3"), "rel gt")
	check(VNParser.eval_cond("money>=400"), "money")
	# the demo script parses cleanly
	var demo := VNParser.parse(FileAccess.get_file_as_string("res://data/story/_p1_demo.vn"))
	eq(demo.errors.size(), 0, "demo errors " + str(demo.errors))
	var kinds := {}
	for c in demo.cmds:
		kinds[c.t] = true
	for k in ["label", "bg", "show", "hide", "say", "choice", "jump", "if", "set", "rel", "money", "call", "wait", "sfx", "end", "shake", "hop", "lean", "zoom"]:
		check(kinds.has(k), "demo uses " + k)
	# stage directions + parser edge cases
	var sd := VNParser.parse("""show vivian smile center close
shake dot
shake screen 0.5
hop benny 1.5
lean vivian -0.6 2
zoom 1.1 vivian
zoom reset
Note: the clock is fast.
dot: Lot # 12 is yours, and "#1" too.
gus: Sold!   # auctioneer line
bg mall_interior # trailing
""")
	eq(sd.errors.size(), 0, "stage errors " + str(sd.errors))
	var sc: Array = sd.cmds
	eq(sc[0].depth, "close"); eq(sc[0].expr, "smile"); eq(sc[0].pos, "center")
	eq(sc[1].t, "shake"); eq(sc[1].id, "dot"); eq(sc[1].amount, 1.0)
	eq(sc[2].id, "screen"); eq(sc[2].amount, 0.5)
	eq(sc[3].t, "hop"); eq(sc[3].amount, 1.5)
	eq(sc[4].t, "lean"); eq(sc[4].amount, -0.6); eq(sc[4].hold, 2.0)
	eq(sc[5].t, "zoom"); eq(sc[5].amount, 1.1); eq(sc[5].id, "vivian")
	eq(sc[6].amount, 1.0)
	eq(sc[7].who, ""); eq(sc[7].text, "Note: the clock is fast.")
	eq(sc[8].who, "dot"); eq(sc[8].text, "Lot # 12 is yours, and \"#1\" too.")
	eq(sc[9].text, "Sold!")
	eq(sc[10].id, "mall_interior")
	# VN.say/ask run headless
	VN.say("dot", "Testing.")
	await wait(0.3)
	check(VN.active, "VN active during say")
	# let the line finish so no coroutine is left waiting at exit (ObjectDB leak)
	for i in 4:
		VN._advance()
		await wait(0.1)
	await wait(0.8)
	await _odd_names()
	await _hidden_choice()
	await _turns()
	print("p1_vn_test done, failures=", failures)

## Whatever you sign as is shown as typed: in a line, on a choice, in the log and in a gift's thanks.
func _odd_names() -> void:
	GameState.new_game()
	GameState.autosave_enabled = false
	var was := GameState.player_name
	var path := "user://p1_names.vn"
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("dot: *You'll* be {name}, then. *{player}!*\nchoice \"Well?\"\n  \"LAMP: {name}.\"\nend\n")
	f.close()
	for n in ["[b]Al", "[/i][b]", "*Al*", "{money}", "{player}x", "[lb]", "Zoë \"Z\""]:
		GameState.player_name = n
		VN.history.clear()
		VN.play(path)
		await wait(0.4)
		var line: String = "You'll be %s, then. %s!" % [n, n]
		eq(_shown(VN._box), [line], "a line")
		await _finish_line()
		await wait(0.8)
		eq(VN._choice._cards[0].text, "LAMP: %s." % n, "a choice")
		VN._choice._on_pick(0)
		await wait(0.9)
		VN.open_history()
		await frames(2)
		var log := _shown(VN._history_panel)
		check(log.has(line) and log.has("“LAMP: %s.”" % n), "the log for %s: %s" % [n, log])
		VN._history_panel.close()
		# Benny thanks you by name for a jacket, in the words the gift hands to the scene
		GameState.relationships["benny"] = 8
		FR.entry("benny").erase("gift_day")
		FR.entry("benny").erase("gifts")
		var it := ItemDB.make_instance("chore_jacket", "estate", RandomNumberGenerator.new())
		GameState.add_item(it)
		VN.say("benny", str(GF.give("benny", str(it.uid)).get("line", "")))
		await wait(0.1)
		check(str(_shown(VN._box)[0]).ends_with("Layers are a lifestyle, %s." % n), "a gift's thanks: %s" % [_shown(VN._box)])
		await _finish_line()
		await wait(0.8)
	DirAccess.remove_absolute(path)
	GameState.player_name = was

func _finish_line() -> void:
	for i in 2:
		VN._advance()
		await wait(0.1)

func _shown(under: Node) -> Array:
	return under.find_children("*", "RichTextLabel", true, false).map(func(l): return l.get_parsed_text())

## Someone on stage ends up facing the way they were last told to, also when two orders come at once.
func _turns() -> void:
	var p := VNPortrait.new()
	p.setup("dot", "neutral")
	tree.root.add_child(p)
	p.set_facing(-1.0)
	await wait(0.4)
	eq(p.facing, -1.0, "an ordinary turn")
	p.set_facing(1.0)
	p.set_facing(-1.0)
	await wait(0.4)
	eq(p.facing, -1.0, "told to turn and to stay in the same moment")
	p.set_facing(1.0)
	await wait(0.05)
	p.set_facing(-1.0)
	await wait(0.4)
	eq(p.facing, -1.0, "told to turn back halfway")
	p.set_facing(1.0)
	p.set_facing(-1.0, true)
	eq(p.facing, -1.0, "turned at once")
	await wait(0.4)
	eq(p.facing, -1.0, "and the turn before it is dropped")
	p.queue_free()

## With the text hidden a tap (or Enter) only brings it back, wherever it lands; the next one chooses.
func _hidden_choice() -> void:
	var picked: Array[int] = []
	var note := func(i: int, _t: String): picked.append(i)
	VN.choice_made.connect(note)
	for calm in [false, true]:
		PatinaSettings.less_motion = calm
		var how := " (less motion)" if calm else ""
		picked.clear()
		VN.ask("Which one?", ["First", "Second"], "dot")
		await wait(0.9)
		var card: Vector2 = VN._choice._cards[1].get_global_rect().get_center()
		var auto_tab: Vector2 = VN._tab_auto.get_global_rect().get_center()
		VN.set_ui_hidden(true)
		await wait(0.3)
		await _click(card)
		check(not VN.ui_hidden, "a tap on a hidden card brings the text back" + how)
		VN.set_ui_hidden(true)
		await _click(auto_tab)
		check(not VN.ui_hidden and not VN.auto_mode, "so does one on a hidden tab" + how)
		VN.set_ui_hidden(true)
		var enter := InputEventAction.new()
		enter.action = "ui_accept"
		enter.pressed = true
		Input.parse_input_event(enter)
		await frames(2)
		check(not VN.ui_hidden, "and Enter" + how)
		VN.set_ui_hidden(true)
		Router.handle_back()
		check(not VN.ui_hidden, "and Back" + how)
		eq(Router.handle_back(), "blocked", "which leaves the choice alone" + how)
		VN.set_ui_hidden(true)
		VN._choice.open(["First", "Second"])   # cards dealt while the text is hidden
		await wait(0.9)
		await _click(card)
		await wait(0.7)
		eq(picked, [] as Array[int], "nothing is chosen unseen" + how)
		if picked.is_empty():
			await _click(card)
			await wait(0.7)
			eq(picked, [1] as Array[int], "the next tap chooses" + how)
		VN.set_ui_hidden(false)
	PatinaSettings.less_motion = false
	VN.choice_made.disconnect(note)
	await wait(0.6)

## A tap that lands in game coordinates, which the shared tap() can't promise without a window.
func _click(at: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		tree.root.push_input(e, true)
		await frames(1)
