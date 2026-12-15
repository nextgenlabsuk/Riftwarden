class_name CardWaveRunner
extends RefCounted
## Sends waves of enemies into a CardBattle: a countdown, then the wave's
## enemies one by one, then a short break. Every BOSS_EVERY-th wave ends with
## a boss. Winning means clearing every wave with lives left.
##
## [Custom addition] The JSON has no enemies or waves, so the wave plan,
## enemy health, speed and mana rewards below are placeholders to tune.

signal wave_started(wave: int, is_boss_wave: bool)
signal wave_cleared(wave: int)
signal all_waves_cleared()

enum Phase { PREPARING, SPAWNING, FIGHTING, BETWEEN, VICTORY, DEFEAT }

const FIRST_COUNTDOWN := 12.0
const BREAK_TIME := 5.0
const SPAWN_INTERVAL := 0.9
const BOSS_EVERY := 5
const BASE_HP := 70.0
const HP_GROWTH := 1.22
const BASE_SPEED := 1.1

var battle: CardBattle
var wave_count: int = 15
var wave: int = 0
var phase: Phase = Phase.PREPARING
var countdown: float = FIRST_COUNTDOWN

var _queue: Array[Dictionary] = []
var _spawn_timer: float = 0.0


func _init(card_battle: CardBattle, waves: int = 15) -> void:
	battle = card_battle
	wave_count = waves
	for kind: String in [CardEnemy.KIND_NORMAL, CardEnemy.KIND_ELITE, CardEnemy.KIND_SABOTEUR, CardEnemy.KIND_MINIBOSS, CardEnemy.KIND_BOSS]:
		battle.kill_rewards[kind] = reward_for(kind)


static func is_boss_wave(number: int) -> bool:
	return number > 0 and number % BOSS_EVERY == 0


## Waves until the next boss wave; 0 while a boss wave is running.
func waves_until_boss() -> int:
	var running := phase == Phase.SPAWNING or phase == Phase.FIGHTING
	if running and is_boss_wave(wave):
		return 0
	var boss := ceili(float(wave + 1) / BOSS_EVERY) * BOSS_EVERY
	return boss - wave


## Starts the next wave now instead of waiting for the countdown.
func begin_now() -> void:
	if phase == Phase.PREPARING or phase == Phase.BETWEEN:
		countdown = 0.0


## The enemies of one wave: {"hp", "speed", "kind"} in spawn order.
static func plan(number: int) -> Array[Dictionary]:
	var hp := BASE_HP * pow(HP_GROWTH, number - 1)
	var out: Array[Dictionary] = []
	var count := 6 + number
	for i in count:
		var kind := CardEnemy.KIND_NORMAL
		if number >= 3 and i % 5 == 4:
			kind = CardEnemy.KIND_SABOTEUR
		elif number >= 2 and i % 4 == 3:
			kind = CardEnemy.KIND_ELITE
		var multiplier: float = {CardEnemy.KIND_NORMAL: 1.0, CardEnemy.KIND_ELITE: 2.5, CardEnemy.KIND_SABOTEUR: 1.4}[kind]
		var speed: float = BASE_SPEED * (0.8 if kind == CardEnemy.KIND_ELITE else 1.0)
		out.append({"hp": hp * multiplier, "speed": speed, "kind": kind})
	if is_boss_wave(number):
		out.append({"hp": hp * 25.0, "speed": BASE_SPEED * 0.55, "kind": CardEnemy.KIND_BOSS})
	elif number % BOSS_EVERY == 3:
		out.append({"hp": hp * 8.0, "speed": BASE_SPEED * 0.7, "kind": CardEnemy.KIND_MINIBOSS})
	return out


## Mana for killing an enemy of this kind.
static func reward_for(kind: String) -> float:
	match kind:
		CardEnemy.KIND_ELITE, CardEnemy.KIND_SABOTEUR:
			return 15.0
		CardEnemy.KIND_MINIBOSS:
			return 60.0
		CardEnemy.KIND_BOSS:
			return 150.0
	return 10.0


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
				_spawn_timer += SPAWN_INTERVAL
				var entry: Dictionary = _queue.pop_front()
				battle.spawn_enemy(float(entry["hp"]), float(entry["speed"]), str(entry["kind"]))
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
					countdown = BREAK_TIME


func _start_next_wave() -> void:
	wave += 1
	_queue = plan(wave)
	_spawn_timer = 0.0
	phase = Phase.SPAWNING
	wave_started.emit(wave, is_boss_wave(wave))
