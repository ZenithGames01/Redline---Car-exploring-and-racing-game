extends RefCounted
## One instanced lantern mesh per visible block. The lenses share one night setting.

var _lamp: ArrayMesh
var _metal := StandardMaterial3D.new()
var _lens := StandardMaterial3D.new()

func _init() -> void:
	_metal.albedo_color = Color("#526167")
	_metal.metallic = 0.48
	_metal.roughness = 0.53
	_lens.albedo_color = Color("#ebdfc5")
	_lens.emission = Color("#ffd7a4")
	_lens.emission_energy_multiplier = 1.5
	var metal := SurfaceTool.new()
	metal.begin(Mesh.PRIMITIVE_TRIANGLES)
	var post := CylinderMesh.new()
	post.radial_segments = 8
	post.rings = 1
	post.height = 5.45
	post.top_radius = 0.055
	post.bottom_radius = 0.105
	metal.append_from(post, 0, Transform3D(Basis.IDENTITY, Vector3.UP * 2.725))
	_box(metal, Vector3(0, 0.14, 0), Vector3(0.31, 0.28, 0.31))
	_box(metal, Vector3(0, 5.36, -0.42), Vector3(0.081, 0.09, 0.91))
	_box(metal, Vector3(0, 5.33, -0.95), Vector3(0.29, 0.13, 0.53))
	metal.set_material(_metal)
	_lamp = metal.commit()
	var light := SurfaceTool.new()
	light.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(light, Vector3(0, 5.251, -0.95), Vector3(0.24, 0.035, 0.44))
	light.set_material(_lens)
	light.commit(_lamp)

func _box(tool: SurfaceTool, at: Vector3, size: Vector3) -> void:
	var box := BoxMesh.new()
	box.size = size
	tool.append_from(box, 0, Transform3D(Basis.IDENTITY, at))

func set_night(enabled: bool) -> void:
	_lens.emission_enabled = enabled

func install(parent: Node3D, poses: Array[Transform3D]) -> void:
	if poses.is_empty():
		return
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.mesh = _lamp
	instances.instance_count = poses.size()
	for i in poses.size():
		instances.set_instance_transform(i, poses[i])
	var display := MultiMeshInstance3D.new()
	display.name = "SidewalkLanterns"
	display.multimesh = instances
	display.visibility_range_end = 230.0
	display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(display)
