class_name CardArena2D
extends Node2D
## The card battle on the 2D ArenaMap (scenes/ArenaMap.tscn, laid out from
## data/arenas/*.json): units stand on the map's 15 slots, enemies walk its
## Path2D from the portal to the gate, and the portrait HUD (CardArenaHud)
## sits on top with the Summon-only bottom bar.
##
## Runs the same CardBattle and CardWaveRunner as the 3D CardArena at a fixed
## 30 Hz: summon, merge, waves, Mana, hearts and results are unchanged. Only
## the presentation is 2D.
##
## Input: tap a unit to select it, then tap a glowing twin (same card, same
## rank) to merge, or drag one unit onto its twin. Tapping an empty tile or
## the scenery, or pressing Escape, closes the unit card; with no card open,
## Escape pauses. 1x / 2x runs the simulation at double speed (custom
## addition: presentation of the same fixed steps, results are unchanged).
##
## Above the track, ApproachScenery paints the Shattered Crossing and walks
## the next enemies down its path before they spawn.

signal finished(victory: bool)

const STEP := CardBattle.STEP
const SCENE_PATH := "res://scenes/card_arena_2d.tscn"
## Attacks that are lobbed (arc) or drawn as a beam; the rest fly straight.
const LOBBED: PackedStringArray = ["wrench_toss", "cannon_volley", "puffball", "spore_seed"]
const BEAMS: PackedStringArray = ["lightning_arc", "sun_lance", "golden_laser", "sonic_wave"]
const HAZARD_COLORS: Dictionary = {&"crater": Color(1.0, 0.35, 0.15, 0.35), &"scorch": Color(1.0, 0.7, 0.2, 0.4)}
## Margin (map pixels) kept around the arena when fitting it into the HUD's free area.
const FIT_MARGIN := 10.0

## Overrides the wave count from world.json (0 = use the data).
@export var wave_count: int = 0
## World stage to play. Empty: the profile's stage by trophies, else the first.
@export var stage_id: String = ""

var registry: CardRegistry
var world: WorldData
var stage: Dictionary = {}
var battle: CardBattle
var waves: CardWaveRunner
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
## Simulation speed: 1.0 or 2.0 (the HUD's 1x / 2x toggle).
var speed: float = 1.0
var paused: bool = false
var approach: ApproachScenery

@onready var map: ArenaMap = $Map
@onready var camera: Camera2D = $Camera
@onready var unit_layer: Node2D = $UnitLayer
@onready var enemy_layer: Node2D = $EnemyLayer
@onready var fx: ArenaFx2D = $Fx
@onready var hud: CardArenaHud = $Hud

var _unit_views: Dictionary = {}  # unit_id -> UnitView2D
var _enemy_views: Dictionary = {}  # enemy_id -> EnemyView2D
var _accumulator: float = 0.0
var _ended: bool = false
var _last_target: Dictionary = {}  # unit_id -> enemy_id of its latest attack
var _shown_selection: int = -2
var _shown_rank: int = -1
var _ability_text_at: Dictionary = {}  # unit_id -> battle time of its last ability caption
var _preview_info: Dictionary = {}  # enemy id -> {"kind", "hovers"} for the approach preview


