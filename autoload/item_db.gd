extends Node
## ItemDB — item catalogue, sets, value & appraisal math, loot tables. Owner: P3.
## Contract: DESIGN.md §2.2. Data: res://data/items.json, res://data/sets.json. Art: res://art/items/<id>.svg
##
## ---- Core API (fixed by DESIGN.md) -----------------------------------------------------------
##   get_def(id) -> Dictionary        name, category, subcategory, era, maker, base_value, rarity(1..5),
##                                    size("s","m","l"), set_id (String or ""), tells[], repro_chance,
##                                    flavour, workshop_minutes, art (res path)
##   all_ids() -> Array
##   make_instance(id, source, rng, quality_bias := 0.0) -> Dictionary   (see §2.2 for the shape)
##   roll_item(source, rng, filters := {}) -> Dictionary                  source-aware loot tables
##   market_value(inst, with_set := false) -> int                         true value of one instance
##   set_bonus(set_id, owned_uids) -> float                               multiplier for a group of pieces
##   art(id) -> Texture2D                                                 full 512px imported texture
##
## ---- Helpers for other parts ------------------------------------------------------------------
##   thumb(id, px := 128) -> Texture2D       downscaled, cached copy of the art for lists/grids
##   roll_lot(source, rng, count, filters := {}) -> Array   several roll_item()s (auction units, bins)
##   source_profile(source) -> Dictionary    the loot-table tuning (rarity weights, ranges…)
##   suggested_price(inst, source) -> int    what a seller at `source` would ask for this instance
##   trend_factor(inst_or_cat, "sell"|"buy") / street_value(inst)   rw4 weekly market trends
##   appraise(inst, skill := 0.0, tools := 0) -> Dictionary
##        skill 0..1 (player appraisal skill/perks), tools 0..3 (loupe, blacklight, reference books).
##        Fills inst.est_low / est_high (range width shrinks with skill & tools), sets inst.appraised,
##        may set inst.repro_known = true when a fake is spotted. Also reveals the item in the notebook
##        (research progress) and returns {low, high, repro_detected:bool, tells:[revealed tells]}.
##        NOTE: an undetected fake is appraised as if genuine (that's the risk!).
##   condition_label(inst) / dirt_label(inst) / rarity_label(r) / size_label(s) -> String
##   workshop_minutes(inst, kind) -> int     kind "clean"|"repair"|"restore": 15 min for small common
##                                           pieces up to several days for large rare furniture.
##   category_label(cat) -> String ; categories() -> Array[String]
##   sets() -> Dictionary ; get_set(set_id) -> Dictionary {name, maker, multiplier, pieces[], blurb, hint}
##   sets_for(id) -> Array[String]           set ids an item belongs to (0 or 1 today)
##   set_progress(set_id, inv := GameState.inventory) -> Dictionary
##        {owned:[ids], missing:[ids], uids:{id:uid}, count, total, complete:bool, multiplier,
##         value_single:int (sum of best owned pieces), value_complete:int (what the set would fetch)}
##   set_value(set_id, uids) -> int          sale value of these pieces sold together
##   record_price(id, price, where := "", day := -1)   logs an observed price into GameState.notebook[id].seen_prices
##                                           plus a dated seen_log [{p, day, where}] (where defaults to the current venue)
##   note_tag(id, price, where, since := -1)          the same for a tag or listing looked at: once per price
##   price_log(id) -> Array                  [{p, day, where}] oldest first ; where_label(where) -> String
##   research(id)                            marks GameState.notebook[id].researched = true
##   price_range(id) -> Vector2i             observed min/max (or 0,0)
##   guide_range(id) -> Vector2i             a rough "price guide" range for a decent example
##   display_name(inst) -> String            name, prefixed "Repro" when the player knows it's fake
##   art_layers(inst) -> Dictionary          condition/dirt look params {dirt, wear, style, grime, age, chip, shine, seed}
##   condition_material(inst) -> ShaderMaterial   the "as found" look, following the illustration: low-frequency
##                                           grime pooling toward the base / crevices / inner edges, dusty film,
##                                           sparse specks, per-category tarnish & rust / edge-toning & foxing /
##                                           sun-fading & tide rings / stained crazing / dried finish; small chip
##                                           nicks on the rim only (bisque / iron / bare wood showing), a few
##                                           short scratches; everything clamped inside the silhouette and off the
##                                           ink outline; a glint sweep on clean+sound pieces.
##                                           Shader: res://art/items/condition.gdshader
##   apply_look(canvas_item, inst)           sets that material on a TextureRect/Sprite2D showing the item art.
##                                           Re-call after clean/repair, or tween its "dirt"/"wear" parameters.
##   make_art(inst, px := 128, min_px := -1.0) -> TextureRect  art + condition look in one call.
##                                           px = texture resolution; min_px = custom_minimum_size
##                                           (-1: px x px like before, 0: none, so a container can
##                                           shrink it; any other value: that square)
##   clear_caches()                          drops cached thumbnails (also done on quit / exit)

signal notebook_updated(id: String)

const LK := preload("res://autoload/larkspur.gd")

const SOURCES := ["thrift", "antique", "estate", "online", "auction"]
const CATEGORIES := ["furniture", "art", "glass_ceramics", "trinkets", "jewelry", "clothing", "toys",
	"books_paper", "clocks_tech", "kitchenware", "tools_signs"]
