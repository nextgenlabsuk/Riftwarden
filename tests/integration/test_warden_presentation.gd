extends TestCase
## Stage 3 presentation: ability charge ring and button, effect visuals,
## status tints, Core shield and sound hooks, in the real battle scene.

var harness: BattleHarness


func before_each() -> void:
	harness = BattleHarness.new(self, Vector2i(1920, 1080))
	await harness.settle(self)
	harness.battle.set_process(false)  # drive the simulation by hand


func after_each() -> void:
	harness.dispose()
	await wait_frames(1)


func _frame() -> void:
	var battle := harness.battle
	battle.combat_presenter.sync_tick()
	battle.combat_presenter.interpolate(1.0)
	battle._process(0.0)


func _select(unit: WardenUnit) -> void:
	var battle := harness.battle
	battle.tap_screen(battle.cell_to_screen(unit.cell))
	assert_eq(battle.flow.mode, PlacementFlow.Mode.UNIT_SELECTED)


func test_ability_button_uses_a_charged_ability() -> void:
	var battle := harness.battle
	battle.state.economy.add(500)
	battle.state.try_place(&"pyra", Vector2i(2, 0))
	var pyra := battle.state.get_unit_at(Vector2i(2, 0))
	Fixtures.spawn_near(battle.state, pyra, Fixtures.make_enemy(5000.0, 0.01))
	_select(pyra)
	_frame()
	var panel := battle.hud.info_panel
	assert_true(panel.is_ability_button_shown())
	assert_true(panel.ability_button.disabled, "disabled while charging")

	Fixtures.charge_fully(pyra)
	_frame()
	assert_false(panel.ability_button.disabled, "enabled when charged")
	var view := battle.get_view(pyra.unit_id)
	assert_true(view.is_ability_ready(), "ring shows ready")
	assert_almost_eq(view.get_charge(), 1.0, 0.001)

	var used := [0]
	battle.state.ability_used.connect(func(_u: WardenUnit, _c: Vector3) -> void: used[0] += 1)
	panel.ability_button.pressed.emit()  # see KI-012: headless Buttons ignore input
	assert_eq(used[0], 1, "the button used the ability")
	_frame()
	assert_true(panel.ability_button.disabled, "charging again")
	assert_almost_eq(view.get_charge(), 0.0, 0.001)


func test_card_details_hide_ability_controls() -> void:
	var battle := harness.battle
	battle.select_card(&"volt")
	assert_false(battle.hud.info_panel.is_ability_button_shown(), "only deployed Wardens can use abilities")


func test_zones_and_shield_have_visuals() -> void:
	var battle := harness.battle
	battle.state.economy.add(500)
	battle.state.try_place(&"glacien", Vector2i(2, 0))
	var glacien := battle.state.get_unit_at(Vector2i(2, 0))
	Fixtures.spawn_near(battle.state, glacien, Fixtures.make_enemy(5000.0, 0.01))
	Fixtures.charge_fully(glacien)
	assert_eq(battle.use_ability(glacien.unit_id), ActionResult.Code.OK)
	assert_eq(battle.effects_presenter.zone_view_count(), 1, "Frozen Ground is drawn")
	for i in roundi(glacien.definition.ability.duration * 30.0) + 5:
		battle.simulation.step()
	assert_eq(battle.effects_presenter.zone_view_count(), 0, "and removed when it ends")

	assert_false(battle.effects_presenter.is_shield_visible())
	battle.state.add_bonus_shield(5.0, 3.0)
	assert_true(battle.effects_presenter.is_shield_visible(), "Core shield shown")
	assert_eq(battle.hud.status_panel.get_shield_text(), "Shield 5")


func test_enemy_views_tint_by_status() -> void:
	var battle := harness.battle
	var enemy := Fixtures.spawn_at(battle.state, Fixtures.make_enemy(5000.0, 0.01), 0, 5.0)
	_frame()
	var view := battle.combat_presenter.get_enemy_view(enemy.unit_id)
	assert_eq(view.get_status_key(), -1, "no tint without effects")
	StatusLogic.apply(enemy, load("res://data/effects/burn.tres") as StatusEffectDefinition)
	_frame()
	assert_eq(view.get_status_key(), 2, "burning tint")
	StatusLogic.root(enemy, 2.0)
	_frame()
	assert_eq(view.get_status_key(), 1, "root shows over burn")


func test_sound_hooks_exist_for_every_event() -> void:
	for kind: AttackProfile.Kind in BattleController.ATTACK_SOUNDS:
		assert_true(Sfx.service().has_event(BattleController.ATTACK_SOUNDS[kind]))
	for definition in Fixtures.registry().wardens:
		assert_true(Sfx.service().has_event(&"ability_%s" % definition.id), "%s ability sound" % definition.id)
	for event: StringName in [&"summon", &"splash", &"thunder", &"kill", &"core_hit"]:
		assert_true(Sfx.service().has_event(event), "%s sound" % event)
	var before := Sfx.service().play_count()
	harness.battle.state.economy.add(500)
	harness.battle.state.try_place(&"volt", Vector2i(1, 1))
	assert_true(Sfx.service().play_count() > before, "summoning played a sound")


func test_drag_merges_and_shows_new_rank_badge() -> void:
	var battle := harness.battle
	battle.state.economy.add(500)
	battle.state.try_place(&"thorn", Vector2i(0, 0))
	battle.state.try_place(&"thorn", Vector2i(2, 1))
	var view := battle.get_view(battle.state.get_unit_at(Vector2i(0, 0)).unit_id)
	assert_eq(view.get_rank_text(), "1")
	var code := battle.drag_screen(battle.cell_to_screen(Vector2i(0, 0)), battle.cell_to_screen(Vector2i(2, 1)))
	assert_eq(code, ActionResult.Code.OK)
	await wait_frames(1)
	assert_eq(battle.state.unit_count(), 1)
	var result := battle.state.get_unit_at(Vector2i(2, 1))
	assert_eq(battle.get_view(result.unit_id).get_rank_text(), "2", "badge shows rank 2")
	assert_eq(battle.warden_layer.get_children().filter(func(n: Node) -> bool: return not n.is_queued_for_deletion()).size(), 1)


func test_dragging_onto_a_mismatch_is_rejected() -> void:
	var battle := harness.battle
	battle.state.economy.add(500)
	battle.state.try_place(&"thorn", Vector2i(0, 0))
	battle.state.try_place(&"volt", Vector2i(1, 0))
	assert_eq(battle.drag_screen(battle.cell_to_screen(Vector2i(0, 0)), battle.cell_to_screen(Vector2i(1, 0))), ActionResult.Code.MERGE_DIFFERENT_WARDEN)
	assert_eq(battle.drag_screen(battle.cell_to_screen(Vector2i(0, 0)), battle.cell_to_screen(Vector2i(3, 2))), ActionResult.Code.MERGE_SAME_UNIT)
	assert_eq(battle.state.unit_count(), 2)


func test_selecting_a_warden_highlights_merge_partners() -> void:
	var battle := harness.battle
	battle.state.economy.add(500)
	battle.state.try_place(&"pyra", Vector2i(0, 0))
	battle.state.try_place(&"pyra", Vector2i(4, 2))
	battle.tap_screen(battle.cell_to_screen(Vector2i(0, 0)))
	assert_eq(battle.grid_view.get_tile_state(Vector2i(4, 2)), GridView.TileState.VALID, "partner tile glows")
	assert_eq(battle.grid_view.get_tile_state(Vector2i(2, 1)), GridView.TileState.NORMAL)
