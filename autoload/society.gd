extends RefCounted
## Rework step 19: the Larkspur Falls Historical Society ("HS"), a late-game place. Not an autoload: a static
## helper over GameState.society (saved). The venue is scenes/venues/society/society.gd; the scenes are
## data/story/rw19_society.vn; the host is Hazel Kowalczyk (data/cast.json "hazel", 78: forty-four years at
## the Gazette, most of them in charge of its morgue, now the Society's honorary archivist, in the old Number Two schoolhouse on the hill road).
##
## Opens: the morning Hazel comes to the Nest (intro_due(): from the day after the season's first Window Walk,
## FIRST_DAY, once the Nest is at least Talked about; not on a story or town day; before INTRO_BY (eleven);
## continue mode any later morning). Then a pin on the hub map. Open Tue / Thu / Sat, 10 AM to 3 PM (OPEN_DAYS, OPEN, CLOSE: the
## volunteers go home for their tea), 20 minutes' drive. Everything here costs hours you'd otherwise spend
## at the booth or out buying: a research sitting is two hours (90 minutes on Saturdays, when Dez Achebe
## from the county museum volunteers), and the doors close before the after-work rush.
##
## What you can do there (the venue's four cards):
##   Research a piece (research()): a piece with a where-from (Larkspur Falls history: FD.THEME_TOWN /
##     THEME_AGNES; or a family's piece from an estate sale with its story on the card) worth RESEARCH_FLOOR+
##     as the real thing. Genuine: documented (inst.hs_doc): its true worth rises DOC_LIFT, at most DOC_CAP
##     (ItemDB.market_value reads it), and you know what it's worth now (appraised, a tight range). A copy:
##     "no record, and the mark's wrong for the date": a known copy (no lift). Never a Larkspur piece or copy
##     (the registry's, LK), a keepsake, a chapter's object, a gift set aside or a piece on the bench.
##   Lend to the case (lend()): one piece at a time for LOAN_DAYS, out of your stock (kept in
##     society.loans, not in GameState.inventory, so no sale, shelf, gift or showcase can touch it); it
##     comes back "shown at the Historical Society" (not documented: that's research's job); "Ask Hazel for
##     it back" (recall()) any open day. Give it (give()): for good. Hazel checks every piece at the desk: a
##     copy is found out and turned away (no points, no reputation). Both build the Society's share of the
##     Nest's name: gift_points() by what it's worth (1 / 2 / 3, a gift x2), GIFT_CAP in all, and reputation
##     only while they still add to it (REP_MAX from the Society in all). A piece the case hasn't shown before
##     brings people down the hill to your booth while it's in (case_factor, BL.mall_factor). Larkspur pieces
##     never go up the hill (LARK_WHY): the set's case is by the Nest's front door; the Society letters its card.
##   Read in the archive (read_file()): the town's past, one file a sitting (two hours), each gated by the
##     story (files(), file_gate()): the works by the falls; the painting room's wage book (after Vivian's
##     truce, day 58: it answers "my grandmother's name isn't on a single document in this town"); where the pieces went (Rosalind's Larkspur file); the Nest in 1952 (a
##     Destination); the painting room in 1927 (the glass negatives saved). Every sitting ends with
##     Rosalind's Larkspur file brought up to date: a lead on where the next missing piece goes (LC.hear; one
##     a sitting, the soonest to move).
##     Not on a story or town day (CH.story_day()): Hazel's at the front desk.
##   Support the Society (sponsor()): late-game sinks for a $15-30k bank. The plaque at the works site
##     PLAQUE_COST (the Nest's name +PLAQUE_PTS; it goes up PLAQUE_DAYS later); saving the Gazette's glass
##     negatives NEG_COST (+NEG_PTS; the last file NEG_DAYS later). Reputation either way, no money back.
##     A year's membership MEMBER_COST (repeatable, each season-year): sittings MEMBER_SAVE minutes shorter.
## Documented pieces catch buyers' eyes at the booth (PAPERS_EYE, BL.valuation).
## The Society's share of the Nest's name is one partner row ("The Historical Society", MS.PARTNERS "society"):
## SOCIETY_MAX at most, never an exhibition (Destination still needs the Window Walk or Founders' Day).
## No friendship warmth anywhere here (Hazel isn't one of the friends: rw12-18 pacing untouched).
## Old saves: no `society` -> {} (nothing opened yet; the intro comes the next due morning).
##   HS.unlocked(); HS.intro_due(); HS.open_today(); HS.enter_reason(); HS.block_reason(inst, kind);
##   HS.research(inst); HS.lend(inst); HS.give(inst); HS.file_due(); HS.read_file(id); HS.leads();
##   HS.sponsor(kind); HS.recall(); HS.case_factor(d); HS.night() -> lines; HS.points()

const LK := preload("res://autoload/larkspur.gd")
const MS := preload("res://autoload/mall_standing.gd")
const CH := preload("res://autoload/chapters.gd")
const FR := preload("res://autoload/friendship.gd")
const FD := preload("res://scenes/hub/founders_day.gd")

