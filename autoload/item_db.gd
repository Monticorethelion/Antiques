extends Node
## Item catalogue. API contract in DESIGN.md §2.2. Owner: P3. (Stub by lead — P3 replaces.)

var defs: Dictionary = {}

func _ready() -> void:
	if FileAccess.file_exists("res://data/items.json"):
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/items.json"))
		if typeof(d) == TYPE_DICTIONARY:
			defs = d.get("items", d)

func get_def(id: String) -> Dictionary:
	return defs.get(id, {})

func all_ids() -> Array:
	return defs.keys()

func make_instance(id: String, source: String, rng: RandomNumberGenerator, quality_bias: float = 0.0) -> Dictionary:
	var def := get_def(id)
	if def.is_empty():
		return {}
	return {"uid": GameState.next_uid(), "id": id, "quality": clampf(rng.randf() + quality_bias, 0, 1),
		"condition": rng.randi_range(30, 100), "dirt": rng.randi_range(0, 80), "authentic": true,
		"appraised": false, "est_low": 0, "est_high": 0, "provenance": "", "source": source, "paid": 0, "ask_price": 0}

func roll_item(source: String, rng: RandomNumberGenerator, filters: Dictionary = {}) -> Dictionary:
	var ids := all_ids()
	if ids.is_empty():
		return {}
	return make_instance(ids[rng.randi() % ids.size()], source, rng)

func market_value(inst: Dictionary) -> int:
	var def := get_def(inst.get("id", ""))
	return int(def.get("base_value", 10))

func set_bonus(set_id: String, owned_uids: Array) -> float:
	return 1.0

func art(id: String) -> Texture2D:
	var p := "res://art/items/%s.svg" % id
	if ResourceLoader.exists(p):
		return load(p)
	return null
