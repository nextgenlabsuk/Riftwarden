class_name CardArena
extends Node3D
## The card battle arena (portrait): the 5×3 board on a floating island in a
## daytime sky, enemies walking the winding path from the portal to the gate
## (3 hearts), and the Summon-only bottom bar.
## Runs CardBattle and CardWaveRunner at a fixed 30 Hz and mirrors them in 3D.
##
## Input: tap a unit to select it, then tap a glowing twin (same card, same
## rank) to merge, or drag one unit onto its twin.

signal finished(victory: bool)

const STEP := CardBattle.STEP
const HAZARD_COLORS: Dictionary = {&"crater": Color(1.0, 0.35, 0.15, 0.3), &"scorch": Color(1.0, 0.7, 0.2, 0.35)}
## [Custom addition] Trophy and gold results for a finished battle.

@export var layout: BattlefieldLayout
## Overrides the wave count from world.json (0 = use the data).
@export var wave_count: int = 0
## World stage to play. Empty: the profile's stage by trophies, else the first.
@export var stage_id: String = ""

var registry: CardRegistry
var world: WorldData
var stage: Dictionary = {}
var battle: CardBattle
var waves: CardWaveRunner
var geometry: GridGeometry
var routes: Array[RoutePath] = []
## The 5 card ids to battle with. Defaults to the profile's deck.
var deck: PackedStringArray = []
## Optional: results (trophies, gold, quests) are written here.
var profile: PlayerProfile
var quests: QuestBoard
var random_seed: int = 0
## Tile of the selected unit, or -1.
var selected_tile: int = -1
## Tile of the unit being dragged, or -1 (its twins glow while held).
var drag_tile: int = -1
## Unit animation and attack effects.
var vfx: CardVfx

@onready var battlefield_view: BattlefieldView = $BattlefieldView
@onready var grid_view: GridView = $GridView
@onready var camera_rig: CameraRig = $CameraRig
@onready var unit_layer: Node3D = $UnitLayer
@onready var enemy_layer: Node3D = $EnemyLayer
@onready var fx_layer: Node3D = $FxLayer
@onready var hud: CardArenaHud = $Hud

var _unit_views: Dictionary = {}  # unit_id -> CardUnitView
var _enemy_views: Dictionary = {}  # enemy_id -> CardEnemyView
var _accumulator: float = 0.0
var _tile_marks: Dictionary = {}  # tile -> MeshInstance3D (star-lines and wards)
var _boss_marks: Dictionary = {}  # tile -> MeshInstance3D (tile stuns and webs)
var _tether_nodes: Array[Node3D] = []
## [hazard Dictionary, Array of Node3D] pairs. Matched by identity: the
## simulation mutates each hazard (its timer), so it cannot be a dictionary key.
var _hazard_nodes: Array[Array] = []
var _ended: bool = false
var _last_target: Dictionary = {}  # unit_id -> enemy_id of its latest attack
var _tether_refresh: float = 0.0


