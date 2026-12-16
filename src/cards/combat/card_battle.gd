class_name CardBattle
extends RefCounted
## A deterministic battle for the faction card units: the 5×3 board, the
## track, enemies, mana, spawning, merging and power upgrades. Abilities are
## run through CardAbilityDispatcher and the handlers in src/cards/abilities.
##
## This is pure simulation (no nodes), stepped with step(delta), so it can be
## tested headless and shown by any presentation layer later.

signal unit_added(unit: CardUnit)
signal unit_removed(unit: CardUnit)
signal units_merged(result: CardUnit, from_tile: int)
signal ability_fired(unit: CardUnit, ability_name: String, detail: String)
signal enemy_spawned(enemy: CardEnemy)
signal enemy_killed(enemy: CardEnemy, killer: CardUnit)
signal enemy_leaked(enemy: CardEnemy)
signal hazard_added(hazard: Dictionary)
signal hazard_detonated(hazard: Dictionary)
signal ward_broken(tile: int)
signal shield_broken(holder: CardUnit)
signal mana_changed(mana: float)
signal unit_attacked(unit: CardUnit, target: CardEnemy, damage: float, crit: bool)
signal lives_changed(lives: int)
## Boss mechanics from data/world/world.json.
signal tiles_stunned(tiles: PackedInt32Array, boss: CardEnemy)
signal webs_spawned(tiles: PackedInt32Array, boss: CardEnemy)
signal boss_healed(boss: CardEnemy, amount: float)
signal damage_absorbed(enemy: CardEnemy, amount: float)
## Stage 1 enemy spec. Attacks are animation only (no damage): `style` is the
## enemy's attack_style. A bell pulse also lists the allies it sped up.
signal enemy_attacked(enemy: CardEnemy, style: String)
signal enemy_pulsed(enemy: CardEnemy, buffed: Array[CardEnemy])
## A unit's basic attack missed an evasive enemy (Rift Creeper).
signal attack_dodged(unit: CardUnit, target: CardEnemy)

const STEP := 1.0 / 30.0
## Saboteur enemies are a [custom addition]: the JSON has wards, shields and
## cleanses but no enemy debuffs, so saboteurs give them something to stop.
const SABOTAGE_INTERVAL := 4.0
const JAM_DURATION := 3.0
const JAM_SPEED_MULTIPLIER := 0.5
const TETHER_TICK := 1.0
## Mana to raise a card's power level from N to N+1 is this times N.
## [Custom addition: the rules set levels 1–5 but no costs.]
const POWER_UPGRADE_BASE := 100.0

var registry: CardRegistry
var factory: CardUnitFactory
var dispatcher: CardAbilityDispatcher
var board: CardBoard = CardBoard.new()
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

## The five card ids this player brought. Spawns and merges draw from it.
var deck: PackedStringArray = []
var track_length: float = 20.0
## Starting mana. [Custom addition: the rules don't set one; 50 allows a few
## early summons.]
var mana: float = 50.0
## Summoning starts at 10 mana and rises by 10 per summon (project rules).
var spawn_cost: float = 10.0
var spawn_cost_step: float = 10.0
## Mana per kill. [Custom addition: the rules say kills grant mana but not how much.]
var mana_per_kill: float = 10.0
## Optional mana per enemy kind; kinds not listed give mana_per_kill.
var kill_rewards: Dictionary = {}
## The gate has 3 lives; each leaked enemy costs one.
var lives: int = 3
## Summons made this battle.
var summon_count: int = 0
## Number of lanes (portal routes) enemies are spread across. Only the
## presentation cares; the simulation treats every lane as the same track.
var lane_count: int = 1
var time: float = 0.0

var enemies: Array[CardEnemy] = []
## Track hazards. Craters: {"kind": &"crater", "source_id", "center",
## "radius", "remaining", "damage", "miniboss_max_hp_percent"}.
## Scorch: {"kind": &"scorch", "source_id", "center", "radius", "remaining", "dps"}.
var hazards: Array[Dictionary] = []
## Why the last try_merge / try_spawn failed, for the UI.
var last_error: String = ""
## True when the most recent deal_damage call critted.
var last_hit_crit: bool = false

var _next_enemy_id: int = 1


