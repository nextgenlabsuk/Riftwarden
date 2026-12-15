extends CardAbility
## Solar Cartographer · Star-Line Chart (on_board_event).
## Charts `marked_tiles` star-line tiles and moves them every shift interval.
## When a merge lands on one of its tiles (the board event named in the JSON)
## it refunds part of the current spawn cost as mana. Merge bonus: a bigger
## refund and faster shifts.

var _shift_timer: float = 0.0


func shift_interval() -> float:
	return maxf(unit.param("shift_interval_sec") - unit.bonus("shift_interval_reduction_sec"), 1.0)


func on_added() -> void:
	_chart()


func on_removed() -> void:
	battle.board.clear_star_tiles(unit.unit_id)


func on_tick(delta: float) -> void:
	_shift_timer += delta
	if _shift_timer >= shift_interval():
		_shift_timer = 0.0
		_chart()


func on_board_event(event: String, data: Dictionary) -> void:
	if event != str(unit.ability.get("event", "")) or int(data.get("owner_id", 0)) != unit.unit_id:
		return
	var percent := unit.param("mana_refund_percent") + unit.bonus("mana_refund_percent_add")
	battle.add_mana(battle.spawn_cost * percent)
	announce("refund on tile %d" % int(data.get("tile", -1)))


## Picks new star-line tiles at random from the tiles other Cartographers
## have not taken, never the Cartographer's own tile.
func _chart() -> void:
	var free: Array[int] = []
	for tile in range(CardBoard.tile_count()):
		var owner := int(battle.board.star_tiles.get(tile, unit.unit_id))
		if tile != unit.tile_index and owner == unit.unit_id:
			free.append(tile)
	var picked := PackedInt32Array()
	for i in int(unit.param("marked_tiles", 2.0)):
		if free.is_empty():
			break
		picked.append(free.pop_at(battle.rng.randi_range(0, free.size() - 1)))
	picked.sort()
	battle.board.set_star_tiles(unit.unit_id, picked)
