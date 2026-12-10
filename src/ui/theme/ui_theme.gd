class_name UiTheme
extends RefCounted
## The Riftwarden interface theme, built in code so it is easy to review.

const PANEL_BG: Color = Color(0.055, 0.07, 0.12, 0.88)
const PANEL_BORDER: Color = Color(0.36, 0.46, 0.62, 0.65)
const TEXT: Color = Color(0.92, 0.94, 0.98)
const TEXT_DIM: Color = Color(0.62, 0.67, 0.76)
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
	theme.set_constant("separation", "VBoxContainer", 8)
	theme.set_constant("separation", "HBoxContainer", 12)

	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(0.12, 0.14, 0.2)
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
	style.set_border_width_all(2)
	style.set_corner_radius_all(14)
	style.set_content_margin_all(16)
	return style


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
