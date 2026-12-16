extends TestCase
## The Stage 1 enemy spec: the five enemy types, 8-way facing and the atlas
## offsets, the scripted waves and the wave state machine, and the enemy
## behaviours (attacks are animation only: the gate still loses a heart on
## arrival).

const SPEC := {
	"gear_grunt": {"hp": 120.0, "speed": 1.5, "damage": 12.0, "range": 0.8},
	"spore_spitter": {"hp": 100.0, "speed": 1.1, "damage": 15.0, "range": 4.5},
	"rift_creeper": {"hp": 60.0, "speed": 2.2, "damage": 8.0, "range": 0.6},
	"bell_wraith": {"hp": 220.0, "speed": 1.2, "damage": 18.0, "range": 3.5},
	"rust_juggernaut": {"hp": 600.0, "speed": 0.7, "damage": 35.0, "range": 1.0},
}

var registry: CardRegistry
var world: WorldData
var battle: CardBattle


func before_each() -> void:
	registry = CardRegistry.load_default()
	world = WorldData.load_default()
	battle = CardBattle.new(registry, ["ig_tinkerer_pip"], 11)


func _spawn(id: String, progress: float = 0.0) -> CardEnemy:
	var enemy := WorldEnemies.spawn(world, battle, id, float(world.waves["base_hp"]), float(world.waves["base_speed"]))
	enemy.progress = progress
	return enemy


# --- Enemy data ------------------------------------------------------------------

func test_the_five_enemies_carry_the_spec_stats_on_wave_one() -> void:
	assert_true(world.is_valid(), "; ".join(world.errors))
	for id: String in SPEC:
		var spec: Dictionary = SPEC[id]
		var enemy := _spawn(id)
		assert_almost_eq(enemy.max_hp, float(spec["hp"]), 0.01, id + " hp")
		assert_almost_eq(enemy.base_speed, float(spec["speed"]), 0.001, id + " tiles per second")
		assert_almost_eq(enemy.attack_damage, float(spec["damage"]), 0.001, id + " damage")
		assert_almost_eq(enemy.attack_range, float(spec["range"]), 0.001, id + " range")
		assert_true(enemy.can_attack(), id)
	assert_eq(_spawn("rust_juggernaut").kind, CardEnemy.KIND_MINIBOSS)
	assert_eq(_spawn("bell_wraith").kind, CardEnemy.KIND_ELITE)


func test_spec_hp_grows_with_the_wave_like_other_enemies() -> void:
	var runner := CardWaveRunner.new(battle, world, "shattered_crossing")
	var enemy := WorldEnemies.spawn(world, battle, "gear_grunt", runner.wave_hp(3), runner.wave_speed())
	assert_almost_eq(enemy.max_hp, 120.0 * 1.14 * 1.14, 0.01)


# --- 8-way facing -------------------------------------------------------------------

func test_angles_map_to_the_eight_compass_sectors() -> void:
	var expected := {0.0: "right", 22.0: "right", 23.0: "down_right", 67.0: "down_right", 68.0: "down",
		112.0: "down", 113.0: "down_left", 157.0: "down_left", 158.0: "left", 202.0: "left",
		203.0: "up_left", 247.0: "up_left", 248.0: "up", 292.0: "up", 293.0: "up_right",
		337.0: "up_right", 338.0: "right", 359.9: "right"}
	for angle: float in expected:
		assert_eq(EnemyFacing.dir_name(EnemyFacing.from_angle(angle)), str(expected[angle]), "%.1f deg" % angle)


func test_angle_uses_screen_coordinates() -> void:
	assert_almost_eq(EnemyFacing.angle_deg(Vector2(10, 10), Vector2(10, 50)), 90.0, 0.001, "y down is south")
	assert_almost_eq(EnemyFacing.angle_deg(Vector2(10, 10), Vector2(10, -50)), 270.0, 0.001)
	assert_eq(EnemyFacing.from_vector(Vector2(1, 1)), EnemyFacing.Dir.DOWN_RIGHT)
	assert_eq(EnemyFacing.from_vector(Vector2(-1, -1)), EnemyFacing.Dir.UP_LEFT)
	assert_eq(EnemyFacing.from_vector(Vector2.ZERO, EnemyFacing.Dir.LEFT), EnemyFacing.Dir.LEFT, "keeps the fallback")


