extends CanvasLayer
## Visual novel runner. API contract in DESIGN.md §2.3. Owner: P1. (Stub by lead — P1 replaces.)

signal line_shown(speaker: String, text: String)
signal finished(script_id: String)
signal hook(name: String, args: Array)

var active := false

func play(script_id: String, label: String = "") -> void:
	await get_tree().process_frame
	finished.emit(script_id)

func say(speaker: String, text: String, expr: String = "") -> void:
	line_shown.emit(speaker, text)
	await get_tree().process_frame

func ask(prompt: String, options: Array, speaker: String = "") -> int:
	await get_tree().process_frame
	return 0

func show_char(id: String, expr: String = "neutral", pos: String = "center") -> void:
	pass

func hide_char(id: String) -> void:
	pass

func set_bg(id: String) -> void:
	pass
