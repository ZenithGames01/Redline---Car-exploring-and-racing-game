extends RefCounted

const PACK := "res://assets/low_poly_supplied/scenery.glb"
const PANORAMA := "res://assets/low_poly_supplied/forest.exr"

var enabled := false
var meshes: Dictionary[String, Mesh] = {}
var _standard: Array[Node3D] = []
var _low_poly: Array[Node3D] = []


func load_pack() -> void:
	if not ResourceLoader.exists(PACK, "PackedScene"):
		return
	var scene := load(PACK) as PackedScene
	if scene == null:
		return
	var catalog := scene.instantiate()
	for child in catalog.get_children():
		if child is MeshInstance3D:
			meshes[child.name] = child.mesh
	catalog.free()


func place(parent: Node3D, kind: String, at: Vector3, dimensions: Vector3,
		yaw := 0.0, original: Node3D = null) -> MeshInstance3D:
	var shape: Mesh = meshes.get(kind)
	if shape == null:
		return null
	var model := MeshInstance3D.new()
	model.name = kind
	model.mesh = shape
	model.position = at
	model.scale = dimensions
	model.rotation.y = yaw
	parent.add_child(model)
	track(model, true)
	if original != null:
		track(original, false)
	return model


func track(item: Node3D, low_poly: bool) -> void:
	var group := _low_poly if low_poly else _standard
	group.append(item)
	item.visible = enabled == low_poly


func forget(item: Node3D) -> void:
	_low_poly.erase(item)
	_standard.erase(item)


func set_enabled(value: bool) -> void:
	if enabled == value:
		return
	enabled = value
	for item in _standard:
		item.visible = not enabled
	for item in _low_poly:
		item.visible = enabled
