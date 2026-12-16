class_name MainMenu
extends Control
## The portrait (9:16) front end over an animated night sky (LobbyBackdrop):
## a top bar (player badge with level and XP, trophies, gold, gems, settings),
## five pages and an illustrated bottom navigation (MenuNavBar).
##   Home   - the lobby: the active squad in front of the Rift Portal in the
##            fortress courtyard (HomeCourtyard), stage progress, victory
##            rewards, quick links, the deck row and the PLAY button.
##   Units  - the collection and deck builder (filters, levels, upgrades).
##   Battle - the Trophy Battle mode card, the Faction Clash preview and the
##            Trophy Road.
##   Clan   - clan status and the leaderboards.
##   Shop   - daily offers, chests and gold.
## Quests and Settings open as dialogs. Tapping any card opens the
## UnitInspector. On wide screens the layout stays a centred phone column.

## The front end's display title (from Luke's menu brief). The project and
## repository keep the Riftwarden name.
const GAME_TITLE := "Aetheria"
const GAME_SUBTITLE := "Clash of Factions"
const TABS: Array[String] = ["Home", "Units", "Battle", "Clan", "Shop"]
const TAB_ICONS: Array[String] = ["home", "deck", "battle", "clan", "shop"]
## The menu's logical size. The battle scene uses the same portrait size.
const MENU_SCALE_SIZE := Vector2i(720, 1280)
const BATTLE_SCALE_SIZE := Vector2i(720, 1280)
const COLUMN_WIDTH := 720.0
const FILTERS: Array[String] = ["All", "Iron & Gear", "Verdant Wilds", "Abyssal Choir", "Sunforged"]
## Leaderboard rows shown before the list is cut (the player's row is always
## shown).
const BOARD_ROWS := 30
const ISSUES_URL := "https://github.com/nextgenlabsuk/Riftwarden/issues"

var registry: CardRegistry
var profile: PlayerProfile
var quests: QuestBoard
var shop: ShopCatalog
var road: TrophyRoad
var leaderboard: Leaderboard
var world: WorldData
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

var _backdrop: LobbyBackdrop
var _courtyard: HomeCourtyard
var _column: VBoxContainer
var _content: Control
var _pages: Array[Control] = []
var _nav: MenuNavBar
var _nav_buttons: Array[Button] = []
var _badge: PlayerBadge
var _trophy_label: Label
var _gold_label: Label
var _gems_label: Label
var _settings: MenuModal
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
	world = WorldData.load_default()
	quests = QuestBoard.new(profile)
	quests.refresh()
	shop = ShopCatalog.new(registry, profile)
	road = TrophyRoad.new(registry, profile)
	leaderboard = Leaderboard.new(registry, profile)
	profile.changed.connect(_on_profile_changed)
	apply_audio()
	if autosave:
		profile.save()  # keeps results from a battle that just ended
	_build()
	show_tab(tab_index("Home"), false)


func _exit_tree() -> void:
	if profile != null and profile.changed.is_connected(_on_profile_changed):
		profile.changed.disconnect(_on_profile_changed)


## Effects on/off and volume, and the music, from the profile.
func apply_audio() -> void:
	var bank := Sfx.service()
	if bank == null:
		return
	bank.muted = not profile.sound_on
	bank.set_sfx_volume(profile.sfx_volume)
	bank.set_music(profile.music_on, profile.music_volume)


# --- Layout ------------------------------------------------------------------

func _build() -> void:
	_backdrop = LobbyBackdrop.new(profile.reduce_motion)
	_backdrop.name = "Backdrop"
	add_child(_backdrop)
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
	# Home's courtyard sits behind the pages (Home's page lets taps through).
	_courtyard = HomeCourtyard.new(profile.reduce_motion)
	_courtyard.visible = false
	_courtyard.unit_pressed.connect(func(id: String) -> void: inspect(id))
	_courtyard.portal_pressed.connect(open_stage_select)
	_content.add_child(_courtyard)
	for i in TABS.size():
		# Each page: an optional sticky header, then a scrolling body.
		var page := VBoxContainer.new()
		page.name = TABS[i] + "Page"
		page.add_theme_constant_override("separation", 0)
		page.visible = false
		_content.add_child(page)
		_pages.append(page)
	_nav = MenuNavBar.new().setup(TABS, TAB_ICONS, profile.reduce_motion)
	_nav.tab_selected.connect(show_tab)
	_nav_buttons = _nav.buttons
	_column.add_child(_nav)

	_toast = MenuTheme.title("", MenuTheme.FONT_BODY, MenuTheme.TEXT)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_theme_constant_override("outline_size", 0)
	var toast_style := MenuTheme.ornate(MenuTheme.PANEL_LIGHT, MenuTheme.PANEL_DARK, MenuTheme.GOLD, 2.0, 14.0)
	toast_style.with_margins(18, 10)
	_toast.add_theme_stylebox_override("normal", toast_style)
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
	var style := MenuTheme.ornate(MenuTheme.SKY.lightened(0.1), MenuTheme.ROYAL, MenuTheme.GOLD, 2.0, 0.0)
	style.shine = 0.18
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 10 + _safe_top()
	style.content_margin_bottom = 10
	bar.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	bar.add_child(row)
	_badge = PlayerBadge.new().setup(profile)
	_badge.pressed.connect(func() -> void: open_settings())
	row.add_child(_badge)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	var wallet := VBoxContainer.new()
	wallet.add_theme_constant_override("separation", 4)
	row.add_child(wallet)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	top.alignment = BoxContainer.ALIGNMENT_END
	wallet.add_child(top)
	_trophy_label = _currency(top, "trophy", MenuTheme.TROPHY, "Trophies")
	_gold_label = _currency(top, "gold", MenuTheme.GOLD_LIGHT, "Gold")
	_gems_label = _currency(top, "gem", MenuTheme.GEM, "Gems")
	var settings := Button.new()
	settings.name = "SettingsButton"
	settings.tooltip_text = "Settings"
	settings.custom_minimum_size = Vector2(54, 54)
	MenuTheme.style_button(settings, MenuTheme.PANEL_LIGHT)
	var gear := MenuIcon.new("gear", MenuTheme.GOLD_LIGHT, 30)
	settings.add_child(gear)
	MenuTheme.center(gear)
	settings.pressed.connect(func() -> void: open_settings())
	row.add_child(settings)
	_refresh_currencies()
	return bar


