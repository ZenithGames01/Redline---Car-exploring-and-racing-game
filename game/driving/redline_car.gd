class_name RedlineCar
extends RigidBody3D

enum Gearbox { AUTOMATIC, SEQUENTIAL, MANUAL }
enum Layout { REAR, FRONT, ALL }
enum Differential { OPEN, LIMITED_SLIP, LOCKED }
enum Induction { NATURAL, TURBO, SUPERCHARGER }

const RATIOS: Array[float] = [3.08, 2.13, 1.60, 1.23, 1.0, 0.82]
const RPM_IDLE := 950.0
const RPM_LIMIT := 7300.0
const TORQUE_CURVE := [
	Vector2(950, 135), Vector2(2200, 224), Vector2(3800, 295),
	Vector2(5300, 345), Vector2(6200, 328), Vector2(7300, 258),
]

@export_group("Suspension")
@export var ride_height := 0.52
@export var suspension_droop := 0.17
@export var spring_rate := 34000.0
@export var bump_damping := 4800.0
@export var rebound_damping := 5800.0
@export var anti_roll_rate := 7600.0
@export var toe := -0.004
@export var camber := -0.025

@export_group("Tires and Aero")
@export var tire_radius := 0.33
@export var base_grip := 1.16
@export var weather_grip := 1.0
@export var aero_drag := 0.48
@export var aero_downforce := 0.30

@export_group("Drivetrain and Brakes")
@export var gearbox := Gearbox.AUTOMATIC
@export var drive_layout := Layout.REAR
@export var differential := Differential.LIMITED_SLIP
@export var induction := Induction.NATURAL
@export var final_drive := 3.91
@export var front_torque_split := 0.42
@export var brake_bias := 0.62

@export_group("Assists")
@export_range(0.0, 1.0) var realism := 0.40
@export var abs_enabled := true
@export var traction_enabled := true
@export var stability_enabled := true
@export var steering_assist := true
@export var braking_line_enabled := true
@export var damage_enabled := true

var rpm_limit := RPM_LIMIT
var torque_scale := 1.0
var gear_scale := 1.0
var diff_stiffness := 9.0
var brake_force := 3700.0
var wheel_inertia := 2.8
var rough_grip := 0.0
var loose_grip := 0.0
var aero_balance := 0.0

var wheels: Array[TireContact] = [
	TireContact.new(Vector3(-0.82, -0.03, -1.25), true, true),
	TireContact.new(Vector3(0.82, -0.03, -1.25), true, false),
	TireContact.new(Vector3(-0.82, -0.03, 1.23), false, true),
	TireContact.new(Vector3(0.82, -0.03, 1.23), false, false),
]
var controls := DriveInput.new()
var gear := 1
var rpm := RPM_IDLE
var boost := 0.0
var brake_temperature := 22.0
var damage := 0.0
var body_impact := 0.0
var speed := 0.0
var steer_angle := 0.0
var draft_factor := 0.0
var road_weather := "asphalt"

var _shift_delay := 0.0
var _clutch := 0.0
var _reset_pending := false
var _reset_pose := Transform3D.IDENTITY


func _ready() -> void:
	$Visual.fit_collision($Chassis)


func apply_build(stats: Dictionary) -> void:
	mass = stats["mass"]
	base_grip = stats["grip"]
	rough_grip = stats["rough_grip"]
	loose_grip = stats["loose_grip"]
	brake_force = stats["brake_force"]
	brake_bias = stats["brake_bias"]
	aero_drag = stats["aero_drag"]
	aero_downforce = stats["aero_downforce"]
	aero_balance = stats["aero_balance"]
	torque_scale = stats["torque_scale"]
	rpm_limit = stats["rpm_limit"]
	final_drive = stats["final_drive"]
	gear_scale = stats["gear_scale"]
	diff_stiffness = stats["diff_stiffness"]
	wheel_inertia = stats["wheel_inertia"]
	ride_height = stats["ride_height"]
	spring_rate = stats["spring_rate"]
	bump_damping = stats["bump_damping"]
	rebound_damping = stats["rebound_damping"]
	anti_roll_rate = stats["anti_roll_rate"]
	camber = stats["camber"]
	toe = stats["toe"]
	drive_layout = {"rear": Layout.REAR, "front": Layout.FRONT, "all": Layout.ALL}[stats["layout"]]
	induction = induction_type(stats["induction"])
	$Visual.apply_build(stats)
	$Visual.fit_collision($Chassis)


