extends SceneTree

## Player locomotion: acceleration, top speed, braking and feet that match the ground.


func _initialize() -> void:
	call_deferred("_test")


func _press(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)


func _test() -> void:
	var game: Node3D = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.city.set_process(false)
	for npc in game.pedestrians:
		npc.set_physics_process(false)
		npc.global_position = Vector3(28, 0.12, 28)
	game.traffic.set_physics_process(false)
	for car in game.traffic.cars:
		car.body.global_position = Vector3(0, -50, 0)
	var player: CharacterBody3D = game.player
	player.global_position = Vector3(1.0, 0.05, 28)
	for i in 20:
		await physics_frame
	assert(player.is_on_floor() and player.move.length() < 0.05)
	_press(KEY_W, true)
	await physics_frame
	await physics_frame
	assert(player.move.length() < player.WALK_SPEED * 0.6, "Milo should accelerate, not jump to full speed")
	for i in 40:
		await physics_frame
	assert(absf(player.move.length() - player.WALK_SPEED) < 0.15)
	_check_feet(player)
	_press(KEY_SHIFT, true)
	for i in 60:
		await physics_frame
	assert(absf(player.move.length() - player.SPRINT_SPEED) < 0.3)
	await _check_feet(player)
	# Punching works on the run and does not stop him dead.
	player.combat.request(false)
	for i in 8:
		await physics_frame
	assert(player.combat.attack != "" and player.move.length() > 1.5, "Punches can be thrown while moving")
	_press(KEY_W, false)
	_press(KEY_SHIFT, false)
	for i in 45:
		await physics_frame
	assert(player.move.length() < 0.1, "Milo should come to rest")
	# Kerbs are ramps: no jump and no getting stuck.
	player.global_position = Vector3(3.0, 0.02, 20)
	player.pivot.rotation.y = -PI / 2.0
	for i in 5:
		await physics_frame
	_press(KEY_W, true)
	for i in 50:
		await physics_frame
	_press(KEY_W, false)
	assert(player.global_position.x > 4.6 and absf(player.global_position.y - 0.12) < 0.05, "Milo should walk up the kerb, is at %s" % player.global_position)
	game.queue_free()
	await process_frame
	print("PASS: acceleration, sprint, matching strides, punches on the move and kerbs")
	quit()


## Distance covered per animation cycle must equal the stride of the clip.
func _check_feet(player: CharacterBody3D) -> void:
	var animator: Node = player.animator
	var before: float = animator.phase
	var start := player.global_position
	var turns := 0.0
	for i in 30:
		await physics_frame
		var now: float = animator.phase
		turns += fposmod(now - before, 1.0)
		before = now
	var covered := Vector2(player.global_position.x - start.x, player.global_position.z - start.z).length()
	var wanted: float = covered / animator.stride_at(player.move.length())
	assert(absf(turns - wanted) < 0.2, "Feet slide: %.2f cycles for %.2f" % [turns, wanted])
