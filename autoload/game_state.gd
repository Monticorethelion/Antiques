extends Node
## Global game state. API contract in DESIGN.md §2.1. Owner: P8.
##
## ---- Core (DESIGN.md §2.1, unchanged) ----------------------------------------------------------
##   money, day, minute, reputation, inventory, booth, booth_size, flags, relationships, customers,
##   perks, decor, notebook, workshop_jobs, listings, ledger
##   add_money(d, reason) / spend(cost, reason) -> bool ; advance_time(min) ; abs_minute() ; end_day()
##   add_item / remove_item / get_item ; set_flag / flag ; add_rel ; has_perk
##   save_game(slot) / load_game(slot) / has_save(slot) / new_game() / load_preset("new"|"midgame"|"rich")
##
## ---- P8 additions -----------------------------------------------------------------------------
##   signal reputation_changed(v)          also fires when another part writes `reputation` directly
##   add_reputation(d)                     clamped 0..100
##   week() ; weekday_index() (0 = Monday) ; rent_for_week(w) ; days_until_rent() ; rent_due_today()
##   rent_short_tonight()                 rw22: a rent night the till can't cover ends the run (no grace, no
##                                        strikes, no rescue loan); rent_owed / rent_strikes / rent_grace_until
##                                        stay only so old saves load (_migrate_rent: back rent -> flags.dot_loan)
##   venue_open(key, d := today) -> bool  thrift/antique/online/booth/workshop/... daily,
##                                        estate Fri+Sat, auction Wed+Sat, story can force_open(key, day)
##   venue_days(key) -> String            "Fri & Sat" etc. ; force_open(key, day)
##   appraisal_skill() -> float 0..1      reputation + keen_eye + decor (pass to ItemDB.appraise)
##   perk_points() / perk_points_earned() / perk_def(id) / perk_defs() / can_buy_perk(id) / buy_perk(id)
##   story_chapter() -> 1..3               capstone perks carry "chapter" and stay locked until then
##   Specialties (data/perks.json reads/bench/bonus/network):
##   specialist_for(inst_or_category) -> perk id or ""   which owned specialty reads this on sight
##   specialist_preview(inst) -> {perk, stamp, note, fake} | {}   for venue inspect views (before buying)
##   inst.spec_read = {perk, stamp, note, day}   set by add_item(): appraised tight, fakes exposed (repro_known)
##   signal specialist_read(inst, perk) ; bench_factor(inst) -> [factor, perk] (applied to new workshop_jobs)
##   todays_call() / call_line(c) / accept_call() / decline_call() / contact_def(branch) / networks()
##   bonus("booth_slots"|"bench_slots") applied to booth_size / flags.ws_bench_slots as deltas
##   decor_defs() / decor_def(id) / owns_decor(id) / buy_decor(id) -> bool / place_decor(slot, id) /
##   remove_decor(slot) / decor_bonus(key) -> float   keys: appraisal, rep_daily, early_start,
##        clean_speed, repair_ease, booth_appeal, haggle_patience, bench_slots, radio_tips, sale_bonus
##   stats: Dictionary                    sold_count, sold_total, bought_count, spent_items, best_sale,
##                                        best_sale_name, best_rep, rent_paid, perk_bonus, days_played
##   day_summary(d := day) -> Dictionary  {income, expenses, net, entries:[...], acquired:[{id,paid}], sold:[{name,amount}]}
##   pending_events: Array                queued by end_day() for the hub to present (rent paid, game over,
##                                        season end, ...)
##   autosave on day start (disabled under the screenshot/test harness)
##
## ---- Integration additions ------------------------------------------------------------------------
##   autosave(why)                        mid-day save to slot 0 (app paused / Back-quit / venue checkout);
##                                        no-op on the title screen, under the harness or after game over
##   MORNING_SLOT (1) the latest morning, RENT_DAY_SLOT (2) the morning of the last rent day; both carry
##                                        stats.run_id so the game-over card only offers this run's saves
##   begin_trip(venue) ; jackpot_at(venue, d, wave) -> bool   the jackpot curve (rw5: follows the venue
##                                        rhythm: thrift rack days and spaced trips, unseen Swapline waves,
##                                        every 2-3 estate sales; generous in week one)
##   venue_log (rw5)                      visits, waves seen, thrift pieces taken (scenes/hub/venue_rhythm.gd)
##   book_worth() ; pace() -> {known, per_day, to_rent, cash_at_rent, rent, short}   hub "At this pace"
##   give_starter_stock()                 Rosalind's six unpriced pieces (intro hook `starter_stock`)
##   market (rw4)                         weekly trends: seed, the weeks read so far, card_week (see
##                                        scenes/hub/market_trends.gd; prices via ItemDB.trend_factor)
##   flags.dot_loan                       only from a pre-rw22 save: repaid with a rent the till covers ("loan_repaid")

signal money_changed(v: int)
signal time_changed(day: int, minute: int)
signal inventory_changed()
signal day_started(day: int)
signal job_finished(job: Dictionary)
signal reputation_changed(v: int)
signal perks_changed()
signal decor_changed()
signal specialist_read(inst: Dictionary, perk: String)   # a specialty read a newly acquired piece
## rw12: a main friend reached a friendship tier above any before (autoload/friendship.gd)
signal friendship_tier_up(npc: String, tier: int)

const DAY_START := 480   # 08:00
const DAY_END := 1260    # 21:00
const SAVE_PATH := "user://save_%d.json"
const SAVE_VERSION := 2
const SEASON_DAYS := 84  # 12 weeks

## Reputation milestones and sales milestones that each award one perk point.
## Perk points: 1 to start + 4 reputation + 5 sales milestones + 2 story beats = 12 at most over the
## season, against a 61-point tree: choosing what you become is the point.
const REP_MILESTONES := [25, 50, 70, 90]
const SALES_MILESTONES := [800, 3000, 7000, 14000, 22000]
const START_PERK_POINTS := 1
const MORNING_SLOT := 1
const RENT_DAY_SLOT := 2
const JACKPOT_VENUES := ["thrift", "online", "estate"]

var player_name: String = "Sam"
var money: int = 400
var day: int = 1
var minute: int = DAY_START
var reputation: int = 10
var inventory: Array = []          # Array[Dictionary] item instances
var booth: Array = []              # slot -> uid or ""
var booth_size: int = 8
var flags: Dictionary = {}
var relationships: Dictionary = {}
var customers: Dictionary = {}
var perks: Array = []
var decor: Dictionary = {}         # slot -> decor_id (placed)
var decor_owned: Array = []        # decor ids bought
var notebook: Dictionary = {}
var workshop_jobs: Array = []
var listings: Array = []           # Swapline listings (P7)
var ledger: Array = []             # {day, amount, reason}
var stats: Dictionary = {}
var rent_log: Array = []           # {week, amount, day, paid:bool, late:bool}
var rent_owed: int = 0
var rent_strikes: int = 0
var rent_grace_until: int = 0
var perk_points_spent: int = 0
var acquired_log: Array = []       # {day, id, paid, source}
var pending_events: Array = []
## Today's foot traffic already drawn into the booth (rw1): {day:int, used:float (traffic-hours),
## shifts:int, seen:Array[cid]}. A stale day reads as fresh; see booth_logic.gd "Foot traffic".
var foot_traffic: Dictionary = {}
## rw12: friendship with the main friends (autoload/friendship.gd): per friend {warm (chat / shopping /
## gift points, never in rel()), prel (rel steps that came from repeatable shopping), best (highest tier
## reached), tierup (tier whose line is due), chat_day, chat_i, last, heard:[hint ids], said:{line: day},
## wk / wk_n (this week's chats and shop days), hist:[{d, n, why}]}.
## Points = (relationships[npc] - prel) * FR.REL_PTS + warm.
var friendship: Dictionary = {}
const FR := preload("res://autoload/friendship.gd")
const CH := preload("res://autoload/chapters.gd")
## rw12 round 2: Vivian's rel in a new game (the rival band; enc_stand reads rel relative to this).
const VIVIAN_START := -2
## rw10: Mall Standing state (autoload/mall_standing.gd): credited pieces, tier, scenes seen, exhibitions.
var standing: Dictionary = {}
## Dot minding the booth while you're away (rw2): {on:bool, day:int, upto:int (minute settled to),
## log:{sales, walkouts, visitors, asked, from_day, from, to_day, to}} — see scenes/booth/dot_minder.gd.
var dot_minding: Dictionary = {}
## Weekly market trends (rw4): {seed:int, weeks:{"<week>": {up, down, up_pct, down_pct, up_reason,
## down_reason}}, card_week:int (last week whose Gazette card was shown)} — see scenes/hub/market_trends.gd.
var market: Dictionary = {}
## Venue rhythm (rw5): visits per venue, Swapline waves seen, thrift pieces taken off the current racks,
## the jackpot curve's per-venue counters — see scenes/hub/venue_rhythm.gd.
var venue_log: Dictionary = {}
## rw7: the Larkspur registry (autoload/larkspur.gd): where each of the five one-of-one pieces is.
var larkspur: Dictionary = {}
const LK := preload("res://autoload/larkspur.gd")
## rw17: favours by friendship tier (autoload/favours.gd): per friend {told (the level they've offered),
## told_d, and the favour's own state: Ike's call, Benny's page (x: uids, sold), June's requests (reqs),
## Marisol's preview (prev_day, took: {sale_day: [eid]}), Gus's tip (tip_day, tip_wk, tip), Vivian's looks
## this week (wk, n)}. A save from before it has none: nothing offered yet.
var favours: Dictionary = {}
const FV := preload("res://autoload/favours.gd")
## rw19: the Historical Society (autoload/society.gd "HS"): {open (the day Hazel came), visits, files read,
## pieces researched, loans (lent pieces live here, out of the inventory, until they come back), gifts, the
## Society's points, the plaque and the glass negatives paid for}. A save from before it: {} (not opened yet).
var society: Dictionary = {}
static func HS() -> GDScript:
	return load("res://autoload/society.gd")
## rw20: Hartwell's, the auction house in the city (autoload/hartwells.gd "HW"): {open (the day the room opened to
## you), intro, visits, cons (consigned pieces live here, out of the inventory, until their sale), sales (per sale
## day: lots viewed, marked, won; your lots' results), told (catalogue news), bought, sold, net, fees, spent}.
## A save from before it: {} (not opened yet).
var hartwells: Dictionary = {}
static func HW() -> GDScript:
	return load("res://autoload/hartwells.gd")
## rw21: the riverbank dig below the falls, masterworks and Agnes Thorne's charger (autoload/riverbank.gd "RB"):
## {open (the day Hazel's card came), plots (sittings, richness), the sitting in progress, shards and trays, finds,
## the urn's day, cg (the charger's trail), masterworks finished, materials spent}. A save from before it: {}.
var riverbank: Dictionary = {}
static func RB() -> GDScript:
	return load("res://autoload/riverbank.gd")
## rw10: Mall Standing (the mall's shared name: Sleepy -> Talked about -> Destination -> Landmark)
const MS := preload("res://autoload/mall_standing.gd")
## True while you run a booth shift yourself (not saved): Dot has nothing to mind then.
var tending_booth := false
var _dm: GDScript = null
var rng := RandomNumberGenerator.new()
var _uid_counter: int = 0
var autosave_enabled := true
## True between paying for a storage unit and carrying its contents home, and while a story scene plays: slot 0
## waits, so the app being closed in between can't leave a save with the money gone and nothing bought, or the
## scene behind you and nothing given. (Not saved.)
var hold_saves := false

var _perk_cache: Dictionary = {}
var _perk_list: Array = []
var _branch_list: Array = []
var _decor_cache: Dictionary = {}
var _decor_list: Array = []
var _last_rep: int = -1
var _read_queue: Array = []
var _read_flush_pending := false

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shotscript") or a.begins_with("--testscript"):
			autosave_enabled = false
	_load_defs()
	new_game()
	# rw12: daily chats and tier-up toasts (scenes/hub/friend_chat.gd), once every autoload is in
	_install_friend_chat.call_deferred()

func _install_friend_chat() -> void:
	if get_tree().root.get_node_or_null("FriendChat") == null:
		var fc: Node = load("res://scenes/hub/friend_chat.gd").new()
		fc.name = "FriendChat"
		get_tree().root.add_child(fc)

## The FriendChat layer (daily chat slips, tier-up toasts), or null.
func friend_chat() -> Node:
	return get_tree().root.get_node_or_null("FriendChat") if is_inside_tree() else null

func _process(_dt: float) -> void:
	# Other parts sometimes write `reputation` directly: notice and broadcast it.
	if reputation != _last_rep:
		reputation = clampi(reputation, 0, 100)
		_last_rep = reputation
		if reputation > int(stats.get("best_rep", 0)):
			stats["best_rep"] = reputation
		reputation_changed.emit(reputation)
	_adjust_jobs()
	_sync_slot_bonuses()

