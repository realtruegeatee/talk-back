extends Node

## Keeps detailed chunks around the player, a painted skyline behind them and
## the player close to the coordinate origin.

const CityBuilder = preload("res://city_builder.gd")
const World = preload("res://world_assets.gd")
const Navigation = preload("res://navigation_builder.gd")
const CHUNK_SIZE := CityBuilder.SIZE
const RADIUS := 1
const SKYLINE_RADIUS := 4
const ORIGIN_LIMIT := 256.0

var game: Node3D
var base_block: Node3D
var origin := Vector3.ZERO
var chunks := {}
var plans := {}
var chunk_people := {}
var memories := {}
var desired := {}
var skyline := {}
var skyline_queue: Array[Vector2i] = []
var waiting: Array[Vector2i] = []
var arrivals: Array = [] # people still to be placed: [key, index]
var worker: Thread
var worker_key := Vector2i.ZERO
var update_time := 0.0
var base_active := true


func setup(owner_game: Node3D) -> void:
	game = owner_game


## The home block is built at once and stays for the whole session.
func build_base() -> Node3D:
	var data := _generate(Vector2i.ZERO)
	plans[Vector2i.ZERO] = data
	base_block = Node3D.new()
	base_block.name = "HomeBlock"
	base_block.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	game.add_child(base_block)
	_fill(base_block, data, CityBuilder.mesh(data))
	return base_block


func _process(delta: float) -> void:
	if not is_instance_valid(game.player):
		return
	update_time -= delta
	if update_time <= 0.0:
		update_time = 0.35
		_recenter()
		_update_desired()
	if worker and not worker.is_alive():
		var result: Dictionary = worker.wait_to_finish()
		worker = null
		if desired.has(worker_key) and not chunks.has(worker_key):
			_create_chunk(result.data, result.meshes)
	if worker == null:
		while not waiting.is_empty():
			var key: Vector2i = waiting.pop_front()
			if desired.has(key) and not chunks.has(key):
				worker_key = key
				worker = Thread.new()
				var error := worker.start(_prepare.bind(key))
				if error != OK:
					push_error("Could not start city generation thread: %s" % error)
					worker = null
				break
	# One person or one distant block per frame keeps every frame short.
	if not arrivals.is_empty():
		var entry: Array = arrivals.pop_front()
		if chunks.has(entry[0]):
			_add_person(entry[0], entry[1])
	elif not skyline_queue.is_empty():
		_add_skyline(skyline_queue.pop_front())


func _exit_tree() -> void:
	if worker:
		worker.wait_to_finish()


func _key_for(pos: Vector3) -> Vector2i:
	return Vector2i(floori((pos.x + CHUNK_SIZE * 0.5) / CHUNK_SIZE), floori((pos.z + CHUNK_SIZE * 0.5) / CHUNK_SIZE))


func _position_of(key: Vector2i) -> Vector3:
	return Vector3(key.x * CHUNK_SIZE, 0, key.y * CHUNK_SIZE) - origin


func surface_at(position: Vector3) -> String:
	var city := position + origin
	var key := _key_for(city)
	return CityBuilder.surface_at(plans.get(key, {}), city - Vector3(key.x * CHUNK_SIZE, 0, key.y * CHUNK_SIZE))


func _update_desired() -> void:
	var center := _key_for(game.player.global_position + origin)
	var next := {}
	for x in range(center.x - RADIUS, center.x + RADIUS + 1):
		for z in range(center.y - RADIUS, center.y + RADIUS + 1):
			var key := Vector2i(x, z)
			if key == Vector2i.ZERO:
				continue
			next[key] = true
			if not chunks.has(key) and not waiting.has(key) and (worker == null or worker_key != key):
				waiting.append(key)
	desired = next
	var ahead: Vector3 = game.player.global_position + origin + game.player.velocity * 1.5
	waiting.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var goal := Vector2(ahead.x, ahead.z)
		return (Vector2(a) * CHUNK_SIZE).distance_squared_to(goal) < (Vector2(b) * CHUNK_SIZE).distance_squared_to(goal)
	)
	for key in chunks.keys():
		# One extra ring of patience avoids rebuilding at the border.
		if not desired.has(key) and (absi(key.x - center.x) > RADIUS + 1 or absi(key.y - center.y) > RADIUS + 1 or not _chunk_visible(key)):
			_remove_chunk(key)
	_set_base_active(absi(center.x) <= RADIUS + 1 and absi(center.y) <= RADIUS + 1)
	_update_skyline(center)


