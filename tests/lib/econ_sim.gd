extends RefCounted
## Rework step 6: one economy simulator for the whole-season tests (tests/integration_weeks_test.gd,
## tests/rw6_loop_guardrails_test.gd). Not a test itself. It plays GameState's real day loop with the
## real venue stock (thrift racks and floors, June's week, Swapline waves, Gus's units, Marisol's sales),
## the real booth customers and haggles, Dot minding the booth and rent, and counts the hours a routine
## actually spends doing things (sourcing, shifts, the workshop), so routines can be compared per hour.
##
##   var S := preload("res://tests/lib/econ_sim.gd").new()
##   var r := S.play("mixed", 21, 7)   # routine, days, seed -> {money, worth, weeks: [...], hours, ...}
##
## Routines (ROUTINES): the integration players (naive, careless, average, expert) and the guardrail set
## (old_loop, june_only, swap_only, dot_only, mixed, mixed_racks, mixed_june_gus). "expert" and "mixed"
## are the same planner.
## The eye decides how a player reads value: naive (the cheapest things), average (the notebook guide,
## +-30% by feel), expert (true value). Each step rolls its own dice from (seed, day, minute, step), so
## two routines meeting the same browser at the same hour see the same whims.
## rw6 round 2: no perfect information outside the expert's eye for value. Nobody sees the rivals'
## limits at Gus's auction (you bid to your own read of the doorway and can be outbid); Swapline and
## estate haggles land anywhere between the seller's floor and the ask, and some sellers won't budge;
## the guide eye spots about half the reproductions (FAKE_SPOT) and sometimes sends a scammer a
## deposit (SCAM_FALL); booth haggles vary with the player (how far they push, how soon they settle).

const BL := preload("res://scenes/booth/booth_logic.gd")
const DM := preload("res://scenes/booth/dot_minder.gd")
const SA := preload("res://scenes/booth/stock_age.gd")
const RT := preload("res://scenes/booth/retag.gd")
const TData := preload("res://scenes/venues/thrift/thrift_data.gd")
const AntData := preload("res://scenes/venues/antique_store/antique_data.gd")
const VR := preload("res://scenes/hub/venue_rhythm.gd")
const SData := preload("res://scenes/venues/online/swap_data.gd")
const AuData := preload("res://scenes/venues/auction/auction_data.gd")
const EData := preload("res://scenes/venues/estate/estate_data.gd")
const FV := preload("res://autoload/favours.gd")
const FRf := preload("res://autoload/friendship.gd")
const HS := preload("res://autoload/society.gd")
const HW := preload("res://autoload/hartwells.gd")
const RB := preload("res://autoload/riverbank.gd")
const WSc := preload("res://scenes/workshop/ws_common.gd")
const Fix := preload("res://scenes/workshop/ws_fix.gd")

const ROUTINES := ["naive", "careless", "average", "expert", "old_loop", "june_only", "swap_only", "dot_only", "mixed",
	"mixed_racks", "mixed_june_gus", "planner_avg", "trip"]
## Share of reproductions each eye sees through (the thrift's clues, the seller's story): the guide eye
## reads the clues about half the time (a careless player a quarter); the naive eye never looks.
const FAKE_SPOT := {"naive": 0.0, "average": 0.5, "expert": 1.0}
## Chance a scammer's too-good listing gets a deposit sent (lost: the seller never shows).
const SCAM_FALL := {"naive": 0.7, "average": 0.3, "expert": 0.0}

## rw17: the "friendly player": any routine, with friends' favours in use (autoload/favours.gd). The
## friendships themselves aren't simulated here (no chats, visits or gifts): `friends_plan` gives each
## friend's tier by day ({npc: [[day, tier], ...]}, e.g. an average player's pacing from rw13-16), set as
## warmth (never rel(), so no old perk moves) each morning, and the favour is offered a few days after the
## tier allows it (OFFER_LAG, off story days). With favours_on the player: answers Ike's call when the
## piece is worth 1.8x its sticker
## (and collects it on the next thrift trip, or Kindred: it's dropped round), keeps Benny's page full of
## the booth's best-tagged pieces, keeps a request with June (the best margin she can find) and collects at
## Albright's when passing (rw17 round 2: at her finder's fee that's rarely worth it for a flip), takes
## Marisol's preview (the drive and the hour) when there is one (pieces worth 1.3x), keeps Benny's page to
## pieces tagged near the street price (sim tags are), and bids
## harder on the unit Gus nods at. Dot's rate is automatic. (Vivian's second opinion saves appraisal
## time, which the sim doesn't spend.)
var favours_on := false
var friends_plan: Dictionary = {}
## buyers a friend sent, taken (FR.buyer_take)
var fr_buyers := 0
## favour tallies over the run
var fav := {"ike_n": 0, "ike_paid": 0, "ike_val": 0, "june_n": 0, "june_paid": 0, "june_val": 0, "prev_n": 0, "prev_paid": 0,
	"prev_val": 0, "prev_h": 0, "gus_tips": 0, "gus_won": 0}
## rw19: the "Society player": the average routine, plus the Historical Society once Hazel has asked (the
## morning intro_due() says so). On its days (Tue / Thu / Sat) after the morning's sourcing and the workshop:
## drives up (20 min), researches the most valuable piece it can (worth SOC_MIN_RESEARCH+ as the real thing),
## else reads the next file; keeps a piece in the case (the best one that still adds to the Nest's name), and
## pays for the plaque / the negatives once the bank's past SOC_PLAQUE_AT / SOC_NEG_AT. The noon rush is
## missed those days (Dot minds the booth); the after-work rush as usual.
var society_on := false
## r2: false = the same Society player without the sinks (no plaque, negatives or membership): the hours'
## trade-off alone
var society_sinks := true
const SOC_MIN_RESEARCH := 120
const SOC_PLAQUE_AT := 15000
const SOC_NEG_AT := 15000
const SOC_MEMBER_AT := 6000
## back from the Society by a quarter to one: a late-lunch shift still
const SOC_LUNCH_BY := 12 * 60 + 45
var soc := {"visits": 0, "docs": 0, "copies": 0, "lift": 0, "lent": 0, "files": 0, "sunk": 0, "hours": 0.0, "leads": 0, "caught": 0, "member": 0}
## rw20: the "Hartwell's player": the average routine, plus Hartwell's once its catalogue has come (the morning
## intro_due() says so). On a sale day, after the morning's sourcing, it goes instead of the lunch rush, if it has
## a piece worth the city (it'd tag it HW_CONSIGN_AT+ by its own eye) or the bank to shop (HW_SHOP_AT): views
## the star and fine lots (VIEW_MIN each), bids on what its read says is a bargain (all in at most HW_MARGIN of
## its read's middle: the booth's tags carry the margin), sits the sale, consigns up to three pieces at the desk
## (before the sale if there's time, else after; 80% reserve), and drives
## home for the after-work rush. Pieces it wins go to the booth like any other (the big ones sit in its
## stock at what it paid).
## r2: weekly sales (67, 74, 81). A star lot: when it has none and the bank to spare (HW_STAR_AT after the lot),
## it bids on the cheaper star lot up to its read's middle all in (HW_STAR_MARGIN) and puts it on its shelves
## (the draw); a collector's call it takes when the offer nets more than it paid (else keeps it, as a player
## who likes the draw would).
var hartwells_on := false
## r2: Founders' Day (day 77) held in the morning with the showcase that does most for the mall's name
## (FD.best_picks), each visitor's offer taken when it beats what the piece cost. Off by default (the older
## guardrails don't hold it); the rw20 econ test turns it on for both sides of every comparison.
var fd_on := false
var fdt := {"held": 0, "offers": 0, "taken": 0, "net": 0, "star": 0}
## "full" | "idle" (goes, sits the sale, does nothing: the trip's own cost) | "shop" (buys only) | "sell" (consigns only)
var hw_mode := "full"
const HW_CONSIGN_AT := 250
const HW_SHOP_AT := 6000
const HW_MARGIN := 0.95
## ...and only what the mall's customers could pay for (the star lots are for collectors, not a booth)
const HW_BOOTH_MAX := 1200
const HW_STAR_AT := 9000
const HW_STAR_MARGIN := 1.05
var hw_star_at := HW_STAR_AT
var hw_star_margin := HW_STAR_MARGIN
var hwt := {"visits": 0, "cons": 0, "sold": 0, "net": 0, "cost": 0, "bought": 0, "spent": 0, "worth_in": 0, "caught": 0, "fees": 0, "hours": 0.0, "lots_viewed": 0,
	"stars": 0, "star_spent": 0, "calls": 0, "calls_net": 0, "calls_kept": 0}
## rw21: the "digging player" (dig_on; with society_on, since the bank opens with the Society): the average routine
## plus the riverbank once Hazel's card has come (RB.intro_due()). On a day without Hartwell's or the Society,
## after the morning's sourcing and the workshop, it goes instead of the lunch rush when the bank's worth it (the
## best stretch still RB_GO_RICH rich, or the story wants it: the urn's second sitting, the charger's shard or
## pieces): drives down (25 min), digs the best stretch (glints with the brush, dark stains with the trowel, plain
## silt only if time's left) until RB_BACK_BY, drives back for the tail of lunch. Its finds go to the booth like
## any stock; the masterworks go through the workshop (wash, slow, honest: every stage as soon as the bench and the
## bank allow) and then, restored, to Hartwell's desk (hartwells_on) or the booth. At Hartwell's it bids on a
## restorer's lot up to RB_WRECK_MARGIN of its restored worth, all in. The charger's trail as a thorough player
## plays it (the kiln book at the Society, Vivian's morning), and the charger to the Nest's case.
## dig_mode "every": the same, but to the bank every low-water day whatever it holds (the farming check).
## r2: dig_mode "glints": the cherry-picker: brushes only the glints, ignores the scatter and the probe, climbs out
## and spends the rest of the morning at the thrift. result().fair: book worth plus held stock at FAIR_FRAC of its
## street value (book worth counts a dug find, paid $0, at $0 and a held masterwork at its materials: unfair to the
## digger), keepsakes left out.
var dig_on := false
var dig_mode := "thorough"
const RB_GO_RICH := 0.6
const RB_BACK_BY := 12 * 60
const RB_WRECK_MARGIN := 0.7
const FAIR_FRAC := 0.6
var rbt := {"visits": 0, "sittings": 0, "squares": 0, "finds": 0, "found": 0, "trays": 0, "hours": 0.0, "mws": 0, "mat": 0,
	"wreck": 0, "wreck_spent": 0, "cg": 0, "urn": 0, "mw_hours": 0.0, "mw_held": 0}
