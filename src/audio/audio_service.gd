class_name SoundBank
extends Node
## AudioService (autoload): plays short sound effects by event name.
##
## Stage 3 sounds are synthesised in code at start-up (simple tones and
## noise bursts), so every hook already makes a sound. Stage 9 swaps in
## recorded effects by replacing entries in _streams; callers do not change.
##
## Each event is rate-limited so a busy battle never turns into a wall of
## noise, and a small pool of players is reused.

const MIX_RATE: int = 22050
const POOL_SIZE: int = 10
## The same event will not restart within this many seconds.
const MIN_GAP: float = 0.06
const BUS_VOLUME_DB: float = -8.0

## event: [wave, start Hz, end Hz, seconds, volume 0..1, noise 0..1]
## wave: 0 sine, 1 square, 2 saw, 3 triangle
const RECIPES: Dictionary = {
	&"summon": [3, 220.0, 660.0, 0.28, 0.5, 0.0],
	&"merge": [3, 440.0, 1320.0, 0.35, 0.5, 0.05],
	&"merge_burst": [3, 520.0, 1760.0, 0.5, 0.55, 0.12],
	&"bolt": [3, 880.0, 520.0, 0.08, 0.25, 0.1],
	&"lob": [0, 300.0, 120.0, 0.16, 0.35, 0.3],
	&"zap": [1, 1400.0, 700.0, 0.12, 0.18, 0.5],
	&"pulse": [0, 160.0, 60.0, 0.22, 0.45, 0.15],
	&"beam": [0, 1200.0, 1500.0, 0.12, 0.2, 0.0],
	&"splash": [0, 140.0, 50.0, 0.25, 0.4, 0.6],
	&"thunder": [2, 90.0, 40.0, 0.35, 0.4, 0.8],
	&"kill": [3, 520.0, 260.0, 0.12, 0.25, 0.2],
	&"core_hit": [1, 180.0, 70.0, 0.4, 0.5, 0.3],
	&"ability_pyra": [2, 200.0, 70.0, 0.6, 0.55, 0.7],
	&"ability_glacien": [0, 1800.0, 900.0, 0.6, 0.35, 0.3],
	&"ability_volt": [1, 600.0, 2000.0, 0.5, 0.3, 0.5],
	&"ability_thorn": [2, 120.0, 220.0, 0.5, 0.45, 0.4],
	&"ability_aegis": [3, 300.0, 600.0, 0.6, 0.5, 0.1],
	&"ability_solara": [0, 500.0, 1000.0, 0.7, 0.45, 0.0],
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
	for i in count:
		var t := float(i) / count
		var freq := lerpf(f0, f1, t)
		phase = fmod(phase + freq / MIX_RATE, 1.0)
		var tone := 0.0
		match wave:
			0:
				tone = sin(phase * TAU)
			1:
				tone = 1.0 if phase < 0.5 else -1.0
			2:
				tone = phase * 2.0 - 1.0
			3:
				tone = 1.0 - 4.0 * absf(phase - 0.5)
		var sample := lerpf(tone, rng.randf_range(-1.0, 1.0), noise_mix)
		# Fast attack, smooth decay.
		var envelope := minf(t * 40.0, 1.0) * pow(1.0 - t, 2.0)
		var value := clampi(int(sample * envelope * volume * 32767.0), -32768, 32767)
		data.encode_s16(i * 2, value)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.stereo = false
	stream.data = data
	return stream
