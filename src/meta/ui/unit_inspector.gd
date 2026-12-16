class_name UnitInspector
extends Control
## Full-screen modal with a unit's details: the 3D character portrait, faction,
## role tags, lore, card level with the upgrade cost and button, a Rank 1–7
## slider and table of stats at the card's level, the ability and the merge
## bonus.

signal closed
signal use_in_deck(card_id: String)
signal upgraded(card_id: String)

const TRIGGER_NAMES: Dictionary = {
	"on_interval": "Every few seconds", "on_attack_count": "Every Nth attack", "on_hit": "On hit",
	"on_cooldown": "On cooldown", "on_stack_full": "At full stacks", "on_target_mark": "Marks a target",
	"on_merge": "When merged", "on_board_event": "Board event", "continuous_channel": "Channelled",
	"passive_aura_and_interval": "Aura + timer",
}

var registry: CardRegistry
var profile: PlayerProfile
var card: Dictionary = {}
var rank: int = 1
var can_use: bool = false
var owned: bool = false
var in_deck: bool = false

var _rank_label: Label
var _slider: HSlider
var _stats_grid: GridContainer
var _rank_table: GridContainer
var _bonus_state: Label
var _panel: PanelContainer
var _box: VBoxContainer
var _portrait: UnitPortrait


func open(card_registry: CardRegistry, card_id: String, is_owned: bool, is_in_deck: bool, player: PlayerProfile = null) -> void:
	registry = card_registry
	profile = player
	card = registry.get_card(card_id)
	owned = is_owned
	in_deck = is_in_deck
	can_use = owned and not in_deck
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_frame()
	_build_content()
	_panel.pivot_offset = _panel.size * 0.5
	_panel.scale = Vector2(0.92, 0.92)
	modulate.a = 0.0
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "modulate:a", 1.0, 0.18)
	tween.tween_property(_panel, "scale", Vector2.ONE, 0.22)


## The card's collection level (1 when there is no profile or it's locked).
func card_level() -> int:
	return maxi(profile.level(str(card["id"])) if profile != null else 1, 1)


func set_rank(value: int) -> void:
	rank = clampi(value, CardStats.MIN_RANK, CardStats.MAX_RANK)
	if _slider != null and int(_slider.value) != rank:
		_slider.set_value_no_signal(rank)
	_rank_label.text = "Rank %d" % rank
	if _portrait != null:
		_portrait.set_rank(rank)
	var level := card_level()
	var stats := CardStats.from_card(card, rank, 1, level)
	var base := CardStats.from_card(card, 1, 1, level)
	for child in _stats_grid.get_children():
		_stats_grid.remove_child(child)
		child.queue_free()
	_stat("Damage", "%s" % CardText.number(snappedf(stats.attack_damage, 0.1)), stats.attack_damage / base.attack_damage)
	_stat("Attack speed", "%s/s" % CardText.number(snappedf(stats.attack_speed, 0.01)), stats.attack_speed / base.attack_speed)
	_stat("Damage per second", "%s" % CardText.number(snappedf(stats.expected_dps(), 0.1)), stats.expected_dps() / base.expected_dps())
	_stat("Crit", "%d%% · x%s" % [roundi(stats.crit_chance * 100.0), CardText.number(stats.crit_damage)], 1.0)
	_stat("Targets", stats.target_priority.capitalize(), 1.0)
	_fill_rank_table(level)
	_bonus_state.text = "ACTIVE AT THIS RANK" if rank >= 2 else "UNLOCKS AT RANK 2 (MERGE)"
	_bonus_state.add_theme_color_override("font_color", MenuTheme.GOOD if rank >= 2 else MenuTheme.TEXT_DIM)


## Levels the card up (gold + copies) and refreshes the modal.
func upgrade() -> bool:
	if profile == null or not CardProgression.upgrade(registry, profile, str(card["id"])):
		return false
	var keep_rank := rank
	_build_content()
	set_rank(keep_rank)
	upgraded.emit(str(card["id"]))
	return true


func close() -> void:
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.12)
	tween.tween_callback(func() -> void:
		closed.emit()
		queue_free())


func _gui_input(event: InputEvent) -> void:
	# A tap on the dimmed backdrop closes the modal.
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		if not _panel.get_global_rect().has_point((event as InputEventMouseButton).global_position):
			close()


