extends RefCounted
## Rework step 20: Hartwell's, the auction house in the city ("HW"), a late-game place. Not an autoload: a static
## helper over GameState.hartwells (saved). The venue is scenes/venues/hartwells/hartwells.gd (the bidding:
## hw_bid.gd, the catalogue: hw_catalogue.gd, the consignment desk: hw_consign.gd); the scenes are
## data/story/rw20_hartwells.vn; the auctioneer is Philippa "Pip" Hartwell (data/cast.json "pip", 59: third
## generation at the rostrum of Hartwell & Sons, Auctioneers, est. 1931; she knew Rosalind from the previews).
##
## Not Pellerin's: no padlocks and flashlights. A catalogue sale in a city saleroom every Thursday from FIRST_SALE
## (days 67, 74 and 81 in the season; 88, 95... in Continue mode), sale days only. The doors open for viewing at
## DOORS (12:30), the sale starts at SALE_AT (2 PM). TRAVEL there, RETURN home: a Hartwell's Thursday costs the
## lunch rush and the afternoon (Dot can mind the booth). The morning's buying and the after-work rush are still
## yours.
##
## Opens: the morning Hartwell's catalogue comes to the Nest, still addressed to Rosalind (intro_due(): from
## FIRST_DAY and once Vivian's truce has played (TRUCE), the Nest at least Talked about; a quiet morning,
## CH.story_day(); continue mode any later morning; at once, whatever the day or tier, if a Larkspur piece is bound
## for the room). Then a pin on the hub map, at the edge where the river road leaves for the city. Pip hasn't
## heard Rosalind has died: you tell her on your first visit.
##
## Buying (catalogue()): six lots a sale, seeded by the save and the sale day: two star lots (rarity 5, STAR:
## pieces only Hartwell's has, $1,800-$3,600 as catalogued), three fine pieces (rarity 3-5 from the town's own
## trade), one complete set (SET_LOTS, never one holding a regular's story piece), after a Larkspur piece when the
## chain has brought one here (lot 1) and before your consignments. The house's lots are kept with the sale once
## its catalogue is out (fix_catalogue). Every lot has the house's estimate (lo-hi). The house stands behind its
## catalogue (its specialists vet every lot: never a copy), but an estimate is an opinion: a lot's hidden `bias`
## makes some conservative and some hopeful. Viewing a lot (VIEW_MIN, before the sale) gives your own read of it
## (read(): your eye, skill-narrowed, never exact) and its condition report (the pieces only: no word on the
## estimate). Rival bidders (BIDDERS: the telephone, the book of commission bids, Mr. Varga, Mrs. Kaur, Vivian on
## her city days, the man in the Panama hat after the finale) bid to what they make of it: their basis leans on
## the estimate, and moves with the Gazette's week (trend(): the booth's hot / cold "sell" factor). Worth here is
## the room's (value(): never your own spec_<category> perk). You mark lots to bid on; the others sell without you
## (a Larkspur lot is always yours to bid on). What you win costs the hammer plus the buyer's premium (PREMIUM); it
## comes home "from Hartwell's" (hw_from) and the house won't take it back to sell for FRESH_DAYS ("fresh to the
## market"). Holding the bid under the reserve, you can meet the reserve (meet_reserve; the bid view's button).
## Star lots pay at home (the draw, a collector's call, Founders' Day: see STAR_DRAW below).
##
## Selling (consign()): at the desk on a sale day, up to CONSIGN_MAX pieces for the NEXT sale (next Thursday;
## never a sale after the season's end unless you're playing on: in_season). The specialists look first: a copy is
## found out there (a known copy, back to you, and the specialist's fee COPY_FEE of its low estimate as if real:
## the trip and the fee make it a dear way to learn). The house's estimate comes from what the piece is really
## worth (documented pieces from the Historical Society carry their papers: the bidders lean in, PAPERS). Your
## reserve is none, 80% of the low estimate or the low estimate (house rules: never above it). At the sale the lot
## goes to the best bid at or over the reserve: you get the hammer less the seller's commission (COMMISSION,
## net_for). Under the reserve it's bought in: back in your stockroom and the bought-in fee (BOUGHT_IN of the
## reserve). You never bid on your own lots (no shill bids: the house rule and the bid view's). Settled at the
## sale if you're in the room, else that night (night()); anything still at the desk when the season ends without
## Continue comes home, no fee.
##
## Larkspur (step 8's chains, lark_chains.gd KINDS "hartwells"): the city buyer, and the man in the Panama hat
## after the finale, consign a piece here (next_of; only once the room is open to you, so the hop never lands
## before Vivian's truce; and the city buyer's only when its lot would be at a sale the season can use, hop_ok:
## else Vivian's table as before). It's lot 1 at the first sale CATALOGUE_DAYS on (lark_sale()); Pip writes to the
## Nest (she promised Rosalind). At the sale it's yours for the bidding: never more than the chain's price all in
## (lark_terms(): rival or reserve set under it, premium included; you can always meet the reserve). Not won, it
## goes to Vivian (her table: the chain's catch-all; she's in the room, or, partners after the truce, she stands
## aside and buys it from the house after the sale) the morning after: never lost.
## No reputation and no friendship warmth here: what you win is what you take home.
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
## ...and only once the truce has played (the beat can come later than its day).
const TRUCE := "beat_w9_vivian_truce"
const MIN_TIER := 1
const INTRO_BY := 660
## Every Thursday (GameState.weekday_index: 0 = Monday) from FIRST_SALE (days 67, 74, 81 in the season; 88, 95...
## in Continue mode).
const SALE_WD := 3
const FIRST_SALE := 67
## The season's last ordinary day (the finale is days 83-84): an in-season sale is on or before it.
const SEASON_LAST := 82
const SEASON_END := 84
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

