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


func test_five_tabs_switch_pages() -> void:
	for i in MainMenu.TABS.size():
		menu.show_tab(i, false)
		await wait_frames(1)
		assert_true(_page(i).visible, MainMenu.TABS[i])
		for j in MainMenu.TABS.size():
			if j != i:
				assert_false(_page(j).visible)
	menu.show_tab(0, false)
	assert_not_null(_page(0).find_child("ArenaBanner", true, false))
	assert_not_null(_page(0).find_child("TrophyBar", true, false))
	assert_true((_page(0).find_child("PvPDuel", true, false) as Button).disabled, "not built yet, so not pretending")
	assert_eq(_page(0).find_child("DeckStrip", true, false).get_child_count(), 5)


func test_deck_filters_and_sticky_deck_bar() -> void:
	menu.show_tab(1, false)
	await wait_frames(1)
	var grid := _page(1).find_child("CollectionGrid", true, false)
	assert_eq(grid.get_child_count(), 20)
	assert_null(_page(1).get_node("Scroll").find_child("ActiveDeck", true, false), "deck bar sits outside the scroll")
	assert_not_null(_page(1).find_child("ActiveDeck", true, false))
	menu.deck_filter = "Abyssal Choir"
	menu.show_tab(1, false)
	await wait_frames(1)
	grid = _page(1).find_child("CollectionGrid", true, false)
	assert_eq(grid.get_child_count(), 5)
	for tile in grid.get_children():
		assert_eq((tile as CardTile).card["faction"], "Abyssal Choir")


func test_inspector_rank_slider_and_use_in_deck_swap() -> void:
	menu.show_tab(1, false)
	var inspector := menu.inspect("ig_bellows_brute")
	await wait_frames(2)
	var damage := inspector.find_child("Stat_Damage", true, false) as Label
	assert_eq(damage.text, "52")
	inspector.set_rank(4)
	damage = inspector.find_child("Stat_Damage", true, false) as Label
	assert_eq(damage.text, CardText.number(snappedf(52.0 * pow(1.45, 3), 0.1)))
	(inspector.find_child("UseInDeck", true, false) as Button).pressed.emit()
	await wait_frames(1)
	assert_eq(menu.swap_card, "ig_bellows_brute")
	assert_eq(menu.current_tab, 1)
	assert_not_null(_page(1).find_child("SwapHint", true, false))
	var strip := _page(1).find_child("DeckStrip", true, false)
	(strip.get_child(2) as CardTile).pressed.emit((strip.get_child(2) as CardTile).card_id)
	assert_eq(menu.profile.deck[2], "ig_bellows_brute")
	assert_eq(menu.swap_card, "")


func test_locked_card_cannot_join_the_deck() -> void:
	var inspector := menu.inspect("sf_dawnbringer_seraph")
	await wait_frames(1)
	assert_null(inspector.find_child("UseInDeck", true, false))


func test_quest_claim_button_pays_out() -> void:
	menu.quests.record("crater_detonated", 10)
	menu.show_tab(3, false)
	await wait_frames(1)
	var row := _page(3).find_child("Quest_d_craters", true, false)
	var claim := row.find_child("Claim", true, false) as Button
	assert_false(claim.disabled)
	var gold := menu.profile.gold
	claim.pressed.emit()
	assert_eq(menu.profile.gold, gold + 150)
	await wait_frames(1)
	claim = _page(3).find_child("Quest_d_craters", true, false).find_child("Claim", true, false) as Button
	assert_true(claim.disabled)
	assert_eq(claim.text, "Claimed")


func test_shop_and_events_tabs_build() -> void:
	menu.show_tab(2, false)
	await wait_frames(1)
	assert_eq(_page(2).find_child("Deals", true, false).get_child_count(), 4)
	assert_eq(_page(2).find_child("Chests", true, false).get_child_count(), 4)
	menu.show_tab(4, false)
	await wait_frames(1)
	assert_not_null(_page(4).find_child("FactionClash", true, false))
