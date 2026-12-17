extends RefCounted
## P6 Albright's Antiques: June's curated stock (rw5: turned over on Mondays, a top-up of the jewelry case,
## the parlour floor and the back room on Thursdays), the back room, June's lines.

const Kit := preload("res://scenes/venues/thrift/p6_kit.gd")
const LK := preload("res://autoload/larkspur.gd")

const DISPLAYS := ["vitrine", "wall", "case", "floor"]
const DISPLAY_NAMES := {"vitrine": "The Vitrine", "wall": "The Salon Wall", "case": "Jewelry Case", "floor": "Parlour Floor", "back": "The Back Room"}
const DISPLAY_MIN := {"vitrine": 5, "wall": 5, "case": 5, "floor": 5, "back": 10}
const BACKROOM_SPEND := 450
const BACKROOM_REL := 5

## The salon wall only hangs things that actually hang; its two low slots sit on the console under it.
const WALL_HANG := ["river_landscape", "oval_portrait", "needlework_sampler", "paint_by_number", "crestline_oil_sign",
	"dairy_enamel_sign", "stained_glass_panel", "schoolhouse_clock"]
const WALL_CONSOLE := ["bronze_heron", "duck_decoy", "mantel_clock", "railway_lantern", "rooster_weathervane"]

const PLAN := {
	"vitrine": [8, {"category": ["glass_ceramics", "trinkets", "toys", "kitchenware", "books_paper", "clocks_tech"], "size": ["s", "m"]}],
	"wall": [5, {"category": ["art", "tools_signs"], "size": ["m", "l"]}],
	"case": [6, {"category": ["jewelry", "clothing"], "size": ["s"]}],
	"floor": [3, {"category": ["furniture", "clocks_tech", "clothing", "art", "tools_signs"], "size": ["l", "m"]}],
}

const SHOWCASE_SETS := ["hollis_bluebird", "whirligig", "odette", "meadowlark", "merriweather"]

## rw5: June turns the shop over once a week, on Monday mornings with the Gazette (was every third day).
static func cycle(day: int) -> int:
	return (maxi(1, day) - 1) / 7

## rw5 round 2: on Thursdays June tops up mid-week: new pieces in the jewelry case and on the parlour
## floor (what was in those spots has sold), and a fresh look in the back room.
const TOPUP_WEEKDAY := 3
const TOPUP := {"case": 3, "floor": 1}

static func topped_up(day: int) -> bool:
	return (maxi(1, day) - 1) % 7 >= TOPUP_WEEKDAY

static func topup_today(day: int) -> bool:
	return (maxi(1, day) - 1) % 7 == TOPUP_WEEKDAY