## rw22: the "festival-goer" (fest_on): the town's festivals (scenes/hub/festivals.gd) as an average player goes to
## them: Porch Sale Saturday first thing (buys what its eye reads at FEST_PORCH_MARGIN x the porch price or more), the
## Harvest Social instead of the lunch rush (gives the cheapest piece that earns 2+ points as the raffle prize), Candle
## Boats instead of the after-work rush (the best two pieces of the town's past on the table).
## continue_on: chooses Continue on the season's end morning (day 85: SE.continue_year), so a run can go on into the
## free-play year; proj_on: then pays for Dot's list (scenes/hub/year_end.gd) in order once the bank holds the
## project's price plus PROJ_RESERVE.
var fest_on := false
## rw22 r2: the booth's regulars and their requests, as booth.gd runs them (requests_on): a regular with nothing
## pinned asks for something (BL.make_request, taken on); a request you can fill is handed over on their next visit
## (BL.fulfil_request); a regular's beats (RG.beat_due / set_stage, their personal request RG.ask_story), and a
## friend's small turn (a piece they bring, a standing order). rgt counts them.
var requests_on := false
## rw22 r2: called right after a festival's attend() with (k, result), before its end scene would play (tests).
var fest_after: Callable
var rgt := {"asked": 0, "filled": 0, "reward": 0, "beats": 0, "friends": 0, "brought": 0, "standing": 0, "standing_net": 0}
var continue_on := false
var proj_on := false
const FEST_PORCH_MARGIN := 1.4
const PROJ_RESERVE := 8000
var fst := {"went": 0, "porch_n": 0, "porch_spent": 0, "porch_val": 0, "given": 0, "shown": 0, "pts": 0, "proj": 0, "proj_spent": 0}
var rng := RandomNumberGenerator.new()
## rw10: called with the day number after the day's plan, before the night (story events in a sim)
var day_hook: Callable
var sim_seed := 99
var routine := "mixed"
## How the player reads value: "naive" | "average" | "expert".
var eye := "expert"
var clean := true
## Most pieces taken home from one thrift floor / from any other trip.
var thrift_cap := 8
var trip_cap := 9
## A sensible player stops buying with this many unsold pieces waiting in the stockroom.
var max_backlog := 10
## Keeps a reserve of this share of the next rent when buying.
var reserve := 0.5
## Takes Dot's mark-downs off her ledger card (rw6: DM.markdown_plan, one tap).
var reads_ledger := true
## "" or an eye that replaces the routine's own (the guardrails run every plan with the guide eye too).
var eye_override := ""
## A rush shift is skipped (Dot minds instead) with fewer than this many pieces on show (planners only).
var min_show := 0
## Repairs (off by default: the older checks were tuned with players who only clean). repair_rules "" = never
## repairs; "new" = today's quick and better fixes, judged by ws_fix.gd's own scoring; "old" = the one-way repairs
## as they were before 23 Dec 2026, kept here to compare against. repair_hand sets the size of the player's slips.
## Up to REPAIRS_A_VISIT pieces a workshop visit, most to gain first; they cure on the real bench.
## fix_buys: "never" | "steady" (a tool once the till holds it and FIX_CUSHION rents) | "eager" (as soon as the till
## holds it over the player's usual reserve).
var repair_rules := ""
var repair_hand := "average"
var fix_buys := "steady"
const HANDS := {"careful": {"px": 4.0, "sec": 0.04, "rush": 0.08}, "average": {"px": 7.0, "sec": 0.07, "rush": 0.2},
	"clumsy": {"px": 12.0, "sec": 0.12, "rush": 0.4}}
const REPAIRS_A_VISIT := 3
const REPAIR_MIN_GAIN := 6.0
const BETTER_WORTH := 8.0
const FIX_CUSHION := 2.0
var rpt := {"quick": 0, "better": 0, "botched": 0, "gain": 0.0, "better_gain": {}, "bought": {}, "spent": 0, "q": 0.0, "hours": 0.0}
## -1: the eye's FAKE_SPOT; else this player's own share of reproductions seen through.
var fake_spot := -1.0
var scams := 0
var outbid := 0
# --- tallies ---------------------------------------------------------------------------------------
var hours := {"source": 0.0, "shift": 0.0, "workshop": 0.0}
var shift_takings := 0
var shift_sold := 0
## Browsers, pieces picked up, walk-outs over all your shifts.
var shift_vis := 0
var shift_picks := 0
var shift_walks := 0
## Dot's browsers and walk-outs over the run (from her ledger, read each morning).
var dot_vis := 0
var dot_walks := 0
## Tags changed by Dot's mark-downs.
var marked := 0
var bought := 0
var spent := 0
var eod_stock := 0
var eod_days := 0
var weeks: Array = []
## rw22: mornings Dot's rent card showed; whether it showed before the coming (or last) rent night
var warned := 0
var _warn_pending := false
var bought_keys: Dictionary = {}
## Your shifts' sales by where the piece came from: {src: [n, takings, profit]} (diagnostics).
var by_src: Dictionary = {}
var _week_mark := {}

# =============================================================================================
func dice(step: String) -> void:
	rng.seed = hash("%d|%d|%d|%s" % [sim_seed, GameState.day, GameState.minute, step])

## Moves the clock `m` minutes, booked as `kind` ("source", "shift", "workshop" or "" for idle).
func go(m: int, kind: String = "") -> void:
	if m <= 0:
		return
	GameState.advance_time(m)
	if kind != "":
		hours[kind] = float(hours[kind]) + float(m) / 60.0

func wait_until(at: int) -> void:
	if GameState.minute < at:
		go(at - GameState.minute)

func backlog() -> int:
	# (a full table of small things isn't a reason to keep shopping: past this many out, the rest counts as waiting)
	return GameState.inventory.size() - mini(BL.booth_uids().size(), GameState.booth_size + 7)

func full() -> bool:
	return backlog() >= max_backlog

func can_pay(p: int) -> bool:
	# rw22: Dot's red note (scenes/hub/rent_warning.gd: rent tonight or tomorrow and the till short) is on screen
	# for every player: anyone who heeds it stops spending the rent money those two days
	if heeds_warning and GameState.days_until_rent() <= 1 and GameState.money - p < GameState.rent_for_week((GameState.day - 1) / 7 + 1):
		return false
	return GameState.money - p >= GameState.next_rent() * reserve

## What this player thinks a piece is worth (expert: true value cleaned up; average: the guide by feel).
## A reproduction the eye sees through is worth its fake value; one it misses reads as the real thing.
func value_of(inst: Dictionary) -> float:
	if eye == "expert":
		var c: Dictionary = inst.duplicate()
		if clean:
			c["dirt"] = mini(int(c.get("dirt", 0)), 8)
		return float(ItemDB.market_value(c))
	if not bool(inst.get("authentic", true)) and spots_fake(inst):
		return float(ItemDB.market_value(inst))
	return float(BL.known_value(inst).value) * rng.randf_range(0.75, 1.3)

## Whether this eye sees through this reproduction (the same answer every time it looks at the piece).
func spots_fake(inst: Dictionary) -> bool:
	var h := absi(hash("%d|fake|%s|%s" % [sim_seed, str(inst.get("uid", "")), str(inst.get("id", ""))])) % 1000
	var p := float(FAKE_SPOT.get(eye, 0.5)) if fake_spot < 0.0 else fake_spot
	return float(h) < p * 1000.0

func take_home(inst0: Dictionary, paid: int, why: String) -> void:
	GameState.spend(paid, why)
	spent += paid
	bought += 1
	var inst: Dictionary = inst0.duplicate(true)
	inst["paid"] = paid
	inst["sim_src"] = why
	GameState.add_item(inst)

# =============================================================================================
# Venues
# =============================================================================================
## Second Chances: drive, walk the floor, drive back.
func thrift(skip_picked: bool = true) -> bool:
	var d := GameState.day
	if skip_picked and VR.picked_over("thrift", d):
		return false
	dice("thrift")
	GameState.begin_trip("thrift")
	go(30 + 45, "source")
	if favours_on:
		_ike_collect()
	var deal := TData.deal_for_day(d)
	var stk: Dictionary = TData.floor_now()
	var ents: Array = []
	for st in ["shelves", "rack", "bin"]:
		for e in stk[st]:
			ents.append(e)
	var picks: Array = []
	if eye == "naive":
		ents.sort_custom(func(a, b): return int(a.price) < int(b.price))
		picks = ents.slice(0, 3)
	elif not full():
		var sc: Array = []
		for e in ents:
			var p := TData.effective_price(e, deal)
			var v := value_of(e.inst)
			if v >= p * 1.8 and v - p >= 6:
				sc.append([v / p, e])
		sc.sort_custom(func(a, b): return a[0] > b[0])
		for s in sc.slice(0, thrift_cap):
			picks.append(s[1])
	for e in picks:
		var p := TData.effective_price(e, deal)
		if not can_pay(p):
			break
		TData.take(e)
		take_home(e.inst, p, "Bought at thrift")
	go(30, "source")
	return true

## Albright's: June's best deals (what you've bought off her week stays bought).
func antique(cap: int = -1) -> void:
	dice("antique")
	GameState.begin_trip("antique")
	go(30 + 60, "source")
	if favours_on:
		_june_collect()
	if not full():
		var stk: Dictionary = AntData.stock(GameState.day)
		var best: Array = []
		for k in stk:
			for e in stk[k]:
				if bought_keys.has("a:" + str(e.key)):
					continue
				var v := value_of(e.inst)
				var pay := int(round(float(e.price) * lerpf(AntData.floor_frac(GameState.rel("june")), 1.0, 0.4)))
				if v >= pay * 1.3:
					best.append([v - pay, e, pay])
		best.sort_custom(func(a, b): return a[0] > b[0])
		for c in best.slice(0, trip_cap if cap < 0 else cap):
			if not can_pay(int(c[2])):
				break
			bought_keys["a:" + str(c[1].key)] = true
			take_home(c[1].inst, int(c[2]), "Bought at Albright's")
	go(30, "source")

## Swapline: pickups from the latest batch (walks from scammers; a flaky seller sometimes no-shows).
## Looking costs a quarter hour; each pickup its drive.
func swapline(cap: int = -1) -> void:
	dice("swapline")
	GameState.begin_trip("online")
	go(15, "source")
	if full():
		return
	var n := 0
	for l in SData.listings(GameState.day):
		if n >= (trip_cap if cap < 0 else cap):
			break
		if bought_keys.has("s:" + str(l.id)):
			continue
		if str(l.persona) == "scammer":
			# too good to be true: the guide eye sometimes sends the deposit anyway (and never sees the piece)
			bought_keys["s:" + str(l.id)] = true
			var dep := SData.deposit_for(l)
			if rng.randf() < float(SCAM_FALL.get(eye, 0.3)) and value_of(l.inst) >= float(l.price) * 1.3 and can_pay(dep):
				GameState.spend(dep, "Swapline deposit")
				spent += dep
				scams += 1
				go(SData.PICKUP_MIN, "source")
			continue
		# the haggle lands somewhere between the seller's floor and the ask; a firm seller won't budge
		var firm := str(l.persona) in ["savvy", "sentimental"] and rng.randf() < 0.3
		var pay := int(l.price) if firm else int(lerpf(SData.floor_price(l), int(l.price), haggle_frac()))
		var v := value_of(l.inst)
		if v < pay * 1.3 or not can_pay(pay):
			continue
		bought_keys["s:" + str(l.id)] = true
		go(SData.PICKUP_MIN, "source")
		if str(l.persona) == "flaky" and rng.randf() < 0.35:
			continue
		take_home(l.inst, pay, "Swapline pickup")
		n += 1

