extends RefCounted
## Rework step 3: fresh and stale stock. Stops "fill the booth once, run shifts forever".
##
## The one source of truth for how long a piece has been on show is its `shelved_day` (the day it went
## up), stamped by stamp() as the clock moves (GameState.advance_time; dot_minder.stamp_shelf calls
## through to here) and when the booth redraws:
##   - a piece on a booth slot with no stamp gets today's day (a NEW ARRIVAL);
##   - a piece that comes down loses its stamp but remembers it (`was_shelved_day`) and the day it came
##     down (`off_shelf_day`). Put back up within REST_DAYS it gets its old stamp back (moving it about
##     or pulling it and re-shelving the same day is no refresh); rested in the stockroom (or listed on
##     Swapline, or on the bench) REST_DAYS or more, it counts as a new arrival again.
## A piece shelved within FRESH_DAYS is NEW: it lifts the booth's appeal ("New arrivals!") and draws
## the eye, regulars most of all. A piece STALE_DAYS or more on the shelf is STALE: browsers' eyes slide
## past it, and the booth's appeal drops with the number and share of stale pieces. Returning browsers
## remark on both ("Still got the lamp, I see"). The outs: mark it down (a cut of 10%+ on a stale tag,
## note_price_change, buys it another week), list it on Swapline, or rotate it to the stockroom for a
## few days (the stock drawer's "Rotate stale" button; Put out new stock won't put a stale piece back up).
##   const SA := preload("res://scenes/booth/stock_age.gd")

const BL := preload("res://scenes/booth/booth_logic.gd")

## Shelved today or yesterday: a new arrival.
const FRESH_DAYS := 2
## On the shelf this many days or more: stale.
const STALE_DAYS := 7
## Rested off the shelf this many days or more: fresh again when it goes back up.
const REST_DAYS := 3
## A mark-down of at least this share on a stale piece buys it another STALE_DAYS.
const MARKDOWN := 0.1
## Appeal: + by the share of what's on show that's new, up to a cap (counted against at least MIN_SHOW displays, so
## one new piece in a near-empty booth is no festival).
const FRESH_SHARE := 30.0
const FRESH_CAP := 8.0
const MIN_SHOW := 10
## Appeal: - by the share of the booth that's stale (all of it stale: this much).
const STALE_CAP := 24.0
## How much a browser's eye is drawn to a piece (pick_item weight).
const FRESH_EYE := 1.2
const FRESH_EYE_REGULAR := 1.45
const STALE_EYE := 0.65
## New arrivals bring browsers in: + this many to the booth's pull when MIN_BUZZ or more are new.
const BUZZ_VISITORS := 0.5
const MIN_BUZZ := 3
## A booth that's gone stale feels picked over: browsers walk on without picking anything up. The
## chance someone stops at all (pick_item's `keep`) is cut by this times the stale share of the booth
## (a booth stale throughout loses about a third of its lookers, on top of the appeal drop).
const STALE_KEEP := 0.35
## Flag set once a save's shelf stamps have been brought up to rw3 (see migrate_save).
const MIGRATED_FLAG := "rw3_shelf_days"

# ---------------------------------------------------------------------------------------- stamps
## Stamps every piece on the shelves with the day it went up, and takes the stamp off anything that's
## come down (remembering it, and when it came down, for the rest rule). `d` is the day a newly
## shelved piece counts from (yesterday for a loaded save or preset: what's on show was there already).
static func stamp(d: int) -> void:
	var on_show := {}
	for u in BL.out_uids():   # (a piece under a stack's top is out too, and one that's display only: they age with the rest)
		on_show[u] = true
	for it in GameState.inventory:
		var u := str(it.get("uid", ""))
		if on_show.has(u):
			if not it.has("shelved_day"):
				# the rest rule counts from today, whatever day a new stamp counts from
				var back: bool = it.has("off_shelf_day") and it.has("was_shelved_day") \
					and GameState.day - int(it["off_shelf_day"]) < REST_DAYS
				it["shelved_day"] = mini(int(it["was_shelved_day"]), d) if back else d
				if not back:
					# back up as a new arrival: an old mark-down is history, and so is its lowest tag
					it.erase("marked_down_day")
					it.erase("marked_down_price")
					it.erase("shelf_low")
				it.erase("off_shelf_day")
				it.erase("was_shelved_day")
		elif it.has("shelved_day"):
			it["was_shelved_day"] = int(it["shelved_day"])
			it["off_shelf_day"] = GameState.day
			it.erase("shelved_day")

## The day a piece counts as shelved from, if it's (or were it) on show on day `d`: its stamp; for a
## piece not yet stamped, its old stamp if it came down less than REST_DAYS ago, else `d`.
static func shelf_day_of(it: Dictionary, d: int = -1) -> int:
	if d < 0:
		d = GameState.day
	if it.has("shelved_day"):
		return int(it["shelved_day"])
	if it.has("off_shelf_day") and it.has("was_shelved_day") and d - int(it["off_shelf_day"]) < REST_DAYS:
		return mini(int(it["was_shelved_day"]), d)
	return d