func _currency(row: HBoxContainer, icon: String, color: Color, label_name: String) -> Label:
	var chip := PanelContainer.new()
	chip.name = label_name + "Chip"
	var style := MenuTheme.ornate(Color(MenuTheme.INK, 0.78), Color(MenuTheme.INK, 0.92), color.darkened(0.1), 1.5, 14.0)
	style.shine = 0.05
	style.shadow_size = 0.0
	style.content_margin_left = 6
	style.content_margin_right = 10
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	chip.add_theme_stylebox_override("panel", style)
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	chip.add_child(box)
	box.add_child(CurrencyIcon.new(icon, color, 24, profile.reduce_motion))
	var value := MenuTheme.label("0", MenuTheme.FONT_SMALL + 1, Color.WHITE)
	value.name = label_name
	value.custom_minimum_size.x = 38
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(value)
	row.add_child(chip)
	return value


## The top safe-area inset (notch) in menu units.
func _safe_top() -> int:
	if not OS.has_feature("mobile"):
		return 0
	var window := DisplayServer.window_get_size()
	var safe := DisplayServer.get_display_safe_area()
	return int(maxi(safe.position.y, 0) * float(MENU_SCALE_SIZE.y) / maxf(window.y, 1.0))


## Switches tab with a short slide-and-fade (skipped with reduce motion). The
## floating island shows on Home only; other pages keep the night sky.
func show_tab(index: int, animate: bool = true) -> void:
	var previous := current_tab
	current_tab = clampi(index, 0, TABS.size() - 1)
	_nav.select(current_tab, animate)
	_rebuild_page(current_tab)
	for i in _pages.size():
		_pages[i].visible = i == current_tab
	var page := _pages[current_tab]
	var on_home := TABS[current_tab] == "Home"
	_courtyard.visible = on_home
	var island := _backdrop.get_node_or_null("Island") as CanvasItem
	var veil := _backdrop.get_node("Veil") as CanvasItem
	var motion := animate and not profile.reduce_motion and previous != current_tab
	if motion:
		if island != null:
			create_tween().tween_property(island, "modulate:a", 1.0 if on_home else 0.25, 0.3)
		create_tween().tween_property(veil, "modulate:a", 0.0 if on_home else 1.0, 0.3)
	else:
		if island != null:
			island.modulate.a = 1.0 if on_home else 0.25
		veil.modulate.a = 0.0 if on_home else 1.0
	if motion:
		var direction := 1.0 if current_tab > previous else -1.0
		page.position.x = 70.0 * direction
		page.modulate.a = 0.0
		var tween := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.tween_property(page, "position:x", 0.0, 0.26)
		tween.tween_property(page, "modulate:a", 1.0, 0.2)
		_reveal_children(page)
	else:
		page.position.x = 0.0
		page.modulate.a = 1.0


## Panels on a freshly opened page rise into place one after another.
func _reveal_children(page: Control) -> void:
	var scroll := page.get_node_or_null("Scroll") as ScrollContainer
	if scroll == null or scroll.get_child_count() == 0:
		return
	var body := scroll.get_child(0).get_child(0) as Control
	if body == null:
		return
	var delay := 0.0
	for child in body.get_children():
		var item := child as Control
		if item == null or delay > 0.4:
			continue
		item.modulate.a = 0.0
		var tween := create_tween()
		tween.tween_interval(delay)
		tween.tween_property(item, "modulate:a", 1.0, 0.22)
		delay += 0.06


func _rebuild_page(index: int) -> void:
	var page := _pages[index]
	var old_scroll := page.get_node_or_null("Scroll") as ScrollContainer
	var scroll_position := old_scroll.scroll_vertical if old_scroll != null else 0
	for child in page.get_children():
		page.remove_child(child)
		child.queue_free()
	_chest_timers.clear()
	var tab_name := TABS[index]
	if tab_name == "Home":
		_build_home(page)
		return
	if tab_name == "Battle":
		page.add_child(_padded(_build_battle_header(), 14, 14, 12, 6))
	elif tab_name == "Units":
		page.add_child(_padded(_build_deck_header(), 14, 14, 12, 4))
	var scroll := ScrollContainer.new()
	scroll.name = "Scroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(scroll)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 16)
	scroll.add_child(_padded(body, 14, 14, 12, 16))
	match tab_name:
		"Battle":
			_build_battle_tab(body)
		"Units":
			_build_deck_tab(body)
		"Shop":
			_build_shop_tab(body)
		"Clan":
			_build_clan_tab(body)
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
	_trophy_label.text = MenuTheme.thousands(profile.trophies)
	_gold_label.text = _thousands(profile.gold)
	_gems_label.text = str(profile.gems)
	if _badge != null:
		_badge.refresh()


## An ornate card-like panel.
static func _panel(node_name: String, top: Color = MenuTheme.PANEL_LIGHT, border: Color = MenuTheme.GOLD_DARK, glow: Color = Color(0, 0, 0, 0)) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = node_name
	var style := MenuTheme.ornate(Color(top, 0.94), Color(MenuTheme.PANEL_DARK, 0.94), border, 2.0, 16.0)
	if glow.a > 0.0:
		style.with_glow(glow, 10.0)
	panel.add_theme_stylebox_override("panel", style)
	return panel

# --- Home: the lobby ---------------------------------------------------------------