func _ready() -> void:
	# Lower rows draw over the heads of the row behind them.
	unit_layer.y_sort_enabled = true
	if registry == null:
		registry = CardRegistry.load_default()
	if deck.is_empty():
		deck = profile.deck if profile != null else PackedStringArray(PlayerProfile.STARTER_DECK)
	var seed_value := random_seed if random_seed != 0 else randi()
	battle = CardBattle.new(registry, deck, seed_value)
	battle.lane_count = 1
	if profile != null:
		battle.factory.card_levels = profile.card_levels_for(deck)
	world = WorldData.load_default()
	if stage_id.is_empty():
		stage_id = str(profile.current_stage().get("id", "")) if profile != null else str(world.stages[0].get("id", ""))
	waves = CardWaveRunner.new(battle, world, stage_id, wave_count)
	stage = waves.stage
	if profile != null:
		quests = QuestBoard.new(profile)
		quests.refresh()
		quests.watch(battle)

	# The HUD draws its own hearts, banner and summon dock, so the map's
	# placeholder UI zones and slot labels are hidden in battle.
	map.fit_camera = false
	map.show_ui_zones = false
	map.show_slot_labels = false
	map.camera.enabled = false
	camera.make_current()
	approach = ApproachScenery.new()
	add_child(approach)
	move_child(approach, map.get_index() + 1)
	var frame := map.get_arena_rect().grow(map.border_width)
	approach.place(frame.position.y, frame.get_center().x, frame.size.x + 100.0)
	# Enemies further down the screen draw in front (sprites overlap on corners).
	enemy_layer.y_sort_enabled = true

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
	battle.webs_spawned.connect(func(tiles: PackedInt32Array, _boss: CardEnemy) -> void:
		for tile in tiles:
			_pulse_tile(tile, Color(0.55, 0.2, 0.85)))
	battle.boss_healed.connect(_on_boss_healed)
	battle.enemy_attacked.connect(_on_enemy_attacked)
	battle.enemy_pulsed.connect(_on_enemy_pulsed)
	battle.attack_dodged.connect(_on_attack_dodged)
	waves.wave_started.connect(_on_wave_started)
	waves.all_waves_cleared.connect(func() -> void: _end(true))
	hud.set_stage_name(str(stage.get("name", "")))

	hud.summon_pressed.connect(summon)
	hud.begin_wave_pressed.connect(waves.begin_now)
	hud.battlefield_rect_changed.connect(func(_r: Rect2) -> void: refit_camera())
	hud.input_surface.tapped.connect(tap_screen)
	hud.input_surface.dragged.connect(drag_screen)
	hud.input_surface.drag_started.connect(begin_drag_screen)
	hud.play_again_pressed.connect(_play_again)
	hud.menu_pressed.connect(_back_to_menu)
	hud.speed_pressed.connect(toggle_speed)
	hud.pause_pressed.connect(func() -> void: set_paused(true))
	hud.resume_pressed.connect(func() -> void: set_paused(false))
	get_viewport().size_changed.connect(refit_camera)
	refit_camera()
	_sync_all()


func _process(delta: float) -> void:
	if paused:
		return
	_accumulator = minf(_accumulator + delta * speed, STEP * 8.0 * speed)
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


## Fits the arena (road, border and grid) into the space the HUD leaves free.
func refit_camera() -> void:
	var view := get_viewport_rect().size
	var free := hud.get_free_rect() if hud != null else Rect2()
	if free.size.x <= 1.0 or free.size.y <= 1.0:
		free = Rect2(Vector2.ZERO, view)
	var arena := map.get_arena_rect().grow(map.border_width + FIT_MARGIN)
	var zoom := minf(free.size.x / arena.size.x, free.size.y / arena.size.y)
	camera.zoom = Vector2(zoom, zoom)
	# Centred across; sat on the bottom of the free area, just above the Summon
	# dock, as in the layout. Spare height on tall phones goes above it (where
	# the layout's opponent board lives).
	camera.position = Vector2(arena.get_center().x - (free.get_center().x - view.x * 0.5) / zoom,
		arena.end.y - (free.end.y - view.y * 0.5) / zoom)


# --- Player actions ----------------------------------------------------------

## 1x <-> 2x.
func toggle_speed() -> void:
	speed = 1.0 if speed > 1.0 else 2.0
	hud.set_speed(speed)


func set_paused(value: bool) -> void:
	if _ended:
		value = false
	paused = value
	hud.show_pause(value)


## Closes the unit card (Escape, or a tap on nothing).
func close_unit_card() -> void:
	selected_tile = -1
	drag_tile = -1
	_sync_all()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if selected_tile >= 0:
			close_unit_card()
		else:
			set_paused(not paused)
		get_viewport().set_input_as_handled()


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
	if paused:
		return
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
		_sync_all()
		return
	merge(from_tile, to_tile)


func merge(source_tile: int, target_tile: int) -> CardUnit:
	var result := battle.try_merge(source_tile, target_tile)
	if result == null:
		hud.show_toast(battle.last_error)
		_pulse_tile(target_tile, Color(0.95, 0.25, 0.25))
	else:
		Sfx.play(&"merge_burst")
		selected_tile = target_tile
	_sync_all()
	return result


## Board tile under a screen (viewport) position, or -1.
func screen_to_tile(screen_position: Vector2) -> int:
	var local := map.get_global_transform_with_canvas().affine_inverse() * screen_position
	var slot := map.slot_at(local)
	return CardBoard.tile_at(slot.col, slot.row) if slot != null else -1


