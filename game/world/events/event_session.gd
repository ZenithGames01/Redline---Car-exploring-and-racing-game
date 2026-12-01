extends Node3D

signal updated
signal finished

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
	_gates = Node3D.new()
	add_child(_gates)


func active() -> bool:
	return stage != Stage.FREE


func begin(index: int) -> bool:
	if index < 0 or index >= courses.size():
		return false
	current = courses[index]
	_reset_run()
	return true


func retry() -> void:
	if current != null:
		_reset_run()


func leave() -> void:
	stage = Stage.FREE
	current = null
	_clear_props()
	drive.set_event_traffic(true)
	updated.emit()


func _reset_run() -> void:
	stage = Stage.COUNTDOWN
	countdown = COUNTDOWN_SECONDS
	elapsed = 0
	next_gate = 0
	wrong_way = false
	_wrong_ticks = 0
	new_best = false
	result_saved = true
	_recording = []
	_clear_props()
	_place_gates()
	if current.has_rival:
		rival = RUNNER.new()
		add_child(rival)
		rival.configure(current, GarageState.catalog)
	else:
		var poses := records.replay(current.id, car_id)
		if not poses.is_empty():
			ghost = REPLAY.new()
			add_child(ghost)
			ghost.configure(car_id, poses, GarageState.catalog)
		_recording.append(EventRecords.encode_frame(current.start_pose))
	drive.set_event_traffic(false)
	drive.car.reset_at(current.start_pose)
	drive.camera.snap()
	drive.stop_feedback()
	_last_position = current.start_pose.origin
	updated.emit()


func tick(delta: float) -> void:
	if stage == Stage.COUNTDOWN:
		var controls := drive.car.controls
		controls.throttle = 0.0
		controls.brake = 1.0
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
	if rival != null:
		rival.advance(delta)
	else:
		_record_trial()
	var car_position := drive.car.position
	if current.crosses(next_gate, _last_position, car_position):
		_columns[next_gate].hide()
		next_gate += 1
		if next_gate == current.gates.size():
			_finish()
			return
		_style_gate(_columns[next_gate], _active_color)
	_update_direction(delta)
	_last_position = car_position


func _record_trial() -> void:
	if ghost != null:
		ghost.seek(elapsed)
	var frame := floori(elapsed / EventRecords.SAMPLE_INTERVAL)
	if frame < EventRecords.SAMPLE_LIMIT and frame >= _recording.size():
		_recording.append(EventRecords.encode_frame(drive.car.global_transform))


func _update_direction(delta: float) -> void:
	var goal := current.route.points[current.gates[next_gate]]
	var from_car := (goal - drive.car.position).slide(Vector3.UP).normalized()
	var velocity := drive.car.linear_velocity.slide(Vector3.UP)
	if velocity.length() > 3.0 and from_car.dot(velocity.normalized()) < -0.6:
		_wrong_ticks += delta
	else:
		_wrong_ticks = maxf(0, _wrong_ticks - delta * 3.0)
	wrong_way = _wrong_ticks > 0.65


func _finish() -> void:
	stage = Stage.RESULT
	var max_ghost_time := EventRecords.SAMPLE_INTERVAL * (EventRecords.SAMPLE_LIMIT - 1)
	var replay: Array = _recording if elapsed <= max_ghost_time else []
	new_best = records.register(current.id, car_id, elapsed, replay)
	if new_best:
		result_saved = records.save_to() == OK
	print_verbose("REDLINE event finished: " + current.id)
	updated.emit()
	finished.emit()


func _place_gates() -> void:
	for index in range(current.gates.size()):
		var point := current.gates[index]
		var center := current.route.points[point]
		var axis := current.route.right_at(point)
		var gate := Node3D.new()
		_gates.add_child(gate)
		_columns.append(gate)
		var extent := CoastRoute.ROAD_HALF - 0.3
		for side in [-1, 1]:
			_column(gate, center + axis * side * extent + Vector3.UP * 1.35, Vector3(0.2, 2.7, 0.2))
			_column(gate, center + axis * side * extent + Vector3.UP * 2.74, Vector3(0.55, 0.25, 0.55))
		var line := _column(gate, center + Vector3.UP * 0.035, Vector3(extent * 2, 0.02, 0.17))
		line.basis = Basis.looking_at(current.route.forward_at(point))
		_style_gate(gate, _active_color if index == 0 else _next_color)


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
