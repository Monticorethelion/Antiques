extends RefCounted
## P6 Swapline (buying): listings in waves (rw5), seller personalities and how they talk/haggle. Static helpers.
## Personas:
##   clueless     cheap, vague titles, no idea what it is (sleepers live here); takes most offers
##   savvy        knows the value, accurate titles, honest; firm on price
##   flaky        lazy listing; slow replies, may ghost mid-chat or not show up at the pickup
##   scammer      too-good price, stock photo, brand-new account; pushes for a deposit; fakes / no-shows
##   sentimental  "my mother's"; fair price; honest; hurt by lowballs

const Kit := preload("res://scenes/venues/thrift/p6_kit.gd")
const VR := preload("res://scenes/hub/venue_rhythm.gd")
const LK := preload("res://autoload/larkspur.gd")

const PERSONAS := ["clueless", "savvy", "flaky", "scammer", "sentimental"]
const PER_DAY := 8
const PICKUP_MIN := 45
const MSG_MIN := 4

## Seller first names per persona, matching that persona's portrait (art/sellers/<persona>/<expr>.svg).
const FIRST := {
	"clueless": ["Kenny", "Rusty", "Wade", "Phil", "Darnell"],
	"savvy": ["Rhonda", "Gloria", "Yolanda", "Bev", "Noor"],
	"flaky": ["Skye", "Becca", "Trish", "Kim", "Anh"],
	"scammer": ["Dex", "Marcus", "Gary", "Lou", "Carl"],
	"sentimental": ["Marjorie", "Shirley", "Evelyn", "Ruth", "Deb"],
}
const LAST := ["M.", "K.", "R.", "T.", "W.", "S.", "P.", "L.", "D.", "H."]
const SELLER_ART := "res://scenes/venues/online/art/sellers/%s/%s.svg"

## Which look a seller gets: three recolours per persona (_src/seller_variants.py), picked by first name so
## the same seller always looks the same and two sellers of one persona usually don't.
static func art_dir(seller: Dictionary) -> String:
	var persona := str(seller.get("persona", "savvy"))
	var first := str(seller.get("name", "")).get_slice(" ", 0)
	var names: Array = FIRST.get(persona, [])
	var i := names.find(first)
	if i < 0:
		i = absi(hash(first))
	var v: String = ["", "_b", "_c"][i % 3]
	if v != "" and not ResourceLoader.exists(SELLER_ART % [persona + v, "neutral"]):
		v = ""
	return persona + v
const PICKUP_BG := "res://scenes/venues/online/art/pickup/%s.svg"
## Where each kind of seller meets you.
const PLACE_KINDS := {"clueless": ["porch", "porch", "lobby"], "savvy": ["porch", "lot", "lobby"], "flaky": ["lot", "lobby", "lobby"],
	"scammer": ["lot"], "sentimental": ["porch", "porch", "lobby"]}
const AVATAR_COLS := ["#e8735a", "#2f6f73", "#6b4a6e", "#c9a24a", "#4f8a4b", "#4f6b8a", "#b0507a", "#8a5a3b"]
const PLACES := {
	"porch": ["a yellow house on Cutter Street", "a duplex by the water tower", "a farmhouse off Route 9", "a bungalow on Orchard Lane"],
	"lot": ["the Thrifty Mart parking lot", "the lot behind the laundromat", "the strip mall on Mill Road", "the donut place on Route 9"],
	"lobby": ["the Riverside Apartments lobby", "a brick walk-up on Front Street", "the Linden Court building, by the mailboxes"],
}
const PHOTO_BGS := ["carpet", "table", "floral", "carseat", "grass", "counter", "bed", "dark", "trunk", "garage", "tiles", "porch"]

## Listings on the feed for a day (deterministic). rw5: people post in waves (VR.wave_key: every evening
## at 5 PM, weekend mornings at 8 AM), so the feed is the latest wave: the same listings until the next
## batch. For today that's the wave as of the clock; for another day, its morning feed.
## Each: {id, inst, shown_id, title, desc, price, dist, posted, persona, wave,
## seller:{name, initials, color, joined, rating, reviews, reply}, photo:{...}, place_kind, place}
static func listings(day: int) -> Array:
	var w: int = VR.wave_key(day, GameState.minute if day == GameState.day else VR.WAVE_MORNING)
	return wave_listings(w)