func _build_home(page: VBoxContainer) -> void:
	# The courtyard behind shows the squad and the portal and takes their
	# taps, so the page's own containers let clicks through.
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_courtyard.set_deck(profile.deck)
	var body := VBoxContainer.new()
	body.name = "Lobby"
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	var padded := _padded(body, 14, 14, 10, 10)
	padded.mouse_filter = Control.MOUSE_FILTER_IGNORE
	padded.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(padded)
	body.add_child(_stage_banner())

	var middle := HBoxContainer.new()
	middle.name = "Stage"
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(middle)
	var left := VBoxContainer.new()
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_theme_constant_override("separation", 12)
	middle.add_child(left)
	var unclaimed := 0
	for period: String in [QuestBoard.DAILY, QuestBoard.WEEKLY]:
		for quest in quests.quests(period):
			if quests.is_complete(str(quest["id"])) and not quests.is_claimed(str(quest["id"])):
				unclaimed += 1
	left.add_child(_side_button("QuestsButton", "quests", "Quests", unclaimed, show_quests))
	left.add_child(_side_button("RoadButton", "road", "Road", road.claimable_count(), func() -> void: show_tab(tab_index("Battle"))))
	var gap := Control.new()
	gap.name = "SquadSpace"
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.custom_minimum_size.y = 380
	middle.add_child(gap)
	var right := VBoxContainer.new()
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right.add_theme_constant_override("separation", 12)
	middle.add_child(right)
	var now: float = clock.call()
	var ready_chests := 0
	for slot in profile.chests.size():
		if shop.chests.is_ready(slot, now):
			ready_chests += 1
	right.add_child(_side_button("ChestsButton", "chests", "Chests", ready_chests, func() -> void: show_tab(tab_index("Shop"))))
	right.add_child(_side_button("RanksButton", "ranks", "Ranks", 0, func() -> void: show_tab(tab_index("Clan"))))

	body.add_child(_rewards_preview())
	var strip := _deck_strip(Vector2(104, 124), false, true)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(strip)
	var play := KitButton.make("button_play", "PLAY", MenuTheme.TROPHY, MenuTheme.FONT_HUGE + 10, profile.reduce_motion)
	play.name = "PlayButton"
	play.custom_minimum_size = Vector2(0, 104)
	play.pressed.connect(launch_battle)
	body.add_child(play)
	var mode := MenuTheme.title("Trophy Battle  ·  %d Waves  ·  %s" % [_wave_count(), profile.arena_name()], MenuTheme.FONT_SMALL, Color.WHITE)
	mode.add_theme_constant_override("outline_size", 5)
	mode.add_theme_color_override("font_outline_color", Color(0.1, 0.08, 0.05, 0.9))
	mode.name = "ModeInfo"
	mode.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(mode)


## The Rift Portal opens stage selection: the Battle tab's stage road.
func open_stage_select() -> void:
	Sfx.rift_pulse()
	show_tab(tab_index("Battle"))


## "STAGE 1: SHATTERED CROSSING" on a carved stone plate, over a trophy bar
## to the next stage with a trophy marker at its end.
func _stage_banner() -> Control:
	var panel := PanelContainer.new()
	panel.name = "StageBanner"
	var stone := MenuTheme.ornate(Color("d9d2c3"), Color("a79f8f"), Color("6b6253"), 3.0, 12.0)
	stone.shine = 0.2
	stone.content_margin_left = 14
	stone.content_margin_right = 14
	stone.content_margin_top = 8
	stone.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", stone)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	var plate := PanelContainer.new()
	plate.name = "StagePlate"
	plate.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var carved := MenuTheme.ornate(Color("8f8676"), Color("5f584c"), Color("d9b25a"), 2.0, 6.0)
	carved.with_margins(22, 4)
	plate.add_theme_stylebox_override("panel", carved)
	box.add_child(plate)
	var arena := MenuTheme.title("STAGE %d: %s" % [profile.arena_index() + 1, profile.arena_name().to_upper()], MenuTheme.FONT_TITLE - 2, Color("ffe3a3"))
	arena.name = "ArenaName"
	arena.add_theme_color_override("font_outline_color", Color("2e2a24"))
	plate.add_child(arena)
	var at_top := profile.arena_index() >= PlayerProfile.ARENAS.size() - 1
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	box.add_child(row)
	var bar_box := Control.new()
	bar_box.custom_minimum_size.y = 24
	bar_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar_box)
	var trophy_bar := MenuTheme.bar(profile.arena_progress(), 1.0, MenuTheme.TROPHY)
	trophy_bar.name = "TrophyBar"
	trophy_bar.step = 0.001
	trophy_bar.value = profile.arena_progress()
	bar_box.add_child(trophy_bar)
	trophy_bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var next := MenuTheme.label("TOP STAGE REACHED" if at_top else "%s / %s TO THE NEXT STAGE" % [MenuTheme.thousands(profile.trophies), MenuTheme.thousands(profile.next_arena_trophies())], 13, Color.WHITE)
	next.name = "StageProgress"
	next.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	next.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	next.add_theme_constant_override("outline_size", 4)
	next.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	bar_box.add_child(next)
	next.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var marker := CurrencyIcon.new("trophy", MenuTheme.TROPHY, 34, profile.reduce_motion)
	marker.name = "NextStageMarker"
	row.add_child(marker)
	return panel


