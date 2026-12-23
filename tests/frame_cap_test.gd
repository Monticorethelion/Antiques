extends "res://tools/test_base.gd"
## The frame limit on phones: never under 60, always an even share of the screen's own rate.
## Run: tools/test.sh tests/frame_cap_test.gd

func run() -> void:
	for c in [[60.0, 0], [59.94, 0], [90.0, 0], [-1.0, 0], [119.88, 60], [120.0, 60], [144.0, 72], [165.0, 83], [240.0, 60]]:
		eq(Router.frame_cap(c[0]), c[1], "%s Hz" % str(c[0]))
	check(Engine.max_fps == 0, "a PC has no limit")
