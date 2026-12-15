extends TestCase
## Synthesised sound effects stay soft: no click at the start, no harsh
## jumps between samples, and comfortable peak levels.


func test_every_sound_starts_quietly_and_stays_smooth() -> void:
	var bank := SoundBank.new()
	for event: StringName in SoundBank.RECIPES:
		var stream := bank._synthesise(SoundBank.RECIPES[event])
		var data := stream.data
		var count := data.size() / 2
		assert_true(count > 0, str(event))
		assert_true(absi(data.decode_s16(0)) < 200, "%s starts without a click" % event)
		var peak := 0
		var jump := 0
		var previous := 0
		for i in count:
			var value := data.decode_s16(i * 2)
			peak = maxi(peak, absi(value))
			jump = maxi(jump, absi(value - previous))
			previous = value
		assert_true(peak < int(32767 * 0.6), "%s peak %d" % [event, peak])
		assert_true(jump < 4000, "%s has no harsh edges (largest step %d)" % [event, jump])
		assert_true(absi(previous) < 200, "%s fades out" % event)
	bank.free()
