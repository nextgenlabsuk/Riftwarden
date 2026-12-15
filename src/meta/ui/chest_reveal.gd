class_name ChestReveal
extends Control
## Modal shown after a chest opens: the open chest, its gold and the card
## stacks won (tap a card to inspect it), and a Collect button.

signal closed
signal card_pressed(card_id: String)

var _panel: PanelContainer


func open(registry: CardRegistry, profile: PlayerProfile, chest_type: String, contents: Dictionary) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0.02, 0.78)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel = PanelContainer.new()
	_panel.custom_minimum_size.x = 620
	_panel.add_theme_stylebox_override("panel", MenuTheme.panel_style(MenuTheme.PANEL, ChestView.chest_color(chest_type), 3, 18))
	center.add_child(_panel)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 12)
	_panel.add_child(box)
	var title := MenuTheme.label(ChestSystem.chest_name(chest_type), MenuTheme.FONT_HUGE, MenuTheme.GOLD_LIGHT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var art := CenterContainer.new()
	var chest := ChestView.new(chest_type, 150)
	chest.open = true
	art.add_child(chest)
	box.add_child(art)
	var gold_row := HBoxContainer.new()
	gold_row.alignment = BoxContainer.ALIGNMENT_CENTER
	gold_row.add_child(MenuIcon.new("gold", MenuTheme.GOLD_LIGHT, 28))
	var gold := MenuTheme.label("+%s gold" % MenuTheme.thousands(int(contents.get("gold", 0))), MenuTheme.FONT_TITLE, MenuTheme.GOLD_LIGHT)
	gold.name = "Gold"
	gold_row.add_child(gold)
	box.add_child(gold_row)
	var cards := HFlowContainer.new()
	cards.name = "Cards"
	cards.alignment = FlowContainer.ALIGNMENT_CENTER
	cards.add_theme_constant_override("h_separation", 12)
	cards.add_theme_constant_override("v_separation", 12)
	box.add_child(cards)
	for entry: Dictionary in contents.get("cards", []) as Array:
		var card_id := str(entry["card_id"])
		var tile := CardTile.new().setup(registry.get_card(card_id), Vector2(124, 166))
		tile.tag = "×%d" % int(entry["copies"])
		var rarity := str(registry.get_card(card_id)["rarity"])
		var level := profile.level(card_id)
		tile.set_level(level, profile.copies(card_id), CardProgression.cards_needed(rarity, level),
			CardProgression.can_upgrade(registry, profile, card_id))
		tile.pressed.connect(func(id: String) -> void: card_pressed.emit(id))
		cards.add_child(tile)
	var collect := Button.new()
	collect.name = "Collect"
	collect.text = "Collect"
	collect.custom_minimum_size = Vector2(240, 64)
	collect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	collect.pressed.connect(close)
	box.add_child(collect)
	_panel.pivot_offset = Vector2(310, 300)
	_panel.scale = Vector2(0.85, 0.85)
	modulate.a = 0.0
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "modulate:a", 1.0, 0.18)
	tween.tween_property(_panel, "scale", Vector2.ONE, 0.3)


func close() -> void:
	closed.emit()
	queue_free()
