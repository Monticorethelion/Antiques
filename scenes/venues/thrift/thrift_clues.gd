extends RefCounted
## P6 Second Chances: what you can actually tell about a piece by picking it up. Nothing here says
## "this is valuable" or "this is fake" — it gives clues the player has to read:
##   label   Ike's masking-tape description ("tin mouse toy"), never the catalogue name
##   era     a rough "looks 1950s" read (reproductions imitate this too)
##   feel    weight / material in the hand (honest pieces usually feel right, repros often light — noisy)
##   wear    where the wear sits (hands & feet vs. tumbled evenly all over — noisy)
##   mark    the maker's mark on the base / label / title page: soft & sunk (genuine), worn (ambiguous),
##           crisp & too-perfect, misspelt, or a foil "genuine antique" sticker (reproductions), generic
##           "made in" stamps on junk, or nothing at all. Only visible once you turn the piece over.
##   hint    one tell from the catalogue — only for keen_eye. Reproductions copy the famous tell, so it
##           names what the piece claims to be, it doesn't vouch for it.
## Everything is deterministic per instance uid, so the same piece reads the same each time.

const NO_MARK_MAKERS := ["Gift-shop stock", "Assorted", "Hobby kit", "Folk workshop", "Farmhouse made",
	"Stitched by a schoolgirl", "Hollow Creek carvers", "A retired bosun", "Roadside stand", "Import shop stock",
	"Larkspur Falls parade committee"]

const CASUAL := {
	"teacup": "teacup", "teapot": "teapot", "creamer": "little jug", "sugar bowl": "sugar bowl w/ lid", "saucer": "saucer",
	"cake stand": "cake plate on a foot", "vase": "vase", "pressed glass": "glass candy dish", "mug": "mug",
	"tin toy": "tin toy", "wind-up toy": "wind-up toy", "plush": "old teddy", "vanity": "vanity piece",
	"music box": "music box", "figurine": "figurine", "postcard": "old postcard", "first edition": "old book",
	"paperbacks": "paperbacks (bundle)", "canister": "kitchen tin", "cookware": "frying pan", "brooch": "pin / brooch",
	"earrings": "earrings", "necklace": "pearl-ish necklace", "ring": "ring", "bracelet": "bracelet",
	"hand drill": "hand drill", "level": "level", "hand plane": "wood plane", "advertising sign": "tin sign",
	"weathervane": "rooster thing", "chair": "chair", "side table": "small table", "trunk": "trunk", "armchair": "armchair",
	"desk": "desk", "stool": "stool", "oil painting": "painting", "portrait": "old portrait", "sculpture": "bird statue",
	"needlework": "framed stitching", "hobby painting": "painting", "hat": "hat", "handbag": "beaded purse", "boots": "boots",
	"clock": "clock", "watch": "pocket watch", "radio": "radio", "telephone": "phone", "scarf": "scarf", "bag": "leather bag",
	"workwear": "work jacket", "wall clock": "wall clock", "camera": "camera", "typewriter": "typewriter",
	"folk carving": "wooden duck", "stained glass": "stained glass", "pendant": "pendant", "coffee pot": "coffee pot",
	"mould": "copper mold", "trade sign": "shop sign", "lantern": "lantern", "enamel sign": "enamel sign",
	# the December 2026 finds
	"nesting table": "little table", "salesman's sample": "dollhouse furniture?", "telephone bench": "bench w/ shelf",
	"barber's chair": "big swivel chair", "bookcase": "spinny bookshelf", "apothecary chest": "chest, lots of drawers",
	"hairpin": "hairpin", "locket": "locket", "cufflinks": "cufflinks", "hatpin": "long pin", "woodblock print": "framed print",
	"model ship": "little boat in a bottle", "velvet painting": "velvet painting", "parade mask": "paper mask", "thimble": "thimble",
	"snow globe": "snow globe", "kaleidoscope": "brass tube thing", "crystal ball": "glass ball on feet", "coin bank": "cat money box",
	"sundial": "brass thing, folds", "hatbox": "round striped box", "tailcoat": "red costume coat", "shirt": "bowling shirt (earl)",
	"flying helmet": "leather cap w/ goggles", "jacket": "shiny jacket", "pump globe": "round light?", "oil can": "oil can",
	"thermometer": "wall thermometer", "neon sign": "light-up arrow", "diving helmet": "metal helmet, HEAVY", "fire bucket": "red bucket",
	"tin train": "tin train car", "nesting dolls": "wooden doll", "puppet": "owl puppet (creepy)", "building block": "toy block",
	"mixing bowl": "mixing bowl", "pie bird": "tiny black bird", "cookie jar": "owl jar", "pie tin": "pie tin",
	"stereoscope": "viewer thing", "projector": "old projector", "stereo cards": "box of old photos", "pop-up book": "pop-up book",
	"map": "kid's map", "tea bowl": "cup, no handle", "plate": "plate", "bottle": "bottle", "fishing float": "glass ball in net",
}

