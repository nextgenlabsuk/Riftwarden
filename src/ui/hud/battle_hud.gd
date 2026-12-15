class_name BattleHud
extends CanvasLayer
## Landscape battle interface.
##
## Left: battlefield status and Rift Core health. Right: selected Warden
## details. Bottom: Energy meter and the five deck cards. The rest of the
## screen is reported as the free battlefield rectangle, which the camera
## uses so the HUD never covers the grid or routes.

signal card_pressed(warden_id: StringName)
signal battlefield_rect_changed(rect: Rect2)
signal begin_wave_requested()
signal ability_requested(unit_id: int)

const SIDE_PANEL_WIDTH_LEFT: float = 290.0
const SIDE_PANEL_WIDTH_RIGHT: float = 350.0
const EDGE_MARGIN: float = 16.0
const GAP: float = 12.0

var input_surface: BattlefieldInput
var status_panel: StatusPanel
var info_panel: WardenInfoPanel
var energy_meter: EnergyMeter
var toast: Toast
var cards: Dictionary = {}  # warden_id -> WardenCard

var _root: Control
var _frame: Control
var _bottom_bar: HBoxContainer
var _state: BattleState
var _flow: PlacementFlow
var _free_rect: Rect2
var _waves: WaveRunner


func setup(state: BattleState, flow: PlacementFlow, layout: BattlefieldLayout, waves: WaveRunner) -> void:
	_state = state
	_flow = flow
	_waves = waves
	_build(layout)
	_state.economy.energy_changed.connect(_on_energy_changed)
	_state.core_damaged.connect(func(health: int, _amount: int) -> void:
		status_panel.set_core_health(health, _state.config.rift_core_max_health))
	_state.phase_changed.connect(_on_phase_changed)
	status_panel.begin_pressed.connect(func() -> void: begin_wave_requested.emit())
	info_panel.ability_pressed.connect(func() -> void:
		if _flow.mode == PlacementFlow.Mode.UNIT_SELECTED:
			ability_requested.emit(_flow.selected_unit_id))
	_state.core_shield_changed.connect(func(shield: float, _capacity: float) -> void:
		status_panel.set_core_shield(shield))
	_state.core_healed.connect(func(health: int, _amount: int) -> void:
		status_panel.set_core_health(health, _state.config.rift_core_max_health))
	status_panel.set_core_shield(_state.shield_total())
	refresh_waves()
	_flow.selection_changed.connect(refresh_selection)
	energy_meter.set_energy(_state.economy.current, _state.economy.cap, false)
	status_panel.set_core_health(_state.rift_core_health, _state.config.rift_core_max_health)
	_refresh_affordability()
	refresh_selection()


## The screen rectangle (viewport coordinates) not covered by HUD panels.
func get_free_rect() -> Rect2:
	return _free_rect


## Updates the wave counter and countdown (called every frame).
func refresh_waves() -> void:
	var countdown := -1.0
	if not _state.is_over() and (_waves.phase == WaveRunner.Phase.PREPARING or _waves.phase == WaveRunner.Phase.BETWEEN):
		countdown = maxf(_waves.countdown, 0.0)
	status_panel.set_waves(_waves.wave_number, _waves.wave_count(), countdown, _waves.phase == WaveRunner.Phase.PREPARING)


## Updates the selected Warden's ability charge (called every frame).
func refresh_ability() -> void:
	if _flow.mode != PlacementFlow.Mode.UNIT_SELECTED:
		return
	var unit := _state.get_unit(_flow.selected_unit_id)
	if unit != null:
		info_panel.show_charge(unit.charge(), unit.is_ability_ready())


func show_toast(text: String) -> void:
	if not text.is_empty():
		toast.show_message(text)


func refresh_selection() -> void:
	for warden_id: StringName in cards:
		var card: WardenCard = cards[warden_id]
		card.set_selected(_flow.mode == PlacementFlow.Mode.CARD_SELECTED and _flow.selected_card == warden_id)
	var status := ""
	match _flow.mode:
		PlacementFlow.Mode.CARD_SELECTED:
			status = "DEPLOYING · tap a highlighted tile"
		PlacementFlow.Mode.UNIT_SELECTED:
			status = "ON THE FIELD · tap a glowing tile to merge"
	var rank := 1
	if _flow.mode == PlacementFlow.Mode.UNIT_SELECTED:
		var unit := _state.get_unit(_flow.selected_unit_id)
		if unit != null:
			rank = unit.tier
			if _state.merge_partners(unit.unit_id).is_empty():
				status = "ON THE FIELD"
	info_panel.show_definition(_flow.get_focused_definition(), status, rank)
	refresh_ability()


