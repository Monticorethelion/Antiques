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
	# rw19: the Historical Society (scenes/venues/society/society.gd; autoload/society.gd)
	"venue_society": "res://scenes/venues/society/society.tscn",
	# rw21: the riverbank below the falls (scenes/venues/riverbank/riverbank.gd; autoload/riverbank.gd)
	"venue_riverbank": "res://scenes/venues/riverbank/riverbank.tscn",
	# rw20: Hartwell's, the auction house in the city (scenes/venues/hartwells/hartwells.gd; autoload/hartwells.gd)
	"venue_hartwells": "res://scenes/venues/hartwells/hartwells.tscn",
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
	if OS.has_feature("mobile"):
		Engine.max_fps = frame_cap(DisplayServer.screen_get_refresh_rate())

## How many frames a second a phone draws: at least 60, and the screen's own rate divided by a whole number,
## so each frame stays up equally long. 120 Hz draws 60. A 90 Hz screen (Pixel 6) stays at 90 (0 = no limit):
## 60 would show frames for one and two refreshes in turn, which looks uneven.
static func frame_cap(hz: float) -> int:
	return roundi(hz / floorf(hz / 60.0 + 0.05)) if hz >= 119.0 else 0

var _cut := Vector2.ZERO
var _cut_wait := 0.0

func _process(dt: float) -> void:
	_cut_wait -= dt
	if _cut_wait > 0.0:
		return
	_cut_wait = 0.5
	var cut := ScreenFit.safe_sides()
	if cut != _cut:
		_cut = cut
		ScreenFit.cut_moved(get_tree())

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
	# leaving a venue, the booth or the workshop: whatever was bought or sold there is saved
	if current_key.begins_with("venue_") or current_key in ["booth", "workshop", "office"]:
		GameState.autosave("leave " + current_key)
	GameState.hold_saves = false   # whatever was half done there goes with its scene
	params = p
	current_key = key
	_close_overlays()
	get_tree().change_scene_to_file(SCENES[key])
	await get_tree().process_frame
	await get_tree().process_frame
	scene_changed.emit(key)
	var tw2 := create_tween()
	tw2.tween_property(_fade, "color:a", 0.0, 0.28)
	await tw2.finished
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_busy = false

## Modal pop-ups (group "patina_modal") are added to the root, so they would outlive the scene that
## opened them. A scene change takes them down with it (no `closed` emit: whoever awaited it is going away).
func _close_overlays() -> void:
	Toast.clear_key("back_wait", true)
	var cur := get_tree().current_scene
	for m in get_tree().get_nodes_in_group("patina_modal"):
		if not is_instance_valid(m) or m.is_queued_for_deletion():
			continue
		if cur and cur.is_ancestor_of(m):
			continue   # freed with the scene anyway
		m.queue_free()
	_quit_asking = false

# ------------------------------------------------------------------------------ Android lifecycle
## The system Back button / gesture (project setting quit_on_go_back is off, so it lands here) and the
## app being sent to the background (autosave: the OS may kill a paused app without warning).
func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST:
			handle_back()
		NOTIFICATION_APPLICATION_PAUSED:
			GameState.autosave("paused")
		NOTIFICATION_WM_CLOSE_REQUEST:
			GameState.autosave("close")

var _quit_asking := false