static func induction_type(kind: String) -> Induction:
	return {"natural": Induction.NATURAL, "turbo": Induction.TURBO,
		"supercharger": Induction.SUPERCHARGER}[kind]


func reset_at(pose: Transform3D) -> void:
	_reset_pending = true
	_reset_pose = pose


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if _reset_pending:
		_reset(state)
		return

	var forward := -state.transform.basis.z
	speed = state.linear_velocity.dot(forward)
	_update_steering(state)
	_update_drivetrain(state.step)
	var brake := controls.brake
	if controls.reverse and gear > 0:
		brake = 1.0
	if controls.throttle > 0.1 and gear < 0:
		brake = maxf(brake, controls.throttle)

	_sample_contacts(state)
	_apply_wheels(state, brake)
	_apply_chassis_forces(state)
	_update_damage(state)


func _update_steering(state: PhysicsDirectBodyState3D) -> void:
	var max_angle := lerpf(0.56, 0.51, realism)
	if steering_assist:
		max_angle *= lerpf(1.0, 0.22, smoothstep(8.0, 54.0, absf(speed)))
	var target := controls.steer * max_angle
	var lateral := state.linear_velocity.dot(state.transform.basis.x)
	if steering_assist and absf(speed) > 6.0:
		target += clampf(lateral / absf(speed) * (1.0 - realism) * 0.33, -0.10, 0.10)
	if damage_enabled:
		target += damage * 0.024
	steer_angle = move_toward(steer_angle, target, state.step * 2.3)


func _update_drivetrain(dt: float) -> void:
	_shift_delay = maxf(0.0, _shift_delay - dt)
	var driven_speed := absf(_driven_spin())
	var ratio := absf(_ratio() * final_drive)
	var shaft_rpm := driven_speed * ratio * 60.0 / TAU
	var gas := _throttle_request()
	if _shift_delay == 0.0:
		if gear > 0 and controls.reverse and absf(speed) < 0.9:
			gear = -1
		elif gear < 0 and controls.throttle > 0.1 and absf(speed) < 0.9:
			gear = 1
		elif gear > 0:
			_select_forward_gear(shaft_rpm)

	var slip_rpm := lerpf(RPM_IDLE, 2800.0, gas)
	var target := maxf(shaft_rpm, slip_rpm)
	if gearbox == Gearbox.MANUAL:
		var free_rpm := lerpf(RPM_IDLE, rpm_limit - 250.0, gas)
		target = lerpf(target, free_rpm, controls.clutch)
	rpm = lerpf(rpm, clampf(target, RPM_IDLE, rpm_limit + 350.0), minf(1.0, 13.0 * dt))
	var engagement := clampf(0.48 + absf(speed) * 0.16, 0.0, 1.0)
	if gearbox == Gearbox.MANUAL:
		engagement *= 1.0 - controls.clutch
	_clutch = move_toward(_clutch, 0.0 if _shift_delay > 0.0 else engagement, dt * 11.0)

	match induction:
		Induction.TURBO:
			var pressure := boost_target(rpm, rpm_limit, induction) * gas
			boost = move_toward(boost, pressure, dt * (0.85 if pressure > boost else 2.5))
		Induction.SUPERCHARGER:
			boost = boost_target(rpm, rpm_limit, induction) * gas
		_:
			boost = 0.0