const KEY := "society"
const SCRIPT := "rw19_society"
const BG := "society_room"
## r2: why no Larkspur piece goes up the hill (the picker's foot and block_reason): Hazel's answer to Vivian's
## "I want it in a glass case at the historical society" (w9_vivian_truce.vn) is the ending's case at the Nest,
## with the card the Society letters (data/story/rw19_society.vn file_where).
const LARK_WHY := "Not the Larkspur pieces: Hazel says the set belongs where it was gathered, in the case by the Nest's front door. The Society will letter its card."
## The day after the season's first Window Walk (MS.WINDOW_FIRST, day 49): Hazel walked the windows.
const FIRST_DAY := 50
const MIN_TIER := 1
## Tue, Thu, Sat (GameState.weekday_index: 0 = Monday)
const OPEN_DAYS := [1, 3, 5]
const OPEN := 600
const CLOSE := 900
const TRAVEL := 20
const RESEARCH_MIN := 120
## Saturdays: Dez Achebe from the county museum volunteers; two pairs of hands
const RESEARCH_SAT := 90
const DESK_MIN := 30
const FILE_MIN := 120
const LEADS_MIN := 60
const RESEARCH_FLOOR := 40
const DOC_LIFT := 0.3
const DOC_CAP := 400
const LOAN_DAYS := 14
## The Society's share of the Nest's name from loans and gifts (each piece once), and the sponsorships.
const GIFT_CAP := 12
const PLAQUE_COST := 2500
const PLAQUE_PTS := 6
const PLAQUE_DAYS := 21
## r2: $3,500 (was $5,000, out of reach for an average season after the plaque: the last file unseen)
const NEG_COST := 3000
const NEG_PTS := 8
const NEG_DAYS := 7
const SOCIETY_MAX := GIFT_CAP + PLAQUE_PTS + NEG_PTS
const REP_LOAN := 2
const REP_GIFT := 3
const REP_SPONSOR := 3
## r2: reputation from the Society comes only with a loan or gift that still adds to the Nest's name (the
## case's share not full, the piece not shown before) and the sponsorships, and REP_MAX in all: no farming
## the case with a vanful of jugs.
const REP_MAX := 15
## r2: Hazel's morning at the Nest is a morning: she comes before eleven ("before you open up").
const INTRO_BY := 660
## r2: a piece of yours in the case brings people down the hill to the Nest: x CASE_DRAW browsers at your
## booth (BL.mall_factor) while a piece the case hasn't shown before is in it.
const CASE_DRAW := 1.08
## r2: documented pieces ("with its papers") catch a buyer's eye: + PAPERS_EYE interest (BL.valuation).
const PAPERS_EYE := 1.0
## r2: a year's membership (a repeatable sink, a season-year of 84 days at a time): research and archive
## sittings MEMBER_SAVE minutes shorter (members may take the boxes home overnight; Hazel trusts them).
const MEMBER_COST := 300
const MEMBER_SAVE := 30
## r2: the wage book is the answer to Vivian's "my grandmother's name isn't on a single document in this
## town" (w9_vivian_truce.vn, day 58): it opens only after the truce has said so. Dot's sketchbook beat
## (rw9_sketchbook_dot) names Agnes earlier, but the Society keeps its find for after Vivian's own words.
const AGNES_GATE := ["beat_w9_vivian_truce"]
## rw21: "kiln", the works' kiln book (box 14, with the wage book): read once you've dug the rim shard of Agnes
## Thorne's charger at the riverbank (autoload/riverbank.gd: the charger's trail, stage 1 -> 2).
const FILES := ["works", "wages", "where", "nest", "room", "kiln"]
const FILE_TITLES := {"works": "The Works by the Falls", "wages": "The Wage Book", "where": "Where They Went",
	"nest": "The Nest, 1952", "room": "The Painting Room", "kiln": "The Kiln Book"}

# =============================================================================================
# State
# =============================================================================================
## GameState.society: {v, open (day Hazel came), visits, files:{id: day}, docs (pieces researched), loans:[{inst,
## back, d, pts}], given:[{id, name, d, pts}], lent_n, gift_pts, plaque (day paid), plaque_up, neg (day paid),
## news (day of the last returned-loan news)}
static func data() -> Dictionary:
	var d = GameState.society
	if typeof(d) != TYPE_DICTIONARY:
		d = {}
		GameState.society = d
	if not d.has("v"):
		d["v"] = 1
	for k in ["files"]:
		if not d.has(k) or typeof(d[k]) != TYPE_DICTIONARY:
			d[k] = {}
	for k in ["loans", "given"]:
		if not d.has(k) or typeof(d[k]) != TYPE_ARRAY:
			d[k] = []
	for k in ["visits", "docs", "lent_n", "gift_pts"]:
		if not d.has(k):
			d[k] = 0
	return d

## A loaded save's lent pieces come back through JSON: their floats (quality) as the inventory's are.
static func on_load() -> void:
	if typeof(GameState.society) != TYPE_DICTIONARY:
		GameState.society = {}
	for l in data().loans:
		if typeof(l) == TYPE_DICTIONARY and l.get("inst") is Dictionary:
			GameState._fix_inst(l.inst)

static func unlocked() -> bool:
	return int(data().get("open", 0)) > 0

