class_name MainMenu
extends Control
## The portrait (9:16) front end: a persistent top bar (trophies, gold, gems,
## settings) and six tabs: Battle (Trophy Road), Deck (builder and card
## upgrades), Shop (daily deals and chests), Clan (leaderboards), Quests and
## Events. Tapping any card opens the UnitInspector. On wide screens the
## layout stays a centred phone-width column.

## The front end's display title (from Luke's menu brief). The project and
## repository keep the Riftwarden name.
const GAME_TITLE := "Aetheria"
const GAME_SUBTITLE := "Clash of Factions"
const TABS: Array[String] = ["Battle", "Deck", "Shop", "Clan", "Quests", "Events"]
const TAB_ICONS: Array[String] = ["battle", "deck", "shop", "clan", "quests", "events"]
## The menu's logical size. The battle scene uses 1920×1080 landscape.
const MENU_SCALE_SIZE := Vector2i(720, 1280)
const BATTLE_SCALE_SIZE := Vector2i(1920, 1080)
const COLUMN_WIDTH := 720.0
const FILTERS: Array[String] = ["All", "Iron & Gear", "Verdant Wilds", "Abyssal Choir", "Sunforged"]
## Leaderboard rows shown before the list is cut (the player's row is always
## shown).
const BOARD_ROWS := 30

var registry: CardRegistry
var profile: PlayerProfile
var quests: QuestBoard
var shop: ShopCatalog
var road: TrophyRoad
var leaderboard: Leaderboard
var current_tab: int = 0
var deck_filter: String = "All"
## Leaderboard scope: "" for global, otherwise a faction name.
var board_scope: String = ""
## Card waiting to be placed in a deck slot (swap mode), or "".
var swap_card: String = ""
## Save to disk when the profile changes. Off in tests and screenshots.
var autosave: bool = true
## Time source for chest timers (tests and screenshots override it).
var clock: Callable = func() -> float: return Time.get_unix_time_from_system()

var _column: VBoxContainer
var _content: Control
var _pages: Array[Control] = []
var _nav_buttons: Array[Button] = []
var _trophy_label: Label
var _gold_label: Label
var _gems_label: Label
var _settings: Control
var _toast: Label
var _road_scrolled: bool = false
## Chest slot -> timer Label, refreshed every second on the Shop tab.
var _chest_timers: Dictionary = {}
var _timer_tick: float = 0.0


func tab_index(tab_name: String) -> int:
	return TABS.find(tab_name)


func _ready() -> void:
	theme = MenuTheme.create()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_window().content_scale_size = MENU_SCALE_SIZE
	if OS.has_feature("mobile"):
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_PORTRAIT)
	if registry == null:
		registry = CardRegistry.load_default()
	if profile == null:
		profile = PlayerProfile.load_or_create(registry)
	quests = QuestBoard.new(profile)
	quests.refresh()
	shop = ShopCatalog.new(registry, profile)
	road = TrophyRoad.new(registry, profile)
	leaderboard = Leaderboard.new(registry, profile)
	profile.changed.connect(_on_profile_changed)
	if autosave:
		profile.save()  # keeps results from a battle that just ended
	_build()
	show_tab(0, false)


func _exit_tree() -> void:
	if profile != null and profile.changed.is_connected(_on_profile_changed):
		profile.changed.disconnect(_on_profile_changed)


func _draw() -> void:
	# Vertical slate gradient behind everything.
	var steps := 24
	for i in steps:
		var y := size.y * i / steps
		draw_rect(Rect2(0, y, size.x, size.y / steps + 1), MenuTheme.BG_TOP.lerp(MenuTheme.BG_BOTTOM, float(i) / steps))


# --- Layout ------------------------------------------------------------------

func _build() -> void:
	resized.connect(queue_redraw)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_column = VBoxContainer.new()
	_column.add_theme_constant_override("separation", 0)
	center.add_child(_column)
	resized.connect(_fit_column)

	_column.add_child(_build_top_bar())
	# A container, so pages always match its size (anchors on plain Controls
	# keep stale offsets when a page's minimum size exceeds a 0-size parent).
	_content = MarginContainer.new()
	_content.clip_contents = true
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_column.add_child(_content)
	for i in TABS.size():
		# Each page: an optional sticky header, then a scrolling body.
		var page := VBoxContainer.new()
		page.name = TABS[i] + "Page"
		page.add_theme_constant_override("separation", 0)
		page.visible = false
		_content.add_child(page)
		_pages.append(page)
	_column.add_child(_build_nav())

	_toast = MenuTheme.label("", MenuTheme.FONT_BODY, MenuTheme.TEXT)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_toast.add_theme_stylebox_override("normal", MenuTheme.panel_style(MenuTheme.PANEL_DARK, MenuTheme.GOLD, 2, 12))
	_toast.modulate.a = 0.0
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toast)
	_fit_column()


func _fit_column() -> void:
	if _column == null:
		return
	_column.custom_minimum_size = Vector2(minf(size.x, COLUMN_WIDTH), size.y)


func _build_top_bar() -> Control:
	var bar := PanelContainer.new()
	bar.name = "TopBar"
	var style := MenuTheme.panel_style(MenuTheme.PANEL_DARK, MenuTheme.GOLD_DARK, 0, 0)
	style.border_width_bottom = 2
	style.border_color = MenuTheme.GOLD
	style.content_margin_top = 14
	style.content_margin_bottom = 14
	bar.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	bar.add_child(row)
	_trophy_label = _currency(row, "trophy", MenuTheme.TROPHY, "Trophies")
	_gold_label = _currency(row, "gold", MenuTheme.GOLD_LIGHT, "Gold")
	_gems_label = _currency(row, "gem", MenuTheme.GEM, "Gems")
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	var settings := Button.new()
	settings.name = "SettingsButton"
	settings.toggle_mode = true
	var gear := MenuIcon.new("gear", MenuTheme.GOLD_LIGHT, 30)
	settings.add_child(gear)
	gear.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	settings.tooltip_text = "Settings"
	settings.custom_minimum_size = Vector2(56, 48)
	settings.add_theme_font_size_override("font_size", 26)
	settings.toggled.connect(_toggle_settings)
	row.add_child(settings)
	_refresh_currencies()
	return bar


func _currency(row: HBoxContainer, icon: String, color: Color, label_name: String) -> Label:
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override("panel", MenuTheme.chip_style(color))
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	chip.add_child(box)
	box.add_child(MenuIcon.new(icon, color, 22))
	var value := MenuTheme.label("0", MenuTheme.FONT_BODY, MenuTheme.TEXT)
	value.name = label_name
	box.add_child(value)
	row.add_child(chip)
	return value


