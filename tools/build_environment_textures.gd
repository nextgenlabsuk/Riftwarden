extends SceneTree
## Generates the procedural floating-island textures in
## assets/environment/island/.
##
## Usage: godot --headless --path . -s res://tools/build_environment_textures.gd
## Every texture is made from seeded noise and simple geometry, so the
## output is original and repeatable. Interim environment art: production
## textures replace these in Stage 9 (see docs/ART_ASSET_PLAN.md).

const OUT: String = "res://assets/environment/island/"
const SIZE: int = 512


func _initialize() -> void:
	_grass()
	_cobblestone()
	_gold_stone()
	_marble()
	_cliff_rock()
	_grass_tuft()
	print("Island textures written to ", OUT)
	quit()


func _noise(seed_value: int, frequency: float, octaves: int = 4) -> Image:
	var n := FastNoiseLite.new()
	n.seed = seed_value
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = frequency
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = octaves
	return n.get_seamless_image(SIZE, SIZE, false, false, 0.1, true)


func _cells(seed_value: int, frequency: float, return_type: FastNoiseLite.CellularReturnType, jitter: float = 0.9) -> Image:
	var n := FastNoiseLite.new()
	n.seed = seed_value
	n.noise_type = FastNoiseLite.TYPE_CELLULAR
	n.frequency = frequency
	n.fractal_type = FastNoiseLite.FRACTAL_NONE
	n.cellular_jitter = jitter
	n.cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN
	n.cellular_return_type = return_type
	return n.get_seamless_image(SIZE, SIZE, false, false, 0.1, true)


func _v(img: Image, x: int, y: int) -> float:
	return img.get_pixel(x, y).r


func _save(albedo: Image, height: Image, name: String, bump: float) -> void:
	albedo.save_png(OUT + name + ".png")
	var normal := height.duplicate() as Image
	normal.convert(Image.FORMAT_RGBA8)
	normal.bump_map_to_normal_map(bump)
	normal.save_png(OUT + name + "_normal.png")


func _grass() -> void:
	var base := _noise(101, 0.006, 5)
	var blades := _noise(102, 0.09, 2)
	var dirt := _noise(103, 0.01, 4)
	var albedo := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	var height := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	var deep := Color(0.16, 0.36, 0.12)
	var bright := Color(0.38, 0.62, 0.2)
	var moss := Color(0.3, 0.45, 0.14)
	var soil := Color(0.4, 0.3, 0.18)
	for y in SIZE:
		for x in SIZE:
			var b := _v(base, x, y)
			var g := _v(blades, x, y)
			# Short vertical strokes read as grass blades.
			var stroke := _v(blades, x, (y / 3) % SIZE)
			var c := deep.lerp(bright, b).lerp(moss, smoothstep(0.4, 0.7, g) * 0.4)
			c = c * (0.82 + 0.35 * stroke)
			var bare := smoothstep(0.72, 0.85, _v(dirt, x, y))
			c = c.lerp(soil * (0.85 + 0.3 * g), bare * 0.8)
			albedo.set_pixel(x, y, c)
			var h := 0.5 + 0.3 * stroke + 0.1 * b - 0.2 * bare
			height.set_pixel(x, y, Color(h, h, h))
	_save(albedo, height, "grass", 2.0)


func _cobblestone() -> void:
	var edge := _cells(201, 0.022, FastNoiseLite.RETURN_DISTANCE2_SUB)
	var cell := _cells(201, 0.022, FastNoiseLite.RETURN_CELL_VALUE)
	var grit := _noise(202, 0.1, 2)
	var wear := _noise(203, 0.012, 3)
	var albedo := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	var height := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	var mortar := Color(0.2, 0.17, 0.13)
	for y in SIZE:
		for x in SIZE:
			var e := _v(edge, x, y)
			var stone := _v(cell, x, y)
			var g := _v(grit, x, y)
			var w := _v(wear, x, y)
			var seam := smoothstep(0.06, 0.0, e)
			var bevel := smoothstep(0.0, 0.25, e)
			var tone := 0.48 + 0.22 * stone
			var c := Color(tone * 1.02, tone * 0.95, tone * 0.85)
			c = c.lerp(Color(0.55, 0.47, 0.34), stone * 0.35)
			c = c * (0.85 + 0.25 * g) * (0.8 + 0.2 * bevel)
			# Moss creeping into the joints in damp patches.
			c = c.lerp(Color(0.24, 0.36, 0.14), smoothstep(0.1, 0.0, e) * smoothstep(0.55, 0.8, w) * 0.8)
			c = c.lerp(mortar, seam * 0.9)
			albedo.set_pixel(x, y, c)
			var h := 0.25 + 0.6 * bevel + 0.1 * g - 0.3 * seam
			height.set_pixel(x, y, Color(h, h, h))
	_save(albedo, height, "cobblestone", 5.0)


