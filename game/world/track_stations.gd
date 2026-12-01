class_name TrackStations
extends RefCounted

const BANK_CENTER := Vector3(-67, 0, -129)
const BANK_INNER := 28.0
const BANK_OUTER := 41.0
const BANK_RISE := 2.68

const NAMES := [
	"Acceleration & braking", "Skidpad", "Slalom", "Banked turn", "Jump", "Surface road",
]
const LOCATIONS := [
	Vector3(0, 0.83, 8),
	Vector3(53, 0.83, -48),
	Vector3(119, 0.83, 16),
	Vector3(-32.5, 2.10, -129),
	Vector3(103, 0.83, -79),
	Vector3(76, 0.83, -141),
]


static func start_pose(index: int) -> Transform3D:
	var orientation := Basis.IDENTITY
	if index == 3:
		# The east side of the ring slopes up toward the runway.
		orientation = Basis(Vector3.FORWARD, -atan(BANK_RISE / (BANK_OUTER - BANK_INNER)))
	return Transform3D(orientation, LOCATIONS[index])
