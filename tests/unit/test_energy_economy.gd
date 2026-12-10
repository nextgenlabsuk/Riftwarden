extends TestCase


func test_starting_energy_clamped_to_cap() -> void:
	assert_eq(EnergyEconomy.new(50, 100).current, 50)
	assert_eq(EnergyEconomy.new(500, 100).current, 100)
	assert_eq(EnergyEconomy.new(-5, 100).current, 0)


func test_spend() -> void:
	var e := EnergyEconomy.new(100, 999)
	assert_true(e.try_spend(60))
	assert_eq(e.current, 40)
	assert_false(e.try_spend(41), "cannot overspend")
	assert_eq(e.current, 40)
	assert_true(e.try_spend(40), "can spend exactly all")
	assert_eq(e.current, 0)
	assert_false(e.try_spend(-10), "negative spend rejected")


func test_add_respects_cap() -> void:
	var e := EnergyEconomy.new(990, 999)
	assert_eq(e.add(5), 5)
	assert_eq(e.add(50), 4)
	assert_eq(e.current, 999)
	assert_eq(e.add(-3), 0)


func test_signal_reports_delta() -> void:
	var e := EnergyEconomy.new(100, 999)
	var deltas: Array[int] = []
	e.energy_changed.connect(func(_c: int, d: int) -> void: deltas.append(d))
	e.try_spend(30)
	e.add(10)
	e.try_spend(500)
	assert_eq(deltas, [-30, 10] as Array[int])
