extends RefCounted
## Rework step 18: Vivian takes a stall at the Nest ("VB", a static helper; hub.gd's morning flow plays it).
## Monti: Vivian shares in the mall's success only with a booth at the Nest, and she takes one only when
## the mall's success AND a real friendship with her come together:
##   * the Mall Standing is a Destination or better (MS.tier() >= DEST_TIER), reached at least LAG days ago
##     (the Gazette's feature first; she reads the paper);
##   * she's a friend, not a rival: FR.tier >= 0 (never in the rival band), you've met, the truce is behind
##     you (w9's ten minutes, or her sketchbook traded: the same gate as her story's first chapter), and not
##     while she's set on beating you to Unit 31C (flags.vivian_rival before the finale is settled);
##   * and her story's third chapter told ("Glow", flags.ch_vivian_3, CH3_LAG days ago: Celia's "put it
##     somewhere with people" comes first, always), and close enough to act on it:
##       - you said "The Nest has people" (flags.vivian_c3_nest): a Friend (FR tier 2) is enough;
##       - you said keep it lit in her window (vivian_c3_keep): later, as a Close friend (tier 3), and her
##         scene remembers that answer (the "keep" branch: the glass stays in her window, the brushes come).
##     Round 2 (the critic's review): the stall used to accept Close without her chapter 3, so a devoted
##     player could have the booth before Celia ever said it, and chapter 3 then contradicted it.
##   Signposts: once chapter 3 is told and the stall's still to come, her People page's About says, in
##   pencil, what it waits on (hint()); at Landmark Dot keeps the window booth unlet "for somebody"
##   (rw10_standing.vn); the ending's "asked Dorothea" line. For most players it's continue-mode content:
##   the average season tells her chapters 1-2 (rw16 pacing), a devoted one chapter 3 near day 71.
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
## Days after her chapter 3 ("Glow", a Monday evening) before the stall: Celia's "Sunday" call comes between.
const CH3_LAG := 7

static func taken() -> bool:
	return GameState.flags.has("vivian_booth") and FR.flag_on("vivian_booth")

## Whether the gates are met now: {ok, why:[the ones that aren't, as clauses: "the Nest is a Destination"]}.
static func gates() -> Dictionary:
	var why: Array = []
	if MS.tier() < DEST_TIER:
		why.append("the Nest is a Destination")
	elif MS.tier_day(DEST_TIER) >= 0 and GameState.day < MS.tier_day(DEST_TIER) + LAG:
		why.append("the Gazette's feature is out")
	if not FR.met("vivian"):
		why.append("you've met her")
	if FR.is_rival("vivian"):
		why.append("she's no longer a rival")
	if not FR.gate_open(["beat_w9_vivian_truce", "sk_stage>=4"]):
		why.append("there's a truce between you")
	if FR.flag_on("vivian_rival") and str(GameState.flags.get("finale_result", "")) == "":
		why.append("Unit 31C is settled")
	var t := FR.tier("vivian")
	var c3 := int(GameState.flags.get("ch_vivian_3", -1)) if GameState.flags.has("ch_vivian_3") else -1
	var nest := FR.flag_on("vivian_c3_nest")
	if c3 < 0:
		why.append("her mother has seen the window (her story, chapter 3)")
	elif GameState.day < c3 + CH3_LAG:
		why.append("she's had a week to think it over")
	if nest and t < 2:
		why.append("she's a friend")
	elif not nest and t < 3:
		why.append("she's a close friend")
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
	await StandingCard.present(0, true)
	Toast.show_toast("Vivian took booth nineteen: Thorne at the Nest. The Nest's name +%d" % PTS, "good", "sparkle", 4.0, "vivian_booth")
	if GameState.autosave_enabled:
		GameState.autosave("vivian_booth")

## She signs: the flag, her share of the mall's name (once: MS.add_standing keeps the best per key).
static func take() -> void:
	if taken():
		return
	GameState.flags["vivian_booth"] = GameState.day
	MS.add_standing("partner", PTS, KEY)

## The People page's pencil line under her About (the stall's signpost), from her chapter 3 on until she's
## taken it ("" otherwise): what it still waits on, in plain words.
static func hint() -> String:
	if taken() or not GameState.flags.has("ch_vivian_3") or FR.is_rival("vivian"):
		return ""
	var g := gates()
	if bool(g.ok):
		return "Booth nineteen, by the river window, is still to let. Any quiet morning now, I think."
	var lead := "She was looking at booth nineteen again." if FR.flag_on("vivian_c3_nest") else "Her glass stays in her window. But she's been counting the Nest's Saturday queue."
	return "%s (She'd take a stall once %s.)" % [lead, _and(g.why)]

static func _and(a: Array) -> String:
	if a.size() <= 1:
		return "".join(a)
	return ", ".join(a.slice(0, a.size() - 1)) + " and " + str(a[-1])
