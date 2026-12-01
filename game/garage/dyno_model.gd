class_name DynoModel
extends RefCounted

const SAMPLES := 71


static func measure(stats: Dictionary) -> Dictionary:
	var torque := PackedFloat32Array()
	var power := PackedFloat32Array()
	var peak_kw := 0.0
	var peak_nm := 0.0
	var redline: float = stats["rpm_limit"]
	var scale_factor: float = stats["torque_scale"]
	var kind := RedlineCar.induction_type(stats["induction"])
	for index in range(SAMPLES):
		# Sample just before the limiter so the curve shows the usable rev range.
		var rpm := lerpf(RedlineCar.RPM_IDLE, redline - 1.0, float(index) / (SAMPLES - 1))
		var output := RedlineCar.sample_torque(rpm, redline, scale_factor)
		output *= 1.0 + RedlineCar.boost_target(rpm, redline, kind)
		var kw := output * rpm * TAU / 60000.0
		torque.append(output)
		power.append(kw)
		peak_nm = maxf(peak_nm, output)
		peak_kw = maxf(peak_kw, kw)
	return {"torque": torque, "power": power, "kw": peak_kw, "nm": peak_nm, "limit": redline}
