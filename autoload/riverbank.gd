extends RefCounted
## Rework step 21: the riverbank dig below the falls, masterworks (multi-day restorations) and Agnes Thorne's
## lost charger ("RB"). Not an autoload: a static helper over GameState.riverbank (saved). The venue is
## scenes/venues/riverbank/riverbank.gd (the bank and its plots, and a sitting's grid); the restorations are
## the workshop's (scenes/workshop/ws_masterwork.gd); the scenes are data/story/rw21_riverbank.vn.
##
## THE BANK. Below the falls, where the Larkspur Pottery Works stood. The works ran on after the flood of '27,
## smaller, until it closed; the flood took the painting room's lower floor and everything on its sills, and the
## works' tip (its heap of broken seconds and kiln rubbish) has spilled down the bank ever since. Hazel Kowalczyk's
## Society has the county's leave to sift it; she sends a volunteer's card to the Nest for you.
## Opens: the morning Dot hands you Hazel's card (intro_due(): from FIRST_DAY, once Vivian's truce has played
## (TRUCE) and the Society has asked you up (HS.unlocked()); a quiet morning (CH.story_day()), before INTRO_BY;
## Continue mode any later morning). Then a pin on the hub map at the falls.
## The river decides the day (river(d), seeded by the save and the day: same every replay): "low" (dig from 8 AM
## till the light goes at LIGHT_END), "rising" (the dam upstream lets water through some time after noon:
## rise_at(d), never said to the minute; when it comes the sitting's over and you climb out), "high" (the bank's
## under: closed). TRAVEL there and back. Never on the season's finale days (CH.story_day() "finale").
##
## THE PLOTS (PLOTS): four stretches of the bank, each with what it tends to give. A sitting on a plot is a 6 x 3
## grid of squares (sit_begin): each square shows a sign on the surface (a glint of glaze, a dark stain, plain silt)
## that leans towards what's under it (SIGN_ODDS: a hint, never a promise). Dig a square with the trowel
## (TROWEL_MIN, quick, but a fragile find can chip: CHIP) or the brush (BRUSH_MIN, slow, safe). Squares hold silt,
## shards (SHARDS_PER_TRAY make a sorted tray, a sellable piece), or a piece (the works' seconds and the flood's
## leavings: FINDS, worth $25-110 as found, muddy). What a plot holds falls off by what you take out of it (r2:
## TAKE_PIECE / TAKE_SHARD, at least TAKE_FLOOR a sitting; a thinner stretch shows fewer glints: GLINT_THIN);
## r2, a small deduction game: a dug square's walls point at the neighbours with a whole find in them (hints()),
## the probe (PROBE_MIN, PROBES a sitting) tells solid / gritty / soft, and on a rising day the water creeps up the
## bottom row before it comes (creep()). A sitting resumes if you leave and come back the same day, and ends with
## the day (settle(): a reload or a night can't deal the same grid twice).
## a high-water day turns the bank over and puts a little back (RICH_FLOOD, never above RICH_CAP), and each new
## season-year's spring floods more (RICH_YEAR). Nothing farms: a dug-out plot is a poor sitting.
##
## MASTERWORKS (MW): a few pieces too far gone for the repair bench, restored over days in three stages at the
## workshop (stage_opts, mw_start, job_done): wash and consolidate; rebuild (slow and sure, or quick and rougher);
## finish (honest: the mends show, and the Historical Society can document it; or invisible: it looks new, which
## the city's saleroom marks down: INVISIBLE_HW). Each stage costs materials (a share of what it'll be worth),
## hands-on time, and a bench slot for its days. Three of them:
##   the works' exhibition urn ("works_urn"): broken in the bank below the kiln shed (the "kiln" plot, from its
##     second sitting: URN_SITTING), found once;
##   a restorer's lot at Hartwell's ("wreck"): once a season-year, at the sale on WRECK_FIRST (+84 a year): a
##     star piece water-damaged in a basement, sold as seen (hartwells.gd lot kind "wreck");
##   Agnes Thorne's charger ("charger"): the trail below.
## A finished masterwork (not a keepsake) is a star piece at home (hartwells.gd is_star: the draw, a collector's
## call); the urn and the charger tell Founders' Day the pottery's story (FD.THEME_AGNES).
##
## AGNES'S LOST CHARGER (data().cg, stage 0..6; for thorough players; all of it after Vivian's truce and the wage
## book, so nothing here gets ahead of her own words or the Society's first find):
##   0 -> 1  the rim shard: at the painting-room steps ("steps"), once the wage book's been read (flags.hs_agnes):
##           violets in threes, and on the back, in brush, "...orne".
##   1 -> 2  the kiln book (the Society's archive file "kiln", box 14 with the wage book): one charger, Miss Thorne's
##           own, for the county show, set on the painting-room sill to cool the day the river came up.
##   2 -> 3  Vivian (a morning at the Nest, vivian_due()): Agnes's diary (and the sketchbook's double page, if you
##           traded it to her) say which sill: the third window, where she always painted. The remaining FRAGS - 1
##           pieces now lie under the third window's columns of the steps' grid (WINDOW_COLS), all in the next
##           sitting there (r2: a shorter trail, so most engaged players see it home in a season).
##   3 -> 4  the pieces, dug (at most FRAGS_PER_SITTING a sitting; a trowel can chip one: a mark on the mend, never a
##           failure). With all FRAGS: the charger, in pieces, in your stock (a keepsake while it's being mended).
##   4 -> 5  restored, as any masterwork.
##   5 -> 6  the morning after: what becomes of it (payoff_due(); rw21_riverbank.vn "charger_home"): give it to
##           Vivian ("vivian"); a stand of its own by the Nest's case, beside the set's place, with a pencil card
##           till the set's whole (r2: the lettered card is the set's moment, ending.vn) ("case": the Nest's name
##           +CASE_PTS, a partner row; never shown again at Founders' Day: on_stand()); or Vivian buys it, at what
##           it's worth, without haggling ("sold"). It is NOT a Larkspur piece: not in the set, not in the registry, nothing
##           about the set's completion or its chase changes.
## No friendship warmth anywhere here. No reputation either, except the charger's case (standing).
## Old saves: no `riverbank` -> {} (nothing opened; the card comes the next due morning).
##   RB.unlocked(); RB.intro_due(); RB.river(d); RB.enter_reason(); RB.sit_begin(p); RB.dig(i, tool); RB.sit_end();
##   RB.mw_of(inst); RB.stage_opts(inst); RB.mw_start(inst, k); RB.job_done(job); RB.vivian_due(); RB.payoff_due();
##   RB.charger(branch); RB.night() -> lines; RB.wreck_sale(d)

const LK := preload("res://autoload/larkspur.gd")
const MS := preload("res://autoload/mall_standing.gd")
const CH := preload("res://autoload/chapters.gd")

