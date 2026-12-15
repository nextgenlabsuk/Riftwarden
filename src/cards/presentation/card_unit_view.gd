class_name CardUnitView
extends Node3D
## A card unit standing on a tile: its procedural figure (UnitRig) on a
## pedestal whose rim shows the rank tier, the floating rank badge, and the
## rings for selection, merge twins, buffs, shields and jams.
##
## Animation runs through UnitAnimState: the arena reports attacks and
## abilities, the state machine decides the pose, and `released` fires at the
## moment the projectile or slash should leave the unit. Holds no rules.

signal released(view: CardUnitView)

const BADGE_HEIGHT := 2.6
## The rank badge floats at the figure's upper right, clear of its face.
const BADGE_OFFSET := Vector2(0.95, -0.7)  # x, z
const MODEL_SCALE := 1.55
## The figure leans back toward the camera so faces read from the arena's
## high view (radians about X).
const MODEL_TILT := -0.32

var unit_id: int = 0
var card_id: String = ""
var card: Dictionary = {}
var rank: int = 1
var look: Dictionary = {}
var anim: UnitAnimState
var rig: UnitRig
## Painted four-direction art for this card, when it has some (else null and
## the procedural rig is shown).
var sprite: UnitSprite
## Where the next release should go (set by the arena with each attack).
var pending_target: Vector3 = Vector3.ZERO
var pending_target_id: int = -1
var pending_crit: bool = false

var _model: Node3D
var _badge: RankBadge
var _selection: MeshInstance3D
var _twin: MeshInstance3D
var _twin_on: bool = false
var _shield: MeshInstance3D
var _buff_ring: MeshInstance3D
var _jam_ring: MeshInstance3D
var _rim_material: StandardMaterial3D
var _base_color: Color
var _time: float = 0.0


func setup(unit: CardUnit) -> CardUnitView:
	unit_id = unit.unit_id
	card_id = unit.card_id
	card = unit.card
	rank = unit.merge_rank
	look = UnitLook.for_card(card_id)
	anim = UnitLook.new_state(look)
	name = "Unit_%d_%s" % [unit.unit_id, unit.card_id]
	return self


func _ready() -> void:
	if anim == null:
		look = UnitLook.for_card(card_id)
		anim = UnitLook.new_state(look)
	_base_color = MenuTheme.faction_color(str(card.get("faction", "")))
	# Unit-specific idle phase so a full board does not breathe in lockstep.
	_time = float(unit_id) * 0.37
	_build_pedestal()
	_model = Node3D.new()
	_model.name = "Model"
	_model.scale = Vector3.ONE * MODEL_SCALE
	_model.rotation.x = MODEL_TILT
	add_child(_model)
	rig = UnitRig.new(look)
	_model.add_child(rig)
	if UnitArt.has_art(card_id):
		# Painted art replaces the figure on screen; the rig keeps running
		# hidden so facing, timing and the muzzle point stay the same.
		sprite = UnitSprite.new(card_id)
		_model.add_child(sprite)
		rig.visible = false

	_selection = _ring(1.05, Color(1.0, 0.9, 0.45, 0.9))
	_selection.name = "Selection"
	_selection.visible = false
	_twin = _ring(0.98, Color(1.0, 0.82, 0.3, 0.9))
	_twin.name = "TwinHighlight"
	_twin.visible = false
	(_twin.material_override as StandardMaterial3D).blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_buff_ring = _ring(0.82, Color(1.0, 0.8, 0.3, 0.55))
	_buff_ring.visible = false
	_jam_ring = _ring(0.7, Color(0.3, 0.3, 0.34, 0.9))
	_jam_ring.position.y = 1.9
	_jam_ring.visible = false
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

	_badge = RankBadge.new(rank)
	_badge.position = Vector3(BADGE_OFFSET.x, BADGE_HEIGHT, BADGE_OFFSET.y)
	add_child(_badge)


func _process(delta: float) -> void:
	_time += delta
	if anim.advance(delta):
		released.emit(self)
	rig.animate(_time, anim, delta)
	if sprite != null:
		sprite.animate(_time, screen_yaw(), anim)
	if _twin_on:
		var pulse := 0.5 + 0.5 * sin(_time * 7.0)
		_twin.scale = Vector3.ONE * (1.0 + 0.08 * pulse)
		(_twin.material_override as StandardMaterial3D).albedo_color.a = 0.45 + 0.5 * pulse
		_badge.position.y = BADGE_HEIGHT + 0.12 * pulse
	if _jam_ring.visible:
		_jam_ring.rotation.y = -_time * 3.0


