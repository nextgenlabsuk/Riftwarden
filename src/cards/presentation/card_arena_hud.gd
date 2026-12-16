class_name CardArenaHud
extends CanvasLayer
## HUD for the card battle arena, laid out for a portrait phone screen.
## Top bar (one row, as in Luke's battle mockup): the gate's hearts on the
## left; a compact banner in the centre with "WAVE X / Y · STAGE", the next
## boss (or the boss's health) and its bar, with the wave timer hanging under
## it; the 1x / 2x speed toggle and Pause on the right. Pause opens a small
## panel with Resume and Leave battle. Bottom: the Mana pill and the round
## Summon button (the only control in the bottom bar).
##
## A tapped unit's card opens on the left under the top bar, clear of the
## banner and buttons; the toast moves to its right while it is open.

signal summon_pressed
signal begin_wave_pressed
signal menu_pressed
signal speed_pressed
signal pause_pressed
signal resume_pressed
signal play_again_pressed
signal battlefield_rect_changed(rect: Rect2)

const EDGE := 12.0
const BANNER_WIDTH := 300.0
const INFO_WIDTH := 290.0
## Gap between the top bar (with the timer under it) and the unit card.
const CARD_GAP := 8.0
const PLANK_HEIGHT := 58.0
## Bright arena palette: sky-blue pills and a violet wave banner, all with
## the crisp dark-ink outline the menus use.
const PILL_BG := Color("2f8fd0")
const PILL_BORDER := Color("2b241b")
const BANNER_BG := Color("9a3fe0")
const BANNER_BORDER := Color("2b241b")

var input_surface: BattlefieldInput
var hearts: HeartsDisplay
var summon_button: SummonButton
var toast: Toast

var _root: Control
var _frame: Control
var _top_left: Control
var _banner: PanelContainer
var _timer_pill: PanelContainer
var _top_right: HBoxContainer
var _wave_label: Label
var _boss_label: Label
var _stage_label: Label
var _boss_bar: ProgressBar
var _countdown_label: Label
var _begin_button: Button
var _mana_label: Label
var _mana_pill: PanelContainer
var _lives_label: Label
var _speed_button: Button
var _speed_label: Label
var _speed_label_fast: Label
var _pause_button: Button
var _pause_panel: PanelContainer
var _right: PanelContainer
var _info: VBoxContainer
var _bottom: HBoxContainer
var _plank: Control
var _result: PanelContainer
var _free_rect: Rect2


func _ready() -> void:
	_root = Control.new()
	_root.name = "HudRoot"
	_root.theme = UiTheme.create()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	input_surface = BattlefieldInput.new()
	_root.add_child(input_surface)
	_plank = WoodPlank.new()
	_root.add_child(_plank)
	_frame = Control.new()
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_frame)
	_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_top_left()
	_build_banner()
	_build_top_right()
	_build_info()
	_build_mana()
	_bottom = HBoxContainer.new()
	_bottom.name = "BottomBar"
	_bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	_bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(_bottom)
	summon_button = SummonButton.new()
	summon_button.pressed.connect(func() -> void: summon_pressed.emit())
	_bottom.add_child(summon_button)
	toast = Toast.new()
	_frame.add_child(toast)
	_root.resized.connect(_layout)
	_layout.call_deferred()


func get_free_rect() -> Rect2:
	return _free_rect


static func pill_style(background: Color = PILL_BG, border: Color = PILL_BORDER, radius: int = 18) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(3)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	style.shadow_color = Color(0, 0, 0, 0.3)
	style.shadow_size = 3
	style.shadow_offset = Vector2(0, 2)
	style.anti_aliasing = true
	return style


func _build_top_left() -> void:
	_top_left = PanelContainer.new()
	_top_left.name = "LivesPanel"
	var style := pill_style(Color("6b4528"), PILL_BORDER, 14)
	style.content_margin_left = 6
	style.content_margin_right = 10
	style.content_margin_top = 2
	style.content_margin_bottom = 2
	_top_left.add_theme_stylebox_override("panel", ArenaSkin.style("hud_lives", style))
	_top_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(_top_left)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_left.add_child(row)
	hearts = HeartsDisplay.new()
	hearts.heart_scale = 0.78
	row.add_child(hearts)
	_lives_label = UiTheme.make_label("3/3", 16, Color(1.0, 0.93, 0.82))
	_lives_label.name = "LivesLabel"
	row.add_child(_lives_label)


