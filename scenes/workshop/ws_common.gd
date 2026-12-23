extends RefCounted
## Workshop (P4) shared rules & helpers. Static only:  const WS := preload("res://scenes/workshop/ws_common.gd")
##
## Owned GameState data:
##   GameState.flags["ws_tools"]       = {loupe:0..3, blacklight:0..1, books:0..3, cleaning:0..3, repair:0..3}
##   GameState.flags["ws_bench_slots"] = 2..4
##   GameState.flags["ws_bench_log"]   = [{uid, kind, done_at_abs_minute}]  jobs we put on the bench, so jobs
##                                       that finished while the player was elsewhere can be announced.
##   GameState.workshop_jobs           += {uid, kind, done_at_abs_minute, started_at, minutes, name}
##   (which repairs you can do, and how well: ws_fix.gd)
## Item instance extras written here: repaired:bool, repair_quality:float, cleaned:bool, tells_found:[String]

const MATERIALS := {
	"ceramic": {"name": "Ceramic & glass", "repair": "glue"},
	"wood": {"name": "Wood", "repair": "fill"},
	"metal": {"name": "Metal", "repair": "polish"},
	"painted": {"name": "Painted metal", "repair": "polish"},
	"paper": {"name": "Paper & canvas", "repair": "mend"},
	"textile": {"name": "Fabric & beads", "repair": "stitch"},
}

const REPAIRS := {
	"iron": {"title": "Iron on a patch", "verb": "Patch", "blurb": "Drag the patch over the split. Then hold the iron on it, and lift when the heat is in the green."},
	"wax": {"title": "Wax the gouges", "verb": "Wax", "blurb": "Rub the wax stick back and forth over each gouge until it's full. Off the gouge it only smears."},
	"rub": {"title": "Wipe it over", "verb": "Wipe", "blurb": "Wipe the whole piece before the cloth runs dry. Don't go over the same place twice."},
	"tissue": {"title": "Mend with tissue", "verb": "Mend", "blurb": "Lay each strip of tissue along the tear. Brush paste down the middle. Then press it flat."},
	"epoxy": {"title": "Epoxy & touch-in", "verb": "Epoxy", "blurb": "Fit each piece true. Wipe the squeeze-out before it sets. Then paint along the seam."},
	"glue": {"title": "Glue the break", "verb": "Glue", "blurb": "Fit each broken piece back into the gap. Your hand wobbles a little: let go when it sits true."},
	"fill": {"title": "Fill & sand", "verb": "Fill & sand", "blurb": "Pack the gouges with filler, then sand it flush along the grain."},
	"polish": {"title": "Polish & burnish", "verb": "Polish", "blurb": "Rub slow, even circles over the dark tarnish until the metal shines through. Too fast leaves swirl marks."},
	"mend": {"title": "Mend the tear", "verb": "Mend", "blurb": "Lay archival tape along the tear to close it. Stay on the line."},
	"stitch": {"title": "Stitch the seam", "verb": "Stitch", "blurb": "Follow the needle's rhythm: tap each stitch hole as the ring closes on it."},
	"restring": {"title": "Re-string & knot", "verb": "Re-string", "blurb": "Thread each loose bead back onto the silk, in order. Then hold to pull the knot behind it and let go when the tension sits in the green."},
}

