extends "res://tools/test_base.gd"
## The words on every BrassButton face are readable: cream text reaches 4.5 to 1 against what is painted behind
## its letters, at rest and pressed. The gloss lies behind the top of the letters only, so it counts for the
## share of their height it covers. The faces also stay easy to tell apart.

const NEED := 4.5
## height and font size of the buttons the game makes, from the tightest to the tallest
const SIZES := [[60, 22], [64, 22], [66, 17], [66, 22], [68, 22], [72, 22], [78, 22]]
const MIN_APART := 0.05
## Nunito's proportions, as a share of the font size (headless runs have a stand-in font with other ones)
const ASCENT := 1.011
const DESCENT := 0.353
const CAPITALS := 0.705

func _lum(c: Color) -> float:
	var l := c.srgb_to_linear()
	return 0.2126 * l.r + 0.7152 * l.g + 0.0722 * l.b

func contrast(a: Color, b: Color) -> float:
	var x := _lum(a)
	var y := _lum(b)
	return (maxf(x, y) + 0.05) / (minf(x, y) + 0.05)

## Contrast behind the capitals of one centred line, the glossed part and the plain part each by its height.
func behind_letters(face: Color, text: Color, h: float, fs: int, down: bool) -> float:
	var base := h * 0.5 + fs * (ASCENT - DESCENT) * 0.5
	var top := base - fs * CAPITALS
	var gloss := BrassButton.gloss_rect(BrassButton.enamel_rect(Rect2(0, 0, 200, h), down))
	var share := clampf((gloss.end.y - top) / (base - top), 0.0, 1.0)
	var fc := BrassButton.face_color(face, down)
	return lerpf(contrast(text, fc), contrast(text, fc.lerp(Color.WHITE, BrassButton.GLOSS)), share)

## Distance in OKLab, where equal steps look about equally big.
func apart(a: Color, b: Color) -> float:
	return _oklab(a).distance_to(_oklab(b))

func _oklab(c: Color) -> Vector3:
	var k := c.srgb_to_linear()
	var l := pow(0.4122 * k.r + 0.5363 * k.g + 0.0514 * k.b, 1.0 / 3.0)
	var m := pow(0.2119 * k.r + 0.6807 * k.g + 0.1074 * k.b, 1.0 / 3.0)
	var s := pow(0.0883 * k.r + 0.2817 * k.g + 0.6300 * k.b, 1.0 / 3.0)
	return Vector3(0.2105 * l + 0.7936 * m - 0.0041 * s, 1.9780 * l - 2.4286 * m + 0.4506 * s, 0.0259 * l + 0.7828 * m - 0.8087 * s)

func run() -> void:
	var cream := []
	for v in BrassButton.FACES:
		var b := BrassButton.make("Sell", v)
		var text := b.get_theme_color("font_color")
		b.free()
		if text != Palette.PAPER:
			continue
		cream.append(v)
		var face: Color = BrassButton.FACES[v]
		var worst := INF
		for s in SIZES:
			for down in [false, true]:
				worst = minf(worst, behind_letters(face, text, s[0], s[1], down))
		var gloss := contrast(text, face.lerp(Color.WHITE, BrassButton.GLOSS))
		print("%s #%s: face %.2f, on the gloss itself %.2f, behind the letters at worst %.2f" % [v, face.to_html(false), contrast(text, face), gloss, worst])
		check(worst >= NEED, "%s: cream text reaches %.2f of %.1f" % [v, worst, NEED])
	check(cream.size() == 8, "every face but paper has cream text (%s)" % str(cream))
	for i in cream.size():
		for j in range(i + 1, cream.size()):
			var d := apart(BrassButton.FACES[cream[i]], BrassButton.FACES[cream[j]])
			check(d >= MIN_APART, "%s and %s look different (%.3f)" % [cream[i], cream[j], d])
