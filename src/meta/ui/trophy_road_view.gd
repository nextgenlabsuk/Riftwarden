class_name TrophyRoadView
extends Control
## The scrolling Trophy Road: a winding path drawn up the left side, filled
## in gold up to the player's trophies, with a card for every node to its
## right. Reward nodes show the reward and a Claim button once reached; stage
## nodes are wide banners that unlock on their own. Lowest trophies sit at the
## bottom, so the road climbs as the player scrolls up.

signal claim_requested(milestone_id: String)
signal card_pressed(card_id: String)

const REWARD_ROW := 116.0
const STAGE_ROW := 150.0
const PAD_TOP := 40.0
const PAD_BOTTOM := 70.0
const PATH_X := 62.0
const PATH_WIGGLE := 26.0
const CARD_LEFT := 128.0

var road: TrophyRoad
var registry: CardRegistry
var trophies: int = 0
## Nodes from TrophyRoad.nodes(), with "y" and "x" added by _layout.
var nodes: Array[Dictionary] = []
var _cards: Array[Control] = []


func setup(trophy_road: TrophyRoad) -> TrophyRoadView:
	road = trophy_road
	registry = road.registry
	trophies = road.profile.trophies
	nodes = road.nodes()
	name = "TrophyRoad"
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_PASS
	var total := PAD_TOP + PAD_BOTTOM
	for node in nodes:
		total += STAGE_ROW if node["kind"] == "stage" else REWARD_ROW
	custom_minimum_size.y = total
	var stage_number := 0
	for node in nodes:
		var card: Control
		if node["kind"] == "stage":
			stage_number += 1
			card = _stage_card(node, stage_number)
		else:
			card = _reward_card(node)
		add_child(card)
		_cards.append(card)
	resized.connect(_layout)
	_layout()
	return self


## The y of the player's marker, for scrolling it into view.
func player_y() -> float:
	return _y_for_trophies(trophies)


func _layout() -> void:
	var y := custom_minimum_size.y - PAD_BOTTOM
	for i in nodes.size():
		var row := STAGE_ROW if nodes[i]["kind"] == "stage" else REWARD_ROW
		var center := y - row * 0.5
		nodes[i]["y"] = center
		nodes[i]["x"] = PATH_X + sin(i * 0.9) * PATH_WIGGLE
		var card := _cards[i]
		var height := row - 14.0
		card.position = Vector2(CARD_LEFT, center - height * 0.5)
		card.size = Vector2(maxf(size.x - CARD_LEFT - 4.0, 200.0), height)
		y -= row
	queue_redraw()


func _draw() -> void:
	if nodes.is_empty():
		return
	var points := PackedVector2Array()
	points.append(Vector2(PATH_X, size.y - 10.0))
	for node in nodes:
		points.append(Vector2(float(node["x"]), float(node["y"])))
	points.append(Vector2(float(nodes[-1]["x"]), 8.0))
	var curve := Curve2D.new()
	for point in points:
		curve.add_point(point, Vector2(0, 30), Vector2(0, -30))
	var line := curve.tessellate(5, 3.0)
	# Stone path, then the gold fill up to the player.
	draw_polyline(line, Color(0, 0, 0, 0.35), 22.0, true)
	draw_polyline(line, MenuTheme.PANEL_LIGHT, 16.0, true)
	var player := player_y()
	var filled := PackedVector2Array()
	for point in line:
		if point.y >= player:
			filled.append(point)
	if filled.size() >= 2:
		draw_polyline(filled, MenuTheme.GOLD_DARK, 16.0, true)
		draw_polyline(filled, MenuTheme.TROPHY, 8.0, true)
	var font := get_theme_default_font()
	for node in nodes:
		var at := Vector2(float(node["x"]), float(node["y"]))
		var reached := trophies >= int(node["trophies"])
		var radius := 20.0 if node["kind"] == "stage" else 14.0
		draw_circle(at, radius + 3.0, Color(0, 0, 0, 0.4))
		draw_circle(at, radius, MenuTheme.TROPHY if reached else MenuTheme.PANEL_DARK)
		draw_arc(at, radius, 0, TAU, 24, MenuTheme.GOLD_LIGHT if reached else MenuTheme.GOLD_DARK, 2.0, true)
		var label := str(node["trophies"])
		var width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		draw_string(font, at + Vector2(-width * 0.5, 4.5), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12,
			MenuTheme.PANEL_DARK if reached else MenuTheme.TEXT_DIM)
	# The player's marker.
	var marker := Vector2(_x_for_y(player), player)
	var text := "%d" % trophies
	var text_width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	var pill := Rect2(marker + Vector2(-text_width * 0.5 - 12, -16), Vector2(text_width + 24, 32))
	var style := StyleBoxFlat.new()
	style.bg_color = MenuTheme.GOLD_LIGHT
	style.border_color = MenuTheme.PANEL_DARK
	style.set_border_width_all(3)
	style.set_corner_radius_all(16)
	style.shadow_color = Color(0, 0, 0, 0.5)
	style.shadow_size = 6
	draw_style_box(style, pill)
	draw_string(font, pill.position + Vector2(12, 23), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, MenuTheme.PANEL_DARK)