func test_enemy_facing_matches_the_unit_sheets() -> void:
	for i in 8:
		var v := Vector2.RIGHT.rotated(i * PI / 4.0)
		assert_eq(EnemyFacing.dir_name(EnemyFacing.from_vector(v)), UnitArt.direction_8(v), str(v))
	assert_eq(EnemyFacing.NAMES, UnitArt.DIRECTIONS_8, "same column order as the unit sheets")


func test_heading_follows_the_u_track_and_turns_at_corners() -> void:
	var path := PackedVector2Array([Vector2(44, 930), Vector2(44, 495), Vector2(676, 495), Vector2(676, 930)])
	var dir := func(distance: float) -> String:
		return EnemyFacing.dir_name(EnemyFacing.from_vector(EnemyFacing.heading_on_path(path, distance, 45.0)))
	assert_eq(dir.call(0.0), "up", "spawn: up the left side")
	assert_eq(dir.call(200.0), "up")
	assert_eq(dir.call(430.0), "up_right", "turning at the top-left corner")
	assert_eq(dir.call(700.0), "right", "across the top")
	assert_eq(dir.call(1064.0), "down_right", "turning at the top-right corner")
	assert_eq(dir.call(1300.0), "down", "down to the gate")
	assert_eq(dir.call(5000.0), "down", "past the end")
	assert_eq(EnemyFacing.next_waypoint_index(path, 0.0), 1)
	assert_eq(EnemyFacing.next_waypoint_index(path, 500.0), 2)
	assert_eq(EnemyFacing.point_on_path(path, 435.0), Vector2(44, 495))


# --- Atlas ---------------------------------------------------------------------------

func test_atlas_has_a_row_per_enemy_and_a_column_per_direction() -> void:
	var rows := ["gear_grunt", "spore_spitter", "rift_creeper", "bell_wraith", "rust_juggernaut"]
	for row in rows.size():
		assert_true(EnemyArt.has(rows[row]), rows[row])
		for dir in 8:
			var frame := EnemyArt.frame(rows[row], dir as EnemyFacing.Dir)
			assert_eq(frame["rect"], Rect2(dir * 160, row * 160, 160, 160), "%s %s" % [rows[row], EnemyFacing.NAMES[dir]])
			assert_false(bool(frame["flip_h"]))
	assert_false(EnemyArt.has("clockwork_scrapper"), "old roster keeps its drawn bodies")
	var texture := EnemyArt.texture()
	assert_eq(Vector2(texture.get_width(), texture.get_height()), Vector2(160 * 8, 160 * 5))


func test_missing_columns_fall_back_to_a_flipped_mirror() -> void:
	var texture := EnemyArt.texture()
	EnemyArt.use_layout({"cell": 160, "rows": ["gear_grunt"], "columns": ["down", "down_right", "right", "up_right", "up"]}, texture)
	var left := EnemyArt.frame("gear_grunt", EnemyFacing.Dir.LEFT)
	assert_eq(left["rect"], Rect2(2 * 160, 0, 160, 160), "LEFT uses RIGHT")
	assert_true(bool(left["flip_h"]))
	var down_left := EnemyArt.frame("gear_grunt", EnemyFacing.Dir.DOWN_LEFT)
	assert_eq(down_left["rect"], Rect2(160, 0, 160, 160), "DOWN_LEFT uses DOWN_RIGHT")
	EnemyArt.use_layout({}, null)
	assert_true(EnemyArt.has("rust_juggernaut"), "reloads the shipped atlas")


# --- Waves ---------------------------------------------------------------------------

func _counts(plan: Array[Dictionary]) -> Dictionary:
	var counts := {}
	for entry in plan:
		counts[entry["enemy"]] = int(counts.get(entry["enemy"], 0)) + 1
	return counts