## What you've said and saved on the feed (GameState.flags.p6_swap). rw5: the feed is the latest wave of listings;
## chats and saves last as long as the wave does.
static func feed_state() -> Dictionary:
	var st := Kit.state("p6_swap")
	var wave: int = VR.wave_now()
	if int(st.get("wave", -1)) != wave:
		st["day"] = GameState.day
		st["wave"] = wave
		st["chats"] = {}
		st["saved"] = []
	if not st.has("chats"):
		st["chats"] = {}
	if not st.has("saved"):
		st["saved"] = []
	return st

## One wave of listings (w = VR.wave_key).
static func wave_listings(w: int) -> Array:
	var day: int = VR.wave_day(w)
	var posted_at: int = day * 1440 + (VR.WAVE_EVENING if VR.wave_is_evening(w) else VR.WAVE_MORNING)
	var old_wave: bool = GameState.day * 1440 + GameState.minute - posted_at > 300
	var rng := RandomNumberGenerator.new()
	rng.seed = w * 7919 + 3
	var bag := ["clueless", "clueless", "savvy", "savvy", "flaky", "scammer", "sentimental", PERSONAS[rng.randi() % PERSONAS.size()]]
	for i in bag.size():
		var j := rng.randi_range(i, bag.size() - 1)
		var t = bag[i]
		bag[i] = bag[j]
		bag[j] = t
	var out: Array = []
	var used: Array = []
	# every listing of the day gets its own setting (no two on the same lawn)
	var deck: Array = PHOTO_BGS.duplicate()
	for i in deck.size():
		var j := rng.randi_range(i, deck.size() - 1)
		var t = deck[i]
		deck[i] = deck[j]
		deck[j] = t
	var jack_left := true
	for i in PER_DAY:
		var persona: String = bag[i]
		var f := {"exclude": used.duplicate(), "no_story": true}
		if persona == "scammer":
			f["min_rarity"] = 3
		var inst := ItemDB.roll_item("online", rng, f)
		# the jackpot curve: today one clueless seller has no idea what they've got
		# (a morning feed is last night's wave: a sleeper set for "today" by day lives in it too)
		var jack := persona == "clueless" and jack_left and (GameState.jackpot_at("online", day, w) or GameState.jackpot_at("online", day + 1, w))
		if jack:
			var jr := RandomNumberGenerator.new()
			jr.seed = w * 6151 + i
			var ji := ItemDB.roll_jackpot("online", jr, {"exclude": used.duplicate()})
			if not ji.is_empty():
				inst = ji
				jack_left = false
			else:
				jack = false
		if inst.is_empty():
			continue
		used.append(inst.id)
		if persona == "scammer":
			inst["authentic"] = false
			inst.erase("misdescribed")
			inst.erase("listed_as")
		if persona == "savvy" or persona == "sentimental":
			inst.erase("misdescribed")
			inst.erase("listed_as")
		var shown := str(inst.get("listed_as", inst.id))
		var mv := float(ItemDB.market_value(inst if bool(inst.get("authentic", true)) else _genuine(inst)))
		var price := 0
		match persona:
			"clueless":
				var flat: float = {"s": 15.0, "m": 35.0, "l": 70.0}.get(str(ItemDB.get_def(str(inst.id)).get("size", "m")), 30.0)
				price = Kit.nice(flat * rng.randf_range(0.6, 1.6) + mv * rng.randf_range(0.05, 0.2))
			"savvy":
				# rw4: savvy sellers follow the market (a share of this week's trend)
				price = Kit.nice(mv * rng.randf_range(0.95, 1.2) * ItemDB.trend_factor(inst, "buy"))
			"flaky":
				price = Kit.nice(mv * rng.randf_range(0.55, 0.85))
			"scammer":
				var shown_mv := float(ItemDB.get_def(shown).get("base_value", 100))
				price = Kit.nice(shown_mv * rng.randf_range(0.3, 0.42))
			"sentimental":
				price = Kit.nice(mv * rng.randf_range(0.8, 1.0))
		if jack:
			var jr2 := RandomNumberGenerator.new()
			jr2.seed = w * 6151 + i + 77
			price = ItemDB.jackpot_price(inst, jr2, 5, 90)
		price = maxi(5, price)
		var names: Array = FIRST[persona]
		var first: String = names[rng.randi() % names.size()]
		var last: String = LAST[rng.randi() % LAST.size()]
		var seller := {
			"name": "%s %s" % [first, last], "initials": first.substr(0, 1) + last.substr(0, 1), "persona": persona,
			"color": AVATAR_COLS[rng.randi() % AVATAR_COLS.size()],
			"joined": _joined(persona, rng), "rating": _rating(persona, rng), "reviews": _reviews(persona, rng),
			"reply": {"clueless": "Usually replies within an hour", "savvy": "Usually replies in minutes", "flaky": "Usually replies in a day",
				"scammer": "Usually replies in minutes", "sentimental": "Usually replies within a few hours"}[persona],
			"skin": rng.randi() % 5, "hair": rng.randi() % 6, "hair_col": rng.randi() % 5, "shirt": AVATAR_COLS[rng.randi() % AVATAR_COLS.size()],
			"glasses": rng.randf() < 0.35, "cap": rng.randf() < 0.25, "beard": rng.randf() < 0.3, "age": rng.randf(),
		}
		var kinds: Array = PLACE_KINDS[persona]
		var place_kind: String = kinds[rng.randi() % kinds.size()]
		var places: Array = PLACES[place_kind]
		var photo := {
			"bg": deck[i % deck.size()], "blur": rng.randf_range(0.25, 0.9), "rot": rng.randf_range(-0.35, 0.35),
			"zoom": rng.randf_range(0.85, 1.35), "off": Vector2(rng.randf_range(-0.22, 0.22), rng.randf_range(-0.18, 0.2)),
			"tint": rng.randi() % 4, "dark": rng.randf_range(0.0, 0.45), "glare": rng.randf() < 0.45, "thumb": rng.randf() < 0.3,
			"stock": persona == "scammer", "seed": rng.randi(),
			# extra phone-photo sins: clutter in frame, on-camera flash, a cropped-off piece, a date stamp
			"clutter": rng.randi() % 4, "flash": rng.randf() < 0.4, "crop": rng.randf() < 0.25, "stamp": rng.randf() < 0.3,
		}
		if str(photo.bg) == "dark":
			photo.flash = true
			photo.dark = maxf(float(photo.dark), 0.3)
		if bool(photo.crop):
			photo.off = Vector2(0.3 * (1.0 if rng.randf() < 0.5 else -1.0), rng.randf_range(-0.25, 0.25))
			photo.zoom = maxf(float(photo.zoom), 1.25)
		if persona == "savvy":
			photo.blur = rng.randf_range(0.0, 0.25)
			photo.rot *= 0.3
			photo.off *= 0.3
			photo.dark *= 0.4
			photo.thumb = false
			photo.clutter = 0
			photo.crop = false
			photo.stamp = false
			if str(photo.bg) == "dark":
				photo.bg = "table"
				photo.flash = false
		var title := _title(persona, shown, rng)
		# the piece's story is the listing itself (not ItemDB's generic online provenance)
		# rw7: a later Larkspur copy keeps its tell after the listing line
		inst["provenance"] = LK.with_tell(inst, "From a Swapline listing by %s: \"%s\"." % ["%s %s" % [first, last], title])
		var l := {
			"id": "L%d_%d" % [w, i], "wave": w, "inst": inst, "shown_id": shown, "persona": persona, "price": price,
			"title": title, "desc": _desc(persona, shown, inst, rng),
			"dist": snappedf(rng.randf_range(0.8, 14.0), 0.1), "posted": _posted(rng, old_wave, VR.wave_is_evening(w)), "seller": seller, "photo": photo,
			"place_kind": place_kind, "place": str(places[rng.randi() % places.size()]), "is_new": rng.randf() < 0.6,
		}
		out.append(l)
	return out