## {vitrine:[entry], wall:[...], case:[...], floor:[...], back:[...]}; entry = {key, display, inst, price}
static func stock(day: int) -> Dictionary:
	var cyc := cycle(day)
	var rng := RandomNumberGenerator.new()
	rng.seed = cyc * 4421 + 7
	var out := {}
	var used: Array = []
	var find_id := june_find(cyc) if cycle(GameState.day) == cyc else ""
	for d in DISPLAYS:
		out[d] = []
		var n: int = PLAN[d][0]
		for i in n:
			var f: Dictionary = PLAN[d][1].duplicate()
			f["exclude"] = used.duplicate()
			f["no_story"] = true
			if d == "floor" and i == 0:
				f["category"] = "furniture"
			# the vitrine's lower-left compartment showcases a matched pair from one set
			if d == "vitrine" and (i == 4 or i == 5):
				f["set_id"] = SHOWCASE_SETS[cyc % SHOWCASE_SETS.size()]
			if d == "wall":
				f.erase("category")
				f.erase("size")
				f["ids"] = WALL_HANG if i < 3 else WALL_CONSOLE
			f["quality_bias"] = 0.08
			# June's finder service: one showcase compartment holds a piece missing from a set you've started
			if d == "vitrine" and i == 4 and find_id != "" and not used.has(find_id):
				f = {"ids": [find_id], "allow_story": true, "quality_bias": 0.15}
			var inst := ItemDB.roll_item("antique", rng, f)
			if inst.is_empty() and f.has("set_id"):
				f.erase("set_id")
				inst = ItemDB.roll_item("antique", rng, f)
			if inst.is_empty():
				continue
			used.append(inst.id)
			var is_find: bool = d == "vitrine" and i == 4 and str(inst.id) == find_id
			_certify(inst, rng, is_find)
			var e := {"key": "%s_%d_%d" % [d, cyc, i], "display": d, "inst": inst, "price": price_for(inst)}
			if is_find:
				e["find"] = true
			out[d].append(e)
	# the back room: set pieces and the good stuff June keeps for friends
	out["back"] = []
	# (the good stuff: scarce-or-better, at least $90 of catalogue value, in fine condition; never the dull filler
	# that's out front)
	for i in 4:
		var f := {"set_only": i < 2, "min_rarity": 3, "min_value": 90, "exclude": used.duplicate(), "quality_bias": 0.25, "no_story": true}
		if i == 3 and rng.randf() < 0.5:
			f = _larkspur_filter(used)
		var inst := ItemDB.roll_item("antique", rng, f)
		if inst.is_empty() or int(ItemDB.get_def(str(inst.id)).get("base_value", 0)) < 90:
			f.erase("set_only")
			inst = ItemDB.roll_item("antique", rng, f)
		if inst.is_empty():
			continue
		_back_room_piece(inst)
		_certify(inst, rng, false)
		used.append(inst.id)
		out.back.append({"key": "back_%d_%d" % [cyc, i], "display": "back", "inst": inst, "price": price_for(inst)})
	if topped_up(day):
		_topup(cyc, out, used)
	_june_holds(out)
	return out

## rw8: while the registry says June holds a genuine piece (a holder chain brought it to her), it's always
## on the back room's table, in the last place, at the registry's recovery price (lark_chains.gd), under
## a key of its own (so a copy bought from that place earlier in the week doesn't hide it).
static func _june_holds(out: Dictionary) -> void:
	var held := LK.june_piece()
	if held == "":
		return
	var back: Array = out.back
	for i in range(back.size() - 1, -1, -1):
		if LK.is_piece(str(back[i].inst.id)):
			back.remove_at(i)
	var r := RandomNumberGenerator.new()
	r.seed = hash(held) + int(LK.entry(held).get("since", 0)) * 13
	var inst := ItemDB.make_instance(held, "antique", r, 0.25)
	if inst.is_empty():
		return
	_back_room_piece(inst)
	inst["appraised"] = true
	inst["appraised_by"] = "june"
	var mv := float(ItemDB.market_value(inst))
	inst["est_low"] = Kit.nice(mv * 0.9)
	inst["est_high"] = maxi(int(inst.est_low) + 1, Kit.nice(mv * 1.15))
	var price := int(LK.chains().route(held).get("price", price_for(inst)))
	var e := {"key": "back_lk_%s_%d" % [held.trim_prefix("larkspur_"), int(LK.entry(held).get("since", 0))], "display": "back", "inst": inst, "price": price, "lark": true}
	if back.size() >= 4:
		back[3] = e
	else:
		back.append(e)

