extends Node
## Global game state. API contract in DESIGN.md §2.1. Owner: P8 (initial version by lead).

signal money_changed(v: int)
signal time_changed(day: int, minute: int)
signal inventory_changed()
signal day_started(day: int)
signal job_finished(job: Dictionary)

const DAY_START := 480   # 08:00
const DAY_END := 1260    # 21:00
const SAVE_PATH := "user://save_%d.json"

var player_name: String = "Sam"
var money: int = 400
var day: int = 1
var minute: int = DAY_START
var reputation: int = 10
var inventory: Array = []          # Array[Dictionary] item instances
var booth: Array = []              # slot -> uid or ""
var booth_size: int = 8
var flags: Dictionary = {}
var relationships: Dictionary = {}
var customers: Dictionary = {}
var perks: Array = []
var decor: Dictionary = {}
var notebook: Dictionary = {}
var workshop_jobs: Array = []
var listings: Array = []           # Swapline listings {uid, price, listed_at}
var ledger: Array = []             # {day, amount, reason}
var rng := RandomNumberGenerator.new()
var _uid_counter: int = 0

func _ready() -> void:
	new_game()

func new_game() -> void:
	player_name = "Sam"
	money = 400
	day = 1
	minute = DAY_START
	reputation = 10
	inventory = []
	booth_size = 8
	booth = []
	booth.resize(booth_size)
	booth.fill("")
	flags = {}
	relationships = {}
	customers = {}
	perks = []
	decor = {}
	notebook = {}
	workshop_jobs = []
	listings = []
	ledger = []
	_uid_counter = 0
	rng.seed = 1337

func next_uid() -> String:
	_uid_counter += 1
	return "i_%06d" % _uid_counter

# --- money -------------------------------------------------------------
func add_money(d: int, reason: String = "") -> void:
	money += d
	ledger.append({"day": day, "amount": d, "reason": reason})
	money_changed.emit(money)

func spend(cost: int, reason: String = "") -> bool:
	if cost > money:
		return false
	add_money(-cost, reason)
	return true

# --- time --------------------------------------------------------------
func abs_minute() -> int:
	return day * 1440 + minute

func time_string() -> String:
	var h := minute / 60
	var m := minute % 60
	var ampm := "AM" if h < 12 else "PM"
	var h12 := h % 12
	if h12 == 0:
		h12 = 12
	return "%d:%02d %s" % [h12, m, ampm]

func minutes_left_today() -> int:
	return max(0, DAY_END - minute)

func advance_time(minutes: int) -> void:
	minute += minutes
	_check_jobs()
	time_changed.emit(day, minute)

func end_day() -> void:
	day += 1
	minute = DAY_START
	_check_jobs()
	day_started.emit(day)
	time_changed.emit(day, minute)

func week() -> int:
	return (day - 1) / 7 + 1

func _check_jobs() -> void:
	var now := abs_minute()
	var still: Array = []
	for j in workshop_jobs:
		if j.get("done_at_abs_minute", 0) <= now:
			job_finished.emit(j)
		else:
			still.append(j)
	workshop_jobs = still

# --- inventory ---------------------------------------------------------
func add_item(inst: Dictionary) -> void:
	if not inst.has("uid") or inst.uid == "":
		inst.uid = next_uid()
	inventory.append(inst)
	inventory_changed.emit()

func remove_item(uid: String) -> void:
	for i in inventory.size():
		if inventory[i].get("uid", "") == uid:
			inventory.remove_at(i)
			break
	for s in booth.size():
		if booth[s] == uid:
			booth[s] = ""
	inventory_changed.emit()

func get_item(uid: String) -> Dictionary:
	for it in inventory:
		if it.get("uid", "") == uid:
			return it
	return {}

# --- flags & relationships -------------------------------------------
func set_flag(k: String, v: Variant = true) -> void:
	flags[k] = v

func flag(k: String) -> Variant:
	return flags.get(k, null)

func add_rel(npc: String, d: int) -> void:
	relationships[npc] = int(relationships.get(npc, 0)) + d

func has_perk(p: String) -> bool:
	return perks.has(p)

# --- save/load ---------------------------------------------------------
func _to_dict() -> Dictionary:
	return {
		"v": 1, "player_name": player_name, "money": money, "day": day, "minute": minute,
		"reputation": reputation, "inventory": inventory, "booth": booth, "booth_size": booth_size,
		"flags": flags, "relationships": relationships, "customers": customers, "perks": perks,
		"decor": decor, "notebook": notebook, "workshop_jobs": workshop_jobs, "listings": listings,
		"ledger": ledger, "uid": _uid_counter, "seed": rng.seed, "rng_state": rng.state,
	}

func save_game(slot: int = 0) -> void:
	var f := FileAccess.open(SAVE_PATH % slot, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_to_dict()))

func has_save(slot: int = 0) -> bool:
	return FileAccess.file_exists(SAVE_PATH % slot)

func load_game(slot: int = 0) -> bool:
	if not has_save(slot):
		return false
	var f := FileAccess.open(SAVE_PATH % slot, FileAccess.READ)
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY:
		return false
	player_name = d.get("player_name", "Sam")
	money = int(d.money); day = int(d.day); minute = int(d.minute)
	reputation = int(d.reputation)
	inventory = d.inventory; booth = d.booth; booth_size = int(d.booth_size)
	flags = d.flags; relationships = d.relationships; customers = d.customers
	perks = d.perks; decor = d.decor; notebook = d.notebook
	workshop_jobs = d.workshop_jobs; listings = d.get("listings", []); ledger = d.get("ledger", [])
	_uid_counter = int(d.uid)
	rng.seed = int(d.get("seed", 1337)); rng.state = int(d.get("rng_state", 0))
	money_changed.emit(money)
	inventory_changed.emit()
	return true

# --- dev presets (used by screenshot scripts) --------------------------
func load_preset(name: String) -> void:
	new_game()
	match name:
		"new":
			pass
		"midgame", "rich":
			day = 18
			minute = 600
			money = 1850 if name == "midgame" else 25000
			reputation = 45 if name == "midgame" else 90
			set_flag("intro_done")
			set_flag("met_dot"); set_flag("met_benny"); set_flag("met_vivian")
			relationships = {"dot": 6, "benny": 4, "vivian": -2, "gus": 2, "marisol": 3, "ike": 3, "june": 1}
			# Give a spread of items if ItemDB has data.
			var ids: Array = ItemDB.all_ids()
			var r := RandomNumberGenerator.new()
			r.seed = 42
			var srcs := ["thrift", "antique", "estate", "online", "auction"]
			for i in min(14, ids.size()):
				var inst: Dictionary = ItemDB.make_instance(ids[(i * 7) % ids.size()], srcs[i % 5], r)
				if inst.is_empty():
					continue
				add_item(inst)
				if i < 6:
					booth[i] = inst.uid
					inst.ask_price = max(5, ItemDB.market_value(inst))
		_:
			push_warning("unknown preset " + name)
	money_changed.emit(money)
	inventory_changed.emit()
