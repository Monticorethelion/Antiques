class_name ScreenFit
## The one place that knows how layouts drawn for 1280x720 meet the real screen. The game always shows
## at least 1280x720 and never adds black bars, so a phone is wider than the design (about 1600x720)
## and an open foldable is taller (up to about 1280x1153). Nothing should assume 1280 or 720 is the edge.
##   * Things that stand on a full-screen picture:   ScreenFit.on_art(point, screen)
##   * A close-up board built at fixed spots:         ScreenFit.centre(view), and paint its backdrop
##     with ScreenFit.whole(view) so the wall and floor reach every edge
##   * Bars and buttons that belong to an edge:       ScreenFit.to_bottom(c) / to_right(c) / to_left(c)

const BASE := Vector2(1280, 720)

## Scale of a 1280x720 picture that covers the screen (what STRETCH_KEEP_ASPECT_COVERED does).
static func cover_scale(vs: Vector2) -> float:
	return maxf(vs.x / BASE.x, vs.y / BASE.y)

## A point on a 1280x720 background picture, where it lands once the picture covers the screen.
static func on_art(p: Vector2, vs: Vector2) -> Vector2:
	if vs.x <= 0.0 or vs.y <= 0.0:
		return p
	return (p - BASE * 0.5) * cover_scale(vs) + vs * 0.5

## Room left on the left and above a centred 1280x720 board.
static func margin(vs: Vector2) -> Vector2:
	return ((vs - BASE) * 0.5).max(Vector2.ZERO).floor()

## Keeps a view that lays itself out for 1280x720 in the middle of the screen, also when it changes
## shape. With `foot` it stands on the bottom edge of a tall screen instead (people behind a podium, a
## pile on the floor). The view repaints, since its backdrop (whole()) depends on the screen.
static func centre(view: Control, foot := false) -> void:
	view.set_anchors_preset(Control.PRESET_CENTER_BOTTOM if foot else Control.PRESET_CENTER)
	view.offset_left = -BASE.x * 0.5
	view.offset_right = BASE.x * 0.5
	view.offset_top = -BASE.y if foot else -BASE.y * 0.5
	view.offset_bottom = 0.0 if foot else BASE.y * 0.5
	view.set_meta("fit_foot", foot)
	var vp := view.get_viewport()
	if vp and not vp.size_changed.is_connected(view.queue_redraw):
		vp.size_changed.connect(view.queue_redraw)

## The whole screen, in the coordinates of a centred 1280x720 view.
static func whole(view: Control) -> Rect2:
	var vs := view.get_viewport_rect().size
	var m := margin(vs)
	if bool(view.get_meta("fit_foot", false)):
		m.y = maxf(0.0, vs.y - BASE.y)
	return Rect2(-m, vs)

## Where a 1280x720 room stands when it is scaled to the screen's width: an open foldable gains some
## ceiling (RoomArt paints it), a wide phone loses a strip, and nothing in the room is ever cropped off
## the sides. `off_top` is how much of that strip comes off the top (1: all of it, the room rests on the
## bottom edge; 0.5: half and half).
static func room(vs: Vector2, off_top := 1.0) -> Rect2:
	var k := maxf(1.0, vs.x / BASE.x)
	var y := vs.y - BASE.y * k
	return Rect2(0.0, y if y > 0.0 else y * off_top, BASE.x * k, BASE.y * k)

## The largest whole size from `hi` down to `lo` at which a line fits in `w`, for text that varies
## (names, amounts), so a price is never cut to a smaller one.
static func text_size(f: Font, t: String, w: float, hi: int, lo := 12) -> int:
	var fs := hi
	while fs > lo and f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
		fs -= 1
	return fs