## Thursday's top-up (see TOPUP): fresh pieces take over a few spots in the case and on the floor (the
## pieces that stood there have sold), and the back room's last place gets another look (Larkspur odds
## as on Monday). Top-up keys carry a "t" after the cycle; the last number is still the display slot.
static func _topup(cyc: int, out: Dictionary, used: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = cyc * 6007 + 41
	for d in TOPUP:
		var n: int = PLAN[d][0]
		var spots: Array = []
		for i in n:
			spots.append(i)
		for i in range(n - 1, 0, -1):
			var j := rng.randi() % (i + 1)
			var t = spots[i]
			spots[i] = spots[j]
			spots[j] = t
		for k in int(TOPUP[d]):
			var si: int = spots[k]
			var f: Dictionary = PLAN[d][1].duplicate()
			f["exclude"] = used.duplicate()
			f["no_story"] = true
			f["quality_bias"] = 0.08
			var inst := ItemDB.roll_item("antique", rng, f)
			if inst.is_empty():
				continue
			used.append(inst.id)
			_certify(inst, rng, false)
			var e := {"key": "%s_%dt_%d" % [d, cyc, si], "display": d, "inst": inst, "price": price_for(inst), "topup": true}
			var at := -1
			for x in (out[d] as Array).size():
				if str(out[d][x].key).get_slice("_", 2) == str(si):
					at = x
			if at >= 0:
				out[d][at] = e
			else:
				out[d].append(e)
	# the back room: a fresh look at its last place
	var f2 := _larkspur_filter(used)
	if rng.randf() >= 0.5:
		f2 = {"min_rarity": 3, "min_value": 90, "exclude": used.duplicate(), "quality_bias": 0.25, "no_story": true}
	var inst2 := ItemDB.roll_item("antique", rng, f2)
	if inst2.is_empty() or int(ItemDB.get_def(str(inst2.id)).get("base_value", 0)) < 90:
		return
	_back_room_piece(inst2)
	_certify(inst2, rng, false)
	var be := {"key": "back_%dt_3" % cyc, "display": "back", "inst": inst2, "price": price_for(inst2), "topup": true}
	if (out.back as Array).size() >= 4:
		out.back[3] = be
	else:
		out.back.append(be)

## rw7: the back room's Larkspur place is registry-aware. June can only offer the genuine piece the
## registry says she holds (LK.june_piece(); steps 8/9 move pieces to her). Otherwise it's a later copy
## (ItemDB.roll_item never makes a genuine Larkspur piece), and June, who never sells a fake as real,
## tickets it as one: "LATER COPY", priced as what it is.
static func _larkspur_filter(used: Array) -> Dictionary:
	var held := LK.june_piece()
	if held != "":
		return {"ids": [held], "allow_story": true, "quality_bias": 0.25}
	return {"set_id": "larkspur", "allow_story": true, "exclude": used.duplicate(), "quality_bias": 0.2}

## A back-room piece in good order; a Larkspur roll is either the registry's genuine piece or June's
## honestly labelled later copy.
static func _back_room_piece(inst: Dictionary) -> void:
	inst["condition"] = maxi(int(inst.condition), 84)
	inst["dirt"] = mini(int(inst.dirt), 12)
	if LK.is_piece(str(inst.id)):
		if LK.june_piece() == str(inst.id):
			inst["authentic"] = true
			inst.erase("later_copy")
			inst["story"] = true
			inst["provenance"] = "June's ticket: 'Larkspur Pottery Works, 1927. The real one. I'd stake the shop on it. — J.A.'"
			LK.mark_from(inst, "june")   # she holds it: the registry's gate lets it in when you buy it
		else:
			LK.june_copy(inst)
		return
	inst["authentic"] = true

## Integration economy pass 2: June is the premium source. Her tickets sit near 0.65 of market (ItemDB's
## antique markup 1.15 x 0.56): she prices to move and to keep dealers coming back. Every piece is genuine,
## in good order and comes appraised with her provenance ticket, and a good haggle takes another 15-25%
## off, so a careful buyer lands about 1.6-2x on what they spend: the safe, big-ticket flip.
const TICKET_K := 0.56

## June's appraisal and provenance ticket: every piece leaves her shop certified genuine, with a tight
## estimate (she knows her stock) and a line of where it came from.
static func _certify(inst: Dictionary, rng: RandomNumberGenerator, is_find: bool) -> void:
	if bool(inst.get("later_copy", false)):
		# her later copies: appraised as what they are (a copy's worth), ticket already says so
		var cv := float(ItemDB.market_value(inst))
		inst["est_low"] = maxi(1, Kit.nice(cv * 0.9))
		inst["est_high"] = maxi(int(inst.est_low) + 1, Kit.nice(cv * 1.12))
		inst["appraised"] = true
		inst["appraised_by"] = "june"
		return
	inst["authentic"] = true
	inst["repro_known"] = false
	inst["condition"] = maxi(int(inst.get("condition", 100)), 70)
	var mv := float(ItemDB.market_value(inst))
	inst["est_low"] = maxi(1, Kit.nice(mv * 0.9))
	inst["est_high"] = maxi(int(inst.est_low) + 1, Kit.nice(mv * 1.12))
	inst["appraised"] = true
	inst["appraised_by"] = "june"
	if is_find:
		inst["provenance"] = "June kept it back for you: 'For your %s. I remembered you were collecting.'" % str(ItemDB.get_set(str(ItemDB.get_def(str(inst.id)).get("set_id", ""))).get("name", "set"))
	elif str(inst.get("provenance", "")) == "" or not str(inst.provenance).begins_with("June"):
		inst["provenance"] = str(PROVENANCE[rng.randi() % PROVENANCE.size()])

const PROVENANCE := [
	"June's ticket: 'Ex-Calloway collection. Appraised and guaranteed.'",
	"June's ticket: 'From the Whitcombe house sale, 1987. Genuine, signed for.'",
	"June's ticket: 'Bought from a dealer in the city, with a typed receipt. Guaranteed period.'",
	"June's ticket: 'From the old Main Street draper's, closed 1974. Appraised by me.'",
	"June's ticket: 'Consigned by a retired schoolteacher in Ashby. Authentic. — J.A.'",
	"June's ticket: 'Out of a Millbrook estate. I'd stake the shop on it.'",
]

## June's finder service, the store's exclusive: when you've started a set (own at least one genuine
## piece but not all), she sets aside a piece you're missing for the next restock. Larkspur stays the
## story's. Chosen once per weekly cycle (rw5) so the vitrine doesn't change under you. "" = nothing to find.
static func june_find(cyc: int) -> String:
	var key := "june_find_%d" % cyc
	if GameState.stats.has(key):
		return str(GameState.stats[key])
	var pick := ""
	var started: Array = []
	for it in GameState.inventory:
		var sid := str(ItemDB.get_def(str(it.get("id", ""))).get("set_id", ""))
		if sid != "" and sid != "larkspur" and bool(it.get("authentic", true)) and not started.has(sid):
			started.append(sid)
	started.sort()
	for sid in started:
		var prog := ItemDB.set_progress(sid)
		var miss: Array = prog.get("missing", [])
		if not bool(prog.get("complete", false)) and not miss.is_empty():
			pick = str(miss[cyc % miss.size()])
			break
	GameState.stats[key] = pick
	return pick
static func price_for(inst: Dictionary) -> int:
	if bool(inst.get("later_copy", false)) and bool(inst.get("repro_known", false)):
		# June prices her labelled copies as copies
		return maxi(20, Kit.nice(float(ItemDB.market_value(inst)) * float(ItemDB.source_profile("antique").markup) * TICKET_K))
	return maxi(20, Kit.nice(float(ItemDB.suggested_price(inst, "antique")) * TICKET_K))

## June's flexibility. Returns the lowest she'll go as a fraction of her ticket.
static func floor_frac(rel: int) -> float:
	# a fresh face can talk June down ~18%, an old friend ~25%
	var f := 0.82 - minf(float(maxi(rel, 0)), 8.0) * 0.009
	if GameState.has_perk("silver_tongue"):
		f -= 0.05
	return f

static func patience() -> int:
	var p := 3
	if GameState.has_perk("silver_tongue"):
		p += 1
	if int(GameState.relationships.get("june", 0)) >= 5:
		p += 1
	p += int(GameState.bonus("haggle_patience"))
	return p

# ------------------------------------------------------------------------------------------ lines
static func greet(rel: int, rng: RandomNumberGenerator) -> Array:
	var pools := [
		[["Welcome to Albright's. Please don't lean on the vitrine.", "neutral"], ["Browsing? Everything here has a story and a price. Both are firm.", "neutral"]],
		[["Ah. Rosalind's heir. Do come in.", "smile"], ["You again. Good. You look at things properly. Most people just look at the tags.", "smile"]],
		[["There you are! I put the kettle on when I saw your car.", "laugh"], ["My favourite young dealer. Don't tell the others. There are no others.", "laugh"]],
	]
	var tier := 0 if rel < 2 else (1 if rel < 6 else 2)
	var pool: Array = pools[tier]
	return pool[rng.randi() % pool.size()]

const ABOUT_CAT := {
	"furniture": "Look at the joinery. Hand-cut dovetails, not a staple in sight. They don't make them like that because nobody would pay for the hours.",
	"art": "I bought that from the artist's niece. She wanted it to go somewhere it would be looked at. I'm holding you to that.",
	"glass_ceramics": "Hold it up to the window. See how the glaze pools at the foot? That's a kiln that knew what it was doing.",
	"trinkets": "Small things carry the most history. People keep the little things when they lose everything else.",
	"jewelry": "That's real. I tested it myself, and I don't test things I don't believe in.",
	"clothing": "Somebody saved up for that. You can tell by how it was looked after.",
	"toys": "Every scratch on that is a Christmas morning. Price reflects the Christmases.",
	"books_paper": "Paper survives if people love it. That one was loved.",
	"clocks_tech": "It runs. I wound it myself this morning. It keeps better time than my nephew.",
	"kitchenware": "Fifty years of Sunday dinners. You can't fake that patina, though Lord knows people try.",
	"tools_signs": "Honest object. Made to be used, then kept because nobody could bear to throw it out.",
}
const SET_SEEN := [
	"That's from the %s. I had another piece through here two winters ago. A woman from Ashby bought it for her daughter's wedding.",
	"%s. If you're collecting, the full run is worth a great deal more than the pieces. I've only ever seen it complete once.",
	"Part of the %s. Rosalind used to keep a list of every piece she'd ever seen. I imagine you have it now.",
]
const LARKSPUR := [
	"Larkspur Pottery. The old works by the falls. They closed in '31 and the moulds went into the river, or so the story goes.",
	"Rosalind asked me about Larkspur every single visit. 'Any teapots, June?' Thirty years. I never had the heart to tell her I'd stopped looking.",
	"There's a cake stand I saw once, at an estate in Millbrook. Gilt line, iris pattern. Someone outbid me by five dollars. I still think about it.",
]

## rw7: about a later copy in her back room (she tickets them honestly).
const LARKSPUR_COPY := [
	"Later copy. See the mark? Printed, not pressed. Pretty enough on a dresser, and I price it as what it is.",
	"Gift-shop Larkspur, from when the town did souvenirs. Feel the weight: real Larkspur is light. I'd never call this the real thing.",
]

const H_OPEN := [["Well? Make me an offer. A sensible one, if you have it in you.", "neutral"], ["I'm listening. Choose your number carefully.", "thinking"]]
const H_COUNTER := [["No. But I like you, so: %s.", "thinking"], ["Hmph. I could come down to %s. That's me being generous.", "neutral"], ["%s. And I'm only saying that because it's a slow week.", "thinking"]]
const H_INSULT := [["I beg your pardon. This is not a yard sale.", "annoyed"], ["That's not an offer, that's an insult wearing a hat.", "annoyed"], ["Do I look like I price things in the dark?", "annoyed"]]
const H_ACCEPT := [["...Fine. You drive a hard bargain. Don't tell anyone.", "smile"], ["Done. And I want to see it in your booth, priced properly.", "laugh"], ["Very well. It's going to a good home, I suppose.", "smile"]]
const H_FINAL := [["My last word: %s. Take it or leave it, dear.", "annoyed"], ["We're done dancing. %s, or the door.", "annoyed"]]
const H_WALK := [["Suit yourself. It'll be here. Possibly.", "neutral"], ["Your loss, dear. Someone with taste will be along.", "annoyed"]]
const H_ADMIRE_OK := [["...It is rather lovely, isn't it? Fine. Keep talking.", "smile"], ["You noticed the glaze. Not everyone does. Go on.", "smile"]]
const H_ADMIRE_BAD := [["Flattery's free, dear. My stock isn't.", "thinking"], ["Save the poetry for your customers.", "neutral"]]
const H_FLAW_OK := [["...Yes, there's wear. It's old. So am I. I'll allow it.", "worried"], ["Hm. You've got eyes. I suppose I can be a little flexible.", "worried"]]
const H_FLAW_BAD := [["What flaw? Show me. ...No? Then don't waste my afternoon.", "annoyed"], ["That piece is perfect and you know it. Shame on you.", "annoyed"]]
const H_ROS_OK := [["Rosalind... She'd have paid full price and grumbled about it for a week. For her sake, then.", "worried"], ["Oh, low blow. She'd have liked that you said it. Fine.", "smile"]]
const H_ROS_BAD := [["Don't use her to get to me. I mean it.", "annoyed"]]
