extends RefCounted

## Walkable polygons of one 64 m chunk. The grid lines run exactly along the
## (grown) obstacle edges, so streets stay open right up to the houses.

const HALF_SIZE := 32.0
const AGENT_CLEARANCE := 0.45
const COARSE := 16.0
## Smaller things are slid around instead of being planned around.
const SMALLEST := 2.5


static func build(root: Node3D) -> NavigationRegion3D:
	var obstacles: Array[Rect2] = []
	_collect_obstacles(root, root, obstacles)
	var xs := _lines(obstacles, 0)
	var zs := _lines(obstacles, 1)
	var vertices := PackedVector3Array()
	for x in xs:
		for z in zs:
			vertices.append(Vector3(x, 0, z))
	var mesh := NavigationMesh.new()
	mesh.vertices = vertices
	var row := zs.size()
	for x in xs.size() - 1:
		for z in row - 1:
			var center := Vector2((xs[x] + xs[x + 1]) * 0.5, (zs[z] + zs[z + 1]) * 0.5)
			var blocked := false
			for rect in obstacles:
				if rect.has_point(center):
					blocked = true
					break
			if not blocked:
				var i := x * row + z
				mesh.add_polygon(PackedInt32Array([i, i + row, i + row + 1, i + 1]))
	var region := NavigationRegion3D.new()
	region.navigation_mesh = mesh
	root.add_child(region)
	return region


static func _lines(obstacles: Array[Rect2], axis: int) -> PackedFloat32Array:
	var lines := PackedFloat32Array()
	var value := -HALF_SIZE
	while value <= HALF_SIZE:
		lines.append(value)
		value += COARSE
	for rect in obstacles:
		for edge in [rect.position[axis], rect.end[axis]]:
			if absf(edge) < HALF_SIZE:
				lines.append(snappedf(edge, 0.25))
	lines.sort()
	var clean := PackedFloat32Array()
	for line in lines:
		if clean.is_empty() or line - clean[-1] > 0.3:
			clean.append(line)
	clean[-1] = HALF_SIZE
	return clean


static func _collect_obstacles(node: Node, root: Node3D, result: Array[Rect2]) -> void:
	if node is StaticBody3D and node.is_in_group("world_props"):
		for child in node.get_children():
			if child is CollisionShape3D and child.shape is BoxShape3D:
				var size: Vector3 = child.shape.size
				if maxf(size.x, size.z) < SMALLEST:
					continue
				var transform: Transform3D = root.global_transform.affine_inverse() * node.global_transform * child.transform
				var bounds: AABB = transform * AABB(-size * 0.5, size)
				if bounds.end.y > 0.4 and bounds.position.y < 1.8:
					result.append(Rect2(bounds.position.x, bounds.position.z, bounds.size.x, bounds.size.z).grow(AGENT_CLEARANCE))
	for child in node.get_children():
		_collect_obstacles(child, root, result)
