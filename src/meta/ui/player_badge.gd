class_name PlayerBadge
extends HBoxContainer
## The lobby's player badge: a round avatar (the portrait of the player's
## first deck card) in a gold ring, a level shield, the player's name and an
## XP bar. Tapping it emits `pressed` (the menu opens the account settings).

signal pressed

var profile: PlayerProfile
var _avatar: AvatarRing
var _name: Label
var _xp_bar: ProgressBar
var _xp_text: Label


func setup(player: PlayerProfile) -> PlayerBadge:
	profile = player
	name = "PlayerBadge"
	add_theme_constant_override("separation", 8)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_avatar = AvatarRing.new()
	_avatar.name = "Avatar"
	add_child(_avatar)
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", 3)
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.custom_minimum_size.x = 120
	add_child(text)
	_name = MenuTheme.title("", MenuTheme.FONT_SMALL + 1, MenuTheme.TEXT)
	_name.name = "PlayerName"
	_name.clip_text = true
	_name.add_theme_constant_override("outline_size", 4)
	text.add_child(_name)
	var bar_box := Control.new()
	bar_box.custom_minimum_size = Vector2(120, 18)
	text.add_child(bar_box)
	_xp_bar = MenuTheme.bar(0, 1, MenuTheme.GEM)
	_xp_bar.name = "XpBar"
	_xp_bar.custom_minimum_size.y = 16
	bar_box.add_child(_xp_bar)
	_xp_bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_xp_text = MenuTheme.label("", 11, Color.WHITE)
	_xp_text.name = "XpText"
	_xp_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_xp_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_xp_text.add_theme_constant_override("outline_size", 3)
	_xp_text.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	bar_box.add_child(_xp_text)
	_xp_text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	refresh()
	return self


func refresh() -> void:
	var info := profile.player_level()
	_name.text = profile.player_name
	_xp_bar.max_value = float(info["needed"])
	_xp_bar.value = float(info["into"])
	_xp_text.text = "%d / %d XP" % [int(info["into"]), int(info["needed"])]
	_avatar.card_id = profile.deck[0] if not profile.deck.is_empty() else ""
	_avatar.level = int(info["level"])
	_avatar.queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and not event.is_pressed():
		pressed.emit()
		accept_event()


## The round portrait with the level shield.
class AvatarRing:
	extends Control

	var card_id: String = ""
	var level: int = 1

	func _init() -> void:
		custom_minimum_size = Vector2(62, 62)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 2.0
		draw_circle(c + Vector2(0, 2), r + 2.0, Color(0, 0, 0, 0.4))
		draw_circle(c, r + 1.0, MenuTheme.GOLD_DARK)
		draw_circle(c, r, MenuTheme.GOLD)
		draw_circle(c, r - 3.0, MenuTheme.PANEL_DARK)
		var picture := CardPortraits.get_portrait(card_id) if not card_id.is_empty() else null
		if picture != null:
			# Draw the portrait clipped to a circle with a textured polygon.
			var points := PackedVector2Array()
			var uvs := PackedVector2Array()
			var inner := r - 4.0
			for i in 40:
				var a := TAU * i / 40.0
				var p := Vector2(cos(a), sin(a))
				points.append(c + p * inner)
				uvs.append(Vector2(0.5, 0.45) + p * 0.42)
			draw_colored_polygon(points, Color(0.2, 0.16, 0.38))
			draw_polygon(points, PackedColorArray([Color.WHITE]), uvs, picture)
		draw_arc(c, r - 3.0, 0, TAU, 40, Color(1, 1, 1, 0.25), 1.5, true)
		# Level shield at the bottom right.
		var s := Vector2(size.x - 13, size.y - 12)
		var shield := PackedVector2Array([s + Vector2(-13, -12), s + Vector2(13, -12), s + Vector2(13, 3), s + Vector2(0, 13), s + Vector2(-13, 3)])
		draw_colored_polygon(shield, MenuTheme.ROYAL.darkened(0.2))
		draw_polyline(shield + PackedVector2Array([shield[0]]), MenuTheme.GOLD_LIGHT, 2.0, true)
		var font := get_theme_default_font()
		var text := str(level)
		draw_string_outline(font, s + Vector2(-13, 5), text, HORIZONTAL_ALIGNMENT_CENTER, 26, 14, 3, Color(0, 0, 0, 0.8))
		draw_string(font, s + Vector2(-13, 5), text, HORIZONTAL_ALIGNMENT_CENTER, 26, 14, Color.WHITE)
