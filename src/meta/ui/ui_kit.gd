class_name UiKit
extends RefCounted
## Painted UI art cut from Luke's "Riftwarden UI & Sprite Kit" sheet by
## tools/slice_ui_kit.py (assets/ui/kit/). Every lookup returns null when the
## file is missing, and callers then fall back to their drawn versions
## (MenuIcon, FactionEmblem, ChestView), so the menus never depend on it.

const DIR := "res://assets/ui/kit/"
const HOME_DIR := "res://assets/ui/home/"
## MenuIcon kind -> kit file. The kit has no house or card-stack icon, so
## "home" and "deck" stay drawn. Shop uses the chest icon, as in the mockup.
const ICONS: Dictionary = {
	"trophy": "trophy", "gold": "gold", "gem": "gem", "xp": "xp",
	"battle": "icon_battle", "clan": "icon_clan", "shop": "icon_chests",
	"quests": "icon_quests", "road": "icon_road", "ranks": "icon_ranks",
	"chest": "chest_bronze", "chests": "icon_chests",
}
const FACTION_FILES: Dictionary = {
	"Iron & Gear": "iron_gear", "Verdant Wilds": "verdant_wilds",
	"Abyssal Choir": "abyssal_choir", "Sunforged": "sunforged",
}

static var _cache: Dictionary = {}
## Set false (tests, or a future setting) to force the drawn fallbacks.
static var enabled: bool = true


static func load_png(file: String) -> Texture2D:
	if not enabled:
		return null
	if not _cache.has(file):
		_cache[file] = load(file) as Texture2D if ResourceLoader.exists(file) else null
	return _cache[file] as Texture2D


static func icon(kind: String) -> Texture2D:
	if not ICONS.has(kind):
		return null
	return load_png(DIR + str(ICONS[kind]) + ".png")


static func emblem(faction: String) -> Texture2D:
	if not FACTION_FILES.has(faction):
		return null
	return load_png(DIR + "emblem_" + str(FACTION_FILES[faction]) + ".png")


## Closed chest art for a ChestSystem type ("bronze", "gold", "faction_<f>").
static func chest(type: String) -> Texture2D:
	var file := type.trim_prefix(ChestSystem.FACTION_PREFIX)
	return load_png(DIR + "chest_" + file + ".png")


static func texture(file_name: String) -> Texture2D:
	return load_png(DIR + file_name + ".png")


static func home_prop(file_name: String) -> Texture2D:
	return load_png(HOME_DIR + file_name + ".png")


## Rect of `texture` fitted (aspect kept) and centred inside `box`.
static func fit(tex: Texture2D, box: Rect2) -> Rect2:
	var s := tex.get_size()
	var k := minf(box.size.x / s.x, box.size.y / s.y)
	var size := s * k
	return Rect2(box.position + (box.size - size) * 0.5, size)