## The morning Hazel comes to the Nest: from FIRST_DAY, the Nest Talked about, a quiet morning (not a story or
## town day), the day not nearly over, not after the season's end unless you're playing on.
static func intro_due() -> bool:
	if unlocked() or GameState.flag("game_over"):
		return false
	if bool(GameState.flags.get("season_over", false)) and not bool(GameState.flags.get("free_play", false)):
		return false
	if GameState.day < FIRST_DAY or MS.tier() < MIN_TIER:
		return false
	if GameState.minutes_left_today() < 120 or GameState.minute > INTRO_BY:
		return false
	return CH.story_day() == ""

## The morning's scene at the hub (hub.gd's morning flow, after Vivian's stall; one big moment a morning): a title
## card, Hazel at the Nest with Dot (data/story/rw19_society.vn "intro"), the pin on the map, a toast.
static func present_intro() -> void:
	await Flourish.play("The Historical Society", "%s  ·  a visitor at the Nest" % Palette.weekday(GameState.day), 1.2)
	await VN.play(SCRIPT, "intro")
	open_now()
	Toast.show_toast("The Historical Society is on your map: Tue, Thu & Sat, 10 AM to 3 PM.", "good", "home", 5.0, "society_open")
	if GameState.autosave_enabled:
		GameState.autosave("society_open")

## Hazel's invitation (the intro scene's `call society open`): the pin goes on the map.
static func open_now() -> void:
	if not unlocked():
		data()["open"] = GameState.day

# =============================================================================================
# Opening hours
# =============================================================================================
static func open_day(d := -1) -> bool:
	if d < 0:
		d = GameState.day
	return GameState.weekday_index(d) in OPEN_DAYS

## The next day it's open (today if it is and there's still time to get there before the doors close).
static func next_open(d := -1) -> int:
	if d < 0:
		d = GameState.day
	for i in range(0, 8):
		if open_day(d + i) and (i > 0 or GameState.minute + TRAVEL < CLOSE):
			return d + i
	return d + 7

## Why you can't go in right now ("" = you can): "locked" (not open to you yet), "night", "day" (not one of
## its days), "late" (you'd arrive after three). Arriving early is fine: you wait on the step till ten.
static func enter_reason(arrive := -1) -> String:
	if not unlocked():
		return "locked"
	if GameState.minutes_left_today() <= 0:
		return "night"
	if not open_day():
		return "day"
	if arrive < 0:
		arrive = GameState.minute + TRAVEL
	if arrive >= CLOSE - DESK_MIN:
		return "late"
	return ""

static func hours_text() -> String:
	return "Tue, Thu & Sat · 10 AM to 3 PM"

## Minutes left before the doors close (from now, or from ten if you're early).
static func left_today() -> int:
	return maxi(0, CLOSE - maxi(GameState.minute, OPEN))

static func research_minutes(d := -1) -> int:
	return (RESEARCH_SAT if dez_in(d) else RESEARCH_MIN) - (MEMBER_SAVE if member() else 0)

## An archive sitting (a story file): FILE_MIN, shorter for a member.
static func file_minutes() -> int:
	return FILE_MIN - (MEMBER_SAVE if member() else 0)

## The season-year a day falls in (1 = the first 84 days; Continue mode's years are 84-day blocks too).
static func year_of(d := -1) -> int:
	if d < 0:
		d = GameState.day
	return (maxi(d, 1) - 1) / 84 + 1

## A paid-up member this season-year (MEMBER_COST, renewed each year: a repeatable sink).
static func member() -> bool:
	return int(data().get("member", 0)) == year_of()

## Saturdays Dez Achebe (the county museum's registrar, one of your booth's regulars) volunteers.
static func dez_in(d := -1) -> bool:
	if d < 0:
		d = GameState.day
	return GameState.weekday_index(d) == 5

# =============================================================================================
# Pieces: what the Society will look at
# =============================================================================================
## Where a piece's where-from comes from: "agnes" / "town" (Larkspur Falls history: Founders' Day's themes),
## "family" (a family's piece from an estate sale, its story on the card), or "" (nothing to look up).
static func local_kind(inst: Dictionary) -> String:
	var id := str(inst.get("id", ""))
	if FD.THEME_AGNES.has(id):
		return "agnes"
	if FD.THEME_TOWN.has(id):
		return "town"
	if str(inst.get("source", "")) == "estate" and str(inst.get("provenance", "")).find("(from ") >= 0:
		return "family"
	return ""

## The house an estate piece came from: "(from the Whitcombe house)" -> "the Whitcombe house".
static func family_of(inst: Dictionary) -> String:
	var p := str(inst.get("provenance", ""))
	var i := p.rfind("(from ")
	if i < 0:
		return ""
	return p.substr(i + 6).trim_suffix(")").strip_edges()

static func is_lark(inst: Dictionary) -> bool:
	var id := str(inst.get("id", ""))
	return id.begins_with("larkspur_") or LK.is_piece(id)

## What a piece is worth as the real thing (the floor for a sitting: no point looking up a $5 mug).
static func worth_as_real(inst: Dictionary) -> int:
	var g := inst.duplicate()
	g["authentic"] = true
	g.erase("hs_doc")
	return ItemDB.market_value(g)

