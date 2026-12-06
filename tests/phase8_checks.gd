extends "event_checks.gd"

var _story: Control
var _state: Node


func _run() -> void:
	var save := FileAccess.open("user://campaign.json", FileAccess.WRITE)
	save.store_string(JSON.stringify({"version": 1, "step": 14, "name": "Mika", "credits": 1700,
		"support": "notes", "notes": {"dry_dock": true, "third_marker": true}}))
	save.close()
	_state = root.get_node("CampaignState")
	_state.load_from()
	change_scene_to_file("res://scenes/foundation.tscn")
	await scene_changed
	current_scene.get_node("Card/Story").pressed.emit()
	await scene_changed
	_coast = current_scene
	_race = _coast.events
	var hud := _coast.get_node("Hud")
	_panel = hud._events
	_story = hud._campaign
	await _wait_frames(12)
	_check("A completed v0.1.0 save opens Act 3 with the original lap notes and credits",
		_story.menu_open and _story._title.text == "Numbers on Paper"
		and _state.profile.notes.size() == 2 and _state.profile.credits == 1700)
	_story.close()
	await _check_roads()
	_check_loop_apron()
	await _drive_inland()
	_story.open()
	if not await _campaign():
		quit(1)
		return
	print("Phase 8 checks finished with %d failure(s)" % _failures)
	quit(int(_failures > 0))


func _check_roads() -> void:
	await _wait_frames(8)
	var route: CoastRoute = _coast.route
	var space := _coast.get_world_3d().direct_space_state
	var misses := 0
	var from := route.legacy_end
	for index in range(from, route.points.size() - 1, 2):
		var a := route.points[index]
		var b := route.points[index + 1]
		var point := a.lerp(b, 0.37)
		var expected := "gravel" if index >= route.index_at_z(CoastRoute.PINES) \
			and index < route.index_at_z(CoastRoute.HIGHWAY) else "asphalt"
		for side in [-4.0, 0.0, 4.0]:
			var test := point + route.right_at(index) * float(side)
			var ray := PhysicsRayQueryParameters3D.create(test + Vector3.UP * 1.3,
				test - Vector3.UP * 0.35, 1)
			var hit := space.intersect_ray(ray)
			if hit.is_empty() or hit.collider.get_meta("surface", "") != expected:
				misses += 1
				if misses < 8:
					print("Unexpected road support at ", test, " expected ", expected, " got ", hit)
	_check("Expanded roads have continuous asphalt and gravel collision", misses == 0)


func _check_loop_apron() -> void:
	var space := _coast.get_world_3d().direct_space_state
	var a := CoastRoute.LOOP_SOUTHWEST
	var b := CoastRoute.LOOP_NORTHEAST
	var y := CoastRoute.LOOP_HEIGHT
	var asphalt := true
	for corner in [a, b, Vector2(a.x, b.y), Vector2(b.x, a.y)]:
		for offset in [Vector2.ZERO, Vector2(6.8, 6.8), Vector2(-6.8, -6.8)]:
			var at := Vector3(corner.x + offset.x, y, corner.y + offset.y)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
				at + Vector3.UP, at - Vector3.UP, 1))
			asphalt = asphalt and not hit.is_empty() and hit.collider.get_meta("surface", "") == "asphalt"
	var entry := space.intersect_ray(PhysicsRayQueryParameters3D.create(
		Vector3(a.x, y + 0.58, a.y + 25), Vector3(a.x, y + 0.58, a.y + 8), 1))
	var edge := space.intersect_ray(PhysicsRayQueryParameters3D.create(
		Vector3(b.x + 20, y + 0.58, (a.y + b.y) / 2),
		Vector3(b.x + 30, y + 0.58, (a.y + b.y) / 2), 1))
	_check("All four highway corners are paved and the apron rail leaves the entry open",
		asphalt and entry.is_empty() and not edge.is_empty())