## Back = close the top pop-up; else the scene's own Back (its TopBar back button); else the hub;
## at the hub or title it asks before quitting. A scene that has put its Back away (bidding, unpacking a
## unit you've paid for, the till) is in the middle of something: it says so and stays. Returns what it
## did (for tests).
func handle_back() -> String:
	if _busy or _quit_asking:
		return "busy"
	# 1) the top-most modal pop-up
	var top: Node = null
	var top_layer := -1
	for m in get_tree().get_nodes_in_group("patina_modal"):
		if not is_instance_valid(m) or m.is_queued_for_deletion() or not m.is_inside_tree():
			continue
		var l := int(m.layer) if m is CanvasLayer else 0
		if l >= top_layer:
			top_layer = l
			top = m
	if top:
		if top.has_method("on_back_request") and top.call("on_back_request"):
			return "modal"
		if top is PModal:
			var pm := top as PModal
			if pm.dismissable:
				pm.close(pm.dismiss_result)
				return "modal"
			return "blocked"
		if top.has_method("close"):
			top.call("close")
			return "modal"
		return "blocked"
	# 2) a conversation is playing: Back closes its Log or brings hidden text back, but doesn't skip story
	if VN.active:
		return "talk" if VN.on_back_request() else "blocked"
	var scene := get_tree().current_scene
	if scene and scene.has_method("on_back_request") and scene.call("on_back_request"):
		return "scene"
	var key := current_key
	if key == "" and scene:
		for k in SCENES:
			if SCENES[k] == scene.scene_file_path:
				key = k
	# 3) the scene's own Back button (TopBar), so venues tidy up exactly as when it's tapped (first, for
	# the sales that are staged on top of the hub)
	if scene:
		var bar := _find_back_bar(scene)
		if bar:
			bar.back_pressed.emit()
			return "scene"
	if key in ["hub", "title", ""]:
		if scene and scene.get("busy") == true:   # the night, the morning's news: the question would come up under them
			return "busy"
		_ask_quit()
		return "quit?"
	if scene and not scene.find_children("*", "TopBar", true, false).is_empty():
		if get_tree().get_nodes_in_group("toasts_wait").is_empty():
			Toast.show_toast("Finish up here first.", "info", "info", 2.0, "back_wait")
		return "blocked"
	goto("hub")
	return "hub"

func _find_back_bar(n: Node) -> TopBar:
	if n is TopBar and (n as TopBar).show_back and (n as TopBar).is_visible_in_tree():
		var b: BrassButton = (n as TopBar)._back
		if b and b.visible and not b.disabled:
			return n
	for c in n.get_children():
		var r := _find_back_bar(c)
		if r:
			return r
	return null

func _ask_quit() -> void:
	_quit_asking = true
	var ok: bool = await ConfirmDialog.ask("Close Patina?", "Your day so far is saved. The Magpie's Nest will be right here when you come back.", "Close the game", "Keep playing", "rose")
	_quit_asking = false
	if ok:
		GameState.autosave("quit")
		get_tree().quit()

## On quit, drop the GPU resources that scripts cache in static vars (portrait glow, vignettes, shaders),
## so they are released while the renderer still exists instead of being reported as leaks at exit.
const _STATIC_CACHES := [
	["res://vn/vn_portrait.gd", ["_shader_res", "_glow_tex"]],
	["res://vn/vn_choice_menu.gd", ["_vig_tex"]],
	["res://vn/vn_stage_floor.gd", ["_radial"]],
	["res://vn/vn_stage_scrim.gd", ["_shader_res"]],
	["res://scenes/workshop/ws_look.gd", ["_shader"]],
	["res://scenes/venues/thrift/thrift_inspect.gd", ["_desat_shader"]],
	["res://scenes/venues/thrift/p6_item.gd", ["_rim_shader"]],
	["res://scenes/venues/online/swap_photo.gd", ["_shader"]],
	["res://scenes/venues/online/swap_inspect.gd", ["_loupe_shader"]],
	["res://scenes/venues/online/swap_app.gd", ["_av_shader"]],
	["res://scenes/notebook/notebook.gd", ["_flip_stream"]],
]

func _exit_tree() -> void:
	for e in _STATIC_CACHES:
		if not ResourceLoader.has_cached(str(e[0])):
			continue   # never loaded this session: nothing cached
		var scr = load(str(e[0]))
		if scr == null:
			continue
		for v in e[1]:
			scr.set(str(v), null)
	PSfx._cache.clear()
	ItemDB.clear_caches()