func tile_to_screen(tile: int) -> Vector2:
	return map.get_global_transform_with_canvas() * tile_position(tile)


## Centre of a board tile in map coordinates.
func tile_position(tile: int) -> Vector2:
	var slot := slot_for_tile(tile)
	return slot.position if slot != null else Vector2.ZERO


func slot_for_tile(tile: int) -> ArenaSlot:
	return map.get_slot(CardBoard.tile_row(tile), CardBoard.tile_column(tile))


## Where an enemy at this much progress stands on the road.
func track_position(progress: float) -> Vector2:
	var length := map.get_path_length()
	return map.enemy_path.curve.sample_baked(clampf(progress / battle.track_length, 0.0, 1.0) * length)


## Which way an enemy at this much progress is walking: toward the next
## waypoint, turning early at corners (EnemyFacing).
func track_heading(progress: float) -> Vector2:
	var distance := clampf(progress / battle.track_length, 0.0, 1.0) * map.get_path_length()
	return EnemyFacing.heading_on_path(map.waypoints, distance, map.tile_size * 0.6)


## Where an enemy is drawn: its road position, nudged sideways a little per
## enemy so a crowd at the gate doesn't stack into one figure.
func enemy_position(enemy: CardEnemy) -> Vector2:
	var at := track_position(enemy.progress)
	var side := track_heading(enemy.progress).orthogonal()
	return at + side * float((enemy.enemy_id * 7) % 5 - 2) * 5.0


func get_unit_view(unit_id: int) -> UnitView2D:
	return _unit_views.get(unit_id) as UnitView2D


func get_enemy_view(enemy_id: int) -> EnemyView2D:
	return _enemy_views.get(enemy_id) as EnemyView2D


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
	map.hearts = battle.lives

	if selected_tile >= 0 and battle.board.unit_at(selected_tile) == null:
		selected_tile = -1
	if drag_tile >= 0 and battle.board.unit_at(drag_tile) == null:
		drag_tile = -1
	var partners := merge_partner_tiles(selected_tile) if selected_tile >= 0 else PackedInt32Array()
	var held := drag_tile if drag_tile >= 0 else selected_tile
	var twins := merge_partner_tiles(held) if held >= 0 else PackedInt32Array()
	var selected_slot := slot_for_tile(selected_tile) if selected_tile >= 0 else null
	map.select_slot(selected_slot)
	for unit in battle.board.all_units():
		var view := get_unit_view(unit.unit_id)
		if view != null:
			view.position = tile_position(unit.tile_index)
			view.sync(unit, unit.tile_index == selected_tile or unit.tile_index == drag_tile,
				twins.has(unit.tile_index), battle.board.is_tile_stunned(unit.tile_index))
	if _selection_changed():
		hud.show_unit(battle.board.unit_at(selected_tile) if selected_tile >= 0 else null, partners.size())

	for enemy in battle.enemies:
		var enemy_view := get_enemy_view(enemy.enemy_id)
		if enemy_view != null and enemy.alive:
			enemy_view.sync(enemy, enemy_position(enemy), track_heading(enemy.progress))
	_sync_marks()
	_sync_approach()


func _sync_approach() -> void:
	var entries: Array[Dictionary] = []
	if not _ended:
		for entry in waves.upcoming(ApproachScenery.MAX_PREVIEWS):
			var id := str(entry["enemy"])
			if not _preview_info.has(id):
				var data := world.get_enemy(id)
				var is_boss := data.is_empty()
				var traits := data.get("traits", {}) as Dictionary
				_preview_info[id] = {"kind": CardEnemy.KIND_BOSS if is_boss else str(data.get("kind", CardEnemy.KIND_NORMAL)),
					"hovers": bool(traits.get("hover", false))}
			var info := _preview_info[id] as Dictionary
			entries.append({"enemy": id, "eta": entry["eta"], "kind": info["kind"], "hovers": info["hovers"]})
	approach.set_upcoming(entries)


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