## Cleaners. eff: max fraction of grime it can lift on each material (0 = useless), dmg: condition damage
## per full pass on that material. lvl: cleaning-kit level needed.
const CLEANERS := [
	{"id": "brush", "name": "Soft brush", "lvl": 0, "col": "#a8754f",
		"desc": "Safe on anything. Lifts dust, not grime.",
		"eff": {"ceramic": 0.5, "wood": 0.55, "metal": 0.45, "painted": 0.5, "paper": 0.6, "textile": 0.55}, "dmg": {}},
	{"id": "soap", "name": "Soapy water", "lvl": 0, "col": "#5a9aa0",
		"desc": "For glaze, glass & painted tin. Not paper or wood.",
		"eff": {"ceramic": 1.0, "wood": 0.6, "metal": 0.7, "painted": 1.0, "paper": 0.3, "textile": 0.75},
		"dmg": {"wood": 10.0, "paper": 26.0}},
	{"id": "polish", "name": "Metal polish", "lvl": 0, "col": "#c9a24a",
		"desc": "Bare metal shines. Strips gilt, paint & print.",
		"eff": {"ceramic": 0.6, "wood": 0.4, "metal": 1.0, "painted": 0.8, "paper": 0.2, "textile": 0.2},
		"dmg": {"painted": 18.0, "paper": 20.0, "textile": 12.0, "wood": 8.0, "gilt": 22.0}},
	{"id": "woodsoap", "name": "Wood soap & wax", "lvl": 1, "col": "#8a5a3b",
		"desc": "Oil soap and wax, made for finished wood.",
		"eff": {"ceramic": 0.45, "wood": 1.0, "metal": 0.45, "painted": 0.5, "paper": 0.2, "textile": 0.35},
		"dmg": {"paper": 14.0, "textile": 6.0}},
	{"id": "sponge", "name": "Crumb sponge", "lvl": 1, "col": "#d9a35a",
		"desc": "Dry sponge. Lifts grime off paper & canvas.",
		"eff": {"ceramic": 0.5, "wood": 0.5, "metal": 0.4, "painted": 0.5, "paper": 1.0, "textile": 0.65}, "dmg": {}},
	{"id": "steam", "name": "Fabric steamer", "lvl": 2, "col": "#8fa58a",
		"desc": "For fabric. Lifts veneer, cockles paper.",
		"eff": {"ceramic": 0.6, "wood": 0.4, "metal": 0.5, "painted": 0.55, "paper": 0.2, "textile": 1.0},
		"dmg": {"wood": 12.0, "paper": 18.0}},
]

## Tool upgrade definitions. cost[i] = price of going from level i to level i+1.
const TOOLS := [
	{"key": "loupe", "name": "Loupe", "max": 3, "cost": [140, 320, 700],
		"levels": ["Dot's old 3x loupe", "10x jeweller's loupe", "Lit 15x loupe", "20x triplet with LED ring"],
		"does": "Bigger, sharper lens: tells pop out faster and fakes are harder to miss."},
	{"key": "blacklight", "name": "Blacklight", "max": 1, "cost": [260],
		"levels": ["None", "UV torch"],
		"does": "Modern glue, repaint and new resin glow under UV. Unlocks UV checks when appraising."},
	{"key": "books", "name": "Reference shelf", "max": 3, "cost": [90, 240, 520],
		"levels": ["None", "Collector's price guide", "Makers' marks encyclopaedia", "Rosalind's annotated set"],
		"does": "Cross-check what you found. Narrows estimates and catches more fakes."},
	{"key": "cleaning", "name": "Cleaning kit", "max": 3, "cost": [80, 210, 460],
		"levels": ["Brush, soap & polish", "+ Wood soap & crumb sponge", "+ Fabric steamer", "Conservator's kit"],
		"does": "New cleaners for wood, paper and fabric; the top kit cleans faster and gentler."},
	{"key": "repair", "name": "Repair kit", "max": 3, "cost": [110, 240, 440],
		"levels": ["Starter repair kit", "Good clamps & a steady lamp", "Conservation-grade kit", "Restorer's bench"],
		"next": ["Steadier hands. Better fixes reach 87.", "Better fixes reach 90. One do-over on each.", "A finishing pass that hides the mend: up to 94."],
		"does": "Steadies your hand and raises how good a better fix can get. Shorter cure times too."},
]
const BENCH_COST := [0, 0, 420, 950]   # cost to unlock slot index (3rd slot, 4th slot)
const BENCH_MAX := 4

# --------------------------------------------------------------------------------------------
# Tools & slots
# --------------------------------------------------------------------------------------------
static func tools() -> Dictionary:
	load("res://scenes/workshop/ws_fix.gd").owned()   # before any kit level changes: an old save's kit counts as owning them
	var t = GameState.flags.get("ws_tools", null)
	if typeof(t) != TYPE_DICTIONARY:
		t = {}
	for k in ["loupe", "blacklight", "books", "cleaning", "repair"]:
		if not t.has(k):
			t[k] = 0
		t[k] = int(t[k])
	GameState.flags["ws_tools"] = t
	return t

static func tool_level(k: String) -> int:
	return int(tools().get(k, 0))

static func set_tool_level(k: String, v: int) -> void:
	var t := tools()
	t[k] = v
	GameState.flags["ws_tools"] = t