## Where the mark lives, per category: [view kind, button text, short noun]
const MARK_PLACE := {
	"glass_ceramics": ["base", "Turn it over", "the base"], "toys": ["base", "Turn it over", "the base"],
	"trinkets": ["base", "Turn it over", "the base"], "kitchenware": ["base", "Turn it over", "the base"],
	"tools_signs": ["base", "Turn it over", "the back"], "clocks_tech": ["base", "Look underneath", "the underside"],
	"furniture": ["wood", "Look underneath", "the underside"], "jewelry": ["clasp", "Check the clasp", "the clasp"],
	"clothing": ["label", "Check the label", "the label"], "books_paper": ["page", "Look inside", "the title page"],
	"art": ["wood", "Look at the back", "the back"],
}

const JUNK_STAMPS := ["MADE IN TAIWAN", "HAND PAINTED", "MADE IN CHINA", "DISHWASHER SAFE", "SOUVENIR", "© 1987"]

static func _h(s: String) -> int:
	return absi(hash(s))

static func _roll(inst: Dictionary, salt: String) -> float:
	return float(_h(str(inst.get("uid", inst.get("id", ""))) + salt) % 10000) / 10000.0

static func has_maker_mark(def: Dictionary) -> bool:
	var m := str(def.get("maker", ""))
	return m != "" and not NO_MARK_MAKERS.has(m) and not m.begins_with("Unknown")

static func place(inst: Dictionary) -> Array:
	var def := ItemDB.get_def(str(inst.get("id", "")))
	if str(def.get("subcategory", "")) == "postcard":
		return ["page", "Turn it over", "the back"]
	var cat := str(def.get("category", "trinkets"))
	return MARK_PLACE.get(cat, MARK_PLACE.trinkets)

## Short name for the maker as it would be stamped: "HOLLIS & WREN", "WHIRLIGIG WORKS".
static func stamp_name(maker: String) -> String:
	var words: Array = []
	for w in maker.replace(".", "").split(" "):
		if w in ["Co", "Company", ""]:
			continue
		words.append(w)
	if words.size() > 3:
		words = words.slice(0, 3)
	if words.size() == 3 and words[2] == "&":
		words = words.slice(0, 2)
	return " ".join(words).to_upper().strip_edges()

static func initials(maker: String) -> String:
	var out := ""
	for w in maker.replace(".", "").split(" "):
		if w.length() > 0 and w[0] == w[0].to_upper() and w[0] != "&" and not (w in ["Co", "Company"]):
			out += w[0]
		if out.length() >= 3:
			break
	return out

## A one-letter slip, the kind a repro factory makes: E->F, G->C, O->Q, R->P, N->M, W->VV, or two letters swapped.
static func misspell(s: String, seed: int) -> String:
	var subs := {"E": "F", "G": "C", "O": "Q", "R": "P", "N": "M", "W": "VV", "H": "N", "L": "I", "D": "O", "B": "R"}
	var idx: Array = []
	for i in s.length():
		if subs.has(s[i]) and i > 0:
			idx.append(i)
	if idx.is_empty():
		if s.length() > 3:
			var i := 1 + seed % (s.length() - 2)
			if s[i] != " " and s[i + 1] != " ":
				return s.substr(0, i) + s[i + 1] + s[i] + s.substr(i + 2)
		return s + "S"
	var at: int = idx[seed % idx.size()]
	return s.substr(0, at) + str(subs[s[at]]) + s.substr(at + 1)

