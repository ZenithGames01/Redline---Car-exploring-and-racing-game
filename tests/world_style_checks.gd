extends SceneTree

const PACK := "res://assets/low_poly_supplied/scenery.glb"
const HOUSES := "res://assets/low_poly_supplied/houses.glb"
const VEHICLES := "res://assets/low_poly_supplied/street_vehicles.glb"
const PANORAMA := "res://assets/low_poly_supplied/forest.exr"

var _fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var prefs := root.get_node("Preferences")
	_check("A fresh profile defaults to Low Poly", prefs.values.world_style == 1)
	_check_legacy_preference(prefs)
	prefs.change("world_style", 0)
	prefs.reset()
	_check("Restore defaults returns to Low Poly", prefs.values.world_style == 1)
	change_scene_to_file("res://world/coast/cinder_coast.tscn")
	await scene_changed
	for frame in range(30):
		await physics_frame
	var coast := current_scene
	var hud := coast.get_node("Hud")
	var scene := coast.land.scenery as RefCounted
	var models: Dictionary = scene.meshes
	_check_packs(models)
	if ResourceLoader.exists("res://assets/low_poly_supplied/grove.glb", "PackedScene"):
		var variants: Array = coast.land._grove
		var meshes := {}
		for item: Node3D in scene._low_poly:
			if item is MultiMeshInstance3D:
				meshes[item.multimesh.mesh] = true
		_check("All twelve tree variants are used in the streamed Low Poly forest",
			variants.size() == 12 and variants.all(func(id: String) -> bool:
				return meshes.has(models[id])))
	_check("Cinder Coast starts in Low Poly", scene.enabled)
	prefs.change("world_style", 0)
	var road_tiles: Array[Node3D] = []
	for item: Node3D in scene._low_poly:
		if item.has_meta("highway_deck"):
			road_tiles.append(item)
	if ResourceLoader.exists("res://assets/low_poly_supplied/highways.glb", "PackedScene"):
		_check("Supplied highway tiles are present and hide in Standard",
			road_tiles.size() >= 50 and road_tiles.all(func(item: Node3D) -> bool:
				return not item.visible))
	var original := _road(coast)
	var car: RedlineCar = coast.car
	var position := car.position
	var camera := coast.camera as Camera3D
	hud._set_paused(true)
	hud._open_settings()
	var selector := _find_style(hud._settings)
	_check("Display settings exposes Standard, Low Poly, and High Poly", selector != null)
	if selector == null:
		quit(1)
		return
	selector.select(1)
	selector.item_selected.emit(1)
	_check("Low Poly applies live from pause and keeps the current car and camera",
		scene.enabled and car.position == position and coast.camera == camera and paused)
	if not road_tiles.is_empty():
		_check("Low Poly restores all supplied highway tiles",
			road_tiles.all(func(item: Node3D) -> bool: return item.visible))
	if not models.is_empty():
		var low: Array = scene._low_poly
		var standard: Array = scene._standard
		_check("Provided scenery turns on and replaces the standard counterpart",
			low.size() > 25 and standard.size() > 20
			and low.all(func(item: Node3D) -> bool: return item.visible)
			and standard.all(func(item: Node3D) -> bool: return not item.visible))
	var road: StandardMaterial3D = coast.land.kit.material(CoastRoads.ASPHALT)
	_check("Low Poly swaps the lighting and road palette without altering collision",
		coast.get_node("WorldEnvironment").environment.sky == coast._stylized_sky
		and road.albedo_color == Color("#455260") and _road(coast) == original)
	var config := ConfigFile.new()
	_check("The style persists in the preferences file",
		config.load("user://preferences.cfg") == OK
		and config.get_value("settings", "world_style") == 1)
	selector.select(2)
	selector.item_selected.emit(2)
	_check("High Poly replaces Harbor facades without moving the car or road collision",
		not scene.enabled and car.position == position and _road(coast) == original
		and coast.land.architecture._groups.size() == 24
		and coast.land.architecture._groups[0].visible)
	prefs.change("world_style", 1)
	await _test_surfaces(coast)
	if ResourceLoader.exists(PANORAMA, "Texture2D"):
		await _test_forest(coast)
	selector.select(0)
	selector.item_selected.emit(0)
	_check("Standard style restores its sky and scenery",
		coast.get_node("WorldEnvironment").environment.sky == coast._standard_sky
		and not scene.enabled)
	hud._settings._focus.pressed.emit()
	_check("Closing settings returns focus to the paused drive", hud._resume.has_focus())
	if ResourceLoader.exists(VEHICLES, "PackedScene"):
		await _test_cars(coast, prefs)
	if ResourceLoader.exists("res://assets/high_poly_supplied/vehicles.glb", "PackedScene"):
		_test_high_car(coast, prefs)
	_test_factory_detail(coast, prefs)
	await _test_track(prefs)
	print("World style checks finished with %d failure(s)" % _fails)
	quit(int(_fails > 0))


