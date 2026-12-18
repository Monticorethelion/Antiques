extends RefCounted
## Rework step 20: Hartwell's, the auction house in the city ("HW"), a late-game place. Not an autoload: a static
## helper over GameState.hartwells (saved). The venue is scenes/venues/hartwells/hartwells.gd (the bidding:
## hw_bid.gd, the catalogue: hw_catalogue.gd, the consignment desk: hw_consign.gd); the scenes are
## data/story/rw20_hartwells.vn; the auctioneer is Philippa "Pip" Hartwell (data/cast.json "pip", 59: third
## generation at the rostrum of Hartwell & Sons, Auctioneers, est. 1931; she knew Rosalind from the previews).
##
## Not Pellerin's: no padlocks and flashlights. A catalogue sale in a city saleroom, every other Thursday
## (SALE_WD, even weeks: days 67, 81, 95...; a Thursday that's a town day or the finale moves to the Friday),
## sale days only. The doors open for viewing at DOORS (12:30), the sale starts at SALE_AT (2 PM). TRAVEL there,
## RETURN home: a Hartwell's Thursday costs the lunch rush and the afternoon (Dot can mind the booth). The
## morning's buying and the after-work rush are still yours.
##
## Opens: the morning Hartwell's catalogue comes to the Nest, still addressed to Rosalind (intro_due(): from
## FIRST_DAY, the morning after Vivian's truce, the Nest at least Talked about; a quiet morning, CH.story_day();
## continue mode any later morning; at once, whatever the day or tier, if a Larkspur piece is bound for the
## room). Then a pin on the hub map, at the edge where the river road leaves for the city.
##
## Buying (catalogue(), lots()): six lots a sale, seeded by the save and the sale day: two star lots
## (rarity 5, STAR: pieces only Hartwell's has, $1,800-$3,600 as catalogued), three fine pieces (rarity 3-5 from
## the town's own trade), one complete set (SET_LOTS), plus your consignments and a Larkspur piece when the chain
## has brought one here (below). Every lot has the house's estimate (lo-hi). The house stands behind its
## catalogue (its specialists vet every lot: never a copy), but an estimate is an opinion: a lot's `bias` makes
## some conservative and some hopeful. Viewing a lot (VIEW_MIN, before the sale) gives your own read of it
## (read()) and its condition report. Rival bidders (BIDDERS: the telephone, the book of commission bids, Mr.
## Varga, Mrs. Kaur, Vivian on her city days, the man in the Panama hat after the finale) bid to what they make
## of it (their basis leans on the estimate). You mark lots to bid on; the others sell without you. What you
## win costs the hammer plus the buyer's premium (PREMIUM); it comes home "from Hartwell's" (hw_from) and the
## house won't take it back to sell for FRESH_DAYS ("fresh to the market").
##
## Selling (consign()): at the desk on a sale day, up to CONSIGN_MAX pieces for the NEXT sale. The specialists
## look first: a copy is found out there (a known copy, back to you, and the specialist's fee COPY_FEE of its
## estimate as if real: the trip and the fee make it a dear way to learn). The house's estimate comes from what
## the piece is really worth (documented pieces from the Historical Society carry their papers: the bidders
## lean in, PAPERS). Your reserve is none, 80% of the low estimate or the low estimate (house rules: never
## above it). At the sale the lot goes to the best bid at or over the reserve: you get the hammer less the
## seller's commission (COMMISSION). Under the reserve it's bought in: back in your stockroom and the
## bought-in fee (BOUGHT_IN of the reserve). You never bid on your own lots (no shill bids: the house rule and
## the bid view's). Settled at the sale if you're in the room, else that night (night()).
##
## Larkspur (step 8's chains, lark_chains.gd KINDS "hartwells"): the city buyer, and the man in the Panama hat
## after the finale, consign a piece here (next_of; only once the room is open to you, so the hop never lands
## before Vivian's truce). It's a lot at the first sale CATALOGUE_DAYS on (lark_sale()); Pip writes to the Nest
## (she promised Rosalind). At the sale it's yours for the bidding: never more than the chain's price all in
## (lark_terms(): rival or reserve set under it, premium included). Not won, it goes to Vivian (her table: the
## chain's catch-all; she's in the room, or, partners after the truce, she stands aside and buys it from the
## house after the sale) the morning after: never lost.
## No reputation, no Mall Standing and no friendship warmth here: what you win is what you take home.
## Old saves: no `hartwells` -> {} (nothing opened yet; the catalogue comes the next due morning).
##   HW.unlocked(); HW.intro_due(); HW.sale_on(d); HW.next_sale(); HW.enter_reason(); HW.catalogue(d);
##   HW.view(n); HW.mark(n); HW.resolve(lot); HW.win(lot, hammer); HW.consign(inst, k); HW.settle(d); HW.night()

const LK := preload("res://autoload/larkspur.gd")
const MS := preload("res://autoload/mall_standing.gd")
const CH := preload("res://autoload/chapters.gd")

const KEY := "hartwells"
const SCRIPT := "rw20_hartwells"
const BG := "hartwells_saleroom"
const HOST := "pip"
## The morning after Vivian's truce (w9_vivian_truce, day 58): nothing in the room can get ahead of what she
## tells you there.
const FIRST_DAY := 59
const MIN_TIER := 1
const INTRO_BY := 660
## Every other Thursday (GameState.weekday_index: 0 = Monday), even weeks.
const SALE_WD := 3
const TRAVEL := 90
const RETURN := 60
const DOORS := 750
const SALE_AT := 840
## The desk stays open after the sale until half past four.
const DESK_CLOSE := 990
const VIEW_MIN := 15
const DESK_MIN := 30
## Each lot under the hammer, on the clock.
const LOT_MIN := 5
const PREMIUM := 0.2
const COMMISSION := 0.15
const BOUGHT_IN := 0.05
const BOUGHT_IN_MIN := 20
const COPY_FEE := 0.15
const COPY_FEE_MIN := 40
const CONSIGN_MAX := 3
## Worth (as the real thing) under this, and Pip sends you back to the Nest with it.
const CONSIGN_FLOOR := 150
## Reserve choices: a share of the low estimate (never above it).
const RESERVES := [0.0, 0.8, 1.0]
## A lot bought here isn't taken back to sell for this many days.
const FRESH_DAYS := 28
## Fresh to the market: a piece out of a small town's attics, that the city's collectors have never seen, draws
## more than one that's been round the salerooms. Your consignments carry it; never a piece bought here.
const FRESH_MARKET := 1.12
## A Larkspur piece consigned on day d is a lot at the first sale at least this many days later.
const CATALOGUE_DAYS := 4
## Documented at the Historical Society: the bidders' appetite.
const PAPERS := 1.1
## Bidders' basis: this much of the house's estimate, the rest what the lot is really worth.
const EST_LEAN := 0.6
## How far each bidder goes, as a share of their basis (dealers leave themselves a margin; a collector on
## something they like can run past what it's worth): seeded per lot and bidder.
const BID_LO := 0.62
const BID_HI := 1.02