static func glyph_for(maker: String) -> String:
	var known := {"Hollis & Wren Potteries": "bird", "Larkspur Pottery Works": "spur", "Whirligig Works": "pinwheel",
		"Maison Odette": "fan", "Halcyon Press": "moon", "Ridgeway Tool Co.": "anchor", "Fennimore & Vale": "crown",
		"Brightwater Radio Co.": "star", "Brightwater Glass Studio": "star", "Meadowlark Enamelware": "bird"}
	if known.has(maker):
		return known[maker]
	return ["crown", "star", "anchor", "shield", "wheel", "flower"][_h(maker) % 6]

## Make an instance into a convincing reproduction of itself.
static func make_fake(inst: Dictionary) -> Dictionary:
	inst["authentic"] = false
	inst["repro_known"] = false
	return inst

## Full clue sheet for an instance (cached on the instance as inst["_clues"] is NOT done — callers keep it on the entry).
static func read(inst: Dictionary) -> Dictionary:
	var id := str(inst.get("id", ""))
	var def := ItemDB.get_def(id)
	var cat := str(def.get("category", "trinkets"))
	var genuine := bool(inst.get("authentic", true))
	var val := ItemDB.market_value(inst) if genuine else 0
	var junk := genuine and int(def.get("base_value", 0)) <= 15
	var out := {}
	out["label"] = str(CASUAL.get(str(def.get("subcategory", "")), str(def.get("subcategory", "something"))))
	out["era"] = _era_read(str(def.get("era", "")), inst)
	out["feel"] = _feel(cat, genuine, junk, inst)
	out["wear"] = _wear(genuine, junk, inst)
	out["mark"] = _mark(def, genuine, junk, inst)
	out["place"] = place(inst)
	var tells: Array = def.get("tells", [])
	out["hint"] = ""
	if not tells.is_empty():
		# reproductions copy the tell everyone knows about (the first one)
		var ti := 0 if not genuine else (_h(str(inst.get("uid", ""))) % mini(2, tells.size()))
		out["hint"] = str(tells[ti]).trim_suffix(".")
	out["value_hint"] = val
	return out

static func _era_read(era: String, inst: Dictionary) -> String:
	if era == "":
		return "Hard to say how old"
	if _roll(inst, "era") < 0.25:
		return "Could be %s. Could be newer" % era
	return "Looks %s" % era

static func _feel(cat: String, genuine: bool, junk: bool, inst: Dictionary) -> String:
	var r := _roll(inst, "feel")
	var good := {"glass_ceramics": "Heavy for its size, rings when tapped", "toys": "Solid tin, folded tabs, a little heft",
		"trinkets": "Cool and heavy in the hand", "kitchenware": "Heavy, thick-walled", "tools_signs": "Heavy, real metal",
		"clocks_tech": "Heavy, solid case", "furniture": "Solid wood, heavy", "jewelry": "Weighty for its size",
		"clothing": "Dense fabric, hand-finished seams", "books_paper": "Soft paper, toned at the edges", "art": "Old wood back, square nails"}
	var bad := {"glass_ceramics": "A touch light, dull thunk when tapped", "toys": "Thin metal, flexes a bit",
		"trinkets": "Light, warms up fast in the hand", "kitchenware": "Thinner than you'd expect", "tools_signs": "Lighter than it looks",
		"clocks_tech": "Light, hollow-sounding case", "furniture": "Lighter than it looks, stapled underneath",
		"jewelry": "Feather-light, warm to the touch", "clothing": "Fabric feels slick, machine-overlocked inside",
		"books_paper": "Bright white paper, crisp and stiff", "art": "Fresh plywood back, staples"}
	var meh := "Feels about right"
	if junk:
		return ["Light and cheap", "Feels about right", "Mass-produced, a bit flimsy"][_h(str(inst.get("uid", ""))) % 3]
	if genuine:
		return str(good.get(cat, meh)) if r < 0.72 else meh
	return str(bad.get(cat, meh)) if r < 0.62 else (meh if r < 0.85 else str(good.get(cat, meh)))

