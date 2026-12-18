extends PModal
## Rework step 10: the Mall Standing card. The mall's shared name, apart from your own reputation:
## the tier and its line, a gauge across the four tiers (Sleepy, Talked about, Destination, Landmark),
## the mall floor (mall_view.gd: the dealers who've taken the empty stalls), what this tier brings to
## everyone at the mall, what the next tier needs, and where the points come from.
##   await StandingCard.present()          # the hub chip, the office plaque
##   await StandingCard.present(t)         # after tier t's scene (standing_scenes.gd): "The Nest is now ..."

const MS := preload("res://autoload/mall_standing.gd")
const MallView := preload("res://scenes/hub/mall_view.gd")

## Tier colours on the gauge.
const TIER_COLS := [Color("#9a8a74"), Color("#c9a24a"), Color("#2f6f73"), Color("#6b4a6e")]

var risen := 0   # > 0: shown right after this tier's scene

## viv_new: Vivian just signed for booth nineteen (rw18): her stall glows like a new dealer's.
var viv_new := false

static func present(t := 0, viv_new := false) -> void:
	var m = load("res://scenes/hub/standing_card.gd").new()
	m.risen = t
	m.viv_new = viv_new
	PModal.root_add(m)
	await m.closed

func _init() -> void:
	super()
	panel_size = Vector2(1000, 0)
	dismissable = true
	dismiss_result = "ok"

func _build() -> void:
	panel.padding = 24
	body.add_theme_constant_override("separation", 8)
	# (right after a tier's scene, that tier; a two-tier jump tells the next one tomorrow)
	var t := risen if risen > 0 else MS.tier()
	# heading: kicker, tier name, its line; points on the right
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	body.add_child(head)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 0)
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(hv)
	var kick := Palette.label("THE MALL'S STANDING HAS RISEN" if risen > 0 else "MALL STANDING · THE MAGPIE'S NEST", Palette.font_ui_black, 17, TIER_COLS[t].darkened(0.2))
	hv.add_child(kick)
	var nm := Palette.label(MS.tier_name(t), Palette.font_title_bold, 38, Palette.INK)
	hv.add_child(nm)
	var line := Palette.label(MS.TIER_LINES[t], Palette.font_body, 19, Palette.INK_SOFT)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.custom_minimum_size.x = 640
	hv.add_child(line)
	var pts := VBoxContainer.new()
	pts.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_child(pts)
	var pn := Palette.label(str(MS.points()), Palette.font_title_black, 40, TIER_COLS[t].darkened(0.15))
	pn.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	pts.add_child(pn)
	var pl := Palette.label("standing points", Palette.font_ui_bold, 16, Palette.INK_SOFT)
	pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	pts.add_child(pl)
	body.add_child(_gauge(t))
	var mv = MallView.new()
	mv.tier = t
	if risen > 0:
		var fresh: Array = []
		for i in range(MS.dealer_count(risen - 1), MS.dealer_count(risen)):
			fresh.append(i)
		mv.fresh = fresh
	mv.viv_fresh = viv_new
	body.add_child(mv)
	# two columns: what it brings | what's next + where the points come from
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 24)
	body.add_child(cols)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 2)
	left.custom_minimum_size.x = 470
	cols.add_child(left)
	left.add_child(Palette.label("WHAT IT BRINGS EVERYONE AT THE MALL" if t > 0 else "RIGHT NOW", Palette.font_ui_black, 16, Palette.INK_SOFT))
	for l in MS.effect_lines(t):
		left.add_child(_bullet(str(l), 470))
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 2)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(right)
	var ng := MS.next_goal()
	if ng.is_empty():
		right.add_child(Palette.label("THE TOP OF THE TREE", Palette.font_ui_black, 16, Palette.INK_SOFT))
		# (rw18 round 2: booth nineteen stays for lease until Vivian takes it)
		right.add_child(_bullet(("Nothing left to climb. Every stall on %s is let." % MS.AISLE) if MS.vivian_in() else ("Nothing left to climb. Every stall on %s is let but nineteen, by the river window." % MS.AISLE), 440))
	else:
		right.add_child(Palette.label("NEXT: %s" % str(ng.name).to_upper(), Palette.font_ui_black, 16, Palette.INK_SOFT))
		for n in ng.needs:
			right.add_child(_bullet(str(n), 440))
		if (ng.needs as Array).is_empty():
			right.add_child(_bullet("Ready: the town will notice by morning.", 440))
	var sep := Control.new()
	sep.custom_minimum_size = Vector2(0, 4)
	right.add_child(sep)
	for r in MS.breakdown():
		if int(r[1]) <= 0 and not str(r[0]).begins_with("Larkspur"):
			continue
		var h := HBoxContainer.new()
		var a := Palette.label(str(r[0]), Palette.font_ui_semibold, 16, Palette.INK)
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(a)
		h.add_child(Palette.label("+%d" % int(r[1]), Palette.font_ui_black, 16, Palette.MONEY.darkened(0.1)))
		right.add_child(h)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 16)
	body.add_child(foot)
	var info := Palette.label(foot_text(risen), Palette.font_ui_semibold, 16, Palette.INK_SOFT)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.custom_minimum_size.x = 660
	info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	foot.add_child(info)
	var ok := BrassButton.make("Wonderful" if risen > 0 else "Good to know", "wood", 240, 66)
	ok.icon_name = "check"
	ok.pressed.connect(func(): close("ok"))
	foot.add_child(ok)

