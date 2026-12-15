extends CardAbility
## Hex Scribe · Discordant Rune (on_interval).
## Every interval it writes a rune on the strongest enemies: they take bonus
## damage from every unit except the Scribe itself. Merge bonus: two targets
## and a longer rune.


func on_trigger(_target: CardEnemy) -> void:
	var count := int(unit.bonus("targets_per_cast_override", unit.param("targets_per_cast", 1.0)))
	var duration := unit.param("rune_duration_sec") + unit.bonus("rune_duration_add_sec")
	var marked := battle.strongest_enemies(count)
	for enemy in marked:
		enemy.add_rune(unit.unit_id, unit.param("cross_unit_bonus_damage"), duration)
	announce("%d runes" % marked.size())