func _build_nav() -> Control:
	var nav := PanelContainer.new()
	nav.name = "BottomNav"
	var style := MenuTheme.panel_style(MenuTheme.PANEL_DARK, MenuTheme.GOLD, 0, 0)
	style.border_width_top = 2
	style.content_margin_top = 6
	style.content_margin_bottom = 10
	style.content_margin_left = 6
	style.content_margin_right = 6
	nav.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	nav.add_child(row)
	for i in TABS.size():
		var button := Button.new()
		button.name = TABS[i] + "Tab"
		button.text = TABS[i]
		button.vertical_icon_alignment = VERTICAL_ALIGNMENT_BOTTOM
		var icon := MenuIcon.new(TAB_ICONS[i], MenuTheme.GOLD_LIGHT, 26)
		icon.name = "Icon"
		button.add_child(icon)
		icon.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
		icon.position.y = 8
		button.toggle_mode = true
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.y = 76
		button.add_theme_font_size_override("font_size", MenuTheme.FONT_SMALL + 1)
		# Room above the label for the drawn icon.
		var empty := StyleBoxEmpty.new()
		empty.content_margin_top = 32
		var active := MenuTheme.button_style(MenuTheme.PANEL_LIGHT, MenuTheme.GOLD)
		active.content_margin_top = 32
		button.add_theme_stylebox_override("normal", empty)
		button.add_theme_stylebox_override("hover", empty)
		button.add_theme_stylebox_override("pressed", active)
		button.add_theme_color_override("font_color", MenuTheme.TEXT_DIM)
		button.pressed.connect(show_tab.bind(i))
		row.add_child(button)
		_nav_buttons.append(button)
	return nav


## Switches tab with a short slide-and-fade (skipped with reduce motion).
func show_tab(index: int, animate: bool = true) -> void:
	var previous := current_tab
	current_tab = clampi(index, 0, TABS.size() - 1)
	for i in _nav_buttons.size():
		_nav_buttons[i].set_pressed_no_signal(i == current_tab)
	_rebuild_page(current_tab)
	for i in _pages.size():
		_pages[i].visible = i == current_tab
	var page := _pages[current_tab]
	if animate and not profile.reduce_motion and previous != current_tab:
		var direction := 1.0 if current_tab > previous else -1.0
		page.position.x = 60.0 * direction
		page.modulate.a = 0.0
		var tween := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.tween_property(page, "position:x", 0.0, 0.24)
		tween.tween_property(page, "modulate:a", 1.0, 0.2)
	else:
		page.position.x = 0.0
		page.modulate.a = 1.0

func _rebuild_page(index: int) -> void:
	var page := _pages[index]
	var old_scroll := page.get_node_or_null("Scroll") as ScrollContainer
	var scroll_position := old_scroll.scroll_vertical if old_scroll != null else 0
	for child in page.get_children():
		page.remove_child(child)
		child.queue_free()
	_chest_timers.clear()
	var tab_name := TABS[index]
	if tab_name == "Battle":
		page.add_child(_padded(_build_battle_header(), 16, 16, 12, 6))
	elif tab_name == "Deck":
		page.add_child(_padded(_build_deck_header(), 16, 16, 16, 4))
	var scroll := ScrollContainer.new()
	scroll.name = "Scroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(scroll)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 16)
	scroll.add_child(_padded(body, 16, 16, 12, 16))
	match tab_name:
		"Battle":
			_build_battle_tab(body)
			page.add_child(_padded(_build_battle_footer(), 16, 16, 6, 10))
		"Deck":
			_build_deck_tab(body)
		"Shop":
			_build_shop_tab(body)
		"Clan":
			_build_clan_tab(body)
		"Quests":
			_build_quests_tab(body)
		"Events":
			_build_events_tab(body)
	if tab_name == "Battle" and (not _road_scrolled or scroll_position == 0):
		_road_scrolled = true
		_scroll_road_to_player.call_deferred(scroll)
	else:
		scroll.set_deferred("scroll_vertical", scroll_position)


func _process(delta: float) -> void:
	if _chest_timers.is_empty():
		return
	_timer_tick += delta
	if _timer_tick < 1.0:
		return
	_timer_tick = 0.0
	var now: float = clock.call()
	for slot: int in _chest_timers.keys():
		var label := _chest_timers[slot] as Label
		if not is_instance_valid(label):
			continue
		if shop.chests.is_ready(slot, now):
			_rebuild_page(current_tab)  # the slot turns into "Open"
			return
		label.text = _countdown(shop.chests.seconds_left(slot, now))


static func _padded(child: Control, left: int, right: int, top: int, bottom: int) -> MarginContainer:
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", left)
	margin.add_theme_constant_override("margin_right", right)
	margin.add_theme_constant_override("margin_top", top)
	margin.add_theme_constant_override("margin_bottom", bottom)
	margin.add_child(child)
	return margin


func _on_profile_changed() -> void:
	_refresh_currencies()
	if autosave:
		profile.save()


func _refresh_currencies() -> void:
	if _trophy_label == null:
		return
	_trophy_label.text = str(profile.trophies)
	_gold_label.text = _thousands(profile.gold)
	_gems_label.text = str(profile.gems)

# --- Battle tab: Trophy Road -----------------------------------------------------

