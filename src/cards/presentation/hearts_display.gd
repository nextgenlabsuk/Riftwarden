class_name HeartsDisplay
extends Control
## Draws the gate's lives as hearts (drawn shapes, so no font glyphs needed).

var lives: int = 3:
	set(value):
		lives = value
		queue_redraw()
var max_lives: int = 3


func _init() -> void:
	name = "Hearts"
	custom_minimum_size = Vector2(150, 44)


func _draw() -> void:
	for i in max_lives:
		var center := Vector2(22 + i * 48, 22)
		_heart(center, 17.0, Color(1.0, 0.3, 0.38) if i < lives else Color(0.3, 0.26, 0.28))


func _heart(c: Vector2, r: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 48:
		var t := TAU * i / 48.0
		var x := 16.0 * pow(sin(t), 3)
		var y := 13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)
		points.append(c + Vector2(x, -y) * r / 16.0)
	draw_colored_polygon(points, color)
	draw_polyline(points + PackedVector2Array([points[0]]), color.darkened(0.45), 2.0, true)