const CATEGORY_LABELS := {
	"furniture": "Furniture", "art": "Art", "glass_ceramics": "Glass & Ceramics", "trinkets": "Trinkets",
	"jewelry": "Jewelry", "clothing": "Clothing & Linens", "toys": "Toys & Games", "books_paper": "Books & Paper",
	"clocks_tech": "Clocks & Tech", "kitchenware": "Kitchenware", "tools_signs": "Tools & Signs",
}
const RARITY_LABELS := ["", "Common", "Uncommon", "Scarce", "Rare", "Legendary"]

## Loot-table tuning per source. rarity: relative weight per rarity 1..5. cond/dirt: [min,max].
## (The weights are per ITEM: when the catalogue grows, retune them so each rarity keeps its share of a source's
## finds. Last done 2026-12-22, when 80 mostly common pieces came in.)
## story_w: weight of the story set's pieces (rw7: always later copies when rolled: 0.08 at June's /
## 0.3 at estates so the copies stay a rare trap, not a common one).
## qbias: added to the hidden quality roll. repro: multiplier on the item's repro_chance.
## set_w: weight multiplier for set pieces. junk_cap: base_value at/below which an item counts as junk.
const PROFILES := {
	"thrift": {"rarity": [10.0, 4.7, 0.97, 0.28, 0.05], "cond": [25, 92], "dirt": [35, 95], "qbias": -0.12,
		"repro": 1.0, "set_w": 0.35, "sleeper": 0.05, "markup": 0.18, "provenance": 0.05, "story_w": 0.15},
	"antique": {"rarity": [0.2, 1.5, 3.2, 4.4, 1.7], "cond": [62, 100], "dirt": [0, 30], "qbias": 0.22,
		"repro": 0.16, "set_w": 1.1, "sleeper": 0.0, "markup": 1.15, "provenance": 0.35, "story_w": 0.08},
	"estate": {"rarity": [0.3, 2.05, 4.0, 4.3, 1.5], "cond": [42, 97], "dirt": [15, 75], "qbias": 0.17,
		"repro": 0.5, "set_w": 2.3, "sleeper": 0.0, "markup": 0.6, "provenance": 1.0, "story_w": 0.3},
	"online": {"rarity": [4.0, 2.45, 2.0, 3.0, 1.8], "cond": [12, 100], "dirt": [0, 90], "qbias": 0.0,
		"repro": 2.2, "set_w": 1.0, "sleeper": 0.07, "markup": 0.75, "provenance": 0.15, "story_w": 0.25,
		"misdescribed": 0.14},
	"auction": {"rarity": [6.0, 4.4, 1.9, 0.95, 0.18], "cond": [8, 100], "dirt": [20, 100], "qbias": 0.0,
		"repro": 1.0, "set_w": 1.0, "sleeper": 0.03, "markup": 0.45, "provenance": 0.2, "story_w": 0.3},
}

const PROVENANCE := {
	"estate": [
		"From the Hadley house on Orchard Lane. Mrs Hadley kept it on the parlour mantel for fifty years.",
		"The family says it came over with their great-grandmother in a steamer trunk.",
		"Wrapped in a 1952 newspaper, at the back of the linen closet.",
		"Marisol's tag: 'Grandpa won this in a card game, according to all four grandchildren.'",
		"Bought on a honeymoon in 1938, the daughter says, and never used once.",
		"Found in the attic, under a quilt nobody remembered making.",
		"The late owner was a schoolteacher who 'never threw anything away, bless her'.",
		"Kept in the front window for years — the family remembers the sun moving across it.",
		"Labelled in pencil on the base: 'for June, when I'm gone'.",
		"The estate's inventory lists it as 'Rosalind K. asked about this one, 1998'.",
	],
	"antique": [
		"June's ticket: 'Ex-Calloway collection. Provenance on request.'",
		"Bought from a dealer in the city; comes with a typed receipt.",
		"From a long-closed shop on Main Street, according to the dealer's notes.",
	],
	"online": [
		"Seller says: 'grandmas, dont know much about it, no lowballs'.",
		"Listing title: 'OLD VINTAGE ANTIQUE RARE??'.",
		"Seller swears it was 'in the family forever'. Photos are very blurry.",
	],
	"auction": [
		"Unit 14B, unpaid since spring. A label on the box reads 'Mom's good stuff'.",
		"Came out of a unit packed floor-to-ceiling with National Geographics.",
	],
	"thrift": [
		"Ike's donation slip just says 'box of misc, back door, Tuesday'.",
	],
}

var defs: Dictionary = {}
var set_defs: Dictionary = {}
var _by_set: Dictionary = {}
var _thumbs: Dictionary = {}

func _ready() -> void:
	_load()

## Drop the cached thumbnails (their GPU textures). Called on quit so the renderer doesn't report
## leaked textures at exit; harmless to call any time (thumbs are rebuilt on demand).
func clear_caches() -> void:
	_thumbs.clear()
	_cond_shader = null

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		clear_caches()

func _exit_tree() -> void:
	clear_caches()

func _load() -> void:
	defs = {}
	set_defs = {}
	if FileAccess.file_exists("res://data/items.json"):
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/items.json"))
		if typeof(d) == TYPE_DICTIONARY:
			defs = d.get("items", d)
	if FileAccess.file_exists("res://data/sets.json"):
		var s = JSON.parse_string(FileAccess.get_file_as_string("res://data/sets.json"))
		if typeof(s) == TYPE_DICTIONARY:
			set_defs = s.get("sets", s)
	for id in defs:
		var def: Dictionary = defs[id]
		def["id"] = id
		if def.get("set_id") == null:
			def["set_id"] = ""
		def["art"] = "res://art/items/%s.svg" % id
		def["base_value"] = int(def.get("base_value", 10))
		def["rarity"] = int(def.get("rarity", 1))
		def["workshop_minutes"] = int(def.get("workshop_minutes", 30))
	_styles = {}
	if FileAccess.file_exists("res://data/styles.json"):
		var st = JSON.parse_string(FileAccess.get_file_as_string("res://data/styles.json"))
		if typeof(st) == TYPE_DICTIONARY:
			_styles = st
	_by_set = {}
	for sid in set_defs:
		_by_set[sid] = set_defs[sid].get("pieces", [])

