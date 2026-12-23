class_name SettingsGear
extends IconButton
## The small gear that opens Settings from any screen. The TopBar has one; a screen without the bar adds
## its own:   add_child(SettingsGear.new())
## The game underneath stands still until the panel closes (auction calls, shoppers, glue setting), so
## nothing is missed. The panel has no way out to the title from here: half-finished business stays put.

func _init() -> void:
	super._init()
	icon_name = "gear"
	text = "Settings"
	show_caption = false
	clip_text = true   # the word isn't drawn here, so it takes no room
	diameter = 56.0
	custom_minimum_size = Vector2(72, 62)
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	pressed.connect(open)

## Takes taps 84 units each way, a little past what's drawn.
func _has_point(p: Vector2) -> bool:
	return Rect2(-6, -6, 84, 84).merge(Rect2(Vector2.ZERO, size)).has_point(p)

func open() -> void:
	var tree := get_tree()
	var p := SettingsPanel.new()
	# also when a scene change takes the panel down
	p.tree_exited.connect(tree.set_pause.bind(false))
	tree.paused = true
	PModal.root_add(p)
