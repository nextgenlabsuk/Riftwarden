extends CardAbility
## Sporeling · Puffball Pop (on_hit).
## Each hit pops a puffball around the target: poison and a slow on every
## enemy in the radius. Merge bonus: the puff bounces to another enemy close
## by and pops again.


func on_hit(target: CardEnemy, _damage: float) -> void:
	_pop(target.progress)
	var bounces := int(unit.bonus("bounce_count"))
	var last := target
	for i in bounces:
		var next := battle.nearest_enemy_to(last.progress, unit.bonus("bounce_range"), [last])
		if next == null:
			break
		_pop(next.progress)
		last = next


func _pop(center: float) -> void:
	var duration := unit.param("poison_duration_sec")
	for enemy in battle.enemies_near(center, unit.param("aoe_radius")):
		enemy.apply_poison(unit.unit_id, scaled(unit.param("poison_dps")), duration)
		enemy.apply_slow("puffball", unit.param("slow_percent"), duration)
