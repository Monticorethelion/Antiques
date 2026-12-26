extends "res://tools/test_base.gd"
## Stacks (scenes/booth/stacks.gd, 2026-12-22): matching pieces share a display spot.
## - what goes together: saucers on saucers, a cup on a saucer (one, never cup on cup), sets in their order
## - the top piece is the stack's face; taking it off brings the next one up; a stack of one is a piece again
## - sold one at a time: the top piece at its own tag. Sold only as a set: all or nothing at one tag, a
##   complete set's worth its multiplier, counted as one purchase, the pieces' shares adding up to the price
## - collectors' set offers see buried pieces, and never break up a stack sold only as a set
## - people spend more on a whole set than on one piece, all through the haggle
## - Dot sells a whole set stacked as one, never a piece out of a set on show
## - "Put out new stock" stacks the spares; pieces that leave (gift, bench, sold) leave their stack
## - stacks survive a save; a save from before stacks loads without any; a muddled record is put right

const BL := preload("res://scenes/booth/booth_logic.gd")
const LY := preload("res://scenes/booth/layout.gd")
const ST := preload("res://scenes/booth/stacks.gd")
const DM := preload("res://scenes/booth/dot_minder.gd")
const SA := preload("res://scenes/booth/stock_age.gd")
const BOWLS := ["harvest_bowl_yellow", "harvest_bowl_green", "harvest_bowl_red", "harvest_bowl_blue"]

var r := RandomNumberGenerator.new()

func give(id: String, cond := 90) -> String:
	var it: Dictionary = ItemDB.make_instance(id, "estate", r)
	it.condition = cond
	it.dirt = 0
	it.authentic = true
	it.paid = 5
	it.shelved_day = GameState.day - 3
	it.ask_price = BL.default_ask(it)
	GameState.add_item(it)
	return str(it.uid)

## An empty booth 16 feet wide and an empty stockroom; `s` and `s2`: two displays.
var s := 0
var s2 := 1
func clean() -> void:
	GameState.load_preset("midgame")
	GameState.inventory.clear()
	GameState.listings.clear()
	GameState.workshop_jobs.clear()
	GameState.flags.erase(ST.KEY)
	GameState.flags.erase(LY.KEY)
	GameState.booth_size = 14
	BL.ensure_booth()
	for i in GameState.booth.size():
		GameState.booth[i] = ""

## A stack of these on spot `at`, bottom first.
func pile(at: int, ids: Array) -> Array:
	var out: Array = []
	for id in ids:
		var u := give(id)
		out.append(u)
		if str(GameState.booth[at]) == "":
			GameState.booth[at] = u
		else:
			check(ST.add(at, u), "%s goes on the stack" % id)
	return out

## A free place on a shelf or table for one more of these.
func spot(id: String) -> Dictionary:
	var p := LY.snap(LY.scene(), [id], "f2:0", 90.0)
	check(not p.is_empty(), "room for %s on the table" % id)
	return p

