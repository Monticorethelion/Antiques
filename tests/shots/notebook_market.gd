extends "res://tools/shot_script_base.gd"
## The notebook's Market tab: the past weeks and your own stock in this week's news stay on the page, every week.
## A picture script, because words are as tall as they really are only in a window.

const MT := preload("res://scenes/hub/market_trends.gd")

func run() -> void:
	GameState.load_preset("midgame")
	GameState.autosave_enabled = false
	await goto("notebook")
	var nb = scene()
	nb.open_tab(5)
	await wait(1.0)
	for week in range(2, 13):
		for weekday in [1, 5]:   # from Thursday there's a word about next week as well
			GameState.day = (week - 1) * 7 + weekday
			_stock()
			nb._clear(nb.right_root)
			nb._build_right(nb.right_root)
			await frames(2)
			var end := 0.0
			var stock := 0
			for c in nb.right_root.get_children():
				if c is Control and not c.is_queued_for_deletion():
					for l in [c] + c.find_children("*", "Control", true, false):
						# a wrapped label's box can be left taller than its words
						var h: float = l.get_line_count() * l.get_line_height() if l is Label else l.size.y
						end = maxf(end, (nb.right_root.get_global_transform().affine_inverse() * l.global_position).y + h)
						stock += int(l is Label and l.text.contains("in the stockroom"))
			check(end <= nb.right_root.size.y - 8.0, "week %d, day %d: the page ends at %d of %d" % [week, weekday, end, nb.right_root.size.y])
			check(stock == 2, "week %d, day %d: %d of the two lines about your stock" % [week, weekday, stock])
			if week in [2, 7, 12]:
				Toast.clear_all(true)
				await wait(0.2)
				await shot("week_%d_day_%d" % [week, weekday])

## One piece out and one put away in each of this week's two categories: the longest lines.
func _stock() -> void:
	GameState.inventory.clear()
	GameState.booth.fill("")
	var slot := 0
	for side in ["up", "down"]:
		var ids: Array = ItemDB.ids_in_category(str(MT.current()[side])).filter(func(id): return not str(id).begins_with("larkspur_"))
		for i in 2:
			var it := ItemDB.make_instance(str(ids[0]), "estate", RandomNumberGenerator.new())
			GameState.add_item(it)
			if i == 0:
				GameState.booth[slot] = str(it.uid)
				slot += 1