func _drive_inland() -> void:
	var route: CoastRoute = _coast.route
	var car: RedlineCar = _coast.car
	var point := route.index_at_z(-1374.0)
	car.reset_at(Transform3D(Basis.looking_at(route.forward_at(point)),
		route.points[point] + Vector3.UP * 0.83))
	await _wait_frames(55)
	for tick in range(120 * 180):
		var next := point
		for candidate in range(point + 1, mini(route.points.size(), point + 14)):
			if car.position.distance_squared_to(route.points[candidate]) \
					< car.position.distance_squared_to(route.points[next]):
				next = candidate
		point = next
		var look := mini(point + 3, route.points.size() - 1)
		_point_at(route.points[look], 16.7)
		await physics_frame
		if _coast.progress.discovered.has("highway"):
			break
	for action in ["accelerate", "brake", "steer_left", "steer_right"]:
		Input.action_release(action)
	var explored: CoastProgress = _coast.progress
	var connected := explored.discovered.has_all(["flats", "windsock", "pine", "relay", "highway"])
	_check("Drive reaches the highway from the summit and discovers all five inland sites",
		connected and car.position.z < -3275.0)
	if not connected:
		print("Inland drive ended at ", car.position, " discoveries ", explored.discovered)
	var at: Vector3 = car.position
	_check("The discovered Salt Flats Workshop supports fast travel", _coast.travel_to(5))
	await _wait_frames(125)
	var saved := CoastProgress.new()
	saved.load_from()
	_check("New regions persist on the map and fast travel moves the car",
		saved.discovered.has("flats") and at.distance_to(car.position) > 250.0)


func _play_flats() -> bool:
	_choose(0)
	if not await _heat(10, 43, 16):
		return false
	_choose(1)
	if not await _heat(10, 43, 18):
		return false
	if not await _heat(11, 48, 19):
		return false
	return true


func _campaign() -> bool:
	if not await _play_flats():
		return false
	await _find_recording()
	_choose(1)
	if not await _heat(12, 16, 22):
		return false
	if not await _heat(13, 16.2, 23):
		return false
	return await _play_finale()


func _play_finale() -> bool:
	_choose(1)
	if not await _heat(14, 27, 25):
		return false
	if not await _heat(14, 27, 26):
		return false
	_choose(0)
	_check("The cooperative choice changes the closing radio line",
		_story._line.text.contains("six sets of headlights"))
	if not await _heat(10, 24, 28):
		return false
	_check("The cooperative ending unlocks the completed campaign ledger",
		_story._title.text == "Cinder Coast campaign complete"
		and _story._line.text.contains("crews have a workshop"))
	var saved: Node = _state.get_script().new()
	root.add_child(saved)
	_check("Campaign save retains both old and new support choices and the finale",
		saved.profile.step == 28 and saved.profile.choices.ending == "cooperative"
		and saved.profile.support == "notes" and saved.profile.notes.has("forged_address"))
	saved.queue_free()
	return await _test_restoration()


func _choose(index: int) -> void:
	while _story._primary.text == "Next":
		_story._primary.pressed.emit()
	_story._buttons.get_child(index).pressed.emit()


func _heat(index: int, speed: float, next_step: int) -> bool:
	while _story._primary.text == "Next":
		_story._primary.pressed.emit()
	_story._primary.pressed.emit()
	await _wait_frames(8)
	var mission: String = _state.current().title
	await _drive_event(index, speed)
	var passed: bool = _race.stage == _race.Stage.RESULT and _state.profile.step == next_step
	_check("%s clears with %s" % [mission, _race.current.metric_text(_race.result_value)], passed)
	if not passed:
		return false
	_panel._return.pressed.emit()
	await _wait_frames(8)
	return true


func _find_recording() -> void:
	_story._primary.pressed.emit()
	var pose := Transform3D(Basis.IDENTITY, _story._note_location + Vector3.UP * 0.85)
	_coast.car.reset_at(pose)
	await _wait_frames(14)
	_check("The woodland shelter opens Dex’s recording", _story._collecting and _story.menu_open)
	_story._primary.pressed.emit()
	_check("The recording unlocks a choice about Dex’s role", _state.profile.step == 20)


func _test_restoration() -> bool:
	_story.close()
	_state.profile.step = 26
	_state.profile.choices.final_practice = "descent"
	_story.open()
	_choose(1)
	_check("Prototype restoration plays Ada’s distinct closing line",
		_story._line.text.begins_with("Ada") and _story._line.text.contains("hold the map"))
	_check("The alternate Act 5 practice uses the Switchback descent",
		_story._selected_heat(_state.beats[24]).course == "switchback_descent")
	if not await _heat(10, 22, 28):
		return false
	_check("Restoration closes the campaign with a different ledger and persisted ending",
		_story._line.text.contains("Prototype is yours to finish")
		and _state.profile.choices.ending == "restoration")
	return true
