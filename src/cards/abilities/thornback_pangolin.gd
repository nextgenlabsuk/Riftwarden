extends CardAbility
## Thornback Pangolin · Shell-Spike Volley (on_interval).
## Every interval it shreds its target (the strongest enemy): the target
## takes extra damage from every source for a while. Merge bonus: lasts
## longer and stacks twice.


func on_trigger(target: CardEnemy) -> void:
	if target == null:
		return
	var max_stacks := int(unit.bonus("max_stacks_override", unit.param("max_stacks", 1.0)))
	target.add_amp(unit.param("damage_taken_amplification"),
		unit.param("debuff_duration_sec") + unit.bonus("debuff_duration_add_sec"), max_stacks)
	announce("x%d" % target.amp_stacks)