## Lots only Hartwell's has (loot: false in data/items.json): the star lots.
const STAR := ["bellweather_regulator", "calloway_falls_oil", "dragonfly_lamp", "pemberton_sideboard", "vale_tea_service", "carousel_horse"]
## Fine lots: the better pieces of the town's own trade.
const FINE := ["mahogany_secretary", "bronze_heron", "rooster_weathervane", "stained_glass_panel", "river_landscape",
	"cobbler_boot_sign", "marguerite_necklace", "oval_portrait", "parlor_violin", "piecrust_table", "club_armchair",
	"duck_decoy", "crestline_oil_sign"]
## Complete sets, sold as one lot.
const SET_LOTS := ["whirligig", "marguerite", "odette"]

## The room. style/jump/bluff/tells as the storage auction's rivals (bid_view.gd reads them); budget is the most
## they'll go on one lot; likes: categories they lean in for.
const BIDDERS := {
	"phone": {"name": "A telephone bidder", "short": "Phone", "paddle": 0, "style": "steady", "bluff": 0.0, "jump": 0.1,
		"tell_near": "The clerk covers the mouthpiece and waits", "tell_bluff": "", "likes": [], "budget": 9000,
		"icon": "speech", "color": "#2f6f73", "who": "on the line from out of town"},
	"book": {"name": "The book", "short": "The book", "paddle": 0, "style": "steady", "bluff": 0.0, "jump": 0.0,
		"tell_near": "Pip glances down at the book", "tell_bluff": "", "likes": [], "budget": 99999,
		"icon": "note", "color": "#6b4a6e", "who": "bids left with the house"},
	"varga": {"name": "Mr. Varga", "short": "Varga", "paddle": 214, "style": "aggressive", "bluff": 0.4, "jump": 0.5,
		"tell_near": "Varga taps his catalogue against his knee", "tell_bluff": "Varga yawns, very loudly",
		"likes": ["furniture", "clocks_tech", "tools_signs"], "budget": 7000, "icon": "tag", "color": "#5f7f9e",
		"who": "a furniture dealer, the coast"},
	"kaur": {"name": "Mrs. Kaur", "short": "Mrs. Kaur", "paddle": 88, "style": "sniper", "bluff": 0.2, "jump": 0.15,
		"tell_near": "Mrs. Kaur closes her catalogue on one finger", "tell_bluff": "Mrs. Kaur studies the ceiling",
		"likes": ["art", "jewelry", "trinkets", "toys", "glass_ceramics"], "budget": 5000, "icon": "eye", "color": "#5d8a6a",
		"who": "a collector, front row, every sale"},
	"vivian": {"name": "Vivian Thorne", "short": "Vivian", "paddle": 19, "style": "poised", "bluff": 0.35, "jump": 0.3,
		"tell_near": "Vivian twists a pearl earring", "tell_bluff": "Vivian smiles, slow and sure",
		"likes": ["art", "furniture", "glass_ceramics"], "budget": 6000, "icon": "people", "art": "res://art/characters/vivian/%s.svg", "color": "#a3383a", "cast": true,
		"who": "Thorne Fine Antiques, up for the day"},
	"panama": {"name": "The man in the Panama hat", "short": "Panama", "paddle": 31, "style": "poised", "bluff": 0.3, "jump": 0.4,
		"tell_near": "The Panama hat lowers his phone mid-sentence", "tell_bluff": "The Panama hat fans himself with the catalogue",
		"likes": ["art", "glass_ceramics", "furniture"], "budget": 12000, "icon": "people", "art": "res://scenes/hub/art/panama_%s.svg", "color": "#b8913a",
		"who": "a city dealer; he buys for clients"},
}

# =============================================================================================
# State
# =============================================================================================
## GameState.hartwells: {v, open (the day the room opened to you), intro (the day the catalogue scene played),
## toured, visits, cons: [{inst, sale, d, lo, hi, reserve, k}], back: [lines], sales: {"<day>": {done, won:[n],
## viewed:[n], marks:[n], results:[{n, line}]}}, told: {"<sale>": true} (catalogue news), bought (lots won),
## sold (consignments sold), net (what they brought), fees}
static func data() -> Dictionary:
	var d = GameState.hartwells
	if typeof(d) != TYPE_DICTIONARY:
		d = {}
		GameState.hartwells = d
	if not d.has("v"):
		d["v"] = 1
	for k in ["sales", "told"]:
		if not d.has(k) or typeof(d[k]) != TYPE_DICTIONARY:
			d[k] = {}
	for k in ["cons", "news"]:
		if not d.has(k) or typeof(d[k]) != TYPE_ARRAY:
			d[k] = []
	for k in ["visits", "bought", "sold", "net", "fees", "spent"]:
		if not d.has(k):
			d[k] = 0
	return d

## A loaded save's consigned pieces come back through JSON: their floats (quality) as the inventory's are.
static func on_load() -> void:
	if typeof(GameState.hartwells) != TYPE_DICTIONARY:
		GameState.hartwells = {}
	for c in data().cons:
		if typeof(c) == TYPE_DICTIONARY and c.get("inst") is Dictionary:
			GameState._fix_inst(c.inst)

static func unlocked() -> bool:
	return typeof(GameState.hartwells) == TYPE_DICTIONARY and int(GameState.hartwells.get("open", 0)) > 0

static func intro_seen() -> bool:
	return typeof(GameState.hartwells) == TYPE_DICTIONARY and int(GameState.hartwells.get("intro", 0)) > 0

static func open_now() -> void:
	if not unlocked():
		data()["open"] = GameState.day

static func _f() -> Dictionary:
	return GameState.flags

static func playing_on() -> bool:
	return not bool(_f().get("season_over", false)) or bool(_f().get("free_play", false))

## A Larkspur piece is with the house (or headed here): the catalogue comes whatever the day or the tier.
static func lark_owed() -> bool:
	for id in LK.PIECES:
		if LK.state(id) == "elsewhere" and (LK.holder(id) == KEY or str(LK.entry(id).get("next", "")) == KEY):
			return true
	return false

