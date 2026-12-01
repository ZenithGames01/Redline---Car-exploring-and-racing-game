class_name DriftScore
extends RefCounted

const GRACE_SECONDS := 0.85

var score := 0.0
var chain := 0.0
var multiplier := 1
var _grace := 0.0


func sample(delta: float, speed: float, angle: float, eligible: bool) -> void:
	if eligible and speed >= 7.0 and angle >= 8.0 and angle <= 60.0:
		chain += delta
		multiplier = mini(4, 1 + floori(chain / 1.75))
		_grace = GRACE_SECONDS
		var style := smoothstep(8.0, 38.0, angle)
		var pace := smoothstep(7.0, 24.0, speed)
		score += delta * (95.0 + 420.0 * style) * (0.45 + 0.55 * pace) * multiplier
	else:
		_grace = maxf(0.0, _grace - delta)
		if _grace <= 0.0:
			chain = 0.0
			multiplier = 1
