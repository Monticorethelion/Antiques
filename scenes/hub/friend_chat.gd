extends CanvasLayer
## Rework step 12: presents friendship as you play. GameState adds one of these to the root at start-up.
##   * Router.scene_changed: on arriving where a friend is today (FR.friends_at: Dot at the booth, Ike at
##     the thrift, June at Albright's, Marisol at her sales, Gus (and Vivian) at the auction, Benny on
##     Swapline), once the arrival's own dialogue is done, their daily chat (FR.chat) shows as a chat slip,
##     one friend after another. Leaving the scene first keeps the chat for later.
##   * GameState.friendship_tier_up: the toast "Ike: you're Friends now" (tap it for their People page).
## `enabled` (default true) lets a probe switch the slips off; `shown` keeps what was shown (tests).

const FR := preload("res://autoload/friendship.gd")
const ChatSlip := preload("res://scenes/hub/chat_slip.gd")
## Scenes where nobody chats (menus and the notebook).
const QUIET := ["title", "hub", "notebook", "office", "workshop"]
const ARRIVE_DELAY := 0.9
const VN_WAIT_MAX := 90.0

var enabled := true
var shown: Array = []
var toasts: Array = []
var _serial := 0
var _slip: Control = null

func _ready() -> void:
	layer = 45   # above the scenes, under the VN (50), modals (70) and toasts (85)
	process_mode = Node.PROCESS_MODE_ALWAYS
	Router.scene_changed.connect(_on_scene)
	GameState.friendship_tier_up.connect(_on_tier_up)

func _on_tier_up(npc: String, t: int) -> void:
	var msg := FR.toast_text(npc, t)
	toasts.append({"npc": npc, "tier": t, "text": msg})
	if not is_inside_tree():
		return
	var ts = Toast.show_toast(msg, "story", "star", 3.6, "friend_" + npc)
	if ts:
		ts.tapped.connect(func(): Router.goto("notebook", {"tab": "people", "person": npc}))

func _on_scene(key: String) -> void:
	_serial += 1
	if _slip and is_instance_valid(_slip):
		_slip.dismiss()
	_slip = null
	if not enabled or key in QUIET:
		return
	var my := _serial
	await get_tree().create_timer(ARRIVE_DELAY).timeout
	var waited := 0.0
	for npc in FR.friends_at(key):
		# wait out the arrival's dialogue (and any modal) first
		while my == _serial and (VN.active or not get_tree().get_nodes_in_group("patina_modal").is_empty()) and waited < VN_WAIT_MAX:
			await get_tree().create_timer(0.25).timeout
			waited += 0.25
		if my != _serial or not enabled:
			return
		if not FR.can_chat(npc):
			continue
		var c := FR.chat(npc, key)
		if c.is_empty():
			continue
		await show_chat(c)
		if my != _serial:
			return

## Shows one chat slip and waits until it's gone (also used by the shot script).
func show_chat(c: Dictionary) -> void:
	shown.append(c)
	var s = ChatSlip.make(c)
	s.position = Vector2(24, 100)
	add_child(s)
	_slip = s
	await s.closed
	_slip = null