## Why the piece can't go to the Society for `kind` ("research" | "lend" | "give"); "" = it can.
static func block_reason(inst: Dictionary, kind := "research") -> String:
	if inst.is_empty():
		return "Nothing to look at."
	if is_lark(inst):
		return LARK_WHY
	if GameState.is_keepsake(inst):
		return "A keepsake. Not for the Society's shelves."
	if GameState.is_chapter_held(inst):
		return "You're keeping it for someone's story."
	if GameState.is_set_aside(inst):
		return "It's set aside as a gift."
	if bool(inst.get("story", false)) or inst.has("hustle"):
		return "Not one for the archive."
	var uid := str(inst.get("uid", ""))
	if GameState.is_on_bench(uid):
		return "It's on the workshop bench."
	# rw21: a masterwork half restored is in pieces still (autoload/riverbank.gd)
	if load("res://autoload/riverbank.gd").in_pieces(inst):
		return "Half restored: finish it at the workshop first."
	var BL = load("res://scenes/booth/booth_logic.gd")
	if BL.is_listed(uid):
		return "It's listed on Swapline."
	# r2: a piece of a whole set on show stays with its set (DM.held_back's rule); a regular's story piece
	# waits for them (RG.withheld: Lou's dairy sign is Lou's)
	var sid := str(ItemDB.get_def(str(inst.get("id", ""))).get("set_id", ""))
	if sid != "" and BL.shown_uids().has(uid) and BL.whole_sets_shown().has(sid):
		return "It's part of a whole set on show at your booth."
	var RG = load("res://autoload/regulars.gd")
	for cid in RG.ids():
		if RG.withheld(str(cid)) != "" and RG.withheld(str(cid)) == str(inst.get("id", "")):
			return "You're keeping it for %s." % str(BL.cdef(str(cid)).get("name", "one of your regulars"))
	match kind:
		"research":
			# rw21: an invisible restoration can't be read for its history (the mends are hidden)
			if str(load("res://autoload/riverbank.gd").mw_of(inst).get("finish", "")) == "invisible":
				return "Restored past reading: Hazel can't document what she can't see."
			if inst.has("hs_doc"):
				return "Already looked up." if not bool(inst.get("repro_known", false)) else "A known copy."
			if local_kind(inst) == "":
				return "No where-from to look up."
			if bool(inst.get("repro_known", false)):
				return "A known copy."
			if worth_as_real(inst) < RESEARCH_FLOOR:
				return "Too small a thing for a two-hour sitting."
		"lend", "give":
			if bool(inst.get("repro_known", false)) or (inst.has("hs_doc") and bool((inst.hs_doc as Dictionary).get("copy", false))):
				return "A known copy. The case is for the real thing."
			if local_kind(inst) == "" and not inst.has("hs_doc"):
				return "The case shows pieces with a where-from: research it first."
			if worth_as_real(inst) < RESEARCH_FLOOR:
				return "Hazel has a drawer full of those. The case wants something worth the glass."
			if kind == "lend" and not data().loans.is_empty():
				return "One loan at a time: the %s is in the case." % _name(data().loans[0].inst)
			if BL.on_show(inst):
				return "It's in today's showcase."
			if BL.reserved_for_requests().has(uid):
				return "It's put by for a regular's request."
	return ""

## The pieces in your stock the Society would look at for `kind` (blocked ones included: the picker greys them
## with the reason), the most valuable first. Larkspur pieces never appear.
static func candidates(kind := "research") -> Array:
	var out: Array = []
	for it in GameState.inventory:
		if typeof(it) != TYPE_DICTIONARY or is_lark(it):
			continue
		if local_kind(it) != "" or (kind != "research" and it.has("hs_doc")):
			out.append(it)
	out.sort_custom(func(x, y): return worth_as_real(x) > worth_as_real(y))
	return out

static func _name(inst: Dictionary) -> String:
	return str(ItemDB.get_def(str(inst.get("id", ""))).get("name", "piece"))

# =============================================================================================
# Research
# =============================================================================================
## What documented provenance adds to a genuine piece's worth (ItemDB.market_value): DOC_LIFT, DOC_CAP at most.
static func doc_lift(v: float) -> float:
	return minf(v * DOC_LIFT, float(DOC_CAP))

## A sitting: documents a genuine piece (worth more, and you know what) or finds a copy out. The clock runs
## research_minutes(). Returns {ok, copy, note, before, after, why}.
static func research(inst: Dictionary, spend_time := true) -> Dictionary:
	var why := block_reason(inst, "research")
	if why != "":
		return {"ok": false, "why": why}
	var before := ItemDB.market_value(inst)
	var copy := not bool(inst.get("authentic", true))
	var note := find_note(inst, copy)
	inst["hs_doc"] = {"d": GameState.day, "note": note, "copy": copy, "kind": local_kind(inst)}
	if copy:
		inst["repro_known"] = true
	var after := ItemDB.market_value(inst)
	# with its papers, its worth is plain: a tight range round the truth
	inst["appraised"] = true
	inst["est_low"] = maxi(1, _nice(after * 0.94))
	inst["est_high"] = maxi(int(inst.est_low) + 1, _nice(after * 1.06))
	if copy:
		load("res://scenes/booth/booth_logic.gd").copy_found_out(inst)   # (its tag)
	data()["docs"] = int(data().docs) + 1
	GameState.stats["hs_docs"] = int(GameState.stats.get("hs_docs", 0)) + 1
	# r2: "write that on the tag": a tag you let the booth write (tag_auto) follows the papers up; a tag you
	# wrote yourself stays yours
	var retag := 0
	if not copy and bool(inst.get("tag_auto", false)) and int(inst.get("ask_price", 0)) > 0:
		var na: int = load("res://scenes/booth/booth_logic.gd").default_ask(inst)
		if na > int(inst.ask_price):
			inst["ask_price"] = na
			retag = na
	if spend_time:
		GameState.advance_time(research_minutes())
	GameState.inventory_changed.emit()
	return {"ok": true, "copy": copy, "note": note, "before": before, "after": after, "retag": retag, "why": ""}