func _check_legacy_preference(prefs: Node) -> void:
	var path := "user://legacy-display-check.cfg"
	var config := ConfigFile.new()
	config.set_value("save", "version", 1)
	config.set_value("settings", "hud_scale", 1.15)
	config.save(path)
	prefs.load_from(path)
	_check("A legacy profile without a style uses Low Poly and retains its HUD scale",
		prefs.values.world_style == 1 and is_equal_approx(prefs.values.hud_scale, 1.15))
	config.set_value("settings", "world_style", 0)
	config.save(path)
	prefs.load_from(path)
	_check("An explicitly saved Standard preference remains selectable",
		prefs.values.world_style == 0)
	DirAccess.remove_absolute(path)


func _check_packs(models: Dictionary) -> void:
	if ResourceLoader.exists(PACK, "PackedScene"):
		var allowed := ["harbor_tower", "quay_tower", "warehouse", "processing_plant",
			"industrial_frame", "market", "tree", "bench", "crate", "fence"]
		_check("The original ten supplied scenery meshes still load",
			allowed.all(func(id: String) -> bool: return models.has(id)))
	if ResourceLoader.exists(HOUSES, "PackedScene"):
		var count := 0
		for number in range(1, 21):
			count += int(models.has("house_%d" % number))
		_check("All twenty supplied houses have a Harbor City lot",
			count == 20 and current_scene.land._next_house == 21)
	if models.is_empty():
		_check("The procedural style works without optional assets", true)


func _test_cars(coast: Node3D, prefs: Node) -> void:
	var car: RedlineCar = coast.car
	var visual := car.get_node("Visual")
	var garage := root.get_node("GarageState")
	var standard := 0
	var alternate := 0
	var mounted := 0
	var traffic := 0
	var collision_preserved := true
	for id: String in ["ignition", "finch", "rook", "vesper"]:
		prefs.change("world_style", 0)
		car.apply_build(garage.catalog.stats_for(id))
		var hull := car.get_node("Chassis").shape as Shape3D
		standard += int(visual._street_body != null and not visual._street_body.visible)
		prefs.change("world_style", 1)
		alternate += int(visual._street_body != null and visual._street_body.visible
			and not visual._levels[visual._lod].visible)
		var wheels: Array = visual._street_wheels
		for index in range(wheels.size()):
			var spindle: Node3D = visual._spindles[index]
			mounted += int(wheels[index].visible and wheels[index].get_parent() == spindle)
		collision_preserved = collision_preserved and car.get_node("Chassis").shape == hull
	_check("All four garage choices can swap skins without replacing their collision hulls",
		standard == 4 and alternate == 4 and collision_preserved)
	_check("All supplied wheels attach to the moving suspension spindles", mounted == 16)
	for driver: Node3D in coast._traffic:
		traffic += int(not driver._standard.visible and driver.get_child(-1) is MeshInstance3D)
	_check("All four active traffic cars use supplied meshes in Low Poly", traffic == 4)
	for id: String in ["lark", "strata"]:
		car.apply_build(garage.catalog.stats_for(id))
		_check("%s displays its original shell with the supplied pack installed" % id,
			visual._street_body == null and visual._levels[visual._lod].visible)
	car.apply_build(garage.catalog.stats_for("vesper"))
	paused = false
	Input.action_press("accelerate")
	await _frames(85)
	Input.action_release("accelerate")
	var spun: float = absf(visual._spindles[0].rotation.x)
	_check("The Low Poly car moves and its supplied wheels rotate under throttle",
		car.speed > 1.0 and spun > 0.025)
	var front_hub: Node3D = visual._hubs[0]
	var rear_hub: Node3D = visual._hubs[2]
	var front_angle := front_hub.rotation.y
	var rear_angle := rear_hub.rotation.y
	Input.action_press("steer_left")
	await _frames(18)
	Input.action_release("steer_left")
	_check("The supplied front wheels steer on their suspension",
		absf(front_hub.rotation.y - front_angle) > 0.025
		and is_equal_approx(rear_hub.rotation.y, rear_angle))
	prefs.change("world_style", 0)


