extends TimedBossBehavior
## Golem Chief: slams the ground and stuns random occupied tiles. Units on a
## stunned tile neither attack nor use abilities until it wears off.
## [Interpretation] A ward on the tile or a shield on the unit blocks the
## stun, as they block a saboteur's jam.


func fire() -> void:
	var occupied := PackedInt32Array()
	for unit in battle.board.all_units():
		occupied.append(unit.tile_index)
	var stunned := PackedInt32Array()
	for tile in pick_tiles(occupied, int(number("tiles", 2.0))):
		var unit := battle.board.unit_at(tile)
		if unit != null and bool(params.get("wards_and_shields_block", true)) and battle.block_board_attack(unit, enemy):
			continue
		battle.board.stun_tile(tile, number("duration_sec", 2.0))
		stunned.append(tile)
	battle.tiles_stunned.emit(stunned, enemy)
