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
	MS.mark_scene(t)
	await play(t)
	if GameState.autosave_enabled:
		GameState.autosave("standing")
	return true

static func play(t: int) -> void:
	await Flourish.play(str(TITLES.get(t, "")), "%s  ·  The Magpie's Nest is %s" % [Palette.weekday(GameState.day), MS.tier_name(t).to_lower() if t == 1 else "a " + MS.tier_name(t).to_lower()], 1.3)
	await VN.play("rw10_standing", "tier%d" % t)
	await StandingCard.present(t)
	if t == 2:
		await StandingFeature.present()
