extends TestCase
## The portrait menu: tabs, deck swap mode, inspector and shop buttons.

var menu: MainMenu
var registry: CardRegistry


func before_each() -> void:
	registry = CardRegistry.load_default()
	menu = (load("res://scenes/main_menu.tscn") as PackedScene).instantiate() as MainMenu
	menu.registry = registry
	menu.profile = PlayerProfile.create_new(registry)
	menu.autosave = false
	add_child(menu)
	await wait_frames(2)


func after_each() -> void:
	menu.queue_free()
	get_window().content_scale_size = MainMenu.BATTLE_SCALE_SIZE
	await wait_frames(1)


func _page(index: int) -> Control:
	return menu._pages[index]


func test_top_bar_shows_currencies() -> void:
	assert_eq((menu.find_child("Trophies", true, false) as Label).text, "0")
	assert_eq((menu.find_child("Gold", true, false) as Label).text, "1,000")
	menu.profile.add_currency(500, 5)
	assert_eq((menu.find_child("Gold", true, false) as Label).text, "1,500")
	assert_eq((menu.find_child("Gems", true, false) as Label).text, "125")


func _tab(tab_name: String) -> Control:
	return menu._pages[menu.tab_index(tab_name)]


func test_five_tabs_switch_pages() -> void:
	assert_eq(MainMenu.TABS, ["Home", "Units", "Battle", "Clan", "Shop"] as Array[String])
	assert_eq(menu.current_tab, menu.tab_index("Home"), "the lobby opens first")
	for i in MainMenu.TABS.size():
		menu.show_tab(i, false)
		await wait_frames(1)
		assert_true(_page(i).visible, MainMenu.TABS[i])
		assert_true(menu._nav_buttons[i].button_pressed, "selected tab is lit")
		for j in MainMenu.TABS.size():
			if j != i:
				assert_false(_page(j).visible)
				assert_false(menu._nav_buttons[j].button_pressed)
	# Tapping a nav button switches page.
	menu._nav_buttons[menu.tab_index("Shop")].pressed.emit()
	assert_eq(menu.current_tab, menu.tab_index("Shop"))


func test_home_lobby_has_badge_squad_rewards_and_play() -> void:
	menu.show_tab(menu.tab_index("Home"), false)
	await wait_frames(1)
	var home := _tab("Home")
	assert_not_null(home.find_child("StageBanner", true, false))
	assert_not_null(home.find_child("TrophyBar", true, false))
	assert_not_null(home.find_child("RewardsPreview", true, false))
	assert_not_null(home.find_child("PlayButton", true, false))
	assert_eq(home.find_child("DeckStrip", true, false).get_child_count(), 5)
	var courtyard := menu._courtyard
	assert_true(courtyard.visible, "the courtyard shows on Home")
	assert_eq(courtyard.members.size(), 5, "the whole active deck stands in the courtyard")
	for slot in 5:
		assert_eq(courtyard.member_at(slot).card_id, menu.profile.deck[slot])
	assert_eq((menu.find_child("PlayerName", true, false) as Label).text, "Warden")
	# Shortcuts go to real pages.
	(home.find_child("ChestsButton", true, false) as Button).pressed.emit()
	assert_eq(menu.current_tab, menu.tab_index("Shop"))


func test_courtyard_squad_follows_the_active_deck() -> void:
	menu.profile.deck[0] = "ac_hex_scribe"
	menu.show_tab(menu.tab_index("Home"), false)
	await wait_frames(1)
	assert_eq(menu._courtyard.member_at(0).card_id, "ac_hex_scribe", "slot 1 stands centre front")
	assert_eq(menu._courtyard.member_at(0).art_source(), "hero", "Luke's squad pose is used when it exists")
	menu.show_tab(menu.tab_index("Shop"), false)
	assert_false(menu._courtyard.visible, "other tabs hide the courtyard")