func new_game() -> void:
	player_name = "Sam"
	money = 400
	day = 1
	minute = DAY_START
	reputation = 10
	inventory = []
	booth_size = 8
	booth = []
	booth.resize(booth_size)
	booth.fill("")
	# a new game's shelf days follow the rw3 rules from the start (stock_age.gd MIGRATED_FLAG)
	flags = {"rw3_shelf_days": true}
	pad_booth()
	# rw12 round 2: Vivian starts as the rival (the polite answer in ch1_intro softens it, the cold one
	# deepens it; only the story brings her out of the rival band)
	relationships = {"vivian": VIVIAN_START}
	friendship = {}
	FR.migrate()
	favours = {}
	society = {}
	hartwells = {}
	riverbank = {}
	customers = {}
	perks = []
	decor = {}
	decor_owned = []
	notebook = {}
	workshop_jobs = []
	listings = []
	ledger = []
	stats = _fresh_stats()
	stats["run_id"] = "%d_%d" % [int(Time.get_unix_time_from_system()), randi() % 100000]
	stats["worth_morning"] = money
	rent_log = []
	rent_owed = 0
	rent_strikes = 0
	rent_grace_until = 0
	perk_points_spent = 0
	acquired_log = []
	pending_events = []
	foot_traffic = {}
	dot_minding = {}
	venue_log = {}
	larkspur = {}
	LK.data()
	standing = {}
	MS.data()
	MS.snapshot()   # rw10 round 2: the nightly word counts from nothing (day 1's sugar bowl is news)
	# rw4: each save gets its own run of market trends; under the test/screenshot harness a fixed seed
	# keeps the sims repeatable
	market = {"seed": (randi() % 1000000007) if autosave_enabled else 20261217}
	tending_booth = false
	_uid_counter = 0
	rng.seed = 1337
	_last_rep = reputation
	_read_queue = []

func _fresh_stats() -> Dictionary:
	return {"sold_count": 0, "sold_total": 0, "bought_count": 0, "spent_items": 0, "best_sale": 0,
		"best_sale_name": "", "best_rep": 10, "rent_paid": 0, "perk_bonus": 0, "days_played": 0,
		"story_spent": 0, "spec_reads": 0, "spec_fakes": 0, "spec_hours": 0, "network_sales": 0,
		"network_buys": 0}

func next_uid() -> String:
	_uid_counter += 1
	return "i_%06d" % _uid_counter

# --- money -------------------------------------------------------------
func add_money(d: int, reason: String = "") -> void:
	if reason == "Swapline sale" and d > 0:
		reason = _swapline_reason(d)
	money += d
	ledger.append({"day": day, "amount": d, "reason": reason})
	if d > 0 and _is_sale(reason):
		stats["sold_count"] = int(stats.get("sold_count", 0)) + 1
		stats["sold_total"] = int(stats.get("sold_total", 0)) + d
		if d > int(stats.get("best_sale", 0)):
			stats["best_sale"] = d
			stats["best_sale_name"] = _sale_name(reason)
	elif d < 0 and _is_purchase(reason):
		stats["spent_items"] = int(stats.get("spent_items", 0)) - d
	money_changed.emit(money)

## P7 books Swapline sales as "Swapline sale": name the item from the listing that just sold.
func _swapline_reason(d: int) -> String:
	var now := abs_minute()
	for i in range(listings.size() - 1, -1, -1):
		var l: Dictionary = listings[i]
		if bool(l.get("sold", false)) and int(l.get("sold_price", -1)) == d and int(l.get("sold_at", -999)) >= now - 1:
			return "Sold %s on Swapline" % str(ItemDB.get_def(str(l.get("id", ""))).get("name", "an item"))
	return "Swapline sale"

func spend(cost: int, reason: String = "") -> bool:
	if cost > money:
		return false
	add_money(-cost, reason)
	return true

## Ledger classification (reasons are free text written by each part).
static func _is_sale(reason: String) -> bool:
	var r := reason.to_lower()
	return r.begins_with("sold") or r.contains("sale") and not r.begins_with("estate sale") or r.begins_with("commission") or r.begins_with("request")

## How the lines that aren't for stock begin (never a word anywhere in the line: a piece can be called anything).
const UPGRADE_LINES := ["workshop", "decor", "booth decor", "booth expansion", "dot's list"]
const COST_LINES := ["dot's cut", "swapline listing fee", "swapline deposit", "hauling", "hartwell's specialist's fee", "hartwell's bought-in fee",
	"restorer", "restoring the", "paid benny back", "paid dot back", "the historical society", "staked and lost", "coffee for the room", "returned", "refund"]

static func _is_purchase(reason: String) -> bool:
	# (a deposit is the first part of a piece's price)
	return ledger_kind({"amount": -1, "reason": reason}) == "stock" or reason == "Swapline deposit"

static func _sale_name(reason: String) -> String:
	if reason.to_lower().begins_with("sold "):
		return reason.substr(5)
	return reason

## Category of a ledger line, for the evening summary and the office ledger board.
static func ledger_kind(e: Dictionary) -> String:
	var r := str(e.get("reason", "")).to_lower()
	var a := int(e.get("amount", 0))
	if r.begins_with("rent"):
		return "rent"
	if a > 0:
		return "sale" if _is_sale(str(e.get("reason", ""))) else "other_in"
	if UPGRADE_LINES.any(func(s): return r.begins_with(s)):
		return "upgrade"
	if COST_LINES.any(func(s): return r.begins_with(s)):
		return "costs"
	return "stock"

# --- reputation ---------------------------------------------------------
func add_reputation(d: int) -> void:
	var nv := clampi(reputation + d, 0, 100)
	if nv == reputation:
		return
	reputation = nv
	_last_rep = nv
	if nv > int(stats.get("best_rep", 0)):
		stats["best_rep"] = nv
	reputation_changed.emit(nv)

func reputation_title(r: int = -1) -> String:
	if r < 0:
		r = reputation
	if r >= 85:
		return "Local legend"
	if r >= 65:
		return "Trusted dealer"
	if r >= 45:
		return "Known name"
	if r >= 25:
		return "Familiar face"
	return "New in town"

# --- time --------------------------------------------------------------
func abs_minute() -> int:
	return day * 1440 + minute

func time_string() -> String:
	var h := minute / 60
	var m := minute % 60
	var ampm := "AM" if h < 12 else "PM"
	var h12 := h % 12
	if h12 == 0:
		h12 = 12
	return "%d:%02d %s" % [h12, m, ampm]

func minutes_left_today() -> int:
	return max(0, DAY_END - minute)

func day_start_minute() -> int:
	return DAY_START - int(bonus("early_start"))

func advance_time(minutes: int) -> void:
	minute += minutes
	_check_jobs()
	dot_minder().stamp_shelf(day)
	dot_catch_up()
	time_changed.emit(day, minute)

## Dot minding the booth (rw2): settle the time that has passed while you were away.
func dot_minder() -> GDScript:
	if _dm == null:
		_dm = load("res://scenes/booth/dot_minder.gd")
	return _dm

func dot_catch_up(force := false) -> void:
	if bool(dot_minding.get("on", false)):
		dot_minder().catch_up(force)

## Roll over to the next morning. Collects rent at the end of every 7th day, applies daily decor
## buffs, autosaves, and queues `pending_events` for the hub to present.
func end_day() -> void:
	stats["days_played"] = int(stats.get("days_played", 0)) + 1
	var ending_day := day
	if str(flags.get("hustle_listed", "")) == "joined":
		var SM = load("res://scenes/booth/swapline_market.gd")
		if SM:
			SM.catch_up()
		_hustle_check()
	# Dot keeps the booth open until closing if she's minding it: her sales count toward the rent
	if bool(dot_minding.get("on", false)):
		dot_minder().close_day()
	_log_pace()
	# the town makes up its mind what your booth is known for (scenes/booth/known_for.gd)
	load("res://scenes/booth/known_for.gd").night()
	load("res://scenes/booth/word.gd").night()
	# rw17: Benny's page sells overnight (at the tag, no fee): in the till before the rent's counted
	var fav_news: Array = FV.night()
	if ending_day % 7 == 0 and not bool(flags.get("game_over", false)):
		_collect_rent(ending_day / 7)
	day += 1
	minute = day_start_minute()
	_check_jobs()
	# rw17: June's finds come in with the morning (and a find left a week goes in her window)
	fav_news.append_array(FV.morning())
	# rw19: a loan comes home from the Historical Society's case; the plaque goes up at the works
	var hs_news: Array = HS().night()
	if not hs_news.is_empty():
		pending_events.append({"type": "society_news", "lines": hs_news})
	# rw20: Hartwell's settles your lots after a sale you weren't in the room for; the catalogue comes a week ahead
	var hw_news: Array = HW().night()
	if not hw_news.is_empty():
		pending_events.append({"type": "hartwells_news", "lines": hw_news})
	# a Close friend or Kindred spirit sends a buyer for a piece you hold (the morning's card; Monti 2026-12-19)
	if not FR.buyer_night().is_empty():
		pending_events.append({"type": "friend_buyer"})
	# rw21: a masterwork restored overnight
	var rb_news: Array = RB().night()
	if not rb_news.is_empty():
		pending_events.append({"type": "riverbank_news", "lines": rb_news})
	if not fav_news.is_empty():
		pending_events.append({"type": "favour_news", "lines": fav_news})
	# rw8: Larkspur pieces held elsewhere move on along their chains (Vivian at the end), pricier each move;
	# the morning's word on it (who sold what to whom, a piece about to move) waits for the hub
	var lc := LK.chains()
	var lk_news: Array = lc.morning_news(lc.tick())
	if not lk_news.is_empty():
		pending_events.append({"type": "lark_news", "lines": lk_news})
	# rw10: the mall's standing (a new tier's scene plays at the hub this morning); round 2: what moved
	# it today, as a quiet toast in the morning ("The Nest's name grows: +18 (Larkspur creamer) · ...")
	MS.refresh()
	var sn: Dictionary = MS.night_news()
	if str(sn.line) != "":
		pending_events.append({"type": "standing_news", "line": str(sn.line), "delta": int(sn.delta)})
	var rd := int(decor_bonus("rep_daily"))
	if rd > 0 and day % 2 == 0:
		add_reputation(rd)
	if has_perk("town_favourite"):
		add_reputation(1)
	if ending_day >= SEASON_DAYS and not bool(flags.get("season_over", false)) and not bool(flags.get("game_over", false)):
		flags["season_over"] = true
		pending_events.append({"type": "season_end"})
	stats["worth_morning"] = book_worth()
	day_started.emit(day)
	time_changed.emit(day, minute)
	if autosave_enabled and not bool(flags.get("game_over", false)):
		save_game(0)
		save_game(MORNING_SLOT)
		if days_until_rent() == 0:
			save_game(RENT_DAY_SLOT)

## Mid-day autosave (slot 0, what Continue loads): the app going to the background, Back-to-quit, and
## every venue checkout, so the OS killing the app never costs a day of buying and selling.
func autosave(_why: String = "") -> void:
	if not autosave_enabled or bool(flags.get("game_over", false)):
		return
	var rk := str(Router.current_key) if Router else ""
	if rk == "" or rk == "title":
		return
	save_game(0)

## Around a story scene and all it marks and gives: the day so far is saved first, and the next save has the whole
## scene. Closed in between, it plays again.
##   var held := GameState.begin_scene()   # before anything marks the scene as seen
##   ...
##   GameState.end_scene(held)             # (false inside a longer scene: that one lets go)
func begin_scene() -> bool:
	if hold_saves:
		return false
	autosave("scene")
	hold_saves = true
	return true

func end_scene(held: bool) -> void:
	if held:
		hold_saves = false

# --- pace (hub planner: "At this pace") ----------------------------------------
## Cash plus what the stock in hand cost you: buying turns cash into stock without changing it, so a
## day's change is what you actually made (sales over cost, minus fees and gas), before rent.
func book_worth() -> int:
	var w := money
	for it in inventory:
		w += maxi(0, int(it.get("paid", 0)))
	# rw19: a piece lent to the Historical Society's case is still yours
	for l in society.get("loans", []):
		if typeof(l) == TYPE_DICTIONARY and l.get("inst") is Dictionary:
			w += maxi(0, int((l.inst as Dictionary).get("paid", 0)))
	# rw20: a piece consigned to Hartwell's is still yours until it sells
	w += HW().worth_held()
	return w

func _log_pace() -> void:
	var op := book_worth() - int(stats.get("worth_morning", 400))
	var lg: Array = stats.get("pace_log", [])
	lg.append(op)
	if lg.size() > 7:
		lg = lg.slice(lg.size() - 7)
	stats["pace_log"] = lg

