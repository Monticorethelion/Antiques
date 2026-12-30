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
	var r = await PModal.result_of(d)
	return r == true

func _build() -> void:
	panel_size = Vector2(600, 0)
	body.add_child(heading(title_text, 32))
	body.add_child(ornament())
	if body_text != "":
		body.add_child(para("[center]" + body_text + "[/center]", PatinaSettings.story_size(22), 520))
	Make.block(Vector2(0, 6), body)
	var row := Make.mid_row(22, body)
	if no_text != "":
		Make.button(BrassButton.make(no_text, "paper", 200), func(): close(false), row)
	Make.button(BrassButton.make(yes_text, yes_variant, 200), func(): close(true), row)
