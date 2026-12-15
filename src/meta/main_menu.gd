class_name MainMenu
extends Control
## The portrait (9:16) front end: a persistent top bar (trophies, gold, gems,
## settings) and five tabs (Battle, Deck, Shop, Quests, Events). Tapping any
## card opens the UnitInspector. On wide screens the layout stays a centred
## phone-width column.

const TABS: Array[String] = ["Battle", "Deck", "Shop", "Quests", "Events"]
const TAB_ICONS: Array[String] = ["battle", "deck", "shop", "quests", "events"]
## The menu's logical size. The battle scene uses 1920×1080 landscape.
const MENU_SCALE_SIZE := Vector2i(720, 1280)
const BATTLE_SCALE_SIZE := Vector2i(1920, 1080)
const COLUMN_WIDTH := 720.0
const FILTERS: Array[String] = ["All", "Iron & Gear", "Verdant Wilds", "Abyssal Choir", "Sunforged"]

var registry: CardRegistry
var profile: PlayerProfile
var quests: QuestBoard
var shop: ShopCatalog
var current_tab: int = 0
var deck_filter: String = "All"
## Card waiting to be placed in a deck slot (swap mode), or "".
var swap_card: String = ""
## Save to disk when the profile changes. Off in tests and screenshots.
var autosave: bool = true

var _column: VBoxContainer
var _content: Control
var _pages: Array[Control] = []
var _nav_buttons: Array[Button] = []
var _trophy_label: Label
var _gold_label: Label
var _gems_label: Label
var _settings: Control
var _toast: Label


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
	if index == 1:
		page.add_child(_padded(_build_deck_header(), 16, 16, 16, 4))
	var scroll := ScrollContainer.new()
	scroll.name = "Scroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(scroll)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 16)
	scroll.add_child(_padded(body, 16, 16, 12, 16))
	match index:
		0:
			_build_battle_tab(body)
		1:
			_build_deck_tab(body)
		2:
			_build_shop_tab(body)
		3:
			_build_quests_tab(body)
		4:
			_build_events_tab(body)
	scroll.set_deferred("scroll_vertical", scroll_position)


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


# --- Battle tab ----------------------------------------------------------------

