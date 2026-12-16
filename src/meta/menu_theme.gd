class_name MenuTheme
extends RefCounted
## Bright "vibrant tower arena" palette for the portrait menus: warm sand and
## parchment panels with crisp dark-ink outlines, meadow green, sky blue and
## glowing violet accents and warm gold highlights, plus the ornate panel and
## button styles (OrnateStyle). Sizes are in the menu's 720-wide logical space.

## Key colours from the art direction.
const MEADOW := Color("8ac946")
const SAND := Color("d8b77c")
const SKY := Color("57c4e5")
const VIOLET := Color("b45cff")
const INK := Color("2b241b")

const BG_TOP := Color("3aa9dc")
const BG_BOTTOM := Color("a5e2f2")
## Panels: parchment on top, warm sand below.
const PANEL := Color("e9cf98")
const PANEL_LIGHT := Color("f7e7c0")
const PANEL_DARK := Color("c9a46a")
## Deep blue for selected states and secondary buttons.
const ROYAL := Color("2f8fd0")
const GOLD := Color("f0a92e")
const GOLD_LIGHT := Color("ffd65a")
const GOLD_DARK := Color("9a6418")
const TEXT := INK
const TEXT_DIM := Color("6e5a3e")
const GEM := Color("2fb8e8")
const TROPHY := Color("ffc22e")
const GOOD := Color("4fae2a")
const DISABLED := Color("a59c8c")
## Small accent labels on parchment (section captions, highlights).
const HEADER := Color("b0560c")

const FONT_SMALL := 16
const FONT_BODY := 20
const FONT_TITLE := 26
const FONT_HUGE := 36

const RARITY_COLORS: Dictionary = {
	"Common": Color("9aa7b4"),
	"Rare": Color("2f8fe8"),
	"Epic": Color("b45cff"),
	"Legendary": Color("ffae1a"),
}
const FACTION_COLORS: Dictionary = {
	"Iron & Gear": Color("d77a2e"),
	"Verdant Wilds": Color("5cb82e"),
	"Abyssal Choir": Color("9a52f0"),
	"Sunforged": Color("f2b62a"),
}


static func rarity_color(rarity: String) -> Color:
	return RARITY_COLORS.get(rarity, TEXT_DIM) as Color


static func faction_color(faction: String) -> Color:
	return FACTION_COLORS.get(faction, GOLD) as Color


static func create() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = FONT_BODY
	theme.set_color("font_color", "Label", TEXT)
	theme.set_color("font_outline_color", "Label", Color(INK, 0.85))
	theme.set_constant("separation", "VBoxContainer", 10)
	theme.set_constant("separation", "HBoxContainer", 10)
	theme.set_stylebox("normal", "Button", button_ornate(SKY))
	theme.set_stylebox("hover", "Button", button_ornate(SKY.lightened(0.1)))
	theme.set_stylebox("pressed", "Button", button_ornate(SKY, true))
	theme.set_stylebox("disabled", "Button", button_ornate(DISABLED, false, Color("c8bda8")))
	theme.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	theme.set_color("font_color", "Button", Color.WHITE)
	theme.set_color("font_hover_color", "Button", Color.WHITE)
	theme.set_color("font_pressed_color", "Button", Color.WHITE)
	theme.set_color("font_disabled_color", "Button", Color("f3eee4"))
	theme.set_color("font_outline_color", "Button", INK)
	theme.set_constant("outline_size", "Button", 5)
	theme.set_font_size("font_size", "Button", FONT_BODY)
	theme.set_stylebox("panel", "PanelContainer", ornate())
	theme.set_color("font_color", "CheckButton", TEXT)
	for state in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		theme.set_color(state, "CheckButton", TEXT)
	theme.set_constant("outline_size", "CheckButton", 0)
	theme.set_color("font_color", "LineEdit", TEXT)
	theme.set_stylebox("background", "ProgressBar", bar_style(Color(INK, 0.55)))
	theme.set_stylebox("fill", "ProgressBar", bar_style(GOLD))
	theme.set_stylebox("slider", "HSlider", bar_style(Color(INK, 0.45), 6))
	theme.set_stylebox("grabber_area", "HSlider", bar_style(GOLD, 6))
	theme.set_stylebox("grabber_area_highlight", "HSlider", bar_style(GOLD_LIGHT, 6))
	return theme


## A panel in `background` with a gold-ish border (now an OrnateStyle: a
## gradient body and a bevelled border).
static func panel_style(background: Color = PANEL, border: Color = GOLD_DARK, width: int = 2, radius: int = 14) -> OrnateStyle:
	var style := OrnateStyle.make(background.lightened(0.12), background.darkened(0.12), border, float(width), float(radius))
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	style.shine = 0.1
	if width <= 0:
		style.rim_color = Color(0, 0, 0, 0)
	return style


