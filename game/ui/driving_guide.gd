extends VBoxContainer

const STEPS := [
	["Get moving", "Use throttle to reach 30 km/h."],
	["Turn in", "Steer on the open practice pavement while you’re moving."],
	["Slow down", "Use the brake to come to a stop."],
	["Change view", "Cycle the camera to try another driving view."],
	["Back to Third Person", "Use the Third Person shortcut to return behind the car."],
	["Try a practice station", "Open the pause menu and select a station to keep practicing."],
]

var active := false
var _step := 0
var _car: RedlineCar
var _camera: Camera3D
var _title: Label
var _hint: Label
var _button: Button
var _braked := false


func configure(car: RedlineCar, camera: Camera3D) -> void:
	_car = car
	_camera = camera
	_title = Label.new()
	_title.add_theme_color_override("font_color", Color("#83ead7"))
	_title.add_theme_font_size_override("font_size", 20)
	add_child(_title)
	_hint = Label.new()
	_hint.custom_minimum_size.x = 320
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_hint)
	_button = Button.new()
	_button.text = "Skip tutorial"
	_button.pressed.connect(finish)
	add_child(_button)
	if not Preferences.values.tutorial_done:
		start()
	else:
		hide()


func start() -> void:
	active = true
	_step = 0
	_braked = false
	_update()
	show()


func station_used() -> void:
	if active and _step == 5:
		finish()


func finish() -> void:
	active = false
	hide()
	Preferences.change("tutorial_done", true)


func _physics_process(_delta: float) -> void:
	if not active or get_tree().paused:
		return
	match _step:
		0:
			if _car.speed >= 8.33:
				_advance()
		1:
			if _car.speed > 4.0 and absf(_car.steer_angle) > 0.06:
				_advance()
		2:
			_braked = _braked or _car.controls.brake > 0.22
			if _braked and absf(_car.speed) < 1.1:
				_advance()
		3:
			if _camera.mode != _camera.THIRD_PERSON:
				_advance()
		4:
			if _camera.mode == _camera.THIRD_PERSON:
				_advance()


func _advance() -> void:
	_step += 1
	_update()


func _update() -> void:
	_title.text = STEPS[_step][0]
	_hint.text = STEPS[_step][1]