## Which way the figure faces as seen on screen: 0 = toward the camera,
## PI/2 = screen right, PI = away (up the screen), -PI/2 = screen left.
func screen_yaw() -> float:
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera == null:
		return rig.rotation.y
	var facing := rig.global_basis.z
	var right := camera.global_basis.x
	var toward := camera.global_basis.z
	facing.y = 0.0
	right.y = 0.0
	toward.y = 0.0
	if facing.length_squared() < 0.0001 or toward.length_squared() < 0.0001:
		return rig.rotation.y
	return atan2(facing.dot(right.normalized()), facing.dot(toward.normalized()))


func get_rank_text() -> String:
	return _badge.get_text()


func get_badge() -> RankBadge:
	return _badge


func set_selected(selected: bool) -> void:
	_selection.visible = selected


func is_selected() -> bool:
	return _selection.visible


## Glows and bobs while this unit is a valid merge twin of the held unit.
func set_twin_highlight(on: bool) -> void:
	if on == _twin_on:
		return
	_twin_on = on
	_twin.visible = on
	if not on:
		_badge.position.y = BADGE_HEIGHT


func is_twin_highlighted() -> bool:
	return _twin_on


## Mirrors the unit's shields, jams and buffs.
func sync(unit: CardUnit) -> void:
	_shield.visible = unit.has_shield()
	_buff_ring.visible = not unit.buffs.is_empty()
	var jammed := not unit.debuffs.is_empty()
	_jam_ring.visible = jammed
	anim.set_jammed(jammed)


## A basic attack happened at target (world position of the enemy's chest).
func play_attack(target: Vector3, target_id: int = -1, crit: bool = false) -> void:
	pending_target = target
	pending_target_id = target_id
	pending_crit = crit
	rig.face(target)
	anim.request_attack()


## The unit's ability fired.
func play_cast(target: Variant = null) -> void:
	if target is Vector3:
		rig.face(target as Vector3)
	anim.request_cast()


func muzzle_position() -> Vector3:
	return rig.muzzle_position() if rig != null and rig.is_inside_tree() else global_position + Vector3(0, 1.5, 0)


## Pops up out of the tile with a burst of light.
func play_summon() -> void:
	_model.scale = Vector3(0.05, 0.05, 0.05)
	_model.position.y = 0.6
	var tween := create_tween().set_parallel()
	tween.tween_property(_model, "scale", Vector3.ONE * MODEL_SCALE, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_model, "position:y", 0.0, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


## The merged result arrives: a bigger pop and the badge punches in.
func play_merge_in() -> void:
	play_summon()
	_badge.pop()


## Shrinks into the tile and frees itself (merged away or removed).
func play_remove() -> void:
	set_process(false)
	_badge.visible = false
	var tween := create_tween().set_parallel()
	tween.tween_property(_model, "scale", Vector3.ONE * 0.05, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_property(_model, "position:y", 0.8, 0.2)
	tween.chain().tween_callback(queue_free)


func _build_pedestal() -> void:
	var tier := RankBadge.tier_color(rank)
	_rim_material = StandardMaterial3D.new()
	_rim_material.albedo_color = tier
	_rim_material.metallic = 0.75
	_rim_material.roughness = 0.3
	if rank >= 4:
		_rim_material.emission_enabled = true
		_rim_material.emission = tier
		_rim_material.emission_energy_multiplier = 0.25 + 0.1 * (rank - 4)
	var base := CylinderMesh.new()
	base.top_radius = 0.72
	base.bottom_radius = 0.8
	base.height = 0.14
	var base_node := MeshInstance3D.new()
	base_node.name = "Pedestal"
	base_node.mesh = base
	base_node.material_override = _rim_material
	base_node.position.y = 0.07
	add_child(base_node)
	var top := CylinderMesh.new()
	top.top_radius = 0.6
	top.bottom_radius = 0.6
	top.height = 0.03
	var top_material := StandardMaterial3D.new()
	top_material.albedo_color = _base_color.darkened(0.35)
	top_material.roughness = 0.8
	var top_node := MeshInstance3D.new()
	top_node.mesh = top
	top_node.material_override = top_material
	top_node.position.y = 0.145
	add_child(top_node)
	# Aura under the piece: brighter at higher ranks.
	var aura := CylinderMesh.new()
	aura.top_radius = 0.98
	aura.bottom_radius = 0.98
	aura.height = 0.02
	var aura_material := StandardMaterial3D.new()
	aura_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	aura_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	aura_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	aura_material.albedo_color = Color(tier, 0.1 + 0.05 * rank)
	var aura_node := MeshInstance3D.new()
	aura_node.mesh = aura
	aura_node.material_override = aura_material
	aura_node.position.y = 0.02
	aura_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(aura_node)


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
	node.position.y = 0.17
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node
