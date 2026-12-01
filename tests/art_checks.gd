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

	var car := CAR.instantiate() as RedlineCar
	car.freeze = true
	root.add_child(car)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.make_current()

	var build := {"Rear Aero": "wing_race", "Front Aero": "splitter_race", "Paint": "paint_mint"}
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
		_check(
			"%s clears the aero when returning to stock" % id,
			_clear_build(car, catalog.stats_for(id))
		)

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


func _clear_build(car: RedlineCar, stats: Dictionary) -> bool:
	car.apply_build(stats)
	var visual := car.get_node("Visual")
	return not visual._rear_wing.visible and not visual._front_lip.visible


func _check(name: String, ok: bool) -> void:
	print(("%s " % ("PASS" if ok else "FAIL")) + name)
	_failures += int(not ok)
