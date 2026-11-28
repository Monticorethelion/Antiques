class_name PSfx
extends Node
## Procedural sound for the whole game: no audio files, every sound is synthesised once into an
## AudioStreamWAV and cached. Plays on the "SFX" / "Music" buses, so the Settings sliders work.
##   PSfx.play("click")                 # click, blip, page, chime, pop, coin, door_bell, error, whoosh
##   PSfx.play("blip", 1.2, -8.0)       # pitch scale, volume dB
##   PSfx.music("title")                # gentle looping music-box waltz; PSfx.music("") fades out
##   PSfx.has_sound("door_bell")        # VN `sfx <name>` uses this; unknown names stay silent
## The kit wires it up already: every FaceButton clicks, the VN typewriter blips (pitch per
## speaker), advancing turns a page, choices chime, ItemCard pops, money toasts ching.

const RATE := 22050
const POOL := 8
const SOUNDS := ["click", "blip", "page", "chime", "pop", "coin", "door_bell", "error", "whoosh"]

static var _cache: Dictionary = {}
static var _node: PSfx

var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _music: AudioStreamPlayer
var _music_id := ""
var _music_tw: Tween
var _task := -1

func _exit_tree() -> void:
	# never leave the synth thread running while the engine shuts down
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1

static func _inst() -> PSfx:
	if _node and is_instance_valid(_node):
		return _node
	var ml := Engine.get_main_loop()
	if not (ml is SceneTree):
		return null
	var tree := ml as SceneTree
	var n: PSfx = tree.root.get_node_or_null("PatinaSfx")
	if n == null:
		PatinaSettings.ensure_loaded()
		PatinaSettings.apply()
		n = PSfx.new()
		n.name = "PatinaSfx"
		n.process_mode = Node.PROCESS_MODE_ALWAYS
		tree.root.add_child.call_deferred(n)
		n._build()
	_node = n
	return n

func _build() -> void:
	for i in POOL:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_players.append(p)
	_music = AudioStreamPlayer.new()
	_music.bus = "Music"
	add_child(_music)

static func has_sound(id: String) -> bool:
	return id in SOUNDS

static func play(id: String, pitch: float = 1.0, db: float = 0.0) -> void:
	if not has_sound(id):
		return
	var n := _inst()
	if n == null:
		return
	var p: AudioStreamPlayer = n._players[n._next]
	n._next = (n._next + 1) % POOL
	p.stream = _stream(id)
	p.pitch_scale = pitch
	p.volume_db = db
	if p.is_inside_tree():
		p.play()
	else:
		p.ready.connect(p.play, CONNECT_ONE_SHOT)

## Starts (or cross-fades to) a looping music track. "" fades the music out.
static func music(id: String) -> void:
	var n := _inst()
	if n == null or id == n._music_id:
		return
	n._music_id = id
	if n._music_tw:
		n._music_tw.kill()
		n._music_tw = null
	if id == "":
		if n._music.playing:
			n._music_tw = (Engine.get_main_loop() as SceneTree).create_tween()
			n._music_tw.tween_property(n._music, "volume_db", -40.0, 0.6)
			n._music_tw.tween_callback(n._music.stop)
		return
	if _cache.has("music_" + id):
		_start_music(n, _cache["music_" + id])
	else:
		# synthesising ~40 s of music takes a moment: do it on a worker thread
		if DisplayServer.get_name() == "headless":
			return  # logic tests: no music synthesis
		if n._task >= 0:
			WorkerThreadPool.wait_for_task_completion(n._task)
		n._task = WorkerThreadPool.add_task(func():
			var w := _to_wav(_music_box(), true)
			(func():
				if n._task >= 0:
					WorkerThreadPool.wait_for_task_completion(n._task)
					n._task = -1
				_cache["music_" + id] = w
				if n._music_id == id:
					_start_music(n, w)).call_deferred())

static func _start_music(n: PSfx, s: AudioStreamWAV) -> void:
	if n._music_tw:
		n._music_tw.kill()
	n._music_tw = (Engine.get_main_loop() as SceneTree).create_tween()
	n._music_tw.tween_callback(func():
		n._music.stream = s
		n._music.volume_db = -40.0
		if n._music.is_inside_tree():
			n._music.play())
	n._music_tw.tween_property(n._music, "volume_db", -6.0, 1.6)

