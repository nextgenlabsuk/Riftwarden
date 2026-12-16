class_name ApproachScenery
extends Node2D
## The painted Shattered Crossing above the track (Luke's battle mockup,
## cleaned by tools/build_battle_approach.py): a stone wall with towers, trees
## and a cobble path winding down to the top of the track. It sits on the
## track's frame and fills the space between the track and the top bar, so a
## tall screen shows scenery, not empty grass.
##
## Custom addition (presentation only): the enemies about to spawn walk down
## the path as preview figures, timed to their spawn, and fade out at the
## track as the real enemy comes out of the portal. Spawning, paths and
## timings in the battle are unchanged.

const TEXTURE_PATH := "res://assets/ui/battle/approach_crossing.jpg"
## Seconds of walk down the path before an enemy spawns.
const LEAD := 4.0
## Shortest gap between two preview figures, as a share of the path.
const SPACING := 0.14
const MAX_PREVIEWS := 6
## The painted path in image pixels from the picture's bottom-left corner
## (y up is negative), from the wall's gate down to the track.
const PATH: Array[Vector2] = [Vector2(352, -318), Vector2(358, -271), Vector2(372, -231), Vector2(430, -201),
	Vector2(490, -171), Vector2(470, -121), Vector2(420, -81), Vector2(381, -42), Vector2(367, 0)]
## Painted canopy colour, used above the picture on very tall screens.
const SKY_FILL := Color("2f5a33")

var texture: Texture2D
## World position of the picture's top-left corner.
var origin: Vector2 = Vector2.ZERO
## The picture's pixel size, and its world scale (set by place()).
var picture_size: Vector2 = Vector2(720, 987)
var picture_scale: float = 1.0

var _views: Array[EnemyView2D] = []
var _types: PackedStringArray = []
var _lengths: PackedFloat32Array = []
var _total: float = 0.0
var _fill: Color = SKY_FILL


func _init() -> void:
	name = "ApproachScenery"
	if ResourceLoader.exists(TEXTURE_PATH):
		texture = load(TEXTURE_PATH) as Texture2D
	if texture != null:
		picture_size = Vector2(texture.get_width(), texture.get_height())
		var image := texture.get_image()
		if image != null and not image.is_empty():
			if image.is_compressed():
				image.decompress()
			_fill = image.get_pixel(image.get_width() / 2, 0)
			_fill.a = 1.0
	_lengths.append(0.0)
	for i in range(1, PATH.size()):
		_total += PATH[i].distance_to(PATH[i - 1])
		_lengths.append(_total)


## Sits the picture on the track's frame: `frame_top` is the frame's outer top
## edge in world pixels, `centre_x` the track's centre, `width` the world
## width to stretch it to (wider than the frame, so phone edges never show
## the grass beside it).
func place(frame_top: float, centre_x: float, width: float = 720.0) -> void:
	picture_scale = width / picture_size.x
	var drawn := picture_size * picture_scale
	origin = Vector2(centre_x - drawn.x * 0.5, frame_top - drawn.y)
	queue_redraw()


func drawn_size() -> Vector2:
	return picture_size * picture_scale


## World position along the painted path, t in 0 (gate) .. 1 (track).
func path_point(t: float) -> Vector2:
	var d := clampf(t, 0.0, 1.0) * _total
	for i in range(1, PATH.size()):
		if d <= _lengths[i] or i == PATH.size() - 1:
			var span := maxf(_lengths[i] - _lengths[i - 1], 0.001)
			return _bottom_left() + PATH[i - 1].lerp(PATH[i], clampf((d - _lengths[i - 1]) / span, 0.0, 1.0)) * picture_scale
	return _bottom_left() + PATH[-1] * picture_scale


func _bottom_left() -> Vector2:
	return origin + Vector2(0, drawn_size().y)


func path_heading(t: float) -> Vector2:
	return (path_point(minf(t + 0.02, 1.0)) - path_point(maxf(t - 0.02, 0.0))).normalized()


## Upcoming enemies, soonest first: {"enemy", "eta", "kind", "hovers"}.
## Each walks the path over its last LEAD seconds; the next one to start
## waits at the gate. Figures never bunch closer than SPACING.
func set_upcoming(entries: Array[Dictionary]) -> void:
	var count := mini(entries.size(), MAX_PREVIEWS)
	var shown := 0
	var limit := 1.0
	for i in count:
		var entry := entries[i]
		var eta := float(entry["eta"])
		if limit < 0.0 or eta > LEAD + 8.0:
			break
		# Clamped at the gate: the next one to come waits there in view.
		var t := clampf(1.0 - eta / LEAD, 0.0, limit)
		limit = t - SPACING
		var view := _view(shown)
		var type_id := str(entry["enemy"])
		if _types[shown] != type_id:
			_types[shown] = type_id
			view.setup_preview(type_id, str(entry.get("kind", CardEnemy.KIND_NORMAL)), bool(entry.get("hovers", false)))
			view.position = path_point(t)
		view.visible = true
		view.walk_to(path_point(t), path_heading(t))
		# Fades out where the path meets the track.
		view.modulate.a = clampf((1.0 - t) / 0.1, 0.0, 1.0)
		shown += 1
	for i in range(shown, _views.size()):
		_views[i].visible = false


func preview_count() -> int:
	var n := 0
	for view in _views:
		if view.visible:
			n += 1
	return n


func _view(index: int) -> EnemyView2D:
	while _views.size() <= index:
		var view := EnemyView2D.new()
		view.visible = false
		add_child(view)
		_views.append(view)
		_types.append("")
	return _views[index]


func _draw() -> void:
	# Canopy colour above the picture, for screens taller than it.
	var drawn := drawn_size()
	draw_rect(Rect2(origin + Vector2(-600, -3000), Vector2(drawn.x + 1200, 3002)), _fill, true)
	if texture != null:
		draw_texture_rect(texture, Rect2(origin, drawn), false)
