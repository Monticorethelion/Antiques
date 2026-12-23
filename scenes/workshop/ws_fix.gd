extends RefCounted
## The repair rules: for each material a quick fix and a better one (DESIGN.md §5.13). Static only:
##   const Fix := preload("res://scenes/workshop/ws_fix.gd")
##
## Quick: open from the start, short, can't be botched, stops at QUICK_CAP. Better: bought one material at a
## time, takes longer and a steadier hand, can be botched, and how far it can go follows the repair kit.
## The two beaded pieces have one way only ("restring") and keep the older limits.
##
## Owned GameState data: flags["ws_fixes"] = {fix id: 1} (the better fixes bought).
## Item instance extra: fix_log {fix id: hand level when it was last done well}.
##
## The scoring functions at the bottom judge every step of every repair; tests/lib/econ_sim.gd calls the same
## ones with a simulated player's slips, so the money checks see the game's own difficulty.

const WS := preload("res://scenes/workshop/ws_common.gd")

const QUICK_CAP := 72
## Best condition a better fix can reach at repair kit 0..3; the top kit's last PASS_BONUS points come from the
## finishing pass. Steady Hands adds PERK_BONUS.
const BETTER_CAP := [84, 87, 90, 90]
const PASS_BONUS := 4
const PERK_BONUS := 3
const BEADS_CAP := 90
## How forgiving the work is (1 = the scoring functions' own widths) at repair kit 0..3.
const BETTER_EASE := [0.75, 1.05, 1.4, 1.75]
const QUICK_EASE := 1.3
const BOTCH_BELOW := 0.32
const QUICK_WORK_MIN := 10
const QUICK_BENCH_MIN := 30
const BETTER_WORK_MIN := 20
const BEADS_WORK_MIN := 20
const DO_OVER_KIT := 2
const PASS_KIT := 3

const QUICK_OF := {"paper": "mend", "textile": "iron", "ceramic": "glue", "wood": "wax", "metal": "rub", "painted": "rub"}
const BETTER_OF := {"paper": "tissue", "textile": "stitch", "ceramic": "epoxy", "wood": "fill", "metal": "polish", "painted": "polish"}
## Shop order.
const BETTER := ["tissue", "stitch", "fill", "polish", "epoxy"]

const INFO := {
	"mend": {"name": "Archival tape", "do": "Tape it", "glyph": "tape", "blurb": "Lay tape along the tear and it holds. You'll always see the tape."},
	"iron": {"name": "Iron-on patch", "do": "Patch it", "glyph": "iron", "blurb": "Set a patch over the split and press it. Holds well, looks like a patch."},
	"glue": {"name": "All-purpose glue", "do": "Glue it", "glyph": "glue", "blurb": "Fit the pieces back in and let it grab. The joins will show."},
	"wax": {"name": "Wax stick", "do": "Wax it", "glyph": "wax", "blurb": "Rub coloured wax into the gouges. Fills them, but the wax never quite matches."},
	"rub": {"name": "Treated cloth", "do": "Wipe it over", "glyph": "polishcloth", "blurb": "A fast rub all over before the cloth runs dry. Lifts the worst of the tarnish."},
	"tissue": {"name": "Tissue & paste", "do": "Mend with tissue", "glyph": "tissue", "price": 60, "for": "Paper & canvas",
		"blurb": "Lay thin tissue along the tear, brush on paste and press it flat. Done well, the tear all but goes."},
	"stitch": {"name": "Needle & thread", "do": "Sew it", "glyph": "needle", "price": 70, "for": "Fabric",
		"blurb": "Sew the split shut, stitch by stitch, in time with the needle. No drying needed."},
	"fill": {"name": "Fill & sand", "do": "Fill and sand", "glyph": "filler", "price": 80, "for": "Wood",
		"blurb": "Pack the gouges with filler, then sand it flush along the grain."},
	"polish": {"name": "Slow polish", "do": "Polish it", "glyph": "polish", "price": 110, "for": "Metal & painted metal",
		"blurb": "Work each dark patch in slow, even circles until the metal shines through."},
	"epoxy": {"name": "Epoxy & touch-in", "do": "Epoxy it", "glyph": "epoxy", "price": 45, "for": "Ceramic & glass",
		"blurb": "Clamp the pieces true, wipe the squeeze-out before it sets, then paint over the seam."},
	"restring": {"name": "Beading silk & awl", "do": "Re-string it", "glyph": "needle", "blurb": ""},
}

