extends "res://tools/test_base.gd"
## P4: compile every workshop script.
func run() -> void:
	for f in ["ws_common", "ws_look", "ws_game", "ws_icons", "ws_tool_card", "ws_appraise", "ws_clean", "ws_repair", "ws_fix", "ws_choice", "fixes/fix_job", "fixes/iron", "fixes/wax", "fixes/rub", "fixes/tissue", "fixes/epoxy", "ws_tray", "ws_bench", "ws_result", "ws_appraisal_card", "ws_shop", "workshop"]:
		var s = load("res://scenes/workshop/%s.gd" % f)
		check(s != null and s.can_instantiate(), f)
