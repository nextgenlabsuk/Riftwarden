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


## A deck holding every Warden in the registry (the starter deck has five).
static func full_deck() -> DeckDefinition:
	var full := DeckDefinition.new()
	for definition in registry().wardens:
		full.wardens.append(definition)
	return full


## A simulation on the real battlefield with every Warden available, no
## Energy regeneration and plenty of Energy. Its one wave never arrives, so
## the battle stays open while tests spawn enemies by hand.
static func combat_sim() -> BattleSimulation:
	var cfg := config(9999)
	cfg.energy_cap = 9999
	cfg.energy_regen_per_second = 0.0
	var waiting := make_waves(hollowling(), 1)
	waiting.preparation_time = 100000.0
	return BattleSimulation.new(BattleState.new(cfg, full_deck(), layout()), waiting)


## Distance along a route whose point is nearest (ground plane) to a spot.
static func nearest_distance(route: RoutePath, spot: Vector3) -> float:
	var best := 0.0
	var best_d := INF
	var d := 0.0
	while d <= route.length:
		var p := route.sample(d)
		var dist := Vector2(p.x - spot.x, p.z - spot.z).length()
		if dist < best_d:
			best_d = dist
			best = d
		d += 0.05
	return best


## Spawns an enemy that will not move unless told to, at a route distance.
static func spawn_at(state: BattleState, definition: EnemyDefinition, route_index: int, distance: float) -> EnemyUnit:
	var enemy := state.spawn_enemy(definition, route_index)
	enemy.distance = distance
	return enemy


## Spawns an enemy on the route point closest to a Warden.
static func spawn_near(state: BattleState, unit: WardenUnit, definition: EnemyDefinition, route_index: int = 0, offset: float = 0.0) -> EnemyUnit:
	var d := nearest_distance(state.routes[route_index], unit.position) + offset
	return spawn_at(state, definition, route_index, d)


static func place(state: BattleState, warden_id: StringName, cell: Vector2i) -> WardenUnit:
	var code := state.try_place(warden_id, cell)
	assert(code == ActionResult.Code.OK, "could not place %s: %s" % [warden_id, ActionResult.describe(code)])
	return state.get_unit_at(cell)


static func charge_fully(unit: WardenUnit) -> void:
	unit.charged_attacks = unit.definition.ability.charge_attacks


## Ground-plane distance from a Warden to the nearest point of a route.
static func route_gap(state: BattleState, unit: WardenUnit, route_index: int) -> float:
	var route := state.routes[route_index]
	var p := route.sample(nearest_distance(route, unit.position))
	return Vector2(p.x - unit.position.x, p.z - unit.position.z).length()
