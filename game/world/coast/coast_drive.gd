extends DrivingSession

const WEATHER := preload("res://world/coast/coast_weather.gd")
const EVENTS := preload("res://world/events/event_session.gd")
const STYLIZED_SKY := preload("res://world/coast/low_poly_sky.gdshader")
const SCENERY := preload("res://world/coast/low_poly_scenery.gd")
const ATMOSPHERE := preload("res://world/coast/coast_daylight.gd")

var route := CoastRoute.new()
var progress := CoastProgress.new()
var district := "Harbor City"
var clock_hour := 17.1
var events: Node3D
var weather: Node
var _traffic: Array[CoastTraffic] = []

var _last_garage := 0
var _visit_tick := 0.0
var _save_pending := false
var _sun: DirectionalLight3D
var _headlights: SpotLight3D
var _daylight: RefCounted
var _detail_sky_material := ShaderMaterial.new()
var _detail_sky: Sky
var _standard_sky: Sky
var _stylized_sky: Sky
var _stylized_material := ShaderMaterial.new()
var _forest_panorama: Texture2D
var _last_sky_style := -1

@onready var land: Node3D = $Land


func _ready() -> void:
	super()
	car.collision_mask |= 4
	progress.load_from()
	land.build(route)
	if not get_tree().root.has_meta(&"story_mode"):
		_last_garage = CoastRoute.SITES.size()
		var first := spawn_pose()
		car.transform = first
		car.reset_at(first)
		camera.snap()
	land.stream_at(car.position)
	for index in range(4):
		var driver := CoastTraffic.new()
		var tint: Color = [Color("#b26d41"), Color("#6b8d9b"), Color("#877798"), Color("#d0c5a6")][index]
		driver.configure(land.kit, tint, 55.0 + index * 173.0, 7.2 + float(index) * 0.95)
		add_child(driver)
		land.scenery.place(driver, "street_%d" % index, Vector3.ZERO,
			Vector3(1.79, 1.38, 3.86), 0.0, driver._standard)
		_traffic.append(driver)
	_daylight = ATMOSPHERE.new()
	_sun = $CoastSun
	Preferences.changed.connect(_apply_quality)
	_apply_quality()
	_headlights = SpotLight3D.new()
	_headlights.position = Vector3(0, 0.06, -1.97)
	_headlights.rotation_degrees.x = -6.0
	_headlights.spot_range = 64.0
	_headlights.spot_angle = 35.0
	_headlights.spot_attenuation = 0.9
	_headlights.light_color = Color("#ffe7d1")
	car.add_child(_headlights)
	weather = WEATHER.new()
	add_child(weather)
	_configure_sky()
	weather.configure(self)
	Preferences.changed.connect(_refresh_sky)
	_set_clock()
	weather.refresh()
	_update_progress()
	events = EVENTS.new()
	add_child(events)
	events.configure(self, route)
	$Hud.setup_region(self)
	print_verbose("REDLINE Cinder Coast ready")
	var window := get_tree().root
	if window.has_meta(&"story_mode"):
		window.remove_meta(&"story_mode")
		$Hud.setup_campaign(self)
	elif "--coast-events" in OS.get_cmdline_user_args() and not window.has_meta(&"opened_events"):
		window.set_meta(&"opened_events", true)
		$Hud._events.show_events.call_deferred()


func _physics_process(delta: float) -> void:
	super(delta)
	events.tick(delta)
	land.stream_at(car.position)
	clock_hour = fposmod(clock_hour + delta * 24.0 / 720.0, 24.0)
	_visit_tick += delta
	if _visit_tick >= 0.24:
		_visit_tick = 0.0
		_set_clock()
		weather.tick(0.24)
		_update_progress()


func spawn_pose() -> Transform3D:
	var spawn: Transform3D = route.sites[_last_garage]["pose"]
	if _last_garage == 0:
		spawn.origin = CoastRoute.START
	return spawn


func set_event_traffic(enabled: bool) -> void:
	weather.set_event(not enabled, 1)
	sound.race_intensity = 0.0 if enabled else 1.0
	for driver in _traffic:
		driver.visible = enabled
		driver.set_physics_process(enabled)
		driver.collision_layer = 4 if enabled else 0


func set_story_fog(enabled: bool) -> void:
	set_event_weather(3 if enabled else 1)


func set_event_weather(conditions: int) -> void:
	weather.set_event(events.active(), conditions)


func preview_photo(hour: float, sky: int) -> void:
	clock_hour = hour
	_set_clock()
	weather.preview(sky)


func _reset_car() -> void:
	if events != null and events.active():
		events.retry()
	else:
		super()


func travel_to(index: int) -> bool:
	if events.active() or index < 0 or index >= route.sites.size():
		return false
	var site := route.sites[index]
	if not site["garage"] or not progress.discovered.has(site["id"]):
		return false
	_arrive(index)
	return true


