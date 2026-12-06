class_name CoastKit
extends RefCounted

const ASPHALT := Color("#323945")
const DETAIL_ASPHALT := preload("res://world/coast/high_detail_asphalt.gdshader")

var _roads: Array[MeshInstance3D] = []
var _detail_road: ShaderMaterial
var _materials: Dictionary[Color, StandardMaterial3D] = {}


func material(tint: Color) -> StandardMaterial3D:
	if not _materials.has(tint):
		var finish := StandardMaterial3D.new()
		finish.albedo_color = tint
		finish.roughness = 0.87
		_materials[tint] = finish
	return _materials[tint]


func block(parent: Node, size: Vector3, center: Vector3, tint: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var item := MeshInstance3D.new()
	item.position = center
	item.mesh = mesh
	item.material_override = material(tint)
	_track_road(item, tint)
	parent.add_child(item)
	return item


func solid(parent: Node, size: Vector3, center: Vector3, tint: Color) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = center
	parent.add_child(body)
	block(body, size, Vector3.ZERO, tint)
	var shape := CollisionShape3D.new()
	var bounds := BoxShape3D.new()
	bounds.size = size
	shape.shape = bounds
	body.add_child(shape)
	return body


func surface(parent: Node, mesh: ArrayMesh, tint: Color, kind := "") -> void:
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = material(tint)
	_track_road(visual, tint)
	parent.add_child(visual)
	if not kind.is_empty():
		var body := StaticBody3D.new()
		body.set_meta("surface", kind)
		var shape := CollisionShape3D.new()
		shape.shape = mesh.create_trimesh_shape()
		body.add_child(shape)
		parent.add_child(body)


func style_asphalt(high: bool, wet: bool, snowy: bool) -> void:
	if high:
		if _detail_road == null:
			_detail_road = ShaderMaterial.new()
			_detail_road.shader = DETAIL_ASPHALT
		_detail_road.set_shader_parameter("wetness", float(wet))
		_detail_road.set_shader_parameter("snow", float(snowy))
	var finish: Material = _detail_road if high else material(ASPHALT)
	for road in _roads:
		if is_instance_valid(road):
			road.material_override = finish


func _track_road(item: MeshInstance3D, tint: Color) -> void:
	if tint == ASPHALT:
		_roads.append(item)


func sign(parent: Node, text: String, center: Vector3, width: float, tint: Color) -> void:
	block(parent, Vector3(0.2, 3.2, 0.2), center + Vector3.UP * 1.6, Color("#343e4a"))
	block(parent, Vector3(width, 1.1, 0.19), center + Vector3.UP * 2.8, tint)
	for side in [-1, 1]:
		var label := Label3D.new()
		label.text = text
		label.double_sided = false
		label.font_size = 64
		var text_width := ThemeDB.fallback_font.get_string_size(
			text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.font_size).x
		label.pixel_size = minf(0.009, (width - 0.36) / maxf(1.0, text_width))
		label.outline_size = 4
		label.rotation.y = PI if side < 0 else 0.0
		label.position = center + Vector3(0, 2.8, side * 0.105)
		parent.add_child(label)
