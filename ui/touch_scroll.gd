extends Node
## Makes a list scroll under a finger that lands anywhere on it, also on its boxes and buttons: whatever is
## in it (now or later) lets the touch through to the list. ui/scroll_fade.gd puts it on every list it fades;
## a list without the fade asks for it itself:
##   preload("res://ui/touch_scroll.gd").on(scroll)
## Buttons let go of their press when the list starts to move. A box that takes taps through gui_input uses
##   preload("res://ui/touch_scroll.gd").tap(box, func(): ...)
## which leaves out swipes, and the touch that only stops a list still coasting.

## How far a finger may wander and still be tapping.
const SLOP := 12
## A list that moved this recently (physics ticks, which is what moves it) is still coasting.
const COASTING := 3

static var _moved_at := -COASTING

var _list: ScrollContainer

static func on(list: ScrollContainer) -> void:
	list.add_child(load("res://ui/touch_scroll.gd").new())

static func tap(box: Control, what: Callable) -> void:
	var press := {"on": false, "at": Vector2.ZERO}
	box.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				press.on = Engine.get_physics_frames() - _moved_at >= COASTING
				press.at = e.global_position
			elif press.on:
				press.on = false
				what.call()
		elif e is InputEventMouseMotion and press.on and e.global_position.distance_to(press.at) > SLOP:
			press.on = false)

func _ready() -> void:
	_list = get_parent()
	_list.scroll_deadzone = SLOP
	# the touch ends here, so it never also reaches what's behind the list
	_list.mouse_filter = Control.MOUSE_FILTER_STOP
	_list.get_v_scroll_bar().value_changed.connect(func(_v): _moved_at = Engine.get_physics_frames())
	for c in _list.find_children("*", "Control", true, false):
		_let_through(c)
	get_tree().node_added.connect(_on_node_added)

func _exit_tree() -> void:
	get_tree().node_added.disconnect(_on_node_added)

func _on_node_added(n: Node) -> void:
	if n is Control and _list.is_ancestor_of(n):
		_let_through.call_deferred(n)   # (after its own _ready, which may set the filter)

func _let_through(c: Control) -> void:
	# (what needs the drag itself keeps it: bars and sliders, text fields, a list inside the list)
	if is_instance_valid(c) and c.mouse_filter == Control.MOUSE_FILTER_STOP and not (c is Range or c is LineEdit or c is TextEdit or c is ScrollContainer):
		c.mouse_filter = Control.MOUSE_FILTER_PASS
