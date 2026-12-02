extends Node3D

signal updated
signal finished
signal story_returned
signal story_left

enum Stage { FREE, COUNTDOWN, RUN, RESULT }

const REPLAY := preload("res://world/events/best_ghost.gd")
const RUNNER := preload("res://world/events/rival_runner.gd")
const COUNTDOWN_SECONDS := 3.0

var drive: DrivingSession
var courses: Array[CoastEvent] = []
var records := EventRecords.new()
var current: CoastEvent
var stage := Stage.FREE
var countdown := 0.0
var elapsed := 0.0
var next_gate := 0
var lap := 1
var drift := DriftScore.new()
var precision := PrecisionRun.new()
var rival_pace := 1.0
var rival_name := "Quay Runner"
var story_heat: Dictionary = {}
var challenge: EventChallenge
var result_value := 0.0
var earned_credits := 0
var peak_brake := 22.0
var package_intact := 100.0
var gate_speed := 0.0
var brake_cap := INF
var turn_distance := INF
var wrong_way := false
var new_best := false
var result_saved := true
var rival: Node3D
var ghost: Node3D
var car_id := "ignition"

var _recording: Array = []
var _last_position := Vector3.ZERO
var _wrong_ticks := 0.0
var _gates: Node3D
var _columns: Array[Node3D] = []
var _turn_signs: Array[Label3D] = []
var _drift_distance := 0.0
var _active_color: StandardMaterial3D
var _next_color: StandardMaterial3D


func configure(session: DrivingSession, route: CoastRoute) -> void:
	drive = session
	for index in range(CoastEvent.COURSES.size()):
		courses.append(CoastEvent.new(route, index))
	records.load_from()
	car_id = GarageState.selected_car
	_active_color = _marker_material(Color("#68f3df"), 1.2)
	_next_color = _marker_material(Color("#95a8b8"), 0.25)
	Preferences.changed.connect(_apply_palette)
	_apply_palette()
	_gates = Node3D.new()
	add_child(_gates)


func active() -> bool:
	return stage != Stage.FREE


func _apply_palette() -> void:
	var palette := Preferences.marker_colors()
	_active_color.albedo_color = palette[0]
	_active_color.emission = palette[0]
	_next_color.albedo_color = palette[1]
	_next_color.emission = palette[1]
	for signpost in _turn_signs:
		signpost.modulate = palette[0]


func best_for(course: CoastEvent) -> float:
	if course.is_drift or not course.metric.is_empty():
		return float(records.best_score(course.id, car_id))
	return records.best(course.id, car_id)


func begin(index: int) -> bool:
	if index < 0 or index >= courses.size():
		return false
	return begin_course(courses[index].id)


func begin_course(course_id: String) -> bool:
	var course := find_course(course_id)
	if course == null:
		return false
	challenge = null
	story_heat = {}
	current = course
	_reset_run()
	return true


func find_course(course_id: String) -> CoastEvent:
	for course in courses:
		if course.id == course_id:
			return course
	return null


func begin_story(heat: Dictionary) -> bool:
	var course := find_course(heat.get("course", ""))
	if course == null:
		return false
	challenge = null
	current = course
	story_heat = heat
	_reset_run()
	return true


func begin_challenge(run: EventChallenge) -> bool:
	if not begin_course(run.legs[0]):
		return false
	challenge = run
	updated.emit()
	return true


func advance_challenge() -> void:
	if stage != Stage.RESULT or challenge == null or not challenge.has_next():
		return
	challenge.leg += 1
	current = find_course(challenge.legs[challenge.leg])
	_reset_run()


func retry() -> void:
	if current == null:
		return
	if challenge != null and stage == Stage.RESULT:
		var run := EventChallenge.rush() if challenge.legs.size() > 1 \
			else EventChallenge.daily(int(challenge.id.trim_prefix("daily_")))
		begin_challenge(run)
	else:
		_reset_run()


func leave() -> void:
	var was_story := not story_heat.is_empty()
	var completed_story := stage == Stage.RESULT and was_story
	stage = Stage.FREE
	current = null
	challenge = null
	story_heat = {}
	_clear_props()
	drive.car.draft_factor = 0.0
	drive.set_event_traffic(true)
	drive.set_story_fog(false)
	updated.emit()
	if was_story:
		story_left.emit()
	if completed_story:
		story_returned.emit()