static func bench_slots() -> int:
	return clampi(int(GameState.flags.get("ws_bench_slots", 2)), 2, BENCH_MAX)

static func tool_def(k: String) -> Dictionary:
	for d in TOOLS:
		if d.key == k:
			return d
	return {}

# --------------------------------------------------------------------------------------------
# Materials
# --------------------------------------------------------------------------------------------
static func material(inst: Dictionary) -> String:
	var id := str(inst.get("id", ""))
	var def := ItemDB.get_def(id)
	var cat := str(def.get("category", ""))
	var sub := str(def.get("subcategory", ""))
	if str(def.get("material", "")) != "":
		return str(def.material)
	match id:
		"bronze_heron", "rooster_weathervane", "pocket_watch", "brass_compass":
			return "metal"
		"bakelite_bangles", "odette_powder_jar", "odette_atomiser", "stained_glass_panel", "ceramic_poodle":
			return "ceramic"
		"music_box", "duck_decoy", "ridgeway_spirit_level", "ridgeway_jack_plane", "odette_hairbrush":
			return "wood"
		"marguerite_necklace", "beaded_evening_bag", "teddy_bear", "needlework_sampler", "club_armchair":
			return "textile"
		"paint_by_number", "river_landscape", "oval_portrait":
			return "paper"
		"enamel_coffee_pot", "dairy_enamel_sign", "crestline_oil_sign", "cobbler_boot_sign", "railway_lantern":
			return "painted"
	if sub in ["tin toy", "wind-up toy", "canister"]:
		return "painted"
	match cat:
		"glass_ceramics", "trinkets":
			return "ceramic"
		"furniture":
			return "wood"
		"books_paper":
			return "paper"
		"clothing":
			return "textile"
		"art":
			return "wood"
	return "metal"

static func material_name(inst: Dictionary) -> String:
	return str(MATERIALS.get(material(inst), {}).get("name", "Mixed"))

## Gilt / gold decoration that abrasives would strip.
static func is_gilt(inst: Dictionary) -> bool:
	var def := ItemDB.get_def(str(inst.get("id", "")))
	var txt := (str(def.get("name", "")) + " " + " ".join(PackedStringArray(def.get("tells", [])))).to_lower()
	return "gilt" in txt or "gold" in txt or "lustre" in txt

static func repair_kind(inst: Dictionary) -> String:
	if is_beads(inst):
		return "restring"
	return str(MATERIALS.get(material(inst), {}).get("repair", "glue"))

static func is_beads(inst: Dictionary) -> bool:
	# the charm bracelet is a silver chain, not a strand of beads (tracker #22): it polishes like metal
	return str(inst.get("id", "")) in ["marguerite_necklace", "beaded_evening_bag"]

static func cleaners_available() -> Array:
	var lvl := tool_level("cleaning")
	var out: Array = []
	for c in CLEANERS:
		if int(c.lvl) <= lvl:
			out.append(c)
	return out

static func cleaner_eff(c: Dictionary, inst: Dictionary) -> float:
	return float(c.eff.get(material(inst), 0.5))

static func cleaner_dmg(c: Dictionary, inst: Dictionary) -> float:
	var d := float(c.dmg.get(material(inst), 0.0))
	if is_gilt(inst) and c.dmg.has("gilt"):
		d = maxf(d, float(c.dmg.gilt))
	return d

## "best" | "ok" | "weak" | "harmful" — how a cleaner suits this piece (for the hint chips).
static func cleaner_fit(c: Dictionary, inst: Dictionary) -> String:
	if cleaner_dmg(c, inst) > 0.0:
		return "harmful"
	var e := cleaner_eff(c, inst)
	if e >= 0.95:
		return "best"
	if e >= 0.6:
		return "ok"
	return "weak"

# --------------------------------------------------------------------------------------------
# Bench / jobs
# --------------------------------------------------------------------------------------------
static func job_for(uid: String) -> Dictionary:
	for j in GameState.workshop_jobs:
		if str(j.get("uid", "")) == uid:
			return j
	return {}

static func on_bench(uid: String) -> bool:
	return GameState.is_on_bench(uid)

static func jobs() -> Array:
	var out: Array = []
	for j in GameState.workshop_jobs:
		if not GameState.get_item(str(j.get("uid", ""))).is_empty():
			out.append(j)
	return out