func test_stage_one_scripted_waves_follow_the_spec() -> void:
	var runner := CardWaveRunner.new(battle, world, "shattered_crossing")
	var first := runner.plan(1)
	assert_eq(_counts(first), {"gear_grunt": 6, "spore_spitter": 2})
	assert_almost_eq(float(first[0]["delay"]), 0.0, 0.001)
	for i in range(1, first.size()):
		assert_almost_eq(float(first[i]["delay"]), 1.5, 0.001, "wave 1 spaced 1.5 s apart")
	assert_eq(_counts(runner.plan(2)), {"gear_grunt": 10, "spore_spitter": 4, "rift_creeper": 2})
	var second := runner.plan(2)
	assert_almost_eq(float(second[second.size() - 1]["delay"]), 0.35, 0.001, "creepers follow their pack closely")
	var fifth := runner.plan(5)
	assert_eq(str(fifth[0]["enemy"]), "rust_juggernaut", "the mini-boss leads")
	assert_eq(_counts(fifth), {"rust_juggernaut": 1, "bell_wraith": 2})
	assert_eq(str(runner.plan(15).back()["enemy"]), "golem_chief", "boss waves still end with the boss")


func test_stage_one_generated_waves_use_the_new_roster() -> void:
	var runner := CardWaveRunner.new(battle, world, "shattered_crossing")
	for wave in [3, 4, 6, 12]:
		for entry in runner.plan(wave):
			assert_has(["gear_grunt", "spore_spitter", "rift_creeper", "bell_wraith"], str(entry["enemy"]), "wave %d" % wave)
	assert_eq(str(runner.plan(10).back()["enemy"]), "rust_juggernaut", "miniboss waves bring the Juggernaut")


func test_wave_spawns_are_spaced_by_the_plan() -> void:
	var runner := CardWaveRunner.new(battle, world, "shattered_crossing")
	runner.begin_now()
	runner.step(CardBattle.STEP)  # starts the wave
	runner.step(CardBattle.STEP)
	assert_eq(battle.enemies.size(), 1, "the first enemy comes at once")
	for i in 40:
		runner.step(CardBattle.STEP)  # 1.33 s
	assert_eq(battle.enemies.size(), 1)
	for i in 6:
		runner.step(CardBattle.STEP)  # 1.53 s
	assert_eq(battle.enemies.size(), 2, "the second after 1.5 s")
	assert_eq(battle.enemies[0].type_id, "gear_grunt")


func test_wave_state_machine() -> void:
	var runner := CardWaveRunner.new(battle, world, "shattered_crossing", 1)
	var seen: Array[String] = []
	runner.wave_state_changed.connect(func(state: CardWaveRunner.WaveState) -> void:
		seen.append(CardWaveRunner.wave_state_name(state)))
	assert_eq(runner.wave_state(), CardWaveRunner.WaveState.WAVE_PENDING)
	runner.begin_now()
	runner.step(CardBattle.STEP)
	assert_eq(runner.wave_state(), CardWaveRunner.WaveState.WAVE_ACTIVE)
	for i in 600:
		runner.step(CardBattle.STEP)
		for enemy in battle.living_enemies():
			battle.deal_damage(enemy, 1.0e6, null)
	assert_eq(runner.wave_state(), CardWaveRunner.WaveState.VICTORY)
	assert_eq(seen, ["WAVE_ACTIVE", "VICTORY"] as Array[String])

	var two := CardWaveRunner.new(battle, world, "shattered_crossing", 2)
	two.phase = CardWaveRunner.Phase.BETWEEN
	assert_eq(two.wave_state(), CardWaveRunner.WaveState.WAVE_COMPLETED)
	battle.lives = 0
	two.step(CardBattle.STEP)
	assert_eq(two.wave_state(), CardWaveRunner.WaveState.DEFEAT)


# --- Behaviour -----------------------------------------------------------------------

func test_attacks_are_animation_only_and_arrival_still_costs_a_heart() -> void:
	var grunt := _spawn("gear_grunt", battle.track_length - 2.0)
	var attacks: Array[String] = []
	battle.enemy_attacked.connect(func(_e: CardEnemy, style: String) -> void: attacks.append(style))
	assert_eq(grunt.state(), CardEnemy.State.WALKING)
	battle.run(0.9)
	assert_eq(grunt.state(), CardEnemy.State.ATTACKING, "in range of the gate")
	assert_has(attacks, "melee")
	assert_eq(battle.lives, 3, "attacks deal no damage")
	battle.run(1.0)
	assert_false(grunt.alive)
	assert_true(grunt.leaked)
	assert_eq(battle.lives, 2, "reaching the gate costs a heart, as before")