static func _genuine(inst: Dictionary) -> Dictionary:
	var g := inst.duplicate()
	g["authentic"] = true
	return g

static func _joined(p: String, rng: RandomNumberGenerator) -> String:
	if p == "scammer":
		return "Joined this week"
	return "Joined %d" % rng.randi_range(2012, 2024)

static func _rating(p: String, rng: RandomNumberGenerator) -> float:
	match p:
		"savvy":
			return snappedf(rng.randf_range(4.6, 5.0), 0.1)
		"flaky":
			return snappedf(rng.randf_range(3.1, 4.0), 0.1)
		"scammer":
			return 0.0
	return snappedf(rng.randf_range(4.0, 5.0), 0.1)

static func _reviews(p: String, rng: RandomNumberGenerator) -> int:
	match p:
		"scammer":
			return 0
		"savvy":
			return rng.randi_range(80, 400)
	return rng.randi_range(1, 40)

static func _posted(rng: RandomNumberGenerator, old_wave := false, evening := true) -> String:
	var k := rng.randi() % 7
	if old_wave:
		return (["last night", "last night", "yesterday evening", "last night", "yesterday", "last night", "yesterday evening"] if evening else ["this morning", "this morning", "early this morning", "this morning", "this morning", "this morning", "early this morning"])[k]
	return ["12 min ago", "35 min ago", "1 hr ago", "2 hrs ago", "1 hr ago", "20 min ago", "45 min ago"][k]

