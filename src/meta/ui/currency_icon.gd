class_name CurrencyIcon
extends MenuIcon
## A MenuIcon with a soft halo and a glint that passes over it now and then
## (currencies, trophies, lobby shortcuts). Still with reduce motion.

var still: bool = false
var _time: float = 0.0


func _init(icon_kind: String = "gold", icon_color: Color = Color.WHITE, size_px: float = 22.0, reduce_motion: bool = false) -> void:
	super(icon_kind, icon_color, size_px)
	still = reduce_motion
	# Desynchronise neighbouring icons.
	_time = float(hash(icon_kind) % 1000) / 250.0


func _process(delta: float) -> void:
	if still or not is_visible_in_tree():
		return
	_time += delta
	queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5
	draw_circle(c, r * 0.95, Color(color, 0.12 + (0.0 if still else 0.06 * sin(_time * 2.0))))
	super()
	if still:
		return
	# A star glint for 0.5 s every 4 s.
	var phase := fmod(_time, 4.0)
	if phase < 0.5:
		var k := sin(phase / 0.5 * PI)
		var at := c + Vector2(r * 0.35, -r * 0.4)
		var arm := r * 0.55 * k
		draw_line(at - Vector2(arm, 0), at + Vector2(arm, 0), Color(1, 1, 1, 0.9 * k), 1.5, true)
		draw_line(at - Vector2(0, arm), at + Vector2(0, arm), Color(1, 1, 1, 0.9 * k), 1.5, true)