func _build_banner() -> void:
	_banner = PanelContainer.new()
	_banner.name = "WaveBanner"
	var style := pill_style(BANNER_BG.darkened(0.15), Color("5c5f6b"), 12)
	style.set_border_width_all(4)
	style.border_width_bottom = 5
	style.border_color = Color("8f8778")
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 4
	style.content_margin_bottom = 6
	_banner.add_theme_stylebox_override("panel", ArenaSkin.style("hud_banner", style))
	_frame.add_child(_banner)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 1)
	_banner.add_child(box)
	# "WAVE 3 / 30 · SHATTERED CROSSING" on one line.
	var title := HBoxContainer.new()
	title.alignment = BoxContainer.ALIGNMENT_CENTER
	title.add_theme_constant_override("separation", 6)
	box.add_child(title)
	_wave_label = UiTheme.make_label("WAVE 0 / 30", 16, Color(1.0, 0.95, 0.85))
	_wave_label.name = "WaveLabel"
	title.add_child(_wave_label)
	title.add_child(UiTheme.make_label("·", 16, Color(1.0, 0.85, 0.7)))
	_stage_label = UiTheme.make_label("SHATTERED CROSSING", 14, Color(1.0, 0.88, 0.72))
	_stage_label.name = "StageLabel"
	title.add_child(_stage_label)
	_boss_label = UiTheme.make_label("", 14, Color(1.0, 0.85, 0.6))
	_boss_label.name = "BossLabel"
	_boss_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_label.clip_text = true
	box.add_child(_boss_label)
	var bar_holder := Control.new()
	bar_holder.custom_minimum_size = Vector2(0, 20)
	bar_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(bar_holder)
	_boss_bar = ProgressBar.new()
	_boss_bar.name = "BossBar"
	_boss_bar.show_percentage = false
	_boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(0.2, 0.08, 0.32)
	bar_bg.border_color = Color("2b241b")
	bar_bg.set_border_width_all(2)
	bar_bg.set_corner_radius_all(8)
	_boss_bar.add_theme_stylebox_override("background", ArenaSkin.style("hud_bar_bg", bar_bg))
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("b45cff")
	fill.set_corner_radius_all(8)
	_boss_bar.add_theme_stylebox_override("fill", ArenaSkin.style("hud_bar_fill", fill))
	bar_holder.add_child(_boss_bar)
	_boss_bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_boss_bar.offset_top = 3
	_boss_bar.offset_bottom = -3
	var skull := ArenaIcon.new("skull", Color(0.96, 0.92, 0.85), 22.0)
	bar_holder.add_child(skull)
	skull.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	skull.position.y -= 1
	# The timer hangs below the banner; GO (start the wave now) sits in it.
	_timer_pill = PanelContainer.new()
	_timer_pill.name = "TimerPill"
	_timer_pill.add_theme_stylebox_override("panel", pill_style(Color("f0a92e"), BANNER_BORDER, 14))
	_frame.add_child(_timer_pill)
	var timer_row := HBoxContainer.new()
	timer_row.add_theme_constant_override("separation", 6)
	_timer_pill.add_child(timer_row)
	timer_row.add_child(ArenaIcon.new("clock", Color(0.98, 0.85, 0.5), 18.0))
	_countdown_label = UiTheme.make_label("", 16, UiTheme.TEXT)
	_countdown_label.name = "CountdownLabel"
	timer_row.add_child(_countdown_label)
	_begin_button = Button.new()
	_begin_button.name = "BeginWave"
	_begin_button.text = "GO"
	_begin_button.focus_mode = Control.FOCUS_NONE
	_begin_button.add_theme_font_size_override("font_size", 15)
	var go := pill_style(Color("6fbf3a"), PILL_BORDER, 12)
	go.content_margin_top = 0
	go.content_margin_bottom = 0
	_begin_button.add_theme_stylebox_override("normal", go)
	_begin_button.add_theme_stylebox_override("hover", go)
	_begin_button.add_theme_stylebox_override("pressed", go)
	_begin_button.add_theme_color_override("font_color", Color.WHITE)
	_begin_button.pressed.connect(func() -> void: begin_wave_pressed.emit())
	timer_row.add_child(_begin_button)


