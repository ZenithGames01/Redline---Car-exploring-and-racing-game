extends SceneTree

const CAR := preload("res://driving/ignition_car.tscn")
const PROFILE := preload("res://garage/garage_state.gd")
const HZ := 120

var _failures := 0
var _profile: Node
var _catalog := CarCatalog.new()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var catalog_ok := _catalog.load_data()
	_check("catalog loads all seven cars and 45 parts", catalog_ok and _valid_catalog_count())
	if not catalog_ok:
		quit(1)
		return

	_profile = PROFILE.new()
	_profile.catalog = _catalog
	_catalog_checks()
	_unlock_checks()
	_save_checks()
	await _track_checks()
	await _acceleration_checks()
	_profile.free()
	print("Garage checks finished with %d failure(s)" % _failures)
	quit(int(_failures > 0))


func _valid_catalog_count() -> bool:
	return _catalog.cars.size() == CarCatalog.CAR_IDS.size() and _catalog.parts.size() == 45


func _catalog_checks() -> void:
	var tried := 0
	for id: String in _catalog.parts:
		for car_id: String in _catalog.cars:
			if not _catalog.fits(car_id, id):
				continue
			var installed := _with_requirements(id)
			var stats := _catalog.stats_for(car_id, installed)
			var dyno := DynoModel.measure(stats)
			var pi := CarCatalog.performance_index(stats, dyno["kw"])
			if _catalog.incompatibility(car_id, installed) == "" and pi >= 100 and pi <= 999:
				tried += 1
	_check("dyno and PI handle the expanded catalog (%d compatible pairs)" % tried, tried == 313)
	_check(
		"front-drive car cannot fit belt-driven supercharger", not _catalog.fits("finch", "boost_blower")
	)
	_check("forged internals required for race cams", _profile.install("Cams", "cams_race") != "")
	_profile.install("Internals", "internals_forged")
	_check("compatible parts install", _profile.install("Cams", "cams_race").is_empty())
	_check("cannot remove a dependency that is in use", _profile.install("Internals", "") != "")

	var stock := _catalog.stats_for("ignition")
	var tuned := _catalog.stats_for("ignition", _with_requirements("boost_large"))
	var stock_dyno := DynoModel.measure(stock)
	var built_dyno := DynoModel.measure(tuned)
	var stock_pi := CarCatalog.performance_index(stock, stock_dyno["kw"])
	var built_pi := CarCatalog.performance_index(tuned, built_dyno["kw"])
	_check(
		"boost build raises dyno output %.1f → %.1f kW and PI %d → %d" % [
			stock_dyno["kw"], built_dyno["kw"], stock_pi, built_pi,
		],
		built_dyno["kw"] > stock_dyno["kw"] * 1.4 and built_pi > stock_pi
	)
	_check(
		"PI bands cover D to X", CarCatalog.performance_class(100) == "D"
		and CarCatalog.performance_class(999) == "X"
	)
	var high_tune := _catalog.stats_for("ignition", {}, {"Ride height": 3.0, "Brake bias": -3.0})
	_check(
		"tune limits clamp unsafe values",
		is_equal_approx(high_tune["ride_height"], 0.56)
		and is_equal_approx(high_tune["brake_bias"], 0.54)
	)


func _with_requirements(id: String) -> Dictionary:
	var part := _catalog.parts[id]
	var result := {part["slot"]: id}
	for needed: String in part["requires"]:
		result.merge(_with_requirements(needed))
	return result


func _unlock_checks() -> void:
	_check("A reputation reward stays locked below its target",
		not _profile.install("Paint", "paint_sunrise", 59).is_empty())
	_check("A reputation reward fits at its target",
		_profile.install("Paint", "paint_sunrise", 60).is_empty()
		and _profile.active_build()["installed"].get("Paint") == "paint_sunrise")


func _save_checks() -> void:
	var path := "user://garage-check-%d.json" % Time.get_ticks_usec()
	_profile.selected_car = "rook"
	_profile.active_build()["tune"]["Spring rate"] = 1.1
	_profile.install("Rear Aero", "wing_club")
	var first: Error = _profile.save_profile(path)
	_profile.install("Rear Aero", "wing_race")
	var second: Error = _profile.save_profile(path)
	var reloaded := PROFILE.new()
	reloaded.catalog = _catalog
	reloaded.load_profile(path)
	_check(
		"JSON saves overwrite and restore per-car parts and tune",
		first == OK and second == OK and reloaded.selected_car == "rook"
		and reloaded.active_build()["installed"].get("Rear Aero") == "wing_race"
		and is_equal_approx(reloaded.active_build()["tune"].get("Spring rate"), 1.1)
	)
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string('{"version":1,"selected_car":"finch","installed":{"Tires":"tire_sport"}}')
	file.close()
	reloaded.load_profile(path)
	_check(
		"v1 build migrates to the current per-car shape",
		reloaded.selected_car == "finch"
		and reloaded.active_build()["installed"].get("Tires") == "tire_sport"
	)
	DirAccess.remove_absolute(path)
	reloaded.free()


