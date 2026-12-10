extends TestCase


func _run(runner: WaveRunner, seconds: float, dt: float = 0.1) -> Array:
	var all: Array = []
	var t := 0.0
	while t < seconds - 0.00001:
		all.append_array(runner.tick(dt))
		t += dt
	return all


func test_preparation_then_spawns_at_intervals() -> void:
	var set := Fixtures.make_waves(Fixtures.hollowling(), 3, 1.0)
	set.preparation_time = 2.0
	var runner := WaveRunner.new(set, 2)
	assert_eq(runner.phase, WaveRunner.Phase.PREPARING)
	assert_eq(_run(runner, 1.9).size(), 0, "nothing during preparation")
	assert_eq(_run(runner, 0.2).size(), 1, "first spawn when the wave starts")
	assert_eq(runner.wave_number, 1)
	assert_eq(_run(runner, 1.0).size(), 1)
	assert_eq(_run(runner, 1.0).size(), 1)
	assert_true(runner.is_done())
	assert_eq(_run(runner, 5.0).size(), 0)


func test_begin_now_skips_preparation() -> void:
	var set := Fixtures.make_waves(Fixtures.hollowling(), 1)
	set.preparation_time = 30.0
	var runner := WaveRunner.new(set, 2)
	runner.begin_now()
	assert_eq(runner.tick(0.1).size(), 1)


func test_alternating_routes() -> void:
	var runner := WaveRunner.new(Fixtures.make_waves(Fixtures.hollowling(), 4, 0.1), 2)
	var routes: Array[int] = []
	for request: Array in _run(runner, 1.0):
		routes.append(request[1])
	assert_eq(routes, [0, 1, 0, 1] as Array[int])


func test_fixed_route() -> void:
	var runner := WaveRunner.new(Fixtures.make_waves(Fixtures.hollowling(), 3, 0.1, 1), 2)
	for request: Array in _run(runner, 1.0):
		assert_eq(request[1], 1)


func test_game_wave_set_spawns_everything_in_order() -> void:
	var set := Fixtures.waves()
	var runner := WaveRunner.new(set, 2)
	var started: Array[int] = []
	runner.wave_started.connect(func(n: int) -> void: started.append(n))
	var total := _run(runner, 300.0, 1.0 / 30.0).size()
	assert_eq(total, set.total_enemies())
	assert_eq(started, [1, 2, 3] as Array[int])
	assert_true(runner.is_done())
