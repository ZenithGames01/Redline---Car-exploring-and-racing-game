extends SceneTree

var _coast: Node3D
var _car: RedlineCar
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	change_scene_to_file("res://scenes/foundation.tscn")
	await scene_changed
	current_scene.get_node("Card/Explore").pressed.emit()
	await scene_changed
	_coast = current_scene
	_car = _coast.car
	await _ticks(90)
	var sites: Array[Dictionary] = _coast.route.sites
	var city = _coast.land.city
	_check("Explore opens on the North Beach Quarter street",
		_car.position.distance_to(city.district_spawns[0].origin) < 2.0
		and city.district_at(_car.position) == city.district_entries()[0].name)
	_check("Harbor Garage remains a working departure for the mountain drive", _coast.travel_to(0))
	await _ticks(90)
	_check("Summit fast travel is locked before discovery", not _coast.travel_to(4))
	_check("Harbor street detail streams in near the player", _coast.land.visible_detail_count() > 0)
	_check("Mountain road remains open and above terrain from coast to summit", _check_road_support())
	await _check_traffic()
	await _check_clock()
	await _drive_to_summit(sites[4]["position"])
	await _check_map()
	await _check_return_trip()
	await _ticks(120)
	_check("Progress saves map cells and newly reached garages", _check_saved_progress())
	await _check_garage_entry()
	print("Cinder Coast checks finished with %d failure(s)" % _failures)
	quit(int(_failures > 0))


func _check_road_support() -> bool:
	var route: CoastRoute = _coast.route
	var space := _coast.get_world_3d().direct_space_state
	for index in range(5, route.legacy_end - 2, 2):
		for offset in [-4.0, 0.0, 4.0]:
			var entry := route.points[index] + route.right_at(index) * float(offset)
			var exit := route.points[index + 1] + route.right_at(index + 1) * float(offset)
			# Probe inside strip faces instead of directly along a shared triangle edge.
			var point := entry.lerp(exit, 0.37)
			var ray := PhysicsRayQueryParameters3D.create(
				point + Vector3.UP, point - Vector3.UP * 0.6, 1
			)
			var hit := space.intersect_ray(ray)
			if hit.is_empty() or hit.collider.get_meta("surface", "") != "asphalt":
				print("Missing asphalt under ", point, " at index ", index, " hit: ", hit)
				return false
	return true


func _check_traffic() -> void:
	var driver: CoastTraffic
	for node in _coast.get_children():
		if node is CoastTraffic:
			driver = node
			break
	_check("City traffic is present", driver != null)
	if driver == null:
		return
	var start := driver.position
	await _ticks(100)
	_check("Traffic follows the city road", driver.position.distance_to(start) > 4.0)
	driver.pace = 0.0
	await _ticks(250)
	driver.pace = 7.2
	var heading := -driver.basis.z
	var parked := StaticBody3D.new()
	parked.collision_layer = 2
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.0, 1.0, 2.0)
	collider.shape = shape
	parked.add_child(collider)
	parked.position = driver.position + heading * 5.8 + Vector3.UP * 0.5
	_coast.add_child(parked)
	await _ticks(300)
	_check("Traffic slows for an obstacle and leaves room",
		driver.speed < 0.9 and driver.position.distance_to(parked.position) > 3.7)
	parked.queue_free()
	await _ticks(200)
	_check("Traffic moves again after the obstacle clears", driver.speed > 1.8)


func _check_clock() -> void:
	var sun: DirectionalLight3D = _coast.get_node("CoastSun")
	_coast.clock_hour = 0.0
	await _ticks(35)
	var night := sun.light_energy
	_coast.clock_hour = 12.0
	await _ticks(35)
	_check("Day and night change lighting in the live world", sun.light_energy > night + 0.9)