static func _nice(v: float) -> int:
	return load("res://scenes/booth/booth_logic.gd").nice(v)

## What the archive turns up, in Hazel's words (shown on the item card under "Where from").
## Larkspur Falls history has a line per piece; a family's piece names its house.
const TOWN_NOTES := {
	"postcard_mill": "The Gazette's 1912 photograph of the works from the same bank: the wheel, the drying sheds, the chimney. This card was taken the same summer.",
	"river_landscape": "E. Calloway rented the room over the old ferry office in the 1890s. His sale book lists 'River at dawn, below the works': this one.",
	"souvenir_mug": "Sold at the falls kiosk, 1983 to 1991. The Society has eleven. Hazel says that's ten more than it needs and accessions it anyway.",
	"postcard_falls": "Riverbend Photo-Card Co., Front Street, printed from the 1911 plate. The postmark's the town's own.",
	"postcard_hotel": "The Grand Larkspur Hotel's ballroom opened in 1909 and burned in 1934. This card was sold at its front desk.",
	"postcard_riverboat": "The Gilded Wren ran Sunday cruises from the town landing, 1907 to 1916. Her bell is in the county museum.",
	"postcard_mainstreet": "Main Street from the bridge, 1913. Third from the left: the building that stood where the Nest is now.",
	"steamer_trunk": "The Grand Larkspur Hotel's porters' book has a Tillman trunk with this label going up to room 41, summer 1921.",
	"crestline_oil_sign": "The Gazette's 1951 photograph of Rudd's filling station by the bridge: the same sign, the same dent.",
	"railway_lantern": "The branch line's last train left the Larkspur Falls depot in 1958. The Gazette pictured the guard with a Northline lantern.",
	"patchwork_quilt": "The quilting circle's minute book, 1936: 'a flour-sack quilt for the Harvest Social raffle'. Every family who gave a square is named.",
	"parlor_violin": "The Harvest Social programmes, 1921 to 1960, name the same fiddler every year. His family gave the Society his bow.",
	"merriweather_vol2": "The Halcyon Press printed it in the city, but the author lived on Tannery Row. The clocktower's ours.",
	"cloche_hat": "A milliner on Main Street advertised rose felt cloches in the Gazette every spring of the 1920s.",
	"mahogany_secretary": "Pemberton Cabinetmakers' order book survives. This one went to a house on the hill road in 1824.",
	"signet_ring": "The bird on the crest is the Riverbend Photo-Card Co.'s wren. The founder's family had rings made for the sons.",
	"dairy_enamel_sign": "Bluebell Dairy delivered in Larkspur Falls from 1931 to 1968. The Society has the milk round in a ledger.",
	"agnes_sketchbook": "Initialled A.T., 1927: the painting room's own hand.",
	# rw21: the riverbank's finds (autoload/riverbank.gd)
	"lpw_test_tile": "The works' glaze book has the number scratched on the back: a trial for the green, 1924. Hazel has its brother from the 1911 kiln.",
	"lpw_jug": "Pattern 14 in the works' catalogue, the plain stoneware jug: a second, thrown out for the kiln flaw on its shoulder.",
	"lpw_bowl": "Pattern 31, the mixing bowl the town's kitchens all had. The tip held the ones that came out of the kiln lopsided.",
	"lpw_inkwell": "Made for the schoolhouses in the county. The Society's own schoolhouse has two on its master's desk.",
	"lpw_shard_tray": "Hazel matches the glazes to the works' trial book: the green of 1924, the cream of the war years, two violets from the painting room.",
	"flood_bottle": "Brennan's Mineral Water, bottled on Front Street until the flood of '27 took the bottling shed.",
	"flood_tin_boat": "The Gazette's lost-and-found column, the week after the flood: 'a child's tin steamer, red, gone from a sill on Ferry Street'.",
	"works_urn": "The works' showroom urn: the catalogue's frontispiece, 1926. It stood in the office window until the flood took the window.",
}
const FAMILY_NOTES := [
	"Hazel finds %s in the Gazette: a wedding notice, two christenings and a prize marrow. The piece is in a 1950s photograph of their front room.",
	"%s: the Gazette's small ads, the church rolls and a 1940s street directory agree. The piece stood in that house for three generations.",
	"Dez finds %s in the county museum's donor files: the family lent the museum a christening gown in 1972. The piece is in the photograph they sent with it.",
	"The 1930s street directory puts %s where the family said, and the Gazette's obituary for the grandmother mentions this very piece.",
]
const COPY_NOTES := [
	"No record anywhere. And the mark's wrong for the date: it's a later copy.",
	"Nothing in the files. Hazel turns it over, frowns at the mark and fetches a catalogue: a copy, made decades after the real ones.",
]