func test_tapping_a_squad_unit_opens_its_card_and_the_portal_opens_stages() -> void:
	menu.show_tab(menu.tab_index("Home"), false)
	await wait_frames(2)
	# A real click at the centre front unit's chest: it has to get through
	# the Home page lying over the courtyard.
	var unit := menu._courtyard.member_at(0)
	var chest := unit.global_position + (unit.feet - unit.position) - Vector2(0, unit.height * 0.5)
	_click(chest)
	await wait_frames(1)
	var inspector := menu.find_child("UnitInspector", true, false) as UnitInspector
	assert_not_null(inspector, "the card modal opens")
	if inspector != null:
		assert_eq(str(inspector.card["id"]), menu.profile.deck[0])
		inspector.queue_free()
	await wait_frames(1)
	var portal := menu._courtyard.get_node("Portal") as Control
	_click(portal.get_global_rect().get_center())
	await wait_frames(1)
	assert_eq(menu.current_tab, menu.tab_index("Battle"), "the Rift Portal opens stage select")


func _click(at: Vector2) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = at
		event.global_position = at
		menu.get_viewport().push_input(event, true)


func test_battle_page_mode_card_event_and_road() -> void:
	menu.show_tab(menu.tab_index("Battle"), false)
	await wait_frames(1)
	var battle := _tab("Battle")
	assert_not_null(battle.find_child("ArenaBanner", true, false))
	assert_not_null(battle.find_child("TrophyTally", true, false))
	assert_not_null(battle.find_child("Matchmaking", true, false))
	assert_not_null(battle.find_child("BattleButton", true, false))
	assert_null(battle.get_node("Scroll").find_child("BattleButton", true, false), "battle button stays put while the road scrolls")
	assert_not_null(battle.find_child("FactionClash", true, false))
	assert_not_null(battle.find_child("TrophyRoad", true, false))


func test_deck_filters_and_sticky_deck_bar() -> void:
	menu.show_tab(menu.tab_index("Units"), false)
	await wait_frames(1)
	var grid := _page(1).find_child("CollectionGrid", true, false)
	assert_eq(grid.get_child_count(), 20)
	assert_null(_page(1).get_node("Scroll").find_child("ActiveDeck", true, false), "deck bar sits outside the scroll")
	assert_not_null(_page(1).find_child("ActiveDeck", true, false))
	menu.deck_filter = "Abyssal Choir"
	menu.show_tab(menu.tab_index("Units"), false)
	await wait_frames(1)
	grid = _page(1).find_child("CollectionGrid", true, false)
	assert_eq(grid.get_child_count(), 5)
	for tile in grid.get_children():
		assert_eq((tile as CardTile).card["faction"], "Abyssal Choir")


func test_inspector_rank_slider_and_use_in_deck_swap() -> void:
	menu.show_tab(menu.tab_index("Units"), false)
	var inspector := menu.inspect("ig_bellows_brute")
	await wait_frames(2)
	var damage := inspector.find_child("Stat_Damage", true, false) as Label
	assert_eq(damage.text, "52")
	inspector.set_rank(4)
	damage = inspector.find_child("Stat_Damage", true, false) as Label
	assert_eq(damage.text, CardText.number(snappedf(52.0 * pow(1.45, 3), 0.1)))
	assert_null(inspector.find_child("UseInDeck", true, false), "the Brute is already in the starter squad")
	inspector.queue_free()
	inspector = menu.inspect("sf_dawn_lancer")
	await wait_frames(2)
	(inspector.find_child("UseInDeck", true, false) as Button).pressed.emit()
	await wait_frames(1)
	assert_eq(menu.swap_card, "sf_dawn_lancer")
	assert_eq(menu.current_tab, 1)
	assert_not_null(_page(1).find_child("SwapHint", true, false))
	var strip := _page(1).find_child("DeckStrip", true, false)
	(strip.get_child(2) as CardTile).pressed.emit((strip.get_child(2) as CardTile).card_id)
	assert_eq(menu.profile.deck[2], "sf_dawn_lancer")
	assert_eq(menu.swap_card, "")


func test_locked_card_cannot_join_the_deck() -> void:
	var inspector := menu.inspect("sf_dawnbringer_seraph")
	await wait_frames(1)
	assert_null(inspector.find_child("UseInDeck", true, false))


