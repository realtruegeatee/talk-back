extends SceneTree


func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	var game: Node3D = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.city.set_process(false)
	game.player.set_physics_process(false)
	for person in game.pedestrians:
		person.set_physics_process(false)
		person.global_position = Vector3(25, 0.1, 25)
	var witness: CharacterBody3D = game.pedestrians[5]
	var source: CharacterBody3D = game.pedestrians[6]
	witness.global_position = game.player.global_position + Vector3(3, 0, 1)
	source.global_position = game.player.global_position + Vector3(-2, 0, 0)
	await physics_frame
	await physics_frame
	for reaction in [
		{"id": 6, "routine": "walk"},
		{"id": 7, "routine": "phone"},
		{"id": 11, "routine": "chat"}
	]:
		witness.person_id = reaction.id
		witness.courage = 1.0
		witness.witness_fight(source)
		assert(witness.routine_kind == reaction.routine and witness.witness_cooldown > 0.0)
		assert(witness.call_timer == 0.0 and not witness.fighting)
		witness.witness_cooldown = 0.0
	witness.courage = 0.7
	game.incident_id = 1
	witness.witness_fight(source)
	assert(witness.call_timer > 0.0)
	witness.call_timer = 0.0
	witness.fleeing = 0.0
	witness.courage = 1.3
	witness.witness_fight(source)
	assert(witness.fighting)
	game.queue_free()
	await process_frame
	print("PASS: bystanders watch, film, cheer, call police or join in")
	quit()
