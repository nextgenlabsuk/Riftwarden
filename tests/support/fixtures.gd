class_name Fixtures
extends RefCounted
## Shared fixtures for tests. Uses the real game data files.

const CONFIG_PATH: String = "res://data/balance/battle_config.tres"
const DECK_PATH: String = "res://data/decks/starter_deck.tres"
const LAYOUT_PATH: String = "res://data/battlefields/shattered_crossing.tres"
const REGISTRY_PATH: String = "res://data/wardens/warden_registry.tres"
const WAVES_PATH: String = "res://data/waves/shattered_crossing_waves.tres"
const HOLLOWLING_PATH: String = "res://data/enemies/hollowling.tres"
const BRUTE_PATH: String = "res://data/enemies/brute.tres"
## Fixed seed so tests are reproducible.
const SEED: int = 12345


static func config(starting_energy: int = -1) -> BattleConfig:
	var source := load(CONFIG_PATH) as BattleConfig
	var copy := source.duplicate() as BattleConfig
	if starting_energy >= 0:
		copy.starting_energy = starting_energy
	copy.random_seed = SEED
	return copy


static func deck() -> DeckDefinition:
	return load(DECK_PATH) as DeckDefinition


static func layout() -> BattlefieldLayout:
	return load(LAYOUT_PATH) as BattlefieldLayout


static func registry() -> WardenRegistry:
	return load(REGISTRY_PATH) as WardenRegistry


static func waves() -> WaveSet:
	return load(WAVES_PATH) as WaveSet


static func hollowling() -> EnemyDefinition:
	return load(HOLLOWLING_PATH) as EnemyDefinition


static func brute() -> EnemyDefinition:
	return load(BRUTE_PATH) as EnemyDefinition


static func state(starting_energy: int = -1) -> BattleState:
	return BattleState.new(config(starting_energy), deck(), layout())


## An enemy definition built in code, for precise combat tests.
static func make_enemy(health: float, speed: float = 1.0, armour: float = 0.0, reward: int = 5, core_damage: int = 1) -> EnemyDefinition:
	var e := EnemyDefinition.new()
	e.id = &"test_enemy"
	e.display_name = "Test Enemy"
	e.max_health = health
	e.speed = speed
	e.armour = armour
	e.energy_reward = reward
	e.core_damage = core_damage
	e.view_scene = hollowling().view_scene
	return e


## A wave set containing one group, starting immediately.
static func make_waves(enemy: EnemyDefinition, count: int, interval: float = 1.0, route: int = SpawnGroup.ALTERNATE_ROUTES) -> WaveSet:
	var group := SpawnGroup.new()
	group.enemy = enemy
	group.count = count
	group.interval = interval
	group.route = route
	var wave := WaveDefinition.new()
	wave.groups.append(group)
	var set := WaveSet.new()
	set.waves.append(wave)
	set.preparation_time = 0.0
	set.time_between_waves = 0.0
	return set