## The morning Hartwell's catalogue comes to the Nest: from FIRST_DAY, the Nest at least Talked about (or a
## Larkspur piece bound for the room), a quiet morning (not a story or town day), before eleven.
static func intro_due() -> bool:
	if intro_seen() or GameState.flag("game_over") or not playing_on():
		return false
	if GameState.minutes_left_today() < 120 or GameState.minute > INTRO_BY:
		return false
	if CH.story_day() != "":
		return false
	if lark_owed():
		return true
	return GameState.day >= FIRST_DAY and MS.tier() >= MIN_TIER

## The hub's morning scene (hub.gd's morning flow; one big moment a morning): a title card, Dot at the Nest
## with the catalogue (rw20_hartwells.vn "intro"), the pin on the map, a toast.
static func present_intro() -> void:
	_f()["hw_lark_note"] = 1 if lark_owed() else 0
	_f()["hw_first_sale"] = next_sale()
	await Flourish.play("Hartwell's", "%s  ·  a catalogue for Rosalind" % Palette.weekday(GameState.day), 1.2)
	await VN.play(SCRIPT, "intro")
	open_now()
	data()["intro"] = GameState.day
	Toast.show_toast("Hartwell's is on your map: a sale every other Thursday, %s next." % day_text(next_sale()), "good", "home", 5.0, "hw_open")
	if GameState.autosave_enabled:
		GameState.autosave("hartwells_open")

## VN hook: call hartwells open
static func hook(args: Array) -> void:
	if args.is_empty():
		return
	match str(args[0]):
		"open":
			open_now()
			data()["intro"] = maxi(int(data().get("intro", 0)), GameState.day)

# =============================================================================================
# The calendar
# =============================================================================================
static func week_of(d: int) -> int:
	return (d - 1) / 7 + 1

## A Thursday the town has other plans for (a town day, the finale's two days): the sale moves to Friday.
static func _blocked(d: int) -> bool:
	if MS.event_on(d) != "":
		return true
	return not bool(_f().get("free_play", false)) and d >= 83 and d <= 84

static func sale_on(d := -1) -> bool:
	if d < 0:
		d = GameState.day
	if d < 1:
		return false
	var wd := GameState.weekday_index(d)
	if wd == SALE_WD and week_of(d) % 2 == 0:
		return not _blocked(d)
	if wd == SALE_WD + 1 and week_of(d) % 2 == 0 and _blocked(d - 1):
		return not _blocked(d)
	return false

## The first sale day on or after `from` (default today).
static func next_sale(from := -1) -> int:
	if from < 0:
		from = GameState.day
	for i in range(0, 30):
		if sale_on(from + i):
			return from + i
	return from + 14

## The next sale you could still make today (today if it's a sale day and you'd be there by two).
static func next_trip(arrive := -1) -> int:
	if arrive < 0:
		arrive = GameState.minute + TRAVEL
	if sale_on() and arrive <= SALE_AT and not sale_done():
		return GameState.day
	return next_sale(GameState.day + 1)

## The sale a consignment made today goes into (the next one, never today's).
static func consign_sale(d := -1) -> int:
	if d < 0:
		d = GameState.day
	return next_sale(d + 1)

## The sale a Larkspur piece consigned on day `since` is lotted for.
static func lark_sale(since: int) -> int:
	return next_sale(since + CATALOGUE_DAYS)

static func day_text(d: int) -> String:
	if d == GameState.day:
		return "today"
	if d == GameState.day + 1:
		return "tomorrow"
	if d - GameState.day < 7:
		return Palette.weekday(d)
	return "%s (day %d)" % [Palette.weekday(d), d]

static func hours_text() -> String:
	return "A sale every other Thursday: viewing from 12:30, the sale at 2"

static func sale(d := -1) -> Dictionary:
	if d < 0:
		d = GameState.day
	var k := str(d)
	if not data().sales.has(k) or typeof(data().sales[k]) != TYPE_DICTIONARY:
		data().sales[k] = {}
	var s: Dictionary = data().sales[k]
	for a in ["won", "viewed", "marks", "results"]:
		if not s.has(a) or typeof(s[a]) != TYPE_ARRAY:
			s[a] = []
	return s

static func sale_done(d := -1) -> bool:
	if d < 0:
		d = GameState.day
	return typeof(data().sales.get(str(d), null)) == TYPE_DICTIONARY and bool(data().sales[str(d)].get("done", false))

## Why you can't go in now ("" = you can): "locked" (not open to you yet), "night", "day" (no sale today),
## "late" (you'd get there after two: the room's doors close at the first lot), "done" (you sat through it).
## arrive: when you'd get there.
static func enter_reason(arrive := -1) -> String:
	if not unlocked():
		return "locked"
	if GameState.minutes_left_today() <= 0:
		return "night"
	if not sale_on():
		return "day"
	if sale_done():
		return "done"
	if arrive < 0:
		arrive = GameState.minute + TRAVEL
	if arrive > SALE_AT:
		return "late"
	return ""

# =============================================================================================
# The catalogue
# =============================================================================================
static func _rng(salt: String) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = absi(("hw|%s|%s" % [str(GameState.stats.get("run_id", "")), salt]).hash())
	return r

static func _nice(v: float) -> int:
	if v < 100.0:
		return int(maxf(5.0, round(v / 5.0) * 5.0))
	if v < 1000.0:
		return int(round(v / 10.0) * 10.0)
	return int(round(v / 50.0) * 50.0)

## The room's increments (dearer lots climb faster than Gus's units).
static func increment(bid: int) -> int:
	if bid < 200:
		return 10
	if bid < 500:
		return 25
	if bid < 1000:
		return 50
	if bid < 2000:
		return 100
	if bid < 5000:
		return 200
	return 250

static func _name(id: String) -> String:
	return str(ItemDB.get_def(id).get("name", id))

## A saleroom piece: clean, sound, genuine (the house vouches for every lot).
static func _lot_inst(id: String, r: RandomNumberGenerator, uid: String) -> Dictionary:
	# (make_instance draws a uid from the game's counter: put it back, so looking at a catalogue changes nothing)
	var keep: int = GameState._uid_counter
	var inst := ItemDB.make_instance(id, "antique", r, 0.3)
	GameState._uid_counter = keep
	if inst.is_empty():
		return {}
	inst["uid"] = uid
	inst["authentic"] = true
	inst["repro_known"] = false
	inst["dirt"] = r.randi_range(0, 10)
	inst["condition"] = clampi(maxi(int(inst.condition), 70 + r.randi_range(0, 22)), 0, 100)
	return inst

