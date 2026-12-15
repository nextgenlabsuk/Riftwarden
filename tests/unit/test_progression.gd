extends TestCase
## Card levels and upgrades, chests, the Trophy Road and leaderboards.

var registry: CardRegistry
var profile: PlayerProfile


func before_each() -> void:
	registry = CardRegistry.load_default()
	profile = PlayerProfile.create_new(registry)


func test_card_level_scales_damage_and_speed() -> void:
	var base := CardStats.get_unit_stats(registry, "ig_bellows_brute", 1, 1, 1)
	var lv5 := CardStats.get_unit_stats(registry, "ig_bellows_brute", 1, 1, 5)
	assert_almost_eq(lv5.attack_damage, base.attack_damage * 1.4, 0.001, "+10% damage per level")
	assert_almost_eq(lv5.attack_speed, base.attack_speed * 1.2, 0.001, "+5% speed per level")
	var ranked := CardStats.get_unit_stats(registry, "ig_bellows_brute", 3, 2, 5)
	var plain := CardStats.get_unit_stats(registry, "ig_bellows_brute", 3, 2, 1)
	assert_almost_eq(ranked.power_multiplier, plain.power_multiplier * 1.4, 0.001, "abilities scale too")


func test_battle_units_use_deck_card_levels() -> void:
	var battle := CardBattle.new(registry, ["ig_tinkerer_pip"], 3)
	battle.factory.card_levels = {"ig_tinkerer_pip": 3}
	var unit := battle.add_unit("ig_tinkerer_pip", 0)
	assert_eq(unit.card_level, 3)
	assert_almost_eq(unit.stats.attack_damage, 28.0 * 1.2, 0.001)
	unit.set_power_level(2)
	assert_almost_eq(unit.stats.attack_damage, 28.0 * 1.15 * 1.2, 0.001, "power-ups keep the level")
	assert_eq(profile.card_levels_for(profile.deck).size(), 5)


func test_upgrade_spends_gold_and_copies() -> void:
	var card_id := "vw_sporeling"
	assert_eq(profile.level(card_id), 1)
	assert_eq(CardProgression.upgrade_block(registry, profile, card_id), "Need more cards")
	profile.add_card(card_id, 2)
	profile.gold = 10
	assert_eq(CardProgression.upgrade_block(registry, profile, card_id), "Need more gold")
	profile.gold = 1000
	assert_true(CardProgression.upgrade(registry, profile, card_id))
	assert_eq(profile.level(card_id), 2)
	assert_eq(profile.copies(card_id), 0)
	assert_eq(profile.gold, 1000 - CardProgression.gold_needed("Common", 1))
	assert_eq(CardProgression.cards_needed("Common", 5), 20)
	assert_eq(CardProgression.cards_needed("Common", CardProgression.MAX_LEVEL), 0, "nothing past the cap")
	profile.levels[card_id] = CardProgression.MAX_LEVEL
	profile.add_card(card_id, 500)
	assert_eq(CardProgression.upgrade_block(registry, profile, card_id), "Max level")


func test_first_copy_unlocks_a_card() -> void:
	assert_false(profile.owns("sf_dawnbringer_seraph"))
	profile.add_card("sf_dawnbringer_seraph", 3)
	assert_eq(profile.level("sf_dawnbringer_seraph"), 1)
	assert_eq(profile.copies("sf_dawnbringer_seraph"), 2)


func test_old_saves_migrate_copies_to_levels() -> void:
	var old := {"cards": {"ac_hex_scribe": 4, "sf_dawnbringer_seraph": 1, "vw_sporeling": 0}}
	var loaded := PlayerProfile.from_dict(old, registry)
	assert_eq(loaded.level("ac_hex_scribe"), 1)
	assert_eq(loaded.copies("ac_hex_scribe"), 3)
	assert_true(loaded.owns("sf_dawnbringer_seraph"))
	assert_true(loaded.owns("vw_sporeling"), "starter cards stay unlocked")