static func _sub(id: String) -> String:
	var d := ItemDB.get_def(id)
	var s := str(d.get("subcategory", ""))
	if s == "":
		s = ItemDB.category_label(str(d.get("category", ""))).to_lower()
	return s

static func _title(p: String, id: String, rng: RandomNumberGenerator) -> String:
	var d := ItemDB.get_def(id)
	var sub := _sub(id)
	match p:
		"clueless":
			return Kit.pick(rng, ["old %s grandmas" % sub, "vintage %s?? not sure" % sub, "%s thing, old" % sub, "antique %s maybe" % sub,
				"OLD %s from garage" % sub.to_upper(), "%s - make offer, need gone" % sub])
		"savvy":
			return "%s, %s - %s" % [str(d.get("name", sub)), str(d.get("era", "")), "excellent" if rng.randf() < 0.5 else "see pics"]
		"flaky":
			return Kit.pick(rng, ["%s for sale" % sub, "%s" % sub, "selling %s" % sub, "%s pickup only" % sub])
		"scammer":
			return Kit.pick(rng, ["RARE %s %s!!! MUST GO TODAY" % [str(d.get("maker", "")), sub], "Authentic %s - priced to sell fast" % str(d.get("name", sub)),
				"%s (genuine) moving sale" % str(d.get("name", sub))])
		"sentimental":
			return Kit.pick(rng, ["My mother's %s" % sub, "Grandpa's old %s - hoping for a good home" % sub, "Lovely %s from our family home" % sub])
	return sub

static func _desc(p: String, id: String, inst: Dictionary, rng: RandomNumberGenerator) -> String:
	var d := ItemDB.get_def(id)
	match p:
		"clueless":
			return Kit.pick(rng, ["found this cleaning out moms garage. dont know much about it. no holds", "was in the attic when we moved in. probably old?",
				"idk what it is but its heavy. cash only", "grandma had a lot of this stuff. great condition i think"])
		"savvy":
			return "%s. %s. Condition as pictured: %s. Price is firm-ish, serious buyers only. Pickup or meet in town." % [str(d.get("name", "")), str(d.get("maker", "")), ItemDB.condition_label(inst).to_lower()]
		"flaky":
			return Kit.pick(rng, ["works i think. message me", "pick up whenever. or not lol", "dm me", "no lowballs. or ok maybe lowballs"])
		"scammer":
			return "100%% authentic %s, perfect condition, from a private collection. Many people interested so first to send deposit gets it. Will not last!!" % str(d.get("name", ""))
		"sentimental":
			return Kit.pick(rng, ["This sat in my mother's front room for forty years. We're downsizing and I'd love it to go to someone who'll treasure it.",
				"Dad bought this the year I was born. It's time to let it go, but gently.", "Some wear, it was used and loved. I'll answer any questions."])
	return ""

