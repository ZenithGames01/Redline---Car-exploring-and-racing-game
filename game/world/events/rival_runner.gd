extends Node3D

const CAR := preload("res://driving/ignition_car.tscn")

var elapsed := 0.0
var finished := false
var finish_seconds := 0.0
var road_distance := 0.0
var _course: CoastEvent
var _index := 0
var _speed := 0.0
var _duration := 0.0
var _model: RedlineCar


func configure(course: CoastEvent, catalog: CarCatalog) -> void:
	_course = course
	_duration = 14.7
	_model = CAR.instantiate()
	_model.name = "QuayRunner"
	_model.freeze = true
	_model.collision_layer = 0
	_model.collision_mask = 0
	add_child(_model)
	if catalog.cars.has("finch"):
		_model.apply_build(catalog.stats_for("finch"))
	_restart()


func _restart() -> void:
	_index = _course.start
	road_distance = _course.route.distances[_index]
	_update_pose()


func advance(delta: float) -> void:
	elapsed += delta
	if not finished:
		var progress := minf(elapsed / _duration, 1.0)
		# A fixed synthetic pace with an accelerating start on the closed straight.
		var pace := pow(progress, 1.56)
		var next := _course.route.distances[_course.start] + _course.length_metres() * pace
		_speed = (next - road_distance) / delta
		road_distance = next
		if progress >= 1.0:
			finish_seconds = _duration
			finished = true
	else:
		_speed = move_toward(_speed, 0.0, delta * 28.0)
		road_distance += _speed * delta
	for tire in _model.wheels:
		tire.rolling_angle = fposmod(tire.rolling_angle + _speed / _model.tire_radius * delta, TAU)
	_update_pose()


func _update_pose() -> void:
	var road := _course.route
	while _index + 1 < road.points.size() - 1 and road.distances[_index + 1] < road_distance:
		_index += 1
	var next := _index + 1
	var weight := inverse_lerp(road.distances[_index], road.distances[next], road_distance)
	var at := road.points[_index].lerp(road.points[next], clampf(weight, 0.0, 1.0))
	var forward := road.forward_at(_index)
	position = at - road.right_at(_index) * 2.05 + Vector3.UP * 0.81
	basis = Basis.looking_at(forward)