func _ready() -> void:
	if registry == null:
		registry = CardRegistry.load_default()
	if deck.is_empty():
		deck = profile.deck if profile != null else PackedStringArray(PlayerProfile.STARTER_DECK)
	var seed_value := random_seed if random_seed != 0 else randi()
	battle = CardBattle.new(registry, deck, seed_value)
	battle.lane_count = maxi(layout.routes.size(), 1)
	if profile != null:
		battle.factory.card_levels = profile.card_levels_for(deck)
	world = WorldData.load_default()
	if stage_id.is_empty():
		stage_id = str(profile.current_stage().get("id", "")) if profile != null else str(world.stages[0].get("id", ""))
	waves = CardWaveRunner.new(battle, world, stage_id, wave_count)
	stage = waves.stage
	geometry = GridGeometry.new(layout)
	for points in layout.routes:
		routes.append(RoutePath.new(points))
	if profile != null:
		quests = QuestBoard.new(profile)
		quests.refresh()
		quests.watch(battle)
	apply_graphics(get_viewport(), profile != null and profile.battery_saver)

	vfx = CardVfx.new()
	fx_layer.add_child(vfx)
	_apply_stage_look(StageLook.for_stage(stage_id))
	battlefield_view.build(layout, geometry)
	grid_view.build(geometry)
	camera_rig.bounds = layout.gameplay_bounds

	battle.unit_added.connect(_on_unit_added)
	battle.unit_removed.connect(_on_unit_removed)
	battle.units_merged.connect(_on_units_merged)
	battle.enemy_spawned.connect(_on_enemy_spawned)
	battle.enemy_killed.connect(_on_enemy_gone.bind(true))
	battle.enemy_leaked.connect(_on_enemy_leaked)
	battle.unit_attacked.connect(_on_unit_attacked)
	battle.ability_fired.connect(_on_ability_fired)
	battle.hazard_detonated.connect(_on_hazard_detonated)
	battle.ward_broken.connect(func(tile: int) -> void: _pulse_tile(tile, Color(0.5, 0.8, 1.0)))
	battle.tiles_stunned.connect(_on_tiles_stunned)
	battle.webs_spawned.connect(_on_webs_spawned)
	battle.boss_healed.connect(_on_boss_healed)
	waves.wave_started.connect(_on_wave_started)
	hud.set_stage_name(str(stage.get("name", "")))
	if profile != null:
		hud.set_player(profile.trophies, profile.gold, profile.highest_stage + 1)
	waves.all_waves_cleared.connect(func() -> void: _end(true))

	hud.summon_pressed.connect(summon)
	hud.begin_wave_pressed.connect(waves.begin_now)
	hud.battlefield_rect_changed.connect(func(_r: Rect2) -> void: refit_camera())
	hud.input_surface.tapped.connect(tap_screen)
	hud.input_surface.dragged.connect(drag_screen)
	hud.input_surface.drag_started.connect(begin_drag_screen)
	hud.play_again_pressed.connect(_play_again)
	hud.menu_pressed.connect(_back_to_menu)
	_sync_all()


func _process(delta: float) -> void:
	_accumulator = minf(_accumulator + delta, STEP * 8.0)
	while _accumulator >= STEP:
		_accumulator -= STEP
		advance_step()
	_sync_all()


## One fixed simulation step (also used by tests and screenshots).
func advance_step() -> void:
	if _ended:
		return
	battle.step(STEP)
	waves.step(STEP)
	if battle.is_over():
		_end(false)


func refit_camera() -> void:
	camera_rig.fit(get_viewport().get_visible_rect().size, hud.get_free_rect())


# --- Player actions ----------------------------------------------------------

## The Summon button: a random deck unit on a random empty tile.
func summon() -> CardUnit:
	if _ended:
		return null
	var unit := battle.summon_random_unit()
	if unit == null:
		hud.show_toast("Board Full" if battle.last_error == "The board is full." else battle.last_error)
	else:
		Sfx.play(&"summon")
	_sync_all()
	return unit


func tap_screen(screen_position: Vector2) -> void:
	drag_tile = -1
	tap_tile(screen_to_tile(screen_position))


## A press on a unit started moving: light up its twins while it is held.
func begin_drag_screen(from_position: Vector2) -> void:
	begin_drag_tile(screen_to_tile(from_position))


func begin_drag_tile(tile: int) -> void:
	drag_tile = tile if tile >= 0 and battle.board.unit_at(tile) != null else -1
	_sync_all()


func tap_tile(tile: int) -> void:
	var unit := battle.board.unit_at(tile) if tile >= 0 else null
	if selected_tile < 0 or tile < 0:
		selected_tile = tile if unit != null else -1
	elif tile == selected_tile:
		selected_tile = -1
	elif unit != null and _is_partner(selected_tile, tile):
		merge(selected_tile, tile)
		return
	else:
		selected_tile = tile if unit != null else -1
	_sync_all()


func drag_screen(from_position: Vector2, to_position: Vector2) -> void:
	drag_tile = -1
	var from_tile := screen_to_tile(from_position)
	var to_tile := screen_to_tile(to_position)
	if from_tile < 0 or battle.board.unit_at(from_tile) == null or to_tile < 0 or to_tile == from_tile:
		return
	merge(from_tile, to_tile)


