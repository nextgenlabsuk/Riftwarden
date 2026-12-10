class_name BattleState
extends RefCounted
## Authoritative state of one battle. Pure logic with no scene dependencies,
## so it can be tested headless. Presentation listens to its signals.

signal warden_placed(unit: WardenUnit)
signal warden_removed(unit: WardenUnit)

var config: BattleConfig
var deck: DeckDefinition
var grid: GridModel
var economy: EnergyEconomy
var rift_core_health: int

var _units: Dictionary = {}  # unit_id -> WardenUnit
var _next_unit_id: int = 1


func _init(p_config: BattleConfig, p_deck: DeckDefinition) -> void:
	config = p_config
	deck = p_deck
	grid = GridModel.new()
	economy = EnergyEconomy.new(config.starting_energy, config.energy_cap)
	rift_core_health = config.rift_core_max_health


## Checks whether a Warden from the deck could be placed, without changing state.
func check_place(warden_id: StringName, cell: Vector2i) -> int:
	var definition := deck.find(warden_id)
	if definition == null:
		return ActionResult.Code.NOT_IN_DECK
	if not GridModel.is_in_bounds(cell):
		return ActionResult.Code.OUT_OF_BOUNDS
	if grid.is_occupied(cell):
		return ActionResult.Code.TILE_OCCUPIED
	if not economy.can_afford(definition.summon_cost):
		return ActionResult.Code.NOT_ENOUGH_ENERGY
	return ActionResult.Code.OK


## Summons a Warden from the deck onto a cell, paying its cost.
## Returns an ActionResult.Code; state is unchanged unless it is OK.
func try_place(warden_id: StringName, cell: Vector2i) -> int:
	var code := check_place(warden_id, cell)
	if code != ActionResult.Code.OK:
		return code
	var definition := deck.find(warden_id)
	var unit := WardenUnit.new(_next_unit_id, definition, cell)
	_next_unit_id += 1
	economy.try_spend(definition.summon_cost)
	grid.place(cell, unit.unit_id)
	_units[unit.unit_id] = unit
	warden_placed.emit(unit)
	return ActionResult.Code.OK


## Removes a Warden without refund (used by the debug board reset; dismiss
## with refund is a Stage 6 rule). Returns an ActionResult.Code.
func remove_unit(unit_id: int) -> int:
	var unit: WardenUnit = _units.get(unit_id)
	if unit == null:
		return ActionResult.Code.UNKNOWN_UNIT
	grid.clear(unit.cell)
	_units.erase(unit_id)
	warden_removed.emit(unit)
	return ActionResult.Code.OK


func remove_all_units() -> void:
	for unit_id: int in _units.keys():
		remove_unit(unit_id)


func get_unit(unit_id: int) -> WardenUnit:
	return _units.get(unit_id)


func get_unit_at(cell: Vector2i) -> WardenUnit:
	var unit_id := grid.get_occupant(cell)
	return null if unit_id == GridModel.EMPTY else _units.get(unit_id)


func get_units() -> Array[WardenUnit]:
	var result: Array[WardenUnit] = []
	for unit: WardenUnit in _units.values():
		result.append(unit)
	return result


func unit_count() -> int:
	return _units.size()