## A star lot's payoff at home (none of it at Hartwell's itself):
##   the draw: while one you bought here is on your booth's shelves, people come to the Nest to see it: browsers
##   x STAR_DRAW (BL.mall_factor; as the Society's case draws, rw19);
##   a collector calls: once one has been on your shelves STAR_CALL_AFTER days, Pip passes on a private offer
##   from one of her collectors now and then (STAR_CALL_CHANCE a night, STAR_CALL_EVERY days apart, one at a
##   time): STAR_CALL_LO..HI of what it's worth to the room this week, less Pip's introduction (STAR_CALL_FEE).
##   The booth's customers can't afford a star lot (their budgets stop at $1,500): this is how it sells in the
##   season. Take it or keep it (the morning's card);
##   Founders' Day: a star lot in the showcase is a themed piece (founders_day.gd THEME "star") and draws a
##   visitor's offer like any piece shown.
const STAR_DRAW := 1.1
const STAR_CALL_AFTER := 2
const STAR_CALL_EVERY := 7
const STAR_CALL_CHANCE := 0.6
const STAR_CALL_LO := 1.25
const STAR_CALL_HI := 1.45
const STAR_CALL_FEE := 0.1
const CALLERS := ["Mrs. Kaur", "a client of Pip's on the coast", "Mr. Varga", "a collector who saw it in Pip's catalogue"]

## Lots only Hartwell's has (loot: false in data/items.json): the star lots.
const STAR := ["bellweather_regulator", "calloway_falls_oil", "dragonfly_lamp", "pemberton_sideboard", "vale_tea_service", "carousel_horse"]
## Fine lots: the better pieces of the town's own trade.
const FINE := ["mahogany_secretary", "bronze_heron", "rooster_weathervane", "stained_glass_panel", "river_landscape",
	"cobbler_boot_sign", "marguerite_necklace", "oval_portrait", "parlor_violin", "piecrust_table", "club_armchair",
	"duck_decoy", "crestline_oil_sign"]
