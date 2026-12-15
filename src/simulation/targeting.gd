class_name Targeting
extends RefCounted
## Chooses which enemy a Warden attacks. Range is measured on the ground
## plane. Dead enemies are never chosen. Ties go to the lowest unit id so
## results are deterministic.

## DENSEST counts enemies within this many metres of a candidate.
const DENSITY_RADIUS: float = 2.0


static func in_range(origin: Vector3, attack_range: float, enemy: EnemyUnit) -> bool:
	return within(origin, attack_range, enemy.position())


## Ground-plane distance check.
static func within(origin: Vector3, radius: float, point: Vector3) -> bool:
	var dx := point.x - origin.x
	var dz := point.z - origin.z
	return dx * dx + dz * dz <= radius * radius


static func select(origin: Vector3, attack_range: float, enemies: Array[EnemyUnit], mode: TargetPriority.Mode) -> EnemyUnit:
	var best: EnemyUnit = null
	var best_score := INF
	for enemy in enemies:
		if not enemy.alive or not in_range(origin, attack_range, enemy):
			continue
		var score := _score(origin, enemy, mode, enemies)
		if best == null or score < best_score or (score == best_score and enemy.unit_id < best.unit_id):
			best = enemy
			best_score = score
	return best


## Living enemies within radius of a point, in spawn order.
static func enemies_near(center: Vector3, radius: float, enemies: Array[EnemyUnit]) -> Array[EnemyUnit]:
	var result: Array[EnemyUnit] = []
	for enemy in enemies:
		if enemy.alive and within(center, radius, enemy.position()):
			result.append(enemy)
	return result


## Lower is better.
static func _score(origin: Vector3, enemy: EnemyUnit, mode: TargetPriority.Mode, enemies: Array[EnemyUnit]) -> float:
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
		TargetPriority.Mode.DENSEST:
			# Most neighbours wins; among equals, the one nearest the Core.
			var neighbours := enemies_near(enemy.position(), DENSITY_RADIUS, enemies).size()
			return -float(neighbours) * 1000.0 + enemy.remaining_distance()
	return 0.0