func _init(card_registry: CardRegistry, deck_ids: PackedStringArray = [], seed_value: int = 1) -> void:
	registry = card_registry
	factory = CardUnitFactory.new(registry)
	dispatcher = CardAbilityDispatcher.new(self)
	deck = deck_ids
	rng.seed = seed_value


# --- Units -------------------------------------------------------------------

## Places a unit directly (tests, tutorials, merges). Null when the tile is
## taken or the card is unknown.
func add_unit(card_id: String, tile: int, rank: int = 1) -> CardUnit:
	if not board.is_empty(tile):
		last_error = "That tile is taken."
		return null
	var unit := factory.spawn_unit(card_id, tile, rank)
	if unit == null:
		last_error = "Unknown card."
		return null
	unit.handler.battle = self
	board.place(unit)
	unit.handler.on_added()
	unit_added.emit(unit)
	return unit


func remove_unit(unit: CardUnit) -> void:
	unit.handler.on_removed()
	board.remove(unit)
	unit_removed.emit(unit)


## summonRandomUnit(): the Summon button. Same as try_spawn().
func summon_random_unit() -> CardUnit:
	return try_spawn()


func is_over() -> bool:
	return lives <= 0


## Summon: spends spawn_cost mana on a random deck card at rank 1 on a random
## empty tile. The player never picks the card or the tile. A full board or
## too little mana spends nothing.
func try_spawn() -> CardUnit:
	if deck.is_empty():
		last_error = "The deck is empty."
		return null
	if mana < spawn_cost:
		last_error = "Not enough mana."
		return null
	var empty := board.summonable_tiles()
	if empty.is_empty():
		last_error = "The board is full." if board.empty_tiles().is_empty() else "Webs cover every free tile."
		return null
	var tile := empty[rng.randi_range(0, empty.size() - 1)]
	var card_id := deck[rng.randi_range(0, deck.size() - 1)]
	add_mana(-spawn_cost)
	spawn_cost += spawn_cost_step
	summon_count += 1
	return add_unit(card_id, tile, 1)


## Merges the unit on source_tile into the one on target_tile. Both must be
## the same card at the same rank. The result (rank + 1) is a random deck card
## unless result_card_id is given, and stands on target_tile.
func try_merge(source_tile: int, target_tile: int, result_card_id: String = "") -> CardUnit:
	var source := board.unit_at(source_tile)
	var target := board.unit_at(target_tile)
	if source == null or target == null:
		last_error = "Both tiles need a unit."
		return null
	if source == target:
		last_error = "A unit cannot merge with itself."
		return null
	if source.card_id != target.card_id:
		last_error = "Only the same unit can merge."
		return null
	if source.merge_rank != target.merge_rank:
		last_error = "Only units of the same rank can merge."
		return null
	if target.merge_rank >= CardStats.MAX_RANK:
		last_error = "Already at the highest rank."
		return null
	var card_id := result_card_id
	if card_id.is_empty():
		card_id = deck[rng.randi_range(0, deck.size() - 1)] if not deck.is_empty() else target.card_id
	var rank := target.merge_rank + 1
	remove_unit(source)
	remove_unit(target)
	var result := add_unit(card_id, target_tile, rank)
	dispatcher.units_merged(source, target, result)
	units_merged.emit(result, source_tile)
	if board.star_tiles.has(target_tile):
		dispatcher.board_event("unit_merged_on_marked_tile", {
			"tile": target_tile, "owner_id": int(board.star_tiles[target_tile]), "unit_id": result.unit_id})
	return result


func power_upgrade_cost(card_id: String) -> float:
	return POWER_UPGRADE_BASE * factory.power_level_for(card_id)


## Raises a deck card's in-match power level (max 5) for every unit of it.
func try_upgrade_power(card_id: String) -> bool:
	var level := factory.power_level_for(card_id)
	if level >= CardStats.MAX_POWER_LEVEL:
		last_error = "Already at full power."
		return false
	var cost := power_upgrade_cost(card_id)
	if mana < cost:
		last_error = "Not enough mana."
		return false
	add_mana(-cost)
	factory.power_levels[card_id] = level + 1
	for unit in board.all_units():
		if unit.card_id == card_id:
			unit.set_power_level(level + 1)
	return true


func unit_by_id(unit_id: int) -> CardUnit:
	for unit in board.all_units():
		if unit.unit_id == unit_id:
			return unit
	return null