## Gus's storage auction (Wed, Sat): bids on units in turn up to its own read of the doorway (it can't
## see how far the rivals will go), and takes home the first unit it wins.
func auction() -> void:
	dice("auction")
	GameState.begin_trip("auction")
	go(60 + 120, "source")
	if full():
		return
	var day_d: Dictionary = AuData.make_day(GameState.day)
	# rw17: Gus's word before the sale (his favour): the unit whose doorway sells it short
	var nod := -1
	var nods: Array = []
	if favours_on:
		var tip := FV.gus_tip(day_d.units)
		if not tip.is_empty():
			FV.gus_tip_given(tip)
			nod = int(tip.i)
			nods = FV.gus_nods()
			fav.gus_tips += 1
	for ui in day_d.units.size():
		var u: Dictionary = day_d.units[ui]
		var tv := float(u.get("visible_value", u.true_value))
		# your read of the doorway, and how far you'll go on it
		var guess := tv * (rng.randf_range(0.85, 1.15) if eye == "expert" else rng.randf_range(0.6, 1.4))
		var my_max := guess * (0.62 if eye == "expert" else rng.randf_range(0.5, 0.72))
		if nods.has(ui):
			# you know there's more at the back than the doorway shows (or, when he's narrowed it to two,
			# that one of them has): you'll go to about half of it all (rw17 round 2: on either of the two)
			my_max = maxf(my_max, float(u.true_value if ui == nod else tv) * 0.5 if nods.size() == 1 else tv * 0.95)
		# the room: each rival bids to their own read (hidden from you)
		var top := 0.0
		for id in day_d.rivals:
			var rd: Dictionary = AuData.RIVALS[id]
			var like := 1.15 if (rd.likes as Array).has(u.theme) else 0.85
			top = maxf(top, minf(tv * rng.randf_range(0.38, 0.64) * like, float(rd.budget)))
		var win := AuData.nice(top) + AuData.increment(AuData.nice(top))
		if float(win) > my_max:
			outbid += 1
			continue
		if not can_pay(win):
			continue
		if ui == nod:
			fav.gus_won += 1
		GameState.spend(win, "Won a storage unit")
		spent += win
		var share := float(win) / maxf(1.0, float(u.true_value))
		for it in u.items:
			# what's worth carrying home goes on the truck; the rest goes to the dump
			if value_of(it) < 12.0:
				continue
			var inst: Dictionary = it.duplicate(true)
			inst["paid"] = int(round(ItemDB.market_value(inst) * share))
			inst["source"] = "auction"
			GameState.add_item(inst)
			bought += 1
		break

## Marisol's estate sale (Fri, Sat): a basket of the best deals, haggled a little above her floor.
func estate() -> void:
	dice("estate")
	GameState.begin_trip("estate")
	go(60 + 90, "source")
	if full():
		return
	var d := GameState.day
	var stk: Dictionary = EData.stock(d, EData.family_for_day(d))
	var cands: Array = []
	for e in stk.all:
		if bool(e.attached) or bought_keys.has("e:%d:%s" % [d, str(e.get("key", e.inst.get("uid", "")))]):
			continue
		var v := value_of(e.inst)
		if v >= float(e.price) * 1.3:
			cands.append([v / float(e.price), e])
	cands.sort_custom(func(a, b): return a[0] > b[0])
	var basket: Array = []
	for c in cands.slice(0, trip_cap + 1):
		basket.append(c[1])
	# Marisol meets you somewhere between her floor and the ask, unless she's holding firm today
	var firm := rng.randf() < 0.15
	var frac := haggle_frac()
	while not basket.is_empty():
		var pay := EData.basket_ask(basket) if firm else int(lerpf(EData.basket_floor(basket), EData.basket_ask(basket), frac))
		var worth := 0.0
		for e in basket:
			worth += value_of(e.inst)
		if worth < float(pay) * 1.3:
			basket.pop_back()
			continue
		if can_pay(pay):
			var tot := 0
			for e in basket:
				tot += int(e.price)
			GameState.spend(pay, "Bought at the estate sale")
			spent += pay
			for e in basket:
				bought_keys["e:%d:%s" % [d, str(e.get("key", e.inst.get("uid", "")))]] = true
				var inst: Dictionary = e.inst.duplicate(true)
				inst["paid"] = int(round(pay * float(e.price) / float(maxi(1, tot))))
				GameState.add_item(inst)
				bought += 1
			break
		basket.pop_back()

## Where a buying haggle lands between the seller's floor (0) and the ask (1) for this player.
func haggle_frac() -> float:
	match eye:
		"expert":
			return rng.randf_range(0.1, 0.5)
		"naive":
			return rng.randf_range(0.6, 1.0)
	return rng.randf_range(0.2, 0.85)

## The second trip of a planner's day: wherever the stock is fresh today (not `skip`).
func fresh_outing(skip: String) -> String:
	var wd := GameState.weekday_index()
	if skip != "antique" and (wd == 0 or wd == AntData.TOPUP_WEEKDAY):
		antique()
		return "antique"
	if skip != "auction" and GameState.venue_open("auction"):
		auction()
		return "auction"
	if skip != "estate" and GameState.venue_open("estate"):
		estate()
		return "estate"
	swapline()
	return "online"

# =============================================================================================
# The booth
# =============================================================================================
func workshop() -> void:
	if dig_on:
		restore()
	if not clean:
		return
	var n := 0
	for it in GameState.inventory:
		if int(it.get("dirt", 0)) > 25 and n < 6:
			it["dirt"] = 8
			n += 1
	go(20 * n, "workshop")
	if repair_rules != "":
		repair_visit()

func repair_visit() -> void:
	dice("repair")
	if fix_buys != "never":
		_buy_fixes()
	var cand: Array = []
	for it in GameState.inventory:
		var u := str(it.uid)
		if BL.slot_of(u) >= 0 or BL.is_listed(u) or BL.on_bench(u) or bool(it.get("story", false)) or GameState.not_for_sale(it) or RB.is_mw(it):
			continue
		var best := _best_fix(it)
		if not best.is_empty():
			cand.append([float(best.gain), it, str(best.id)])
	cand.sort_custom(func(a, b): return a[0] > b[0])
	for c in cand.slice(0, REPAIRS_A_VISIT):
		if GameState.minute + 40 > GameState.DAY_END:
			break
		var it: Dictionary = c[1]
		var id := str(c[2])
		if WSc.free_slots() <= 0 and not WSc.INSTANT_METHODS.has(id):
			continue
		_do_repair(it, id)

## What a fix would add by this player's eye, expecting a fair job of it. {} = nothing worth doing.
func _best_fix(it: Dictionary) -> Dictionary:
	var c0 := int(it.get("condition", 100))
	var v0 := float(BL.known_value(it).value)
	var out := {}
	if repair_rules == "old":
		if c0 >= 85 or bool(it.get("repaired", false)):
			return {}
		var g := v0 * (ItemDB.condition_factor(_old_outcome(c0, 0.8)) / ItemDB.condition_factor(c0) - 1.0)
		return {"id": WSc.repair_kind(it), "gain": g} if g >= REPAIR_MIN_GAIN else {}
	for id in [Fix.quick_for(it), Fix.better_for(it)]:
		if not Fix.owns(id) or Fix.blocked(it, id) != "":
			continue
		var g2 := v0 * (ItemDB.condition_factor(float(Fix.outcome(id, c0, 0.8, 0.7).cond)) / ItemDB.condition_factor(c0) - 1.0)
		# the longer job has to be worth the extra time
		if g2 >= REPAIR_MIN_GAIN and (out.is_empty() or g2 > float(out.gain) + BETTER_WORTH):
			out = {"id": id, "gain": g2}
	return out

func _do_repair(it: Dictionary, id: String) -> void:
	var c0 := int(it.get("condition", 100))
	var mv0 := ItemDB.market_value(it)
	var q := 0.0
	var cond := c0
	var work := 20
	var mins := 0
	var botched := false
	if repair_rules == "old":
		var ez := 1.0 + 0.15 * WSc.tool_level("repair")
		q = _old_quality(id, ez)
		botched = q < 0.32
		cond = _old_outcome(c0, q)
		mins = 0 if WSc.INSTANT_METHODS.has(id) else WSc.bench_minutes(it, "repair")
	else:
		q = repair_quality(id, Fix.ease_of(id))
		var r := Fix.outcome(id, c0, q, clampf(rng.randfn(0.75, 0.2) - float(HANDS[repair_hand].rush) * 0.5, 0.0, 1.0))
		cond = int(r.cond)
		botched = bool(r.botched)
		work = Fix.work_minutes(id)
		mins = Fix.bench_minutes(it, id)
		if not botched:
			Fix.log_done(it, id)
	it["condition"] = cond
	it["repaired"] = true
	go(work, "workshop")
	if mins > 0:
		WSc.add_job(it, "repair", mins)
	var gain := float(ItemDB.market_value(it) - mv0)
	var t := "better" if Fix.tier(id) == "better" else "quick"
	rpt[t] = int(rpt[t]) + 1
	rpt.botched = int(rpt.botched) + (1 if botched else 0)
	rpt.gain = float(rpt.gain) + gain
	rpt.q = float(rpt.q) + q
	rpt.hours = float(rpt.hours) + work / 60.0
	if repair_rules == "new" and t == "better":
		# what it added over the quick fix you could have done instead (for the pay-back check)
		var qk := it.duplicate()
		qk["condition"] = maxi(c0, int(Fix.outcome(Fix.quick_for(it), c0, 0.8).cond))
		var log: Array = rpt.better_gain.get(id, [])
		log.append([GameState.day, float(ItemDB.market_value(it) - ItemDB.market_value(qk))])
		rpt.better_gain[id] = log

## One job's workmanship: the mean of its steps, each with this hand's slips, scored as the minigame scores it.
func repair_quality(id: String, ez: float) -> float:
	var h: Dictionary = HANDS[repair_hand]
	var s: Array = []
	match id:
		"mend":
			s = [Fix.score_trace(_dev(id, ez))]
		"iron":
			s = [Fix.score_place(_slip(id, ez), Fix.place_tol(id, ez)), _hold(Fix.press_band(ez), 0.8)]
		"glue":
			s = [_place(id, ez), _place(id, ez), _place(id, ez)]
		"wax":
			s = [clampf(1.0 - absf(rng.randfn(0.0, float(h.px) * 0.03)), 0.4, 1.0), clampf(1.0 - absf(rng.randfn(0.0, float(h.px) * 0.03)), 0.4, 1.0)]
		"rub":
			s = [clampf(1.0 - absf(rng.randfn(0.0, float(h.rush))), 0.4, 1.0)]
		"tissue":
			for i in 4:
				s.append(_place(id, ez))
			s.append(Fix.score_trace(_dev(id, ez)))
			s.append(_hold(Fix.press_band(ez), 0.6))
		"stitch":
			for i in 7:
				s.append(Fix.score_tap(absf(rng.randfn(0.0, float(h.sec) * (1.0 + 0.4 * maxf(0.0, 1.2 - ez)))), ez))
		"epoxy":
			for i in 3:
				s.append(_place(id, ez))
			s.append(clampf(1.0 - absf(rng.randfn(0.0, float(h.rush) * 0.9 / ez)), 0.05, 1.0))
			s.append(Fix.score_trace(_dev(id, ez)))
		"fill":
			for i in 2:
				s.append(_hold(Fix.fill_band(ez), 0.55))
			s.append(clampf(1.0 - absf(rng.randfn(0.0, float(h.rush) * 0.9 / ez)), 0.15, 1.0))
		"polish":
			for i in 3:
				var share := clampf(1.0 - absf(rng.randfn(float(h.rush), float(h.rush) * 0.6)) * 11.0 / Fix.polish_hi(ez), 0.0, 1.0)
				s.append(Fix.score_polish(share, int((1.0 - share) * 12.0)))
		_:
			return _old_quality(id, ez)
	return _mean(s)

func _slip(id: String, ez: float) -> float:
	var h := float(HANDS[repair_hand].px)
	var a := Fix.tremble(id, ez) * 0.79
	return Vector2(rng.randfn(0.0, h) + rng.randfn(0.0, a), rng.randfn(0.0, h) + rng.randfn(0.0, a)).length()