# =============================================================================================
# Catalogue
# =============================================================================================
## Style tags (tracker #33): data/styles.json. Items carry 1-3 styles; customers prefer 1-3.
var _styles: Dictionary = {}

func styles_of(id: String) -> Array:
	return (_styles.get("items", {}) as Dictionary).get(id, [])

func style_label(s: String) -> String:
	return str((_styles.get("labels", {}) as Dictionary).get(s, s.capitalize()))

func styles_text(id: String) -> String:
	return ", ".join(styles_of(id).map(func(x): return style_label(str(x))))

func customer_styles(cid: String) -> Array:
	return (_styles.get("customers", {}) as Dictionary).get(cid, [])

func get_def(id: String) -> Dictionary:
	return defs.get(id, {})

func all_ids() -> Array:
	return defs.keys()

func categories() -> Array:
	return CATEGORIES.duplicate()

func category_label(cat: String) -> String:
	return CATEGORY_LABELS.get(cat, cat.replace("_", " ").capitalize())

func rarity_label(r: int) -> String:
	return RARITY_LABELS[clampi(r, 0, 5)]

func size_label(s: String) -> String:
	return {"s": "Small", "m": "Medium", "l": "Large"}.get(s, "Medium")

func ids_in_category(cat: String) -> Array:
	var out: Array = []
	for id in defs:
		# rw9: story-only finds (loot false) aren't category stock: no requests, no misdescribed listings
		if defs[id].get("category", "") == cat and defs[id].get("loot", true) != false:
			out.append(id)
	return out

func art(id: String) -> Texture2D:
	var p := "res://art/items/%s.svg" % id
	if ResourceLoader.exists(p):
		return load(p)
	return null

## Smaller cached copy of the art (mip-friendly for lists). Falls back to the full texture.
func thumb(id: String, px: int = 128) -> Texture2D:
	var key := "%s@%d" % [id, px]
	if _thumbs.has(key):
		return _thumbs[key]
	var t := art(id)
	if t == null:
		return null
	var img := t.get_image()
	if img == null:
		return t
	if img.is_compressed():
		img.decompress()
	img = img.duplicate()
	img.resize(px, px, Image.INTERPOLATE_LANCZOS)
	var tex := ImageTexture.create_from_image(img)
	_thumbs[key] = tex
	return tex

# =============================================================================================
# Condition / dirt presentation layer (so dirty, damaged and cleaned pieces LOOK different)
# =============================================================================================
const CONDITION_SHADER_PATH := "res://art/items/condition.gdshader"
## Per-category look: shader style (0 generic, 1 metal, 2 paper, 3 fabric, 4 glaze/enamel, 5 wood),
## grime colour, age colour (tarnish / foxing / varnish), chip colour (what shows under a chip).
const LOOK := {
	"furniture": {"style": 5, "grime": "#4a3520", "age": "#6e5a40", "chip": "#d8b48a"},
	"art": {"style": 5, "grime": "#4a3a22", "age": "#8a6a2a", "chip": "#dcc49a"},
	"glass_ceramics": {"style": 4, "grime": "#5a4c36", "age": "#7a6a4a", "chip": "#efe6d6"},
	"trinkets": {"style": 4, "grime": "#55462e", "age": "#4e5a3a", "chip": "#d8c8a8"},
	"jewelry": {"style": 1, "grime": "#4a4030", "age": "#2e2c2a", "chip": "#a87a4a"},
	"clothing": {"style": 3, "grime": "#5a4a32", "age": "#8a7a5a", "chip": "#e8dcc0"},
	"toys": {"style": 1, "grime": "#4e4030", "age": "#9a5228", "chip": "#c8ccd0"},
	"books_paper": {"style": 2, "grime": "#5e4a2e", "age": "#9a6a3a", "chip": "#f0e6d0"},
	"clocks_tech": {"style": 1, "grime": "#45392a", "age": "#4a5236", "chip": "#b8b0a0"},
	"kitchenware": {"style": 4, "grime": "#4a3a26", "age": "#8a4a24", "chip": "#2a2626"},
	"tools_signs": {"style": 1, "grime": "#4a3a26", "age": "#9a4e24", "chip": "#2e2a2a"},
}
var _cond_shader: Shader = null

## The look parameters for an instance: {dirt 0..1, wear 0..1, style, grime, age, chip, shine, seed}.
func art_layers(inst: Dictionary) -> Dictionary:
	var def := get_def(str(inst.get("id", "")))
	var look: Dictionary = LOOK.get(str(def.get("category", "")), LOOK["trinkets"])
	var dv := clampf(float(inst.get("dirt", 0)) / 100.0, 0.0, 1.0)
	var wear := clampf(1.0 - float(inst.get("condition", 100)) / 100.0, 0.0, 1.0)
	var uid := str(inst.get("uid", inst.get("id", "")))
	var shine := 0.0
	if dv <= 0.08 and wear <= 0.12:
		shine = 1.0
	return {"dirt": dv, "wear": wear, "style": int(look.style), "grime": Color(look.grime), "age": Color(look.age),
		"chip": Color(look.chip), "shine": shine, "seed": float(absi(uid.hash()) % 997) / 97.0}