const KEY := "riverbank"
const SCRIPT := "rw21_riverbank"
const BG := "riverbank"
## Two days after Vivian's truce (w9_vivian_truce, day 58) and the morning after Hartwell's catalogue can come:
## one new place at a time.
const FIRST_DAY := 60
const TRUCE := "beat_w9_vivian_truce"
const INTRO_BY := 660
const TRAVEL := 25
const FINALE_LINE := "Not this weekend. The whole town's somewhere else."
## The bank from eight; the light goes off the water at six.
const OPEN := 480
const LIGHT_END := 1080
const TROWEL_MIN := 10
const BRUSH_MIN := 25
const COLS := 6
const ROWS := 3
## A trowel on a fragile find: this chance of a chip (a find's condition -CHIP_COND; a charger piece's mend shows).
const CHIP := 0.35
const CHIP_COND := 22
const SHARDS_PER_TRAY := 6
## What a plot gives falls by what you take out of it (r2: by value, not by squares turned, so brushing only the
## glints and walking off doesn't leave a stretch fresh): each whole find (a piece, the urn, a piece of the
## charger) TAKE_PIECE off its richness, each shard square TAKE_SHARD; a sitting that digs anything at all takes at
## least TAKE_FLOOR (the ground's turned over), at most TAKE_MAX. A high-water day puts RICH_FLOOD back (to RICH_CAP
## at most); a new season-year's spring floods bring it to RICH_YEAR.
const TAKE_PIECE := 0.11
const TAKE_SHARD := 0.025
const TAKE_FLOOR := 0.12
const TAKE_MAX := 0.6
## A thinner stretch shows less on its surface (the easy glints went first): a find's chance of a glint is
## x (GLINT_THIN + (1 - GLINT_THIN) x richness).
const GLINT_THIN := 0.4
## r2: the probe (a steel rod pushed into the silt): PROBE_MIN a go, PROBES a sitting. It says "solid" over a whole
## find (always) or a stone (PROBE_STONE of plain silt), "gritty" over shards, "soft" over silt.
const PROBE_MIN := 4
const PROBES := 6
const PROBE_STONE := 0.15
## r2: on a rising day the water creeps up the bank before it comes: from CREEP_FROM minutes before, a wet line on
## the bottom row; from CREEP_ROW before, the bottom row's under (no digging it). Nobody says the minute.
const CREEP_FROM := 60
const CREEP_ROW := 30
const RICH_FLOOD := 0.2
const RICH_CAP := 0.7
const RICH_YEAR := 0.85
## The river: chance of a high-water day (closed) and a rising one (water after noon), per day.
const P_HIGH := 0.14
const P_RISING := 0.18
const RISE_FROM := 720
const RISE_TO := 960

## The plots: name, the blurb, the find odds per square (fresh: x the plot's richness), the finds' weights.
const PLOTS := {
	"tip": {"hint": "Plenty of shards; now and then a whole piece the works threw out.", "name": "The works' tip", "short": "The tip", "blurb": "The works' heap of broken seconds and kiln rubbish, spilled down the bank. Plenty of shards; now and then a whole piece the works threw out.",
		"piece": 0.18, "shard": 0.46, "finds": {"lpw_test_tile": 3, "lpw_jug": 2, "lpw_bowl": 2, "lpw_inkwell": 1}, "dark": 0.1},
	"kiln": {"hint": "Saggar lids, test tiles, and big green-glazed curves.", "name": "Below the kiln shed", "short": "The kiln end", "blurb": "Where the kiln shed stood, on the bend. Saggar lids, kiln spurs, test tiles, and big green-glazed curves, as if something large broke here.",
		"piece": 0.13, "shard": 0.42, "finds": {"lpw_test_tile": 3, "lpw_inkwell": 1, "lpw_jug": 1}, "dark": 0.1},
	"steps": {"hint": "Painted shards turn up here: violets, mostly.", "name": "The painting-room steps", "short": "The steps", "blurb": "Stone steps into the river, under where the painting room's windows were. Painted shards turn up here: violets, mostly.",
		"piece": 0.12, "shard": 0.46, "finds": {"lpw_test_tile": 2, "lpw_bowl": 1, "lpw_inkwell": 1}, "dark": 0.08},
	"race": {"hint": "The flood of '27 left the town's things in it: bottles, tin.", "name": "The old mill race", "short": "The mill race", "blurb": "The silted channel that turned the works' wheel. The flood of '27 left the town's things in it: bottles, tin, odds and ends.",
		"piece": 0.18, "shard": 0.16, "finds": {"flood_bottle": 3, "flood_tin_boat": 1, "lpw_jug": 1}, "dark": 0.45},
}
const PLOT_ORDER := ["tip", "kiln", "steps", "race"]
## What a sign on the surface leans towards: P(sign | what's under it). Glint = a wink of glaze or glass; dark =
## a stain of rust, wood or old iron.
const SIGN_ODDS := {
	"piece": {"glint": 0.5, "dark": 0.2},
	"frag": {"glint": 0.7, "dark": 0.05},
	"urn": {"glint": 0.8, "dark": 0.05},
	"shard": {"glint": 0.34, "dark": 0.06},
	"silt": {"glint": 0.1, "dark": 0.2},
}
## A find as dug: its condition range (the trowel chips it further: CHIP), and the mud on it. r2: a find that
## showed no glint lay deeper, and the silt kept it better (FIND_COND_DEEP): the probe and the scatter pay.
const FIND_COND := [36, 68]
const FIND_COND_DEEP := [52, 86]
const FIND_DIRT := [70, 92]
const FINDS := ["lpw_test_tile", "lpw_jug", "lpw_bowl", "lpw_inkwell", "lpw_shard_tray", "flood_bottle", "flood_tin_boat"]

## Masterworks: what each is, where it's from, its starting state.
const MW := {
	"urn": {"item": "works_urn", "cond": 12, "dirt": 80, "q": 0.72, "from": "Dug from the bank below the works' kiln shed, in pieces."},
	"charger": {"item": "agnes_charger", "cond": 14, "dirt": 75, "q": 0.82, "from": "Agnes Thorne's charger, 1927, made for the county show and set on the painting-room sill to cool the day the river came up. Dug from the bank below the works in %d pieces."},
	"wreck": {"item": "", "cond": 16, "dirt": 70, "q": 0.6, "from": "A restorer's lot from Hartwell's: water-damaged in a basement on the coast road, sold as seen."},
}
## The urn turns up on this sitting at the kiln end (and every one after, until it's dug).
const URN_SITTING := 2
## The restorer's lot: the Hartwell's sale on this day, and every 84 days after (a season-year); the piece by year.
const WRECK_FIRST := 74
const WRECK_IDS := ["pemberton_sideboard", "bellweather_regulator"]
## What the room bids on a restorer's lot: this share of what it'd be worth restored (the trade knows the work).
const WRECK_ROOM := 0.5
## The three stages. Each option: bench days, hands-on minutes, materials (a share of the restored worth), and
## what it does to the condition. r2: the materials are a real cost (about 17-20% of the restored worth over the
## three stages, the conservator's way about a third more), and the finish is a real choice:
##   honest     cheaper, a day; the mends show (a lower condition), but the Historical Society can document it (its
##              worth +HS.DOC_LIFT, to HS.DOC_CAP) and the city's saleroom takes it at full worth;
##   invisible  dearer, two days; it looks new (a higher condition): the booth, Founders' Day and Pip's private
##              collectors (her calls) pay for what they see, but the saleroom's catalogue marks it down
##              (INVISIBLE_HW: "extensively restored") and Hazel can't document what she can't see.
## The rebuild can go to the conservator in the city (Pip's man): a third of what it'll be worth, a day, a quarter
## hour of yours, and the best rebuild there is.
const STAGES := [
	{"key": "wash", "title": "Wash and consolidate", "opts": [
		{"k": "wash", "label": "Wash it and glue the loose bits", "days": 1, "hands": 45, "cost": 0.05, "cond": 10,
			"line": "A day on the bench while the consolidant cures."}]},
	{"key": "rebuild", "title": "Rebuild", "opts": [
		{"k": "slow", "label": "Slow and sure", "days": 2, "hands": 60, "cost": 0.08, "cond": 40,
			"line": "Two days: every fill set and sanded before the next."},
		{"k": "quick", "label": "Push on", "days": 1, "hands": 60, "cost": 0.06, "cond": 28,
			"line": "A day, and it'll be rougher where you hurried."},
		{"k": "pro", "label": "Send it to the conservator", "days": 1, "hands": 15, "cost": 0.3, "cond": 44,
			"line": "Pip's man in the city: back in a day, better than you'd manage. He charges like it."}]},
	{"key": "finish", "title": "Finish", "opts": [
		{"k": "honest", "label": "Honest finish: the mends show", "days": 1, "hands": 45, "cost": 0.04, "cond": 17,
			"line": "Fine lines where it broke. Hazel can document it; the city's saleroom takes it at full worth."},
		{"k": "invisible", "label": "Invisible finish: it looks new", "days": 2, "hands": 60, "cost": 0.07, "cond": 30,
			"line": "Worth more to anyone who buys with their eyes. The saleroom marks it down, and Hazel can't document it."}]},
]
const MW_COND_MAX := 95
## A chipped piece (a trowel's slip): this much off the finished condition, each.
const CHIP_MARK := 4
## The city saleroom on an invisible restoration ("extensively restored", the catalogue says): x this.
const INVISIBLE_HW := 0.8

