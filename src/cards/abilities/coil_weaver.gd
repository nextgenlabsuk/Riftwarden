extends CardAbility
## Coil Weaver · Arc Conduit (on_interval).
## Links its own tile to the nearest `linked_tiles` tiles (occupied ones
## first) with an electric tether. While it lasts, every tethered tile zaps
## the enemy nearest its track anchor once a second for tick damage and a
## slow. The board ticks tethers (CardBattle._tick_tethers).
## Merge bonus: the arc lasts longer, and from rank 3 the first zap of each
## tile also micro-stuns.


func on_trigger(_target: CardEnemy) -> void:
	var tiles := PackedInt32Array([unit.tile_index])
	for tile in _nearest_tiles(int(unit.param("linked_tiles", 2.0))):
		tiles.append(tile)
	var stun := 0.0
	if unit.merge_bonus_active() and unit.merge_rank >= int(unit.bonus("min_rank_for_stun", 99.0)):
		stun = unit.bonus("high_rank_micro_stun_sec")
	battle.board.add_tether({
		"source_id": unit.unit_id,
		"tiles": tiles,
		"remaining": unit.param("arc_duration_sec") + unit.bonus("arc_duration_add_sec"),
		"tick_timer": 0.0,
		"tick_damage": scaled(unit.param("tick_damage")),
		"slow_percent": unit.param("slow_percent"),
		"stun": stun,
		"stunned_tiles": PackedInt32Array(),
	})
	announce("tiles %s" % str(tiles))


func on_removed() -> void:
	battle.board.remove_tethers_from(unit.unit_id)


## Occupied tiles nearest first, then empty ones, so the arc links allies.
func _nearest_tiles(count: int) -> PackedInt32Array:
	var occupied: Array[int] = []
	var empty: Array[int] = []
	for tile in range(CardBoard.tile_count()):
		if tile == unit.tile_index:
			continue
		if battle.board.is_empty(tile):
			empty.append(tile)
		else:
			occupied.append(tile)
	var by_distance := func(a: int, b: int) -> bool:
		var da := CardBoard.tile_distance(unit.tile_index, a)
		var db := CardBoard.tile_distance(unit.tile_index, b)
		return da < db or (da == db and a < b)
	occupied.sort_custom(by_distance)
	empty.sort_custom(by_distance)
	var out := PackedInt32Array()
	for tile in occupied + empty:
		if out.size() >= count:
			break
		out.append(tile)
	return out
