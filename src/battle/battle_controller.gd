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

	state.warden_placed.connect(_on_warden_placed)
	state.warden_removed.connect(_on_warden_removed)
	state.economy.energy_changed.connect(func(_c: int, _d: int) -> void: _refresh_tiles())
	flow.selection_changed.connect(_on_selection_changed)

	hud.setup(state, flow, layout, simulation.waves)
	hud.begin_wave_requested.connect(simulation.waves.begin_now)
	hud.card_pressed.connect(select_card)
	hud.battlefield_rect_changed.connect(func(_rect: Rect2) -> void: refit_camera())
	hud.input_surface.tapped.connect(tap_screen)
	hud.input_surface.hovered.connect(_on_hovered)
	hud.input_surface.hover_ended.connect(func() -> void: _set_hover(GridModel.NO_CELL))
	hud.input_surface.card_dropped.connect(drop_card_at_screen)
	_refresh_tiles()


func _process(delta: float) -> void:
	var ticks_before := simulation.ticks
	var alpha := simulation.advance(delta)
	if simulation.ticks != ticks_before:
		combat_presenter.sync_tick()
	combat_presenter.interpolate(alpha)
	hud.refresh_waves()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"cancel"):
		flow.cancel()
		get_viewport().set_input_as_handled()


## Re-frames the camera into the HUD's free rectangle.
func refit_camera() -> void:
	camera_rig.fit(get_viewport().get_visible_rect().size, hud.get_free_rect())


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


func _on_warden_placed(unit: WardenUnit) -> void:
	var view := unit.definition.view_scene.instantiate() as WardenView
	view.unit_id = unit.unit_id
	view.name = "Warden_%d_%s" % [unit.unit_id, unit.definition.id]
	warden_layer.add_child(view)
	var pos := geometry.cell_to_world(unit.cell)
	pos.y = grid_view.surface_height()
	view.position = pos
	view.play_summon()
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
	if flow.mode == PlacementFlow.Mode.UNIT_SELECTED:
		var unit := state.get_unit(flow.selected_unit_id)
		if unit != null:
			selected_cell = unit.cell
	for cell in GridModel.all_cells():
		var empty := not state.grid.is_occupied(cell)
		var tile_state := GridView.TileState.NORMAL
		if cell == selected_cell:
			tile_state = GridView.TileState.SELECTED
		elif placing and empty:
			tile_state = GridView.TileState.HOVER_VALID if cell == _hover_cell else GridView.TileState.VALID
		elif cell == _hover_cell:
			tile_state = GridView.TileState.HOVER
		grid_view.set_tile_state(cell, tile_state)
