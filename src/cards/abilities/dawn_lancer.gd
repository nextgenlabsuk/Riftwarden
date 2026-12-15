extends CardAbility
## Dawn Lancer · Sun-Lance Pierce (on_hit).
## Each hit pierces through to the next enemy behind the target for part of
## the damage. Merge bonus: more pierce damage and bonus crit against bosses.


func on_hit(target: CardEnemy, damage: float) -> void:
	var ratio := unit.bonus("pierce_damage_ratio_override", unit.param("pierce_damage_ratio"))
	for enemy in battle.enemies_behind(target, int(unit.param("pierce_targets", 1.0))):
		battle.deal_damage(enemy, damage * ratio, unit, false, 0.0, 0, &"pierce")


func bonus_crit_chance(target: CardEnemy) -> float:
	return unit.bonus("boss_crit_chance_bonus") if target.is_boss() else 0.0
