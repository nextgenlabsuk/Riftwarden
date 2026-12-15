extends BossBehavior
## Sunstone Goliath: absorbs pierce damage, and hits smaller than
## burst_threshold_percent_max_hp of its max hp only deal small_hit_multiplier
## of their damage. Big burst hits (slams, executes, crits) land in full.


func modify_damage(amount: float, tag: StringName) -> float:
	var boss := enemy
	if boss == null:
		return amount
	if tag == &"pierce":
		var absorbed := amount * clampf(number("pierce_absorb_percent", 1.0), 0.0, 1.0)
		battle.damage_absorbed.emit(boss, absorbed)
		amount -= absorbed
	if amount > 0.0 and amount < boss.max_hp * number("burst_threshold_percent_max_hp", 0.01):
		var reduced := amount * (1.0 - number("small_hit_multiplier", 0.35))
		battle.damage_absorbed.emit(boss, reduced)
		amount -= reduced
	return amount
