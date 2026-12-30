extends SceneTree


func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	var game: Node3D = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var player: CharacterBody3D = game.player
	var npc: CharacterBody3D = game.pedestrians[0]
	npc.global_position = player.global_position + Vector3(0, 0, -1.4)
	npc.set_physics_process(false)
	npc.guard_skill = 0.0
	npc.hp = 3.0
	var combat: Node = player.combat
	player.set_physics_process(false)
	for move in combat.MOVES:
		assert(player.character_animation.has_animation("fight/" + move), "Missing clip for " + move)
	combat.start(false)
	var first: String = combat.attack
	assert(combat.MOVES[first].contact <= 0.12, "The first punch lands within an eighth of a second")
	combat.step(0.06)
	assert(not combat.impact_done and npc.hp == 3.0)
	combat.step(0.06)
	assert(combat.impact_done and combat.landed and npc.hp < 3.0 and npc.fighting and npc.has_been_hit)
	assert(Engine.time_scale < 0.1, "A hit freezes the picture for a moment")
	var after: float = npc.hp
	combat.step(0.05)
	assert(npc.hp == after, "One punch lands only once")
	Engine.time_scale = 1.0
	combat.freeze_until = 0
	combat.request(false)
	assert(combat.queued)
	for i in 20:
		if not combat.queued:
			break
		combat.step(0.016)
	assert(combat.attack != first and combat.attack != "" and not combat.queued, "The buffered punch continues the combo")
	assert(combat.time < 0.05 and combat.MOVES[first].cancel <= 0.32, "The next punch follows within a third of a second")
	Engine.time_scale = 1.0
	combat.cancel()
	# Blocked punches do nearly no damage.
	npc.hp = 3.0
	npc.block_timer = 1.0
	assert(npc.punched(1.0, "hit_front") == "blocked" and npc.hp > 2.7)
	game.queue_free()
	await process_frame
	assert(Engine.time_scale == 1.0)
	await create_timer(0.5).timeout
	print("PASS: main-game punch contact, retaliation, hit stop and buffered combo")
	quit()
