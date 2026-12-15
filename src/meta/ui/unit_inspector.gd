class_name UnitInspector
extends Control
## Full-screen modal with a unit's details: portrait placeholder, faction
## emblem, role tags, a Rank 1–7 slider that previews stats, the ability
## description and the merge bonus.

signal closed
signal use_in_deck(card_id: String)

const TRIGGER_NAMES: Dictionary = {
	"on_interval": "Every few seconds", "on_attack_count": "Every Nth attack", "on_hit": "On hit",
	"on_cooldown": "On cooldown", "on_stack_full": "At full stacks", "on_target_mark": "Marks a target",
	"on_merge": "When merged", "on_board_event": "Board event", "continuous_channel": "Channelled",
	"passive_aura_and_interval": "Aura + timer",
}

var registry: CardRegistry
var card: Dictionary = {}
var rank: int = 1
var can_use: bool = false

var _rank_label: Label
var _slider: HSlider
var _stats_grid: GridContainer
var _bonus_state: Label
var _panel: PanelContainer


func open(card_registry: CardRegistry, card_id: String, owned: bool, in_deck: bool) -> void:
	registry = card_registry
	card = registry.get_card(card_id)
	can_use = owned and not in_deck
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build(owned, in_deck)
	set_rank(1)
	_panel.pivot_offset = _panel.size * 0.5
	_panel.scale = Vector2(0.92, 0.92)
	modulate.a = 0.0
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "modulate:a", 1.0, 0.18)
	tween.tween_property(_panel, "scale", Vector2.ONE, 0.22)


func set_rank(value: int) -> void:
	rank = clampi(value, CardStats.MIN_RANK, CardStats.MAX_RANK)
	if _slider != null and int(_slider.value) != rank:
		_slider.set_value_no_signal(rank)
	_rank_label.text = "Rank %d" % rank
	var stats := CardStats.from_card(card, rank, 1)
	var base := CardStats.from_card(card, 1, 1)
	for child in _stats_grid.get_children():
		_stats_grid.remove_child(child)
		child.queue_free()
	_stat("Damage", "%s" % CardText.number(snappedf(stats.attack_damage, 0.1)), stats.attack_damage / base.attack_damage)
	_stat("Attack speed", "%s/s" % CardText.number(snappedf(stats.attack_speed, 0.01)), stats.attack_speed / base.attack_speed)
	_stat("Damage per second", "%s" % CardText.number(snappedf(stats.expected_dps(), 0.1)), stats.expected_dps() / base.expected_dps())
	_stat("Crit", "%d%% · x%s" % [roundi(stats.crit_chance * 100.0), CardText.number(stats.crit_damage)], 1.0)
	_stat("Targets", stats.target_priority.capitalize(), 1.0)
	_bonus_state.text = "ACTIVE AT THIS RANK" if rank >= 2 else "UNLOCKS AT RANK 2 (MERGE)"
	_bonus_state.add_theme_color_override("font_color", MenuTheme.GOOD if rank >= 2 else MenuTheme.TEXT_DIM)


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


func _build(owned: bool, in_deck: bool) -> void:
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
	_panel.custom_minimum_size = Vector2(640, 0)
	var rarity := str(card.get("rarity", ""))
	_panel.add_theme_stylebox_override("panel", MenuTheme.panel_style(MenuTheme.PANEL, MenuTheme.rarity_color(rarity), 3, 18))
	center.add_child(_panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(608, 0)
	_panel.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 12)
	scroll.add_child(box)
	scroll.resized.connect(func() -> void: pass)
	# Fit the scroll to the content, capped by the screen height.
	box.resized.connect(func() -> void:
		scroll.custom_minimum_size.y = minf(box.size.y, get_viewport_rect().size.y - 120.0))

	# Header: portrait and identity.
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 16)
	box.add_child(header)
	var portrait := CardTile.new().setup(card, Vector2(170, 226))
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(portrait)
	var identity := VBoxContainer.new()
	identity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	identity.add_theme_constant_override("separation", 8)
	header.add_child(identity)
	var close_row := HBoxContainer.new()
	identity.add_child(close_row)
	var faction := str(card.get("faction", ""))
	close_row.add_child(FactionEmblem.new(faction, 40))
	var faction_label := MenuTheme.label(faction, MenuTheme.FONT_SMALL + 2, MenuTheme.faction_color(faction).lightened(0.3))
	faction_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	close_row.add_child(faction_label)
	var close_button := Button.new()
	close_button.name = "Close"
	var cross := MenuIcon.new("close", MenuTheme.GOLD_LIGHT, 22)
	close_button.add_child(cross)
	cross.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	close_button.custom_minimum_size = Vector2(48, 44)
	close_button.pressed.connect(close)
	close_row.add_child(close_button)
	identity.add_child(MenuTheme.label(str(card.get("name", "")), MenuTheme.FONT_HUGE, MenuTheme.TEXT))
	var tags := HFlowContainer.new()
	tags.add_theme_constant_override("h_separation", 6)
	tags.add_theme_constant_override("v_separation", 6)
	identity.add_child(tags)
	tags.add_child(MenuTheme.chip(rarity, MenuTheme.rarity_color(rarity)))
	tags.add_child(MenuTheme.chip(str(card.get("role", "")), MenuTheme.GOLD))
	for sub_role: Variant in card.get("sub_roles", []) as Array:
		tags.add_child(MenuTheme.chip(str(sub_role), MenuTheme.TEXT_DIM))
	identity.add_child(MenuTheme.wrapped("Portrait placeholder · final art to come", 13, MenuTheme.TEXT_DIM))
	if owned and not in_deck:
		var use := Button.new()
		use.name = "UseInDeck"
		use.text = "Use in deck"
		use.pressed.connect(func() -> void:
			use_in_deck.emit(str(card["id"]))
			close())
		identity.add_child(use)
	elif in_deck:
		identity.add_child(MenuTheme.label("In your deck", MenuTheme.FONT_SMALL, MenuTheme.GOOD))
	else:
		var chest_name := "a faction chest"
		for chest in ShopCatalog.CHESTS:
			if chest["faction"] == faction:
				chest_name = "the %s" % chest["name"]
		identity.add_child(MenuTheme.label("Locked · find it in %s" % chest_name, MenuTheme.FONT_SMALL, MenuTheme.TEXT_DIM))

	# Rank slider and stat preview.
	box.add_child(MenuTheme.heading("Stats preview"))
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


func _stat(title: String, value: String, ratio: float) -> void:
	_stats_grid.add_child(MenuTheme.label(title, MenuTheme.FONT_SMALL + 2, MenuTheme.TEXT_DIM))
	var value_label := MenuTheme.label(value, MenuTheme.FONT_BODY + 2, MenuTheme.TEXT)
	value_label.name = "Stat_" + title.replace(" ", "")
	_stats_grid.add_child(value_label)
	var change := "x%s" % CardText.number(snappedf(ratio, 0.01)) if ratio > 1.001 else ""
	_stats_grid.add_child(MenuTheme.label(change, MenuTheme.FONT_SMALL + 2, MenuTheme.GOOD))
