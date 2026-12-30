extends RefCounted


static func add_solid(parent: Node3D, path: String, position: Vector3, size: Vector3, yaw: float = 0.0) -> StaticBody3D:
	var scene: PackedScene = load(path)
	if scene == null:
		push_error("Missing world asset: " + path)
		return null
	var body := StaticBody3D.new()
	parent.add_child(body)
	body.position = position
	body.rotation.y = yaw
	var model := scene.instantiate() as Node3D
	body.add_child(model)
	model.scale = size
	var boxes: Array[AABB] = []
	_collect_bounds(model, body, boxes)
	if boxes.is_empty():
		push_error("No collision geometry found in: " + path)
		body.queue_free()
		return null
	var bounds := boxes[0]
	for i in range(1, boxes.size()):
		bounds = bounds.merge(boxes[i])
	var shape := BoxShape3D.new()
	shape.size = bounds.size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = bounds.get_center()
	body.add_child(collider)
	body.add_to_group("world_props")
	return body


static func _collect_bounds(node: Node, body: Node3D, boxes: Array[AABB]) -> void:
	if node is MeshInstance3D and node.mesh:
		var local_transform: Transform3D = body.global_transform.affine_inverse() * node.global_transform
		boxes.append(local_transform * node.mesh.get_aabb())
	for child in node.get_children():
		_collect_bounds(child, body, boxes)
