extends SceneTree
## Regenerates the original placeholder assets in assets/placeholder/.
##
## Usage: godot --headless --path . -s res://tools/build_placeholders.gd
## Placeholders are composed from primitive meshes so each Warden has a
## distinct silhouette. Edit the PARTS tables below and re-run to change them.

const OUT_DIR: String = "res://assets/placeholder/wardens/"
const ENEMY_OUT_DIR: String = "res://assets/placeholder/enemies/"
const CHECKER_PATH: String = "res://assets/placeholder/textures/ph_checker.png"

# Part: [mesh, params, position, rotation_degrees, colour, emission]
# mesh: cyl [top_r, bottom_r, height] | sphere [r] | box [x, y, z]
#       prism [x, y, z] | torus [inner, outer] | capsule [r, height]
const PARTS: Dictionary = {
	"pyra": {
		"base": Color(0.55, 0.2, 0.08),
		"parts": [
			["cyl", [0.16, 0.52, 1.1], Vector3(0, 0.67, 0), Vector3.ZERO, Color(0.78, 0.25, 0.1), 0.0],
			["sphere", [0.2], Vector3(0, 1.38, 0), Vector3.ZERO, Color(0.95, 0.8, 0.65), 0.0],
			["cyl", [0.0, 0.26, 0.45], Vector3(0, 1.62, -0.03), Vector3(-12, 0, 0), Color(0.6, 0.15, 0.06), 0.0],
			["cyl", [0.0, 0.14, 0.5], Vector3(-0.32, 1.12, 0), Vector3(0, 0, 35), Color(0.9, 0.35, 0.1), 0.0],
			["cyl", [0.0, 0.14, 0.5], Vector3(0.32, 1.12, 0), Vector3(0, 0, -35), Color(0.9, 0.35, 0.1), 0.0],
			["sphere", [0.2], Vector3(0.6, 1.3, 0.1), Vector3.ZERO, Color(1.0, 0.55, 0.15), 3.0],
			["cyl", [0.0, 0.13, 0.38], Vector3(0.6, 1.58, 0.1), Vector3.ZERO, Color(1.0, 0.75, 0.25), 3.0],
		],
	},
	"glacien": {
		"base": Color(0.2, 0.4, 0.55),
		"parts": [
			["prism", [0.95, 1.3, 0.6], Vector3(0, 0.77, 0), Vector3(0, 0, 180), Color(0.6, 0.85, 0.95), 0.0],
			["box", [0.34, 0.34, 0.34], Vector3(0, 1.58, 0), Vector3(45, 0, 45), Color(0.85, 0.95, 1.0), 0.0],
			["prism", [0.32, 0.95, 0.28], Vector3(-0.52, 1.42, 0), Vector3(0, 0, 22), Color(0.55, 0.9, 1.0), 0.6],
			["prism", [0.28, 0.8, 0.26], Vector3(0.5, 1.38, 0), Vector3(0, 0, -25), Color(0.55, 0.9, 1.0), 0.6],
			["cyl", [0.04, 0.04, 1.7], Vector3(0.72, 0.9, 0.25), Vector3.ZERO, Color(0.75, 0.8, 0.85), 0.0],
			["prism", [0.22, 0.4, 0.22], Vector3(0.72, 1.92, 0.25), Vector3.ZERO, Color(0.7, 0.95, 1.0), 2.0],
		],
	},
	"volt": {
		"base": Color(0.3, 0.18, 0.5),
		"parts": [
			["capsule", [0.2, 1.3], Vector3(0, 0.8, 0), Vector3.ZERO, Color(0.45, 0.3, 0.75), 0.0],
			["sphere", [0.17], Vector3(0, 1.6, 0), Vector3.ZERO, Color(0.9, 0.85, 0.95), 0.0],
			["prism", [0.16, 0.45, 0.1], Vector3(0.08, 1.85, 0), Vector3(0, 0, -25), Color(1.0, 0.9, 0.3), 1.5],
			["torus", [0.55, 0.64], Vector3(0, 1.05, 0), Vector3(70, 0, 15), Color(1.0, 0.9, 0.3), 2.5],
			["sphere", [0.09], Vector3(0.62, 1.35, 0.1), Vector3.ZERO, Color(0.75, 0.6, 1.0), 3.0],
			["sphere", [0.09], Vector3(-0.58, 0.85, 0.15), Vector3.ZERO, Color(0.75, 0.6, 1.0), 3.0],
			["sphere", [0.09], Vector3(0.1, 1.2, -0.6), Vector3.ZERO, Color(0.75, 0.6, 1.0), 3.0],
		],
	},
	"thorn": {
		"base": Color(0.22, 0.35, 0.15),
		"parts": [
			["capsule", [0.42, 1.05], Vector3(0, 0.62, 0), Vector3.ZERO, Color(0.4, 0.3, 0.2), 0.0],
			["sphere", [0.25], Vector3(0, 1.25, 0.05), Vector3.ZERO, Color(0.45, 0.65, 0.3), 0.0],
			["cyl", [0.03, 0.06, 0.6], Vector3(-0.22, 1.62, 0), Vector3(0, 0, 30), Color(0.45, 0.32, 0.18), 0.0],
			["cyl", [0.03, 0.06, 0.6], Vector3(0.22, 1.62, 0), Vector3(0, 0, -30), Color(0.45, 0.32, 0.18), 0.0],
			["cyl", [0.02, 0.04, 0.35], Vector3(-0.38, 1.82, 0), Vector3(0, 0, 70), Color(0.45, 0.32, 0.18), 0.0],
			["cyl", [0.02, 0.04, 0.35], Vector3(0.38, 1.82, 0), Vector3(0, 0, -70), Color(0.45, 0.32, 0.18), 0.0],
			["cyl", [0.0, 0.26, 0.55], Vector3(-0.3, 0.95, -0.35), Vector3(-40, 0, 20), Color(0.35, 0.7, 0.25), 0.0],
			["cyl", [0.0, 0.26, 0.55], Vector3(0.3, 0.95, -0.35), Vector3(-40, 0, -20), Color(0.35, 0.7, 0.25), 0.0],
			["cyl", [0.0, 0.22, 0.5], Vector3(0, 1.15, -0.42), Vector3(-50, 0, 0), Color(0.4, 0.78, 0.3), 0.0],
		],
	},
	"aegis": {
		"base": Color(0.45, 0.38, 0.2),
		"parts": [
			["box", [0.22, 0.6, 0.26], Vector3(-0.2, 0.42, 0), Vector3.ZERO, Color(0.55, 0.58, 0.62), 0.0],
			["box", [0.22, 0.6, 0.26], Vector3(0.2, 0.42, 0), Vector3.ZERO, Color(0.55, 0.58, 0.62), 0.0],
			["box", [0.9, 0.75, 0.55], Vector3(0, 1.08, 0), Vector3.ZERO, Color(0.68, 0.7, 0.74), 0.0],
			["box", [0.38, 0.4, 0.38], Vector3(0, 1.66, 0), Vector3.ZERO, Color(0.75, 0.66, 0.4), 0.0],
			["prism", [0.08, 0.3, 0.4], Vector3(0, 1.98, 0), Vector3.ZERO, Color(0.95, 0.8, 0.4), 0.0],
			["box", [0.95, 1.4, 0.1], Vector3(-0.15, 0.92, 0.42), Vector3(0, 0, 0), Color(0.95, 0.78, 0.38), 0.4],
			["box", [0.15, 0.9, 0.04], Vector3(-0.15, 0.97, 0.49), Vector3.ZERO, Color(1.0, 0.95, 0.75), 1.5],
		],
	},
	"solara": {
		"base": Color(0.55, 0.48, 0.25),
		"parts": [
			["cyl", [0.15, 0.42, 1.2], Vector3(0, 0.72, 0), Vector3.ZERO, Color(0.97, 0.93, 0.8), 0.0],
			["sphere", [0.18], Vector3(0, 1.45, 0), Vector3.ZERO, Color(0.95, 0.82, 0.68), 0.0],
			["torus", [0.2, 0.26], Vector3(0, 1.75, 0), Vector3.ZERO, Color(1.0, 0.85, 0.4), 3.0],
			["cyl", [0.55, 0.55, 0.05], Vector3(0, 1.3, -0.32), Vector3(90, 0, 0), Color(1.0, 0.78, 0.3), 1.2],
			["cyl", [0.03, 0.03, 1.5], Vector3(-0.5, 0.85, 0.15), Vector3.ZERO, Color(0.9, 0.85, 0.7), 0.0],
			["sphere", [0.12], Vector3(-0.5, 1.65, 0.15), Vector3.ZERO, Color(1.0, 0.95, 0.7), 3.0],
		],
	},
}