func _reset_run() -> void:
	stage = Stage.COUNTDOWN
	countdown = COUNTDOWN_SECONDS
	elapsed = 0
	next_gate = 0
	lap = 1
	drift = DriftScore.new()
	precision = PrecisionRun.new()
	_drift_distance = 0.0
	result_value = 0.0
	peak_brake = 22.0
	package_intact = 100.0
	gate_speed = 0.0
	brake_cap = story_heat.get("brake_cap", INF)
	turn_distance = INF
	earned_credits = 0
	drive.car.draft_factor = 0.0
	wrong_way = false
	_wrong_ticks = 0
	new_best = false
	result_saved = true
	_recording = []
	_clear_props()
	_place_gates()
	if current.metric == "parking":
		_place_bay()
	var target: float = story_heat.get("rival_seconds", current.rival_seconds)
	rival_name = story_heat.get("rival", "Quay Runner")
	if target > 0.0:
		rival = RUNNER.new()
		add_child(rival)
		var opponent: String = story_heat.get("rival_car", "finch")
		var lead: float = story_heat.get("lead", 0.0)
		var pace := rival_pace if story_heat.is_empty() else 1.0
		rival.configure(current, GarageState.catalog, target, pace, opponent, lead)
	elif not current.is_drift and current.metric.is_empty():
		var poses := records.replay(current.id, car_id)
		if not poses.is_empty():
			ghost = REPLAY.new()
			add_child(ghost)
			ghost.configure(car_id, poses, GarageState.catalog)
		_recording.append(EventRecords.encode_frame(current.start_pose))
	drive.set_event_traffic(false)
	var conditions: int = 3 if story_heat.get("fog", false) else current.weather
	drive.set_event_weather(story_heat.get("weather", conditions))
	var launch := current.start_pose
	if current.has_rival and target <= 0.0:
		launch.origin -= current.right_at(current.start) * 2.05
	if float(story_heat.get("lead", 0.0)) < 0.0:
		launch.origin += current.forward_at(current.start) * 14.0
	drive.car.reset_at(launch)
	drive.camera.snap()
	drive.stop_feedback()
	_last_position = launch.origin
	_update_turn_signs()
	updated.emit()


func tick(delta: float) -> void:
	if stage == Stage.COUNTDOWN:
		var controls := drive.car.controls
		controls.throttle = 0.0
		controls.brake = 1.0
		controls.handbrake = 0.0
		controls.steer = 0.0
		controls.reverse = false
		controls.shift = 0
		controls.clutch = 0.0
		countdown = maxf(countdown - delta, 0)
		_last_position = drive.car.position
		if is_zero_approx(countdown):
			stage = Stage.RUN
			updated.emit()
	elif stage == Stage.RUN:
		_advance_run(delta)


func _advance_run(delta: float) -> void:
	elapsed += delta
	var car_position := drive.car.position
	if next_gate == current.gates.size():
		if precision.park(delta, current.parking_pose(), drive.car.global_transform,
				drive.car.linear_velocity.length()):
			_finish()
		return
	peak_brake = maxf(peak_brake, drive.car.brake_temperature)
	if current.metric == "cargo":
		_update_cargo(delta)
	elif current.metric == "economy":
		var car := drive.car
		var paved := 0
		for wheel in car.wheels:
			if wheel.touching and wheel.surface == "asphalt":
				paved += 1
		precision.sample_eco(delta, car.controls.throttle, car.rpm / car.rpm_limit,
			car.linear_velocity.length(), paved >= 3)
	var segment := current.nearest_segment(next_gate, car_position)
	turn_distance = INF
	for turn in current.turns:
		if turn >= segment and turn < current.gates[next_gate]:
			turn_distance = current.distances[turn] - current.distances[segment]
			break
	if rival != null:
		rival.advance(delta, car_position)
		if story_heat.has("lead"):
			_update_draft(car_position)
	elif current.is_drift:
		_score_drift(delta, car_position, segment)
	elif current.metric.is_empty():
		_record_trial()
	if current.crosses(next_gate, _last_position, car_position):
		gate_speed = drive.car.linear_velocity.slide(Vector3.UP).length() * 3.6
		_columns[next_gate].hide()
		next_gate += 1
		if next_gate == current.gates.size():
			if current.metric == "parking":
				_style_gate(_columns[-1], _active_color)
				wrong_way = false
				return
			if lap == current.laps:
				_finish()
				return
			lap += 1
			next_gate = 0
			for gate in _columns:
				gate.show()
				_style_gate(gate, _next_color)
		_style_gate(_columns[next_gate], _active_color)
		_update_turn_signs()
		segment = current.nearest_segment(next_gate, car_position)
	_update_direction(delta, segment)
	_last_position = car_position