## Whole days a piece has been on show (0 = put out today).
static func age(it: Dictionary, d: int = -1) -> int:
	if d < 0:
		d = GameState.day
	return maxi(0, d - shelf_day_of(it, d))

static func is_fresh(it: Dictionary, d: int = -1) -> bool:
	return age(it, d) < FRESH_DAYS

## Days counted toward going stale: from when it went up, or from its last real mark-down
## (`marked_down_day`, see mark_down), whichever is later.
static func stale_age(it: Dictionary, d: int = -1) -> int:
	if d < 0:
		d = GameState.day
	return maxi(0, d - maxi(shelf_day_of(it, d), marked_down_day(it)))

## The day of a mark-down that still holds: -999 if none, or if the tag has since gone back up above
## the marked-down price (marking down then raising it again is no refresh).
static func marked_down_day(it: Dictionary) -> int:
	if not it.has("marked_down_day"):
		return -999
	if it.has("marked_down_price") and BL.ask_of(it) > int(it["marked_down_price"]):
		return -999
	return int(it["marked_down_day"])

static func is_stale(it: Dictionary, d: int = -1) -> bool:
	return stale_age(it, d) >= STALE_DAYS

## A tag cut by MARKDOWN or more on a piece that's gone stale ("Reduced!") wins it another week before
## it counts as stale again (it isn't new, though). Returns true if it counted. Call with the old and
## new tag whenever the player changes one.
## A mark-down counts from the lower of the old tag and the last marked-down price, so raising a
## tag and cutting it back to where it was buys nothing.
##
## rw4: it also counts from the lowest tag the piece had on this stay on the shelf before a raise
## (`shelf_low`, kept by note_tag), so raising a tag in a hot week and cutting it once it's stale
## isn't a mark-down.
static func note_price_change(it: Dictionary, old_price: int, new_price: int) -> bool:
	if new_price <= 0:
		return false
	var ok := _markdown(it, old_price, new_price)
	if new_price > old_price:
		note_tag(it, old_price)
	return ok

static func _markdown(it: Dictionary, old_price: int, new_price: int) -> bool:
	# raised back above a mark-down: the mark-down no longer holds
	if it.has("marked_down_price") and new_price > int(it["marked_down_price"]):
		it.erase("marked_down_day")
	if old_price <= 0 or not is_stale(it):
		return false
	var ref := old_price
	if it.has("marked_down_price"):
		ref = mini(ref, int(it["marked_down_price"]))
	if it.has("shelf_low"):
		ref = mini(ref, int(it["shelf_low"]))
	if new_price > markdown_price(ref):
		return false
	it["marked_down_day"] = GameState.day
	it["marked_down_price"] = new_price
	return true

## rw4: keeps `shelf_low`, the lowest tag a piece on show had before a tag was RAISED on this stay
## on the shelf (by hand, or by Monday's re-tag), so a cut after a raise is measured from where the
## tag was. Cleared when the piece comes back up as a new arrival (stamp()).
static func note_tag(it: Dictionary, price: int) -> void:
	if not it.has("shelved_day") or price <= 0:
		return
	it["shelf_low"] = mini(int(it.get("shelf_low", price)), price)

## rw4: Monday's re-tag moved a tag to this week's market (scenes/booth/retag.gd). The market moving
## isn't the player raising a marked-down tag, so a mark-down that holds keeps holding at the new tag;
## the lowest tag (shelf_low) still counts for any later cut.
static func note_retag(it: Dictionary, old_price: int, new_price: int) -> void:
	if new_price > old_price:
		note_tag(it, old_price)
	if it.has("marked_down_day") and it.has("marked_down_price") and old_price <= int(it["marked_down_price"]):
		it["marked_down_price"] = maxi(int(it["marked_down_price"]), new_price)

## The tag after a MARKDOWN cut of `price`, rounded DOWN to a tidy figure (the price sheet's −10%
## button), so it's always a real 10%+ cut: $105 -> $90, $115 -> $100, $175 -> $155, $14 -> $12.
static func markdown_price(price: int) -> int:
	var v := float(price) * (1.0 - MARKDOWN) + 0.0001
	var out: int
	if v < 20.0:
		out = int(floor(v))
	elif v < 200.0:
		out = int(floor(v / 5.0)) * 5
	else:
		out = int(floor(v / 10.0)) * 10
	return maxi(1, out)

## "new", "stale" or "" for a piece on show.
static func state_of(it: Dictionary, d: int = -1) -> String:
	if is_fresh(it, d):
		return "new"
	if is_stale(it, d):
		return "stale"
	return ""

## Days until a piece on show goes stale (0 if it is already).
static func days_to_stale(it: Dictionary, d: int = -1) -> int:
	return maxi(0, STALE_DAYS - stale_age(it, d))

## Days a piece in the stockroom still has to rest before it counts as new again (0 = ready).
static func rest_left(it: Dictionary, d: int = -1) -> int:
	if d < 0:
		d = GameState.day
	if it.has("shelved_day") or not it.has("off_shelf_day"):
		return 0
	return maxi(0, REST_DAYS - (d - int(it["off_shelf_day"])))