## Complete sets, sold as one lot.
## (Never a set that holds a regular's story piece: the earrings, the carousel, the hand mirror, the Hollis teapot,
## the first Merriweather stay the regulars' to find. regulars.json `story`; the test checks.)
const SET_LOTS := ["meadowlark", "ridgeway", "riverbend_postcards"]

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
	for k in data().sales:
		var s = data().sales[k]
		if typeof(s) != TYPE_DICTIONARY or not (s.get("house") is Array):
			continue
		for l in s.house:
			if typeof(l) != TYPE_DICTIONARY:
				continue
			for k2 in ["n", "lo", "hi", "worth", "reserve", "sale"]:
				l[k2] = int(l.get(k2, 0))
			for it in l.get("insts", []):
				if typeof(it) == TYPE_DICTIONARY:
					GameState._fix_inst(it)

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
	return GameState.day >= FIRST_DAY and bool(_f().get(TRUCE, false)) and MS.tier() >= MIN_TIER

## The hub's morning scene (hub.gd's morning flow; one big moment a morning): a title card, Dot at the Nest
## with the catalogue (rw20_hartwells.vn "intro"), the pin on the map, a toast.
static func present_intro() -> void:
	_f()["hw_lark_note"] = 1 if lark_owed() else 0
	_f()["hw_first_sale"] = next_sale()
	await Flourish.play("Hartwell's", "%s  ·  a catalogue for Rosalind" % Palette.weekday(GameState.day), 1.2)
	await VN.play(SCRIPT, "intro")
	open_now()
	data()["intro"] = GameState.day
	# (no toast: Dot has just said when the next sale is, and the pin's tag says it; a toast here sat over the trip
	# card if you tapped the pin straight away)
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

static func sale_on(d := -1) -> bool:
	if d < 0:
		d = GameState.day
	return d >= FIRST_SALE and GameState.weekday_index(d) == SALE_WD

## True when a sale on day d is one the season can still use: on or before SEASON_LAST (the finale's weekend is
## days 83-84), or any sale once you're playing on (Continue mode) or the season's over.
static func in_season(d: int) -> bool:
	var f := _f()
	if bool(f.get("free_play", false)) or bool(f.get("season_over", false)):
		return true
	return d <= SEASON_LAST

## The first sale day on or after `from` (default today).
static func next_sale(from := -1) -> int:
	if from < 0:
		from = GameState.day
	for i in range(0, 30):
		if sale_on(from + i):
			return from + i
	return from + 7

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

## Whether a Larkspur piece that would reach the room on day `at` goes there at all (lark_chains.gd plan()): only
## if its lot is at a sale the season can still use (in_season: on or before SEASON_LAST, or playing on). A hop
## that would land after the season's last sale goes to Vivian's table as before: the piece is never shut away
## where the season can't reach it.
static func hop_ok(at: int) -> bool:
	return in_season(lark_sale(at))

static func day_text(d: int) -> String:
	if d == GameState.day:
		return "today"
	if d == GameState.day + 1:
		return "tomorrow"
	if d - GameState.day < 7 and d > GameState.day:
		return Palette.weekday(d)
	return "%s (day %d)" % [Palette.weekday(d), d]

## The same, short (the hub's pin tag): "Thu", or "Thu, day 67" a week or more off.
static func day_short(d: int) -> String:
	if d == GameState.day:
		return "today"
	if d - GameState.day < 7 and d > GameState.day:
		return Palette.weekday_short(d)
	return "%s, day %d" % [Palette.weekday_short(d), d]

static func hours_text() -> String:
	return "A sale every Thursday: viewing from 12:30, the sale at 2"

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