# Enemies face -Z (their direction of travel). The Hollow are dark and
# desaturated with glowing Rift cracks so they never compete with Wardens.
const ENEMY_PARTS: Dictionary = {
	"hollowling": {
		"bar_height": 1.4,
		"scale": 1.3,
		"parts": [
			["sphere", [0.36], Vector3(0, 0.45, 0.05), Vector3.ZERO, Color(0.32, 0.30, 0.40), 0.0],
			["sphere", [0.18], Vector3(0, 0.55, -0.34), Vector3.ZERO, Color(0.36, 0.33, 0.44), 0.0],
			["sphere", [0.05], Vector3(-0.07, 0.6, -0.5), Vector3.ZERO, Color(0.4, 1.0, 0.9), 4.0],
			["sphere", [0.05], Vector3(0.07, 0.6, -0.5), Vector3.ZERO, Color(0.4, 1.0, 0.9), 4.0],
			["cyl", [0.0, 0.08, 0.35], Vector3(0, 0.82, 0.05), Vector3(15, 0, 0), Color(0.28, 0.26, 0.35), 0.0],
			["cyl", [0.0, 0.07, 0.3], Vector3(-0.18, 0.75, 0.15), Vector3(25, 0, 25), Color(0.28, 0.26, 0.35), 0.0],
			["cyl", [0.0, 0.07, 0.3], Vector3(0.18, 0.75, 0.15), Vector3(25, 0, -25), Color(0.28, 0.26, 0.35), 0.0],
			["box", [0.06, 0.4, 0.04], Vector3(0.12, 0.45, -0.31), Vector3(0, 0, 20), Color(0.3, 0.95, 0.85), 3.0],
			["cyl", [0.05, 0.03, 0.4], Vector3(-0.2, 0.18, -0.1), Vector3(0, 0, 10), Color(0.30, 0.28, 0.37), 0.0],
			["cyl", [0.05, 0.03, 0.4], Vector3(0.2, 0.18, -0.1), Vector3(0, 0, -10), Color(0.30, 0.28, 0.37), 0.0],
		],
	},
	"brute": {
		"bar_height": 2.3,
		"scale": 1.1,
		"parts": [
			["box", [0.32, 0.6, 0.36], Vector3(-0.28, 0.3, 0), Vector3.ZERO, Color(0.31, 0.29, 0.38), 0.0],
			["box", [0.32, 0.6, 0.36], Vector3(0.28, 0.3, 0), Vector3.ZERO, Color(0.31, 0.29, 0.38), 0.0],
			["box", [1.1, 0.9, 0.8], Vector3(0, 1.05, 0), Vector3(-10, 0, 0), Color(0.36, 0.33, 0.43), 0.0],
			["box", [0.36, 0.3, 0.34], Vector3(0, 1.6, -0.25), Vector3.ZERO, Color(0.22, 0.21, 0.26), 0.0],
			["box", [0.26, 0.85, 0.3], Vector3(-0.72, 0.8, -0.1), Vector3(-15, 0, 8), Color(0.33, 0.31, 0.40), 0.0],
			["box", [0.26, 0.85, 0.3], Vector3(0.72, 0.8, -0.1), Vector3(-15, 0, -8), Color(0.33, 0.31, 0.40), 0.0],
			["box", [0.5, 0.06, 0.05], Vector3(0, 1.1, -0.42), Vector3(0, 0, 25), Color(0.3, 0.95, 0.85), 3.0],
			["box", [0.3, 0.06, 0.05], Vector3(0.1, 0.85, -0.42), Vector3(0, 0, -30), Color(0.3, 0.95, 0.85), 3.0],
			["box", [0.2, 0.05, 0.04], Vector3(0, 1.62, -0.43), Vector3.ZERO, Color(0.4, 1.0, 0.9), 4.0],
			["prism", [0.3, 0.4, 0.3], Vector3(0, 1.62, 0.25), Vector3(-30, 0, 0), Color(0.28, 0.26, 0.35), 0.0],
		],
	},
}