## A piece let go outside the tolerance goes back on the mat and is tried again.
func _place(id: String, ez: float) -> float:
	var tol := Fix.place_tol(id, ez)
	for i in 6:
		var off := _slip(id, ez)
		if off <= tol:
			return Fix.score_place(off, tol)
	return Fix.score_place(tol * 0.9, tol)

func _dev(id: String, ez: float) -> float:
	var h := float(HANDS[repair_hand].px)
	var acc := 0.0
	for i in 24:
		acc += minf(2.0, absf(rng.randfn(0.0, h * 1.15)) / Fix.trace_tol(id, ez))
	return acc / 24.0

func _hold(band: Vector2, per_sec: float) -> float:
	return Fix.score_hold((band.x + band.y) * 0.5 + rng.randfn(0.0, float(HANDS[repair_hand].sec)) * per_sec, band.x, band.y)

func _mean(a: Array) -> float:
	var t := 0.0
	for v in a:
		t += float(v)
	return t / maxf(1.0, a.size())

## The repairs as they were: one way each, generous from the start (scores and limits from main before 23 Dec 2026).
func _old_quality(id: String, ez: float) -> float:
	var h: Dictionary = HANDS[repair_hand]
	var s: Array = []
	match id:
		"glue":
			for i in 3:
				s.append(_place("glue", ez))
		"fill":
			for i in 2:
				var hi := 1.0 + 0.09 * ez
				var f := (1.0 + hi) * 0.5 + rng.randfn(0.0, float(h.sec)) * 0.55
				s.append(1.0 if f >= 1.0 and f <= hi else (f * 0.75 if f < 1.0 else clampf(1.0 - (f - hi) * 1.6, 0.25, 0.85)))
			s.append(clampf(1.0 - absf(rng.randfn(0.0, float(h.rush) * 0.5)), 0.15, 1.0))
		"polish":
			s.append(clampf((1.0 - absf(rng.randfn(float(h.rush), float(h.rush) * 0.6)) / ez) * 1.15, 0.05, 1.0))
		"mend":
			s.append(Fix.score_trace(_dev("mend", ez)))
		_:
			for i in 7:
				var e := absf(rng.randfn(0.0, float(h.sec))) / 1.5
				s.append(1.0 if e <= 0.12 * ez else (0.7 if e <= 0.288 * ez else 0.3))
	return _mean(s)

func _old_outcome(c0: int, q: float) -> int:
	if q < 0.32:
		return maxi(1, c0 - (6 + int((0.32 - q) * 30.0)))
	var top := maxi(c0, 90 + 2 * WSc.tool_level("repair"))
	return maxi(c0, int(round(lerpf(c0, top, 0.35 + 0.65 * pow(clampf((q - 0.32) / 0.68, 0.0, 1.0), 0.8)))))

## One tool a visit at most. New: the better fix for what's most in the stockroom, one kit after every two of
## them; old: the kit.
func _buy_fixes() -> void:
	var want := ""
	var cost := 0
	var lvl := WSc.tool_level("repair")
	var kit_cost := int(WSc.tool_def("repair").cost[lvl]) if lvl < 3 else 0
	var have := 0
	if repair_rules == "new":
		var tally := {}
		for id in Fix.BETTER:
			if Fix.owns(id):
				have += 1
			else:
				tally[id] = 0.0
		for it in GameState.inventory:
			var id2 := Fix.better_for(it)
			if tally.has(id2) and int(it.get("condition", 100)) < 80:
				tally[id2] = float(tally[id2]) + float(BL.known_value(it).value)
		var top := 0.0
		for id in tally:
			if float(tally[id]) > top:
				top = float(tally[id])
				want = id
		if want != "":
			cost = Fix.price(want)
	if kit_cost > 0 and (repair_rules == "old" or have >= mini(5, (lvl + 1) * 2)):
		want = "kit"
		cost = kit_cost
	if want == "" or not can_pay(cost):
		return
	if fix_buys == "steady" and GameState.money - cost < GameState.next_rent() * FIX_CUSHION:
		return
	if want == "kit":
		GameState.spend(cost, "Workshop: repair")
		WSc.set_tool_level("repair", lvl + 1)
		want = "kit%d" % (lvl + 1)
	else:
		Fix.buy(want)
	rpt.bought[want] = GameState.day
	rpt.spent = int(rpt.spent) + cost

## Fill the open spots, best value first, never a piece that would go back up stale.
func stock() -> void:
	BL.ensure_booth()
	var cand: Array = []
	for it in GameState.inventory:
		var u := str(it.uid)
		if BL.slot_of(u) >= 0 or BL.is_listed(u) or BL.on_bench(u) or bool(it.get("story", false)):
			continue
		# rw21: nobody sells a keepsake, or a masterwork half restored
		if GameState.not_for_sale(it) or (RB.is_mw(it) and not RB.mw_done(it)):
			continue
		# ...and a restored one goes to the city (Hartwell's desk), not the booth
		if RB.is_mw(it) and hartwells_on and HW.unlocked():
			continue
		if not SA.would_be_new(it) and int(it.get("was_shelved_day", -1)) >= 0 and SA.rest_left(it) > 0:
			continue
		cand.append([float(BL.known_value(it).value), it])
	cand.sort_custom(func(a, b): return a[0] > b[0])
	for c in cand:
		var it: Dictionary = c[1]
		var s := BL.best_free_slot(it)
		if s < 0:
			continue
		if int(it.get("ask_price", 0)) <= 0:
			BL.auto_tag(it)
		GameState.booth[s] = str(it.uid)

## Monday morning (re-tag for the week) and any morning (rest what's gone stale): the expert's chores.
func chores(retag: bool, rotate: bool) -> void:
	if retag and GameState.weekday_index() == 0:
		RT.apply_auto()
	if rotate:
		SA.rotate_stale()

## A two-hour shift starting now: the real browsers, haggled the way this player haggles.
func shift() -> void:
	dice("shift")
	GameState.dot_catch_up(true)
	GameState.tending_booth = true
	if BL.booth_uids().is_empty():
		go(BL.SHIFT_MINUTES, "shift")
		GameState.tending_booth = false
		return
	var ap := int(BL.appeal().score)
	var vis: Array = BL.shift_visitors(rng, ap)
	shift_vis += vis.size()
	if requests_on:
		BL.expire_requests()
	for vi in vis.size():
		var cid = vis[vi]
		dice("shift%d" % vi)
		if requests_on and _regular_visit(str(cid)):
			continue
		var u := BL.pick_item(str(cid), rng, ap)
		if u == "":
			BL.WD.tell(str(cid))   # a looker who liked the booth passes it on (word.gd)
			if requests_on:
				_maybe_ask(str(cid))
			continue
		shift_picks += 1
		var it := GameState.get_item(u)
		var neg := BL.neg_start(str(cid), it, ap, rng)
		var price := haggle(neg)
		if price <= 0:
			shift_walks += 1
		if price > 0:
			var src := str(it.get("sim_src", it.get("source", "?")))
			if not by_src.has(src):
				by_src[src] = [0, 0, 0]
			by_src[src][0] += 1
			by_src[src][1] += price
			by_src[src][2] += price - int(it.get("paid", 0))
			BL.record_sale(str(cid), it, price)
			shift_takings += price
			shift_sold += 1
	go(mini(BL.SHIFT_MINUTES, GameState.DAY_END - GameState.minute), "shift")
	GameState.tending_booth = false
	if DM.is_on():
		DM.state()["upto"] = clampi(GameState.minute, GameState.DAY_START, GameState.DAY_END)

## rw22 r2 (requests_on): a visitor's regular business before they browse, as booth.gd _on_customer runs it: a
## beat of their story or their turn (one a visit), then a request you can fill handed over. True when they're done.
func _regular_visit(cid: String) -> bool:
	if BL.is_walkin(cid):
		return false
	var RG = load("res://autoload/regulars.gd")
	if RG.has(cid):
		var b: int = RG.beat_due(cid)
		if b > 0:
			RG.set_stage(cid, b)
			rgt.beats = int(rgt.beats) + 1
			if b == 2:
				RG.ask_story(cid)
		elif RG.ask_again_due(cid):
			RG.rec(cid)["last"] = GameState.day
			RG.ask_story(cid)
		elif RG.brings_due(cid):
			var off: Dictionary = RG.bring_offer(cid)
			if not off.is_empty() and can_pay(int(off.price)) and RG.buy_bring(cid, off):
				rgt.brought = int(rgt.brought) + 1
				bought += 1
				spent += int(off.price)
			else:
				RG.decline_bring(cid)
		else:
			var pick: Dictionary = RG.standing_pick(cid)
			if not pick.is_empty():
				if bool(pick.get("copy", false)):
					RG.standing_copy(cid, pick)
				else:
					var paid := int(GameState.get_item(str(pick.uid)).get("paid", 0))
					if RG.sell_standing(cid, pick):
						rgt.standing = int(rgt.standing) + 1
						rgt.standing_net = int(rgt.standing_net) + int(pick.price) - paid
						shift_takings += int(pick.price)
						shift_sold += 1
	var st := BL.cstate(cid)
	var req = st.get("request", null)
	if typeof(req) != TYPE_DICTIONARY or (req as Dictionary).is_empty() or not RG.handover_ok(cid, req):
		return false
	var personal: bool = RG.is_story_req(req)
	var mu: String = RG.story_match_uid(req) if personal else BL.request_match_uid(req)
	if mu == "":
		return false
	if personal and not bool(GameState.get_item(mu).get("authentic", true)):
		GameState.get_item(mu)["repro_known"] = true
		return true
	var r: Dictionary = BL.fulfil_request(cid, mu)
	rgt.filled = int(rgt.filled) + 1
	rgt.reward = int(rgt.reward) + int(r.get("reward", 0))
	shift_takings += int(r.get("reward", 0))
	shift_sold += 1
	if personal:
		RG.complete(cid)
		rgt.friends = int(rgt.friends) + 1
	return true

## A regular with nothing pinned asks for something (booth.gd _maybe_request): this player always says yes.
func _maybe_ask(cid: String) -> void:
	var st := BL.cstate(cid)
	if not bool(st.get("regular", false)):
		return
	var req = st.get("request", null)
	if typeof(req) == TYPE_DICTIONARY and not (req as Dictionary).is_empty():
		return
	if rng.randf() > 0.6:
		return
	var r := BL.make_request(cid, rng)
	if r.is_empty():
		return
	st.request = r
	GameState.add_rel(cid, 1)
	rgt.asked = int(rgt.asked) + 1

## A booth haggle the way this player haggles: settles once the offer is close enough to the tag (the
## expert at 85%, the guide eye somewhere from 72 to 92%, the naive player at 60%), otherwise counters
## part of the way to the tag (once; the guide eye sometimes twice) and takes their counter or final
## offer. Returns the price, or 0 if they walked.
func haggle(neg: Dictionary) -> int:
	if str(neg.state) == "instant":
		return int(neg.offer)
	var ask := float(neg.ask)
	var take_at := 0.85
	var pushes := 1
	match eye:
		"naive":
			take_at = 0.6
		"average":
			take_at = rng.randf_range(0.72, 0.92)
			pushes = 2 if rng.randf() < 0.4 else 1
	for k in pushes:
		if float(neg.offer) >= ask * take_at:
			return int(neg.offer)
		var frac := 0.6
		match eye:
			"naive":
				frac = rng.randf_range(0.25, 0.5)
			"average":
				frac = rng.randf_range(0.3, 0.95)
			_:
				frac = rng.randf_range(0.55, 0.65)
		var c := BL.round_offer(lerpf(float(neg.offer), ask, frac))
		if c <= int(neg.offer):
			return int(neg.offer)
		var r := BL.neg_counter(neg, c, rng)
		match str(r.result):
			"accept":
				return c
			"walk":
				return 0
			"final":
				return int(r.offer)
	return int(neg.offer)

