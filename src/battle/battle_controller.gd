class_name BattleController
extends Node3D
## Root of the battle scene. Owns the battle simulation, wires it to the 3D
## views and the HUD, and turns player input into intents.

@export var config: BattleConfig
@export var deck: DeckDefinition
@export var layout: BattlefieldLayout
@export var wave_set: WaveSet

var state: BattleState
var simulation: BattleSimulation
var flow: PlacementFlow
var geometry: GridGeometry

@onready var battlefield_view: BattlefieldView = $BattlefieldView
@onready var grid_view: GridView = $GridView
@onready var warden_layer: Node3D = $WardenLayer
@onready var camera_rig: CameraRig = $CameraRig
@onready var hud: BattleHud = $BattleHud
@onready var combat_presenter: CombatPresenter = $CombatPresenter
@onready var effects_presenter: EffectsPresenter = $EffectsPresenter

const ATTACK_SOUNDS: Dictionary = {
	AttackProfile.Kind.BOLT: &"bolt",
	AttackProfile.Kind.LOBBED: &"lob",
	AttackProfile.Kind.CHAIN: &"zap",
	AttackProfile.Kind.PULSE: &"pulse",
	AttackProfile.Kind.BEAM: &"beam",
}

var _views: Dictionary = {}  # unit_id -> WardenView
var _hover_cell: Vector2i = GridModel.NO_CELL


func _ready() -> void:
	assert(config != null and deck != null and layout != null and wave_set != null,
		"BattleController needs config, deck, layout and wave set")
	state = BattleState.new(config, deck, layout)
	simulation = BattleSimulation.new(state, wave_set)
	flow = PlacementFlow.new(state)
	geometry = state.geometry

	battlefield_view.build(layout, geometry)
	grid_view.build(geometry)
	camera_rig.bounds = layout.gameplay_bounds
	combat_presenter.setup(state, battlefield_view.core_light)
	effects_presenter.setup(state)
	state.projectile_fired.connect(func(p: Projectile) -> void: _on_unit_attacked(p.source_unit_id, p.source_definition.attack.kind))
	state.instant_attack.connect(func(u: WardenUnit, kind: AttackProfile.Kind, _p: PackedVector3Array) -> void: _on_unit_attacked(u.unit_id, kind))
	state.ability_used.connect(func(u: WardenUnit, _c: Vector3) -> void: Sfx.play(&"ability_%s" % u.definition.id))
	state.splash.connect(func(_c: Vector3, _r: float, _d: WardenDefinition) -> void: Sfx.play(&"splash"))
	state.zone_strike.connect(func(_z: GroundZone, _a: Vector3) -> void: Sfx.play(&"thunder"))
	state.enemy_killed.connect(func(_e: EnemyUnit, _r: int) -> void: Sfx.play(&"kill"))
	state.core_damaged.connect(func(_h: int, _a: int) -> void: Sfx.play(&"core_hit"))
	state.core_damaged.connect(func(health: int, _a: int) -> void: _show_core_health(health))
	state.core_healed.connect(func(health: int, _a: int) -> void: _show_core_health(health))

	state.warden_placed.connect(_on_warden_placed)
	state.warden_removed.connect(_on_warden_removed)
	state.economy.energy_changed.connect(func(_c: int, _d: int) -> void: _refresh_tiles())
	flow.selection_changed.connect(_on_selection_changed)

	hud.setup(state, flow, layout, simulation.waves)
	hud.begin_wave_requested.connect(simulation.waves.begin_now)
	hud.ability_requested.connect(use_ability)
	hud.card_pressed.connect(select_card)
	hud.battlefield_rect_changed.connect(func(_rect: Rect2) -> void: refit_camera())
	hud.input_surface.tapped.connect(tap_screen)
	hud.input_surface.hovered.connect(_on_hovered)
	hud.input_surface.hover_ended.connect(func() -> void: _set_hover(GridModel.NO_CELL))
	hud.input_surface.card_dropped.connect(drop_card_at_screen)
	hud.input_surface.dragged.connect(drag_screen)
	state.wardens_merged.connect(func(_r: WardenUnit, _f: Vector2i) -> void: Sfx.play(&"merge"))
	_refresh_tiles()


func _process(delta: float) -> void:
	var ticks_before := simulation.ticks
	var alpha := simulation.advance(delta)
	if simulation.ticks != ticks_before:
		combat_presenter.sync_tick()
	combat_presenter.interpolate(alpha)
	_sync_charge()
	hud.refresh_waves()
	hud.refresh_ability()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"cancel"):
		flow.cancel()
		get_viewport().set_input_as_handled()


## Re-frames the camera into the HUD's free rectangle.
func refit_camera() -> void:
	camera_rig.fit(get_viewport().get_visible_rect().size, hud.get_free_rect())


## Uses a deployed Warden's ability. Returns an ActionResult.Code.
func use_ability(unit_id: int) -> int:
	var code := AbilityCaster.cast(state, unit_id)
	hud.show_toast(ActionResult.describe(code))
	hud.refresh_ability()
	return code


func select_card(warden_id: StringName) -> int:
	var code := flow.select_card(warden_id)
	hud.show_toast(ActionResult.describe(code))
	return code


