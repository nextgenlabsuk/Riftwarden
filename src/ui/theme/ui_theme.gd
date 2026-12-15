class_name UiTheme
extends RefCounted
## The Riftwarden interface theme, built in code so it is easy to review.
## Carved dark stone panels framed in gold, with parchment-coloured text.

const PANEL_BG: Color = Color(0.17, 0.13, 0.1, 0.94)
const PANEL_BG_LIGHT: Color = Color(0.27, 0.21, 0.15, 0.96)
const PANEL_BORDER: Color = Color(0.86, 0.66, 0.3, 1.0)
const PANEL_BORDER_DARK: Color = Color(0.45, 0.32, 0.14, 1.0)
const PARCHMENT: Color = Color(0.93, 0.85, 0.66)
const TEXT: Color = Color(0.98, 0.93, 0.8)
const TEXT_DIM: Color = Color(0.8, 0.7, 0.52)
const ACCENT: Color = Color(0.36, 0.86, 0.92)
const GOLD: Color = Color(0.98, 0.82, 0.4)
const DANGER: Color = Color(1.0, 0.4, 0.35)
const ENERGY: Color = Color(0.42, 0.82, 1.0)

const FONT_SMALL: int = 20
const FONT_BODY: int = 24
const FONT_TITLE: int = 30
const FONT_HUGE: int = 44


static func create() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = FONT_BODY
	theme.set_stylebox("panel", "PanelContainer", panel_style())
	theme.set_color("font_color", "Label", TEXT)
	theme.set_color("font_outline_color", "Label", Color(0.08, 0.05, 0.02, 0.9))
	theme.set_constant("outline_size", "Label", 4)
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		theme.set_stylebox(state, "Button", button_style(state))
	theme.set_color("font_color", "Button", Color(0.2, 0.12, 0.04))
	theme.set_color("font_hover_color", "Button", Color(0.15, 0.08, 0.02))
	theme.set_color("font_pressed_color", "Button", Color(0.15, 0.08, 0.02))
	theme.set_color("font_disabled_color", "Button", Color(0.55, 0.48, 0.38))
	theme.set_constant("separation", "VBoxContainer", 8)
	theme.set_constant("separation", "HBoxContainer", 12)

	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(0.08, 0.06, 0.04)
	bar_bg.border_color = PANEL_BORDER_DARK
	bar_bg.set_border_width_all(2)
	bar_bg.set_corner_radius_all(6)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = ACCENT
	bar_fill.set_corner_radius_all(6)
	theme.set_stylebox("background", "ProgressBar", bar_bg)
	theme.set_stylebox("fill", "ProgressBar", bar_fill)
	theme.set_font_size("font_size", "ProgressBar", FONT_SMALL)
	return theme


static func panel_style(border: Color = PANEL_BORDER, background: Color = PANEL_BG) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(3)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(16)
	style.shadow_color = Color(0, 0, 0, 0.45)
	style.shadow_size = 6
	style.shadow_offset = Vector2(0, 3)
	style.anti_aliasing = true
	return style


## Gold-and-parchment buttons.
static func button_style(state: String) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	match state:
		"hover":
			style.bg_color = Color(0.98, 0.88, 0.6)
		"pressed":
			style.bg_color = Color(0.82, 0.68, 0.4)
		"disabled":
			style.bg_color = Color(0.3, 0.25, 0.19)
		_:
			style.bg_color = PARCHMENT
	style.border_color = PANEL_BORDER if state != "disabled" else PANEL_BORDER_DARK
	style.set_border_width_all(3)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(10)
	style.shadow_color = Color(0, 0, 0, 0.4)
	style.shadow_size = 3
	style.shadow_offset = Vector2(0, 2)
	return style


## A small all-caps heading in gold, used for panel sections.
static func make_heading(text: String) -> Label:
	var label := make_label(text.to_upper(), FONT_SMALL, PANEL_BORDER)
	return label


static func make_label(text: String, size: int = FONT_BODY, color: Color = TEXT) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


static func fill_bar_color(bar: ProgressBar, color: Color) -> void:
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(6)
	bar.add_theme_stylebox_override("fill", fill)
