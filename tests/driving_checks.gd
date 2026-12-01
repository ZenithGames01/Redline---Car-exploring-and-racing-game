extends SceneTree

const CAR := preload("res://driving/ignition_car.tscn")
const START := Vector3(0, 0.83, 0)
const HZ := 120
const GRAVITY := 9.81

var _car: RedlineCar
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var floor_body := StaticBody3D.new()
	floor_body.position.y = -1.0
	floor_body.set_meta(&"surface", "asphalt")
	var shape := BoxShape3D.new()
	shape.size = Vector3(800, 2, 14000)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	floor_body.add_child(collider)
	root.add_child(floor_body)
	_car = CAR.instantiate() as RedlineCar
	_car.position = START
	root.add_child(_car)
	await _ticks(HZ)

	_check("120 Hz fixed step", Engine.physics_ticks_per_second == HZ)
	_check("four loaded contacts at rest", _loaded_count() == 4)
	await _drag_and_braking()
	await _terminal_speed()
	await _skidpad()
	await _extreme_inputs()
	print("Driving checks finished with %d failure(s)" % _failures)
	quit(int(_failures > 0))


func _drag_and_braking() -> void:
	_car.controls.throttle = 1.0
	var ticks := 0
	while _car.speed < 100.0 / 3.6 and ticks < HZ * 12:
		await physics_frame
		ticks += 1
	var elapsed := float(ticks) / HZ
	_check("0–100 km/h %.2f s" % elapsed, elapsed >= 5.0 and elapsed <= 9.0)
	var start := _car.position
	_car.controls.throttle = 0.0
	_car.controls.brake = 1.0
	ticks = 0
	while _car.linear_velocity.length() > 0.25 and ticks < HZ * 8:
		await physics_frame
		ticks += 1
	var distance := Plane(Vector3.UP, 0).project(_car.position - start).length()
	_check("100–0 km/h %.2f m" % distance, distance >= 30.0 and distance <= 52.0)
	_check("vehicle stopped under braking", _car.linear_velocity.length() <= 0.25)


func _terminal_speed() -> void:
	await _reset()
	_car.controls.throttle = 1.0
	await _ticks(HZ * 65)
	var prior := _car.speed * 3.6
	await _ticks(HZ * 5)
	var speed := _car.speed * 3.6
	_check(
		"terminal speed %.2f km/h, changed %.2f km/h in last 5 s" % [speed, speed - prior],
		speed >= 185.0 and speed <= 255.0 and absf(speed - prior) < 1.5
	)
	_check("car stays near its starting centerline", absf(_car.position.x) < 2.0)


func _skidpad() -> void:
	await _reset()
	const RADIUS := 26.0
	var center := Vector3(RADIUS, 0, 0)
	var previous := _car.linear_velocity
	var g_total := 0.0
	var radial_error := 0.0
	for tick in range(HZ * 14):
		var inward := (center - _car.position).slide(Vector3.UP)
		var error := inward.length() - RADIUS
		inward = inward.normalized()
		var tangent := Vector3.UP.cross(inward)
		var target := (tangent + inward * clampf(error / 7.0, -0.75, 0.75)).normalized()
		var forward := -_car.basis.z.slide(Vector3.UP).normalized()
		var heading_error := -forward.signed_angle_to(target, Vector3.UP)
		_car.controls.steer = clampf(0.32 + heading_error * 2.8, -1.0, 1.0)
		_car.controls.throttle = clampf((15.2 - _car.speed) * 0.29 + 0.22, 0.0, 1.0)
		_car.controls.brake = clampf((_car.speed - 16.0) * 0.45, 0.0, 1.0)
		await physics_frame
		var velocity := _car.linear_velocity
		if tick >= HZ * 8:
			g_total += (velocity - previous).dot(inward) * HZ / GRAVITY
			radial_error += absf(error)
		previous = velocity
	var sustained := g_total / (HZ * 6)
	var mean_error := radial_error / (HZ * 6)
	_check(
		"26 m skidpad %.3f g sustained (%.2f m average path error)" % [sustained, mean_error],
		sustained >= 0.72 and sustained <= 1.12 and mean_error < 3.5
	)


func _extreme_inputs() -> void:
	await _reset(Vector3(0, 3.5, 0))
	_car.linear_velocity = Vector3(0, 5.0, -35.0)
	for tick in range(HZ * 12):
		_car.controls.throttle = 1.0
		_car.controls.brake = 1.0 if tick % 180 >= 125 else 0.0
		_car.controls.steer = -1.0 if tick % 120 >= 60 else 1.0
		await physics_frame
		if not _finite_car():
			_check("finite extreme-input and airborne run at tick %d" % tick, false)
			return
	_check("1440 finite physics ticks with jump landing and extreme inputs", true)


func _finite_car() -> bool:
	return (
		_car.transform.is_finite() and _car.linear_velocity.is_finite()
		and _car.angular_velocity.is_finite() and is_finite(_car.rpm)
		and _car.linear_velocity.length() < 110.0 and _car.position.y > -2.0
	)


func _loaded_count() -> int:
	var count := 0
	for wheel in _car.wheels:
		count += int(wheel.touching and wheel.load > 0.0)
	return count


func _reset(position: Vector3 = START) -> void:
	_car.controls = DriveInput.new()
	_car.reset_at(Transform3D(Basis.IDENTITY, position))
	await _ticks(HZ if position == START else 3)


func _ticks(count: int) -> void:
	for tick in range(count):
		await physics_frame


func _check(label: String, passed: bool) -> void:
	print(("%s " % ("PASS" if passed else "FAIL")) + label)
	_failures += int(not passed)