func _initialize() -> void:
	_build_checker()
	for warden_id: String in PARTS:
		_build_warden(warden_id, PARTS[warden_id])
	for enemy_id: String in ENEMY_PARTS:
		_build_enemy(enemy_id, ENEMY_PARTS[enemy_id])
	print("Placeholder assets rebuilt.")
	quit(0)


func _build_checker() -> void:
	var image := Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			var even := ((x / 8) + (y / 8)) % 2 == 0
			image.set_pixel(x, y, Color(1, 1, 1) if even else Color(0.86, 0.86, 0.86))
	image.save_png(ProjectSettings.globalize_path(CHECKER_PATH))


func _build_warden(warden_id: String, spec: Dictionary) -> void:
	var root := Node3D.new()
	root.name = "Ph%sView" % warden_id.capitalize()
	root.set_script(load("res://src/battle/warden_view.gd"))
	var model := Node3D.new()
	model.name = "Model"
	root.add_child(model)
	model.owner = root

	var base := MeshInstance3D.new()
	base.name = "Base"
	var base_mesh := CylinderMesh.new()
	base_mesh.top_radius = 0.72
	base_mesh.bottom_radius = 0.78
	base_mesh.height = 0.12
	base.mesh = base_mesh
	base.position = Vector3(0, 0.06, 0)
	base.material_override = PlaceholderMaterials.make(spec["base"])
	model.add_child(base)
	base.owner = root

	var index := 0
	for part: Array in spec["parts"]:
		var mesh_instance := MeshInstance3D.new()
		mesh_instance.name = "Part%d" % index
		mesh_instance.mesh = _make_mesh(part[0], part[1])
		mesh_instance.position = part[2]
		mesh_instance.rotation_degrees = part[3]
		mesh_instance.material_override = PlaceholderMaterials.make(part[4], part[5])
		model.add_child(mesh_instance)
		mesh_instance.owner = root
		index += 1

	var packed := PackedScene.new()
	var err := packed.pack(root)
	if err != OK:
		push_error("Failed to pack %s" % warden_id)
	else:
		ResourceSaver.save(packed, OUT_DIR + "ph_%s.tscn" % warden_id)
	root.free()


