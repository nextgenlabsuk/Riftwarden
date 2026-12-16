extends TestCase
## Player profile, quests, shop and card text for the portrait menus.

var registry: CardRegistry
var profile: PlayerProfile


func before_each() -> void:
	registry = CardRegistry.load_default()
	profile = PlayerProfile.create_new(registry)


func test_new_profile_owns_commons_and_rares_and_has_a_full_deck() -> void:
	assert_eq(profile.deck.size(), PlayerProfile.DECK_SIZE)
	for card_id in profile.deck:
		assert_true(profile.owns(card_id), card_id)
	assert_true(profile.owns("ig_bellows_brute"), "rare")
	assert_false(profile.owns("sf_dawnbringer_seraph"), "legendary is locked")


func test_deck_slots_swap_and_refuse_locked_cards() -> void:
	assert_false(profile.set_deck_slot(0, "sf_dawnbringer_seraph"))
	assert_true(profile.set_deck_slot(0, "sf_dawn_lancer"))
	assert_eq(profile.deck[0], "sf_dawn_lancer")
	var sporeling_slot := profile.deck.find("vw_sporeling")
	assert_true(profile.set_deck_slot(0, "vw_sporeling"))
	assert_eq(profile.deck[0], "vw_sporeling")
	assert_eq(profile.deck[sporeling_slot], "sf_dawn_lancer", "cards already in the deck swap places")
	assert_false(profile.set_deck_slot(5, "vw_sporeling"))


func test_profile_round_trips_through_json() -> void:
	profile.trophies = 512
	profile.gold = 77
	profile.add_card("ac_hex_scribe", 3)
	profile.set_deck_slot(2, "ac_hex_scribe")
	var path := "user://test_profile.json"
	assert_true(profile.save(path))
	var loaded := PlayerProfile.load_or_create(registry, path)
	assert_eq(loaded.trophies, 512)
	assert_eq(loaded.gold, 77)
	assert_eq(loaded.copies("ac_hex_scribe"), 3, "owned already, so all 3 are spare copies")
	assert_eq(loaded.level("ac_hex_scribe"), 1)
	assert_eq(loaded.deck, profile.deck)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func test_account_settings_and_xp_round_trip() -> void:
	profile.player_name = "Skyguard"
	profile.xp = 175
	profile.sfx_volume = 0.4
	profile.music_on = false
	profile.music_volume = 0.3
	profile.battery_saver = true
	var path := "user://test_profile_account.json"
	assert_true(profile.save(path))
	var loaded := PlayerProfile.load_or_create(registry, path)
	assert_eq(loaded.player_name, "Skyguard")
	assert_eq(loaded.xp, 175)
	assert_almost_eq(loaded.sfx_volume, 0.4, 0.001)
	assert_false(loaded.music_on)
	assert_almost_eq(loaded.music_volume, 0.3, 0.001)
	assert_true(loaded.battery_saver)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	# Old saves without these keys get the defaults.
	var old := PlayerProfile.from_dict({"trophies": 5}, registry)
	assert_eq(old.player_name, "Warden")
	assert_eq(old.xp, 0)
	assert_false(old.battery_saver)


func test_player_level_from_xp() -> void:
	assert_eq(profile.player_level(), {"level": 1, "into": 0, "needed": 100})
	profile.xp = 99
	assert_eq(int(profile.player_level()["level"]), 1)
	profile.xp = 100
	assert_eq(profile.player_level(), {"level": 2, "into": 0, "needed": 150})
	profile.xp = 260
	assert_eq(profile.player_level(), {"level": 3, "into": 10, "needed": 200})
	profile.xp = 0
	assert_false(profile.add_xp(PlayerProfile.XP_WIN))
	assert_true(profile.add_xp(60), "40 + 60 reaches level 2")


func test_arena_progress() -> void:
	assert_eq(profile.arena_name(), "Shattered Crossing")
	profile.trophies = 100
	assert_almost_eq(profile.arena_progress(), 0.5, 0.001)
	profile.trophies = 500
	assert_eq(profile.arena_index(), 2)
	assert_eq(profile.arena_name(), "Sporewood Thicket")
	assert_eq(profile.next_arena_trophies(), 1000)


