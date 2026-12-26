extends "res://tests/lib/visits.gd"
## Marisol's estate sales: the basket card, the table and the end of the day.
## Run: tools/test.sh tests/estate_sale_test.gd

func run() -> void:
	await _basket()
	await _late()
	await _table()
	await _leave_it()
	await _leave_names()
	Engine.time_scale = 1.0

func _house(minute := 600):
	day(12, minute)
	await goto("venue_estate", {"no_travel": true})
	return scene()

## However much is in the basket, Checkout stays on its card.
func _basket() -> void:
	var s = await _house()
	await until("the doors", func(): return s._browsing)
	s.snatch_enabled = false
	for e in s._free_entries().slice(0, 12):
		s._put_in_basket(e)
		await frames(3)
		var end: float = s._checkout_btn.get_global_rect().end.x
		check(end <= 792 + 472, "%d in the basket: Checkout ends at %d, its card at 1264" % [s.basket.size(), end])

## "Deal: leave it" follows her price for everything down, and always costs less.
func _leave_it() -> void:
	const ED := preload("res://scenes/venues/estate/estate_data.gd")
	GameState.money = 5000
	var deals := 0
	for d in range(20, 60, 4):
		var all: Array = ED.stock(d, ED.FAMILIES[0]).all
		all.sort_custom(func(a, b): return a.price < b.price)
		var fam: Array = all.filter(func(e): return e.attached)
		var rest: Array = all.filter(func(e): return not e.attached)
		for basket in [[fam[0], rest[-1], rest[-2]], [fam[-1], rest[-1], rest[-2]]]:
			var v = load("res://scenes/venues/estate/haggle_view.gd").new()
			v.setup(basket)
			tree.root.add_child(v)
			await frames(2)
			var first := []   # [her price for everything, the deal] when she first names it
			while v.state == "open":
				v.set_offer(int(v.floor_total * 0.8))
				v._on_offer()
				if v._leave_panel == null or v.state == "done":
					continue
				if first.is_empty():
					first = [v.ask, v._leave_amt]
				var said := "day %d: everything $%d, leave it $%d (first $%d and $%d)" % [d, v.ask, v._leave_amt, first[0], first[1]]
				check(v._leave_amt < v.ask, said + ": costs less")
				var fair := maxf(ED.basket_floor(v._non_attached()), float(first[1]) * v.ask / first[0])
				check(v._leave_amt <= fair + v._step() * 0.5, said + ": came down with it")
				check(find_button("Deal: leave it · %s" % Palette.money_str(v._leave_amt), v) != null, said + ": on the button")
			deals += int(not first.is_empty())
			v.free()
	check(deals >= 10, "she offered it %d times" % deals)
	# beside a family piece, something cheap: her price for it is never above its tag
	var cheap := 0
	for d in range(6, 60, 3):
		var all: Array = ED.stock(d, ED.FAMILIES[0]).all
		all.sort_custom(func(a, b): return a.price < b.price)
		var fam: Array = all.filter(func(e): return e.attached)
		var rest: Array = all.filter(func(e): return not e.attached and int(e.price) < 25)
		for e in rest if not fam.is_empty() else []:
			var v = load("res://scenes/venues/estate/haggle_view.gd").new()
			v.setup([fam[-1], e])
			tree.root.add_child(v)
			v.set_offer(int(v.floor_total * 0.8))
			v._on_offer()
			if v._leave_panel:
				cheap += 1
				check(v._leave_amt <= int(e.price), "day %d: family $%d, the other one's tag $%d, leave it for $%d" % [d, fam[-1].price, e.price, v._leave_amt])
			v.free()
	check(cheap >= 10, "a cheap piece beside a family piece, %d times" % cheap)

## Every family piece that goes back is named: in her words, on the card and by its picture. One reads as ever.
func _leave_names() -> void:
	const ED := preload("res://scenes/venues/estate/estate_data.gd")
	var fam: Array = []
	var rest: Array = []
	for d in range(20, 60, 4):
		for e in ED.stock(d, ED.FAMILIES[0]).all:
			(fam if e.attached else rest).append(e)
	fam.sort_custom(func(a, b): return ItemDB.display_name(a.inst).length() > ItemDB.display_name(b.inst).length())
	for n in [1, 2, 3, 5]:
		for k in ED.LINES.leave.size():
			var v = load("res://scenes/venues/estate/haggle_view.gd").new()
			v.setup(fam.slice(0, n) + rest.slice(0, 2))
			tree.root.add_child(v)
			await frames(2)
			for sd in 20:
				v.rng.seed = sd
				if v.rng.randi() % ED.LINES.leave.size() == k:
					v.rng.seed = sd
					break
			v._maybe_offer_leave()
			await frames(3)
			var amt := Palette.money_str(v._leave_amt)
			var tags := Palette.money_str(v._sum_tags(rest.slice(0, 2)))
			var names: Array = fam.slice(0, n).map(func(e): return ItemDB.display_name(e.inst))
			if n == 1:
				eq(v._bubble.text, ED.LINES.leave[k].replace("{piece}", names[0]).replace("{n}", "2").replace("{amt}", amt), "one: her words")
				eq(v._leave_l.text, "Leave the %s with the family.\nTake the other 2 for %s (tags %s)." % [names[0], amt, tags], "one: the card")
				eq(v._leave_btn.text, "Deal: leave it · " + amt, "one: the button")
			for nm in names:
				check(v._bubble.text.contains("the " + nm), "%d: she names the %s: %s" % [n, nm, v._bubble.text])
				check(v._leave_l.text.contains("the " + nm), "%d: the card names the %s: %s" % [n, nm, v._leave_l.text])
			eq(v._leave_panel.find_children("*", "TextureRect", true, false).filter(func(t): return t.visible).size(), n, "%d: pictures" % n)
			var r: Rect2 = v._leave_panel.get_rect()
			check(r.end.y <= 712 and r.end.x <= 520, "%d: the card stays off the edge and the checkout: %s" % [n, r])
			check(r.position.y >= maxf(v._bubble._rect.end.y, v._bubble.tip.y), "%d: the card at %d leaves her words free down to %d" % [n, r.position.y, v._bubble.tip.y])
			v.free()

## In line until after closing time: the doors open, Marisol calls last orders, once, and nothing goes on behind her.
func _late() -> void:
	var s = await _house(1205)
	var calls := [0]
	var heard := func(_who, text): calls[0] += int("Last call" in text)
	VN.line_shown.connect(heard)
	await until("the last call", func(): return calls[0] > 0, "Get in line")
	var at := GameState.minute
	await wait(30.0)
	eq([calls[0], GameState.minute - at, s.snatched.size()], [1, 0, 0], "left on screen: [last calls, minutes gone by, pieces gone]")
	await until("the way home", func(): return Router.current_key == "hub" and not Router._busy)
	eq(calls[0], 1, "one last call")
	VN.line_shown.disconnect(heard)

## The quick lines at Marisol's table fit their buttons.
func _table() -> void:
	var s = await _house()
	await until("the doors", func(): return s._browsing)
	s._put_in_basket(s._free_entries()[0])
	s.checkout()
	await frames(3)
	for b in s.haggle._chips.get_children():
		var w := Palette.font_ui_black.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, b.font_size).x
		var face := BrassButton.enamel_rect(Rect2(Vector2.ZERO, b.size), false).size.x
		check(w <= face - 8.0, "%s is %d wide on a face of %d" % [b.text, w, face])
