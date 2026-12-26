extends FaceButton
## A tool card for the minigame rail: glyph, name, a one-line note and an optional fit chip.
## toggle-style selection via `selected`. Locked cards show a padlock and why.

const WSIcons := preload("res://scenes/workshop/ws_icons.gd")

var glyph := "loupe"
var title := ""
var sub := ""
var chip := ""            # e.g. "BEST", "HARMFUL"
var chip_col := Palette.SAGE
var selected := false:
	set(v):
		selected = v
		if _face:
			_face.queue_redraw()
var locked := false
var badge := ""           # small text at the right (level, count)

static func make(g: String, ttl: String, s: String = "") -> Control:
	var c = load("res://scenes/workshop/ws_tool_card.gd").new()
	c.glyph = g
	c.title = ttl
	c.sub = s
	return c

func _init() -> void:
	super._init()
	custom_minimum_size = Vector2(262, 84)
	text = ""

func _draw_face(f: Control, r: Rect2, state: String) -> void:
	var rr := r.grow(-2)
	var paper := Palette.PAPER if not locked else Palette.PAPER_DARK.darkened(0.12)
	if selected:
		Palette.draw_glow(f, rr.get_center(), rr.size.x * 0.6, Color(Palette.GLOW, 0.22), 6)
	Palette.draw_paper(f, rr, hash(title) % 97, paper, {"amp": 2.2, "shadow": 1.0, "specks": false})
	if selected:
		Palette.draw_round_rect(f, rr.grow(-3), 8, Color(0, 0, 0, 0), Palette.BRASS, 4)
		Palette.draw_round_rect(f, rr.grow(-7), 6, Color(0, 0, 0, 0), Color(Palette.BRASS_LIGHT, 0.8), 1)
	var ic := Vector2(rr.position.x + 40, rr.get_center().y)
	f.draw_circle(ic, 31, Color(Palette.INK, 0.08) if not selected else Color(Palette.GLOW, 0.5))
	WSIcons.draw(f, glyph, ic, 54)
	var x := rr.position.x + 80
	var tcol := Palette.INK if not locked else Palette.INK_SOFT
	var font: Font = Palette.font_ui_black
	var tw := rr.size.x - 92 - (26 if locked else 0)
	var tfs := ScreenFit.text_size(font, title, tw, 19, 16)
	f.draw_string(font, Vector2(x, rr.position.y + 30), preload("res://scenes/workshop/ws_common.gd").fit(title, font, tfs, tw), HORIZONTAL_ALIGNMENT_LEFT, -1, tfs, tcol)
	if sub != "":
		var sfs := 16
		var lines := _wrap(sub, rr.size.x - 92, sfs)
		while lines.size() > 2 and sfs > 13:   # never drop the end of a warning
			sfs -= 1
			lines = _wrap(sub, rr.size.x - 92, sfs)
		for i in mini(lines.size(), 2):
			f.draw_string(Palette.font_ui_semibold, Vector2(x, rr.position.y + 50 + i * 17), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, sfs, Palette.INK_SOFT)
	if chip != "":
		var cf: Font = Palette.font_ui_black
		var cw := cf.get_string_size(chip, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 14
		var cr := Rect2(Vector2(rr.end.x - cw - 10, rr.position.y - 9), Vector2(cw, 20))
		Palette.draw_round_rect(f, cr, 10, chip_col, Palette.INK, 1)
		f.draw_string(cf, cr.position + Vector2(7, 15), chip, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.PAPER)
	if badge != "":
		var bw := Palette.font_ui_bold.get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		f.draw_string(Palette.font_ui_bold, Vector2(rr.end.x - bw - 10, rr.end.y - 10), badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.INK_SOFT)
	if locked:
		WSIcons.draw(f, "lock", Vector2(rr.end.x - 22, rr.position.y + 24), 30)
	if state == "pressed":
		Palette.draw_round_rect(f, rr, 8, Color(Palette.INK, 0.08))

func _wrap(s: String, w: float, fs: int) -> PackedStringArray:
	var out := PackedStringArray()
	var cur := ""
	for word in s.split(" "):
		var tryl := word if cur == "" else cur + " " + word
		if Palette.font_ui_semibold.get_string_size(tryl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w and cur != "":
			out.append(cur)
			cur = word
		else:
			cur = tryl
	if cur != "":
		out.append(cur)
	return out
