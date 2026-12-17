extends "res://tools/shot_script_base.gd"
## Rework step 5: venue rhythm. At 1280 and 1560 wide:
## Tuesday morning at the hub (Second Chances' "NEW RACKS TODAY" ribbon, the planner's note, the Swapline
## phone's badge for an unseen batch); the thrift trip card on a rack day (the week strip: NEW RACKS on
## Tue / Fri, today ringed); Wednesday after a Tuesday visit (the "PICKED OVER" ribbon, "New racks Fri",
## the trip card with "picked over" and "Last in yesterday"); the thrift on that picked-over morning (Ike
## says so; the floor's sign), the thinner housewares; Monday (Albright's "NEW STOCK", Second Chances
## "2 DAYS SINCE YOUR VISIT", the settled-day trip card); Thursday (Albright's "TOP-UP TODAY"); the
## rack-day thrift floor (hotspots on the art at 1560 too); at 1280 the rack-day shelves and a Friday
## evening's Swapline batch (phone badge, trip card).

const VR := preload("res://scenes/hub/venue_rhythm.gd")
const MT := preload("res://scenes/hub/market_trends.gd")
const TData := preload("res://scenes/venues/thrift/thrift_data.gd")
const TripCard := preload("res://scenes/hub/trip_card.gd")

func _setup(w: int, d: int, minute: int = -1) -> void:
	tree.root.size = Vector2i(w, 720)
	await wait(0.3)
	GameState.load_preset("midgame")
	GameState.day = d
	GameState.minute = GameState.DAY_START + 20 if minute < 0 else minute
	GameState.foot_traffic = {}
	GameState.dot_minding = {}
	GameState.venue_log = {}
	GameState.market = {"seed": 20261217}
	MT.mark_card_seen()
	MT.mark_rumour_seen()
	Toast.clear_all(true)

func _modal(script: Script) -> Node:
	for n in tree.get_nodes_in_group("patina_modal"):
		if n.get_script() == script and not n._closing:
			return n
	return null

func _close_card() -> void:
	var m := _modal(TripCard)
	if m:
		await press_button("Not now")
		await wait(0.6)

func _skip_vn(max_taps := 12) -> void:
	for i in max_taps:
		if not VN.active:
			return
		await advance_dialogue(1, 0.45)

func _pin_badge(key: String) -> String:
	var hub := scene()
	if hub and "pins" in hub and hub.pins.has(key):
		return str(hub.pins[key].badge)
	return ""

func _states(w: int) -> void:
	# --- Tuesday of week 3: new racks ------------------------------------------------------------------------
	await _setup(w, 16)
	VR.record_visit("thrift", 13)
	await goto("hub", {"skip_flow": true})
	await wait(1.2)
	check(_pin_badge("thrift") == "NEW RACKS TODAY", "Tuesday: the thrift pin says new racks (%s)" % _pin_badge("thrift"))
	await shot("rw5_%d_hub_tuesday_new_racks" % w)
	scene()._on_pin("thrift")
	await wait(0.9)
	check(_modal(TripCard) != null, "the thrift trip card opens")
	await shot("rw5_%d_trip_card_rack_day" % w)
	await _close_card()
	# --- Wednesday, after a Tuesday visit: picked over -------------------------------------------------------
	await _setup(w, 17)
	VR.record_visit("thrift", 16)
	await goto("hub", {"skip_flow": true})
	await wait(1.2)
	check(_pin_badge("thrift") == "PICKED OVER", "Wednesday after Tuesday: picked over (%s)" % _pin_badge("thrift"))
	await shot("rw5_%d_hub_wednesday_picked_over" % w)
	scene()._on_pin("thrift")
	await wait(0.9)
	await shot("rw5_%d_trip_card_picked_over" % w)
	await _close_card()
	# the thrift itself on that morning
	GameState.flags["p6_met_ike"] = true
	await goto("venue_thrift", {"no_travel": true})
	await wait(1.4)
	var said := false
	_last_line = ""
	for i in 10:
		if not VN.active:
			break
		if _last_line.to_lower().contains("picked over") and not said:
			said = true
			await wait(1.6)
			await shot("rw5_%d_thrift_ike_picked_over" % w)
			break
		await advance_dialogue(1, 0.6)
		await wait(0.4)
	check(said, "Ike says the floor's picked over")
	await _skip_vn()
	await wait(0.6)
	await shot("rw5_%d_thrift_floor_picked_over" % w)
	var s = scene()
	s.open_station("shelves")
	await wait(1.0)
	await shot("rw5_%d_thrift_shelves_picked_over" % w)
	# --- Monday: June's new stock; Second Chances last visited Saturday -----------------------------------
	await _setup(w, 22)
	VR.record_visit("thrift", 20)
	await goto("hub", {"skip_flow": true})
	await wait(1.2)
	check(_pin_badge("antique") == "NEW STOCK", "Monday: Albright's new stock (%s)" % _pin_badge("antique"))
	check(_pin_badge("thrift") == "2 DAYS SINCE YOUR VISIT", "Monday after Saturday: 2 days since your visit (%s)" % _pin_badge("thrift"))
	await shot("rw5_%d_hub_monday_new_stock_last_in" % w)
	# round 2: the trip card on a settled day (the floor's had two days of donations)
	scene()._on_pin("thrift")
	await wait(0.9)
	await shot("rw5_%d_trip_card_settled" % w)
	await _close_card()
	# --- Thursday: June's top-up -----------------------------------------------------------------------------
	await _setup(w, 18)
	VR.record_visit("thrift", 16)
	await goto("hub", {"skip_flow": true})
	await wait(1.2)
	check(_pin_badge("antique") == "TOP-UP TODAY", "Thursday: Albright's top-up (%s)" % _pin_badge("antique"))
	await shot("rw5_%d_hub_thursday_topup" % w)
	# the rack-day floor for comparison (Friday; at 1560 the hotspots follow the wider art)
	await _setup(w, 19)
	GameState.flags["p6_met_ike"] = true
	await goto("venue_thrift", {"no_travel": true})
	await wait(1.4)
	await _skip_vn()
	await wait(0.6)
	await shot("rw5_%d_thrift_floor_rack_day" % w)
	if w == 1280:
		var s2 = scene()
		s2.open_station("shelves")
		await wait(1.0)
		await shot("rw5_%d_thrift_shelves_rack_day" % w)
		# Swapline the evening a new batch posts
		await _setup(w, 19, 17 * 60 + 30)
		await goto("hub", {"skip_flow": true})
		await wait(1.2)
		await shot("rw5_%d_hub_friday_evening_swapline" % w)
		scene()._on_pin("online")
		await wait(0.9)
		await shot("rw5_%d_trip_card_swapline_batch" % w)
		await _close_card()

var _last_line := ""
func _on_line(_who: String, text: String) -> void:
	_last_line = text

func _find_text(n: Node, needle: String) -> String:
	if n is Label and str(n.text).to_lower().contains(needle):
		return n.text
	if n is RichTextLabel and str(n.get_parsed_text()).to_lower().contains(needle):
		return n.get_parsed_text()
	for c in n.get_children():
		var r := _find_text(c, needle)
		if r != "":
			return r
	return ""

func run() -> void:
	VN.line_shown.connect(_on_line)
	for w in [1280, 1560]:
		await _states(w)
	tree.root.size = Vector2i(1280, 720)