func _update_skyline(center: Vector2i) -> void:
	for x in range(center.x - SKYLINE_RADIUS, center.x + SKYLINE_RADIUS + 1):
		for z in range(center.y - SKYLINE_RADIUS, center.y + SKYLINE_RADIUS + 1):
			var key := Vector2i(x, z)
			if not skyline.has(key) and not skyline_queue.has(key):
				skyline_queue.append(key)
	skyline_queue.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (a - center).length_squared() < (b - center).length_squared())
	for key in skyline.keys():
		if absi(key.x - center.x) > SKYLINE_RADIUS + 1 or absi(key.y - center.y) > SKYLINE_RADIUS + 1:
			skyline[key].queue_free()
			skyline.erase(key)


func _add_skyline(key: Vector2i) -> void:
	if skyline.has(key):
		return
	var node := MeshInstance3D.new()
	node.mesh = CityBuilder.skyline(_generate(key))
	node.material_override = World.material("skyline")
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position = _position_of(key) - Vector3.UP * 0.15
	node.visible = not (chunks.has(key) or (key == Vector2i.ZERO and base_active))
	game.add_child(node)
	skyline[key] = node


func _show_skyline(key: Vector2i, shown: bool) -> void:
	if skyline.has(key):
		skyline[key].visible = shown


## Far from home its people neither move nor draw.
func _set_base_active(active: bool) -> void:
	if active == base_active:
		return
	base_active = active
	base_block.visible = active
	_show_skyline(Vector2i.ZERO, not active)
	for npc in game.pedestrians:
		if is_instance_valid(npc) and npc.home_key == Vector2i.ZERO:
			npc.visible = active
			npc.set_physics_process(active)


func _chunk_visible(key: Vector2i) -> bool:
	var camera: Camera3D = game.player.camera
	var center: Vector3 = chunks[key].global_position
	for offset in [Vector3(0, 3, 0), Vector3(-32, 3, -32), Vector3(-32, 3, 32), Vector3(32, 3, -32), Vector3(32, 3, 32)]:
		if camera.is_position_in_frustum(center + offset):
			return true
	for npc in chunk_people.get(key, []):
		if is_instance_valid(npc) and camera.is_position_in_frustum(npc.global_position + Vector3.UP):
			return true
	return false


func _generate(key: Vector2i) -> Dictionary:
	return CityBuilder.plan(key)


func _prepare(key: Vector2i) -> Dictionary:
	var data := _generate(key)
	return {"data": data, "meshes": CityBuilder.mesh(data)}


func _create_chunk(data: Dictionary, meshes: Dictionary = {}) -> void:
	var key: Vector2i = data.key
	var chunk := Node3D.new()
	chunk.name = "Chunk_%d_%d" % [key.x, key.y]
	chunk.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	game.add_child(chunk)
	chunk.position = _position_of(key)
	chunks[key] = chunk
	data = data.duplicate()
	plans[key] = data
	data.seat_nodes = _fill(chunk, data, meshes if not meshes.is_empty() else CityBuilder.mesh(data))
	_show_skyline(key, false)
	chunk_people[key] = []
	for i in data.crowd.size():
		if meshes.is_empty():
			_add_person(key, i)
		else:
			arrivals.append([key, i])


func _add_person(key: Vector2i, index: int) -> void:
	var data: Dictionary = plans[key]
	var center: Vector3 = chunks[key].global_position
	var id := _person_id(key, index)
	var npc: CharacterBody3D = game.spawn_pedestrian(center + data.crowd[index], id, center)
	npc.home_key = key
	if memories.has(id):
		npc.restore_memory(memories[id])
	chunk_people[key].append(npc)
	if index < mini(data.seat_nodes.size(), 2) and not npc.fighting:
		npc.sit_at(data.seat_nodes[index], 0)