## Title, stage and trophy tally above the road.
func _build_battle_header() -> Control:
	var panel := PanelContainer.new()
	panel.name = "ArenaBanner"
	panel.add_theme_stylebox_override("panel", MenuTheme.panel_style(MenuTheme.PANEL_LIGHT, MenuTheme.GOLD, 3, 18))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	panel.add_child(box)
	var title_row := HBoxContainer.new()
	title_row.alignment = BoxContainer.ALIGNMENT_CENTER
	title_row.add_theme_constant_override("separation", 10)
	box.add_child(title_row)
	title_row.add_child(FactionEmblem.new(registry.factions[0], 34))
	title_row.add_child(FactionEmblem.new(registry.factions[1], 34))
	var title := MenuTheme.label(GAME_TITLE.to_upper(), MenuTheme.FONT_HUGE, MenuTheme.GOLD_LIGHT)
	title.name = "GameTitle"
	title.add_theme_constant_override("outline_size", 6)
	title.add_theme_color_override("font_outline_color", Color(0.2, 0.12, 0.03))
	title_row.add_child(title)
	title_row.add_child(FactionEmblem.new(registry.factions[2], 34))
	title_row.add_child(FactionEmblem.new(registry.factions[3], 34))
	var subtitle := MenuTheme.label(GAME_SUBTITLE.to_upper(), MenuTheme.FONT_SMALL, MenuTheme.GOLD)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(subtitle)

	var tally := HBoxContainer.new()
	tally.add_theme_constant_override("separation", 12)
	box.add_child(tally)
	var stage_box := VBoxContainer.new()
	stage_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_box.add_theme_constant_override("separation", 0)
	tally.add_child(stage_box)
	stage_box.add_child(MenuTheme.label("STAGE %d" % (profile.arena_index() + 1), MenuTheme.FONT_SMALL, MenuTheme.GOLD))
	var arena := MenuTheme.label(profile.arena_name(), MenuTheme.FONT_TITLE, MenuTheme.TEXT)
	arena.name = "ArenaName"
	stage_box.add_child(arena)
	var trophy_chip := PanelContainer.new()
	trophy_chip.name = "TrophyTally"
	trophy_chip.add_theme_stylebox_override("panel", MenuTheme.chip_style(MenuTheme.TROPHY))
	var trophy_row := HBoxContainer.new()
	trophy_row.add_theme_constant_override("separation", 8)
	trophy_chip.add_child(trophy_row)
	trophy_row.add_child(MenuIcon.new("trophy", MenuTheme.TROPHY, 30))
	var count := MenuTheme.label(MenuTheme.thousands(profile.trophies), MenuTheme.FONT_HUGE - 4, MenuTheme.TROPHY)
	count.name = "TrophyCount"
	trophy_row.add_child(count)
	trophy_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tally.add_child(trophy_chip)

	var next_row := HBoxContainer.new()
	box.add_child(next_row)
	var at_top := profile.arena_index() >= PlayerProfile.ARENAS.size() - 1
	var next_text := "Top stage reached" if at_top else "Next stage at %d" % profile.next_arena_trophies()
	var next := MenuTheme.label(next_text, MenuTheme.FONT_SMALL, MenuTheme.TEXT_DIM)
	next.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	next_row.add_child(next)
	var claimable := road.claimable_count()
	if claimable > 0:
		var badge := MenuTheme.chip("%d reward%s to claim" % [claimable, "" if claimable == 1 else "s"], MenuTheme.GOOD)
		badge.name = "ClaimBadge"
		next_row.add_child(badge)
	var trophy_bar := MenuTheme.bar(profile.arena_progress(), 1.0, MenuTheme.TROPHY)
	trophy_bar.name = "TrophyBar"
	trophy_bar.step = 0.001
	trophy_bar.value = profile.arena_progress()
	box.add_child(trophy_bar)
	return panel


func _build_battle_tab(body: VBoxContainer) -> void:
	var view := TrophyRoadView.new().setup(road)
	view.claim_requested.connect(claim_milestone)
	view.card_pressed.connect(inspect)
	body.add_child(view)


## Deck preview strip and the big BATTLE button under the road.
func _build_battle_footer() -> Control:
	var box := VBoxContainer.new()
	box.name = "BattleFooter"
	box.add_theme_constant_override("separation", 8)
	var deck_row := HBoxContainer.new()
	box.add_child(deck_row)
	var deck_title := MenuTheme.label("ACTIVE DECK", MenuTheme.FONT_SMALL, MenuTheme.GOLD_LIGHT)
	deck_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deck_row.add_child(deck_title)
	deck_row.add_child(MenuTheme.label("Avg. Lv %s" % _avg_level_text(), MenuTheme.FONT_SMALL, MenuTheme.TEXT_DIM))
	var edit := Button.new()
	edit.name = "EditDeck"
	edit.text = "Edit"
	edit.add_theme_font_size_override("font_size", MenuTheme.FONT_SMALL)
	edit.pressed.connect(func() -> void: show_tab(tab_index("Deck")))
	deck_row.add_child(edit)
	box.add_child(_deck_strip(Vector2(118, 150), false))
	var battle_button := Button.new()
	battle_button.name = "BattleButton"
	battle_button.text = "BATTLE"
	battle_button.custom_minimum_size.y = 92
	battle_button.add_theme_font_size_override("font_size", MenuTheme.FONT_HUGE + 4)
	battle_button.add_theme_color_override("font_color", Color(0.18, 0.1, 0.02))
	battle_button.add_theme_color_override("font_hover_color", Color(0.1, 0.05, 0.0))
	var style := MenuTheme.button_style(MenuTheme.TROPHY.darkened(0.05), MenuTheme.GOLD_LIGHT)
	style.set_border_width_all(4)
	style.shadow_size = 10
	style.shadow_color = Color(1.0, 0.75, 0.25, 0.35)
	battle_button.add_theme_stylebox_override("normal", style)
	var hover := style.duplicate() as StyleBoxFlat
	hover.bg_color = MenuTheme.GOLD_LIGHT
	battle_button.add_theme_stylebox_override("hover", hover)
	battle_button.pressed.connect(launch_battle)
	box.add_child(battle_button)
	return box


func _scroll_road_to_player(scroll: ScrollContainer) -> void:
	# Wait for the containers to lay out the road.
	for i in 3:
		await get_tree().process_frame
		if not is_instance_valid(scroll):
			return
	var view := scroll.find_child("TrophyRoad", true, false) as TrophyRoadView
	if view == null:
		return
	var target := view.position.y + view.get_parent_control().position.y + view.player_y() - scroll.size.y * 0.6
	scroll.scroll_vertical = maxi(int(target), 0)


## Claims a Trophy Road milestone and refreshes the road.
func claim_milestone(milestone_id: String) -> bool:
	var entry := road.milestone(milestone_id)
	if not road.claim(milestone_id):
		toast("Open a chest to free a slot first")
		return false
	toast("Claimed: %s" % road.reward_text(entry["reward"]))
	_rebuild_page(current_tab)
	return true


func _deck_strip(tile_size: Vector2, swap_targets: bool) -> Control:
	var row := HBoxContainer.new()
	row.name = "DeckStrip"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	for slot in profile.deck.size():
		var card_id := profile.deck[slot]
		var tile := _leveled_tile(card_id, tile_size)
		tile.tag = str(slot + 1)
		tile.highlighted = swap_targets and not swap_card.is_empty()
		if swap_targets:
			tile.pressed.connect(func(id: String) -> void: _on_deck_slot_pressed(slot, id))
		else:
			tile.pressed.connect(inspect)
		row.add_child(tile)
	return row


## Opens the card battle arena with the active deck. The arena writes
## trophies, gold and quest progress back to the profile and returns here.
func launch_battle() -> void:
	get_window().content_scale_size = BATTLE_SCALE_SIZE
	if OS.has_feature("mobile"):
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)
	var arena := (load("res://scenes/card_arena.tscn") as PackedScene).instantiate() as CardArena
	arena.profile = profile
	arena.deck = profile.deck
	var tree := get_tree()
	tree.root.add_child(arena)
	tree.current_scene = arena
	queue_free()

# --- Deck tab ------------------------------------------------------------------

