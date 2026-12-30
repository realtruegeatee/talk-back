extends SceneTree

## Lights, lanes, braking for people and the floating origin.


func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	var game: Node3D = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.city.set_process(false)
	for npc in game.pedestrians:
		npc.set_physics_process(false)
		npc.global_position = Vector3(27, 0.12, 27)
	game.player.global_position = Vector3(-27, 0.15, 27)
	var traffic: Node3D = game.traffic
	for i in 400:
		traffic.clock = i * 0.1
		assert(traffic.light(0) == 2 or traffic.light(1) == 2, "Both streets must never drive at once")
		assert(not (traffic.can_cross(0) and traffic.light(0) != 0))
	var drove := {}
	var overlaps := 0
	var ran_red := 0
	for step in 3000:
		var before := {}
		for car in traffic.cars:
			before[car] = traffic._to_crossing(car)
		await physics_frame
		for car in traffic.cars:
			drove[car] = drove.get(car, 0.0) + car.speed / 60.0
			var x := absf(fposmod(car.position.x + 32.0, 64.0) - 32.0)
			var z := absf(fposmod(car.position.z + 32.0, 64.0) - 32.0)
			assert(minf(x, z) < 2.6 or maxf(x, z) < 6.5, "Car left its lane at %s" % car.position)
			var axis := 0 if absf(car.heading.x) > 0.5 else 1
			if car.curve.is_empty() and before[car] > 8.0 + car.half and traffic._to_crossing(car) <= 8.0 + car.half and traffic.light(axis) == 2:
				ran_red += 1
			for other in traffic.cars:
				if other != car and other.position.distance_to(car.position) < 1.6:
					overlaps += 1
	var total := 0.0
	for car in drove:
		total += drove[car]
	print("average %.0f m per car, %d overlaps, %d red lights run" % [total / drove.size(), overlaps, ran_red])
	assert(total / drove.size() > 60.0, "Traffic should keep flowing")
	assert(ran_red <= 1 and overlaps == 0)
	# Braking for somebody on the road.
	var car: RefCounted = traffic.cars[0]
	for other in traffic.cars.slice(1):
		other.position = Vector3(500, 0, 500)
		other.parked = true
	car.curve.clear()
	car.turn = 0
	car.heading = Vector3.RIGHT
	car.position = Vector3(10, 0, 1.2)
	car.speed = 9.0
	game.player.global_position = Vector3(26, 0.05, 1.2)
	game._sort_people()
	game.player.health = 100
	for i in 240:
		await physics_frame
		if i % 6 == 0:
			game._sort_people()
	assert(car.speed < 0.3 and car.position.x < 24.0 and game.player.health == 100, "Cars stop for people, car at %s" % car.position)
	# Moving the origin keeps everybody in place.
	game.player.global_position = Vector3(300, 0.1, 260)
	var offset: Vector3 = car.position - game.player.global_position
	game.city._recenter()
	assert((car.position - game.player.global_position).is_equal_approx(offset))
	assert(car.body.global_position.is_equal_approx(car.position))
	traffic.dispatch_police(2)
	assert(traffic.cars.filter(func(c: RefCounted) -> bool: return c.police).size() == 2)
	traffic.dismiss_police()
	assert(traffic.cars.filter(func(c: RefCounted) -> bool: return c.police).is_empty())
	game.queue_free()
	await process_frame
	print("PASS: lights, lanes, braking, police cars and origin shift")
	quit()
