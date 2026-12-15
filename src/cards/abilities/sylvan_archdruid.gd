extends CardAbility
## Sylvan Archdruid · Living Bark (passive_aura_and_interval).
## Passive: adjacent allies deal bonus damage. Every interval: the
## lowest-rank ally gets a bark shield that blocks one saboteur debuff.
## Merge bonus (on_shield_break): when a shield it gave breaks, that ally
## gets bonus attack speed for a while.


func aura_damage_bonus() -> float:
	return unit.param("adjacent_damage_bonus")


func on_trigger(_target: CardEnemy) -> void:
	var allies := battle.allies_of(unit)
	if allies.is_empty():
		return
	var lowest := allies[0]
	for ally in allies:
		if ally.merge_rank < lowest.merge_rank:
			lowest = ally
	lowest.add_shield(unit.unit_id, unit.param("shield_duration_sec"))
	announce("shield unit %d" % lowest.unit_id)


func on_shield_break(holder: CardUnit) -> void:
	var speed := unit.bonus("post_break_attack_speed_bonus")
	if speed > 0.0:
		holder.add_buff("living_bark", unit.bonus("post_break_duration_sec"), speed)
