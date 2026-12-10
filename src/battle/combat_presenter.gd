class_name CombatPresenter
extends Node3D
## Shows the combat simulation: enemy and projectile views (pooled), hit
## feedback, damage numbers and Rift Core reactions. Presentation only.

const DAMAGE_TEXT_SECONDS: float = 0.7
const DAMAGE_TEXT_RISE: float = 1.0
const CRIT_COLOR: Color = Color(1.0, 0.85, 0.3)
const HIT_COLOR: Color = Color(1.0, 1.0, 1.0)
const REWARD_COLOR: Color = Color(0.42, 0.82, 1.0)

var state: BattleState

var _enemy_pools: Dictionary = {}  # PackedScene -> ViewPool
var _enemy_views: Dictionary = {}  # enemy id -> EnemyView
var _projectile_pool: ViewPool
var _projectile_views: Dictionary = {}  # projectile id -> ProjectileView
var _text_pool: ViewPool
var _core_light: OmniLight3D


func setup(p_state: BattleState, core_light: OmniLight3D) -> void:
	state = p_state
	_core_light = core_light
	_projectile_pool = ViewPool.new(self, func() -> Node: return ProjectileView.new())
	_text_pool = ViewPool.new(self, _make_label)
	state.enemy_spawned.connect(_on_enemy_spawned)
	state.enemy_damaged.connect(_on_enemy_damaged)
	state.enemy_killed.connect(_on_enemy_killed)
	state.enemy_reached_core.connect(_on_enemy_reached_core)
	state.projectile_fired.connect(_on_projectile_fired)
	state.projectile_finished.connect(_on_projectile_finished)


## Called after simulation ticks ran this frame.
func sync_tick() -> void:
	for enemy in state.get_enemies():
		var view: EnemyView = _enemy_views.get(enemy.unit_id)
		if view != null:
			view.sync(enemy)
	for projectile in state.get_projectiles():
		var view: ProjectileView = _projectile_views.get(projectile.projectile_id)
		if view != null:
			view.sync(projectile)


## Smooths views between ticks.
func interpolate(alpha: float) -> void:
	for view: EnemyView in _enemy_views.values():
		view.interpolate(alpha)
	for view: ProjectileView in _projectile_views.values():
		view.interpolate(alpha)


func enemy_view_count() -> int:
	return _enemy_views.size()


func projectile_view_count() -> int:
	return _projectile_views.size()


func get_enemy_view(enemy_id: int) -> EnemyView:
	return _enemy_views.get(enemy_id)


## Total enemy views ever instantiated (pooling keeps this low).
func enemy_views_created() -> int:
	var total := 0
	for pool: ViewPool in _enemy_pools.values():
		total += pool.created_count
	return total


func _on_enemy_spawned(enemy: EnemyUnit) -> void:
	var scene := enemy.definition.view_scene
	if not _enemy_pools.has(scene):
		_enemy_pools[scene] = ViewPool.new(self, func() -> Node: return scene.instantiate())
	var view := (_enemy_pools[scene] as ViewPool).take() as EnemyView
	view.activate(enemy)
	_enemy_views[enemy.unit_id] = view


func _on_enemy_damaged(enemy: EnemyUnit, amount: float, is_crit: bool) -> void:
	var view: EnemyView = _enemy_views.get(enemy.unit_id)
	if view == null:
		return
	view.set_health(enemy.health_fraction())
	view.flash_hit()
	_show_text(view.global_position + Vector3(0.0, view.health_bar_height + 0.2, 0.0),
		str(roundi(amount)), CRIT_COLOR if is_crit else HIT_COLOR, 56 if is_crit else 40)


func _on_enemy_killed(enemy: EnemyUnit, reward: int) -> void:
	var view: EnemyView = _enemy_views.get(enemy.unit_id)
	if view == null:
		return
	_enemy_views.erase(enemy.unit_id)
	if reward > 0:
		_show_text(view.global_position + Vector3(0.0, 0.6, 0.0), "+%d" % reward, REWARD_COLOR, 44)
	var pool: ViewPool = _enemy_pools[enemy.definition.view_scene]
	view.play_death(func() -> void: pool.give_back(view))


func _on_enemy_reached_core(enemy: EnemyUnit) -> void:
	var view: EnemyView = _enemy_views.get(enemy.unit_id)
	if view != null:
		_enemy_views.erase(enemy.unit_id)
		var pool: ViewPool = _enemy_pools[enemy.definition.view_scene]
		view.play_death(func() -> void: pool.give_back(view))
	_pulse_core()


func _on_projectile_fired(projectile: Projectile) -> void:
	var view := _projectile_pool.take() as ProjectileView
	view.activate(projectile)
	_projectile_views[projectile.projectile_id] = view


func _on_projectile_finished(projectile: Projectile, _hit: bool) -> void:
	var view: ProjectileView = _projectile_views.get(projectile.projectile_id)
	if view == null:
		return
	_projectile_views.erase(projectile.projectile_id)
	_projectile_pool.give_back(view)


func _pulse_core() -> void:
	if _core_light == null:
		return
	var tween := create_tween()
	_core_light.light_color = Color(1.0, 0.3, 0.25)
	tween.tween_property(_core_light, "light_energy", 6.0, 0.08)
	tween.tween_property(_core_light, "light_energy", 2.0, 0.4)
	tween.tween_callback(func() -> void: _core_light.light_color = BattlefieldView.CORE_COLOR)


func _show_text(at: Vector3, text: String, color: Color, size: int) -> void:
	var label := _text_pool.take() as Label3D
	label.text = text
	label.modulate = color
	label.font_size = size
	label.position = at
	label.visible = true
	var tween := label.create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "position", at + Vector3(0.0, DAMAGE_TEXT_RISE, 0.0), DAMAGE_TEXT_SECONDS)
	tween.tween_property(label, "modulate:a", 0.0, DAMAGE_TEXT_SECONDS).set_delay(DAMAGE_TEXT_SECONDS * 0.4)
	tween.chain().tween_callback(func() -> void: _text_pool.give_back(label))


func _make_label() -> Node:
	var label := Label3D.new()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.outline_size = 10
	label.outline_modulate = Color(0, 0, 0, 0.8)
	label.pixel_size = 0.01
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return label
