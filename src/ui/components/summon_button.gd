class_name SummonButton
extends Button
## The battle's only deploy control: summons a random unit from the deck
## onto a random empty tile. A big round gold button in a stone ring that
## shows the next summon's Mana cost, and dims when the player can't afford
## it or the board is full. Drawn, so it needs no textures or font glyphs.

const BUTTON_SIZE := Vector2(250, 172)

var cost: int = 0
var available: bool = true

var _title: Label
var _cost_label: Label
var _icon: ArenaIcon
var _pulse: float = 0.0


func _init() -> void:
	name = "SummonButton"
	custom_minimum_size = BUTTON_SIZE
	focus_mode = Control.FOCUS_NONE
	flat = true
	var empty := StyleBoxEmpty.new()
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, empty)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 0)
	add_child(column)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.offset_top = 14
	_title = UiTheme.make_label("SUMMON", 34, Color(1.0, 0.97, 0.86))
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_color_override("font_outline_color", Color(0.45, 0.22, 0.04))
	_title.add_theme_constant_override("outline_size", 8)
	column.add_child(_title)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 4)
	column.add_child(row)
	_icon = ArenaIcon.new("mana", Color(0.35, 0.8, 1.0), 22.0)
	row.add_child(_icon)
	_cost_label = UiTheme.make_label("", 20, Color(1.0, 1.0, 1.0))
	_cost_label.add_theme_color_override("font_outline_color", Color(0.4, 0.2, 0.04))
	_cost_label.add_theme_constant_override("outline_size", 6)
	row.add_child(_cost_label)


func _process(delta: float) -> void:
	_pulse += delta
	if available:
		queue_redraw()


## cost: Mana for the next summon. available: false when it can't happen now.
func set_state(next_cost: int, can_summon: bool, board_full: bool) -> void:
	cost = next_cost
	available = can_summon
	_cost_label.text = "Board full" if board_full else "%d Mana" % next_cost
	_icon.visible = not board_full
	_cost_label.add_theme_color_override("font_color", Color.WHITE if can_summon else Color(1.0, 0.75, 0.7))
	modulate = Color.WHITE if can_summon else Color(0.78, 0.76, 0.74)
	queue_redraw()


func _draw() -> void:
	var c := Vector2(size.x * 0.5, size.y * 0.56)
	var rx := size.x * 0.5
	var ry := size.y * 0.44
	# Stone ring and its shadow.
	_ellipse(c + Vector2(0, 8), rx, ry, Color(0, 0, 0, 0.35))
	_ellipse(c, rx, ry, Color(0.36, 0.36, 0.4))
	_ellipse(c + Vector2(0, -3), rx * 0.96, ry * 0.93, Color(0.56, 0.56, 0.6))
	for i in 10:
		var a := TAU * i / 10.0
		draw_line(c + Vector2(cos(a) * rx * 0.83, sin(a) * ry * 0.8), c + Vector2(cos(a) * rx * 0.96, sin(a) * ry * 0.93), Color(0.36, 0.36, 0.4), 2.0)
	# Domed gold face.
	var pressed_offset := Vector2(0, 3) if button_pressed or (is_hovered() and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)) else Vector2.ZERO
	var face := c + Vector2(0, -6) + pressed_offset
	_ellipse(face + Vector2(0, 6), rx * 0.82, ry * 0.78, Color(0.62, 0.36, 0.06))
	_ellipse(face, rx * 0.82, ry * 0.78, Color(0.96, 0.7, 0.16))
	_ellipse(face + Vector2(0, -4), rx * 0.74, ry * 0.68, Color(1.0, 0.8, 0.28))
	_ellipse(face + Vector2(0, -ry * 0.25), rx * 0.55, ry * 0.32, Color(1.0, 0.92, 0.6, 0.6))
	if available:
		var glow := 0.25 + 0.2 * sin(_pulse * 3.0)
		_ellipse_outline(face, rx * 0.84, ry * 0.8, Color(1.0, 0.95, 0.6, glow), 4.0)


func _ellipse(c: Vector2, rx: float, ry: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 48:
		var a := TAU * i / 48.0
		points.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(points, color)


func _ellipse_outline(c: Vector2, rx: float, ry: float, color: Color, width: float) -> void:
	var points := PackedVector2Array()
	for i in 49:
		var a := TAU * i / 48.0
		points.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	draw_polyline(points, color, width, true)
