extends PModal
## Rework step 14: "Set it aside for ..." (the rules: autoload/gifts.gd, GF).
##   SetAside.pick(inst) -> npc or ""      the picker: who is this piece for? A card per friend you've met
##       (two columns, 88 px tall), with their cameo, name and tier, and only what you KNOW about their
##       taste: "you know: brooches" when a like you've heard matches (a brass "SHE'D LOVE IT" ribbon),
##       "not for them" for a dislike you've met, "no idea yet" otherwise; a "GAVE ONE BEFORE" tag for a
##       repeat and "THIS WEEK'S GIFT GIVEN" once their week's gift has counted. A rival or someone not on
##       speaking terms is greyed with the reason. The head says what the piece would fetch at the booth (a
##       gift costs a sale) and how many are set aside (MAX_ASIDE).
##   SetAside.idea(inst)                    a gift idea when you bring home a piece a friend you know
##       would love (once a day): a toast, tap it to set the piece aside for them.
##   SetAside.present(npc) -> result        hands npc the piece waiting for them (GF.give) and plays their
##       reaction over the scene (VN inline): you hand it over, their line, the week's note, "You knew
##       she'd love it." / what you learned, then a toast with the warmth.

const GF := preload("res://autoload/gifts.gd")
const FR := preload("res://autoload/friendship.gd")
const PA := preload("res://scenes/notebook/people_art.gd")
const BL := preload("res://scenes/booth/booth_logic.gd")
const CELL := Vector2(404, 92)
const EXPR := {"loved": "laugh", "liked": "smile", "neutral": "smile", "kind": "thinking"}
const PRONOUN := GF.PRONOUN

var inst: Dictionary = {}
## the cards (npc -> Control), for tests and shots
var cells: Dictionary = {}

func _init() -> void:
	super()
	panel_size = Vector2(880, 0)
	dismiss_result = ""

static func pick(it: Dictionary) -> String:
	var m = load("res://scenes/hub/set_aside.gd").new()
	m.inst = it
	PModal.root_add(m)
	var r = await m.closed
	return str(r) if r != null else ""

static func pronoun(npc: String) -> String:
	return str(PRONOUN.get(npc, "they"))

func _build() -> void:
	var nm := str(ItemDB.get_def(str(inst.get("id", ""))).get("name", "piece"))
	body.add_child(heading("Set it aside for…"))
	var kv: Dictionary = BL.known_value(inst)
	var sub := "%s · would fetch about %s at the booth. A gift costs you the sale; taste counts more than price." % [nm, Palette.money_str(int(kv.get("value", 0)))]
	var sl := Palette.label(sub, Palette.font_body, 18, Palette.INK_SOFT)
	sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sl.custom_minimum_size.x = 812
	body.add_child(sl)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	body.add_child(grid)
	for npc in FR.friends():
		var n := str(npc)
		if not FR.met(n):
			continue
		var c := _cell(n)
		cells[n] = c
		grid.add_child(c)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 16)
	var cl := Palette.label("%d of %d set aside · give it the next time you chat or visit · one gift a week each counts" % [GF.count(), GF.MAX_ASIDE],
		Palette.font_hand, 21, Color("#34527a"))
	cl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	foot.add_child(cl)
	var cancel := BrassButton.make("Not now", "paper", 170, 64)
	cancel.pressed.connect(func(): close(""))
	foot.add_child(cancel)
	body.add_child(foot)

