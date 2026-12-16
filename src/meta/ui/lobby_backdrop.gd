class_name LobbyBackdrop
extends Control
## The lobby's living background: the animated daytime sky (lobby_sky shader),
## the arena's floating island (pre-rendered by tools/render_lobby_backdrop.gd)
## gently bobbing in the middle, drifting cloud banks and rising sparkles.
## With `still` (reduce motion) nothing moves.

const ISLAND := "res://assets/ui/menu/lobby_island.png"
const SKY_SHADER: Shader = preload("res://src/vfx/lobby_sky.gdshader")
const MOTES := 36

## Where the island sits, as a fraction of the height (its centre).
var island_center: float = 0.5
## Island width as a fraction of the backdrop's width.
var island_width: float = 1.08
var still: bool = false

var _sky: ColorRect
var _island: TextureRect
var _time: float = 0.0
var _motes: Array[Vector4] = []  # x, y phase, speed, size


func _init(reduce_motion: bool = false) -> void:
	still = reduce_motion
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sky = ColorRect.new()
	_sky.name = "Sky"
	_sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = SKY_SHADER
	material.set_shader_parameter("motion", 0.0 if still else 1.0)
	_sky.material = material
	add_child(_sky)
	_sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if ResourceLoader.exists(ISLAND):
		_island = TextureRect.new()
		_island.name = "Island"
		_island.texture = load(ISLAND) as Texture2D
		_island.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_island.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_island.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_island)
	# A light parchment veil over the sky behind text-heavy pages.
	var veil := ColorRect.new()
	veil.name = "Veil"
	veil.color = Color(1.0, 0.97, 0.88, 0.55)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.modulate.a = 0.0
	add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for i in MOTES:
		_motes.append(Vector4(rng.randf(), rng.randf(), rng.randf_range(0.015, 0.05), rng.randf_range(1.5, 3.5)))
	resized.connect(_layout)
	_layout()


## Centres the island on a point (the featured unit's feet), in this
## backdrop's coordinates.
func set_island_center_y(y: float) -> void:
	if size.y > 0.0:
		island_center = clampf(y / size.y, 0.2, 0.8)
		_layout()


func _layout() -> void:
	(_sky.material as ShaderMaterial).set_shader_parameter("aspect", size.x / maxf(size.y, 1.0))
	if _island != null:
		var tex := _island.texture.get_size()
		var w := minf(size.x * island_width, size.y * 0.9)
		var h := w * tex.y / tex.x
		_island.size = Vector2(w, h)
		_island.position = Vector2((size.x - w) * 0.5, size.y * island_center - h * 0.5)
	queue_redraw()


func _process(delta: float) -> void:
	if still or not is_visible_in_tree():
		return
	_time += delta
	if _island != null:
		var h := _island.size.y
		_island.position.y = size.y * island_center - h * 0.5 + sin(_time * 0.6) * 6.0
	queue_redraw()


func _draw() -> void:
	# Mist banks drifting below the island.
	for i in 5:
		var x := fposmod(i * 0.27 + _time * (0.008 + i * 0.002), 1.4) - 0.2
		var y := island_center + 0.22 + 0.05 * (i % 3)
		var c := Vector2(x * size.x, y * size.y)
		for k in 4:
			draw_circle(c + Vector2(k * 46.0 - 70.0, sin(k + i) * 10.0), 60.0 - k * 6.0, Color(1.0, 1.0, 1.0, 0.09))
	# Motes rising and fading.
	for m in _motes:
		var y := fposmod(m.y - _time * m.z, 1.0)
		var x := m.x + sin(_time * 0.7 + m.y * 20.0) * 0.012
		var fade := sin(y * PI)
		var color := Color(1.0, 0.86, 0.35) if int(m.w * 10.0) % 3 == 0 else (Color("b45cff") if int(m.w * 10.0) % 3 == 1 else Color(1, 1, 1))
		var at := Vector2(x * size.x, y * size.y)
		draw_circle(at, m.w * 2.6, Color(color, 0.08 * fade))
		draw_circle(at, m.w * 0.8, Color(color, 0.75 * fade))
