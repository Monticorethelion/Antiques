extends "res://tests/requests_board_test.gd"
## The requests board with one regular asking, and both pages with all eleven, at each screen shape.

func run() -> void:
	GameState.autosave_enabled = false
	for shape in SHAPES:
		tree.root.size = shape
		await frames(2)
		for n in [1, 11]:
			pin(n)
			var m := RequestsBoard.new()
			PModal.root_add(m)
			await wait(0.8)
			await shot("%dx%d_%d_requests" % [shape.x, shape.y, n])
			if can_go_on(m):
				await press_button("Next")
				await wait(0.3)
				await shot("%dx%d_%d_requests_page_2" % [shape.x, shape.y, n])
			await press_button("Close")
			await wait(0.4)
	tree.root.size = Vector2i(1280, 720)
