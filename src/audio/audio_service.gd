class_name SoundBank
extends Node
## AudioService (autoload): plays short sound effects by event name.
##
## Sounds are synthesised in code at start-up: soft, low-passed tones and
## noise with gentle attacks, pitched slightly differently each play, so
## every hook makes a sound that isn't harsh. Stage 9 swaps in
## recorded effects by replacing entries in _streams; callers do not change.
##
## Each event is rate-limited so a busy battle never turns into a wall of
## noise, and a small pool of players is reused.

const MIX_RATE: int = 22050
const POOL_SIZE: int = 10
## The same event will not restart within this many seconds.
const MIN_GAP: float = 0.06
const BUS_VOLUME_DB: float = -12.0
## Each play is pitched by up to this much either way, so repeats don't grate.
const PITCH_JITTER: float = 0.04
## Attack time in seconds: long enough that nothing clicks.
const ATTACK: float = 0.012
## Low-pass cut-offs (Hz) that take the edge off tones and noise.
const TONE_CUTOFF: float = 2600.0
const NOISE_CUTOFF: float = 1100.0

## event: [wave, start Hz, end Hz, seconds, volume 0..1, noise 0..1]
## wave: 0 sine, 1 soft square, 2 soft saw, 3 triangle, 4 bell (sine with a
## quiet octave and fifth). Tones are rounded and low-passed (see
## _synthesise), so even the square and saw sound soft.
const RECIPES: Dictionary = {
	&"summon": [4, 330.0, 660.0, 0.32, 0.45, 0.0],
	&"merge": [4, 440.0, 880.0, 0.38, 0.45, 0.0],
	&"merge_burst": [4, 392.0, 1046.0, 0.55, 0.5, 0.04],
	&"bolt": [0, 620.0, 420.0, 0.09, 0.22, 0.05],
	&"lob": [0, 260.0, 130.0, 0.16, 0.32, 0.15],
	&"zap": [3, 700.0, 460.0, 0.12, 0.18, 0.25],
	&"pulse": [0, 160.0, 70.0, 0.24, 0.4, 0.08],
	&"beam": [0, 740.0, 880.0, 0.14, 0.16, 0.0],
	&"splash": [0, 140.0, 60.0, 0.26, 0.35, 0.4],
	&"thunder": [0, 90.0, 45.0, 0.38, 0.38, 0.55],
	&"kill": [4, 520.0, 390.0, 0.14, 0.22, 0.05],
	&"core_hit": [3, 180.0, 80.0, 0.42, 0.45, 0.15],
	&"ability_pyra": [0, 200.0, 80.0, 0.6, 0.45, 0.45],
	&"ability_glacien": [4, 880.0, 660.0, 0.6, 0.3, 0.1],
	&"ability_volt": [3, 500.0, 900.0, 0.45, 0.25, 0.25],
	&"ability_thorn": [3, 140.0, 220.0, 0.5, 0.4, 0.2],
	&"ability_aegis": [4, 330.0, 494.0, 0.6, 0.42, 0.0],
	&"ability_solara": [4, 523.0, 784.0, 0.7, 0.38, 0.0],
}

var muted: bool = false

var _streams: Dictionary = {}  # event -> AudioStream
var _players: Array[AudioStreamPlayer] = []
var _next_player: int = 0
var _last_played: Dictionary = {}  # event -> seconds
var _plays: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for event: StringName in RECIPES:
		_streams[event] = _synthesise(RECIPES[event])
	for i in POOL_SIZE:
		var player := AudioStreamPlayer.new()
		player.volume_db = BUS_VOLUME_DB
		add_child(player)
		_players.append(player)


func has_event(event: StringName) -> bool:
	return _streams.has(event)


## Total sounds started (for tests).
func play_count() -> int:
	return _plays


## Plays a sound effect. Unknown events are reported once in debug builds.
func play(event: StringName) -> void:
	if muted or _players.is_empty():
		return
	var stream: AudioStream = _streams.get(event)
	if stream == null:
		push_warning("AudioService: no sound for event '%s'" % event)
		_streams[event] = null
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_last_played.get(event, -1.0)) < MIN_GAP:
		return
	_last_played[event] = now
	var player := _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	player.stream = stream
	player.pitch_scale = 1.0 + randf_range(-PITCH_JITTER, PITCH_JITTER)
	player.play()
	_plays += 1


func _synthesise(recipe: Array) -> AudioStreamWAV:
	var wave: int = recipe[0]
	var f0: float = recipe[1]
	var f1: float = recipe[2]
	var seconds: float = recipe[3]
	var volume: float = recipe[4]
	var noise_mix: float = recipe[5]
	var count := int(seconds * MIX_RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(recipe)
	var phase := 0.0
	var tone_lp := 0.0
	var noise_lp := 0.0
	var tone_alpha := 1.0 - exp(-TAU * TONE_CUTOFF / MIX_RATE)
	var noise_alpha := 1.0 - exp(-TAU * NOISE_CUTOFF / MIX_RATE)
	var attack := ATTACK / maxf(seconds, 0.001)
	for i in count:
		var t := float(i) / count
		# Glide on a curve so pitch sweeps ease out instead of snapping.
		var freq := lerpf(f0, f1, 1.0 - pow(1.0 - t, 2.0))
		phase = fmod(phase + freq / MIX_RATE, 1.0)
		var tone := 0.0
		match wave:
			1:  # rounded square
				tone = tanh(sin(phase * TAU) * 2.5) * 0.8
			2:  # soft saw: first three harmonics only
				tone = (sin(phase * TAU) + sin(phase * TAU * 2.0) * 0.35 + sin(phase * TAU * 3.0) * 0.15) * 0.7
			3:
				tone = 1.0 - 4.0 * absf(phase - 0.5)
			4:  # bell
				tone = sin(phase * TAU) * 0.75 + sin(phase * TAU * 2.0) * 0.18 * (1.0 - t) + sin(phase * TAU * 1.5) * 0.1
			_:
				tone = sin(phase * TAU)
		tone_lp += (tone - tone_lp) * tone_alpha
		noise_lp += (rng.randf_range(-1.0, 1.0) - noise_lp) * noise_alpha
		var sample := lerpf(tone_lp, noise_lp * 1.8, noise_mix)
		# Gentle attack, smooth exponential decay with a soft tail.
		var envelope := smoothstep(0.0, attack, t) * exp(-4.0 * t) * (1.0 - t)
		var value := clampi(int(sample * envelope * volume * 32767.0), -32768, 32767)
		data.encode_s16(i * 2, value)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.stereo = false
	stream.data = data
	return stream