## {known, per_day, to_rent (expected gain from now until rent night), cash_at_rent, rent, short}
## The average of the last three days' operating result (rent left out), today counted as still to come
## unless it's already done better than that.
func pace() -> Dictionary:
	var lg: Array = stats.get("pace_log", [])
	var rent := rent_for_week((day - 1) / 7 + 1)
	if lg.is_empty():
		return {"known": false, "per_day": 0, "to_rent": 0, "cash_at_rent": money, "rent": rent, "short": maxi(0, rent - money)}
	var recent: Array = lg.slice(maxi(0, lg.size() - 3))
	var tot := 0
	for v in recent:
		tot += int(v)
	var per := int(round(float(tot) / float(recent.size())))
	var today_so_far := book_worth() - int(stats.get("worth_morning", book_worth()))
	var to_rent := per * days_until_rent() + maxi(0, per - today_so_far)
	var cash := money + to_rent
	return {"known": true, "per_day": per, "to_rent": to_rent, "cash_at_rent": cash, "rent": rent, "short": maxi(0, rent - cash)}

# --- jackpot curve -----------------------------------------------------------
## Called once when a sourcing visit actually starts (VenueGate.note_trip). Records the visit for the
## venue rhythm (rw5, scenes/hub/venue_rhythm.gd) and decides whether this trip hides today's sleeper:
## the thrift's new-rack days (Tue, Fri) and well-spaced trips, a Swapline wave you haven't seen yet
## (every other one), every 2-3 estate sales; week one stays generous so a beginner's first flips pay.
## A picked-over floor (back the very next day) never hides one.
func begin_trip(venue: String) -> void:
	var VR = load("res://scenes/hub/venue_rhythm.gd")
	var key := "%d:%s" % [day, venue]
	if venue == "online":
		key = "w%d:online" % int(VR.wave_now())
	var seen: Array = stats.get("trip_keys", [])
	if seen.has(key):
		return
	seen.append(key)
	if seen.size() > 16:
		seen = seen.slice(seen.size() - 16)
	stats["trip_keys"] = seen
	stats["trips"] = int(stats.get("trips", 0)) + 1
	# (one sleeper per venue per day: a Swapline find this morning doesn't use up the thrift's rack day)
	if JACKPOT_VENUES.has(venue) and not _jackpot_rec_on(venue, day):
		var eligible: bool = venue != "online" or bool(VR.wave_unseen())
		if eligible:
			var hit: bool = VR.jackpot_for(venue, day)
			VR.note_jackpot(venue, day, hit)
			if hit:
				var wv: int = int(VR.wave_now()) if venue == "online" else -1
				var jp: Dictionary = stats.get("jp", {}) if stats.get("jp", {}) is Dictionary else {}
				jp[venue] = {"day": day, "wave": wv}
				stats["jp"] = jp
				# (the latest find, any venue: what saves from before rw5 round 2 kept)
				stats["jackpot_day"] = day
				stats["jackpot_venue"] = venue
				stats["jackpot_wave"] = wv
				stats["trips_since_jackpot"] = 0
				stats["jackpots"] = int(stats.get("jackpots", 0)) + 1
			else:
				stats["trips_since_jackpot"] = int(stats.get("trips_since_jackpot", 0)) + 1
	VR.record_visit(venue, day)
	if venue == "online":
		VR.note_wave("online", int(VR.wave_now()))

## Does `venue`'s stock for day `d` carry today's guaranteed sleeper? (Swapline: pass the wave key as
## `wave` to ask about one wave of listings.)
func jackpot_at(venue: String, d: int, wave: int = -1) -> bool:
	# rw5 round 2: each venue keeps its own latest find (stats.jp); the single latest-find record is
	# still read (old saves, and the shot scripts set it directly)
	var recs: Array = []
	var jp = stats.get("jp", {})
	if jp is Dictionary and (jp as Dictionary).get(venue, null) is Dictionary:
		var r: Dictionary = jp[venue]
		recs.append([int(r.get("day", -1)), int(r.get("wave", -1))])
	if str(stats.get("jackpot_venue", "")) == venue:
		recs.append([int(stats.get("jackpot_day", -1)), int(stats.get("jackpot_wave", -1))])
	for r in recs:
		var jd: int = r[0]
		var jw: int = r[1]
		# (a Swapline sleeper belongs to the wave it was found in; a jackpot set some other way, by day)
		if wave >= 0 and jw >= 0 and (jw / 2 == jd or jw / 2 == jd - 1):
			if jw == wave:
				return true
		elif jd == d:
			return true
	return false

## A trip to `venue` on day d already decided today's sleeper there (found one).
func _jackpot_rec_on(venue: String, d: int) -> bool:
	var jp = stats.get("jp", {})
	if jp is Dictionary and (jp as Dictionary).get(venue, null) is Dictionary:
		return int((jp[venue] as Dictionary).get("day", -1)) == d
	return str(stats.get("jackpot_venue", "")) == venue and int(stats.get("jackpot_day", -1)) == d

func week() -> int:
	return (day - 1) / 7 + 1

## 0 = Monday ... 6 = Sunday (day 1 is a Monday).
func weekday_index(d: int = -1) -> int:
	if d < 0:
		d = day
	return (maxi(d, 1) - 1) % 7

func _check_jobs() -> void:
	var now := abs_minute()
	var still: Array = []
	for j in workshop_jobs:
		if j.get("done_at_abs_minute", 0) <= now:
			# rw21: a masterwork's stage comes off the bench (the next stage opens, wherever you are)
			if str(j.get("kind", "")) == "masterwork":
				RB().job_done(j)
			job_finished.emit(j)
		else:
			still.append(j)
	workshop_jobs = still

# --- rent --------------------------------------------------------------
## A soft ramp while you find your feet ($200, $275, then $350 in week 3), rising to $600 by week 12
## (rounded to $25); the good_tenant perk takes 10% off.
const RENT_RAMP := [200, 275]
func rent_for_week(w: int) -> int:
	var base := int(round((350.0 + 250.0 * clampf(float(w - 3) / 9.0, 0.0, 1.0)) / 25.0) * 25.0)
	if w >= 1 and w <= RENT_RAMP.size():
		base = int(RENT_RAMP[w - 1])
	if has_perk("good_tenant"):
		base = int(round(base * 0.9 / 5.0) * 5.0)
	return base

## Days until the next rent day (every 7th day). 0 = due tonight.
func days_until_rent() -> int:
	return (7 - (day % 7)) % 7

func rent_due_today() -> bool:
	return days_until_rent() == 0

func next_rent() -> int:
	var w := (day - 1) / 7 + 1
	return rent_for_week(w) + debt_due(w)

## Benny's teapot loan (flags.benny_debt) is collected together with the rent from week 10 on.
func debt_due(w: int) -> int:
	return int(flags.get("benny_debt", 0)) if w >= 10 else 0

## rw22 (Monti's rule): a rent night the till can't cover ends the run. No grace, no late marks, no rescue: the
## rent comes out of the till at closing (after Dot's last sales and Benny's page) or the lease goes. Debts can
## wait: Benny's teapot loan (and an old save's Dot loan) are taken with a rent the till covers both, never a
## game over by themselves.
func _collect_rent(w: int) -> void:
	var amt := rent_for_week(w)
	if money < amt:
		rent_log.append({"week": w, "amount": amt, "day": day, "paid": false, "late": true})
		_game_over("rent", amt, amt - money)
		return
	add_money(-amt, "Rent: week %d" % w)
	stats["rent_paid"] = int(stats.get("rent_paid", 0)) + amt
	rent_log.append({"week": w, "amount": amt, "day": day, "paid": true, "late": false})
	pending_events.append({"type": "rent_paid", "amount": amt, "week": w})
	var debt := debt_due(w)
	if debt > 0 and money >= debt:
		add_money(-debt, "Paid Benny back: the teapot loan")
		flags["benny_debt"] = 0
		flags["benny_debt_repaid"] = true
		pending_events.append({"type": "debt_paid", "amount": debt})
	elif debt > 0:
		# can't cover both: Benny waits, the rent doesn't
		flags["benny_debt_late"] = true
	_repay_dot_loan(w)

## A save from before rw22 (grace days, late marks, Dot's rescue loan): back rent still owed becomes a plain debt
## to Dot (flags.dot_loan), repaid with a rent night the till covers both; late marks and grace are forgotten.
func _migrate_rent() -> void:
	if rent_owed > 0:
		flags["dot_loan"] = int(flags.get("dot_loan", 0)) + rent_owed
		for r in rent_log:
			if not bool(r.get("paid", false)):
				r["paid"] = true
				r["loan"] = true
	rent_owed = 0
	rent_strikes = 0
	rent_grace_until = 0
	flags.erase("clean_weeks")

## An old save's Dot loan (see _migrate_rent) comes back with a rent the till covers both: all of it, no interest.
func _repay_dot_loan(_w: int) -> void:
	var loan := int(flags.get("dot_loan", 0))
	if loan <= 0 or money < loan:
		return
	add_money(-loan, "Paid Dot back: her loan")
	flags["dot_loan"] = 0
	flags["dot_loan_repaid"] = true
	pending_events.append({"type": "loan_repaid", "amount": loan})

## What the till is short of tonight's rent (0 when it covers it, or when tonight isn't rent night).
func rent_short_tonight() -> int:
	if not rent_due_today():
		return 0
	return maxi(0, rent_for_week((day - 1) / 7 + 1) - money)

func _game_over(why: String, rent := 0, short := 0) -> void:
	flags["game_over"] = true
	flags["game_over_reason"] = why
	flags["game_over_short"] = short
	flags["game_over_day"] = day   # the rent night's day (the day counter moves on after the night)
	pending_events.append({"type": "game_over", "reason": why, "owed": rent, "short": short, "till": money})

# --- venues --------------------------------------------------------------
const VENUE_SCHEDULE := {
	"estate": [4, 5],        # Fri, Sat
	"auction": [2, 5],       # Wed, Sat
	"society": [1, 3, 5],    # rw19: the Historical Society, Tue, Thu, Sat (10 AM to 3 PM; once Hazel's asked you up)
	"hartwells": [3],        # rw20: Hartwell's, every Thursday from day 67 (HW.sale_on)
}

func venue_open(key: String, d: int = -1) -> bool:
	if d < 0:
		d = day
	key = key.trim_prefix("venue_")
	if key == "antique_store":
		key = "antique"
	if forced_open(key, d):
		return true
	if key == "society" and not HS().unlocked():
		return false
	if key == "hartwells":
		return HW().unlocked() and HW().sale_on(d)
	if key == "riverbank":
		return RB().unlocked() and RB().day_reason(d) == ""
	if VENUE_SCHEDULE.has(key):
		return weekday_index(d) in VENUE_SCHEDULE[key]
	return true

## Opens `key` on day `d` (default today) whatever the schedule. A venue can be forced open on several days.
func force_open(key: String, d: int = -1) -> void:
	var fo: Dictionary = flags.get("force_open", {}) if typeof(flags.get("force_open", {})) == TYPE_DICTIONARY else {}
	var want := day if d < 0 else d
	var cur = fo.get(key, [])
	var days: Array = []
	if typeof(cur) == TYPE_ARRAY:
		days = cur
	elif typeof(cur) in [TYPE_INT, TYPE_FLOAT]:
		days = [int(cur)]
	if not days.has(want):
		days.append(want)
	fo[key] = days
	flags["force_open"] = fo

## True when the story forced `key` open today (a special event, not the normal schedule).
func forced_open(key: String, d: int = -1) -> bool:
	var fo: Dictionary = flags.get("force_open", {}) if typeof(flags.get("force_open", {})) == TYPE_DICTIONARY else {}
	var cur = fo.get(key, null)
	var want := day if d < 0 else d
	if typeof(cur) == TYPE_ARRAY:
		for x in cur:
			if int(x) == want:
				return true
		return false
	if typeof(cur) in [TYPE_INT, TYPE_FLOAT]:
		return int(cur) == want
	return false

## The special event at a venue today, if the story staged one you haven't played yet: {title, teaser} (else {}).
## Story beats register these with `call event <venue> <day_offset> <id>`; see STORY_EVENTS.
func venue_event(key: String, d: int = -1) -> Dictionary:
	var ev: Dictionary = flags.get("venue_events", {}) if typeof(flags.get("venue_events", {})) == TYPE_DICTIONARY else {}
	var want := day if d < 0 else d
	var e = ev.get("%s@%d" % [key, want], null)
	if typeof(e) == TYPE_STRING and STORY_EVENTS.has(e):
		if e == "unit_31c" and flag("finale_done") or load("res://scenes/hub/story_director.gd").event_over(e):
			return {}
		return STORY_EVENTS[e]
	return {}

