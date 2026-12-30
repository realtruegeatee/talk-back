extends SceneTree


func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	var game: Node3D = load("res://main.tscn").instantiate()
	root.add_child(game)
	var city: Node = game.city
	city.set_process(false)
	await process_frame
	var key := Vector2i(1, -1)
	var data: Dictionary = city._generate(key)
	assert(data == city._generate(key))
	city._create_chunk(data)
	assert(city.chunks.has(key) and city.chunk_people[key].size() == 7)
	var npc: CharacterBody3D = city.chunk_people[key][0]
	var id: int = npc.person_id
	npc.bump_count = 2
	npc.anger = 3
	npc.has_been_hit = true
	city._remove_chunk(key)
	assert(city.memories[id].bumps == 2 and city.memories[id].hit)
	await process_frame
	city._create_chunk(data)
	npc = city.chunk_people[key][0]
	assert(npc.person_id == id and npc.bump_count == 2 and npc.anger == 3 and npc.fighting)
	game.player.global_position = Vector3(300, 0.1, 260)
	var relative: Vector3 = npc.global_position - game.player.global_position
	city._recenter()
	assert(city.origin == Vector3(320, 0, 256))
	assert((npc.global_position - game.player.global_position).is_equal_approx(relative))
	assert(absf(game.player.global_position.x) < city.CHUNK_SIZE)
	game.queue_free()
	await process_frame
	print("PASS: deterministic chunk layout, crowd memory, unload and floating origin")
	quit()
