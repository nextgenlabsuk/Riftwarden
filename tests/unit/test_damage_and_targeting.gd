extends TestCase

var route: RoutePath


func before_each() -> void:
	route = RoutePath.new(PackedVector3Array([Vector3(-20, 0, 0), Vector3(20, 0, 0)]))


func _enemy(id: int, distance: float, health: float) -> EnemyUnit:
	var e := EnemyUnit.new(id, Fixtures.make_enemy(health), route, 0)
	e.distance = distance
	e.health = health
	return e


func test_damage_pipeline() -> void:
	assert_almost_eq(DamageCalculator.outgoing(10.0, 1, false, 2.0), 10.0, 0.0001)
	assert_almost_eq(DamageCalculator.outgoing(10.0, 1, true, 2.0), 20.0, 0.0001)
	assert_almost_eq(DamageCalculator.outgoing(10.0, 3, false, 2.0), 15.0, 0.0001, "tier 3 is +50%")
	assert_almost_eq(DamageCalculator.mitigate(10.0, 4.0), 6.0, 0.0001)
	assert_almost_eq(DamageCalculator.mitigate(3.0, 10.0), 1.0, 0.0001, "armour floor")


func test_out_of_range_and_dead_enemies_ignored() -> void:
	var origin := Vector3(0, 1.2, 5)
	var far := _enemy(1, 20.0, 50)  # at x=0 z=0: 5 m away
	var dead := _enemy(2, 20.0, 50)
	dead.alive = false
	var enemies: Array[EnemyUnit] = [dead, far]
	assert_eq(Targeting.select(origin, 4.9, enemies, TargetPriority.Mode.FIRST), null, "5 m is outside 4.9 m range")
	assert_eq(Targeting.select(origin, 5.1, enemies, TargetPriority.Mode.FIRST), far, "height is ignored; dead skipped")
	var none: Array[EnemyUnit] = []
	assert_null(Targeting.select(origin, 100.0, none, TargetPriority.Mode.FIRST))


func test_priorities() -> void:
	var origin := Vector3(0, 0, 0)
	var leader := _enemy(1, 24.0, 30)    # x=4, furthest along
	var nearest := _enemy(2, 20.5, 80)   # x=0.5
	var tank := _enemy(3, 17.0, 200)     # x=-3
	var enemies: Array[EnemyUnit] = [tank, nearest, leader]
	assert_eq(Targeting.select(origin, 10.0, enemies, TargetPriority.Mode.FIRST), leader)
	assert_eq(Targeting.select(origin, 10.0, enemies, TargetPriority.Mode.CLOSEST), nearest)
	assert_eq(Targeting.select(origin, 10.0, enemies, TargetPriority.Mode.STRONGEST), tank)
	assert_eq(Targeting.select(origin, 10.0, enemies, TargetPriority.Mode.WEAKEST), leader)


func test_ties_break_by_lowest_id() -> void:
	var a := _enemy(7, 20.0, 50)
	var b := _enemy(3, 20.0, 50)
	var enemies: Array[EnemyUnit] = [a, b]
	assert_eq(Targeting.select(Vector3.ZERO, 10.0, enemies, TargetPriority.Mode.STRONGEST), b)
