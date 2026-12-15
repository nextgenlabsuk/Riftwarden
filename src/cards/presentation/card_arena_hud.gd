class_name CardArenaHud
extends CanvasLayer
## HUD for the card battle arena (landscape).
## Top left: arena, gate hearts, wave and boss tracker, Mana, objective.
## Top right: the selected unit. Bottom: only the Summon button.

signal summon_pressed
signal begin_wave_pressed
signal menu_pressed
signal play_again_pressed
signal battlefield_rect_changed(rect: Rect2)

const LEFT_WIDTH := 300.0
const RIGHT_WIDTH := 360.0
const EDGE := 16.0
const GAP := 12.0

var input_surface: BattlefieldInput
var hearts: HeartsDisplay
var summon_button: SummonButton
var toast: Toast

var _root: Control
var _frame: Control
var _left: PanelContainer
var _right: PanelContainer
var _wave_label: Label
var _boss_label: Label
var _stage_label: Label
var _boss_bar: ProgressBar
var _countdown_label: Label
var _begin_button: Button
var _mana_label: Label
var _info: VBoxContainer
var _bottom: HBoxContainer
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
	_frame = Control.new()
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_frame)
	_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_left()
	_build_right()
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


func _build_left() -> void:
	_left = PanelContainer.new()
	_left.name = "StatusPanel"
	_frame.add_child(_left)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	_left.add_child(box)
	_stage_label = UiTheme.make_label("SHATTERED CROSSING", UiTheme.FONT_TITLE, UiTheme.TEXT)
	_stage_label.name = "StageLabel"
	box.add_child(_stage_label)
	box.add_child(UiTheme.make_heading("Gate"))
	hearts = HeartsDisplay.new()
	box.add_child(hearts)
	box.add_child(UiTheme.make_heading("Wave"))
	_wave_label = UiTheme.make_label("0 / 15", UiTheme.FONT_TITLE, UiTheme.TEXT)
	_wave_label.name = "WaveLabel"
	box.add_child(_wave_label)
	_countdown_label = UiTheme.make_label("", UiTheme.FONT_SMALL, UiTheme.GOLD)
	box.add_child(_countdown_label)
	_begin_button = Button.new()
	_begin_button.name = "BeginWave"
	_begin_button.text = "BEGIN WAVE NOW"
	_begin_button.pressed.connect(func() -> void: begin_wave_pressed.emit())
	box.add_child(_begin_button)
	_boss_label = UiTheme.make_label("", UiTheme.FONT_SMALL, Color(0.85, 0.55, 1.0))
	_boss_label.name = "BossLabel"
	box.add_child(_boss_label)
	_boss_bar = ProgressBar.new()
	_boss_bar.show_percentage = false
	_boss_bar.custom_minimum_size.y = 12
	UiTheme.fill_bar_color(_boss_bar, Color(0.75, 0.35, 1.0))
	_boss_bar.visible = false
	box.add_child(_boss_bar)
	box.add_child(UiTheme.make_heading("Mana"))
	_mana_label = UiTheme.make_label("0", UiTheme.FONT_HUGE, UiTheme.ENERGY)
	_mana_label.name = "ManaLabel"
	box.add_child(_mana_label)
	var objective := UiTheme.make_label("Summon units, merge twins, hold the gate.", UiTheme.FONT_SMALL, UiTheme.TEXT_DIM)
	objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	objective.custom_minimum_size.x = LEFT_WIDTH - 40
	box.add_child(objective)


func _build_right() -> void:
	_right = PanelContainer.new()
	_right.name = "UnitPanel"
	_frame.add_child(_right)
	_info = VBoxContainer.new()
	_info.add_theme_constant_override("separation", 6)
	_right.add_child(_info)
	show_unit(null)


func set_stage_name(stage_name: String) -> void:
	_stage_label.text = stage_name.to_upper()


func set_status(lives: int, wave: int, wave_count: int, countdown: float, waves_until_boss: int, boss: CardEnemy, mana: float,
		next_boss_name: String = "") -> void:
	hearts.lives = lives
	_wave_label.text = "%d / %d" % [wave, wave_count]
	var waiting := countdown > 0.0
	_countdown_label.visible = waiting
	_begin_button.visible = waiting
	if waiting:
		_countdown_label.text = ("First wave in %ds" if wave == 0 else "Next wave in %ds") % ceili(countdown)
	if boss != null:
		var boss_name := boss.display_name if not boss.display_name.is_empty() else "Boss"
		_boss_label.text = "%s · %d%%" % [boss_name, ceili(boss.hp_ratio() * 100.0)]
		_boss_bar.visible = true
		_boss_bar.value = boss.hp_ratio() * 100.0
	else:
		_boss_bar.visible = false
		var who := next_boss_name if not next_boss_name.is_empty() else "Boss"
		if waves_until_boss < 0:
			_boss_label.text = "No bosses left"
		elif waves_until_boss == 1:
			_boss_label.text = "%s next wave" % who
		else:
			_boss_label.text = "%s in %d waves" % [who, waves_until_boss]
	_mana_label.text = str(floori(mana))