## Agnes's charger: in this many pieces; at most FRAGS_PER_SITTING turn up a sitting (after Vivian's word), under
## the third window (the steps' grid columns WINDOW_COLS).
const FRAGS := 4
const FRAGS_PER_SITTING := 3
const WINDOW_COLS := [2, 3]
## The charger in the Nest's case: the Nest's name (a partner row, MS.PARTNERS "charger").
const CASE_PTS := 6
const STAGE_NAMES := ["Not begun", "The rim shard", "The kiln book", "The third window", "Gathering the pieces", "Restoring", "Restored", "Home"]

# =============================================================================================
# State
# =============================================================================================
## GameState.riverbank: {v, open (the day the card came), visits, plots: {id: {n (sittings), last (day), rich}},
## sit: {plot, d, grid:[{c (silt|shard|piece|frag|urn), id, sign, dug, chip, got}], n}, shards, trays, finds,
## found (what they were worth as found), urn (day found), cg: {stage, frags:[{d, chip}], shard_d, kiln_d,
## window_d, mw_d, to, d}, mws (masterworks finished), spent (materials), last_wreck (year)}
static func data() -> Dictionary:
	var d = GameState.riverbank
	if typeof(d) != TYPE_DICTIONARY:
		d = {}
		GameState.riverbank = d
	if not d.has("v"):
		d["v"] = 1
	for k in ["plots", "cg"]:
		if not d.has(k) or typeof(d[k]) != TYPE_DICTIONARY:
			d[k] = {}
	for k in ["visits", "shards", "trays", "finds", "found", "mws", "spent"]:
		if not d.has(k):
			d[k] = 0
	var cg: Dictionary = d.cg
	if not cg.has("stage"):
		cg["stage"] = 0
	if not cg.has("frags") or typeof(cg.frags) != TYPE_ARRAY:
		cg["frags"] = []
	return d

static func on_load() -> void:
	if typeof(GameState.riverbank) != TYPE_DICTIONARY:
		GameState.riverbank = {}
	# (JSON brings ints back as floats: the grid's flags are read with int()/bool() everywhere)
	# r2: a sitting saved on an earlier day is over (the save was made on the bank; the app closed there)
	settle()

static func unlocked() -> bool:
	return typeof(GameState.riverbank) == TYPE_DICTIONARY and int(GameState.riverbank.get("open", 0)) > 0

static func _f() -> Dictionary:
	return GameState.flags

static func playing_on() -> bool:
	return not bool(_f().get("season_over", false)) or bool(_f().get("free_play", false))

static func _hs() -> GDScript:
	return load("res://autoload/society.gd")

## The morning Dot hands you Hazel's card: from FIRST_DAY, after the truce, the Society open to you; a quiet
## morning (not a story or town day), before eleven.
static func intro_due() -> bool:
	if unlocked() or GameState.flag("game_over") or not playing_on():
		return false
	if GameState.day < FIRST_DAY or not bool(_f().get(TRUCE, false)):
		return false
	if not _hs().unlocked():
		return false
	if GameState.minutes_left_today() < 120 or GameState.minute > INTRO_BY:
		return false
	return CH.story_day() == ""

static func present_intro() -> void:
	await Flourish.play("The Riverbank", "%s  ·  a card from Hazel" % Palette.weekday(GameState.day), 1.2)
	await VN.play(SCRIPT, "intro")
	open_now()
	Toast.show_toast("The riverbank below the falls is on your map: dig when the river's low.", "good", "home", 5.0, "riverbank_open")
	if GameState.autosave_enabled:
		GameState.autosave("riverbank_open")

## The bank's picture: its third window lit once Vivian has named it (the charger trail's third stage on).
static func bg_name() -> String:
	return BG + "_lit" if cg_stage() >= 3 else BG

static func open_now() -> void:
	if not unlocked():
		data()["open"] = GameState.day

## VN hook: call riverbank <what> [arg]
static func hook(args: Array) -> void:
	if args.is_empty():
		return
	match str(args[0]):
		"open":
			open_now()
		"window":
			cg_window()
		"charger":
			if args.size() > 1:
				charger(str(args[1]))

# =============================================================================================
# The river and the hours
# =============================================================================================
static func _rng(salt: String) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash("%s|rb|%s" % [str(GameState.stats.get("run_id", "")), salt])
	return r

## "low" | "rising" | "high" on day d (the same every replay of a save). The day the card comes is always low,
## and so is the day after a high one (the water's going down).
static func river(d := -1) -> String:
	if d < 0:
		d = GameState.day
	if unlocked() and d == int(data().open):
		return "low"
	var r := _rng("river|%d" % d)
	var x := r.randf()
	if x < P_HIGH:
		# (never two high days running)
		var r0 := _rng("river|%d" % (d - 1))
		if r0.randf() < P_HIGH:
			return "rising"
		return "high"
	if x < P_HIGH + P_RISING:
		return "rising"
	return "low"

## When the water comes up on a rising day (a minute of the day; LIGHT_END otherwise).
static func rise_at(d := -1) -> int:
	if d < 0:
		d = GameState.day
	if river(d) != "rising":
		return LIGHT_END
	var r := _rng("rise|%d" % d)
	return int(round(r.randf_range(float(RISE_FROM), float(RISE_TO)) / 5.0)) * 5

## The bank's day ends: the light, or the water on a rising day.
static func day_end(d := -1) -> int:
	return mini(LIGHT_END, rise_at(d))

## r2: no oracle. On a rising day the line says "after noon" in the morning and "any time" after it; the minute
## itself is never shown (on the bank you watch the water creep up the bottom row: creep()).
static func river_line(d := -1) -> String:
	if d < 0:
		d = GameState.day
	match river(d):
		"high":
			return "High water: the bank's under today."
		"rising":
			if d == GameState.day and GameState.minute >= RISE_FROM:
				return "Water rising: it's due any time now. Watch the bottom row."
			return "Water rising: the dam lets go some time after noon. Dig the morning."
	return "Low water: dig till the light goes at six."

## The rising day's short word (the hub's status, the top bar): "Water after noon" / "Water any time".
static func rise_word() -> String:
	return "Water any time" if GameState.minute >= RISE_FROM else "Water after noon"

## Why there's no digging at all on day d ("" = there is): "finale" or "high".
static func day_reason(d := -1) -> String:
	if d < 0:
		d = GameState.day
	if CH.story_day(d) == "finale":
		return "finale"
	return "high" if river(d) == "high" else ""

