class_name Stored
## Reading the game's data files, and keeping the saved sections of GameState whole.

## A data file (data/*.json); `missing` if it isn't there or isn't what it should be.
static func json(path: String, missing := {}) -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	return d if d is Dictionary else missing

## The section of GameState called `name`, with everything an old save may lack: version 1, the keys that hold
## dictionaries, those that hold lists, and the counts (from 0).
static func section(name: String, dicts: Array, lists: Array, counts: Array) -> Dictionary:
	var d = GameState.get(name)
	if not d is Dictionary:
		d = {}
		GameState.set(name, d)
	if not d.has("v"):
		d["v"] = 1
	for k in dicts:
		if not d.get(k) is Dictionary:
			d[k] = {}
	for k in lists:
		if not d.get(k) is Array:
			d[k] = []
	for k in counts:
		if not d.has(k):
			d[k] = 0
	return d
