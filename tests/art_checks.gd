extends SceneTree

const CAR := preload("res://driving/ignition_car.tscn")

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var catalog := CarCatalog.new()
	if not catalog.load_data():
		quit(1)
		return
	root.get_node("Preferences").change("world_style", 0)

	var car := CAR.instantiate() as RedlineCar
	car.freeze = true
	root.add_child(car)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.make_current()

	var build := {
		"Rear Aero": "wing_race", "Front Aero": "splitter_race", "Paint": "paint_mint",
		"Wheels": "wheel_forged", "Tires": "tire_slick",
	}
	var previous_mount := Vector3.ZERO
	for id: String in CarCatalog.CAR_IDS:
		car.apply_build(catalog.stats_for(id, build))
		var visual := car.get_node("Visual")
		_check(
			"%s loads its own shell with all three LODs" % id,
			visual._model_id == id and visual._levels.size() == 3
			and visual._levels[0].find_child("car_" + id + "_body", true, false) != null
		)
		var wing: Node3D = visual._rear_wing
		var lip: Node3D = visual._front_lip
		_check(
			"%s race aero attaches flush to its two sockets" % id,
			_was_mounted(wing, "socket_rear_wing", "part_aero_wing_race")
			and _was_mounted(lip, "socket_front_splitter", "part_aero_splitter_race")
			and not wing.global_position.is_equal_approx(previous_mount)
		)
		previous_mount = wing.global_position
		await _check_lods(visual, wing, camera, id)
		await _check_hardware(car, visual, id)
		_check(
			"%s retains baked paint shading with its wheel and tire upgrades" % id,
			visual._paint.vertex_color_use_as_albedo and visual._treads.size() == 4
			and is_equal_approx(visual._treads[0].scale.y, 1.07)
			and is_equal_approx(visual._rim_faces[0].scale.x, 1.05)
		)
		_check(
			"%s clears the aero when returning to stock" % id,
			_clear_build(car, catalog.stats_for(id))
		)

	await _check_chassis_collision(car, catalog)
	print("Modular art checks finished with %d failure(s)" % _failures)
	quit(int(_failures > 0))


func _was_mounted(node: Node3D, socket: String, part: String) -> bool:
	return (
		node.visible and node.get_parent().name == socket and node.position.is_zero_approx()
		and node.find_child(part, true, false) != null
	)


func _check_lods(visual: Node3D, wing: Node3D, camera: Camera3D, id: String) -> void:
	var levels_ok := true
	var sizes := [6.0, 44.0, 90.0]
	for index in range(sizes.size()):
		camera.position = Vector3(0, 3, sizes[index])
		await process_frame
		await process_frame
		levels_ok = levels_ok and visual._lod == index and wing.is_visible_in_tree()
		for level in range(visual._levels.size()):
			levels_ok = levels_ok and visual._levels[level].visible == (level == index)
	_check("%s switches all LODs without moving its wing" % id, levels_ok)


func _check_hardware(car: RedlineCar, visual: Node3D, id: String) -> void:
	var hull := car.get_node("Chassis") as CollisionShape3D
	var expected_length: float = {
		"ignition": 4.18, "finch": 3.69, "rook": 4.36, "vesper": 3.87,
		"lark": 4.31, "strata": 4.40, "kite": 3.81,
	}[id]
	var length := hull.shape.get_debug_mesh().get_aabb().size.z
	_check(
		"%s uses a correctly centered Blender chassis hull" % id,
		hull.shape is ConvexPolygonShape3D and is_equal_approx(hull.position.y, 0.06)
		and absf(length - expected_length) < 0.001
	)
	var spindle: Node3D = visual._spindles[0]
	var hub: Node3D = visual._hubs[0]
	var wheel := spindle.find_child("car_" + id + "_wheel_FL", true, false) as Node3D
	var brake := hub.find_child("car_" + id + "_brake_FL", false, false) as Node3D
	car.wheels[0].rolling_angle = 1.1
	car.wheels[0].steer_angle = 0.3
	await process_frame
	await process_frame
	_check(
		"%s wheel spins and steers while its caliper only steers" % id,
		wheel != null and brake != null and brake.get_parent() == hub
		and is_equal_approx(spindle.rotation.x, -1.1)
		and is_equal_approx(hub.rotation.y, -0.3)
	)


func _check_chassis_collision(car: RedlineCar, catalog: CarCatalog) -> void:
	var wall := StaticBody3D.new()
	wall.position = Vector3(0, 0.5, -5.0)
	var obstacle := CollisionShape3D.new()
	var wall_box := BoxShape3D.new()
	wall_box.size = Vector3(20, 16, 1)
	obstacle.shape = wall_box
	wall.add_child(obstacle)
	root.add_child(wall)
	car.gravity_scale = 0.0
	car.freeze = false
	for id: String in CarCatalog.CAR_IDS:
		car.apply_build(catalog.stats_for(id))
		car.reset_at(Transform3D(Basis.IDENTITY, Vector3(0, 0.9, 0.0)))
		for frame in range(6):
			await physics_frame
		car.linear_velocity = Vector3(0, 0, -14)
		var contacted := false
		for frame in range(70):
			await physics_frame
			contacted = contacted or wall in car.get_colliding_bodies()
		_check(
			"%s chassis contacts the wall and does not cross it" % id,
			contacted and car.position.z > -3.0
		)


func _clear_build(car: RedlineCar, stats: Dictionary) -> bool:
	car.apply_build(stats)
	var visual := car.get_node("Visual")
	return not visual._rear_wing.visible and not visual._front_lip.visible


func _check(name: String, ok: bool) -> void:
	print(("%s " % ("PASS" if ok else "FAIL")) + name)
	_failures += int(not ok)