func _build(layout: BattlefieldLayout) -> void:
	_root = Control.new()
	_root.name = "HudRoot"
	_root.theme = UiTheme.create()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	input_surface = BattlefieldInput.new()
	_root.add_child(input_surface)

	_frame = Control.new()
	_frame.name = "Frame"
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_frame)

	status_panel = StatusPanel.new(layout.display_name, layout.objective)
	status_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	status_panel.custom_minimum_size.x = SIDE_PANEL_WIDTH_LEFT
	_frame.add_child(status_panel)

	info_panel = WardenInfoPanel.new()
	info_panel.custom_minimum_size.x = SIDE_PANEL_WIDTH_RIGHT
	info_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	info_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_frame.add_child(info_panel)

	_bottom_bar = HBoxContainer.new()
	_bottom_bar.name = "BottomBar"
	_bottom_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_bottom_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_bottom_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_frame.add_child(_bottom_bar)

	energy_meter = EnergyMeter.new()
	_bottom_bar.add_child(energy_meter)
	for definition in _state.deck.wardens:
		var card := WardenCard.new(definition)
		card.card_pressed.connect(func(id: StringName) -> void: card_pressed.emit(id))
		_bottom_bar.add_child(card)
		cards[definition.id] = card

	toast = Toast.new()
	toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_frame.add_child(toast)

	_root.resized.connect(_layout)
	_layout.call_deferred()


## Applies safe-area margins and recomputes the free battlefield rectangle.
func _layout() -> void:
	var margins := _safe_area_margins()
	_frame.offset_left = margins.position.x + EDGE_MARGIN
	_frame.offset_top = margins.position.y + EDGE_MARGIN
	_frame.offset_right = -(margins.size.x + EDGE_MARGIN)
	_frame.offset_bottom = -(margins.size.y + EDGE_MARGIN)

	var frame_size := _frame.size
	status_panel.position = Vector2.ZERO
	status_panel.size = Vector2(SIDE_PANEL_WIDTH_LEFT, 0)
	info_panel.size = Vector2(SIDE_PANEL_WIDTH_RIGHT, 0)
	info_panel.position = Vector2(frame_size.x - SIDE_PANEL_WIDTH_RIGHT, 0)
	var bar_height := _bottom_bar.get_combined_minimum_size().y
	_bottom_bar.size = Vector2(frame_size.x, bar_height)
	_bottom_bar.position = Vector2(0, frame_size.y - bar_height)
	toast.position = Vector2((frame_size.x - toast.size.x) * 0.5, 0)

	var origin := _frame.position
	var left := origin.x + SIDE_PANEL_WIDTH_LEFT + GAP
	var right := origin.x + frame_size.x - SIDE_PANEL_WIDTH_RIGHT - GAP
	var top := origin.y
	var bottom := origin.y + frame_size.y - bar_height - GAP
	var rect := Rect2(left, top, maxf(right - left, 1.0), maxf(bottom - top, 1.0))
	if rect != _free_rect:
		_free_rect = rect
		battlefield_rect_changed.emit(_free_rect)


## Safe-area insets (notches, rounded corners) in HUD coordinates on mobile:
## position = left/top inset, size = right/bottom inset.
func _safe_area_margins() -> Rect2:
	if not OS.has_feature("mobile"):
		return Rect2()
	var window_size := Vector2(DisplayServer.window_get_size())
	var safe := Rect2(DisplayServer.get_display_safe_area())
	if window_size.x <= 0.0 or safe.size.x <= 0.0:
		return Rect2()
	var scale := _root.get_viewport_rect().size / window_size
	return Rect2(
		maxf(safe.position.x, 0.0) * scale.x,
		maxf(safe.position.y, 0.0) * scale.y,
		maxf(window_size.x - safe.end.x, 0.0) * scale.x,
		maxf(window_size.y - safe.end.y, 0.0) * scale.y)


func _on_phase_changed(phase: BattleState.Phase) -> void:
	match phase:
		BattleState.Phase.CORE_DESTROYED:
			status_panel.set_outcome("The Rift Core has fallen. (Results and restart arrive in Stage 6.)", UiTheme.DANGER)
		BattleState.Phase.WAVES_CLEARED:
			status_panel.set_outcome("All waves repelled! (Results and rewards arrive in Stage 6.)", UiTheme.GOLD)
	refresh_waves()


func _on_energy_changed(current: int, _delta: int) -> void:
	energy_meter.set_energy(current, _state.economy.cap)
	_refresh_affordability()


func _refresh_affordability() -> void:
	for warden_id: StringName in cards:
		var card: WardenCard = cards[warden_id]
		card.set_affordable(_state.economy.can_afford(card.definition.summon_cost))
