extends TestCase
## The battle scene shows the combat simulation correctly: views appear,
## follow, and are pooled; the HUD tracks waves and the Core.

var harness: BattleHarness


func before_each() -> void:
	harness = BattleHarness.new(self, Vector2i(1920, 1080))
	await harness.settle(self)
	harness.battle.set_process(false)  # drive the simulation by hand


func after_each() -> void:
	harness.dispose()
	await wait_frames(1)


func _step(ticks: int) -> void:
	var battle := harness.battle
	for i in ticks:
		battle.simulation.step()
		battle.combat_presenter.sync_tick()
	battle.combat_presenter.interpolate(1.0)
	battle.hud.refresh_waves()


func test_hud_counts_down_and_begin_button_starts_wave() -> void:
	var battle := harness.battle
	battle.hud.refresh_waves()
	assert_eq(battle.hud.status_panel.get_wave_text(), "0 / 3")
	assert_true(battle.hud.status_panel.begin_button.visible)
	# Godot's Button does not react to input pushed into a headless SubViewport,
	# so emit its signal; everything from the button onwards is the real path.
	battle.hud.status_panel.begin_button.pressed.emit()
	await wait_frames(1)
	_step(1)
	assert_eq(battle.hud.status_panel.get_wave_text(), "1 / 3")
	assert_false(battle.hud.status_panel.begin_button.visible, "hidden while the wave spawns")


func test_enemy_views_track_enemies() -> void:
	var battle := harness.battle
	battle.simulation.waves.begin_now()
	_step(120)
	var enemies := battle.state.get_enemies()
	assert_true(enemies.size() > 0)
	assert_eq(battle.combat_presenter.enemy_view_count(), enemies.size())
	for enemy in enemies:
		var view := battle.combat_presenter.get_enemy_view(enemy.unit_id)
		assert_not_null(view)
		assert_true(view.visible)
		assert_true(view.global_position.is_equal_approx(enemy.position()), "view at sim position")


func test_kills_remove_views_and_pool_reuses_them() -> void:
	var battle := harness.battle
	battle.state.economy.add(999)
	for cell in [Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(1, 2), Vector2i(2, 2), Vector2i(3, 2)]:
		battle.state.try_place(&"volt", cell)
	battle.simulation.waves.begin_now()
	var kills := [0]
	battle.state.enemy_killed.connect(func(_e: EnemyUnit, _r: int) -> void: kills[0] += 1)
	for i in 40:
		_step(30)
		await get_tree().create_timer(0.05).timeout
	assert_true(kills[0] >= 8, "wave 1 defeated (%d kills)" % kills[0])
	assert_eq(battle.combat_presenter.enemy_view_count(), battle.state.enemy_count())
	assert_eq(battle.combat_presenter.projectile_view_count(), battle.state.get_projectiles().size())
	var spawned: int = kills[0] + battle.state.enemy_count()
	assert_true(battle.combat_presenter.enemy_views_created() < spawned, "views were reused (%d created for %d enemies)" % [
		battle.combat_presenter.enemy_views_created(), spawned])


func test_core_damage_updates_hud_and_outcome() -> void:
	var battle := harness.battle
	battle.simulation.waves.begin_now()
	_step(30 * 400)
	assert_eq(battle.state.phase, BattleState.Phase.CORE_DESTROYED)
	assert_eq(battle.combat_presenter.enemy_view_count(), battle.state.enemy_count())
	assert_false(battle.hud.status_panel.begin_button.visible)
