extends "res://tests/lib/visits.gd"
## Marisol's estate sales: the basket card, the table and the end of the day.
## Run: tools/test.sh tests/estate_sale_test.gd

func run() -> void:
	await _basket()
	await _late()
	await _table()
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