func run() -> void:
	r.seed = 11
	# --- the data ------------------------------------------------------------------------------------------
	for gid in ST.groups():
		for id in ST.groups()[gid].items:
			check(not ItemDB.get_def(id).is_empty(), "%s: %s is an item" % [gid, id])
	# --- what goes together ----------------------------------------------------------------------------------
	var sc := "hollis_bluebird_saucer"
	var tc := "hollis_bluebird_teacup"
	eq(ST.group_for([sc, sc, sc]), "saucers", "saucers stack")
	eq(ST.group_for([sc, tc]), "cup_and_saucer", "a cup goes on its saucer")
	eq(ST.group_for([tc, tc]), "", "cups with handles don't stack")
	eq(ST.group_for([sc, sc, tc]), "", "a cup takes one saucer")
	eq(ST.group_for([sc, sc, sc, sc, sc, sc, sc]), "", "six saucers at most")
	eq(ST.group_for(["harvest_bowl_red", "harvest_bowl_red"]), "", "one bowl of each size")
	eq(ST.group_for([sc, "kiln_street_plate"]), "", "different plates don't mix")
	# --- stacking, order and the face ------------------------------------------------------------------------
	clean()
	var a := pile(s, ["harvest_bowl_red", "harvest_bowl_yellow", "harvest_bowl_blue"])
	eq(ST.ids_of(ST.uids_at(s)), ["harvest_bowl_yellow", "harvest_bowl_red", "harvest_bowl_blue"], "bowls nest in size order")
	eq(str(GameState.booth[s]), a[2], "the smallest is the face")
	for u in a:
		eq(BL.slot_of(u), s, "every piece knows its spot")
	eq(BL.booth_uids(), [a[2]], "a stack is one display")
	eq(BL.shown_uids().size(), 3, "...of three pieces")
	eq(ST.remove(a[2]), s, "take the top off")
	eq(str(GameState.booth[s]), a[0], "the next one comes up")
	ST.remove(a[1])
	eq(str(GameState.booth[s]), a[0], "a buried piece leaves without moving the face")
	check(ST.all().is_empty(), "one left is a piece again")
	# --- one at a time ------------------------------------------------------------------------------------------
	clean()
	var p := pile(s, [sc, sc, sc])
	var face: Dictionary = GameState.get_item(p[2])
	check(BL.bundle(face).is_empty(), "sold one at a time to begin with")
	eq(BL.ask_of(face), BL.piece_ask(face), "the face's own tag")
	BL.record_sale("mabel", face, 12)
	eq(str(GameState.booth[s]), p[1], "the next saucer's up")
	eq(ST.uids_at(s).size(), 2, "two left")
	# --- only as a set ---------------------------------------------------------------------------------------
	clean()
	var b := pile(s, BOWLS)
	ST.set_whole(s, true)
	face = GameState.get_item(b[3])
	var insts := BL.bundle(face)
	eq(insts.size(), 4, "the lot is all four")
	check(is_equal_approx(BL.bundle_factor(insts), 1.8), "a complete set carries its multiplier")
	var sum := 0
	for it in insts:
		sum += BL.piece_ask(it)
	eq(BL.ask_of(face), maxi(1, BL.nice(sum * 1.8)), "the lot's tag follows the pieces")
	eq(BL.paid_of(face), 20, "paid for all four")
	BL.set_ask(face, 200)
	eq(BL.ask_of(face), 200, "a tag of its own")
	eq(int(face.ask_price), BL.piece_ask(face), "the pieces keep theirs")
	var vb := int(BL.valuation("mabel", face, 60).max)
	ST.set_whole(s, false)
	var va := int(BL.valuation("mabel", face, 60).max)
	check(vb > va * 2, "a set is worth more to them than its top bowl (%d > %d)" % [vb, va])
	ST.set_whole(s, true)
	var st := BL.cstate("mabel")
	var n0 := int(st.purchases)
	var cash := GameState.money
	var rb := BL.recent_buys("mabel")
	var sold := BL.sell_bundle("mabel", BL.bundle(face), 199)
	eq(GameState.money - cash, 199, "the shares add up to the price")
	eq((sold.pieces as Array).size(), 4, "four pieces went")
	eq(int(st.purchases), n0 + 1, "one purchase")
	eq(BL.recent_buys("mabel"), rb + 1, "...and one recent buy")
	eq(str(GameState.booth[s]), "", "the spot's empty")
	check(ST.all().is_empty() and GameState.inventory.is_empty(), "nothing left behind")
	check(is_equal_approx(BL.bundle_factor(pile(s, [sc, sc]).map(func(u): return GameState.get_item(u))), 1.0), "two of the same earn no premium")
	# --- set offers ------------------------------------------------------------------------------------------
	clean()
	b = pile(s, BOWLS)
	check(BL.whole_sets_shown().has("harvest_bowls"), "a stacked set is a set on show")
	var got := {}
	for k in 60:
		r.seed = k
		got = BL.collector_set_offer("mabel", r)
		if not got.is_empty():
			break
	check(str(got.get("set_id", "")) == "harvest_bowls" and (got.get("uids", []) as Array).size() == 4, "a collector offers for it")
	clean()
	pile(s, BOWLS.slice(0, 3))
	ST.set_whole(s, true)
	var loose := give("harvest_bowl_blue")
	GameState.booth[s2] = loose
	for k in 60:
		r.seed = k
		var so := BL.collector_set_offer("mabel", r)
		if not so.is_empty():
			var whole_lot := ST.uids_at(s).all(func(u): return (so.uids as Array).has(u))
			check(whole_lot or not ST.uids_at(s).any(func(u): return (so.uids as Array).has(u)), "an offer never splits a set-only stack")
	# --- what they'd spend on a set ---------------------------------------------------------------------------
	for ids in [BOWLS, ["harrowgate_table_large", "harrowgate_table_middle", "harrowgate_table_small"]]:
		clean()
		b = pile(s, ids)
		ST.set_whole(s, true)
		face = GameState.get_item(b[-1])
		BL.set_ask(face, 2000)
		for cid in BL.defs():
			var limit := int(BL.valuation(cid, face, 70).max)
			for t in ["story", "condition", "rival"]:
				for k in 8:
					var n := BL.neg_start(cid, face, 70, r)
					if bool(BL.neg_tactic(n, t, face, r).ok):
						check(int(n.max) >= limit, "%s, %s: a move that works never costs you ($%d, then $%d)" % [cid, t, limit, int(n.max)])
						check(int(n.max) <= maxi(limit, int(BL.cdef(cid).budget_max) * 2), "%s, %s: within what they'd spend on a set" % [cid, t])
	# a set at a price they'd pay for one isn't passed over as too dear
	clean()
	b = pile(s, ["harrowgate_table_large", "harrowgate_table_middle", "harrowgate_table_small"])
	ST.set_whole(s, true)
	face = GameState.get_item(b[-1])
	BL.set_ask(face, 340)
	check(int(BL.valuation("theo", face, 70).max) >= 340, "Theo would pay $340 for the three tables")
	var picked := 0
	for k in 200:
		picked += int(BL.pick_item("theo", r, 70) == b[-1])
	check(picked > 0, "...so they look at them")
	# --- Dot ---------------------------------------------------------------------------------------------------
	clean()
	b = pile(s, BOWLS)
	check(DM.held_back().has(b[3]), "Dot won't sell a bowl out of a whole set")
	ST.set_whole(s, true)
	check(not DM.held_back().has(b[3]), "...but she'll sell the set as one")
	# --- shelf days, resting ---------------------------------------------------------------------------------
	for u in b:
		GameState.get_item(u)["shelved_day"] = GameState.day - 12
	eq(SA.rotate_stale(), 4, "a stale set rests whole")
	eq(str(GameState.booth[s]), "", "the spot's clear")
	# --- leaving the shelf by any door ----------------------------------------------------------------------
	clean()
	p = pile(s, [sc, sc, sc])
	GameState.remove_item(p[1], "test")
	eq(ST.uids_at(s), [p[0], p[2]], "a piece that's gone leaves its stack")
	GameState.get_item(p[2])["aside"] = "june"
	ST.heal()
	eq(str(GameState.booth[s]), p[0], "one set aside drops out")
	check(ST.all().is_empty(), "...and that was the stack")
	# --- saves ------------------------------------------------------------------------------------------------
	clean()
	p = pile(s, [sc, sc, sc])
	ST.set_whole(s, true)
	ST.at(s)["ask"] = 40
	var had := FileAccess.file_exists(GameState.SAVE_PATH) if "SAVE_PATH" in GameState else false
	var blob: Dictionary = JSON.parse_string(JSON.stringify(GameState.flags))
	GameState.flags = blob
	ST.heal()
	eq(ST.uids_at(s), p, "the stack comes back from JSON")
	eq(BL.ask_of(GameState.get_item(p[2])), 40, "...with its tag")
	eq(BL.slot_of(p[0]), s, "...where it was")
	(ST.all() as Array).append({"slot": s2, "uids": ["ghost1", "ghost2"], "whole": true, "ask": 9})
	(ST.all() as Array).append({"slot": 999, "uids": p, "whole": true, "ask": 9})
	(ST.all() as Array).append("nonsense")
	ST.heal()
	eq(ST.all().size(), 1, "a muddled record is put right")
	GameState.flags.erase(ST.KEY)
	ST.heal()
	eq(BL.shown_uids(), [p[2]], "a save without stacks has none")
	# --- the booth itself ----------------------------------------------------------------------------------
	clean()
	p = pile(s, [sc])
	var cup := give(tc)
	var tea := give("hollis_bluebird_teapot")
	# (one of the pieces bought above had a decoration tucked in with it: its card would be up, and the buttons wait)
	BL.DC.check()
	BL.DC.data().news.clear()
	Router.goto("booth")
	await Router.scene_changed
	await tree.create_timer(0.5).timeout
	var booth = tree.current_scene
	booth.open_panel("stock")
	check(booth.place(cup, {"join": s}), "the cup goes on the saucer")
	eq(ST.uids_at(s), [p[0], cup], "cup on top")
	check(booth.place(cup, spot(tc)), "the cup lifts off to a spot of its own")
	eq(str(GameState.booth[s]), p[0], "saucer stays")
	check(BL.slot_of(cup) >= 0 and BL.slot_of(cup) != s, "cup moves")
	booth.place(cup, {"join": s})
	ST.set_whole(s, true)
	check(booth.place(cup, spot(sc)), "a set-only pair moves together")
	eq(ST.uids_at(BL.slot_of(cup)).size(), 2, "both of them")
	booth.take_down(cup, true)
	eq([BL.slot_of(cup), BL.slot_of(p[0])], [-1, -1], "both come down")
	booth.undo()
	eq(BL.slot_of(cup), BL.slot_of(p[0]), "undo puts them back together")
	booth.take_down(cup, true)
	# putting out stock: room of their own first, then spares stack
	booth.place(cup)
	booth.place(tea)
	for id in ["factory_stool", "tin_robot"]:
		for k in 60:
			var u := give(id)
			var i := BL.best_free_slot(GameState.get_item(u))
			if i < 0:
				GameState.remove_item(u)
				break
			GameState.booth[i] = u
	var extra: Array = [give("factory_stool"), give("tin_robot")]
	var before := GameState.booth.duplicate()
	var plan: Dictionary = booth._fill_plan()
	eq(GameState.booth, before, "planning moves nothing")
	check(ST.all().is_empty(), "...and stacks nothing")
	check(plan.placed.any(func(x): return str(x) == extra[0]) and not plan.placed.any(func(x): return str(x) == extra[1]), "the spare stool stacks; the robot waits")
	booth.fill_shelves()
	check(ST.of(extra[0]).size() > 0, "the stool's on a stool")