func allies_of(unit: CardUnit) -> Array[CardUnit]:
	var out: Array[CardUnit] = []
	for other in board.all_units():
		if other != unit:
			out.append(other)
	return out


## Damage bonus from adjacent auras (Sylvan Archdruid).
func aura_bonus(unit: CardUnit) -> float:
	var total := 0.0
	for ally in board.adjacent_units(unit.tile_index):
		total += ally.handler.aura_damage_bonus()
	return total


func add_mana(amount: float) -> void:
	mana = maxf(mana + amount, 0.0)
	mana_changed.emit(mana)


# --- Enemies -----------------------------------------------------------------

## Adds an enemy at `progress`. Pass emit = false to configure it (see
## WorldEnemies) before emitting enemy_spawned yourself.
func spawn_enemy(hp: float, speed: float = 1.0, kind: String = CardEnemy.KIND_NORMAL, progress: float = 0.0,
		emit: bool = true) -> CardEnemy:
	var enemy := CardEnemy.new()
	enemy.enemy_id = _next_enemy_id
	_next_enemy_id += 1
	enemy.max_hp = hp
	enemy.hp = hp
	enemy.base_speed = speed
	enemy.kind = kind
	enemy.progress = progress
	enemy.sabotage_cooldown = SABOTAGE_INTERVAL
	enemy.lane = (enemy.enemy_id - 1) % maxi(lane_count, 1)
	enemies.append(enemy)
	if emit:
		enemy_spawned.emit(enemy)
	return enemy


func living_enemies() -> Array[CardEnemy]:
	var out: Array[CardEnemy] = []
	for enemy in enemies:
		if enemy.alive:
			out.append(enemy)
	return out


## The unit's target: its handler's choice first, then its target priority.
func pick_target(unit: CardUnit) -> CardEnemy:
	var chosen := unit.handler.pick_target()
	if chosen != null:
		return chosen
	var best: CardEnemy = null
	var anchor := CardBoard.track_anchor(unit.tile_index, track_length)
	for enemy in living_enemies():
		if best == null:
			best = enemy
			continue
		match unit.stats.target_priority:
			"strongest":
				if enemy.hp > best.hp:
					best = enemy
			"closest":
				if absf(enemy.progress - anchor) < absf(best.progress - anchor):
					best = enemy
			_:
				if enemy.progress > best.progress:
					best = enemy
	return best


func enemies_near(center: float, radius: float) -> Array[CardEnemy]:
	var out: Array[CardEnemy] = []
	for enemy in living_enemies():
		if absf(enemy.progress - center) <= radius + 0.0001:
			out.append(enemy)
	return out


func nearest_enemy_to(center: float, radius: float, exclude: Array = []) -> CardEnemy:
	var best: CardEnemy = null
	for enemy in enemies_near(center, radius):
		if exclude.has(enemy):
			continue
		if best == null or absf(enemy.progress - center) < absf(best.progress - center):
			best = enemy
	return best


## The enemy furthest along the track, optionally skipping bosses.
func front_enemy(skip_bosses: bool = false) -> CardEnemy:
	var best: CardEnemy = null
	for enemy in living_enemies():
		if skip_bosses and enemy.is_boss():
			continue
		if best == null or enemy.progress > best.progress:
			best = enemy
	return best


func highest_hp_enemy() -> CardEnemy:
	var list := strongest_enemies(1)
	return list[0] if not list.is_empty() else null


func strongest_enemies(count: int) -> Array[CardEnemy]:
	var list := living_enemies()
	list.sort_custom(func(a: CardEnemy, b: CardEnemy) -> bool:
		return a.hp > b.hp or (a.hp == b.hp and a.enemy_id < b.enemy_id))
	return list.slice(0, count)


## Up to `count` enemies behind `target` on the track, nearest first.
func enemies_behind(target: CardEnemy, count: int) -> Array[CardEnemy]:
	var list: Array[CardEnemy] = []
	for enemy in living_enemies():
		if enemy != target and enemy.progress <= target.progress:
			list.append(enemy)
	list.sort_custom(func(a: CardEnemy, b: CardEnemy) -> bool: return a.progress > b.progress)
	return list.slice(0, count)


