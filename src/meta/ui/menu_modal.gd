class_name MenuModal
extends Control
## A centred ornate dialog over a dimmed screen: a title ribbon, a close
## button and a scrolling body (`body`). It pops in, and a tap on the dim or
## the close button closes it. Used for Settings and Quests.

signal closed

var body: VBoxContainer
var panel: PanelContainer
var _still: bool = false


func setup(title_text: String, width: float = 640.0, reduce_motion: bool = false) -> MenuModal:
	_still = reduce_motion
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.0, 0.04, 0.72)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel = PanelContainer.new()
	panel.name = "Dialog"
	panel.custom_minimum_size.x = width
	var style := MenuTheme.ornate(MenuTheme.PANEL_LIGHT, MenuTheme.PANEL_DARK, MenuTheme.GOLD, 3.0, 22.0)
	style.with_glow(Color(MenuTheme.VIOLET, 0.8), 16.0)
	style.with_margins(20, 18)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	var title := MenuTheme.title(title_text.to_upper(), MenuTheme.FONT_TITLE + 2)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close_button := Button.new()
	close_button.name = "Close"
	close_button.custom_minimum_size = Vector2(48, 48)
	close_button.tooltip_text = "Close"
	MenuTheme.style_button(close_button, Color(0.55, 0.16, 0.2))
	var x := MenuIcon.new("close", Color.WHITE, 22)
	close_button.add_child(x)
	MenuTheme.center(x)
	close_button.pressed.connect(close)
	header.add_child(close_button)
	var scroll := ScrollContainer.new()
	scroll.name = "Scroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	scroll.add_child(body)
	body.resized.connect(func() -> void:
		scroll.custom_minimum_size.y = minf(body.size.y, get_viewport_rect().size.y - 220.0))
	if not _still:
		panel.scale = Vector2(0.9, 0.9)
		modulate.a = 0.0
		resized.connect(func() -> void: panel.pivot_offset = panel.size * 0.5, CONNECT_ONE_SHOT)
		var tween := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(self, "modulate:a", 1.0, 0.16)
		tween.tween_property(panel, "scale", Vector2.ONE, 0.26)
	return self


func close() -> void:
	if _still:
		closed.emit()
		queue_free()
		return
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.12)
	tween.tween_callback(func() -> void:
		closed.emit()
		queue_free())


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		if not panel.get_global_rect().has_point((event as InputEventMouseButton).global_position):
			close()