## Why you can't go now ("" = you can): "locked", "night", "high" (the bank's under), "finale" (the season's last
## weekend is the story's), "late" (you'd get there with under half an hour of light left). r2: a rising day never
## says "late" by the water's minute (no oracle): you may drive down and find it up (the venue: "water").
static func enter_reason(arrive := -1) -> String:
	if not unlocked():
		return "locked"
	if GameState.minutes_left_today() <= 0:
		return "night"
	var why := day_reason()
	if why != "":
		return why
	if arrive < 0:
		arrive = GameState.minute + TRAVEL
	if maxi(arrive, OPEN) + 30 > LIGHT_END:
		return "late"
	return ""

## Minutes of light left today (from now, or from eight if you're early). On a rising day the water may come
## first: nobody says when (water_up()).
static func left_today() -> int:
	return maxi(0, LIGHT_END - maxi(GameState.minute, OPEN))

## The water's come up today (a rising day, past the minute).
static func water_up() -> bool:
	return river() == "rising" and GameState.minute >= rise_at()

static func next_low(from := -1) -> int:
	if from < 0:
		from = GameState.day
	for i in range(0, 10):
		if day_reason(from + i) == "" and (i > 0 or from != GameState.day or (enter_reason() == "" and not water_up())):
			return from + i
	return from + 1

static func year_of(d := -1) -> int:
	if d < 0:
		d = GameState.day
	return (maxi(d, 1) - 1) / 84 + 1

# =============================================================================================
# The plots
# =============================================================================================
static func plot(pid: String) -> Dictionary:
	var ps: Dictionary = data().plots
	if not ps.has(pid) or typeof(ps[pid]) != TYPE_DICTIONARY:
		ps[pid] = {"n": 0, "last": 0, "rich": 1.0}
	return ps[pid]

## How much a plot still holds today (0..1): its own stored figure, the floods since its last sitting put back
## (RICH_FLOOD each, to RICH_CAP), and a new season-year's spring (to RICH_YEAR).
static func richness(pid: String, d := -1) -> float:
	if d < 0:
		d = GameState.day
	var p := plot(pid)
	var r := float(p.get("rich", 1.0))
	var last := int(p.get("last", 0))
	if last <= 0:
		return r
	if year_of(d) > year_of(last):
		r = maxf(r, RICH_YEAR)
	var floods := 0
	for x in range(last + 1, d):
		if river(x) == "high":
			floods += 1
	if floods > 0 and r < RICH_CAP:
		r = minf(RICH_CAP, r + RICH_FLOOD * floods)
	return r

## A stretch dug today (its sitting over): one sitting a stretch a day. The sitting still open on it isn't "dug".
static func dug_today(pid: String) -> bool:
	if int(plot(pid).get("last", 0)) != GameState.day or int(plot(pid).get("n", 0)) <= 0:
		return false
	var s := sitting()
	return s.is_empty() or str(s.plot) != pid

## Why a sitting can't begin on plot pid now ("" = it can; the sitting still open on it resumes).
static func plot_reason(pid: String) -> String:
	if not PLOTS.has(pid):
		return "Not a stretch of this bank."
	if dug_today(pid):
		return "You've dug this stretch today. Leave it for the river."
	if water_up():
		return "The water's up. Another day."
	if GameState.minute + PROBE_MIN > LIGHT_END:
		return "Not enough light left."
	return ""

## The plot's state in words (the plot card).
static func plot_state(pid: String) -> String:
	var p := plot(pid)
	var n := int(p.get("n", 0))
	var r := richness(pid)
	var s := sitting()
	if not s.is_empty() and str(s.plot) == pid:
		return "Your sitting's still open here"
	if n == 0:
		return "Untouched"
	if r >= 0.66:
		return "The river's turned it over" if n > 0 and r > float(p.get("rich", 1.0)) + 0.01 else "Dug once: still good"
	if r >= 0.4:
		return "Dug %s: thinner now" % _times(n)
	return "Dug %s: picked over" % _times(n)

static func _times(n: int) -> String:
	return "once" if n == 1 else ("twice" if n == 2 else "%d times" % n)

## The story's mark on a plot (or ""): where the painting room stood, the third window, something big at the kiln end.
static func plot_note(pid: String) -> String:
	match pid:
		"steps":
			var st := cg_stage()
			if st == 3:
				return "Vivian's third window: the pieces are under it."
			if st >= 1 and st < 3:
				return "Where the rim shard came up."
			if GameState.flags.has("hs_agnes"):
				return "Agnes Thorne's painting room stood above here."
		"kiln":
			if int(data().get("urn", 0)) <= 0 and int(plot("kiln").get("n", 0)) >= 1:
				return "Big green-glazed curves: something large broke here."
	return ""

# =============================================================================================
# A sitting
# =============================================================================================
## A sitting left open on an earlier day (the app closed on the bank, a save made mid-sitting, a night gone by)
## is over: what was dug counts, the stretch's richness falls (sit_end). GameState.load_game (on_load), the night
## (night()), the venue and sit_begin all settle it first, so an open sitting never outlives its day.
static func settle() -> void:
	if typeof(GameState.riverbank) != TYPE_DICTIONARY or not GameState.riverbank.has("sit"):
		return
	var s = GameState.riverbank.get("sit")
	if typeof(s) != TYPE_DICTIONARY or s.is_empty():
		GameState.riverbank.erase("sit")
		return
	if int(s.get("d", 0)) != GameState.day:
		_close(s)

## Begins a sitting on plot `pid`, or resumes the one still open on it today (r2: re-entering after a save, a load
## or the back button never lays a fresh grid). Lays out today's grid (seeded by the save, the plot and the
## sitting), with the story's finds placed. The sitting counts against the stretch from its first square: the plot's
## sittings and day are written now, so the same grid can't be dealt twice. Returns the sitting.
static func sit_begin(pid: String) -> Dictionary:
	settle()
	var cur := sitting()
	if not cur.is_empty():
		if str(cur.plot) == pid and not bool(cur.get("water", false)):
			return cur
		sit_end()
	var p := plot(pid)
	var prev := {"n": int(p.get("n", 0)), "last": int(p.get("last", 0)), "rich": float(p.get("rich", 1.0))}
	var n := int(p.get("n", 0)) + 1
	var rich := richness(pid)
	var r := _rng("grid|%s|%d|%d" % [pid, n, GameState.day])
	var pd: Dictionary = PLOTS[pid]
	var grid: Array = []
	for i in COLS * ROWS:
		var c := "silt"
		var id := ""
		var x := r.randf()
		if x < float(pd.piece) * rich:
			c = "piece"
			id = _pick_find(pd.finds, r)
		elif x < (float(pd.piece) + float(pd.shard)) * rich:
			c = "shard"
		grid.append({"c": c, "id": id, "sign": "", "dug": false, "chip": false, "probe": ""})
	# the story's finds
	if pid == "kiln" and int(data().get("urn", 0)) <= 0 and n >= URN_SITTING:
		_place(grid, "urn", r, [])
	if pid == "steps":
		var st := cg_stage()
		if st == 0 and GameState.flags.has("hs_agnes"):
			_place(grid, "frag", r, [])
		elif st == 3:
			var left := FRAGS - (data().cg.frags as Array).size()
			for k in mini(FRAGS_PER_SITTING, left):
				_place(grid, "frag", r, WINDOW_COLS)
	# the signs on the surface (a thinner stretch shows less: GLINT_THIN)
	var thin := GLINT_THIN + (1.0 - GLINT_THIN) * clampf(rich, 0.0, 1.0)
	for g in grid:
		var odds: Dictionary = SIGN_ODDS.get(str(g.c), SIGN_ODDS.silt)
		var gl := float(odds.glint) * (thin if str(g.c) in ["piece", "shard"] else 1.0)
		var dark := float(odds.dark)
		if str(g.c) == "silt" or str(g.c) == "piece":
			dark = maxf(dark, float(pd.get("dark", 0.1)) * (1.4 if str(g.c) == "piece" and str(g.id).begins_with("flood_") else 0.8))
		var y := r.randf()
		g["sign"] = "glint" if y < gl else ("dark" if y < gl + dark else "plain")
	# the probe's stones (fixed with the grid: the same stone answers the same way twice)
	for g in grid:
		g["stone"] = str(g.c) == "silt" and r.randf() < PROBE_STONE
	var s := {"plot": pid, "d": GameState.day, "grid": grid, "n": n, "got": [], "shards": 0, "chips": 0, "water": false,
		"probes": 0, "rich": rich, "prev": prev}
	# (the stretch's sitting is spoken for now: a reload or a walk away can't deal it again)
	p["n"] = n
	p["last"] = GameState.day
	p["rich"] = snappedf(rich, 0.001)
	data()["sit"] = s
	return s

