class_name UnitArt
extends RefCounted
## Painted unit sprites imported by tools/import_unit_art.gd into
## assets/units/. Each is a transparent square canvas with the unit facing
## right, centred, feet on the same baseline. Missing files return null, so
## callers fall back to the procedural figures.

const DIR := "res://assets/units/"
const FULL_SIZE := 512
const BASELINE := 448

## Kept alive here: a texture drawn in _draw() must outlive the call.
static var _cache: Dictionary = {}


## The in-game (256 px) sprite, or the 512 master with full = true.
static func texture(card_id: String, full: bool = false) -> Texture2D:
	var path := DIR + card_id + ("" if full else "_256") + ".png"
	if not _cache.has(path):
		_cache[path] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _cache[path] as Texture2D


static func has_art(card_id: String) -> bool:
	return texture(card_id) != null


## Offset for a Sprite2D so its node origin sits at the unit's feet.
static func feet_offset(size: int) -> Vector2:
	var scale := float(size) / FULL_SIZE
	return Vector2(0.0, (FULL_SIZE * 0.5 - BASELINE) * scale)