## y on the path for a trophy count, interpolated between nodes.
func _y_for_trophies(value: int) -> float:
	if nodes.is_empty() or not nodes[0].has("y"):
		return size.y
	if value <= int(nodes[0]["trophies"]):
		return float(nodes[0]["y"])
	for i in range(1, nodes.size()):
		var low: Dictionary = nodes[i - 1]
		var high: Dictionary = nodes[i]
		if value <= int(high["trophies"]):
			var span := maxf(float(int(high["trophies"]) - int(low["trophies"])), 1.0)
			return lerpf(float(low["y"]), float(high["y"]), (value - int(low["trophies"])) / span)
	return maxf(float(nodes[-1]["y"]) - 40.0, 12.0)


func _x_for_y(y: float) -> float:
	for i in range(1, nodes.size()):
		if y >= float(nodes[i]["y"]):
			var t := inverse_lerp(float(nodes[i - 1]["y"]), float(nodes[i]["y"]), y)
			return lerpf(float(nodes[i - 1]["x"]), float(nodes[i]["x"]), clampf(t, 0.0, 1.0))
	return float(nodes[-1]["x"]) if not nodes.is_empty() else PATH_X


func _stage_card(node: Dictionary, number: int) -> Control:
	var reached := trophies >= int(node["trophies"])
	var panel := PanelContainer.new()
	panel.name = "Stage_" + str(node["id"])
	var style := MenuTheme.panel_style(MenuTheme.PANEL_LIGHT if reached else MenuTheme.PANEL_DARK,
		MenuTheme.GOLD if reached else MenuTheme.GOLD_DARK, 3, 16)
	style.top_color = style.top_color.lerp(Color(0.36, 0.26, 0.12), 0.35 if reached else 0.0)
	panel.add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 2)
	panel.add_child(box)
	box.add_child(MenuTheme.label("STAGE %d" % number, MenuTheme.FONT_SMALL, MenuTheme.GOLD))
	var title := MenuTheme.label(str(node["name"]), MenuTheme.FONT_TITLE + 2, MenuTheme.GOLD_LIGHT if reached else MenuTheme.TEXT_DIM)
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.clip_text = true
	box.add_child(title)
	var state := "Unlocked" if reached else "Reach %d trophies to unlock" % int(node["trophies"])
	var state_label := MenuTheme.label(state, MenuTheme.FONT_SMALL, MenuTheme.GOOD if reached else MenuTheme.TEXT_DIM)
	state_label.name = "State"
	box.add_child(state_label)
	return panel


func _reward_card(node: Dictionary) -> Control:
	var id := str(node["id"])
	var reward: Dictionary = node["reward"]
	var reached := road.is_reached(id)
	var claimed := road.is_claimed(id)
	var panel := PanelContainer.new()
	panel.name = "Milestone_" + id
	var border := MenuTheme.GOOD if reached and not claimed else MenuTheme.GOLD_DARK
	panel.add_theme_stylebox_override("panel", MenuTheme.panel_style(MenuTheme.PANEL if reached else MenuTheme.PANEL_DARK, border, 2, 12))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	panel.add_child(row)
	row.add_child(_reward_icon(reward))
	var text := VBoxContainer.new()
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", 2)
	row.add_child(text)
	var kind := str(reward.get("kind", ""))
	var kind_name: String = {"gold": "GOLD", "gems": "GEMS", "card": "CARD", "chest": "CHEST"}.get(kind, "REWARD")
	text.add_child(MenuTheme.label(kind_name, 13, MenuTheme.TEXT_DIM))
	var title := MenuTheme.label(road.reward_text(reward), MenuTheme.FONT_BODY, MenuTheme.TEXT if reached else MenuTheme.TEXT_DIM)
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.clip_text = true
	text.add_child(title)
	var trophy_row := HBoxContainer.new()
	trophy_row.add_theme_constant_override("separation", 4)
	trophy_row.add_child(MenuIcon.new("trophy", MenuTheme.TROPHY, 16))
	trophy_row.add_child(MenuTheme.label(str(node["trophies"]), MenuTheme.FONT_SMALL, MenuTheme.TROPHY))
	text.add_child(trophy_row)
	if claimed:
		var done := MenuTheme.label("Claimed", MenuTheme.FONT_SMALL, MenuTheme.GOOD)
		done.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(done)
	elif reached:
		var claim := Button.new()
		claim.name = "Claim"
		claim.text = "Claim"
		claim.custom_minimum_size = Vector2(104, 52)
		claim.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		claim.disabled = not road.can_claim(id)
		if claim.disabled:
			claim.text = "Slots full"
			claim.tooltip_text = "Open a chest to make room"
		else:
			claim.add_theme_stylebox_override("normal", MenuTheme.button_style(Color(0.2, 0.42, 0.24), MenuTheme.GOOD))
		claim.pressed.connect(func() -> void: claim_requested.emit(id))
		row.add_child(claim)
	else:
		var lock := MenuIcon.new("lock", MenuTheme.TEXT_DIM, 24)
		lock.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(lock)
	return panel


func _reward_icon(reward: Dictionary) -> Control:
	var kind := str(reward.get("kind", ""))
	if kind == "card" and registry.has_card(str(reward["card"])):
		var tile := CardTile.new().setup(registry.get_card(str(reward["card"])), Vector2(68, 92))
		tile.pressed.connect(func(id: String) -> void: card_pressed.emit(id))
		tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		return tile
	var holder := CenterContainer.new()
	holder.custom_minimum_size = Vector2(64, 64)
	var color := MenuTheme.GOLD_LIGHT
	var icon := "gold"
	match kind:
		"gems":
			icon = "gem"
			color = MenuTheme.GEM
		"chest":
			icon = "chest"
			color = ChestView.chest_color(str(reward["chest"]))
	holder.add_child(MenuIcon.new(icon, color, 52))
	return holder
