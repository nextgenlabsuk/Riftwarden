class_name WardenCard
extends PanelContainer
## A deck card for one Warden type. Tap to select, or drag onto a tile.

signal card_pressed(warden_id: StringName)

const CARD_SIZE: Vector2 = Vector2(168, 196)
const DRAG_KIND: String = "warden_card"

var definition: WardenDefinition
var affordable: bool = true
var selected: bool = false

var _cost_label: Label
var _portrait: AffinityEmblem
var _normal_style: StyleBoxFlat
var _selected_style: StyleBoxFlat


func _init(p_definition: WardenDefinition) -> void:
	definition = p_definition
	name = "Card_%s" % definition.id
	custom_minimum_size = CARD_SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	var affinity_color := definition.affinity.color
	_normal_style = UiTheme.panel_style(UiTheme.PANEL_BORDER, UiTheme.PANEL_BG_LIGHT)
	_normal_style.set_content_margin_all(8)
	_selected_style = UiTheme.panel_style(Color(1.0, 0.95, 0.7), UiTheme.PANEL_BG_LIGHT.lightened(0.12))
	_selected_style.set_border_width_all(5)
	_selected_style.set_content_margin_all(8)
	_selected_style.shadow_color = Color(1.0, 0.85, 0.4, 0.55)
	_selected_style.shadow_size = 12
	_selected_style.shadow_offset = Vector2.ZERO
	add_theme_stylebox_override("panel", _normal_style)
	_build(affinity_color)


func _build(affinity_color: Color) -> void:
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 4)
	add_child(column)

	# Placeholder portrait: an original affinity emblem in a gold frame.
	var frame := PanelContainer.new()
	var frame_style := StyleBoxFlat.new()
	frame_style.bg_color = UiTheme.PANEL_BORDER_DARK
	frame_style.border_color = affinity_color.lightened(0.2)
	frame_style.set_border_width_all(2)
	frame_style.set_corner_radius_all(6)
	frame.add_theme_stylebox_override("panel", frame_style)
	frame.custom_minimum_size = Vector2(0, 96)
	column.add_child(frame)
	_portrait = AffinityEmblem.new(definition.affinity)
	frame.add_child(_portrait)

	# Parchment name plate.
	var plate := PanelContainer.new()
	var plate_style := StyleBoxFlat.new()
	plate_style.bg_color = UiTheme.PARCHMENT
	plate_style.border_color = UiTheme.PANEL_BORDER
	plate_style.set_border_width_all(2)
	plate_style.set_corner_radius_all(5)
	plate_style.content_margin_top = 1
	plate_style.content_margin_bottom = 1
	plate.add_theme_stylebox_override("panel", plate_style)
	column.add_child(plate)
	var title := UiTheme.make_label(definition.display_name, UiTheme.FONT_BODY, Color(0.24, 0.14, 0.05))
	title.add_theme_constant_override("outline_size", 0)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plate.add_child(title)

	_cost_label = UiTheme.make_label("", UiTheme.FONT_BODY, UiTheme.ENERGY)
	_cost_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_cost_label)
	for child in column.find_children("*", "Control", true, false):
		(child as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	_refresh()


func set_affordable(value: bool) -> void:
	if affordable == value:
		return
	affordable = value
	_refresh()


func set_selected(value: bool) -> void:
	if selected == value:
		return
	selected = value
	_refresh()


func _refresh() -> void:
	if _cost_label == null:
		return
	_cost_label.text = "%d Energy" % definition.summon_cost
	_cost_label.add_theme_color_override("font_color", UiTheme.ENERGY if affordable else UiTheme.DANGER)
	modulate = Color.WHITE if affordable else Color(0.55, 0.55, 0.6, 1.0)
	add_theme_stylebox_override("panel", _selected_style if selected else _normal_style)
	tooltip_text = "%s: %s" % [definition.display_name, definition.role]


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT and not button.pressed:
		if get_global_rect().has_point(button.global_position):
			card_pressed.emit(definition.id)
			accept_event()


func _get_drag_data(_at_position: Vector2) -> Variant:
	if not affordable:
		return null
	var preview := ColorRect.new()
	preview.color = definition.affinity.color
	preview.color.a = 0.8
	preview.size = Vector2(72, 72)
	preview.position = -preview.size * 0.5
	var holder := Control.new()
	holder.add_child(preview)
	set_drag_preview(holder)
	return {"kind": DRAG_KIND, "warden_id": definition.id}