## A shift at `at` (minutes) if the day still has it.
func rush(at: int) -> void:
	# rw22: a festival instead of the rush it falls on (the Harvest Social: lunch; Candle Boats: after work)
	if fest_on and _festival_at(at):
		return
	wait_until(at)
	if GameState.minute + 60 > GameState.DAY_END:
		return
	stock()
	# a planner doesn't stand behind a near-empty booth: with only a few pieces out, Dot minds it
	if BL.booth_uids().size() < min_show:
		return
	shift()

## The morning read of Dot's "While you were out" card: the average and the expert take her "Lower to
## $X" on a balked piece when it still covers what they paid (the naive player never reads it).
## rw6: the card also carries her mark-down plan (balked pieces to what folks offered, stale ones -10%,
## two weeks on the shelf: let it go); a player who reads her card takes it in one tap.
func read_ledger() -> void:
	var lg := DM.take_log()
	dot_vis += int(lg.get("visitors", 0))
	dot_walks += (lg.get("walkouts", []) as Array).size()
	if eye == "naive" or not reads_ledger or not DM.is_on():
		return
	marked += DM.apply_markdowns(DM.markdown_plan())

func close_shop() -> void:
	eod_stock += BL.booth_uids().size()
	eod_days += 1

# =============================================================================================
# Routines: one day each
# =============================================================================================
func day_plan() -> void:
	if favours_on:
		_favour_morning()
	var wd := GameState.weekday_index()
	match routine:
		"naive":
			# blind habits: the thrift every morning, two shifts straight after, never cleans, no Dot
			thrift(false)
			stock()
			shift()
			stock()
			shift()
			close_shop()
		"careless":
			# careless but trying: fills the booth and cleans, but never reads the map or Dot's card. The
			# thrift every morning (picked over or not), then two shifts straight after, whatever the hour;
			# says yes when Dot offers to mind the booth (and leaves her card at "Thanks, Dot")
			thrift(false)
			workshop()
			stock()
			shift()
			stock()
			shift()
			close_shop()
			stock()
		"average":
			# rw20: a Hartwell's day (hartwells_on): the city instead of the morning and the lunch rush
			# some timing: the thrift unless the map says it's picked over (then the phone), June on her
			# new-stock Monday, lunch and after-work shifts; leaves Dot in charge when she offers
			if dig_on and _rb_today():
				# rw21: the morning on the riverbank instead of the morning's sourcing; back for lunch
				riverbank()
			elif VR.picked_over("thrift", GameState.day):
				swapline()
			else:
				thrift()
			if wd == 0:
				antique(4)
			workshop()
			# rw20: a Hartwell's afternoon (hartwells_on) instead of the lunch rush
			if hartwells_on and hartwells():
				pass
			elif society_on and not _social_today() and society():
				# r2: back down the hill in time for the tail of lunch (a short sitting, a member's)
				if GameState.minute <= SOC_LUNCH_BY:
					rush(GameState.minute)
			else:
				rush(12 * 60)
			rush(17 * 60)
			close_shop()
			# a look at the phone's evening batch on the way home; what it finds goes out tonight for Dot
			if not full():
				wait_until(VR.WAVE_EVENING + 120)
				swapline(3)
			stock()
		"old_loop":
			# the pre-rework habit: thrift every morning, then back-to-back shifts until closing
			thrift(false)
			workshop()
			while GameState.minute + 60 <= GameState.DAY_END:
				stock()
				shift()
			close_shop()
		"june_only":
			# June's every morning she has something, then the rushes
			antique()
			workshop()
			rush(12 * 60)
			rush(17 * 60)
			close_shop()
		"swap_only":
			# the phone: the morning look (last night's batch, Saturday / Sunday's 8 AM one), the rushes,
			# and the evening batch on the way home
			swapline()
			workshop()
			rush(12 * 60)
			rush(17 * 60)
			close_shop()
			wait_until(VR.WAVE_EVENING + 120)
			swapline()
		"dot_only":
			# never behind the counter: two buying trips a day, Dot minds the booth from opening to close
			chores(true, true)
			var first := "thrift"
			if not thrift():
				antique(4)
				first = "antique"
			workshop()
			fresh_outing(first)
			workshop()
			stock()
			close_shop()
		"mixed_racks":
			# another planner, no dealers: the thrift on a floor worth walking (rack days Tue / Fri, spaced
			# trips), else the phone; the lunch rush; the afternoon at Marisol's estate sale (Fri, Sat) or a
			# look at the phone; the after-work rush, the evening batch. Dot minds the rest
			chores(true, true)
			if not thrift():
				swapline()
			workshop()
			rush(12 * 60)
			if GameState.venue_open("estate"):
				estate()
			else:
				swapline()
			workshop()
			rush(17 * 60)
			close_shop()
			if not full():
				wait_until(VR.WAVE_EVENING + 120)
				swapline(3)
			stock()
		"mixed_june_gus":
			# and another, no thrift: June's (Mon new stock, Thu top-up) in the morning, else the phone; the
			# lunch rush; Gus's auction in the afternoon (Wed, Sat), else June's again for what's left (or the
			# phone); the after-work rush, the evening batch. Dot minds the rest
			chores(true, true)
			var am := "online"
			if wd == 0 or wd == AntData.TOPUP_WEEKDAY:
				antique()
				am = "antique"
			else:
				swapline()
			workshop()
			# rw20: a Hartwell's afternoon (hartwells_on) instead of the lunch rush and the afternoon's trip
			if hartwells_on and hartwells():
				pass
			else:
				rush(12 * 60)
				if GameState.venue_open("auction"):
					auction()
				elif am != "antique" and (wd == 1 or wd == 4):
					antique(4)
				else:
					swapline()
				workshop()
			rush(17 * 60)
			close_shop()
			if not full():
				wait_until(VR.WAVE_EVENING + 120)
				swapline(3)
			stock()
		"trip":
			# rw2's "one shift + a second buying trip": the thrift (or June's on a picked-over morning), the
			# lunch hours on a second trip where it's fresh, the after-work rush, the evening batch
			var first := "thrift"
			if not thrift():
				antique(3)
				first = "antique"
			workshop()
			wait_until(11 * 60)
			fresh_outing(first)
			workshop()
			rush(17 * 60)
			close_shop()
			if not full():
				wait_until(VR.WAVE_EVENING + 120)
				swapline(3)
			stock()
		"expert", "mixed", "planner_avg":
			# the planner: Monday re-tag, rest what's gone stale, thrift on a floor worth walking (else
			# June / the phone), the lunch rush, the afternoon on wherever's fresh today (June Mon / Thu,
			# Gus Wed / Sat, Marisol Fri), the after-work rush, the evening Swapline batch. Dot minds the rest.
			chores(true, true)
			var first := "thrift"
			if not thrift():
				first = "online"
				swapline()
			workshop()
			rush(12 * 60)
			fresh_outing(first)
			workshop()
			rush(17 * 60)
			close_shop()
			if not full():
				wait_until(VR.WAVE_EVENING + 120)
				swapline(3)
			stock()

func configure(r: String) -> void:
	routine = r
	eye = "expert"
	clean = true
	thrift_cap = 8
	trip_cap = 9
	max_backlog = 10
	reads_ledger = true
	reserve = 0.5
	fake_spot = -1.0
	min_show = 5 if r in ["expert", "mixed", "mixed_racks", "mixed_june_gus", "planner_avg"] else 0
	match r:
		"naive":
			eye = "naive"
			clean = false
			reads_ledger = false
			# spends what's in the till: no reserve kept back for the rent
			reserve = 0.0
		"careless":
			eye = "average"
			# skims the clue sheets
			fake_spot = 0.25
			thrift_cap = 5
			trip_cap = 4
			max_backlog = 14
			reads_ledger = false
		"average":
			eye = "average"
			thrift_cap = 5
			trip_cap = 4
			max_backlog = 14
		"planner_avg":
			eye = "average"
	if eye_override != "":
		eye = eye_override
	heeds_warning = r != "naive"
	if heed_override >= 0:
		heeds_warning = heed_override == 1

## rw22: the player heeds Dot's rent warning (stops buying with the rent money once it's on screen). Everyone but
## the blind naive player does by default; tests can set heed_override (0 / 1).
var heeds_warning := true
var heed_override := -1

## -1: the routine decides whether Dot minds the booth (dot_for); 0: never; 1: always.
var dot_override := -1

func dot_for(r: String) -> bool:
	if dot_override >= 0:
		return dot_override == 1
	return r in ["careless", "average", "june_only", "swap_only", "dot_only", "mixed", "mixed_racks", "mixed_june_gus", "expert", "planner_avg", "trip"]

## Plays routine `r` for `days` from a new game. Returns the end state and a row per week.
func play(r: String, days: int, seed_i: int = 99) -> Dictionary:
	configure(r)
	sim_seed = seed_i
	rng.seed = seed_i
	GameState.new_game()
	GameState.market = {"seed": 20261217 + seed_i * 7919}
	if favours_on or hartwells_on or dig_on:
		# (the favours' dice read the run id: fixed per seed so a friendly season replays the same; rw20: so do
		# Hartwell's catalogues, estimates and bidders)
		GameState.stats["run_id"] = "sim_%d" % seed_i
	GameState.give_starter_stock()
	hours = {"source": 0.0, "shift": 0.0, "workshop": 0.0}
	shift_takings = 0
	shift_sold = 0
	shift_vis = 0
	shift_picks = 0
	shift_walks = 0
	dot_vis = 0
	dot_walks = 0
	marked = 0
	scams = 0
	outbid = 0
	bought = 0
	spent = 0
	eod_stock = 0
	eod_days = 0
	weeks = []
	bought_keys = {}
	by_src = {}
	for k in fav:
		fav[k] = 0
	for k in soc:
		soc[k] = 0
	for k in hwt:
		hwt[k] = 0
	for k in fdt:
		fdt[k] = 0
	for k in rbt:
		rbt[k] = 0
	for k in fst:
		fst[k] = 0
	rpt = {"quick": 0, "better": 0, "botched": 0, "gain": 0.0, "better_gain": {}, "bought": {}, "spent": 0, "q": 0.0, "hours": 0.0}
	if repair_rules != "":
		WSc.tools()   # (a new game owns no better fixes: settled before any kit is bought)
	_week_mark = _mark()
	warned = 0
	_warn_pending = false
	for d in range(1, days + 1):
		if GameState.flag("game_over"):
			break
		# rw22: Dot's rent card (scenes/hub/rent_warning.gd due()): the morning before rent night and on the day, while
		# the till is short. Counted, and remembered for the coming rent night.
		var dl := GameState.days_until_rent()
		if dl <= 1:
			var shown := GameState.money < GameState.rent_for_week((GameState.day - 1) / 7 + 1)
			if shown:
				warned += 1
			_warn_pending = shown if dl == 1 else (_warn_pending or shown)
		if dot_for(r) and (d >= 2 or r == "dot_only") and not DM.is_on():
			DM.set_on(true)
		if not friends_plan.is_empty():
			apply_friends(d)
		read_ledger()
		# rw19: Hazel's morning at the Nest (the hub's morning flow): the Society opens
		if society_on and HS.intro_due():
			HS.open_now()
		# rw20: Hartwell's catalogue comes to the Nest: the room opens
		if hartwells_on and GameState.day >= HW.FIRST_DAY - 1:
			# (the sim plays no beats: Vivian's truce, day 58, as the story has it; the room opens the morning after)
			GameState.flags[HW.TRUCE] = true
		if hartwells_on and HW.intro_due():
			HW.open_now()
			HW.data()["intro"] = GameState.day
		if hartwells_on:
			hw_calls()
		# a buyer a friend sent (FR.buyer_night in end_day): above street, so take it
		if FRf.buyer_open().size() > 0:
			if FRf.buyer_take():
				fr_buyers += 1
		if dig_on:
			dig_morning()
		if fd_on and GameState.day == 77:
			founders()
		if continue_on and GameState.day == GameState.SEASON_DAYS + 1 and not bool(GameState.flags.get("free_play", false)):
			# the season's end morning: the ending, then Continue (the hub's _season_end / _end_run)
			var SEf = load("res://scenes/hub/season_end.gd")
			SEf.begin_end()
			SEf.prepare()
			SEf.continue_year()
			GameState.pending_events = GameState.pending_events.filter(func(e): return str(e.get("type", "")) != "season_end")
		if proj_on:
			_projects()
		if fest_on and FSf().today() == "porch":
			_festival_at(GameState.minute)
		day_plan()
		if day_hook.is_valid():
			day_hook.call(d)
		GameState.end_day()
		if d % 7 == 0:
			_week_row(d / 7)
	return result()

