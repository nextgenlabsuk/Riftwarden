extends CardAbility
## Clockwork Sentinel · Four-Beat Pendulum (on_attack_count).
## Every 4th beat it slams its target for a damage multiple with extra crit
## chance. Merge bonus: a bigger slam that also splashes nearby enemies.


func on_trigger(target: CardEnemy) -> void:
	if target == null or not target.alive:
		return
	var multiplier := unit.param("slam_damage_multiplier") + unit.bonus("slam_damage_multiplier_add")
	var slam := unit.stats.attack_damage * multiplier
	var center := target.progress
	var dealt := battle.deal_damage(target, slam, unit, true, unit.param("slam_bonus_crit_chance"))
	var radius := unit.bonus("splash_radius")
	if radius > 0.0:
		for enemy in battle.enemies_near(center, radius):
			if enemy != target:
				battle.deal_damage(enemy, dealt * unit.bonus("splash_damage_ratio"), unit)
	announce("slam %.0f" % dealt)