const STORY_EVENTS := {
	"reyes_sale": {"id": "reyes_sale", "title": "The Reyes house sale", "teaser": "Marisol's family sale: the Reyes house"},
	"albright_stand": {"id": "albright_stand", "title": "A Larkspur cake stand", "teaser": "June has a Larkspur cake stand. Vivian's bidding"},
	"teapot_listing": {"id": "teapot_listing", "title": "Two Larkspur teapots", "short": "Teapots!", "teaser": "Two 'Larkspur teapots' listed this morning"},
	"ike_cart": {"id": "ike_cart", "title": "Ike's Kessler pallet", "teaser": "Ike put a Kessler pallet in the dig bin"},
	"unit_31c": {"id": "unit_31c", "title": "Unit 31C", "teaser": "One lot only: Unit 31C, the Kessler unit"},
	"benny_haul": {"id": "benny_haul", "title": "Benny's barn finds", "teaser": "Your 'barn find' listings are live"},
}

func add_venue_event(key: String, d: int, id: String) -> void:
	var ev: Dictionary = flags.get("venue_events", {}) if typeof(flags.get("venue_events", {})) == TYPE_DICTIONARY else {}
	ev["%s@%d" % [key, d]] = id
	flags["venue_events"] = ev
	force_open(key, d)

func venue_days(key: String) -> String:
	match key:
		"estate": return "Fri & Sat"
		"auction": return "Wed & Sat"
		"society": return "Tue, Thu & Sat"
		"hartwells": return "Thursdays"
		"riverbank": return "When the river's low"
	return "Every day"

## Days from today until `key` is next open (0 = today).
func days_until_open(key: String) -> int:
	for i in 8:
		var saved := day
		day = saved + i
		var o := venue_open(key)
		day = saved
		if o:
			return i
	return 7

# --- appraisal -----------------------------------------------------------
## 0..1 skill for ItemDB.appraise(): grows with reputation, keen_eye, dots_protege and office decor.
func appraisal_skill() -> float:
	var s := 0.12 + reputation * 0.0035
	if has_perk("keen_eye"):
		s += 0.25
	if has_perk("dots_protege"):
		s += 0.15
	if has_perk("rosalinds_margins"):
		s += 0.1
	s += decor_bonus("appraisal")
	return clampf(s, 0.0, 1.0)

# --- inventory ---------------------------------------------------------
func add_item(inst: Dictionary) -> void:
	if not inst.has("uid") or inst.uid == "":
		inst.uid = next_uid()
	inventory.append(inst)
	if int(inst.get("paid", 0)) > 0 or str(inst.get("source", "")) != "":
		stats["bought_count"] = int(stats.get("bought_count", 0)) + 1
		acquired_log.append({"day": day, "id": str(inst.get("id", "")), "paid": int(inst.get("paid", 0)), "source": str(inst.get("source", "")), "uid": str(inst.uid)})
		if acquired_log.size() > 400:
			acquired_log = acquired_log.slice(acquired_log.size() - 400)
	if inst.has("spec_read") and typeof(inst.spec_read) == TYPE_DICTIONARY and bool(inst.spec_read.get("preview", false)):
		inst.erase("spec_read")   # a venue preview: the real read (tight appraisal, fake exposed) happens now
	if not inst.has("spec_read") and not inst.has("hustle"):
		_apply_read(inst)
	# rw7: a genuine Larkspur piece becomes "yours" in the registry (a second genuine copy can't exist)
	LK.on_added(inst)
	inventory_changed.emit()
	# rw14: a piece bought at a venue that a friend you know would love: a gift idea (a tappable note)
	if int(inst.get("paid", 0)) > 0 and str(Router.current_key).begins_with("venue_"):
		_gift_idea.call_deferred(inst)
	if int(inst.get("paid", 0)) > 0:
		_tucked_in(str(inst.get("source", "")))

## Now and then there's something for the booth in with what you bought (scenes/booth/deco.gd).
func _tucked_in(source: String) -> void:
	var DC = load("res://scenes/booth/deco.gd")
	var key: String = DC.search(source)
	if key != "" and str(Router.current_key).begins_with("venue_"):
		var e: Dictionary = DC.by_key(key)
		Toast.show_toast("Tucked in with it: %s, %s." % [str(e.name).to_lower(), DC.KIND_WORDS[str(e.kind)]], "good", "gift", 4.0)

func _gift_idea(inst: Dictionary) -> void:
	load("res://scenes/hub/set_aside.gd").idea(inst)

## True while a piece sits on the workshop bench (cleaning / repair / restore job running). Pieces on the
## bench can't be displayed, listed or sold anywhere until the job finishes.
func is_on_bench(uid: String) -> bool:
	if uid == "":
		return false
	for j in workshop_jobs:
		if typeof(j) == TYPE_DICTIONARY and str(j.get("uid", "")) == uid:
			return true
	return false

## How long the list of displays is (booth_logic.gd capacity(); what fits is up to scenes/booth/layout.gd).
func booth_capacity() -> int:
	var BL = load("res://scenes/booth/booth_logic.gd")
	if BL:
		return int(BL.capacity())
	return booth_size

## Pads `booth` with empty slots up to the booth's real capacity (so "x of N stocked" is right).
func pad_booth() -> void:
	var n := booth_capacity()
	while booth.size() < n:
		booth.append("")
	for i in booth.size():
		if booth[i] == null:
			booth[i] = ""

## `to`: who takes it (rw7: a genuine Larkspur piece moves to them in the registry, see larkspur.gd
## holder ids: "customer:<cid>", "swapline:<handle>", "vivian"...). Nothing is ever lost from the registry.
func remove_item(uid: String, to: String = "", note: String = "") -> void:
	for i in inventory.size():
		if inventory[i].get("uid", "") == uid:
			var gone: Dictionary = inventory[i]
			inventory.remove_at(i)
			LK.on_removed(gone, to, note)
			break
	stacks().remove(uid)
	inventory_changed.emit()

## Stacks on the booth's shelves (scenes/booth/stacks.gd): anything that takes a piece off a shelf goes through
## its remove(), so the next piece down comes to the top.
func stacks() -> GDScript:
	if _stacks == null:
		_stacks = load("res://scenes/booth/stacks.gd")
	return _stacks

var _stacks: GDScript = null

func _find_by_id(id: String) -> Dictionary:
	for it in inventory:
		if str(it.get("id", "")) == id:
			return it
	return {}

func get_item(uid: String) -> Dictionary:
	for it in inventory:
		if it.get("uid", "") == uid:
			return it
	return {}

## Story flags mirroring what the player holds: has_teapot, has_creamer, has_sugar_bowl, has_cake_stand,
## has_vase (0/1) and larkspur_count. Called before every story beat.
func refresh_story_flags() -> void:
	# rw7: the registry is the truth (reconciled with your stock and the story first)
	LK.sync()
	for p in ["teapot", "creamer", "sugar_bowl", "cake_stand", "vase"]:
		flags["has_" + p] = 1 if LK.state("larkspur_" + p) == "yours" else 0
		# rw8: Vivian holds it right now (the chains' catch-all; w9 reads lk_vivian_cake_stand)
		flags["lk_vivian_" + p] = 1 if LK.state("larkspur_" + p) == "elsewhere" and LK.holder("larkspur_" + p) == "vivian" else 0
	flags["larkspur_count"] = LK.count_yours()
	# the Order of the Quiet Lantern regalia (#36)
	var lan := {}
	for it in inventory:
		var lid := str(it.get("id", ""))
		if lid.begins_with("lantern_") and bool(it.get("authentic", true)):
			lan[lid] = true
	for lp in ["gavel", "apron", "ring", "cipher", "lamp", "minutes"]:
		flags["has_lantern_" + lp] = 1 if lan.has("lantern_" + lp) else 0
	flags["lantern_count"] = lan.size()
	for pk in perks:
		flags["perk_" + str(pk)] = 1

## How many distinct Larkspur pieces the player holds right now (rw7: read from the registry;
## reproductions, the gift-shop creamer and the dealer's teapot, never count toward the set).
func larkspur_count() -> int:
	LK.sync()
	return LK.count_yours()

## rw7: the Larkspur registry helper (autoload/larkspur.gd).
func lark() -> GDScript:
	return LK

# --- flags & relationships -------------------------------------------
func set_flag(k: String, v: Variant = true) -> void:
	flags[k] = v

func flag(k: String) -> Variant:
	return flags.get(k, null)

## d whole steps. Customers and minor characters: a plain int. The main friends: rel() moves (every old
## perk reads it) and, through autoload/friendship.gd, the friendship tier, history and celebration follow.
## kind "shop" marks a repeatable purchase step (June's $60+ buys, Marisol's sales): rel() still moves, but
## toward friendship it counts as weekly-capped shopping warmth. `why` goes in the history.
func add_rel(npc: String, d: int, why := "", kind := "") -> void:
	if FR.is_friend(npc):
		FR.add_rel(npc, d, why, kind)
		return
	relationships[npc] = int(relationships.get(npc, 0)) + d

func rel(npc: String) -> int:
	return int(relationships.get(npc, 0))

# --- rw12: friendship (autoload/friendship.gd) ----------------------------------
## Friendship points (10 = one rel step). Tiers: -1 rival band, 0 Acquaintance .. 4 Kindred spirit.
func friend_points(npc: String) -> int:
	return FR.points(npc)

func friend_tier(npc: String) -> int:
	return FR.tier(npc)

func friend_tier_name(npc: String) -> String:
	return FR.tier_name(npc)

## n friendship points (warmth: chats, gifts) with a short reason for the history; rel() doesn't move.
## Returns {tier, old, up}.
func add_friendship(npc: String, n: int, why := "") -> Dictionary:
	return FR.add(npc, n, why)

func has_perk(p: String) -> bool:
	return perks.has(p)

# --- perks ---------------------------------------------------------------
func _load_defs() -> void:
	_perk_cache = {}
	_perk_list = []
	_branch_list = []
	var pd = _read_json("res://data/perks.json")
	if typeof(pd) == TYPE_DICTIONARY:
		_branch_list = pd.get("branches", [])
		for p in pd.get("perks", []):
			_perk_cache[str(p.id)] = p
			_perk_list.append(p)
	_decor_cache = {}
	_decor_list = []
	var dd = _read_json("res://data/decor.json")
	if typeof(dd) == TYPE_DICTIONARY:
		for d in dd.get("decor", []):
			_decor_cache[str(d.id)] = d
			_decor_list.append(d)

static func _read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	return JSON.parse_string(f.get_as_text())

func perk_defs() -> Array:
	return _perk_list

func perk_branches() -> Array:
	return _branch_list

func perk_def(id: String) -> Dictionary:
	return _perk_cache.get(id, {})

func perk_points_earned() -> int:
	var n := START_PERK_POINTS
	var br := maxi(int(stats.get("best_rep", 0)), reputation)
	for m in REP_MILESTONES:
		if br >= m:
			n += 1
	var st := int(stats.get("sold_total", 0))
	for m in SALES_MILESTONES:
		if st >= m:
			n += 1
	n += int(stats.get("perk_bonus", 0))
	n += free_play_perk_points()
	return n

## Rework step 22: the free-play year keeps the perk tree growing (the season's milestones run out at $22,000):
## a point for every FREE_PLAY_PERK_SALES sold since you chose Continue (flags.fp_sold0, taken then), at most
## FREE_PLAY_PERK_MAX. The season's own points don't change.
const FREE_PLAY_PERK_SALES := 25000
const FREE_PLAY_PERK_MAX := 8
func free_play_perk_points() -> int:
	if not bool(flags.get("free_play", false)) or not flags.has("fp_sold0"):
		return 0
	return clampi((int(stats.get("sold_total", 0)) - int(flags.fp_sold0)) / FREE_PLAY_PERK_SALES, 0, FREE_PLAY_PERK_MAX)

func perk_points() -> int:
	return maxi(0, perk_points_earned() - perk_points_spent)

## Next milestone that will award a point: {kind:"rep"|"sales", at:int, now:int} or {}.
func next_perk_milestones() -> Array:
	var out: Array = []
	var br := maxi(int(stats.get("best_rep", 0)), reputation)
	for m in REP_MILESTONES:
		if br < m:
			out.append({"kind": "rep", "at": m, "now": br})
			break
	var st := int(stats.get("sold_total", 0))
	for m in SALES_MILESTONES:
		if st < m:
			out.append({"kind": "sales", "at": m, "now": st})
			break
	# rw22: playing on, the next free-play point (sold since Continue)
	var sales_left := false
	for o in out:
		sales_left = sales_left or str(o.kind) == "sales"
	if not sales_left and bool(flags.get("free_play", false)) and flags.has("fp_sold0") and free_play_perk_points() < FREE_PLAY_PERK_MAX:
		var base := int(flags.fp_sold0)
		out.append({"kind": "sales", "at": base + (free_play_perk_points() + 1) * FREE_PLAY_PERK_SALES, "now": st})
	return out