## Deals damage after crits, amplification and runes, then the boss's
## modifier, armour and barrier. `tag` names special damage (&"pierce").
## Returns damage dealt to hp.
func deal_damage(enemy: CardEnemy, amount: float, source: CardUnit, can_crit: bool = false,
		extra_crit: float = 0.0, source_id: int = 0, tag: StringName = &"") -> float:
	last_hit_crit = false
	if enemy == null or not enemy.alive or amount <= 0.0:
		return 0.0
	var attacker_id := source.unit_id if source != null else source_id
	if can_crit and source != null and rng.randf() < source.stats.crit_chance + extra_crit:
		amount *= source.stats.crit_damage
		last_hit_crit = true
	amount *= enemy.damage_taken_multiplier(attacker_id)
	if enemy.behavior != null:
		amount = (enemy.behavior as BossBehavior).modify_damage(amount, tag)
	amount *= 1.0 - enemy.armor_percent
	if enemy.barrier_hp > 0.0:
		var soaked := minf(enemy.barrier_hp, amount)
		enemy.barrier_hp -= soaked
		amount -= soaked
	if amount <= 0.0:
		return 0.0
	var dealt := minf(amount, enemy.hp)
	enemy.hp -= amount
	if source != null:
		source.total_damage += dealt
	if enemy.hp <= 0.0:
		_kill(enemy, source)
	return dealt


## Stuns an enemy; an enemy that stops inside a crater sets it off.
func stun(enemy: CardEnemy, duration: float) -> void:
	if enemy.alive and enemy.apply_stun(duration):
		_detonate_craters_at(enemy)


func pull_back(enemy: CardEnemy, distance: float) -> void:
	enemy.progress = maxf(enemy.progress - distance, 0.0)


func _kill(enemy: CardEnemy, killer: CardUnit) -> void:
	enemy.alive = false
	enemy.hp = 0.0
	var reward := enemy.mana_reward if enemy.mana_reward >= 0.0 else float(kill_rewards.get(enemy.kind, mana_per_kill))
	add_mana(reward)
	for other in living_enemies():
		if other.behavior != null:
			(other.behavior as BossBehavior).on_other_enemy_died(enemy)
	dispatcher.enemy_killed(enemy, killer)
	enemy_killed.emit(enemy, killer)
	_detonate_craters_at(enemy)


# --- Hazards -----------------------------------------------------------------

func add_hazard(hazard: Dictionary) -> void:
	hazards.append(hazard)
	hazard_added.emit(hazard)


func hazard_count(kind: StringName, source_id: int) -> int:
	var count := 0
	for hazard in hazards:
		if hazard["kind"] == kind and int(hazard["source_id"]) == source_id:
			count += 1
	return count


func remove_oldest_hazard(kind: StringName, source_id: int) -> void:
	for i in hazards.size():
		if hazards[i]["kind"] == kind and int(hazards[i]["source_id"]) == source_id:
			hazards.remove_at(i)
			return


func _detonate_craters_at(enemy: CardEnemy) -> void:
	for hazard in hazards.duplicate():
		if hazard["kind"] != &"crater" or not hazards.has(hazard):
			continue
		if absf(enemy.progress - float(hazard["center"])) <= float(hazard["radius"]):
			_detonate(hazard)


func _detonate(hazard: Dictionary) -> void:
	hazards.erase(hazard)
	var source := unit_by_id(int(hazard["source_id"]))
	for enemy in enemies_near(float(hazard["center"]), float(hazard["radius"])):
		var damage := float(hazard["damage"])
		if enemy.is_miniboss_or_boss():
			damage += enemy.max_hp * float(hazard.get("miniboss_max_hp_percent", 0.0))
		deal_damage(enemy, damage, source, false, 0.0, int(hazard["source_id"]))
	hazard_detonated.emit(hazard)


# --- Simulation step ---------------------------------------------------------

## Runs the battle for `seconds` in fixed steps.
func run(seconds: float) -> void:
	var steps := ceili(seconds / STEP)
	for i in steps:
		step(STEP)


func step(delta: float) -> void:
	if is_over():
		return
	time += delta
	var units := board.all_units()
	board.tick_tile_effects(delta)
	for unit in units:
		unit.tick_effects(delta)
		if board.has_web(unit.tile_index):
			var web := board.webs[unit.tile_index] as Dictionary
			unit.add_debuff("webbed", delta * 2.0, float(web["attack_speed_multiplier"]))
	_tick_tethers(delta)
	for unit in units:
		if board.unit_at(unit.tile_index) != unit:
			continue  # merged away during this step
		if board.is_tile_stunned(unit.tile_index):
			continue  # Golem Chief stun: no attacks or abilities
		dispatcher.tick_unit(unit, delta)
		_tick_attack(unit, delta)
	_tick_enemies(delta)
	_tick_hazards(delta)
	_drop_finished_enemies()


