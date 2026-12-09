extends Node
## All game audio.
##   Music     res://audio/music/<song>.ogg — public-domain / CC0 tracks, see
##             CREDITS.md. No music is synthesized.
##   Ambience  res://audio/ambience/<bed>.ogg — looping CC0 field recordings,
##             layered under the music per map ("ambience" in the map data).
##   Foley     res://audio/sfx/*.ogg — Kenney RPG Audio (CC0): footsteps,
##             pages, cloth, clock. Picked at random from variants and pitch-
##             varied so repeats don't sound mechanical.
##   UI/voice  tiny synthesized blips (menu ticks, text voices). These are
##             sound design, not music, and each speaker gets their own
##             timbre the way they'd get their own handwriting.

const RATE := 22050

## Synthesized UI sounds: name: [[f_start, f_end, seconds, wave, volume], ...]
const SYNTH := {
	"select": [[660, 990, 0.05, "square", 0.18]],
	"move": [[520, 520, 0.025, "square", 0.10]],
	"back": [[500, 300, 0.06, "square", 0.16]],
	"hit": [[300, 80, 0.12, "noise", 0.30]],
	"crit": [[900, 1500, 0.05, "square", 0.22], [300, 60, 0.15, "noise", 0.30]],
	"hurt": [[220, 90, 0.18, "square", 0.28]],
	"heal": [[520, 780, 0.08, "triangle", 0.26], [780, 1040, 0.1, "triangle", 0.26]],
	"graze": [[1400, 1800, 0.03, "triangle", 0.10]],
	"spare": [[523, 523, 0.08, "triangle", 0.26], [659, 659, 0.08, "triangle", 0.26], [784, 784, 0.18, "triangle", 0.26]],
	"save": [[392, 392, 0.1, "triangle", 0.26], [587, 587, 0.1, "triangle", 0.26], [784, 784, 0.25, "triangle", 0.26]],
	"encounter": [[200, 800, 0.12, "square", 0.22], [800, 800, 0.08, "square", 0.22]],
	"beam": [[120, 60, 0.35, "noise", 0.20]],
	"boom": [[160, 40, 0.3, "noise", 0.32]],
	"levelup": [[523, 523, 0.07, "square", 0.2], [659, 659, 0.07, "square", 0.2], [784, 784, 0.07, "square", 0.2], [1046, 1046, 0.2, "square", 0.2]],
	"death": [[400, 50, 0.9, "square", 0.25]],
	"warn": [[700, 700, 0.04, "square", 0.12]],
	"dissolve": [[900, 200, 0.6, "triangle", 0.18]],
}

## Recorded foley: name -> list of files (one picked at random).
const FILES := {
	"step": ["step_0", "step_1", "step_2", "step_3", "step_4"],
	"page": ["page_1", "page_2", "page_3"],
	"book_open": ["book_open"],
	"book_close": ["book_close"],
	"menu_open": ["menu_open"],
	"menu_close": ["menu_close"],
	"tick": ["tick"],
	"clock_fix": ["clock_fix"],
	"coins": ["coins"],
	"pickup": ["pickup"],
	"creak": ["creak"],
	"door": ["door"],
}

## Text voices: base waveform + base pitch. Pitch per speaker is set in
## the dialogue file; this is the "instrument".
const VOICES := {
	"default": ["square", 660.0],
	"soft": ["triangle", 740.0],     # Echo, Pip: memory-beings
	"low": ["square", 330.0],        # the Archivist, the Clockmaker
	"warm": ["triangle", 520.0],     # villagers
	"narrator": ["triangle", 440.0], # signs, descriptions
	"sketch": ["noise", 2200.0],     # the Unfinished: pencil on paper
}

## Footstep colour by tile: [pitch, volume_db offset]
const SURFACES := {
	".": [0.82, -7.0], "\"": [0.82, -7.0], ":": [0.9, -8.0],
	",": [1.0, -3.0], "f": [1.18, -2.0], "=": [0.7, -2.0],
	"p": [1.08, -5.0], "*": [1.6, -14.0],
}

var _synth_cache: Dictionary = {}
var _file_cache: Dictionary = {}
var _sfx_players: Array = []
var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _active: AudioStreamPlayer
var _ambience: AudioStreamPlayer
var current_song: String = ""
var current_ambience: String = ""
var _last_variant: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_sfx_players.append(p)
	_music_a = AudioStreamPlayer.new()
	_music_b = AudioStreamPlayer.new()
	_ambience = AudioStreamPlayer.new()
	add_child(_music_a)
	add_child(_music_b)
	add_child(_ambience)
	_active = _music_a


func _music_db() -> float:
	return linear_to_db(max(0.0001, float(SaveManager.setting("music", 0.7))))


func _sfx_db() -> float:
	return linear_to_db(max(0.0001, float(SaveManager.setting("sfx", 0.8))))


func _ambience_db() -> float:
	return linear_to_db(max(0.0001, float(SaveManager.setting("ambience", 0.8)))) - 4.0


# ------------------------------------------------------------------ effects

func _free_player() -> AudioStreamPlayer:
	for p in _sfx_players:
		if not p.playing:
			return p
	return null