func _build_top_right() -> void:
	_top_right = HBoxContainer.new()
	_top_right.name = "BattleControls"
	_top_right.add_theme_constant_override("separation", 6)
	_frame.add_child(_top_right)
	# 1x / 2x: the active speed is lit, the fast-forward button toggles it.
	_speed_button = Button.new()
	_speed_button.name = "SpeedToggle"
	_speed_button.focus_mode = Control.FOCUS_NONE
	_speed_button.custom_minimum_size = Vector2(124, 44)
	_speed_button.tooltip_text = "Battle speed"
	var speed_style := pill_style(Color("6b4528"), PILL_BORDER, 12)
	for state: String in ["normal", "hover", "pressed"]:
		_speed_button.add_theme_stylebox_override(state, speed_style)
	_speed_button.pressed.connect(func() -> void: speed_pressed.emit())
	_top_right.add_child(_speed_button)
	var speed_row := HBoxContainer.new()
	speed_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speed_row.alignment = BoxContainer.ALIGNMENT_CENTER
	speed_row.add_theme_constant_override("separation", 4)
	_speed_button.add_child(speed_row)
	speed_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_speed_label = UiTheme.make_label("1x", 17, MenuTheme.GOLD_LIGHT)
	_speed_label.name = "SpeedLabel"
	speed_row.add_child(_speed_label)
	speed_row.add_child(UiTheme.make_label("/", 15, Color(1.0, 0.93, 0.82, 0.6)))
	_speed_label_fast = UiTheme.make_label("2x", 17, Color(1.0, 0.93, 0.82, 0.55))
	_speed_label_fast.name = "SpeedLabelFast"
	speed_row.add_child(_speed_label_fast)
	speed_row.add_child(ArenaIcon.new("fast", Color(0.75, 0.95, 0.4), 24.0))
	_pause_button = Button.new()
	_pause_button.name = "Pause"
	_pause_button.focus_mode = Control.FOCUS_NONE
	_pause_button.custom_minimum_size = Vector2(44, 44)
	_pause_button.tooltip_text = "Pause"
	var pause_style := pill_style(Color("5c5f6b"), PILL_BORDER, 10)
	for state: String in ["normal", "hover", "pressed"]:
		_pause_button.add_theme_stylebox_override(state, pause_style)
	_pause_button.pressed.connect(func() -> void: pause_pressed.emit())
	var icon := ArenaIcon.new("pause", Color(0.95, 0.95, 0.98), 26.0)
	_pause_button.add_child(icon)
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_top_right.add_child(_pause_button)
	set_speed(1.0)


func _build_info() -> void:
	_right = PanelContainer.new()
	_right.name = "UnitPanel"
	var style := MenuTheme.panel_style(MenuTheme.PANEL_LIGHT, MenuTheme.GOLD, 3, 14)
	style.set_content_margin_all(12)
	_right.add_theme_stylebox_override("panel", style)
	_frame.add_child(_right)
	_info = VBoxContainer.new()
	_info.add_theme_constant_override("separation", 4)
	_right.add_child(_info)
	show_unit(null)


func _build_mana() -> void:
	_mana_pill = PanelContainer.new()
	_mana_pill.name = "ManaPill"
	_mana_pill.add_theme_stylebox_override("panel", ArenaSkin.style("mana_pill", pill_style(PILL_BG, PILL_BORDER, 22)))
	_frame.add_child(_mana_pill)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_mana_pill.add_child(row)
	row.add_child(ArenaIcon.new("mana", Color(0.35, 0.82, 1.0), 32.0))
	_mana_label = UiTheme.make_label("MANA: 0", 22, Color(0.92, 0.97, 1.0))
	_mana_label.name = "ManaLabel"
	row.add_child(_mana_label)


func set_stage_name(stage_name: String) -> void:
	_stage_label.text = stage_name.to_upper()


