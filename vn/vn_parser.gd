class_name VNParser
extends RefCounted
## Parses the .vn script format (DESIGN.md §2.3) into a flat command list + label table.
##   var s := VNParser.parse(text)  ->  {cmds: Array[Dictionary], labels: {name: index}, errors: Array[String]}
## Each command is a Dictionary with "t" (type) and "line" (1-based source line).

const POSITIONS := ["farleft", "left", "center", "right", "farright"]
const DEPTHS := ["close", "far", "normal"]
## First words that make a line a command (everything else is dialogue / narration).
const COMMANDS := ["label", "bg", "show", "hide", "choice", "jump", "if", "set", "rel", "money", "call",
	"wait", "sfx", "end", "shake", "hop", "lean", "zoom"]

static var _re_say: RegEx
static var _re_opt: RegEx
static var _re_rel: RegEx
static var _re_comment: RegEx
static var _re_bracket: RegEx
static var _re_comment_say: RegEx

static func _init_re() -> void:
	if _re_say:
		return
	_re_say = RegEx.create_from_string("^([A-Za-z_][A-Za-z0-9_]*)(?:\\[([A-Za-z_]+)\\])?\\s*:\\s*(.*)$")
	_re_opt = RegEx.create_from_string("^\"((?:[^\"\\\\]|\\\\.)*)\"\\s*(?:->\\s*([A-Za-z0-9_]+))?\\s*(.*)$")
	_re_rel = RegEx.create_from_string("^([A-Za-z_][A-Za-z0-9_]*)\\s*([+-])\\s*(\\d+)$")
	_re_comment = RegEx.create_from_string("\\s+#\\s.*$|\\s+#$")
	_re_comment_say = RegEx.create_from_string("\\s{2,}#\\s.*$")
	_re_bracket = RegEx.create_from_string("\\[([^\\]]+)\\]")

static func parse(text: String) -> Dictionary:
	_init_re()
	var cmds: Array = []
	var labels := {}
	var errors: Array = []
	var lines := text.split("\n")
	var i := 0
	while i < lines.size():
		var raw: String = lines[i]
		var ln := i + 1
		i += 1
		var s := _strip(raw)
		if s == "":
			continue
		var word := s.get_slice(" ", 0)
		var rest := s.substr(word.length()).strip_edges()
		if word == "choice":
			var c := {"t": "choice", "prompt": "", "speaker": "", "options": [], "line": ln}
			if rest != "":
				var pm := _re_say.search(rest)
				if pm and not rest.begins_with("\""):
					c.speaker = pm.get_string(1)
					c.prompt = _unquote(pm.get_string(3))
				else:
					c.prompt = _unquote(rest)
			while i < lines.size():
				var os := _strip(lines[i])
				if os == "":
					i += 1
					continue
				if not os.begins_with("\""):
					break
				var opt := _parse_option(os, i + 1, errors)
				if not opt.is_empty():
					c.options.append(opt)
				i += 1
			if c.options.is_empty():
				errors.append("line %d: choice without options" % ln)
			cmds.append(c)
			continue
		var cmd := parse_line(s, ln, errors)
		if cmd.is_empty():
			continue
		if cmd.t == "label":
			labels[cmd.name] = cmds.size()
		cmds.append(cmd)
	return {"cmds": cmds, "labels": labels, "errors": errors}

## Strips whitespace and trailing comments. A trailing comment is only recognised outside double
## quotes; on dialogue / narration lines it also needs two or more spaces before the '#', so a
## " # " inside spoken text survives ("Lot # 12 is yours").
static func _strip(raw: String) -> String:
	var s := raw.strip_edges()
	if s.begins_with("#") or s.begins_with("//"):
		return ""
	if not "#" in s:
		return s
	var word := s.get_slice(" ", 0)
	var is_cmd := word in COMMANDS
	var re := _re_comment if is_cmd else _re_comment_say
	# blank out quoted spans so a '#' inside quotes never matches, then cut at the match
	var masked := ""
	var inq := false
	for i in s.length():
		var ch := s[i]
		if ch == "\"" and (i == 0 or s[i - 1] != "\\"):
			inq = not inq
			masked += "_"
		else:
			masked += "_" if inq else ch
	var m := re.search(masked)
	if m:
		s = s.substr(0, m.get_start())
	return s.strip_edges()

static func _unquote(s: String) -> String:
	s = s.strip_edges()
	if s.length() >= 2 and s.begins_with("\"") and s.ends_with("\""):
		s = s.substr(1, s.length() - 2)
	return s.replace("\\\"", "\"")

