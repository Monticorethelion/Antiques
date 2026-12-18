extends RefCounted
## Rework step 18: Vivian takes a stall at the Nest ("VB", a static helper; hub.gd's morning flow plays it).
## Monti: Vivian shares in the mall's success only with a booth at the Nest, and she takes one only when
## the mall's success AND a real friendship with her come together:
##   * the Mall Standing is a Destination or better (MS.tier() >= DEST_TIER), reached at least LAG days ago
##     (the Gazette's feature first; she reads the paper);
##   * she's a friend, not a rival: FR.tier >= 0 (never in the rival band), you've met, the truce is behind
##     you (w9's ten minutes, or her sketchbook traded: the same gate as her story's first chapter), and not
##     while she's set on beating you to Unit 31C (flags.vivian_rival before the finale is settled);
##   * and close: Close friend (FR tier 3), or Friend (2) if her story's third chapter ended with "The Nest
##     has people" (flags.vivian_c3_nest: her mother's advice, and yours).
## Then, on a quiet morning (not a story day, a town day or a morning another big scene played; not after the
## season's end before you chose; at least MIN_LEFT of the day left), a title card and the scene
## (data/story/rw18_vivian_booth.vn), and take(): flags.vivian_booth = the day; the Nest's name +PTS
## ("Thorne at the Nest", MS row); her stall drawn on booth nineteen (mall_view.gd); her week at the Nest
## (people.json week_alt: Tuesdays, Friday afternoons, Sundays); the ending's "booth nineteen" lines.
## Continue mode: the same, any day after week 12. Old saves: the gates are read live, nothing to migrate.
##   VB.due() -> bool;  await VB.present();  VB.gates() -> {ok, why:[...]}

const FR := preload("res://autoload/friendship.gd")
const MS := preload("res://autoload/mall_standing.gd")
const CH := preload("res://autoload/chapters.gd")
const StandingCard := preload("res://scenes/hub/standing_card.gd")

const SCRIPT := "rw18_vivian_booth"
const BOOTH := 19
const DEST_TIER := 2
const LAG := 2
const PTS := 10
const KEY := "vivian_booth"
const MIN_LEFT := 120

static func taken() -> bool:
	return GameState.flags.has("vivian_booth") and FR.flag_on("vivian_booth")

## Whether the gates are met now: {ok, why:[the ones that aren't, in plain words]}.
static func gates() -> Dictionary:
	var why: Array = []
	if MS.tier() < DEST_TIER:
		why.append("the Nest a Destination")
	elif MS.tier_day(DEST_TIER) >= 0 and GameState.day < MS.tier_day(DEST_TIER) + LAG:
		why.append("the Gazette's feature to come out")
	if not FR.met("vivian"):
		why.append("to have met Vivian")
	if FR.is_rival("vivian"):
		why.append("Vivian not a rival")
	if not FR.gate_open(["beat_w9_vivian_truce", "sk_stage>=4"]):
		why.append("a truce with Vivian")
	if FR.flag_on("vivian_rival") and str(GameState.flags.get("finale_result", "")) == "":
		why.append("Unit 31C settled between you")
	var t := FR.tier("vivian")
	if not (t >= 3 or (t >= 2 and FR.flag_on("vivian_c3_nest"))):
		why.append("Vivian a close friend" if not FR.flag_on("vivian_c3_nest") else "Vivian a friend")
	return {"ok": why.is_empty(), "why": why}

## True when the scene should play this morning.
static func due() -> bool:
	if taken() or GameState.flag("game_over"):
		return false
	if bool(GameState.flags.get("season_over", false)) and not bool(GameState.flags.get("free_play", false)):
		return false
	if GameState.minutes_left_today() < MIN_LEFT:
		return false
	if CH.story_day() != "":
		return false
	return bool(gates().ok)

## The morning's scene: a title card, the scene, the stall taken, the Mall Standing card with her booth lit.
static func present() -> void:
	await Flourish.play("Booth Nineteen", "%s  ·  a new neighbour" % Palette.weekday(GameState.day), 1.3)
	await VN.play(SCRIPT, "start")
	take()
	await StandingCard.present(0)
	Toast.show_toast("Vivian took booth nineteen: Thorne at the Nest. The Nest's name +%d" % PTS, "good", "sparkle", 4.0, "vivian_booth")
	if GameState.autosave_enabled:
		GameState.autosave("vivian_booth")

## She signs: the flag, her share of the mall's name (once: MS.add_standing keeps the best per key).
static func take() -> void:
	if taken():
		return
	GameState.flags["vivian_booth"] = GameState.day
	MS.add_standing("partner", PTS, KEY)

## For the People page / tests: what's still missing, in a line ("" once she's taken it).
static func hint() -> String:
	if taken():
		return ""
	var g := gates()
	return "" if bool(g.ok) else "Waiting on " + ", ".join(g.why)
