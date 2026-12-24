extends "res://tests/lib/visits.gd"
## Marisol's estate sales: the basket card, the table and the end of the day.
## Run: tools/test.sh tests/estate_sale_test.gd

func run() -> void:
	await _basket()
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