static func free_slots() -> int:
	return bench_slots() - jobs().size()

static func remaining(job: Dictionary) -> int:
	return maxi(0, int(job.get("done_at_abs_minute", 0)) - GameState.abs_minute())

static func progress(job: Dictionary) -> float:
	var total := float(job.get("minutes", 0))
	if total <= 0.0:
		return 1.0
	return clampf(1.0 - float(remaining(job)) / total, 0.0, 1.0)

## Repairs with nothing to dry or cure (sewing, restringing) skip the bench entirely.
const INSTANT_METHODS := ["stitch", "restring"]

static func repair_is_instant(r: Dictionary) -> bool:
	return not bool(r.get("pro", false)) and INSTANT_METHODS.has(str(r.get("method", "")))

## One line for the item panel: how long cleaning / repairing this piece will sit on the bench (#31).
static func time_hint(inst: Dictionary) -> String:
	var bits := PackedStringArray()
	if int(inst.get("dirt", 0)) > 3:
		bits.append("clean %s" % ItemDB.duration_label(bench_minutes(inst, "clean")))
	if int(inst.get("condition", 100)) < 95:
		var F = load("res://scenes/workshop/ws_fix.gd")
		var ways := PackedStringArray()
		for id in [F.quick_for(inst), F.better_for(inst)]:
			if not F.owns(id) or F.blocked(inst, id) != "":
				continue
			var m: int = F.bench_minutes(inst, id)
			var w := "no wait" if m <= 0 else ItemDB.duration_label(m)
			if not ways.has(w):
				ways.append(w)
		if not ways.is_empty():
			bits.append("repair " + " or ".join(ways))
	if bits.is_empty():
		return ""
	return "Bench time: " + " · ".join(bits)

## Bench time for a job, after repair-kit & perk modifiers.
static func bench_minutes(inst: Dictionary, kind: String) -> int:
	var m := float(ItemDB.workshop_minutes(inst, kind))
	if kind == "repair":
		m *= 1.0 - 0.1 * tool_level("repair")
		m *= clampf(1.0 - GameState.bonus("repair_ease"), 0.5, 1.0)
	elif kind == "clean":
		m *= 1.0 - 0.1 * tool_level("cleaning")
		if GameState.has_perk("elbow_grease"):
			m *= 0.75
		m *= clampf(1.0 - GameState.bonus("clean_speed"), 0.5, 1.0)
	# nothing cures or dries in a quarter hour: a floor per kind keeps the bench a real decision
	var floor_m := {"clean": 30.0, "repair": 60.0, "restore": 120.0}.get(kind, 15.0) as float
	if kind == "repair" and tool_level("repair") >= 2:
		floor_m = 45.0
	return int(maxf(floor_m, round(m / 15.0) * 15.0))

static func add_job(inst: Dictionary, kind: String, minutes: int) -> Dictionary:
	var now := GameState.abs_minute()
	var job := {"uid": str(inst.uid), "kind": kind, "done_at_abs_minute": now + minutes,
		"started_at": now, "minutes": minutes, "name": ItemDB.display_name(inst)}
	GameState.workshop_jobs.append(job)
	var log: Array = GameState.flags.get("ws_bench_log", [])
	log.append({"uid": job.uid, "kind": kind, "done_at_abs_minute": job.done_at_abs_minute, "name": job.name})
	GameState.flags["ws_bench_log"] = log
	return job

## Jobs from our log that are no longer on the bench (finished while away). Clears them from the log.
static func pop_finished_log() -> Array:
	var log: Array = GameState.flags.get("ws_bench_log", [])
	var done: Array = []
	var keep: Array = []
	for e in log:
		if on_bench(str(e.get("uid", ""))):
			keep.append(e)
		else:
			done.append(e)
	GameState.flags["ws_bench_log"] = keep
	return done

static func forget_log(uid: String) -> void:
	var log: Array = GameState.flags.get("ws_bench_log", [])
	var keep: Array = []
	for e in log:
		if str(e.get("uid", "")) != uid:
			keep.append(e)
	GameState.flags["ws_bench_log"] = keep

static func kind_label(kind: String) -> String:
	return {"clean": "Drying", "repair": "Curing", "restore": "Restoring", "masterwork": "Restoring"}.get(kind, "On the bench")

