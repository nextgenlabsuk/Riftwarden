class_name EffectsPresenter
extends Node3D
## Short-lived combat visuals: lightning arcs, beams, shockwaves, splashes,
## ability bursts, ground zones and the Rift Core shield. Listens to the
## BattleState; presentation only. Uses its own random numbers so visuals
## never touch the simulation's.

const ARC_SECONDS: float = 0.16
const BURST_SECONDS: float = 0.45
const ZONE_HEIGHT: float = 0.08
const SHIELD_RADIUS: float = 2.6
const SHIELD_COLOR: Color = Color(1.0, 0.85, 0.45)
const HEAL_COLOR: Color = Color(0.55, 1.0, 0.6)

var state: BattleState

var _rng := RandomNumberGenerator.new()
var _materials: Dictionary = {}  # key -> Material
var _zones: Dictionary = {}  # zone id -> Node3D
var _shield: MeshInstance3D
var _shield_material: StandardMaterial3D
var _box := BoxMesh.new()
var _ring := TorusMesh.new()
var _disc := CylinderMesh.new()


func setup(p_state: BattleState) -> void:
	state = p_state
	_rng.seed = 7
	_box.size = Vector3.ONE
	_ring.inner_radius = 0.9
	_ring.outer_radius = 1.0
	_ring.rings = 40
	_ring.ring_segments = 6
	_disc.top_radius = 1.0
	_disc.bottom_radius = 1.0
	_disc.height = 0.02
	_disc.radial_segments = 40
	state.instant_attack.connect(_on_instant_attack)
	state.splash.connect(_on_splash)
	state.ability_used.connect(_on_ability_used)
	state.zone_started.connect(_on_zone_started)
	state.zone_ended.connect(_on_zone_ended)
	state.zone_strike.connect(_on_zone_strike)
	state.core_shield_changed.connect(_on_shield_changed)
	state.core_healed.connect(_on_core_healed)
	state.wardens_merged.connect(_on_wardens_merged)
	_build_shield()
	_on_shield_changed(state.shield_total(), state.guard_capacity())


func zone_view_count() -> int:
	return _zones.size()


func is_shield_visible() -> bool:
	return _shield.visible


func _on_instant_attack(unit: WardenUnit, kind: AttackProfile.Kind, points: PackedVector3Array) -> void:
	var color := unit.definition.affinity.color
	match kind:
		AttackProfile.Kind.CHAIN:
			for i in range(points.size() - 1):
				_lightning(points[i], points[i + 1], color, 0.07)
		AttackProfile.Kind.BEAM:
			if points.size() >= 2:
				_beam(points[0], points[1], color, 0.12)
		AttackProfile.Kind.PULSE:
			var ground := unit.position
			ground.y = 0.25
			_expanding_ring(ground, unit.definition.stats.attack_range, color, 0.3)


func _on_splash(center: Vector3, radius: float, definition: WardenDefinition) -> void:
	_expanding_ring(center + Vector3(0, 0.15, 0), radius, definition.affinity.color, 0.3)
	_flash_disc(center + Vector3(0, 0.1, 0), radius, definition.affinity.color, 0.25)


func _on_ability_used(unit: WardenUnit, center: Vector3) -> void:
	var color := unit.definition.affinity.color
	var ability := unit.definition.ability
	var radius := maxf(ability.radius, 2.0)
	var at := center + Vector3(0, 0.2, 0)
	_expanding_ring(at, radius, color, BURST_SECONDS)
	_expanding_ring(at, radius * 0.6, color.lightened(0.4), BURST_SECONDS * 0.8)
	_flash_disc(at, radius, color, BURST_SECONDS)
	var top := unit.position + Vector3(0, 1.2, 0)
	_beam(top, top + Vector3(0, 6.0, 0), color, 0.25)
	if ability.kind == AbilityDefinition.Kind.RADIANT_RESTORATION:
		for other in state.get_units():
			_expanding_ring(other.position - Vector3(0, 1.0, 0), 1.2, color, BURST_SECONDS)


