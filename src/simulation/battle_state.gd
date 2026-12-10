class_name BattleState
extends RefCounted
## Authoritative state of one battle. Pure logic with no scene dependencies,
## so it can be tested headless. Presentation listens to its signals.
## BattleSimulation advances it in fixed ticks.

signal warden_placed(unit: WardenUnit)
signal warden_removed(unit: WardenUnit)
signal enemy_spawned(enemy: EnemyUnit)
signal enemy_damaged(enemy: EnemyUnit, amount: float, is_crit: bool)
signal enemy_killed(enemy: EnemyUnit, reward: int)
signal enemy_reached_core(enemy: EnemyUnit)
signal core_damaged(health: int, amount: int)
signal projectile_fired(projectile: Projectile)
signal projectile_finished(projectile: Projectile, hit: bool)
signal phase_changed(phase: Phase)

enum Phase { ACTIVE, CORE_DESTROYED, WAVES_CLEARED }

## Height above the tile at which Wardens release projectiles.
const ATTACK_HEIGHT: float = 1.2
## Height above the route at which projectiles strike enemies.
const HIT_HEIGHT: float = 0.7

var config: BattleConfig
var deck: DeckDefinition
var layout: BattlefieldLayout
var geometry: GridGeometry
var grid: GridModel
var economy: EnergyEconomy
var rng: RandomNumberGenerator
var routes: Array[RoutePath] = []
var rift_core_health: int
var phase: Phase = Phase.ACTIVE

var _units: Dictionary = {}  # unit_id -> WardenUnit
var _next_unit_id: int = 1
var _enemies: Array[EnemyUnit] = []
var _enemies_by_id: Dictionary = {}  # unit_id -> EnemyUnit
var _projectiles: Array[Projectile] = []
var _next_entity_id: int = 1


func _init(p_config: BattleConfig, p_deck: DeckDefinition, p_layout: BattlefieldLayout) -> void:
	config = p_config
	deck = p_deck
	layout = p_layout
	geometry = GridGeometry.new(layout)
	grid = GridModel.new()
	economy = EnergyEconomy.new(config.starting_energy, config.energy_cap)
	rift_core_health = config.rift_core_max_health
	rng = RandomNumberGenerator.new()
	if config.random_seed != 0:
		rng.seed = config.random_seed
	else:
		rng.randomize()
	for points in layout.routes:
		routes.append(RoutePath.new(points))


func is_over() -> bool:
	return phase != Phase.ACTIVE


# --- Wardens -----------------------------------------------------------------

## Checks whether a Warden from the deck could be placed, without changing state.
func check_place(warden_id: StringName, cell: Vector2i) -> int:
	var definition := deck.find(warden_id)
	if definition == null:
		return ActionResult.Code.NOT_IN_DECK
	if not GridModel.is_in_bounds(cell):
		return ActionResult.Code.OUT_OF_BOUNDS
	if grid.is_occupied(cell):
		return ActionResult.Code.TILE_OCCUPIED
	if not economy.can_afford(definition.summon_cost):
		return ActionResult.Code.NOT_ENOUGH_ENERGY
	return ActionResult.Code.OK


## Summons a Warden from the deck onto a cell, paying its cost.
## Returns an ActionResult.Code; state is unchanged unless it is OK.
func try_place(warden_id: StringName, cell: Vector2i) -> int:
	var code := check_place(warden_id, cell)
	if code != ActionResult.Code.OK:
		return code
	var definition := deck.find(warden_id)
	var unit := WardenUnit.new(_next_unit_id, definition, cell)
	_next_unit_id += 1
	unit.position = geometry.cell_to_world(cell) + Vector3(0.0, ATTACK_HEIGHT, 0.0)
	economy.try_spend(definition.summon_cost)
	grid.place(cell, unit.unit_id)
	_units[unit.unit_id] = unit
	warden_placed.emit(unit)
	return ActionResult.Code.OK