static func _parse_option(s: String, ln: int, errors: Array) -> Dictionary:
	var m := _re_opt.search(s)
	if m == null:
		errors.append("line %d: bad choice option: %s" % [ln, s])
		return {}
	var opt := {"text": m.get_string(1).replace("\\\"", "\""), "target": m.get_string(2), "conds": [], "effects": [], "line": ln}
	for bm in _re_bracket.search_all(m.get_string(3)):
		var inner := bm.get_string(1).strip_edges()
		if inner.begins_with("if "):
			opt.conds.append(inner.substr(3).strip_edges())
		elif inner.begins_with("jump "):
			opt.target = inner.substr(5).strip_edges()
		else:
			var e := parse_line(inner, ln, errors)
			if not e.is_empty():
				opt.effects.append(e)
	return opt

## Parses a single non-choice line. Returns {} for blank/comment lines.
static func parse_line(s: String, ln: int = 0, errors: Array = []) -> Dictionary:
	_init_re()
	var word := s.get_slice(" ", 0)
	var rest := s.substr(word.length()).strip_edges()
	var toks := rest.split(" ", false)
	match word:
		"label":
			return {"t": "label", "name": rest, "line": ln}
		"bg":
			var c := {"t": "bg", "id": toks[0] if toks.size() > 0 else "none", "time": 0.6, "line": ln}
			if toks.size() > 1 and toks[1].is_valid_float():
				c.time = float(toks[1])
			return c
		"show":
			if toks.is_empty():
				errors.append("line %d: show needs a character id" % ln)
				return {}
			var c := {"t": "show", "id": toks[0], "expr": "", "pos": "", "depth": "", "line": ln}
			for k in range(1, toks.size()):
				var tk: String = toks[k]
				if tk in POSITIONS:
					c.pos = tk
				elif tk in DEPTHS:
					c.depth = tk
				elif tk != "at":
					c.expr = tk
			return c
		"shake", "hop", "lean":
			# shake [id|screen] [strength] | hop id [strength] | lean id [amount] [hold_seconds]
			var c := {"t": word, "id": "", "amount": 1.0, "line": ln}
			var nums: Array = []
			for tk in toks:
				if tk.is_valid_float():
					nums.append(float(tk))
				else:
					c.id = tk
			if nums.size() > 0:
				c.amount = nums[0]
			if nums.size() > 1:
				c.hold = nums[1]
			if word != "shake" and c.id == "":
				errors.append("line %d: %s needs a character id" % [ln, word])
				return {}
			return c
		"zoom":
			# zoom 1.15 vivian [time]  |  zoom vivian 1.15  |  zoom 1  |  zoom reset
			var c := {"t": "zoom", "id": "", "amount": 1.0, "line": ln}
			var nums: Array = []
			for tk in toks:
				if tk.is_valid_float():
					nums.append(float(tk))
				elif tk in ["reset", "out"]:
					nums = [1.0]
				else:
					c.id = tk
			if nums.size() > 0:
				c.amount = nums[0]
			if nums.size() > 1:
				c.time = nums[1]
			return c
		"hide":
			return {"t": "hide", "id": toks[0] if toks.size() > 0 else "all", "line": ln}
		"jump":
			return {"t": "jump", "target": rest, "line": ln}
		"if":
			var parts := rest.split("->", true, 1)
			if parts.size() < 2:
				parts = rest.split(" jump ", true, 1)
			if parts.size() < 2:
				errors.append("line %d: if needs '-> label'" % ln)
				return {}
			return {"t": "if", "cond": parts[0].strip_edges(), "target": parts[1].strip_edges(), "line": ln}
		"set":
			var kv := rest.split("=", true, 1)
			var key := kv[0].strip_edges().trim_prefix("flag:")
			var val: Variant = true
			if kv.size() > 1:
				val = parse_value(kv[1].strip_edges())
			return {"t": "set", "key": key, "value": val, "line": ln}
		"rel":
			var m := _re_rel.search(rest.replace(" ", ""))
			if m == null:
				errors.append("line %d: rel expects 'id+N' or 'id-N'" % ln)
				return {}
			var d := int(m.get_string(3)) * (-1 if m.get_string(2) == "-" else 1)
			return {"t": "rel", "id": m.get_string(1), "delta": d, "line": ln}
		"money":
			var v := rest.replace(" ", "").replace("$", "")
			if not v.is_valid_int():
				errors.append("line %d: money expects +N / -N" % ln)
				return {}
			return {"t": "money", "delta": int(v), "line": ln}
		"call":
			return {"t": "call", "name": toks[0] if toks.size() > 0 else "", "args": Array(toks.slice(1)), "line": ln}
		"wait":
			return {"t": "wait", "sec": float(rest) if rest.is_valid_float() else 0.5, "line": ln}
		"sfx":
			return {"t": "sfx", "name": rest, "line": ln}
		"end":
			return {"t": "end", "line": ln}
	# dialogue / narration
	if s.begins_with("\""):
		return {"t": "say", "who": "", "expr": "", "text": _unquote(s), "line": ln}
	var m := _re_say.search(s)
	if m and _is_speaker(m.get_string(1)):
		var who := m.get_string(1)
		if who == "narrator":
			who = ""
		return {"t": "say", "who": who, "expr": m.get_string(2), "text": m.get_string(3).strip_edges(), "line": ln}
	return {"t": "say", "who": "", "expr": "", "text": s, "line": ln}

