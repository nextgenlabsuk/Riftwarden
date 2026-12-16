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


func test_layered_combat_sounds_are_soft_and_mapped() -> void:
	var bank := SoundBank.new()
	for event: StringName in SoundBank.LAYERED:
		var data := bank._synthesise_layers(SoundBank.LAYERED[event]).data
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
		assert_true(peak <= int(32767 * SoundBank.LAYER_PEAK) + 1, "%s peak %d" % [event, peak])
		assert_true(jump < 6000, "%s has no harsh edges (largest step %d)" % [event, jump])
		assert_true(absi(previous) < 200, "%s fades out" % event)
	bank.free()
	assert_eq(SoundBank.attack_event("ig_tinkerer_pip", "wrench_toss"), &"wrench_attack")
	assert_eq(SoundBank.attack_event("ig_bellows_brute", "steam_puff"), &"steam_slam")
	assert_eq(SoundBank.attack_event("vw_bramble_hound", "claw_swipe"), &"vine_snap")
	assert_eq(SoundBank.attack_event("vw_sporeling", "puffball"), &"spore_pop")
	assert_eq(SoundBank.attack_event("ac_hex_scribe", "rune_bolt"), &"hex_cast")
	assert_eq(SoundBank.attack_event("ig_coil_weaver", "lightning_arc"), &"zap")
	assert_eq(SoundBank.attack_event("sf_dawn_lancer", "sun_lance"), &"beam")
	assert_eq(SoundBank.JITTER[&"enemy_hit"], 0.08, "hits vary pitch by 8% either way")


func test_the_theme_loops_under_the_effects() -> void:
	var bank := Sfx.service()
	assert_not_null(bank)
	assert_true(bank.has_music(), "Luke's theme is loaded")
	var song := load(SoundBank.MUSIC_PATH) as AudioStreamOggVorbis
	assert_not_null(song, "an Ogg Vorbis file, which the web build plays")
	assert_true(song.get_length() > 60.0, "the full track, not a clip")
	bank.set_music(true, 0.5)
	assert_true(bank.music_target_db() < SoundBank.BUS_VOLUME_DB + 6.0, "music sits under the effects")
	bank.set_sfx_volume(0.5)
	assert_almost_eq(bank.sfx_volume, 0.5, 0.001)
	bank.set_sfx_volume(0.8)
