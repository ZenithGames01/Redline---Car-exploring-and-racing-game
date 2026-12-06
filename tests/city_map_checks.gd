extends SceneTree

const CITY_GARAGES := ["quarter_garage", "meridian_garage", "lantern_garage"]
const ARCHITECTURE := preload("res://world/coast/city_architecture.gd")

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _check_concave_lot()
	await _check_city_scene()
	print("City map checks finished with %d failure(s)" % _failures)
	quit(int(_failures > 0))


func _check_concave_lot() -> void:
	var lot := Node3D.new()
	root.add_child(lot)
	var architecture := ARCHITECTURE.new()
	var outline := PackedVector2Array([
		Vector2(0, 0), Vector2(18, 0), Vector2(18, 9),
		Vector2(9, 9), Vector2(9, 18), Vector2(0, 18),
	])
	architecture.add_building(outline, 2.0, 15.0, 0, 1)
	architecture.finish(lot)
	architecture.stream_at(Vector3(16, 3, 14))
	await _ticks(32)
	var buildings := lot.find_child("Buildings", true, false) as MeshInstance3D
	var trim := lot.find_child("StreetDetail", true, false) as MeshInstance3D
	_check("A source footprint becomes a meshed facade and roof",
		buildings != null and buildings.mesh.get_surface_count() >= 1
		and buildings.mesh.get_aabb().size.y >= 14.9)
	_check("Street detail has modelled geometry",
		trim != null and trim.mesh.get_surface_count() >= 1)
	var space := lot.get_world_3d().direct_space_state
	var wall := _ray(space, Vector3(20, 3, 13), Vector3(6, 3, 13))
	_check("The collision wall follows the recessed facade at the footprint boundary",
		not wall.is_empty() and absf(wall.position.x - 9.0) < 0.1)
	var courtyard := _ray(space, Vector3(16, 3, 21), Vector3(16, 3, 10))
	_check("The notch in a concave lot remains open for the car", courtyard.is_empty())
	if buildings != null:
		var finish := buildings.mesh.surface_get_material(0) as ShaderMaterial
		architecture.set_night(true)
		architecture.set_high_detail(true)
		_check("The same footprint enables lit windows and high-detail facades",
			finish != null and float(finish.get_shader_parameter("night")) == 1.0
			and float(finish.get_shader_parameter("extra_detail")) == 1.0)
	architecture.stream_at(Vector3(5000, 0, 5000))
	await _ticks(4)
	_check("Distant lots release their visual geometry and physical walls",
		lot.find_child("Buildings", true, false) == null and
		_ray(space, Vector3(20, 3, 13), Vector3(6, 3, 13)).is_empty())
	lot.free()


func _check_city_scene() -> void:
	var prefs := root.get_node("Preferences")
	prefs.change("world_style", 1)
	change_scene_to_file("res://scenes/foundation.tscn")
	await scene_changed
	current_scene.get_node("Card/Explore").pressed.emit()
	await scene_changed
	var coast := current_scene
	var city = coast.land.city
	await _ticks(32)
	var districts: Array = city.district_entries()
	_check("All three districts have mapped streets, buildings and driveable spawns",
		districts.size() == 3 and city.district_spawns.size() == 3 and city.map_lines.size() > 0
		and city.building_counts.size() == 3 and Array(city.building_counts).min() > 0)
	if districts.size() != 3 or city.district_spawns.size() != 3:
		return
	print("District building counts %s, supplied=%s" % [city.building_counts, city.supplied])
	if city.supplied:
		_check("Each uploaded district contributes at least 500 separate footprints",
			Array(city.building_counts).min() >= 500)

	for index in range(districts.size()):
		var pose: Transform3D = city.district_spawns[index]
		coast.car.reset_at(pose)
		await _ticks(95)
		var where: Vector3 = coast.car.position
		var road := _road_at(coast, where)
		var grounded := 0
		for wheel in coast.car.wheels:
			grounded += int(wheel.touching)
		_check("%s street supports the parked car and registers its garage" % districts[index].name,
			_asphalt(road) and grounded == 4 and city.district_at(where) == districts[index].name
			and coast.progress.discovered.has(CITY_GARAGES[index]))
		var bounds: Rect2 = city.map_bounds()
		_check("The map includes %s" % districts[index].name, bounds.has_point(Vector2(where.x, where.z)))
		var original = road.get("collider")
		prefs.change("world_style", 2)
		await _ticks(8)
		_check("Switching style preserves the supporting street in %s" % districts[index].name,
			original != null and _road_at(coast, coast.car.position).get("collider") == original)
		prefs.change("world_style", 1)
		var advanced := await _drive_ahead(coast, -pose.basis.z)
		_check("The player car drives on the source street in %s" % districts[index].name,
			advanced and _asphalt(_road_at(coast, coast.car.position)))
	_check("Three passages join the city and the existing coast", city.connectors.size() == 3)
	for index in range(city.connectors.size()):
		await _check_passage(coast, city.connectors[index], index)
	await _check_navigation(coast)


