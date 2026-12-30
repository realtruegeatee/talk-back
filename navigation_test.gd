extends SceneTree


func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var obstacle := StaticBody3D.new()
	world.add_child(obstacle)
	obstacle.add_to_group("world_props")
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(8, 4, 8)
	collider.shape = box
	collider.position.y = 2
	obstacle.add_child(collider)
	var region: NavigationRegion3D = load("res://navigation_builder.gd").build(world)
	assert(region.navigation_mesh.get_polygon_count() < 256)
	var neighbor := Node3D.new()
	neighbor.position.x = 64.0
	world.add_child(neighbor)
	load("res://navigation_builder.gd").build(neighbor)
	var map := world.get_world_3d().navigation_map
	# The map is built on another thread; wait until it exists.
	for i in 120:
		await physics_frame
		if NavigationServer3D.map_get_iteration_id(map) > 1:
			break
	var path := NavigationServer3D.map_get_path(map, Vector3(-12, 0, 0), Vector3(12, 0, 0), true)
	var length := 0.0
	for i in range(1, path.size()):
		length += path[i - 1].distance_to(path[i])
	assert(path.size() > 2 and length > 25.0, "Path should go around the building")
	assert(length < 30.0, "Path should not wander, is %.1f m" % length)
	var cross_chunk := NavigationServer3D.map_get_path(map, Vector3(20, 0, 20), Vector3(76, 0, 20), true)
	assert(cross_chunk.size() >= 2 and cross_chunk[-1].distance_to(Vector3(76, 0, 20)) < 0.1, "Path should cross a chunk boundary")
	world.queue_free()
	await process_frame
	print("PASS: obstacle detours and navigation across chunk boundaries")
	quit()
