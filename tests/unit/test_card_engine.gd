extends TestCase
## Card registry, stat calculator, unit factory and the battle's summon,
## merge and power rules for the 20 faction cards.

var registry: CardRegistry


func before_each() -> void:
	registry = CardRegistry.load_default()


func _battle(deck: PackedStringArray = ["ig_tinkerer_pip"]) -> CardBattle:
	var battle := CardBattle.new(registry, deck, 7)
	battle.mana = 1000.0
	return battle


func test_registry_loads_all_cards() -> void:
	assert_true(registry.is_valid(), "errors: %s" % str(registry.errors))
	assert_eq(registry.size(), 20)
	assert_eq(registry.schema_version, "1.0.0")
	for faction in registry.factions:
		assert_eq(registry.ids_by_faction(faction).size(), 5, faction)
	assert_eq(registry.ids_by_rarity("Legendary").size(), 4)
	assert_eq(registry.ids_by_rarity("Common").size(), 4)
	assert_has(registry.ids_by_role("Economy"), "vw_mycelium_sage")
	assert_eq(registry.get_card("sf_aegis_warden")["name"], "Aegis Warden")
	assert_eq(registry.get_card("nope"), {})


func test_every_card_has_an_ability_handler() -> void:
	for card_id in registry.all_ids():
		assert_true(CardAbilities.has_handler(card_id), card_id)


func test_registry_rejects_bad_cards() -> void:
	var data := {
		"schema_version": "1.0.0", "factions": ["A"], "rarities": ["Common"],
		"cards": [
			{"id": "ok", "name": "Ok", "faction": "A", "rarity": "Common", "role": "DPS",
				"base_stats": {"attack_damage": 10, "attack_speed": 1, "crit_chance": 0.1, "crit_damage": 1.5, "target_priority": "first"},
				"merge_scaling": {"damage_per_rank": 1.2, "speed_per_rank": 1.1},
				"ability": {"name": "X", "trigger": "on_hit", "params": {}, "merge_bonus": {"trigger": "on_merge"}}},
			{"id": "ok", "name": "Dupe", "faction": "B", "rarity": "Mythic", "role": "",
				"base_stats": {"attack_damage": 0, "attack_speed": 1, "crit_chance": 2, "crit_damage": 1.5, "target_priority": "random"},
				"merge_scaling": {"damage_per_rank": 0.5, "speed_per_rank": 1.1},
				"ability": {"name": "Y", "trigger": "on_interval", "params": {}, "merge_bonus": {"trigger": "whenever"}}},
		],
	}
	var test_registry := CardRegistry.new()
	assert_false(test_registry.load_data(data))
	assert_eq(test_registry.size(), 1, "the valid card still loads")
	assert_eq(test_registry.errors.size(), 1)
	var error := test_registry.errors[0]
	for expected: String in ["duplicate id", "unknown faction", "unknown rarity", "missing role",
			"attack_damage", "crit_chance", "target_priority", "damage_per_rank", "needs 'interval_sec'", "merge_bonus trigger"]:
		assert_true(error.contains(expected), "mentions %s: %s" % [expected, error])
	assert_false(CardRegistry.new().load_json_text("{not json"))


func test_stats_scale_with_rank() -> void:
	var r1 := CardStats.get_unit_stats(registry, "ig_clockwork_sentinel", 1, 1)
	var r4 := CardStats.get_unit_stats(registry, "ig_clockwork_sentinel", 4, 1)
	assert_almost_eq(r1.attack_damage, 58.0, 0.001)
	assert_almost_eq(r1.attack_speed, 1.0, 0.001)
	assert_almost_eq(r4.attack_damage, 58.0 * pow(1.48, 3), 0.001)
	assert_almost_eq(r4.attack_speed, pow(1.2, 3), 0.001)
	assert_eq(r4.target_priority, "strongest")
	var seraph := CardStats.get_unit_stats(registry, "sf_dawnbringer_seraph", 4, 1)
	assert_almost_eq(seraph.attack_damage, 108.0, 0.001)
	assert_almost_eq(seraph.attack_speed, 2.5 * pow(1.15, 3), 0.001)