func _build_battle_tab(body: VBoxContainer) -> void:
	var banner := PanelContainer.new()
	banner.name = "ArenaBanner"
	banner.add_theme_stylebox_override("panel", MenuTheme.panel_style(MenuTheme.PANEL_LIGHT, MenuTheme.GOLD, 3, 18))
	body.add_child(banner)
	var banner_box := VBoxContainer.new()
	banner_box.alignment = BoxContainer.ALIGNMENT_CENTER
	banner.add_child(banner_box)
	var emblems := HBoxContainer.new()
	emblems.alignment = BoxContainer.ALIGNMENT_CENTER
	emblems.add_theme_constant_override("separation", 18)
	for faction in registry.factions:
		emblems.add_child(FactionEmblem.new(faction, 54))
	banner_box.add_child(emblems)
	var arena_number := MenuTheme.label("ARENA %d" % (profile.arena_index() + 1), MenuTheme.FONT_SMALL + 2, MenuTheme.GOLD)
	arena_number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_box.add_child(arena_number)
	var arena := MenuTheme.label(profile.arena_name(), MenuTheme.FONT_HUGE + 6, MenuTheme.GOLD_LIGHT)
	arena.name = "ArenaName"
	arena.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_box.add_child(arena)

	var progress_panel := PanelContainer.new()
	body.add_child(progress_panel)
	var progress_box := VBoxContainer.new()
	progress_panel.add_child(progress_box)
	var progress_row := HBoxContainer.new()
	progress_box.add_child(progress_row)
	progress_row.add_child(MenuIcon.new("trophy", MenuTheme.TROPHY, 22))
	var title := MenuTheme.label("Trophy road", MenuTheme.FONT_BODY, MenuTheme.TROPHY)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	progress_row.add_child(title)
	progress_row.add_child(MenuTheme.label("%d / %d" % [profile.trophies, profile.next_arena_trophies()], MenuTheme.FONT_BODY))
	var trophy_bar := MenuTheme.bar(profile.arena_progress(), 1.0, MenuTheme.TROPHY)
	trophy_bar.name = "TrophyBar"
	trophy_bar.step = 0.001
	trophy_bar.value = profile.arena_progress()
	trophy_bar.custom_minimum_size.y = 18
	progress_box.add_child(trophy_bar)

	var modes := HBoxContainer.new()
	modes.add_theme_constant_override("separation", 12)
	body.add_child(modes)
	for mode: String in ["PvP Duel", "Co-Op Mode"]:
		var column := VBoxContainer.new()
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		modes.add_child(column)
		var button := Button.new()
		button.name = mode.replace(" ", "").replace("-", "")
		button.text = mode
		button.disabled = true
		button.custom_minimum_size.y = 84
		button.add_theme_font_size_override("font_size", MenuTheme.FONT_TITLE)
		column.add_child(button)
		var soon := MenuTheme.label("Coming soon", MenuTheme.FONT_SMALL, MenuTheme.TEXT_DIM)
		soon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(soon)
	var battle_button := Button.new()
	battle_button.name = "BattleButton"
	battle_button.text = "Battle"
	battle_button.custom_minimum_size.y = 76
	battle_button.add_theme_font_size_override("font_size", MenuTheme.FONT_TITLE + 4)
	battle_button.add_theme_stylebox_override("normal", MenuTheme.button_style(MenuTheme.GOLD_DARK, MenuTheme.GOLD_LIGHT))
	battle_button.pressed.connect(launch_battle)
	body.add_child(battle_button)
	var battle_hint := MenuTheme.label("Solo waves with your deck on the 5×3 arena", MenuTheme.FONT_SMALL, MenuTheme.TEXT_DIM)
	battle_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(battle_hint)

	body.add_child(MenuTheme.heading("Active deck"))
	body.add_child(_deck_strip(Vector2(124, 166), false))


func _deck_strip(tile_size: Vector2, swap_targets: bool) -> Control:
	var row := HBoxContainer.new()
	row.name = "DeckStrip"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	for slot in profile.deck.size():
		var card_id := profile.deck[slot]
		var tile := CardTile.new().setup(registry.get_card(card_id), tile_size)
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

