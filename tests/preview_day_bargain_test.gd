extends "res://tests/lib/visits.gd"
## What you have held on Marisol's preview day never costs you the sale's hidden bargain.
## Run: tools/test.sh tests/preview_day_bargain_test.gd

const FV := preload("res://autoload/favours.gd")
const FR := preload("res://autoload/friendship.gd")
const ED := preload("res://scenes/venues/estate/estate_data.gd")

func run() -> void:
	for sale in [12, 19, 26]:
		day(sale - 1, 600, 90000)
		var en: Dictionary = FR.entry("marisol")
		en["warm"] = int(en.get("warm", 0)) + int(FR.TIER_PTS[2]) - FR.points("marisol")
		FV.tell("marisol", FV.unlocked("marisol"))
		# the place the bargain would take if nothing were held
		var place := -1
		_sale_day(sale)
		for e in ED.stock(sale, ED.family_for_day(sale)).all:
			if bool(e.get("jackpot", false)):
				place = int(e.eid)
		check(place >= 0, "day %d has a bargain" % sale)
		GameState.day = sale - 1
		GameState.stats["jp"] = {}
		var held: Array = FV.preview_stock(sale).filter(func(e): return int(e.eid) == place)
		eq(FV.preview_take(sale, held).size(), 1, "day %d: you have that place held" % sale)
		_sale_day(sale)
		var floor_now: Dictionary = ED.stock(sale, ED.family_for_day(sale))
		FV.estate_filter(floor_now, sale)
		eq(floor_now.all.filter(func(e): return bool(e.get("jackpot", false))).size(), 1, "day %d: the bargain's still at the sale" % sale)
		check(not floor_now.all.any(func(e): return int(e.eid) == place), "day %d: what you had held isn't" % sale)

## What GameState.begin_trip notes when a trip finds a bargain.
func _sale_day(sale: int) -> void:
	GameState.day = sale
	GameState.stats["jp"] = {"estate": {"day": sale, "wave": -1}}