static func _pick_find(w: Dictionary, r: RandomNumberGenerator) -> String:
	var tot := 0.0
	for k in w:
		tot += float(w[k])
	var x := r.randf() * tot
	for k in w:
		x -= float(w[k])
		if x <= 0.0:
			return str(k)
	return str(w.keys()[0])

## Puts a story find in a square (in one of `cols` if given), over whatever was there.
static func _place(grid: Array, c: String, r: RandomNumberGenerator, cols: Array) -> void:
	var cand: Array = []
	for i in grid.size():
		if str(grid[i].c) in ["frag", "urn"]:
			continue
		if cols.is_empty() or cols.has(i % COLS):
			cand.append(i)
	if cand.is_empty():
		return
	var i: int = cand[r.randi() % cand.size()]
	grid[i]["c"] = c
	grid[i]["id"] = ""

static func sitting() -> Dictionary:
	if typeof(GameState.riverbank) != TYPE_DICTIONARY:
		return {}
	var s = GameState.riverbank.get("sit", {})
	if typeof(s) != TYPE_DICTIONARY or s.is_empty() or int(s.get("d", 0)) != GameState.day:
		return {}
	return s

static func tool_min(tool: String) -> int:
	if tool == "probe":
		return PROBE_MIN
	return BRUSH_MIN if tool == "brush" else TROWEL_MIN

## A whole find (what the probe calls solid and the scatter points to).
static func _solid(g: Dictionary) -> bool:
	return str(g.get("c", "")) in ["piece", "frag", "urn"]

## The squares next to square i (left, right, up, down), in that order.
static func neighbours(i: int) -> Array:
	var out: Array = []
	var x := i % COLS
	var y := i / COLS
	if x > 0:
		out.append(i - 1)
	if x < COLS - 1:
		out.append(i + 1)
	if y > 0:
		out.append(i - COLS)
	if y < ROWS - 1:
		out.append(i + COLS)
	return out

## r2: what a dug square tells you about the squares round it: the scatter of glaze and grit in its walls leans
## towards each neighbour with a whole find in it (dug or not). [] before it's dug.
static func hints(i: int) -> Array:
	var s := sitting()
	if s.is_empty() or i < 0 or i >= (s.grid as Array).size() or not bool(s.grid[i].dug):
		return []
	var out: Array = []
	for j in neighbours(i):
		if _solid(s.grid[j]):
			out.append(j)
	return out

## r2: the creeping water on a rising day: 0 (dry) .. 1 (the bottom row's under), by the clock. Always 0 on a low
## day. It starts CREEP_FROM minutes before the water comes; nobody tells you the minute, you watch the line.
static func creep() -> float:
	if river() != "rising":
		return 0.0
	var ra := rise_at()
	var from := ra - CREEP_FROM
	if GameState.minute <= from:
		return 0.0
	return clampf(float(GameState.minute - from) / float(CREEP_FROM - CREEP_ROW), 0.0, 1.0)

## The bottom row's under (creep() reached 1).
static func row_under(i: int) -> bool:
	return i / COLS == ROWS - 1 and creep() >= 1.0

## Why square i can't be dug (or probed) with `tool` now ("" = it can).
static func dig_reason(i: int, tool := "trowel") -> String:
	var s := sitting()
	if s.is_empty():
		return "Pick a stretch of bank first."
	if bool(s.get("water", false)) or water_up():
		return "The water's up. Climb out."
	if i < 0 or i >= (s.grid as Array).size():
		return "Not on the bank."
	if bool(s.grid[i].dug):
		return "Already dug."
	if row_under(i):
		return "The river's over that row now."
	if tool == "probe":
		if str(s.grid[i].get("probe", "")) != "":
			return "You've probed that one: %s." % probe_word(str(s.grid[i].probe))
		if int(s.get("probes", 0)) >= PROBES:
			return "That's your %d probes for this sitting: your back says so." % PROBES
	if GameState.minute + tool_min(tool) > LIGHT_END:
		return "Not enough light left for that."
	return ""

static func probe_word(p: String) -> String:
	match p:
		"solid":
			return "something solid"
		"gritty":
			return "gritty: shards"
	return "soft: silt"

## r2: the probe on square i: PROBE_MIN minutes, no digging; "solid" (a whole find, or a stone), "gritty"
## (shards), "soft" (silt). Returns {ok, probe, why, water}.
static func probe(i: int, spend_time := true) -> Dictionary:
	var why := dig_reason(i, "probe")
	if why != "":
		return {"ok": false, "why": why}
	var s := sitting()
	if river() == "rising" and GameState.minute + PROBE_MIN > rise_at():
		if spend_time:
			GameState.advance_time(maxi(0, rise_at() - GameState.minute))
		s["water"] = true
		return {"ok": false, "water": true, "why": "The water's coming up the steps. You climb out with what you've got."}
	if spend_time:
		GameState.advance_time(PROBE_MIN)
	var g: Dictionary = s.grid[i]
	var p := "soft"
	if _solid(g) or bool(g.get("stone", false)):
		p = "solid"
	elif str(g.c) == "shard":
		p = "gritty"
	g["probe"] = p
	s["probes"] = int(s.get("probes", 0)) + 1
	return {"ok": true, "probe": p, "why": ""}

## Digs square i. The clock runs the tool's minutes (on a rising day the water may come first: the sitting's
## over, the square undug). Returns {ok, c, id, inst, shards, chip, frag, water, why, hints}.
static func dig(i: int, tool := "trowel", spend_time := true) -> Dictionary:
	var why := dig_reason(i, tool)
	if why != "" or tool == "probe":
		return {"ok": false, "why": why if why != "" else "That's the probe: it doesn't dig."}
	var s := sitting()
	var m := tool_min(tool)
	var ra := rise_at()
	if river() == "rising" and GameState.minute + m > ra:
		# the water comes while you're at it
		if spend_time:
			GameState.advance_time(maxi(0, ra - GameState.minute))
		s["water"] = true
		return {"ok": false, "water": true, "why": "The water's coming up the steps. You climb out with what you've got."}
	if spend_time:
		GameState.advance_time(m)
	var g: Dictionary = s.grid[i]
	g["dug"] = true
	var r := _rng("dig|%s|%d|%d|%d" % [str(s.plot), int(s.n), i, GameState.day])
	var fragile := _solid(g)
	var chip := tool != "brush" and fragile and r.randf() < CHIP
	g["chip"] = chip
	var out := {"ok": true, "c": str(g.c), "id": str(g.id), "chip": chip, "shards": 0, "inst": {}, "frag": false, "i": i,
		"deep": str(g.sign) != "glint"}
	match str(g.c):
		"shard":
			var k := 1 + (1 if r.randf() < 0.35 else 0)
			s["shards"] = int(s.shards) + k
			out["shards"] = k
			_add_shards(k)
		"piece":
			var inst := _find_inst(str(g.id), str(s.plot), chip, r, str(g.sign) != "glint")
			GameState.add_item(inst)
			(s.got as Array).append(str(inst.uid))
			data()["finds"] = int(data().finds) + 1
			data()["found"] = int(data().found) + ItemDB.market_value(inst)
			out["inst"] = inst
		"urn":
			var u := _mint_mw("urn", "works_urn", 1 if chip else 0)
			data()["urn"] = GameState.day
			(s.got as Array).append(str(u.uid))
			out["inst"] = u
		"frag":
			out["frag"] = true
			_got_frag(chip)
			if cg_stage() == 4:
				out["inst"] = charger_inst()
	if chip:
		s["chips"] = int(s.chips) + 1
	out["hints"] = hints(i)
	GameState.stats["rb_squares"] = int(GameState.stats.get("rb_squares", 0)) + 1
	return out