## Speaker ids are lower-case cast ids (plus "you" / "narrator"), so an unquoted narration line such
## as "Note: the clock is fast." is not mistaken for dialogue.
static func _is_speaker(w: String) -> bool:
	if w in ["you", "narrator"]:
		return true
	if Engine.get_main_loop() and Palette.cast.has(w):
		return true
	return w == w.to_lower()

static func parse_value(v: String) -> Variant:
	if v == "true":
		return true
	if v == "false":
		return false
	if v.is_valid_int():
		return int(v)
	if v.is_valid_float():
		return float(v)
	return _unquote(v)

## Evaluates a condition string against GameState:
##   flag:x  |  !flag:x  |  flag:x=1  |  flag:x>=2  |  rel:dot>=3  |  friend:ike>=3 (rw12 tier)  |  money>=100  |  rep>=20  |  day>3
##   lk_afford:<larkspur piece id>  (rw8: you could buy it back right now at the registry's price)
static func eval_cond(cond: String) -> bool:
	cond = cond.strip_edges()
	var neg := false
	if cond.begins_with("!"):
		neg = true
		cond = cond.substr(1).strip_edges()
	elif cond.begins_with("not "):
		neg = true
		cond = cond.substr(4).strip_edges()
	var op := ""
	var lhs := cond
	var rhs := ""
	for o in [">=", "<=", "!=", "==", ">", "<", "="]:
		var at := cond.find(o)
		if at > 0:
			op = o
			lhs = cond.substr(0, at).strip_edges()
			rhs = cond.substr(at + o.length()).strip_edges()
			break
	var val: Variant = _resolve(lhs)
	var res := false
	if op == "":
		res = _truthy(val)
	else:
		var r: Variant = parse_value(rhs)
		if (typeof(r) == TYPE_INT or typeof(r) == TYPE_FLOAT):
			var a := float(val) if (typeof(val) == TYPE_INT or typeof(val) == TYPE_FLOAT) else (1.0 if val == true else 0.0)
			var b := float(r)
			match op:
				">=": res = a >= b
				"<=": res = a <= b
				">": res = a > b
				"<": res = a < b
				"!=": res = a != b
				_: res = is_equal_approx(a, b)
		else:
			var eq := str(val) == str(r)
			res = (not eq) if op == "!=" else eq
	return res != neg

static func _truthy(v: Variant) -> bool:
	if v == null:
		return false
	match typeof(v):
		TYPE_BOOL: return v
		TYPE_INT, TYPE_FLOAT: return v != 0
		TYPE_STRING: return v != "" and v != "0" and v != "false"
	return true

static func _resolve(k: String) -> Variant:
	# rw8: lk_afford:<piece id> = the piece is elsewhere and you could pay its buy-back price right now
	if k.begins_with("lk_afford:"):
		var r: Dictionary = GameState.lark().chains().route(k.substr(10))
		return not r.is_empty() and str(r.get("kind", "")) == "buy" and GameState.money >= int(r.get("price", 0))
	if k.begins_with("flag:"):
		return GameState.flag(k.substr(5))
	if k.begins_with("rel:"):
		return int(GameState.relationships.get(k.substr(4), 0))
	# rw12: friend:<npc> = the friendship tier (-1 rival, 0 Acquaintance .. 4 Kindred spirit)
	if k.begins_with("friend:"):
		return GameState.friend_tier(k.substr(7))
	match k:
		"money": return GameState.money
		"rep", "reputation": return GameState.reputation
		"day": return GameState.day
		"week": return (GameState.day - 1) / 7 + 1
	return GameState.flag(k)
