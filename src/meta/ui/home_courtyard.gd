class_name HomeCourtyard
extends Control
## The Home screen's scene: Luke's fortress courtyard (assets/ui/home/
## courtyard.jpg, built by tools/build_home_courtyard.py from his mockup) with
## the live Rift Portal, flickering torches and the active squad of five
## standing in a V in front of the gate.
##
## The picture is fitted to the width and pinned to the top; below it the
## cobblestones repeat, so any portrait height works. Everything placed on it
## (portal, torches, squad feet) is given in the picture's own pixels
## (SOURCE_SIZE) and mapped with to_local_point().
##
## Tapping a squad unit emits unit_pressed (the menu opens its card) and
## tapping the portal emits portal_pressed (the menu opens stage select).

signal unit_pressed(card_id: String)
signal portal_pressed

const PICTURE := "res://assets/ui/home/courtyard.jpg"
const PORTAL_SHADER: Shader = preload("res://src/vfx/rift_portal.gdshader")
const SOURCE_SIZE := Vector2(756, 1058)
## The picture's rows from 596 are one 210-row cobblestone tile, repeated
## (tools/build_home_courtyard.py); it carries on below the picture on tall screens.
const TILE := Rect2(0, 596, 756, 210)
## The portal's opening (arch) in picture pixels.
const PORTAL_RECT := Rect2(313, 192, 130, 220)
const TORCHES: Array[Vector2] = [Vector2(243, 284), Vector2(511, 284)]
## Squad slots by deck slot: feet in picture pixels and the unit's height.
## Slot 1 centre front, 2 back left, 3 front left, 4 front right, 5 back right.
const FORMATION: Array[Dictionary] = [
	{"feet": Vector2(385, 586), "height": 222.0},
	{"feet": Vector2(206, 516), "height": 196.0},
	{"feet": Vector2(250, 566), "height": 146.0},
	{"feet": Vector2(512, 562), "height": 168.0},
	{"feet": Vector2(588, 520), "height": 214.0},
]
const PLAQUE_Y := 626.0
## Where the lower courtyard starts to darken under the HUD (picture pixels).
const SHADE_FROM := 640.0
const MOTES := 22

var still: bool = false
var deck: PackedStringArray = []
var members: Array[SquadMember] = []

var _picture: Texture2D
var _portal: Control
var _vortex: ColorRect
var _plaque: Label
var _time: float = 0.0
var _motes: Array[Vector3] = []  # x (0..1 of portal width), phase, speed


func _init(reduce_motion: bool = false) -> void:
	still = reduce_motion
	name = "Courtyard"
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_picture = load(PICTURE) as Texture2D if ResourceLoader.exists(PICTURE) else null
	_vortex = ColorRect.new()
	_vortex.name = "Vortex"
	_vortex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = PORTAL_SHADER
	material.set_shader_parameter("motion", 0.0 if still else 1.0)
	_vortex.material = material
	add_child(_vortex)
	_portal = Control.new()
	_portal.name = "Portal"
	_portal.mouse_filter = Control.MOUSE_FILTER_STOP
	_portal.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_portal.tooltip_text = "Choose a stage"
	_portal.gui_input.connect(_on_portal_input)
	add_child(_portal)
	_plaque = MenuTheme.title("ACTIVE SQUAD  ·  RIFTWARDENS", MenuTheme.FONT_SMALL + 2, Color("fff1cf"))
	_plaque.name = "SquadPlaque"
	_plaque.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_plaque.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plaque.add_theme_color_override("font_outline_color", Color("3a1f0c"))
	_plaque.add_theme_constant_override("outline_size", 5)
	var wood := MenuTheme.ornate(Color("a8693a"), Color("6e3d1c"), Color("3a1f0c"), 2.5, 8.0)
	wood.shine = 0.12
	wood.with_margins(20, 6)
	_plaque.add_theme_stylebox_override("normal", wood)
	add_child(_plaque)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in MOTES:
		_motes.append(Vector3(rng.randf(), rng.randf(), rng.randf_range(0.12, 0.3)))
	resized.connect(_layout)
	_layout()


## Shows `deck_ids` in formation (back row drawn first).
func set_deck(deck_ids: PackedStringArray) -> void:
	deck = deck_ids
	for member in members:
		remove_child(member)
		member.queue_free()
	members.clear()
	var order: Array[int] = []
	for i in mini(deck.size(), FORMATION.size()):
		order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool: return (FORMATION[a]["feet"] as Vector2).y < (FORMATION[b]["feet"] as Vector2).y)
	var by_slot: Array[SquadMember] = []
	by_slot.resize(order.size())
	for slot in order:
		var member := SquadMember.new().setup(deck[slot], still, slot * 1.3)
		member.pressed.connect(func(id: String) -> void: unit_pressed.emit(id))
		add_child(member)
		by_slot[slot] = member
	members = by_slot
	move_child(_plaque, -1)
	_layout()