## The lots of the sale on day d (deterministic per save and sale; a Larkspur lot and your consignments added
## from the live state, after the house's lots, so the house's numbers never move). Each: {n, kind: "star" |
## "fine" | "set" | "lark" | "yours", id, insts:[...], name, cat, lo, hi, worth (what it's really worth), bias,
## reserve, sale, bidders:[ids], note (the catalogue line)}.
static func catalogue(d := -1) -> Array:
	if d < 0:
		d = GameState.day
	if sale_done(d) and sale(d).get("lots") is Array and not (sale(d).lots as Array).is_empty():
		return (sale(d).lots as Array).duplicate(true)
	var out: Array = house_lots(d)
	for id in lark_lots(d):
		out.append(lark_lot(id, out.size() + 1, d))
	for c in data().cons:
		if typeof(c) == TYPE_DICTIONARY and int(c.get("sale", 0)) == d:
			out.append(_your_lot(c, out.size() + 1))
	return out

static var _cache: Dictionary = {}

## The house's own lots for day d (cached: the same every time you look).
static func house_lots(d: int) -> Array:
	var key := "%s|%d|%s" % [str(GameState.stats.get("run_id", "")), d, str(panama_in(d))]
	if not _cache.has(key):
		if _cache.size() > 24:
			_cache.clear()
		_cache[key] = _make_house_lots(d)
	return (_cache[key] as Array).duplicate(true)

static func _make_house_lots(d: int) -> Array:
	var r := _rng("cat|%d" % d)
	var out: Array = []
	var pool: Array = STAR.duplicate()
	_shuffle(pool, r)
	var picks: Array = [["star", pool[0]], ["star", pool[1]]]
	var fine: Array = []
	for id in FINE:
		var df := ItemDB.get_def(id)
		if not df.is_empty() and df.get("loot", true) != false:
			fine.append(id)
	_shuffle(fine, r)
	for i in 3:
		picks.insert(1 + i, ["fine", fine[i]])
	var sets: Array = SET_LOTS.duplicate()
	var set_id: String = sets[(week_of(d) / 2 + r.randi_range(0, 2)) % sets.size()]
	picks.insert(3, ["set", set_id])
	for p in picks:
		var lot := _house_lot(out.size() + 1, str(p[0]), str(p[1]), d, r)
		if not lot.is_empty():
			out.append(lot)
	return out

