class_name EnemyArt
extends RefCounted
## The 8-direction enemy atlas cut from Luke's sheet by
## tools/slice_enemy_sheet.py: one row per enemy type, one column per
## EnemyFacing.Dir, CELL x CELL pixels each with the feet on BASELINE.
##
## Spritesheet offsets: frame(type, dir) = Rect2(col * cell, row * cell, cell,
## cell) with col = the Dir value (DOWN 0, DOWN_RIGHT 1, RIGHT 2, UP_RIGHT 3,
## UP 4, UP_LEFT 5, LEFT 6, DOWN_LEFT 7) and row = the type's row in the
## layout (gear_grunt 0, spore_spitter 1, rift_creeper 2, bell_wraith 3,
## rust_juggernaut 4). A sheet that leaves a column out (not in "columns")
## uses the mirrored column flipped horizontally.

const ATLAS_PATH := "res://assets/enemies/enemy_atlas_8dir.png"
const LAYOUT_PATH := "res://assets/enemies/enemy_atlas_8dir.json"

static var _texture: Texture2D
static var _layout: Dictionary = {}
static var _loaded: bool = false


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var text := FileAccess.get_file_as_string(LAYOUT_PATH)
	var parsed: Variant = JSON.parse_string(text) if not text.is_empty() else null
	if parsed is Dictionary and ResourceLoader.exists(ATLAS_PATH):
		_layout = parsed as Dictionary
		_texture = load(ATLAS_PATH) as Texture2D


## Replaces the layout (tests); pass {} and null to reload from disk.
static func use_layout(layout: Dictionary, texture: Texture2D) -> void:
	_layout = layout
	_texture = texture
	_loaded = not layout.is_empty()


static func texture() -> Texture2D:
	_load()
	return _texture


static func has(enemy_type: String) -> bool:
	_load()
	return _texture != null and row_of(enemy_type) >= 0


static func row_of(enemy_type: String) -> int:
	_load()
	return (_layout.get("rows", []) as Array).find(enemy_type)


static func cell() -> float:
	_load()
	return float(_layout.get("cell", 160))


static func baseline() -> float:
	_load()
	return float(_layout.get("baseline", 150))


## {"rect": Rect2 in the atlas, "flip_h": bool} for one enemy and direction,
## or {} when the enemy has no art.
static func frame(enemy_type: String, dir: EnemyFacing.Dir) -> Dictionary:
	var row := row_of(enemy_type)
	if row < 0:
		return {}
	var columns := _layout.get("columns", EnemyFacing.NAMES) as Array
	var flip := false
	var column := columns.find(EnemyFacing.NAMES[dir])
	if column < 0:
		column = columns.find(EnemyFacing.NAMES[EnemyFacing.MIRROR[dir]])
		flip = true
	if column < 0:
		column = 0
		flip = false
	var size := cell()
	return {"rect": Rect2(column * size, row * size, size, size), "flip_h": flip}