static func _wear(genuine: bool, junk: bool, inst: Dictionary) -> String:
	var r := _roll(inst, "wear")
	var right := ["Worn where hands and tables touched it", "Rubbed on the high spots and the base",
		"Wear in the places you'd expect"]
	var wrong := ["Scuffed evenly all over, even in the hollows", "Looks old, but the edges are sharp",
		"Grime sits on top, nothing worn underneath"]
	var pick := _h(str(inst.get("uid", "")) + "w") % 3
	if junk:
		return "Shelf scuffs, nothing special"
	if genuine:
		return right[pick] if r < 0.75 else "Hard to read under the grime"
	return wrong[pick] if r < 0.6 else (right[pick] if r < 0.78 else "Hard to read under the grime")

## {style, glyph, text, initials, note}
## style: soft | worn | crisp | misspelt | foil | generic | none
static func _mark(def: Dictionary, genuine: bool, junk: bool, inst: Dictionary) -> Dictionary:
	var maker := str(def.get("maker", ""))
	var r := _roll(inst, "mark")
	var m := {"style": "none", "glyph": "", "text": "", "initials": "", "note": "No mark at all"}
	if has_maker_mark(def):
		m.glyph = glyph_for(maker)
		m.text = stamp_name(maker)
		m.initials = initials(maker)
		if genuine:
			if r < 0.8:
				m.style = "soft"
			else:
				m.style = "worn"
		else:
			if r < 0.42:
				m.style = "crisp"
			elif r < 0.78:
				m.style = "misspelt"
				m.text = misspell(m.text, _h(str(inst.get("uid", ""))))
			elif r < 0.88:
				m.style = "foil"
			else:
				m.style = "worn"
	elif str(def.get("category", "")) == "jewelry" and maker.begins_with("Unknown"):
		m.glyph = "crown"
		m.text = "925" if genuine or r < 0.5 else "92S"
		m.style = "soft" if genuine else ("crisp" if r < 0.5 else "misspelt")
	elif junk and r < 0.7:
		m.style = "generic"
		m.text = JUNK_STAMPS[_h(str(inst.get("uid", ""))) % JUNK_STAMPS.size()]
	elif not genuine:
		m.style = "foil"
	match m.style:
		"soft":
			m.note = "A stamp: %s, \"%s\"" % [_glyph_word(m.glyph), m.text]
		"worn":
			m.note = "A stamp, mostly worn away: \"%s\"" % _half(m.text)
		"crisp":
			m.note = "A stamp: %s, \"%s\"" % [_glyph_word(m.glyph), m.text]
		"misspelt":
			m.note = "A stamp: %s, \"%s\"" % [_glyph_word(m.glyph), m.text]
		"foil":
			m.note = "A gold foil sticker: \"GENUINE ANTIQUE\""
		"generic":
			m.note = "Printed: \"%s\"" % m.text
	return m

static func _half(t: String) -> String:
	var s := ""
	for i in t.length():
		s += t[i] if (i % 3 != 1 and t[i] != " ") or t[i] == " " else "·"
	return s

static func _glyph_word(g: String) -> String:
	return {"bird": "a little bird", "spur": "a three-petal flower", "pinwheel": "a pinwheel", "fan": "a fan",
		"moon": "a crescent moon", "anchor": "an anchor", "crown": "a crown", "star": "a star", "shield": "a shield",
		"wheel": "a wheel", "flower": "a flower"}.get(g, "a mark")

## Did the player's reading of the mark (having turned it over) catch a reproduction?
static func mark_gives_away(m: Dictionary) -> bool:
	return str(m.get("style", "")) in ["crisp", "misspelt", "foil"]

