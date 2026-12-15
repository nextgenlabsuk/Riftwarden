extends TestCase
## Thrown attacks fly a true parabola and every card has a portrait.


func test_flight_is_a_parabola_that_lands_on_target() -> void:
	var a := Vector3(0, 1, 0)
	var b := Vector3(6, 1, 0)
	assert_true(ProjectileMotion.point(a, b, 2.0, 0.0).is_equal_approx(a))
	assert_true(ProjectileMotion.point(a, b, 2.0, 1.0).is_equal_approx(b))
	assert_almost_eq(ProjectileMotion.point(a, b, 2.0, 0.5).y, 3.0, 0.001, "apex is arc above the line")
	assert_true(ProjectileMotion.vertical_speed(a, b, 2.0, 0.2) > 0.0, "rising early")
	assert_true(ProjectileMotion.vertical_speed(a, b, 2.0, 0.8) < 0.0, "falling late")
	# Constant gravity: the vertical speed changes by the same amount each step.
	var d1 := ProjectileMotion.vertical_speed(a, b, 2.0, 0.3) - ProjectileMotion.vertical_speed(a, b, 2.0, 0.2)
	var d2 := ProjectileMotion.vertical_speed(a, b, 2.0, 0.8) - ProjectileMotion.vertical_speed(a, b, 2.0, 0.7)
	assert_almost_eq(d1, d2, 0.0001)


func test_every_card_has_a_portrait() -> void:
	var registry := CardRegistry.load_default()
	for card_id in registry.all_ids():
		assert_not_null(CardPortraits.get_portrait(card_id), card_id)
	assert_null(CardPortraits.get_portrait("not_a_card"))