func test_power_level_adds_fifteen_percent_of_base_per_level() -> void:
	var p1 := CardStats.get_unit_stats(registry, "sf_dawn_lancer", 1, 1)
	var p5 := CardStats.get_unit_stats(registry, "sf_dawn_lancer", 1, 5)
	var r3p3 := CardStats.get_unit_stats(registry, "sf_dawn_lancer", 3, 3)
	assert_almost_eq(p1.attack_damage, 64.0, 0.001)
	assert_almost_eq(p5.attack_damage, 64.0 * 1.6, 0.001)
	assert_almost_eq(r3p3.attack_damage, 64.0 * 1.3 * pow(1.46, 2), 0.001)
	assert_almost_eq(p5.attack_speed, p1.attack_speed, 0.001, "power does not change speed")
	assert_almost_eq(r3p3.power_multiplier, 1.3 * pow(1.46, 2), 0.001)


func test_stats_clamp_rank_and_power() -> void:
	var high := CardStats.get_unit_stats(registry, "vw_sporeling", 12, 9)
	assert_eq(high.merge_rank, 7)
	assert_eq(high.power_level, 5)
	var low := CardStats.get_unit_stats(registry, "vw_sporeling", 0, 0)
	assert_eq(low.merge_rank, 1)
	assert_eq(low.power_level, 1)
	assert_null(CardStats.get_unit_stats(registry, "missing", 1, 1))


func test_spawn_unit_tracks_state_and_ability_payloads() -> void:
	var factory := CardUnitFactory.new(registry)
	var unit := factory.spawn_unit("ac_hollow_cantor", 7, 2)
	assert_eq(unit.tile_index, 7)
	assert_eq(unit.merge_rank, 2)
	assert_true(unit.merge_bonus_active())
	assert_eq(unit.ability["name"], "Acoustic Resonance")
	assert_true(unit.ability == registry.get_card("ac_hollow_cantor")["ability"], "shares the card's ability data")
	assert_eq(unit.merge_bonus["stacks_required_override"], 4.0)
	assert_eq(unit.handler.stacks_required(), 4)
	assert_eq(unit.attack_counter, 0)
	assert_eq(unit.resonance_stacks, 0)
	assert_eq(unit.buffs.size(), 0)
	assert_eq(unit.shields.size(), 0)
	assert_eq(unit.bleed_stacks.size(), 0)
	var other := factory.spawn_unit("ac_hollow_cantor", 8, 1)
	assert_ne(other.unit_id, unit.unit_id)
	assert_eq(other.handler.stacks_required(), 6)
	assert_null(factory.spawn_unit("missing", 0, 1))
	assert_null(factory.spawn_unit("vw_sporeling", -1, 1))


func test_unit_buffs_shields_and_debuffs() -> void:
	var unit := CardUnitFactory.new(registry).spawn_unit("ig_bellows_brute", 0, 1)
	unit.add_buff("a", 2.0, 0.25)
	unit.add_buff("a", 1.0, 0.1)
	assert_eq(unit.buffs.size(), 1, "same buff refreshes")
	unit.add_debuff("jammed", 3.0, 0.5)
	assert_almost_eq(unit.effective_attack_speed(), 0.85 * 1.25 * 0.5, 0.0001)
	unit.add_shield(99, 5.0)
	assert_eq(unit.break_shield(), 99)
	assert_false(unit.has_shield())
	assert_eq(unit.cleanse(1), 1)
	unit.tick_effects(2.5)
	assert_eq(unit.buffs.size(), 0, "expired")


func test_summon_costs_ten_more_each_time_and_picks_random_tiles() -> void:
	var battle := CardBattle.new(registry, ["vw_sporeling", "ig_tinkerer_pip"], 3)
	battle.mana = 60.0
	assert_almost_eq(battle.spawn_cost, 10.0, 0.001)
	var tiles := {}
	for i in 3:
		var unit := battle.try_spawn()
		assert_not_null(unit)
		assert_eq(unit.merge_rank, 1)
		assert_has(battle.deck, unit.card_id)
		tiles[unit.tile_index] = true
	assert_eq(tiles.size(), 3, "three different tiles")
	assert_almost_eq(battle.mana, 0.0, 0.001, "10 + 20 + 30")
	assert_almost_eq(battle.spawn_cost, 40.0, 0.001)
	assert_null(battle.try_spawn())
	assert_eq(battle.last_error, "Not enough mana.")