# --------------------------------------------------------------------------------------------
# What you own
# --------------------------------------------------------------------------------------------
## A save from before the better fixes were sold: any repair kit in it means they were all yours already.
static func owned() -> Dictionary:
	var o = GameState.flags.get("ws_fixes", null)
	if typeof(o) != TYPE_DICTIONARY:
		o = {}
		var t = GameState.flags.get("ws_tools", null)
		if typeof(t) == TYPE_DICTIONARY and int(t.get("repair", 0)) >= 1:
			for id in BETTER:
				o[id] = 1
		GameState.flags["ws_fixes"] = o
	return o

static func owns(id: String) -> bool:
	return tier(id) != "better" or int(owned().get(id, 0)) > 0

static func unlock(id: String) -> void:
	owned()[id] = 1

## Pays for a better fix. False if the till can't.
static func buy(id: String) -> bool:
	if owns(id) or not GameState.spend(price(id), "Workshop: " + str(INFO[id].name)):
		return false
	unlock(id)
	return true

static func price(id: String) -> int:
	return int(INFO[id].get("price", 0))

static func tier(id: String) -> String:
	if id == "restring":
		return "beads"
	return "better" if BETTER.has(id) else "quick"

static func quick_for(inst: Dictionary) -> String:
	return "restring" if WS.is_beads(inst) else str(QUICK_OF[WS.material(inst)])

static func better_for(inst: Dictionary) -> String:
	return "restring" if WS.is_beads(inst) else str(BETTER_OF[WS.material(inst)])

# --------------------------------------------------------------------------------------------
# How far and how hard
# --------------------------------------------------------------------------------------------
static func kit() -> int:
	return clampi(WS.tool_level("repair"), 0, 3)

static func steady() -> bool:
	return GameState.has_perk("steady_hands")

## Grows with everything that lets you do better work than last time.
static func hand_level() -> int:
	return kit() + (1 if steady() else 0)

static func ease_of(id: String) -> float:
	var extra := (0.3 if steady() else 0.0) + GameState.bonus("repair_ease")
	match tier(id):
		"better":
			return float(BETTER_EASE[kit()]) + extra
		"quick":
			return QUICK_EASE + 0.1 * kit() + extra
	return 1.0 + 0.15 * kit() + extra

## The best this fix can do with today's kit, a perfect finishing pass included.
static func cap(id: String) -> int:
	match tier(id):
		"better":
			return int(BETTER_CAP[kit()]) + (PASS_BONUS if kit() >= PASS_KIT else 0) + (PERK_BONUS if steady() else 0)
		"quick":
			return QUICK_CAP
	return mini(98, BEADS_CAP + 2 * kit() + (PERK_BONUS if steady() else 0))

## Condition after the work. quality 0..1; pass_q the finishing pass (top kit). -> {cond, botched}
static func outcome(id: String, c0: int, quality: float, pass_q := 0.0) -> Dictionary:
	var top := maxi(cap(id), c0)
	match tier(id):
		"quick":
			return {"cond": maxi(c0, int(round(lerpf(c0, top, 0.6 + 0.4 * clampf(quality, 0.0, 1.0))))), "botched": false}
		"better":
			if quality < BOTCH_BELOW:
				return {"cond": _botch(c0, quality), "botched": true}
			# anything short of a botch is at least as good as a decent quick fix
			var from := maxf(c0, lerpf(c0, QUICK_CAP, 0.92))
			var reach := float(top)
			if kit() >= PASS_KIT:
				reach = maxf(c0, reach - PASS_BONUS * (1.0 - clampf(pass_q, 0.0, 1.0)))
			return {"cond": maxi(c0, int(round(lerpf(minf(from, reach), reach, _curve(quality))))), "botched": false}
	if quality < BOTCH_BELOW:
		return {"cond": _botch(c0, quality), "botched": true}
	return {"cond": maxi(c0, int(round(lerpf(c0, top, 0.35 + 0.65 * _curve(quality))))), "botched": false}

static func _botch(c0: int, q: float) -> int:
	return maxi(1, c0 - (6 + int((BOTCH_BELOW - q) * 30.0)))

