class_name SummonButton
extends Button
## The battle's only deploy control: summons a random unit from the deck
## onto a random empty tile. A big round gold button in a stone ring that
## shows the next summon's Mana cost.
##
## States: idle (slow breathing pulse, upward glow and rising sparks), hover
## (brighter, lifted), pressed (squashes down) and unavailable (greyed, still
## and dark when the player can't afford it or the board is full). It stays
## clickable while unavailable so the arena can say why ("Board Full").
##
## Painted faces from ArenaSkin (summon_button*.png, summon_glow.png) are used
## when present; otherwise the face is drawn.

const BUTTON_SIZE := Vector2(250, 172)
const PULSE_SCALE := 1.035
const PULSE_SECONDS := 0.9

var cost: int = 0
var available: bool = true
## 0..1, animated by a Tween: strength of the glow behind the button.
var glow: float = 0.6:
	set(value):
		glow = value
		queue_redraw()
## 0..1, animated by a Tween: how far the face is pushed in.
var press_depth: float = 0.0:
	set(value):
		press_depth = value
		queue_redraw()

var _title: Label
var _cost_label: Label
var _icon: ArenaIcon
var _sparks: CPUParticles2D
var _hovered: bool = false
var _pulse_tween: Tween
var _press_tween: Tween


func _init() -> void:
	name = "SummonButton"
	custom_minimum_size = BUTTON_SIZE
	focus_mode = Control.FOCUS_NONE
	flat = true
	var empty := StyleBoxEmpty.new()
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, empty)
	_sparks = _make_sparks()
	add_child(_sparks)
	var column := VBoxContainer.new()
	column.name = "Labels"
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
	mouse_entered.connect(func() -> void: _set_hovered(true))
	mouse_exited.connect(func() -> void: _set_hovered(false))
	button_down.connect(_press)
	button_up.connect(_release)
	resized.connect(_on_resized)


func _ready() -> void:
	_on_resized()
	_refresh_animation()


## cost: Mana for the next summon. available: false when it can't happen now.
func set_state(next_cost: int, can_summon: bool, board_full: bool) -> void:
	cost = next_cost
	_cost_label.text = "Board full" if board_full else "%d Mana" % next_cost
	_icon.visible = not board_full
	_cost_label.add_theme_color_override("font_color", Color.WHITE if can_summon else Color(1.0, 0.75, 0.7))
	if can_summon != available:
		available = can_summon
		_refresh_animation()
	queue_redraw()


## True while the breathing pulse runs (only when a summon is possible).
func is_pulsing() -> bool:
	return _pulse_tween != null and _pulse_tween.is_valid() and _pulse_tween.is_running()


func _on_resized() -> void:
	pivot_offset = size * 0.5
	_sparks.position = Vector2(size.x * 0.5, size.y * 0.3)
	_sparks.emission_rect_extents = Vector2(size.x * 0.3, 6)


func _refresh_animation() -> void:
	if not is_inside_tree():
		return
	if _pulse_tween != null:
		_pulse_tween.kill()
	_sparks.emitting = available
	modulate = Color.WHITE if available else Color(0.72, 0.7, 0.7)
	if not available:
		scale = Vector2.ONE
		var fade := create_tween()
		fade.tween_property(self, "glow", 0.0, 0.25)
		_pulse_tween = null
		return
	_pulse_tween = create_tween().set_loops()
	_pulse_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_pulse_tween.tween_property(self, "scale", Vector2.ONE * PULSE_SCALE, PULSE_SECONDS)
	_pulse_tween.parallel().tween_property(self, "glow", 1.0, PULSE_SECONDS)
	_pulse_tween.tween_property(self, "scale", Vector2.ONE, PULSE_SECONDS)
	_pulse_tween.parallel().tween_property(self, "glow", 0.45, PULSE_SECONDS)


func _set_hovered(value: bool) -> void:
	_hovered = value
	queue_redraw()


func _press() -> void:
	if _press_tween != null:
		_press_tween.kill()
	_press_tween = create_tween()
	_press_tween.tween_property(self, "press_depth", 1.0, 0.06)


func _release() -> void:
	if _press_tween != null:
		_press_tween.kill()
	_press_tween = create_tween()
	_press_tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_press_tween.tween_property(self, "press_depth", 0.0, 0.18)