func play_sfx(sfx_name: String, pitch: float = 1.0, volume_offset: float = 0.0) -> void:
	var stream: AudioStream = null
	if FILES.has(sfx_name):
		stream = _pick_file(sfx_name)
	elif SYNTH.has(sfx_name):
		if not _synth_cache.has(sfx_name):
			_synth_cache[sfx_name] = _render(SYNTH[sfx_name])
		stream = _synth_cache[sfx_name]
	if stream == null:
		return
	var p := _free_player()
	if p == null:
		return
	p.stream = stream
	p.pitch_scale = pitch
	p.volume_db = _sfx_db() + volume_offset
	p.play()


func _pick_file(group: String) -> AudioStream:
	var options: Array = FILES[group]
	var i := randi() % options.size()
	if options.size() > 1 and i == _last_variant.get(group, -1):
		i = (i + 1) % options.size()  # never the same variant twice in a row
	_last_variant[group] = i
	var path := "res://audio/sfx/%s.ogg" % options[i]
	if not _file_cache.has(path):
		_file_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _file_cache[path]


func footstep(tile: String) -> void:
	var s: Array = SURFACES.get(tile, [1.0, -4.0])
	play_sfx("step", float(s[0]) * randf_range(0.92, 1.08), float(s[1]))
	if tile == "=" and randf() < 0.25:
		play_sfx("creak", randf_range(0.9, 1.1), -10.0)


func voice(kind: String, pitch: float) -> void:
	## One text blip in a speaker's voice.
	var key := "voice_" + kind
	if not _synth_cache.has(key):
		var v: Array = VOICES.get(kind, VOICES["default"])
		var f: float = v[1]
		_synth_cache[key] = _render([[f, f * 0.96, 0.035, v[0], 0.12 if v[0] != "noise" else 0.05]])
	var p := _free_player()
	if p == null:
		return
	p.stream = _synth_cache[key]
	p.pitch_scale = pitch * randf_range(0.97, 1.03)
	p.volume_db = _sfx_db() - 2.0
	p.play()


# -------------------------------------------------------------------- music

func play_music(song: String, fade: float = 0.8) -> void:
	if song == current_song:
		return
	current_song = song
	var stream: AudioStream = _load_loop("res://audio/music/%s.ogg" % song)
	var old := _active
	_active = _music_b if _active == _music_a else _music_a
	_active.stream = stream
	_active.volume_db = -60.0
	if stream:
		_active.play()
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_active, "volume_db", _music_db(), fade)
	if old.playing:
		tw.tween_property(old, "volume_db", -60.0, fade)
		tw.chain().tween_callback(old.stop)


func stop_music(fade: float = 0.6) -> void:
	current_song = ""
	if _active and _active.playing:
		var p := _active
		var tw := create_tween()
		tw.tween_property(p, "volume_db", -60.0, fade)
		tw.tween_callback(p.stop)


func duck_music(amount_db: float, seconds: float) -> void:
	## Lower the music briefly (e.g. under an important line).
	if not _active or not _active.playing:
		return
	var tw := create_tween()
	tw.tween_property(_active, "volume_db", _music_db() - amount_db, 0.3)
	tw.tween_interval(seconds)
	tw.tween_property(_active, "volume_db", _music_db(), 0.8)


func play_ambience(bed: String, fade: float = 1.5) -> void:
	if bed == current_ambience:
		return
	current_ambience = bed
	var tw := create_tween()
	if _ambience.playing:
		tw.tween_property(_ambience, "volume_db", -60.0, fade * 0.5)
	tw.tween_callback(func():
		_ambience.stop()
		var s := _load_loop("res://audio/ambience/%s.ogg" % bed) if bed != "" else null
		if s:
			_ambience.stream = s
			_ambience.volume_db = -60.0
			_ambience.play())
	tw.tween_property(_ambience, "volume_db", _ambience_db(), fade)


func _load_loop(path: String) -> AudioStream:
	if _file_cache.has(path):
		return _file_cache[path]
	var s: AudioStream = load(path) if ResourceLoader.exists(path) else null
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = true
	_file_cache[path] = s
	return s


func refresh_volume() -> void:
	if _active:
		_active.volume_db = _music_db()
	if _ambience and _ambience.playing:
		_ambience.volume_db = _ambience_db()


# ------------------------------------------------------------------ synthesis

static func _wave(kind: String, phase: float) -> float:
	match kind:
		"square":
			return 1.0 if fmod(phase, 1.0) < 0.5 else -1.0
		"triangle":
			var t := fmod(phase, 1.0)
			return 4.0 * t - 1.0 if t < 0.5 else 3.0 - 4.0 * t
		"noise":
			return randf() * 2.0 - 1.0
	return sin(phase * TAU)


func _render(segments: Array) -> AudioStreamWAV:
	var out := PackedFloat32Array()
	var phase := 0.0
	for seg in segments:
		var n := int(seg[2] * RATE)
		for i in n:
			var t := float(i) / n
			var f: float = lerp(float(seg[0]), float(seg[1]), t)
			phase += f / RATE
			var env := minf(1.0, i / 40.0) * (1.0 - t)  # short attack: no click
			out.append(_wave(seg[3], phase) * seg[4] * env)
	var bytes := PackedByteArray()
	bytes.resize(out.size() * 2)
	for i in out.size():
		bytes.encode_s16(i * 2, int(clampf(out[i], -1.0, 1.0) * 32000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = bytes
	return s