func _build_frame() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.02, 0.72)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(680, 0)
	var rarity := str(card.get("rarity", ""))
	var panel_style := MenuTheme.ornate(MenuTheme.PANEL_LIGHT, MenuTheme.PANEL_DARK, MenuTheme.GOLD, 3.0, 22.0)
	panel_style.with_glow(Color(MenuTheme.rarity_color(rarity), 0.55), 16.0)
	panel_style.with_margins(16, 16)
	_panel.add_theme_stylebox_override("panel", panel_style)
	center.add_child(_panel)
	var scroll := ScrollContainer.new()
	scroll.name = "Scroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(648, 0)
	_panel.add_child(scroll)
	_box = VBoxContainer.new()
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.add_theme_constant_override("separation", 12)
	scroll.add_child(_box)
	# Fit the scroll to the content, capped by the screen height.
	_box.resized.connect(func() -> void:
		scroll.custom_minimum_size.y = minf(_box.size.y, get_viewport_rect().size.y - 80.0))


func _build_content() -> void:
	for child in _box.get_children():
		_box.remove_child(child)
		child.queue_free()
	var box := _box
	var card_id := str(card["id"])
	var rarity := str(card.get("rarity", ""))
	var faction := str(card.get("faction", ""))

	# Header: portrait and identity.
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 16)
	box.add_child(header)
	var frame := PanelContainer.new()
	frame.name = "PortraitFrame"
	var faction_tint := MenuTheme.faction_color(faction)
	var frame_style := MenuTheme.ornate(faction_tint.darkened(0.35), MenuTheme.PANEL_DARK, MenuTheme.rarity_color(rarity), 4.0, 18.0)
	frame_style.with_glow(Color(MenuTheme.rarity_color(rarity), 0.8), 12.0)
	frame_style.set_content_margin_all(5)
	frame.add_theme_stylebox_override("panel", frame_style)
	header.add_child(frame)
	_portrait = UnitPortrait.new().setup(registry, card, Vector2(262, 330))
	_portrait.name = "Portrait"
	_portrait.spin = profile == null or not profile.reduce_motion
	frame.add_child(_portrait)

	var identity := VBoxContainer.new()
	identity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	identity.add_theme_constant_override("separation", 8)
	header.add_child(identity)
	var close_row := HBoxContainer.new()
	identity.add_child(close_row)
	close_row.add_child(FactionEmblem.new(faction, 40))
	var faction_label := MenuTheme.label(faction, MenuTheme.FONT_SMALL + 2, MenuTheme.faction_color(faction).lightened(0.3))
	faction_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	close_row.add_child(faction_label)
	var close_button := Button.new()
	close_button.name = "Close"
	MenuTheme.style_button(close_button, Color(0.55, 0.16, 0.2))
	var cross := MenuIcon.new("close", MenuTheme.GOLD_LIGHT, 22)
	close_button.add_child(cross)
	MenuTheme.center(cross)
	close_button.custom_minimum_size = Vector2(48, 44)
	close_button.pressed.connect(close)
	close_row.add_child(close_button)
	var rarity_line := MenuTheme.title(rarity.to_upper(), MenuTheme.FONT_SMALL, MenuTheme.rarity_color(rarity).lightened(0.25))
	rarity_line.name = "Rarity"
	identity.add_child(rarity_line)
	var title := MenuTheme.title(str(card.get("name", "")), MenuTheme.FONT_HUGE, MenuTheme.GOLD_LIGHT)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.custom_minimum_size.x = 100
	title.name = "CardName"
	identity.add_child(title)
	var tags := HFlowContainer.new()
	tags.name = "RoleTags"
	tags.add_theme_constant_override("h_separation", 6)
	tags.add_theme_constant_override("v_separation", 6)
	identity.add_child(tags)
	tags.add_child(MenuTheme.chip(rarity, MenuTheme.rarity_color(rarity)))
	tags.add_child(MenuTheme.chip(str(card.get("role", "")), MenuTheme.GOLD))
	for sub_role: Variant in card.get("sub_roles", []) as Array:
		tags.add_child(MenuTheme.chip(str(sub_role), MenuTheme.TEXT_DIM))
	if owned and profile != null:
		identity.add_child(_level_summary(card_id, rarity))
	if owned and not in_deck:
		var use := Button.new()
		use.name = "UseInDeck"
		use.text = "Use in deck"
		MenuTheme.style_button(use, MenuTheme.ROYAL)
		use.pressed.connect(func() -> void:
			use_in_deck.emit(card_id)
			close())
		identity.add_child(use)
	elif in_deck:
		identity.add_child(MenuTheme.label("In your deck", MenuTheme.FONT_SMALL, MenuTheme.GOOD))
	else:
		var chest_name := ChestSystem.chest_name(ChestSystem.faction_type(faction))
		var locked := MenuTheme.wrapped("Locked · find it in the %s, the Gold Chest or on the Trophy Road" % chest_name, MenuTheme.FONT_SMALL, MenuTheme.TEXT_DIM)
		locked.name = "LockedHint"
		identity.add_child(locked)

	var lore := CardText.lore(card_id)
	if not lore.is_empty():
		var lore_label := MenuTheme.wrapped(lore, MenuTheme.FONT_BODY - 1, Color(0.85, 0.82, 0.72))
		lore_label.name = "Lore"
		box.add_child(lore_label)

	if owned and profile != null:
		box.add_child(MenuTheme.heading("Card level"))
		box.add_child(_upgrade_panel(card_id, rarity))

	# Rank slider, stat preview and the all-ranks table.
	box.add_child(MenuTheme.heading("Stats by merge rank · Lv %d" % card_level()))
	var rank_row := HBoxContainer.new()
	box.add_child(rank_row)
	_rank_label = MenuTheme.label("Rank 1", MenuTheme.FONT_TITLE, MenuTheme.GOLD_LIGHT)
	_rank_label.custom_minimum_size.x = 120
	rank_row.add_child(_rank_label)
	_slider = HSlider.new()
	_slider.name = "RankSlider"
	_slider.min_value = CardStats.MIN_RANK
	_slider.max_value = CardStats.MAX_RANK
	_slider.step = 1
	_slider.tick_count = CardStats.MAX_RANK
	_slider.ticks_on_borders = true
	_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_slider.custom_minimum_size.y = 36
	_slider.value_changed.connect(func(value: float) -> void: set_rank(int(value)))
	rank_row.add_child(_slider)
	_stats_grid = GridContainer.new()
	_stats_grid.columns = 3
	_stats_grid.add_theme_constant_override("h_separation", 18)
	_stats_grid.add_theme_constant_override("v_separation", 6)
	box.add_child(_stats_grid)
	var table_panel := PanelContainer.new()
	table_panel.add_theme_stylebox_override("panel", MenuTheme.panel_style(MenuTheme.PANEL_DARK, MenuTheme.GOLD_DARK, 1, 10))
	box.add_child(table_panel)
	_rank_table = GridContainer.new()
	_rank_table.name = "RankTable"
	_rank_table.columns = 4
	_rank_table.add_theme_constant_override("h_separation", 12)
	_rank_table.add_theme_constant_override("v_separation", 4)
	table_panel.add_child(_rank_table)

	# Ability.
	var ability: Dictionary = card.get("ability", {})
	box.add_child(MenuTheme.heading("Ability"))
	var ability_row := HBoxContainer.new()
	box.add_child(ability_row)
	var ability_name := MenuTheme.label(str(ability.get("name", "")), MenuTheme.FONT_TITLE, MenuTheme.TEXT)
	ability_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ability_row.add_child(ability_name)
	ability_row.add_child(MenuTheme.chip(str(TRIGGER_NAMES.get(str(ability.get("trigger", "")), "")), MenuTheme.GEM))
	box.add_child(MenuTheme.wrapped(CardText.ability_text(card), MenuTheme.FONT_BODY, MenuTheme.TEXT))

	# Merge bonus.
	box.add_child(MenuTheme.heading("Merge bonus"))
	_bonus_state = MenuTheme.label("", MenuTheme.FONT_SMALL)
	box.add_child(_bonus_state)
	box.add_child(MenuTheme.wrapped(CardText.merge_bonus_text(card), MenuTheme.FONT_BODY, MenuTheme.TEXT))
	box.add_child(MenuTheme.wrapped("Merge two identical units of the same rank to make a random deck unit one rank higher. Units made by merging have their merge bonus.", MenuTheme.FONT_SMALL, MenuTheme.TEXT_DIM))
	set_rank(rank)


