extends TestCase
## Checks HUD layout, camera framing and tile picking at every reference
## resolution (expressed as the virtual canvas size each screen produces
## with the project's 1920x1080 "expand" stretch).

const VIRTUAL_SIZES: Dictionary = {
	"desktop 16:9": Vector2i(1920, 1080),
	"phone 20:9": Vector2i(2400, 1080),
	"iPhone 19.5:9": Vector2i(2341, 1080),
	"ultrawide 21:9": Vector2i(2520, 1080),
	"tablet 4:3": Vector2i(1920, 1440),
	"tablet 16:10": Vector2i(1920, 1200),
}
## Minimum on-screen size of one tile's tap area, in virtual pixels.
const MIN_TILE_PIXELS: float = 72.0


func test_layout_at_reference_resolutions() -> void:
	for label: String in VIRTUAL_SIZES:
		var size: Vector2i = VIRTUAL_SIZES[label]
		var harness := BattleHarness.new(self, size)
		await harness.settle(self)
		_check(harness.battle, label, Vector2(size))
		harness.dispose()
		await wait_frames(1)


func _check(battle: BattleController, label: String, size: Vector2) -> void:
	var hud := battle.hud
	var free := hud.get_free_rect()
	var screen := Rect2(Vector2.ZERO, size)
	assert_true(screen.encloses(free), "%s: free rect %s inside screen" % [label, free])

	# HUD panels stay on screen and never overlap the free battlefield area.
	var panels: Array[Control] = [hud.status_panel, hud.info_panel, hud.energy_meter]
	for card: WardenCard in hud.cards.values():
		panels.append(card)
	for panel in panels:
		var rect := panel.get_global_rect()
		assert_true(screen.grow(0.5).encloses(rect), "%s: %s on screen (%s)" % [label, panel.name, rect])
		assert_false(rect.grow(-0.5).intersects(free), "%s: %s does not cover battlefield" % [label, panel.name])

	# Every corner of the gameplay bounds is inside the free rectangle.
	var bounds := battle.layout.gameplay_bounds
	for i in 8:
		var p := battle.camera_rig.world_to_screen(bounds.get_endpoint(i))
		assert_true(free.grow(1.0).has_point(p), "%s: bounds corner %d at %s inside %s" % [label, i, p, free])

	# Every tile can be picked, and is large enough to tap.
	var smallest := INF
	for cell in GridModel.all_cells():
		var centre := battle.cell_to_screen(cell)
		assert_eq(battle.screen_to_cell(centre), cell, "%s: tap %s" % [label, cell])
		var half := battle.geometry.pitch * 0.5
		var world := battle.geometry.cell_to_world(cell)
		world.y = battle.grid_view.surface_height()
		var left := battle.camera_rig.world_to_screen(world - Vector3(half, 0, 0))
		var right := battle.camera_rig.world_to_screen(world + Vector3(half, 0, 0))
		var back := battle.camera_rig.world_to_screen(world - Vector3(0, 0, half))
		var front := battle.camera_rig.world_to_screen(world + Vector3(0, 0, half))
		smallest = minf(smallest, minf(left.distance_to(right), back.distance_to(front)))
	assert_true(smallest >= MIN_TILE_PIXELS, "%s: smallest tile tap area %.0f px" % [label, smallest])
	print("    %s: free rect %s, smallest tile %.0f px" % [label, free.size.round(), smallest])