# ---------------------------------------------------------------------------------------- the booth
## What's new and what's stale on show: {n, fresh, stale, fresh_uids, stale_uids, bonus, penalty}.
## bonus/penalty are appeal points (penalty positive, subtracted).
static func summary(d: int = -1) -> Dictionary:
	if d < 0:
		d = GameState.day
	var uids := BL.booth_uids()
	var fresh: Array = []
	var stale: Array = []
	for u in uids:
		var it: Dictionary = GameState.get_item(u)
		if it.is_empty():
			continue
		match state_of(it, d):
			"new":
				fresh.append(u)
			"stale":
				stale.append(u)
	var n := uids.size()
	var bonus := minf(FRESH_CAP, FRESH_SHARE * fresh.size() / float(maxi(MIN_SHOW, n)))
	var pen := 0.0
	if n > 0 and not stale.is_empty():
		pen = STALE_CAP * float(stale.size()) / float(maxi(MIN_SHOW, n))
	return {"n": n, "fresh": fresh.size(), "stale": stale.size(), "fresh_uids": fresh, "stale_uids": stale,
		"bonus": int(round(bonus)), "penalty": int(round(pen))}

## The share (0..1) of what's on show that's stale.
static func stale_share() -> float:
	var s := summary()
	return float(s.stale) / float(s.n) if int(s.n) > 0 else 0.0

## pick_item's `keep` multiplier: a booth that's gone stale loses lookers.
static func keep_factor() -> float:
	return 1.0 - STALE_KEEP * stale_share()

## How much a browser's eye is drawn to a piece for being new or stale (1.0 = neither).
static func eye(it: Dictionary, regular: bool) -> float:
	match state_of(it):
		"new":
			return FRESH_EYE_REGULAR if regular else FRESH_EYE
		"stale":
			return STALE_EYE
	return 1.0

## Extra browsers a booth full of new arrivals pulls in.
static func buzz_visitors() -> float:
	return BUZZ_VISITORS if int(summary().fresh) >= MIN_BUZZ else 0.0

## A piece off the shelf that would go up as a new arrival today (rested, or never shown).
static func would_be_new(it: Dictionary) -> bool:
	if it.has("shelved_day"):
		return false
	return shelf_day_of(it) >= GameState.day

## Brings an older save's shelf stamps up to date, once: a save from before fresh and stale stock
## (rw2 stamped shelf days without these rules) could hold stamps weeks old, which would land the
## player with a stale booth the moment they load. Anything on show counts from the day before
## yesterday at the earliest (neither new nor stale); resting notes are dropped. Called by
## GameState.load_game after the stamps are read.
static func migrate_save() -> void:
	if bool(GameState.flags.get(MIGRATED_FLAG, false)):
		return
	var floor_day := GameState.day - FRESH_DAYS
	for it in GameState.inventory:
		if it.has("shelved_day"):
			it["shelved_day"] = maxi(int(it["shelved_day"]), floor_day)
		it.erase("off_shelf_day")
		it.erase("was_shelved_day")
		it.erase("marked_down_day")
		it.erase("marked_down_price")
	GameState.flags[MIGRATED_FLAG] = true

## Stale pieces on show (uids), oldest first.
static func stale_uids() -> Array:
	var out: Array = summary().stale_uids
	out.sort_custom(func(a, b): return age(GameState.get_item(str(a))) > age(GameState.get_item(str(b))))
	return out

## Takes every stale piece off the shelves to rest in the stockroom; returns how many came down.
static func rotate_stale() -> int:
	var n := 0
	for u in stale_uids():
		# a stack rests whole if it only sells as a set; otherwise just its stale pieces come down
		var s := BL.slot_of(str(u))
		if s >= 0 and bool(BL.ST.at(s).get("whole", false)):
			n += BL.ST.clear(s).size()
		elif s >= 0:
			for x in BL.ST.uids_at(s):
				if is_stale(GameState.get_item(str(x))):
					BL.ST.remove(str(x))
					n += 1
	if n > 0:
		stamp(GameState.day)
	return n

# ---------------------------------------------------------------------------------------- talk
## What a returning browser says about the shelves, if anything: [key, uid] ("stale_seen": a piece
## that was already up last time they came and has gone stale; "new_seen": a piece put out since),
## or [] for nothing. `prev_visit` is the day they last came in (-1 never). Deterministic (no dice),
## and not every time: about one visit in two.
static func remark(cid: String, prev_visit: int, d: int = -1) -> Array:
	if d < 0:
		d = GameState.day
	if prev_visit < 0 or prev_visit >= d:
		return []
	if int(abs(("%s@%d" % [cid, d]).hash())) % 2 == 1:
		return []
	var s := summary(d)
	for u in s.stale_uids:
		if shelf_day_of(GameState.get_item(str(u)), d) <= prev_visit:
			return ["stale_seen", str(u)]
	for u in s.fresh_uids:
		if shelf_day_of(GameState.get_item(str(u)), d) > prev_visit:
			return ["new_seen", str(u)]
	return []