## What a piece is worth to the room: its market value without your own specialist's eye (a spec_<category>
## perk is yours, not the city bidders'). The house's estimates, its lots' worth and the bidders' limits all read
## this; your own read of a lot (read()) adds your perk back.
## rw21 r2: `saleroom` false for Pip's private collectors (star calls): they buy with their eyes, so an invisible
## restoration isn't marked down for them; the saleroom's catalogue does (RB.hw_factor).
static func value(inst: Dictionary, saleroom := true) -> int:
	# rw21: an invisible restoration is "extensively restored" in the city's catalogues (RB.hw_factor)
	var rf: float = load("res://autoload/riverbank.gd").hw_factor(inst) if saleroom else 1.0
	var p := "spec_" + str(ItemDB.get_def(str(inst.get("id", ""))).get("category", ""))
	var i := GameState.perks.find(p)
	if i < 0:
		return int(round(ItemDB.market_value(inst) * rf))
	# (the perk out of the way for one look, exactly as ItemDB would value it without)
	GameState.perks.remove_at(i)
	var v := ItemDB.market_value(inst)
	GameState.perks.insert(i, p)
	return int(round(v * rf))

static func _perk(cat: String) -> float:
	return 1.1 if GameState.has_perk("spec_" + cat) else 1.0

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

## The lots of the sale on day d (deterministic per save and sale). A Larkspur lot the chain has brought here
## goes first (Pip puts it on early: lot 1), then the house's lots, then your consignments (added from the live
## state). Each: {n, key (the house lot's own number: its seed, whatever its place), kind: "star" | "fine" |
## "set" | "lark" | "yours", id, insts:[...], name, cat, lo, hi, worth (what it's really worth to the room), bias,
## reserve, sale, bidders:[ids], note (the catalogue line)}.
static func catalogue(d := -1) -> Array:
	if d < 0:
		d = GameState.day
	if sale_done(d) and sale(d).get("lots") is Array and not (sale(d).lots as Array).is_empty():
		return (sale(d).lots as Array).duplicate(true)
	var out: Array = []
	for id in lark_lots(d):
		out.append(lark_lot(id, out.size() + 1, d))
	var shift := out.size()
	for l in house_lots(d):
		l["n"] = int(l.n) + shift
		out.append(l)
	for c in data().cons:
		if typeof(c) == TYPE_DICTIONARY and int(c.get("sale", 0)) == d:
			out.append(_your_lot(c, out.size() + 1))
	return out

static var _cache: Dictionary = {}

## The house's own lots for day d: kept with the sale once its catalogue is out (fix_catalogue: the news a week
## ahead, or the day you walk in), so a save always shows the same lots; worked out the same way every time
## before that (seeded by the save and the day; perk-free, so nothing you learn later moves them).
static func house_lots(d: int) -> Array:
	var kept = data().sales.get(str(d), {}).get("house", null) if typeof(data().sales.get(str(d), null)) == TYPE_DICTIONARY else null
	if kept is Array and not (kept as Array).is_empty():
		return (kept as Array).duplicate(true)
	var key := "%s|%d|%s" % [str(GameState.stats.get("run_id", "")), d, str(panama_in(d))]
	if not _cache.has(key):
		if _cache.size() > 24:
			_cache.clear()
		_cache[key] = _make_house_lots(d)
	return (_cache[key] as Array).duplicate(true)

## Keeps the house's lots for day d with the sale (saved).
static func fix_catalogue(d: int) -> void:
	var s := sale(d)
	if not (s.get("house") is Array) or (s.house as Array).is_empty():
		s["house"] = house_lots(d)

