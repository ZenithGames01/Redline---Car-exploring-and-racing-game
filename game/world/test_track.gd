extends DrivingSession

var station := 0
var _braking_line: Node3D


func _ready() -> void:
	super()
	_braking_line = $TrackBuilder.brake_line
	print_verbose("REDLINE Test Track ready")


func _physics_process(delta: float) -> void:
	super(delta)
	_braking_line.visible = car.braking_line_enabled


func select_station(index: int) -> void:
	station = clampi(index, 0, TrackStations.NAMES.size() - 1)
	_reset_car()


func spawn_pose() -> Transform3D:
	return TrackStations.start_pose(station)