## "Lv 3" and the copies bar ("Cards: 12/20 to upgrade").
func _level_summary(card_id: String, rarity: String) -> Control:
	var level := profile.level(card_id)
	var needed := CardProgression.cards_needed(rarity, level)
	var box := VBoxContainer.new()
	box.name = "LevelSummary"
	box.add_theme_constant_override("separation", 4)
	var row := HBoxContainer.new()
	box.add_child(row)
	var level_label := MenuTheme.label("Lv %d" % level, MenuTheme.FONT_TITLE, MenuTheme.GOLD_LIGHT)
	level_label.name = "Level"
	row.add_child(level_label)
	var copies_text := "Max level" if needed <= 0 else "Cards: %d/%d to upgrade" % [profile.copies(card_id), needed]
	var copies_label := MenuTheme.label(copies_text, MenuTheme.FONT_SMALL + 1, MenuTheme.TEXT_DIM)
	copies_label.name = "Copies"
	copies_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(copies_label)
	var ready := CardProgression.can_upgrade(registry, profile, card_id)
	var bar := MenuTheme.bar(profile.copies(card_id) if needed > 0 else 1, maxi(needed, 1), MenuTheme.GOOD if ready else MenuTheme.GOLD)
	box.add_child(bar)
	return box


func _upgrade_panel(card_id: String, rarity: String) -> Control:
	var level := profile.level(card_id)
	var panel := PanelContainer.new()
	panel.name = "UpgradePanel"
	panel.add_theme_stylebox_override("panel", MenuTheme.panel_style(MenuTheme.PANEL_LIGHT, MenuTheme.GOLD_DARK, 2, 12))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	panel.add_child(row)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", 4)
	row.add_child(text)
	if CardProgression.is_max(level):
		text.add_child(MenuTheme.label("Lv %d · maximum level" % level, MenuTheme.FONT_BODY, MenuTheme.GOLD_LIGHT))
		text.add_child(MenuTheme.wrapped("+%d%% damage and +%d%% attack speed from levels" % [
			roundi((CardStats.level_damage_multiplier(level) - 1.0) * 100.0), roundi((CardStats.level_speed_multiplier(level) - 1.0) * 100.0)],
			MenuTheme.FONT_SMALL, MenuTheme.TEXT_DIM))
		return panel
	var cards := CardProgression.cards_needed(rarity, level)
	var gold := CardProgression.gold_needed(rarity, level)
	text.add_child(MenuTheme.label("Lv %d  →  Lv %d" % [level, level + 1], MenuTheme.FONT_BODY + 2, MenuTheme.GOLD_LIGHT))
	var cost := MenuTheme.label("Cost: %d cards + %s gold" % [cards, MenuTheme.thousands(gold)], MenuTheme.FONT_SMALL + 1, MenuTheme.TEXT)
	cost.name = "UpgradeCost"
	text.add_child(cost)
	text.add_child(MenuTheme.label("+%d%% damage · +%d%% attack speed per level" % [
		roundi(CardStats.CARD_LEVEL_DAMAGE_BONUS * 100.0), roundi(CardStats.CARD_LEVEL_SPEED_BONUS * 100.0)],
		MenuTheme.FONT_SMALL, MenuTheme.GOOD))
	var block := CardProgression.upgrade_block(registry, profile, card_id)
	var button := Button.new()
	button.name = "Upgrade"
	button.text = "Upgrade" if block.is_empty() else block
	button.disabled = not block.is_empty()
	button.custom_minimum_size = Vector2(170, 64)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if block.is_empty():
		var go := GlowButton.new()
		button.free()
		button = go.setup("Upgrade", Color(0.24, 0.62, 0.3), MenuTheme.FONT_TITLE, profile != null and profile.reduce_motion)
		button.name = "Upgrade"
		button.custom_minimum_size = Vector2(170, 64)
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(upgrade)
	row.add_child(button)
	return panel


