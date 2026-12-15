class_name BattleState
extends RefCounted
## Authoritative state of one battle. Pure logic with no scene dependencies,
## so it can be tested headless. Presentation listens to its signals.
## BattleSimulation advances it in fixed ticks.

signal warden_placed(unit: WardenUnit)
signal warden_removed(unit: WardenUnit)
## Two Wardens merged into result (already placed on the target's cell).
signal wardens_merged(result: WardenUnit, from_cell: Vector2i)
signal enemy_spawned(enemy: EnemyUnit)
signal enemy_damaged(enemy: EnemyUnit, amount: float, is_crit: bool)
signal enemy_killed(enemy: EnemyUnit, reward: int)
signal enemy_reached_core(enemy: EnemyUnit)
signal core_damaged(health: int, amount: int)
signal projectile_fired(projectile: Projectile)
signal projectile_finished(projectile: Projectile, hit: bool)
signal phase_changed(phase: Phase)
## An instant attack (chain, pulse or beam). points: the Warden's position
## followed by each enemy hit, in order.
signal instant_attack(unit: WardenUnit, kind: AttackProfile.Kind, points: PackedVector3Array)
signal splash(center: Vector3, radius: float, definition: WardenDefinition)
signal ability_used(unit: WardenUnit, center: Vector3)
signal zone_started(zone: GroundZone)
signal zone_ended(zone: GroundZone)
signal zone_strike(zone: GroundZone, at: Vector3)
## Total Core shield (Guard + temporary) and its Guard capacity.
signal core_shield_changed(shield: float, capacity: float)
signal core_healed(health: int, amount: int)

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
var _zones: Array[GroundZone] = []

## Regenerating shield from Guard passives (Aegis).
var guard_shield: float = 0.0
## Temporary shield from Sanctuary Shield, and its seconds left.
var bonus_shield: float = 0.0
var bonus_shield_time: float = 0.0
## Attack speed bonus for every Warden from Radiant Restoration.
var global_haste: float = 0.0
var global_haste_time: float = 0.0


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
	economy.try_spend(definition.summon_cost)
	_add_unit(definition, cell, 1)
	return ActionResult.Code.OK


## Checks whether one Warden can merge into another, without changing state.
func check_merge(source_id: int, target_id: int) -> int:
	if is_over():
		return ActionResult.Code.BATTLE_OVER
	var source := get_unit(source_id)
	var target := get_unit(target_id)
	if source == null or target == null:
		return ActionResult.Code.UNKNOWN_UNIT
	if source_id == target_id:
		return ActionResult.Code.MERGE_SAME_UNIT
	if source.definition.id != target.definition.id:
		return ActionResult.Code.MERGE_DIFFERENT_WARDEN
	if source.tier != target.tier:
		return ActionResult.Code.MERGE_DIFFERENT_RANK
	if target.tier >= config.max_rank:
		return ActionResult.Code.MAX_RANK
	return ActionResult.Code.OK


## Merges source into target: both leave, and a Warden one rank higher,
## drawn at random from the deck, takes the target's tile. The source's tile
## is freed. Returns an ActionResult.Code; state is unchanged unless OK.
func try_merge(source_id: int, target_id: int) -> int:
	var code := check_merge(source_id, target_id)
	if code != ActionResult.Code.OK:
		return code
	var source := get_unit(source_id)
	var target := get_unit(target_id)
	var rank := target.tier + 1
	var cell := target.cell
	var from_cell := source.cell
	var definition := deck.wardens[rng.randi_range(0, deck.wardens.size() - 1)]
	remove_unit(source_id)
	remove_unit(target_id)
	var result := _add_unit(definition, cell, rank)
	wardens_merged.emit(result, from_cell)
	return ActionResult.Code.OK


