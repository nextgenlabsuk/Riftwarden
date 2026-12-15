extends SceneTree
## Generates the procedural wasteland textures in assets/environment/wasteland/.
##
## Usage: godot --headless --path . -s res://tools/build_wasteland_textures.gd
## Every texture is made from seeded noise, so the output is original and
## repeatable. These are interim environment textures: production art
## replaces them in Stage 9 (see docs/ART_ASSET_PLAN.md).

const OUT: String = "res://assets/environment/wasteland/"
const SIZE: int = 512


func _initialize() -> void:
	_ground()
	_asphalt()
	_rust_metal()
	_concrete()
	print("Wasteland textures written to ", OUT)
	quit()


func _noise(seed_value: int, frequency: float, octaves: int = 4, type: FastNoiseLite.NoiseType = FastNoiseLite.TYPE_SIMPLEX_SMOOTH) -> Image:
	var n := FastNoiseLite.new()
	n.seed = seed_value
	n.noise_type = type
	n.frequency = frequency
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = octaves
	return n.get_seamless_image(SIZE, SIZE, false, false, 0.1, true)


## Bright lines along cell borders: cracks.
func _cracks(seed_value: int, frequency: float) -> Image:
	var n := FastNoiseLite.new()
	n.seed = seed_value
	n.noise_type = FastNoiseLite.TYPE_CELLULAR
	n.frequency = frequency
	n.fractal_type = FastNoiseLite.FRACTAL_NONE
	n.cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN
	n.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	n.domain_warp_enabled = true
	n.domain_warp_amplitude = 18.0
	n.domain_warp_frequency = 0.02
	return n.get_seamless_image(SIZE, SIZE, false, false, 0.1, true)


func _v(img: Image, x: int, y: int) -> float:
	return img.get_pixel(x, y).r


func _save(albedo: Image, height: Image, name: String, bump: float) -> void:
	albedo.save_png(OUT + name + ".png")
	var normal := height.duplicate() as Image
	normal.convert(Image.FORMAT_RGBA8)
	normal.bump_map_to_normal_map(bump)
	normal.save_png(OUT + name + "_normal.png")


func _ground() -> void:
	var base := _noise(11, 0.004, 5)
	var grit := _noise(12, 0.05, 2)
	var cracks := _cracks(13, 0.012)
	var albedo := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	var height := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	var dry := Color(0.56, 0.45, 0.32)
	var dark := Color(0.34, 0.27, 0.2)
	var ash := Color(0.42, 0.4, 0.37)
	for y in SIZE:
		for x in SIZE:
			var b := _v(base, x, y)
			var g := _v(grit, x, y)
			var crack := smoothstep(0.08, 0.0, _v(cracks, x, y))
			var c := dark.lerp(dry, b).lerp(ash, smoothstep(0.55, 0.85, 1.0 - b) * 0.5)
			c = c * (0.88 + 0.24 * g)
			c = c.lerp(Color(0.14, 0.1, 0.07), crack * 0.85)
			albedo.set_pixel(x, y, c)
			var h := 0.55 + 0.25 * g + 0.2 * b - 0.6 * crack
			height.set_pixel(x, y, Color(h, h, h))
	_save(albedo, height, "ground", 3.0)