## A ShaderMaterial that renders grime, tarnish/foxing, chips, scratches and cracks on the item art.
func condition_material(inst: Dictionary) -> ShaderMaterial:
	if _cond_shader == null:
		_cond_shader = load(CONDITION_SHADER_PATH)
	var L := art_layers(inst)
	var m := ShaderMaterial.new()
	m.shader = _cond_shader
	m.set_shader_parameter("dirt", L.dirt)
	m.set_shader_parameter("wear", L.wear)
	m.set_shader_parameter("style", L.style)
	m.set_shader_parameter("grime_col", L.grime)
	m.set_shader_parameter("age_col", L.age)
	m.set_shader_parameter("chip_col", L.chip)
	m.set_shader_parameter("shine", L.shine)
	m.set_shader_parameter("seed", L.seed)
	return m

## Give any CanvasItem showing an item's art (TextureRect, Sprite2D) the condition look of `inst`.
## Call again after clean/repair to refresh (or tween the "dirt"/"wear" shader parameters).
func apply_look(ci: CanvasItem, inst: Dictionary) -> void:
	if ci:
		ci.material = condition_material(inst)

## Convenience: a TextureRect of the instance's art at px resolution with its condition look applied.
## min_px: -1 keeps the old behaviour (minimum size px x px); 0 sets no minimum so the caller's
## container/anchors decide the size; any other value pins that square instead.
func make_art(inst: Dictionary, px: int = 128, min_px: float = -1.0) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = thumb(str(inst.get("id", "")), px) if px <= 256 else art(str(inst.get("id", "")))
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var m := float(px) if min_px < 0.0 else min_px
	if m > 0.0:
		tr.custom_minimum_size = Vector2(m, m)
	tr.size = Vector2(m, m) if m > 0.0 else Vector2(px, px)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	apply_look(tr, inst)
	return tr

func display_name(inst: Dictionary) -> String:
	var n := str(get_def(str(inst.get("id", ""))).get("name", "Mystery item"))
	if inst.get("repro_known", false):
		return "Reproduction " + n
	return n

# =============================================================================================
# Instances & loot tables
# =============================================================================================
func source_profile(source: String) -> Dictionary:
	return PROFILES.get(source, PROFILES["auction"])

func make_instance(id: String, source: String, rng: RandomNumberGenerator, quality_bias: float = 0.0) -> Dictionary:
	var def := get_def(id)
	if def.is_empty():
		return {}
	var prof := source_profile(source)
	var q := clampf(_tri(rng) + float(prof.qbias) + quality_bias, 0.02, 1.0)
	var cr: Array = prof.cond
	var dr: Array = prof.dirt
	# Better hidden quality tends to come with better condition.
	var cond := int(lerpf(float(cr[0]), float(cr[1]), clampf(rng.randf() * 0.75 + q * 0.25, 0, 1)))
	var dirt := rng.randi_range(int(dr[0]), int(dr[1]))
	var rp := clampf(float(def.get("repro_chance", 0.1)) * float(prof.repro), 0.0, 0.85)
	var authentic := rng.randf() >= rp
	var prov := ""
	if rng.randf() < float(prof.provenance):
		var pool: Array = PROVENANCE.get(source, [])
		if not pool.is_empty():
			prov = str(pool[rng.randi() % pool.size()])
	var inst := {
		"uid": GameState.next_uid(), "id": id, "quality": snappedf(q, 0.001),
		"condition": clampi(cond, 0, 100), "dirt": clampi(dirt, 0, 100), "authentic": authentic,
		"appraised": false, "est_low": 0, "est_high": 0, "provenance": prov, "source": source,
		"paid": 0, "ask_price": 0, "repro_known": false,
	}
	return inst

## filters: category:String|Array, exclude:Array(ids), ids:Array (whitelist), max_value:int, min_value:int,
##          min_rarity:int, max_rarity:int, size:String|Array, set_only:bool, set_id:String,
##          quality_bias:float, no_story:bool (exclude the Larkspur story set), allow_story:bool (normal weight)
func roll_item(source: String, rng: RandomNumberGenerator, filters: Dictionary = {}) -> Dictionary:
	var prof := source_profile(source)
	var bias := float(filters.get("quality_bias", 0.0))
	var f2 := filters
	# Thrift/online/auction "sleeper": occasionally a scarce piece slips into the junk.
	if float(prof.get("sleeper", 0.0)) > 0.0 and rng.randf() < float(prof.sleeper) and not filters.has("max_rarity"):
		f2 = filters.duplicate()
		f2["min_rarity"] = maxi(3, int(filters.get("min_rarity", 1)))
		bias += 0.15
	var cands := _candidates(source, f2)
	if cands.is_empty():
		# rw7: the fallback never reaches for a story piece (a caller that marks the roll authentic would
		# otherwise revive a Larkspur copy as genuine)
		cands = _candidates(source, {"no_story": true})
	if cands.is_empty():
		return {}
	var total := 0.0
	for c in cands:
		total += c[1]
	var pick: float = rng.randf() * total
	var id: String = cands[-1][0]
	for c in cands:
		pick -= c[1]
		if pick <= 0.0:
			id = c[0]
			break
	var inst := make_instance(id, source, rng, bias)
	# rw7: the Larkspur pieces are one-of-one (autoload/larkspur.gd): random loot never makes a genuine
	# one. What turns up is a later copy (gift-shop / 1980s), a red herring with its tells.
	if _is_story_set(id):
		LK.make_later_copy(inst)
	if source == "online" and rng.randf() < float(prof.get("misdescribed", 0.0)):
		# Listed as something else from the same category (usually something pricier).
		var same := ids_in_category(str(get_def(id).category))
		same.erase(id)
		if not same.is_empty():
			inst["misdescribed"] = true
			inst["listed_as"] = same[rng.randi() % same.size()]
	return inst