func _drive_to_summit(goal: Vector3) -> void:
	var route: CoastRoute = _coast.route
	var point_index := 0
	var max_height := 0.0
	for step in range(120 * 134):
		point_index = _advance_index(route, point_index)
		var look := mini(point_index + 3, route.legacy_end)
		_follow(route.points[look])
		await physics_frame
		max_height = maxf(max_height, _car.position.y)
		if _car.position.distance_to(goal) < 8.0:
			break
	for action in ["accelerate", "brake", "steer_left", "steer_right"]:
		Input.action_release(action)
	await _ticks(40)
	_check(
		"Continuous Harbor to Signal Point drive climbs %.1f m (index %d)" % [max_height, point_index],
		max_height > 129.0 and _car.position.distance_to(goal) < 17.0
	)
	_check("Drive unlocks every garage and collects both roadside markers",
		["harbor", "wharf", "ridge", "switchback", "summit"].all(func(id: String) -> bool:
			return _coast.progress.discovered.has(id)))
	_check("Driving reveals map cells along the pass", _coast.progress.visited.size() >= 13)
	_check("Coast foliage streams in near the summit", _coast.land.visible_detail_count() > 0)


func _advance_index(route: CoastRoute, index: int) -> int:
	var best := index
	var distance := _car.position.distance_squared_to(route.points[index])
	for next in range(index + 1, mini(route.points.size(), index + 14)):
		var candidate := _car.position.distance_squared_to(route.points[next])
		if candidate < distance:
			distance = candidate
			best = next
	return best


func _follow(target: Vector3) -> void:
	var forward := (-_car.basis.z).slide(Vector3.UP).normalized()
	var heading := (target - _car.position).slide(Vector3.UP).normalized()
	var error := -forward.signed_angle_to(heading, Vector3.UP)
	var speed := _car.speed
	Input.action_press("accelerate", clampf((16.5 - speed) * 0.25 + 0.23, 0.0, 1.0))
	Input.action_press("brake", clampf((speed - 17.5) * 0.23, 0.0, 1.0))
	var turn := clampf(error * 2.4, -1.0, 1.0)
	if turn < 0:
		Input.action_release("steer_right")
		Input.action_press("steer_left", -turn)
	else:
		Input.action_release("steer_left")
		Input.action_press("steer_right", turn)


func _check_map() -> void:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_M
	key.pressed = true
	Input.parse_input_event(key)
	await _ticks(8)
	key.pressed = false
	Input.parse_input_event(key)
	var hud := _coast.get_node("Hud")
	_check("M opens the revealed map and pauses driving", paused and hud._map_menu.visible)
	hud._map_menu._buttons[0].pressed.emit()
	await _ticks(20)
	_check("Map fast travel returns the selected car to Harbor Garage",
		not paused and _car.position.distance_to(CoastRoute.START) < 0.45)


func _check_return_trip() -> void:
	var approved: bool = _coast.travel_to(4)
	await _ticks(90)
	var grounded := true
	for wheel in _car.wheels:
		grounded = grounded and wheel.touching and wheel.load > 0.0
	_check(
		"Discovered summit garage places the car on a supported pull-off",
		approved and grounded and _car.position.distance_to(_coast.spawn_pose().origin) < 0.45
	)


func _check_saved_progress() -> bool:
	var copy := CoastProgress.new()
	copy.load_from()
	return copy.discovered.has("summit") and copy.visited.size() == _coast.progress.visited.size()


func _check_garage_entry() -> void:
	var garage_state := root.get_node("GarageState")
	garage_state.selected_car = "rook"
	garage_state.install("Rear Aero", "wing_race")
	change_scene_to_file("res://garage/garage.tscn")
	await scene_changed
	var explore := current_scene.find_child("ExploreCoast", true, false) as Button
	explore.pressed.emit()
	await scene_changed
	var region := current_scene
	var car := region.get_node("Ignition") as RedlineCar
	_check(
		"Garage entry carries the selected AWD car and wing into free roam",
		region.car_name == "Vela Rook" and car.drive_layout == RedlineCar.Layout.ALL
		and car.get_node("Visual")._rear_wing.visible
	)


func _ticks(count: int) -> void:
	for frame in range(count):
		await physics_frame


func _check(message: String, result: bool) -> void:
	print(("%s " % ("PASS" if result else "FAIL")) + message)
	_failures += int(not result)