func _select_forward_gear(shaft_rpm: float) -> void:
	var next := gear
	if gearbox == Gearbox.AUTOMATIC:
		if shaft_rpm > rpm_limit - 500.0 and gear < RATIOS.size():
			next += 1
		elif shaft_rpm < 2700.0 and gear > 1:
			next -= 1
	elif gearbox == Gearbox.SEQUENTIAL or controls.clutch >= 0.8:
		next = clampi(gear + controls.shift, 1, RATIOS.size())
	if next != gear:
		gear = next
		_shift_delay = 0.14


func _ratio() -> float:
	return -3.15 if gear < 0 else RATIOS[gear - 1] * gear_scale


func _driven_spin() -> float:
	var front := (wheels[0].spin + wheels[1].spin) * 0.5
	var rear := (wheels[2].spin + wheels[3].spin) * 0.5
	if drive_layout == Layout.FRONT:
		return front
	if drive_layout == Layout.ALL:
		return lerpf(rear, front, front_torque_split)
	return rear


static func boost_target(engine_rpm: float, cap: float, kind: Induction) -> float:
	match kind:
		Induction.TURBO:
			return smoothstep(1600.0, 5300.0, engine_rpm) * 0.50
		Induction.SUPERCHARGER:
			return 0.20 + engine_rpm / cap * 0.14
	return 0.0


func engine_torque(engine_rpm: float) -> float:
	return sample_torque(engine_rpm, rpm_limit, torque_scale)


static func sample_torque(engine_rpm: float, cap: float, scale_factor: float) -> float:
	if engine_rpm >= cap:
		return 0.0
	var curve_rpm := remap(engine_rpm, RPM_IDLE, cap, RPM_IDLE, RPM_LIMIT)
	for index in range(1, TORQUE_CURVE.size()):
		var upper: Vector2 = TORQUE_CURVE[index]
		if curve_rpm <= upper.x:
			var lower: Vector2 = TORQUE_CURVE[index - 1]
			return lerpf(lower.y, upper.y, inverse_lerp(lower.x, upper.x, curve_rpm)) * scale_factor
	return 0.0


func _sample_contacts(state: PhysicsDirectBodyState3D) -> void:
	for wheel in wheels:
		var wheel_toe := toe if wheel.is_left else -toe
		wheel.steer_angle = wheel_toe + (steer_angle if wheel.is_front else 0.0)
		wheel.probe(state, self)

	for left_index in [0, 2]:
		var left := wheels[left_index]
		var right := wheels[left_index + 1]
		if left.touching and right.touching:
			var transfer := (left.travel - right.travel) * anti_roll_rate
			left.load = maxf(0.0, left.load + transfer)
			right.load = maxf(0.0, right.load - transfer)


func _apply_wheels(state: PhysicsDirectBodyState3D, brake: float) -> void:
	var output := _axle_torques()
	var fade := 1.0 - smoothstep(350.0, 840.0, brake_temperature) * 0.38
	brake_temperature += (
		brake * absf(speed) * 1.55 - (brake_temperature - 22.0) * 0.14
	) * state.step
	for index in range(wheels.size()):
		var wheel := wheels[index]
		var bias := brake_bias if wheel.is_front else 1.0 - brake_bias
		var abs_factor := 1.0
		if abs_enabled and absf(speed) > 3.0:
			abs_factor = lerpf(1.0, 0.40, smoothstep(0.12, 0.46, absf(wheel.slip_ratio)))
		var braking := brake * brake_force * bias * fade * abs_factor
		var drive_torque := output[index]
		if not wheel.is_front:
			braking += controls.handbrake * brake_force * 0.82
			drive_torque *= 1.0 - controls.handbrake
		wheel.step(state, self, drive_torque, braking)


func _throttle_request() -> float:
	if gear < 0:
		return float(controls.reverse and controls.throttle < 0.1) * (1.0 - controls.brake)
	return controls.throttle * float(not controls.reverse) * (1.0 - controls.brake)