## The sticky active-deck bar at the top of the Deck tab: the 5 cards, the
## average card level and the faction balance badge.
func _build_deck_header() -> Control:
	var deck_panel := PanelContainer.new()
	deck_panel.name = "ActiveDeck"
	deck_panel.add_theme_stylebox_override("panel", MenuTheme.panel_style(MenuTheme.PANEL_LIGHT, MenuTheme.GOLD, 2, 16))
	var deck_box := VBoxContainer.new()
	deck_panel.add_child(deck_box)
	var title_row := HBoxContainer.new()
	deck_box.add_child(title_row)
	var title := MenuTheme.label("ACTIVE DECK", MenuTheme.FONT_SMALL + 2, MenuTheme.GOLD_LIGHT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(title)
	var avg := MenuTheme.chip("Avg. Lv %s" % _avg_level_text(), MenuTheme.GOLD_LIGHT)
	avg.name = "AvgLevel"
	title_row.add_child(avg)
	var balance := faction_balance()
	var balance_chip := MenuTheme.chip(str(balance["text"]), balance["color"] as Color)
	balance_chip.name = "FactionBalance"
	title_row.add_child(balance_chip)
	if not swap_card.is_empty():
		var cancel := Button.new()
		cancel.name = "CancelSwap"
		cancel.text = "Cancel"
		cancel.add_theme_font_size_override("font_size", MenuTheme.FONT_SMALL)
		cancel.pressed.connect(func() -> void:
			swap_card = ""
			_rebuild_page(tab_index("Deck")))
		title_row.add_child(cancel)
	deck_box.add_child(_deck_strip(Vector2(118, 158), true))
	if not swap_card.is_empty():
		var hint := MenuTheme.label("Swap mode · tap a slot for %s" % registry.get_card(swap_card)["name"], MenuTheme.FONT_SMALL + 1, MenuTheme.GOLD_LIGHT)
		hint.name = "SwapHint"
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		deck_box.add_child(hint)
	var synergy := HFlowContainer.new()
	synergy.name = "SynergyBadges"
	synergy.add_theme_constant_override("h_separation", 6)
	synergy.add_theme_constant_override("v_separation", 6)
	deck_box.add_child(synergy)
	var counts := faction_counts()
	for faction in registry.factions:
		if int(counts.get(faction, 0)) > 0:
			var badge := MenuTheme.chip("%s ×%d" % [faction, int(counts[faction])], MenuTheme.faction_color(faction))
			if int(counts[faction]) < 2:
				badge.modulate.a = 0.55
			synergy.add_child(badge)
	return deck_panel


func _avg_level_text() -> String:
	return String.num(CardProgression.average_level(profile, profile.deck), 1)


## The faction balance badge: {"text", "color"}. "Pure" is 5 of one faction,
## "focus" 3–4, "Balanced" all 4 factions, otherwise "Mixed".
## [Custom addition: display only, no synergy bonus is applied.]
func faction_balance() -> Dictionary:
	var counts := faction_counts()
	var top := ""
	for faction in registry.factions:
		if top.is_empty() or int(counts.get(faction, 0)) > int(counts.get(top, 0)):
			top = faction
	var most := int(counts.get(top, 0))
	if most >= 5:
		return {"text": "Pure %s" % top, "color": MenuTheme.faction_color(top)}
	if most >= 3:
		return {"text": "%s focus" % top, "color": MenuTheme.faction_color(top)}
	if counts.size() >= registry.factions.size():
		return {"text": "Balanced", "color": MenuTheme.GOOD}
	return {"text": "Mixed · %d factions" % counts.size(), "color": MenuTheme.TEXT_DIM}


func _build_deck_tab(body: VBoxContainer) -> void:
	var filters := HFlowContainer.new()
	filters.name = "Filters"
	filters.add_theme_constant_override("h_separation", 6)
	filters.add_theme_constant_override("v_separation", 6)
	body.add_child(filters)
	for filter in FILTERS:
		var chip := Button.new()
		chip.name = "Filter_" + filter.replace(" ", "").replace("&", "")
		chip.text = filter
		chip.toggle_mode = true
		chip.button_pressed = filter == deck_filter
		chip.add_theme_font_size_override("font_size", MenuTheme.FONT_SMALL + 1)
		var color := MenuTheme.GOLD if filter == "All" else MenuTheme.faction_color(filter)
		chip.add_theme_stylebox_override("normal", MenuTheme.chip_style(color.darkened(0.3)))
		chip.add_theme_stylebox_override("pressed", MenuTheme.chip_style(color.lightened(0.2)))
		chip.add_theme_stylebox_override("hover", MenuTheme.chip_style(color))
		chip.pressed.connect(func() -> void:
			deck_filter = filter
			_rebuild_page(tab_index("Deck")))
		filters.add_child(chip)

	var ready := 0
	for card_id in registry.all_ids():
		if CardProgression.can_upgrade(registry, profile, card_id):
			ready += 1
	var info := "Tap a card to inspect, upgrade or add it to your deck."
	if ready > 0:
		info = "%d card%s ready to upgrade. %s" % [ready, "" if ready == 1 else "s", info]
	var info_label := MenuTheme.wrapped(info, MenuTheme.FONT_SMALL, MenuTheme.GOOD if ready > 0 else MenuTheme.TEXT_DIM)
	info_label.name = "UpgradeInfo"
	body.add_child(info_label)

	var grid := GridContainer.new()
	grid.name = "CollectionGrid"
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	body.add_child(grid)
	if filtered_ids().is_empty():
		body.add_child(MenuTheme.label("No cards match this filter.", MenuTheme.FONT_BODY, MenuTheme.TEXT_DIM))
	for card_id in filtered_ids():
		var tile := _leveled_tile(card_id, Vector2(158, 214))
		tile.locked = not profile.owns(card_id)
		if profile.deck.has(card_id):
			tile.tag = "In deck"
		tile.pressed.connect(inspect)
		grid.add_child(tile)


## A card tile with its level pill and copies bar.
func _leveled_tile(card_id: String, tile_size: Vector2) -> CardTile:
	var tile := CardTile.new().setup(registry.get_card(card_id), tile_size)
	var level := profile.level(card_id)
	if level > 0:
		var rarity := str(registry.get_card(card_id)["rarity"])
		tile.set_level(level, profile.copies(card_id), CardProgression.cards_needed(rarity, level),
			CardProgression.can_upgrade(registry, profile, card_id))
	return tile


func filtered_ids() -> PackedStringArray:
	return registry.all_ids() if deck_filter == "All" else registry.ids_by_faction(deck_filter)


## How many deck cards come from each faction (shown as synergy badges;
## a badge lights up at 2+). [Custom addition: display only for now.]
func faction_counts() -> Dictionary:
	var counts := {}
	for card_id in profile.deck:
		var faction := str(registry.get_card(card_id)["faction"])
		counts[faction] = int(counts.get(faction, 0)) + 1
	return counts


func _on_deck_slot_pressed(slot: int, card_id: String) -> void:
	if swap_card.is_empty():
		inspect(card_id)
		return
	var placed := swap_card
	profile.set_deck_slot(slot, placed)
	swap_card = ""
	_rebuild_page(current_tab)
	toast("%s joined your deck" % registry.get_card(placed)["name"])

# --- Shop tab ------------------------------------------------------------------

func _build_shop_tab(body: VBoxContainer) -> void:
	var deals_title := HBoxContainer.new()
	body.add_child(deals_title)
	var heading := MenuTheme.heading("Daily deals")
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deals_title.add_child(heading)
	body.add_child(MenuTheme.label("New deals in %s" % _time_until_midnight(), MenuTheme.FONT_SMALL, MenuTheme.TEXT_DIM))
	var deals := HBoxContainer.new()
	deals.name = "Deals"
	deals.add_theme_constant_override("separation", 10)
	body.add_child(deals)
	for deal in shop.daily_deals():
		deals.add_child(_deal_column(deal))

	body.add_child(MenuTheme.heading("Your chests"))
	body.add_child(_chest_slots())

	body.add_child(MenuTheme.heading("Chest shop"))
	var chests := GridContainer.new()
	chests.name = "Chests"
	chests.columns = 2
	chests.add_theme_constant_override("h_separation", 12)
	chests.add_theme_constant_override("v_separation", 12)
	body.add_child(chests)
	for type in ChestSystem.shop_types():
		chests.add_child(_chest_offer(type))
	body.add_child(MenuTheme.wrapped("Bought chests open at once. Chests won in battle or on the Trophy Road wait in your chest slots and unlock on a timer, one at a time.", MenuTheme.FONT_SMALL, MenuTheme.TEXT_DIM))

	body.add_child(MenuTheme.heading("Gold exchange"))
	for pack in ShopCatalog.PACKS:
		var row := PanelContainer.new()
		body.add_child(row)
		var line := HBoxContainer.new()
		row.add_child(line)
		line.add_child(MenuIcon.new("gold", MenuTheme.GOLD_LIGHT, 26))
		var label := MenuTheme.label("%s · %s gold" % [pack["name"], MenuTheme.thousands(int(pack["gold"]))], MenuTheme.FONT_BODY, MenuTheme.GOLD_LIGHT)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(label)
		var buy := Button.new()
		buy.text = "%d gems" % int(pack["gems"])
		buy.custom_minimum_size.x = 120
		buy.disabled = profile.gems < int(pack["gems"])
		buy.pressed.connect(func() -> void:
			if shop.buy_pack(str(pack["id"])):
				toast("+%s gold" % MenuTheme.thousands(int(pack["gold"])))
			_rebuild_page(current_tab))
		line.add_child(buy)
	body.add_child(MenuTheme.wrapped("Everything here uses in-game currency. There are no real-money purchases.", MenuTheme.FONT_SMALL, MenuTheme.TEXT_DIM))


func _deal_column(deal: Dictionary) -> Control:
	var column := VBoxContainer.new()
	column.name = "Deal_%s" % deal["key"]
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 6)
	var bought := bool(deal["bought"])
	if deal["kind"] == "card":
		var card_id := str(deal["card_id"])
		var tile := _leveled_tile(card_id, Vector2(158, 214))
		tile.tag = "×%d" % int(deal["copies"])
		tile.pressed.connect(inspect)
		column.add_child(tile)
	else:
		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(158, 214)
		panel.add_theme_stylebox_override("panel", MenuTheme.panel_style(Color(0.24, 0.19, 0.08), MenuTheme.GOLD_LIGHT, 3, 12))
		var box := VBoxContainer.new()
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		panel.add_child(box)
		var icon := CenterContainer.new()
		icon.add_child(MenuIcon.new("gold", MenuTheme.GOLD_LIGHT, 70))
		box.add_child(icon)
		var amount := MenuTheme.label(MenuTheme.thousands(int(deal["gold"])), MenuTheme.FONT_TITLE, MenuTheme.GOLD_LIGHT)
		amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(amount)
		var gold_word := MenuTheme.label("GOLD", MenuTheme.FONT_SMALL, MenuTheme.GOLD)
		gold_word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(gold_word)
		column.add_child(panel)
	var buy := Button.new()
	buy.name = "Buy"
	buy.add_theme_font_size_override("font_size", MenuTheme.FONT_SMALL + 1)
	if bought:
		buy.text = "Bought"
	elif deal["kind"] == "card":
		buy.text = "%s gold" % MenuTheme.thousands(int(deal["price"]))
	else:
		buy.text = "%d gems" % int(deal["gems"])
	buy.disabled = bought or not shop.can_afford(deal)
	buy.pressed.connect(func() -> void:
		if shop.buy_deal(deal):
			if deal["kind"] == "card":
				toast("+%d %s" % [int(deal["copies"]), registry.get_card(str(deal["card_id"]))["name"]])
			else:
				toast("+%s gold" % MenuTheme.thousands(int(deal["gold"])))
		_rebuild_page(current_tab))
	column.add_child(buy)
	return column