## A square lobby shortcut: a painted kit icon on a blue tile, its label
## underneath and a red count badge.
func _side_button(node_name: String, icon: String, text: String, badge: int, action: Callable) -> Button:
	var button := Button.new()
	button.name = node_name
	button.custom_minimum_size = Vector2(84, 88)
	button.tooltip_text = text
	MenuTheme.style_button(button, MenuTheme.ROYAL)
	for state: String in ["normal", "pressed", "hover"]:
		var style := button.get_theme_stylebox(state) as OrnateStyle
		if style != null:
			style.content_margin_top = 56
	button.text = text
	button.add_theme_font_size_override("font_size", 15)
	var glyph := CurrencyIcon.new(icon, MenuTheme.GOLD_LIGHT, 50, profile.reduce_motion)
	glyph.name = "Icon"
	button.add_child(glyph)
	glyph.position = Vector2(17, 4)
	if badge > 0:
		var dot := MenuTheme.label(str(badge), 13, Color.WHITE)
		dot.name = "Badge"
		dot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var style := MenuTheme.ornate(Color(0.95, 0.3, 0.3), Color(0.6, 0.08, 0.12), Color.WHITE, 1.5, 12.0)
		style.with_margins(6, 1)
		style.shadow_size = 2.0
		dot.add_theme_stylebox_override("normal", style)
		button.add_child(dot)
		dot.position = Vector2(60, -6)
	button.pressed.connect(action)
	return button


## What a win pays at the current stage, and the next Trophy Road reward.
func _rewards_preview() -> Control:
	var panel := _panel("RewardsPreview", MenuTheme.PANEL, MenuTheme.GOLD_DARK)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	box.add_child(MenuTheme.label("VICTORY REWARDS", MenuTheme.FONT_SMALL - 2, MenuTheme.HEADER))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	box.add_child(row)
	_reward_item(row, "trophy", MenuTheme.TROPHY, "+%d" % world.win_trophies())
	_reward_item(row, "gold", MenuTheme.GOLD_LIGHT, "+%d" % world.win_gold(profile.current_stage()))
	_reward_item(row, "chest", Color(0.8, 0.55, 0.3), "Bronze Chest" if profile.chests.size() < PlayerProfile.CHEST_SLOTS else "Slots full")
	_reward_item(row, "xp", MenuTheme.GEM, "+%d XP" % PlayerProfile.XP_WIN)
	var next := _next_road_reward()
	if not next.is_empty():
		var line := MenuTheme.label("Next on Trophy Road: %s at %d Trophies" % [road.reward_text(next["reward"]), int(next["trophies"])], 13, MenuTheme.TEXT_DIM)
		line.name = "NextRoadReward"
		line.clip_text = true
		box.add_child(line)
	return panel


func _reward_item(row: HBoxContainer, icon: String, color: Color, text: String) -> void:
	var item := HBoxContainer.new()
	item.add_theme_constant_override("separation", 4)
	item.add_child(MenuIcon.new(icon, color, 28))
	item.add_child(MenuTheme.label(text, MenuTheme.FONT_SMALL, color.darkened(0.5)))
	row.add_child(item)


## The first unclaimed Trophy Road milestone above the player's trophies.
func _next_road_reward() -> Dictionary:
	for node in road.nodes():
		if node.get("kind", "") == "reward" and int(node.get("trophies", 0)) > profile.trophies:
			return node
	return {}


func _wave_count() -> int:
	var count := int(world.waves.get("total", 0))
	return count if count > 0 else 30


## The daily and weekly quests in a dialog.
func show_quests() -> MenuModal:
	var modal := MenuModal.new().setup("Quests", 660.0, profile.reduce_motion)
	modal.name = "QuestsDialog"
	add_child(modal)
	_fill_quests(modal.body)
	modal.closed.connect(func() -> void:
		if TABS[current_tab] == "Home":
			_rebuild_page(current_tab))
	return modal


func _fill_quests(body: VBoxContainer) -> void:
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	for period: String in [QuestBoard.DAILY, QuestBoard.WEEKLY]:
		var title := "Daily quests" if period == QuestBoard.DAILY else "Weekly quests"
		body.add_child(MenuTheme.heading(title))
		var reset_text := "Resets in %s" % (_time_until_midnight() if period == QuestBoard.DAILY else _time_until_monday())
		var reset := MenuTheme.label(reset_text, MenuTheme.FONT_SMALL, MenuTheme.TEXT_DIM)
		reset.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		body.add_child(reset)
		for quest in quests.quests(period):
			body.add_child(_quest_row(quest, body))

# --- Battle: mode selection and the Trophy Road ----------------------------------