func _gold_stone() -> void:
	var grit := _noise(301, 0.08, 3)
	var tone := _noise(302, 0.01, 4)
	var albedo := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	var height := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	var ochre := Color(0.78, 0.6, 0.3)
	var deep := Color(0.52, 0.37, 0.16)
	var block_w := 128
	var block_h := 64
	for y in SIZE:
		for x in SIZE:
			var row := y / block_h
			var bx := (x + (block_w / 2 if row % 2 == 1 else 0)) % block_w
			var by := y % block_h
			var edge_d := minf(minf(bx, block_w - bx), minf(by, block_h - by))
			var bevel := smoothstep(0.0, 7.0, edge_d)
			var g := _v(grit, x, y)
			var t := _v(tone, x, y)
			var c := deep.lerp(ochre, 0.45 + 0.4 * t) * (0.85 + 0.25 * g)
			# Carved diamond in each block, with a gilded inlay line.
			var dx := absf(bx - block_w * 0.5) / (block_w * 0.32)
			var dy := absf(by - block_h * 0.5) / (block_h * 0.34)
			var diamond := dx + dy
			var groove := smoothstep(0.1, 0.0, absf(diamond - 0.85))
			var inlay := smoothstep(0.05, 0.0, absf(diamond - 0.85))
			c = c * (1.0 - 0.35 * groove)
			c = c.lerp(Color(1.0, 0.85, 0.42), inlay * 0.6)
			c = c * (0.55 + 0.45 * bevel)
			albedo.set_pixel(x, y, c)
			var h := 0.3 + 0.55 * bevel - 0.25 * groove + 0.08 * g
			height.set_pixel(x, y, Color(h, h, h))
	_save(albedo, height, "gold_stone", 4.0)


func _marble() -> void:
	var warp := _noise(401, 0.006, 5)
	var fine := _noise(402, 0.05, 3)
	var albedo := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	var height := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	var cream := Color(0.93, 0.9, 0.84)
	var vein := Color(0.55, 0.5, 0.48)
	var gold := Color(0.85, 0.66, 0.32)
	for y in SIZE:
		for x in SIZE:
			var w := _v(warp, x, y)
			var f := _v(fine, x, y)
			var line := absf(sin((float(x) + float(y) * 0.6) * 0.018 + w * 9.0))
			var veins := smoothstep(0.12, 0.0, line)
			var c := cream * (0.92 + 0.1 * f)
			c = c.lerp(vein, veins * 0.6)
			c = c.lerp(gold, smoothstep(0.04, 0.0, line) * smoothstep(0.6, 0.8, w) * 0.7)
			# One tile per texture: bevelled edge and a thin gold trim.
			var edge_d := float(mini(mini(x, SIZE - 1 - x), mini(y, SIZE - 1 - y)))
			var bevel := smoothstep(0.0, 18.0, edge_d)
			var trim := smoothstep(4.0, 0.0, absf(edge_d - 26.0))
			c = c.lerp(gold, trim * 0.75)
			c = c * (0.6 + 0.4 * bevel)
			albedo.set_pixel(x, y, c)
			var h := 0.35 + 0.55 * bevel - 0.1 * veins - 0.15 * trim
			height.set_pixel(x, y, Color(h, h, h))
	_save(albedo, height, "marble", 3.0)


func _cliff_rock() -> void:
	var strata := _noise(501, 0.008, 5)
	var grit := _noise(502, 0.07, 3)
	var cracks := _cells(503, 0.015, FastNoiseLite.RETURN_DISTANCE2_SUB)
	var albedo := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	var height := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	for y in SIZE:
		for x in SIZE:
			var s := _v(strata, x, y)
			var band := 0.5 + 0.5 * sin(float(y) * 0.06 + s * 6.0)
			var g := _v(grit, x, y)
			var crack := smoothstep(0.05, 0.0, _v(cracks, x, y))
			var c := Color(0.36, 0.32, 0.36).lerp(Color(0.55, 0.48, 0.44), band * 0.6 + g * 0.3)
			c = c.lerp(Color(0.12, 0.1, 0.12), crack * 0.8)
			albedo.set_pixel(x, y, c)
			var h := 0.4 + 0.3 * band + 0.2 * g - 0.5 * crack
			height.set_pixel(x, y, Color(h, h, h))
	_save(albedo, height, "cliff_rock", 4.0)


## A transparent sprite of grass blades for the tufts scattered on the island.
func _grass_tuft() -> void:
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 601
	for blade in 26:
		var base_x := rng.randf_range(18.0, 110.0)
		var lean := rng.randf_range(-22.0, 22.0)
		var tall := rng.randf_range(55.0, 120.0)
		var width := rng.randf_range(3.0, 6.0)
		var color := Color(0.2, 0.45, 0.14).lerp(Color(0.5, 0.75, 0.25), rng.randf())
		for step in int(tall):
			var t := float(step) / tall
			var cx := base_x + lean * t * t
			var w := width * (1.0 - t)
			var py := size - 1 - step
			if py < 0:
				break
			for px in range(int(cx - w), int(cx + w) + 1):
				if px >= 0 and px < size:
					img.set_pixel(px, py, color.lightened(t * 0.3))
	img.save_png(OUT + "grass_tuft.png")