## The 4 chest slots: empty, waiting (Unlock), unlocking (timer + skip for
## gems) or ready (Open).
func _chest_slots() -> Control:
	var row := HBoxContainer.new()
	row.name = "ChestSlots"
	row.add_theme_constant_override("separation", 10)
	var now: float = clock.call()
	var chests := shop.chests
	var busy := chests.any_unlocking(now)
	for slot in PlayerProfile.CHEST_SLOTS:
		var panel := PanelContainer.new()
		panel.name = "Slot%d" % slot
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.custom_minimum_size.y = 206
		row.add_child(panel)
		var box := VBoxContainer.new()
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		box.add_theme_constant_override("separation", 4)
		panel.add_child(box)
		if slot >= profile.chests.size():
			panel.add_theme_stylebox_override("panel", MenuTheme.panel_style(MenuTheme.PANEL_DARK, MenuTheme.PANEL_LIGHT, 2, 12))
			var empty := MenuTheme.wrapped("Empty slot", MenuTheme.FONT_SMALL, MenuTheme.TEXT_DIM)
			empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			box.add_child(empty)
			continue
		var type := chests.slot_type(slot)
		var ready := chests.is_ready(slot, now)
		var unlocking := chests.is_unlocking(slot, now)
		panel.add_theme_stylebox_override("panel", MenuTheme.panel_style(MenuTheme.PANEL,
			MenuTheme.GOOD if ready else ChestView.chest_color(type).darkened(0.1), 2, 12))
		var art := CenterContainer.new()
		var chest := ChestView.new(type, 84)
		chest.open = ready
		art.add_child(chest)
		box.add_child(art)
		var chest_label := MenuTheme.label(ChestSystem.chest_name(type).replace(" Chest", ""), 13, MenuTheme.TEXT)
		chest_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		chest_label.clip_text = true
		box.add_child(chest_label)
		var timer := MenuTheme.label("Ready!" if ready else _countdown(chests.seconds_left(slot, now)), MenuTheme.FONT_SMALL,
			MenuTheme.GOOD if ready else (MenuTheme.GOLD_LIGHT if unlocking else MenuTheme.TEXT_DIM))
		timer.name = "Timer"
		timer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(timer)
		if unlocking:
			_chest_timers[slot] = timer
		var action := Button.new()
		action.name = "Action"
		action.add_theme_font_size_override("font_size", MenuTheme.FONT_SMALL)
		if ready:
			action.text = "Open"
			action.add_theme_stylebox_override("normal", MenuTheme.button_style(Color(0.2, 0.42, 0.24), MenuTheme.GOOD))
			action.pressed.connect(open_chest_slot.bind(slot, false))
		elif unlocking or busy:
			var cost := chests.skip_cost(slot, now)
			action.text = "Open %d" % cost
			action.tooltip_text = "Open now for %d gems" % cost
			action.disabled = profile.gems < cost
			var gem := MenuIcon.new("gem", MenuTheme.GEM, 16)
			action.add_child(gem)
			gem.position = Vector2(8, 12)
			action.pressed.connect(open_chest_slot.bind(slot, true))
		else:
			action.text = "Unlock"
			action.pressed.connect(func() -> void:
				if shop.chests.start_unlock(slot, clock.call()):
					toast("%s unlocking" % ChestSystem.chest_name(type))
				_rebuild_page(current_tab))
		box.add_child(action)
	return row


