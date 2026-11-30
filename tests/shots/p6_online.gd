extends "res://tools/shot_script_base.gd"
## P6: Swapline buying — Benny's intro, the phone held up close (big, readable), today's feed (and scrolled),
## listings with bad seller photos / a too-perfect stock-photo scam, Benny's collapsible tips note, chats with
## each seller personality (availability, damage, extra photo, offer composer, counter, insult -> block, accept),
## the scammer's deposit push, a flaky ghosting, the Messages tab with your deals and the Sell stub.
## Pickups on a porch, in a strip-mall lot and in an apartment lobby with illustrated sellers: the hands-on
## inspection (tap rings, the piece turns over, the loupe, listing photo vs reality), asking for less citing what
## you found, paying, a fake caught at the mark, a scam no-show with a lost deposit (Benny's note learns it),
## walking away, and the day running out.

const SData := preload("res://scenes/venues/online/swap_data.gd")

func _skip_vn(max_taps := 12) -> void:
	for i in max_taps:
		if not VN.active:
			return
		await advance_dialogue(1, 0.45)

func _find(s, persona: String, pred := Callable()) -> Dictionary:
	for l in s.listings:
		if str(l.persona) == persona and (not pred.is_valid() or pred.call(l)):
			return l
	return {}

func _chat(s, l: Dictionary) -> Dictionary:
	return s.app.chat_for(l)

func _pickup(s) -> Node:
	for c in s.get_children():
		if c.get_script() == preload("res://scenes/venues/online/swap_pickup.gd"):
			return c
	return null

## Tap through the pickup scene's talk box until a button with `text` shows (or n taps).
func _until_button(text: String, n := 10) -> bool:
	for i in n:
		await wait(0.2)
		if find_button(text) != null and find_button(text).is_visible_in_tree():
			return true
		await tap(Vector2(640, 650))
		await wait(0.35)
	return find_button(text) != null

func _pickup_done(s) -> void:
	for i in 16:
		if not s._busy:
			return
		await tap(Vector2(640, 650))
		await wait(0.45)

## Tap the inspection ring for spot `key` and wait for the look to finish.
func _look(p, key: String) -> void:
	var ins = p._ins
	if ins == null:
		return
	for r in ins._rings:
		if str(r.spot.key) == key:
			await tap(r.global_position + r.size * 0.5)
			break
	await wait(0.2)

func _look_done(p) -> void:
	for i in 30:
		if p._ins == null or not p._ins._busy:
			return
		await wait(0.1)

## Make a listing a fresh deal of a persona/place, ready for pickup.
func _prep(s, l: Dictionary, persona: String, place: String) -> void:
	if str(l.persona) != persona:
		# keep the seller's name matching the persona's face
		var first: String = SData.FIRST[persona][0]
		var last: String = str(l.seller.name).split(" ")[-1]
		l.seller.name = "%s %s" % [first, last]
		l.seller.initials = first.substr(0, 1) + last.substr(0, 1)
	l.persona = persona
	l.seller.persona = persona
	l.place_kind = place
	var pl: Array = SData.PLACES[place]
	l.place = pl[0]
	s.app.open_chat(l)
	await s.app.send("full")
	await wait(0.3)

func _pay(s) -> void:
	for b in tree.root.find_children("*", "BaseButton", true, false):
		if (b as BaseButton).is_visible_in_tree() and str(b.get("text")).begins_with("Pay"):
			(b as BaseButton).pressed.emit()
			break

