extends "res://tools/test_base.gd"
## "Larger story text": every line and choice in data/story stays whole on the paper and on the screen, at the
## base size and on an open foldable; so do haggling lines and what friends say. Off, the box is as designed.
## Run: tools/test.sh tests/large_text_test.gd

const BL := preload("res://scenes/booth/booth_logic.gd")
const ChatSlip := preload("res://scenes/hub/chat_slip.gd")
const PATH := "user://settings.cfg"

var worst := {}

func run() -> void:
	PatinaSettings.ensure_loaded()
	var was := [PatinaSettings.text_speed, PatinaSettings.sfx_volume]
	PatinaSettings.text_speed = 1.0
	PatinaSettings.sfx_volume = 0.0
	GameState.new_game()
	GameState.player_name = "Wilhelmina Mae"
	_large(false)
	await _switch()
	for vs in [Vector2i(1280, 720), Vector2i(1280, 1153)]:
		tree.root.size = vs
		await frames(3)
		eq(VN._root.size, Vector2(vs), "the stage fills the screen")
		_large(true)
		await _panel(vs)
		await _story(vs)
		_slips(vs)
	await _haggle()
	_large(false)
	PatinaSettings.text_speed = was[0]
	PatinaSettings.sfx_volume = was[1]
	PatinaSettings.save()
	print("large text: ", worst, " (%d failures)" % failures)

func _large(on: bool) -> void:
	PatinaSettings.large_text = on
	PatinaSettings.apply()

func _most(what: String, v: float) -> void:
	worst[what] = maxf(float(worst.get(what, 0.0)), v)

## All of the line is on the paper, and the paper is on the screen.
func _whole(box: VNDialogueBox, what: String) -> void:
	var l := box.text_label
	var end := l.position.y + l.get_content_height()
	check(end <= box.size.y - VNDialogueBox.TEXT_FOOT + 0.5, "%s: %d rows end at %d on a box %d high" % [what, l.get_line_count(), end, box.size.y])
	check(l.get_content_width() <= l.size.x + 0.5, "%s: no wider than its paper" % what)
	check(box.global_position.y >= 300.0, "%s: the box leaves room for faces (top at %d)" % [what, box.global_position.y])
	_most("rows", l.get_line_count())
	_most("extra", box.extra)

func _story(vs: Vector2i) -> void:
	VN._open()
	var box: VNDialogueBox = VN._box
	var menu: VNChoiceMenu = VN._choice
	var said := 0
	var asked := 0
	for f in DirAccess.get_files_at("res://data/story/"):
		if not f.ends_with(".vn"):
			continue
		for c in VNParser.parse(FileAccess.get_file_as_string("res://data/story/" + f)).cmds:
			var what := "%s:%d at %dx%d" % [f, int(c.line), vs.x, vs.y]
			if c.t == "say" or (c.t == "choice" and str(c.prompt) != ""):
				var who := str(c.who if c.t == "say" else c.speaker)
				var bb: String = VN._to_bb(str(c.text if c.t == "say" else c.prompt))
				var meta: Dictionary = VN._speaker_meta(who)
				box.show_line(meta.name, meta.color, bb if who != "" else "[i]%s[/i]" % bb)
				_whole(box, what)
				said += 1
				if said % 60 == 0:
					await frames(1)
			if c.t == "choice":
				# docked cards are the narrow ones; every option at once is the most there can be
				menu.docked = true
				menu.open(c.options.map(func(o): return VN._interp(str(o.text))))
				await frames(2)
				_cards(menu, box, what)
				menu.close()
				asked += 1
	check(said > 2500 and asked > 80, "read the whole story (%d lines, %d choices)" % [said, asked])
	print("%s: %d lines, %d choices" % [vs, said, asked])
	await VN.close()

func _cards(menu: VNChoiceMenu, box: VNDialogueBox, what: String) -> void:
	var y := 0.0
	var spots := menu._spots()
	for i in spots.size():
		var card: Button = menu._cards[i]
		# (once drawn, a button's minimum is the height of its wrapped text; a card that was too low has grown)
		check(card.get_minimum_size().y > 0.0 and card.size.y == card.custom_minimum_size.y, "%s: choice %d fits its card (%d on %d)" % [what, i + 1, card.get_minimum_size().y, card.custom_minimum_size.y])
		check(spots[i].y >= y, "%s: choice %d is below the one before it" % [what, i + 1])
		y = spots[i].y + card.size.y
	check(y <= box.global_position.y, "%s: the choices end above the box (%d, %d)" % [what, y, box.global_position.y])
	_most("choices high", y - spots[0].y)