func _build_enemy(enemy_id: String, spec: Dictionary) -> void:
	var root := Node3D.new()
	root.name = "Ph%sView" % enemy_id.capitalize()
	root.set_script(load("res://src/battle/enemy_view.gd"))
	root.set("health_bar_height", spec["bar_height"])
	var model := Node3D.new()
	model.name = "Model"
	root.add_child(model)
	model.owner = root
	# Parts live under "Shape" so the view can animate Model's scale freely.
	var shape := Node3D.new()
	shape.name = "Shape"
	shape.scale = Vector3.ONE * float(spec.get("scale", 1.0))
	model.add_child(shape)
	shape.owner = root
	var index := 0
	for part: Array in spec["parts"]:
		var mesh_instance := MeshInstance3D.new()
		mesh_instance.name = "Part%d" % index
		mesh_instance.mesh = _make_mesh(part[0], part[1])
		mesh_instance.position = part[2]
		mesh_instance.rotation_degrees = part[3]
		mesh_instance.material_override = PlaceholderMaterials.make(part[4], part[5])
		shape.add_child(mesh_instance)
		mesh_instance.owner = root
		index += 1
	var packed := PackedScene.new()
	if packed.pack(root) != OK:
		push_error("Failed to pack %s" % enemy_id)
	else:
		ResourceSaver.save(packed, ENEMY_OUT_DIR + "ph_%s.tscn" % enemy_id)
	root.free()


func _make_mesh(kind: String, p: Array) -> Mesh:
	match kind:
		"cyl":
			var m := CylinderMesh.new()
			m.top_radius = p[0]
			m.bottom_radius = p[1]
			m.height = p[2]
			m.radial_segments = 16
			return m
		"sphere":
			var m := SphereMesh.new()
			m.radius = p[0]
			m.height = p[0] * 2.0
			m.radial_segments = 16
			m.rings = 8
			return m
		"box":
			var m := BoxMesh.new()
			m.size = Vector3(p[0], p[1], p[2])
			return m
		"prism":
			var m := PrismMesh.new()
			m.size = Vector3(p[0], p[1], p[2])
			return m
		"torus":
			var m := TorusMesh.new()
			m.inner_radius = p[0]
			m.outer_radius = p[1]
			m.rings = 24
			m.ring_segments = 8
			return m
		"capsule":
			var m := CapsuleMesh.new()
			m.radius = p[0]
			m.height = p[1]
			m.radial_segments = 16
			m.rings = 6
			return m
	push_error("Unknown mesh kind %s" % kind)
	return BoxMesh.new()