## The jackpot curve's sleeper (GameState.jackpot_at): a genuine, good-quality scarce-or-better piece in
## decent shape, so its market value is a real multiple of what a careless seller asks for it.
## Extra filters (size, category, exclude) are respected where the catalogue allows.
func roll_jackpot(source: String, rng: RandomNumberGenerator, filters: Dictionary = {}) -> Dictionary:
	var f := filters.duplicate()
	f["min_rarity"] = 3
	f["min_value"] = 140
	f["no_story"] = true
	f["quality_bias"] = 0.0
	var cands := _candidates(source, f)
	if cands.is_empty():
		f.erase("category")
		cands = _candidates(source, f)
	if cands.is_empty():
		return {}
	var id: String = cands[rng.randi() % cands.size()][0]
	var inst := make_instance(id, source, rng, 0.25)
	inst["authentic"] = true
	inst["quality"] = maxf(float(inst.quality), 0.62)
	inst["condition"] = maxi(int(inst.condition), 58)
	inst.erase("misdescribed")
	inst.erase("listed_as")
	inst["jackpot"] = true
	return inst

## A careless seller's price for a jackpot piece: 1/6 .. 1/12 of what it's really worth (>= 5x margin).
func jackpot_price(inst: Dictionary, rng: RandomNumberGenerator, lo: int, hi: int) -> int:
	var mv := float(market_value(inst))
	var p := _nice(mv / rng.randf_range(6.0, 12.0))
	return clampi(mini(p, int(mv / 5.0)), lo, maxi(lo, hi))

func roll_lot(source: String, rng: RandomNumberGenerator, count: int, filters: Dictionary = {}) -> Array:
	var out: Array = []
	for i in count:
		var it := roll_item(source, rng, filters)
		if not it.is_empty():
			out.append(it)
	return out

## Relative chance of each catalogue item appearing at a source (exposed for tests/tuning).
func loot_weights(source: String, filters: Dictionary = {}) -> Dictionary:
	var out := {}
	for c in _candidates(source, filters):
		out[c[0]] = c[1]
	return out

func _candidates(source: String, filters: Dictionary) -> Array:
	var prof := source_profile(source)
	var rw: Array = prof.rarity
	var out: Array = []
	var cats = filters.get("category", null)
	var sizes = filters.get("size", null)
	var excl: Array = filters.get("exclude", [])
	var only: Array = filters.get("ids", [])
	for id in defs:
		var d: Dictionary = defs[id]
		if not only.is_empty() and not only.has(id):
			continue
		if excl.has(id):
			continue
		# rw9: story-only finds (Agnes Thorne's sketchbook) never come out of a loot table
		if d.get("loot", true) == false and not only.has(id):
			continue
		if cats != null:
			if cats is String and d.category != cats:
				continue
			if cats is Array and not cats.has(d.category):
				continue
		if sizes != null:
			if sizes is String and d.size != sizes:
				continue
			if sizes is Array and not sizes.has(d.size):
				continue
		var bv := int(d.base_value)
		if filters.has("max_value") and bv > int(filters.max_value):
			continue
		if filters.has("min_value") and bv < int(filters.min_value):
			continue
		var r := int(d.rarity)
		if r < int(filters.get("min_rarity", 1)) or r > int(filters.get("max_rarity", 5)):
			continue
		var sid := str(d.get("set_id", ""))
		if filters.get("set_only", false) and sid == "":
			continue
		if filters.has("set_id") and sid != str(filters.set_id):
			continue
		var w := float(rw[clampi(r - 1, 0, 4)])
		if sid != "":
			w *= float(prof.set_w)
		if set_defs.get(sid, {}).get("story", false):
			if filters.get("no_story", false):
				continue
			if not filters.get("allow_story", false):
				w *= float(prof.get("story_w", 0.3))
		# Antique stores don't stock junk; thrift bins are full of it.
		if source == "antique" and bv < 20:
			w *= 0.15
		if source == "thrift" and bv <= 15:
			w *= 2.75
		if w > 0.0:
			out.append([id, w])
	return out

## True for a piece of a story set (the Larkspur Set): one-of-one, never made by random loot.
func _is_story_set(id: String) -> bool:
	return bool(set_defs.get(str(get_def(id).get("set_id", "")), {}).get("story", false))

func _tri(rng: RandomNumberGenerator) -> float:
	# Hump-shaped 0..1 (average of two uniforms): most pieces are middling.
	return (rng.randf() + rng.randf()) * 0.5

# =============================================================================================
# Value
# =============================================================================================
func quality_factor(q: float) -> float:
	return 0.6 + 0.8 * clampf(q, 0, 1)

func condition_factor(c: float) -> float:
	return 0.22 + 0.78 * pow(clampf(c / 100.0, 0, 1), 1.35)

func dirt_factor(dv: float) -> float:
	return 1.0 - 0.38 * clampf(dv / 100.0, 0, 1)

## What a copy is worth, as a share of the real thing.
const COPY_WORTH := 0.12

