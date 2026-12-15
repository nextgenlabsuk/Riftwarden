class_name WardenView
extends Node3D
## Presentation of a placed Warden. Holds no gameplay rules.
##
## Expects a child Node3D named "Model" holding the visible geometry.

const SUMMON_DURATION: float = 0.35
const CHARGE_RING_SHADER: Shader = preload("res://src/vfx/charge_ring.gdshader")
const CHARGE_RING_SIZE: float = 2.3

var unit_id: int = 0
## Merge rank shown on the badge (set before the view enters the tree).
var rank: int = 1
## Affinity colour for the aura ring under the Warden.
var aura_color: Color = Color.WHITE

## Badge colours by rank (1 to 7), so higher ranks stand out.
const RANK_COLORS: Array[Color] = [
	Color(0.95, 0.93, 0.88), Color(0.55, 0.95, 0.5), Color(0.45, 0.75, 1.0),
	Color(0.8, 0.55, 1.0), Color(1.0, 0.65, 0.25), Color(1.0, 0.4, 0.35), Color(1.0, 0.85, 0.3),
]
const BADGE_HEIGHT: float = 2.7

var _badge: Label3D
var _aura: MeshInstance3D

var _selection_ring: MeshInstance3D
var _model: Node3D
var _charge_ring: MeshInstance3D
var _charge_material: ShaderMaterial
var _charge: float = -1.0
var _ready_state: bool = false
var _attack_tween: Tween


func _ready() -> void:
	_model = get_node_or_null("Model") as Node3D
	_selection_ring = _build_selection_ring()
	add_child(_selection_ring)
	_selection_ring.visible = false
	_build_charge_ring()
	_build_aura()
	_build_badge()


func set_selected(selected: bool) -> void:
	_selection_ring.visible = selected


func is_selected() -> bool:
	return _selection_ring.visible


## Pop-in animation when summoned.
func play_summon() -> void:
	if _model == null:
		return
	_model.scale = Vector3(0.2, 0.2, 0.2)
	var tween := create_tween()
	tween.tween_property(_model, "scale", Vector3.ONE, SUMMON_DURATION) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Shows ability charge (0..1) on the ring under the Warden.
func set_charge(fraction: float, ready: bool, color: Color) -> void:
	if is_equal_approx(fraction, _charge) and ready == _ready_state:
		return
	_charge = fraction
	_ready_state = ready
	_charge_material.set_shader_parameter("fill", fraction)
	_charge_material.set_shader_parameter("ready", 1.0 if ready else 0.0)
	_charge_material.set_shader_parameter("ring_color", color)


func get_charge() -> float:
	return _charge


func is_ability_ready() -> bool:
	return _ready_state


## Small recoil when the Warden attacks.
func play_attack() -> void:
	if _model == null:
		return
	if _attack_tween != null and _attack_tween.is_running():
		return
	_attack_tween = create_tween()
	_attack_tween.tween_property(_model, "scale", Vector3(1.08, 0.92, 1.08), 0.05)
	_attack_tween.tween_property(_model, "scale", Vector3.ONE, 0.1)


func get_rank_text() -> String:
	return _badge.text


func _build_badge() -> void:
	# A gold-rimmed medallion behind the rank number. Drawn as a texture
	# rather than a font glyph so it looks the same on every platform.
	var medallion := Sprite3D.new()
	medallion.name = "RankMedallion"
	medallion.texture = _medallion_texture()
	medallion.pixel_size = 0.0115
	medallion.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	medallion.no_depth_test = true
	medallion.render_priority = 1
	medallion.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	medallion.position = Vector3(0.0, BADGE_HEIGHT, 0.0)
	medallion.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(medallion)
	_badge = Label3D.new()
	_badge.name = "RankBadge"
	_badge.text = str(rank)
	_badge.render_priority = 3
	_badge.outline_render_priority = 2
	_badge.font_size = 84
	_badge.outline_size = 10
	_badge.pixel_size = 0.011
	_badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_badge.no_depth_test = true
	_badge.modulate = RANK_COLORS[clampi(rank - 1, 0, RANK_COLORS.size() - 1)]
	_badge.outline_modulate = Color(0.16, 0.1, 0.04, 0.95)
	_badge.position = Vector3(0.0, BADGE_HEIGHT, 0.0)
	_badge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_badge)


static var _medallion_cache: ImageTexture


## A dark bronze disc with a gold rim, built once and shared by every badge.
static func _medallion_texture() -> ImageTexture:
	if _medallion_cache != null:
		return _medallion_cache
	var size := 128
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var center := Vector2(size, size) * 0.5
	var radius := size * 0.5 - 1.0
	for y in size:
		for x in size:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(center)
			var alpha := clampf(radius - d, 0.0, 1.0)
			if alpha <= 0.0:
				continue
			var colour := Color(0.24, 0.15, 0.06)
			if d > radius - 12.0:
				colour = Color(0.95, 0.75, 0.32)
			elif d > radius - 16.0:
				colour = Color(0.55, 0.38, 0.14)
			colour.a = alpha
			image.set_pixel(x, y, colour)
	image.generate_mipmaps()
	_medallion_cache = ImageTexture.create_from_image(image)
	return _medallion_cache


## A soft glowing disc of the Warden's affinity under its feet; brighter at
## higher ranks.
func _build_aura() -> void:
	var disc := CylinderMesh.new()
	disc.top_radius = 0.95
	disc.bottom_radius = 0.95
	disc.height = 0.01
	disc.radial_segments = 32
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.albedo_color = Color(aura_color, clampf(0.12 + 0.05 * rank, 0.15, 0.5))
	_aura = MeshInstance3D.new()
	_aura.name = "Aura"
	_aura.mesh = disc
	_aura.material_override = material
	_aura.position = Vector3(0.0, 0.02, 0.0)
	_aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_aura)


func _build_charge_ring() -> void:
	var quad := PlaneMesh.new()
	quad.size = Vector2(CHARGE_RING_SIZE, CHARGE_RING_SIZE)
	_charge_material = ShaderMaterial.new()
	_charge_material.shader = CHARGE_RING_SHADER
	_charge_ring = MeshInstance3D.new()
	_charge_ring.name = "ChargeRing"
	_charge_ring.mesh = quad
	_charge_ring.material_override = _charge_material
	_charge_ring.position = Vector3(0.0, 0.03, 0.0)
	_charge_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_charge_ring)
	set_charge(0.0, false, Color.WHITE)


func _build_selection_ring() -> MeshInstance3D:
	var torus := TorusMesh.new()
	torus.inner_radius = 0.82
	torus.outer_radius = 0.95
	torus.rings = 32
	var ring := MeshInstance3D.new()
	ring.name = "SelectionRing"
	ring.mesh = torus
	ring.position = Vector3(0.0, 0.05, 0.0)
	ring.material_override = PlaceholderMaterials.make_overlay(Color(1.0, 0.95, 0.6))
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return ring