## "" if buyable, otherwise a short reason ("Owned", "Needs Keen Eye", "Needs 2 points").
func perk_block_reason(id: String) -> String:
	var p := perk_def(id)
	if p.is_empty():
		return "Unknown perk"
	if has_perk(id):
		return "Owned"
	if int(p.get("chapter", 0)) > story_chapter():
		return "Opens in Chapter %d" % int(p.chapter)
	for req in p.get("requires", []):
		if not has_perk(str(req)):
			return "Needs " + str(perk_def(str(req)).get("name", req))
	var c := int(p.get("cost", 1))
	if perk_points() < c:
		return "Needs %d point%s" % [c, "" if c == 1 else "s"]
	return ""

## Story chapter the player has reached (1..3), set by chapter beats in data/story/beats.json.
func story_chapter() -> int:
	var c = flags.get("chapter", 1)
	return clampi(int(c) if typeof(c) in [TYPE_INT, TYPE_FLOAT] else 1, 1, 3)

func can_buy_perk(id: String) -> bool:
	return perk_block_reason(id) == ""

func buy_perk(id: String) -> bool:
	if not can_buy_perk(id):
		return false
	perk_points_spent += int(perk_def(id).get("cost", 1))
	perks.append(id)
	if str(perk_def(id).get("network", "")) != "":
		# the new contact rings the next time you're at the map (today, if they haven't already)
		flags["network_first"] = true
		var c = flags.get("call", {})
		if typeof(c) == TYPE_DICTIONARY and int(c.get("day", -1)) == day and str(c.get("kind", "")) == "":
			flags.erase("call")
	_sync_slot_bonuses()
	perks_changed.emit()
	return true

# --- specialties ---------------------------------------------------------
## Specialty perks change how play goes, not just prices (data/perks.json fields):
##   reads:[cat]        Specialist's Read: a piece of that category is read the moment it becomes yours
##                      (tight appraisal, fakes exposed, a category-specific note in inst.spec_read)
##   bench:{cat:f}      workshop bench time for that category x f (applied to new jobs as P4 adds them)
##   bonus:{key:v}      same keys as decor buffs (spec_clothing: booth_slots +1)
##   network:<branch>   a contact who phones in the morning: a premium buyer or a picker's lead
## Other parts may call specialist_for(inst) / specialist_preview(inst) to show the read before buying.

## The owned perk that reads this category on sight ("" if none). Accepts a category or an instance.
func specialist_for(x: Variant) -> String:
	var cat := str(x)
	if typeof(x) == TYPE_DICTIONARY:
		cat = str(ItemDB.get_def(str(x.get("id", ""))).get("category", ""))
	for pk in perks:
		var rd = perk_def(str(pk)).get("reads", [])
		if typeof(rd) == TYPE_ARRAY and rd.has(cat):
			return str(pk)
	return ""

## Short stamp text for a specialty ("ART SPECIALIST", "ACID KIT").
func specialist_stamp(perk: String) -> String:
	return str(perk_def(perk).get("name", perk)).to_upper()

## One line of what the specialist sees in this piece (truthful: it reads the real authenticity).
func specialist_note(inst: Dictionary) -> String:
	var def := ItemDB.get_def(str(inst.get("id", "")))
	if def.is_empty():
		return ""
	var cat := str(def.get("category", ""))
	var era := str(def.get("era", ""))
	var maker := str(def.get("maker", ""))
	var sub := str(def.get("subcategory", "piece"))
	var real := bool(inst.get("authentic", true))
	var cond := int(inst.get("condition", 80))
	match cat:
		"art":
			if not real:
				return "Printed under a coat of varnish. Not %s's hand: a reproduction." % maker
			return "%s %s. The brushwork is right: %s, genuine." % [era, sub, maker]
		"furniture":
			if not real:
				return "Machine dovetails, a stained-up top: a later copy."
			return "Hand-cut dovetails and old saw marks: %s, original finish." % era
		"jewelry":
			if not real:
				return "Acid test fizzes green: plated base metal and paste."
			return "Acid test holds: %s, true metal. %s." % [era, maker]
		"trinkets":
			if not real:
				return "Too light, too bright: a modern copy."
			return "Right weight, right wear: %s, %s." % [maker, era]
		"clothing":
			if not real:
				return "Serged seams, printed label: a modern copy."
			return "Metal zip and hand-finished seams date it to the %s." % era
		"toys":
			if not real:
				return "Wrong tabs, fresh tin: a reproduction."
			return "Original paint and tabs: %s, %s." % [maker, era]
		"glass_ceramics", "kitchenware":
			if not real:
				return "Printed mark and a cold, heavy body: reproduction."
			var hair := "no hairlines" if cond >= 85 else ("a hairline at the rim" if cond >= 55 else "two chips and a crack")
			var line := "%s, %s. Raking light: %s." % [maker, era, hair]
			var sid := str(def.get("set_id", ""))
			if sid != "" and not bool(ItemDB.get_set(sid).get("story", false)):
				var pr := ItemDB.set_progress(sid)
				line += " %s: you hold %d of %d." % [str(ItemDB.get_set(sid).get("name", sid)), int(pr.get("count", 0)), int(pr.get("total", 0))]
			return line
		"books_paper":
			if not real:
				return "Modern paper, laser dots: a facsimile."
			return "Rag paper and letterpress bite: %s, %s." % [maker, era]
		"tools_signs":
			if not real:
				return "Single-fired enamel and painted rust: a repro."
			return "Maker's stamp is crisp: %s, %s." % [maker, era]
		"clocks_tech":
			if not real:
				return "Modern movement in an old case: re-cased."
			return "%s, %s. Movement %s." % [maker, era, "runs sweet" if cond >= 60 else "needs a service, but it's all there"]
	return "%s, %s." % [maker, era]

## What a specialist would say about a piece in front of them, before buying (for venue inspect views).
## {} if no owned specialty covers it, else {perk, stamp, note, fake:bool}.
func specialist_preview(inst: Dictionary) -> Dictionary:
	var pk := specialist_for(inst)
	if pk == "":
		return {}
	return {"perk": pk, "stamp": specialist_stamp(pk), "note": specialist_note(inst), "fake": not bool(inst.get("authentic", true))}

## Venue inspect views call this before purchase: if an owned specialty covers the piece, it stamps
## inst.spec_read = {perk, stamp, note, day, preview:true} (ItemCard shows it) and toasts the read once.
## Returns specialist_preview(inst) ({} when no specialty covers it). add_item() replaces the preview
## with the full read when the piece is bought.
var _peeked: Dictionary = {}
func specialist_peek(inst: Dictionary, toast := true) -> Dictionary:
	if inst.is_empty():
		return {}
	var pv := specialist_preview(inst)
	if pv.is_empty():
		return {}
	if not inst.has("spec_read"):
		inst["spec_read"] = {"perk": pv.perk, "stamp": pv.stamp, "note": pv.note, "day": day, "preview": true}
	var key := "%d:%s:%s" % [day, str(inst.get("uid", "")), str(inst.get("id", ""))]
	if toast and not _peeked.has(key) and ResourceLoader.exists("res://ui/toast.gd"):
		_peeked[key] = true
		var T = load("res://ui/toast.gd")
		T.show_toast("%s: %s" % [str(pv.stamp).capitalize(), str(pv.note)], "bad" if bool(pv.fake) else "story", "search", 5.0)
	return pv

func _apply_read(inst: Dictionary) -> void:
	var pk := specialist_for(inst)
	if pk == "":
		return
	if not bool(inst.get("authentic", true)):
		inst["repro_known"] = true
		stats["spec_fakes"] = int(stats.get("spec_fakes", 0)) + 1
	var r := RandomNumberGenerator.new()
	r.seed = hash(str(inst.get("uid", ""))) + 11
	ItemDB.appraise(inst, maxf(0.92, appraisal_skill()), 3, r)
	inst["spec_read"] = {"perk": pk, "stamp": specialist_stamp(pk), "note": specialist_note(inst), "day": day}
	stats["spec_reads"] = int(stats.get("spec_reads", 0)) + 1
	specialist_read.emit(inst, pk)
	_read_queue.append(inst)
	if not _read_flush_pending:
		_read_flush_pending = true
		_flush_reads.call_deferred()

## Shows what the specialty saw: one toast per acquisition burst (an auction unit reads as one line).
func _flush_reads() -> void:
	var tree := get_tree()
	var waited := 0
	while tree and has_node("/root/VN") and get_node("/root/VN").active and waited < 600:
		await tree.process_frame
		waited += 1
	_read_flush_pending = false
	var q := _read_queue.duplicate()
	_read_queue.clear()
	if q.is_empty() or not ResourceLoader.exists("res://ui/toast.gd"):
		return
	var T = load("res://ui/toast.gd")
	if q.size() == 1:
		var it: Dictionary = q[0]
		var rd: Dictionary = it.spec_read
		var nm := str(ItemDB.get_def(str(it.id)).get("name", "it")).get_slice(":", 0).get_slice(" (", 0)
		var who := str(rd.stamp).capitalize()
		if not bool(it.get("authentic", true)):
			T.show_toast("%s: the %s is a fake" % [who, nm], "bad", "search", 5.0)
		else:
			T.show_toast("%s: %s, worth %s–%s" % [who, nm, Palette.money_str(int(it.get("est_low", 0))), Palette.money_str(int(it.get("est_high", 0)))], "story", "search", 5.0)
	else:
		var fakes := 0
		for it in q:
			if not bool(it.get("authentic", true)):
				fakes += 1
		T.show_toast("Read %d pieces on sight%s" % [q.size(), (": %d fake%s" % [fakes, "" if fakes == 1 else "s"]) if fakes > 0 else ", all genuine"], "bad" if fakes > 0 else "story", "search", 4.5)

## Bench-time factor for a piece (1.0 = no specialty speed-up) and the perk responsible.
func bench_factor(inst: Dictionary) -> Array:
	var cat := str(ItemDB.get_def(str(inst.get("id", ""))).get("category", ""))
	var f := 1.0
	var who := ""
	for pk in perks:
		var b = perk_def(str(pk)).get("bench", {})
		if typeof(b) == TYPE_DICTIONARY and b.has(cat) and float(b[cat]) < f:
			f = float(b[cat])
			who = str(pk)
	return [f, who]

## How long a job of `minutes` keeps this piece on the bench once that factor is in.
func bench_time(inst: Dictionary, minutes: int) -> int:
	var f := float(bench_factor(inst)[0])
	return minutes if f >= 0.999 or minutes <= 15 else maxi(15, int(round(minutes * f / 15.0)) * 15)

## Specialty bench speed: P4 adds jobs to workshop_jobs; shorten each new one once.
func _adjust_jobs() -> void:
	for j in workshop_jobs:
		if typeof(j) != TYPE_DICTIONARY or j.has("spec_adj"):
			continue
		j["spec_adj"] = ""
		var inst := get_item(str(j.get("uid", "")))
		if inst.is_empty():
			continue
		var bf := bench_factor(inst)
		if float(bf[0]) >= 0.999:
			continue
		var now := abs_minute()
		var rem := int(j.get("done_at_abs_minute", now)) - now
		if rem <= 15:
			continue
		var nr := bench_time(inst, rem)
		j["done_at_abs_minute"] = now + nr
		j["minutes"] = maxi(nr, int(j.get("minutes", rem)) - (rem - nr))
		j["spec_adj"] = str(bf[1])
		var log: Array = flags.get("ws_bench_log", []) if typeof(flags.get("ws_bench_log", [])) == TYPE_ARRAY else []
		for e in log:
			if str(e.get("uid", "")) == str(j.uid):
				e["done_at_abs_minute"] = now + nr
		stats["spec_hours"] = int(stats.get("spec_hours", 0)) + (rem - nr)
		var T = load("res://ui/toast.gd")
		if T:
			T.show_toast("%s: bench %s → %s" % [specialist_stamp(str(bf[1])).capitalize(), ItemDB.duration_label(rem), ItemDB.duration_label(nr)], "good", "clock", 4.0)

## Slot bonuses (booth display spots, workbench slots) from perks + decor, applied as deltas so P4/P7's
## own purchases stay intact.
func _sync_slot_bonuses() -> void:
	var want_b := int(bonus("booth_slots"))
	var had_b := int(flags.get("bonus_booth_applied", 0))
	if want_b != had_b:
		booth_size = maxi(1, booth_size + want_b - had_b)
		flags["bonus_booth_applied"] = want_b
		while booth.size() < booth_size:
			booth.append("")
	var want_w := int(bonus("bench_slots"))
	var had_w := int(flags.get("bonus_bench_applied", 0))
	if want_w != had_w:
		flags["ws_bench_slots"] = maxi(2, int(flags.get("ws_bench_slots", 2)) + want_w - had_w)
		flags["bonus_bench_applied"] = want_w

# --- trade network: morning calls -----------------------------------------
## Network perks (tier 2 specialties) bring a phone call most mornings from that branch's contact:
##   buyer: pays 30% over market for one of your pieces in their line (genuine, not a story piece)
##   picker: a piece in their line, delivered for ~68% of its value, already read
## flags["call"] = {day, kind, branch, uid|inst, price, done}