static func _shuffle(a: Array, r: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := r.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t

static func _house_lot(n: int, kind: String, id: String, d: int, r: RandomNumberGenerator) -> Dictionary:
	var insts: Array = []
	var name := ""
	var cat := ""
	var worth := 0
	if kind == "set":
		var sd: Dictionary = ItemDB.get_set(id)
		var pieces: Array = sd.get("pieces", [])
		var sum := 0
		for i in pieces.size():
			var it := _lot_inst(str(pieces[i]), r, "hw%d_%d_%d" % [d, n, i])
			if it.is_empty():
				continue
			insts.append(it)
			sum += ItemDB.market_value(it)
		if insts.is_empty():
			return {}
		worth = int(round(sum * float(sd.get("multiplier", 1.5))))
		name = "%s, complete" % str(sd.get("name", id))
		cat = str(ItemDB.get_def(str(pieces[0])).get("category", ""))
	else:
		var it := _lot_inst(id, r, "hw%d_%d" % [d, n])
		if it.is_empty():
			return {}
		insts.append(it)
		worth = ItemDB.market_value(it)
		name = _name(id)
		cat = str(ItemDB.get_def(id).get("category", ""))
	# the house's estimate: an opinion (bias), conservative on some lots, hopeful on others
	var bias := r.randf_range(0.72, 1.2)
	var mid := worth * bias
	var lo := _nice(mid * 0.85)
	var hi := _nice(mid * 1.18)
	var lot := {"n": n, "kind": kind, "id": id, "insts": insts, "name": name, "cat": cat, "lo": lo, "hi": hi, "worth": worth,
		"bias": snappedf(bias, 0.01), "reserve": _nice(lo * 0.8), "sale": d, "note": _note(kind, id, insts)}
	lot["bidders"] = _pick_bidders(lot, r)
	return lot

## Who's after a lot: two or three of the room (Vivian on her city days, on what she likes; the Panama hat
## after the finale, on the big lots).
static func _pick_bidders(lot: Dictionary, r: RandomNumberGenerator) -> Array:
	var pool: Array = ["phone", "book", "varga", "kaur"]
	_shuffle(pool, r)
	var out: Array = pool.slice(0, 2 + (1 if r.randf() < 0.5 else 0))
	var cat := str(lot.get("cat", ""))
	var roll := r.randf()
	if vivian_in(int(lot.sale)) and (BIDDERS.vivian.likes as Array).has(cat) and roll < 0.7:
		out.append("vivian")
	if panama_in(int(lot.sale)) and int(lot.get("hi", 0)) >= 1200:
		out.append("panama")
	return out

## Vivian's city days ("twice a month to the city", rw16): every other sale.
static func vivian_in(d: int) -> bool:
	return week_of(d) % 4 == 2

## The man in the Panama hat comes after the finale (the city dealer who bid on Unit 31C).
static func panama_in(_d := -1) -> bool:
	return bool(_f().get("finale_done", false))

static func _note(kind: String, id: String, insts: Array) -> String:
	var df := ItemDB.get_def(id)
	match kind:
		"set":
			return "Sold as one lot: %d pieces, all present and correct." % insts.size()
		"star":
			return str(df.get("flavour", ""))
	return "%s, %s. %s" % [str(df.get("maker", "Maker unknown")), str(df.get("era", "")), str(df.get("flavour", ""))]

## What the lot is really worth to you (the house's estimate is an opinion).
static func worth(lot: Dictionary) -> int:
	return int(lot.get("worth", 0))

## Your read of a lot you've viewed: a range around what it's worth, narrower with a better eye.
static func read(lot: Dictionary) -> Dictionary:
	var w := float(worth(lot))
	var sk := clampf(GameState.appraisal_skill(), 0.0, 1.0)
	var spread := 0.24 - 0.16 * sk
	var r := _rng("read|%d|%d" % [int(lot.get("sale", 0)), int(lot.get("n", 0))])
	var c := w * (1.0 + r.randf_range(-spread, spread) * 0.5)
	return {"lo": _nice(c * (1.0 - spread)), "hi": _nice(c * (1.0 + spread))}

## The condition report you read at the viewing.
static func condition_line(lot: Dictionary) -> String:
	var insts: Array = lot.get("insts", [])
	if insts.is_empty():
		return ""
	var worst := 100
	for it in insts:
		worst = mini(worst, int(it.get("condition", 100)))
	var b := float(lot.get("bias", 1.0))
	var t := "Sound and clean." if worst >= 88 else ("Light wear, honestly come by." if worst >= 78 else "Old repairs, well done; some wear.")
	if b < 0.9:
		t += " Catalogued cautiously: better than the photograph."
	elif b > 1.1:
		t += " The photograph flatters it."
	return t

static func view(lot: Dictionary, spend_time := true) -> void:
	var s := sale(int(lot.get("sale", GameState.day)))
	if not (s.viewed as Array).has(int(lot.n)):
		s.viewed.append(int(lot.n))
		if spend_time:
			GameState.advance_time(VIEW_MIN)

static func viewed(lot: Dictionary) -> bool:
	return (sale(int(lot.get("sale", GameState.day))).viewed as Array).has(int(lot.n))

static func mark(lot: Dictionary, on := true) -> void:
	# no bids on your own lot (house rules: no shill bidding)
	if on and str(lot.get("kind", "")) == "yours":
		return
	var s := sale(int(lot.get("sale", GameState.day)))
	var m: Array = s.marks
	if on and not m.has(int(lot.n)):
		m.append(int(lot.n))
	elif not on:
		m.erase(int(lot.n))

static func marked(lot: Dictionary) -> bool:
	return (sale(int(lot.get("sale", GameState.day))).marks as Array).has(int(lot.n))

## What winning at `hammer` costs you all in (the buyer's premium on top).
static func total_for(hammer: int) -> int:
	return hammer + premium(hammer)

static func premium(hammer: int) -> int:
	return int(round(hammer * PREMIUM))

## The biggest hammer you could pay for with what's in your pocket.
static func max_hammer(money := -1) -> int:
	if money < 0:
		money = GameState.money
	return int(floor(money / (1.0 + PREMIUM)))

# =============================================================================================
# The room: who bids, how far
# =============================================================================================
## Each bidder's limit for a lot: {id: max}. Seeded per lot, so the same lot plays the same way.
static func limits(lot: Dictionary) -> Dictionary:
	var out := {}
	if str(lot.get("kind", "")) == "lark":
		var t := lark_terms(str(lot.id))
		out[str(t.rival)] = int(t.rival_max)
		return out
	# (your own lots by the piece, not the lot number: the number can change as lots join the catalogue)
	var key := str(lot.get("uid", "")) if str(lot.get("kind", "")) == "yours" else str(int(lot.get("n", 0)))
	var r := _rng("lim|%d|%s|%s" % [int(lot.get("sale", 0)), key, str(lot.get("id", ""))])
	var lo := float(lot.get("lo", 0))
	var hi := float(lot.get("hi", 0))
	var est := (lo + hi) * 0.5
	var basis := lerpf(float(worth(lot)), est, EST_LEAN)
	if bool(lot.get("papers", false)):
		basis *= PAPERS
	if bool(lot.get("fresh", false)):
		basis *= FRESH_MARKET
	for id in lot.get("bidders", []):
		var bd: Dictionary = BIDDERS.get(str(id), {})
		if bd.is_empty():
			continue
		var m := basis * r.randf_range(BID_LO, BID_HI)
		if (bd.get("likes", []) as Array).has(str(lot.get("cat", ""))):
			m *= 1.1
		if str(id) == "book":
			m = lo * r.randf_range(0.85, 1.05)
		out[str(id)] = mini(_nice(m), int(bd.budget))
	return out

## How a lot sells without you: the top bidder, at one step over the next best (the reserve at least).
## Returns {winner ("" = bought in), hammer}.
static func resolve(lot: Dictionary) -> Dictionary:
	var lim := limits(lot)
	var ids: Array = lim.keys()
	ids.sort_custom(func(a, b): return int(lim[a]) > int(lim[b]))
	var reserve := int(lot.get("reserve", 0))
	if ids.is_empty() or int(lim[ids[0]]) < reserve:
		return {"winner": "", "hammer": 0}
	var top := int(lim[ids[0]])
	var second := int(lim[ids[1]]) if ids.size() > 1 else 0
	var h := mini(top, maxi(reserve, second + increment(second)))
	return {"winner": str(ids[0]), "hammer": h}

## The room's bidding with you in it, played out at once (tests, the economy sim, and the bid view's check):
## you go to `my_max` hammer (never past what you can pay, premium in). {winner, hammer}: "you" | a bidder |
## "" (bought in, under the reserve).
static func bid_auto(lot: Dictionary, my_max: int) -> Dictionary:
	if str(lot.get("kind", "")) == "yours":
		return resolve(lot)
	my_max = mini(my_max, max_hammer())
	var lim := limits(lot)
	var ids: Array = lim.keys()
	ids.sort_custom(func(a, b): return int(lim[a]) > int(lim[b]))
	var top := int(lim[ids[0]]) if not ids.is_empty() else 0
	var reserve := int(lot.get("reserve", 0))
	if my_max > top and my_max >= reserve:
		return {"winner": "you", "hammer": mini(my_max, maxi(reserve, top + increment(top)))}
	var r := resolve(lot)
	if str(r.winner) != "" and my_max >= int(r.hammer):
		# you pushed the winner up to your limit
		r["hammer"] = mini(top, my_max + increment(my_max))
	return r

static func bidder_name(id: String) -> String:
	if id == "you":
		return "you"
	return str(BIDDERS.get(id, {}).get("name", id))

# =============================================================================================
# Winning a lot
# =============================================================================================
## You won `lot` at `hammer`: pay hammer + premium, the pieces come home. A Larkspur lot comes back through the
## registry (lark_chains recover). Returns the instances ({} on failure: the money's short).
static func win(lot: Dictionary, hammer: int) -> Array:
	var tot := total_for(hammer)
	if GameState.money < tot:
		return []
	var s := sale(int(lot.get("sale", GameState.day)))
	var got: Array = []
	if str(lot.kind) == "lark":
		var inst: Dictionary = LK.chains().recover(str(lot.id), tot, "auction")
		if inst.is_empty():
			return []
		inst["provenance"] = "Lot %d at Hartwell's, %s. Back where it belongs: the real one, through the registry." % [int(lot.n), Palette.weekday(GameState.day)]
		inst["hw_from"] = GameState.day
		got.append(inst)
	elif str(lot.kind) == "yours":
		return []
	else:
		var insts: Array = lot.get("insts", [])
		var each := int(tot / maxi(1, insts.size()))
		GameState.add_money(-tot, "Hartwell's lot %d: %s (hammer %s + %d%% premium)" % [int(lot.n), str(lot.name), Palette.money_str(hammer), int(PREMIUM * 100)])
		for i in insts.size():
			var it: Dictionary = (insts[i] as Dictionary).duplicate(true)
			it["uid"] = GameState.next_uid()
			it["paid"] = each + (tot - each * insts.size() if i == 0 else 0)
			it["source"] = "auction"
			it["appraised"] = true
			it["est_low"] = _nice(ItemDB.market_value(it) * 0.9)
			it["est_high"] = _nice(ItemDB.market_value(it) * 1.1)
			it["provenance"] = "Hartwell's, lot %d, day %d. %s" % [int(lot.n), GameState.day, "Catalogued by the house; sold with its guarantee."]
			it["hw_from"] = GameState.day
			GameState.add_item(it)
			ItemDB.record_price(str(it.id), int(it.paid), "auction")
			got.append(it)
	(s.won as Array).append(int(lot.n))
	data()["bought"] = int(data().bought) + 1
	data()["spent"] = int(data().spent) + tot
	return got

## A lot you'd marked went to someone else: a Larkspur piece goes to Vivian now (the chain's catch-all).
static func lost(lot: Dictionary, winner: String, hammer: int) -> void:
	if str(lot.get("kind", "")) == "lark":
		lark_gone(str(lot.id), winner, hammer)

## The sale itself, once you've taken your seat: every lot you didn't bid on in the bid view goes as the room
## would have it (resolve()); a Larkspur lot you didn't win goes to Vivian; your own lots settle; the clock moves
## on LOT_MIN a lot. played: {n: {winner, hammer}} for the lots you bid on (the bid view already paid for what
## you won with win()). Returns the result rows [{n, name, kind, winner, hammer, line}].
static func sit_sale(d: int, played: Dictionary = {}, lots: Array = []) -> Array:
	var s := sale(d)
	if bool(s.get("done", false)):
		return []
	if GameState.minute < SALE_AT:
		GameState.advance_time(SALE_AT - GameState.minute)
	var rows: Array = []
	if lots.is_empty():
		lots = catalogue(d)
	var mine := {}
	for l in settle(d):
		mine[str(l.uid)] = l
	for lot in lots:
		var n := int(lot.n)
		var row := {"n": n, "name": str(lot.name), "kind": str(lot.kind), "winner": "", "hammer": 0, "line": ""}
		if str(lot.kind) == "yours":
			var m: Dictionary = mine.get(str(lot.get("uid", "")), {})
			row.winner = str(m.get("to", ""))
			row.hammer = int(m.get("hammer", 0))
			row.line = str(m.get("line", "Your lot."))
			rows.append(row)
			continue
		var res: Dictionary = played.get(n, played.get(str(n), {}))
		if res.is_empty():
			res = resolve(lot)
		row.winner = str(res.get("winner", ""))
		row.hammer = int(res.get("hammer", 0))
		if row.winner == "you":
			row.line = "Yours at %s (%s with the premium)." % [Palette.money_str(row.hammer), Palette.money_str(total_for(row.hammer))]
		elif str(lot.kind) == "lark":
			lark_gone(str(lot.id), row.winner, row.hammer)
			row.line = "Vivian Thorne's, %s." % (Palette.money_str(row.hammer) if row.winner != "" else "from the house after the sale")
			row.winner = "vivian"
		elif row.winner == "":
			row.line = "Passed: it didn't reach its reserve."
		else:
			row.line = "Sold to %s, %s." % [bidder_name(row.winner), Palette.money_str(row.hammer)]
		rows.append(row)
	s["done"] = true
	s["rows"] = rows
	# the catalogue as it was when the hammer fell (a Larkspur lot you won has left the registry's "elsewhere")
	var lite: Array = []
	for lot in lots:
		var insts: Array = lot.get("insts", [])
		lite.append({"n": int(lot.n), "kind": str(lot.kind), "id": str(lot.id), "name": str(lot.name), "lo": int(lot.lo), "hi": int(lot.hi),
			"reserve": int(lot.get("reserve", 0)), "sale": d, "cat": str(lot.get("cat", "")), "worth": int(lot.get("worth", 0)), "bias": float(lot.get("bias", 1.0)),
			"art": str((insts[0] as Dictionary).get("id", lot.id)) if not insts.is_empty() else str(lot.id), "insts": [], "bidders": [], "note": str(lot.get("note", ""))})
	s["lots"] = lite
	var mins := mini(LOT_MIN * lots.size(), maxi(0, GameState.minutes_left_today()))
	if mins > 0:
		GameState.advance_time(mins)
	data()["visits_sat"] = int(data().get("visits_sat", 0)) + 1
	return rows

# =============================================================================================
# Larkspur at Hartwell's
# =============================================================================================
## Pieces the chain has brought to the room that are lots at the sale on day d.
static func lark_lots(d: int) -> Array:
	var out: Array = []
	for id in LK.PIECES:
		var e := LK.entry(id)
		if str(e.get("state", "")) == "elsewhere" and str(e.get("holder", "")) == KEY and lark_sale(int(e.get("since", 0))) == d:
			out.append(id)
	return out

## Vivian and the Larkspur lot: partners after the truce (vivian_ally) she stands aside (the house bids against
## the reserve; she buys it from the house after the sale if you don't); otherwise she's in the room.
static func vivian_partner() -> bool:
	return bool(_f().get("vivian_ally", false)) and not bool(_f().get("vivian_rival", false))

## The terms of a Larkspur lot, all in never above the chain's price (LC: getting there first is the cheapest
## way back): {price (the chain's), reserve, rival ("vivian" | "book"), rival_max, lo, hi}.
static func lark_terms(id: String) -> Dictionary:
	var price := int(LK.entry(id).get("price", 0))
	if price <= 0:
		price = int(LK.chains().price_for(id, KEY, int(LK.entry(id).get("moves", 0)), int(LK.entry(id).get("sold", 0))))
	var top := int(floor(price / (1.0 + PREMIUM) / 10.0)) * 10
	var reserve := top
	var rival := "book" if vivian_partner() else "vivian"
	var rmax := top - increment(top)
	if rival == "vivian":
		reserve = _nice_down(top * 0.8)
	return {"price": price, "reserve": reserve, "rival": rival, "rival_max": rmax, "lo": _nice_down(top * 0.8), "hi": _nice(top * 1.2), "top": top}

static func _nice_down(v: float) -> int:
	return int(floor(v / 10.0)) * 10

static func lark_lot(id: String, n: int, d: int) -> Dictionary:
	var t := lark_terms(id)
	var df := ItemDB.get_def(id)
	return {"n": n, "kind": "lark", "id": id, "insts": [], "name": "Larkspur Pottery Works %s" % str(LK.SHORT.get(id, "piece")).to_lower(),
		"cat": "glass_ceramics", "lo": int(t.lo), "hi": int(t.hi), "worth": int(t.price), "bias": 1.0, "reserve": int(t.reserve), "sale": d,
		"bidders": [str(t.rival)], "note": "%s, %s. Hand-painted larkspur. From a private collection; the house has the receipts." % [str(df.get("maker", "")), str(df.get("era", ""))]}

## A Larkspur lot that didn't come home with you: Vivian has it (in the room, or from the house after the
## sale). The registry moves it today (LK.move: never cheaper; her table is the way back).
static func lark_gone(id: String, _winner: String, hammer: int) -> void:
	var e := LK.entry(id)
	if str(e.get("state", "")) != "elsewhere" or str(e.get("holder", "")) != KEY:
		return
	var pp := int(e.get("price", 0))
	var pm := int(e.get("moves", 0))
	LK.move(id, "elsewhere", "vivian", "Vivian Thorne bought it at Hartwell's.", "", pp, pm)
	_f()["hw_lark_lost_%s" % id.trim_prefix("larkspur_")] = GameState.day
	if hammer > 0:
		_f()["hw_lark_hammer"] = hammer

# =============================================================================================
# Consigning
# =============================================================================================
static func is_lark(inst: Dictionary) -> bool:
	var id := str(inst.get("id", ""))
	return id.begins_with("larkspur_") or LK.is_piece(id)

static func worth_as_real(inst: Dictionary) -> int:
	var g := inst.duplicate()
	g["authentic"] = true
	return ItemDB.market_value(g)

static func pending(sale_d := -1) -> Array:
	var out: Array = []
	for c in data().cons:
		if typeof(c) == TYPE_DICTIONARY and (sale_d < 0 or int(c.get("sale", 0)) == sale_d):
			out.append(c)
	return out

## Why a piece can't go in the next sale ("" = it can). Judged on what you can see (a copy you haven't found
## out looks like any other piece here: the specialists find it at the desk).
static func consign_reason(inst: Dictionary) -> String:
	if inst.is_empty():
		return "Nothing to look at."
	if is_lark(inst):
		return "Not the Larkspur. Pip won't catalogue a piece of that set for you: she promised Rosalind it would go back together, not further apart."
	if GameState.is_keepsake(inst):
		return "A keepsake. Not for selling."
	if GameState.is_chapter_held(inst):
		return "You're keeping it for someone's story."
	if GameState.is_set_aside(inst):
		return "It's set aside as a gift."
	if bool(inst.get("story", false)) or inst.has("hustle"):
		return "Not one for the saleroom."
	var uid := str(inst.get("uid", ""))
	if GameState.is_on_bench(uid):
		return "It's on the workshop bench."
	var BL = load("res://scenes/booth/booth_logic.gd")
	if BL.is_listed(uid):
		return "It's listed on Swapline."
	if BL.on_show(inst):
		return "It's in today's showcase."
	if BL.reserved_for_requests().has(uid):
		return "It's put by for a regular's request."
	var sid := str(ItemDB.get_def(str(inst.get("id", ""))).get("set_id", ""))
	if sid != "" and BL.booth_uids().has(uid) and BL.whole_sets_shown().has(sid):
		return "It's part of a whole set on show at your booth."
	var RG = load("res://autoload/regulars.gd")
	for cid in RG.ids():
		if RG.withheld(str(cid)) != "" and RG.withheld(str(cid)) == str(inst.get("id", "")):
			return "You're keeping it for %s." % str(BL.cdef(str(cid)).get("name", "one of your regulars"))
	if bool(inst.get("repro_known", false)):
		return "A known copy. Hartwell's sells the real thing."
	var hf := int(inst.get("hw_from", 0))
	if hf > 0 and GameState.day < hf + FRESH_DAYS:
		return "It sold in this room on day %d. Nobody bids on it again so soon: after day %d." % [hf, hf + FRESH_DAYS]
	if worth_as_real(inst) < CONSIGN_FLOOR:
		return "Too small for the city. The Nest will do better by it."
	var n := pending(consign_sale()).size()
	if n >= CONSIGN_MAX:
		return "Three lots a sale from any one consignor: the next catalogue's full."
	return ""

## Your stock the desk would look at (the best first; blocked ones too: the picker greys them with the reason).
static func candidates() -> Array:
	var out: Array = []
	for it in GameState.inventory:
		if typeof(it) != TYPE_DICTIONARY or is_lark(it) or bool(it.get("repro_known", false)):
			continue
		out.append(it)
	out.sort_custom(func(x, y): return worth_as_real(x) > worth_as_real(y))
	return out.slice(0, 12)

## The house's estimate for a piece you bring in (the specialists see what it's really worth).
static func estimate_for(inst: Dictionary) -> Dictionary:
	var w := float(ItemDB.market_value(inst))
	return {"lo": _nice(w * 0.8), "hi": _nice(w * 1.15)}

## The reserve a choice k sets on an estimate (0 = none; never above the low estimate).
static func reserve_for(lo: int, k: float) -> int:
	return 0 if k <= 0.0 else mini(lo, _nice(lo * k))

## What the specialist charges for turning a copy away.
static func copy_fee(inst: Dictionary) -> int:
	return maxi(COPY_FEE_MIN, _nice(worth_as_real(inst) * 0.8 * COPY_FEE))

## Takes a piece in for the next sale at reserve choice k. The specialists look first: a copy is found out (a
## known copy, back to you, the fee). Returns {ok, copy, fee, sale, lo, hi, reserve, why}.
static func consign(inst: Dictionary, k := 0.8, spend_time := true) -> Dictionary:
	var why := consign_reason(inst)
	if why != "":
		return {"ok": false, "why": why}
	if spend_time:
		GameState.advance_time(DESK_MIN)
	if not bool(inst.get("authentic", true)):
		var fee := copy_fee(inst)
		inst["repro_known"] = true
		inst["hw_caught"] = GameState.day
		var paid := mini(fee, maxi(0, GameState.money))
		if paid > 0:
			GameState.add_money(-paid, "Hartwell's specialist's fee: %s" % _name(str(inst.get("id", ""))))
		data()["fees"] = int(data().fees) + paid
		GameState.stats["hw_caught"] = int(GameState.stats.get("hw_caught", 0)) + 1
		GameState.inventory_changed.emit()
		return {"ok": false, "copy": true, "fee": paid, "why": "The specialist found it out: a later copy. It's back in your van, and the fee's on your account."}
	var est := estimate_for(inst)
	var sd := consign_sale()
	var res := reserve_for(int(est.lo), k)
	var uid := str(inst.uid)
	var kept: Dictionary = inst
	GameState.remove_item(uid, KEY, "consigned to Hartwell's")
	data().cons.append({"inst": kept, "sale": sd, "d": GameState.day, "lo": int(est.lo), "hi": int(est.hi), "reserve": res, "k": k,
		"papers": documented(kept)})
	return {"ok": true, "sale": sd, "lo": int(est.lo), "hi": int(est.hi), "reserve": res}

## Documented at the Historical Society (rw19 research or a loan's papers), and genuine.
static func documented(inst: Dictionary) -> bool:
	return inst.get("hs_doc") is Dictionary and not bool((inst.hs_doc as Dictionary).get("copy", false)) and bool(inst.get("authentic", true))

static func _your_lot(c: Dictionary, n: int) -> Dictionary:
	var inst: Dictionary = c.get("inst", {})
	var id := str(inst.get("id", ""))
	return {"n": n, "kind": "yours", "id": id, "insts": [inst], "name": _name(id), "cat": str(ItemDB.get_def(id).get("category", "")),
		"lo": int(c.lo), "hi": int(c.hi), "worth": ItemDB.market_value(inst), "bias": 1.0, "reserve": int(c.reserve), "sale": int(c.sale),
		"papers": bool(c.get("papers", false)), "uid": str(inst.get("uid", "")), "fresh": int(inst.get("hw_from", 0)) <= 0,
		"bidders": _cons_bidders(c), "note": "Consigned by you.%s" % (" With its papers from the Historical Society." if bool(c.get("papers", false)) else "")}

static func _cons_bidders(c: Dictionary) -> Array:
	var r := _rng("cons|%s|%d" % [str((c.inst as Dictionary).get("uid", "")), int(c.sale)])
	var lot := {"cat": str(ItemDB.get_def(str((c.inst as Dictionary).get("id", ""))).get("category", "")), "sale": int(c.sale), "hi": int(c.hi)}
	return _pick_bidders(lot, r)

## Settles your lots at the sale on day d (at the sale if you're in the room, else that night): sold at the
## best bid at or over the reserve (the hammer less COMMISSION, in your till), or bought in (back in your
## stockroom, less BOUGHT_IN of the reserve). Returns the result lines.
static func settle(d: int) -> Array:
	var out: Array = []
	var keep: Array = []
	for c in data().cons:
		if typeof(c) != TYPE_DICTIONARY or int(c.get("sale", 0)) != d:
			keep.append(c)
			continue
		out.append(_settle_one(c))
	data()["cons"] = keep
	if not out.is_empty():
		var s := sale(d)
		for l in out:
			(s.results as Array).append(l)
	return out

static func _settle_one(c: Dictionary) -> Dictionary:
	var lot := _your_lot(c, 0)
	var res := resolve(lot)
	var inst: Dictionary = c.inst
	var nm := _name(str(inst.get("id", "")))
	if str(res.winner) != "":
		var h := int(res.hammer)
		var cut := int(round(h * COMMISSION))
		var net := h - cut
		GameState.add_money(net, "Sold %s at Hartwell's (hammer %s, less %d%% commission)" % [nm, Palette.money_str(h), int(COMMISSION * 100)])
		ItemDB.record_price(str(inst.get("id", "")), h, "auction")
		data()["sold"] = int(data().sold) + 1
		data()["net"] = int(data().net) + net
		GameState.stats["hw_sold"] = int(GameState.stats.get("hw_sold", 0)) + 1
		return {"uid": str(inst.get("uid", "")), "id": str(inst.get("id", "")), "sold": true, "hammer": h, "net": net, "to": str(res.winner),
			"line": "Your %s sold for %s (%s to you after the commission)." % [nm, Palette.money_str(h), Palette.money_str(net)]}
	var fee := maxi(BOUGHT_IN_MIN, int(round(int(c.reserve) * BOUGHT_IN)))
	var paid := mini(fee, maxi(0, GameState.money))
	if paid > 0:
		GameState.add_money(-paid, "Hartwell's bought-in fee: %s" % nm)
	data()["fees"] = int(data().fees) + paid
	GameState.add_item(inst)
	return {"uid": str(inst.get("uid", "")), "id": str(inst.get("id", "")), "sold": false, "hammer": 0, "fee": paid,
		"line": "Your %s didn't reach its %s reserve. It's back in your stockroom (bought-in fee %s)." % [nm, Palette.money_str(int(c.reserve)), Palette.money_str(paid)]}

# =============================================================================================
# The night, the morning, the record
# =============================================================================================
## GameState.end_day (after the day's turned): any sale whose day has passed settles your lots; the catalogue
## news the morning a sale's catalogue comes (a week ahead). Returns the hub's morning lines.
static func night() -> Array:
	if typeof(GameState.hartwells) != TYPE_DICTIONARY or GameState.hartwells.is_empty():
		return []
	var out: Array = []
	var days := {}
	for c in data().cons:
		if typeof(c) == TYPE_DICTIONARY and int(c.get("sale", 0)) < GameState.day:
			days[int(c.sale)] = true
	for d in days.keys():
		for l in settle(int(d)):
			out.append("Hartwell's: " + str(l.line))
	if unlocked() and playing_on():
		var nx := next_sale(GameState.day)
		if nx - GameState.day <= 7 and nx > GameState.day and not bool(data().told.get(str(nx), false)):
			data().told[str(nx)] = true
			var cat := catalogue(nx)
			var star := ""
			for l in cat:
				if str(l.kind) == "lark":
					star = "lot %d is the %s" % [int(l.n), str(l.name)]
					break
			if star == "":
				for l in cat:
					if str(l.kind) == "star":
						star = "the %s, %s-%s" % [str(l.name), Palette.money_str(int(l.lo)), Palette.money_str(int(l.hi))]
						break
			out.append("Hartwell's catalogue came for %s's sale: %d lots; %s." % [Palette.weekday(nx), cat.size(), star])
	return out

## The venue card's foot: what's on your account.
static func record_line() -> String:
	var bits: Array = []
	var pd := pending()
	if not pd.is_empty():
		var names: Array = []
		for c in pd:
			names.append(_name(str((c.inst as Dictionary).get("id", ""))))
		bits.append("Consigned for %s: %s." % [Palette.weekday(int(pd[0].sale)) + " (day %d)" % int(pd[0].sale), ", ".join(names)])
	if int(data().get("sold", 0)) > 0:
		bits.append("Sold here: %d lot%s, %s to you." % [int(data().sold), "" if int(data().sold) == 1 else "s", Palette.money_str(int(data().net))])
	return "  ".join(bits)

## The pieces out of your stock at Hartwell's still count in your worth (GameState.book_worth).
static func worth_held() -> int:
	var w := 0
	if typeof(GameState.hartwells) != TYPE_DICTIONARY:
		return 0
	for c in GameState.hartwells.get("cons", []):
		if typeof(c) == TYPE_DICTIONARY and c.get("inst") is Dictionary:
			w += maxi(0, int((c.inst as Dictionary).get("paid", 0)))
	return w