func _tick_attack(unit: CardUnit, delta: float) -> void:
	unit.attack_cooldown -= delta
	if unit.attack_cooldown > 0.0:
		return
	var target := pick_target(unit)
	if target == null:
		unit.attack_cooldown = 0.0
		return
	unit.attack_cooldown += 1.0 / maxf(unit.effective_attack_speed(), 0.01)
	basic_attack(unit, target)


## One basic attack: damage with buffs, auras and the handler's modifier,
## then the dispatcher's after-attack triggers.
func basic_attack(unit: CardUnit, target: CardEnemy) -> float:
	if target.evasion > 0.0 and rng.randf() < target.evasion:
		# A miss: no damage and no on-hit or attack-count triggers.
		unit.total_attacks += 1
		attack_dodged.emit(unit, target)
		return 0.0
	var damage := unit.stats.attack_damage * (1.0 + unit.buff_damage() + aura_bonus(unit)) + unit.buff_flat_damage()
	damage = unit.handler.modify_attack_damage(target, damage)
	var dealt := deal_damage(target, damage, unit, true, unit.handler.bonus_crit_chance(target))
	unit.total_attacks += 1
	unit_attacked.emit(unit, target, dealt, last_hit_crit)
	dispatcher.after_attack(unit, target, dealt)
	return dealt


func _tick_tethers(delta: float) -> void:
	for i in range(board.tethers.size() - 1, -1, -1):
		var tether := board.tethers[i]
		tether["remaining"] = float(tether["remaining"]) - delta
		tether["tick_timer"] = float(tether["tick_timer"]) - delta
		if float(tether["tick_timer"]) <= 0.0:
			tether["tick_timer"] = float(tether["tick_timer"]) + TETHER_TICK
			_zap_tether(tether)
		if float(tether["remaining"]) <= 0.0:
			board.tethers.remove_at(i)


func _zap_tether(tether: Dictionary) -> void:
	var source := unit_by_id(int(tether["source_id"]))
	var stunned: PackedInt32Array = tether["stunned_tiles"]
	for tile: int in tether["tiles"] as PackedInt32Array:
		var enemy := nearest_enemy_to(CardBoard.track_anchor(tile, track_length), track_length)
		if enemy == null:
			continue
		enemy.apply_slow("arc_conduit", float(tether["slow_percent"]), TETHER_TICK + 0.2)
		if float(tether["stun"]) > 0.0 and not stunned.has(tile):
			stunned.append(tile)
			stun(enemy, float(tether["stun"]))
		deal_damage(enemy, float(tether["tick_damage"]), source, false, 0.0, int(tether["source_id"]))
	tether["stunned_tiles"] = stunned


func _tick_enemies(delta: float) -> void:
	for enemy in living_enemies():
		var dots := enemy.collect_dot(delta)
		for source_id: Variant in dots.keys():
			var due := float(dots[source_id])
			deal_damage(enemy, due, unit_by_id(int(source_id)), false, 0.0, int(source_id))
			if not enemy.alive:
				break
		if not enemy.alive:
			continue
		enemy.tick_statuses(delta)
		_move_enemy(enemy, delta)
		if enemy.blink_interval > 0.0 and not enemy.is_stunned():
			enemy.blink_timer -= delta
			if enemy.blink_timer <= 0.0:
				enemy.blink_timer += enemy.blink_interval
				enemy.progress += enemy.blink_distance
		if enemy.behavior != null:
			(enemy.behavior as BossBehavior).tick(delta)
		if enemy.kind == CardEnemy.KIND_SABOTEUR:
			enemy.sabotage_cooldown -= delta
			if enemy.sabotage_cooldown <= 0.0:
				enemy.sabotage_cooldown += SABOTAGE_INTERVAL
				sabotage(enemy)
		_tick_enemy_attack(enemy, delta)
		if enemy.progress >= track_length:
			enemy.alive = false
			enemy.leaked = true
			lives = maxi(lives - 1, 0)
			enemy_leaked.emit(enemy)
			lives_changed.emit(lives)