func _fill_rank_table(level: int) -> void:
	for child in _rank_table.get_children():
		_rank_table.remove_child(child)
		child.queue_free()
	for title: String in ["Rank", "Damage", "Speed", "DPS"]:
		var head := MenuTheme.label(title, MenuTheme.FONT_SMALL, MenuTheme.GOLD)
		head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_rank_table.add_child(head)
	for r in range(CardStats.MIN_RANK, CardStats.MAX_RANK + 1):
		var stats := CardStats.from_card(card, r, 1, level)
		var color := MenuTheme.GOLD_LIGHT if r == rank else MenuTheme.TEXT
		var font_size := MenuTheme.FONT_SMALL + (2 if r == rank else 1)
		var rank_cell := MenuTheme.label("Rank %d" % r, font_size, color)
		rank_cell.name = "Rank%d" % r
		_rank_table.add_child(rank_cell)
		_rank_table.add_child(MenuTheme.label(CardText.number(snappedf(stats.attack_damage, 0.1)), font_size, color))
		_rank_table.add_child(MenuTheme.label("%s/s" % CardText.number(snappedf(stats.attack_speed, 0.01)), font_size, color))
		_rank_table.add_child(MenuTheme.label(CardText.number(snappedf(stats.expected_dps(), 0.1)), font_size, color))


func _stat(title: String, value: String, ratio: float) -> void:
	_stats_grid.add_child(MenuTheme.label(title, MenuTheme.FONT_SMALL + 2, MenuTheme.TEXT_DIM))
	var value_label := MenuTheme.label(value, MenuTheme.FONT_BODY + 2, MenuTheme.TEXT)
	value_label.name = "Stat_" + title.replace(" ", "")
	_stats_grid.add_child(value_label)
	var change := "x%s" % CardText.number(snappedf(ratio, 0.01)) if ratio > 1.001 else ""
	_stats_grid.add_child(MenuTheme.label(change, MenuTheme.FONT_SMALL + 2, MenuTheme.GOOD))