func run() -> void:
	GameState.load_preset("midgame")
	GameState.money = 2500
	GameState.minute = 9 * 60
	GameState.flags.erase("p6_swap")
	await goto("venue_online")
	await wait(1.3)
	await shot("benny_intro")
	await _skip_vn()
	await wait(0.8)
	var s = scene()
	await shot("feed")
	await drag(Vector2(640, 560), Vector2(640, 300), 10)
	await wait(0.6)
	await shot("feed_scrolled")
	s.app.open_feed()
	await tap(Vector2(1080, 160))
	await wait(0.6)
	await shot("benny_tips_note_open")
	await tap(Vector2(1080, 160))
	await wait(0.4)
	var clueless := _find(s, "clueless")
	var savvy := _find(s, "savvy")
	var scam := _find(s, "scammer")
	var senti := _find(s, "sentimental")
	var flaky := _find(s, "flaky")
	check(not clueless.is_empty() and not savvy.is_empty() and not scam.is_empty(), "personas present")
	s.app.open_listing(clueless)
	await wait(0.6)
	await shot("listing_clueless_bad_photo")
	await drag(Vector2(640, 560), Vector2(640, 200), 10)
	await wait(0.6)
	await shot("listing_scrolled_seller")
	s.app.open_listing(scam)
	await wait(0.6)
	await shot("listing_scam_stock_photo")
	# --- savvy: ask everything, get another photo, offer, counter, accept
	s.app.open_listing(savvy)
	await wait(0.4)
	await press_button("Message seller")
	await wait(0.5)
	await shot("chat_empty_options")
	await s.app.send("avail")
	await s.app.send("damage")
	await wait(0.3)
	await shot("chat_avail_damage")
	await s.app.send("photo")
	await wait(0.4)
	await shot("chat_extra_photo")
	s.app._chip("offer_open")
	await wait(0.3)
	await shot("chat_offer_composer")
	var c := _chat(s, savvy)
	var ask := int(c.ask)
	await s.app.send("offer", int(ask * 0.75))
	await wait(0.4)
	await shot("chat_counter")
	await s.app.send("full")
	await wait(0.4)
	await shot("chat_agreed")
	s.app.open_listing(savvy)
	await wait(0.3)
	s.app._photo_variant = 0
	await tap(Vector2(640, 280))
	await wait(0.4)
	await shot("listing_second_photo")
	# --- sentimental: lowballs hurt, then block
	if not senti.is_empty():
		s.app.open_chat(senti)
		await wait(0.3)
		for i in 4:
			if str(_chat(s, senti).status) == "blocked":
				break
			await s.app.send("offer", maxi(1, int(int(senti.price) * 0.25)))
			if i == 0:
				await shot("chat_sentimental_hurt")
		await wait(0.4)
		await shot("chat_blocked")
	# --- scammer: agree -> deposit push
	s.app.open_chat(scam)
	await wait(0.3)
	await s.app.send("full")
	await wait(0.4)
	await shot("chat_scam_deposit")
	await s.app.send("deposit_yes")
	await wait(0.4)
	await shot("chat_scam_deposit_sent")
	# --- flaky: ghosting
	if not flaky.is_empty():
		s.app.open_chat(flaky)
		var kinds := ["avail", "damage", "photo", "avail", "damage", "avail", "damage", "avail", "damage", "avail", "avail", "avail"]
		for k in kinds:
			if str(_chat(s, flaky).status) == "ghosted":
				break
			await s.app.send(k)
		await wait(0.4)
		await shot("chat_flaky_ghosted")
	# --- messages tab (your deals) + sell stub
	s.app.open_inbox()
	await wait(0.6)
	await shot("messages_your_deals")
	s.app.open_sell()
	await wait(0.4)
	await shot("sell_tab_stub")
	s.app.open_feed()
	await wait(0.4)
	await shot("feed_with_badges")
	# --- PORCH pickup with the savvy seller: inspect everything, pay
	savvy.place_kind = "porch"
	savvy.place = "a yellow house on Cutter Street"
	savvy.inst.condition = 62
	s.app.open_chat(savvy)
	await wait(0.3)
	await press_button("Head over now")
	await wait(1.4)
	await shot("pickup_porch_arrive")
	await _until_button("Look it over first")
	await wait(0.5)
	await shot("pickup_porch_seller_choices")
	await press_button("Look it over first")
	await wait(0.9)
	var p = _pickup(s)
	await shot("inspect_start")
	await _look(p, "surface")
	await wait(0.35)
	await shot("inspect_loupe_surface")
	await _look_done(p)
	await _look(p, "base")
	await wait(0.5)
	await shot("inspect_turned_over_base")
	await _look_done(p)
	await wait(0.5)
	await shot("inspect_base_found_repair")
	await _look(p, "mark")
	await _look_done(p)
	await _look(p, "detail")
	await _look_done(p)
	await wait(0.6)
	await shot("inspect_all_checked")
	await press_button("Ask for less")
	await wait(1.2)
	await shot("inspect_asked_for_less")
	_pay(s)
	await wait(1.0)
	await shot("pickup_paid_bye")
	await _pickup_done(s)
	await wait(1.0)
	await shot("chat_after_pickup")
	# --- LOT: a misdescribed piece; the mark gives it away, photo vs reality, discount
	var mis: Dictionary = {}
	for l in s.listings:
		if bool(l.inst.get("misdescribed", false)) and str(_chat(s, l).status) == "new":
			mis = l
			break
	if mis.is_empty():
		for l in s.listings:
			if str(_chat(s, l).status) == "new":
				mis = l
				break
		if not mis.is_empty():
			mis.inst.condition = 38
	await _prep(s, mis, "clueless", "lot")
	await press_button("Head over now")
	await wait(1.6)
	await _until_button("Look it over first")
	await wait(0.4)
	await shot("pickup_lot_seller")
	await press_button("Look it over first")
	await wait(0.9)
	p = _pickup(s)
	await _look(p, "mark")
	await _look_done(p)
	await _look(p, "surface")
	await _look_done(p)
	await wait(0.6)
	await shot("inspect_lot_photo_vs_reality")
	await press_button("Ask for less")
	await wait(1.2)
	await shot("inspect_lot_discount")
	_pay(s)
	await _pickup_done(s)
	await wait(0.8)
	# --- LOBBY: a fake, caught at the maker's mark (keen eye)
	var fk: Dictionary = {}
	for l in s.listings:
		if str(_chat(s, l).status) == "new":
			fk = l
			break
	if not fk.is_empty():
		GameState.perks.append("keen_eye")
		fk.inst.authentic = false
		fk.inst.erase("misdescribed")
		fk.inst.condition = 88
		await _prep(s, fk, "savvy", "lobby")
		await press_button("Head over now")
		await wait(1.4)
		await _until_button("Look it over first")
		await wait(0.4)
		await shot("pickup_lobby_seller")
		await press_button("Look it over first")
		await wait(0.9)
		p = _pickup(s)
		await _look(p, "mark")
		await wait(0.5)
		await shot("inspect_lobby_fake_loupe")
		await _look_done(p)
		await wait(0.6)
		await shot("inspect_lobby_fake_found")
		await press_button("Walk away")
		await wait(1.0)
		await shot("pickup_lobby_walk_away")
		await _pickup_done(s)
		await wait(0.8)
	# --- scam no-show (deposit sent): money gone, Benny's note learns
	s.app.open_chat(scam)
	await wait(0.3)
	await press_button("Head over now")
	await wait(1.4)
	await shot("pickup_noshow_arrive")
	await _until_button("Wait 15 more minutes")
	await shot("pickup_noshow_wait_choice")
	await press_button("Give up and head back")
	await wait(1.0)
	await shot("pickup_noshow_deposit_lost")
	await _pickup_done(s)
	await wait(0.8)
	await shot("chat_noshow_lesson_learned")
	await wait(3.4)
	s.toggle_note()
	await wait(0.6)
	await shot("benny_note_new_lessons")
	s.toggle_note()
	# --- walk away without even looking (sentimental, porch)
	var w: Dictionary = {}
	for l in s.listings:
		if str(_chat(s, l).status) == "new":
			w = l
			break
	if not w.is_empty():
		await _prep(s, w, "sentimental", "porch")
		await press_button("Head over now")
		await wait(1.4)
		await _until_button("Walk away")
		await wait(0.3)
		await shot("pickup_sentimental_choices")
		await press_button("Walk away")
		await wait(1.0)
		await shot("pickup_walk_away")
		await _pickup_done(s)
		await wait(0.6)
	s.app.open_feed()
	await wait(0.4)
	await shot("feed_end_of_spree")
	# --- day runs out mid-chat
	GameState.minute = GameState.DAY_END - 3
	var last: Dictionary = {}
	for l in s.listings:
		if str(_chat(s, l).status) == "new":
			last = l
			break
	if not last.is_empty():
		s.app.open_chat(last)
		await wait(0.3)
		await shot("chat_too_late_note")
		await s.app.send("avail")
	else:
		s._on_time(5)
	await wait(1.6)
	await shot("day_over_line")
	await _skip_vn()
	await wait(2.0)
	await shot("back_to_hub")