func test_quest_claim_button_pays_out() -> void:
	menu.quests.record("crater_detonated", 10)
	var dialog := menu.show_quests()
	await wait_frames(1)
	var row := dialog.find_child("Quest_d_craters", true, false)
	var claim := row.find_child("Claim", true, false) as Button
	assert_false(claim.disabled)
	var gold := menu.profile.gold
	claim.pressed.emit()
	assert_eq(menu.profile.gold, gold + 150)
	await wait_frames(1)
	claim = dialog.find_child("Quest_d_craters", true, false).find_child("Claim", true, false) as Button
	assert_true(claim.disabled)
	assert_eq(claim.text, "Claimed")


func test_shop_tab_builds() -> void:
	menu.show_tab(menu.tab_index("Shop"), false)
	await wait_frames(1)
	assert_eq(_tab("Shop").find_child("Deals", true, false).get_child_count(), 4)
	assert_eq(_tab("Shop").find_child("Chests", true, false).get_child_count(), 6)
	assert_eq(_tab("Shop").find_child("ChestSlots", true, false).get_child_count(), PlayerProfile.CHEST_SLOTS)


func test_trophy_road_claim_button() -> void:
	menu.profile.trophies = 60
	menu.show_tab(menu.tab_index("Battle"), false)
	await wait_frames(2)
	var road := _tab("Battle").find_child("TrophyRoad", true, false) as TrophyRoadView
	assert_not_null(road)
	assert_not_null(road.find_child("Stage_" + str(TrophyRoad.stages()[0]["id"]), true, false))
	var claim := road.find_child("Milestone_road_25", true, false).find_child("Claim", true, false) as Button
	assert_not_null(claim)
	assert_null(road.find_child("Milestone_road_100", true, false).find_child("Claim", true, false), "not reached")
	var gold := menu.profile.gold
	claim.pressed.emit()
	assert_eq(menu.profile.gold, gold + 100)
	await wait_frames(1)
	road = _tab("Battle").find_child("TrophyRoad", true, false) as TrophyRoadView
	assert_null(road.find_child("Milestone_road_25", true, false).find_child("Claim", true, false), "claimed")


func test_deck_header_badges_and_level_tiles() -> void:
	menu.profile.add_card("vw_sporeling", 2)
	menu.show_tab(menu.tab_index("Units"), false)
	await wait_frames(1)
	assert_not_null(_page(1).find_child("AvgLevel", true, false))
	var balance := _page(1).find_child("FactionBalance", true, false)
	assert_eq((balance.get_child(0) as Label).text, "Mixed · 3 factions", "the starter squad spans three factions")
	var grid := _page(1).find_child("CollectionGrid", true, false)
	for tile: CardTile in grid.get_children():
		if tile.card_id == "vw_sporeling":
			assert_eq(tile.level, 1)
			assert_eq(tile.copies, 2)
			assert_eq(tile.needed, 2)
			assert_true(tile.upgradable)


func test_inspector_upgrade_button_levels_up() -> void:
	menu.profile.add_card("vw_sporeling", 2)
	var inspector := menu.inspect("vw_sporeling")
	await wait_frames(2)
	assert_not_null(inspector.find_child("Lore", true, false))
	assert_not_null(inspector.find_child("Portrait", true, false))
	assert_eq(inspector.find_child("RankTable", true, false).get_child_count(), 4 * 8, "header and 7 ranks")
	assert_eq((inspector.find_child("Copies", true, false) as Label).text, "Cards: 2/2 to upgrade")
	var damage := (inspector.find_child("Stat_Damage", true, false) as Label).text
	(inspector.find_child("Upgrade", true, false) as Button).pressed.emit()
	await wait_frames(1)
	assert_eq(menu.profile.level("vw_sporeling"), 2)
	assert_true((inspector.find_child("Stat_Damage", true, false) as Label).text != damage, "stats follow the level")
	var button := inspector.find_child("Upgrade", true, false) as Button
	assert_true(button.disabled)
	assert_eq(button.text, "Need more cards")