static func find_note(inst: Dictionary, copy := false) -> String:
	var h := absi(hash(str(inst.get("uid", "")) + str(inst.get("id", ""))))
	if copy:
		return COPY_NOTES[h % COPY_NOTES.size()]
	var id := str(inst.get("id", ""))
	if TOWN_NOTES.has(id):
		return str(TOWN_NOTES[id])
	var fam := family_of(inst)
	if fam == "":
		fam = "the family it came from"
	var t := str(FAMILY_NOTES[h % FAMILY_NOTES.size()])
	if dez_in() == false and t.begins_with("Dez"):
		t = str(FAMILY_NOTES[(h + 1) % FAMILY_NOTES.size()])
	return (t % fam).substr(0, 1).to_upper() + (t % fam).substr(1)

# =============================================================================================
# Loans and gifts: the Society's share of the Nest's name
# =============================================================================================
## Points a piece is worth to the Society: 1 under $150, 2 under $500, 3 from $500 (as the real thing; the case
## takes nothing under RESEARCH_FLOOR). A gift x2.
static func gift_points(inst: Dictionary, give := false) -> int:
	var v := worth_as_real(inst)
	var p := 1 if v < 150 else (2 if v < 500 else 3)
	return p * (2 if give else 1)

## What lending (or giving) this piece adds to the Nest's name now, after the cap. A piece the case has shown
## before (hs_shown) adds nothing more on loan, and only the gift's extra when given: no lending the same jug
## round to the cap.
static func points_for(inst: Dictionary, give := false) -> int:
	var p := gift_points(inst, give) - (gift_points(inst) if inst.has("hs_shown") else 0)
	return mini(maxi(0, p), gift_room())

## What a loan or a gift could still add (the cap's room): for the card.
static func gift_room() -> int:
	return maxi(0, GIFT_CAP - int(data().gift_pts))

## r2: Hazel checks every piece that comes to her desk for the case (lend or give): a copy is found out there
## and then (a known copy, its note on the card), turned away, no points, no reputation; the desk's half hour
## is spent all the same. Returns {} for a piece that passes, else the refusal.
static func _desk_check(inst: Dictionary, spend_time: bool) -> Dictionary:
	if bool(inst.get("authentic", true)):
		return {}
	var note := find_note(inst, true)
	load("res://scenes/booth/booth_logic.gd").copy_found_out(inst)
	inst["hs_doc"] = {"d": GameState.day, "note": note, "copy": true, "kind": local_kind(inst)}
	GameState.stats["hs_caught"] = int(GameState.stats.get("hs_caught", 0)) + 1
	if spend_time:
		GameState.advance_time(DESK_MIN)
	GameState.inventory_changed.emit()
	return {"ok": false, "copy": true, "note": note, "pts": 0, "why": "Hazel found it out at the desk: a later copy. The case is for the real thing."}

## Reputation from the Society, REP_MAX in all (r2): returns what was actually added.
static func _rep(n: int) -> int:
	var got := mini(maxi(0, n), maxi(0, REP_MAX - int(data().get("rep", 0))))
	if got > 0:
		data()["rep"] = int(data().get("rep", 0)) + got
		GameState.add_reputation(got)
	return got

## Lends a piece to the case for LOAN_DAYS: out of your stock until it comes back. The clock runs DESK_MIN.
## Hazel checks it first (_desk_check). A loan that adds to the Nest's name earns REP_LOAN when it's home; a
## piece the case hasn't shown before brings people down the hill to your booth while it's in (CASE_DRAW).
static func lend(inst: Dictionary, spend_time := true) -> Dictionary:
	var why := block_reason(inst, "lend")
	if why != "":
		return {"ok": false, "why": why}
	var caught := _desk_check(inst, spend_time)
	if not caught.is_empty():
		return caught
	var pts := points_for(inst)
	var uid := str(inst.uid)
	var kept: Dictionary = inst
	var draw := not inst.has("hs_shown")
	GameState.remove_item(uid, "society", "lent to the Historical Society")
	data().loans.append({"inst": kept, "back": GameState.day + LOAN_DAYS, "d": GameState.day, "pts": pts, "rep": pts > 0, "draw": draw})
	data()["lent_n"] = int(data().lent_n) + 1
	_add_points(pts)
	if spend_time:
		GameState.advance_time(DESK_MIN)
	return {"ok": true, "pts": pts, "back": GameState.day + LOAN_DAYS, "draw": draw}

## Gives a piece to the Society for good. The clock runs DESK_MIN. Hazel checks it first (_desk_check).
## Reputation only while it still adds to the Nest's name (REP_GIFT, REP_MAX in all).
static func give(inst: Dictionary, spend_time := true) -> Dictionary:
	var why := block_reason(inst, "give")
	if why != "":
		return {"ok": false, "why": why}
	var caught := _desk_check(inst, spend_time)
	if not caught.is_empty():
		return caught
	var pts := points_for(inst, true)
	GameState.remove_item(str(inst.uid), "society", "given to the Historical Society")
	data().given.append({"id": str(inst.get("id", "")), "name": _name(inst), "d": GameState.day, "pts": pts})
	_add_points(pts)
	var rep := _rep(REP_GIFT) if pts > 0 else 0
	GameState.stats["hs_given"] = int(GameState.stats.get("hs_given", 0)) + 1
	if spend_time:
		GameState.advance_time(DESK_MIN)
	return {"ok": true, "pts": pts, "rep": rep}

