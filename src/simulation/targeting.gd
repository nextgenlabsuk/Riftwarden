class_name Targeting
extends RefCounted
## Chooses which enemy a Warden attacks. Range is measured on the ground
## plane. Dead enemies are never chosen. Ties go to the lowest unit id so
## results are deterministic.


static func in_range(origin: Vector3, attack_range: float, enemy: EnemyUnit) -> bool:
	var p := enemy.position()
	var dx := p.x - origin.x
	var dz := p.z - origin.z
	return dx * dx + dz * dz <= attack_range * attack_range


static func select(origin: Vector3, attack_range: float, enemies: Array[EnemyUnit], mode: TargetPriority.Mode) -> EnemyUnit:
	var best: EnemyUnit = null
	var best_score := INF
	for enemy in enemies:
		if not enemy.alive or not in_range(origin, attack_range, enemy):
			continue
		var score := _score(origin, enemy, mode)
		if best == null or score < best_score or (score == best_score and enemy.unit_id < best.unit_id):
			best = enemy
			best_score = score
	return best


## Lower is better.
static func _score(origin: Vector3, enemy: EnemyUnit, mode: TargetPriority.Mode) -> float:
	match mode:
		TargetPriority.Mode.FIRST:
			return enemy.remaining_distance()
		TargetPriority.Mode.CLOSEST:
			var p := enemy.position()
			return Vector2(p.x - origin.x, p.z - origin.z).length_squared()
		TargetPriority.Mode.STRONGEST:
			return -enemy.health
		TargetPriority.Mode.WEAKEST:
			return enemy.health
	return 0.0
