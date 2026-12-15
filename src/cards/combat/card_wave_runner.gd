class_name CardWaveRunner
extends RefCounted
## Sends a world stage's waves into a CardBattle: a countdown, then the
## wave's enemies one by one, then a short break. Winning means clearing every
## wave with lives left.
##
## Every number comes from data/world/world.json: the wave rules ("waves"),
## the stage's minion pool, miniboss rotation, bosses and difficulty, and each
## enemy's hp multiplier, speed and mana reward.

signal wave_started(wave: int, is_boss_wave: bool)
signal wave_cleared(wave: int)
signal all_waves_cleared()

enum Phase { PREPARING, SPAWNING, FIGHTING, BETWEEN, VICTORY, DEFEAT }

var battle: CardBattle
var world: WorldData
var stage: Dictionary = {}
var wave_count: int = 30
var wave: int = 0
var phase: Phase = Phase.PREPARING
var countdown: float = 12.0

var _queue: Array[Dictionary] = []
var _spawn_timer: float = 0.0


## `stage_id` picks the world stage (default: the first). `waves` overrides
## the total wave count (tests); 0 uses world.json.
func _init(card_battle: CardBattle, world_data: WorldData = null, stage_id: String = "", waves: int = 0) -> void:
	battle = card_battle
	world = world_data if world_data != null else WorldData.load_default()
	stage = world.get_stage(stage_id) if not stage_id.is_empty() else {}
	if stage.is_empty() and not world.stages.is_empty():
		stage = world.stages[0]
	wave_count = waves if waves > 0 else int(world.waves.get("total", 30))
	countdown = float(world.waves.get("first_countdown_sec", 12.0))


func boss_waves() -> Array:
	return world.waves.get("boss_waves", []) as Array


func is_boss_wave(number: int) -> bool:
	return boss_waves().has(number) or boss_waves().has(float(number))


func is_miniboss_wave(number: int) -> bool:
	var list := world.waves.get("miniboss_waves", []) as Array
	return list.has(number) or list.has(float(number))


## The boss of a boss wave, or {} for other waves.
func boss_for_wave(number: int) -> Dictionary:
	var bosses := stage.get("bosses", {}) as Dictionary
	return world.get_boss(str(bosses.get(str(number), "")))


## The next boss wave at or after the current one, or -1 if none is left.
func next_boss_wave() -> int:
	var running := phase == Phase.SPAWNING or phase == Phase.FIGHTING
	var from := wave if running else wave + 1
	var best := -1
	for value: Variant in boss_waves():
		var number := int(value)
		if number >= from and number <= wave_count and (best < 0 or number < best):
			best = number
	return best


## Waves until the next boss wave; 0 while a boss wave is running, -1 when
## no boss wave is left.
func waves_until_boss() -> int:
	var next := next_boss_wave()
	if next < 0:
		return -1
	var running := phase == Phase.SPAWNING or phase == Phase.FIGHTING
	if running and next == wave:
		return 0
	return next - wave


## Name of the next boss ("Golem Chief"), or "".
func next_boss_name() -> String:
	var next := next_boss_wave()
	return str(boss_for_wave(next).get("name", "")) if next > 0 else ""


## Starts the next wave now instead of waiting for the countdown.
func begin_now() -> void:
	if phase == Phase.PREPARING or phase == Phase.BETWEEN:
		countdown = 0.0


## Base hp of one wave before each enemy's own hp_multiplier.
func wave_hp(number: int) -> float:
	var rules := world.waves
	var difficulty := stage.get("difficulty", {}) as Dictionary
	return float(rules.get("base_hp", 70.0)) * pow(float(rules.get("hp_growth_per_wave", 1.14)), number - 1) \
			* float(difficulty.get("hp_multiplier", 1.0))


func wave_speed() -> float:
	var difficulty := stage.get("difficulty", {}) as Dictionary
	return float(world.waves.get("base_speed", 1.1)) * float(difficulty.get("speed_multiplier", 1.0))


## The enemies of one wave in spawn order: {"enemy": id, "hp", "speed"},
## where hp and speed are the wave's base values. The same stage and wave
## always give the same plan.
func plan(number: int) -> Array[Dictionary]:
	var rules := world.waves
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s:%d" % [str(stage.get("id", "")), number])
	var count := mini(int(rules.get("base_count", 6)) + floori(float(rules.get("count_per_wave", 0.5)) * (number - 1)),
			int(rules.get("max_count", 22)))
	var hp := wave_hp(number)
	var speed := wave_speed()
	var pool: Array[Dictionary] = []
	var total_weight := 0.0
	for entry: Dictionary in stage.get("minion_pool", []) as Array:
		if number >= int(entry.get("from_wave", 1)):
			pool.append(entry)
			total_weight += float(entry.get("weight", 1.0))
	var out: Array[Dictionary] = []
	for i in count:
		out.append({"enemy": _pick_weighted(pool, total_weight, rng), "hp": hp, "speed": speed})
	if is_miniboss_wave(number):
		var rotation := stage.get("miniboss_rotation", []) as Array
		var index := (world.waves.get("miniboss_waves", []) as Array).find(number)
		if index < 0:
			index = (world.waves.get("miniboss_waves", []) as Array).find(float(number))
		if not rotation.is_empty():
			out.append({"enemy": str(rotation[maxi(index, 0) % rotation.size()]), "hp": hp, "speed": speed})
	var boss := boss_for_wave(number)
	if not boss.is_empty():
		out.append({"enemy": str(boss["id"]), "hp": hp, "speed": speed})
	return out


func _pick_weighted(pool: Array[Dictionary], total_weight: float, rng: RandomNumberGenerator) -> String:
	var roll := rng.randf() * total_weight
	for entry in pool:
		roll -= float(entry.get("weight", 1.0))
		if roll <= 0.0:
			return str(entry["enemy"])
	return str(pool.back()["enemy"]) if not pool.is_empty() else ""


func step(delta: float) -> void:
	if phase == Phase.VICTORY or phase == Phase.DEFEAT:
		return
	if battle.is_over():
		phase = Phase.DEFEAT
		return
	match phase:
		Phase.PREPARING, Phase.BETWEEN:
			countdown -= delta
			if countdown <= 0.0:
				_start_next_wave()
		Phase.SPAWNING:
			_spawn_timer -= delta
			if _spawn_timer <= 0.0 and not _queue.is_empty():
				_spawn_timer += float(world.waves.get("spawn_interval_sec", 0.9))
				var entry: Dictionary = _queue.pop_front()
				WorldEnemies.spawn(world, battle, str(entry["enemy"]), float(entry["hp"]), float(entry["speed"]))
			if _queue.is_empty():
				phase = Phase.FIGHTING
		Phase.FIGHTING:
			if battle.living_enemies().is_empty():
				wave_cleared.emit(wave)
				if wave >= wave_count:
					phase = Phase.VICTORY
					all_waves_cleared.emit()
				else:
					phase = Phase.BETWEEN
					countdown = float(world.waves.get("break_sec", 5.0))


func _start_next_wave() -> void:
	wave += 1
	_queue = plan(wave)
	_spawn_timer = 0.0
	phase = Phase.SPAWNING
	wave_started.emit(wave, is_boss_wave(wave))
