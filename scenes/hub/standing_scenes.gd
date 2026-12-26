extends RefCounted
## Rework step 10: the morning after the Mall Standing reaches a new tier, at the hub (hub.gd's morning
## flow, after the story's beats): a title card, the tier's short scene with the mall cast
## (data/story/rw10_standing.vn: tier1 Dot, Benny and Ike; tier2 Dot, June and Benny, Pearl hired;
## tier3 Dot, Marisol and Gus, the heritage listing), then the Mall Standing card with the new dealers
## lit up (standing_card.gd), and at Destination the Gazette's feature (standing_feature.gd).
## One tier per morning, in order (a jump of two tiers tells the next one the morning after).
##   await StandingScenes.present_if_due()

const MS := preload("res://autoload/mall_standing.gd")
const StandingCard := preload("res://scenes/hub/standing_card.gd")
const StandingFeature := preload("res://scenes/hub/standing_feature.gd")

const TITLES := {1: "Talk of the Town", 2: "Worth the Drive", 3: "A Landmark"}

static func present_if_due() -> bool:
	var t := MS.scene_due()
	if t <= 0:
		return false
	var held: bool = GameState.begin_scene()
	MS.mark_scene(t)
	await play(t)
	GameState.end_scene(held)
	if GameState.autosave_enabled:
		GameState.autosave("standing")
	return true

## The weekday first: the title card's calendar page takes its first three letters. Short, so it stays
## clear of the calendar at 1280 wide (round 1's "Thursday · The Magpie's Nest is a destination" ran under it).
const SUBS := {1: "the town is talking", 2: "now a destination", 3: "now a landmark"}

static func subtitle(t: int) -> String:
	return "%s  ·  %s" % [Palette.weekday(GameState.day), str(SUBS.get(t, ""))]

static func play(t: int) -> void:
	# (round 2: a short subtitle; a long one ran under the calendar page at 1280 wide)
	await Flourish.play(str(TITLES.get(t, "")), subtitle(t), 1.3)
	await VN.play("rw10_standing", "tier%d" % t)
	await StandingCard.present(t)
	if t == 2:
		await StandingFeature.present()
