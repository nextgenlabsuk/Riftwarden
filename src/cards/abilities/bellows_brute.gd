extends CardAbility
## Bellows Brute · Furnace Vent (on_attack_count).
## Every Nth attack vents steam over the target and enemies near it. The cone
## is measured along the track: its reach is cone_radius scaled by the cone
## angle relative to the base 60°, so the merge bonus's wider cone hits more.
## Merge bonus: vents every 4th attack and a wider cone.


func vent_radius() -> float:
	var base_angle := unit.param("cone_angle_deg", 60.0)
	var angle := unit.bonus("cone_angle_deg", base_angle)
	return unit.param("cone_radius") * angle / maxf(base_angle, 1.0)


func on_trigger(target: CardEnemy) -> void:
	if target == null:
		return
	var damage := unit.stats.attack_damage * unit.param("steam_damage_multiplier")
	var hit := battle.enemies_near(target.progress, vent_radius())
	for enemy in hit:
		battle.deal_damage(enemy, damage, unit)
	announce("%d hit" % hit.size())
