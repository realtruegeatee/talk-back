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
	var npc: CharacterBody3D = game.pedestrians[5]
	var friend: CharacterBody3D = game.pedestrians[6]
	npc.global_position = game.player.global_position + Vector3(0, 0, -1.5)
	friend.global_position = npc.global_position + Vector3(1, 0, 0)
	npc.speak("stare")
	friend.speak("stare")
	game._process(0.01)
	assert(game.speech_actor == friend and game.speech_bubble.visible)
	game.say("Milo", "Anyway.", game.player)
	game._process(0.01)
	assert(game.speech_actor == game.player and game.speech_bubble.visible)
	npc.speak("stare")
	assert(game.speech_actor == game.player, "A reply should not immediately erase the player's line")
	game._process(1.7)
	assert(game.speech_actor == npc, "The reply should appear after the player speaks")
	game.say("System", "Message.")
	game._process(0.01)
	assert(not game.speech_bubble.visible)
	npc.temper = "hot-headed"
	assert(game.player._dialogue_category("insult", npc) == "player_insult_hot")
	npc.insult_count = 1
	assert(game.player._dialogue_category("insult", npc) == "player_insult_repeat")
	npc.bump_count = 1
	assert(game.player._dialogue_category("defuse", npc) == "player_defuse_bump")
	npc.has_been_hit = true
	assert(game.player._dialogue_category("defuse", npc) == "player_defuse_hit")
	npc.insult_count = 0
	npc.bump_count = 0
	npc.has_been_hit = false
	npc.anger = 2
	npc.defused()
	assert(npc.anger == 3, "A hot-headed person can resent a casual defusal")
	npc._update_proximity(4.0, 6.0)
	assert(npc.anger == 2, "Time apart should gradually calm anger")
	npc.anger = 0
	npc.patience = 1.0
	npc._update_proximity(2.1, 1.5)
	assert(npc.proximity_stage == 1)
	npc._update_proximity(2.0, 1.5)
	assert(npc.proximity_stage == 2)
	npc._update_proximity(1.0, 4.0)
	assert(npc.proximity_stage == 1)
	npc.defused()
	assert(npc.proximity_stage == 0)
	npc.temper = "cocky"
	npc.anger = 0
	npc.insulted()
	npc.insulted()
	assert(npc.fetch_timer > 0.0)
	npc.defused()
	assert(npc.fetch_timer == 0.0)
	npc.insulted()
	npc.insulted()
	assert(npc.fetch_timer > 0.0)
	npc._physics_process(1.6)
	assert(npc.fighting and friend.fighting)
	npc.global_position = game.player.global_position + Vector3(0, 0, -1.2)
	npc.attack_timer = 0.0
	npc.moves = ["cross"]
	npc.attack_windup = 0.0 # it may already be swinging
	npc.attack_animation_time = 0.0
	game.next_attack_at = 0
	game.player.health = 100
	npc._physics_process(0.01)
	assert(npc.attack_windup > 0.0 and game.player.health == 100)
	npc._physics_process(0.25)
	assert(game.player.health == 88)
	game.police.report(npc, 100)
	game.police.unseen = 3.0
	game.player._change_clothes()
	assert(game.player.outfit == 1 and game.police.disguised)
	game.police.arrest()
	assert(game.player.arrested)
	game.police._process(1.6)
	assert(not game.player.arrested and game.police.heat == 0)
	game.queue_free()
	await process_frame
	print("PASS: staged retreat, friend recruitment, disguise and timed arrest")
	quit()