## The Trophy Battle mode card: stage art, description, what you face, what a
## win pays and the BATTLE button.
func _build_battle_header() -> Control:
	var panel := _panel("ArenaBanner", MenuTheme.PANEL_LIGHT, MenuTheme.GOLD, Color(MenuTheme.TROPHY, 0.35))
	panel.clip_contents = true
	var art := TextureRect.new()
	art.name = "ModeArt"
	if ResourceLoader.exists(LobbyBackdrop.ISLAND):
		art.texture = load(LobbyBackdrop.ISLAND) as Texture2D
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.modulate = Color(1, 1, 1, 0.22)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(art)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	var head := HBoxContainer.new()
	box.add_child(head)
	var titles := VBoxContainer.new()
	titles.add_theme_constant_override("separation", 0)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(titles)
	titles.add_child(MenuTheme.label("RANKED MODE", MenuTheme.FONT_SMALL - 2, MenuTheme.HEADER))
	titles.add_child(MenuTheme.title("Trophy Battle", MenuTheme.FONT_HUGE))
	var tally := HBoxContainer.new()
	tally.name = "TrophyTally"
	tally.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tally.add_child(CurrencyIcon.new("trophy", MenuTheme.TROPHY, 30, profile.reduce_motion))
	var count := MenuTheme.title(MenuTheme.thousands(profile.trophies), MenuTheme.FONT_TITLE + 4, MenuTheme.TROPHY)
	count.name = "TrophyCount"
	tally.add_child(count)
	head.add_child(tally)
	var stage := profile.current_stage()
	var stage_line := MenuTheme.title("Stage %d · %s" % [profile.arena_index() + 1, profile.arena_name()], MenuTheme.FONT_BODY, MenuTheme.TEXT)
	stage_line.name = "ArenaName"
	box.add_child(stage_line)
	var description := MenuTheme.wrapped(str(stage.get("description", "")), MenuTheme.FONT_SMALL - 1, MenuTheme.TEXT_DIM)
	box.add_child(description)
	var bosses := PackedStringArray()
	for wave: Variant in world.waves.get("boss_waves", []) as Array:
		bosses.append(str(int(wave)))
	var info := MenuTheme.wrapped("Solo defence · %d waves · bosses on waves %s · your 5-card deck" % [_wave_count(), " and ".join(bosses)], MenuTheme.FONT_SMALL - 1, MenuTheme.HEADER)
	info.name = "Matchmaking"
	box.add_child(info)
	var bar_box := Control.new()
	bar_box.custom_minimum_size.y = 18
	box.add_child(bar_box)
	var trophy_bar := MenuTheme.bar(profile.arena_progress(), 1.0, MenuTheme.TROPHY)
	trophy_bar.name = "TrophyBar"
	trophy_bar.step = 0.001
	trophy_bar.value = profile.arena_progress()
	bar_box.add_child(trophy_bar)
	trophy_bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var at_top := profile.arena_index() >= PlayerProfile.ARENAS.size() - 1
	var next := MenuTheme.label("Top stage reached" if at_top else "Next stage at %d" % profile.next_arena_trophies(), 12, Color.WHITE)
	next.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	next.add_theme_constant_override("outline_size", 3)
	next.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	bar_box.add_child(next)
	next.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var rewards := HBoxContainer.new()
	rewards.add_theme_constant_override("separation", 14)
	box.add_child(rewards)
	_reward_item(rewards, "trophy", MenuTheme.TROPHY, "Win +%d / Loss %d" % [world.win_trophies(), world.loss_trophies()])
	_reward_item(rewards, "gold", MenuTheme.GOLD_LIGHT, "+%d" % world.win_gold(stage))
	_reward_item(rewards, "chest", Color(0.8, 0.55, 0.3), "Chest")
	var claimable := road.claimable_count()
	if claimable > 0:
		var badge := MenuTheme.chip("%d reward%s to claim" % [claimable, "" if claimable == 1 else "s"], MenuTheme.GOOD)
		badge.name = "ClaimBadge"
		rewards.add_child(badge)
	var battle_button := GlowButton.new().setup("BATTLE", MenuTheme.TROPHY, MenuTheme.FONT_HUGE + 4, profile.reduce_motion)
	battle_button.name = "BattleButton"
	battle_button.custom_minimum_size.y = 84
	battle_button.pressed.connect(launch_battle)
	box.add_child(battle_button)
	return panel


func _build_battle_tab(body: VBoxContainer) -> void:
	body.add_child(_event_card())
	body.add_child(MenuTheme.heading("Trophy Road"))
	var view := TrophyRoadView.new().setup(road)
	view.claim_requested.connect(claim_milestone)
	view.card_pressed.connect(inspect)
	body.add_child(view)


## The Weekend Faction Clash event: a preview (no matchmaking yet).
func _event_card() -> Control:
	var panel := _panel("FactionClash", MenuTheme.VIOLET, MenuTheme.GEM, Color(MenuTheme.GEM, 0.25))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	var head := HBoxContainer.new()
	box.add_child(head)
	var titles := VBoxContainer.new()
	titles.add_theme_constant_override("separation", 0)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(titles)
	titles.add_child(MenuTheme.label("EVENT MODE", MenuTheme.FONT_SMALL - 2, MenuTheme.GEM))
	titles.add_child(MenuTheme.title("Weekend Faction Clash", MenuTheme.FONT_TITLE))
	var tag := MenuTheme.chip("Preview · not live yet", MenuTheme.GEM)
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(tag)
	var until := _time_until_saturday()
	var when := "Planned for Saturday and Sunday" if until == "now" else "Next clash opens in %s" % until
	var starts := MenuTheme.label(when, MenuTheme.FONT_SMALL, MenuTheme.TEXT)
	starts.name = "Countdown"
	box.add_child(starts)
	var emblems := HBoxContainer.new()
	emblems.alignment = BoxContainer.ALIGNMENT_CENTER
	emblems.add_theme_constant_override("separation", 22)
	box.add_child(emblems)
	for faction in registry.factions:
		emblems.add_child(FactionEmblem.new(faction, 54))
	for line: String in [
		"Fight for one faction; your deck needs 3+ of its cards.",
		"Wins add Clash points; the top faction earns a bonus chest.",
		"Your faction's units deal +10% damage in Clash battles.",
	]:
		var row := HBoxContainer.new()
		row.add_child(MenuIcon.new("bullet", MenuTheme.GEM, 14))
		var text := MenuTheme.wrapped(line, MenuTheme.FONT_SMALL - 1, MenuTheme.TEXT_DIM)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text)
		box.add_child(row)
	return panel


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


func _deck_strip(tile_size: Vector2, swap_targets: bool, compact: bool = false) -> Control:
	var row := HBoxContainer.new()
	row.name = "DeckStrip"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	for slot in profile.deck.size():
		var card_id := profile.deck[slot]
		var tile := _leveled_tile(card_id, tile_size)
		tile.tag = str(slot + 1)
		tile.compact = compact
		tile.highlighted = swap_targets and not swap_card.is_empty()
		if swap_targets:
			tile.pressed.connect(func(id: String) -> void: _on_deck_slot_pressed(slot, id))
		else:
			tile.pressed.connect(inspect)
		row.add_child(tile)
	return row


## Opens the card battle (2D ArenaMap) with the active deck. The arena writes
## trophies, gold, XP and quest progress back to the profile and returns here.
func launch_battle() -> void:
	get_window().content_scale_size = BATTLE_SCALE_SIZE
	if OS.has_feature("mobile"):
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_PORTRAIT)
	var arena := (load(CardArena2D.SCENE_PATH) as PackedScene).instantiate() as CardArena2D
	arena.profile = profile
	arena.deck = profile.deck
	var tree := get_tree()
	tree.root.add_child(arena)
	tree.current_scene = arena
	queue_free()

