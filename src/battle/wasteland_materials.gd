class_name WastelandMaterials
extends RefCounted
## Materials for the post-apocalyptic battlefield, built from the procedural
## textures in assets/environment/wasteland/ (see
## tools/build_wasteland_textures.gd). Interim environment art: production
## textures replace these in Stage 9.

const DIR: String = "res://assets/environment/wasteland/"

enum Surface { GROUND, ASPHALT, RUST, CONCRETE }

const FILES: Dictionary = {
	Surface.GROUND: "ground",
	Surface.ASPHALT: "asphalt",
	Surface.RUST: "rust_metal",
	Surface.CONCRETE: "concrete",
}

static var _cache: Dictionary = {}


## A lit, textured material. Triplanar mapping (world-space when
## world_space is true) so props of any size get evenly scaled texture.
## scale: texture repeats per metre.
static func make(surface: Surface, tint: Color = Color.WHITE, scale: float = 0.5, world_space: bool = false, triplanar: bool = true) -> StandardMaterial3D:
	var key := "%d_%s_%s_%s_%s" % [surface, tint.to_html(), scale, world_space, triplanar]
	if _cache.has(key):
		return _cache[key]
	var file: String = FILES[surface]
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.albedo_texture = load(DIR + file + ".png") as Texture2D
	material.normal_enabled = true
	material.normal_texture = load(DIR + file + "_normal.png") as Texture2D
	material.normal_scale = 1.0
	material.roughness = 0.95
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if surface == Surface.RUST:
		material.metallic = 0.35
		material.roughness = 0.8
	if triplanar:
		material.uv1_triplanar = true
		material.uv1_world_triplanar = world_space
		material.uv1_scale = Vector3.ONE * scale
	else:
		material.uv1_scale = Vector3(scale, scale, 1.0)
	_cache[key] = material
	return material


## A glowing material for Rift energy, lights and embers.
static func glow(color: Color, energy: float) -> StandardMaterial3D:
	var key := "glow_%s_%s" % [color.to_html(), energy]
	if _cache.has(key):
		return _cache[key]
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	_cache[key] = material
	return material
