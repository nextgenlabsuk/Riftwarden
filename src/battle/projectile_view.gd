class_name ProjectileView
extends MeshInstance3D
## A glowing orb that follows a simulated projectile. Presentation only.

const RADIUS: float = 0.14

static var _mesh: SphereMesh
static var _materials: Dictionary = {}  # Color -> Material

var projectile_id: int = 0
var _previous: Vector3
var _target: Vector3


func _init() -> void:
	if _mesh == null:
		_mesh = SphereMesh.new()
		_mesh.radius = RADIUS
		_mesh.height = RADIUS * 2.0
		_mesh.radial_segments = 10
		_mesh.rings = 5
	mesh = _mesh
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func activate(projectile: Projectile) -> void:
	projectile_id = projectile.projectile_id
	var color := projectile.source_definition.affinity.color
	if not _materials.has(color):
		_materials[color] = PlaceholderMaterials.make(color, 4.0, 0.3)
	material_override = _materials[color]
	scale = Vector3.ONE * (1.5 if projectile.is_crit else 1.0)
	_previous = projectile.position
	_target = projectile.position
	position = projectile.position
	visible = true


func sync(projectile: Projectile) -> void:
	_previous = _target
	_target = projectile.position


func interpolate(alpha: float) -> void:
	position = _previous.lerp(_target, alpha)