func test_chest_slot_unlock_and_open() -> void:
	var now := [5000.0]
	menu.clock = func() -> float: return now[0]
	menu.profile.grant_chest(ChestSystem.BRONZE)
	var shop_tab := menu.tab_index("Shop")
	menu.show_tab(shop_tab, false)
	await wait_frames(1)
	var slot := _page(shop_tab).find_child("Slot0", true, false)
	var action := slot.find_child("Action", true, false) as Button
	assert_eq(action.text, "Unlock")
	action.pressed.emit()
	await wait_frames(1)
	now[0] += 1000.0
	menu.show_tab(shop_tab, false)
	await wait_frames(1)
	action = _page(shop_tab).find_child("Slot0", true, false).find_child("Action", true, false) as Button
	assert_eq(action.text, "Open")
	action.pressed.emit()
	await wait_frames(1)
	assert_eq(menu.profile.chests.size(), 0)
	var reveal := menu.find_child("ChestReveal", false, false) as ChestReveal
	assert_not_null(reveal)
	assert_true(reveal.find_child("Cards", true, false).get_child_count() >= 1)


func test_leaderboard_tab_scopes() -> void:
	var clan := menu.tab_index("Clan")
	menu.show_tab(clan, false)
	await wait_frames(1)
	assert_not_null(_page(clan).find_child("PlayerRow", true, false))
	assert_not_null(_page(clan).find_child("FactionStandings", true, false))
	(_page(clan).find_child("Scope_Sunforged", true, false) as Button).pressed.emit()
	await wait_frames(1)
	assert_eq(menu.board_scope, "Sunforged")
	var list := _page(clan).find_child("Leaderboard", true, false)
	assert_true(list.get_child_count() > 0)



func test_settings_dialog_changes_are_saved_to_the_profile() -> void:
	var dialog := menu.open_settings()
	await wait_frames(1)
	assert_true(menu.open_settings() == dialog, "one settings dialog at a time")
	var battery := dialog.find_child("BatteryToggle", true, false).find_child("Toggle", true, false) as CheckButton
	battery.button_pressed = true
	assert_true(menu.profile.battery_saver)
	var volume := dialog.find_child("Volume", true, false) as HSlider
	volume.value = 0.3
	assert_almost_eq(menu.profile.sfx_volume, 0.3, 0.001)
	assert_almost_eq(Sfx.service().sfx_volume, 0.3, 0.001, "effects volume reaches the sound bank")
	var music := dialog.find_child("MusicVolume", true, false) as HSlider
	music.value = 0.25
	assert_almost_eq(menu.profile.music_volume, 0.25, 0.001)
	assert_almost_eq(Sfx.service().music_volume, 0.25, 0.001)
	var music_toggle := dialog.find_child("MusicToggle", true, false).find_child("Toggle", true, false) as CheckButton
	music_toggle.button_pressed = false
	assert_false(menu.profile.music_on)
	assert_false(Sfx.service().music_on, "the Music switch turns the theme off")
	music_toggle.button_pressed = true
	assert_true(Sfx.service().music_on)
	menu.set_player_name("  Skyguard  ")
	assert_eq(menu.profile.player_name, "Skyguard")
	assert_eq((menu.find_child("PlayerName", true, false) as Label).text, "Skyguard")
	menu.set_player_name("   ")
	assert_eq(menu.profile.player_name, "Skyguard", "blank names are ignored")
	assert_not_null(dialog.find_child("ReportProblem", true, false))
	menu.profile.sfx_volume = 0.8
	menu.profile.music_volume = 0.5
	menu.apply_audio()


func test_upgrading_a_unit_gives_account_xp() -> void:
	menu.profile.add_card("vw_sporeling", 2)
	var xp := menu.profile.xp
	assert_true(CardProgression.upgrade(registry, menu.profile, "vw_sporeling"))
	assert_eq(menu.profile.xp, xp + CardProgression.XP_PER_LEVEL * 2)
