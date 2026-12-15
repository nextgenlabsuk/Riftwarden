class_name MenuTheme
extends RefCounted
## Dark fantasy slate palette with metallic gold accents for the portrait
## menus. Sizes are in the menu's 720-wide logical space.

const BG_TOP := Color(0.09, 0.105, 0.135)
const BG_BOTTOM := Color(0.045, 0.05, 0.07)
const PANEL := Color(0.13, 0.15, 0.19)
const PANEL_LIGHT := Color(0.18, 0.205, 0.255)
const PANEL_DARK := Color(0.075, 0.085, 0.11)
const GOLD := Color(0.86, 0.68, 0.31)
const GOLD_LIGHT := Color(0.98, 0.86, 0.52)
const GOLD_DARK := Color(0.45, 0.33, 0.14)
const TEXT := Color(0.93, 0.92, 0.88)
const TEXT_DIM := Color(0.62, 0.66, 0.73)
const GEM := Color(0.45, 0.85, 0.95)
const TROPHY := Color(1.0, 0.78, 0.3)
const GOOD := Color(0.45, 0.85, 0.5)
const DISABLED := Color(0.35, 0.37, 0.42)

const FONT_SMALL := 16
const FONT_BODY := 20
const FONT_TITLE := 26
const FONT_HUGE := 36

const RARITY_COLORS: Dictionary = {
	"Common": Color(0.66, 0.69, 0.73),
	"Rare": Color(0.29, 0.58, 0.98),
	"Epic": Color(0.66, 0.38, 0.96),
	"Legendary": Color(1.0, 0.74, 0.25),
}
const FACTION_COLORS: Dictionary = {
	"Iron & Gear": Color(0.78, 0.5, 0.26),
	"Verdant Wilds": Color(0.33, 0.72, 0.36),
	"Abyssal Choir": Color(0.52, 0.34, 0.86),
	"Sunforged": Color(0.96, 0.76, 0.3),
}


static func rarity_color(rarity: String) -> Color:
	return RARITY_COLORS.get(rarity, TEXT_DIM) as Color


static func faction_color(faction: String) -> Color:
	return FACTION_COLORS.get(faction, GOLD) as Color


static func create() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = FONT_BODY
	theme.set_color("font_color", "Label", TEXT)
	theme.set_color("font_outline_color", "Label", Color(0, 0, 0, 0.6))
	theme.set_constant("separation", "VBoxContainer", 10)
	theme.set_constant("separation", "HBoxContainer", 10)
	theme.set_stylebox("normal", "Button", button_style(PANEL_LIGHT, GOLD))
	theme.set_stylebox("hover", "Button", button_style(PANEL_LIGHT.lightened(0.08), GOLD_LIGHT))
	theme.set_stylebox("pressed", "Button", button_style(PANEL_DARK, GOLD_LIGHT))
	theme.set_stylebox("disabled", "Button", button_style(PANEL_DARK, DISABLED))
	theme.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	theme.set_color("font_color", "Button", GOLD_LIGHT)
	theme.set_color("font_hover_color", "Button", Color.WHITE)
	theme.set_color("font_pressed_color", "Button", GOLD_LIGHT)
	theme.set_color("font_disabled_color", "Button", TEXT_DIM)
	theme.set_font_size("font_size", "Button", FONT_BODY)
	theme.set_stylebox("panel", "PanelContainer", panel_style())
	theme.set_stylebox("background", "ProgressBar", bar_style(PANEL_DARK))
	theme.set_stylebox("fill", "ProgressBar", bar_style(GOLD))
	theme.set_stylebox("slider", "HSlider", bar_style(PANEL_DARK, 6))
	theme.set_stylebox("grabber_area", "HSlider", bar_style(GOLD, 6))
	theme.set_stylebox("grabber_area_highlight", "HSlider", bar_style(GOLD_LIGHT, 6))
	return theme


static func panel_style(background: Color = PANEL, border: Color = GOLD_DARK, width: int = 2, radius: int = 14) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	style.shadow_color = Color(0, 0, 0, 0.35)
	style.shadow_size = 6
	style.shadow_offset = Vector2(0, 3)
	return style


static func button_style(background: Color, border: Color) -> StyleBoxFlat:
	var style := panel_style(background, border, 2, 10)
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	style.shadow_size = 3
	return style


static func bar_style(color: Color, height: int = 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(8)
	if height > 0:
		style.content_margin_top = height * 0.5
		style.content_margin_bottom = height * 0.5
	return style


static func chip_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(color, 0.18)
	style.border_color = Color(color, 0.85)
	style.set_border_width_all(1)
	style.set_corner_radius_all(12)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	return style


static func label(text: String, size: int = FONT_BODY, color: Color = TEXT) -> Label:
	var node := Label.new()
	node.text = text
	node.add_theme_font_size_override("font_size", size)
	node.add_theme_color_override("font_color", color)
	return node


static func wrapped(text: String, size: int = FONT_BODY, color: Color = TEXT) -> Label:
	var node := label(text, size, color)
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	node.custom_minimum_size.x = 100
	return node


## A small rounded tag such as a role or rarity.
static func chip(text: String, color: Color) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", chip_style(color))
	panel.add_child(label(text, FONT_SMALL, color.lightened(0.35)))
	return panel


## A gold section heading with a thin rule.
static func heading(text: String) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	box.add_child(label(text.to_upper(), FONT_SMALL + 2, GOLD_LIGHT))
	var rule := ColorRect.new()
	rule.color = Color(GOLD, 0.45)
	rule.custom_minimum_size.y = 2
	box.add_child(rule)
	return box


static func bar(value: float, max_value: float, color: Color = GOLD) -> ProgressBar:
	var progress := ProgressBar.new()
	progress.max_value = maxf(max_value, 1.0)
	progress.value = value
	progress.show_percentage = false
	progress.custom_minimum_size.y = 14
	progress.add_theme_stylebox_override("fill", bar_style(color))
	return progress


## 12345 -> "12,345".
static func thousands(value: int) -> String:
	var text := str(absi(value))
	var out := ""
	while text.length() > 3:
		out = "," + text.right(3) + out
		text = text.left(text.length() - 3)
	return ("-" if value < 0 else "") + text + out
