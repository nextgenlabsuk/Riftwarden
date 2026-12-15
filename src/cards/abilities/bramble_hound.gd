extends CardAbility
## Bramble Hound · Thorn Lunge (on_cooldown).
## When off cooldown and an enemy is in reach, it lunges for a damage
## multiple and adds a bleed stack (up to a cap). Merge bonus: more stacks
## and a shorter cooldown.


func on_trigger(target: CardEnemy) -> void:
	if target == null:
		return
	battle.deal_damage(target, unit.stats.attack_damage * unit.param("lunge_damage_multiplier"), unit, true)
	if not target.alive:
		return
	var max_stacks := int(unit.param("max_bleed_stacks") + unit.bonus("max_bleed_stacks_add"))
	var stacks := target.add_bleed_stack(unit.unit_id, scaled(unit.param("bleed_dps_per_stack")),
		unit.param("bleed_duration_sec"), max_stacks)
	unit.bleed_stacks[target.enemy_id] = stacks
	announce("bleed x%d" % stacks)