## Removes a Warden without refund (used by the debug board reset; dismiss
## with refund is a Stage 6 rule). Returns an ActionResult.Code.
func remove_unit(unit_id: int) -> int:
	var unit: WardenUnit = _units.get(unit_id)
	if unit == null:
		return ActionResult.Code.UNKNOWN_UNIT
	grid.clear(unit.cell)
	_units.erase(unit_id)
	warden_removed.emit(unit)
	return ActionResult.Code.OK


func remove_all_units() -> void:
	for unit_id: int in _units.keys():
		remove_unit(unit_id)


func get_unit(unit_id: int) -> WardenUnit:
	return _units.get(unit_id)


func get_unit_at(cell: Vector2i) -> WardenUnit:
	var unit_id := grid.get_occupant(cell)
	return null if unit_id == GridModel.EMPTY else _units.get(unit_id)


## Wardens in placement order (deterministic).
func get_units() -> Array[WardenUnit]:
	var ids: Array = _units.keys()
	ids.sort()
	var result: Array[WardenUnit] = []
	for unit_id: int in ids:
		result.append(_units[unit_id])
	return result


func unit_count() -> int:
	return _units.size()


# --- Enemies -------------------------------------------------------------------

func spawn_enemy(definition: EnemyDefinition, route_index: int) -> EnemyUnit:
	var route := routes[clampi(route_index, 0, routes.size() - 1)]
	var enemy := EnemyUnit.new(_take_entity_id(), definition, route, route_index)
	_enemies.append(enemy)
	_enemies_by_id[enemy.unit_id] = enemy
	enemy_spawned.emit(enemy)
	return enemy


## Living enemies in spawn order.
func get_enemies() -> Array[EnemyUnit]:
	return _enemies


func get_enemy(enemy_id: int) -> EnemyUnit:
	return _enemies_by_id.get(enemy_id)


func enemy_count() -> int:
	return _enemies.size()


## Applies incoming damage after armour. Kills the enemy (once) at 0 health
## and grants its Energy reward. Returns the damage actually dealt.
func damage_enemy(enemy: EnemyUnit, amount: float, is_crit: bool) -> float:
	if not enemy.alive:
		return 0.0
	var dealt := DamageCalculator.mitigate(amount, enemy.definition.armour)
	dealt = minf(dealt, enemy.health)
	enemy.health -= dealt
	enemy_damaged.emit(enemy, dealt, is_crit)
	if enemy.health <= 0.0:
		enemy.health = 0.0
		_remove_enemy(enemy)
		var reward := enemy.definition.energy_reward
		economy.add(reward)
		enemy_killed.emit(enemy, reward)
	return dealt


## An enemy reached the Rift Core: damage the Core and remove the enemy.
func enemy_breaches_core(enemy: EnemyUnit) -> void:
	if not enemy.alive:
		return
	_remove_enemy(enemy)
	var amount := mini(enemy.definition.core_damage, rift_core_health)
	rift_core_health -= amount
	enemy_reached_core.emit(enemy)
	core_damaged.emit(rift_core_health, amount)
	if rift_core_health <= 0:
		set_phase(Phase.CORE_DESTROYED)


func _remove_enemy(enemy: EnemyUnit) -> void:
	enemy.alive = false
	_enemies.erase(enemy)
	_enemies_by_id.erase(enemy.unit_id)


# --- Projectiles ---------------------------------------------------------------

func fire_projectile(source: WardenUnit, target: EnemyUnit, damage: float, is_crit: bool) -> Projectile:
	var projectile := Projectile.new(_take_entity_id(), source, target.unit_id, source.position, damage, is_crit, config.projectile_speed)
	_projectiles.append(projectile)
	projectile_fired.emit(projectile)
	return projectile


func get_projectiles() -> Array[Projectile]:
	return _projectiles


func finish_projectile(projectile: Projectile, hit: bool) -> void:
	_projectiles.erase(projectile)
	projectile_finished.emit(projectile, hit)


# --- Outcome -------------------------------------------------------------------

func set_phase(new_phase: Phase) -> void:
	if phase == new_phase or is_over():
		return
	phase = new_phase
	phase_changed.emit(phase)


func _take_entity_id() -> int:
	var id := _next_entity_id
	_next_entity_id += 1
	return id