# ------------------------------------------------------------------------------------------ chat
## A fresh chat state.
static func new_chat(l: Dictionary) -> Dictionary:
	return {"msgs": [], "ask": int(l.price), "agreed": 0, "status": "new", "mood": _mood0(str(l.persona)), "asked": {}, "offers": 0, "deposit": 0}

static func _mood0(p: String) -> int:
	# haggle_patience (office decor / perks) buys an extra round with every seller
	return int({"clueless": 4, "savvy": 3, "flaky": 3, "scammer": 6, "sentimental": 3}.get(p, 3)) + int(GameState.bonus("haggle_patience"))

## Lowest price the seller will accept.
static func floor_price(l: Dictionary) -> int:
	var p := float(l.price)
	var f: float = {"clueless": 0.6, "savvy": 0.88, "flaky": 0.72, "scammer": 0.5, "sentimental": 0.85}.get(str(l.persona), 0.8)
	if GameState.has_perk("silver_tongue"):
		f -= 0.05
	if GameState.has_perk("swapline_pro"):
		f -= 0.04
	return maxi(1, Kit.nice(p * f))

static func reply_available(l: Dictionary, rng: RandomNumberGenerator) -> String:
	match str(l.persona):
		"clueless":
			return Kit.pick(rng, ["yes still here", "yep! its available", "ya"])
		"savvy":
			return "Yes, still available. Happy to answer questions."
		"flaky":
			return Kit.pick(rng, ["ya", "yes", "think so"])
		"scammer":
			return "Yes but many people asking!! If you want it you need to send deposit today to hold it."
		"sentimental":
			return "Hello! Yes, it's still here. Thank you for your interest, dear."
	return "yes"

static func reply_damage(l: Dictionary, rng: RandomNumberGenerator) -> String:
	var inst: Dictionary = l.inst
	var c := int(inst.get("condition", 100))
	match str(l.persona):
		"clueless":
			return "idk looks fine to me? its old lol" if c < 60 else "no i dont think so"
		"savvy":
			return "Honest answer: %s. %s" % [ItemDB.condition_label(inst).to_lower(), "There's wear, priced accordingly." if c < 70 else "No chips or repairs I can find."]
		"flaky":
			return "should be ok"
		"scammer":
			return "Perfect condition!! Like new. Museum quality."
		"sentimental":
			if c < 60:
				return "I won't lie to you, it's had a hard life. There's some damage. I've priced it with that in mind."
			return "It's in lovely shape. A little dust, that's all."
	return "fine"

static func reply_photo(l: Dictionary, rng: RandomNumberGenerator) -> String:
	match str(l.persona):
		"scammer":
			return "Already posted pics. Send deposit and I can send more."
		"flaky":
			return "ok"
		"savvy":
			return "Sure, here's the base and a close-up."
		"sentimental":
			return "Of course! My grandson helped me with the phone."
	return "here"