## Handles a tap at a viewport position. Returns an ActionResult.Code.
func tap_screen(screen_position: Vector2) -> int:
	var cell := screen_to_cell(screen_position)
	var code := flow.tap_cell(cell)
	if _is_feedback_worthy(code):
		grid_view.flash_invalid(cell)
		hud.show_toast(ActionResult.describe(code))
	return code


func drop_card_at_screen(warden_id: StringName, screen_position: Vector2) -> int:
	var cell := screen_to_cell(screen_position)
	var code := flow.drop_card(warden_id, cell)
	if code != ActionResult.Code.OK:
		if GridModel.is_in_bounds(cell):
			grid_view.flash_invalid(cell)
		hud.show_toast(ActionResult.describe(code))
	_set_hover(GridModel.NO_CELL)
	return code


## Handles a drag across the battlefield: dropping one Warden onto a matching
## Warden merges them. Returns an ActionResult.Code.
func drag_screen(from_position: Vector2, to_position: Vector2) -> int:
	var source := state.get_unit_at(screen_to_cell(from_position))
	if source == null:
		return ActionResult.Code.TILE_EMPTY
	var to_cell := screen_to_cell(to_position)
	var target := state.get_unit_at(to_cell)
	var code := ActionResult.Code.MERGE_SAME_UNIT if target == null else flow.merge(source.unit_id, target.unit_id)
	if code != ActionResult.Code.OK:
		if GridModel.is_in_bounds(to_cell):
			grid_view.flash_invalid(to_cell)
		hud.show_toast(ActionResult.describe(code))
	return code


func screen_to_cell(screen_position: Vector2) -> Vector2i:
	return TilePicker.screen_to_cell(camera_rig.camera, screen_position, geometry, grid_view.surface_height())


func cell_to_screen(cell: Vector2i) -> Vector2:
	var point := geometry.cell_to_world(cell)
	point.y = grid_view.surface_height()
	return camera_rig.world_to_screen(point)


func get_view(unit_id: int) -> WardenView:
	return _views.get(unit_id)


func _is_feedback_worthy(code: int) -> bool:
	return code == ActionResult.Code.TILE_OCCUPIED or code == ActionResult.Code.NOT_ENOUGH_ENERGY


func _show_core_health(health: int) -> void:
	battlefield_view.set_core_health(float(health) / float(state.config.rift_core_max_health))


func _sync_charge() -> void:
	for unit in state.get_units():
		var view: WardenView = _views.get(unit.unit_id)
		if view != null:
			view.set_charge(unit.charge(), unit.is_ability_ready(), unit.definition.affinity.color)


func _on_unit_attacked(unit_id: int, kind: AttackProfile.Kind) -> void:
	var view: WardenView = _views.get(unit_id)
	if view != null:
		view.play_attack()
	Sfx.play(ATTACK_SOUNDS.get(kind, &"bolt"))


func _on_warden_placed(unit: WardenUnit) -> void:
	var view := unit.definition.view_scene.instantiate() as WardenView
	view.unit_id = unit.unit_id
	view.rank = unit.tier
	view.aura_color = unit.definition.affinity.color
	view.name = "Warden_%d_%s" % [unit.unit_id, unit.definition.id]
	warden_layer.add_child(view)
	var pos := geometry.cell_to_world(unit.cell)
	pos.y = grid_view.surface_height()
	view.position = pos
	view.play_summon()
	Sfx.play(&"summon")
	_views[unit.unit_id] = view
	_refresh_tiles()


func _on_warden_removed(unit: WardenUnit) -> void:
	var view: WardenView = _views.get(unit.unit_id)
	if view != null:
		view.queue_free()
	_views.erase(unit.unit_id)
	_refresh_tiles()


func _on_selection_changed() -> void:
	for unit_id: int in _views:
		var view: WardenView = _views[unit_id]
		view.set_selected(flow.mode == PlacementFlow.Mode.UNIT_SELECTED and flow.selected_unit_id == unit_id)
	_refresh_tiles()


func _on_hovered(screen_position: Vector2) -> void:
	_set_hover(screen_to_cell(screen_position))


func _set_hover(cell: Vector2i) -> void:
	if cell == _hover_cell:
		return
	_hover_cell = cell
	_refresh_tiles()


func _refresh_tiles() -> void:
	var placing := flow.mode == PlacementFlow.Mode.CARD_SELECTED
	var selected_cell := GridModel.NO_CELL
	var partners: Array[Vector2i] = []
	if flow.mode == PlacementFlow.Mode.UNIT_SELECTED:
		var unit := state.get_unit(flow.selected_unit_id)
		if unit != null:
			selected_cell = unit.cell
			partners = state.merge_partners(unit.unit_id)
	for cell in GridModel.all_cells():
		var empty := not state.grid.is_occupied(cell)
		var tile_state := GridView.TileState.NORMAL
		if cell == selected_cell:
			tile_state = GridView.TileState.SELECTED
		elif partners.has(cell):
			tile_state = GridView.TileState.HOVER_VALID if cell == _hover_cell else GridView.TileState.VALID
		elif placing and empty:
			tile_state = GridView.TileState.HOVER_VALID if cell == _hover_cell else GridView.TileState.VALID
		elif cell == _hover_cell:
			tile_state = GridView.TileState.HOVER
		grid_view.set_tile_state(cell, tile_state)