func _axle_torques() -> Array[float]:
	var throttle := _throttle_request()
	if gear < 0:
		throttle *= 1.0 - smoothstep(7.0, 12.0, absf(speed))
	if traction_enabled:
		var loss := smoothstep(0.19, 0.68, _peak_driven_slip()) * lerpf(0.82, 0.38, realism)
		throttle *= 1.0 - loss

	var crank_torque := engine_torque(rpm) * (1.0 + boost) * throttle
	if damage_enabled:
		crank_torque *= 1.0 - damage * 0.40
	var torque := crank_torque * _ratio() * final_drive * _clutch * 0.88
	var front_split := front_torque_split
	if drive_layout == Layout.FRONT:
		front_split = 1.0
	elif drive_layout == Layout.REAR:
		front_split = 0.0
	var front := _split_axle(0, torque * front_split, front_split)
	var rear := _split_axle(2, torque * (1.0 - front_split), 1.0 - front_split)
	return [front.x, front.y, rear.x, rear.y]


func _split_axle(index: int, torque: float, powered: float) -> Vector2:
	var lock := 0.0
	if powered > 0.0 and differential != Differential.OPEN:
		var stiffness := diff_stiffness if differential == Differential.LIMITED_SLIP else 95.0
		lock = clampf((wheels[index].spin - wheels[index + 1].spin) * stiffness, -430.0, 430.0)
	return Vector2(torque * 0.5 - lock, torque * 0.5 + lock)


func _peak_driven_slip() -> float:
	var peak := 0.0
	for wheel in wheels:
		if drive_layout == Layout.FRONT and not wheel.is_front:
			continue
		if drive_layout == Layout.REAR and wheel.is_front:
			continue
		if wheel.touching:
			peak = maxf(peak, absf(wheel.slip_ratio))
	return peak


func _apply_chassis_forces(state: PhysicsDirectBodyState3D) -> void:
	var velocity := state.linear_velocity
	state.apply_central_force(-velocity * velocity.length() * aero_drag * (1.0 - draft_factor))
	var aero_offset := state.transform.basis * Vector3(0, 0, -aero_balance * 2.0)
	var downforce := Vector3.DOWN * speed * speed * aero_downforce
	state.apply_central_force(downforce)
	state.apply_torque(aero_offset.cross(downforce))
	var planted := 0
	for wheel in wheels:
		planted += int(wheel.touching)
	if stability_enabled and planted >= 2 and absf(speed) > 4.0:
		var yaw := state.angular_velocity.dot(state.transform.basis.y)
		var expected := -tan(steer_angle) * speed / 2.48
		var correction := clampf(expected - yaw, -0.56, 0.56) * lerpf(680.0, 250.0, realism)
		state.apply_torque(state.transform.basis.y * correction)


func _update_damage(state: PhysicsDirectBodyState3D) -> void:
	body_impact = 0.0
	for index in range(state.get_contact_count()):
		var impulse := state.get_contact_impulse(index).length()
		body_impact = maxf(body_impact, impulse)
		if damage_enabled:
			damage = minf(1.0, damage + maxf(impulse - 4200.0, 0.0) / 36000.0)


func _reset(state: PhysicsDirectBodyState3D) -> void:
	_reset_pending = false
	state.transform = _reset_pose
	state.linear_velocity = Vector3.ZERO
	state.angular_velocity = Vector3.ZERO
	gear = 1
	rpm = RPM_IDLE
	damage = 0.0
	body_impact = 0.0
	speed = 0.0
	boost = 0.0
	brake_temperature = 22.0
	_clutch = 0.0
	_shift_delay = 0.0
	steer_angle = 0.0
	for wheel in wheels:
		wheel.spin = 0.0
		wheel.temperature = 22.0
		wheel.wear = 0.0
		wheel.slip_ratio = 0.0
		wheel.slip_angle = 0.0
	reset_physics_interpolation()