## Seller's answer to an offer: {kind:"accept"|"counter"|"decline"|"block", price, text}
static func reply_offer(l: Dictionary, chat: Dictionary, offer: int, rng: RandomNumberGenerator) -> Dictionary:
	var ask := int(chat.ask)
	var fl := floor_price(l)
	var p := str(l.persona)
	chat.offers = int(chat.offers) + 1
	if offer >= ask:
		return {"kind": "accept", "price": offer, "text": "deal" if p != "sentimental" else "That's wonderful, thank you."}
	if offer >= fl:
		var t: String = {"clueless": "ok sure", "savvy": "Alright, that works. Deal.", "flaky": "fine", "scammer": "OK deal!! Send deposit to hold.",
			"sentimental": "I suppose that's fair. All right."}[p]
		return {"kind": "accept", "price": offer, "text": t}
	var insult := offer < fl * 0.62
	if insult:
		chat.mood = int(chat.mood) - (2 if p != "clueless" else 1)
		if int(chat.mood) <= 0:
			var bt: String = {"clueless": "nah forget it", "savvy": "We're too far apart. Good luck with your search.", "flaky": "lol no",
				"scammer": "ok whatever", "sentimental": "I'm sorry, I don't think this is the right home for it. Please don't message again."}[p]
			return {"kind": "block", "price": ask, "text": bt}
		var it: String = {"clueless": "lol thats low", "savvy": "That's well under what it's worth. I'm at $%d." % ask, "flaky": "no",
			"scammer": "Too low my friend. Many people want it.", "sentimental": "Oh. That's... that's quite low, for something that meant so much to us."}[p]
		return {"kind": "decline", "price": ask, "text": it}
	chat.mood = int(chat.mood) - 1
	var conc: float = {"clueless": 0.6, "savvy": 0.35, "flaky": 0.5, "scammer": 0.7, "sentimental": 0.4}.get(p, 0.4)
	var np := maxi(fl, Kit.nice(ask - (ask - offer) * conc))
	if np >= ask:
		np = maxi(fl, ask - Kit.step_for(ask))
	chat.ask = np
	if int(chat.mood) <= 0:
		return {"kind": "counter", "price": np, "text": {"clueless": "$%d final", "savvy": "$%d is my final number.", "flaky": "$%d final",
			"scammer": "$%d last price", "sentimental": "I really can't go below $%d."}[p] % np}
	var ct: String = {"clueless": "how about $%d", "savvy": "I could do $%d.", "flaky": "$%d?", "scammer": "Best I do is $%d", "sentimental": "Could we meet at $%d?"}[p]
	return {"kind": "counter", "price": np, "text": ct % np}

static func reply_agreed(l: Dictionary) -> String:
	match str(l.persona):
		"scammer":
			return "Great! To hold it you send $%d deposit through the app first. Then I give address." % deposit_for(l)
		"flaky":
			return "k. %s. come whenever" % str(l.place)
		"clueless":
			return "cool im at %s. text when ur here" % str(l.place)
		"savvy":
			return "Great. I'm at %s. Cash on pickup, and you're welcome to look it over first." % str(l.place)
		"sentimental":
			return "Lovely. I'm at %s. I'll put the kettle on." % str(l.place)
	return "ok"

static func deposit_for(l: Dictionary) -> int:
	return maxi(10, Kit.nice(float(l.price) * 0.4))

## Does a flaky seller drop the conversation after this message?
static func ghosts(l: Dictionary, chat: Dictionary, rng: RandomNumberGenerator) -> bool:
	if str(l.persona) != "flaky":
		return false
	return (chat.msgs as Array).size() > 3 and rng.randf() < 0.22

## Will the seller actually be there? (decided when you arrive)
static func shows_up(l: Dictionary, chat: Dictionary, rng: RandomNumberGenerator) -> bool:
	match str(l.persona):
		"scammer":
			return int(chat.deposit) == 0 and rng.randf() < 0.55
		"flaky":
			return rng.randf() < 0.6
	return true

# ------------------------------------------------------------------------------------------ pickup lines
const PICKUP_HELLO := {
	"clueless": ["oh hey! its right here. honestly glad to get it out of the garage", "smile"],
	"savvy": ["Right on time. Here it is. Take a good look, I don't do returns.", "neutral"],
	"flaky": ["oh. right. you're the swapline person. hang on.", "neutral"],
	"scammer": ["Yeah yeah, here it is. Real quick, I'm parked illegally.", "neutral"],
	"sentimental": ["You came! Here she is. I gave it a little dust for you.", "smile"],
}
const PICKUP_BYE := {
	"clueless": ["sweet. enjoy the old thing!", "smile"],
	"savvy": ["Pleasure doing business. Leave me a review.", "smile"],
	"flaky": ["cool. bye", "neutral"],
	"scammer": ["Pleasure. Gotta go.", "neutral"],
	"sentimental": ["Take good care of it, won't you? Oh, I'm being silly.", "worried"],
}

# ------------------------------------------------------------------------------------------ inspection
## The 4th thing you check depends on what the piece is.
const DETAIL_SPOT := {"furniture": "Joints", "glass_ceramics": "Rim", "clocks_tech": "Movement", "jewelry": "Clasp",
	"clothing": "Seams", "books_paper": "Binding", "toys": "Paint", "tools_signs": "Edges", "kitchenware": "Handle",
	"art": "Frame", "trinkets": "Edges"}