func _chest_offer(type: String) -> Control:
	var chest: Dictionary = ChestSystem.TYPES[type]
	var faction := str(chest["faction"])
	var color := ChestView.chest_color(type)
	var panel := PanelContainer.new()
	panel.name = "Chest_" + type
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", MenuTheme.panel_style(color.darkened(0.72), color.darkened(0.1), 2, 14))
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 4)
	panel.add_child(box)
	var art := CenterContainer.new()
	art.add_child(ChestView.new(type, 100))
	box.add_child(art)
	var name_label := MenuTheme.label(str(chest["name"]), MenuTheme.FONT_BODY + 2, color.lightened(0.35))
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(name_label)
	var pool := "any faction" if faction.is_empty() else faction
	var gold_range: Array = chest["gold"]
	var contents := MenuTheme.label("%d cards (%s) · %d–%d gold" % [int(chest["cards"]), pool, int(gold_range[0]), int(gold_range[1])], 13, MenuTheme.TEXT_DIM)
	contents.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(contents)
	var odds := PackedStringArray()
	for rarity: Variant in (chest["odds"] as Dictionary).keys():
		if int(chest["odds"][rarity]) > 0:
			odds.append("%s %d%%" % [str(rarity).left(1), int(chest["odds"][rarity])])
	var odds_label := MenuTheme.label(" · ".join(odds), 12, MenuTheme.TEXT_DIM)
	odds_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(odds_label)
	var open := Button.new()
	open.name = "Buy"
	open.text = "%d gems" % int(chest["gems"])
	open.disabled = profile.gems < int(chest["gems"])
	open.pressed.connect(func() -> void:
		var won := shop.buy_chest(type)
		if not won.is_empty():
			show_chest_reveal(type, won)
		_rebuild_page(current_tab))
	box.add_child(open)
	return panel


## Opens a chest slot (skip pays gems) and shows what was inside.
func open_chest_slot(slot: int, skip: bool) -> Dictionary:
	var type := shop.chests.slot_type(slot)
	var won := shop.chests.open_slot(slot, clock.call(), skip)
	if won.is_empty():
		toast("Not enough gems")
	else:
		show_chest_reveal(type, won)
	_rebuild_page(current_tab)
	return won


func show_chest_reveal(type: String, contents: Dictionary) -> ChestReveal:
	var reveal := ChestReveal.new()
	reveal.name = "ChestReveal"
	add_child(reveal)
	reveal.open(registry, profile, type, contents)
	reveal.card_pressed.connect(inspect)
	return reveal


# --- Clan tab: leaderboards ------------------------------------------------------

func _build_clan_tab(body: VBoxContainer) -> void:
	var clan := PanelContainer.new()
	clan.name = "ClanBanner"
	clan.add_theme_stylebox_override("panel", MenuTheme.panel_style(MenuTheme.PANEL_LIGHT, MenuTheme.GOLD, 2, 16))
	body.add_child(clan)
	var clan_row := HBoxContainer.new()
	clan_row.add_theme_constant_override("separation", 14)
	clan.add_child(clan_row)
	clan_row.add_child(MenuIcon.new("clan", MenuTheme.GOLD_LIGHT, 56))
	var clan_text := VBoxContainer.new()
	clan_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clan_text.add_theme_constant_override("separation", 2)
	clan_row.add_child(clan_text)
	clan_text.add_child(MenuTheme.label("Clans", MenuTheme.FONT_TITLE, MenuTheme.GOLD_LIGHT))
	clan_text.add_child(MenuTheme.wrapped("Joining a clan needs online play, which isn't built yet. The rankings below use sample players.", MenuTheme.FONT_SMALL, MenuTheme.TEXT_DIM))

	body.add_child(MenuTheme.heading("Leaderboards"))
	var scopes := HFlowContainer.new()
	scopes.name = "Scopes"
	scopes.add_theme_constant_override("h_separation", 6)
	scopes.add_theme_constant_override("v_separation", 6)
	body.add_child(scopes)
	var scope_list: Array[String] = [""]
	scope_list.append_array(Array(registry.factions))
	for scope in scope_list:
		var chip := Button.new()
		chip.name = "Scope_" + ("Global" if scope.is_empty() else scope.replace(" ", "").replace("&", ""))
		chip.text = "Global" if scope.is_empty() else scope
		chip.toggle_mode = true
		chip.button_pressed = scope == board_scope
		chip.add_theme_font_size_override("font_size", MenuTheme.FONT_SMALL + 1)
		var color := MenuTheme.GOLD if scope.is_empty() else MenuTheme.faction_color(scope)
		chip.add_theme_stylebox_override("normal", MenuTheme.chip_style(color.darkened(0.3)))
		chip.add_theme_stylebox_override("pressed", MenuTheme.chip_style(color.lightened(0.2)))
		chip.add_theme_stylebox_override("hover", MenuTheme.chip_style(color))
		chip.pressed.connect(func() -> void:
			board_scope = scope
			_rebuild_page(tab_index("Clan")))
		scopes.add_child(chip)

	if board_scope.is_empty():
		body.add_child(_faction_standings())
	var rows := leaderboard.entries(board_scope)
	var mine := leaderboard.player_row(board_scope)
	var summary := "Your faction is %s (most cards in your deck)." % leaderboard.player_faction()
	if not mine.is_empty():
		summary = "You are #%d of %d. %s" % [int(mine["rank"]), rows.size(), summary]
	elif not board_scope.is_empty():
		summary = "You're not on this board. " + summary
	var summary_label := MenuTheme.wrapped(summary, MenuTheme.FONT_SMALL + 1, MenuTheme.GOLD_LIGHT)
	summary_label.name = "BoardSummary"
	body.add_child(summary_label)
	var list := VBoxContainer.new()
	list.name = "Leaderboard"
	list.add_theme_constant_override("separation", 6)
	body.add_child(list)
	for row in rows:
		if int(row["rank"]) <= BOARD_ROWS or bool(row["is_player"]):
			if int(row["rank"]) > BOARD_ROWS + 1 and bool(row["is_player"]):
				list.add_child(MenuTheme.label("  ⋯", MenuTheme.FONT_SMALL, MenuTheme.TEXT_DIM))
			list.add_child(_board_row(row))
	body.add_child(MenuTheme.wrapped("Sample data: there's no game server yet, so other players are generated. Your own trophies are real.", MenuTheme.FONT_SMALL, MenuTheme.TEXT_DIM))


