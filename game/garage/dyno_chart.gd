extends Control

const POWER_COLOR := Color("#ff876d")
const TORQUE_COLOR := Color("#8ae0e7")

var _stock: Dictionary
var _current: Dictionary


func show_curves(stock: Dictionary, current: Dictionary) -> void:
	_stock = stock
	_current = current
	queue_redraw()


func _draw() -> void:
	if _stock.is_empty() or _current.is_empty():
		return
	var area := Rect2(Vector2(0, 4), size - Vector2(0, 26))
	draw_rect(area, Color("#111821"))
	for row in range(5):
		var y := area.position.y + area.size.y * row / 4.0
		draw_line(Vector2(0, y), Vector2(area.end.x, y), Color("#364250"))
	var max_rpm := maxf(_stock["limit"], _current["limit"])
	var max_kw := maxf(_stock["kw"], _current["kw"]) * 1.08
	var max_nm := maxf(_stock["nm"], _current["nm"]) * 1.08
	_plot(_stock, "power", area, max_kw, max_rpm, POWER_COLOR.darkened(0.58), 1.0)
	_plot(_stock, "torque", area, max_nm, max_rpm, TORQUE_COLOR.darkened(0.58), 1.0)
	_plot(_current, "power", area, max_kw, max_rpm, POWER_COLOR, 2.5)
	_plot(_current, "torque", area, max_nm, max_rpm, TORQUE_COLOR, 2.5)
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(0, size.y - 4), "%d RPM" % RedlineCar.RPM_IDLE,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
	draw_string(font, Vector2(size.x - 85, size.y - 4), "%d RPM" % max_rpm,
		HORIZONTAL_ALIGNMENT_RIGHT, 85, 12)


func _plot(
	data: Dictionary, key: String, area: Rect2, peak: float, max_rpm: float, tint: Color, width: float
) -> void:
	var trace := PackedVector2Array()
	var values: PackedFloat32Array = data[key]
	var redline: float = data["limit"]
	var x_range := (redline - RedlineCar.RPM_IDLE) / (max_rpm - RedlineCar.RPM_IDLE)
	for index in range(values.size()):
		var x := area.size.x * x_range * index / (values.size() - 1)
		var y := area.end.y - area.size.y * values[index] / peak
		trace.append(Vector2(x, y))
	draw_polyline(trace, tint, width, true)
