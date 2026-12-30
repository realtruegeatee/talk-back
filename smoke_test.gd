extends SceneTree


func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	var game: Node = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	assert(game.pedestrians.size() >= 60)
	var npc: CharacterBody3D = game.pedestrians[0]
	npc.temper = "grumpy" # hot-headed people cannot be calmed down
	npc.guard_skill = 0.0
	npc.global_position = game.player.global_position + Vector3(0, 0, -1.5)
	assert(game.target_in_front() == npc)
	npc.bump(false)
	assert(npc.bump_count == 1 and npc.anger == 1)
	npc.defused()
	assert(npc.anger == 0 and not npc.fighting)
	npc.insulted()
	assert(npc.insult_count == 1 and npc.anger == 1)
	npc.proximity = 10.0
	npc._update_proximity(0.1, 1.0)
	assert(npc.fighting)
	npc.defused()
	assert(not npc.fighting)
	npc.punched()
	assert(npc.fighting and npc.has_been_hit)
	npc.defused()
	assert(npc.fighting)
	npc.reset_after_player_ko()
	npc.defused()
	assert(npc.has_been_hit)
	npc.punched()
	assert(npc.fighting)
	npc.punched()
	assert(npc.knocked_out)
	print("PASS: crowd, target, bump, insults, proximity, defuse, retaliation, knockout")
	game.queue_free()
	quit()
