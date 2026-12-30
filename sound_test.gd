extends SceneTree

## Every sound the code asks for exists, and actions make the right noise.


func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	var pattern := RegEx.create_from_string("play_at\\(\"([a-z_]+)\"(?: if [^,]+? else \"([a-z_]+)\")?")
	var asked := {}
	for file in DirAccess.get_files_at("res://"):
		if file.ends_with(".gd") and not file.ends_with("_test.gd"):
			for found in pattern.search_all(FileAccess.get_file_as_string("res://" + file)):
				for i in [1, 2]:
					if found.get_string(i) != "" and not found.get_string(i).ends_with("_"):
						asked[found.get_string(i)] = file
	var game: Node3D = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.city.set_process(false)
	await physics_frame
	assert(asked.size() >= 10)
	for name in asked:
		assert(game.sound.streams.has(name), "%s wants the unknown sound %s" % [asked[name], name])
	for name in game.sound.streams:
		for stream in game.sound.streams[name]:
			assert(stream is AudioStream and stream.get_length() > 0.03, "Broken sound " + name)
	for name in ["hover", "click", "open"]:
		game.sound.ui(name)
	for bus in ["Effects", "Street", "Interface"]:
		assert(AudioServer.get_bus_index(bus) > 0)
	var heard := []
	game.sound.played.connect(func(name: String) -> void: heard.append(name))
	var player: CharacterBody3D = game.player
	var npc: CharacterBody3D = game.pedestrians[5]
	npc.set_physics_process(false)
	npc.guard_skill = 0.0
	npc.global_position = player.global_position + Vector3(0, 0, -1.3)
	player.combat.request(false)
	player.combat.step(0.06)
	player.combat.step(0.06)
	assert("whoosh" in heard and "punch" in heard and ("hurt_m" in heard or "hurt_f" in heard))
	Engine.time_scale = 1.0
	player.combat.freeze_until = 0
	assert(game.city.surface_at(Vector3(1, 0, 20)) == "road" and game.city.surface_at(Vector3(6, 0, 20)) == "stone")
	heard.clear()
	game.sound.footstep(player, 1.0)
	assert(heard == ["step_stone"])
	game.queue_free()
	await process_frame
	print("PASS: %d sounds exist, combat and footsteps are audible" % asked.size())
	quit()
