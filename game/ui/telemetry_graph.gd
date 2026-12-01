extends Control

const MAX_SAMPLES := 160
const SPEED_COLOR := Color("#ffb376")
const RPM_COLOR := Color("#8de5ec")

var _speed := PackedFloat32Array()
var _rpm := PackedFloat32Array()


func sample(kph: float, rpm: float) -> void:
	_speed.push_back(clampf(kph / 260.0, 0.0, 1.0))
	_rpm.push_back(clampf(rpm / RedlineCar.RPM_LIMIT, 0.0, 1.0))
	if _speed.size() > MAX_SAMPLES:
		_speed.remove_at(0)
		_rpm.remove_at(0)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#111824"))
	for row in range(1, 4):
		var y := size.y * row / 4.0
		draw_line(Vector2(0, y), Vector2(size.x, y), Color("#354456"))
	_plot(_speed, SPEED_COLOR)
	_plot(_rpm, RPM_COLOR)


func _plot(values: PackedFloat32Array, color: Color) -> void:
	if values.size() < 2:
		return
	var points := PackedVector2Array()
	for index in range(values.size()):
		var x := size.x * index / (MAX_SAMPLES - 1)
		points.push_back(Vector2(x, size.y * (1.0 - values[index])))
	draw_polyline(points, color, 1.75, true)
