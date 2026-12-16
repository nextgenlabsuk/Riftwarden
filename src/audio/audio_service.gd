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

## Layered combat sounds (Luke's sound brief, 16 Dec 2026): each is several
## RECIPES-style layers, [start delay s, recipe], mixed into one clip.
const LAYERED: Dictionary = {
	# Tinkerer Pip: brisk metallic clink + tiny spark zap.
	&"wrench_attack": [[0.0, [4, 1760.0, 1480.0, 0.14, 0.32, 0.0]], [0.0, [3, 2400.0, 2200.0, 0.05, 0.1, 0.2]],
		[0.035, [3, 900.0, 1500.0, 0.08, 0.16, 0.35]]],
	# Bellows Brute: low punchy thump + steam hiss burst.
	&"steam_slam": [[0.0, [0, 120.0, 42.0, 0.28, 0.55, 0.1]], [0.04, [0, 300.0, 300.0, 0.38, 0.22, 1.0]]],
	# Bramble Hound: quick snap / bite + light rustle.
	&"vine_snap": [[0.0, [3, 520.0, 190.0, 0.07, 0.38, 0.45]], [0.05, [0, 400.0, 400.0, 0.22, 0.16, 0.95]]],
	# Sporeling: bouncy bubbly pop + soft chime.
	&"spore_pop": [[0.0, [0, 260.0, 820.0, 0.09, 0.4, 0.0]], [0.05, [0, 520.0, 1040.0, 0.07, 0.22, 0.0]],
		[0.07, [4, 1318.0, 1318.0, 0.32, 0.18, 0.0]]],
	# Hex Scribe: mystical arpeggio + subtle low sweep.
	&"hex_cast": [[0.0, [0, 240.0, 110.0, 0.6, 0.2, 0.0]], [0.0, [4, 659.0, 659.0, 0.26, 0.18, 0.0]],
		[0.07, [4, 784.0, 784.0, 0.26, 0.18, 0.0]], [0.14, [4, 988.0, 988.0, 0.26, 0.16, 0.0]],
		[0.21, [4, 1318.0, 1318.0, 0.34, 0.15, 0.0]]],
	# Any enemy taking a hit: short impact thud / pop.
	&"enemy_hit": [[0.0, [0, 210.0, 85.0, 0.1, 0.42, 0.3]]],
	&"enemy_hit_crit": [[0.0, [0, 230.0, 80.0, 0.14, 0.45, 0.35]], [0.01, [4, 1046.0, 1175.0, 0.18, 0.2, 0.0]]],
	# The Rift Portal: soft low purple hum / pulse.
	&"rift_pulse": [[0.0, [0, 68.0, 92.0, 0.9, 0.42, 0.0]], [0.0, [3, 136.0, 122.0, 0.9, 0.1, 0.0]],
		[0.12, [4, 392.0, 370.0, 0.6, 0.06, 0.0]]],
}
## Per-event pitch jitter that overrides PITCH_JITTER (rapid hits stay lively).
const JITTER: Dictionary = {&"enemy_hit": 0.08, &"enemy_hit_crit": 0.08}
## Per-event minimum gaps that override MIN_GAP.
const GAPS: Dictionary = {&"enemy_hit": 0.05, &"rift_pulse": 0.6}
## Each card's own attack sound; other cards use their attack kind's sound.
const CARD_ATTACKS: Dictionary = {
	"ig_tinkerer_pip": &"wrench_attack", "ig_bellows_brute": &"steam_slam", "vw_bramble_hound": &"vine_snap",
	"vw_sporeling": &"spore_pop", "ac_hex_scribe": &"hex_cast",
}
## Layered clips are scaled down to at most this peak (0..1).
const LAYER_PEAK: float = 0.5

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
	for event: StringName in LAYERED:
		_streams[event] = _synthesise_layers(LAYERED[event])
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
	if now - float(_last_played.get(event, -1.0)) < float(GAPS.get(event, MIN_GAP)):
		return
	_last_played[event] = now
	var player := _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	player.stream = stream
	var jitter := float(JITTER.get(event, PITCH_JITTER))
	player.pitch_scale = 1.0 + randf_range(-jitter, jitter)
	player.play()
	_plays += 1


## The attack sound for a card: its own when it has one, else by attack kind.
static func attack_event(card_id: String, kind: String) -> StringName:
	if CARD_ATTACKS.has(card_id):
		return CARD_ATTACKS[card_id]
	for word: String in ["lightning", "arc", "zap"]:
		if kind.contains(word):
			return &"zap"
	for word: String in ["laser", "lance", "sonic", "ring", "beam"]:
		if kind.contains(word):
			return &"beam"
	for word: String in ["cannon", "spore", "puffball", "orb", "lob"]:
		if kind.contains(word):
			return &"lob"
	return &"bolt"


## Mixes [delay, recipe] layers into one clip, scaled to LAYER_PEAK at most.
func _synthesise_layers(layers: Array) -> AudioStreamWAV:
	var mix := PackedFloat32Array()
	for layer: Array in layers:
		var start := int(float(layer[0]) * MIX_RATE)
		var clip := _synthesise(layer[1] as Array).data
		var count := clip.size() / 2
		if mix.size() < start + count:
			mix.resize(start + count)
		for i in count:
			mix[start + i] += clip.decode_s16(i * 2) / 32767.0
	var peak := 0.0
	for value in mix:
		peak = maxf(peak, absf(value))
	var gain := minf(1.0, LAYER_PEAK / maxf(peak, 0.0001))
	var data := PackedByteArray()
	data.resize(mix.size() * 2)
	for i in mix.size():
		data.encode_s16(i * 2, clampi(int(mix[i] * gain * 32767.0), -32768, 32767))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.stereo = false
	stream.data = data
	return stream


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