func _draw() -> void:
	var c := Vector2(size.x * 0.5, size.y * 0.56)
	var rx := size.x * 0.5
	var ry := size.y * 0.44
	_draw_glow(c, rx, ry)
	var face_offset := Vector2(0, 5.0 * press_depth - (2.0 if _hovered and available else 0.0))
	var skin := _face_skin()
	if skin != null:
		draw_texture_rect(skin, Rect2(Vector2(0, face_offset.y), size), false)
		return
	# Stone ring and its shadow.
	_ellipse(c + Vector2(0, 8), rx, ry, Color(0, 0, 0, 0.35))
	_ellipse(c, rx, ry, Color(0.36, 0.36, 0.4))
	_ellipse(c + Vector2(0, -3), rx * 0.96, ry * 0.93, Color(0.56, 0.56, 0.6))
	for i in 10:
		var a := TAU * i / 10.0
		draw_line(c + Vector2(cos(a) * rx * 0.83, sin(a) * ry * 0.8), c + Vector2(cos(a) * rx * 0.96, sin(a) * ry * 0.93), Color(0.36, 0.36, 0.4), 2.0)
	# Domed gold face: lit when hovered, darker when unavailable.
	var face := c + Vector2(0, -6) + face_offset
	var gold := Color(0.96, 0.7, 0.16)
	if not available:
		gold = Color(0.62, 0.55, 0.42)
	elif _hovered:
		gold = gold.lightened(0.12)
	_ellipse(face + Vector2(0, 6 - 5.0 * press_depth), rx * 0.82, ry * 0.78, gold.darkened(0.4))
	_ellipse(face, rx * 0.82, ry * 0.78, gold)
	_ellipse(face + Vector2(0, -4), rx * 0.74, ry * 0.68, gold.lightened(0.18))
	_ellipse(face + Vector2(0, -ry * 0.25), rx * 0.55, ry * 0.32, Color(1.0, 0.95, 0.75, 0.55 * (1.0 - press_depth * 0.6)))
	if available:
		_ellipse_outline(face, rx * 0.84, ry * 0.8, Color(1.0, 0.95, 0.6, 0.25 + glow * 0.45), 4.0)


func _face_skin() -> Texture2D:
	if not available and ArenaSkin.has("summon_button_disabled"):
		return ArenaSkin.texture("summon_button_disabled")
	if press_depth > 0.5 and ArenaSkin.has("summon_button_pressed"):
		return ArenaSkin.texture("summon_button_pressed")
	if _hovered and ArenaSkin.has("summon_button_hover"):
		return ArenaSkin.texture("summon_button_hover")
	return ArenaSkin.texture("summon_button")


## The soft upward glow behind the button: a halo plus light rays rising
## from the face. Its strength follows the pulse Tween.
func _draw_glow(c: Vector2, rx: float, ry: float) -> void:
	if glow <= 0.01:
		return
	var skin := ArenaSkin.texture("summon_glow")
	if skin != null:
		var half := Vector2(rx, ry) * 1.6
		draw_texture_rect(skin, Rect2(c - half - Vector2(0, ry * 0.4), half * 2.0), false, Color(1, 1, 1, glow))
		return
	for k in 4:
		var grow := 1.05 + k * 0.1
		_ellipse(c, rx * grow, ry * grow, Color(1.0, 0.85, 0.35, 0.09 * glow * (4 - k) / 4.0))
	for i in 7:
		var x := (i - 3) * rx * 0.2
		var height := ry * (1.1 + 0.35 * float((i * 5) % 3)) * (0.7 + glow * 0.5)
		var w := rx * 0.07
		var base := c + Vector2(x, -ry * 0.4)
		draw_colored_polygon(PackedVector2Array([base + Vector2(-w, 0), base + Vector2(w, 0), base + Vector2(0, -height)]),
			Color(1.0, 0.9, 0.5, 0.22 * glow))


func _make_sparks() -> CPUParticles2D:
	var sparks := CPUParticles2D.new()
	sparks.name = "SummonSparks"
	sparks.show_behind_parent = true
	sparks.amount = 14
	sparks.lifetime = 1.4
	sparks.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	sparks.direction = Vector2.UP
	sparks.spread = 12.0
	sparks.gravity = Vector2(0, -20)
	sparks.initial_velocity_min = 40.0
	sparks.initial_velocity_max = 80.0
	sparks.scale_amount_min = 2.0
	sparks.scale_amount_max = 4.0
	var fade := Gradient.new()
	fade.set_color(0, Color(1.0, 0.95, 0.6, 0.9))
	fade.set_color(1, Color(1.0, 0.8, 0.3, 0.0))
	sparks.color_ramp = fade
	return sparks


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