func _cell(npc: String) -> Control:
	var c := Control.new()
	c.custom_minimum_size = CELL
	var why := GF.can_set_aside(inst, npc)
	var ok := why == ""
	var f := GF.forecast(npc, inst)
	var note := str(f.text)
	if not ok:
		note = why.trim_prefix(FR.name_of(npc) + ": ").trim_suffix(".")
	var col := Color(str(Palette.cast_info(npc).get("color", "#6b4a6e")))
	var tags: Array = []
	if ok and bool(f.repeat):
		tags.append(["GAVE ONE BEFORE", Palette.ROSE])
	if ok and bool(f.week_used):
		tags.append(["THIS WEEK'S GIFT GIVEN", Color("#8a7d6c")])
	var lines := _wrap_lines(note, CELL.x - 118, 18)
	c.draw.connect(func():
		var r := Rect2(Vector2.ZERO, CELL)
		Palette.draw_round_rect(c, Rect2(r.position + Vector2(2, 4), r.size), 12, Color(Palette.INK, 0.18))
		Palette.draw_round_rect(c, r, 12, Palette.PAPER_LIGHT if ok else Palette.PAPER_DARK, Color(Palette.INK, 0.5), 2.0)
		c.draw_rect(Rect2(0, 8, 6, CELL.y - 16), col)
		PA.draw_cameo(c, Vector2(52, CELL.y * 0.5), 32, 38, npc, "smile", not ok, Color("#e9dcc4"), 1.15)
		var x := 100.0
		c.draw_string(Palette.font_ui_black, Vector2(x, 28), FR.name_of(npc), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Palette.INK if ok else Palette.INK_SOFT)
		var tn := FR.tier_name(npc)
		var nw := Palette.font_ui_black.get_string_size(FR.name_of(npc), HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		c.draw_string(Palette.font_hand, Vector2(x + nw + 10, 28), tn, HORIZONTAL_ALIGNMENT_LEFT, CELL.x - x - nw - 20, 20, PA.THREAD)
		var y := 52.0
		var ncol := Color("#34527a") if bool(f.sure) else (Palette.DANGER if bool(f.dislike) else Palette.INK_SOFT)
		if not ok:
			ncol = Palette.INK_SOFT
		for ln in lines:
			c.draw_string(Palette.font_hand, Vector2(x, y), str(ln), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, ncol)
			y += 20.0
		# what you know: a brass ribbon in the corner
		if ok and bool(f.sure):
			_ribbon(c, ("%s'D LOVE IT" % pronoun(npc)).to_upper(), Palette.BRASS_DARK, Vector2(CELL.x - 8, 8))
		var tx := CELL.x - 8.0
		for tg in tags:
			var tw := Palette.font_ui_black.get_string_size(str(tg[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 14
			var tr := Rect2(Vector2(tx - tw, CELL.y - 26), Vector2(tw, 20))
			Palette.draw_round_rect(c, tr, 10, tg[1])
			c.draw_string(Palette.font_ui_black, tr.position + Vector2(7, 15), str(tg[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Palette.PAPER_LIGHT)
			tx -= tw + 6)
	if ok:
		c.mouse_filter = Control.MOUSE_FILTER_STOP
		c.gui_input.connect(func(e: InputEvent):
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				c.accept_event()
				PSfx.play("click")
				close(npc))
	else:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

static func _ribbon(c: CanvasItem, t: String, col: Color, top_right: Vector2) -> void:
	var w := Palette.font_ui_black.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 16
	var r := Rect2(top_right - Vector2(w, 0), Vector2(w, 20))
	Palette.draw_round_rect(c, r, 10, col)
	c.draw_string(Palette.font_ui_black, r.position + Vector2(8, 15), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Palette.PAPER_LIGHT)

static func _wrap_lines(t: String, w: float, fs: int) -> Array:
	var out: Array = []
	var cur := ""
	for word in t.split(" "):
		var tryl := word if cur == "" else cur + " " + word
		if Palette.font_hand.get_string_size(tryl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w and cur != "":
			out.append(cur)
			cur = word
		else:
			cur = tryl
	if cur != "":
		out.append(cur)
	return out.slice(0, 2)

# ============================================================================================
# a gift idea, when you bring a piece home
# ============================================================================================
## Once a day: a piece you just bought that a friend you know would love (GF.idea_for). Tap the note to
## set it aside for them.
static func idea(it: Dictionary) -> void:
	if it.is_empty() or GameState.get_item(str(it.get("uid", ""))).is_empty():
		return
	if int(GameState.flags.get("gift_idea_day", -1)) == GameState.day:
		return
	var npc := GF.idea_for(it)
	if npc == "":
		return
	GameState.flags["gift_idea_day"] = GameState.day
	var nm := str(ItemDB.get_def(str(it.id)).get("name", "piece"))
	var f := GF.forecast(npc, it)
	var t := "Gift idea: %s (%s). Tap to set the %s aside for %s." % [FR.name_of(npc), str(f.text).trim_prefix("you know: "), nm, _obj(npc)]
	var toast := Toast.show_toast(t, "story", "gift", 6.0, "gift_idea")
	if toast:
		var uid := str(it.uid)
		toast.tapped.connect(func():
			var why := GF.set_aside(uid, npc)
			if why == "":
				Toast.show_toast("Set aside for %s. Give it the next time you see %s." % [FR.name_of(npc), _obj(npc)], "good", "gift", 3.5)
			else:
				Toast.show_toast(why, "info", "gift", 3.0))

static func _obj(npc: String) -> String:
	return {"she": "her", "he": "him"}.get(pronoun(npc), "them")

# ============================================================================================
# handing it over
# ============================================================================================
## Gives npc the piece waiting for them and plays how they take it. Returns GF.give's result ({} if
## there was nothing to give).
static func present(npc: String) -> Dictionary:
	var it := GF.waiting_for(npc)
	if it.is_empty() or int(FR.entry(npc).get("gift_day", -1)) == GameState.day:
		return {}
	var week := GF.week_used(npc)
	var r := GF.give(npc, str(it.uid))
	if r.is_empty():
		return {}
	var nm := FR.name_of(npc)
	var expr := str(EXPR.get(str(r.r), "smile"))
	if bool(r.special):
		expr = "surprised" if str(r.special_why) == "story" else "laugh"
	VN.begin()
	VN.show_char(npc, "smile", "center")
	await VN.say("", "You hand %s the %s you set aside, wrapped in last week's Gazette." % [nm, str(r.name)])
	await VN.say(npc, str(r.line), expr)
	if week:
		var wl := str(GF.gift_def(npc).get("week", ""))
		if wl != "":
			await VN.say(npc, FR._text(npc, wl), "smile")
	if str(r.r) == "loved" and bool(r.knew):
		await VN.say("", "You knew %s'd love it." % pronoun(npc))
	elif str(r.learned) != "":
		await VN.say("", "Noted in People: %s" % str(r.learned))
	await VN.finish()
	var msg := "Gave %s the %s · %s" % [nm, str(r.name), GF.word(str(r.r))]
	if int(r.pts) > 0:
		msg += " · +%d warmth" % int(r.pts)
	else:
		msg += " · this week's gift was already given"
	if str(r.r) == "loved" and bool(r.knew):
		msg += " · I knew %s'd like it" % pronoun(npc)
	Toast.show_toast(msg, "good", "gift", 4.5, "gift")
	return r
