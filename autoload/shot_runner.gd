extends Node
## Dev-only screenshot / test harness. Lead-owned. See DESIGN.md §2.5.
## Activated by user args:  -- --shotscript=res://tests/shots/x.gd --shotdir=/abs/dir
##                     or:  -- --testscript=res://tests/x_test.gd

var shot_dir := "user://shots"

func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			var kv := a.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1]
	if args.has("shotdir"):
		shot_dir = args.shotdir
	if args.has("shotscript"):
		_run(args.shotscript)
	elif args.has("testscript"):
		_run(args.testscript)

func _run(path: String) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DirAccess.make_dir_recursive_absolute(shot_dir)
	var watchdog := get_tree().create_timer(float(OS.get_environment("SHOT_TIMEOUT") if OS.get_environment("SHOT_TIMEOUT") != "" else "240"))
	watchdog.timeout.connect(func():
		printerr("SHOTRUNNER: watchdog timeout in ", path)
		get_tree().quit(3))
	await get_tree().process_frame
	await get_tree().process_frame
	var scr = load(path)
	if scr == null:
		printerr("SHOTRUNNER: cannot load ", path)
		get_tree().quit(2)
		return
	var runner = scr.new()
	runner.tree = get_tree()
	runner.harness = self
	var code: int = 0
	var res = await runner.run()
	if typeof(res) == TYPE_INT:
		code = res
	if runner.get("failures") != null and runner.failures > 0:
		code = 1
	print("SHOTRUNNER: done ", path, " exit=", code)
	get_tree().quit(code)
