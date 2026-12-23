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
##   SetAside.present(npc, ask) -> result   hands npc the piece waiting for them (GF.give) and plays their
##       reaction over the scene (VN inline) with the piece pinned beside them on a card: (a visit asks
##       first, "Give it now?"), you hand it over (a box, tissue, the van or the Gazette, by what it is),
##       their line, the week's note, "You knew she'd love it." / what you learned / a dislike / a lasting
##       line a story piece leaves, then a toast with the warmth.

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
	var sub := "%s · would fetch about %s at the booth. A gift costs you the sale: the thing they love counts most, a fine one more." % [nm, Palette.money_str(int(kv.get("value", 0)))]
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
		var ncol := Color("#34527a") if bool(f.sure) else (Palette.DANGER if bool(f.dislike) else (Color("#4f6a8a") if bool(f.near) or bool(f.fond) else Palette.INK_SOFT))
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
			var tw := Palette.font_ui_black.get_string_size(str(tg[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 14
			var tr := Rect2(Vector2(tx - tw, CELL.y - 26), Vector2(tw, 20))
			Palette.draw_round_rect(c, tr, 10, tg[1])
			c.draw_string(Palette.font_ui_black, tr.position + Vector2(7, 15), str(tg[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.PAPER_LIGHT)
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
	var w := Palette.font_ui_black.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 16
	var r := Rect2(top_right - Vector2(w, 0), Vector2(w, 20))
	Palette.draw_round_rect(c, r, 10, col)
	c.draw_string(Palette.font_ui_black, r.position + Vector2(8, 15), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.PAPER_LIGHT)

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
	var t := "Gift idea: %s (%s). Tap to set the %s aside for %s." % [FR.name_of(npc), str(f.short), nm, _obj(npc)]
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
## How you hand it over, by what it is: a box for jewelry, tissue for clothes and linens, the van for
## something big, the Gazette for the rest.
static func handover_line(npc: String, it: Dictionary) -> String:
	var def := ItemDB.get_def(str(it.get("id", "")))
	var nm := str(def.get("name", "piece"))
	var who := FR.name_of(npc)
	if str(def.get("size", "s")) == "l":
		return "You and %s carry the %s in from the van. There was no wrapping it, so you tied a ribbon round it." % [who, nm]
	match str(def.get("category", "")):
		"jewelry":
			return "You hand %s a small box. Inside, on a nest of cotton wool: the %s." % [who, nm]
		"clothing":
			return "You hand %s the %s, folded in tissue paper and tied with string." % [who, nm]
		"furniture":
			return "You bring the %s over with a bow stuck on top, which is the best you could do." % nm
	return "You hand %s the %s you set aside, wrapped in last week's Gazette." % [who, nm]

## Gives npc the piece waiting for them and plays how they take it, with the piece pinned beside them
## (a card: what it is, what you know of their taste, then how it went). ask = true (a visit's end):
## first ask whether to give it now, saying so if this week's gift is already given; "Keep it" keeps it
## set aside. Returns GF.give's result ({} if nothing was given).
static func present(npc: String, ask := false) -> Dictionary:
	var it := GF.waiting_for(npc)
	if it.is_empty() or int(FR.entry(npc).get("gift_day", -1)) == GameState.day:
		return {}
	var week := GF.week_used(npc)
	var nm := FR.name_of(npc)
	var inm := str(ItemDB.get_def(str(it.id)).get("name", "piece"))
	var f := GF.forecast(npc, it)
	VN.begin()
	VN.show_char(npc, "smile", "center")
	var card = _card(npc, it, f)
	if ask:
		# the card steps up and shrinks while the choices are up, clear of them
		await _card_fit(card, true)
		var q := "You brought the %s for %s. Give it now?" % [inm, nm]
		if week:
			q += " (This week's gift is given: this one would just be kind.)"
		var pick: int = await VN.ask(q, ["Give it to %s now" % nm, "Keep it for another day"], "")
		if pick != 0:
			if card:
				card.dismiss()
			await VN.finish()
			return {}
		_card_fit(card, false)
	var r := GF.give(npc, str(it.uid))
	if r.is_empty():
		if card:
			card.dismiss()
		await VN.finish()
		return {}
	var expr := str(EXPR.get(str(r.r), "smile"))
	if bool(r.special):
		expr = "surprised" if str(r.special_why) == "story" else "laugh"
	await VN.say("", handover_line(npc, it))
	await VN.say(npc, str(r.line), expr)
	if card:
		card.spec["foot"] = result_text(r, false)
		card.spec["foot_bad"] = str(r.r) == "kind"
		card._card.queue_redraw()
	if week:
		var wl := str(GF.gift_def(npc).get("week", ""))
		if wl != "":
			await VN.say(npc, FR._text(npc, wl), "smile")
	if str(r.r) == "loved" and bool(r.knew):
		await VN.say("", "You knew %s'd love it." % pronoun(npc))
	elif str(r.learned) != "":
		await VN.say("", "Noted in People: %s" % str(r.learned))
	elif str(r.dislike) != "":
		await VN.say("", "Noted in People: not for %s. %s" % [_obj(npc), str(GF.known_dislikes(npc)[-1]) if not GF.known_dislikes(npc).is_empty() else ""])
	elif str(r.fond_learned) != "":
		await VN.say("", "Noted in People: %s seemed pleased with %s." % [pronoun(npc), str(r.fond_learned).to_lower()])
	if str(r.keeps) != "":
		await VN.say("", "Noted in People: %s" % str(r.keeps))
	if card:
		card.dismiss()
	await VN.finish()
	Toast.show_toast("Gave %s the %s · %s" % [nm, str(r.name), result_text(r, true)], "good" if str(r.r) != "kind" else "info", "gift", 4.5, "gift")
	return r

## "loved it · +5 warmth · you knew she'd love it" (the toast; long = false: the card's foot).
static func result_text(r: Dictionary, long := true) -> String:
	var npc := str(r.get("npc", ""))
	var parts: Array = [GF.word(str(r.r))]
	if int(r.pts) > 0:
		parts.append("+%d warmth" % int(r.pts))
	elif bool(r.get("week", false)):
		parts.append("this week's gift was already given")
	elif str(r.r) == "kind":
		parts.append("now you know")
	if long and str(r.r) == "loved" and bool(r.knew):
		parts.append("you knew %s'd love it" % pronoun(npc))
	return " · ".join(parts)

## The piece pinned beside them while they open it.
static func _card(npc: String, it: Dictionary, f: Dictionary):
	var host: Node = VN.get_tree().root if VN.is_inside_tree() else null
	if host == null:
		return null
	var PinCard = load("res://scenes/booth/pin_card.gd")
	var kv: Dictionary = BL.known_value(it)
	var ln: Array = ["worth about %s" % Palette.money_str(int(kv.get("value", 0)))]
	var ft := str(f.get("text", ""))
	if ft.length() > 30 and str(f.get("short", "")) != "":
		ft = ("you know: " if bool(f.sure) else ("near: " if bool(f.near) else ("not for %s: " % _obj(npc) if bool(f.dislike) else ""))) + str(f.short)
	ln.append(ft)
	var c = PinCard.show_card(host, {"cid": npc, "header": "A gift for %s" % FR.name_of(npc), "ids": [str(it.id)],
		"title": ItemDB.display_name(it), "lines": ln, "foot": ""})
	var vw: float = host.get_viewport().get_visible_rect().size.x
	# laid out here (not by the card's own docking, which is for the booth's requests)
	c.set_process(false)
	if c._card:
		c._card.position.x = vw - c._card.size.x - 30.0
	return c

## Shrinks the card up into the top-right corner while VN choices are up (small = true), or back.
static func _card_fit(card, small: bool) -> void:
	if card == null or not is_instance_valid(card) or card._card == null:
		return
	if small:
		await VN.get_tree().create_timer(0.4).timeout
		if not is_instance_valid(card):
			return
	var sc := 0.7 if small else 1.0
	var tw: Tween = card.create_tween().set_parallel(true)
	tw.tween_property(card._card, "scale", Vector2(sc, sc), 0.25).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(card._card, "position:y", 84.0 if small else 150.0, 0.25).set_trans(Tween.TRANS_CUBIC)