func test_quests_count_battle_events_and_pay_once() -> void:
	var board := QuestBoard.new(profile)
	board.refresh(1765800000.0)
	var battle := CardBattle.new(registry, ["ig_tinkerer_pip"], 3)
	board.watch(battle)
	battle.mana = 1000.0
	battle.try_spawn()
	battle.try_spawn()
	assert_eq(board.progress("d_summons"), 2)
	var units := battle.board.all_units()
	battle.try_merge(units[0].tile_index, units[1].tile_index)
	assert_eq(board.progress("w_merges"), 1)
	board.record("crater_detonated", 25)
	assert_eq(board.progress("d_craters"), 10, "capped at the goal")
	var gold := profile.gold
	assert_true(board.claim("d_craters"))
	assert_false(board.claim("d_craters"), "only once")
	assert_eq(profile.gold, gold + 150)
	assert_false(board.claim("d_starlines"), "not complete")


func test_crater_detonations_count_for_quests() -> void:
	var board := QuestBoard.new(profile)
	var battle := CardBattle.new(registry, ["ig_aether_dreadnought"], 3)
	board.watch(battle)
	var dread := battle.add_unit("ig_aether_dreadnought", 0)
	var target := battle.spawn_enemy(100000.0, 0.0, CardEnemy.KIND_NORMAL, 5.0)
	battle.basic_attack(dread, target)
	battle.stun(target, 0.5)
	assert_eq(board.progress("d_craters"), 1)


func test_daily_quests_reset_on_a_new_day() -> void:
	var board := QuestBoard.new(profile)
	board.refresh(1765800000.0)
	board.record("unit_summoned", 5)
	board.record("unit_merged", 5)
	board.refresh(1765800000.0 + 86400.0)
	assert_eq(board.progress("d_summons"), 0)
	assert_eq(board.progress("w_merges"), 5, "weekly progress stays within the week")


func test_shop_deals_rotate_and_mix_cards_and_gold() -> void:
	var shop := ShopCatalog.new(registry, profile)
	var deals := shop.daily_deals(1765800000.0)
	assert_eq(deals.size(), 4)
	assert_eq(shop.daily_deals(1765800000.0 + 60.0), deals, "same deals all day")
	var kinds := {}
	var factions := {}
	for deal in deals:
		kinds[deal["kind"]] = int(kinds.get(deal["kind"], 0)) + 1
		if deal["kind"] == "card":
			factions[registry.get_card(str(deal["card_id"]))["faction"]] = true
	assert_eq(int(kinds.get("gold", 0)), 1, "one gold deal")
	assert_eq(factions.size(), 3, "card deals come from three factions")
	assert_true(shop.daily_deals(1765800000.0 + 86400.0) != deals, "rotates the next day")
	profile.gold = 100000
	profile.gems = 1000
	for deal in deals:
		if deal["kind"] == "card":
			var card_id := str(deal["card_id"])
			var before := profile.copies(card_id) + profile.level(card_id)
			assert_true(shop.buy_deal(deal))
			assert_eq(profile.copies(card_id) + profile.level(card_id), before + int(deal["copies"]))
		else:
			var gold := profile.gold
			assert_true(shop.buy_deal(deal))
			assert_eq(profile.gold, gold + int(deal["gold"]))
		assert_false(shop.buy_deal(deal), "once a day")
	profile.gems = 20
	var gold := profile.gold
	assert_true(shop.buy_pack("gold_small"))
	assert_eq(profile.gold, gold + 250)


func test_every_card_has_complete_text() -> void:
	for card_id in registry.all_ids():
		var card := registry.get_card(card_id)
		var ability := CardText.ability_text(card)
		var bonus := CardText.merge_bonus_text(card)
		assert_false(ability.is_empty(), card_id)
		assert_false(bonus.is_empty(), card_id)
		assert_false(ability.contains("{"), "%s ability: %s" % [card_id, ability])
		assert_false(bonus.contains("{"), "%s bonus: %s" % [card_id, bonus])
	assert_eq(CardText.ability_text(registry.get_card("ig_tinkerer_pip")),
		"Every 6s, tunes up a random ally: +25% attack speed for 3.5s.")