func set_summon(cost: float, can_summon: bool, board_full: bool) -> void:
	summon_button.set_state(roundi(cost), can_summon, board_full)


## Fills the right panel with a unit's details, or a hint when none is selected.
func show_unit(unit: CardUnit, partners: int = 0) -> void:
	for child in _info.get_children():
		_info.remove_child(child)
		child.queue_free()
	if unit == null:
		_info.add_child(UiTheme.make_heading("Your board"))
		var hint := UiTheme.make_label("Tap Summon for a random unit on a random tile. Tap a unit to inspect it, then tap a glowing twin (or drag onto it) to merge.", UiTheme.FONT_SMALL, UiTheme.TEXT)
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.custom_minimum_size.x = RIGHT_WIDTH - 40
		_info.add_child(hint)
		return
	var card := unit.card
	var faction := str(card.get("faction", ""))
	_info.add_child(UiTheme.make_label(("%s · %s" % [faction, card.get("rarity", "")]).to_upper(), UiTheme.FONT_SMALL, MenuTheme.faction_color(faction).lightened(0.3)))
	var title := UiTheme.make_label(str(card.get("name", "")), UiTheme.FONT_TITLE, UiTheme.TEXT)
	title.name = "UnitName"
	_info.add_child(title)
	_info.add_child(UiTheme.make_label("Rank %d  ·  Damage %d  ·  %.2f/s" % [unit.merge_rank, roundi(unit.stats.attack_damage), unit.effective_attack_speed()], UiTheme.FONT_SMALL, UiTheme.TEXT))
	var ability: Dictionary = unit.ability
	_info.add_child(UiTheme.make_label(str(ability.get("name", "")), UiTheme.FONT_BODY, UiTheme.GOLD))
	var text := UiTheme.make_label(CardText.ability_text(card), UiTheme.FONT_SMALL, UiTheme.TEXT)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size.x = RIGHT_WIDTH - 40
	_info.add_child(text)
	var bonus := UiTheme.make_label(("Merge bonus active: " if unit.merge_bonus_active() else "Merge bonus at rank 2: ") + CardText.merge_bonus_text(card), UiTheme.FONT_SMALL, UiTheme.ACCENT if unit.merge_bonus_active() else UiTheme.TEXT_DIM)
	bonus.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bonus.custom_minimum_size.x = RIGHT_WIDTH - 40
	_info.add_child(bonus)
	var hint := "Tap a glowing twin to merge (%d on the board)." % partners if partners > 0 else "No twin of the same rank yet."
	_info.add_child(UiTheme.make_label(hint, UiTheme.FONT_SMALL, UiTheme.GOLD if partners > 0 else UiTheme.TEXT_DIM))


func show_toast(text: String) -> void:
	if not text.is_empty():
		toast.show_message(text)


## Victory or defeat card with Play again and Menu.
func show_result(victory: bool, detail: String) -> void:
	if _result != null:
		return
	_result = PanelContainer.new()
	_result.name = "ResultPanel"
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 14)
	_result.add_child(box)
	var title := UiTheme.make_label("Victory!" if victory else "The gate has fallen", UiTheme.FONT_HUGE, UiTheme.GOLD if victory else UiTheme.DANGER)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var info := UiTheme.make_label(detail, UiTheme.FONT_BODY, UiTheme.TEXT)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(info)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(row)
	var again := Button.new()
	again.name = "PlayAgain"
	again.text = "Play again"
	again.pressed.connect(func() -> void: play_again_pressed.emit())
	row.add_child(again)
	var menu := Button.new()
	menu.name = "BackToMenu"
	menu.text = "Menu"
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
	var frame := _frame.size
	_left.position = Vector2.ZERO
	_left.size = Vector2(LEFT_WIDTH, 0)
	_right.size = Vector2(RIGHT_WIDTH, 0)
	_right.position = Vector2(frame.x - RIGHT_WIDTH, 0)
	var bar_height := _bottom.get_combined_minimum_size().y
	_bottom.size = Vector2(frame.x, bar_height)
	_bottom.position = Vector2(0, frame.y - bar_height)
	toast.position = Vector2((frame.x - toast.size.x) * 0.5, 0)
	if _result != null:
		_result.position = (view - _result.size) * 0.5
	var rect := Rect2(EDGE + LEFT_WIDTH + GAP, EDGE, frame.x - LEFT_WIDTH - RIGHT_WIDTH - GAP * 2.0, frame.y - bar_height - GAP)
	if rect != _free_rect:
		_free_rect = rect
		battlefield_rect_changed.emit(rect)
