class_name MenuNavBar
extends PanelContainer
## The illustrated bottom navigation: one button per tab with a drawn icon.
## The selected tab widens, rises onto a glowing violet-and-gold plate and its
## icon pops; the others sit dimmed on the bar. Respects the bottom safe area.

signal tab_selected(index: int)

const SELECTED_STRETCH := 1.55

var buttons: Array[Button] = []
var _icons: Array[MenuIcon] = []
var _selected: int = -1
var _reduce_motion: bool = false


func setup(tabs: Array[String], icons: Array[String], reduce_motion: bool) -> MenuNavBar:
	name = "BottomNav"
	_reduce_motion = reduce_motion
	var bar := MenuTheme.ornate(MenuTheme.PANEL_LIGHT, MenuTheme.SAND, MenuTheme.GOLD, 2.0, 0.0)
	bar.shadow_size = 0.0
	bar.shine = 0.08
	bar.content_margin_left = 6
	bar.content_margin_right = 6
	bar.content_margin_top = 6
	bar.content_margin_bottom = 8 + _safe_bottom()
	add_theme_stylebox_override("panel", bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	add_child(row)
	for i in tabs.size():
		var button := Button.new()
		button.name = tabs[i] + "Tab"
		button.text = tabs[i]
		button.toggle_mode = true
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.y = 84
		button.vertical_icon_alignment = VERTICAL_ALIGNMENT_BOTTOM
		button.alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.add_theme_font_size_override("font_size", MenuTheme.FONT_SMALL)
		button.add_theme_color_override("font_color", MenuTheme.TEXT_DIM)
		button.add_theme_color_override("font_hover_color", MenuTheme.TEXT)
		button.add_theme_color_override("font_pressed_color", Color.WHITE)
		button.add_theme_color_override("font_hover_pressed_color", Color.WHITE)
		button.add_theme_color_override("font_outline_color", MenuTheme.INK)
		button.add_theme_constant_override("outline_size", 0)
		var empty := StyleBoxEmpty.new()
		empty.content_margin_top = 40
		empty.content_margin_bottom = 4
		var plate := MenuTheme.ornate(MenuTheme.SKY.lightened(0.2), MenuTheme.ROYAL, MenuTheme.GOLD_LIGHT, 3.0, 16.0)
		plate.with_glow(Color(MenuTheme.GOLD_LIGHT, 0.7), 8.0)
		plate.content_margin_top = 40
		plate.content_margin_bottom = 4
		plate.shadow_size = 0.0
		for state in ["normal", "hover", "focus"]:
			button.add_theme_stylebox_override(state, empty)
		button.add_theme_stylebox_override("pressed", plate)
		button.add_theme_stylebox_override("hover_pressed", plate)
		var shadow := MenuIcon.new(icons[i], Color(0, 0, 0, 0.55), 34)
		shadow.name = "IconShadow"
		button.add_child(shadow)
		var icon := MenuIcon.new(icons[i], MenuTheme.TEXT_DIM, 34)
		icon.name = "Icon"
		button.add_child(icon)
		button.resized.connect(_place_icon.bind(button))
		button.pressed.connect(func() -> void: tab_selected.emit(i))
		MenuTheme.juice(button)
		row.add_child(button)
		buttons.append(button)
		_icons.append(icon)
	return self


func select(index: int, animate: bool = true) -> void:
	var previous := _selected
	_selected = index
	for i in buttons.size():
		var on := i == index
		var button := buttons[i]
		button.set_pressed_no_signal(on)
		_icons[i].color = MenuTheme.GOLD_LIGHT if on else MenuTheme.TEXT_DIM
		button.add_theme_constant_override("outline_size", 5 if on else 0)
		_icons[i].queue_redraw()
		var stretch := SELECTED_STRETCH if on else 1.0
		if animate and not _reduce_motion and previous >= 0:
			var tween := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tween.tween_property(button, "size_flags_stretch_ratio", stretch, 0.25)
			if on:
				var icon := _icons[i]
				icon.pivot_offset = icon.size * 0.5
				icon.scale = Vector2(0.7, 0.7)
				var pop := create_tween().set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
				pop.tween_property(icon, "scale", Vector2(1.18, 1.18), 0.45)
		else:
			button.size_flags_stretch_ratio = stretch
			_icons[i].scale = Vector2(1.18, 1.18) if on else Vector2.ONE
		_place_icon(button)


func _place_icon(button: Button) -> void:
	var icon := button.get_node("Icon") as Control
	var shadow := button.get_node("IconShadow") as Control
	var at := Vector2((button.size.x - icon.size.x) * 0.5, 6)
	icon.position = at
	icon.pivot_offset = icon.size * 0.5
	shadow.position = at + Vector2(0, 3)
	shadow.pivot_offset = shadow.size * 0.5
	shadow.scale = icon.scale


func _process(_delta: float) -> void:
	# Keep the drop shadow in step with the popping icon.
	if _selected >= 0 and _selected < buttons.size():
		var shadow := buttons[_selected].get_node("IconShadow") as Control
		shadow.scale = _icons[_selected].scale


## The bottom safe-area inset (home indicator) in menu units.
func _safe_bottom() -> int:
	if not OS.has_feature("mobile"):
		return 0
	var window := DisplayServer.window_get_size()
	var safe := DisplayServer.get_display_safe_area()
	var inset := maxi(window.y - safe.end.y, 0)
	return int(inset * 1280.0 / maxf(window.y, 1.0))
