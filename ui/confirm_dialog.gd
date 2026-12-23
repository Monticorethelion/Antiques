class_name ConfirmDialog
extends PModal
## Yes/No question on a paper card.
##   if await ConfirmDialog.ask("Sell the mantel clock?", "Ike offered $40.", "Sell", "Keep"):
## Pass no_text = "" for a single-button notice. Tapping outside counts as "no".

var title_text := ""
var body_text := ""
var yes_text := "OK"
var no_text := "Cancel"
var yes_variant := "teal"
var icon := ""

static func ask(title: String, body: String = "", yes: String = "OK", no: String = "Cancel", variant: String = "teal") -> bool:
	var d := ConfirmDialog.new()
	d.title_text = title
	d.body_text = body
	d.yes_text = yes
	d.no_text = no
	d.yes_variant = variant
	d.dismiss_result = false
	PModal.root_add(d)
	var r = await d.closed
	return r == true

func _build() -> void:
	panel_size = Vector2(600, 0)
	panel.custom_minimum_size = panel_size
	body.add_child(heading(title_text, 32))
	body.add_child(ornament())
	if body_text != "":
		var p := para("[center]" + body_text + "[/center]", PatinaSettings.story_size(22), 520)
		body.add_child(p)
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 6)
	body.add_child(sp)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 22)
	body.add_child(row)
	if no_text != "":
		var nb := BrassButton.make(no_text, "paper", 200)
		nb.pressed.connect(func(): close(false))
		row.add_child(nb)
	var yb := BrassButton.make(yes_text, yes_variant, 200)
	yb.pressed.connect(func(): close(true))
	row.add_child(yb)
