extends RefCounted

const FACADE := preload("res://world/coast/harbor_facade.gdshader")

var _kit: CoastKit
var _materials: Array[ShaderMaterial] = []
var _groups: Array[Node3D] = []
var _originals: Dictionary[Node3D, bool] = {}
var _night := false


func build_lot(parent: Node3D, original: Node3D, kit: CoastKit, center: Vector3,
		bounds: Vector3, paint: Color, has_low: bool) -> void:
	_kit = kit
	var group := Node3D.new()
	group.name = "HighPolyFacade"
	parent.add_child(group)
	_groups.append(group)
	_originals[original] = has_low
	var half := bounds * 0.5
	var slate := Color("#39434c")
	var metal := Color("#606d76")
	var floors := maxf(2.0, roundf(bounds.y / 3.5))
	var bays := 5.0 if bounds.y < 18.0 else 8.0
	for direction in [-1, 1]:
		var facing := float(direction)
		var offset := 0.04
		_window_wall(group, center + Vector3(0, 0, facing * (half.z + offset)),
			Vector2(bounds.x, bounds.y), 0.0 if direction > 0 else PI, Vector2(bays, floors), paint)
		_window_wall(group, center + Vector3(facing * (half.x + offset), 0, 0),
			Vector2(bounds.z, bounds.y), facing * PI / 2.0,
			Vector2(roundf(bounds.z / 3.0), floors), paint)
	_kit.block(group, Vector3(bounds.x + 0.36, 0.31, bounds.z + 0.36),
		center + Vector3.UP * half.y, metal)
	_kit.block(group, Vector3(bounds.x * 0.62, 1.85, bounds.z * 0.62),
		center + Vector3.UP * (half.y + 0.92), slate)
	_kit.block(group, Vector3(4.4, 0.32, 1.4),
		center + Vector3(0.0, 3.1 - half.y, half.z + 0.38), metal)
	_kit.block(group, Vector3(2.4, 2.8, 0.09),
		center + Vector3(0.0, 1.45 - half.y, half.z + 0.08), Color("#233945"))
	if bounds.y > 24.0:
		for side in [-1, 1]:
			_kit.block(group, Vector3(0.25, bounds.y, 0.35),
				center + Vector3(side * half.x * 0.74, 0.0, half.z + 0.08), metal)
		_kit.block(group, Vector3(0.17, 2.9, 0.17),
			center + Vector3.UP * (half.y + 3.18), metal)
	else:
		for side in [-1, 1]:
			_kit.block(group, Vector3(0.24, 3.1, 0.24),
				center + Vector3(side * 2.03, 1.55 - half.y, half.z + 0.93), slate)


func show_style(high: bool, low: bool) -> void:
	for group in _groups:
		group.visible = high
	for original in _originals:
		original.visible = not high and not (low and _originals[original])


func set_night(active: bool) -> void:
	if active == _night:
		return
	_night = active
	for material in _materials:
		material.set_shader_parameter("window_glow", 1.0 if active else 0.0)


func _window_wall(group: Node3D, at: Vector3, dimensions: Vector2, yaw: float,
		grid: Vector2, paint: Color) -> void:
	var facade := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.orientation = PlaneMesh.FACE_Z
	plane.size = dimensions
	facade.position = at
	facade.rotation.y = yaw
	facade.mesh = plane
	var material := ShaderMaterial.new()
	material.shader = FACADE
	material.set_shader_parameter("wall_color", paint.lightened(0.28))
	material.set_shader_parameter("grid", grid)
	material.set_shader_parameter("variation", absf(at.x + at.z))
	facade.material_override = material
	_materials.append(material)
	group.add_child(facade)
