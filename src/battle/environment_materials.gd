class_name EnvironmentMaterials
extends RefCounted
## Materials for the floating-island battlefield, built from the procedural
## textures in assets/environment/island/ (see
## tools/build_environment_textures.gd). Interim environment art:
## production textures replace these in Stage 9.

const DIR: String = "res://assets/environment/island/"

enum Surface { GRASS, COBBLE, GOLD_STONE, MARBLE, ROCK }

const FILES: Dictionary = {
	Surface.GRASS: "grass",
	Surface.COBBLE: "cobblestone",
	Surface.GOLD_STONE: "gold_stone",
	Surface.MARBLE: "marble",
	Surface.ROCK: "cliff_rock",
}

static var _cache: Dictionary = {}


## A lit, textured material. With triplanar on, the texture is projected
## (in world space when world_space is true) so any shape gets even texel
## density. scale: texture repeats per metre (triplanar) or per UV unit.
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
	material.roughness = 0.9
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if surface == Surface.MARBLE:
		material.roughness = 0.45
	elif surface == Surface.GOLD_STONE:
		material.roughness = 0.6
		material.metallic = 0.15
	if triplanar:
		material.uv1_triplanar = true
		material.uv1_world_triplanar = world_space
		material.uv1_scale = Vector3.ONE * scale
	else:
		material.uv1_scale = Vector3(scale, scale, 1.0)
	_cache[key] = material
	return material


## A glowing material for crystals, runes and Rift energy.
static func glow(color: Color, energy: float) -> StandardMaterial3D:
	var key := "glow_%s_%s" % [color.to_html(), energy]
	if _cache.has(key):
		return _cache[key]
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	material.roughness = 0.2
	_cache[key] = material
	return material


## Billboard-free, double-sided cut-out material for grass tufts.
static func grass_tuft() -> StandardMaterial3D:
	if _cache.has("tuft"):
		return _cache["tuft"]
	var material := StandardMaterial3D.new()
	material.albedo_texture = load(DIR + "grass_tuft.png") as Texture2D
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	material.alpha_scissor_threshold = 0.4
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 1.0
	_cache["tuft"] = material
	return material
