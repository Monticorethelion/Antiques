extends CanvasLayer
## Scene router with a fade. Lead-owned. Usage: Router.goto("booth", {"foo": 1})

const SCENES := {
	"title": "res://scenes/title/title.tscn",
	"hub": "res://scenes/hub/hub.tscn",
	"office": "res://scenes/office/office.tscn",
	"workshop": "res://scenes/workshop/workshop.tscn",
	"notebook": "res://scenes/notebook/notebook.tscn",
	"booth": "res://scenes/booth/booth.tscn",
	"venue_thrift": "res://scenes/venues/thrift/thrift.tscn",
	"venue_antique": "res://scenes/venues/antique_store/antique_store.tscn",
	"venue_estate": "res://scenes/venues/estate/estate.tscn",
	"venue_online": "res://scenes/venues/online/online.tscn",
	"venue_auction": "res://scenes/venues/auction/auction.tscn",
}

signal scene_changed(key: String)

var params: Dictionary = {}
var current_key: String = ""
var _fade: ColorRect
var _busy := false

func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_fade = ColorRect.new()
	_fade.color = Color(0.141, 0.188, 0.247, 0.0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)

func goto(key: String, p: Dictionary = {}) -> void:
	if not SCENES.has(key):
		push_error("Router: unknown scene key " + key)
		return
	if _busy:
		return
	_busy = true
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.22)
	await tw.finished
	params = p
	current_key = key
	get_tree().change_scene_to_file(SCENES[key])
	await get_tree().process_frame
	await get_tree().process_frame
	scene_changed.emit(key)
	var tw2 := create_tween()
	tw2.tween_property(_fade, "color:a", 0.0, 0.28)
	await tw2.finished
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_busy = false
