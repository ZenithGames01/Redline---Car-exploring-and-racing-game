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
var _lead := 0.0
var _lane := 2.05
var _mistake := 0.0
var _model: RedlineCar
var _sector_times := PackedFloat32Array()
var _lap_time := 0.0


func configure(course: CoastEvent, catalog: CarCatalog, target: float, pace: float,
				car_id: String, lead: float) -> void:
	_course = course
	_duration = target * pace
	finish_seconds = _duration
	_lead = maxf(0.0, lead)
	_mistake = clampf((pace - 0.85) * 2.0, 0.0, 0.6)
	_model = CAR.instantiate()
	_model.name = "RivalCar"
	_model.freeze = true
	_model.collision_layer = 0
	_model.collision_mask = 0
	add_child(_model)
	if catalog.cars.has(car_id):
		_model.apply_build(catalog.stats_for(car_id))
	_index = _course.start
	road_distance = _course.distances[_index] + _lead
	_plan_line()
	_update_pose()


func _plan_line() -> void:
	if _course.laps == 1 and _course.points[_course.gates[-1]].y < 12.0:
		return
	_sector_times.resize(_course.gates[-1] + 1)
	var speeds := PackedFloat32Array()
	speeds.resize(_sector_times.size())
	for index in range(_course.start, speeds.size()):
		var before := _course.forward_at(maxi(_course.start, index - 2))
		var after := _course.forward_at(mini(index + 2, speeds.size() - 1))
		var curve := before.angle_to(after)
		speeds[index] = lerpf(28.0, 7.8, smoothstep(0.025, 0.50, curve))
	for index in range(speeds.size() - 2, _course.start - 1, -1):
		var gap := _course.distances[index + 1] - _course.distances[index]
		speeds[index] = minf(speeds[index], sqrt(speeds[index + 1] ** 2 + 11.0 * gap))
	for index in range(_course.start + 1, speeds.size()):
		var gap := _course.distances[index] - _course.distances[index - 1]
		speeds[index] = minf(speeds[index], sqrt(speeds[index - 1] ** 2 + 7.0 * gap))
		_sector_times[index] = _sector_times[index - 1] + gap / speeds[index]
	_lap_time = _sector_times[-1]


func advance(delta: float, player_position: Vector3) -> void:
	elapsed += delta
	if not finished:
		var progress := minf(elapsed / _duration, 1.0)
		# Losing momentum at one apex lowers the intermediate pace and widens the line.
		var correction := sin(TAU * progress) * exp(-pow((progress - 0.33) / 0.09, 2))
		var travel := _distance_at(clampf(progress - correction * _mistake * 0.025, 0.0, 1.0))
		var next := _course.distances[_course.start] + travel + _lead * (1.0 - progress)
		_speed = maxf(0.0, (next - road_distance) / delta)
		road_distance = maxf(road_distance, next)
		if progress >= 1.0:
			finish_seconds = _duration
			finished = true
	else:
		_speed = move_toward(_speed, 0.0, delta * 28.0)
		road_distance += _speed * delta
	var ahead := -basis.z.dot(player_position - position)
	var alongside := basis.x.dot(player_position - position)
	var target_lane := 2.0 + _mistake if ahead > -2.0 and ahead < 12.0 and alongside < 1.9 else 1.25
	_lane = move_toward(_lane, target_lane, delta * 1.1)
	for tire in _model.wheels:
		tire.rolling_angle = fposmod(tire.rolling_angle + _speed / _model.tire_radius * delta, TAU)
	_update_pose()


func _distance_at(progress: float) -> float:
	if _sector_times.is_empty():
		return _course.length_metres() * pow(progress, 1.56)
	var lap_progress := progress * _course.laps
	var lap := mini(floori(lap_progress), _course.laps - 1)
	var time := (lap_progress - lap) * _lap_time
	var index := clampi(_sector_times.bsearch(time), _course.start + 1, _sector_times.size() - 1)
	var amount := inverse_lerp(_sector_times[index - 1], _sector_times[index], time)
	var metres := lerpf(_course.distances[index - 1], _course.distances[index], amount)
	return lap * _course.lap_metres() + metres - _course.distances[_course.start]


func _update_pose() -> void:
	var road := _course
	var at_distance := road_distance
	if road.laps > 1:
		at_distance = road.distances[road.start] + fposmod(road_distance - road.distances[road.start],
			road.lap_metres())
	if road.distances[_index] > at_distance:
		_index = road.start
	while _index + 1 < road.points.size() - 1 and road.distances[_index + 1] < at_distance:
		_index += 1
	var next := _index + 1
	var weight := clampf(inverse_lerp(road.distances[_index], road.distances[next], at_distance), 0, 1)
	var at := road.points[_index].lerp(road.points[next], weight)
	var forward := road.forward_at(_index).lerp(road.forward_at(next), weight).normalized()
	position = at - forward.cross(Vector3.UP).normalized() * _lane + Vector3.UP * 0.81
	basis = Basis.looking_at(forward)