static func _make_house_lots(d: int) -> Array:
	var r := _rng("cat|%d" % d)
	var out: Array = []
	var pool: Array = STAR.duplicate()
	# rw21: a restorer's lot once a season-year (autoload/riverbank.gd wreck_sale): never the same piece twice
	var RB = load("res://autoload/riverbank.gd")
	var wreck := str(RB.wreck_id(d)) if RB.wreck_sale(d) else ""
	pool.erase(wreck)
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
	var set_id: String = sets[(week_of(d) + r.randi_range(0, sets.size() - 1)) % sets.size()]
	picks.insert(3, ["set", set_id])
	if wreck != "":
		# (in place of the last fine lot: still six lots)
		picks.remove_at(4)
		picks.append(["wreck", wreck])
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
			sum += value(it)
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
		worth = value(it)
		name = _name(id)
		cat = str(ItemDB.get_def(id).get("category", ""))
		if kind == "wreck":
			# rw21: a restorer's lot: water-damaged, sold as seen; the room bids on what it'd be once restored,
			# less the work (RB.WRECK_ROOM)
			var RB = load("res://autoload/riverbank.gd")
			RB.make_wreck(it, r)
			worth = int(round(float(RB.restored_worth(it)) * float(RB.WRECK_ROOM)))
			name = "%s, a restorer's lot" % _name(id)
	# the house's estimate: an opinion (bias), conservative on some lots, hopeful on others
	var bias := r.randf_range(0.72, 1.2)
	var mid := worth * bias
	var lo := _nice(mid * 0.85)
	var hi := _nice(mid * 1.18)
	var lot := {"n": n, "kind": kind, "id": id, "insts": insts, "name": name, "cat": cat, "lo": lo, "hi": hi, "worth": worth,
		"bias": snappedf(bias, 0.01), "reserve": _nice(lo * 0.8), "sale": d, "note": _note(kind, id, insts), "key": "h%d" % n}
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

## Vivian's city days ("twice a month to the city", rw16): the sales of the even weeks (days 67, 81, 95...).
static func vivian_in(d: int) -> bool:
	return sale_on(d) and week_of(d) % 2 == 0

## Vivian is up in the city on day d: one of her days, or a sale with a Larkspur lot she's bidding on (not when
## she's your partner: she rings instead). people.json / FR.spot_key read it: on those Thursdays she's not at
## her shop.
static func vivian_away(d: int) -> bool:
	if not sale_on(d):
		return false
	if vivian_in(d):
		return true
	return not vivian_partner() and not lark_lots(d).is_empty()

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
		"wreck":
			return "Water-damaged in a basement on the coast road; sold as seen, every fault with it. Days of work for whoever takes it on."
	return "%s, %s. %s" % [str(df.get("maker", "Maker unknown")), str(df.get("era", "")), str(df.get("flavour", ""))]

## What the lot is really worth to you (the house's estimate is an opinion).
static func worth(lot: Dictionary) -> int:
	return int(lot.get("worth", 0))

## Your read of a lot you've viewed: a range around what it's worth to you (your specialist's eye included),
## narrower with a better eye, and off-centre by up to half the spread (seeded per lot): the house's estimate is
## an opinion, and so is yours. The condition report says nothing about the estimate (no free answer).
static func read(lot: Dictionary) -> Dictionary:
	var w := float(worth(lot)) * _perk(str(lot.get("cat", "")))
	var sk := clampf(GameState.appraisal_skill(), 0.0, 1.0)
	var spread := 0.24 - 0.16 * sk
	var r := _rng("read|%d|%s" % [int(lot.get("sale", 0)), str(lot.get("key", lot.get("n", 0)))])
	var c := w * (1.0 + r.randf_range(-spread, spread) * 0.5)
	return {"lo": _nice(c * (1.0 - spread)), "hi": _nice(c * (1.0 + spread))}

## The condition report you read at the viewing (the pieces' state only).
static func condition_line(lot: Dictionary) -> String:
	var insts: Array = lot.get("insts", [])
	if insts.is_empty():
		return ""
	var worst := 100
	for it in insts:
		worst = mini(worst, int(it.get("condition", 100)))
	return "Sound and clean." if worst >= 88 else ("Light wear, honestly come by." if worst >= 78 else "Old repairs, well done; some wear.")

static func view(lot: Dictionary, spend_time := true) -> void:
	var s := sale(int(lot.get("sale", GameState.day)))
	if not (s.viewed as Array).has(int(lot.n)):
		s.viewed.append(int(lot.n))
		if spend_time:
			GameState.advance_time(VIEW_MIN)