# --- Units: collection and deck builder ------------------------------------------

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
	var title := MenuTheme.label("ACTIVE DECK", MenuTheme.FONT_SMALL + 2, MenuTheme.HEADER)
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
			_rebuild_page(tab_index("Units")))
		title_row.add_child(cancel)
	deck_box.add_child(_deck_strip(Vector2(118, 158), true))
	if not swap_card.is_empty():
		var hint := MenuTheme.label("Swap mode · tap a slot for %s" % registry.get_card(swap_card)["name"], MenuTheme.FONT_SMALL + 1, MenuTheme.HEADER)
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
	var filters := HBoxContainer.new()
	filters.name = "Filters"
	filters.add_theme_constant_override("separation", 6)
	body.add_child(filters)
	for filter in FILTERS:
		var chip := Button.new()
		chip.name = "Filter_" + filter.replace(" ", "").replace("&", "")
		chip.toggle_mode = true
		chip.button_pressed = filter == deck_filter
		chip.tooltip_text = filter
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.custom_minimum_size.y = 64
		var color := MenuTheme.GOLD if filter == "All" else MenuTheme.faction_color(filter)
		var on := MenuTheme.button_ornate(color.darkened(0.25), false, MenuTheme.GOLD_LIGHT)
		on.with_glow(Color(color.lightened(0.3), 0.8), 8.0)
		chip.add_theme_stylebox_override("normal", MenuTheme.button_ornate(MenuTheme.PANEL_DARK, false, Color(color, 0.6)))
		chip.add_theme_stylebox_override("hover", MenuTheme.button_ornate(MenuTheme.PANEL, false, color))
		chip.add_theme_stylebox_override("pressed", on)
		chip.add_theme_stylebox_override("hover_pressed", on)
		MenuTheme.juice(chip)
		if filter == "All":
			chip.text = "ALL"
			chip.add_theme_font_size_override("font_size", MenuTheme.FONT_SMALL)
			chip.add_theme_color_override("font_color", Color.WHITE)
			chip.add_theme_color_override("font_pressed_color", Color.WHITE)
		else:
			var emblem := FactionEmblem.new(filter, 40)
			emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
			chip.add_child(emblem)
			MenuTheme.center(emblem)
			if filter != deck_filter:
				emblem.modulate = Color(1, 1, 1, 0.6)
		chip.pressed.connect(func() -> void:
			deck_filter = filter
			_rebuild_page(tab_index("Units")))
		filters.add_child(chip)

	# Faction or collection summary.
	var owned := 0
	for card_id in filtered_ids():
		if profile.owns(card_id):
			owned += 1
	var summary := HBoxContainer.new()
	summary.name = "CollectionSummary"
	body.add_child(summary)
	var title := MenuTheme.title(("All factions" if deck_filter == "All" else deck_filter).to_upper(), MenuTheme.FONT_BODY,
		MenuTheme.GOLD_LIGHT if deck_filter == "All" else MenuTheme.faction_color(deck_filter))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	summary.add_child(title)
	summary.add_child(MenuTheme.chip("Collected %d / %d" % [owned, filtered_ids().size()], MenuTheme.GOLD_LIGHT))

	var ready := 0
	for card_id in registry.all_ids():
		if CardProgression.can_upgrade(registry, profile, card_id):
			ready += 1
	var info := "Tap a unit to see its stats, abilities and upgrade."
	if ready > 0:
		info = "%d unit%s ready to upgrade. %s" % [ready, "" if ready == 1 else "s", info]
	var info_label := MenuTheme.wrapped(info, MenuTheme.FONT_SMALL, MenuTheme.GOOD if ready > 0 else MenuTheme.TEXT_DIM)
	info_label.name = "UpgradeInfo"
	body.add_child(info_label)

	var grid := GridContainer.new()
	grid.name = "CollectionGrid"
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 12)
	body.add_child(grid)
	if filtered_ids().is_empty():
		body.add_child(MenuTheme.label("No units match this filter.", MenuTheme.FONT_BODY, MenuTheme.TEXT_DIM))
	# Unlocked units first, then locked ones; each group by rarity.
	var ids := Array(filtered_ids())
	var order := ["Common", "Rare", "Epic", "Legendary"]
	ids.sort_custom(func(a: String, b: String) -> bool:
		if profile.owns(a) != profile.owns(b):
			return profile.owns(a)
		return order.find(str(registry.get_card(a)["rarity"])) < order.find(str(registry.get_card(b)["rarity"])))
	for card_id: String in ids:
		var tile := _leveled_tile(card_id, Vector2(158, 214))
		tile.locked = not profile.owns(card_id)
		if profile.deck.has(card_id):
			tile.tag = "In deck"
		tile.pressed.connect(_select_tile.bind(tile))
		grid.add_child(tile)