func test_summon_fails_on_a_full_board() -> void:
	var battle := _battle()
	for tile in CardBoard.tile_count():
		battle.add_unit("ig_tinkerer_pip", tile)
	assert_null(battle.try_spawn())
	assert_eq(battle.last_error, "The board is full.")


func test_merge_rules() -> void:
	var battle := _battle(["vw_sporeling"])
	battle.add_unit("ig_tinkerer_pip", 0)
	battle.add_unit("ig_tinkerer_pip", 1)
	battle.add_unit("vw_sporeling", 2)
	battle.add_unit("ig_tinkerer_pip", 3, 2)
	assert_null(battle.try_merge(0, 2))
	assert_eq(battle.last_error, "Only the same unit can merge.")
	assert_null(battle.try_merge(0, 3))
	assert_eq(battle.last_error, "Only units of the same rank can merge.")
	assert_null(battle.try_merge(0, 0))
	var result := battle.try_merge(0, 1)
	assert_not_null(result)
	assert_eq(result.merge_rank, 2)
	assert_eq(result.tile_index, 1)
	assert_eq(result.card_id, "vw_sporeling", "drawn from the deck")
	assert_true(battle.board.is_empty(0), "frees the source tile")
	battle.add_unit("vw_sporeling", 10, 7)
	battle.add_unit("vw_sporeling", 11, 7)
	assert_null(battle.try_merge(10, 11))
	assert_eq(battle.last_error, "Already at the highest rank.")


func test_power_upgrade_raises_every_unit_of_that_card() -> void:
	var battle := _battle()
	var a := battle.add_unit("sf_dawn_lancer", 0)
	var b := battle.add_unit("sf_dawn_lancer", 1, 3)
	battle.mana = 300.0
	assert_true(battle.try_upgrade_power("sf_dawn_lancer"))
	assert_almost_eq(battle.mana, 200.0, 0.001, "level 1 -> 2 costs 100")
	assert_eq(a.power_level, 2)
	assert_eq(b.power_level, 2)
	assert_almost_eq(a.stats.attack_damage, 64.0 * 1.15, 0.001)
	var c := battle.add_unit("sf_dawn_lancer", 2)
	assert_eq(c.power_level, 2, "new units spawn at the current level")


func test_gate_has_three_lives_and_kills_give_mana() -> void:
	var battle := _battle()
	battle.mana = 0.0
	for i in 4:
		battle.spawn_enemy(10.0, 100.0)
	battle.step(CardBattle.STEP * 10)
	assert_eq(battle.lives, 0)
	var enemy := battle.spawn_enemy(10.0)
	battle.deal_damage(enemy, 50.0, null)
	assert_false(enemy.alive)
	assert_almost_eq(battle.mana, battle.mana_per_kill, 0.001)


func test_every_card_survives_a_full_battle() -> void:
	# Smoke test: every unit on one board, every enemy kind, 40 seconds.
	var ids := registry.all_ids()
	var battle := CardBattle.new(registry, ids.slice(0, 5), 11)
	for i in 15:
		battle.add_unit(ids[i], i, 1 + i % 4)
	var fired := {}
	battle.ability_fired.connect(func(unit: CardUnit, _name: String, _detail: String) -> void: fired[unit.card_id] = true)
	for i in 30:
		var kind: String = [CardEnemy.KIND_NORMAL, CardEnemy.KIND_ELITE, CardEnemy.KIND_SABOTEUR, CardEnemy.KIND_MINIBOSS][i % 4]
		battle.spawn_enemy(2000.0, 0.6, kind, -float(i) * 0.5)
	battle.run(40.0)
	assert_true(fired.size() >= 10, "most abilities fired: %s" % str(fired.keys()))
	assert_true(battle.time >= 40.0)