func story_arrival(garage_id: String) -> void:
	for index in range(route.sites.size()):
		var site := route.sites[index]
		if site.id == garage_id and site.garage:
			progress.discovered[garage_id] = true
			_queue_save()
			_arrive(index)
			return


func _arrive(index: int) -> void:
	_last_garage = index
	_reset_car()
	$Hud.notify_discovery("Arriving at " + str(route.sites[index]["name"]))


func _update_progress() -> void:
	district = land.city.district_at(car.position)
	if district.is_empty():
		district = CoastRoute.district_at(car.position.z)
	if car.position.y < -4.0 or car.position.y > 240.0:
		return
	if progress.explore(car.position):
		_queue_save()
	for index in range(route.sites.size()):
		var site := route.sites[index]
		if car.position.distance_to(site["position"]) > 12.0:
			continue
		if bool(site["garage"]):
			_last_garage = index
		if progress.discovered.has(site["id"]):
			continue
		progress.discovered[site["id"]] = true
		$Hud.notify_discovery("Discovered · " + site["name"])
		_queue_save()


func _queue_save() -> void:
	if _save_pending:
		return
	_save_pending = true
	get_tree().create_timer(0.75).timeout.connect(_save)


func _save() -> void:
	_save_pending = false
	if progress.save_to() != OK:
		$Hud.notify_discovery("Discovery saved for this drive")


func _exit_tree() -> void:
	if _save_pending:
		progress.save_to()


func _set_clock() -> void:
	var environment: Environment = $WorldEnvironment.environment
	var style: int = Preferences.values.world_style
	if style != _last_sky_style:
		var skies := [_standard_sky, _stylized_sky, _detail_sky]
		environment.sky = skies[style]
		environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY if style == 2 \
			else Environment.REFLECTION_SOURCE_BG
		_last_sky_style = style
	_daylight.apply(clock_hour, _sun, environment, _standard_sky.sky_material)
	if style == 1:
		_stylized_light(environment)
	elif style == 2:
		var daylight := smoothstep(0.06, 1.1, _sun.light_energy)
		_detail_sky_material.set_shader_parameter("daylight", daylight)
		_detail_sky_material.set_shader_parameter("horizon", _standard_sky.sky_material.sky_horizon_color)
		_detail_sky_material.set_shader_parameter("zenith", _standard_sky.sky_material.sky_top_color)
		environment.ambient_light_energy *= 0.76
	_headlights.light_energy = lerpf(6.4, 0.0, smoothstep(0.08, 0.75, _sun.light_energy))
	_headlights.visible = _headlights.light_energy > 0.01
	var night := _sun.light_energy < 0.55
	land.set_night(night)
	if style == 2:
		land.architecture.set_night(night)


func _configure_sky() -> void:
	var world := $WorldEnvironment as WorldEnvironment
	world.environment = world.environment.duplicate(true)
	_standard_sky = world.environment.sky
	_detail_sky = Sky.new()
	_detail_sky.radiance_size = Sky.RADIANCE_SIZE_128
	_detail_sky.process_mode = Sky.PROCESS_MODE_REALTIME
	_detail_sky_material.shader = preload("res://world/coast/high_detail_sky.gdshader")
	_detail_sky.sky_material = _detail_sky_material
	_stylized_sky = Sky.new()
	_stylized_sky.radiance_size = Sky.RADIANCE_SIZE_64
	_stylized_sky.process_mode = Sky.PROCESS_MODE_REALTIME
	_stylized_material.shader = STYLIZED_SKY
	_stylized_sky.sky_material = _stylized_material
	if ResourceLoader.exists(SCENERY.PANORAMA, "Texture2D"):
		_forest_panorama = load(SCENERY.PANORAMA) as Texture2D
		_stylized_material.set_shader_parameter("forest", _forest_panorama)


func _refresh_sky() -> void:
	_set_clock()
	weather.refresh()


func _stylized_light(environment: Environment) -> void:
	var light := smoothstep(0.06, 0.94, _sun.light_energy)
	var top := Color("#182f50").lerp(Color("#497fb1"), light)
	var edge := Color("#4f496c").lerp(Color("#ffbf8d"), light)
	_stylized_material.set_shader_parameter("zenith", top)
	_stylized_material.set_shader_parameter("horizon", edge)
	var in_forest := car.position.z <= CoastRoute.PINES and car.position.z > CoastRoute.HIGHWAY
	var forest_mix := light * 0.43 if in_forest and _forest_panorama != null else 0.0
	_stylized_material.set_shader_parameter("forest_amount", forest_mix)
	environment.fog_light_color = edge.lerp(Color("#8ca1ba"), 0.60)


func _apply_quality() -> void:
	var quality: int = Preferences.values.quality
	land.set_detail_range(1 if quality == 0 else 2, car.position)
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if quality == 0 \
		else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	_sun.directional_shadow_max_distance = [65.0, 150.0, 190.0][quality]