## Hotspots for the hands-on inspection at a pickup (decided once, when you start looking).
## Each: {key, label, at:Vector2 (0..1 inside the piece's visible art), min, verdict:"good"|"meh"|"bad"|"fake",
##        text, mark:"crack"|"chip"|"repair"|"loose"|"grime"|"fake"|"wrong"|"ok", cut:float (discount weight),
##        flip:bool (turn the piece over to see it), photo_hid:bool (the listing photo hid this)}
static func inspect_spots(l: Dictionary, rng: RandomNumberGenerator) -> Array:
	var inst: Dictionary = l.inst
	var d := ItemDB.get_def(str(inst.id))
	var c := int(inst.get("condition", 100))
	var dt := int(inst.get("dirt", 0))
	var maker := str(d.get("maker", ""))
	var era := str(d.get("era", ""))
	var cat := str(d.get("category", "trinkets"))
	var detail: String = DETAIL_SPOT.get(cat, "Edges")
	var blurry := float((l.photo as Dictionary).get("blur", 0.0)) > 0.3 or bool((l.photo as Dictionary).get("thumb", false))
	var out: Array = []
	# 1. surface
	var s1 := {"key": "surface", "label": "Surface", "at": Vector2(0.3, 0.3), "min": 2, "flip": false}
	if c < 55:
		s1.merge({"verdict": "bad", "mark": "crack", "cut": 0.22, "photo_hid": true,
			"text": "A hairline crack runs right across it.%s" % (" The blurry photo hid it." if blurry else "")})
	elif dt > 55:
		s1.merge({"verdict": "meh", "mark": "grime", "cut": 0.05, "photo_hid": false,
			"text": "Filthy, but it's dirt, not damage. It'll clean up."})
	else:
		s1.merge({"verdict": "good", "mark": "ok", "cut": 0.0, "photo_hid": false, "text": "Honest surface. Light, even wear."})
	out.append(s1)
	# 2. maker's mark (turn it over)
	var s2 := {"key": "mark", "label": "Maker's mark", "at": Vector2(0.55, 0.62), "min": 3, "flip": true}
	if bool(inst.get("misdescribed", false)):
		var listed := str(ItemDB.get_def(str(l.shown_id)).get("name", "what the listing said"))
		s2.merge({"verdict": "bad", "mark": "wrong", "cut": 0.4, "photo_hid": true,
			"text": "The mark says %s. This isn't the %s from the listing." % [maker if maker != "" else "something else entirely", listed]})
	elif not bool(inst.get("authentic", true)):
		var tells: Array = d.get("tells", [])
		var spotted := rng.randf() < 0.35 + 0.6 * Kit.eye_skill()
		if spotted:
			var t := str(tells[-1]).trim_suffix(".") if not tells.is_empty() else "the details are all wrong"
			s2.merge({"verdict": "fake", "mark": "fake", "cut": 0.55, "photo_hid": false,
				"text": "Printed on, not stamped. %s. It's a reproduction." % t})
			inst["repro_known"] = true
		else:
			s2.merge({"verdict": "good", "mark": "ok", "cut": 0.0, "photo_hid": false,
				"text": "There's a mark. %s, it says. Looks right to you." % (maker if maker != "" else "Hard to read")})
	else:
		s2.merge({"verdict": "good", "mark": "ok", "cut": 0.0, "photo_hid": false,
			"text": ("Clear mark, softened with age: %s. Right for %s." % [maker, era]) if maker != "" else "No mark, but the construction is right for %s." % era})
	out.append(s2)
	# 3. base / underside
	var s3 := {"key": "base", "label": "Base", "at": Vector2(0.5, 0.93), "min": 2, "flip": true}
	if c < 70 and c >= 55:
		s3.merge({"verdict": "bad", "mark": "repair", "cut": 0.12, "photo_hid": true, "text": "An old glued repair underneath. Somebody hid a break."})
	elif c < 55:
		s3.merge({"verdict": "bad", "mark": "chip", "cut": 0.1, "photo_hid": true, "text": "Chips and knocks all round the base."})
	else:
		s3.merge({"verdict": "good", "mark": "ok", "cut": 0.0, "photo_hid": false, "text": "Clean underneath. Old wear in all the right places."})
	out.append(s3)
	# 4. the category-specific detail
	var s4 := {"key": "detail", "label": detail, "at": Vector2(0.8, 0.36), "min": 2, "flip": false}
	if c < 42:
		var t4: String = {"Joints": "The joints are loose; it wobbles.", "Rim": "Two flea-bite chips on the rim.", "Movement": "The movement is seized. It won't run.",
			"Clasp": "The clasp is bent and won't hold.", "Seams": "Seams are splitting under the arms.", "Binding": "The binding is cracked; pages are loose.",
			"Paint": "Paint's flaking badly.", "Handle": "The handle has been reglued, crooked.", "Frame": "The frame corners have opened up."}.get(detail, "The edges are battered.")
		s4.merge({"verdict": "bad", "mark": "loose", "cut": 0.12, "photo_hid": true, "text": t4})
	else:
		s4.merge({"verdict": "good", "mark": "ok", "cut": 0.0, "photo_hid": false, "text": "%s look sound." % detail if detail.ends_with("s") else "%s is sound." % detail})
	out.append(s4)
	return out

