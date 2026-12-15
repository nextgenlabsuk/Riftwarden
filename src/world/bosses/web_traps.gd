extends TimedBossBehavior
## Gloom Weaver: spins shadow webs over random grid tiles, empty or not.
## A unit on a webbed tile attacks at attack_speed_multiplier speed, and
## (when blocks_summon is set) Summon never places a unit on a webbed tile.


func fire() -> void:
	var all_tiles := PackedInt32Array()
	for tile in CardBoard.tile_count():
		if not battle.board.has_web(tile):
			all_tiles.append(tile)
	var tiles := pick_tiles(all_tiles, int(number("tiles", 3.0)))
	for tile in tiles:
		battle.board.add_web(tile, number("duration_sec", 8.0), number("attack_speed_multiplier", 0.5),
				bool(params.get("blocks_summon", true)))
	battle.webs_spawned.emit(tiles, enemy)
