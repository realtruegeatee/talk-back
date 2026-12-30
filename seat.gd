extends Node3D

const World = preload("res://world_assets.gd")

var kind := "bench"
var occupants: Array = [null, null]


func _ready() -> void:
	add_to_group("seats")
	match kind:
		"cafe":
			World.instance(self, "table", Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.12)), 70.0)
			for x in [-0.72, 0.72]:
				World.instance(self, "chair", Transform3D(Basis.IDENTITY, Vector3(x, 0, 0.0)), 70.0)
			World.solid(self, AABB(Vector3(-0.3, 0, -0.15), Vector3(0.6, 0.72, 0.55)), "street_props")
		_:
			World.instance(self, "bench", Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.04)), 70.0)
			World.solid(self, AABB(Vector3(-0.85, 0, -0.35), Vector3(1.7, 0.85, 0.5)), "street_props")
	if kind == "bus stop":
		_shelter()


func _shelter() -> void:
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.09, 0.10, 0.11)
	metal.metallic = 0.6
	metal.roughness = 0.4
	var pane := StandardMaterial3D.new()
	pane.albedo_color = Color(0.75, 0.86, 0.88, 0.16)
	pane.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pane.roughness = 0.05
	pane.cull_mode = BaseMaterial3D.CULL_DISABLED
	for part in [
		[Vector3(3.4, 0.07, 1.5), Vector3(0, 2.45, 0.2), metal], [Vector3(0.07, 2.45, 0.07), Vector3(-1.62, 1.22, -0.48), metal], [Vector3(0.07, 2.45, 0.07), Vector3(1.62, 1.22, -0.48), metal],
		[Vector3(3.2, 2.0, 0.015), Vector3(0, 1.3, -0.48), pane], [Vector3(0.05, 2.0, 0.6), Vector3(1.62, 1.35, -0.15), metal]
	]:
		var node := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = part[0]
		box.material = part[2]
		node.mesh = box
		node.position = part[1]
		node.visibility_range_end = 80.0
		add_child(node)
	var sign := Label3D.new()
	sign.text = "BUS"
	sign.font = preload("res://assets/fonts/barlow-condensed-700.ttf")
	sign.font_size = 64
	sign.pixel_size = 0.0045
	sign.position = Vector3(0, 2.45, 0.96)
	sign.visibility_range_end = 40.0
	add_child(sign)


func available_slot() -> int:
	for i in occupants.size():
		if not is_instance_valid(occupants[i]):
			occupants[i] = null
			return i
	return -1


func occupy(actor: Node3D, slot: int) -> bool:
	if slot < 0 or slot >= occupants.size() or is_instance_valid(occupants[slot]):
		return false
	occupants[slot] = actor
	return true


func release(actor: Node3D) -> void:
	for i in occupants.size():
		if occupants[i] == actor:
			occupants[i] = null


func slot_position(slot: int) -> Vector3:
	var x := 0.72 if kind == "cafe" else 0.43
	return to_global(Vector3(-x if slot == 0 else x, 0.0, 0.0))


func exit_position() -> Vector3:
	return to_global(Vector3(0, 0.0, 1.3))


func neighbor(actor: Node3D) -> Node3D:
	for occupant in occupants:
		if is_instance_valid(occupant) and occupant != actor:
			return occupant
	return null