func test_states_cover_stunned_and_dying() -> void:
	var grunt := _spawn("gear_grunt", 3.0)
	battle.stun(grunt, 1.0)
	assert_eq(grunt.state(), CardEnemy.State.STUNNED)
	battle.deal_damage(grunt, 1.0e6, null)
	assert_eq(grunt.state(), CardEnemy.State.DYING)


func test_spore_spitter_pauses_at_range_then_advances() -> void:
	var spitter := _spawn("spore_spitter", battle.track_length - 5.0)
	var spits: Array[String] = []
	battle.enemy_attacked.connect(func(_e: CardEnemy, style: String) -> void: spits.append(style))
	battle.run(0.6)
	assert_almost_eq(spitter.progress, battle.track_length - 4.5, 0.001, "stops where the gate comes in range")
	battle.run(1.0)
	assert_almost_eq(spitter.progress, battle.track_length - 4.5, 0.001, "still shooting")
	assert_has(spits, "ranged")
	battle.run(0.6)
	assert_true(spitter.progress > battle.track_length - 4.4, "advances after its volley")


func test_bell_pulse_speeds_up_nearby_enemies_only() -> void:
	var wraith := _spawn("bell_wraith", 5.0)
	var near := _spawn("gear_grunt", 6.5)
	var far := _spawn("gear_grunt", 12.0)
	wraith.base_speed = 0.0
	near.base_speed = 0.0
	far.base_speed = 0.0
	var buffed := battle.bell_pulse(wraith)
	assert_eq(buffed, [near] as Array[CardEnemy])
	assert_almost_eq(near.speed_buff(), 0.15, 0.0001)
	assert_almost_eq(far.speed_buff(), 0.0, 0.0001)
	near.base_speed = 1.5
	assert_almost_eq(near.current_speed(), 1.5 * 1.15, 0.0001, "+15% speed")
	near.tick_statuses(3.1)
	assert_almost_eq(near.speed_buff(), 0.0, 0.0001, "wears off")


func test_bell_wraith_pulses_on_its_interval() -> void:
	var wraith := _spawn("bell_wraith", 2.0)
	var pulses: Array[int] = []
	battle.enemy_pulsed.connect(func(source: CardEnemy, _b: Array[CardEnemy]) -> void: pulses.append(source.enemy_id))
	battle.run(6.1)
	assert_eq(pulses.size(), 3, "at 0, 3 and 6 s")
	assert_eq(pulses[0], wraith.enemy_id)


func test_bell_wraith_keeps_behind_the_melee_vanguard() -> void:
	var grunt := _spawn("gear_grunt", 4.0)
	grunt.base_speed = 0.0
	var wraith := _spawn("bell_wraith", 2.0)
	battle.run(3.0)
	assert_almost_eq(wraith.progress, 3.0, 0.001, "stops a tile behind the grunt")
	grunt.alive = false
	battle.run(1.0)
	assert_true(wraith.progress > 3.5, "free to advance once the vanguard is gone")


func test_rift_creepers_dodge_some_basic_attacks() -> void:
	var unit := battle.add_unit("ig_tinkerer_pip", 7)
	var creeper := _spawn("rift_creeper", 3.0)
	creeper.max_hp = 1.0e9
	creeper.hp = 1.0e9
	var misses := [0]
	battle.attack_dodged.connect(func(_u: CardUnit, _t: CardEnemy) -> void: misses[0] += 1)
	for i in 400:
		battle.basic_attack(unit, creeper)
	assert_true(misses[0] > 60 and misses[0] < 140, "about 25%% of 400 missed, got %d" % misses[0])
	var grunt := _spawn("gear_grunt", 3.0)
	grunt.max_hp = 1.0e9
	grunt.hp = 1.0e9
	misses[0] = 0
	for i in 100:
		battle.basic_attack(unit, grunt)
	assert_eq(misses[0], 0, "other enemies never dodge")


func test_old_roster_enemies_do_not_attack() -> void:
	var scrapper := _spawn("clockwork_scrapper", 19.9)
	assert_false(scrapper.can_attack())
	battle.run(0.2)
	assert_eq(scrapper.state(), CardEnemy.State.DYING)
	assert_true(scrapper.leaked)