func _mark() -> Dictionary:
	return {"shift": shift_takings, "dot": int(GameState.stats.get("dot_takings", 0)), "bought": bought,
		"eod": eod_stock, "eod_d": eod_days, "hours": active_hours(), "sold": shift_sold, "vis": shift_vis, "picks": shift_picks,
		"dot_n": int(GameState.stats.get("dot_sales", 0))}

func _week_row(w: int) -> void:
	var m := _mark()
	weeks.append({"week": w, "money": GameState.money, "worth": GameState.book_worth(), "rent": GameState.rent_for_week(w),
		"strikes": GameState.rent_strikes, "over": GameState.flag("game_over") == true, "rep": GameState.reputation,
		"loan": int(GameState.flags.get("dot_loan", 0)), "loans": int(GameState.flags.get("dot_loans", 0)),
		"shift": int(m.shift) - int(_week_mark.shift), "dot": int(m.dot) - int(_week_mark.dot),
		"sold": int(m.sold) - int(_week_mark.sold), "vis": int(m.vis) - int(_week_mark.vis), "picks": int(m.picks) - int(_week_mark.picks), "dot_n": int(m.dot_n) - int(_week_mark.dot_n),
		"bought": int(m.bought) - int(_week_mark.bought), "hours": float(m.hours) - float(_week_mark.hours),
		"eod": float(int(m.eod) - int(_week_mark.eod)) / maxf(1.0, float(int(m.eod_d) - int(_week_mark.eod_d))),
		"stock": GameState.inventory.size()})
	_week_mark = m

func active_hours() -> float:
	return float(hours.source) + float(hours.shift) + float(hours.workshop)

func result() -> Dictionary:
	return {"routine": routine, "money": GameState.money, "worth": GameState.book_worth(), "over": GameState.flag("game_over") == true,
		"strikes": GameState.rent_strikes, "weeks": weeks, "hours": active_hours(), "shift_h": float(hours.shift),
		"source_h": float(hours.source), "shift": shift_takings, "sold": shift_sold, "vis": shift_vis, "picks": shift_picks, "walks": shift_walks, "bought": bought, "spent": spent,
		"dot": int(GameState.stats.get("dot_takings", 0)), "dot_n": int(GameState.stats.get("dot_sales", 0)),
		"cut": int(GameState.stats.get("dot_cut", 0)), "eod": float(eod_stock) / maxf(1.0, float(eod_days)),
		"inv": GameState.inventory.size(), "rep": GameState.reputation, "day": GameState.day,
		"dot_vis": dot_vis, "dot_walks": dot_walks, "marked": marked, "scams": scams, "outbid": outbid,
		"loan": int(GameState.flags.get("dot_loan", 0)), "loans": int(GameState.flags.get("dot_loans", 0)),
		"dot_share": dot_share_of(int(GameState.stats.get("dot_sales", 0)), shift_sold), "warned": warned, "warned_last": 1 if _warn_pending else 0,
		"benny_n": int(GameState.stats.get("benny_sales", 0)), "benny": int(GameState.stats.get("benny_takings", 0)), "fav": fav.duplicate(),
		"dot_saved": int(GameState.stats.get("dot_saved", 0)), "soc": soc.duplicate(), "hs_sunk": int(soc.sunk), "hs_docs": int(soc.docs), "hw": hwt.duplicate(), "fd": fdt.duplicate(), "rb": rbt.duplicate(), "fair": fair_worth(), "fest": fst.duplicate(), "rg": rgt.duplicate(), "repair": rpt.duplicate(true)}

## r2: book worth with held stock valued fairly: each piece you hold (not a keepsake) at FAIR_FRAC of what it's
## worth on the street when that's more than what it cost you (a dug find cost nothing; a masterwork, its materials).
func fair_worth() -> int:
	var w := GameState.book_worth()
	for it in GameState.inventory:
		if typeof(it) != TYPE_DICTIONARY or GameState.is_keepsake(it):
			continue
		w += maxi(0, int(FAIR_FRAC * float(ItemDB.market_value(it))) - maxi(0, int(it.get("paid", 0))))
	return w

## Dot's share of the pieces sold (hers over hers + your shifts').
static func dot_share_of(dot_n: int, sold: int) -> float:
	return float(dot_n) / maxf(1.0, float(dot_n + sold))

## Book worth gained per active hour (worth over the $400 start, the starter stock counted at nothing).
static func per_hour(r: Dictionary) -> float:
	return float(int(r.worth) - 400) / maxf(1.0, float(r.hours))

## One printable line per week of `r`.
static func table(r: Dictionary) -> String:
	var out := ["  wk  rent   cash  worth  shifts$ sold/picks/browsers   Dot$ dotN  bought  onshow  stock  hours  rep  strikes"]
	for w in r.weeks:
		out.append("  %2d  %4d  %5d  %5d   %5d  %3d/%3d/%3d  %5d  %3d    %3d    %4.1f    %3d   %4.1f  %3d  %d%s" % [int(w.week), int(w.rent),
			int(w.money), int(w.worth), int(w.shift), int(w.sold), int(w.picks), int(w.vis), int(w.dot), int(w.dot_n), int(w.bought), float(w.eod), int(w.stock),
			float(w.hours), int(w.rep), int(w.strikes), (" GAME OVER" if bool(w.over) else "") + ((" (Dot's loan $%d)" % int(w.loan)) if int(w.get("loan", 0)) > 0 else "")])
	return "\n".join(out)


# =============================================================================================
# rw17: friends and their favours
# =============================================================================================
## rw17 round 2: days between a friend reaching a tier and offering its favour (the offer needs you in person:
## Dot's at the till every day; Benny at the Nest three afternoons a week; Ike at the till on your thrift
## mornings; June on her Monday; Marisol at her Friday or Saturday sale or a visit; Gus and Vivian at the
## sale). A rough average for a player who isn't chasing them; the offer also waits out a big story day
## (FV.story_quiet), as in the game.
const OFFER_LAG := {"dot": 1, "benny": 2, "ike": 2, "june": 4, "marisol": 4, "gus": 3, "vivian": 4}
var _reach_d := {}
var _benny_tried := {}

## Sets each planned friend's tier for day d (as warmth; met flags set). The favour is offered OFFER_LAG days
## after the tier is first reached, on a day that isn't a big story day.
func apply_friends(d: int) -> void:
	if d <= 1:
		_reach_d = {}
		_benny_tried = {}
	for npc in friends_plan:
		var t := -9
		for st in friends_plan[npc]:
			if int(st[0]) <= d:
				t = int(st[1])
		if t < 0:
			continue
		_meet(str(npc))
		var e := FRf.entry(str(npc))
		var want := int(FRf.TIER_PTS[clampi(t, 0, 4)])
		var have := FRf.points(str(npc))
		if have < want or FRf.tier(str(npc)) > t:
			e["warm"] = maxi(0, int(e.get("warm", 0)) + want - have)
		var un := FV.unlocked(str(npc))
		if un > FV.told(str(npc)):
			var k := "%s_%d" % [npc, un]
			if not _reach_d.has(k):
				_reach_d[k] = d
			if d >= int(_reach_d[k]) + int(OFFER_LAG.get(str(npc), 2)) and FV.story_quiet():
				FV.tell(str(npc), un)

## Marks npc met (people.json met_flag: a flag, any of a list, or "a.b" nested).
func _meet(npc: String) -> void:
	var g = FRf.def(npc).get("met_flag", null)
	if g == null or FRf.met(npc):
		return
	var f := str(g[0]) if typeof(g) == TYPE_ARRAY else str(g)
	if f.contains("."):
		var a := f.get_slice(".", 0)
		var sub: Dictionary = GameState.flags.get(a, {}) if typeof(GameState.flags.get(a, {})) == TYPE_DICTIONARY else {}
		sub[f.get_slice(".", 1)] = true
		GameState.flags[a] = sub
	else:
		GameState.flags[f] = true

## The friendly player's morning: Ike's call, Benny's page, a request with June, Marisol's preview.
func _favour_morning() -> void:
	dice("favours")
	# Ike rings (his days): yes to a piece worth 1.8x the sticker
	var c := FV.ike_call()
	if not c.is_empty() and str(c.get("state", "")) == "offer":
		var v := value_of(c.inst)
		var yes := v >= float(c.price) * 1.8 and can_pay(int(c.price)) and not full()
		var res := FV.ike_answer(yes)
		if res == "sent":
			_fav_bought("ike", int(c.price), v)
	# Benny's page: the booth's best-tagged pieces he'll take
	if FV.level("benny") > 0:
		# a piece that's sat on his page five nights without a buyer comes off for another (and isn't tried
		# again): his followers have seen it
		var nts: Dictionary = FV.ent("benny").get("nights", {})
		for u in FV.crossed():
			if int(nts.get(str(u), 0)) >= 5:
				FV.set_cross(str(u), false)
				_benny_tried[str(u)] = true
		var cands: Array = []
		for u in BL.booth_uids():
			var it := GameState.get_item(str(u))
			if FV.cross_block(it) == "" and not FV.is_crossed(str(u)) and not FV.benny_over(it, true) and not _benny_tried.has(str(u)):
				cands.append([BL.ask_of(it), str(u)])
		cands.sort_custom(func(a, b): return int(a[0]) > int(b[0]))
		for cc in cands:
			if FV.set_cross(str(cc[1]), true) != "":
				break
	# June: keep a request in (the best margin among what she can look for)
	if FV.june_free() > 0:
		var best := ""
		var best_m := 0.0
		for o in FV.june_options().slice(0, 24):
			var r := RandomNumberGenerator.new()
			r.seed = hash(str(o.id))
			var inst := ItemDB.make_instance(str(o.id), "antique", r, 0.2)
			if inst.is_empty():
				continue
			inst["authentic"] = true
			var m := value_of(inst) - float(FV.june_price(inst))
			if m > best_m:
				best_m = m
				best = str(o.id)
		if best != "" and best_m >= 15.0:
			FV.june_place(best)
	# Marisol's preview: an hour round tomorrow's sale, her held pieces worth 1.3x
	var pv := FV.preview_today()
	if not pv.is_empty() and not full():
		go(FV.preview_cost(), "source")
		fav.prev_h += 1
		var ents: Array = FV.preview_stock(int(pv.sale_day))
		var sc: Array = []
		for e in ents:
			var v := value_of(e.inst)
			if v >= float(e.fav_price) * 1.3 and can_pay(int(e.fav_price)):
				sc.append([v / float(maxi(1, int(e.fav_price))), e, v])
		sc.sort_custom(func(a, b): return a[0] > b[0])
		var pick: Array = []
		for x in sc.slice(0, int(pv.picks)):
			pick.append(x[1])
		var got := FV.preview_take(int(pv.sale_day), pick)
		for i in got.size():
			_fav_bought("prev", int(got[i].paid), float(sc[i][2]))

