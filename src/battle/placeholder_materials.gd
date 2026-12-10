class_name PlaceholderMaterials
extends RefCounted
## Builds materials for original placeholder art.
##
## Every placeholder material carries a faint checker pattern (triplanar), so
## placeholder geometry can never be mistaken for finished art.

const CHECKER_PATH: String = "res://assets/placeholder/textures/ph_checker.png"

static var _checker: Texture2D


static func make(color: Color, emission_energy: float = 0.0, roughness: float = 0.75) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.albedo_texture = _get_checker()
	material.uv1_triplanar = true
	material.uv1_scale = Vector3(2.0, 2.0, 2.0)
	material.roughness = roughness
	if emission_energy > 0.0:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = emission_energy
	return material


## Unshaded, optionally transparent material for overlays such as highlights.
static func make_overlay(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	if color.a < 1.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return material


static func _get_checker() -> Texture2D:
	if _checker == null and ResourceLoader.exists(CHECKER_PATH):
		_checker = load(CHECKER_PATH) as Texture2D
	return _checker
