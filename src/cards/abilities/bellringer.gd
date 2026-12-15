extends CardAbility
## Bellringer · Bronze Toll (on_interval).
## Every interval a sound wave around the front enemy interrupts (briefly
## stuns) everything in its radius. Merge bonus: bigger and longer.


func on_trigger(_target: CardEnemy) -> void:
	var front := battle.front_enemy()
	if front == null:
		return
	var radius := unit.param("wave_radius") + unit.bonus("wave_radius_add")
	var duration := unit.param("interrupt_duration_sec") + unit.bonus("interrupt_duration_add_sec")
	var hit := battle.enemies_near(front.progress, radius)
	for enemy in hit:
		battle.stun(enemy, duration)
	announce("%d interrupted" % hit.size())
