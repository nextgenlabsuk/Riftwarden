class_name UnitArt
extends RefCounted
## Painted unit art: four directional sprites per unit, in its own folder:
##
##   assets/units/<faction>/<card_id>/<card_id>_{up,down,left,right}.png
##   assets/units/<faction>/<card_id>/<card_id>_portrait.png   (card tile)
##
## Made by tools/slice_unit_sheet.py (2 x 2 turnaround sheets) or
## tools/import_unit_art.gd (single paintings). Every sprite is a transparent
## CANVAS x CANVAS image with the unit centred on its feet, feet on BASELINE.
## A unit with no art (or any of its four views missing) returns null / false,
## and the procedural UnitRig figure is used instead.

const DIR := "res://assets/units/"
const CANVAS := 512
const BASELINE := 448
const DIRECTIONS: Array[String] = ["up", "down", "left", "right"]
## Eight-direction views (tools/slice_ui_kit.py), clockwise from facing the
## camera, in the order of Luke's 8-directional sheet:
##   assets/units/<faction>/<card_id>/dir8/<card_id>_<direction>.png
## Each is a CANVAS8 square with the feet centred on BASELINE8.
const DIRECTIONS_8: Array[String] = ["down", "down_right", "right", "up_right", "up", "up_left", "left", "down_left"]
const CANVAS8 := 256
const BASELINE8 := 232
const FACTION_DIRS: Dictionary = {
	"ig": "iron_gear", "vw": "verdant_wilds", "ac": "abyssal_choir", "sf": "sunforged",
}

## Kept alive here: a texture drawn in _draw() must outlive the call.
static var _cache: Dictionary = {}


static func folder(card_id: String) -> String:
	return DIR + str(FACTION_DIRS.get(card_id.left(2), "other")) + "/" + card_id + "/"


static func path(card_id: String, view: String) -> String:
	return folder(card_id) + card_id + "_" + view + ".png"


## One directional view ("up", "down", "left", "right") or "portrait".
static func texture(card_id: String, view: String = "down") -> Texture2D:
	var file := path(card_id, view)
	if not _cache.has(file):
		_cache[file] = load(file) as Texture2D if ResourceLoader.exists(file) else null
	return _cache[file] as Texture2D


## True only when all four directions exist.
static func has_art(card_id: String) -> bool:
	for view in DIRECTIONS:
		if texture(card_id, view) == null:
			return false
	return true


## One of DIRECTIONS_8, or null when the unit has no 8-direction art.
static func texture_8(card_id: String, direction: String) -> Texture2D:
	var file := folder(card_id) + "dir8/" + card_id + "_" + direction + ".png"
	if not _cache.has(file):
		_cache[file] = load(file) as Texture2D if ResourceLoader.exists(file) else null
	return _cache[file] as Texture2D


## True only when all eight directions exist.
static func has_art_8(card_id: String) -> bool:
	for direction in DIRECTIONS_8:
		if texture_8(card_id, direction) == null:
			return false
	return true


## Which of the eight views faces along a screen-space vector (x right,
## y down). A zero vector faces the camera ("down").
static func direction_8(facing: Vector2) -> String:
	if facing.length_squared() < 0.000001:
		return "down"
	var turn := atan2(facing.x, facing.y)  # down 0, right PI/2, up PI, left -PI/2
	var step := int(round(turn / (PI / 4.0)))
	return DIRECTIONS_8[posmod(step, 8)]


## The Home-screen squad pose (from the Active Squad sheet), or null.
static func hero(card_id: String) -> Texture2D:
	return texture(card_id, "hero")


static func portrait(card_id: String) -> Texture2D:
	return texture(card_id, "portrait")


## Which of the four views shows a figure turned to this yaw (radians about
## Y; 0 faces +Z, toward the camera, PI/2 faces +X, screen right).
static func view_for_yaw(yaw: float) -> String:
	var turn := wrapf(yaw, -PI, PI)
	if absf(turn) <= PI / 4.0:
		return "down"
	if absf(turn) >= 3.0 * PI / 4.0:
		return "up"
	return "right" if turn > 0.0 else "left"


## Pixel offset (Sprite2D/Sprite3D, y up) that puts the node origin at the feet.
static func feet_offset_3d() -> Vector2:
	return Vector2(0.0, BASELINE - CANVAS * 0.5)