static func _stream(id: String) -> AudioStreamWAV:
	if _cache.has(id):
		return _cache[id]
	var w := _to_wav(_synth(id), false)
	_cache[id] = w
	return w

static func _to_wav(buf: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	var bytes := PackedByteArray()
	bytes.resize(buf.size() * 2)
	for i in buf.size():
		bytes.encode_s16(i * 2, int(clampf(buf[i], -1.0, 1.0) * 32000.0))
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = buf.size()
	return w

# --- synthesis ---------------------------------------------------------------

static func _buf(sec: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(sec * RATE))
	return b

## Adds a struck tone: sum of partials [ratio, amp], exponential decay, soft attack.
static func _tone(b: PackedFloat32Array, t0: float, freq: float, dur: float, amp: float, partials: Array, decay: float) -> void:
	var s0 := int(t0 * RATE)
	var n := mini(int(dur * RATE), b.size() - s0)
	var att := 0.004 * RATE
	for pi in partials:
		var w: float = TAU * freq * float(pi[0]) / RATE
		var a: float = amp * float(pi[1])
		var k: float = exp(-decay * (1.0 + float(pi[0]) * 0.35) / RATE)
		var env := 1.0
		for i in n:
			b[s0 + i] += sin(w * i) * a * env * minf(1.0, i / att)
			env *= k

static func _noise(b: PackedFloat32Array, t0: float, dur: float, amp: float, decay: float, lp: float, seed: int = 1) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var s0 := int(t0 * RATE)
	var n := mini(int(dur * RATE), b.size() - s0)
	var y := 0.0
	for i in n:
		y += (rng.randf_range(-1.0, 1.0) - y) * lp
		b[s0 + i] += y * amp * exp(-decay * i / RATE)

static func _synth(id: String) -> PackedFloat32Array:
	var b: PackedFloat32Array
	match id:
		"click":
			# small wooden tick, like a brass button on a desk
			b = _buf(0.08)
			_noise(b, 0.0, 0.03, 0.5, 160.0, 0.5, 3)
			_tone(b, 0.0, 1250.0, 0.07, 0.35, [[1.0, 1.0], [2.7, 0.3]], 70.0)
		"blip":
			# soft typewriter / quill tick for text (pitched per speaker by the caller)
			b = _buf(0.05)
			_tone(b, 0.0, 620.0, 0.05, 0.3, [[1.0, 1.0], [2.0, 0.25]], 90.0)
			_noise(b, 0.0, 0.012, 0.12, 300.0, 0.35, 5)
		"page":
			# paper rustle: filtered noise swelling then falling
			b = _buf(0.24)
			var rng := RandomNumberGenerator.new()
			rng.seed = 11
			var y := 0.0
			for i in b.size():
				var t := float(i) / b.size()
				y += (rng.randf_range(-1.0, 1.0) - y) * lerpf(0.15, 0.45, t)
				b[i] = y * 0.32 * sin(PI * pow(t, 0.6))
		"chime":
			b = _buf(0.9)
			_tone(b, 0.0, 1046.5, 0.9, 0.22, [[1.0, 1.0], [2.0, 0.3], [3.0, 0.1]], 5.0)
			_tone(b, 0.07, 1568.0, 0.8, 0.18, [[1.0, 1.0], [2.0, 0.25]], 5.5)
		"pop":
			# rising "ta-da" pop for item reveals
			b = _buf(0.35)
			var ph := 0.0
			for i in b.size():
				var t := float(i) / RATE
				ph += TAU * lerpf(380.0, 980.0, minf(1.0, t / 0.09)) / RATE
				b[i] = sin(ph) * 0.35 * exp(-t * 14.0) * minf(1.0, t / 0.004)
			_tone(b, 0.06, 1318.5, 0.29, 0.14, [[1.0, 1.0], [2.0, 0.2]], 9.0)
		"coin":
			b = _buf(0.6)
			_tone(b, 0.0, 1975.5, 0.6, 0.2, [[1.0, 1.0], [2.76, 0.35]], 7.0)
			_tone(b, 0.08, 2637.0, 0.5, 0.2, [[1.0, 1.0], [2.76, 0.3]], 7.0)
		"door_bell":
			# the shop-door bell: two jangles of an inharmonic brass bell
			b = _buf(1.6)
			var bell := [[1.0, 1.0], [2.32, 0.45], [4.25, 0.22], [5.4, 0.12]]
			_tone(b, 0.0, 1480.0, 1.6, 0.18, bell, 3.2)
			_tone(b, 0.11, 1760.0, 1.5, 0.14, bell, 3.4)
			_tone(b, 0.26, 1480.0, 1.34, 0.09, bell, 3.6)
		"error":
			b = _buf(0.3)
			_tone(b, 0.0, 220.0, 0.14, 0.3, [[1.0, 1.0], [2.0, 0.4], [3.0, 0.2]], 18.0)
			_tone(b, 0.13, 185.0, 0.17, 0.3, [[1.0, 1.0], [2.0, 0.4], [3.0, 0.2]], 16.0)
		"whoosh":
			b = _buf(0.45)
			var rng2 := RandomNumberGenerator.new()
			rng2.seed = 23
			var y2 := 0.0
			for i in b.size():
				var t := float(i) / b.size()
				y2 += (rng2.randf_range(-1.0, 1.0) - y2) * lerpf(0.05, 0.3, sin(PI * t))
				b[i] = y2 * 0.4 * sin(PI * t)
		_:
			b = _buf(0.01)
	return b

## A slow music-box waltz in F major (16 bars of 3/4 at 76 bpm, loops seamlessly).
## Each pitch is rendered once and mixed in, so the whole loop builds quickly.
static func _music_box() -> PackedFloat32Array:
	var beat := 60.0 / 76.0
	var bars := 16
	var b := _buf(beat * 3 * bars)
	var box := [[1.0, 1.0], [2.0, 0.18], [5.04, 0.04]]
	# chord per bar (MIDI): F Dm Bb C | F Am Bb C | F Dm Bb C | Dm Bb C F
	var chords := [[53, 57, 60], [50, 53, 57], [46, 50, 53], [48, 52, 55], [53, 57, 60], [45, 48, 52], [46, 50, 53], [48, 52, 55],
		[53, 57, 60], [50, 53, 57], [46, 50, 53], [48, 52, 55], [50, 53, 57], [46, 50, 53], [48, 52, 55], [53, 57, 60]]
	var melody := [
		[72, 0, 2], [69, 2, 1], [70, 3, 1], [72, 4, 2],
		[74, 6, 2], [72, 8, 1], [69, 9, 3],
		[70, 12, 2], [74, 14, 1], [72, 15, 1], [70, 16, 2],
		[69, 18, 3], [67, 21, 3],
		[72, 24, 2], [77, 26, 1], [76, 27, 1], [74, 28, 2],
		[72, 30, 2], [69, 32, 1], [72, 33, 3],
		[70, 36, 1], [69, 37, 1], [67, 38, 1], [74, 39, 1], [72, 40, 2],
		[65, 42, 3], [67, 45, 1], [69, 46, 2],
	]
	var notes := []   # [midi, start_beat, amp, decay]
	for bar in bars:
		var ch: Array = chords[bar]
		for k in 3:
			notes.append([ch[0] if k == 0 else ch[1 + (k - 1) % 2], bar * 3 + k, 0.07 if k == 0 else 0.045, 2.6])
	for m in melody:
		notes.append([m[0], m[1], 0.11, 1.7])
	var templates := {}
	var tlen := int(2.2 * RATE)
	for nt in notes:
		var key := "%d_%s" % [nt[0], nt[3]]
		if not templates.has(key):
			var tb := PackedFloat32Array()
			tb.resize(tlen)
			_tone(tb, 0.0, _midi(int(nt[0])), 2.2, 1.0, box, float(nt[3]))
			templates[key] = tb
		var tpl: PackedFloat32Array = templates[key]
		var s0 := int(float(nt[1]) * beat * RATE)
		var amp: float = nt[2]
		for i in tlen:
			# wrap around so notes ringing past the loop point continue at the start
			var j := (s0 + i) % b.size()
			b[j] += tpl[i] * amp
	return b

static func _midi(n: int) -> float:
	return 440.0 * pow(2.0, (n - 69) / 12.0)