static func _add_points(n: int) -> void:
	data()["gift_pts"] = mini(GIFT_CAP, int(data().gift_pts) + maxi(0, n))
	_sync_standing()

## The Society's row in the Mall Standing: loans and gifts (capped) plus the sponsorships.
static func points() -> int:
	var n := mini(GIFT_CAP, int(data().get("gift_pts", 0)))
	if int(data().get("plaque", 0)) > 0:
		n += PLAQUE_PTS
	if int(data().get("neg", 0)) > 0:
		n += NEG_PTS
	return mini(n, SOCIETY_MAX)

static func _sync_standing() -> void:
	if points() > 0:
		MS.add_standing("partner", points(), KEY)

## The piece in the case now ({} when none).
static func on_loan() -> Dictionary:
	return data().loans[0] if not data().loans.is_empty() else {}

## r2: browsers at your booth on day d from the piece in the Society's case (BL.mall_factor): CASE_DRAW while
## a piece the case hadn't shown before is in it, else 1.0.
static func case_factor(d := -1) -> float:
	if typeof(GameState.society) != TYPE_DICTIONARY or GameState.society.is_empty():
		return 1.0
	if d < 0:
		d = GameState.day
	for l in data().loans:
		if typeof(l) == TYPE_DICTIONARY and bool(l.get("draw", false)) and d >= int(l.get("d", 0)) and d < int(l.get("back", 0)):
			return CASE_DRAW
	return 1.0

## A loan comes home (its day reached): back in your stock, "shown at the Historical Society" (r2: shown,
## not documented: documenting is a research sitting's job), reputation +REP_LOAN if the loan added to the
## Nest's name. Returns the piece.
static func return_loan(l: Dictionary, recalled := false) -> Dictionary:
	var inst: Dictionary = l.get("inst", {})
	data().loans.erase(l)
	if inst.is_empty():
		return {}
	inst["hs_shown"] = GameState.day
	# straight back into the stockroom (not add_item: it was never sold, so no new purchase on the books)
	GameState.inventory.append(inst)
	GameState.inventory_changed.emit()
	if not recalled and bool(l.get("rep", int(l.get("pts", 0)) > 0)):
		_rep(REP_LOAN)
	return inst

## r2: "Ask Hazel for it back": the piece in the case comes home now (Founders' Day, a buyer, the season's
## end). Its points stay; the loan's reputation is forfeit. The clock runs DESK_MIN. Returns the piece.
static func recall(spend_time := true) -> Dictionary:
	var l := on_loan()
	if l.is_empty():
		return {}
	var inst := return_loan(l, true)
	if spend_time:
		GameState.advance_time(DESK_MIN)
	return inst

## r2: a town day (Founders' Day, the Window Walk) inside a loan's fortnight: the picker warns when the piece
## would tell that crowd a story (FD.theme_of). Returns the event's name or "".
static func misses_town_day(inst: Dictionary, from := -1) -> String:
	if from < 0:
		from = GameState.day
	if FD.theme_of(str(inst.get("id", ""))).is_empty():
		return ""
	for ev in FD.EV:
		var nd := int(FD.next_day(from, str(ev)))
		if nd >= from and nd < from + LOAN_DAYS:
			return str(FD.EV[ev].name)
	return ""

## "Tuesday (day 66)": when a loan comes home (r2: a bare weekday is ambiguous a fortnight out).
static func day_text(d: int) -> String:
	return "%s (day %d)" % [Palette.weekday(d), d]

# =============================================================================================
# The archive
# =============================================================================================
static func file_read(id: String) -> bool:
	return data().files.has(id)

## Whether file `id` can be read now (in order: each needs the one before it, plus its own story gate).
static func file_gate(id: String) -> bool:
	match id:
		"works":
			return true
		"wages":
			return file_read("works") and FR.gate_open(AGNES_GATE)
		"where":
			return file_read("works")
		"nest":
			return file_read("where") and MS.tier() >= 2
		"room":
			return file_read("works") and int(data().get("neg", 0)) > 0 and GameState.day >= int(data().neg) + NEG_DAYS
		"kiln":
			return file_read("wages") and load("res://autoload/riverbank.gd").kiln_ready()
	return false

## The next file the boxes have for you ("" = nothing new: the Larkspur file only).
static func file_due() -> String:
	# rw21 r2: the kiln book first when you've come with the charger's rim shard (Hazel goes straight to box 14)
	if not file_read("kiln") and file_gate("kiln"):
		return "kiln"
	for id in FILES:
		if not file_read(id) and file_gate(id):
			return str(id)
	return ""

## Why there's no archive sitting today ("" = there is).
static func archive_reason() -> String:
	if CH.story_day() != "":
		return "Hazel's on the front desk today: the boxes another day."
	if file_due() == "" and leads_waiting().is_empty():
		return "Nothing new in the boxes yet."
	return ""

## Before a file's scene plays: the flags its branches read (r2: file_nest knows if the Nest is on the
## county's register already, MS Landmark).
static func prep_file(id: String) -> void:
	if id == "nest":
		GameState.flags["hs_landmark"] = 1 if MS.tier() >= 3 else 0

static func read_file(id: String, spend_time := true) -> void:
	data().files[id] = GameState.day
	if id == "wages":
		GameState.flags["hs_agnes"] = GameState.day
	if id == "room":
		GameState.flags["hs_room"] = GameState.day
	if id == "kiln":
		load("res://autoload/riverbank.gd").cg_kiln()
	if spend_time:
		GameState.advance_time(file_minutes())