func test_shop_chests_open_at_once() -> void:
	var chests := ChestSystem.new(registry, profile)
	profile.gems = 80
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var gold := profile.gold
	var won := chests.buy_and_open("faction_verdant_wilds", rng)
	assert_eq((won["cards"] as Array).size(), 3)
	for entry: Dictionary in won["cards"] as Array:
		assert_eq(registry.get_card(str(entry["card_id"]))["faction"], "Verdant Wilds")
		assert_true(int(entry["copies"]) >= 1)
	assert_eq(profile.gold, gold + int(won["gold"]))
	assert_eq(profile.gems, 0)
	assert_true(chests.buy_and_open("bronze", rng).is_empty(), "no gems left")
	assert_eq(ChestSystem.shop_types().size(), 6, "bronze, gold and four faction chests")


func test_chest_slots_unlock_one_at_a_time() -> void:
	var chests := ChestSystem.new(registry, profile)
	for i in PlayerProfile.CHEST_SLOTS:
		assert_eq(profile.grant_chest(ChestSystem.BRONZE), ChestSystem.BRONZE)
	assert_eq(profile.grant_chest(ChestSystem.GOLD), "", "slots full")
	var now := 1000.0
	assert_true(chests.open_slot(0, now).is_empty(), "locked")
	assert_true(chests.start_unlock(0, now))
	assert_false(chests.start_unlock(1, now), "one at a time")
	assert_eq(chests.seconds_left(0, now + 300.0), 600)
	assert_eq(chests.skip_cost(0, now + 300.0), 1)
	assert_true(chests.is_ready(0, now + 900.0))
	assert_false(chests.open_slot(0, now + 900.0).is_empty())
	assert_eq(profile.chests.size(), 3)
	profile.gems = 0
	assert_true(chests.open_slot(0, now, true).is_empty(), "skip needs gems")
	profile.gems = 10
	assert_false(chests.open_slot(0, now, true).is_empty())
	assert_eq(profile.gems, 8, "2 gems to skip a 15-minute chest")
	assert_eq(profile.chests.size(), 2)


func test_trophy_road_claims_once_when_reached() -> void:
	var road := TrophyRoad.new(registry, profile)
	assert_true(road.milestones.size() >= 10)
	var stage_nodes := 0
	for node in road.nodes():
		if node["kind"] == "stage":
			stage_nodes += 1
	assert_eq(stage_nodes, PlayerProfile.ARENAS.size())
	assert_false(road.claim("road_25"), "not reached")
	profile.trophies = 120
	assert_eq(road.claimable_count(), 3)
	var gold := profile.gold
	assert_true(road.claim("road_25"))
	assert_eq(profile.gold, gold + 100)
	assert_false(road.claim("road_25"), "only once")
	assert_true(road.claim("road_50"))
	assert_eq(profile.chests.size(), 1, "chest rewards go to a slot")
	assert_true(road.claim("road_100"))
	assert_eq(profile.copies("vw_bramble_hound"), 4)
	for i in 3:
		profile.grant_chest(ChestSystem.BRONZE)
	profile.trophies = 300
	assert_false(road.can_claim("road_300"), "chest reward waits for a free slot")


func test_trophy_road_reward_cards_exist() -> void:
	var road := TrophyRoad.new(registry, profile)
	for entry in road.milestones:
		var reward: Dictionary = entry["reward"]
		if reward["kind"] == "card":
			assert_true(registry.has_card(str(reward["card"])), str(reward["card"]))
		if reward["kind"] == "chest":
			assert_true(ChestSystem.TYPES.has(str(reward["chest"])), str(reward["chest"]))


func test_leaderboards_rank_by_trophies() -> void:
	var board := Leaderboard.new(registry, profile)
	var rows := board.entries()
	assert_eq(rows.size(), Leaderboard.MOCK_PLAYERS + 1)
	for i in range(1, rows.size()):
		assert_true(int(rows[i - 1]["trophies"]) >= int(rows[i]["trophies"]))
		assert_eq(int(rows[i]["rank"]), i + 1)
	var low_rank := int(board.player_row()["rank"])
	profile.trophies = 99999
	assert_eq(int(board.player_row()["rank"]), 1)
	assert_true(low_rank > 1)
	var faction := board.player_faction()
	for row in board.entries(faction):
		assert_eq(row["faction"], faction)
	var other := ""
	for f in registry.factions:
		if f != faction:
			other = f
	assert_true(board.player_row(other).is_empty(), "the player is only on their own faction board")


func test_every_card_has_lore() -> void:
	for card_id in registry.all_ids():
		assert_false(CardText.lore(card_id).is_empty(), card_id)
