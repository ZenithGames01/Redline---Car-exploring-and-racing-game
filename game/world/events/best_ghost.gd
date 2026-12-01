extends Node3D

const CAR := preload("res://driving/ignition_car.tscn")

var _frames: Array[Transform3D] = []


func configure(id: String, frames: Array[Transform3D], catalog: CarCatalog) -> void:
	_frames = frames
	var model: RedlineCar = CAR.instantiate()
	model.freeze = true
	model.collision_layer = 0
	model.collision_mask = 0
	add_child(model)
	model.apply_build(catalog.stats_for(id))

	var tint := StandardMaterial3D.new()
	tint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tint.albedo_color = Color("#83dfef63")
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = tint
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	seek(0.0, false)


func seek(seconds: float, underway: bool = true) -> void:
	var frame := seconds / EventRecords.SAMPLE_INTERVAL
	visible = underway and frame < _frames.size() - 1
	if visible:
		var index := floori(frame)
		transform = _frames[index].interpolate_with(_frames[index + 1], frame - index)