static func viewed(lot: Dictionary) -> bool:
	return (sale(int(lot.get("sale", GameState.day))).viewed as Array).has(int(lot.n))

static func mark(lot: Dictionary, on := true) -> void:
	# no bids on your own lot (house rules: no shill bidding); a Larkspur lot is always yours to bid on
	if on and str(lot.get("kind", "")) == "yours":
		return
	if str(lot.get("kind", "")) == "lark":
		return
	var s := sale(int(lot.get("sale", GameState.day)))
	var m: Array = s.marks
	if on and not m.has(int(lot.n)):
		m.append(int(lot.n))
	elif not on:
		m.erase(int(lot.n))

## Marked to bid. A Larkspur lot always is: Pip brings it to you in the room (drop out there if you must).
static func marked(lot: Dictionary) -> bool:
	if str(lot.get("kind", "")) == "lark":
		return true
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
	# (your own lots by the piece; the house's by their own number: a lot's place can move when a Larkspur lot
	# goes first)
	var key := str(lot.get("uid", "")) if str(lot.get("kind", "")) == "yours" else str(lot.get("key", int(lot.get("n", 0))))
	var r := _rng("lim|%d|%s|%s" % [int(lot.get("sale", 0)), key, str(lot.get("id", ""))])
	var lo := float(lot.get("lo", 0))
	var hi := float(lot.get("hi", 0))
	var est := (lo + hi) * 0.5
	var basis := lerpf(float(worth(lot)), est, EST_LEAN)
	if bool(lot.get("papers", false)):
		basis *= PAPERS
	if bool(lot.get("fresh", false)):
		basis *= FRESH_MARKET
	# the Gazette's week: the city's buyers read the same market as the Nest's (hot up, cold down)
	basis *= trend(lot)
	# Vivian keeps off what you've marked when she's your partner (her word, rw20_hartwells.vn viv_partner)
	var viv_off := vivian_partner() and marked(lot)
	for id in lot.get("bidders", []):
		var bd: Dictionary = BIDDERS.get(str(id), {})
		if bd.is_empty() or (str(id) == "vivian" and viv_off):
			continue
		var m := basis * r.randf_range(BID_LO, BID_HI)
		if (bd.get("likes", []) as Array).has(str(lot.get("cat", ""))):
			m *= 1.1
		if str(id) == "book":
			m = lo * r.randf_range(0.85, 1.05)
		out[str(id)] = mini(_nice(m), int(bd.budget))
	return out

## This week's market on a lot (the booth's "sell" trend: ItemDB.trend_factor): 1.0 for Larkspur.
static func trend(lot: Dictionary) -> float:
	if str(lot.get("kind", "")) == "lark":
		return 1.0
	var insts: Array = lot.get("insts", [])
	if not insts.is_empty() and insts[0] is Dictionary:
		return float(ItemDB.trend_factor(insts[0], "sell"))
	var c := str(lot.get("cat", ""))
	return float(ItemDB.trend_factor(c, "sell")) if c != "" else 1.0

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
			it["provenance"] = "Hartwell's, lot %d, day %d. %s" % [int(lot.n), GameState.day, "Catalogued by the house; sold with its guarantee." if str(lot.kind) != "wreck" else "A restorer's lot: water-damaged in a basement on the coast road, sold as seen."]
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

## The terms of a Larkspur lot in the room, for the bid view (hw_bid.gd): its top (never past the chain's price
## all in) and its reserve. When you hold the bid under the reserve you can meet it: one bid, the reserve itself
## ("meet the reserve"), so the lot is yours whoever stands aside.
static func meet_reserve(lot: Dictionary, bid: int) -> int:
	var res := int(lot.get("reserve", 0))
	return res if res > bid else 0

static func _nice_down(v: float) -> int:
	return int(floor(v / 10.0)) * 10

