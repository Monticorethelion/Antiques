extends RefCounted
## P6 Albright's Antiques: June's curated stock (restocked every 3 days), the back room, June's lines.

const Kit := preload("res://scenes/venues/thrift/p6_kit.gd")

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

static func cycle(day: int) -> int:
	return (day - 1) / 3

## {vitrine:[entry], wall:[...], case:[...], floor:[...], back:[...]}; entry = {key, display, inst, price}
static func stock(day: int) -> Dictionary:
	var cyc := cycle(day)
	var rng := RandomNumberGenerator.new()
	rng.seed = cyc * 4421 + 7
	var out := {}
	var used: Array = []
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
			var inst := ItemDB.roll_item("antique", rng, f)
			if inst.is_empty() and f.has("set_id"):
				f.erase("set_id")
				inst = ItemDB.roll_item("antique", rng, f)
			if inst.is_empty():
				continue
			used.append(inst.id)
			out[d].append({"key": "%s_%d_%d" % [d, cyc, i], "display": d, "inst": inst, "price": price_for(inst)})
	# the back room: set pieces and the good stuff June keeps for friends
	out["back"] = []
	# (the good stuff: scarce-or-better, at least $90 of catalogue value, in fine condition; never the dull filler
	# that's out front)
	for i in 4:
		var f := {"set_only": i < 2, "min_rarity": 3, "min_value": 90, "exclude": used.duplicate(), "quality_bias": 0.25, "no_story": true}
		if i == 3 and rng.randf() < 0.5:
			f = {"set_id": "larkspur", "allow_story": true, "exclude": used.duplicate(), "quality_bias": 0.2}
		var inst := ItemDB.roll_item("antique", rng, f)
		if inst.is_empty() or int(ItemDB.get_def(str(inst.id)).get("base_value", 0)) < 90:
			f.erase("set_only")
			inst = ItemDB.roll_item("antique", rng, f)
		if inst.is_empty():
			continue
		inst["authentic"] = true
		inst["condition"] = maxi(int(inst.condition), 84)
		inst["dirt"] = mini(int(inst.dirt), 12)
		used.append(inst.id)
		out.back.append({"key": "back_%d_%d" % [cyc, i], "display": "back", "inst": inst, "price": price_for(inst)})
	return out

static func price_for(inst: Dictionary) -> int:
	return maxi(20, Kit.nice(float(ItemDB.suggested_price(inst, "antique"))))

## June's flexibility. Returns the lowest she'll go as a fraction of her ticket.
static func floor_frac(rel: int) -> float:
	var f := 0.84 - minf(float(maxi(rel, 0)), 8.0) * 0.012
	if GameState.has_perk("silver_tongue"):
		f -= 0.05
	return f

static func patience() -> int:
	var p := 3
	if GameState.has_perk("silver_tongue"):
		p += 1
	if int(GameState.relationships.get("june", 0)) >= 5:
		p += 1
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
