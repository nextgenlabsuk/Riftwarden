extends SceneTree
## Renders every basic-attack effect in a labelled grid over a few frames, so
## the timing and read of each one can be reviewed side by side.
## Usage: godot --path . --resolution 1900x1220 -s res://tests/visual/capture_attack_fx.gd -- --out=res://build/screenshots/attacks


const KINDS: PackedStringArray = [
	"wrench_toss", "cannon_volley", "puffball", "spore_seed", "steam_puff",
	"quill", "leaf_bolt", "ember", "star_dart", "rune_bolt",
	"golden_bolt", "void_orb", "sigil_bolt", "sound_ring", "sonic_wave",
	"lightning_arc", "sun_lance", "golden_laser", "pendulum_slash", "claw_swipe",
]
const COLOURS: Array[Color] = [
	Color(1.0, 0.8, 0.35), Color(1.0, 0.55, 0.18), Color(0.55, 0.95, 0.35), Color(0.55, 0.95, 0.35), Color(1.0, 0.55, 0.18),
	Color(0.75, 0.9, 0.4), Color(0.55, 1.0, 0.45), Color(1.0, 0.92, 0.55), Color(1.0, 0.88, 0.3), Color(0.8, 0.4, 1.0),
	Color(1.0, 0.82, 0.3), Color(0.65, 0.3, 1.0), Color(0.6, 0.7, 1.0), Color(0.95, 0.75, 0.4), Color(0.6, 0.7, 1.0),
	Color(0.5, 0.85, 1.0), Color(1.0, 0.82, 0.3), Color(1.0, 0.82, 0.3), Color(1.0, 0.8, 0.35), Color(0.9, 0.3, 0.3),
]
const COLS := 5
const CELL := Vector2(380, 300)


func _initialize() -> void:
	_capture.call_deferred()


func _capture() -> void:
	var out := "res://build/screenshots/attacks"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	var bg := ColorRect.new()
	bg.color = Color("#20262a")
	bg.size = Vector2(CELL.x * COLS, CELL.y * 4)
	root.add_child(bg)
	for i in KINDS.size():
		var cell_at := Vector2(CELL.x * (i % COLS), CELL.y * (i / COLS))
		var panel := ColorRect.new()
		panel.color = Color("#2b3236")
		panel.position = cell_at + Vector2(4, 4)
		panel.size = CELL - Vector2(8, 8)
		root.add_child(panel)
		var label := Label.new()
		label.text = KINDS[i]
		label.position = cell_at + Vector2(12, CELL.y - 30)
		label.add_theme_color_override("font_color", Color("#cfd8dc"))
		label.add_theme_font_size_override("font_size", 15)
		root.add_child(label)
		var host := ArenaFx2D.new()
		host.position = cell_at
		root.add_child(host)
		var from := Vector2(78, 190)
		var to := Vector2(300, 120)
		var unit_dot := Marker2D.new()
		unit_dot.position = from
		root.add_child(unit_dot)
		for dot in [cell_at + from, cell_at + to]:
			var circle := _Dot.new()
			circle.position = dot
			circle.colour = Color(1, 1, 1, 0.18) if dot == cell_at + from else Color(1, 0.5, 0.5, 0.28)
			root.add_child(circle)
		AttackFx2D.spawn(host, KINDS[i], from, to, COLOURS[i], false)
	# Frames between shots; run with --fixed-fps 60 so these are exact times.
	var shots := [3, 3, 3, 3, 6, 6]
	var frame := 0
	for s in shots.size():
		for i in shots[s]:
			await process_frame
		var image := root.get_texture().get_image()
		image.save_png(ProjectSettings.globalize_path("%s_%02d.png" % [out, frame]))
		print("Saved ", out, "_", frame)
		frame += 1
	quit()


class _Dot extends Node2D:
	var colour: Color = Color.WHITE

	func _draw() -> void:
		draw_circle(Vector2.ZERO, 10.0, colour)