## The member standing in deck slot `slot`.
func member_at(slot: int) -> SquadMember:
	return members[slot] if slot >= 0 and slot < members.size() else null


## Picture pixels -> local pixels.
func scale_factor() -> float:
	return size.x / SOURCE_SIZE.x if size.x > 0.0 else 1.0


func to_local_point(source: Vector2) -> Vector2:
	return source * scale_factor()


func _layout() -> void:
	if _vortex == null:
		return
	var k := scale_factor()
	_vortex.position = PORTAL_RECT.position * k
	_vortex.size = PORTAL_RECT.size * k
	_portal.position = _vortex.position
	_portal.size = _vortex.size
	for slot in members.size():
		var spot: Dictionary = FORMATION[slot]
		members[slot].place(to_local_point(spot["feet"]), float(spot["height"]) * k)
	_plaque.reset_size()
	_plaque.position = Vector2((size.x - _plaque.size.x) * 0.5, PLAQUE_Y * k)
	queue_redraw()


func _on_portal_input(event: InputEvent) -> void:
	var tap := event as InputEventMouseButton
	if tap != null and tap.button_index == MOUSE_BUTTON_LEFT and not tap.pressed:
		_portal.accept_event()
		portal_pressed.emit()


func _process(delta: float) -> void:
	if still or not is_visible_in_tree():
		return
	_time += delta
	queue_redraw()


func _draw() -> void:
	var k := scale_factor()
	if _picture != null:
		var drawn_h := SOURCE_SIZE.y * k
		draw_texture_rect(_picture, Rect2(Vector2.ZERO, Vector2(size.x, drawn_h)), false)
		# Repeat the plain cobblestone rows below the picture.
		var y := drawn_h
		var phase := fmod(SOURCE_SIZE.y - TILE.position.y, TILE.size.y)
		var first := Rect2(TILE.position.x, TILE.position.y + phase, TILE.size.x, TILE.size.y - phase)
		draw_texture_rect_region(_picture, Rect2(0, y, size.x, first.size.y * k), first)
		y += first.size.y * k
		while y < size.y:
			draw_texture_rect_region(_picture, Rect2(0, y, size.x, TILE.size.y * k), TILE)
			y += TILE.size.y * k
		# Shade the lower courtyard so the HUD panels and deck row read clearly.
		var from := SHADE_FROM * k
		var shade := PackedColorArray([Color(0.05, 0.05, 0.08, 0.0), Color(0.05, 0.05, 0.08, 0.0), Color(0.05, 0.05, 0.08, 0.5), Color(0.05, 0.05, 0.08, 0.5)])
		draw_polygon(PackedVector2Array([Vector2(0, from), Vector2(size.x, from), Vector2(size.x, from + 260.0 * k), Vector2(0, from + 260.0 * k)]), shade)
		draw_rect(Rect2(0, from + 260.0 * k, size.x, maxf(size.y - from - 260.0 * k, 0.0)), Color(0.05, 0.05, 0.08, 0.5))
	else:
		draw_rect(Rect2(Vector2.ZERO, size), Color("4b5a3a"))
	# Torch light: warm pools that flicker on two beats.
	for i in TORCHES.size():
		var at := to_local_point(TORCHES[i])
		var flicker := 1.0 if still else 0.8 + 0.12 * sin(_time * 11.0 + i * 2.0) + 0.08 * sin(_time * 23.0 + i)
		for ring in 4:
			var radius := (18.0 + ring * 14.0) * k * flicker
			draw_circle(at, radius, Color(1.0, 0.62, 0.22, 0.09 * flicker))
	# Sparks drifting up out of the rift.
	var portal := Rect2(PORTAL_RECT.position * k, PORTAL_RECT.size * k)
	for mote in _motes:
		var life := fmod(mote.y + _time * mote.z, 1.0)
		var x := portal.position.x + portal.size.x * (0.15 + 0.7 * mote.x) + sin(_time * 1.7 + mote.x * 9.0) * 6.0 * k
		var y := portal.end.y - portal.size.y * 1.15 * life
		var alpha := sin(life * PI) * 0.85
		draw_circle(Vector2(x, y), (1.2 + 1.6 * mote.z * 3.0) * k, Color(0.88, 0.62, 1.0, alpha))
