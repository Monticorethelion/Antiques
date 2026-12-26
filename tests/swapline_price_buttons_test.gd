extends "res://tests/lib/visits.gd"
## The Swapline phone's price buttons: "−5%" always lowers the price, and a counter-offer never asks for more than
## the piece is listed at, or for less than the buyer already offers.
## Run: tools/test.sh tests/swapline_price_buttons_test.gd

const BL := preload("res://scenes/booth/booth_logic.gd")
const SW := preload("res://scenes/booth/swapline_market.gd")
const Phone := preload("res://scenes/booth/swapline_phone.gd")

var phone
var l: Dictionary

func run() -> void:
	day(20)
	var it: Dictionary = ItemDB.make_instance("tin_robot", "estate", RandomNumberGenerator.new())
	GameState.add_item(it)
	l = SW.list_item(it, 30)
	phone = Phone.new()
	tree.root.add_child(phone)
	await frames(3)
	phone.cur_listing = l
	await five_percent()
	await counters()
	phone.free()
	Engine.time_scale = 1.0

func five_percent() -> void:
	var stuck: Array = []
	var other: Array = []
	for p in range(1, 61) + [65, 100, 195, 200, 210, 480, 990, 1000, 2500]:
		SW.reprice(l, p)
		phone.show_page("listing")
		await press_button("−5%")
		var now := int(l.price)
		var was := BL.nice(p * 0.95)
		if p > 1 and now >= p or now < 1:
			stuck.append(p)
		if now != (was if was < p else maxi(1, p - BL.step_for(p))):
			other.append([p, now])
	eq(stuck, [], "prices the button doesn't lower")
	eq(other, [], "one step down, and the same as ever where 5% was already enough")
	SW.reprice(l, 30)
	for want in [29, 28, 25, 24]:
		phone.show_page("listing")
		await press_button("−5%")
		eq(int(l.price), want, "press after press")

## [listed, offered, where the counter-offer starts: 0 when there's nothing left to ask for]
func counters() -> void:
	for c in [[100, 98, 100], [100, 100, 0], [30, 29, 30], [60, 52, 57], [100, 60, 80], [95, 100, 0], [90, 95, 0]]:
		SW.reprice(l, c[0])
		var t := {"tid": "T1", "buyer": "Ana", "handle": "ana", "seed": 5, "kind": "serious", "amount": c[1], "limit": c[1], "state": "open", "unread": true,
			"msgs": [{"from": "them", "text": "I can do that", "at": GameState.abs_minute(), "amount": c[1]}]}
		l.threads = [t]
		phone.cur_thread = t
		phone.show_page("chat")
		await frames(3)
		var said := "listed $%d, they offer $%d" % [c[0], c[1]]
		eq(find_button("Counter") != null, c[2] > 0, said + ": Counter is offered")
		check(find_button("Accept $%d" % c[1]) != null, said + ": Accept is")
		if c[2] == 0:
			continue
		await press_button("Counter")
		eq(phone.counter_amt, c[2], said + ": it starts at")
		for b in ["−", "−", "−", "+", "+", "+"]:
			var was: int = phone.counter_amt
			await press_exact(b)
			check(phone.counter_amt <= c[0] and phone.counter_amt > c[1], "%s: %s gives $%d" % [said, b, phone.counter_amt])
			check(phone.counter_amt <= was if b == "−" else phone.counter_amt >= was, "%s: %s went from $%d to $%d" % [said, b, was, phone.counter_amt])
		await press_button("Send counter")
		eq([int(t.counter), str(t.state)], [phone.counter_amt, "countered"], said + ": sent")

func press_exact(text: String) -> void:
	for b in phone.find_children("*", "BaseButton", true, false):
		if "text" in b and str(b.text) == text and b.is_visible_in_tree() and not b.is_queued_for_deletion():
			b.pressed.emit()
			await frames(1)
			return
	check(false, "no button " + text)
