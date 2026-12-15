extends CardAbility
## Hollow Cantor · Acoustic Resonance (on_stack_full).
## Each attack adds a resonance stack. At full stacks it bursts around its
## target. Merge bonus: fewer stacks needed, and the burst hits elites,
## minibosses and bosses harder.


func on_trigger(target: CardEnemy) -> void:
	if target == null:
		return
	var damage := scaled(unit.param("burst_damage"))
	var hit := battle.enemies_near(target.progress, unit.param("burst_radius"))
	for enemy in hit:
		var multiplier := unit.bonus("elite_burst_multiplier", 1.0) if enemy.is_elite() else 1.0
		battle.deal_damage(enemy, damage * multiplier, unit)
	announce("%d hit" % hit.size())
