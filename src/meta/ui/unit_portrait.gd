class_name UnitPortrait
extends Control
## The inspector's character portrait: the unit's in-game 3D model
## (CardUnitView, the same one the arena uses) rendered in its own small
## viewport over a faction-coloured backdrop, turning slowly. When the unit
## art is replaced, the portrait follows automatically.

var registry: CardRegistry
var card: Dictionary = {}
var rank: int = 1
## Turn the model (off with reduce motion).
var spin: bool = true

var _viewport: SubViewport
var _pivot: Node3D
## Luke's painted squad pose, shown instead of the 3D model when it exists.
var _hero: Texture2D
var _time: float = 0.0


func setup(card_registry: CardRegistry, card_data: Dictionary, portrait_size: Vector2) -> UnitPortrait:
	registry = card_registry
	card = card_data
	custom_minimum_size = portrait_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	_hero = UnitArt.hero(str(card.get("id", "")))
	if _hero != null:
		return self
	var container := SubViewportContainer.new()
	container.name = "Viewport"
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(container)
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	container.add_child(_viewport)

	var camera := Camera3D.new()
	camera.fov = 34.0
	_viewport.add_child(camera)
	camera.look_at_from_position(Vector3(0, 2.4, 6.2), Vector3(0, 1.55, 0))
	var key := DirectionalLight3D.new()
	key.light_energy = 1.25
	_viewport.add_child(key)
	key.look_at_from_position(Vector3(3, 5, 4), Vector3.ZERO)
	var rim := DirectionalLight3D.new()
	rim.light_energy = 0.6
	rim.light_color = MenuTheme.faction_color(str(card.get("faction", ""))).lightened(0.4)
	_viewport.add_child(rim)
	rim.look_at_from_position(Vector3(-4, 3, -4), Vector3.ZERO)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color(0.55, 0.55, 0.62)
	environment.environment.ambient_light_energy = 0.8
	_viewport.add_child(environment)
	_pivot = Node3D.new()
	_pivot.name = "Pivot"
	_viewport.add_child(_pivot)
	set_rank(1)
	return self


## Rebuilds the model at `merge_rank` (the aura and medallion follow rank).
func set_rank(merge_rank: int) -> void:
	rank = clampi(merge_rank, CardStats.MIN_RANK, CardStats.MAX_RANK)
	if _pivot == null:
		return
	for child in _pivot.get_children():
		_pivot.remove_child(child)
		child.queue_free()
	var factory := CardUnitFactory.new(registry)
	var unit := factory.spawn_unit(str(card.get("id", "")), 0, rank)
	if unit == null:
		return
	var view := CardUnitView.new().setup(unit)
	view.name = "Model"
	_pivot.add_child(view)


func _process(delta: float) -> void:
	if _hero != null and spin:
		_time += delta
		queue_redraw()
	if spin and _pivot != null:
		_pivot.rotate_y(delta * 0.6)


func _draw() -> void:
	var faction_color := MenuTheme.faction_color(str(card.get("faction", "")))
	var steps := 16
	for i in steps:
		var band := Rect2(0, size.y * i / steps, size.x, size.y / steps + 1)
		draw_rect(band, faction_color.darkened(0.35).lerp(faction_color.darkened(0.85), float(i) / steps))
	draw_circle(Vector2(size.x * 0.5, size.y * 0.42), size.x * 0.42, Color(faction_color.lightened(0.4), 0.14))
	# Floor glow under the model.
	draw_circle(Vector2(size.x * 0.5, size.y * 0.86), size.x * 0.3, Color(0, 0, 0, 0.25))
	if _hero != null:
		var breath := sin(_time * 2.2)
		var box := UiKit.fit(_hero, Rect2(size * Vector2(0.06, 0.06), size * Vector2(0.88, 0.84)))
		box.size.y *= 1.0 + breath * 0.012
		box.position.y = size.y * 0.9 - box.size.y
		draw_texture_rect(_hero, box, false)