static func ready_label(job: Dictionary) -> String:
	var rem := remaining(job)
	if rem <= 0:
		return "Ready"
	var done := int(job.get("done_at_abs_minute", 0))
	var d := done / 1440
	var m := done % 1440
	if d == GameState.day:
		return "Ready %s" % Palette.time_str(m)
	if d == GameState.day + 1:
		return "Ready tomorrow"
	return "Ready " + str(Palette.weekday_short(d))

# --------------------------------------------------------------------------------------------
# Value presentation (never leaks authenticity: only ratios of market_value are shown when unappraised)
# --------------------------------------------------------------------------------------------
static func shown_value(inst: Dictionary) -> String:
	if bool(inst.get("appraised", false)):
		return "%s–%s" % [Palette.money_str(int(inst.est_low)), Palette.money_str(int(inst.est_high))]
	return "?"

## After a clean/repair: rescale an existing estimate by how much the true value moved.
static func rescale_estimate(inst: Dictionary, before_mv: int) -> void:
	if not bool(inst.get("appraised", false)) or before_mv <= 0:
		return
	var r := float(ItemDB.market_value(inst)) / float(before_mv)
	inst["est_low"] = maxi(1, _nice(float(inst.est_low) * r))
	inst["est_high"] = maxi(int(inst.est_low) + 1, _nice(float(inst.est_high) * r))

## Dot's eyeball value for an unappraised piece: what a genuine, middling example of this kind fetches in
## this condition and cleanliness. Catalogue-level, so it never leaks authenticity or hidden quality.
static func eyeball_value(inst: Dictionary) -> int:
	var def := ItemDB.get_def(str(inst.get("id", "")))
	var v := float(def.get("base_value", 0))
	v *= ItemDB.condition_factor(float(inst.get("condition", 100)))
	v *= ItemDB.dirt_factor(float(inst.get("dirt", 0)))
	if GameState.has_perk("spec_" + str(def.get("category", ""))):
		v *= 1.10
	return maxi(1, _nice(v))

static func _nice(v: float) -> int:
	if v < 20.0:
		return int(round(v))
	if v < 200.0:
		return int(round(v / 5.0) * 5.0)
	return int(round(v / 10.0) * 10.0)

static func pct_change(before: int, after: int) -> int:
	if before <= 0:
		return 0
	return int(round((float(after) / float(before) - 1.0) * 100.0))

# --------------------------------------------------------------------------------------------
# Item silhouette sampling (for hotspots, cracks, tarnish spots) in normalised art UV space
# --------------------------------------------------------------------------------------------
static func alpha_image(id: String) -> Image:
	var t := ItemDB.thumb(id, 128)
	if t == null:
		return null
	var img := t.get_image()
	if img == null:
		return null
	if img.is_compressed():
		img = img.duplicate()
		img.decompress()
	return img

static func alpha_at(img: Image, uv: Vector2) -> float:
	if img == null:
		return 1.0 if uv.distance_to(Vector2(0.5, 0.55)) < 0.3 else 0.0
	var p := Vector2i(clampi(int(uv.x * img.get_width()), 0, img.get_width() - 1), clampi(int(uv.y * img.get_height()), 0, img.get_height() - 1))
	return img.get_pixelv(p).a

## Point well inside the silhouette (alpha at the point and around it).
static func inside(img: Image, uv: Vector2, margin := 0.035) -> bool:
	if alpha_at(img, uv) < 0.9:
		return false
	for a in 8:
		var d := Vector2.from_angle(a * TAU / 8.0) * margin
		if alpha_at(img, uv + d) < 0.5:
			return false
	return true

## n points inside the silhouette, spread apart (min distance `spread`).
static func scatter(img: Image, rng: RandomNumberGenerator, n: int, spread := 0.16, margin := 0.04) -> Array:
	var out: Array = []
	var tries := 0
	var sp := spread
	while out.size() < n and tries < 2500:
		tries += 1
		if tries % 500 == 0:
			sp *= 0.75
		var p := Vector2(rng.randf_range(0.12, 0.88), rng.randf_range(0.12, 0.88))
		if not inside(img, p, margin):
			continue
		var ok := true
		for q in out:
			if q.distance_to(p) < sp:
				ok = false
				break
		if ok:
			out.append(p)
	while out.size() < n:
		out.append(Vector2(0.5 + rng.randf_range(-0.15, 0.15), 0.55 + rng.randf_range(-0.15, 0.15)))
	return out

