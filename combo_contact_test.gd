extends SceneTree


func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	var game: Node3D = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.city.set_process(false)
	for npc in game.pedestrians:
		npc.set_physics_process(false)
		npc.global_position = Vector3(20, 0, 20)
	var target: CharacterBody3D = game.pedestrians[5]
	var combat: Node = game.player.combat
	game.player.set_physics_process(false)
	target.guard_skill = 0.0
	for move in combat.MOVES:
		target.global_position = game.player.global_position + Vector3(0, 0, -1.3)
		target.hp = 9.0
		target.knocked_out = false
		target.floored = 0.0
		target.dodge_timer = 0.0
		target.block_timer = 0.0
		combat.cancel()
		combat.attack = move
		combat.time = 0.0
		combat.impact_done = false
		combat.landed = false
		for tick in 60:
			if combat.impact_done:
				break
			combat.step(0.016)
		assert(combat.impact_done and combat.landed and target.hp < 9.0, "%s did not connect" % move)
		Engine.time_scale = 1.0
		combat.freeze_until = 0
		combat.slow_until = 0
		combat.slow_after = false
	game.queue_free()
	await process_frame
	await create_timer(0.5).timeout
	print("PASS: every move connects at its contact frame")
	quit()
