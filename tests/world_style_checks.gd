extends SceneTree

const PACK := "res://assets/low_poly_supplied/scenery.glb"
const PANORAMA := "res://assets/low_poly_supplied/forest.exr"

var _fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var prefs := root.get_node("Preferences")
	prefs.reset()
	change_scene_to_file("res://world/coast/cinder_coast.tscn")
	await scene_changed
	for frame in range(30):
		await physics_frame
	var coast := current_scene
	var hud := coast.get_node("Hud")
	var scene := coast.land.scenery as RefCounted
	var models: Dictionary = scene.meshes
	if ResourceLoader.exists(PACK, "PackedScene"):
		var allowed := ["harbor_tower", "quay_tower", "warehouse", "processing_plant",
			"industrial_frame", "market", "tree", "bench", "crate", "fence"]
		_check("Exactly the ten permitted scenery meshes load", models.size() == allowed.size()
			and models.keys().all(func(id: String) -> bool: return id in allowed))
	else:
		_check("A checkout without the supplied pack can use both styles", models.is_empty())
	var original := _road(coast)
	var car: RedlineCar = coast.car
	var position := car.position
	var camera := coast.camera as Camera3D
	hud._set_paused(true)
	hud._open_settings()
	var selector := _find_style(hud._settings)
	_check("Display settings exposes Standard and Low Poly", selector != null)
	if selector == null:
		quit(1)
		return
	selector.select(1)
	selector.item_selected.emit(1)
	_check("Low Poly applies live from pause and keeps the current car and camera",
		scene.enabled and car.position == position and coast.camera == camera and paused)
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
	await _test_track(prefs)
	print("World style checks finished with %d failure(s)" % _fails)
	quit(int(_fails > 0))


func _test_track(prefs: Node) -> void:
	paused = false
	change_scene_to_file("res://world/test_track.tscn")
	await scene_changed
	var track := current_scene.get_node("TrackBuilder")
	prefs.change("world_style", 1)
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
		if child is OptionButton and child.item_count == 2 and child.get_item_text(1) == "Low Poly":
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