## The card's foot line. Right after a tier's scene: the tier stays; "missing pieces keep the mall
## quieter" only while pieces are missing (never on a Landmark with the whole set home).
static func foot_text(risen: int) -> String:
	if risen <= 0:
		return "Shared by everyone at the Nest, apart from your own reputation. A tier once reached stays: the mall never closes over it."
	if MS.pieces_held() >= 5:
		return "A tier once reached stays. The whole Larkspur set is home, and the town knows it."
	return "A tier once reached stays. Missing pieces keep the mall quieter, never closed."

## How far the next tier's segment is filled (0..1). Points alone fill it to 0.98; while the next tier
## still asks for something points can't buy (Larkspur pieces in hand, the set on show), it stops at half
## so a full-looking bar never hides a missing piece.
static func gauge_frac(t: int) -> float:
	var ng := MS.next_goal()
	if ng.is_empty():
		return 1.0
	var lo := [0, MS.TALKED, MS.DEST, MS.LANDMARK]
	var a := float(lo[t])
	var b := float(maxi(int(ng.goal), int(lo[t]) + 1))
	var frac := clampf((float(MS.points()) - a) / (b - a), 0.0, 0.98)
	var blocked := false
	for n in ng.needs:
		if not str(n).contains("more points"):
			blocked = true
	return minf(frac, 0.5) if blocked else frac

func _bullet(txt: String, w: float) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var dot := Control.new()
	dot.custom_minimum_size = Vector2(14, 22)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.draw.connect(func(): dot.draw_circle(Vector2(7, 13), 4.0, Palette.BRASS_DARK))
	h.add_child(dot)
	var l := Palette.label(txt, Palette.font_ui_semibold, 17, Palette.INK)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = w - 22
	h.add_child(l)
	return h

## Four segments, one per tier, filled to the current tier plus the way into the next.
func _gauge(t: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(948, 58)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frac := gauge_frac(t)
	c.draw.connect(func():
		var W := c.size.x
		var gap := 8.0
		var sw := (W - gap * 3) / 4.0
		for i in 4:
			var r := Rect2(i * (sw + gap), 4, sw, 22)
			Palette.draw_round_rect(c, r, 11, Color(Palette.INK, 0.12), Palette.INK, 2)
			# a segment is a tier: full once reached, the next one fills as the points come in
			var fill := 0.0
			if i <= t:
				fill = 1.0
			elif i == t + 1:
				fill = frac
			if fill > 0.0:
				Palette.draw_round_rect(c, Rect2(r.position, Vector2(maxf(22.0, r.size.x * fill), r.size.y)), 11, TIER_COLS[i] if i <= t else Color(TIER_COLS[i], 0.55), Palette.INK, 2)
			if i <= t:
				PIcons.draw(c, "check", Vector2(r.end.x - 16, r.position.y + 11), 16, Palette.PAPER_LIGHT)
			var f: Font = Palette.font_ui_black if i == t else Palette.font_ui_bold
			var col: Color = Palette.INK if i <= t else Palette.INK_SOFT
			c.draw_string(f, Vector2(r.position.x + 4, 50), MS.TIER_NAMES[i], HORIZONTAL_ALIGNMENT_LEFT, sw, 17, col))
	return c