func _track_checks() -> void:
	var state := root.get_node("GarageState")
	var previous: Dictionary = state.builds.duplicate(true)
	var prior_car: String = state.selected_car
	state.selected_car = "finch"
	state.builds["finch"] = {
		"installed": {"Rear Aero": "wing_race", "Paint": "paint_mint"},
		"tune": {},
	}

	change_scene_to_file("res://scenes/foundation.tscn")
	await scene_changed
	current_scene.get_node("Card/Garage").pressed.emit()
	await scene_changed
	var garage := current_scene
	_check("title opens Garage / Part Lab", garage._cars.get_item_count() == CarCatalog.CAR_IDS.size())
	garage._drive()
	await scene_changed
	var track := current_scene
	var car := track.get_node("Ignition") as RedlineCar
	_check(
		"Garage launches the selected front drive car and build",
		track.car_name == "Morrow Finch" and car.drive_layout == RedlineCar.Layout.FRONT
		and is_equal_approx(car.mass, 1038.0) and car.get_node("Visual")._rear_wing.visible
	)
	_check(
		"installed paint is visible on the drivable car",
		car.get_node("Visual")._paint.albedo_color.is_equal_approx(Color("#5edbb4"))
	)
	await _check_new_car("lark", "Vela Lark", RedlineCar.Layout.ALL)
	await _check_new_car("strata", "Morrow Strata", RedlineCar.Layout.REAR)
	await _check_new_car("kite", "Sable Kite", RedlineCar.Layout.FRONT)
	state.selected_car = prior_car
	state.builds = previous
	current_scene.queue_free()
	await process_frame


func _check_new_car(id: String, title: String, layout: int) -> void:
	change_scene_to_file("res://garage/garage.tscn")
	await scene_changed
	current_scene._select_car(CarCatalog.CAR_IDS.find(id))
	current_scene._drive()
	await scene_changed
	var track := current_scene
	var car: RedlineCar = track.car
	_check("%s launches from the garage with its color, drivetrain, and engine" % title,
		track.car_name == title and car.drive_layout == layout
		and car.get_node("Visual")._paint.albedo_color == Color(_catalog.cars[id]["paint"])
		and track.sound._load.stream is AudioStreamWAV
		and track.sound._coast.stream is AudioStreamWAV)


func _acceleration_checks() -> void:
	var floor_body := StaticBody3D.new()
	floor_body.position.y = -1.0
	var collider := CollisionShape3D.new()
	var ground := BoxShape3D.new()
	ground.size = Vector3(200, 2, 1400)
	collider.shape = ground
	floor_body.add_child(collider)
	root.add_child(floor_body)
	var car := CAR.instantiate() as RedlineCar
	root.add_child(car)
	var road_kit := {"Tires": "tire_sport", "ECU": "ecu_safe", "Brakes": "brake_kit"}
	var configurations := {
		"ignition": {"Induction": "boost_large", "Internals": "internals_forged",
			"Cooling": "cooler_front"},
		"finch": {"Intake": "intake_runner", "Exhaust": "exhaust_race"},
		"rook": {"Internals": "internals_forged", "Cams": "cams_race"},
		"vesper": {"Intake": "intake_runner", "Exhaust": "exhaust_race"},
		"lark": {"Internals": "internals_forged", "Cams": "cams_race"},
		"strata": {"Intake": "intake_runner", "Exhaust": "exhaust_race"},
		"kite": {"Intake": "intake_runner", "Exhaust": "exhaust_race"},
	}
	for car_id: String in CarCatalog.CAR_IDS:
		var build: Dictionary = configurations[car_id].duplicate()
		build.merge(road_kit)
		var stock := await _measure_run(car, _catalog.stats_for(car_id))
		var tuned := await _measure_run(car, _catalog.stats_for(car_id, build))
		_check(
			"%s 0–100: %.2f → %.2f s" % [car_id, stock.x, tuned.x],
			tuned.x < stock.x - 0.2 and stock.x < 10.0
		)
		_check(
			"%s 100–0: %.2f → %.2f m" % [car_id, stock.y, tuned.y],
			tuned.y < stock.y - 1.0 and tuned.y > 18.0 and stock.y < 58.0
		)
	car.queue_free()
	floor_body.queue_free()


func _measure_run(car: RedlineCar, stats: Dictionary) -> Vector2:
	car.controls = DriveInput.new()
	car.apply_build(stats)
	car.reset_at(Transform3D(Basis.IDENTITY, Vector3(0, 0.83, 0)))
	for step in range(HZ):
		await physics_frame
	car.controls.throttle = 1
	var frames := 0
	while car.speed < 100.0 / 3.6 and frames < HZ * 10:
		await physics_frame
		frames += 1
	if frames == HZ * 10:
		return Vector2(10.0, INF)

	var origin := car.position
	car.controls.throttle = 0
	car.controls.brake = 1
	for step in range(HZ * 6):
		await physics_frame
		if car.linear_velocity.length() < 0.25:
			return Vector2(float(frames) / HZ, car.position.distance_to(origin))
	return Vector2(float(frames) / HZ, INF)


func _check(label: String, ok: bool) -> void:
	print(("%s " % ("PASS" if ok else "FAIL")) + label)
	_failures += int(not ok)
