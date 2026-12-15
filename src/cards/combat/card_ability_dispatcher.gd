class_name CardAbilityDispatcher
extends RefCounted
## Routes battle events to ability handlers according to each card's trigger.
## The dispatcher owns *when* an ability fires; the handler owns *what* it does.
##
## Trigger        | Fired by
## on_interval    | the unit's ability timer, every interval
## passive_aura_and_interval | the same timer; the aura is read every attack
## on_cooldown    | the timer, but only once a target is in reach
## on_attack_count| every Nth basic attack
## on_stack_full  | a resonance stack per attack; fires at the required count
## on_hit         | every basic attack that lands
## on_target_mark | the handler's own targeting; kills go to on_enemy_killed
## on_merge       | the unit being merged away
## on_board_event | board events whose name matches the card's "event"
## continuous_channel | every attack (damage ramp) and every step (ramp timer)
## Merge bonus triggers (on_merge, on_marked_kill, on_shield_break,
## on_ward_break) reach handlers through the same hooks.

const TIMED_TRIGGERS: Array[String] = ["on_interval", "passive_aura_and_interval", "on_cooldown"]

# Weak: the battle owns the dispatcher.
var battle: CardBattle:
	get:
		return _battle_ref.get_ref() as CardBattle

var _battle_ref: WeakRef


func _init(owner: CardBattle) -> void:
	_battle_ref = weakref(owner)


## Runs the unit's timers for one step. Basic attacks are run by the battle.
func tick_unit(unit: CardUnit, delta: float) -> void:
	var trigger := unit.trigger()
	if TIMED_TRIGGERS.has(trigger):
		_tick_timer(unit, trigger, delta)
	unit.handler.on_tick(delta)


func _tick_timer(unit: CardUnit, trigger: String, delta: float) -> void:
	unit.ability_cooldown -= delta
	if unit.ability_cooldown > 0.0:
		return
	var target: CardEnemy = null
	if trigger == "on_cooldown":
		target = battle.pick_target(unit)
		if target == null:
			unit.ability_cooldown = 0.0  # ready, waiting for something to hit
			return
	else:
		target = battle.pick_target(unit)
	unit.ability_cooldown += unit.handler.interval()
	if unit.ability_cooldown <= 0.0:
		unit.ability_cooldown = unit.handler.interval()
	unit.handler.on_trigger(target)


## Called by the battle after each basic attack lands.
func after_attack(unit: CardUnit, target: CardEnemy, damage: float) -> void:
	unit.handler.on_hit(target, damage)
	match unit.trigger():
		"on_attack_count":
			unit.attack_counter += 1
			if unit.attack_counter >= unit.handler.attack_threshold():
				unit.attack_counter = 0
				unit.handler.on_trigger(target)
		"on_stack_full":
			unit.resonance_stacks += 1
			if unit.resonance_stacks >= unit.handler.stacks_required():
				unit.resonance_stacks = 0
				unit.handler.on_trigger(target)


func enemy_killed(enemy: CardEnemy, killer: CardUnit) -> void:
	for unit in battle.board.all_units():
		unit.handler.on_enemy_killed(enemy, killer)


func units_merged(source: CardUnit, target: CardUnit, result: CardUnit) -> void:
	source.handler.on_consumed_in_merge(target, result)
	target.handler.on_consumed_in_merge(source, result)


func board_event(event: String, data: Dictionary) -> void:
	for unit in battle.board.all_units():
		if unit.trigger() == "on_board_event":
			unit.handler.on_board_event(event, data)


func shield_broken(holder: CardUnit, source_id: int) -> void:
	var source := battle.unit_by_id(source_id)
	if source != null:
		source.handler.on_shield_break(holder)


func ward_broken(tile: int, source_id: int, saboteur: CardEnemy) -> void:
	var source := battle.unit_by_id(source_id)
	if source != null:
		source.handler.on_ward_break(tile, saboteur)