## Everything that belongs to a chunk except its people. Returns the seats.
func _fill(chunk: Node3D, data: Dictionary, meshes: Dictionary) -> Array:
	_show(chunk, meshes.ground, "city", false)
	for block in meshes.blocks:
		_show(chunk, block.solid, "city", true)
		_show(chunk, block.glass, "glass", false)
	_ground_body(chunk)
	var occluder := PackedVector3Array()
	var indices := PackedInt32Array()
	for block in data.blocks:
		for house in block.houses:
			var r: Rect2 = house.rect
			var box := AABB(Vector3(r.position.x, 0, r.position.y), Vector3(r.size.x, CityBuilder.top_of(house) + 1.0, r.size.y))
			World.solid(chunk, box)
			_add_occluder(occluder, indices, box.grow(-0.3))
		if block.kind == "park":
			for r in [CityBuilder._span(block, 11.0, 8.0, 32.0, 8.3), CityBuilder._span(block, 8.0, 11.0, 8.3, 32.0)]:
				World.solid(chunk, AABB(Vector3(r.position.x, 0, r.position.y), Vector3(r.size.x, 0.57, r.size.y)))
		elif block.kind == "plaza":
			World.solid(chunk, AABB(Vector3(block.sx * 20.0 - 2.7, 0, block.sz * 20.0 - 2.7), Vector3(5.4, 0.67, 5.4)))
	if not indices.is_empty():
		var shape := ArrayOccluder3D.new()
		shape.set_arrays(occluder, indices)
		var node := OccluderInstance3D.new()
		node.occluder = shape
		chunk.add_child(node)
	var body := StaticBody3D.new()
	chunk.add_child(body)
	body.collision_layer = 3
	body.add_to_group("street_props")
	for prop in data.props:
		var box := World.place(chunk, prop[0], prop[1], prop[2], prop[3])
		if box.size.y > 0.0:
			World.add_box(body, box)
		if prop[0] == "signal":
			chunk.get_child(-1).set_instance_shader_parameter("road", float(prop[4]))
	for car in data.cars:
		World.car(chunk, car[0], car[1], car[2], car[3])
		var size := World.car_size(car[0])
		World.add_box(body, Transform3D(Basis(Vector3.UP, car[2]), car[1]) * AABB(Vector3(-size.x * 0.5, 0, -size.z * 0.5), size))
	var seats := []
	for entry in data.seats:
		seats.append(game.add_seat(chunk, entry[1], entry[0], entry[2]))
	Navigation.build(chunk)
	return seats


func _show(parent: Node3D, mesh: Mesh, material: String, shadow: bool) -> void:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = World.material(material)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(node)


static var pavement_shapes: Array[Shape3D] = []


## Flat street plus four raised blocks with a small ramp, so nobody trips over a kerb.
func _ground_body(chunk: Node3D) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 3
	body.collision_mask = 0
	chunk.add_child(body)
	World.add_box(body, AABB(Vector3(-32, -1, -32), Vector3(64, 1, 64)))
	if pavement_shapes.is_empty():
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var points := PackedVector3Array()
				for x in [[4.0, 0.0, 4.0], [4.2, CityBuilder.CURB, 4.2]]:
					for corner in [Vector2(x[0], x[0]), Vector2(32, x[0]), Vector2(32, 32), Vector2(x[0], 32)]:
						points.append(Vector3(sx * corner.x, x[1], sz * corner.y))
				var shape := ConvexPolygonShape3D.new()
				shape.points = points
				pavement_shapes.append(shape)
	for shape in pavement_shapes:
		var collider := CollisionShape3D.new()
		collider.shape = shape
		body.add_child(collider)


func _add_occluder(points: PackedVector3Array, indices: PackedInt32Array, box: AABB) -> void:
	var from := points.size()
	for i in 8:
		points.append(box.get_endpoint(i))
	for i in [0, 1, 3, 0, 3, 2, 4, 6, 7, 4, 7, 5, 0, 4, 5, 0, 5, 1, 2, 3, 7, 2, 7, 6, 1, 5, 7, 1, 7, 3, 0, 2, 6, 0, 6, 4]:
		indices.append(from + i)


func _remove_chunk(key: Vector2i) -> void:
	for npc in chunk_people.get(key, []):
		if is_instance_valid(npc):
			memories[npc.person_id] = npc.remember()
			game.pedestrians.erase(npc)
			npc.queue_free()
	chunk_people.erase(key)
	chunks[key].queue_free()
	chunks.erase(key)
	plans.erase(key)
	_show_skyline(key, true)


func _person_id(key: Vector2i, index: int) -> int:
	return int(hash("%d:%d:%d:%d" % [CityBuilder.SEED, key.x, key.y, index]) & 0x7fffffff) + 1


func _recenter() -> void:
	var pos: Vector3 = game.player.global_position
	if absf(pos.x) < ORIGIN_LIMIT and absf(pos.z) < ORIGIN_LIMIT:
		return
	var shift := Vector3(roundf(pos.x / CHUNK_SIZE) * CHUNK_SIZE, 0, roundf(pos.z / CHUNK_SIZE) * CHUNK_SIZE)
	origin += shift
	game.player.global_position -= shift
	game.player.pivot.global_position -= shift
	game.player.reset_physics_interpolation()
	base_block.global_position -= shift
	game.police.shift_origin(shift)
	if is_instance_valid(game.traffic):
		game.traffic.shift_origin(shift)
	for chunk in chunks.values():
		chunk.global_position -= shift
	for node in skyline.values():
		node.global_position -= shift
	for npc in game.pedestrians:
		if is_instance_valid(npc):
			npc.global_position -= shift
			npc.shift_origin(shift)
	game.reset_physics_interpolation()