# ------------------------------------------------------------------------------------------ drawing
## Draw the underside/label/page with its mark into rect r. `place_kind` from MARK_PLACE.
static func draw_mark_face(ci: CanvasItem, r: Rect2, inst: Dictionary, m: Dictionary, place_kind: String) -> void:
	var c := r.get_center()
	var seed := _h(str(inst.get("uid", "")))
	var dirt := float(inst.get("dirt", 0)) / 100.0
	var ink := Color("#2f4f8a")
	match place_kind:
		"base":
			# a glazed foot ring seen from below
			var base_col := Color("#efe6d2") if str(m.style) != "crisp" else Color("#fbf8f1")
			ci.draw_circle(c + Vector2(4, 6), r.size.x * 0.44, Color(0, 0, 0, 0.18))
			ci.draw_circle(c, r.size.x * 0.44, Color("#3b2a20"))
			ci.draw_circle(c, r.size.x * 0.43, Color("#d8c9ae"))
			ci.draw_circle(c, r.size.x * 0.37, Color("#a8977c"))
			ci.draw_circle(c, r.size.x * 0.355, base_col)
			ci.draw_arc(c, r.size.x * 0.40, 0, TAU, 48, Color("#8c7b62", 0.7), 6)
			# grime ring and specks
			ci.draw_arc(c, r.size.x * 0.33, 0, TAU, 40, Color(0.35, 0.25, 0.15, 0.25 * dirt), 16)
		"label":
			var lr := Rect2(c - Vector2(r.size.x * 0.4, r.size.y * 0.22), Vector2(r.size.x * 0.8, r.size.y * 0.44))
			ci.draw_rect(Rect2(r.position, r.size), Color("#5b6b78"))
			for i in 18:
				ci.draw_line(r.position + Vector2(0, i * r.size.y / 18.0), r.position + Vector2(r.size.x, i * r.size.y / 18.0 + 6), Color(1, 1, 1, 0.05), 3)
			ci.draw_rect(lr.grow(3), Color("#3b2a20"))
			ci.draw_rect(lr, Color("#f1e7d0") if str(m.style) != "crisp" else Color("#ffffff"))
			for x in range(int(lr.position.x) + 6, int(lr.end.x) - 4, 10):
				ci.draw_line(Vector2(x, lr.position.y + 5), Vector2(x + 5, lr.position.y + 5), Color("#8a5a3b", 0.7), 2)
				ci.draw_line(Vector2(x, lr.end.y - 5), Vector2(x + 5, lr.end.y - 5), Color("#8a5a3b", 0.7), 2)
			ink = Color("#7a2f2f")
		"page":
			ci.draw_rect(r.grow(-10), Color("#3b2a20"))
			var pr := r.grow(-13)
			ci.draw_rect(pr, Color("#ecdcb8") if str(m.style) != "crisp" else Color("#fdfcf7"))
			for i in 6:
				ci.draw_circle(pr.position + Vector2(20 + (seed >> i) % int(pr.size.x - 40), 20 + (seed >> (i + 3)) % int(pr.size.y - 40)), 3 + i % 3, Color("#b08a50", 0.25 * (1.0 if str(m.style) != "crisp" else 0.0)))
			ink = Color("#3b2a20")
		"clasp":
			ci.draw_rect(r, Color("#3d3330"))
			var cr := Rect2(c - Vector2(r.size.x * 0.34, r.size.y * 0.16), Vector2(r.size.x * 0.68, r.size.y * 0.32))
			Palette.draw_round_rect(ci, cr.grow(4), 18, Color("#3b2a20"))
			Palette.draw_round_rect(ci, cr, 16, Color("#cfb77a") if str(m.style) != "crisp" else Color("#e9d99a"))
			ci.draw_rect(Rect2(cr.position + Vector2(10, 8), Vector2(cr.size.x - 20, 6)), Color(1, 1, 1, 0.35))
			ink = Color("#4a3a22")
		_:
			# wood: underside of a drawer / back of a frame
			ci.draw_rect(r, Color("#3b2a20"))
			var wr := r.grow(-4)
			ci.draw_rect(wr, Color("#b88a5a") if str(m.style) != "crisp" else Color("#d9b98c"))
			for i in 12:
				var y := wr.position.y + 10 + i * wr.size.y / 12.0
				ci.draw_line(Vector2(wr.position.x, y), Vector2(wr.end.x, y + sin(i * 1.7) * 6), Color("#8a5a3b", 0.35), 2)
			ink = Color("#2a1d16")
	draw_mark(ci, c, minf(r.size.x, r.size.y) * 0.8, m, ink, seed)