## Cells holding a Warden that the given Warden could merge with.
func merge_partners(unit_id: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for other: WardenUnit in get_units():
		if check_merge(unit_id, other.unit_id) == ActionResult.Code.OK:
			cells.append(other.cell)
	return cells


func _add_unit(definition: WardenDefinition, cell: Vector2i, rank: int) -> WardenUnit:
	var unit := WardenUnit.new(_next_unit_id, definition, cell)
	_next_unit_id += 1
	unit.tier = rank
	unit.position = geometry.cell_to_world(cell) + Vector3(0.0, ATTACK_HEIGHT, 0.0)
	grid.place(cell, unit.unit_id)
	_units[unit.unit_id] = unit
	if _is_guard(definition):
		# A new Guard arrives with its shield already raised.
		guard_shield = minf(guard_shield + definition.passive.magnitude, guard_capacity())
		_emit_shield()
	warden_placed.emit(unit)
	return unit


## Removes a Warden without refund (used by the debug board reset; dismiss
## with refund is a Stage 6 rule). Returns an ActionResult.Code.
func remove_unit(unit_id: int) -> int:
	var unit: WardenUnit = _units.get(unit_id)
	if unit == null:
		return ActionResult.Code.UNKNOWN_UNIT
	grid.clear(unit.cell)
	_units.erase(unit_id)
	if _is_guard(unit.definition):
		guard_shield = minf(guard_shield, guard_capacity())
		_emit_shield()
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
func damage_enemy(enemy: EnemyUnit, amount: float, is_crit: bool, ignore_armour: bool = false) -> float:
	if not enemy.alive:
		return 0.0
	var dealt := amount if ignore_armour else DamageCalculator.mitigate(amount, enemy.definition.armour)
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
	var incoming := float(enemy.definition.core_damage)
	var had_shield := shield_total() > 0.0
	var from_bonus := minf(bonus_shield, incoming)
	bonus_shield -= from_bonus
	incoming -= from_bonus
	var from_guard := minf(guard_shield, incoming)
	guard_shield -= from_guard
	incoming -= from_guard
	var amount := mini(ceili(incoming - 0.000001), rift_core_health)
	rift_core_health -= amount
	enemy_reached_core.emit(enemy)
	if had_shield:
		_emit_shield()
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


## Damages an enemy and applies an optional status effect. Returns the
## damage dealt.
func hit_enemy(enemy: EnemyUnit, damage: float, is_crit: bool, effect: StatusEffectDefinition) -> float:
	if not enemy.alive:
		return 0.0
	StatusLogic.apply(enemy, effect)
	return damage_enemy(enemy, damage, is_crit)


## Living enemies within radius of a point (ground plane), in spawn order.
func enemies_near(center: Vector3, radius: float) -> Array[EnemyUnit]:
	return Targeting.enemies_near(center, radius, _enemies)


# --- Core shield and healing ---------------------------------------------------

func guard_capacity() -> float:
	var total := 0.0
	for unit: WardenUnit in _units.values():
		if _is_guard(unit.definition):
			total += unit.definition.passive.magnitude
	return total


func guard_regen_per_second() -> float:
	var total := 0.0
	for unit: WardenUnit in _units.values():
		if _is_guard(unit.definition):
			total += unit.definition.passive.regen_per_second
	return total


func shield_total() -> float:
	return guard_shield + bonus_shield


## Regenerates Guard shields and runs down timed buffs. Called every tick.
func tick_core_effects(dt: float) -> void:
	var changed := false
	var capacity := guard_capacity()
	if guard_shield < capacity:
		guard_shield = minf(guard_shield + guard_regen_per_second() * dt, capacity)
		changed = true
	if bonus_shield_time > 0.0:
		bonus_shield_time -= dt
		if bonus_shield_time <= 0.0:
			bonus_shield_time = 0.0
			bonus_shield = 0.0
			changed = true
	if global_haste_time > 0.0:
		global_haste_time -= dt
		if global_haste_time <= 0.0:
			global_haste_time = 0.0
			global_haste = 0.0
	if changed:
		_emit_shield()


func add_bonus_shield(amount: float, seconds: float) -> void:
	bonus_shield += amount
	bonus_shield_time = maxf(bonus_shield_time, seconds)
	_emit_shield()


## Restores Core health up to its maximum. Returns the amount healed.
func heal_core(amount: int) -> int:
	var healed := mini(amount, config.rift_core_max_health - rift_core_health)
	if healed > 0:
		rift_core_health += healed
		core_healed.emit(rift_core_health, healed)
	return healed


func add_global_haste(bonus: float, seconds: float) -> void:
	global_haste = maxf(global_haste, bonus)
	global_haste_time = maxf(global_haste_time, seconds)


## Attack speed multiplier for a Warden: Radiance from orthogonally adjacent
## Wardens plus any global haste.
func haste_for(unit: WardenUnit) -> float:
	var bonus := global_haste + config.rank_attack_speed_bonus * (unit.tier - 1)
	for offset: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var neighbour := get_unit_at(unit.cell + offset)
		if neighbour != null and neighbour.definition.passive != null \
				and neighbour.definition.passive.kind == PassiveDefinition.Kind.RADIANCE:
			bonus += neighbour.definition.passive.magnitude
	return 1.0 + bonus


func _is_guard(definition: WardenDefinition) -> bool:
	return definition.passive != null and definition.passive.kind == PassiveDefinition.Kind.GUARD


func _emit_shield() -> void:
	core_shield_changed.emit(shield_total(), guard_capacity())


# --- Ground zones --------------------------------------------------------------

func add_zone(source: WardenUnit, ability: AbilityDefinition, center: Vector3) -> GroundZone:
	var zone := GroundZone.new(_take_entity_id(), source, ability, center)
	_zones.append(zone)
	zone_started.emit(zone)
	return zone


func get_zones() -> Array[GroundZone]:
	return _zones


func end_zone(zone: GroundZone) -> void:
	_zones.erase(zone)
	zone_ended.emit(zone)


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
