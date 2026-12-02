class_name TireContact
extends RefCounted

const REFERENCE_LOAD := 3020.0

var mount: Vector3
var is_front: bool
var is_left: bool
var touching := false
var normal := Vector3.UP
var point := Vector3.ZERO
var travel := 0.0
var load := 0.0
var slip_ratio := 0.0
var slip_angle := 0.0
var temperature := 22.0
var wear := 0.0
var spin := 0.0
var rolling_angle := 0.0
var surface := "asphalt"
var grip := 0.0
var steer_angle := 0.0


func _init(position: Vector3, front: bool, left: bool) -> void:
	mount = position
	is_front = front
	is_left = left


func probe(state: PhysicsDirectBodyState3D, car: RedlineCar) -> void:
	var axis := state.transform.basis.y
	var origin := state.transform * mount
	var reach := car.ride_height + car.tire_radius + car.suspension_droop
	var ray := PhysicsRayQueryParameters3D.create(origin, origin - axis * reach, 1, [car.get_rid()])
	var hit := state.get_space_state().intersect_ray(ray)
	touching = not hit.is_empty()
	load = 0.0
	travel = -car.suspension_droop
	if not touching:
		return

	point = hit.position
	normal = hit.normal
	surface = hit.collider.get_meta(&"surface", "asphalt")
	if surface == "asphalt":
		surface = car.road_weather
	elif surface == "gravel":
		if car.road_weather == "wet_asphalt":
			surface = "mud"
		elif car.road_weather == "snow":
			surface = "snow"
	travel = car.ride_height - (origin.distance_to(point) - car.tire_radius)
	var speed := velocity_at(state).dot(axis)
	var damping := car.bump_damping if speed < 0.0 else car.rebound_damping
	load = clampf(travel * car.spring_rate - speed * damping, 0.0, 16000.0)


func step(
	state: PhysicsDirectBodyState3D, car: RedlineCar, drive_torque: float, brake_torque: float
) -> void:
	var dt := state.step
	spin += drive_torque / car.wheel_inertia * dt
	spin = move_toward(spin, 0.0, brake_torque / car.wheel_inertia * dt)
	if touching and load > 0.0:
		_apply_contact(state, car)
	else:
		slip_ratio = 0.0
		slip_angle = 0.0
		grip = 0.0
		spin = move_toward(spin, 0.0, dt * 0.7)

	rolling_angle = fposmod(rolling_angle + spin * dt, TAU)
	var work := absf(slip_ratio) + absf(slip_angle) * 2.0
	temperature = clampf(
		temperature + (work * 28.0 - (temperature - 22.0) * 0.07) * dt, 22.0, 160.0
	)
	wear = minf(1.0, wear + work * dt * 0.00022)


func _apply_contact(state: PhysicsDirectBodyState3D, car: RedlineCar) -> void:
	var chassis_forward := -state.transform.basis.z
	var steered := chassis_forward.rotated(state.transform.basis.y, -steer_angle)
	var forward := steered.slide(normal).normalized()
	var right := forward.cross(normal).normalized()
	var velocity := velocity_at(state)
	var longitudinal := velocity.dot(forward)
	var lateral := velocity.dot(right)
	var slip_speed := spin * car.tire_radius - longitudinal
	slip_ratio = clampf(slip_speed / maxf(absf(longitudinal), 4.0), -3.0, 3.0)
	slip_angle = atan2(lateral, maxf(absf(longitudinal), 2.0))

	var load_factor := pow(maxf(0.25, load / REFERENCE_LOAD), -0.11)
	var thermal := 1.0 - clampf(absf(temperature - 65.0) / 520.0, 0.0, 0.2)
	var multiplier: float = TrackSurface.GRIP[surface]
	if surface in ["gravel", "dirt", "mud", "sand"]:
		multiplier += car.rough_grip
	elif surface in ["snow", "ice"]:
		multiplier += car.loose_grip
	grip = car.base_grip * multiplier * load_factor * thermal
	grip *= (1.0 - wear * 0.25) * car.weather_grip

	var max_force := grip * load
	var camber_thrust := car.camber * (-1.0 if is_left else 1.0) * 0.18
	var demand := Vector2(slip_ratio / 0.13, (-slip_angle + camber_thrust) / 0.12)
	var brush := demand / sqrt(1.0 + demand.length_squared()) * max_force
	# A force beyond this limit would reverse wheel slip in a single step.
	var spin_limit := absf(slip_speed) * car.wheel_inertia / (car.tire_radius ** 2 * state.step)
	var force_long := clampf(brush.x, -spin_limit, spin_limit)
	spin -= force_long * car.tire_radius / car.wheel_inertia * state.step
	var rolling: float = clampf(longitudinal * 1.8, -1.0, 1.0) * TrackSurface.DRAG[surface] * load
	var force := normal * load + forward * (force_long - rolling) + right * brush.y
	state.apply_force(force, point - state.transform.origin)


func velocity_at(state: PhysicsDirectBodyState3D) -> Vector3:
	var center := state.transform * state.center_of_mass_local
	return state.linear_velocity + state.angular_velocity.cross(point - center)
