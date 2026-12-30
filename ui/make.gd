class_name Make
## The plain nodes every screen is put together from, made in one line. Each takes an optional parent to add it to.

## Things side by side, `sep` px apart.
static func row(sep: float, parent: Node = null) -> HBoxContainer:
	var b := HBoxContainer.new()
	b.add_theme_constant_override("separation", int(sep))
	_add(b, parent)
	return b

## The same, kept to the middle.
static func mid_row(sep: float, parent: Node = null) -> HBoxContainer:
	var b := row(sep, parent)
	b.alignment = BoxContainer.ALIGNMENT_CENTER
	return b

## Things under each other, `sep` px apart.
static func col(sep: float, parent: Node = null) -> VBoxContainer:
	var b := VBoxContainer.new()
	b.add_theme_constant_override("separation", int(sep))
	_add(b, parent)
	return b

## Something to draw on that taps go straight through.
static func still(min_size := Vector2.ZERO, parent: Node = null) -> Control:
	var c := Control.new()
	c.custom_minimum_size = min_size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_add(c, parent)
	return c

## A still() as big as its parent, painted by `paint`.
static func layer(parent: Node = null, paint := Callable()) -> Control:
	var c := still()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if paint.is_valid():
		c.draw.connect(paint)
	_add(c, parent)
	return c

## A picture shown whole (or as `stretch` says) inside whatever size it is given; taps go through it.
static func picture(tex: Texture2D = null, parent: Node = null, stretch := TextureRect.STRETCH_KEEP_ASPECT_CENTERED) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = stretch
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_add(t, parent)
	return t

## A picture that fills its parent, cropped where the shapes differ.
static func backdrop(tex: Texture2D = null, parent: Node = null) -> TextureRect:
	var t := picture(tex, null, TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_add(t, parent)
	return t

## A sheet of paper to put things on (PaperPanel: "card", "note"...). The same `seed` tears the same edge.
static func paper(look: String, padding: int, seed := -1) -> PaperPanel:
	var p := PaperPanel.new()
	p.look = look
	p.padding = padding
	if seed >= 0:
		p.seed = seed
	return p

## A line of text that wraps at `width` (0: at whatever width it is given).
static func wrapped(text: String, font: Font, size: int, color: Color, width := 0.0) -> Label:
	var l := Palette.label(text, font, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = width
	return l

## Text with [b]BBCode[/b], as tall as it needs to be; taps go through it.
static func rich(font: Font, size: int, color: Color, width := 0.0) -> RichTextLabel:
	var t := RichTextLabel.new()
	t.bbcode_enabled = true
	t.fit_content = true
	t.scroll_active = false
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.add_theme_font_override("normal_font", font)
	t.add_theme_font_size_override("normal_font_size", size)
	t.add_theme_color_override("default_color", color)
	t.custom_minimum_size.x = width
	return t

## An unpainted button: a place to tap.
static func tap_area(size := Vector2.ZERO) -> Button:
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = size
	return b

## Dice that always fall the same way for the same seed.
static func rng(from: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = from
	return r

static func _add(n: Node, parent: Node) -> void:
	if parent:
		parent.add_child(n)