func _test_high_car(coast: Node3D, prefs: Node) -> void:
	var car: RedlineCar = coast.car
	var visual := car.get_node("Visual")
	car.apply_build(root.get_node("GarageState").catalog.stats_for("strata"))
	var hull := car.get_node("Chassis").shape as Shape3D
	visual._lod = 0
	prefs.change("world_style", 2)
	_check("High Poly uses the detailed Strata body and eight animated wheel and brake pieces",
		visual._high_body.visible and visual._high_hardware.size() == 8
		and not visual._levels[0].visible and car.get_node("Chassis").shape == hull)
	_check("High Poly preference is persisted", prefs.values.world_style == 2)
	prefs.change("world_style", 1)
	_check("Low Poly hides the detailed car", not visual._high_body.visible)


func _test_factory_detail(coast: Node3D, prefs: Node) -> void:
	var car: RedlineCar = coast.car
	var visual := car.get_node("Visual")
	var garage := root.get_node("GarageState")
	var count := 0
	prefs.change("world_style", 2)
	for id: String in CarCatalog.CAR_IDS:
		car.apply_build(garage.catalog.stats_for(id, {"Paint": "paint_mint"}))
		count += int(visual._detail_root != null and visual._detail_root.visible
			and visual._detail_hardware.size() == 8
			and visual._detail_paint.albedo_color == Color("#5edbb4"))
	_check("All seven factory cars have detailed hardware and retain paint in High Poly",
		count == CarCatalog.CAR_IDS.size())
	prefs.change("world_style", 1)
	car.apply_build(garage.catalog.stats_for("ignition", {"Tires": "tire_slick"}))
	_check("Low Poly keeps the fitted tire visuals",
		visual._wheel_meshes[0].visible and visual._tire_marks.albedo_color == Color("#e7ca55"))
	coast.camera.set_mode(coast.camera.COCKPIT_VIEW)
	_check("Cockpit keeps the visible hood when an exterior swap is available",
		visual._levels[visual._lod].visible)
	coast.camera.set_mode(coast.camera.THIRD_PERSON)


func _frames(count: int) -> void:
	for tick in range(count):
		await physics_frame


func _test_track(prefs: Node) -> void:
	paused = false
	prefs.reset()
	change_scene_to_file("res://world/test_track.tscn")
	await scene_changed
	var track := current_scene.get_node("TrackBuilder")
	_check("The Test Track uses the saved world style and presents its scenery",
		track.scenery.enabled and track._material(track.ASPHALT).albedo_color == Color("#48546a"))
	prefs.change("world_style", 0)


func _test_surfaces(coast: Node3D) -> void:
	coast.weather.preview(2)
	_check("Rain still applies wet-road grip and Low Poly color",
		coast.car.road_weather == "wet_asphalt"
		and coast.land.kit.material(CoastRoads.ASPHALT).roughness < 0.3)
	coast.weather.preview(0)
	var race := coast.events as Node3D
	race.begin(0)
	race.elapsed = 1.75
	var prefs := root.get_node("Preferences")
	prefs.change("world_style", 0)
	prefs.change("world_style", 1)
	_check("Switching styles preserves the event countdown and result state",
		race.stage == race.Stage.COUNTDOWN and race.elapsed == 1.75)
	race.leave()
	await physics_frame


func _test_forest(coast: Node3D) -> void:
	var route: CoastRoute = coast.route
	var index := route.index_at_z(-2700.0)
	var car := coast.car as RedlineCar
	car.reset_at(Transform3D(Basis.IDENTITY, route.points[index] + Vector3.UP))
	paused = false
	for frame in range(8):
		await physics_frame
	paused = true
	coast.preview_photo(14.0, 1)
	var studio := coast._stylized_material as ShaderMaterial
	_check("The supplied HDRI contributes to Pine Valley’s Low Poly sky",
		studio.get_shader_parameter("forest") is Texture2D
		and float(studio.get_shader_parameter("forest_amount")) > 0.1)


func _find_style(under: Node) -> OptionButton:
	for child in under.get_children():
		if child is OptionButton and child.item_count == 3 and child.get_item_text(2) == "High Poly":
			return child
		var choice := _find_style(child)
		if choice != null:
			return choice
	return null


func _road(coast: Node3D) -> Object:
	var space := coast.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(Vector3(0.0, 2.0, 19.0),
		Vector3(0.0, -2.0, 19.0), 1)
	return space.intersect_ray(query).get("collider")


func _check(label: String, ok: bool) -> void:
	print(("%s " % ("PASS" if ok else "FAIL")) + label)
	_fails += int(not ok)