## Star and ward tiles, boss stuns and webs, tethers and road hazards.
func _sync_marks() -> void:
	var rings: Array[Dictionary] = []
	var lines: Array[Dictionary] = []
	var half := map.tile_size * 0.5
	for tile in CardBoard.tile_count():
		var at := tile_position(tile)
		if battle.board.star_tiles.has(tile):
			rings.append({"at": at, "r": half - 4.0, "color": Color(1.0, 0.82, 0.3, 0.95)})
		elif battle.board.ward_charges(tile) > 0:
			rings.append({"at": at, "r": half - 4.0, "color": Color(0.45, 0.75, 1.0, 0.95)})
		if battle.board.is_tile_stunned(tile):
			rings.append({"at": at, "r": half - 12.0, "color": Color(1.0, 0.6, 0.15, 0.95)})
		elif battle.board.has_web(tile):
			rings.append({"at": at, "r": half - 8.0, "color": Color(0.55, 0.2, 0.85, 0.35), "fill": true})
	for tether in battle.board.tethers:
		var tiles: PackedInt32Array = tether["tiles"]
		for i in range(1, tiles.size()):
			lines.append({"a": tile_position(tiles[0]), "b": tile_position(tiles[i]), "color": Color(0.5, 0.9, 1.0)})
	var scale_factor := map.get_path_length() / battle.track_length
	for hazard in battle.hazards:
		rings.append({"at": track_position(float(hazard["center"])), "r": maxf(float(hazard["radius"]) * scale_factor, 10.0),
			"color": HAZARD_COLORS.get(hazard["kind"], Color(1, 1, 1, 0.35)), "fill": true})
	fx.set_marks(rings, lines)


func _on_unit_added(unit: CardUnit) -> void:
	var view := UnitView2D.new().setup(unit)
	view.position = tile_position(unit.tile_index)
	unit_layer.add_child(view)
	view.play_summon()
	_unit_views[unit.unit_id] = view
	_pulse_tile(unit.tile_index, MenuTheme.faction_color(str(unit.card.get("faction", ""))))


func _on_unit_removed(unit: CardUnit) -> void:
	var view := get_unit_view(unit.unit_id)
	if view != null:
		view.play_remove()
	_unit_views.erase(unit.unit_id)
	_last_target.erase(unit.unit_id)
	_ability_text_at.erase(unit.unit_id)


func _on_units_merged(result: CardUnit, from_tile: int) -> void:
	var to := tile_position(result.tile_index)
	fx.beam(tile_position(from_tile), to, Color(1.0, 0.85, 0.4), 0.35, 8.0)
	fx.burst(to, map.tile_size * 0.6, RankBadge.tier_color(result.merge_rank))
	var view := get_unit_view(result.unit_id)
	if view != null:
		view.play_merge_in()


func _on_enemy_spawned(enemy: CardEnemy) -> void:
	var view := EnemyView2D.new().setup(enemy)
	enemy_layer.add_child(view)
	view.sync(enemy, enemy_position(enemy), track_heading(enemy.progress))
	_enemy_views[enemy.enemy_id] = view


func _on_enemy_gone(enemy: CardEnemy, _killer: CardUnit, killed: bool) -> void:
	var view := get_enemy_view(enemy.enemy_id)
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
	fx.burst(map.goal_point.position, 50.0, Color(0.9, 0.2, 0.25))
	hud.show_toast("The gate lost a heart!")


func _on_unit_attacked(unit: CardUnit, target: CardEnemy, _damage: float, crit: bool) -> void:
	_last_target[unit.unit_id] = target.enemy_id
	var view := get_unit_view(unit.unit_id)
	var enemy_view := get_enemy_view(target.enemy_id)
	if view == null or enemy_view == null:
		return
	var look := UnitLook.for_card(unit.card_id)
	var kind := str(look.get("attack", "bolt"))
	var colour := UnitLook.color(look, 3)
	var from := view.position
	var to := enemy_view.position
	view.play_attack(to)
	Sfx.unit_attack(unit.card_id, kind)
	Sfx.enemy_hit(crit)
	if BEAMS.has(kind):
		fx.beam(from, to, colour, 0.18, 9.0 if crit else 6.0)
	else:
		fx.projectile(from, to, colour, 60.0 if LOBBED.has(kind) else 0.0, 9.0 if crit else 7.0)
	if crit:
		fx.float_text(to + Vector2(0, -40), "Crit!", Color(1.0, 0.85, 0.3))