func merge(source_tile: int, target_tile: int) -> CardUnit:
	var result := battle.try_merge(source_tile, target_tile)
	if result == null:
		hud.show_toast(battle.last_error)
		grid_view.flash_invalid(_cell(target_tile))
	else:
		Sfx.play(&"merge_burst")
		selected_tile = target_tile
	_sync_all()
	return result


func screen_to_tile(screen_position: Vector2) -> int:
	var cell := TilePicker.screen_to_cell(camera_rig.camera, screen_position, geometry, grid_view.surface_height())
	return GridModel.cell_to_index(cell)


func tile_to_screen(tile: int) -> Vector2:
	return camera_rig.world_to_screen(_tile_world(tile))


func get_unit_view(unit_id: int) -> CardUnitView:
	return _unit_views.get(unit_id) as CardUnitView


func merge_partner_tiles(tile: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for other in battle.board.all_units():
		if _is_partner(tile, other.tile_index):
			out.append(other.tile_index)
	return out


func _is_partner(a: int, b: int) -> bool:
	var ua := battle.board.unit_at(a)
	var ub := battle.board.unit_at(b)
	return ua != null and ub != null and ua != ub and ua.card_id == ub.card_id \
		and ua.merge_rank == ub.merge_rank and ua.merge_rank < CardStats.MAX_RANK


# --- Mirroring the simulation ------------------------------------------------

func _sync_all() -> void:
	var boss: CardEnemy = null
	for enemy in battle.enemies:
		if enemy.alive and enemy.is_boss():
			boss = enemy
	var countdown := waves.countdown if waves.phase == CardWaveRunner.Phase.PREPARING or waves.phase == CardWaveRunner.Phase.BETWEEN else 0.0
	hud.set_status(battle.lives, waves.wave, waves.wave_count, countdown, waves.waves_until_boss(), boss, battle.mana,
			waves.next_boss_name())
	var full := battle.board.empty_tiles().is_empty()
	hud.set_summon(battle.spawn_cost, not full and battle.mana >= battle.spawn_cost and not _ended, full)
	battlefield_view.set_core_health(float(battle.lives) / 3.0)

	if selected_tile >= 0 and battle.board.unit_at(selected_tile) == null:
		selected_tile = -1
	if drag_tile >= 0 and battle.board.unit_at(drag_tile) == null:
		drag_tile = -1
	var partners := merge_partner_tiles(selected_tile) if selected_tile >= 0 else PackedInt32Array()
	var held := drag_tile if drag_tile >= 0 else selected_tile
	var twins := merge_partner_tiles(held) if held >= 0 else PackedInt32Array()
	for tile in CardBoard.tile_count():
		var state := GridView.TileState.NORMAL
		if tile == selected_tile:
			state = GridView.TileState.SELECTED
		elif twins.has(tile):
			state = GridView.TileState.VALID
		grid_view.set_tile_state(_cell(tile), state)
	for unit in battle.board.all_units():
		var view := get_unit_view(unit.unit_id)
		if view != null:
			view.set_selected(unit.tile_index == selected_tile or unit.tile_index == drag_tile)
			view.set_twin_highlight(twins.has(unit.tile_index))
			view.sync(unit)
			_sync_channel(unit, view)
	if _selection_changed():
		hud.show_unit(battle.board.unit_at(selected_tile) if selected_tile >= 0 else null, partners.size())

	for enemy in battle.enemies:
		var view := _enemy_views.get(enemy.enemy_id) as CardEnemyView
		if view != null and enemy.alive:
			var route := _route_for(enemy)
			var distance := enemy.progress / battle.track_length * route.length
			view.sync(enemy, route.sample(distance), route.direction_at(distance))
	_sync_tile_marks()
	_sync_boss_marks()
	_sync_tethers()
	_sync_hazards()


var _shown_selection: int = -2
var _shown_rank: int = -1


func _selection_changed() -> bool:
	var unit := battle.board.unit_at(selected_tile) if selected_tile >= 0 else null
	var key := unit.unit_id if unit != null else -1
	var partner_count := merge_partner_tiles(selected_tile).size() if unit != null else 0
	var rank := partner_count * 100 + (unit.merge_rank if unit != null else 0)
	if key == _shown_selection and rank == _shown_rank:
		return false
	_shown_selection = key
	_shown_rank = rank
	return true


func _route_for(enemy: CardEnemy) -> RoutePath:
	return routes[clampi(enemy.lane, 0, routes.size() - 1)]


func _cell(tile: int) -> Vector2i:
	return Vector2i(CardBoard.tile_column(tile), CardBoard.tile_row(tile))


func _tile_world(tile: int) -> Vector3:
	var pos := geometry.cell_to_world(_cell(tile))
	pos.y = grid_view.surface_height()
	return pos


func _on_unit_added(unit: CardUnit) -> void:
	var view := CardUnitView.new().setup(unit)
	view.position = _tile_world(unit.tile_index)
	unit_layer.add_child(view)
	view.released.connect(_on_view_released)
	view.play_summon()
	_unit_views[unit.unit_id] = view
	_pulse_tile(unit.tile_index, MenuTheme.faction_color(str(unit.card.get("faction", ""))))


func _on_unit_removed(unit: CardUnit) -> void:
	var view := get_unit_view(unit.unit_id)
	if view != null:
		view.play_remove()
	_unit_views.erase(unit.unit_id)
	_last_target.erase(unit.unit_id)
	if vfx != null:
		vfx.stop_channel(unit.unit_id)


func _on_units_merged(result: CardUnit, from_tile: int) -> void:
	_beam(_tile_world(from_tile) + Vector3.UP, _tile_world(result.tile_index) + Vector3.UP, Color(1.0, 0.85, 0.4), 0.35, 0.12)
	vfx.merge_burst(_tile_world(result.tile_index), result.merge_rank)
	var view := get_unit_view(result.unit_id)
	if view != null:
		view.play_merge_in()


func _on_enemy_spawned(enemy: CardEnemy) -> void:
	var view := CardEnemyView.new().setup(enemy)
	enemy_layer.add_child(view)
	var route := _route_for(enemy)
	view.sync(enemy, route.sample(0.0), route.direction_at(0.0))
	_enemy_views[enemy.enemy_id] = view


func _on_enemy_gone(enemy: CardEnemy, _killer: CardUnit, killed: bool) -> void:
	var view := _enemy_views.get(enemy.enemy_id) as CardEnemyView
	_enemy_views.erase(enemy.enemy_id)
	if view != null:
		if killed:
			Sfx.play(&"kill")
			view.play_death()
		else:
			view.queue_free()


func _on_enemy_leaked(enemy: CardEnemy) -> void:
	_on_enemy_gone(enemy, null, false)
	Sfx.play(&"core_hit")
	hud.show_toast("The gate lost a heart!")


func _on_unit_attacked(unit: CardUnit, target: CardEnemy, _damage: float, crit: bool) -> void:
	_last_target[unit.unit_id] = target.enemy_id
	var view := get_unit_view(unit.unit_id)
	var at: Variant = _enemy_chest(target.enemy_id)
	if view != null and at is Vector3:
		view.play_attack(at as Vector3, target.enemy_id, crit)


## The attack pose reached its release: launch the unit's attack effect.
func _on_view_released(view: CardUnitView) -> void:
	var unit := battle.unit_by_id(view.unit_id)
	if unit == null or view.look.get("channel", false):
		return
	var live: Variant = _enemy_chest(view.pending_target_id)
	var to: Vector3 = live if live is Vector3 else view.pending_target
	var extra := {"crit": view.pending_crit}
	var kind := str(view.look.get("attack", "bolt"))
	var target := _enemy_by_id(view.pending_target_id)
	if target != null:
		var chain: Array = []
		if kind == "sun_lance":
			for enemy in battle.enemies_behind(target, int(unit.param("pierce_targets", 1.0))):
				var p: Variant = _enemy_chest(enemy.enemy_id)
				if p is Vector3:
					chain.append(p)
		elif kind == "lightning_arc":
			var next := battle.nearest_enemy_to(target.progress, 3.0, [target])
			var p2: Variant = _enemy_chest(next.enemy_id) if next != null else null
			if p2 is Vector3:
				chain.append(p2)
		extra["chain"] = chain
	vfx.attack(kind, view.muzzle_position(), to, UnitLook.color(view.look, 3), extra)


func _on_ability_fired(unit: CardUnit, ability_name: String, detail: String) -> void:
	_pulse_tile(unit.tile_index, MenuTheme.faction_color(str(unit.card.get("faction", ""))).lightened(0.3))
	_float_text(_tile_world(unit.tile_index) + Vector3(0, 3.3, 0), ability_name, Color(1.0, 0.95, 0.8))
	var view := get_unit_view(unit.unit_id)
	if view == null:
		return
	var ctx := ability_context(unit, view, detail)
	view.play_cast(ctx.get("target"))
	vfx.ability(str(view.look.get("ability", "pulse")), ctx)


## Where an ability's effect goes, read from the event detail and the board.
func ability_context(unit: CardUnit, view: CardUnitView, detail: String) -> Dictionary:
	var ctx := {"from": view.muzzle_position(), "color": UnitLook.color(view.look, 3)}
	var number := -1
	var words := detail.split(" ", false)
	if words.size() > 0 and words[words.size() - 1].is_valid_int():
		number = int(words[words.size() - 1])
	var target_id := int(_last_target.get(unit.unit_id, -1))
	if detail.begins_with("mark ") or detail.begins_with("execute ") or detail.begins_with("pulled "):
		target_id = number
	ctx["execute"] = detail.begins_with("execute ")
	var target: Variant = _enemy_chest(target_id)
	if target == null:
		var front := battle.front_enemy()
		target = _enemy_chest(front.enemy_id) if front != null else null
	if target is Vector3:
		ctx["target"] = target
		var near: Array = []
		for enemy_view: CardEnemyView in _enemy_views.values():
			if enemy_view.position.distance_to(target as Vector3) < 3.0 and near.size() < 4:
				near.append(enemy_view.position + Vector3(0, 0.8, 0))
		ctx["targets"] = near
	if detail.contains("unit ") and number >= 0:
		var ally := get_unit_view(number)
		if ally != null:
			ctx["ally"] = ally.position + Vector3(0, 1.3, 0)
	var tiles: Array = []
	if detail.begins_with("tiles"):
		for tile in CardBoard.tile_count():
			if detail.contains(str(tile)) and tile != unit.tile_index:
				tiles.append(_tile_world(tile) + Vector3(0, 1.2, 0))
	elif str(view.look.get("ability", "")) == "ward_shimmer":
		for tile in CardBoard.tile_count():
			if battle.board.ward_charges(tile) > 0:
				tiles.append(_tile_world(tile) + Vector3(0, 1.2, 0))
	ctx["tiles"] = tiles
	return ctx


func _enemy_by_id(enemy_id: int) -> CardEnemy:
	for enemy in battle.enemies:
		if enemy.enemy_id == enemy_id and enemy.alive:
			return enemy
	return null


## The chest of an enemy's view, or null when it is gone.
func _enemy_chest(enemy_id: int) -> Variant:
	var enemy_view := _enemy_views.get(enemy_id) as CardEnemyView
	if enemy_view == null or not is_instance_valid(enemy_view):
		return null
	return enemy_view.position + Vector3(0, 0.8, 0)


## Keeps a channelling unit's beam on its current target.
func _sync_channel(unit: CardUnit, view: CardUnitView) -> void:
	if not view.look.get("channel", false):
		return
	var target: Variant = _enemy_chest(int(_last_target.get(unit.unit_id, -1)))
	if view.anim.state != UnitAnimState.State.CHANNEL or target == null or not view.is_inside_tree():
		vfx.stop_channel(unit.unit_id)
		return
	var power := 0.0
	if unit.handler != null and unit.handler.has_method("ramp_multiplier"):
		var top := maxf(unit.param("max_ramp_multiplier", 1.0) - 1.0, 0.001)
		power = clampf((float(unit.handler.call("ramp_multiplier")) - 1.0) / top, 0.0, 1.0)
	view.rig.face(target as Vector3)
	vfx.channel(unit.unit_id, view.muzzle_position(), target as Vector3, UnitLook.color(view.look, 3), power)


func _on_hazard_detonated(hazard: Dictionary) -> void:
	for route in routes:
		var at := route.sample(float(hazard["center"]) / battle.track_length * route.length)
		_burst(at, float(hazard["radius"]) / battle.track_length * route.length, Color(1.0, 0.45, 0.15))
		vfx.explosion(at, float(hazard["radius"]) / battle.track_length * route.length)
	Sfx.play(&"splash")


## Battery saver (Settings): 75 % 3D resolution and no MSAA. Otherwise the
## project's defaults.
static func apply_graphics(viewport: Viewport, battery_saver: bool) -> void:
	viewport.scaling_3d_scale = 0.75 if battery_saver else 1.0
	viewport.msaa_3d = Viewport.MSAA_DISABLED if battery_saver else Viewport.MSAA_2X


func _end(victory: bool) -> void:
	if _ended:
		return
	_ended = true
	var detail := "Waves cleared: %d / %d" % [waves.wave if victory else maxi(waves.wave - 1, 0), waves.wave_count]
	if profile != null:
		var trophy_change := world.win_trophies() if victory else world.loss_trophies()
		var gold := world.win_gold(stage) if victory else 0
		if gold > 0:
			profile.add_currency(gold, 0)
		var unlocked := profile.add_trophies(trophy_change)
		var levelled := profile.add_xp(PlayerProfile.XP_WIN if victory else PlayerProfile.XP_LOSS)
		profile.changed.emit()
		detail += "\nTrophies %+d%s" % [trophy_change, ("  ·  Gold +%d" % gold) if victory else ""]
		if levelled:
			detail += "\nPlayer level %d!" % int(profile.player_level()["level"])
		for reached in unlocked:
			detail += "\nNew stage unlocked: %s" % str(reached.get("name", ""))
		var chest := profile.grant_chest(ChestSystem.BRONZE) if victory else ""
		if not chest.is_empty():
			detail += "\n%s earned" % ChestSystem.chest_name(chest)
	hud.show_result(victory, detail)
	finished.emit(victory)


func _play_again() -> void:
	var scene := (load("res://scenes/card_arena.tscn") as PackedScene).instantiate() as CardArena
	scene.deck = deck
	scene.profile = profile
	_swap_to(scene)


func _back_to_menu() -> void:
	var menu := (load("res://scenes/main_menu.tscn") as PackedScene).instantiate() as MainMenu
	if profile != null:
		menu.profile = profile
	_swap_to(menu)


func _swap_to(scene: Node) -> void:
	var tree := get_tree()
	tree.root.add_child(scene)
	tree.current_scene = scene
	queue_free()


# --- Tile marks, tethers and hazards -------------------------------------------

func _sync_tile_marks() -> void:
	for tile in CardBoard.tile_count():
		var star := battle.board.star_tiles.has(tile)
		var ward := battle.board.ward_charges(tile) > 0
		var mark := _tile_marks.get(tile) as MeshInstance3D
		if not star and not ward:
			if mark != null:
				mark.visible = false
			continue
		if mark == null:
			mark = _ring_mesh(0.95, 6)
			mark.name = "TileMark_%d" % tile
			mark.position = _tile_world(tile) + Vector3(0, 0.04, 0)
			fx_layer.add_child(mark)
			_tile_marks[tile] = mark
		mark.visible = true
		var material := mark.material_override as StandardMaterial3D
		material.albedo_color = Color(1.0, 0.82, 0.3, 0.9) if star else Color(0.45, 0.75, 1.0, 0.9)
		mark.rotation.y = battle.time * (0.8 if star else -0.4)


## Golem Chief stuns (amber) and Gloom Weaver webs (violet) on tiles.
func _sync_boss_marks() -> void:
	for tile in CardBoard.tile_count():
		var stunned := battle.board.is_tile_stunned(tile)
		var webbed := battle.board.has_web(tile)
		var mark := _boss_marks.get(tile) as MeshInstance3D
		if not stunned and not webbed:
			if mark != null:
				mark.visible = false
			continue
		if mark == null:
			mark = _ring_mesh(0.7, 12)
			mark.name = "BossMark_%d" % tile
			mark.position = _tile_world(tile) + Vector3(0, 0.06, 0)
			fx_layer.add_child(mark)
			_boss_marks[tile] = mark
		mark.visible = true
		var material := mark.material_override as StandardMaterial3D
		material.albedo_color = Color(1.0, 0.6, 0.15, 0.95) if stunned else Color(0.55, 0.2, 0.85, 0.9)
		mark.rotation.y = battle.time * (2.0 if stunned else 0.3)


func _on_wave_started(wave: int, is_boss: bool) -> void:
	if is_boss:
		var boss_name := str(waves.boss_for_wave(wave).get("name", "Boss"))
		hud.show_toast("Wave %d: %s approaches!" % [wave, boss_name])
	else:
		hud.show_toast("Wave %d" % wave)


func _on_tiles_stunned(tiles: PackedInt32Array, _boss: CardEnemy) -> void:
	for tile in tiles:
		_pulse_tile(tile, Color(1.0, 0.6, 0.15))
		_float_text(_tile_world(tile) + Vector3(0, 2.0, 0), "Stunned", Color(1.0, 0.7, 0.3))


func _on_webs_spawned(tiles: PackedInt32Array, _boss: CardEnemy) -> void:
	for tile in tiles:
		_pulse_tile(tile, Color(0.55, 0.2, 0.85))


func _on_boss_healed(boss: CardEnemy, amount: float) -> void:
	var view := _enemy_views.get(boss.enemy_id) as Node3D
	if view != null:
		_float_text(view.global_position + Vector3(0, 2.6, 0), "+%d" % roundi(amount), Color(0.4, 1.0, 0.5))


func _sync_tethers() -> void:
	_tether_refresh -= get_process_delta_time()
	if _tether_refresh > 0.0 and _tether_nodes.size() > 0:
		return
	_tether_refresh = 0.09
	for node in _tether_nodes:
		node.queue_free()
	_tether_nodes.clear()
	for tether in battle.board.tethers:
		var tiles: PackedInt32Array = tether["tiles"]
		for i in range(1, tiles.size()):
			var a := _tile_world(tiles[0]) + Vector3(0, 1.2, 0)
			var b := _tile_world(tiles[i]) + Vector3(0, 1.2, 0)
			_tether_nodes.append(vfx.lightning_line(a, b, Color(0.5, 0.9, 1.0)))


func _sync_hazards() -> void:
	for i in range(_hazard_nodes.size() - 1, -1, -1):
		var shown: Dictionary = _hazard_nodes[i][0]
		var alive := false
		for hazard in battle.hazards:
			alive = alive or is_same(hazard, shown)
		if not alive:
			for node: Node3D in _hazard_nodes[i][1] as Array:
				node.queue_free()
			_hazard_nodes.remove_at(i)
	for hazard in battle.hazards:
		var known := false
		for entry in _hazard_nodes:
			known = known or is_same(entry[0], hazard)
		if known:
			continue
		var nodes: Array = []
		for route in routes:
			var scale_factor := route.length / battle.track_length
			if hazard["kind"] == &"crater" or hazard["kind"] == &"scorch":
				var radius := float(hazard["radius"]) * scale_factor
				var styled := vfx.crater_node(radius) if hazard["kind"] == &"crater" else vfx.scorch_node(radius)
				styled.name = "Hazard_%s" % str(hazard["kind"])
				styled.position = route.sample(float(hazard["center"]) * scale_factor) + Vector3(0, 0.12, 0)
				fx_layer.add_child(styled)
				nodes.append(styled)
				continue
			var disc := CylinderMesh.new()
			disc.top_radius = float(hazard["radius"]) * scale_factor
			disc.bottom_radius = disc.top_radius
			disc.height = 0.03
			var material := StandardMaterial3D.new()
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			material.albedo_color = HAZARD_COLORS.get(hazard["kind"], Color(1, 1, 1, 0.4))
			var node := MeshInstance3D.new()
			node.name = "Hazard_%s" % str(hazard["kind"])
			node.mesh = disc
			node.material_override = material
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.position = route.sample(float(hazard["center"]) * scale_factor) + Vector3(0, 0.12, 0)
			fx_layer.add_child(node)
			nodes.append(node)
		_hazard_nodes.append([hazard, nodes])


# --- Small effects -------------------------------------------------------------

## A glowing bar between two points. lifetime 0 keeps it (caller frees it).
func _beam(a: Vector3, b: Vector3, color: Color, lifetime: float, radius: float) -> MeshInstance3D:
	var length := a.distance_to(b)
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = maxf(length, 0.01)
	mesh.radial_segments = 6
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.albedo_color = color
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fx_layer.add_child(node)
	var mid := (a + b) * 0.5
	node.position = mid
	var up := (b - a).normalized()
	if up.length_squared() > 0.0:
		var side := up.cross(Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.95 else Vector3.RIGHT).normalized()
		node.basis = Basis(side, up, side.cross(up)).orthonormalized()
	if lifetime > 0.0:
		var tween := node.create_tween()
		tween.tween_property(material, "albedo_color:a", 0.0, lifetime)
		tween.tween_callback(node.queue_free)
	return node


func _pulse_tile(tile: int, color: Color) -> void:
	_burst(_tile_world(tile) + Vector3(0, 0.05, 0), 1.1, color)


func _burst(at: Vector3, radius: float, color: Color) -> void:
	var ring := _ring_mesh(maxf(radius, 0.3), 32)
	(ring.material_override as StandardMaterial3D).albedo_color = color
	ring.position = at + Vector3(0, 0.1, 0)
	ring.scale = Vector3(0.3, 1.0, 0.3)
	fx_layer.add_child(ring)
	var tween := ring.create_tween().set_parallel()
	tween.tween_property(ring, "scale", Vector3.ONE, 0.35)
	tween.tween_property(ring.material_override, "albedo_color:a", 0.0, 0.4)
	tween.chain().tween_callback(ring.queue_free)


func _float_text(at: Vector3, text: String, color: Color) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 44
	label.outline_size = 10
	label.pixel_size = 0.012
	label.modulate = color
	label.outline_modulate = Color(0.1, 0.06, 0.02, 0.9)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.position = at
	fx_layer.add_child(label)
	var tween := label.create_tween().set_parallel()
	tween.tween_property(label, "position:y", at.y + 0.8, 0.9)
	tween.tween_property(label, "modulate:a", 0.0, 0.9).set_delay(0.4)
	tween.chain().tween_callback(label.queue_free)


func _ring_mesh(radius: float, segments: int) -> MeshInstance3D:
	var torus := TorusMesh.new()
	torus.inner_radius = radius - 0.08
	torus.outer_radius = radius
	torus.rings = segments
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var node := MeshInstance3D.new()
	node.mesh = torus
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


## Gives the arena the stage's colours: island, path, water and props, plus a
## matching sky. Presentation only.
func _apply_stage_look(stage_look: Dictionary) -> void:
	if battlefield_view is SkyIsleView:
		(battlefield_view as SkyIsleView).apply_look(stage_look)
	var world_env := get_node_or_null("WorldEnvironment") as WorldEnvironment
	if world_env == null or world_env.environment == null or world_env.environment.sky == null:
		return
	var material := world_env.environment.sky.sky_material as ShaderMaterial
	if material == null:
		return
	var sky_colors: Array = stage_look["sky"]
	var environment := world_env.environment.duplicate() as Environment
	environment.sky = environment.sky.duplicate() as Sky
	material = material.duplicate() as ShaderMaterial
	material.set_shader_parameter("zenith_color", sky_colors[0])
	material.set_shader_parameter("horizon_color", sky_colors[1])
	material.set_shader_parameter("below_color", sky_colors[2])
	environment.sky.sky_material = material
	world_env.environment = environment