func _on_zone_started(zone: GroundZone) -> void:
	var root := Node3D.new()
	root.name = "Zone_%d" % zone.zone_id
	add_child(root)
	root.position = zone.center + Vector3(0, ZONE_HEIGHT, 0)
	var color := zone.source_definition.affinity.color
	var disc := _mesh(_disc, _overlay("zone_%s" % color.to_html(), Color(color, 0.32)))
	disc.scale = Vector3(zone.radius, 1.0, zone.radius)
	root.add_child(disc)
	var edge := _mesh(_ring, _glow(color, 2.0))
	edge.scale = Vector3(zone.radius, 1.0, zone.radius)
	root.add_child(edge)
	if zone.kind == AbilityDefinition.Kind.THUNDERSTORM:
		# A second, inner ring marks the storm without hiding the board.
		var inner := _mesh(_ring, _glow(color.lightened(0.3), 3.0))
		inner.scale = Vector3(zone.radius * 0.55, 1.0, zone.radius * 0.55)
		root.add_child(inner)
	root.scale = Vector3(0.2, 1.0, 0.2)
	root.create_tween().tween_property(root, "scale", Vector3.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_zones[zone.zone_id] = root


func _on_zone_ended(zone: GroundZone) -> void:
	var root: Node3D = _zones.get(zone.zone_id)
	_zones.erase(zone.zone_id)
	if root == null:
		return
	var tween := root.create_tween()
	tween.tween_property(root, "scale", Vector3(0.05, 1.0, 0.05), 0.2)
	tween.tween_callback(root.queue_free)


func _on_zone_strike(zone: GroundZone, at: Vector3) -> void:
	var color := zone.source_definition.affinity.color
	_lightning(at + Vector3(0, 6.0, 0), at + Vector3(0, 0.3, 0), color, 0.12)
	_flash_disc(at + Vector3(0, 0.1, 0), 0.9, color, 0.2)


func _build_shield() -> void:
	var sphere := SphereMesh.new()
	sphere.radius = SHIELD_RADIUS
	sphere.height = SHIELD_RADIUS * 2.0
	sphere.is_hemisphere = true
	sphere.radial_segments = 32
	sphere.rings = 12
	_shield_material = StandardMaterial3D.new()
	_shield_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shield_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shield_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_shield_material.albedo_color = Color(SHIELD_COLOR, 0.2)
	_shield_material.rim_enabled = false
	_shield = _mesh(sphere, _shield_material)
	_shield.name = "CoreShield"
	_shield.position = state.layout.rift_core_position
	add_child(_shield)


func _on_shield_changed(shield: float, _capacity: float) -> void:
	_shield.visible = shield > 0.01
	# Thicker-looking shield the more points it holds.
	_shield_material.albedo_color = Color(SHIELD_COLOR, clampf(0.1 + shield * 0.025, 0.1, 0.38))


func _on_core_healed(_health: int, _amount: int) -> void:
	var at := state.layout.rift_core_position + Vector3(0, 0.3, 0)
	_expanding_ring(at, 3.0, HEAL_COLOR, BURST_SECONDS)
	_beam(at, at + Vector3(0, 5.0, 0), HEAL_COLOR, 0.35)


func _on_wardens_merged(result: WardenUnit, from_cell: Vector2i) -> void:
	var gold := Color(1.0, 0.82, 0.35)
	var to := result.position - Vector3(0, 0.9, 0)
	var from := state.geometry.cell_to_world(from_cell) + Vector3(0, 0.4, 0)
	_beam(from, to, gold, 0.15)
	_expanding_ring(to, 1.6, gold, BURST_SECONDS)
	_expanding_ring(to, 1.0, result.definition.affinity.color, BURST_SECONDS * 0.8)


# --- Building blocks ---------------------------------------------------------

## A jagged lightning bolt from a to b made of short glowing segments.
func _lightning(a: Vector3, b: Vector3, color: Color, width: float) -> void:
	var pieces := 5
	var previous := a
	for i in range(1, pieces + 1):
		var t := float(i) / pieces
		var point := a.lerp(b, t)
		if i < pieces:
			point += Vector3(_rng.randf_range(-0.3, 0.3), _rng.randf_range(-0.25, 0.25), _rng.randf_range(-0.3, 0.3))
		_segment(previous, point, width, color, ARC_SECONDS)
		previous = point


func _beam(a: Vector3, b: Vector3, color: Color, width: float) -> void:
	_segment(a, b, width, color, ARC_SECONDS * 1.5)


func _segment(a: Vector3, b: Vector3, width: float, color: Color, seconds: float) -> void:
	var length := a.distance_to(b)
	if length < 0.001:
		return
	var piece := _mesh(_box, _glow(color, 5.0))
	add_child(piece)
	piece.position = (a + b) * 0.5
	var forward := (b - a).normalized()
	var up := Vector3.UP if absf(forward.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
	piece.basis = Basis.looking_at(forward, up).scaled(Vector3(width, width, length))
	var tween := piece.create_tween()
	tween.tween_property(piece, "scale", Vector3(0.01, 0.01, length), seconds)
	tween.tween_callback(piece.queue_free)


func _expanding_ring(at: Vector3, radius: float, color: Color, seconds: float) -> void:
	var ring := _mesh(_ring, _glow(color, 3.0))
	add_child(ring)
	ring.position = at
	ring.scale = Vector3(0.2, 1.0, 0.2) * maxf(radius, 0.1)
	var tween := ring.create_tween()
	tween.tween_property(ring, "scale", Vector3(radius, 1.0, radius), seconds).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_callback(ring.queue_free)


func _flash_disc(at: Vector3, radius: float, color: Color, seconds: float) -> void:
	var material := _overlay("", Color(color, 0.55))
	var disc := _mesh(_disc, material)
	add_child(disc)
	disc.position = at
	disc.scale = Vector3(radius, 1.0, radius)
	var tween := disc.create_tween()
	tween.tween_property(material, "albedo_color:a", 0.0, seconds)
	tween.tween_callback(disc.queue_free)


func _mesh(mesh: Mesh, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance


## Shared emissive material per colour.
func _glow(color: Color, energy: float) -> Material:
	var key := "glow_%s_%s" % [color.to_html(), energy]
	if not _materials.has(key):
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = color.lightened(0.35)
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = energy
		_materials[key] = material
	return _materials[key]


## Transparent unshaded material. An empty key makes a fresh (fadeable) one.
func _overlay(key: String, color: Color) -> StandardMaterial3D:
	if not key.is_empty() and _materials.has(key):
		return _materials[key]
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = color
	if not key.is_empty():
		_materials[key] = material
	return material
