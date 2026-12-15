class_name CardPortraits
extends RefCounted
## Pre-rendered character portraits for card tiles, one PNG per card in
## assets/cards/portraits/ (made by tools/render_card_portraits.gd from the
## same UnitRig figures used in battle). Missing files return null, and the
## tile falls back to its monogram.

const DIR := "res://assets/cards/portraits/"

## Kept alive here: a texture drawn in _draw() must outlive the call.
static var _cache: Dictionary = {}


static func get_portrait(card_id: String) -> Texture2D:
	if not _cache.has(card_id):
		var path := DIR + card_id + ".png"
		_cache[card_id] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _cache[card_id] as Texture2D