## A tapped tile pops, then the unit's details open.
func _select_tile(card_id: String, tile: CardTile) -> void:
	if not profile.reduce_motion and tile.is_inside_tree():
		tile.pivot_offset = tile.size * 0.5
		var tween := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(tile, "scale", Vector2(1.08, 1.08), 0.08)
		tween.tween_property(tile, "scale", Vector2.ONE, 0.18)
	inspect(card_id)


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
		var label := MenuTheme.label("%s · %s gold" % [pack["name"], MenuTheme.thousands(int(pack["gold"]))], MenuTheme.FONT_BODY, MenuTheme.HEADER)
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
		panel.add_theme_stylebox_override("panel", MenuTheme.panel_style(Color("ffe08a"), MenuTheme.GOLD, 3, 12))
		var box := VBoxContainer.new()
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		panel.add_child(box)
		var icon := CenterContainer.new()
		icon.add_child(MenuIcon.new("gold", MenuTheme.GOLD_LIGHT, 70))
		box.add_child(icon)
		var amount := MenuTheme.title(MenuTheme.thousands(int(deal["gold"])), MenuTheme.FONT_TITLE, MenuTheme.GOLD_LIGHT)
		amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(amount)
		var gold_word := MenuTheme.label("GOLD", MenuTheme.FONT_SMALL, MenuTheme.HEADER)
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
	panel.add_theme_stylebox_override("panel", MenuTheme.panel_style(color.lightened(0.5), color.darkened(0.1), 3, 14))
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 4)
	panel.add_child(box)
	var art := CenterContainer.new()
	art.add_child(ChestView.new(type, 100))
	box.add_child(art)
	var name_label := MenuTheme.title(str(chest["name"]), MenuTheme.FONT_BODY + 2, color.lightened(0.25))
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
	clan_text.add_child(MenuTheme.label("Clans", MenuTheme.FONT_TITLE, MenuTheme.HEADER))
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
	var summary_label := MenuTheme.wrapped(summary, MenuTheme.FONT_SMALL + 1, MenuTheme.HEADER)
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
		var name_label := MenuTheme.label(faction, MenuTheme.FONT_SMALL + 1, MenuTheme.faction_color(faction).darkened(0.35))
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
	var medal := [Color("d99a00"), Color("7d8794"), Color("b2642c")]
	var border := MenuTheme.GOLD_LIGHT if is_player else (medal[rank - 1] as Color if rank <= 3 else MenuTheme.PANEL_LIGHT)
	var style := MenuTheme.panel_style(Color("ffe9a8") if is_player else MenuTheme.PANEL, border, 3 if is_player or rank <= 3 else 2, 10)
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
	who.add_child(MenuTheme.label(str(row["name"]), MenuTheme.FONT_BODY, MenuTheme.HEADER if is_player else MenuTheme.TEXT))
	var clan := str(row["clan"])
	who.add_child(MenuTheme.label(clan if not clan.is_empty() else "No clan", 13, MenuTheme.TEXT_DIM))
	line.add_child(MenuIcon.new("trophy", MenuTheme.TROPHY, 20))
	var trophies := MenuTheme.label(MenuTheme.thousands(int(row["trophies"])), MenuTheme.FONT_BODY, MenuTheme.HEADER)
	trophies.custom_minimum_size.x = 70
	trophies.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	line.add_child(trophies)
	return panel


# --- Quests (dialog) -------------------------------------------------------------

func _quest_row(quest: Dictionary, list: VBoxContainer) -> Control:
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
	text.add_child(MenuTheme.label("Reward: " + " + ".join(reward), MenuTheme.FONT_SMALL, MenuTheme.HEADER))
	var claim := Button.new()
	claim.name = "Claim"
	claim.text = "Claimed" if claimed else "Claim"
	claim.disabled = claimed or not complete
	claim.custom_minimum_size = Vector2(110, 56)
	claim.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	claim.pressed.connect(func() -> void:
		if quests.claim(id):
			toast("Quest reward claimed")
		_fill_quests(list))
	row.add_child(claim)
	return panel


# --- Inspector, settings and toasts --------------------------------------------
func inspect(card_id: String) -> UnitInspector:
	var inspector := UnitInspector.new()
	inspector.name = "UnitInspector"
	add_child(inspector)
	inspector.open(registry, card_id, profile.owns(card_id), profile.deck.has(card_id), profile)
	inspector.use_in_deck.connect(func(id: String) -> void:
		swap_card = id
		show_tab(tab_index("Units")))
	inspector.upgraded.connect(func(id: String) -> void:
		toast("%s is now Lv %d" % [registry.get_card(id)["name"], profile.level(id)])
		_rebuild_page(current_tab))
	return inspector


