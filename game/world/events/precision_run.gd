class_name PrecisionRun
extends RefCounted

const PARKING_HOLD := 1.5

var parking_hold := 0.0
var parking_score := 0.0
var energy := 0.0
var speeding := 0.0
var off_road := 0.0


func park(delta: float, bay: Transform3D, body: Transform3D, speed: float) -> bool:
	var forward := -body.basis.z.slide(Vector3.UP).normalized()
	var direction := -bay.basis.z
	var offset := bay.affine_inverse() * body.origin
	var angle := absf(rad_to_deg(direction.angle_to(forward)))
	# Measure a common parked envelope for every car in the playable roster.
	var yaw := deg_to_rad(angle)
	var reach_x := absf(cos(yaw)) * 1.0 + absf(sin(yaw)) * 2.3
	var reach_z := absf(sin(yaw)) * 1.0 + absf(cos(yaw)) * 2.3
	var fits := absf(offset.x) + reach_x <= CoastEvent.PARKING_SIZE.x * 0.5 \
		and absf(offset.z) + reach_z <= CoastEvent.PARKING_SIZE.y * 0.5
	if not fits or absf(offset.y - 0.5) > 0.75 or angle > 16.0 or speed > 0.32:
		parking_hold = 0.0
		parking_score = 0.0
		return false
	parking_hold += delta
	parking_score = clampf(100.0 - 17.0 * absf(offset.x) - 8.0 * absf(offset.z) - angle, 0, 100)
	return parking_hold >= PARKING_HOLD


func sample_eco(delta: float, throttle: float, engine_load: float, speed: float,
		on_road: bool) -> void:
	# Challenge units are derived from driving inputs, independent of car and upgrades.
	energy += delta * (0.28 + throttle * (0.83 + engine_load * 1.25))
	speeding += delta * maxf(0.0, speed * 3.6 - CoastEvent.ECO_LIMIT - 1.0)
	if not on_road:
		off_road += delta


func economy(elapsed: float) -> float:
	return clampf(100.0 - use_penalty() - delay_penalty(elapsed) - route_penalty(), 0, 100)


func use_penalty() -> float:
	return maxf(0.0, energy - 21.0) * 1.35


func delay_penalty(elapsed: float) -> float:
	return maxf(0.0, elapsed - CoastEvent.ECO_BUDGET) * 1.8


func route_penalty() -> float:
	return speeding * 0.20 + off_road * 5.0
