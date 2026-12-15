class_name PlacementFlow
extends RefCounted
## The player's selection state machine for deploying Wardens.
##
## IDLE            nothing selected
## CARD_SELECTED   a deck card is chosen; tapping an empty tile summons it
## UNIT_SELECTED   a placed Warden is selected; its details are shown.
##                 Tapping a matching Warden (same type and rank) merges
##                 the selected one into it.
##
## Pure logic: input handling translates taps into these calls, and views
## react to selection_changed.

signal selection_changed()

enum Mode { IDLE, CARD_SELECTED, UNIT_SELECTED }

var mode: Mode = Mode.IDLE
var selected_card: StringName = &""
var selected_unit_id: int = 0

var _state: BattleState


func _init(state: BattleState) -> void:
	_state = state
	_state.warden_removed.connect(_on_warden_removed)


## Selects a deck card, or deselects it if it is already selected.
## Returns an ActionResult.Code; an unaffordable card is not selected.
func select_card(warden_id: StringName) -> int:
	if mode == Mode.CARD_SELECTED and selected_card == warden_id:
		cancel()
		return ActionResult.Code.OK
	var definition := _state.deck.find(warden_id)
	if definition == null:
		return ActionResult.Code.NOT_IN_DECK
	if not _state.economy.can_afford(definition.summon_cost):
		return ActionResult.Code.NOT_ENOUGH_ENERGY
	_apply_selection(Mode.CARD_SELECTED, warden_id, 0)
	return ActionResult.Code.OK


## Handles a tap on a grid cell. Returns an ActionResult.Code describing what
## happened (OK when the tap did something useful).
func tap_cell(cell: Vector2i) -> int:
	if not GridModel.is_in_bounds(cell):
		cancel()
		return ActionResult.Code.OUT_OF_BOUNDS
	if mode == Mode.CARD_SELECTED:
		var code := _state.try_place(selected_card, cell)
		if code == ActionResult.Code.OK:
			_apply_selection(Mode.UNIT_SELECTED, &"", _state.grid.get_occupant(cell))
		return code
	var unit := _state.get_unit_at(cell)
	if unit == null:
		cancel()
		return ActionResult.Code.TILE_EMPTY
	if mode == Mode.UNIT_SELECTED and _state.check_merge(selected_unit_id, unit.unit_id) == ActionResult.Code.OK:
		return merge(selected_unit_id, unit.unit_id)
	_apply_selection(Mode.UNIT_SELECTED, &"", unit.unit_id)
	return ActionResult.Code.OK


## Merges one placed Warden into another (tap or drag). On success the new
## Warden is selected. Returns an ActionResult.Code.
func merge(source_id: int, target_id: int) -> int:
	var code := _state.try_merge(source_id, target_id)
	if code == ActionResult.Code.OK:
		# The merged Warden is the newest unit, so it has the highest id.
		_apply_selection(Mode.UNIT_SELECTED, &"", _state.get_units().back().unit_id)
	return code


## Places a card directly (drag and drop), regardless of the current selection.
func drop_card(warden_id: StringName, cell: Vector2i) -> int:
	var code := _state.try_place(warden_id, cell)
	if code == ActionResult.Code.OK:
		_apply_selection(Mode.UNIT_SELECTED, &"", _state.grid.get_occupant(cell))
	return code


func cancel() -> void:
	_apply_selection(Mode.IDLE, &"", 0)


## The Warden definition the player is currently looking at, if any.
func get_focused_definition() -> WardenDefinition:
	match mode:
		Mode.CARD_SELECTED:
			return _state.deck.find(selected_card)
		Mode.UNIT_SELECTED:
			var unit := _state.get_unit(selected_unit_id)
			return unit.definition if unit != null else null
	return null


func _apply_selection(new_mode: Mode, card: StringName, unit_id: int) -> void:
	if new_mode == mode and card == selected_card and unit_id == selected_unit_id:
		return
	mode = new_mode
	selected_card = card
	selected_unit_id = unit_id
	selection_changed.emit()


func _on_warden_removed(unit: WardenUnit) -> void:
	if mode == Mode.UNIT_SELECTED and selected_unit_id == unit.unit_id:
		cancel()