func _faction_standings() -> Control:
	var totals := leaderboard.faction_totals()
	var panel := PanelContainer.new()
	panel.name = "FactionStandings"
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	box.add_child(MenuTheme.label("Faction standings · total trophies", MenuTheme.FONT_SMALL, MenuTheme.TEXT_DIM))
	var top := 1
	for faction in registry.factions:
		top = maxi(top, int(totals.get(faction, 0)))
	var ordered := Array(registry.factions)
	ordered.sort_custom(func(a: String, b: String) -> bool: return int(totals.get(a, 0)) > int(totals.get(b, 0)))
	for faction: String in ordered:
		var row := HBoxContainer.new()
		row.add_child(FactionEmblem.new(faction, 28))
		var name_label := MenuTheme.label(faction, MenuTheme.FONT_SMALL + 1, MenuTheme.faction_color(faction).lightened(0.3))
		name_label.custom_minimum_size.x = 170
		row.add_child(name_label)
		var bar := MenuTheme.bar(int(totals.get(faction, 0)), top, MenuTheme.faction_color(faction))
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(bar)
		var value := MenuTheme.label(MenuTheme.thousands(int(totals.get(faction, 0))), MenuTheme.FONT_SMALL, MenuTheme.TEXT)
		value.custom_minimum_size.x = 70
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(value)
		box.add_child(row)
	return panel


func _board_row(row: Dictionary) -> Control:
	var is_player := bool(row["is_player"])
	var rank := int(row["rank"])
	var panel := PanelContainer.new()
	panel.name = "PlayerRow" if is_player else "Row_%d" % rank
	var medal := [MenuTheme.TROPHY, Color(0.8, 0.82, 0.86), Color(0.8, 0.52, 0.3)]
	var border := MenuTheme.GOLD_LIGHT if is_player else (medal[rank - 1] as Color if rank <= 3 else MenuTheme.PANEL_LIGHT)
	var style := MenuTheme.panel_style(Color(0.26, 0.22, 0.1) if is_player else MenuTheme.PANEL, border, 2 if is_player or rank <= 3 else 1, 10)
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", style)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	panel.add_child(line)
	var rank_label := MenuTheme.label("#%d" % rank, MenuTheme.FONT_BODY, medal[rank - 1] as Color if rank <= 3 else MenuTheme.TEXT_DIM)
	rank_label.custom_minimum_size.x = 56
	line.add_child(rank_label)
	line.add_child(FactionEmblem.new(str(row["faction"]), 32))
	var who := VBoxContainer.new()
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.add_theme_constant_override("separation", 0)
	line.add_child(who)
	who.add_child(MenuTheme.label(str(row["name"]), MenuTheme.FONT_BODY, MenuTheme.GOLD_LIGHT if is_player else MenuTheme.TEXT))
	var clan := str(row["clan"])
	who.add_child(MenuTheme.label(clan if not clan.is_empty() else "No clan", 13, MenuTheme.TEXT_DIM))
	line.add_child(MenuIcon.new("trophy", MenuTheme.TROPHY, 20))
	var trophies := MenuTheme.label(MenuTheme.thousands(int(row["trophies"])), MenuTheme.FONT_BODY, MenuTheme.TROPHY)
	trophies.custom_minimum_size.x = 70
	trophies.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	line.add_child(trophies)
	return panel


# --- Quests tab ------------------------------------------------------------------

func _build_quests_tab(body: VBoxContainer) -> void:
	for period: String in [QuestBoard.DAILY, QuestBoard.WEEKLY]:
		var title := "Daily quests" if period == QuestBoard.DAILY else "Weekly quests"
		body.add_child(MenuTheme.heading(title))
		var reset_text := "Resets in %s" % (_time_until_midnight() if period == QuestBoard.DAILY else _time_until_monday())
		body.add_child(MenuTheme.label(reset_text, MenuTheme.FONT_SMALL, MenuTheme.TEXT_DIM))
		for quest in quests.quests(period):
			body.add_child(_quest_row(quest))


func _quest_row(quest: Dictionary) -> Control:
	var id := str(quest["id"])
	var panel := PanelContainer.new()
	panel.name = "Quest_" + id
	var claimed := quests.is_claimed(id)
	var complete := quests.is_complete(id)
	var border := MenuTheme.GOOD if complete and not claimed else MenuTheme.GOLD_DARK
	panel.add_theme_stylebox_override("panel", MenuTheme.panel_style(MenuTheme.PANEL, border, 2, 12))
	var row := HBoxContainer.new()
	panel.add_child(row)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", 6)
	row.add_child(text)
	text.add_child(MenuTheme.wrapped(str(quest["title"]), MenuTheme.FONT_BODY, MenuTheme.TEXT))
	var progress_row := HBoxContainer.new()
	text.add_child(progress_row)
	var bar := MenuTheme.bar(quests.progress(id), quests.goal(id), MenuTheme.GOOD if complete else MenuTheme.GOLD)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	progress_row.add_child(bar)
	progress_row.add_child(MenuTheme.label("%d / %d" % [quests.progress(id), quests.goal(id)], MenuTheme.FONT_SMALL + 1))
	var reward := PackedStringArray()
	if int(quest["gold"]) > 0:
		reward.append("%d gold" % int(quest["gold"]))
	if int(quest["gems"]) > 0:
		reward.append("%d gems" % int(quest["gems"]))
	text.add_child(MenuTheme.label("Reward: " + " + ".join(reward), MenuTheme.FONT_SMALL, MenuTheme.GOLD_LIGHT))
	var claim := Button.new()
	claim.name = "Claim"
	claim.text = "Claimed" if claimed else "Claim"
	claim.disabled = claimed or not complete
	claim.custom_minimum_size = Vector2(110, 56)
	claim.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	claim.pressed.connect(func() -> void:
		if quests.claim(id):
			toast("Quest reward claimed")
		_rebuild_page(current_tab))
	row.add_child(claim)
	return panel