## True market value of one instance: base × quality × condition × cleanliness × authenticity × perk.
## with_set: also apply the set multiplier if the player owns the complete set (value as part of it).
func market_value(inst: Dictionary, with_set: bool = false) -> int:
	var def := get_def(str(inst.get("id", "")))
	if def.is_empty():
		return 0
	var v := float(def.base_value)
	v *= quality_factor(float(inst.get("quality", 0.5)))
	v *= condition_factor(float(inst.get("condition", 100)))
	v *= dirt_factor(float(inst.get("dirt", 0)))
	if not bool(inst.get("authentic", true)):
		v *= COPY_WORTH
	if GameState.has_perk("spec_" + str(def.category)):
		v *= 1.10
	# rw19: provenance documented at the Historical Society (autoload/society.gd: research, or a loan to its case)
	# adds DOC_LIFT of a genuine piece's worth, DOC_CAP at most. A copy it found out gets nothing.
	if inst.has("hs_doc") and bool(inst.get("authentic", true)) and typeof(inst.hs_doc) == TYPE_DICTIONARY and not bool(inst.hs_doc.get("copy", false)):
		if _hs == null:
			_hs = load("res://autoload/society.gd")
		v += float(_hs.doc_lift(v))
	if with_set and str(def.get("set_id", "")) != "":
		var prog := set_progress(str(def.set_id))
		if prog.complete and prog.uids.values().has(inst.get("uid", "")):
			v *= float(prog.multiplier)
	return maxi(1, _nice(v))

## Rework step 4: this week's market trend (scenes/hub/market_trends.gd) as a factor on a piece's
## price. kind "sell" = what buyers pay (booth customers, Dot's sales, Swapline buyers, the auto tag):
## the hot category +25..40%, the cold one -15..25%. kind "buy" = what sellers who follow the market
## ask (June, Marisol, Swapline's savvy sellers, auction rivals): 40% of that. kind "eye" = how much
## more a booth browser picks the piece up (x1.3 hot, x0.85 cold). 1.0 for story pieces,
## in week 1, and for everything not in the news.
func trend_factor(inst_or_cat, kind: String = "sell") -> float:
	if _mt == null:
		_mt = load("res://scenes/hub/market_trends.gd")
	if inst_or_cat is Dictionary and str(inst_or_cat.get("id", "")) == "":
		return 1.0
	match kind:
		"buy": return float(_mt.buy_factor(inst_or_cat))
		"eye": return float(_mt.eye(inst_or_cat))
	return float(_mt.sell_factor(inst_or_cat))

var _mt: GDScript = null
var _hs: GDScript = null

## What buyers will pay for a piece this week: market value moved by the trend.
func street_value(inst: Dictionary, with_set: bool = false) -> int:
	var mv := market_value(inst, with_set)
	var f := trend_factor(inst)
	if is_equal_approx(f, 1.0):
		return mv
	return maxi(1, _nice(float(mv) * f))

func _nice(v: float) -> int:
	if v < 20.0:
		return int(round(v))
	if v < 200.0:
		return int(round(v / 5.0) * 5.0)
	return int(round(v / 10.0) * 10.0)

## What a seller at this source would ask (before haggling).
func suggested_price(inst: Dictionary, source: String) -> int:
	var prof := source_profile(source)
	var def := get_def(str(inst.get("id", "")))
	var mv := float(market_value(inst))
	if not bool(inst.get("authentic", true)):
		mv = float(market_value(_as_genuine(inst)))  # sellers price fakes as the real thing
	if source == "thrift":
		# Thrift prices by the look of the thing, not its value.
		# Integration economy pass 3: the sticker never asks more than about half of what a genuine
		# piece is worth as it sits (grime and all), so even the cheap stuff turns a small profit once
		# it's cleaned; the money is still in spotting the pieces priced like junk. Fakes are stickered
		# as the real thing, so they still lose.
		var flat: float = {"s": 2.0, "m": 7.0, "l": 18.0}.get(str(def.get("size", "m")), 5.0)
		var p := maxi(1, _nice(flat + mv * float(prof.markup)))
		if bool(inst.get("authentic", true)):
			p = mini(p, maxi(1, int(round(mv * 0.5))))
		return p
	# rw4: dealers read the Gazette: a share of this week's trend shows on their tags (not the thrift's)
	return maxi(1, _nice(mv * float(prof.markup) * trend_factor(inst, "buy")))

func _as_genuine(inst: Dictionary) -> Dictionary:
	var g := inst.duplicate()
	g["authentic"] = true
	return g

# =============================================================================================
# Sets
# =============================================================================================
func sets() -> Dictionary:
	return set_defs

func get_set(set_id: String) -> Dictionary:
	return set_defs.get(set_id, {})

func sets_for(id: String) -> Array:
	var sid := str(get_def(id).get("set_id", ""))
	return [sid] if sid != "" else []

## Multiplier for selling these pieces together. Complete set -> the set's multiplier (1.6..2.5).
## Partial groups get a small "matching pieces" premium that grows with completeness.
func set_bonus(set_id: String, owned_uids: Array) -> float:
	var sd := get_set(set_id)
	if sd.is_empty():
		return 1.0
	var pieces: Array = sd.pieces
	var have := {}
	for uid in owned_uids:
		var inst: Dictionary = GameState.get_item(str(uid))
		if inst.is_empty():
			continue
		if pieces.has(inst.get("id", "")) and bool(inst.get("authentic", true)):
			have[inst.id] = true
	var frac := float(have.size()) / maxf(1.0, float(pieces.size()))
	var mult := float(sd.get("multiplier", 1.5))
	if have.size() >= pieces.size():
		return mult
	if have.size() <= 1:
		return 1.0
	return 1.0 + (mult - 1.0) * 0.25 * frac * frac

