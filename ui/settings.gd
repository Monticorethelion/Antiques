class_name PatinaSettings
extends RefCounted
## Player settings persisted in user://settings.cfg. Static API — no instance needed.
##   PatinaSettings.text_speed  (0..1, 1 = instant)    PatinaSettings.chars_per_second()
##   PatinaSettings.large_text  (Larger story text)  PatinaSettings.story_size(27)  -> the size to draw story text at
##   PatinaSettings.music_volume / sfx_volume (0..1)   PatinaSettings.save()  (also applies + emits Palette.settings_changed)

const PATH := "user://settings.cfg"

static var text_speed: float = 0.55
static var auto_delay: float = 0.5      # 0 = quick, 1 = leisurely
static var large_text := false
static var music_volume: float = 0.8
static var sfx_volume: float = 0.8
static var _loaded := false

static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var cf := ConfigFile.new()
	if cf.load(PATH) == OK:
		text_speed = clampf(float(cf.get_value("text", "speed", text_speed)), 0.0, 1.0)
		auto_delay = clampf(float(cf.get_value("text", "auto_delay", auto_delay)), 0.0, 1.0)
		large_text = bool(cf.get_value("text", "large", large_text))
		music_volume = clampf(float(cf.get_value("audio", "music", music_volume)), 0.0, 1.0)
		sfx_volume = clampf(float(cf.get_value("audio", "sfx", sfx_volume)), 0.0, 1.0)

static func save() -> void:
	var cf := ConfigFile.new()
	cf.set_value("text", "speed", text_speed)
	cf.set_value("text", "auto_delay", auto_delay)
	cf.set_value("text", "large", large_text)
	cf.set_value("audio", "music", music_volume)
	cf.set_value("audio", "sfx", sfx_volume)
	cf.save(PATH)
	apply()

## Characters revealed per second by the typewriter. Returns 0 for "instant".
static func chars_per_second() -> float:
	ensure_loaded()
	if text_speed >= 0.99:
		return 0.0
	return lerpf(16.0, 120.0, pow(text_speed, 1.4))

static func speed_label() -> String:
	if text_speed >= 0.99:
		return "Instant"
	if text_speed > 0.62:
		return "Fast"
	if text_speed > 0.3:
		return "Normal"
	return "Slow"

## Font size for story text (dialogue, choices, the Log, what friends say): `base` as designed, or a
## quarter larger with "Larger story text" on. Palette.settings_changed fires when that changes.
static func story_size(base: int) -> int:
	ensure_loaded()
	return roundi(base * 1.25) if large_text else base

## Seconds Auto mode waits after a line, given its length.
static func auto_wait(chars: int) -> float:
	ensure_loaded()
	return lerpf(0.6, 2.2, auto_delay) + chars * lerpf(0.012, 0.04, auto_delay)

## Ensures "Music" and "SFX" buses exist and sets their volumes.
static func apply() -> void:
	_bus("Music", music_volume)
	_bus("SFX", sfx_volume)
	var ml = Engine.get_main_loop()
	if ml is SceneTree and ml.root.has_node("Palette"):
		ml.root.get_node("Palette").emit_signal("settings_changed")

static func _bus(name: String, vol: float) -> void:
	var idx := AudioServer.get_bus_index(name)
	if idx == -1:
		AudioServer.add_bus()
		idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, name)
		AudioServer.set_bus_send(idx, "Master")
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(vol, 0.0001)))
	AudioServer.set_bus_mute(idx, vol <= 0.001)
