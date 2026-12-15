class_name CardUnitView
extends Node3D
## A card unit standing on a tile. Placeholder art: a faction-coloured piece
## whose shape follows its role, with a rank medallion and an aura that grows
## with rank. Shows shields, jams and buffs. Holds no gameplay rules.

const ROLE_SHAPES: Dictionary = {"DPS": "cone", "Control": "prism", "Support": "dome", "Economy": "gem", "Utility": "pillar"}
const BADGE_HEIGHT := 2.75
const MODEL_SCALE := 1.35

var unit_id: int = 0
var card: Dictionary = {}
var rank: int = 1

var _model: Node3D
var _badge: Label3D
var _selection: MeshInstance3D
var _shield: MeshInstance3D
var _buff_ring: MeshInstance3D
var _body_material: StandardMaterial3D
var _base_color: Color
var _attack_tween: Tween


func setup(unit: CardUnit) -> CardUnitView:
	unit_id = unit.unit_id
	card = unit.card
	rank = unit.merge_rank
	name = "Unit_%d_%s" % [unit.unit_id, unit.card_id]
	return self


func _ready() -> void:
	_base_color = MenuTheme.faction_color(str(card.get("faction", "")))
	var rarity_color := MenuTheme.rarity_color(str(card.get("rarity", "")))
	_model = Node3D.new()
	_model.name = "Model"
	add_child(_model)
	_model.scale = Vector3.ONE * MODEL_SCALE
	_body_material = StandardMaterial3D.new()
	_body_material.albedo_color = _base_color
	_body_material.roughness = 0.45
	_body_material.metallic = 0.25
	var trim := StandardMaterial3D.new()
	trim.albedo_color = rarity_color
	trim.metallic = 0.7
	trim.roughness = 0.3

	var base := CylinderMesh.new()
	base.top_radius = 0.62
	base.bottom_radius = 0.7
	base.height = 0.16
	_mesh(base, Vector3(0, 0.08, 0), trim)
	var body: Mesh
	var body_y := 0.75
	match str(ROLE_SHAPES.get(str(card.get("role", "")), "cone")):
		"cone":
			var cone := CylinderMesh.new()
			cone.top_radius = 0.08
			cone.bottom_radius = 0.48
			cone.height = 1.2
			body = cone
		"prism":
			var prism := CylinderMesh.new()
			prism.radial_segments = 6
			prism.top_radius = 0.3
			prism.bottom_radius = 0.42
			prism.height = 1.1
			body = prism
		"dome":
			var dome := CapsuleMesh.new()
			dome.radius = 0.4
			dome.height = 1.2
			body = dome
		"gem":
			var gem := PrismMesh.new()
			gem.size = Vector3(0.75, 1.1, 0.75)
			body = gem
		_:
			var box := BoxMesh.new()
			box.size = Vector3(0.55, 1.2, 0.55)
			body = box
	_mesh(body, Vector3(0, body_y, 0), _body_material)
	var head := SphereMesh.new()
	head.radius = 0.2
	head.height = 0.4
	var head_material := StandardMaterial3D.new()
	head_material.albedo_color = _base_color.lightened(0.45)
	head_material.emission_enabled = true
	head_material.emission = _base_color.lightened(0.2)
	head_material.emission_energy_multiplier = 0.6
	_mesh(head, Vector3(0, 1.48, 0), head_material)

	# Aura under the piece: brighter at higher ranks.
	var aura := CylinderMesh.new()
	aura.top_radius = 0.95
	aura.bottom_radius = 0.95
	aura.height = 0.02
	var aura_material := StandardMaterial3D.new()
	aura_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	aura_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	aura_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	aura_material.albedo_color = Color(_base_color, 0.12 + 0.06 * rank)
	var aura_node := MeshInstance3D.new()
	aura_node.mesh = aura
	aura_node.material_override = aura_material
	aura_node.position.y = 0.02
	aura_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(aura_node)

	_selection = _ring(1.05, Color(1.0, 0.9, 0.45, 0.9))
	_selection.visible = false
	_buff_ring = _ring(0.82, Color(1.0, 0.8, 0.3, 0.55))
	_buff_ring.visible = false
	var sphere := SphereMesh.new()
	sphere.radius = 0.95
	sphere.height = 1.9
	var shield_material := StandardMaterial3D.new()
	shield_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shield_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shield_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	shield_material.albedo_color = Color(0.45, 1.0, 0.55, 0.16)
	_shield = MeshInstance3D.new()
	_shield.mesh = sphere
	_shield.material_override = shield_material
	_shield.position.y = 0.8
	_shield.visible = false
	_shield.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shield)

	var medallion := Sprite3D.new()
	medallion.texture = WardenView._medallion_texture()
	medallion.pixel_size = 0.0105
	medallion.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	medallion.no_depth_test = true
	medallion.render_priority = 1
	medallion.position.y = BADGE_HEIGHT
	add_child(medallion)
	_badge = Label3D.new()
	_badge.name = "RankBadge"
	_badge.text = str(rank)
	_badge.font_size = 80
	_badge.outline_size = 10
	_badge.pixel_size = 0.0105
	_badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_badge.no_depth_test = true
	_badge.render_priority = 3
	_badge.outline_render_priority = 2
	_badge.modulate = WardenView.RANK_COLORS[clampi(rank - 1, 0, 6)]
	_badge.outline_modulate = Color(0.16, 0.1, 0.04)
	_badge.position.y = BADGE_HEIGHT
	add_child(_badge)


func get_rank_text() -> String:
	return _badge.text


func set_selected(selected: bool) -> void:
	_selection.visible = selected


func is_selected() -> bool:
	return _selection.visible


## Mirrors the unit's shields, jams and buffs.
func sync(unit: CardUnit) -> void:
	_shield.visible = unit.has_shield()
	_buff_ring.visible = not unit.buffs.is_empty()
	var jammed := not unit.debuffs.is_empty()
	_body_material.albedo_color = _base_color.lerp(Color(0.35, 0.35, 0.38), 0.65) if jammed else _base_color


## Pops up out of the tile with a burst of light.
func play_summon() -> void:
	_model.scale = Vector3(0.05, 0.05, 0.05)
	_model.position.y = 0.6
	var tween := create_tween().set_parallel()
	tween.tween_property(_model, "scale", Vector3.ONE * MODEL_SCALE, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_model, "position:y", 0.0, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func play_attack() -> void:
	if _attack_tween != null and _attack_tween.is_valid():
		return
	_attack_tween = create_tween()
	_attack_tween.tween_property(_model, "scale", Vector3(1.08, 0.92, 1.08) * MODEL_SCALE, 0.06)
	_attack_tween.tween_property(_model, "scale", Vector3.ONE * MODEL_SCALE, 0.1)


func _mesh(mesh: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = at
	_model.add_child(node)
	return node


func _ring(radius: float, color: Color) -> MeshInstance3D:
	var torus := TorusMesh.new()
	torus.inner_radius = radius - 0.07
	torus.outer_radius = radius
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var node := MeshInstance3D.new()
	node.mesh = torus
	node.material_override = material
	node.position.y = 0.06
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node
