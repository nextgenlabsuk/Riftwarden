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
var _portrait: ColorRect
var _normal_style: StyleBoxFlat
var _selected_style: StyleBoxFlat


func _init(p_definition: WardenDefinition) -> void:
	definition = p_definition
	name = "Card_%s" % definition.id
	custom_minimum_size = CARD_SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	var affinity_color := definition.affinity.color
	_normal_style = UiTheme.panel_style(affinity_color.darkened(0.35))
	_normal_style.set_content_margin_all(10)
	_selected_style = UiTheme.panel_style(UiTheme.GOLD, Color(0.12, 0.12, 0.08, 0.95))
	_selected_style.set_border_width_all(4)
	_selected_style.set_content_margin_all(10)
	add_theme_stylebox_override("panel", _normal_style)
	_build(affinity_color)


func _build(affinity_color: Color) -> void:
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 4)
	add_child(column)

	# Placeholder portrait: affinity colour with the Warden's initial.
	_portrait = ColorRect.new()
	_portrait.color = affinity_color.darkened(0.2)
	_portrait.custom_minimum_size = Vector2(0, 92)
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_portrait)
	var initial := UiTheme.make_label(definition.display_name.left(1), UiTheme.FONT_HUGE, Color(1, 1, 1, 0.9))
	initial.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	initial.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	initial.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_portrait.add_child(initial)

	var title := UiTheme.make_label(definition.display_name, UiTheme.FONT_BODY)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)

	_cost_label = UiTheme.make_label("", UiTheme.FONT_BODY, UiTheme.ENERGY)
	_cost_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_cost_label)
	for child in column.get_children():
		if child is Control:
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
