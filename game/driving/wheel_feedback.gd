class_name WheelFeedback
extends RefCounted

const PORT := 34379
const UPDATE_INTERVAL := 0.025

var _peer: PacketPeerUDP
var _elapsed := 0.0
var _active := false


func _init() -> void:
	if OS.get_name() == "Linux" and "--wheel-feedback" in OS.get_cmdline_user_args():
		_peer = PacketPeerUDP.new()
		_peer.set_dest_address("127.0.0.1", PORT)


func update(car: RedlineCar, delta: float, focused: bool) -> void:
	if _peer == null:
		return
	if not focused:
		stop()
		return
	_elapsed += delta
	if _elapsed < UPDATE_INTERVAL:
		return
	_elapsed = 0.0
	var strength := force_sample(car)
	_send(roundi(strength * 100.0))
	_active = true


func stop() -> void:
	if _active:
		_send(0)
		_active = false


static func force_sample(car: RedlineCar) -> float:
	if absf(car.speed) < 2.0:
		return 0.0
	var aligning := 0.0
	# Slip angle builds aligning torque until the tread loses its grip.
	for wheel in car.wheels.slice(0, 2):
		if not wheel.touching or wheel.load <= 0.0:
			continue
		var trail := 1.0 - smoothstep(0.12, 0.48, absf(wheel.slip_angle))
		aligning += wheel.slip_angle * trail * wheel.grip * wheel.load / 6500.0

	if not is_finite(aligning):
		return 0.0
	return clampf(aligning * 7.0, -1.0, 1.0)


func _send(value: int) -> void:
	_peer.put_packet(PackedByteArray([82, 76, 1, value + 100]))