## Enemy attacks are animation only (the gate still loses a heart when an
## enemy reaches it), so these just show the swing, spit or slam.
func _on_enemy_attacked(enemy: CardEnemy, style: String) -> void:
	var view := get_enemy_view(enemy.enemy_id)
	if view == null:
		return
	view.play_attack(style)
	var gate := map.goal_point.position
	var ahead := view.position + (gate - view.position).limit_length(26.0)
	match style:
		CardEnemy.ATTACK_RANGED:
			fx.projectile(view.position + Vector2(0, -view.figure_height() * 0.5), gate, Color(0.6, 0.95, 0.25), 70.0, 6.0)
			fx.pool(gate + Vector2(0, -10), 26.0, Color(0.45, 0.9, 0.2, 0.45), 1.2)
		CardEnemy.ATTACK_SLAM:
			fx.burst(ahead, 48.0, Color(0.75, 0.5, 0.25))
			fx.shake(camera, 4.0)
			Sfx.play(&"splash")
		CardEnemy.ATTACK_MELEE:
			fx.burst(ahead, 14.0, Color(1.0, 0.85, 0.5))


func _on_enemy_pulsed(enemy: CardEnemy, buffed: Array[CardEnemy]) -> void:
	var view := get_enemy_view(enemy.enemy_id)
	if view == null:
		return
	view.play_attack(CardEnemy.ATTACK_PULSE)
	var px_per_tile := map.get_path_length() / battle.track_length
	fx.burst(view.position + Vector2(0, -view.figure_height() * 0.4), enemy.pulse_radius * px_per_tile, Color(0.7, 0.45, 1.0, 0.8))
	if not buffed.is_empty():
		fx.float_text(view.position + Vector2(0, -view.figure_height() - 30.0), "Haste!", Color(0.85, 0.65, 1.0))


func _on_attack_dodged(unit: CardUnit, target: CardEnemy) -> void:
	var view := get_unit_view(unit.unit_id)
	var enemy_view := get_enemy_view(target.enemy_id)
	if view == null or enemy_view == null:
		return
	var miss_at := enemy_view.position + Vector2(22, -18)
	view.play_attack(miss_at)
	fx.projectile(view.position, miss_at, Color(0.85, 0.85, 0.85), 0.0, 5.0)
	fx.float_text(enemy_view.position + Vector2(0, -enemy_view.figure_height() - 24.0), "Miss", Color(0.85, 0.85, 0.9))


func _on_ability_fired(unit: CardUnit, ability_name: String, _detail: String) -> void:
	var colour := MenuTheme.faction_color(str(unit.card.get("faction", ""))).lightened(0.3)
	_pulse_tile(unit.tile_index, colour)
	# One caption per unit every 2 s, so fast casters don't stack their names.
	if battle.time - float(_ability_text_at.get(unit.unit_id, -100.0)) >= 2.0:
		_ability_text_at[unit.unit_id] = battle.time
		fx.float_text(tile_position(unit.tile_index) + Vector2(0, -62), ability_name, Color(1.0, 0.95, 0.8))


func _on_hazard_detonated(hazard: Dictionary) -> void:
	var radius := float(hazard["radius"]) * map.get_path_length() / battle.track_length
	fx.burst(track_position(float(hazard["center"])), maxf(radius, 24.0), Color(1.0, 0.45, 0.15))
	Sfx.play(&"splash")


func _on_wave_started(wave: int, is_boss: bool) -> void:
	Sfx.rift_pulse()
	if is_boss:
		var boss_name := str(waves.boss_for_wave(wave).get("name", "Boss"))
		hud.show_toast("Wave %d: %s approaches!" % [wave, boss_name])
	else:
		hud.show_toast("Wave %d" % wave)


func _on_tiles_stunned(tiles: PackedInt32Array, _boss: CardEnemy) -> void:
	for tile in tiles:
		_pulse_tile(tile, Color(1.0, 0.6, 0.15))
		fx.float_text(tile_position(tile) + Vector2(0, -40), "Stunned", Color(1.0, 0.7, 0.3))


func _on_boss_healed(boss: CardEnemy, amount: float) -> void:
	var view := get_enemy_view(boss.enemy_id)
	if view != null:
		fx.float_text(view.position + Vector2(0, -60), "+%d" % roundi(amount), Color(0.4, 1.0, 0.5))


func _pulse_tile(tile: int, colour: Color) -> void:
	if tile >= 0:
		fx.burst(tile_position(tile), map.tile_size * 0.55, colour)


# --- End of battle -------------------------------------------------------------

func _end(victory: bool) -> void:
	if _ended:
		return
	_ended = true
	set_paused(false)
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
	var scene := (load(SCENE_PATH) as PackedScene).instantiate() as CardArena2D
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