## Switched in the middle of a conversation, with choices up, and back again.
func _switch() -> void:
	VN.ask("Rules are simple. Door goes up, you get a look from the doorway. No stepping in, no touching. Then we bid, and whoever is left standing owns the lot.", ["Yes", "Let me think about it, and about what it would cost me to say no to you"], "gus")
	await wait(0.8)
	var box: VNDialogueBox = VN._box
	var menu: VNChoiceMenu = VN._choice
	var before := [box.get_rect(), box.text_label.get_rect(), _places(menu)]
	eq(box.extra, 0.0, "the usual paper with the switch off")
	eq(box.text_label.get_theme_font_size("normal_font_size"), VNDialogueBox.FONT_SIZE, "and the usual size")
	SettingsPanel.open()
	await wait(0.5)
	var panel: SettingsPanel = tree.get_nodes_in_group("patina_modal")[-1]
	var sw := find_button("Larger story text", panel)
	check(sw != null and not sw.button_pressed, "the switch is in Settings, off")
	sw.button_pressed = true
	await wait(0.8)
	eq(box.text_label.get_theme_font_size("normal_font_size"), 34, "the line on show grows at once")
	check(box.extra > 0.0, "with its paper")
	_whole(box, "switched on")
	_cards(menu, box, "switched on")
	for i in menu._cards.size():
		eq(menu._cards[i].position, menu._spots()[i], "card %d moved with it" % i)
	panel.close()
	await wait(0.4)
	var cf := ConfigFile.new()
	cf.load(PATH)
	eq(cf.get_value("text", "large", false), true, "saved with the other settings")
	_large(false)
	await wait(0.8)
	eq([box.get_rect(), box.text_label.get_rect(), _places(menu)], before, "off again, everything is back where it was")
	menu._on_pick(0)
	await wait(1.6)

## (rounded: a slide-in ends a thousandth off)
func _places(menu: VNChoiceMenu) -> Array:
	return menu._cards.map(func(c): return Rect2(c.position.round(), c.size))

func _panel(vs: Vector2i) -> void:
	SettingsPanel.open()
	await wait(0.6)
	var p: SettingsPanel = tree.get_nodes_in_group("patina_modal")[-1]
	eq(p._fit_scale, 1.0, "Settings fits at %s (%s)" % [vs, p.panel.size])
	var s := find_button("Larger story text", p)
	check(s._has_point(Vector2(300, -13)) and s._has_point(Vector2(300, s.size.y + 13)), "the switch takes a tap 84 units high")
	p.close()
	await wait(0.4)

func _haggle() -> void:
	var box := VNDialogueBox.new()
	box.size = Vector2(764, 166)
	box.base_h = 166.0
	box.extra_changed.connect(func(extra: float): box.size.y = 166.0 + extra)
	box.position.y = 400.0
	_large(true)
	tree.root.add_child(box)
	await frames(2)
	# the longest name a line can have in it
	var words := {}
	for id in ItemDB.all_ids():
		var w := BL.item_words(str(id))
		for k in w:
			if str(w[k]).length() > str(words.get(k, "")).length():
				words[k] = w[k]
	words.merge({"price": "$12,500", "reward": "$12,500", "why": "", "the_set": "the Harvest bowls", "The_set": "The Harvest bowls"})
	for cid in BL.defs():
		var d: Dictionary = BL.cdef(cid)
		for t in _strings([d.get("lines", {}), d.get("tells", {}), d.get("stories", {})]):
			box.show_line("Wilhelmina", Color.WHITE, BL.fill(t, words))
			_whole(box, "%s haggling: %s" % [cid, t])
	box.queue_free()

func _slips(vs: Vector2i) -> void:
	var FR = load("res://autoload/friendship.gd")
	for npc in FR.friends():
		var d: Dictionary = FR.def(npc)
		var said := _strings([d.get("chat", {}), d.get("tierup", {})])
		for h in d.get("likes", []) + d.get("mentions", []):
			said.append(str(h.get("said", "")))
		for t in said:
			for a in [{"slip": 440.0, "bottom": 90.0}, {"slip": 312.0, "bottom": 96.0}]:
				# with both buttons and as many notes as it ever shows (a slip with no room keeps the usual size)
				var s = ChatSlip.make({"npc": npc, "name": FR.name_of(npc), "kind": "hint", "text": t}, a.slip)
				s.visit_txt = "Sit a while"
				s.visit_note = "word ".repeat(40)
				s.gift_txt = "Give it"
				s.gift_note = "word ".repeat(40)
				tree.root.add_child(s)
				_most("slip high", s.size.y)
				check(s._fs == 17 or s.size.y <= vs.y - float(a.bottom) - 88.0, "%s's slip clears the top bar (%d high, size %d): %s" % [npc, s.size.y, s._fs, t])
				s.free()

func _strings(v: Variant) -> Array:
	var out := []
	match typeof(v):
		TYPE_STRING:
			out.append(v)
		TYPE_ARRAY:
			for x in v:
				out.append_array(_strings(x))
		TYPE_DICTIONARY:
			for k in v:
				if not str(k) in ["if", "flag"]:
					out.append_array(_strings(v[k]))
	return out