func contact_def(branch: String) -> Dictionary:
	var pd = _read_json("res://data/perks.json")
	if typeof(pd) == TYPE_DICTIONARY:
		return pd.get("contacts", {}).get(branch, {})
	return {}

func networks() -> Array:
	var out: Array = []
	for pk in perks:
		var n := str(perk_def(str(pk)).get("network", ""))
		if n != "" and not out.has(n):
			out.append(n)
	return out

## rw9: a keepsake is never for sale (Agnes Thorne's sketchbook): the booth, Dot, Swapline and the
## collectors all leave it be. The instance flag, or the item's own def ("keepsake": true).
func is_keepsake(inst: Dictionary) -> bool:
	if inst.is_empty():
		return false
	return bool(inst.get("keepsake", false)) or bool(ItemDB.get_def(str(inst.get("id", ""))).get("keepsake", false))

## rw14: a piece set aside as a gift for a friend (inst.aside = <npc>; autoload/gifts.gd). Off the
## shelves and out of every sale until you give it or put it back in stock.
func is_set_aside(inst: Dictionary) -> bool:
	return not inst.is_empty() and str(inst.get("aside", "")) != ""

## rw15: an object held for a friend's chapter (the Marguerite's clock, until you bring it back to Ike):
## inst.ch_hold = the chapter it's for (autoload/chapters.gd).
func is_chapter_held(inst: Dictionary) -> bool:
	return CH.is_held(inst)

## rw14: nobody sells it: a keepsake (rw9) or a piece set aside as a gift (rw15: or held for a chapter).
func not_for_sale(inst: Dictionary) -> bool:
	# rw21 r2: a masterwork still in pieces (RB.in_pieces: the one guard)
	return is_keepsake(inst) or is_set_aside(inst) or is_chapter_held(inst) or RB().in_pieces(inst)

func _buyer_pick(cats: Array) -> Dictionary:
	var best := {}
	var bv := 0
	for it in inventory:
		var def := ItemDB.get_def(str(it.get("id", "")))
		if not cats.has(str(def.get("category", ""))) or bool(it.get("story", false)) or str(it.get("id", "")).begins_with("larkspur_") or not_for_sale(it):
			continue
		if not bool(it.get("authentic", true)) or it.has("hustle") or is_on_bench(str(it.get("uid", ""))):
			continue
		var v := ItemDB.market_value(it)
		if v > bv:
			bv = v
			best = it
	return best

## Today's call (generated on first ask each day). {} = no call today.
func todays_call() -> Dictionary:
	var c = flags.get("call", {})
	if typeof(c) == TYPE_DICTIONARY and int(c.get("day", -1)) == day:
		return c
	var nets := networks()
	var out := {}
	if not nets.is_empty() and not bool(flags.get("game_over", false)):
		var r := RandomNumberGenerator.new()
		r.seed = day * 7919 + nets.size() * 31
		var first := bool(flags.get("network_first", false))
		flags.erase("network_first")
		if first or r.randf() < minf(0.85, 0.5 + 0.12 * nets.size()):
			var br: String = nets[r.randi() % nets.size()]
			var cd := contact_def(br)
			var cats: Array = cd.get("cats", [])
			var item := _buyer_pick(cats)
			var want_buy := not item.is_empty() and (first or day % 2 == 0 or r.randf() < 0.35)
			if want_buy:
				# rw4: a collector pays by this week's market (the Gazette's hot / cold categories)
				var offer := ItemDB._nice(ItemDB.market_value(item) * 1.3 * ItemDB.trend_factor(item, "sell"))
				out = {"day": day, "kind": "buyer", "branch": br, "uid": str(item.uid), "price": offer, "done": false,
					"line": r.randi() % maxi(1, (cd.get("buy", [""]) as Array).size())}
			else:
				var inst := ItemDB.roll_item("estate", r, {"category": cats, "no_story": true, "min_rarity": 2, "min_value": 40})
				if not inst.is_empty():
					# rw7: never a Larkspur piece (no_story, and the roll's fallback keeps it): a copy can't be
					# revived as genuine here
					if not LK.is_piece(str(inst.id)):
						inst["authentic"] = true
					inst["dirt"] = mini(int(inst.get("dirt", 30)), 40)
					# rw4: a picker reads the paper like the dealers do (a share of the trend on the price)
					var price := ItemDB._nice(ItemDB.market_value(inst) * 0.68 * ItemDB.trend_factor(inst, "buy"))
					out = {"day": day, "kind": "picker", "branch": br, "inst": inst, "price": price, "done": false}
	if out.is_empty():
		out = {"day": day, "kind": "", "done": true}
	flags["call"] = out
	return out

## The call's spoken line with {item}/{price} filled in.
func call_line(c: Dictionary) -> String:
	var cd := contact_def(str(c.get("branch", "")))
	var t := ""
	var nm := ""
	if str(c.kind) == "buyer":
		var lines: Array = cd.get("buy", ["{item}: {price}?"])
		t = str(lines[clampi(int(c.get("line", 0)), 0, lines.size() - 1)])
		nm = str(ItemDB.get_def(str(get_item(str(c.uid)).get("id", ""))).get("name", "piece"))
	else:
		t = str(cd.get("pick", "A {item}, {price}."))
		nm = str(ItemDB.get_def(str(c.inst.get("id", ""))).get("name", "piece"))
	# "the The Clocktower Confession" / "a The ..." read badly: let a title carry its own article
	if nm.begins_with("The "):
		t = t.replace("the {item}", "{item}")
	var BL = load("res://scenes/booth/booth_logic.gd")
	t = t.replace("a {item}", BL.a_an(nm)).replace("A {item}", BL.an(nm))
	return t.replace("{item}", nm).replace("{price}", "$%d" % int(c.price))

## Accept today's call. Returns "" on success, else a reason.
func accept_call() -> String:
	var c := todays_call()
	if bool(c.get("done", true)):
		return "No call"
	var cd := contact_def(str(c.branch))
	if str(c.kind) == "buyer":
		var it := get_item(str(c.uid))
		if it.is_empty():
			c["done"] = true
			return "You no longer have it"
		if is_on_bench(str(it.uid)):
			return "It's on the workshop bench"
		if is_set_aside(it):
			# rw14: a gift held back for a friend isn't for sale (put it back in stock first)
			return "It's set aside for %s" % Palette.cast_name(str(it.get("aside", "")))
		var nm := str(ItemDB.get_def(str(it.id)).get("name", "piece"))
		ItemDB.record_price(str(it.id), int(c.price), "network")
		it["sold_for"] = int(c.price)   # rw8: a Larkspur piece's holder remembers what they paid
		remove_item(str(it.uid), "collector:" + str(c.branch))
		add_money(int(c.price), "Sold %s to %s" % [nm, str(cd.get("name", "a collector"))])
		stats["network_sales"] = int(stats.get("network_sales", 0)) + int(c.price)
		add_reputation(1)
	else:
		if not spend(int(c.price), "Picker: %s" % str(ItemDB.get_def(str(c.inst.id)).get("name", "piece"))):
			return "Not enough cash"
		var inst: Dictionary = c.inst.duplicate(true)
		inst["uid"] = next_uid()
		inst["paid"] = int(c.price)
		inst["source"] = "estate"
		inst["provenance"] = "Phoned in by %s; Ray Dunphy dropped it at the mall." % str(cd.get("name", "a contact"))
		ItemDB.record_price(str(inst.id), int(c.price), "network")
		add_item(inst)
		stats["network_buys"] = int(stats.get("network_buys", 0)) + 1
		advance_time(15)
	c["done"] = true
	c["accepted"] = true
	flags["call"] = c
	return ""

func decline_call() -> void:
	var c := todays_call()
	c["done"] = true
	flags["call"] = c

# --- decor ---------------------------------------------------------------
const DECOR_SLOTS := ["wall_left", "shelf_top", "window_sill", "desk_left", "floor_right"]

func decor_defs() -> Array:
	return _decor_list

func decor_def(id: String) -> Dictionary:
	return _decor_cache.get(id, {})

func owns_decor(id: String) -> bool:
	return decor_owned.has(id)

func buy_decor(id: String) -> bool:
	var d := decor_def(id)
	if d.is_empty() or owns_decor(id):
		return false
	if not spend(int(d.get("price", 0)), "Decor: " + str(d.get("name", id))):
		return false
	decor_owned.append(id)
	decor_changed.emit()
	return true

func place_decor(slot: String, id: String) -> void:
	for s in decor.keys():
		if decor[s] == id:
			decor.erase(s)
	decor[slot] = id
	decor_changed.emit()

func remove_decor(slot: String) -> void:
	decor.erase(slot)
	decor_changed.emit()

## Sum of a buff over the decor that is currently placed (owned but stored decor does nothing).
## Decor buffs plus the perks that feed the same keys (other parts read this):
##   bench_slots, clean_speed, repair_ease, booth_appeal, haggle_patience, appraisal, early_start, rep_daily
func bonus(key: String) -> float:
	var t := decor_bonus(key)
	for pk in perks:
		var b = perk_def(str(pk)).get("bonus", {})
		if typeof(b) == TYPE_DICTIONARY:
			t += float(b.get(key, 0.0))
	return t

func decor_bonus(key: String) -> float:
	var t := 0.0
	for s in decor:
		var d := decor_def(str(decor[s]))
		var b: Dictionary = d.get("buff", {}) if typeof(d.get("buff", {})) == TYPE_DICTIONARY else {}
		t += float(b.get(key, 0.0))
	return t

# --- day summary ---------------------------------------------------------
func day_summary(d: int = -1) -> Dictionary:
	if d < 0:
		d = day
	var inc := 0
	var exp := 0
	var entries: Array = []
	var sold: Array = []
	for e in ledger:
		if int(e.get("day", 0)) != d:
			continue
		var a := int(e.get("amount", 0))
		entries.append(e)
		if a >= 0:
			inc += a
		else:
			exp -= a
		if a > 0 and _is_sale(str(e.get("reason", ""))):
			sold.append({"name": _sale_name(str(e.get("reason", ""))), "amount": a})
	var acq: Array = []
	for a in acquired_log:
		if int(a.get("day", 0)) == d:
			acq.append(a)
	return {"income": inc, "expenses": exp, "net": inc - exp, "entries": entries, "sold": sold, "acquired": acq}

## Net money per day for the last `n` days (oldest first): [{day, in, out}].
func recent_days(n: int = 7) -> Array:
	var out: Array = []
	for i in range(n - 1, -1, -1):
		var d := day - i
		if d < 1:
			continue
		var s := day_summary(d)
		out.append({"day": d, "in": s.income, "out": s.expenses})
	return out

# --- story helpers (VN `call` hooks) --------------------------------------
func _enter_tree() -> void:
	_connect_vn.call_deferred()

func _connect_vn() -> void:
	var vn := get_node_or_null("/root/VN")
	if vn and vn.has_signal("hook") and not vn.hook.is_connected(_on_vn_hook):
		vn.hook.connect(_on_vn_hook)

