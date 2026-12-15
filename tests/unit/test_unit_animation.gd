extends TestCase
## Unit animation framework: the attack state machine, the 20 card looks,
## the procedural rigs and the rank badges.

const S := UnitAnimState.State


func test_spawn_then_idle() -> void:
	var anim := UnitAnimState.new(0.1, 0.05, 0.2)
	assert_eq(anim.state, S.SPAWN)
	anim.advance(UnitAnimState.SPAWN_TIME + 0.01)
	assert_eq(anim.state, S.IDLE)


func test_attack_runs_windup_strike_recover_and_releases_once() -> void:
	var anim := UnitAnimState.new(0.1, 0.05, 0.2)
	anim.advance(1.0)
	anim.request_attack()
	assert_false(anim.advance(0.01), "windup first, no release yet")
	assert_eq(anim.state, S.WINDUP)
	assert_true(anim.advance(0.1), "release when the strike starts")
	assert_eq(anim.state, S.STRIKE)
	anim.advance(0.06)
	assert_eq(anim.state, S.RECOVER)
	anim.advance(0.21)
	assert_eq(anim.state, S.IDLE)
	assert_eq(anim.releases, 1)


func test_fast_attacks_queue_one_and_restart_from_recover() -> void:
	var anim := UnitAnimState.new(0.1, 0.05, 0.2)
	anim.advance(1.0)
	anim.request_attack()
	anim.request_attack()
	anim.request_attack()
	anim.advance(0.01)
	anim.advance(0.1)
	anim.advance(0.06)
	assert_eq(anim.state, S.RECOVER)
	anim.request_attack()
	anim.advance(0.01)
	assert_eq(anim.state, S.WINDUP, "a queued attack cuts the recovery short")
	anim.advance(0.1)
	anim.advance(0.06)
	anim.advance(0.3)
	assert_eq(anim.state, S.IDLE)
	assert_eq(anim.releases, 2, "extra attacks while busy collapse into one")


func test_cast_and_jam() -> void:
	var anim := UnitAnimState.new()
	anim.advance(1.0)
	anim.request_cast()
	anim.advance(0.01)
	assert_eq(anim.state, S.CAST)
	anim.advance(UnitAnimState.CAST_TIME)
	assert_eq(anim.state, S.IDLE)
	anim.set_jammed(true)
	anim.advance(0.01)
	assert_eq(anim.state, S.JAMMED)
	anim.request_attack()
	anim.advance(0.5)
	assert_eq(anim.state, S.JAMMED, "jammed units hold their attack")
	anim.set_jammed(false)
	anim.advance(0.01)
	assert_eq(anim.state, S.WINDUP, "and fire it once the jam clears")


func test_channel_holds_while_attacks_keep_coming() -> void:
	var anim := UnitAnimState.new(0, 0, 0, true)
	anim.advance(1.0)
	anim.request_attack()
	assert_eq(anim.state, S.CHANNEL)
	for i in 10:
		anim.request_attack()
		anim.advance(0.2)
	assert_eq(anim.state, S.CHANNEL)
	anim.advance(UnitAnimState.CHANNEL_HOLD + 0.01)
	assert_eq(anim.state, S.IDLE)


func test_every_card_has_a_look_and_a_figure() -> void:
	var registry := CardRegistry.load_default()
	var ids := registry.all_ids()
	assert_eq(ids.size(), 20)
	var figures := {}
	for card_id in ids:
		assert_true(UnitLook.has_look(card_id), "%s has a look" % card_id)
		var look := UnitLook.for_card(card_id)
		var rig := UnitRig.new(look)
		assert_true(rig.has_method("_build_" + str(look["figure"])), "%s figure builder" % card_id)
		figures[look["figure"]] = true
		rig.free()
	assert_eq(figures.size(), 20, "each card has its own figure")
	assert_eq(UnitLook.LOOKS.size(), 20, "no looks for unknown ids")


func test_requested_attack_effects() -> void:
	var expected := {
		"ig_tinkerer_pip": "wrench_toss", "ig_bellows_brute": "steam_puff", "ig_coil_weaver": "lightning_arc",
		"ig_clockwork_sentinel": "pendulum_slash", "sf_dawn_lancer": "sun_lance", "vw_sporeling": "puffball",
		"vw_bramble_hound": "claw_swipe", "ig_aether_dreadnought": "cannon_volley", "sf_dawnbringer_seraph": "golden_laser",
	}
	for card_id: String in expected:
		assert_eq(UnitLook.for_card(card_id)["attack"], expected[card_id], card_id)
	assert_eq(UnitLook.for_card("ig_bellows_brute")["ability"], "steam_cone")
	assert_eq(UnitLook.for_card("ig_tinkerer_pip")["ability"], "wrench_buff")
	assert_true(UnitLook.new_state(UnitLook.for_card("sf_dawnbringer_seraph")).channels)


func test_rank_badge_tiers() -> void:
	assert_eq(RankBadge.tier_name(1), "Bronze")
	assert_eq(RankBadge.tier_name(2), "Silver")
	assert_eq(RankBadge.tier_name(3), "Gold")
	assert_eq(RankBadge.tier_name(4), "Cyan")
	assert_eq(RankBadge.tier_name(5), "Purple")
	assert_eq(RankBadge.tier_name(6), "Ruby")
	assert_eq(RankBadge.tier_name(7), "Crown")
	var star_one := RankBadge.texture_for(1).get_image().get_pixelv(RankBadge.CIRCLE_CENTER + Vector2(0, -30))
	var star_four := RankBadge.texture_for(4).get_image().get_pixelv(RankBadge.CIRCLE_CENTER + Vector2(0, -30))
	assert_true(star_one.b < star_one.r, "bronze star is warm")
	assert_true(star_four.b > star_four.r, "cyan star is cool")
	var crown_tip := Vector2(80, 10)
	assert_true(RankBadge.texture_for(7).get_image().get_pixelv(crown_tip).a > 0.9, "rank 7 wears a crown")
	assert_true(RankBadge.texture_for(6).get_image().get_pixelv(crown_tip).a < 0.1, "rank 6 does not")
	assert_true(RankBadge.texture_for(3) == RankBadge.texture_for(3), "textures are shared")