# --- Events tab ------------------------------------------------------------------

func _build_events_tab(body: VBoxContainer) -> void:
	var hero := PanelContainer.new()
	hero.name = "FactionClash"
	hero.add_theme_stylebox_override("panel", MenuTheme.panel_style(MenuTheme.PANEL_LIGHT, MenuTheme.GOLD, 3, 18))
	body.add_child(hero)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	hero.add_child(box)
	var preview := MenuTheme.label("PREVIEW", MenuTheme.FONT_SMALL, MenuTheme.GEM)
	preview.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(preview)
	var title := MenuTheme.label("Weekend Faction Clash", MenuTheme.FONT_HUGE, MenuTheme.GOLD_LIGHT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var until := _time_until_saturday()
	var when := "Planned for Saturday and Sunday" if until == "now" else "Next clash opens in %s" % until
	var starts := MenuTheme.label(when, MenuTheme.FONT_BODY, MenuTheme.TEXT)
	starts.name = "Countdown"
	starts.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(starts)
	var emblems := GridContainer.new()
	emblems.columns = 4
	emblems.add_theme_constant_override("h_separation", 12)
	box.add_child(emblems)
	for faction in registry.factions:
		var column := VBoxContainer.new()
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.alignment = BoxContainer.ALIGNMENT_CENTER
		var center := CenterContainer.new()
		center.add_child(FactionEmblem.new(faction, 76))
		column.add_child(center)
		var name_label := MenuTheme.wrapped(faction, MenuTheme.FONT_SMALL, MenuTheme.faction_color(faction).lightened(0.3))
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(name_label)
		emblems.add_child(column)

	body.add_child(MenuTheme.heading("How it works"))
	for line: String in [
		"Pick one faction to fight for when the event opens on Saturday.",
		"Your deck must hold at least three cards from that faction.",
		"Every win adds Clash points to your faction. The top faction on Sunday night earns its fighters a bonus chest.",
		"Units from your faction get +10% damage during Clash battles.",
	]:
		var row := HBoxContainer.new()
		row.add_child(MenuIcon.new("bullet", MenuTheme.GOLD, 18))
		var text := MenuTheme.wrapped(line, MenuTheme.FONT_BODY, MenuTheme.TEXT)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text)
		body.add_child(row)
	body.add_child(MenuTheme.wrapped("This is a preview of a planned event; matchmaking and rewards are not live yet.", MenuTheme.FONT_SMALL, MenuTheme.TEXT_DIM))


# --- Inspector, settings and toasts --------------------------------------------
func inspect(card_id: String) -> UnitInspector:
	var inspector := UnitInspector.new()
	inspector.name = "UnitInspector"
	add_child(inspector)
	inspector.open(registry, card_id, profile.owns(card_id), profile.deck.has(card_id), profile)
	inspector.use_in_deck.connect(func(id: String) -> void:
		swap_card = id
		show_tab(tab_index("Deck")))
	inspector.upgraded.connect(func(id: String) -> void:
		toast("%s is now Lv %d" % [registry.get_card(id)["name"], profile.level(id)])
		_rebuild_page(current_tab))
	return inspector


func _toggle_settings(on: bool) -> void:
	if _settings != null:
		_settings.queue_free()
		_settings = null
	if not on:
		return
	var panel := PanelContainer.new()
	panel.name = "SettingsPanel"
	panel.add_theme_stylebox_override("panel", MenuTheme.panel_style(MenuTheme.PANEL_LIGHT, MenuTheme.GOLD, 2, 14))
	panel.position = Vector2(_column.global_position.x + _column.size.x - 336, 86)
	panel.custom_minimum_size.x = 320
	var box := VBoxContainer.new()
	panel.add_child(box)
	box.add_child(MenuTheme.label("Settings", MenuTheme.FONT_TITLE, MenuTheme.GOLD_LIGHT))
	var sound := CheckButton.new()
	sound.text = "Sound effects"
	sound.button_pressed = profile.sound_on
	sound.toggled.connect(func(value: bool) -> void:
		profile.sound_on = value
		AudioServer.set_bus_mute(0, not value)
		profile.changed.emit())
	box.add_child(sound)
	var motion := CheckButton.new()
	motion.text = "Reduce motion"
	motion.button_pressed = profile.reduce_motion
	motion.toggled.connect(func(value: bool) -> void:
		profile.reduce_motion = value
		profile.changed.emit())
	box.add_child(motion)
	add_child(panel)
	_settings = panel


func toast(text: String) -> void:
	_toast.text = text
	_toast.reset_size()
	_toast.position = Vector2((size.x - _toast.size.x) * 0.5, size.y - 190.0)
	var tween := create_tween()
	tween.tween_property(_toast, "modulate:a", 1.0, 0.15)
	tween.tween_interval(1.8)
	tween.tween_property(_toast, "modulate:a", 0.0, 0.3)

static func _thousands(value: int) -> String:
	return MenuTheme.thousands(value)


static func _countdown(seconds: int) -> String:
	var days := seconds / 86400
	var hours := (seconds % 86400) / 3600
	var minutes := (seconds % 3600) / 60
	if days > 0:
		return "%dd %dh" % [days, hours]
	return "%dh %dm" % [hours, minutes]


static func _now_local() -> Dictionary:
	return Time.get_datetime_dict_from_system()


static func _seconds_into_day(now: Dictionary) -> int:
	return int(now["hour"]) * 3600 + int(now["minute"]) * 60 + int(now["second"])


func _time_until_midnight() -> String:
	return _countdown(86400 - _seconds_into_day(_now_local()))


func _time_until_monday() -> String:
	var now := _now_local()
	var days := (8 - int(now["weekday"])) % 7  # weekday 0 = Sunday
	if days == 0:
		days = 7
	return _countdown((days - 1) * 86400 + 86400 - _seconds_into_day(now))


func _time_until_saturday() -> String:
	var now := _now_local()
	var weekday := int(now["weekday"])
	if weekday == 6 or weekday == 0:
		return "now"
	return _countdown((6 - weekday - 1) * 86400 + 86400 - _seconds_into_day(now))