static func _add_shards(k: int) -> void:
	var d := data()
	d["shards"] = int(d.shards) + k
	while int(d.shards) >= SHARDS_PER_TRAY:
		d["shards"] = int(d.shards) - SHARDS_PER_TRAY
		d["trays"] = int(d.trays) + 1
		var r := _rng("tray|%d" % int(d.trays))
		var t := ItemDB.make_instance("lpw_shard_tray", "riverbank", r, 0.1)
		if t.is_empty():
			continue
		t["authentic"] = true
		t["condition"] = 92
		t["dirt"] = 25
		t["source"] = "riverbank"
		t["provenance"] = "Shards from the bank below the Larkspur Pottery Works, washed and sorted on a tray: glazes, kiln marks, a violet or two."
		t["paid"] = 0
		GameState.add_item(t)

## A find as it comes out of the bank: genuine (you dug it), muddy, as sound as the river left it.
static func _find_inst(id: String, pid: String, chip: bool, r: RandomNumberGenerator, deep := false) -> Dictionary:
	var inst := ItemDB.make_instance(id, "riverbank", r, 0.0)
	inst["authentic"] = true
	inst["repro_known"] = false
	var cr: Array = FIND_COND_DEEP if deep else FIND_COND
	inst["condition"] = clampi(r.randi_range(int(cr[0]), int(cr[1])) - (CHIP_COND if chip else 0), 8, 100)
	inst["dirt"] = r.randi_range(FIND_DIRT[0], FIND_DIRT[1])
	inst["source"] = "riverbank"
	inst["paid"] = 0
	inst["provenance"] = "Dug from the riverbank below the works (%s), day %d." % [str(PLOTS[pid].short).to_lower(), GameState.day]
	if chip:
		inst["provenance"] += " A fresh chip where the trowel caught it."
	return inst

## What a sitting took out of its stretch (r2: by value): TAKE_PIECE a whole find, TAKE_SHARD a shard square,
## TAKE_FLOOR at least once anything's dug, TAKE_MAX at most. 0 if nothing was dug.
static func taken(s: Dictionary) -> float:
	var t := 0.0
	var dug := 0
	for g in s.get("grid", []):
		if not bool(g.dug):
			continue
		dug += 1
		if _solid(g):
			t += TAKE_PIECE
		elif str(g.c) == "shard":
			t += TAKE_SHARD
	if dug == 0:
		return 0.0
	return clampf(t, TAKE_FLOOR, TAKE_MAX)

## Ends today's sitting: the plot's richness falls by what it gave, the visit's tally. Returns {plot, got: [uids],
## shards, chips, water, dug}.
static func sit_end() -> Dictionary:
	settle()
	var s := sitting()
	if s.is_empty():
		return {}
	return _close(s)

static func _close(s: Dictionary) -> Dictionary:
	var pid := str(s.plot)
	var p := plot(pid)
	var dug := 0
	for g in s.grid:
		if bool(g.dug):
			dug += 1
	if dug > 0:
		var r0 := float(s.get("rich", p.get("rich", 1.0)))
		p["rich"] = snappedf(r0 * (1.0 - taken(s)), 0.001)
		p["n"] = maxi(int(p.get("n", 0)), int(s.get("n", 1)))
		p["last"] = maxi(int(p.get("last", 0)), int(s.get("d", GameState.day)))
		GameState.stats["rb_sittings"] = int(GameState.stats.get("rb_sittings", 0)) + 1
	else:
		# nothing dug: the stretch is as it was (the same grid waits for you: it's seeded by the sitting)
		var prev = s.get("prev", {})
		if typeof(prev) == TYPE_DICTIONARY and not prev.is_empty() and int(p.get("n", 0)) == int(s.get("n", 0)):
			p["n"] = int(prev.n)
			p["last"] = int(prev.last)
			p["rich"] = float(prev.rich)
	data().erase("sit")
	return {"plot": pid, "got": s.got, "shards": int(s.shards), "chips": int(s.chips), "water": bool(s.get("water", false)), "dug": dug}

# =============================================================================================
# Masterworks
# =============================================================================================
static func mw_of(inst: Dictionary) -> Dictionary:
	var m = inst.get("mw", null)
	return m if typeof(m) == TYPE_DICTIONARY else {}

static func is_mw(inst: Dictionary) -> bool:
	return not mw_of(inst).is_empty()

static func mw_stage(inst: Dictionary) -> int:
	return int(mw_of(inst).get("stage", 0))

static func mw_done(inst: Dictionary) -> bool:
	return is_mw(inst) and mw_stage(inst) >= STAGES.size()

## r2: THE guard: a masterwork still in pieces (a stage or more to go) is nobody's to buy, show, give, list or
## consign: GameState.not_for_sale (the booth, Dot, the regulars' requests and standing orders, Vivian, the
## favours), Hartwell's consign_reason, Swapline's can_list, the booth's pick_item, the gift and set-aside pickers,
## the Society's desk and Founders' Day all read this one test.
static func in_pieces(inst: Dictionary) -> bool:
	return not inst.is_empty() and is_mw(inst) and not mw_done(inst)

## r2: Agnes's charger on its stand by the Nest's case (charger("case")): the Nest's name already counts it (a
## partner row), so Founders' Day can't show it again.
static func on_stand(inst: Dictionary) -> bool:
	return inst.has("cg_case")

## A finished masterwork that's for sale (hartwells.gd is_star: the draw, a collector's call).
static func star_piece(inst: Dictionary) -> bool:
	return mw_done(inst) and not GameState.is_keepsake(inst)

## A masterwork in the making, from what it was.
static func _mint_mw(kind: String, id: String, chips: int, n_pieces := 0) -> Dictionary:
	var md: Dictionary = MW[kind]
	var r := _rng("mw|%s|%s" % [kind, id])
	var inst := ItemDB.make_instance(id, "riverbank", r, 0.0)
	inst["quality"] = float(md.q)
	inst["authentic"] = true
	inst["repro_known"] = false
	inst["condition"] = int(md.cond)
	inst["dirt"] = int(md.dirt)
	inst["source"] = "riverbank"
	inst["paid"] = 0
	var fr := str(md.from)
	inst["provenance"] = fr % n_pieces if fr.find("%d") >= 0 else fr
	inst["mw"] = {"kind": kind, "stage": 0, "chips": chips, "finish": "", "d": GameState.day}
	GameState.add_item(inst)
	return inst

## What a masterwork will be worth restored (the materials are a share of it): its worth at condition 85, clean.
static func restored_worth(inst: Dictionary) -> int:
	var g := inst.duplicate(true)
	g["condition"] = 85
	g["dirt"] = 0
	g.erase("hs_doc")
	return ItemDB.market_value(g)