## The sticky active-deck bar at the top of the Deck tab.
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
	if not swap_card.is_empty():
		var cancel := Button.new()
		cancel.name = "CancelSwap"
		cancel.text = "Cancel swap"
		cancel.pressed.connect(func() -> void:
			swap_card = ""
			_rebuild_page(1))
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
			_rebuild_page(1))
		filters.add_child(chip)

	var grid := GridContainer.new()
	grid.name = "CollectionGrid"
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	body.add_child(grid)
	if filtered_ids().is_empty():
		body.add_child(MenuTheme.label("No cards match this filter.", MenuTheme.FONT_BODY, MenuTheme.TEXT_DIM))
	for card_id in filtered_ids():
		var tile := CardTile.new().setup(registry.get_card(card_id), Vector2(158, 210))
		tile.locked = not profile.owns(card_id)
		if profile.deck.has(card_id):
			tile.tag = "In deck"
		elif profile.copies(card_id) > 1:
			tile.tag = "×%d" % profile.copies(card_id)
		tile.pressed.connect(inspect)
		grid.add_child(tile)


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
	body.add_child(MenuTheme.heading("Daily card deals"))
	var reset := MenuTheme.label("New deals in %s" % _time_until_midnight(), MenuTheme.FONT_SMALL, MenuTheme.TEXT_DIM)
	body.add_child(reset)
	var deals := HBoxContainer.new()
	deals.name = "Deals"
	deals.add_theme_constant_override("separation", 10)
	body.add_child(deals)
	for deal in shop.daily_deals():
		var column := VBoxContainer.new()
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		deals.add_child(column)
		var tile := CardTile.new().setup(registry.get_card(str(deal["card_id"])), Vector2(158, 210))
		tile.pressed.connect(inspect)
		column.add_child(tile)
		var buy := Button.new()
		buy.text = "Bought" if bool(deal["bought"]) else "%s gold" % _thousands(int(deal["price"]))
		buy.disabled = bool(deal["bought"]) or profile.gold < int(deal["price"])
		buy.pressed.connect(func() -> void:
			if shop.buy_deal(deal):
				toast("Bought %s" % registry.get_card(str(deal["card_id"]))["name"])
			_rebuild_page(2))
		column.add_child(buy)

	body.add_child(MenuTheme.heading("Faction chests"))
	var chests := GridContainer.new()
	chests.name = "Chests"
	chests.columns = 2
	chests.add_theme_constant_override("h_separation", 12)
	chests.add_theme_constant_override("v_separation", 12)
	body.add_child(chests)
	for chest in ShopCatalog.CHESTS:
		var faction := str(chest["faction"])
		var color := MenuTheme.faction_color(faction)
		var panel := PanelContainer.new()
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.add_theme_stylebox_override("panel", MenuTheme.panel_style(color.darkened(0.72), color.darkened(0.1), 2, 14))
		chests.add_child(panel)
		var box := VBoxContainer.new()
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		panel.add_child(box)
		var icon_row := CenterContainer.new()
		icon_row.add_child(FactionEmblem.new(faction, 72))
		box.add_child(icon_row)
		var name_label := MenuTheme.label(str(chest["name"]), MenuTheme.FONT_TITLE, color.lightened(0.35))
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(name_label)
		var contents := MenuTheme.label("%d %s cards" % [int(chest["cards"]), faction], MenuTheme.FONT_SMALL, MenuTheme.TEXT_DIM)
		contents.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(contents)
		var open := Button.new()
		open.text = "%d gems" % int(chest["gems"])
		open.disabled = profile.gems < int(chest["gems"])
		open.pressed.connect(func() -> void:
			var won := shop.open_chest(str(chest["id"]))
			if not won.is_empty():
				var names := PackedStringArray()
				for card_id in won:
					names.append(str(registry.get_card(card_id)["name"]))
				toast("%s: %s" % [chest["name"], ", ".join(names)])
			_rebuild_page(2))
		box.add_child(open)
	var odds := PackedStringArray()
	for rarity: Variant in ShopCatalog.CHEST_ODDS.keys():
		odds.append("%s %d%%" % [rarity, int(ShopCatalog.CHEST_ODDS[rarity])])
	body.add_child(MenuTheme.wrapped("Card odds per slot: " + " · ".join(odds), MenuTheme.FONT_SMALL, MenuTheme.TEXT_DIM))

	body.add_child(MenuTheme.heading("Gold exchange"))
	for pack in ShopCatalog.PACKS:
		var row := PanelContainer.new()
		body.add_child(row)
		var line := HBoxContainer.new()
		row.add_child(line)
		var label := MenuTheme.label("%s · %s gold" % [pack["name"], _thousands(int(pack["gold"]))], MenuTheme.FONT_BODY, MenuTheme.GOLD_LIGHT)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(label)
		var buy := Button.new()
		buy.text = "%d gems" % int(pack["gems"])
		buy.custom_minimum_size.x = 120
		buy.disabled = profile.gems < int(pack["gems"])
		buy.pressed.connect(func() -> void:
			if shop.buy_pack(str(pack["id"])):
				toast("+%s gold" % _thousands(int(pack["gold"])))
			_rebuild_page(2))
		line.add_child(buy)
	body.add_child(MenuTheme.wrapped("Everything here uses in-game currency. There are no real-money purchases.", MenuTheme.FONT_SMALL, MenuTheme.TEXT_DIM))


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
		_rebuild_page(3))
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
	inspector.open(registry, card_id, profile.owns(card_id), profile.deck.has(card_id))
	inspector.use_in_deck.connect(func(id: String) -> void:
		swap_card = id
		show_tab(1))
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
	var text := str(absi(value))
	var out := ""
	while text.length() > 3:
		out = "," + text.right(3) + out
		text = text.left(text.length() - 3)
	return ("-" if value < 0 else "") + text + out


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