## Rosalind's Larkspur file, brought up to date: the pieces out there whose next stop isn't written down yet.
static func leads_waiting() -> Array:
	var out: Array = []
	for id in LK.PIECES:
		var e := LK.entry(id)
		if str(e.get("state", "")) == "elsewhere" and str(e.get("next", "")) != "" and not bool(e.get("heard", false)):
			out.append(str(id))
	return out

## Writes a lead into the notebook (the same as asking June, Marisol, Benny or Gus). r2: ONE lead a sitting
## (the piece due to move soonest), so the Society is no one-hour stop for every friend's hint at once.
## Returns the pieces heard ([] or [id]).
static func leads() -> Array:
	var w := leads_waiting()
	if w.is_empty():
		return []
	w.sort_custom(func(a, b): return int(LK.entry(str(a)).get("next_at", 0)) < int(LK.entry(str(b)).get("next_at", 0)))
	var id := str(w[0])
	LK.chains().hear(id)
	return [id] if bool(LK.entry(id).get("heard", false)) else []

# =============================================================================================
# Support the Society: the late-game sinks
# =============================================================================================
static func sponsor_cost(kind: String) -> int:
	match kind:
		"plaque": return PLAQUE_COST
		"member": return MEMBER_COST
	return NEG_COST

static func sponsored(kind: String) -> bool:
	if kind == "member":
		return member()
	return int(data().get("plaque" if kind == "plaque" else "neg", 0)) > 0

## Why you can't sponsor it now ("" = you can). kind: "plaque" | "neg" | "member" (a year's membership).
static func sponsor_reason(kind: String) -> String:
	if not kind in ["plaque", "neg", "member"]:
		return "No such thing."
	if sponsored(kind):
		return "Paid up for the year. Thank you." if kind == "member" else "Done. Thank you."
	if not file_read("works"):
		return "Read the works' file first."
	if GameState.money < sponsor_cost(kind):
		return "It's %s." % Palette.money_str(sponsor_cost(kind))
	return ""

static func sponsor(kind: String, spend_time := true) -> bool:
	if sponsor_reason(kind) != "":
		return false
	var what := "the plaque at the works" if kind == "plaque" else ("a year's membership" if kind == "member" else "the glass negatives")
	if not GameState.spend(sponsor_cost(kind), "The Historical Society: %s" % what):
		return false
	if kind == "member":
		data()["member"] = year_of()
		data()["member_n"] = int(data().get("member_n", 0)) + 1
	else:
		data()["plaque" if kind == "plaque" else "neg"] = GameState.day
		_rep(REP_SPONSOR)
	GameState.stats["hs_sponsored"] = int(GameState.stats.get("hs_sponsored", 0)) + sponsor_cost(kind)
	_sync_standing()
	if spend_time:
		GameState.advance_time(DESK_MIN)
	return true

## The plaque's words (the scene and the toast read it). With the wage book read (after the truce: hs_agnes),
## Agnes Thorne is named as the painting room's head. r2: the plaque honours the works' people; the set's own
## credit ("Painted by Agnes Thorne") is the case card's at the Nest (ending.vn), and stays Vivian's to see.
static func plaque_words() -> String:
	if GameState.flags.has("hs_agnes"):
		return "LARKSPUR POTTERY WORKS. Its potters and its painters worked here, by the falls. Agnes Thorne kept the painting room."
	return "LARKSPUR POTTERY WORKS. Its potters and its painters worked here, by the falls."

# =============================================================================================
# The night: loans come home, the plaque goes up
# =============================================================================================
## GameState.end_day (after the day rolls over): returns the morning's lines (toasts at the hub).
static func night() -> Array:
	var out: Array = []
	if typeof(GameState.society) != TYPE_DICTIONARY or GameState.society.is_empty():
		return out
	for l in data().loans.duplicate():
		if GameState.day >= int(l.get("back", 0)):
			var r0 := int(data().get("rep", 0))
			var inst := return_loan(l)
			if not inst.is_empty():
				var got := int(data().get("rep", 0)) - r0
				out.append("Hazel brought the %s back from the Society's case: shown at the Historical Society.%s" % [_name(inst), (" Reputation +%d" % got) if got > 0 else ""])
	var pq := int(data().get("plaque", 0))
	if pq > 0 and int(data().get("plaque_up", 0)) <= 0 and GameState.day >= pq + PLAQUE_DAYS:
		data()["plaque_up"] = GameState.day
		out.append("The plaque is up at the old works by the falls. Hazel sent a photograph.")
	return out

## What's on loan, gone and paid for, in a line (the venue's foot).
static func record_line() -> String:
	var bits: Array = []
	var l := on_loan()
	if not l.is_empty():
		bits.append("In the case: the %s, back %s" % [_name(l.inst), day_text(int(l.back))])
	if int(data().lent_n) > 0:
		bits.append("%d lent" % int(data().lent_n))
	if not data().given.is_empty():
		bits.append("%d given" % data().given.size())
	return "  ·  ".join(bits)

## VN hook: `call society open`.
static func hook(args: Array) -> void:
	if args.is_empty():
		return
	match str(args[0]):
		"open":
			open_now()