func set_value(set_id: String, uids: Array) -> int:
	var total := 0
	for uid in uids:
		var inst: Dictionary = GameState.get_item(str(uid))
		if not inst.is_empty():
			total += market_value(inst)
	return _nice(total * set_bonus(set_id, uids))

func set_progress(set_id: String, inv = null) -> Dictionary:
	var sd := get_set(set_id)
	var pieces: Array = sd.get("pieces", [])
	if inv == null:
		inv = GameState.inventory
	var best := {}   # id -> instance (best value)
	for inst0 in inv:
		# callers may pass bare item ids (e.g. what a customer already owns) instead of instances
		var inst: Dictionary = inst0 if inst0 is Dictionary else {"id": str(inst0), "uid": ""}
		var id := str(inst.get("id", ""))
		# Undetected fakes still look like set pieces to the player; known fakes don't count.
		if pieces.has(id) and not bool(inst.get("repro_known", false)):
			if not best.has(id) or market_value(inst) > market_value(best[id]):
				best[id] = inst
	var owned: Array = []
	var missing: Array = []
	var uids := {}
	var single := 0
	for p in pieces:
		if best.has(p):
			owned.append(p)
			uids[p] = best[p].uid
			single += market_value(best[p])
		else:
			missing.append(p)
	var mult := float(sd.get("multiplier", 1.5))
	var guide := 0
	for p in pieces:
		guide += int(get_def(p).get("base_value", 0))
	return {"owned": owned, "missing": missing, "uids": uids, "count": owned.size(), "total": pieces.size(),
		"complete": pieces.size() > 0 and missing.is_empty(), "multiplier": mult,
		"value_single": single, "value_complete": _nice(guide * mult), "guide_single": guide}

# =============================================================================================
# Appraisal & workshop helpers
# =============================================================================================
## Half-width of the estimate as a fraction of the value: ±55% for a novice, about ±8% for an expert
## with good tools.
func appraisal_spread(skill: float, tools: int = 0) -> float:
	return clampf(0.55 - 0.38 * clampf(skill, 0, 1) - 0.05 * clampi(tools, 0, 3), 0.06, 0.6)

func appraise(inst: Dictionary, skill: float = 0.0, tools: int = 0, rng: RandomNumberGenerator = null) -> Dictionary:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var def := get_def(str(inst.get("id", "")))
	var detected := false
	if not bool(inst.get("authentic", true)):
		var p := 0.25 + 0.5 * clampf(skill, 0, 1) + 0.08 * clampi(tools, 0, 3)
		# rw7: a later Larkspur copy has a printed mark and a heavy body: easier to catch than a good fake
		if bool(inst.get("later_copy", false)):
			p += 0.25
		detected = inst.get("repro_known", false) or rng.randf() < p
		if detected:
			inst["repro_known"] = true
	var truth := float(market_value(inst) if (bool(inst.get("authentic", true)) or detected) else market_value(_as_genuine(inst)))
	var half := appraisal_spread(skill, tools)
	# Centre wobbles around the truth (sigma = half the half-width), so roughly 1 estimate in 20 misses
	# the true value at every skill level: an expert's narrow range can still be confidently wrong.
	var centre := truth * (1.0 + clampf(rng.randfn(0.0, half * 0.5), -half * 1.5, half * 1.5))
	var lo := maxi(1, _nice(centre * (1.0 - half)))
	var hi := maxi(lo + 1, _nice(centre * (1.0 + half)))
	inst["est_low"] = lo
	inst["est_high"] = hi
	inst["appraised"] = true
	# Each appraisal teaches you about the piece: reveal tells, more with skill.
	var tells: Array = def.get("tells", [])
	var n := clampi(1 + int(round(clampf(skill, 0, 1) * 2.0)) + (1 if tools > 0 else 0), 1, tells.size())
	var id := str(inst.get("id", ""))
	if id != "":
		var e := _nb(id)
		e["tells_known"] = maxi(int(e.get("tells_known", 0)), n)
		if e.tells_known >= tells.size() or skill >= 0.5:
			e["researched"] = true
		notebook_updated.emit(id)
	return {"low": lo, "high": hi, "repro_detected": detected, "tells": tells.slice(0, n)}

func condition_label(inst: Dictionary) -> String:
	var c := int(inst.get("condition", 100))
	if c >= 95: return "Mint"
	if c >= 82: return "Excellent"
	if c >= 65: return "Good"
	if c >= 45: return "Fair"
	if c >= 25: return "Worn"
	return "Broken"

func dirt_label(inst: Dictionary) -> String:
	var dv := int(inst.get("dirt", 0))
	if dv <= 5: return "Spotless"
	if dv <= 25: return "Dusty"
	if dv <= 50: return "Grubby"
	if dv <= 75: return "Grimy"
	return "Filthy"

## Tracker #35: one colour per condition / grime word, used everywhere those words appear, so
## green always means "ready to sell" and red always means "needs real work".
const TIER_COLORS := [Color("#3e8a57"), Color("#6f9a3e"), Color("#a08a24"), Color("#c47f26"), Color("#c25a2a"), Color("#b0352c")]

func condition_color(inst: Dictionary) -> Color:
	var i: int = ["Mint", "Excellent", "Good", "Fair", "Worn", "Broken"].find(condition_label(inst))
	return TIER_COLORS[maxi(i, 0)]