static func _curve(q: float) -> float:
	return pow(clampf((q - BOTCH_BELOW) / (1.0 - BOTCH_BELOW), 0.0, 1.0), 0.6)

## What the piece remembers: a quick fix is never "fine work", however neatly it went on.
static func recorded_quality(id: String, q: float) -> float:
	return 0.4 + 0.3 * clampf(q, 0.0, 1.0) if tier(id) == "quick" else q

static func work_minutes(id: String) -> int:
	return {"quick": QUICK_WORK_MIN, "better": BETTER_WORK_MIN}.get(tier(id), BEADS_WORK_MIN)

static func bench_minutes(inst: Dictionary, id: String) -> int:
	if WS.INSTANT_METHODS.has(id):
		return 0
	return QUICK_BENCH_MIN if tier(id) == "quick" else WS.bench_minutes(inst, "repair")

# --------------------------------------------------------------------------------------------
# On this piece
# --------------------------------------------------------------------------------------------
## Why this fix can't help this piece now ("" = it can). Doesn't look at whether you own it.
static func blocked(inst: Dictionary, id: String) -> String:
	var log = inst.get("fix_log", {})
	if typeof(log) == TYPE_DICTIONARY and log.has(id):
		if tier(id) == "quick":
			return "Already done. Doing it twice won't help."
		if int(log[id]) >= hand_level():
			return "Already done as well as your kit allows."
	if int(inst.get("condition", 100)) >= cap(id):
		return "It's already better than this can do."
	return ""

## Is there still a mend worth doing with today's kit (one you'd have to buy first included)?
static func worth_mending(inst: Dictionary) -> bool:
	for id in [quick_for(inst), better_for(inst)]:
		if blocked(inst, id) == "" and cap(id) >= int(inst.get("condition", 100)) + 3:
			return true
	return false

static func log_done(inst: Dictionary, id: String) -> void:
	var log = inst.get("fix_log", {})
	if typeof(log) != TYPE_DICTIONARY:
		log = {}
	log[id] = hand_level()
	inst["fix_log"] = log

# --------------------------------------------------------------------------------------------
# Scoring: each step 0..1. ez is ease_of(); a repair's quality is the mean of its steps.
# --------------------------------------------------------------------------------------------
static func place_tol(id: String, ez: float) -> float:
	return {"glue": 40.0, "epoxy": 40.0, "tissue": 30.0, "iron": 46.0}.get(id, 40.0) * ez

static func tremble(id: String, ez: float) -> float:
	return (8.0 if id == "glue" else 6.0) / ez

## Something set down `off` px from where it belongs.
static func score_place(off: float, tol: float) -> float:
	return clampf(1.15 - 1.3 * off / tol, 0.05, 1.0)

static func tap_tol(ez: float) -> float:
	return 0.065 * ez

## A tap `err` seconds early or late.
static func score_tap(err: float, ez: float) -> float:
	return clampf(1.0 - 0.35 * (err / tap_tol(ez) - 1.0), 0.3, 1.0)

static func trace_tol(id: String, ez: float) -> float:
	return {"mend": 14.0, "tissue": 13.0, "epoxy": 11.0}.get(id, 14.0) * ez

## A line followed with an average miss of `dev` tolerances.
static func score_trace(dev: float) -> float:
	return clampf(1.05 - dev * 0.75, 0.05, 1.0)

## A gauge let go at `level` when the good band is lo..hi (levels run to about 1.5).
static func score_hold(level: float, lo: float, hi: float) -> float:
	if level >= lo and level <= hi:
		return 1.0
	return clampf(0.8 - 3.0 * (lo - level if level < lo else level - hi), 0.15, 0.8)

static func fill_band(ez: float) -> Vector2:
	return Vector2(1.0, 1.0 + 0.09 * ez)

static func press_band(ez: float) -> Vector2:
	return Vector2(0.95 - 0.06 * ez, 0.95 + 0.06 * ez)

## Fastest good circling speed, radians a second.
static func polish_hi(ez: float) -> float:
	return 12.0 * ez

static func score_polish(good_share: float, swirls: int) -> float:
	return clampf(good_share * 1.15 - swirls * 0.008, 0.05, 1.0)
