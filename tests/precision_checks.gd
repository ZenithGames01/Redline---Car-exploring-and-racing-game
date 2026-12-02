extends "event_checks.gd"


func _run() -> void:
	var prefs := root.get_node("Preferences")
	prefs.change("world_style", int("--low-poly" in OS.get_cmdline_user_args()))
	change_scene_to_file("res://world/coast/cinder_coast.tscn")
	await scene_changed
	_coast = current_scene
	_race = _coast.events
	_panel = _coast.get_node("Hud")._events
	await _slalom()
	await _park()
	await _eco()
	print("Precision checks finished with %d failure(s)" % _failures)
	quit(int(_failures > 0))


func _launch(course_id: String) -> CoastEvent:
	_panel.show_events()
	var course: CoastEvent = _race.find_course(course_id)
	_panel._launch_buttons[_race.courses.find(course)].pressed.emit()
	while _race.stage == _race.Stage.COUNTDOWN:
		await physics_frame
	return course


func _slalom() -> void:
	var course := await _launch("harbor_slalom")
	var first := course.points[course.gates[0]]
	var direction := course.forward_at(course.gates[0])
	_check("A centerline crossing misses the alternating slalom gate",
		not course.crosses(0, first - direction, first + direction))
	for frame in range(120 * 45):
		var gate: int = _race.next_gate
		var index := course.gates[gate]
		var goal := course.gate_center(gate) + course.forward_at(index) * 3.6
		_point_at(goal, 10.5)
		await physics_frame
		if _race.stage == _race.Stage.RESULT:
			break
	_release()
	await _wait_frames(6)
	_check("Slalom finishes all eight gates with a medal",
		_race.stage == _race.Stage.RESULT and _race.next_gate == 8
		and course.medal(_race.result_value) != "Finished")
	print("Slalom finished in %.2f seconds" % _race.elapsed)
	_leave()


func _park() -> void:
	var course := await _launch("dock_parking")
	var bay := course.parking_pose()
	var car: RedlineCar = _coast.car
	var reverse := Transform3D(bay.basis.rotated(Vector3.UP, PI), bay.origin + Vector3.UP * 0.6)
	_check("A backwards car cannot start the parking hold",
		not _race.precision.park(PrecisionRun.PARKING_HOLD, bay, reverse, 0.0))
	var center := bay.origin + Vector3.UP * 0.58
	for frame in range(120 * 32):
		var distance := (center - car.position).dot(-bay.basis.z)
		var speed := clampf(distance * 0.49, 0.0, 7.0)
		var goal := center - bay.basis.z * maxf(2.0, 6.0 - distance)
		_point_at(goal, speed)
		if distance <= 0.25:
			Input.action_release("accelerate")
			Input.action_press("brake")
		await physics_frame
		if _race.stage == _race.Stage.RESULT:
			break
	_release()
	await _wait_frames(6)
	_check("Parking waits for a 1.5-second stop and records a score",
		_race.stage == _race.Stage.RESULT and _race.next_gate == 2
		and _race.precision.parking_hold >= PrecisionRun.PARKING_HOLD
		and _race.result_value >= 72.0 and _panel._result_time.text.ends_with("/ 100"))
	if _race.stage != _race.Stage.RESULT:
		print("Parking finished at ", car.position, " instead of ", center,
			" speed ", car.speed, " progress ", _race.next_gate)
	print("Parking score %.0f / 100" % _race.result_value)
	_leave()


func _eco() -> void:
	var course := await _launch("salt_economy")
	var light := PrecisionRun.new()
	var wasteful := PrecisionRun.new()
	for frame in range(120):
		light.sample_eco(1.0 / 120.0, 0.24, 0.44, 15.1, true)
		wasteful.sample_eco(1.0 / 120.0, 0.95, 0.93, 29.0, false)
	_check("Heavy inputs, speeding, off-road driving and time overruns lower the eco score",
		wasteful.energy > light.energy and wasteful.economy(70.0) < light.economy(40.0))
	var point := course.start
	for frame in range(120 * 76):
		point = _nearest_forward(course, point)
		var look := mini(point + 3, course.points.size() - 1)
		_point_at(course.points[look], 15.5)
		Input.action_press("accelerate", minf(Input.get_action_strength("accelerate"), 0.44))
		await physics_frame
		if _race.stage == _race.Stage.RESULT:
			break
	_release()
	await _wait_frames(6)
	_check("Eco run finishes on tarmac below the speed limit with a saved medal score",
		_race.stage == _race.Stage.RESULT and _race.precision.off_road < 0.45
		and _race.result_value >= 75.0 and _race.records.best_score(course.id, "ignition") > 0)
	_check("Eco results explain the three scoring penalties",
		_panel._result_details.text.contains("Points lost"))
	print("Eco score %.0f / 100 at %.1f s" % [_race.result_value, _race.elapsed])
	_leave()


func _release() -> void:
	for action in ["accelerate", "brake", "steer_left", "steer_right"]:
		Input.action_release(action)


func _leave() -> void:
	if _panel._result.visible:
		_panel.dismiss_result()
	else:
		_race.leave()
		paused = false
