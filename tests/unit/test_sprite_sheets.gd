extends TestCase
## Every card has an 8-direction sprite sheet that loads as SpriteFrames.


func test_every_card_has_a_sprite_sheet() -> void:
	var registry := CardRegistry.load_default()
	var size := int(CardSpriteSheet.meta().get("frame_size", 0))
	assert_eq(size, 256)
	for card_id in registry.all_ids():
		var texture := CardSpriteSheet.sheet(card_id)
		assert_not_null(texture, card_id)
		if texture == null:
			continue
		assert_eq(texture.get_width(), size * 8, card_id + " has 8 facings")
		assert_eq(texture.get_height(), size * 8, card_id + " has 8 rows")
		var pivot := CardSpriteSheet.pivot(card_id)
		assert_true(pivot.x > 0.0 and pivot.x < size and pivot.y > 0.0 and pivot.y < size, card_id + " pivot inside frame")
	assert_null(CardSpriteSheet.sheet("not_a_card"))


func test_frames_have_idle_and_attack_for_every_facing() -> void:
	var frames := CardSpriteSheet.frames("ig_tinkerer_pip")
	assert_not_null(frames)
	for facing in CardSpriteSheet.FACINGS:
		assert_eq(frames.get_frame_count("idle_" + facing), 4, facing)
		assert_eq(frames.get_frame_count("attack_" + facing), 4, facing)
	assert_true(frames.get_animation_loop("idle_down"))
	assert_false(frames.get_animation_loop("attack_down"))


func test_facing_follows_screen_direction() -> void:
	assert_eq(CardSpriteSheet.facing_for(Vector2(0, 1)), "down")
	assert_eq(CardSpriteSheet.facing_for(Vector2(1, 1)), "down_right")
	assert_eq(CardSpriteSheet.facing_for(Vector2(1, 0)), "right")
	assert_eq(CardSpriteSheet.facing_for(Vector2(1, -1)), "up_right")
	assert_eq(CardSpriteSheet.facing_for(Vector2(0, -1)), "up")
	assert_eq(CardSpriteSheet.facing_for(Vector2(-1, -1)), "up_left")
	assert_eq(CardSpriteSheet.facing_for(Vector2(-1, 0)), "left")
	assert_eq(CardSpriteSheet.facing_for(Vector2(-1, 1)), "down_left")