## The options for the masterwork's next stage ([] when it's done): each {k, label, days, hands, cost ($), cond, line}.
static func stage_opts(inst: Dictionary) -> Array:
	var st := mw_stage(inst)
	if not is_mw(inst) or st >= STAGES.size():
		return []
	var rv := restored_worth(inst)
	var out: Array = []
	for o in STAGES[st].opts:
		var c: Dictionary = (o as Dictionary).duplicate()
		c["cost"] = maxi(10, int(round(float(rv) * float(o.cost) / 5.0)) * 5)
		out.append(c)
	return out

static func stage_title(inst: Dictionary) -> String:
	var st := mw_stage(inst)
	return str(STAGES[st].title) if st < STAGES.size() else "Restored"

## Why the next stage can't start now ("" = it can).
static func mw_reason(inst: Dictionary, k := "") -> String:
	if not is_mw(inst):
		return "Not a masterwork."
	if mw_done(inst):
		return "Restored."
	var WS = load("res://scenes/workshop/ws_common.gd")
	if GameState.is_on_bench(str(inst.get("uid", ""))):
		return "It's on the bench."
	if GameState.minutes_left_today() <= 0:
		return "It's past nine. The lamp's off until tomorrow."
	if WS.free_slots() <= 0:
		return "The bench is full. A stage needs a slot for its days."
	for o in stage_opts(inst):
		if k == "" or str(o.k) == k:
			if GameState.money < int(o.cost):
				return "The materials are %s." % Palette.money_str(int(o.cost))
			if GameState.minutes_left_today() < int(o.hands):
				return "Not enough of the day left for the hands-on part."
			return ""
	return "No such way."

## Starts the next stage with option k: pays the materials, spends the hands-on time, and puts the piece on the
## bench for the stage's days (a "masterwork" job; job_done() moves it on). Returns {ok, why, job}.
static func mw_start(inst: Dictionary, k: String, spend_time := true) -> Dictionary:
	var why := mw_reason(inst, k)
	if why != "":
		return {"ok": false, "why": why}
	var opt := {}
	for o in stage_opts(inst):
		if str(o.k) == k:
			opt = o
	if not GameState.spend(int(opt.cost), "Restoring the %s: %s" % [_name(inst), str(STAGES[mw_stage(inst)].title).to_lower()]):
		return {"ok": false, "why": "The materials are %s." % Palette.money_str(int(opt.cost))}
	data()["spent"] = int(data().spent) + int(opt.cost)
	# (the materials go on what it cost you: the ledger's profit, the booth's floor)
	inst["paid"] = int(inst.get("paid", 0)) + int(opt.cost)
	var m := mw_of(inst)
	m["opt"] = k
	var WS = load("res://scenes/workshop/ws_common.gd")
	if spend_time:
		GameState.advance_time(int(opt.hands))
	var job: Dictionary = WS.add_job(inst, "masterwork", int(opt.days) * 1440)
	job["stage"] = mw_stage(inst)
	job["opt"] = k
	return {"ok": true, "job": job, "why": ""}

## A masterwork stage comes off the bench (GameState._check_jobs): the stage's work shows, the next stage is open.
static func job_done(job: Dictionary) -> void:
	var inst := GameState.get_item(str(job.get("uid", "")))
	if inst.is_empty() or not is_mw(inst):
		return
	var m := mw_of(inst)
	var st := int(m.get("stage", 0))
	if st >= STAGES.size():
		return
	var k := str(job.get("opt", m.get("opt", "")))
	var opt := {}
	for o in STAGES[st].opts:
		if str(o.k) == k:
			opt = o
	if opt.is_empty():
		opt = STAGES[st].opts[0]
	inst["condition"] = clampi(int(inst.condition) + int(opt.cond), 0, MW_COND_MAX)
	if st == 0:
		inst["dirt"] = 6
	m["s%d" % st] = str(opt.k)
	m["stage"] = st + 1
	if st + 1 >= STAGES.size():
		m["finish"] = str(opt.k)
		inst["condition"] = clampi(int(inst.condition) - CHIP_MARK * int(m.get("chips", 0)), 30, MW_COND_MAX)
		inst["dirt"] = 0
		# (r2: restored is restored: the repair bench won't touch it again)
		inst["repaired"] = true
		m["done"] = GameState.day
		inst["provenance"] = str(inst.get("provenance", "")) + (" Restored by you%s." % (", the mends left honest" if str(opt.k) == "honest" else ", invisibly"))
		data()["mws"] = int(data().mws) + 1
		GameState.stats["rb_masterworks"] = int(GameState.stats.get("rb_masterworks", 0)) + 1
		if str(m.get("kind", "")) == "charger" and cg_stage() == 4:
			data().cg["stage"] = 5
			data().cg["mw_d"] = GameState.day
		var news: Array = data().get("news", []) if typeof(data().get("news", [])) == TYPE_ARRAY else []
		news.append("The %s is restored: off the bench, and better than anyone would believe who saw it in the mud." % _name(inst))
		data()["news"] = news
	GameState.inventory_changed.emit()

## r2: why the workshop's ordinary Repair won't touch a masterwork ("" = it isn't one, or it's not finished: the
## Restore card handles that). A finished one is finished: an honest finish stays honest.
static func repair_block(inst: Dictionary) -> String:
	if not mw_done(inst):
		return ""
	return "Restored, and finished %s. It isn't going back under the glue." % ("honest" if str(mw_of(inst).get("finish", "")) == "honest" else "invisibly")

## r2: a stage off the bench, in a line (the workshop's toast): "Stage 1 done: rebuild next." / restored.
static func stage_news(inst: Dictionary) -> String:
	var st := mw_stage(inst)
	if st >= STAGES.size():
		return "The %s is restored." % _name(inst)
	return "The %s: stage %d done. %s next." % [_name(inst), st, str(STAGES[st].title).split(" ")[0].capitalize()]

static func _name(inst: Dictionary) -> String:
	return str(ItemDB.get_def(str(inst.get("id", ""))).get("name", "piece"))

## The masterworks in your stock, in the making or done.
static func masterworks() -> Array:
	var out: Array = []
	for it in GameState.inventory:
		if typeof(it) == TYPE_DICTIONARY and is_mw(it):
			out.append(it)
	return out

## A line for the workshop's info panel: where a masterwork's restoration stands.
static func mw_line(inst: Dictionary) -> String:
	if not is_mw(inst):
		return ""
	var st := mw_stage(inst)
	if st >= STAGES.size():
		return "Masterwork: restored (%s)." % ("the mends honest" if str(mw_of(inst).get("finish", "")) == "honest" else "an invisible finish")
	return "Masterwork, stage %d of %d: %s." % [st + 1, STAGES.size(), str(STAGES[st].title).to_lower()]

## The city saleroom's view of a restoration (hartwells.gd value): an invisible finish is marked down.
static func hw_factor(inst: Dictionary) -> float:
	return INVISIBLE_HW if str(mw_of(inst).get("finish", "")) == "invisible" else 1.0

# =============================================================================================
# The restorer's lot at Hartwell's
# =============================================================================================
## The sale with a restorer's lot: WRECK_FIRST, and the same sale each season-year after.
static func wreck_sale(d: int) -> bool:
	return d >= WRECK_FIRST and (d - WRECK_FIRST) % 84 == 0

static func wreck_id(d: int) -> String:
	return str(WRECK_IDS[((d - WRECK_FIRST) / 84) % WRECK_IDS.size()])