## Bounding box of the opaque art in UV.
static func bounds(img: Image) -> Rect2:
	if img == null:
		return Rect2(0.2, 0.2, 0.6, 0.6)
	var w := img.get_width()
	var h := img.get_height()
	var mn := Vector2(1, 1)
	var mx := Vector2(0, 0)
	for y in range(0, h, 2):
		for x in range(0, w, 2):
			if img.get_pixel(x, y).a > 0.6:
				mn = Vector2(minf(mn.x, float(x) / w), minf(mn.y, float(y) / h))
				mx = Vector2(maxf(mx.x, float(x) / w), maxf(mx.y, float(y) / h))
	if mx.x <= mn.x:
		return Rect2(0.2, 0.2, 0.6, 0.6)
	return Rect2(mn, mx - mn)

static func rng_for(inst: Dictionary, salt: String) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash(str(inst.get("uid", "")) + salt)
	return r

# --------------------------------------------------------------------------------------------
# Tells (appraisal hotspots)
# --------------------------------------------------------------------------------------------
static func is_repro_tell(t: String) -> bool:
	var l := t.to_lower()
	return "repro" in l or "fake" in l or ("copies" in l) or ("copy" in l) or "modern" in l

static func genuine_tells(inst: Dictionary) -> Array:
	var out: Array = []
	for t in ItemDB.get_def(str(inst.get("id", ""))).get("tells", []):
		if not is_repro_tell(str(t)):
			out.append(str(t))
	return out

static func repro_tell(inst: Dictionary) -> String:
	for t in ItemDB.get_def(str(inst.get("id", ""))).get("tells", []):
		if is_repro_tell(str(t)):
			return str(t)
	return ""

## Item art at a fixed on-screen size with its condition look (ItemDB.make_art keeps a 128 min size).
static func art_rect(inst: Dictionary, px: float, tex_px: int = 128) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = ItemDB.thumb(str(inst.get("id", "")), tex_px) if tex_px <= 256 else ItemDB.art(str(inst.get("id", "")))
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = Vector2(px, px)
	tr.size = Vector2(px, px)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ItemDB.apply_look(tr, inst)
	return tr