func _update_cargo(delta: float) -> void:
	var car := drive.car
	var speed := car.linear_velocity.length()
	var excess := maxf(0.0, speed - 19.5)
	var strain := delta * (excess * 0.67 + maxf(0.0, absf(car.angular_velocity.x) - 1.5))
	var impact := maxf(0.0, (car.body_impact - 3900.0) / 360.0)
	package_intact = maxf(0.0, package_intact - strain - impact)


func _score_drift(delta: float, at: Vector3, segment: int) -> void:
	var car := drive.car
	var start := current.points[segment]
	var end := current.points[segment + 1]
	var road := Geometry3D.get_closest_point_to_segment(at, start, end)
	var velocity := car.linear_velocity.slide(Vector3.UP)
	var direction := velocity.normalized()
	var heading := -car.global_basis.z.slide(Vector3.UP).normalized()
	var contacts := 0
	for wheel in car.wheels:
		contacts += int(wheel.touching)
	var road_offset := at - road
	var on_route := road_offset.slide(Vector3.UP).length() <= current.half_width \
		and absf(road_offset.y) < 2.0
	var forward := (end - start).slide(Vector3.UP).normalized()
	var moving_forward := forward.dot(direction) > 0.4 and heading.dot(direction) > 0.0
	var distance := current.distances[segment] + start.distance_to(road)
	var fresh := distance > _drift_distance
	if on_route and moving_forward:
		_drift_distance = maxf(distance, _drift_distance)
	drift.sample(delta, velocity.length(), rad_to_deg(heading.angle_to(direction)),
		on_route and contacts >= 3 and moving_forward and fresh)


func _record_trial() -> void:
	if ghost != null:
		ghost.seek(elapsed)
	var frame := floori(elapsed / EventRecords.SAMPLE_INTERVAL)
	if frame < EventRecords.SAMPLE_LIMIT and frame >= _recording.size():
		_recording.append(EventRecords.encode_frame(drive.car.global_transform))


func _update_direction(delta: float, segment: int) -> void:
	var forward := current.forward_at(segment).slide(Vector3.UP).normalized()
	var velocity := drive.car.linear_velocity.slide(Vector3.UP)
	if velocity.length() > 3.0 and forward.dot(velocity.normalized()) < -0.6:
		_wrong_ticks += delta
	else:
		_wrong_ticks = maxf(0, _wrong_ticks - delta * 3.0)
	wrong_way = _wrong_ticks > 0.65


func _finish() -> void:
	stage = Stage.RESULT
	drive.car.draft_factor = 0.0
	result_value = elapsed
	if current.is_drift:
		result_value = roundf(drift.score)
	elif current.metric == "speed":
		result_value = roundf(gate_speed)
	elif current.metric == "cargo":
		result_value = roundf(package_intact)
	elif current.metric == "parking":
		result_value = floorf(precision.parking_score)
	elif current.metric == "economy":
		result_value = floorf(precision.economy(elapsed))
	var max_ghost_time := EventRecords.SAMPLE_INTERVAL * (EventRecords.SAMPLE_LIMIT - 1)
	var replay: Array = _recording if elapsed <= max_ghost_time else []
	if story_heat.is_empty():
		if current.is_drift or not current.metric.is_empty():
			new_best = records.register_score(current.id, car_id, roundi(result_value))
		else:
			new_best = records.register(current.id, car_id, elapsed, replay)
		var medal := current.medal(result_value)
		if challenge != null:
			challenge.score(medal)
			if challenge.complete():
				earned_credits = CampaignState.earn_medal(challenge.id, challenge.reward_medal())
		else:
			earned_credits = CampaignState.earn_medal(current.id, medal)
	if new_best:
		result_saved = records.save_to() == OK
	print_verbose("REDLINE event finished: " + current.id)
	updated.emit()
	finished.emit()


