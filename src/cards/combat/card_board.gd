class_name CardBoard
extends RefCounted
## The 5×3 deployment grid and its tile-level modifiers.
##
## Tiles are numbered row by row: index = row * COLUMNS + column, so 0–4 is the
## top row. Each tile also has an anchor on the track (the track point it
## faces), used for "closest" targeting and tether zaps.
##
## Tile modifiers:
## - tethers: Coil Weaver arcs linking tiles; each linked tile zaps the enemy
##   nearest its anchor once a second.
## - star_tiles: Solar Cartographer star-lines; a merge that lands on one
##   refunds mana.
## - wards: Aegis Warden wards; each charge negates one saboteur debuff on a
##   unit standing on that tile.

const COLUMNS := 5
const ROWS := 3

## tile index -> CardUnit
var units: Dictionary = {}
## Each tether: {"source_id", "tiles": PackedInt32Array, "remaining",
## "tick_timer", "tick_damage", "slow_percent", "stun"}.
var tethers: Array[Dictionary] = []
## tile index -> id of the Cartographer that owns the star-line.
var star_tiles: Dictionary = {}
## tile index -> {"charges", "source_id"}
var wards: Dictionary = {}
## Boss tile effects. tile -> seconds left (Golem Chief stuns).
var tile_stuns: Dictionary = {}
## tile -> {"remaining", "attack_speed_multiplier", "blocks_summon"} (Gloom Weaver webs).
var webs: Dictionary = {}


static func tile_count() -> int:
	return COLUMNS * ROWS


static func is_valid_tile(tile: int) -> bool:
	return tile >= 0 and tile < COLUMNS * ROWS


static func tile_column(tile: int) -> int:
	return tile % COLUMNS


static func tile_row(tile: int) -> int:
	return tile / COLUMNS


static func tile_at(column: int, row: int) -> int:
	if column < 0 or column >= COLUMNS or row < 0 or row >= ROWS:
		return -1
	return row * COLUMNS + column


## Up, down, left and right neighbours inside the grid.
static func neighbours(tile: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var column := tile_column(tile)
	var row := tile_row(tile)
	for offset: Vector2i in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
		var other := tile_at(column + offset.x, row + offset.y)
		if other >= 0:
			out.append(other)
	return out


## Grid steps between two tiles (Manhattan distance).
static func tile_distance(a: int, b: int) -> int:
	return absi(tile_column(a) - tile_column(b)) + absi(tile_row(a) - tile_row(b))


## The track position a tile faces: columns spread evenly along the track.
static func track_anchor(tile: int, track_length: float) -> float:
	return (float(tile_column(tile)) + 0.5) / COLUMNS * track_length


func is_empty(tile: int) -> bool:
	return is_valid_tile(tile) and not units.has(tile)


func unit_at(tile: int) -> CardUnit:
	return units.get(tile) as CardUnit


func place(unit: CardUnit) -> bool:
	if not is_empty(unit.tile_index):
		return false
	units[unit.tile_index] = unit
	return true


func remove(unit: CardUnit) -> void:
	if units.get(unit.tile_index) == unit:
		units.erase(unit.tile_index)


func all_units() -> Array[CardUnit]:
	var out: Array[CardUnit] = []
	for tile in range(tile_count()):
		if units.has(tile):
			out.append(units[tile] as CardUnit)
	return out


func empty_tiles() -> PackedInt32Array:
	var out := PackedInt32Array()
	for tile in range(tile_count()):
		if not units.has(tile):
			out.append(tile)
	return out


func adjacent_units(tile: int) -> Array[CardUnit]:
	var out: Array[CardUnit] = []
	for other in neighbours(tile):
		if units.has(other):
			out.append(units[other] as CardUnit)
	return out


# --- Tethers -----------------------------------------------------------------

func add_tether(tether: Dictionary) -> void:
	# A Weaver keeps one arc at a time; a new cast replaces the old one.
	remove_tethers_from(int(tether["source_id"]))
	tethers.append(tether)


func remove_tethers_from(source_id: int) -> void:
	for i in range(tethers.size() - 1, -1, -1):
		if int(tethers[i]["source_id"]) == source_id:
			tethers.remove_at(i)


func tethered_tiles() -> PackedInt32Array:
	var out := PackedInt32Array()
	for tether in tethers:
		for tile: int in tether["tiles"] as PackedInt32Array:
			if not out.has(tile):
				out.append(tile)
	return out


# --- Star-lines --------------------------------------------------------------

func set_star_tiles(owner_id: int, tiles: PackedInt32Array) -> void:
	clear_star_tiles(owner_id)
	for tile in tiles:
		star_tiles[tile] = owner_id


func clear_star_tiles(owner_id: int) -> void:
	for tile: Variant in star_tiles.keys():
		if int(star_tiles[tile]) == owner_id:
			star_tiles.erase(tile)


func star_tiles_of(owner_id: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for tile: Variant in star_tiles.keys():
		if int(star_tiles[tile]) == owner_id:
			out.append(int(tile))
	out.sort()
	return out


# --- Wards -------------------------------------------------------------------

## Gives a tile ward charges, keeping the larger charge count.
func add_ward(tile: int, charges: int, source_id: int) -> void:
	var ward: Dictionary = wards.get(tile, {"charges": 0, "source_id": source_id})
	ward["charges"] = maxi(int(ward["charges"]), charges)
	ward["source_id"] = source_id
	wards[tile] = ward


func ward_charges(tile: int) -> int:
	return int((wards.get(tile, {}) as Dictionary).get("charges", 0))


## Uses one ward charge on a tile. Returns the ward's source unit id, or -1
## when the tile has no ward.
func consume_ward(tile: int) -> int:
	if ward_charges(tile) <= 0:
		return -1
	var ward: Dictionary = wards[tile]
	ward["charges"] = int(ward["charges"]) - 1
	var source := int(ward["source_id"])
	if int(ward["charges"]) <= 0:
		wards.erase(tile)
	return source


# --- Boss tile effects ---------------------------------------------------------

func stun_tile(tile: int, duration: float) -> void:
	tile_stuns[tile] = maxf(float(tile_stuns.get(tile, 0.0)), duration)


func is_tile_stunned(tile: int) -> bool:
	return float(tile_stuns.get(tile, 0.0)) > 0.0


func add_web(tile: int, duration: float, attack_speed_multiplier: float, blocks_summon: bool) -> void:
	webs[tile] = {"remaining": duration, "attack_speed_multiplier": attack_speed_multiplier, "blocks_summon": blocks_summon}


func has_web(tile: int) -> bool:
	return webs.has(tile)


func web_blocks_summon(tile: int) -> bool:
	return webs.has(tile) and bool((webs[tile] as Dictionary)["blocks_summon"])


## Empty tiles that Summon may use (not under a summon-blocking web).
func summonable_tiles() -> PackedInt32Array:
	var out := PackedInt32Array()
	for tile in empty_tiles():
		if not web_blocks_summon(tile):
			out.append(tile)
	return out


## Counts tile stuns and webs down and drops the expired ones.
func tick_tile_effects(delta: float) -> void:
	for tile: int in tile_stuns.keys():
		tile_stuns[tile] = float(tile_stuns[tile]) - delta
		if float(tile_stuns[tile]) <= 0.0:
			tile_stuns.erase(tile)
	for tile: int in webs.keys():
		var web := webs[tile] as Dictionary
		web["remaining"] = float(web["remaining"]) - delta
		if float(web["remaining"]) <= 0.0:
			webs.erase(tile)