func _ike_collect() -> void:
	var c := FV.ike_waiting()
	if c.is_empty():
		return
	var v := value_of(c.inst)
	if can_pay(int(c.price)) and FV.ike_collect():
		_fav_bought("ike", int(c.price), v)

func _june_collect() -> void:
	for q in FV.june_found():
		var v := value_of(q.inst)
		if can_pay(int(q.price)) and v >= float(q.price) * 1.1 and FV.june_collect(q):
			_fav_bought("june", int(q.price), v)

func _fav_bought(k: String, paid: int, v: float) -> void:
	spent += paid
	bought += 1
	fav[k + "_n"] = int(fav[k + "_n"]) + 1
	fav[k + "_paid"] = int(fav[k + "_paid"]) + paid
	fav[k + "_val"] = int(fav[k + "_val"]) + int(v)

# =============================================================================================
# rw19: a morning at the Historical Society (society_on). True when the player went (the noon rush missed).
# =============================================================================================
func society() -> bool:
	if HS.enter_reason() != "":
		return false
	# worth the drive? something to research, a file due, a piece for the case, or a sponsorship
	var pick := {}
	for it in HS.candidates("research"):
		if HS.block_reason(it, "research") == "" and HS.worth_as_real(it) >= SOC_MIN_RESEARCH:
			pick = it
			break
	var lend := {}
	if HS.on_loan().is_empty():
		for it in HS.candidates("lend"):
			if HS.block_reason(it, "lend") == "" and HS.points_for(it) > 0 and not BL.booth_uids().has(str(it.uid)):
				lend = it
				break
	var file := HS.file_due() if HS.archive_reason() == "" else ""
	if dig_on and file == "kiln":
		# rw21 r2: the thorough digger brings the charger's rim shard to Hazel before anything else
		pick = {}
	var sp := ""
	if not society_sinks:
		pass
	elif HS.sponsor_reason("plaque") == "" and GameState.money >= SOC_PLAQUE_AT:
		sp = "plaque"
	elif HS.sponsor_reason("neg") == "" and GameState.money >= SOC_NEG_AT:
		sp = "neg"
	var mem := society_sinks and HS.sponsor_reason("member") == "" and GameState.money >= SOC_MEMBER_AT
	if pick.is_empty() and lend.is_empty() and file == "" and sp == "":
		return false
	var t0 := GameState.minute
	go(HS.TRAVEL, "source")
	wait_until(HS.OPEN)
	HS.data()["visits"] = int(HS.data().visits) + 1
	soc.visits = int(soc.visits) + 1
	var m0 := GameState.minute
	# (a member's sittings are half an hour shorter: joined at the desk first)
	if mem and HS.sponsor("member", false):
		soc.sunk = int(soc.sunk) + HS.MEMBER_COST
		soc.member = int(soc.member) + 1
	if not pick.is_empty():
		var v0 := ItemDB.market_value(pick)
		var r := HS.research(pick)
		if bool(r.ok):
			soc.docs = int(soc.docs) + 1
			if bool(r.copy):
				soc.copies = int(soc.copies) + 1
			soc.lift = int(soc.lift) + ItemDB.market_value(pick) - v0
	elif file != "":
		HS.read_file(file)
		soc.files = int(soc.files) + 1
		soc.leads = int(soc.leads) + HS.leads().size()
	if not lend.is_empty() and GameState.minute + HS.DESK_MIN <= HS.CLOSE:
		var lr: Dictionary = HS.lend(lend)
		if bool(lr.ok):
			soc.lent = int(soc.lent) + 1
		elif bool(lr.get("copy", false)):
			soc.caught = int(soc.caught) + 1
	if sp != "" and GameState.minute + HS.DESK_MIN <= HS.CLOSE:
		if HS.sponsor(sp):
			soc.sunk = int(soc.sunk) + HS.sponsor_cost(sp)
	# (the sittings ran the clock themselves: book them as sourcing hours)
	hours["source"] = float(hours.source) + float(GameState.minute - m0) / 60.0
	go(HS.TRAVEL, "source")
	soc.hours = float(soc.hours) + float(GameState.minute - t0) / 60.0
	return true

# =============================================================================================
# rw20: a sale day at Hartwell's (hartwells_on). True when the player went (the morning and lunch missed).
# =============================================================================================
func _hw_cons_pick() -> Array:
	var out: Array = []
	if hw_mode in ["idle", "shop"]:
		return out
	for it in HW.candidates():
		if out.size() >= HW.CONSIGN_MAX - HW.pending(HW.consign_sale()).size():
			break
		if RB.is_mw(it) and not RB.mw_done(it):
			continue
		if HW.consign_reason(it) == "" and int(BL.known_value(it).get("value", 0)) >= HW_CONSIGN_AT:
			out.append(it)
	return out

func _hw_consign(it: Dictionary) -> void:
	var paid := int(it.get("paid", 0))
	var r2 := HW.consign(it, 0.8)
	if bool(r2.get("ok", false)):
		hwt.cons = int(hwt.cons) + 1
		hwt.cost = int(hwt.cost) + paid
	elif bool(r2.get("copy", false)):
		hwt.caught = int(hwt.caught) + 1

static func FSf() -> GDScript:
	return load("res://scenes/hub/festivals.gd")

## rw22: today's festival, if it's the one that falls on this rush (or the morning's porch sale). True when it took
## the slot.
func _festival_at(at: int) -> bool:
	var FS := FSf()
	var k: String = FS.today()
	if k == "" or FS.went(k, FS.year_of(GameState.day, k)):
		return false
	var want := {"porch": -1, "social": 12 * 60, "boats": 17 * 60}
	# (the first rush at or after its time: a morning trip that ran long still makes the afternoon's festival)
	if k != "porch" and at < int(want[k]):
		return false
	if k == "social":
		wait_until(13 * 60)
	elif k == "boats":
		wait_until(17 * 60)
	if FS.enter_reason(k) != "":
		return false
	var pick: Array = []
	match k:
		"porch":
			var cost := 0
			for t in FS.porch_tables():
				var v := value_of(t.inst)
				if v >= float(t.price) * FEST_PORCH_MARGIN and can_pay(cost + int(t.price)) and FS.porch_affordable(cost, int(t.price)):
					pick.append(int(t.i))
					cost += int(t.price)
					fst.porch_val = int(fst.porch_val) + int(ItemDB.market_value(t.inst))
		"social":
			# gives the cheapest piece (as it knows it) that earns 3+ when the bank's comfortable, else 2+
			var need := 3 if GameState.money >= 3000 else 2
			var c: Array = FS.prize_candidates(20)
			c.sort_custom(func(a, b): return int(a.value) < int(b.value))
			for x in c:
				if int(x.pts) >= need:
					pick = [x]
					fst.given = int(fst.given) + ItemDB.market_value(GameState.get_item(str(x.ref)))
					break
		"boats":
			pick = FS.table_candidates().slice(0, FS.BOATS_MAX)
			fst.shown = int(fst.shown) + pick.size()
	var t0 := GameState.minute
	FS._scene_flags()
	var r: Dictionary = FS.attend(k, pick)
	if fest_after.is_valid():
		fest_after.call(k, r)
	fst.went = int(fst.went) + 1
	fst.pts = int(fst.pts) + int(r.get("pts", 0))
	if k == "porch":
		fst.porch_n = int(fst.porch_n) + int(r.get("n", 0))
		fst.porch_spent = int(fst.porch_spent) + int(r.get("spent", 0))
		bought += int(r.get("n", 0))
		spent += int(r.get("spent", 0))
		hours.source = float(hours.source) + float(GameState.minute - t0) / 60.0
	return true

## rw22 r2: the Harvest Social is today and not yet been (the festival-goer keeps lunch for it, not the Society).
func _social_today() -> bool:
	if not fest_on:
		return false
	var FS := FSf()
	return FS.today() == "social" and not FS.went("social", FS.year_of(GameState.day, "social"))

## rw22: Dot's list in the free-play year, in order, once the bank can spare it.
func _projects() -> void:
	var YE = load("res://scenes/hub/year_end.gd")
	if not YE.playing_on():
		return
	# (Dot's list is open any day from the office's books: the sim looks at it each morning, as the planner's note says)
	for id in YE.list():
		if YE.can_fund(str(id)) == "" and GameState.money >= int(YE.PROJECTS[id].cost) + PROJ_RESERVE and YE.fund(str(id)):
			fst.proj = int(fst.proj) + 1
			fst.proj_spent = int(fst.proj_spent) + int(YE.PROJECTS[id].cost)

func founders() -> void:
	var FD = load("res://scenes/hub/founders_day.gd")
	var r: Dictionary = FD.hold(FD.best_picks())
	fdt.held = int(fdt.held) + 1
	for o in r.get("offers", []):
		fdt.offers = int(fdt.offers) + 1
		var cost := 0
		var star := false
		for u in o.get("uids", []):
			var it := GameState.get_item(str(u))
			cost += int(it.get("paid", 0))
			star = star or HW.is_star(it)
		if int(o.price) > cost and FD.accept_offer(o):
			fdt.taken = int(fdt.taken) + 1
			fdt.net = int(fdt.net) + int(o.price) - cost
			if star:
				fdt.star = int(fdt.star) + 1

func _hw_star_held() -> bool:
	for it in GameState.inventory:
		if HW.is_star(it):
			return true
	return false

## r2: a collector's call for a star lot on the shelves (the hub's morning card): sell when it nets more than
## the lot cost, else keep it (the draw goes on).
func hw_calls() -> void:
	var c: Dictionary = HW.call_open()
	if c.is_empty():
		return
	hwt.calls = int(hwt.calls) + 1
	var it := GameState.get_item(str(c.uid))
	var net := int(c.price) - int(c.fee)
	if net > int(it.get("paid", 0)):
		if HW.take_call():
			hwt.calls_net = int(hwt.calls_net) + net
	else:
		hwt.calls_kept = int(hwt.calls_kept) + 1
		HW.decline_call()

