class_name ArenaSkin
extends RefCounted
## Optional painted skins for the arena HUD, Summon button and board.
##
## Drop PNGs into res://assets/ui/arena/ with the names in FILES and they are
## used automatically (as StyleBoxTexture nine-patches or material textures).
## A missing file falls back to the built-in drawn style, so the scene always
## runs with zero missing-resource errors. Existence is checked with
## ResourceLoader.exists(), so nothing is loaded that isn't there.

const DIR: String = "res://assets/ui/arena/"

## Skin name -> what it is, for artists (see docs/ARENA_ART.md).
const FILES: Dictionary = {
	"hud_pill": "Dark blue rounded pill behind trophies, gold and other counters (9-slice).",
	"hud_banner": "Red wave banner with a gold rim (9-slice).",
	"hud_bar_bg": "Empty track of the wave/boss bar (9-slice).",
	"hud_bar_fill": "Red fill of the wave/boss bar (9-slice).",
	"mana_pill": "Mana readout pill, blue with a light rim (9-slice).",
	"avatar_frame": "Gold square frame drawn over the player portrait.",
	"heart_full": "One full heart.",
	"heart_empty": "One lost heart.",
	"summon_button": "Round gold Summon button face, idle.",
	"summon_button_hover": "Summon face, hovered (optional).",
	"summon_button_pressed": "Summon face, pressed (optional).",
	"summon_button_disabled": "Summon face, can't summon (optional).",
	"summon_glow": "Soft radial glow behind the Summon button (additive).",
	"board_tile": "One carved tile top, square.",
	"board_frame": "Wood grain for the board frame, tiles along X.",
}

## 9-slice margins (left, top, right, bottom) in texture pixels.
const MARGINS: Dictionary = {
	"hud_pill": Vector4(24, 18, 24, 18),
	"hud_banner": Vector4(28, 24, 28, 28),
	"hud_bar_bg": Vector4(12, 8, 12, 8),
	"hud_bar_fill": Vector4(12, 8, 12, 8),
	"mana_pill": Vector4(28, 20, 28, 20),
}


static func has(skin: String) -> bool:
	return ResourceLoader.exists(DIR + skin + ".png")


## Loaded skins, kept alive here: a texture drawn in _draw() must outlive
## the call, or the canvas draws a blank white rectangle.
static var _cache: Dictionary = {}


## The skin's texture, or null when the file isn't in the project.
static func texture(skin: String) -> Texture2D:
	if not _cache.has(skin):
		_cache[skin] = load(DIR + skin + ".png") as Texture2D if has(skin) else null
	return _cache[skin] as Texture2D


## A StyleBoxTexture for the skin when its PNG exists, else the fallback.
## The fallback's content margins are kept either way, so layouts match.
static func style(skin: String, fallback: StyleBox) -> StyleBox:
	var tex := texture(skin)
	if tex == null:
		return fallback
	var box := StyleBoxTexture.new()
	box.texture = tex
	var m: Vector4 = MARGINS.get(skin, Vector4(16, 16, 16, 16))
	box.texture_margin_left = m.x
	box.texture_margin_top = m.y
	box.texture_margin_right = m.z
	box.texture_margin_bottom = m.w
	box.content_margin_left = fallback.get_content_margin(SIDE_LEFT)
	box.content_margin_top = fallback.get_content_margin(SIDE_TOP)
	box.content_margin_right = fallback.get_content_margin(SIDE_RIGHT)
	box.content_margin_bottom = fallback.get_content_margin(SIDE_BOTTOM)
	return box