func story_goal_met() -> bool:
	var target: float = story_heat.get("target", INF)
	if peak_brake > brake_cap:
		return false
	if current.is_drift or not current.metric.is_empty():
		return result_value >= target
	if story_heat.has("rival_margin"):
		return elapsed <= rival.finish_seconds + float(story_heat.rival_margin)
	if story_heat.has("lead"):
		return elapsed - rival.finish_seconds <= target
	return elapsed <= target


func _update_draft(car_position: Vector3) -> void:
	var gap := rival.position - car_position
	var forward: Vector3 = -drive.car.basis.z
	var ahead := forward.dot(gap)
	var side := absf(drive.car.basis.x.dot(gap))
	var gain := smoothstep(4.0, 7.0, ahead) * (1.0 - smoothstep(10.0, 20.0, ahead))
	drive.car.draft_factor = 0.22 * gain * (1.0 - smoothstep(1.8, 3.0, side))


func _place_gates() -> void:
	for index in range(current.gates.size()):
		var point := current.gates[index]
		var center := current.gate_center(index)
		var axis := current.right_at(point)
		var gate := Node3D.new()
		_gates.add_child(gate)
		_columns.append(gate)
		var extent := current.half_width - 0.1
		for side in [-1, 1]:
			_column(gate, center + axis * side * extent + Vector3.UP * 1.35, Vector3(0.2, 2.7, 0.2))
			_column(gate, center + axis * side * extent + Vector3.UP * 2.74, Vector3(0.55, 0.25, 0.55))
		var line := _column(gate, center + Vector3.UP * 0.035, Vector3(extent * 2, 0.02, 0.17))
		line.basis = Basis.looking_at(current.forward_at(point))
		_style_gate(gate, _active_color if index == 0 else _next_color)
	for turn in current.turns:
		var signpost := Label3D.new()
		signpost.text = "❯  ❯  ❯"
		signpost.font_size = 90
		signpost.pixel_size = 0.019
		signpost.modulate = _active_color.albedo_color
		signpost.no_depth_test = false
		signpost.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		signpost.position = current.points[turn] + current.forward_at(turn) * 10.0 + Vector3.UP * 2.1
		_gates.add_child(signpost)
		_turn_signs.append(signpost)


func _update_turn_signs() -> void:
	var first := current.start if next_gate == 0 else current.gates[next_gate - 1]
	for index in range(current.turns.size()):
		var turn := current.turns[index]
		_turn_signs[index].visible = turn >= first and turn < current.gates[next_gate]


func _place_bay() -> void:
	var bay := Node3D.new()
	_gates.add_child(bay)
	bay.transform = current.parking_pose()
	_columns.append(bay)
	var size := CoastEvent.PARKING_SIZE
	for side in [-1.0, 1.0]:
		_column(bay, Vector3(side * size.x * 0.5, 0.035, 0),
			Vector3(0.10, 0.02, size.y))
		_column(bay, Vector3(0, 0.035, side * size.y * 0.5),
			Vector3(size.x, 0.02, 0.10))
	_style_gate(bay, _next_color)


func _column(parent: Node3D, at: Vector3, dimensions: Vector3) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	item.mesh = mesh
	item.position = at
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(item)
	return item


func _style_gate(gate: Node3D, shade: StandardMaterial3D) -> void:
	for pole: MeshInstance3D in gate.get_children():
		pole.material_override = shade


func _clear_props() -> void:
	for gate in _columns:
		gate.queue_free()
	_columns.clear()
	for signpost in _turn_signs:
		signpost.queue_free()
	_turn_signs.clear()
	if rival != null:
		rival.queue_free()
		rival = null
	if ghost != null:
		ghost.queue_free()
		ghost = null


func _marker_material(tint: Color, power: float) -> StandardMaterial3D:
	var shade := StandardMaterial3D.new()
	shade.albedo_color = tint
	shade.emission_enabled = true
	shade.emission = tint
	shade.emission_energy_multiplier = power
	return shade