## Makes a lot's piece a restorer's lot (hartwells.gd _house_lot): water-damaged, sold as seen.
static func make_wreck(inst: Dictionary, r: RandomNumberGenerator) -> void:
	var md: Dictionary = MW.wreck
	inst["condition"] = int(md.cond) + r.randi_range(-2, 3)
	inst["dirt"] = int(md.dirt) + r.randi_range(-5, 8)
	inst["quality"] = float(md.q)
	inst["mw"] = {"kind": "wreck", "stage": 0, "chips": 0, "finish": "", "d": 0}
	inst["provenance"] = str(md.from)

# =============================================================================================
# Agnes's charger
# =============================================================================================
static func cg() -> Dictionary:
	return data().cg

static func cg_stage() -> int:
	if typeof(GameState.riverbank) != TYPE_DICTIONARY or GameState.riverbank.is_empty():
		return 0
	return int(cg().get("stage", 0))

static func _got_frag(chip: bool) -> void:
	var c := cg()
	(c.frags as Array).append({"d": GameState.day, "chip": chip})
	if int(c.stage) == 0:
		c["stage"] = 1
		c["shard_d"] = GameState.day
		GameState.flags["cg_shard"] = GameState.day
	elif int(c.stage) == 3 and (c.frags as Array).size() >= FRAGS:
		var chips := 0
		for f in c.frags:
			if bool(f.get("chip", false)):
				chips += 1
		var inst := _mint_mw("charger", "agnes_charger", chips, FRAGS)
		inst["keepsake"] = true
		c["stage"] = 4
		c["uid"] = str(inst.uid)
		GameState.flags["cg_pieces"] = GameState.day

## The charger in your stock (in pieces, being mended, or restored), or {}.
static func charger_inst() -> Dictionary:
	var u := str(cg().get("uid", ""))
	return GameState.get_item(u) if u != "" else {}

## The Society's archive: the kiln book (HS file "kiln") is there for you once you have the rim shard.
static func kiln_ready() -> bool:
	return cg_stage() >= 1

## The kiln book read (HS.read_file "kiln").
static func cg_kiln() -> void:
	var c := cg()
	if int(c.stage) == 1:
		c["stage"] = 2
		c["kiln_d"] = GameState.day

## Vivian's morning at the Nest: the kiln book read (a day or more ago), a quiet morning, before eleven.
static func vivian_due() -> bool:
	if cg_stage() != 2 or GameState.flag("game_over") or not playing_on():
		return false
	if GameState.day <= int(cg().get("kiln_d", 0)):
		return false
	if GameState.minutes_left_today() < 120 or GameState.minute > INTRO_BY:
		return false
	return CH.story_day() == ""

static func present_vivian() -> void:
	_prep_flags()
	await VN.play(SCRIPT, "charger_vivian")
	cg_window()
	Toast.show_toast("Agnes's charger: the pieces are under the third window, at the painting-room steps.", "story", "star", 5.0, "cg_window")

## Vivian's word: the third window (the remaining pieces lie under it).
static func cg_window() -> void:
	var c := cg()
	if int(c.stage) == 2:
		c["stage"] = 3
		c["window_d"] = GameState.day
		GameState.flags["cg_window"] = GameState.day

## The morning after the charger's restored: what becomes of it.
static func payoff_due() -> bool:
	if cg_stage() != 5 or GameState.flag("game_over") or not playing_on():
		return false
	if GameState.day <= int(cg().get("mw_d", 0)):
		return false
	if charger_inst().is_empty():
		return false
	# (a morning thing: "the morning light" on the bench)
	if GameState.minutes_left_today() < 60 or GameState.minute > INTRO_BY:
		return false
	return CH.story_day() == ""

## What Vivian pays for it, if she buys it (what it's worth, no haggling).
static func cg_price() -> int:
	var inst := charger_inst()
	if inst.is_empty():
		return 0
	return load("res://scenes/booth/booth_logic.gd").nice(float(ItemDB.market_value(inst)))

static func present_payoff() -> void:
	_prep_flags()
	GameState.flags["cg_price"] = cg_price()
	await VN.play(SCRIPT, "charger_home")
	if cg_stage() == 5:
		# (closed without a choice: it waits for the next morning)
		return

## The flags the scenes branch on.
static func _prep_flags() -> void:
	var f := GameState.flags
	var inst := charger_inst()
	f["cg_honest"] = 1 if str(mw_of(inst).get("finish", "")) == "honest" else 0
	f["cg_chips"] = int(mw_of(inst).get("chips", 0))
	f["cg_sk"] = 1 if int(f.get("sk_stage", 0)) >= 4 else 0
	f["cg_afford"] = 1

## The charger's home: "vivian" (given), "case" (the Nest's case, with her name), "sold" (Vivian buys it).
static func charger(branch: String) -> bool:
	if cg_stage() != 5:
		return false
	var inst := charger_inst()
	if inst.is_empty():
		return false
	var c := cg()
	match branch:
		"vivian":
			inst.erase("keepsake")
			GameState.remove_item(str(inst.uid), "vivian", "given to Vivian Thorne")
		"sold":
			var p := cg_price()
			inst.erase("keepsake")
			inst["sold_for"] = p
			GameState.remove_item(str(inst.uid), "vivian", "sold to Vivian Thorne")
			GameState.add_money(p, "Agnes Thorne's charger, to Vivian Thorne")
			c["price"] = p
		"case":
			inst["keepsake"] = true
			inst["cg_case"] = GameState.day
			MS.add_standing("partner", CASE_PTS, "charger")
		_:
			return false
	c["stage"] = 6
	c["to"] = branch
	c["d"] = GameState.day
	GameState.flags["cg_to"] = branch
	GameState.flags["cg_done"] = GameState.day
	GameState.inventory_changed.emit()
	return true

## The trail in a line (the bank's card, the notebook's foot): what you know and what's next. "" before it starts.
static func trail_line() -> String:
	match cg_stage():
		1:
			return "A rim shard from the painting-room steps: violets in threes, and on the back, in brush, \"...orne\". Hazel will know what the works made that big."
		2:
			return "The kiln book says it was on the painting-room sill when the river came. Vivian will know which window."
		3:
			return "Under the third window: %d of %d pieces." % [(cg().frags as Array).size(), FRAGS]
		4:
			return "All %d pieces. On the workshop bench, it could be a charger again." % FRAGS
		5:
			return "Agnes's charger, restored."
		6:
			match str(cg().get("to", "")):
				"vivian":
					return "Agnes's charger is Vivian's now."
				"sold":
					return "Agnes's charger went to Vivian."
				"case":
					return "Agnes's charger stands by the Nest's case, its card in pencil till the set's whole."
	return ""

# =============================================================================================
# The night
# =============================================================================================
## GameState.end_day: the morning's lines (toasts at the hub): masterworks off the bench overnight.
static func night() -> Array:
	if typeof(GameState.riverbank) != TYPE_DICTIONARY or GameState.riverbank.is_empty():
		return []
	var out: Array = []
	# r2: a sitting never outlives its day
	var sit = data().get("sit", {})
	if typeof(sit) == TYPE_DICTIONARY and not sit.is_empty():
		_close(sit)
	elif data().has("sit"):
		data().erase("sit")
	var news = data().get("news", [])
	if typeof(news) == TYPE_ARRAY:
		out.append_array(news)
	data()["news"] = []
	return out

## The venue's foot: what the bank has given you.
static func record_line() -> String:
	var d := data()
	var bits: Array = []
	if int(d.finds) > 0:
		bits.append("%d %s dug" % [int(d.finds), "find" if int(d.finds) == 1 else "finds"])
	if int(d.trays) > 0 or int(d.shards) > 0:
		bits.append("shards: %d trays, %d of %d toward the next" % [int(d.trays), int(d.shards), SHARDS_PER_TRAY])
	return "  ·  ".join(bits)