## How the seller reacts when you find something: [line, expression]
static func react(persona: String, verdict: String) -> Array:
	var t := {
		"clueless": {"good": ["see? good stuff", "smile"], "meh": ["it's been in the garage, sorry", "worried"],
			"bad": ["oh. huh. never noticed that", "surprised"], "fake": ["wait, it's not real??", "surprised"]},
		"savvy": {"good": ["Told you. Honest piece.", "smile"], "meh": ["Nothing a damp cloth won't fix.", "neutral"],
			"bad": ["...That's fair. I missed that one.", "worried"], "fake": ["Huh. I'd have sworn it was right.", "surprised"]},
		"flaky": {"good": ["cool", "neutral"], "meh": ["it was like that when i got it", "neutral"],
			"bad": ["was it? idk", "worried"], "fake": ["whatever man", "annoyed"]},
		"scammer": {"good": ["See? Perfect. Museum quality.", "smile"], "meh": ["That's patina. Adds value.", "neutral"],
			"bad": ["That's normal for antique.", "annoyed"], "fake": ["Everybody's an expert today.", "annoyed"]},
		"sentimental": {"good": ["Mother took good care of it.", "smile"], "meh": ["Oh, I meant to dust it properly.", "worried"],
			"bad": ["Oh dear. I never turned it over.", "worried"], "fake": ["A copy? But she always said...", "surprised"]},
	}
	return (t.get(persona, t["savvy"]) as Dictionary).get(verdict, ["hm.", "neutral"])

## Ask for money off, citing what you found. Returns {price, text, expr, refused}.
static func discount(l: Dictionary, price: int, bad: Array) -> Dictionary:
	var p := str(l.persona)
	var w := 0.0
	var fake := false
	for s in bad:
		w += float(s.cut)
		if str(s.verdict) == "fake":
			fake = true
	w = minf(0.6, w)
	if fake and p == "scammer":
		return {"price": price, "text": "Price is price. Take it or leave it, I got places to be.", "expr": "annoyed", "refused": true}
	var k: float = {"clueless": 1.0, "savvy": 0.8, "flaky": 0.9, "scammer": 0.5, "sentimental": 1.0}.get(p, 0.8)
	if GameState.has_perk("silver_tongue"):
		k += 0.1
	var np := maxi(1, Kit.nice(price * (1.0 - w * k)))
	var lines := {
		"clueless": "oh wow ok. you know more than me. $%d?",
		"savvy": "You're right, that should've been in the listing. $%d and we're square.",
		"flaky": "ugh fine. $%d",
		"scammer": "Fine. $%d. Final. Last.",
		"sentimental": "Oh, I'm so sorry, I didn't know. Please, take it for $%d.",
	}
	return {"price": np, "text": str(lines.get(p, "$%d.")) % np, "expr": "worried" if p != "scammer" else "annoyed", "refused": false}