## Lights the active half of "1x / 2x" in gold.
func set_speed(speed: float) -> void:
	var fast := speed > 1.0
	var dim := Color(1.0, 0.93, 0.82, 0.55)
	_speed_label.add_theme_color_override("font_color", dim if fast else MenuTheme.GOLD_LIGHT)
	_speed_label_fast.add_theme_color_override("font_color", MenuTheme.GOLD_LIGHT if fast else dim)
	var style := pill_style(Color("3f7f2a") if fast else Color("6b4528"), MenuTheme.GOLD_LIGHT if fast else PILL_BORDER, 12)
	for state: String in ["normal", "hover", "pressed"]:
		_speed_button.add_theme_stylebox_override(state, style)


## "1x" or "2x", whichever is lit.
func get_speed_text() -> String:
	return "2x" if _speed_label_fast.get_theme_color("font_color") == MenuTheme.GOLD_LIGHT else "1x"


## The pause panel: Resume and Leave battle, over a dimmed screen.
func show_pause(paused: bool) -> void:
	if _pause_panel != null:
		_pause_panel.queue_free()
		_pause_panel = null
	if not paused:
		return
	_pause_panel = PanelContainer.new()
	_pause_panel.name = "PausePanel"
	var panel := MenuTheme.panel_style(MenuTheme.PANEL_LIGHT, MenuTheme.GOLD, 4, 22)
	panel.set_content_margin_all(26)
	_pause_panel.add_theme_stylebox_override("panel", panel)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 14)
	_pause_panel.add_child(box)
	var title := MenuTheme.title("Paused", UiTheme.FONT_HUGE, MenuTheme.GOLD_LIGHT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var resume := Button.new()
	resume.name = "Resume"
	resume.text = "Resume"
	MenuTheme.style_button(resume, MenuTheme.GOOD)
	resume.pressed.connect(func() -> void: resume_pressed.emit())
	box.add_child(resume)
	var leave := Button.new()
	leave.name = "LeaveBattle"
	leave.text = "Leave battle"
	MenuTheme.style_button(leave, MenuTheme.SKY.darkened(0.15))
	leave.pressed.connect(func() -> void: menu_pressed.emit())
	box.add_child(leave)
	_root.add_child(_pause_panel)
	_pause_panel.reset_size()
	_pause_panel.position = (_root.size - _pause_panel.size) * 0.5


func is_paused_shown() -> bool:
	return _pause_panel != null


func set_status(lives: int, wave: int, wave_count: int, countdown: float, waves_until_boss: int, boss: CardEnemy, mana: float,
		next_boss_name: String = "") -> void:
	hearts.lives = lives
	_lives_label.text = "%d/%d" % [lives, hearts.max_lives]
	_wave_label.text = "WAVE %d / %d" % [wave, wave_count]
	var waiting := countdown > 0.0
	_begin_button.visible = waiting
	_countdown_label.text = "%ds" % ceili(countdown) if waiting else "Fight!"
	if boss != null:
		var boss_name := boss.display_name if not boss.display_name.is_empty() else "Boss"
		_boss_label.text = "%s · %d%%" % [boss_name, ceili(boss.hp_ratio() * 100.0)]
		_boss_bar.value = boss.hp_ratio() * 100.0
	else:
		var who := next_boss_name if not next_boss_name.is_empty() else "Boss"
		if waves_until_boss < 0:
			_boss_label.text = "No bosses left"
			_boss_bar.value = 0.0
		else:
			if waves_until_boss == 0:
				_boss_label.text = "%s this wave" % who
			elif waves_until_boss == 1:
				_boss_label.text = "%s next wave" % who
			else:
				_boss_label.text = "%s in %d waves" % [who, waves_until_boss]
			# The bar fills as the boss draws near.
			_boss_bar.value = 100.0 * (1.0 - clampf(float(waves_until_boss) / 15.0, 0.0, 1.0))
	_mana_label.text = "MANA: %d" % floori(mana)


func set_summon(cost: float, can_summon: bool, board_full: bool) -> void:
	summon_button.set_state(roundi(cost), can_summon, board_full)


## Shows a unit's card under the top bar on the left, or hides it.
func show_unit(unit: CardUnit, partners: int = 0) -> void:
	for child in _info.get_children():
		_info.remove_child(child)
		child.queue_free()
	_right.visible = unit != null
	if unit == null:
		if _bottom != null:
			_layout()
		return
	var card := unit.card
	var faction := str(card.get("faction", ""))
	_info.add_child(UiTheme.make_label(("%s · %s" % [faction, card.get("rarity", "")]).to_upper(), 14, MenuTheme.faction_color(faction).darkened(0.35)))
	var title := UiTheme.make_label(str(card.get("name", "")), 24, MenuTheme.TEXT)
	title.name = "UnitName"
	_info.add_child(title)
	_info.add_child(UiTheme.make_label("Rank %d  ·  Damage %d  ·  %.2f/s" % [unit.merge_rank, roundi(unit.stats.attack_damage), unit.effective_attack_speed()], 15, MenuTheme.TEXT))
	var ability: Dictionary = unit.ability
	_info.add_child(UiTheme.make_label(str(ability.get("name", "")), 18, MenuTheme.HEADER))
	var text := UiTheme.make_label(CardText.ability_text(card), 14, MenuTheme.TEXT)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size.x = INFO_WIDTH - 30
	_info.add_child(text)
	var bonus := UiTheme.make_label(("Merge bonus active: " if unit.merge_bonus_active() else "Merge bonus at rank 2: ") + CardText.merge_bonus_text(card), 14, MenuTheme.VIOLET.darkened(0.3) if unit.merge_bonus_active() else MenuTheme.TEXT_DIM)
	bonus.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bonus.custom_minimum_size.x = INFO_WIDTH - 30
	_info.add_child(bonus)
	var hint := "Tap a glowing twin to merge (%d on the board)." % partners if partners > 0 else "No twin of the same rank yet."
	_info.add_child(UiTheme.make_label(hint, 14, MenuTheme.GOOD.darkened(0.2) if partners > 0 else MenuTheme.TEXT_DIM))
	# Dark text on parchment reads best without the HUD's ink outline.
	for child in _info.get_children():
		(child as Label).add_theme_constant_override("outline_size", 0)
	_right.reset_size()
	if _bottom != null:
		_layout()


func get_unit_card() -> Control:
	return _right


func show_toast(text: String) -> void:
	if not text.is_empty():
		toast.show_message(text)
		toast.reset_size()
		_layout()


## Victory or defeat card with Play again and Menu.
func show_result(victory: bool, detail: String) -> void:
	if _result != null:
		return
	_result = PanelContainer.new()
	_result.name = "ResultPanel"
	var panel := MenuTheme.panel_style(MenuTheme.PANEL_LIGHT, MenuTheme.GOLD, 4, 22)
	panel.set_content_margin_all(28)
	_result.add_theme_stylebox_override("panel", panel)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 14)
	_result.add_child(box)
	var title := MenuTheme.title("Victory!" if victory else "The gate has fallen", UiTheme.FONT_HUGE, MenuTheme.GOLD_LIGHT if victory else Color("ff6a4f"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var info := UiTheme.make_label(detail, UiTheme.FONT_BODY, MenuTheme.TEXT)
	info.add_theme_constant_override("outline_size", 0)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(info)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(row)
	var again := Button.new()
	again.name = "PlayAgain"
	again.text = "Play again"
	MenuTheme.style_button(again, MenuTheme.GOOD)
	again.pressed.connect(func() -> void: play_again_pressed.emit())
	row.add_child(again)
	var menu := Button.new()
	menu.name = "BackToMenu"
	menu.text = "Menu"
	MenuTheme.style_button(menu, MenuTheme.SKY.darkened(0.15))
	menu.pressed.connect(func() -> void: menu_pressed.emit())
	row.add_child(menu)
	_root.add_child(_result)
	_result.reset_size()
	_result.position = (_root.size - _result.size) * 0.5


func _layout() -> void:
	var view := _root.size
	_frame.offset_left = EDGE
	_frame.offset_top = EDGE
	_frame.offset_right = -EDGE
	_frame.offset_bottom = -EDGE
	var frame := view - Vector2(EDGE, EDGE) * 2.0
	# One row: hearts | banner | speed and pause. The banner narrows on small
	# screens so it never runs under the side groups.
	_top_left.reset_size()
	_top_left.position = Vector2.ZERO
	_top_right.size = _top_right.get_combined_minimum_size()
	_top_right.position = Vector2(frame.x - _top_right.size.x, 0)
	var room := frame.x - 2.0 * maxf(_top_left.size.x, _top_right.size.x) - 12.0
	_banner.custom_minimum_size = Vector2(clampf(room, 200.0, BANNER_WIDTH), 0)
	_banner.reset_size()
	_banner.position = Vector2((frame.x - _banner.size.x) * 0.5, -6)
	_timer_pill.reset_size()
	_timer_pill.position = Vector2((frame.x - _timer_pill.size.x) * 0.5, _banner.position.y + _banner.size.y - 6)
	var bar_bottom := maxf(_timer_pill.position.y + _timer_pill.size.y,
		maxf(_top_left.position.y + _top_left.size.y, _top_right.position.y + _top_right.size.y))
	# The unit card: left edge, under everything in the top bar.
	_right.reset_size()
	_right.size.x = INFO_WIDTH
	_right.position = Vector2(0, bar_bottom + CARD_GAP)
	var bar_height := _bottom.get_combined_minimum_size().y
	_bottom.size = Vector2(frame.x, bar_height)
	_bottom.position = Vector2(0, frame.y - bar_height + EDGE * 0.5)
	_plank.position = Vector2(0, view.y - PLANK_HEIGHT)
	_plank.size = Vector2(view.x, PLANK_HEIGHT)
	_mana_pill.reset_size()
	var summon_left := (frame.x - SummonButton.BUTTON_SIZE.x) * 0.5
	var mana_y := frame.y - PLANK_HEIGHT - _mana_pill.size.y - 18
	_mana_pill.position = Vector2(0, mana_y) if summon_left > _mana_pill.size.x + 8 else Vector2(0, _bottom.position.y - _mana_pill.size.y - 6)
	# Messages sit under the timer, or beside the unit card while it is open.
	if _right.visible and _right.size.x + 12.0 + toast.size.x <= frame.x:
		toast.position = Vector2(_right.size.x + 12.0, _right.position.y)
	else:
		toast.position = Vector2((frame.x - toast.size.x) * 0.5, bar_bottom + CARD_GAP)
	if _result != null:
		_result.position = (view - _result.size) * 0.5
	if _pause_panel != null:
		_pause_panel.position = (view - _pause_panel.size) * 0.5
	var top := EDGE + bar_bottom + 4
	var bottom := EDGE + minf(_bottom.position.y + 24.0, _mana_pill.position.y)
	var rect := Rect2(0, top, view.x, maxf(bottom - top, 100.0))
	if rect != _free_rect:
		_free_rect = rect
		battlefield_rect_changed.emit(rect)


## The sandstone ledge along the bottom of the screen, under the Summon button.
class WoodPlank:
	extends Control

	func _init() -> void:
		name = "WoodPlank"
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		# Warm sandstone ledge with a dark-ink top edge.
		draw_rect(Rect2(Vector2.ZERO, size), Color("d8b77c"))
		draw_rect(Rect2(Vector2(0, size.y * 0.55), Vector2(size.x, size.y * 0.45)), Color("c39d62"))
		draw_rect(Rect2(Vector2.ZERO, Vector2(size.x, 4)), Color("2b241b"))
		draw_rect(Rect2(Vector2(0, 4), Vector2(size.x, 5)), Color("f3dfae"))
		draw_rect(Rect2(Vector2(0, size.y * 0.5), Vector2(size.x, 2)), Color(0.55, 0.4, 0.22))
		var x := 0.0
		var k := 0
		while x < size.x:
			var w := 140.0 + float((k * 37) % 60)
			draw_line(Vector2(x, 6 if k % 2 == 0 else size.y * 0.5), Vector2(x, size.y * 0.5 if k % 2 == 0 else size.y), Color(0.55, 0.4, 0.22), 2.0)
			draw_circle(Vector2(x + 10, size.y * 0.27), 2.5, Color(0.95, 0.85, 0.6))
			x += w
			k += 1
