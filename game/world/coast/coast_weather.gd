extends Node

enum Weather { DYNAMIC, CLEAR, RAIN, FOG, SNOW }

const PRECIPITATION := preload("res://world/coast/precipitation.gdshader")
const FOG_DENSITY := [0.00083, 0.00083, 0.0045, 0.013, 0.0075]
const WEATHER_SECONDS := 180.0

var coast: Node3D
var mode := Weather.CLEAR
var age := 0.0
var _event_weather := Weather.CLEAR
var _closed := false
var _photo := Weather.DYNAMIC
var _flakes: ColorRect
var _effect := ShaderMaterial.new()
var _previous := -1
var _last_style := -1


func configure(session: Node3D) -> void:
	coast = session
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	_flakes = ColorRect.new()
	layer.add_child(_flakes)
	_flakes.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flakes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_effect.shader = PRECIPITATION
	_flakes.material = _effect
	Preferences.changed.connect(refresh)
	refresh()


func tick(delta: float) -> void:
	if not _closed:
		age += delta
	refresh()


func set_event(weather_locked: bool, conditions: int) -> void:
	_closed = weather_locked
	_event_weather = conditions as Weather
	refresh()


func preview(value: int) -> void:
	_photo = value
	refresh()


func refresh() -> void:
	mode = _resolved()
	var rain := mode == Weather.RAIN
	var snow := mode == Weather.SNOW
	var density: float = FOG_DENSITY[mode]
	var env := coast.get_node("WorldEnvironment") as WorldEnvironment
	env.environment.fog_density = density
	if mode != Weather.CLEAR:
		var tint := Color("#a8b3be") if mode == Weather.FOG else Color("#788fa9")
		env.environment.fog_light_color = env.environment.fog_light_color.lerp(tint, 0.46)
	var style: int = Preferences.values.world_style
	if mode == _previous and style == _last_style:
		return
	_previous = mode
	_last_style = style
	var material: StandardMaterial3D = coast.land.kit.material(CoastRoads.ASPHALT)
	material.roughness = 0.24 if rain else 0.87
	material.metallic = 0.24 if rain else 0.0
	var asphalt := Color("#455260") if style == 1 else CoastRoads.ASPHALT
	material.albedo_color = Color("#656e7c") if snow else asphalt
	coast.land.kit.style_asphalt(style == 2, rain, snow)
	coast.land.city.set_weather(rain, snow)
	coast._detail_sky_material.set_shader_parameter("overcast", 0.82 if rain or snow else 0.26)
	coast.car.road_weather = "snow" if snow else ("wet_asphalt" if rain else "asphalt")
	coast.sound.rain = 1.0 if rain else 0.0
	_flakes.visible = rain or snow
	_effect.set_shader_parameter("intensity", 1.0 if rain or snow else 0.0)
	_effect.set_shader_parameter("snowfall", snow)


func _resolved() -> Weather:
	if _photo != Weather.DYNAMIC:
		return _photo as Weather
	if _closed:
		return _event_weather
	var selected: int = Preferences.values.weather
	if selected != Weather.DYNAMIC:
		return selected as Weather
	var cycle := posmod(floori(age / WEATHER_SECONDS), 4)
	if cycle == 3 and coast.car.position.y >= 90.0:
		return Weather.SNOW
	return [Weather.CLEAR, Weather.RAIN, Weather.FOG, Weather.CLEAR][cycle]
