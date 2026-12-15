class_name CardAbility
extends RefCounted
## Base class for one card's ability. Each of the 20 cards has a subclass in
## this folder, registered by card id in CardAbilities.
##
## The dispatcher decides *when* things happen from the card's trigger; a
## handler decides *what* happens. Every tuning number is read from the card's
## JSON through unit.param() and unit.bonus(), never hard-coded.
##
## Hooks the dispatcher calls (all optional):
## - on_added / on_removed: the unit joined or left the board.
## - on_trigger(target): the trigger fired (interval, cooldown, attack count,
##   full stacks). target is the unit's current target, or null.
## - on_tick(delta): every step, for handlers with their own timers.
## - on_hit(target, damage): after each basic attack lands.
## - on_enemy_killed(enemy, killer): any enemy died.
## - on_consumed_in_merge(partner, result): this unit was merged away.
## - on_board_event(event, data): a board event named in the card's JSON.
## - on_shield_break(holder): a shield this unit gave was broken.
## - on_ward_break(tile, saboteur): a ward this unit placed was used up.
## Modifiers the battle asks for:
## - pick_target(): override targeting (return null for the default).
## - modify_attack_damage(target, damage): change a basic attack's damage.
## - bonus_crit_chance(target): extra crit chance against target.
## - aura_damage_bonus(): damage bonus this unit gives adjacent allies.

# Held weakly: the unit and battle own this handler, so strong references
# back would form cycles that RefCounted never frees.
var unit: CardUnit:
	get:
		return _unit_ref.get_ref() as CardUnit if _unit_ref != null else null
	set(value):
		_unit_ref = weakref(value) if value != null else null
var battle: CardBattle:
	get:
		return _battle_ref.get_ref() as CardBattle if _battle_ref != null else null
	set(value):
		_battle_ref = weakref(value) if value != null else null

var _unit_ref: WeakRef
var _battle_ref: WeakRef


func _init(owner: CardUnit) -> void:
	unit = owner


## Seconds between timed triggers, after merge bonus reductions.
func interval() -> float:
	var base := unit.ability_number("interval_sec", unit.ability_number("cooldown_sec", 0.0))
	var reduction := unit.bonus("interval_reduction_sec", 0.0) + unit.bonus("cooldown_reduction_sec", 0.0)
	return maxf(base - reduction, 0.5)


## Seconds before the first timed trigger.
func first_cooldown() -> float:
	return interval()


## Attacks needed for on_attack_count, after any merge bonus override.
func attack_threshold() -> int:
	return int(unit.bonus("attack_threshold_override", unit.ability_number("attack_threshold", 1.0)))


## Stacks needed for on_stack_full, after any merge bonus override.
func stacks_required() -> int:
	return int(unit.bonus("stacks_required_override", unit.ability_number("stacks_required", 1.0)))


## Scales a flat ability number (damage, dps) with the unit's rank and power.
func scaled(value: float) -> float:
	return value * unit.stats.power_multiplier


func ability_name() -> String:
	return str(unit.ability.get("name", ""))


## Tells the battle the ability went off (for VFX, logs and tests).
func announce(detail: String = "") -> void:
	if battle != null:
		battle.ability_fired.emit(unit, ability_name(), detail)


func on_added() -> void:
	pass


func on_removed() -> void:
	pass


func on_trigger(_target: CardEnemy) -> void:
	pass


func on_tick(_delta: float) -> void:
	pass


func on_hit(_target: CardEnemy, _damage: float) -> void:
	pass


func on_enemy_killed(_enemy: CardEnemy, _killer: CardUnit) -> void:
	pass


func on_consumed_in_merge(_partner: CardUnit, _result: CardUnit) -> void:
	pass


func on_board_event(_event: String, _data: Dictionary) -> void:
	pass


func on_shield_break(_holder: CardUnit) -> void:
	pass


func on_ward_break(_tile: int, _saboteur: CardEnemy) -> void:
	pass


func pick_target() -> CardEnemy:
	return null


func modify_attack_damage(_target: CardEnemy, damage: float) -> float:
	return damage


func bonus_crit_chance(_target: CardEnemy) -> float:
	return 0.0


func aura_damage_bonus() -> float:
	return 0.0
