extends RefCounted
## THE LARKSPUR SET PIECES (P8): three story acquisitions staged as real gameplay, each wrapped in VN
## setup / payoff labels, each marked on the map as a story event (GameState.add_venue_event +
## force_open, registered by story_director.sync_events() from beats.json "event" keys):
##   reyes   ch2_marisol_sale   estate, days 32-34   enc_reyes.gd   the Reyes house: find the creamer among
##           two green creamers (one a gift-shop decal copy), examine the tells, Marisol's family choice,
##           then haggle the basket at her table (P5's real estate haggle, family-piece floor).
##   stand   w6_vivian_june     antique, days 38-41  enc_stand.gd   June's real counter haggle (P6) for the
##           cake stand with Vivian Thorne bidding live beside you: stall and she raises.
##   teapot  w7_teapot_hunt     online, days 44-46   enc_teapot.gd  two "Larkspur teapot" listings on the real
##           Swapline app (P6): a crisp-photo reproduction and Doreen's blurry real one. Message, compare
##           tells, agree a price, drive out and inspect before paying. Benny can lend cash: a real debt that
##           comes due with the week-10 rent.
## On the last day of a window an unplayed beat comes to you in the morning ("last call"): go now, or take
## the short fallback (story `buy_piece`) and move on.
##   await SetPieces.run(host, beat, travel_minutes, morning)

const ENC := {
	"reyes": "res://scenes/hub/enc_reyes.gd",
	"stand": "res://scenes/hub/enc_stand.gd",
	"teapot": "res://scenes/hub/enc_teapot.gd",
}

## Runs the encounter named by beat.encounter on its own canvas layer over `host`. Returns where the
## player should go next: "" (stay at the hub) or a Router key.
static func run(host: Node, b: Dictionary, travel := 0, morning := false, opts := {}) -> String:
	var kind := str(b.get("encounter", ""))
	var script := str(b.get("script", ""))
	if not ENC.has(kind):
		await VN.play(script)
		return ""
	if morning:
		# the window closes today: offer the trip now, or the short fallback scene
		await VN.play(script, "last_call")
		if not GameState.flag("enc_go_" + kind):
			await VN.play(script, "fallback")
			GameState.refresh_story_flags()
			return ""
		travel = int(b.get("travel", travel))
	var layer := CanvasLayer.new()
	layer.layer = 30
	host.add_child(layer)
	var enc = load(ENC[kind]).new()
	enc.script_id = script
	enc.opts = opts
	layer.add_child(enc)
	var next: String = await enc.play(travel)
	if is_instance_valid(layer):
		layer.queue_free()
	GameState.refresh_story_flags()
	# the teapot hunt stays open while the window does: put the phone down and come back later
	if kind == "teapot" and str(GameState.flag("teapot_hunt_result")) == "none" and GameState.day < int(b.get("until", 0)):
		GameState.flags.erase("beat_" + str(b.id))
	return next

const LK := preload("res://autoload/larkspur.gd")
## Who each set piece's genuine Larkspur comes from (the registry holder while the encounter runs).
const STORY_FROM := {"larkspur_creamer": "reyes_family", "larkspur_cake_stand": "june", "larkspur_teapot": "swapline_seller", "larkspur_vase": "kessler_unit"}

## A story piece as a real item instance (ItemDB.roll_item with allow_story, so it's the catalogue's
## own piece with its rolled quality/condition), authentic unless told otherwise.
static func story_inst(id: String, source: String, seed: int, genuine := true) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = seed
	var inst: Dictionary = ItemDB.roll_item(source, r, {"ids": [id], "allow_story": true, "quality_bias": 0.25})
	if inst.is_empty() or str(inst.get("id", "")) != id:
		inst = ItemDB.make_instance(id, source, r, 0.25)
	if inst.is_empty():
		return {}
	inst["authentic"] = genuine
	# rw7: roll_item makes every Larkspur roll a later copy (with a copy's tell and an easier appraisal).
	# The story's own piece is the real one; its decoys are the encounter's own fakes with their own
	# tells, tuned as before (no later-copy bonus), so neither keeps the roll's copy flag.
	inst.erase("later_copy")
	inst["provenance"] = ""
	if genuine:
		# vouched for: it comes from whoever the registry says has it (the gate in larkspur.gd)
		LK.mark_from(inst, str(STORY_FROM.get(id, "")))
	inst["condition"] = clampi(int(inst.get("condition", 80)), 72 if genuine else 88, 96)
	inst["dirt"] = clampi(int(inst.get("dirt", 20)), 8, 40)
	inst["source"] = source
	inst["story"] = genuine
	return inst

## Pays and files a bought piece (inst.paid / inst.source, ledger via spend, acquired_log via add_item).
static func buy(inst: Dictionary, price: int, source: String, reason: String) -> bool:
	if price > 0 and not GameState.spend(price, reason):
		return false
	inst["paid"] = price
	inst["source"] = source
	inst.erase("ask_price")
	GameState.add_item(inst)
	ItemDB.record_price(str(inst.id), price, source)
	GameState.refresh_story_flags()
	return true

## Draws a little cast medallion (the head of a portrait, clipped to a circle) into `c`.
static func medallion(id: String, expr: String, size := 84.0) -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(size, size)
	holder.size = Vector2(size, size)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	holder.draw.connect(func():
		holder.draw_circle(Vector2(size, size) * 0.5, size * 0.5, Color.WHITE))
	var tr := TextureRect.new()
	tr.name = "face"
	var path := "res://art/characters/%s/%s.svg" % [id, expr]
	if not ResourceLoader.exists(path):
		path = "res://art/characters/%s/neutral.svg" % id
	if ResourceLoader.exists(path):
		tr.texture = load(path)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	# portraits are 600x900 bust-ups: the face sits in the top third
	tr.size = Vector2(size * 2.4, size * 3.6)
	tr.position = Vector2(-size * 0.7, -size * 0.42)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(tr)
	return holder

static func set_medallion_expr(m: Control, id: String, expr: String) -> void:
	var tr: TextureRect = m.get_node_or_null("face")
	var path := "res://art/characters/%s/%s.svg" % [id, expr]
	if tr and ResourceLoader.exists(path):
		tr.texture = load(path)