func hartwells() -> bool:
	var leave := maxi(GameState.minute, HW.DOORS - HW.TRAVEL)
	if HW.enter_reason(leave + HW.TRAVEL) != "":
		return false
	var cons := _hw_cons_pick()
	# r2: an engaged player reads the catalogue (it came a week ahead): it goes for a piece to consign, or a star
	# lot it could afford with the bank to spare and none on its shelves yet; not to sit and watch
	var want := false
	if GameState.money >= HW_SHOP_AT and hw_mode in ["full", "shop"] and not _hw_star_held():
		for l in HW.catalogue(GameState.day):
			if str(l.kind) == "star" and GameState.money - HW.total_for(int(l.lo)) >= hw_star_at:
				want = true
	if cons.is_empty() and not want and hw_mode != "idle":
		return false
	wait_until(leave)
	var t0 := GameState.minute
	var d := GameState.day
	go(HW.TRAVEL, "source")
	wait_until(HW.DOORS)
	HW.data()["visits"] = int(HW.data().visits) + 1
	hwt.visits = int(hwt.visits) + 1
	# the desk first while there's time before the sale (back sooner after it)
	for it in _hw_cons_pick():
		if GameState.minute + HW.DESK_MIN > HW.SALE_AT:
			break
		_hw_consign(it)
	var lots := HW.catalogue(d)
	var played := {}
	if GameState.money >= HW_SHOP_AT and hw_mode in ["full", "shop"]:
		for l in lots:
			if dig_on and str(l.kind) == "wreck":
				_rb_wreck(l)
				continue
			if not str(l.kind) in ["star", "fine", "set"]:
				continue
			if GameState.minute + HW.VIEW_MIN > HW.SALE_AT:
				break
			HW.view(l)
			hwt.lots_viewed = int(hwt.lots_viewed) + 1
			var rd := HW.read(l)
			var mid := (int(rd.lo) + int(rd.hi)) * 0.5
			var star := str(l.kind) == "star"
			if star:
				# r2: one star lot at a time, from a comfortable bank, for the shelves (the draw, a collector's call)
				if _hw_star_held() or GameState.money - int(mid) < hw_star_at:
					continue
			elif mid > HW_BOOTH_MAX:
				continue
			var my_max := int(floor(mid * (hw_star_margin if star else HW_MARGIN) / (1.0 + HW.PREMIUM)))
			# keeps half the next rent in hand, as with any buying
			while my_max > 0 and not can_pay(HW.total_for(my_max)):
				my_max -= HW.increment(my_max)
			if my_max <= 0:
				continue
			var res := HW.bid_auto(l, my_max)
			if str(res.winner) == "you":
				var got := HW.win(l, int(res.hammer))
				if not got.is_empty():
					hwt.bought = int(hwt.bought) + 1
					hwt.spent = int(hwt.spent) + HW.total_for(int(res.hammer))
					hwt.worth_in = int(hwt.worth_in) + int(l.worth)
					if star:
						hwt.stars = int(hwt.stars) + 1
						hwt.star_spent = int(hwt.star_spent) + HW.total_for(int(res.hammer))
					bought += got.size()
					spent += HW.total_for(int(res.hammer))
					played[int(l.n)] = res
				else:
					played[int(l.n)] = HW.resolve(l)
			else:
				played[int(l.n)] = res
	var rows := HW.sit_sale(d, played, lots)
	for r in rows:
		if str(r.kind) == "yours" and str(r.winner) != "":
			hwt.sold = int(hwt.sold) + 1
	# the desk after the sale (for the next one)
	for it in _hw_cons_pick():
		if GameState.minute + HW.DESK_MIN > HW.DESK_CLOSE:
			break
		_hw_consign(it)
	go(HW.RETURN, "source")
	hwt.hours = float(hwt.hours) + float(GameState.minute - t0) / 60.0
	hwt.net = int(HW.data().get("net", 0))
	hwt.fees = int(HW.data().get("fees", 0))
	return true


# =============================================================================================
# rw21: the riverbank (dig_on)
# =============================================================================================
## The hub's mornings: Hazel's card, Vivian's morning with the diary, the charger's home (the case).
func dig_morning() -> void:
	if GameState.day >= RB.FIRST_DAY - 2:
		# (the sim plays no beats: Vivian's truce, day 58, as the story has it)
		GameState.flags[RB.TRUCE] = true
	if RB.intro_due():
		RB.open_now()
	elif RB.vivian_due():
		RB.cg_window()
	elif RB.payoff_due():
		if RB.charger("case"):
			rbt.cg = 1

## The best stretch to dig today (the story's first), or "".
func _rb_plot() -> String:
	var best := ""
	var br := -1.0
	for pid in RB.PLOT_ORDER:
		if RB.plot_reason(pid) != "":
			continue
		var r := RB.richness(pid)
		if pid == "kiln" and int(RB.data().get("urn", 0)) <= 0 and int(RB.plot("kiln").get("n", 0)) >= 1:
			r += 1.0
		if pid == "steps" and (RB.cg_stage() == 3 or (RB.cg_stage() == 0 and GameState.flags.has("hs_agnes"))):
			r += 1.0
		if r > br:
			br = r
			best = pid
	if best == "" or (dig_mode != "every" and br < RB_GO_RICH):
		return ""
	return best

## A digging morning today? (The bank open and worth it; not a Hartwell's sale day.)
func _rb_today() -> bool:
	if not RB.unlocked() or (hartwells_on and HW.sale_on() and HW.unlocked()):
		return false
	if RB.enter_reason(maxi(GameState.minute, RB.OPEN - RB.TRAVEL) + RB.TRAVEL) != "":
		return false
	return _rb_plot() != ""

func riverbank() -> bool:
	wait_until(RB.OPEN - RB.TRAVEL)
	if RB.enter_reason() != "":
		return false
	var pid := _rb_plot()
	if pid == "":
		return false
	var t0 := GameState.minute
	go(RB.TRAVEL, "source")
	wait_until(RB.OPEN)
	if RB.water_up():
		go(RB.TRAVEL, "source")
		return false
	RB.data()["visits"] = int(RB.data().visits) + 1
	rbt.visits = int(rbt.visits) + 1
	var s := RB.sit_begin(pid)
	var n := (s.grid as Array).size()
	# r2: the engaged digger plays the deduction game: the glints with the brush, following the scatter in each dug
	# square's walls to its neighbours; then the probe over the dark stains and plain squares (solid: the brush,
	# gritty: the trowel, soft: leave it); then the trowel over what's left while there's time. The cherry-picker
	# ("glints") brushes the glints and nothing else, and is off to the thrift with the morning that's left.
	var queue: Array = []
	for i in n:
		if str(s.grid[i].sign) == "glint":
			queue.append(i)
	var done := {}
	var stop := false
	while not queue.is_empty() and not stop:
		var i: int = queue.pop_front()
		if done.has(i) or bool(s.grid[i].dug):
			continue
		done[i] = true
		var out := _rb_dig(i, "brush")
		if out.is_empty():
			stop = true
			break
		if dig_mode != "glints":
			for j in out.get("hints", []):
				if not bool(s.grid[j].dug):
					queue.push_front(int(j))
	if not stop and dig_mode != "glints":
		var rest: Array = []
		for pass_sign in ["dark", "plain"]:
			for i in n:
				if str(s.grid[i].sign) == pass_sign and not bool(s.grid[i].dug):
					rest.append(i)
		for i in rest:
			if int(RB.sitting().get("probes", 0)) >= RB.PROBES or GameState.minute + RB.PROBE_MIN + RB.TRAVEL > RB_BACK_BY:
				break
			if RB.dig_reason(i, "probe") != "":
				continue
			var m0 := GameState.minute
			var pr := RB.probe(i)
			hours["source"] = float(hours.source) + float(GameState.minute - m0) / 60.0
			if bool(pr.get("water", false)):
				stop = true
				break
		for i in rest:
			if stop:
				break
			var pr2 := str(s.grid[i].get("probe", ""))
			if pr2 == "soft" or bool(s.grid[i].dug):
				continue
			var out2 := _rb_dig(i, "brush" if pr2 == "solid" else "trowel")
			if out2.is_empty():
				break
			for j in out2.get("hints", []):
				if not bool(s.grid[j].dug) and GameState.minute + RB.BRUSH_MIN + RB.TRAVEL <= RB_BACK_BY:
					_rb_dig(int(j), "brush")
	RB.sit_end()
	rbt.sittings = int(rbt.sittings) + 1
	rbt.trays = int(RB.data().trays)
	# (the finds are muddy: washed with the morning's workshop tomorrow)
	go(RB.TRAVEL, "source")
	rbt.hours = float(rbt.hours) + float(GameState.minute - t0) / 60.0
	if dig_mode == "glints" and GameState.minute + 75 <= 12 * 60 - 10:
		# the cherry-picker's morning isn't over: the thrift too
		thrift()
	return true

## One square (the sim's clock, back by RB_BACK_BY): the dig's result, or {} if it's time to go / the water's up.
func _rb_dig(i: int, tool: String) -> Dictionary:
	if GameState.minute + RB.tool_min(tool) + RB.TRAVEL > RB_BACK_BY:
		return {}
	if RB.dig_reason(i, tool) != "":
		return {"ok": false, "hints": []}
	var m0 := GameState.minute
	var out := RB.dig(i, tool)
	hours["source"] = float(hours.source) + float(GameState.minute - m0) / 60.0
	if bool(out.get("water", false)) or not bool(out.get("ok", false)):
		return {}
	rbt.squares = int(rbt.squares) + 1
	if str(out.c) == "piece":
		rbt.finds = int(rbt.finds) + 1
		rbt.found = int(rbt.found) + ItemDB.market_value(out.inst)
	if str(out.c) == "urn":
		rbt.urn = 1
	return out

## The masterworks at the workshop: the next stage as soon as the bench and the bank allow (wash, slow, honest).
func restore() -> void:
	var mws: Array = RB.masterworks()
	# (Agnes's charger first: the story's waiting on it)
	mws.sort_custom(func(x, y): return str(RB.mw_of(x).get("kind", "")) == "charger" and str(RB.mw_of(y).get("kind", "")) != "charger")
	for it in mws:
		if RB.mw_done(it) or GameState.is_on_bench(str(it.uid)):
			continue
		var opts := RB.stage_opts(it)
		if opts.is_empty():
			continue
		var k := str(opts[0].k)
		if not can_pay(int(opts[0].cost)):
			continue
		var m0 := GameState.minute
		var r := RB.mw_start(it, k)
		if bool(r.ok):
			rbt.mat = int(rbt.mat) + int(opts[0].cost)
			hours["workshop"] = float(hours.workshop) + float(GameState.minute - m0) / 60.0
			rbt.mw_hours = float(rbt.mw_hours) + float(GameState.minute - m0) / 60.0
	rbt.mws = int(RB.data().mws)
	var held := 0
	for it in RB.masterworks():
		if not GameState.is_keepsake(it):
			held += ItemDB.market_value(it)
	rbt.mw_held = held

## A restorer's lot at Hartwell's: viewed, bid on up to RB_WRECK_MARGIN of what it'd be restored, all in.
func _rb_wreck(l: Dictionary) -> void:
	if GameState.minute + HW.VIEW_MIN > HW.SALE_AT:
		return
	HW.view(l)
	var rw := RB.restored_worth(l.insts[0])
	var my_max := int(floor(rw * RB_WRECK_MARGIN / (1.0 + HW.PREMIUM)))
	while my_max > 0 and not can_pay(HW.total_for(my_max)):
		my_max -= HW.increment(my_max)
	if my_max <= 0:
		return
	var res := HW.bid_auto(l, my_max)
	if str(res.winner) == "you":
		var got := HW.win(l, int(res.hammer))
		if not got.is_empty():
			rbt.wreck = int(rbt.wreck) + 1
			rbt.wreck_spent = int(rbt.wreck_spent) + HW.total_for(int(res.hammer))
			bought += got.size()
			spent += HW.total_for(int(res.hammer))