func dirt_color(inst: Dictionary) -> Color:
	var i: int = ["Spotless", "Dusty", "Grubby", "Grimy", "Filthy"].find(dirt_label(inst))
	return TIER_COLORS[[0, 1, 3, 4, 5][maxi(i, 0)]]

## Bench time in game minutes. clean: grime-driven; repair: damage-driven; restore: both, plus finish.
## Scales with size and rarity: ~15 min for a small common trinket, days for big rare furniture.
func workshop_minutes(inst: Dictionary, kind: String) -> int:
	var def := get_def(str(inst.get("id", "")))
	var base := float(def.get("workshop_minutes", 30))
	var size_k: float = {"s": 1.0, "m": 1.4, "l": 2.0}.get(str(def.get("size", "m")), 1.4)
	var rar_k := 1.0 + 0.15 * (int(def.get("rarity", 1)) - 1)
	var dmg := 1.0 - float(inst.get("condition", 100)) / 100.0
	var grime := float(inst.get("dirt", 0)) / 100.0
	var m := 15.0
	match kind:
		"clean":
			m = base * 0.5 * (0.4 + grime) * size_k
		"repair":
			m = base * (0.5 + 1.5 * dmg) * size_k * rar_k
		"restore":
			m = base * (1.2 + 2.0 * dmg + 0.5 * grime) * size_k * rar_k
		_:
			m = base
	return int(maxf(15.0, round(m / 15.0) * 15.0))

## "2h 30m", "3 days" etc. for bench timers.
func duration_label(minutes: int) -> String:
	if minutes >= 1440:
		var days := roundi(float(minutes) / 1440.0)
		return "%d day%s" % [days, "" if days == 1 else "s"]
	if minutes >= 60:
		return "%dh %02dm" % [minutes / 60, minutes % 60] if minutes % 60 else "%dh" % (minutes / 60)
	return "%dm" % minutes

# =============================================================================================
# Notebook (GameState.notebook: item_id -> {seen_prices:Array[int], researched:bool, ...})
# =============================================================================================
func _nb(id: String) -> Dictionary:
	if not GameState.notebook.has(id):
		GameState.notebook[id] = {"seen_prices": [], "researched": false}
	return GameState.notebook[id]

func record_price(id: String, price: int, where: String = "", day: int = -1) -> void:
	if get_def(id).is_empty() or price <= 0:
		return
	var e := _nb(id)
	var arr: Array = e.get("seen_prices", [])
	arr.append(int(price))
	while arr.size() > 12:
		arr.remove_at(0)
	e["seen_prices"] = arr
	var d := day if day > 0 else int(GameState.day)
	if where == "":
		where = _where_now()
	# dated log parallel to seen_prices (newest last), for the notebook's pencil-tick chart
	var obs: Array = e.get("seen_log", [])
	obs.append({"p": int(price), "day": d, "where": where})
	while obs.size() > 12:
		obs.remove_at(0)
	e["seen_log"] = obs
	e["last_day"] = d
	notebook_updated.emit(id)

## A price on a tag or listing the player looks at: noted once, however often they look while it's up (`since`: its
## first day, today if left out).
func note_tag(id: String, price: int, where: String, since: int = -1) -> void:
	var from := since if since > 0 else int(GameState.day)
	for o in GameState.notebook.get(id, {}).get("seen_log", []):
		if int(o.p) == price and str(o.where) == where and int(o.day) >= from:
			return
	record_price(id, price, where)

## Where the player is right now, for notebook entries ("thrift", "antique", "estate", "online", "auction",
## "booth", or "").
func _where_now() -> String:
	var k := str(Router.current_key) if Router != null else ""
	if k.begins_with("venue_"):
		return k.trim_prefix("venue_")
	return k if k in ["booth", "workshop"] else ""

## Observations of an item as [{p, day, where}] oldest first. Old saves without a log get undated entries.
func price_log(id: String) -> Array:
	var e: Dictionary = GameState.notebook.get(id, {})
	var seen: Array = e.get("seen_prices", [])
	var obs: Array = e.get("seen_log", [])
	if obs.size() == seen.size():
		return obs
	var out: Array = []
	for p in seen:
		out.append({"p": int(p), "day": 0, "where": ""})
	return out

## Human label for a source/where key ("thrift" -> "Second Chances thrift").
func where_label(where: String) -> String:
	return {"thrift": "Second Chances thrift", "antique": "Albright's", "estate": "an estate sale",
		"online": "Swapline", "auction": "Gus's auction", "booth": "my booth", "workshop": "the workshop"}.get(where, "")

func research(id: String) -> void:
	if get_def(id).is_empty():
		return
	var e := _nb(id)
	e["researched"] = true
	e["tells_known"] = get_def(id).get("tells", []).size()
	notebook_updated.emit(id)

func is_researched(id: String) -> bool:
	return bool(GameState.notebook.get(id, {}).get("researched", false))

func price_range(id: String) -> Vector2i:
	var arr: Array = GameState.notebook.get(id, {}).get("seen_prices", [])
	if arr.is_empty():
		return Vector2i.ZERO
	var lo := int(arr[0])
	var hi := int(arr[0])
	for p in arr:
		lo = mini(lo, int(p))
		hi = maxi(hi, int(p))
	return Vector2i(lo, hi)

## A price-guide range for an average-to-good genuine example (what the notebook's research shows).
func guide_range(id: String) -> Vector2i:
	var bv := float(get_def(id).get("base_value", 0))
	return Vector2i(_nice(bv * 0.55), _nice(bv * 1.3))