func _move_enemy(enemy: CardEnemy, delta: float) -> void:
	var next := enemy.progress + enemy.current_speed() * delta
	if enemy.vanguard_gap > 0.0:
		var vanguard := _front_melee_ahead_of(enemy)
		if vanguard != null:
			next = minf(next, maxf(enemy.progress, vanguard.progress - enemy.vanguard_gap))
	if enemy.pause_at_range_sec > 0.0 and not enemy.paused_once and enemy.can_attack():
		var range_start := track_length - enemy.attack_range
		if next >= range_start:
			next = maxf(enemy.progress, range_start)
			enemy.paused_once = true
			enemy.pause_remaining = enemy.pause_at_range_sec
			enemy.attack_cooldown = 0.0
	enemy.progress = next


## The living melee enemy furthest along the track, if it is ahead of `enemy`.
func _front_melee_ahead_of(enemy: CardEnemy) -> CardEnemy:
	var best: CardEnemy = null
	for other in living_enemies():
		if other != enemy and other.is_melee() and other.progress > enemy.progress \
				and (best == null or other.progress > best.progress):
			best = other
	return best


## Attack timing for the enemy spec. Attacks are animation only (no damage to
## the gate or units); a bell pulse still speeds up nearby allies.
func _tick_enemy_attack(enemy: CardEnemy, delta: float) -> void:
	if not enemy.can_attack():
		return
	enemy.attacking = enemy.progress >= track_length - enemy.attack_range - 0.0001
	var pulses := enemy.attack_style == CardEnemy.ATTACK_PULSE
	if enemy.is_stunned() or not (enemy.attacking or pulses):
		return
	enemy.attack_cooldown -= delta
	if enemy.attack_cooldown > 0.0:
		return
	enemy.attack_cooldown += enemy.attack_interval
	if pulses:
		bell_pulse(enemy)
	if enemy.attacking:
		enemy_attacked.emit(enemy, enemy.attack_style)


## Bell-Wraith pulse: every other enemy within pulse_radius tiles moves
## speed_buff_percent faster for speed_buff_sec.
func bell_pulse(source: CardEnemy) -> Array[CardEnemy]:
	var buffed: Array[CardEnemy] = []
	for other in enemies_near(source.progress, source.pulse_radius):
		if other != source:
			other.apply_speed_buff(source.speed_buff_percent, source.speed_buff_sec)
			buffed.append(other)
	enemy_pulsed.emit(source, buffed)
	return buffed


## A saboteur jams one random unit. A ward on its tile or a shield on the
## unit blocks the jam (wards first).
func sabotage(saboteur: CardEnemy, forced_victim: CardUnit = null) -> CardUnit:
	var units := board.all_units()
	if units.is_empty():
		return null
	var victim := forced_victim if forced_victim != null else units[rng.randi_range(0, units.size() - 1)]
	if block_board_attack(victim, saboteur):
		return victim
	victim.add_debuff("jammed", JAM_DURATION, JAM_SPEED_MULTIPLIER)
	return victim


## An enemy attack on a unit (jam, tile stun). A ward on its tile or a
## shield on the unit takes it instead (wards first). True when blocked.
func block_board_attack(victim: CardUnit, attacker: CardEnemy) -> bool:
	var ward_source := board.consume_ward(victim.tile_index)
	if ward_source >= 0:
		ward_broken.emit(victim.tile_index)
		dispatcher.ward_broken(victim.tile_index, ward_source, attacker)
		return true
	if victim.has_shield():
		var shield_source := victim.break_shield()
		shield_broken.emit(victim)
		dispatcher.shield_broken(victim, shield_source)
		return true
	return false


func _tick_hazards(delta: float) -> void:
	for hazard in hazards.duplicate():
		if hazard["kind"] == &"scorch":
			var source_id := int(hazard["source_id"])
			for enemy in enemies_near(float(hazard["center"]), float(hazard["radius"])):
				deal_damage(enemy, float(hazard["dps"]) * delta, unit_by_id(source_id), false, 0.0, source_id)
		hazard["remaining"] = float(hazard["remaining"]) - delta
		if float(hazard["remaining"]) <= 0.0:
			hazards.erase(hazard)


func _drop_finished_enemies() -> void:
	for i in range(enemies.size() - 1, -1, -1):
		if not enemies[i].alive:
			enemies.remove_at(i)