## The mark itself: glyph above, text arc/line below. Genuine marks are soft, slightly blurred and sunk;
## crisp repro marks are dark, perfectly sharp and centred; foil is a shiny sticker; generic is printed text.
static func draw_mark(ci: CanvasItem, c: Vector2, w: float, m: Dictionary, ink: Color, seed: int) -> void:
	var style := str(m.get("style", "none"))
	if style == "none":
		ci.draw_string(Palette.font_hand, c + Vector2(-w * 0.32, 8), "(nothing here)", HORIZONTAL_ALIGNMENT_LEFT, -1, int(w * 0.1), Color(Palette.INK, 0.35))
		return
	if style == "foil":
		var fr := Rect2(c - Vector2(w * 0.32, w * 0.13), Vector2(w * 0.64, w * 0.26))
		Palette.draw_round_rect(ci, fr.grow(2), 10, Color("#8c6b26"))
		Palette.draw_round_rect(ci, fr, 9, Color("#e8c45a"))
		ci.draw_rect(Rect2(fr.position + Vector2(8, 5), Vector2(fr.size.x - 16, 5)), Color(1, 1, 0.9, 0.6))
		var t := "GENUINE ANTIQUE"
		var fs := int(w * 0.07)
		var tw := Palette.font_ui_black.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		ci.draw_string(Palette.font_ui_black, c + Vector2(-tw * 0.5, fs * 0.35), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#5a4214"))
		return
	if style == "generic":
		var fs2 := int(w * 0.075)
		var t2 := str(m.text)
		var tw2 := Palette.font_ui_black.get_string_size(t2, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x
		ci.draw_string(Palette.font_ui_black, c + Vector2(-tw2 * 0.5, fs2 * 0.3), t2, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, Color(0.1, 0.1, 0.1, 0.75))
		return
	var crisp := style == "crisp"
	var a := 1.0 if crisp else (0.55 if style == "soft" or style == "misspelt" else 0.4)
	var col := Color(ink.darkened(0.35) if crisp else ink, a)
	var passes := 1 if crisp else 3
	var rot := 0.0 if crisp else (float(seed % 13) - 6.0) * 0.012
	for p in passes:
		var off := Vector2.ZERO if crisp else Vector2(float((seed >> p) % 3) - 1.0, float((seed >> (p + 2)) % 3) - 1.0) * 1.2
		var pa := a if crisp else a * (0.55 if p > 0 else 0.8)
		ci.draw_set_transform(c + off, rot, Vector2.ONE)
		_glyph(ci, str(m.glyph), Vector2(0, -w * 0.13), w * 0.22, Color(col, pa), crisp)
		var t := str(m.text)
		var fs := int(w * (0.085 if t.length() < 16 else 0.068))
		var font: Font = Palette.font_ui_black if crisp else Palette.font_title_bold
		var tw := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		ci.draw_string(font, Vector2(-tw * 0.5, w * 0.12), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(col, pa))
		# double rule under the name
		ci.draw_line(Vector2(-tw * 0.4, w * 0.16), Vector2(tw * 0.4, w * 0.16), Color(col, pa * 0.8), 2.0)
		if style == "worn" and p == 0:
			pass
	ci.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	if style == "worn":
		# rub most of it out: blotches of base colour over the stamp
		for i in 9:
			var q := c + Vector2(float((seed >> i) % 120) - 60.0, float((seed >> (i + 4)) % 70) - 35.0) * (w / 240.0)
			ci.draw_circle(q, w * (0.05 + 0.02 * (i % 3)), Color("#e8dcc4", 0.85))
	elif not crisp:
		# glaze over it: a faint sheen and a couple of scratches through the stamp
		ci.draw_line(c + Vector2(-w * 0.3, w * 0.02), c + Vector2(w * 0.1, w * 0.08), Color(1, 1, 1, 0.35), 2)
		ci.draw_arc(c + Vector2(-w * 0.1, -w * 0.25), w * 0.25, 0.3, 1.2, 10, Color(1, 1, 1, 0.3), 4)

static func _glyph(ci: CanvasItem, g: String, c: Vector2, s: float, col: Color, crisp: bool) -> void:
	var lw := maxf(2.0, s * (0.09 if crisp else 0.07))
	match g:
		"bird":
			ci.draw_line(c + Vector2(-s * 0.6, s * 0.4), c + Vector2(s * 0.6, s * 0.3), col, lw)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.3, s * 0.15), c + Vector2(0, -s * 0.25), c + Vector2(s * 0.35, -s * 0.2),
				c + Vector2(s * 0.5, -s * 0.35), c + Vector2(s * 0.3, s * 0.05), c + Vector2(-s * 0.05, s * 0.28)]), col)
			ci.draw_line(c + Vector2(-s * 0.3, s * 0.15), c + Vector2(-s * 0.55, s * 0.0), col, lw)
		"spur":
			for i in 3:
				var a := -PI / 2 + (float(i) - 1.0) * 0.7
				ci.draw_circle(c + Vector2(cos(a), sin(a)) * s * 0.32, s * 0.2, col)
			ci.draw_line(c, c + Vector2(0, s * 0.5), col, lw)
		"pinwheel":
			for i in 4:
				var a := float(i) * PI / 2.0
				ci.draw_colored_polygon(PackedVector2Array([c, c + Vector2(cos(a), sin(a)) * s * 0.55, c + Vector2(cos(a + 0.9), sin(a + 0.9)) * s * 0.35]), col)
			ci.draw_line(c, c + Vector2(0, s * 0.6), col, lw)
		"fan":
			for i in 7:
				var a := PI + 0.25 + float(i) * (PI - 0.5) / 6.0
				ci.draw_line(c + Vector2(0, s * 0.3), c + Vector2(0, s * 0.3) + Vector2(cos(a), sin(a)) * s * 0.7, col, lw)
			ci.draw_arc(c + Vector2(0, s * 0.3), s * 0.7, PI + 0.25, TAU - 0.25, 16, col, lw)
		"moon":
			ci.draw_arc(c, s * 0.42, PI * 0.35, PI * 1.65, 18, col, lw * 2.2)
		"anchor":
			ci.draw_line(c + Vector2(0, -s * 0.45), c + Vector2(0, s * 0.45), col, lw)
			ci.draw_line(c + Vector2(-s * 0.25, -s * 0.25), c + Vector2(s * 0.25, -s * 0.25), col, lw)
			ci.draw_arc(c + Vector2(0, s * 0.1), s * 0.38, 0.2, PI - 0.2, 12, col, lw)
			ci.draw_arc(c + Vector2(0, -s * 0.52), s * 0.09, 0, TAU, 10, col, lw * 0.8)
		"crown":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.5, s * 0.3), c + Vector2(-s * 0.5, -s * 0.2), c + Vector2(-s * 0.25, s * 0.05),
				c + Vector2(0, -s * 0.35), c + Vector2(s * 0.25, s * 0.05), c + Vector2(s * 0.5, -s * 0.2), c + Vector2(s * 0.5, s * 0.3)]), col)
		"star":
			ci.draw_colored_polygon(load("res://scenes/venues/thrift/p6_kit.gd").star_points(c, s * 0.5, s * 0.2), col)
		"shield":
			ci.draw_polyline(PackedVector2Array([c + Vector2(-s * 0.4, -s * 0.4), c + Vector2(s * 0.4, -s * 0.4), c + Vector2(s * 0.38, s * 0.05),
				c + Vector2(0, s * 0.45), c + Vector2(-s * 0.38, s * 0.05), c + Vector2(-s * 0.4, -s * 0.4)]), col, lw)
			ci.draw_line(c + Vector2(0, -s * 0.4), c + Vector2(0, s * 0.42), col, lw * 0.8)
		"wheel":
			ci.draw_arc(c, s * 0.42, 0, TAU, 20, col, lw)
			for i in 6:
				var a := float(i) * PI / 3.0
				ci.draw_line(c, c + Vector2(cos(a), sin(a)) * s * 0.42, col, lw * 0.7)
		_:
			for i in 5:
				var a := float(i) * TAU / 5.0
				ci.draw_circle(c + Vector2(cos(a), sin(a)) * s * 0.25, s * 0.16, col)
			ci.draw_circle(c, s * 0.12, col)