static func lark_lot(id: String, n: int, d: int) -> Dictionary:
	var t := lark_terms(id)
	var df := ItemDB.get_def(id)
	return {"n": n, "kind": "lark", "id": id, "insts": [], "name": "Larkspur Pottery Works %s" % str(LK.SHORT.get(id, "piece")).to_lower(),
		"cat": "glass_ceramics", "lo": int(t.lo), "hi": int(t.hi), "worth": int(t.price), "bias": 1.0, "reserve": int(t.reserve), "sale": d, "top": int(t.top), "key": "lark_" + id,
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
	return value(g)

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
	# rw21 r2: a masterwork still in pieces (autoload/riverbank.gd in_pieces)
	if load("res://autoload/riverbank.gd").in_pieces(inst):
		return "Half restored: finish it at the workshop first."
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
	if sid != "" and BL.shown_uids().has(uid) and BL.whole_sets_shown().has(sid):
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
	if not in_season(consign_sale()):
		return "Day %d's sale is after the season." % consign_sale()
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
	var w := float(value(inst))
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
		load("res://scenes/booth/booth_logic.gd").copy_found_out(inst)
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
		"lo": int(c.lo), "hi": int(c.hi), "worth": value(inst), "bias": 1.0, "reserve": int(c.reserve), "sale": int(c.sale),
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

## What a hammer of h brings you, the commission off (one rounding everywhere: the desk, the sale's summary).
static func net_for(h: int) -> int:
	return h - commission(h)

static func commission(h: int) -> int:
	return int(round(h * COMMISSION))

static func _settle_one(c: Dictionary) -> Dictionary:
	var lot := _your_lot(c, 0)
	var res := resolve(lot)
	var inst: Dictionary = c.inst
	var nm := _name(str(inst.get("id", "")))
	if str(res.winner) != "":
		var h := int(res.hammer)
		var net := net_for(h)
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
	_home_again(inst)
	return {"uid": str(inst.get("uid", "")), "id": str(inst.get("id", "")), "sold": false, "hammer": 0, "fee": paid,
		"line": "Your %s didn't reach its %s reserve. It's back in your stockroom (bought-in fee %s)." % [nm, Palette.money_str(int(c.reserve)), Palette.money_str(paid)]}

## Straight back into your stock (not add_item: it was yours all along, so no new purchase on the books).
static func _home_again(inst: Dictionary) -> void:
	GameState.inventory.append(inst)
	GameState.inventory_changed.emit()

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
	# the season's over and you're not playing on: anything still consigned comes home, no fee (r2: nothing is
	# ever stranded at the desk)
	if bool(_f().get("season_over", false)) and not bool(_f().get("free_play", false)):
		for c in data().cons.duplicate():
			if typeof(c) == TYPE_DICTIONARY and c.get("inst") is Dictionary:
				_home_again(c.inst)
				out.append("Hartwell's: your %s came home from the desk, with Pip's compliments." % _name(str((c.inst as Dictionary).get("id", ""))))
		data()["cons"] = []
	# a collector's call for a star lot on your shelves (the morning's card: take it or keep it)
	var call := _star_call()
	if not call.is_empty():
		data()["call"] = call
		GameState.pending_events.append({"type": "hartwells_call"})
	if unlocked() and playing_on():
		var nx := next_sale(GameState.day)
		if nx - GameState.day <= 7 and nx > GameState.day and not bool(data().told.get(str(nx), false)):
			data().told[str(nx)] = true
			fix_catalogue(nx)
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

# =============================================================================================
# Star lots at home
# =============================================================================================
static func is_star(inst: Dictionary) -> bool:
	# rw21: a restorer's lot in the making isn't a star yet; a finished masterwork for sale is one (the draw, a call)
	var RB = load("res://autoload/riverbank.gd")
	if RB.is_mw(inst):
		return RB.star_piece(inst)
	return STAR.has(str(inst.get("id", "")))

## Your star lots on the booth's shelves now.
static func stars_shown() -> Array:
	var out: Array = []
	for u in GameState.booth:   # (no star lot stacks: a spot's face is all there is to see)
		if u == null or str(u) == "":
			continue
		var it: Dictionary = GameState.get_item(str(u))
		if not it.is_empty() and is_star(it) and not GameState.is_set_aside(it) and not GameState.is_chapter_held(it):
			out.append(it)
	return out

## Browsers at your booth (BL.mall_factor): STAR_DRAW while a star lot is on your shelves (one draw, however many).
static func star_factor(_d := -1) -> float:
	if typeof(GameState.hartwells) != TYPE_DICTIONARY or GameState.hartwells.is_empty():
		return 1.0
	return STAR_DRAW if not stars_shown().is_empty() else 1.0

## Tonight's call for a star lot on your shelves ({} = none): seeded by the save, the piece and the day.
static func _star_call() -> Dictionary:
	var d := data()
	if typeof(d.get("call", null)) == TYPE_DICTIONARY and not (d.call as Dictionary).is_empty():
		return {}
	if GameState.day < int(d.get("call_next", 0)) or not playing_on():
		return {}
	for it in stars_shown():
		# on the shelves STAR_CALL_AFTER days (stock_age.gd's stamp; the day it came home if there's none)
		var since := maxi(int(it.get("hw_from", 0)), int(it.get("shelved_day", 0)))
		if GameState.day < since + STAR_CALL_AFTER:
			continue
		var r := _rng("call|%s|%d" % [str(it.get("uid", "")), GameState.day])
		if r.randf() >= STAR_CALL_CHANCE:
			continue
		var price := _nice(float(value(it, false)) * float(ItemDB.trend_factor(it, "sell")) * r.randf_range(STAR_CALL_LO, STAR_CALL_HI))
		return {"uid": str(it.uid), "id": str(it.id), "price": price, "fee": int(round(price * STAR_CALL_FEE)), "who": str(CALLERS[r.randi() % CALLERS.size()]),
			"d": GameState.day}
	return {}

## The open call ({} = none).
static func call_open() -> Dictionary:
	var c = data().get("call", {})
	if typeof(c) != TYPE_DICTIONARY or c.is_empty():
		return {}
	if GameState.get_item(str(c.get("uid", ""))).is_empty():
		data()["call"] = {}
		return {}
	return c

static func call_line(c: Dictionary) -> String:
	return "Pip Hartwell rang: %s saw your %s and would buy it privately for %s. Pip's introduction is %d%%: %s to you." % [
		str(c.who), _name(str(c.id)), Palette.money_str(int(c.price)), int(STAR_CALL_FEE * 100), Palette.money_str(int(c.price) - int(c.fee))]

## Take the call: the piece goes, the money comes in (less Pip's fee). False if it's gone.
static func take_call() -> bool:
	var c := call_open()
	if c.is_empty():
		return false
	var it := GameState.get_item(str(c.uid))
	var net := int(c.price) - int(c.fee)
	GameState.remove_item(str(c.uid), "customer:hartwells_call", "sold privately through Hartwell's")
	GameState.add_money(net, "Sold %s privately through Hartwell's (%s, less Pip's %d%%)" % [_name(str(c.id)), Palette.money_str(int(c.price)), int(STAR_CALL_FEE * 100)])
	ItemDB.record_price(str(c.id), int(c.price), "auction")
	GameState.stats["hw_calls_taken"] = int(GameState.stats.get("hw_calls_taken", 0)) + 1
	data()["call"] = {}
	data()["call_next"] = GameState.day + STAR_CALL_EVERY
	data()["calls_net"] = int(data().get("calls_net", 0)) + net
	if not it.is_empty():
		GameState.stats["hw_calls_profit"] = int(GameState.stats.get("hw_calls_profit", 0)) + net - int(it.get("paid", 0))
	return true

## Keep it: the collector's offer lapses; another may come in a week.
static func decline_call() -> void:
	data()["call"] = {}
	data()["call_next"] = GameState.day + STAR_CALL_EVERY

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