## The Settings dialog: audio, graphics, accessibility, account and support.
func open_settings() -> MenuModal:
	if _settings != null and is_instance_valid(_settings):
		return _settings
	var modal := MenuModal.new().setup("Settings", 620.0, profile.reduce_motion)
	modal.name = "SettingsPanel"
	add_child(modal)
	_settings = modal
	var body := modal.body

	body.add_child(MenuTheme.heading("Audio"))
	var sound := _setting_toggle("SoundToggle", "sound", "Sound effects", profile.sound_on, func(value: bool) -> void:
		profile.sound_on = value
		apply_audio()
		profile.changed.emit())
	body.add_child(sound)
	var volume_row := HBoxContainer.new()
	volume_row.name = "VolumeRow"
	body.add_child(volume_row)
	var volume_label := MenuTheme.label("Effects volume", MenuTheme.FONT_SMALL + 1, MenuTheme.TEXT)
	volume_label.custom_minimum_size.x = 200
	volume_row.add_child(volume_label)
	var slider := HSlider.new()
	slider.name = "Volume"
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = profile.sfx_volume
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.custom_minimum_size.y = 32
	slider.value_changed.connect(func(value: float) -> void:
		profile.sfx_volume = value
		apply_audio())
	slider.drag_ended.connect(func(_changed: bool) -> void: profile.changed.emit())
	volume_row.add_child(slider)
	body.add_child(_setting_toggle("MusicToggle", "sound", "Music", profile.music_on, func(value: bool) -> void:
		profile.music_on = value
		apply_audio()
		profile.changed.emit()))
	var music_row := HBoxContainer.new()
	music_row.name = "MusicRow"
	body.add_child(music_row)
	var music_label := MenuTheme.label("Music volume", MenuTheme.FONT_SMALL + 1, MenuTheme.TEXT)
	music_label.custom_minimum_size.x = 200
	music_row.add_child(music_label)
	var music_slider := HSlider.new()
	music_slider.name = "MusicVolume"
	music_slider.min_value = 0.0
	music_slider.max_value = 1.0
	music_slider.step = 0.05
	music_slider.value = profile.music_volume
	music_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	music_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	music_slider.custom_minimum_size.y = 32
	music_slider.value_changed.connect(func(value: float) -> void:
		profile.music_volume = value
		apply_audio())
	music_slider.drag_ended.connect(func(_changed: bool) -> void: profile.changed.emit())
	music_row.add_child(music_slider)

	body.add_child(MenuTheme.heading("Graphics"))
	body.add_child(_setting_toggle("BatteryToggle", "eye", "Battery saver (lower battle resolution)", profile.battery_saver, func(value: bool) -> void:
		profile.battery_saver = value
		profile.changed.emit()))

	body.add_child(MenuTheme.heading("Accessibility"))
	body.add_child(_setting_toggle("MotionToggle", "events", "Reduce motion", profile.reduce_motion, func(value: bool) -> void:
		profile.reduce_motion = value
		profile.changed.emit()
		toast("Applies the next time the menu opens")))

	body.add_child(MenuTheme.heading("Account"))
	var name_row := HBoxContainer.new()
	body.add_child(name_row)
	name_row.add_child(MenuIcon.new("person", MenuTheme.GOLD_LIGHT, 26))
	var name_label := MenuTheme.label("Player name", MenuTheme.FONT_SMALL + 1)
	name_label.custom_minimum_size.x = 160
	name_row.add_child(name_label)
	var name_edit := LineEdit.new()
	name_edit.name = "NameEdit"
	name_edit.text = profile.player_name
	name_edit.max_length = 16
	name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var edit_style := MenuTheme.ornate(MenuTheme.PANEL_DARK, Color(0.02, 0.02, 0.06), MenuTheme.GOLD_DARK, 1.5, 10.0)
	edit_style.shine = 0.0
	edit_style.with_margins(12, 8)
	name_edit.add_theme_stylebox_override("normal", edit_style)
	name_edit.add_theme_stylebox_override("focus", edit_style)
	name_edit.text_submitted.connect(func(_text: String) -> void: set_player_name(name_edit.text))
	name_edit.focus_exited.connect(func() -> void: set_player_name(name_edit.text))
	name_row.add_child(name_edit)
	var info := profile.player_level()
	var stats := MenuTheme.wrapped("Level %d  ·  %d / %d XP  ·  %s trophies  ·  %d of %d units collected" % [
		int(info["level"]), int(info["into"]), int(info["needed"]), MenuTheme.thousands(profile.trophies),
		profile.owned_count(), registry.all_ids().size()], MenuTheme.FONT_SMALL, MenuTheme.TEXT)
	stats.name = "AccountStats"
	body.add_child(stats)
	body.add_child(MenuTheme.wrapped("Earn XP by playing battles (win +%d, loss +%d) and by upgrading units. Progress is saved on this device; there are no online accounts yet." % [PlayerProfile.XP_WIN, PlayerProfile.XP_LOSS], 13, MenuTheme.TEXT_DIM))

	body.add_child(MenuTheme.heading("Support"))
	var support := HBoxContainer.new()
	support.add_theme_constant_override("separation", 10)
	body.add_child(support)
	var report := Button.new()
	report.name = "ReportProblem"
	report.text = "Report a problem"
	report.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	MenuTheme.style_button(report, MenuTheme.ROYAL)
	report.pressed.connect(func() -> void: OS.shell_open(ISSUES_URL))
	support.add_child(report)
	if not OS.has_feature("web") and not OS.has_feature("mobile"):
		var quit := Button.new()
		quit.name = "QuitGame"
		quit.text = "Quit game"
		quit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		MenuTheme.style_button(quit, Color(0.55, 0.16, 0.2))
		quit.pressed.connect(func() -> void:
			if autosave:
				profile.save()
			get_tree().quit())
		support.add_child(quit)
	var version := MenuTheme.label("%s: %s  ·  version %s" % [GAME_TITLE, GAME_SUBTITLE, str(ProjectSettings.get_setting("application/config/version", "0.1.0"))], 12, MenuTheme.TEXT_DIM)
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(version)
	return modal


## Renames the player (1 to 16 characters; blank keeps the old name).
func set_player_name(value: String) -> void:
	var clean := value.strip_edges().left(16)
	if clean.is_empty() or clean == profile.player_name:
		return
	profile.player_name = clean
	profile.changed.emit()


func _setting_toggle(node_name: String, icon: String, text: String, value: bool, on_toggle: Callable) -> Control:
	var row := HBoxContainer.new()
	row.name = node_name
	row.add_child(MenuIcon.new(icon, MenuTheme.HEADER, 26))
	var toggle := CheckButton.new()
	toggle.name = "Toggle"
	toggle.text = text
	toggle.button_pressed = value
	toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	toggle.add_theme_font_size_override("font_size", MenuTheme.FONT_SMALL + 1)
	toggle.add_theme_color_override("font_color", MenuTheme.TEXT)
	for state in ["font_pressed_color", "font_hover_color", "font_hover_pressed_color", "font_focus_color"]:
		toggle.add_theme_color_override(state, MenuTheme.TEXT)
	toggle.add_theme_constant_override("outline_size", 0)
	for state in ["normal", "pressed", "hover", "hover_pressed", "focus"]:
		toggle.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	toggle.toggled.connect(on_toggle)
	row.add_child(toggle)
	return row


func toast(text: String) -> void:
	_toast.text = text
	_toast.reset_size()
	_toast.position = Vector2((size.x - _toast.size.x) * 0.5, size.y - 210.0)
	_toast.pivot_offset = _toast.size * 0.5
	_toast.scale = Vector2(0.85, 0.85)
	var tween := create_tween()
	tween.set_parallel()
	tween.tween_property(_toast, "modulate:a", 1.0, 0.15)
	tween.tween_property(_toast, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.chain().tween_interval(1.8)
	tween.chain().tween_property(_toast, "modulate:a", 0.0, 0.3)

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
