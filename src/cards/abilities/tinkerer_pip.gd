extends CardAbility
## Tinkerer Pip · Quick-Wrench Tuneup (on_interval).
## Every interval a random ally gets bonus attack speed for a while.
## Merge bonus: a bigger speed bonus and a chance to cleanse a debuff.


func on_trigger(_target: CardEnemy) -> void:
	var allies := battle.allies_of(unit)
	var ally: CardUnit = unit if allies.is_empty() else allies[battle.rng.randi_range(0, allies.size() - 1)]
	var speed := unit.param("attack_speed_bonus") + unit.bonus("attack_speed_bonus_add")
	ally.add_buff("tuneup", unit.param("duration_sec"), speed)
	var chance := unit.bonus("cleanse_minor_debuff_chance")
	if chance > 0.0 and battle.rng.randf() < chance:
		ally.cleanse(1)
	announce("unit %d" % ally.unit_id)
