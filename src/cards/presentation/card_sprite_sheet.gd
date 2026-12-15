class_name CardSpriteSheet
extends RefCounted
## 8-direction sprite sheets for every card's unit, made by
## tools/render_sprite_sheets.gd from the same UnitRig figures used in battle.
## Each sheet is 8 columns (facings) by 8 rows (4 idle, then 4 attack frames);
## assets/cards/sprites/sprite_sheets.json holds the layout and each card's
## pivot (the pixel under the figure's feet).
##
## frames(card_id) builds a SpriteFrames for an AnimatedSprite2D with the
## animations "idle_<facing>" and "attack_<facing>", for example "idle_down" or
## "attack_up_left". Missing sheets return null.

const DIR := "res://assets/cards/sprites/"
const META := DIR + "sprite_sheets.json"
const FACINGS: Array[String] = ["down", "down_right", "right", "up_right", "up", "up_left", "left", "down_left"]

static var _meta: Dictionary = {}
static var _frames: Dictionary = {}


static func meta() -> Dictionary:
	if _meta.is_empty() and FileAccess.file_exists(META):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(META))
		if parsed is Dictionary:
			_meta = parsed
	return _meta


static func sheet(card_id: String) -> Texture2D:
	var path := DIR + card_id + ".png"
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


## The facing name for a direction on screen (x right, y down), e.g. the way
## a unit is moving or the direction to its target.
static func facing_for(direction: Vector2) -> String:
	if direction.length_squared() < 0.000001:
		return "down"
	# 0 = down, counting toward the right (screen space has y pointing down).
	var angle := atan2(direction.x, direction.y)
	var index := posmod(roundi(angle / (PI / 4.0)), 8)
	return FACINGS[index]


## Pixel under the figure's feet in every frame of this card's sheet.
static func pivot(card_id: String) -> Vector2:
	var cards: Dictionary = meta().get("cards", {})
	var entry: Dictionary = cards.get(card_id, {})
	var point: Array = entry.get("pivot", [])
	if point.size() < 2:
		var size := float(meta().get("frame_size", 256))
		return Vector2(size * 0.5, size * 0.8)
	return Vector2(float(point[0]), float(point[1]))


static func frames(card_id: String) -> SpriteFrames:
	if _frames.has(card_id):
		return _frames[card_id] as SpriteFrames
	var texture := sheet(card_id)
	var info := meta()
	if texture == null or info.is_empty():
		return null
	var size := int(info.get("frame_size", 256))
	var rows: Dictionary = info.get("rows", {})
	var fps: Dictionary = info.get("fps", {})
	var result := SpriteFrames.new()
	result.remove_animation("default")
	for action: String in rows:
		var span: Array = rows[action]
		for column in FACINGS.size():
			var animation := "%s_%s" % [action, FACINGS[column]]
			result.add_animation(animation)
			result.set_animation_speed(animation, float(fps.get(action, 8)))
			result.set_animation_loop(animation, action == "idle")
			for row in range(int(span[0]), int(span[0]) + int(span[1])):
				var frame := AtlasTexture.new()
				frame.atlas = texture
				frame.region = Rect2(column * size, row * size, size, size)
				result.add_frame(animation, frame)
	_frames[card_id] = result
	return result