func _asphalt() -> void:
	var base := _noise(21, 0.01, 4)
	var grit := _noise(22, 0.12, 2)
	var cracks := _cracks(23, 0.005)
	var patches := _noise(24, 0.006, 3)
	var albedo := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	var height := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	for y in SIZE:
		for x in SIZE:
			var g := _v(grit, x, y)
			var b := _v(base, x, y)
			var crack := smoothstep(0.035, 0.0, _v(cracks, x, y))
			var v := 0.17 + 0.08 * b + 0.06 * g
			var c := Color(v, v * 0.97, v * 0.93)
			# Sand drifting over the road.
			var sand := smoothstep(0.68, 0.92, _v(patches, x, y))
			c = c.lerp(Color(0.5, 0.41, 0.3), sand * 0.55)
			# Faded, broken centre line (u runs across the road, v along it).
			var u := float(x) / SIZE
			var along := float(y) / SIZE
			var stripe := smoothstep(0.03, 0.02, absf(u - 0.5)) * (1.0 if fmod(along * 2.0, 1.0) >= 0.5 else 0.0)
			stripe *= smoothstep(0.25, 0.5, b) * (1.0 - sand)
			c = c.lerp(Color(0.78, 0.62, 0.22), stripe * 0.65)
			c = c.lerp(Color(0.05, 0.05, 0.05), crack * 0.8)
			albedo.set_pixel(x, y, c)
			var h := 0.5 + 0.3 * g - 0.5 * crack + 0.15 * sand
			height.set_pixel(x, y, Color(h, h, h))
	_save(albedo, height, "asphalt", 2.0)


func _rust_metal() -> void:
	var rust := _noise(31, 0.008, 5)
	var pits := _noise(32, 0.09, 3)
	var streak := _noise(33, 0.02, 3)
	var albedo := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	var height := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	var steel := Color(0.42, 0.41, 0.4)
	var rust_light := Color(0.62, 0.32, 0.14)
	var rust_dark := Color(0.3, 0.14, 0.07)
	var plate := 128
	for y in SIZE:
		for x in SIZE:
			var r := _v(rust, x, y)
			var p := _v(pits, x, y)
			# Vertical streaks: sample the streak noise stretched along y.
			var s := _v(streak, x, (y / 6) % SIZE)
			var amount := smoothstep(0.42, 0.85, r * 0.75 + s * 0.35) * 0.85
			var c := steel * (0.85 + 0.3 * p)
			c = c.lerp(rust_dark.lerp(rust_light, 0.3 + 0.5 * p), amount)
			# Plate seams and rivets.
			var px := x % plate
			var py := y % plate
			var seam := 1.0 if px < 3 or py < 3 else 0.0
			var rivet := 0.0
			for corner: Vector2i in [Vector2i(12, 12), Vector2i(plate - 12, 12), Vector2i(12, plate - 12), Vector2i(plate - 12, plate - 12)]:
				var d := Vector2(px - corner.x, py - corner.y).length()
				rivet = maxf(rivet, smoothstep(5.0, 3.0, d))
			c = c.lerp(Color(0.12, 0.09, 0.07), seam * 0.8)
			c = c.lerp(steel * 1.25, rivet * (1.0 - amount * 0.5))
			albedo.set_pixel(x, y, c)
			var h := 0.6 + 0.15 * p - 0.25 * amount * (1.0 - p) - 0.5 * seam + 0.35 * rivet
			height.set_pixel(x, y, Color(h, h, h))
	_save(albedo, height, "rust_metal", 4.0)


func _concrete() -> void:
	var base := _noise(41, 0.006, 5)
	var grit := _noise(42, 0.15, 2)
	var stain := _noise(43, 0.01, 4)
	var cracks := _cracks(44, 0.008)
	var albedo := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	var height := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	for y in SIZE:
		for x in SIZE:
			var b := _v(base, x, y)
			var g := _v(grit, x, y)
			var st := smoothstep(0.55, 0.85, _v(stain, x, y))
			var crack := smoothstep(0.05, 0.0, _v(cracks, x, y)) * smoothstep(0.4, 0.6, b)
			var v := 0.46 + 0.12 * b + 0.08 * g
			var c := Color(v, v * 0.98, v * 0.94)
			c = c.lerp(Color(0.24, 0.2, 0.16), st * 0.6)
			c = c.lerp(Color(0.1, 0.09, 0.08), crack * 0.85)
			albedo.set_pixel(x, y, c)
			var h := 0.55 + 0.2 * g + 0.1 * b - 0.6 * crack
			height.set_pixel(x, y, Color(h, h, h))
	_save(albedo, height, "concrete", 2.5)