## Shorten text to fit a width, with an ellipsis.
static func fit(txt: String, font: Font, fs: int, w: float) -> String:
	if font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= w:
		return txt
	var t := txt
	while t.length() > 1 and font.get_string_size(t + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
		t = t.substr(0, t.length() - 1)
	return t.strip_edges() + "…"

# --------------------------------------------------------------------------------------------
# Toasts: one at a time from the workshop (a new one replaces older workshop toasts, so they never
# stack three deep over the item panel).
# --------------------------------------------------------------------------------------------
static func clear_toasts() -> void:
	Toast.clear_key("ws", true)

static func toast(msg: String, kind := "info", icon := "", secs := 2.8) -> void:
	clear_toasts()
	if not (Engine.get_main_loop() as SceneTree).get_nodes_in_group("patina_modal").is_empty():
		# a card or minigame is closing: wait for it, then show the news over the pegboard (the shared
		# low stack would sit right on top of the tray's item cards)
		_toast_after_modal(msg, kind, icon, secs)
		return
	_ws_toast(msg, kind, icon, secs)

static func _toast_after_modal(msg: String, kind: String, icon: String, secs: float) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i in 30:
		await tree.create_timer(0.1).timeout
		if tree.get_nodes_in_group("patina_modal").is_empty():
			break
	if not tree.get_nodes_in_group("patina_modal").is_empty():
		Toast.show_toast(msg, kind, icon, secs, "ws")
		return
	if tree.current_scene == null or not str(tree.current_scene.scene_file_path).contains("workshop"):
		return
	_ws_toast(msg, kind, icon, secs)

static func _ws_toast(msg: String, kind: String, icon: String, secs: float) -> void:
	# Workshop toasts sit top-centre over the pegboard, between the bench column and the item panel,
	# so they never cover the item's name or the panel's title (the shared stack is top-right).
	var t := Toast.new()
	t.message = msg
	t.kind = kind
	t.icon = icon
	t.duration = secs
	t.key = "ws"
	_ws_toast_host().add_child(t)
	t.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	t.pivot_offset = Vector2(t.custom_minimum_size.x * 0.5, t.custom_minimum_size.y * 0.5)

static func _ws_toast_host() -> VBoxContainer:
	var tree := Engine.get_main_loop() as SceneTree
	var layer: CanvasLayer = tree.root.get_node_or_null("WSToasts")
	if layer == null:
		layer = CanvasLayer.new()
		layer.name = "WSToasts"
		layer.layer = 85
		layer.process_mode = Node.PROCESS_MODE_ALWAYS
		var box := VBoxContainer.new()
		box.name = "Stack"
		box.position = Vector2(272, 92)
		box.size = Vector2(690, 10)
		box.alignment = BoxContainer.ALIGNMENT_BEGIN
		box.add_theme_constant_override("separation", 8)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(box)
		tree.root.add_child(layer)
	return layer.get_node("Stack")

# --------------------------------------------------------------------------------------------
# Words: one scale everywhere in the workshop (tray badges, detail panel, result card, valuation)
# --------------------------------------------------------------------------------------------
static func cond_word(c: float) -> String:
	var w := ItemDB.condition_label({"condition": int(round(c))})
	return "Fine" if w == "Excellent" else w

static func dirt_word(d: float) -> String:
	return ItemDB.dirt_label({"dirt": int(round(d))})

## A StatBar that uses ItemDB's condition / grime words (the same ones as the tray badges).
class WSStat extends StatBar:
	func word() -> String:
		if invert_good:
			return ItemDB.dirt_label({"dirt": int(round(value))})
		var w := ItemDB.condition_label({"condition": int(round(value))})
		return "Fine" if w == "Excellent" else w

static func stat(cap: String, v: float, invert := false) -> StatBar:
	var b := WSStat.new()
	b.caption = cap
	b.value = v
	b.bar_color = Palette.SAGE
	b.invert_good = invert
	return b

# --------------------------------------------------------------------------------------------
# Portrait bust (head & shoulders crop of a cast portrait in a brass frame)
# --------------------------------------------------------------------------------------------
class Bust extends Control:
	var cid := "dot"
	var expr := "neutral"
	var tex: Texture2D
	var region := Rect2(130, 110, 340, 340)
	var bg := Color("#d9cbe0")
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		Palette.draw_round_rect(self, Rect2(Vector2(2, 4), size), 12, Color(0, 0, 0, 0.25))
		Palette.draw_round_rect(self, r, 12, bg)
		Palette.draw_glow(self, Vector2(size.x * 0.5, size.y * 0.45), size.x * 0.6, Color(1, 0.95, 0.8, 0.35), 5)
		if tex:
			var k := tex.get_width() / 600.0
			var src := Rect2(region.position * k, region.size * k)
			draw_texture_rect_region(tex, r.grow(-4), src)
		Palette.draw_round_rect(self, r, 12, Color(0, 0, 0, 0), Palette.BRASS_DARK, 3)
		Palette.draw_round_rect(self, r.grow(-3), 10, Color(0, 0, 0, 0), Color(Palette.BRASS_LIGHT, 0.6), 1)

static func portrait_bust(cid: String, expr: String, px: float) -> Control:
	var b := Bust.new()
	b.cid = cid
	b.custom_minimum_size = Vector2(px, px)
	b.size = Vector2(px, px)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.bg = Palette.cast_color(cid).lightened(0.62)
	var head = _cast_head(cid)
	if head is Array and head.size() == 4:
		var hb := Rect2(head[0], head[1], head[2], head[3])
		b.region = Rect2(hb.position - Vector2(30, 10), hb.size + Vector2(60, 60))
	set_bust_expr(b, expr)
	return b

static func set_bust_expr(b: Control, expr: String) -> void:
	if b == null:
		return
	var p := "res://art/characters/%s/%s.svg" % [b.cid, expr]
	if not ResourceLoader.exists(p):
		p = "res://art/characters/%s/neutral.svg" % b.cid
	if ResourceLoader.exists(p):
		b.tex = load(p)
	b.expr = expr
	b.queue_redraw()

static func _cast_head(cid: String):
	var f := FileAccess.open("res://data/cast.json", FileAccess.READ)
	if f == null:
		return null
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY or not d.has(cid):
		return null
	return d[cid].get("head", null)