## `t` with its end cut off for "…" where it's wider than `w`. `trim` drops a space left hanging before the dots.
static func shorten(f: Font, t: String, fs: int, w: float, trim := true) -> String:
	if f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= w:
		return t
	while t.length() > 1 and f.get_string_size(t + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
		t = t.substr(0, t.length() - 1)
	return (t.strip_edges() if trim else t) + "…"

## `t` broken at its spaces into lines no wider than `w` (a longer word keeps a line to itself). An empty last
## line is left out unless `keep_empty`.
static func wrap(f: Font, t: String, fs: int, w: float, keep_empty := false) -> Array:
	var out: Array = []
	var cur := ""
	for word in t.split(" "):
		var longer := word if cur == "" else cur + " " + word
		if f.get_string_size(longer, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w and cur != "":
			out.append(cur)
			cur = word
		else:
			cur = longer
	if cur != "" or keep_empty:
		out.append(cur)
	return out

## The part of the screen's left (x) and right (y) edge a camera cutout or rounded corner takes, in the
## game's own units (the system reports screen pixels). 0 where the game isn't drawn under the cutout.
static func safe_sides() -> Vector2:
	if Engine.has_meta("patina_safe_sides"):   # tests and screenshots
		return Engine.get_meta("patina_safe_sides")
	if not OS.has_feature("mobile"):
		return Vector2.ZERO
	var tree := Engine.get_main_loop() as SceneTree
	var win := DisplayServer.window_get_size()
	if tree == null or win.x <= 0:
		return Vector2.ZERO
	var safe := DisplayServer.get_display_safe_area()
	var per_unit := float(win.x) / tree.root.get_visible_rect().size.x
	if safe.size.x <= 0 or per_unit <= 0.0:
		return Vector2.ZERO
	return (Vector2(safe.position.x, win.x - safe.end.x) / per_unit).clamp(Vector2.ZERO, Vector2(120, 120)).ceil()

## Pins a control placed for a 720-high screen to the bottom edge instead (call after setting its
## position and size). It still grows down and to the right from there, as it did.
static func to_bottom(c: Control) -> void:
	c.set_anchor(SIDE_TOP, 1.0, true)
	c.set_anchor(SIDE_BOTTOM, 1.0, true)
	c.offset_top -= BASE.y
	c.offset_bottom -= BASE.y

## Pins a control placed for a 1280-wide screen to the right edge instead.
static func to_right(c: Control) -> void:
	c.set_anchor(SIDE_LEFT, 1.0, true)
	c.set_anchor(SIDE_RIGHT, 1.0, true)
	var cut := safe_sides().y
	c.offset_left -= BASE.x + cut
	c.offset_right -= BASE.x + cut
	_follow_cut(c, Vector2(0, -1))

## How much narrower each of `n` buttons in a row must be so that a row meeting a card at the other edge
## of a 1280-wide screen still fits when cutouts push both inward. `spare` is the gap they share.
static func squeeze(n: int, spare: float) -> float:
	var cut := safe_sides()
	return ceilf(maxf(0.0, cut.x + cut.y - spare) / n)

## Keeps a control placed near the left edge clear of a camera cutout there.
static func to_left(c: Control) -> void:
	var cut := safe_sides().x
	c.offset_left += cut
	c.offset_right += cut
	_follow_cut(c, Vector2(1, 0))

## Keeps a control that sits midway between the two edges midway between what the cutouts leave of them.
static func to_between(c: Control) -> void:
	var cut := safe_sides()
	c.offset_left += (cut.x - cut.y) * 0.5
	c.offset_right += (cut.x - cut.y) * 0.5
	_follow_cut(c, Vector2(0.5, -0.5))

## How far a control moves with the left and the right cutout.
static func _follow_cut(c: Control, share: Vector2) -> void:
	c.set_meta("fit_cut", [share, safe_sides()])
	c.add_to_group("patina_cut")

## The phone was turned the other way up and the camera changed sides (the screen keeps its size, so no
## resize tells): moves what to_left, to_right and to_between placed, and asks the group "patina_refit" to
## lay itself out again. The Router looks for it.
static func cut_moved(tree: SceneTree) -> void:
	var cut := safe_sides()
	for c in tree.get_nodes_in_group("patina_cut"):
		var was: Array = c.get_meta("fit_cut")
		var by := (cut - Vector2(was[1])).dot(Vector2(was[0]))
		c.offset_left += by
		c.offset_right += by
		c.set_meta("fit_cut", [was[0], cut])
	tree.call_group("patina_refit", "refit")

## Pins a control placed in the middle of a 1280-wide screen to the middle of any screen.
static func to_middle(c: Control) -> void:
	c.set_anchor(SIDE_LEFT, 0.5, true)
	c.set_anchor(SIDE_RIGHT, 0.5, true)
	c.offset_left -= BASE.x * 0.5
	c.offset_right -= BASE.x * 0.5
