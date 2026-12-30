extends SceneTree

## Everyday life of the crowd: variety, walkable places, detail tiers, reactions.


func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	var game: Node3D = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.city.set_process(false)
	await physics_frame
	var walls: Array[Rect2] = []
	for block in game.city.plans[Vector2i.ZERO].blocks:
		for house in block.houses:
			walls.append(house.rect.grow(-0.15))
	var clips := {}
	var moods := {}
	var tiers := {0: 0, 1: 0, 2: 0}
	var walked := {}
	var on_road := 0
	var samples := 0
	for npc in game.pedestrians:
		moods[npc.temper] = true
		walked[npc] = npc.global_position
	for second in 40:
		for i in 60:
			await physics_frame
		for npc in game.pedestrians:
			clips[npc.character_animation.current_animation] = true
			tiers[npc.tier] += 1
			var at: Vector3 = npc.global_position
			assert(is_finite(at.x) and at.y > -0.05 and at.y < 0.5, "%s left the ground: %s" % [npc.first_name, at])
			for rect in walls:
				assert(not rect.has_point(Vector2(at.x, at.z)), "%s stands inside a house at %s" % [npc.first_name, at])
			samples += 1
			if minf(absf(at.x), absf(at.z)) < 3.8:
				on_road += 1
	print("clips %d %s" % [clips.size(), clips.keys()])
	print("tiers %s, on the road %.1f %%, tempers %d" % [tiers, 100.0 * on_road / samples, moods.size()])
	assert(clips.size() >= 14, "The crowd should do many different things")
	assert(moods.size() >= 4)
	assert(tiers[0] > 0 and tiers[1] > 0, "Detail should depend on distance")
	assert(on_road < samples * 0.2, "People use the sidewalks")
	var moved := 0
	for npc in walked:
		if npc.global_position.distance_to(walked[npc]) > 2.0:
			moved += 1
	assert(moved > game.pedestrians.size() / 2)
	# A timid person runs from a beating, a skilled one dodges or blocks.
	var timid: CharacterBody3D = game.pedestrians[30]
	for npc in game.pedestrians:
		if npc != timid and npc.global_position.distance_to(game.player.global_position) < 14.0:
			npc.leave_seat()
			npc.set_physics_process(false)
			npc.global_position = Vector3(27, 0.12, 27)
	for car in game.traffic.cars:
		car.body.global_position = Vector3(0, -50, 0)
	game.traffic.set_physics_process(false)
	# Something as wide as a parked car stands right behind them.
	game.player.global_position = Vector3(0, 0.05, 25)
	var wreck: StaticBody3D = game.city.World.solid(game, AABB(Vector3(-2.3, 0, 21.0), Vector3(4.6, 1.5, 1.8)))
	timid.global_position = game.player.global_position + Vector3(0, 0, -1.4)
	timid.courage = 0.6
	timid.hp = 2.0
	timid.punched(1.0, "hit_front")
	assert(timid.fleeing > 0.0)
	for i in 240:
		await physics_frame
	assert(timid.global_position.distance_to(game.player.global_position) > 5.0, "Fleeing should gain distance")
	wreck.queue_free()
	var fighter: CharacterBody3D = game.pedestrians[31]
	fighter.global_position = game.player.global_position + Vector3(0, 0, -1.4)
	fighter.fighting = true
	fighter.guard_skill = 1.0
	fighter.hp = 3.0
	fighter.sense_attack("jab", 0.1)
	assert(fighter.block_timer > 0.0 or fighter.dodge_timer > 0.0)
	assert(fighter.punched(0.5, "hit_front") in ["blocked", "dodged"] and fighter.hp > 2.8)
	game.queue_free()
	await process_frame
	print("PASS: varied routines, sidewalks, detail tiers, fleeing and guarding")
	quit()