static func button_style(background: Color, border: Color) -> OrnateStyle:
	return button_ornate(background, false, border)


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
	style.bg_color = Color(color.lightened(0.55), 0.9)
	style.border_color = Color(color.darkened(0.25), 0.95)
	style.set_border_width_all(2)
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
	panel.add_child(label(text, FONT_SMALL, color.darkened(0.55)))
	return panel


## A gold section heading (the ornate ribbon).
static func heading(text: String) -> Control:
	return ribbon(text)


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


# --- Ornate styles ---------------------------------------------------------------

## A gradient panel with a bevelled gold border (OrnateStyle).
static func ornate(top: Color = PANEL_LIGHT, bottom: Color = PANEL, border: Color = GOLD, width: float = 2.0, corner: float = 16.0) -> OrnateStyle:
	return OrnateStyle.make(top, bottom, border, width, corner)


## A raised button face in `color`: lighter at the top, darker at the bottom,
## gold rim. `down` is the pressed look (flatter, no shine).
static func button_ornate(color: Color, down: bool = false, border: Color = GOLD) -> OrnateStyle:
	var style := OrnateStyle.make(color.lightened(0.18 if not down else 0.0), color.darkened(0.28 if not down else 0.18), border, 2.0, 12.0)
	style.with_margins(14, 10)
	style.shine = 0.0 if down else 0.3
	style.shadow_size = 2.0 if down else 5.0
	style.shadow_offset = Vector2(0, 1 if down else 4)
	return style


## Gives a button the full set of ornate faces in `color`.
static func style_button(button: Button, color: Color, font_color: Color = Color.WHITE, border: Color = GOLD_LIGHT) -> Button:
	button.add_theme_stylebox_override("normal", button_ornate(color, false, border))
	button.add_theme_stylebox_override("hover", button_ornate(color.lightened(0.12), false, border.lightened(0.2)))
	button.add_theme_stylebox_override("pressed", button_ornate(color, true, border))
	button.add_theme_stylebox_override("disabled", button_ornate(DISABLED, false, Color("c8bda8")))
	button.add_theme_color_override("font_color", font_color)
	button.add_theme_color_override("font_hover_color", font_color.lightened(0.2))
	button.add_theme_color_override("font_pressed_color", font_color)
	button.add_theme_color_override("font_outline_color", INK)
	button.add_theme_constant_override("outline_size", 5 if font_color.get_luminance() > 0.5 else 0)
	juice(button)
	return button


## Squash on press and spring back on release (skipped with no tree yet).
static func juice(control: Control) -> void:
	if control.has_meta("juiced"):
		return
	control.set_meta("juiced", true)
	var squash := func(target: float) -> void:
		if not control.is_inside_tree():
			return
		control.pivot_offset = control.size * 0.5
		var tween := control.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(control, "scale", Vector2(target, target), 0.08 if target < 1.0 else 0.22)
	if control is BaseButton:
		(control as BaseButton).button_down.connect(squash.bind(0.94))
		(control as BaseButton).button_up.connect(squash.bind(1.0))


## A gold banner title with a dark outline.
static func title(text: String, size: int = FONT_TITLE, color: Color = GOLD_LIGHT) -> Label:
	var node := label(text, size, color)
	# Light text gets the dark-ink outline; dark text stands on its own.
	node.add_theme_constant_override("outline_size", 6 if color.get_luminance() > 0.45 else 0)
	node.add_theme_color_override("font_outline_color", INK)
	return node


## A section ribbon: a gold label between two fading rules.
static func ribbon(text: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var left := TextureRect.new()
	var right := TextureRect.new()
	for rule: TextureRect in [left, right]:
		var gradient := Gradient.new()
		gradient.set_color(0, Color(GOLD, 0.0) if rule == left else Color(GOLD, 0.8))
		gradient.set_color(1, Color(GOLD, 0.8) if rule == left else Color(GOLD, 0.0))
		var texture := GradientTexture2D.new()
		texture.gradient = gradient
		texture.width = 64
		texture.height = 2
		rule.texture = texture
		rule.stretch_mode = TextureRect.STRETCH_SCALE
		rule.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rule.custom_minimum_size = Vector2(20, 2)
		rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(left)
	row.add_child(title(text.to_upper(), FONT_SMALL + 3))
	row.add_child(right)
	return row


## Centres a fixed-size child (an icon) in its parent, whatever the parent's
## size becomes.
static func center(child: Control) -> void:
	var half := child.custom_minimum_size * 0.5
	child.anchor_left = 0.5
	child.anchor_right = 0.5
	child.anchor_top = 0.5
	child.anchor_bottom = 0.5
	child.offset_left = -half.x
	child.offset_right = half.x
	child.offset_top = -half.y
	child.offset_bottom = half.y