func _check_navigation(coast: Node3D) -> void:
	var hud := coast.get_node("Hud")
	hud._set_map(true)
	var menu = hud._map_menu
	var opening_scale: bool = menu._board.street_view
	menu._scale_button.pressed.emit()
	_check("The map switches between a street view and a region view",
		menu.visible and menu._board.street_view != opening_scale)
	var total := 0
	var first: Button
	for button: Button in menu._buttons:
		if button.get_meta("site") in CITY_GARAGES and not button.disabled:
			total += 1
			if button.get_meta("site") == CITY_GARAGES[0]:
				first = button
	_check("The map offers fast travel to all three discovered district garages", total == 3)
	if first != null:
		first.pressed.emit()
		await _ticks(45)
		var spawns: Array = coast.land.city.district_spawns
		_check("The garage shortcut returns the car to the first district street",
			not paused and coast.car.position.distance_to(spawns[0].origin) < 2.0)
	else:
		hud._set_map(false)
	var saved := CoastProgress.new()
	saved.load_from()
	_check("All three district garages survive a save reload",
		CITY_GARAGES.all(func(id: String) -> bool: return saved.discovered.has(id)))


func _check_passage(coast: Node3D, line: PackedVector3Array, index: int) -> void:
	var probes := 0
	var misses := 0
	var first_miss := Vector3.ZERO
	if line.size() < 2:
		_check("Passage %d has two connected ends" % [index + 1], false)
		return
	var direction := (line[-1] - line[0]).slide(Vector3.UP).normalized()
	var driving_pose := Transform3D(Basis.looking_at(direction), line[0] + Vector3.UP * 0.85)
	coast.car.reset_at(driving_pose)
	await _ticks(35)
	for step in range(1, line.size()):
		var start := line[step - 1]
		var end := line[step]
		var length := start.distance_to(end)
		if length < 0.1:
			continue
		var forward := (end - start).normalized()
		var side := forward.cross(Vector3.UP).normalized()
		var intervals := maxi(1, ceili(length / 15.0))
		for sample in range(intervals):
			var point := start.lerp(end, (sample + 0.5) / intervals)
			for offset: float in [-1.2, 0.0, 1.2]:
				var lane := point + side * offset
				if not _asphalt(_road_at(coast, lane)):
					if misses == 0:
						first_miss = lane
					misses += 1
				probes += 1
	_check("Passage %d pavement supports %d car-width probes" % [index + 1, probes],
		misses == 0 and probes > 0)
	if misses > 0:
		print("%d misses. First pavement gap at %s" % [misses, first_miss])
	var goal := line[-1]
	var target := goal + direction * 4.0
	var travelled := 0.0
	for tick in range(3600):
		var car := coast.car as RedlineCar
		travelled = (car.position - line[0]).dot(direction)
		if (car.position - target).dot(direction) >= 0.0:
			break
		var forward := (-car.basis.z).slide(Vector3.UP).normalized()
		var heading := (target - car.position).slide(Vector3.UP).normalized()
		var steering := clampf(-forward.signed_angle_to(heading, Vector3.UP) * 2.4, -1.0, 1.0)
		Input.action_press("accelerate", clampf((11.0 - car.speed) * 0.24, 0.0, 1.0))
		Input.action_press("brake", clampf((car.speed - 12.0) * 0.3, 0.0, 1.0))
		Input.action_press("steer_left", maxf(-steering, 0.0))
		Input.action_press("steer_right", maxf(steering, 0.0))
		await physics_frame
	for key in ["accelerate", "brake", "steer_left", "steer_right"]:
		Input.action_release(key)
	var length := (goal - line[0]).dot(direction)
	_check("The player car crosses passage %d (%.1f of %.1f m)" % [index + 1, travelled, length],
		travelled > length and absf(coast.car.position.y - goal.y) < 3.0)


func _drive_ahead(coast: Node3D, travel: Vector3) -> bool:
	var start: Vector3 = coast.car.position
	Input.action_press("accelerate")
	for tick in range(300):
		await physics_frame
		if (coast.car.position - start).dot(travel) > 7.0:
			break
	Input.action_release("accelerate")
	return (coast.car.position - start).dot(travel) > 5.0


func _asphalt(hit: Dictionary) -> bool:
	return not hit.is_empty() and hit.collider.get_meta("surface", "") == "asphalt"


func _road_at(coast: Node3D, point: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(
		point + Vector3.UP * 2.0, point - Vector3.UP * 3.0, 1)
	return coast.get_world_3d().direct_space_state.intersect_ray(query)


func _ray(space: PhysicsDirectSpaceState3D, start: Vector3, end: Vector3) -> Dictionary:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(start, end))


func _ticks(count: int) -> void:
	for frame in range(count):
		await process_frame
	await physics_frame
	await physics_frame


func _check(label: String, ok: bool) -> void:
	print(("%s " % ("PASS" if ok else "FAIL")) + label)
	_failures += int(not ok)