## Story hooks (from `call <name> args` in data/story/*.vn):
##   give_item <id> [source] [paid] [from]   adds a fresh instance (authentic, decent condition)
##   buy_piece <id> <price> [source] [from]  pays and adds (skipped if money is short)
##     rw7: `from` names the Larkspur registry holder the piece comes from (vivian, reyes_family...): the
##     registry's gate (larkspur.gd on_added) lets a genuine piece in only from whoever holds it
##   rep <+n|-n>                       reputation
##   perk_point [n]                    bonus perk points
##   force_open <venue> [day_offset]   opens a venue on a non-schedule day
##   lose_piece <id>                   removes one owned instance of id (story trade/sale)
##   sell_piece <id> <price>           removes one owned instance and pays
##   buy_back <id> [source]            rw8: a Larkspur piece back from its holder at the registry price
##   rw9 <what> [arg]                  rw9: sketchbook hunt stages, the trade / wager / proof / partner hand-overs
##   starter_stock                     Rosalind's six unpriced pieces (give_starter_stock, once a run)
##   standing <kind> <n> [key]         rw10: Mall Standing points for an exhibition / mall event (add_standing)
##   ending_state [late]               rw11: flags for ending.vn (scenes/hub/season_end.gd prepare)
func _on_vn_hook(name: String, args: Array) -> void:
	match name:
		"give_item":
			if args.size() >= 1:
				story_give(str(args[0]), str(args[1]) if args.size() > 1 else "estate", int(args[2]) if args.size() > 2 else 0, str(args[3]) if args.size() > 3 else "")
		"buy_piece":
			if args.size() >= 2:
				var price := int(args[1])
				if money >= price:
					add_money(-price, "Story: " + str(ItemDB.get_def(str(args[0])).get("name", args[0])))
					stats["story_spent"] = int(stats.get("story_spent", 0)) + price
					story_give(str(args[0]), str(args[2]) if args.size() > 2 else "estate", price, str(args[3]) if args.size() > 3 else "")
		"buy_back":
			# rw8: buy_back <id> [source]: a Larkspur piece back from whoever holds it, at the registry's
			# price (lark_chains.gd recover: vouched for by the holder, so it comes in as the genuine piece)
			if args.size() >= 1:
				LK.chains().recover(str(args[0]), -1, str(args[1]) if args.size() > 1 else "")
		"rw9":
			# rw9: Vivian's ways back and the sketchbook hunt (autoload/vivian_hunt.gd hook): call rw9 <what> [arg]
			LK.chains().vivian().hook(args)
		"society":
			# rw19: call society open (Hazel's invitation: the Historical Society's pin goes on the map)
			HS().hook(args)
		"hartwells":
			# rw20: call hartwells open (the catalogue at the Nest: Hartwell's pin goes on the map)
			HW().hook(args)
		"riverbank":
			# rw21: call riverbank open | window | charger <vivian|case|sold>
			RB().hook(args)
		"standing":
			# rw10: call standing <kind> <points> [key]: an exhibition (or other mall event) for Mall Standing
			if args.size() >= 2:
				add_standing(str(args[0]), int(str(args[1])), str(args[2]) if args.size() > 2 else "")
		"rep":
			if args.size() >= 1:
				add_reputation(int(str(args[0])))
		"perk_point":
			stats["perk_bonus"] = int(stats.get("perk_bonus", 0)) + (int(args[0]) if args.size() > 0 else 1)
		"force_open":
			if args.size() >= 1:
				force_open(str(args[0]), day + (int(args[1]) if args.size() > 1 else 0))
		"lose_piece", "sell_piece":
			# lose_piece <id> [to] ; sell_piece <id> <price> [to]  (rw7: `to` is the registry holder)
			if args.size() >= 1:
				var to_i := 1 if name == "lose_piece" else 2
				var to := str(args[to_i]) if args.size() > to_i else ""
				var pick := {}
				for it in inventory:
					if str(it.get("id", "")) == str(args[0]) and (pick.is_empty() or LK.is_genuine(it)):
						pick = it
				if not pick.is_empty():
					if name == "sell_piece":
						pick["sold_for"] = int(str(args[1]))
					remove_item(str(pick.uid), to)
				if name == "sell_piece" and args.size() > 1:
					add_money(int(args[1]), "Sold " + str(ItemDB.get_def(str(args[0])).get("name", args[0])))
				refresh_story_flags()
		"starter_stock":
			var got := give_starter_stock()
			if not got.is_empty():
				Toast.show_toast("Rosalind's odds and ends: %d pieces in your stockroom" % got.size(), "good", "bag", 3.5)
		"larkspur_count", "check_pieces":
			refresh_story_flags()
		"ending_state":
			# rw11: the season ending's flags (end_variant, end_mall, end_tier, end_pieces...): season_end.gd
			load("res://scenes/hub/season_end.gd").prepare(args.size() > 0 and str(args[0]) == "late")
		"time":
			if args.size() >= 1:
				advance_time(int(args[0]))
		"war_chest":
			# cash pressed into your hands before the finale: war_chest <who> <amount>
			if args.size() >= 2:
				var who := str(args[0])
				var amt := int(args[1])
				var labels := {"benny": "Benny's goose envelope", "dot": "Dot's sherry money", "vivian": "Vivian's stake"}
				var lbl := str(labels.get(who, Palette.cast_name(who) + "'s money"))
				add_money(amt, lbl)
				var wc: Array = flags.get("war_chest", []) if typeof(flags.get("war_chest", [])) == TYPE_ARRAY else []
				wc.append({"who": who, "label": lbl, "amount": amt})
				flags["war_chest"] = wc
		"spotlight":
			# the ch1 map tour: ring the pin Dot is talking about (scenes/hub/map_spotlight.gd)
			load("res://scenes/hub/map_spotlight.gd").spotlight(str(args[0]) if args.size() > 0 else "off")
		"show_piece":
			if args.size() >= 1:
				_show_piece(str(args[0]))
		"event":
			# event <venue> <day> <event_id>: a story event on the map (forces the venue open that day)
			if args.size() >= 3:
				add_venue_event(str(args[0]), int(args[1]), str(args[2]))
		"hustle_list":
			hustle_list(str(args[0]) if args.size() > 0 else "joined")
		"give_kessler":
			for id in ["railway_lantern", "ridgeway_spirit_level"]:
				var it := story_give(id, "thrift", 12)
				if not it.is_empty():
					it["story"] = false
					it["provenance"] = "Off the Kessler pallet at Second Chances. Karl Kessler's garage, Ridge Road."

## A story close-up (piece_reveal.gd) over the VN. The VN carries on to the next line underneath, so hold
## it as modal while the close-up is up: Auto / Skip (and stray taps) can't run lines past the player
## while they're looking at the piece.
func _show_piece(kind: String) -> void:
	var vn := get_node_or_null("/root/VN")
	var held := false
	if vn and "_modal" in vn and not bool(vn._modal):
		vn._modal = true
		held = true
	await load("res://scenes/hub/piece_reveal.gd").present(kind)
	if held and is_instance_valid(vn):
		vn._modal = false

## Benny's "barn find" signs: three repro enamel signs, listed on Swapline for real (P7's market).
## mode "joined": listed as barn finds at $45 (scam risk: a buyer may report it, see _hustle_check);
## mode "honest": listed as reproductions at $18.
func hustle_list(mode: String) -> void:
	var SM = load("res://scenes/booth/swapline_market.gd")
	var r := RandomNumberGenerator.new()
	r.seed = 4242 + day
	for i in 3:
		var inst: Dictionary = ItemDB.make_instance("dairy_enamel_sign", "online", r, 0.0)
		if inst.is_empty():
			return
		inst["authentic"] = false
		inst["repro_known"] = mode == "honest"
		inst["condition"] = 70 + i * 6
		inst["dirt"] = 30
		inst["paid"] = 2
		inst["source"] = "online"
		inst["hustle"] = mode
		inst["provenance"] = "\"Barn find.\" (Benny's cousin's barn. Factory in Ohio.)" if mode == "joined" else "Decorative reproduction, aged by hand behind the mall."
		add_item(inst)
		if SM:
			SM.list_item(inst, 45 if mode == "joined" else 18)
	flags["hustle_listed"] = mode

## Night check on the barn-find signs: each one sold as "barn find" may get reported (refund + reputation).
func _hustle_check() -> void:
	if str(flags.get("hustle_listed", "")) != "joined":
		return
	var done: Dictionary = flags.get("hustle_reported", {}) if typeof(flags.get("hustle_reported", {})) == TYPE_DICTIONARY else {}
	for l in listings:
		if not bool(l.get("sold", false)) or str(l.get("id", "")) != "dairy_enamel_sign":
			continue
		var lid := str(l.get("lid", ""))
		if done.has(lid):
			continue
		var r := RandomNumberGenerator.new()
		r.seed = hash(lid)
		var reported := r.randf() < 0.45
		done[lid] = reported
		if reported:
			var amt := int(l.get("sold_price", l.get("price", 40)))
			amt = mini(amt, money)
			if amt > 0:
				add_money(-amt, "Refund: 'barn find' sign reported")
			add_reputation(-3)
			pending_events.append({"type": "hustle_report", "amount": amt, "buyer": str(l.get("sold_to", "a buyer"))})
	flags["hustle_reported"] = done

## Rosalind's unpriced odds and ends (ch1 intro, `call starter_stock`): six modest, genuine pieces
## worth ~$15-60 each, free stock so the first week has something to sell while you learn to buy.
## (A fixed list, [id, quality, condition, dirt]: the opening weeks are balanced on it, so it doesn't change
## when the catalogue grows.)
const STARTER_STOCK := [["meadowlark_coffee", 1.0, 85, 31], ["postcard_mill", 0.646, 82, 41], ["odette_powder_jar", 0.649, 82, 44],
	["tin_mouse", 0.356, 55, 21], ["transistor_radio", 0.651, 77, 52], ["ridgeway_spirit_level", 0.646, 55, 56]]

func give_starter_stock() -> Array:
	if bool(flags.get("starter_stock", false)):
		return []
	flags["starter_stock"] = true
	var r := RandomNumberGenerator.new()
	r.seed = 4417
	var out: Array = []
	for st in STARTER_STOCK:
		var inst: Dictionary = ItemDB.make_instance(str(st[0]), "estate", r)
		if inst.is_empty():
			continue
		inst["quality"] = float(st[1])
		inst["condition"] = int(st[2])
		inst["dirt"] = int(st[3])
		inst["authentic"] = true
		inst["provenance"] = "From Rosalind's stockroom: one of the boxes under her bench, never priced."
		add_item(inst)
		out.append(inst)
	return out

## rw7: `from` vouches for a Larkspur piece (the registry holder it comes from; see LK.mark_from). Without
## it a genuine piece is accepted only while the registry hasn't placed it yet.
func story_give(id: String, source: String = "estate", paid: int = 0, from: String = "") -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = hash(id) + day * 31
	var inst: Dictionary = ItemDB.make_instance(id, source, r, 0.3)
	if inst.is_empty():
		return {}
	inst["authentic"] = true
	inst["condition"] = maxi(int(inst.get("condition", 80)), 78)
	inst["dirt"] = mini(int(inst.get("dirt", 20)), 35)
	inst["paid"] = paid
	inst["source"] = source
	inst["story"] = true
	LK.mark_from(inst, from)
	add_item(inst)
	refresh_story_flags()
	return inst

# --- Mall Standing (rw10) --------------------------------------------------
## The hook for exhibitions and other mall events (step 11's Founders' Day): `kind` "exhibit..." records
## an exhibition; one entry per key (the same key twice counts once, at its best). See mall_standing.gd.
func add_standing(kind: String, n: int, key: String = "") -> void:
	MS.add_standing(kind, n, key)

func mall_tier() -> int:
	return MS.tier()

# --- save/load ---------------------------------------------------------
func _to_dict() -> Dictionary:
	return {
		"v": SAVE_VERSION, "player_name": player_name, "money": money, "day": day, "minute": minute,
		"reputation": reputation, "inventory": inventory, "booth": booth, "booth_size": booth_size,
		"flags": flags, "relationships": relationships, "customers": customers, "perks": perks,
		"decor": decor, "decor_owned": decor_owned, "notebook": notebook, "workshop_jobs": workshop_jobs,
		"listings": listings, "ledger": ledger, "stats": stats, "rent_log": rent_log, "rent_owed": rent_owed,
		"rent_strikes": rent_strikes, "rent_grace_until": rent_grace_until, "perk_points_spent": perk_points_spent,
		"acquired_log": acquired_log, "pending_events": pending_events, "foot_traffic": foot_traffic, "dot_minding": dot_minding, "market": market, "venue_log": venue_log, "larkspur": larkspur, "standing": standing, "friendship": friendship, "favours": favours, "society": society, "hartwells": hartwells, "riverbank": riverbank, "uid": _uid_counter, "seed": rng.seed, "rng_state": rng.state,
		"saved_at": Time.get_datetime_string_from_system(),
	}

func save_game(slot: int = 0) -> void:
	if hold_saves and slot == 0:
		return
	# written next to the old save and swapped in when it's whole: a phone that dies half way through
	# still has the old one
	var path := SAVE_PATH % slot
	var f := FileAccess.open(path + ".new", FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(_to_dict()))
	var whole := f.get_error() == OK
	f.close()
	if whole:
		DirAccess.rename_absolute(path + ".new", path)

func has_save(slot: int = 0) -> bool:
	return FileAccess.file_exists(SAVE_PATH % slot)

## Light summary of a save for menus: {day, money, player_name, saved_at} or {}.
func save_info(slot: int = 0) -> Dictionary:
	if not has_save(slot):
		return {}
	var f := FileAccess.open(SAVE_PATH % slot, FileAccess.READ)
	if f == null:
		return {}
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY:
		return {}
	return {"day": int(d.get("day", 1)), "money": int(d.get("money", 0)), "player_name": str(d.get("player_name", "")), "saved_at": str(d.get("saved_at", "")),
		"run_id": str((d.get("stats", {}) as Dictionary).get("run_id", "")) if d.get("stats", {}) is Dictionary else "",
		"rent_owed": int(d.get("rent_owed", 0))}

## JSON turns every number into a float; restore ints where other parts compare with ==.
static func _intify(v: Variant) -> Variant:
	match typeof(v):
		TYPE_FLOAT:
			if is_equal_approx(v, round(v)) and absf(v) < 9.0e15:
				return int(round(v))
			return v
		TYPE_DICTIONARY:
			var out := {}
			for k in v:
				out[k] = _intify(v[k])
			return out
		TYPE_ARRAY:
			var arr: Array = []
			for x in v:
				arr.append(_intify(x))
			return arr
	return v

## Floats that must stay floats inside item instances after _intify (e.g. quality 1.0 -> keep float).
const _FLOAT_KEYS := ["quality", "repair_quality"]

