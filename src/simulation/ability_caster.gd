class_name AbilityCaster
extends RefCounted
## Carries out Warden abilities on a BattleState. Every rule for what an
## ability does lives here; numbers come from AbilityDefinition data.


## Checks whether a Warden's ability can be used now, without changing state.
static func check(state: BattleState, unit_id: int) -> int:
	if state.is_over():
		return ActionResult.Code.BATTLE_OVER
	var unit := state.get_unit(unit_id)
	if unit == null:
		return ActionResult.Code.UNKNOWN_UNIT
	if not unit.is_ability_ready():
		return ActionResult.Code.ABILITY_NOT_READY
	if unit.definition.ability.needs_target() and _aim(state, unit) == null:
		return ActionResult.Code.NO_TARGET_IN_RANGE
	return ActionResult.Code.OK


## Uses a Warden's ability and empties its charge. Returns an
## ActionResult.Code; state is unchanged unless it is OK.
static func cast(state: BattleState, unit_id: int) -> int:
	var code := check(state, unit_id)
	if code != ActionResult.Code.OK:
		return code
	var unit := state.get_unit(unit_id)
	var ability := unit.definition.ability
	unit.charged_attacks = 0
	var center := state.layout.rift_core_position
	if ability.needs_target():
		center = _aim(state, unit).position()
	match ability.kind:
		AbilityDefinition.Kind.INFERNO_WAVE:
			var damage := ability.damage * DamageCalculator.tier_multiplier(unit.tier)
			for enemy in state.enemies_near(center, ability.radius):
				StatusLogic.apply(enemy, ability.effect, ability.effect.max_stacks)
				state.damage_enemy(enemy, damage, false)
		AbilityDefinition.Kind.FROZEN_GROUND, AbilityDefinition.Kind.THUNDERSTORM:
			state.add_zone(unit, ability, center)
		AbilityDefinition.Kind.ROOTED_DOMINION:
			var damage := ability.damage * DamageCalculator.tier_multiplier(unit.tier)
			for enemy in state.enemies_near(center, ability.radius):
				StatusLogic.root(enemy, ability.duration)
				if damage > 0.0:
					state.damage_enemy(enemy, damage, false)
		AbilityDefinition.Kind.SANCTUARY_SHIELD:
			state.add_bonus_shield(ability.magnitude, ability.duration)
			for enemy in state.get_enemies():
				if Targeting.within(center, ability.radius, enemy.position()):
					enemy.distance = maxf(enemy.distance - ability.knockback, 0.0)
		AbilityDefinition.Kind.RADIANT_RESTORATION:
			state.heal_core(roundi(ability.magnitude))
			state.add_global_haste(ability.haste, ability.duration)
	state.ability_used.emit(unit, center)
	return ActionResult.Code.OK


## Targeted abilities aim at the densest group in the Warden's range.
static func _aim(state: BattleState, unit: WardenUnit) -> EnemyUnit:
	return Targeting.select(unit.position, unit.definition.stats.attack_range, state.get_enemies(), TargetPriority.Mode.DENSEST)