static func _fix_inst(inst: Dictionary) -> Dictionary:
	for k in _FLOAT_KEYS:
		if inst.has(k):
			inst[k] = float(inst[k])
	return inst

func load_game(slot: int = 0) -> bool:
	if not has_save(slot):
		return false
	var f := FileAccess.open(SAVE_PATH % slot, FileAccess.READ)
	if f == null:
		return false
	var raw = JSON.parse_string(f.get_as_text())
	if typeof(raw) != TYPE_DICTIONARY:
		return false
	var d: Dictionary = _intify(raw)
	player_name = str(d.get("player_name", "Sam"))
	money = int(d.get("money", 400)); day = int(d.get("day", 1)); minute = int(d.get("minute", DAY_START))
	reputation = int(d.get("reputation", 10))
	inventory = []
	for it in d.get("inventory", []):
		inventory.append(_fix_inst(it))
	booth = d.get("booth", []); booth_size = int(d.get("booth_size", 8))
	if booth.size() < booth_size:
		var old := booth.size()
		booth.resize(booth_size)
		for i in range(old, booth_size):
			booth[i] = ""
	flags = d.get("flags", {}); relationships = d.get("relationships", {}); customers = d.get("customers", {})
	# a passer-by's face is a stranger every time: saves from when they held a grudge drop it
	for npc in relationships.keys():
		if str(npc).begins_with("walkin_"):
			relationships.erase(npc)
	perks = d.get("perks", []); decor = d.get("decor", {}); decor_owned = d.get("decor_owned", [])
	# rw12: a save from before friendship tiers gets an entry per friend at the tier its ints give
	friendship = d.get("friendship", {}) if d.get("friendship", {}) is Dictionary else {}
	FR.migrate()
	# rw17: favours (a save from before them: nothing offered yet; the next chat or visit offers it)
	favours = d.get("favours", {}) if d.get("favours", {}) is Dictionary else {}
	# rw19: the Historical Society (a save from before it: not opened yet; Hazel comes the next due morning)
	society = d.get("society", {}) if d.get("society", {}) is Dictionary else {}
	HS().on_load()
	# rw20: Hartwell's (a save from before it: not opened yet; the catalogue comes the next due morning)
	hartwells = d.get("hartwells", {}) if d.get("hartwells", {}) is Dictionary else {}
	HW().on_load()
	# rw21: the riverbank (a save from before it: not opened yet; Hazel's card comes the next due morning)
	riverbank = d.get("riverbank", {}) if d.get("riverbank", {}) is Dictionary else {}
	RB().on_load()
	CH.heal()
	pad_booth()
	# rw9: a keepsake never sits on a shelf for sale (rw14: nor a piece set aside as a gift)
	for i in booth.size():
		if str(booth[i]) != "" and not_for_sale(get_item(str(booth[i]))):
			stacks().remove(str(booth[i]))
	notebook = d.get("notebook", {})
	workshop_jobs = d.get("workshop_jobs", []); listings = d.get("listings", []); ledger = d.get("ledger", [])
	stacks().heal()
	stats = _fresh_stats()
	var st: Dictionary = d.get("stats", {})
	for k in st:
		stats[k] = st[k]
	rent_log = d.get("rent_log", []); rent_owed = int(d.get("rent_owed", 0))
	rent_strikes = int(d.get("rent_strikes", 0)); rent_grace_until = int(d.get("rent_grace_until", 0))
	_migrate_rent()
	perk_points_spent = int(d.get("perk_points_spent", 0))
	acquired_log = d.get("acquired_log", [])
	# events queued at the night rollover survive an app kill between the autosave and the hub showing them
	pending_events = d.get("pending_events", [])
	foot_traffic = d.get("foot_traffic", {}) if d.get("foot_traffic", {}) is Dictionary else {}
	dot_minding = d.get("dot_minding", {}) if d.get("dot_minding", {}) is Dictionary else {}
	# rw4: a save from before market trends has none: MT.seed_of() gives it a seed from its run id, and
	# this week's Gazette card shows on the next morning at the hub
	market = d.get("market", {}) if d.get("market", {}) is Dictionary else {}
	# rw5: a save from before the venue rhythm has no visits on record: nothing reads as picked over
	venue_log = d.get("venue_log", {}) if d.get("venue_log", {}) is Dictionary else {}
	# rw7: the Larkspur registry; a save from before it builds one from its stock and story flags
	larkspur = d.get("larkspur", {}) if d.get("larkspur", {}) is Dictionary else {}
	if larkspur.has("pieces"):
		LK.sync()
	else:
		LK.migrate()
	# rw8: a save from before holder chains gets its prices and next stops; anything overdue moves on
	LK.chains().tick()
	# rw10: Mall Standing; a save from before it works its standing out from what it has already done
	standing = d.get("standing", {}) if d.get("standing", {}) is Dictionary else {}
	if standing.has("v"):
		# (a tier only rises overnight: no scene sprung in the middle of a loaded day)
		MS.refresh(false)
		if not standing.has("last"):
			MS.snapshot()
	else:
		# its earlier Larkspur sales stay out of the sales steps, then the standing from what it did
		MS.migrate_sales()
		MS.migrate()
	tending_booth = false
	# rw11: a save past the season's end that never chose Continue or Start over gets the choice again
	load("res://scenes/hub/season_end.gd").on_load()
	load("res://scenes/hub/story_director.gd").on_load()
	# a save from before fresh and stale stock (rw3) may carry rw2 shelf stamps weeks old: bring them
	# up to the day before yesterday at the earliest, once, so nothing loads stale out of the blue
	dot_minder().migrate_shelf_days()
	# pieces on show in a save from before shelf days were stamped went up before today (rw2); not
	# recently enough to count as new arrivals (rw3)
	dot_minder().stamp_shelf(day - 2)
	_read_queue = []
	_uid_counter = int(d.get("uid", 0))
	rng.seed = int(d.get("seed", 1337)); rng.state = int(d.get("rng_state", 0))
	_last_rep = reputation
	money_changed.emit(money)
	inventory_changed.emit()
	time_changed.emit(day, minute)
	reputation_changed.emit(reputation)
	perks_changed.emit()
	decor_changed.emit()
	return true

# --- dev presets (used by screenshot scripts) --------------------------
## Story beats that have happened by day 18 (midgame) so the hub doesn't replay them.
const MIDGAME_SEEN := ["ch1_intro", "w1_benny_swapline", "w1_first_sunday", "w2_vivian_offer", "w2_dot_diner",
	"w3_benny_hustle", "w3_june_creamer"]

func load_preset(name: String) -> void:
	new_game()
	match name:
		"new":
			pass
		"midgame", "rich":
			day = 18
			minute = 600
			money = 1850 if name == "midgame" else 25000
			reputation = 45 if name == "midgame" else 90
			_last_rep = reputation
			set_flag("intro_done")
			set_flag("met_dot"); set_flag("met_benny"); set_flag("met_vivian")
			set_flag("chapter", 1)
			set_flag("seen_rent_first")
			set_flag("benny_taught"); set_flag("hustle_choice", "honest"); set_flag("refused_vivian")
			for b in MIDGAME_SEEN:
				set_flag("beat_" + b)
			relationships = {"dot": 6, "benny": 4, "vivian": -2, "gus": 2, "marisol": 3, "ike": 3, "june": 1}
			FR.reset_best()
			# Give a spread of items if ItemDB has data. (Only the original catalogue, so the preset's
			# stock stays the same as items are added: later items carry "added": 2.)
			var ids: Array = ItemDB.all_ids().filter(func(x): return int(ItemDB.get_def(str(x)).get("added", 1)) == 1)
			var r := RandomNumberGenerator.new()
			r.seed = 42
			var srcs := ["thrift", "antique", "estate", "online", "auction"]
			var BL = load("res://scenes/booth/booth_logic.gd")
			pad_booth()
			var shown := 0
			for i in min(20, ids.size()):
				var inst: Dictionary = ItemDB.make_instance(ids[(i * 7) % ids.size()], srcs[i % 5], r)
				if inst.is_empty():
					continue
				add_item(inst)
				# a stocked booth: most pieces out on display (best spot for each), a few left in the stockroom
				# (never Rosalind's Larkspur pieces)
				if i < 20 and shown < 13 and BL and not str(inst.id).begins_with("larkspur_"):
					var slot := int(BL.best_free_slot(inst))
					if slot >= 0:
						booth[slot] = inst.uid
						shown += 1
						inst.ask_price = max(5, int(BL.nice(ItemDB.market_value(inst) * 1.08)))
			# The opening scene hands over Rosalind's sugar bowl; the rich preset has found the creamer too.
			var story_pieces := ["larkspur_sugar_bowl"] + (["larkspur_creamer"] if name == "rich" else [])
			for pid in story_pieces:
				var had := _find_by_id(pid)
				if not had.is_empty() and LK.is_piece(pid):
					# the stock spread already rolled it: that one stands in for the story's piece
					had["authentic"] = true
					had.erase("later_copy")
					had["story"] = true
				if had.is_empty():
					var sp: Dictionary = ItemDB.make_instance(pid, "estate", r)
					if not sp.is_empty():
						# the story's own pieces (rw7: the notebook reads them as "Mine", not "real?")
						sp["authentic"] = true
						sp["story"] = true
						add_item(sp)
			_preset_history(name == "rich")
			acquired_log = []
			if name == "rich":
				perks = ["keen_eye", "silver_tongue", "spec_glass_ceramics", "elbow_grease"]
				perk_points_spent = 6
				decor_owned = ["fern", "radio", "travel_poster", "percolator", "magpie_figure", "brass_bell", "floor_lamp"]
				decor = {"floor_right": "fern", "desk_left": "radio", "wall_left": "travel_poster", "shelf_top": "magpie_figure", "window_sill": "percolator"}
			else:
				decor_owned = ["fern", "radio"]
				decor = {"floor_right": "fern", "desk_left": "radio"}
		_:
			push_warning("unknown preset " + name)
	stats["worth_morning"] = book_worth()
	# the preset's shelves were dressed a couple of days ago: neither new arrivals nor stale (rw3)
	dot_minder().stamp_shelf(day - 2)
	if name != "new":
		set_flag("dot_offer_seen", true)   # rw2: Dot's offer to mind the booth has been made
	if name != "new":
		stats["pace_log"] = [60, 95, 80] if name == "midgame" else [240, 310, 280]
	refresh_story_flags()
	# rw10: the preset's standing as it stands, its scenes taken as told (shots don't meet a surprise scene)
	MS.refresh()
	MS.mark_scene(MS.tier())
	MS.snapshot()
	money_changed.emit(money)
	inventory_changed.emit()
	reputation_changed.emit(reputation)
	decor_changed.emit()
	perks_changed.emit()

## Plausible ledger, rent and sales history for the screenshot presets.
func _preset_history(rich: bool) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 77
	var names := ["Hollis Bluebird Teacup", "Brass Candlesticks", "Tin Wind-up Robot", "Mantel Clock", "Quilted Jacket",
		"Enamel Coffee Pot", "Souvenir Spoon Rack", "Cast-iron Skillet", "Oval Portrait", "Railway Lantern"]
	var buys := ["Second Chances: Brass Candlesticks", "Albright's: Mantel Clock", "Estate sale: Eleanor Hadley",
		"Storage unit 14B", "Swapline: Tin Wind-up Robot"]
	var sold_total := 0
	var best := 0
	var best_name := ""
	var sold_n := 0
	for d in range(1, 18):
		var n_sales := r.randi_range(0, 3) if d > 2 else 0
		for k in n_sales:
			var p := r.randi_range(18, 160) * (3 if rich else 1)
			var nm: String = names[r.randi() % names.size()]
			ledger.append({"day": d, "amount": p, "reason": "Sold " + nm})
			sold_total += p
			sold_n += 1
			if p > best:
				best = p
				best_name = nm
		if r.randf() < 0.7:
			var c := r.randi_range(12, 140)
			ledger.append({"day": d, "amount": -c, "reason": buys[r.randi() % buys.size()]})
		if d % 7 == 0:
			var rent := rent_for_week(d / 7)
			ledger.append({"day": d, "amount": -rent, "reason": "Rent: week %d" % (d / 7)})
			rent_log.append({"week": d / 7, "amount": rent, "day": d + 1, "paid": true, "late": false})
			stats["rent_paid"] = int(stats.get("rent_paid", 0)) + rent
	stats["sold_total"] = sold_total
	stats["sold_count"] = sold_n
	stats["best_sale"] = best
	stats["best_sale_name"] = best_name
	stats["bought_count"] = 31
	stats["spent_items"] = 1240
	stats["best_rep"] = reputation
	stats["days_played"] = 17
	# today so far
	ledger.append({"day": 18, "amount": 64, "reason": "Sold Hollis Bluebird Teacup"})
	ledger.append({"day": 18, "amount": -38, "reason": "Second Chances: Railway Lantern"})
