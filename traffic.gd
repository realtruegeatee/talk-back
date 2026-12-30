extends Node3D

## Traffic lights and a small pool of cars that keeps driving around the player.
## Cars follow lanes and curves mathematically; no vehicle physics needed.

const World = preload("res://world_assets.gd")
const CityBuilder = preload("res://city_builder.gd")

const BLOCK := 64.0
const LANE := CityBuilder.LANE
const GREEN := 11.0
const YELLOW := 2.6
const CLEAR := 1.6
const HALF_CYCLE := GREEN + YELLOW + CLEAR
const STOP_LINE := 8.7
const ENTRY := 5.4
const KINDS := ["sedan", "hatch", "suv", "sedan", "van", "hatch", "sedan", "suv", "hatch"]
const NEAREST_SPAWN := 48.0
const FARTHEST := 104.0


class Car:
	extends RefCounted
	var body: AnimatableBody3D
	var model: MeshInstance3D
	var position := Vector3.ZERO
	var heading := Vector3.RIGHT
	var speed := 0.0
	var cruise := 9.0
	var half := 2.3
	var turn := 0 # -1 left, 0 straight, 1 right at the next crossing
	var curve: Array = []
	var curve_at := 0.0
	var curve_length := 1.0
	var limit := 99.0 # free road ahead in metres
	var blocker: Node3D
	var waiting := 0.0
	var horn := 0.0
	var spin := 0.0
	var braking := false
	var police := false
	var parked := false
	var engine: AudioStreamPlayer3D
	var siren: AudioStreamPlayer3D


var game: Node3D
var cars: Array[Car] = []
var clock := 0.0
var tick := 0
var random := RandomNumberGenerator.new()


func setup(owner_game: Node3D) -> void:
	game = owner_game


func _ready() -> void:
	random.randomize()
	clock = random.randf() * GREEN * 0.5
	for i in KINDS.size():
		var car := _make(KINDS[i], CityBuilder.PAINTS[(i * 3 + 1) % CityBuilder.PAINTS.size()])
		_place(car, i < 5)
	_show_lights()


# ---------------------------------------------------------------- lights

## 0 green, 1 yellow, 2 red for the street running along x (0) or z (1).
func light(axis: int) -> int:
	var time := fposmod(clock - axis * HALF_CYCLE, HALF_CYCLE * 2.0)
	return 0 if time < GREEN else (1 if time < GREEN + YELLOW else 2)


## May somebody start walking along this axis over the other street?
func can_cross(axis: int) -> bool:
	return fposmod(clock - axis * HALF_CYCLE, HALF_CYCLE * 2.0) < GREEN - 2.5


func _show_lights() -> void:
	var material: ShaderMaterial = World.material("signal")
	material.set_shader_parameter("states", Vector2(light(0), light(1)))


# ---------------------------------------------------------------- driving

func _physics_process(delta: float) -> void:
	if not is_instance_valid(game.player):
		return
	var before := Vector2i(light(0), light(1))
	clock += delta
	if before != Vector2i(light(0), light(1)):
		_show_lights()
	tick += 1
	for i in cars.size():
		var car := cars[i]
		if (tick + i) % 5 == 0:
			_look_ahead(car)
			if not car.police and car.position.distance_to(game.player.global_position) > FARTHEST:
				_place(car)
		_drive(car, delta)


func _drive(car: Car, delta: float) -> void:
	if car.parked:
		return
	var target := car.cruise
	if not car.curve.is_empty() or (car.turn != 0 and _to_crossing(car) < 13.0):
		target = 4.6 if car.turn < 0 else 3.9
	# Speed from which the car can still stop in the free distance.
	var room := maxf(car.limit, 0.0)
	target = minf(target, sqrt(2.0 * 5.0 * room))
	car.braking = target < car.speed - 0.3 or car.speed < 0.2
	car.speed = move_toward(car.speed, target, (9.5 if target < car.speed else 2.6) * delta)
	var step := car.speed * delta
	car.limit -= step
	if car.curve.is_empty():
		var before := _to_crossing(car)
		car.position += car.heading * step
		if car.turn != 0 and before > ENTRY and _to_crossing(car) <= ENTRY:
			_begin_curve(car)
		elif car.turn == 0 and before < BLOCK * 0.5 and _to_crossing(car) > BLOCK * 0.5:
			_choose_turn(car)
	else:
		car.curve_at += step / car.curve_length
		var t := minf(car.curve_at, 1.0)
		var a: Vector3 = car.curve[0].lerp(car.curve[1], t)
		var b: Vector3 = car.curve[1].lerp(car.curve[2], t)
		car.position = a.lerp(b, t)
		if b.distance_squared_to(a) > 0.0001:
			car.heading = (b - a).normalized()
		if t >= 1.0:
			car.curve.clear()
			car.heading = Vector3(roundf(car.heading.x), 0, roundf(car.heading.z))
			_choose_turn(car)
	car.body.global_transform = Transform3D(Basis(Vector3.UP, atan2(car.heading.x, car.heading.z)), car.position)
	car.spin = fmod(car.spin + step / 0.33, TAU)
	if car.body.global_position.distance_squared_to(game.player.global_position) < 3600.0:
		car.model.set_instance_shader_parameter("spin", car.spin)
		car.model.set_instance_shader_parameter("steer", 0.0 if car.curve.is_empty() else -0.5 * car.turn)
		car.model.set_instance_shader_parameter("lamps", Vector3(0.35, 1.6 if car.braking else 0.12, 3.5 if car.police else 0.0))
	if car.speed < 0.4 and is_instance_valid(car.blocker):
		car.waiting += delta
		car.horn -= delta
		if car.waiting > 1.6 and car.horn <= 0.0:
			car.horn = random.randf_range(3.0, 6.0)
			game.sound.play_at("horn", car.position + Vector3.UP, -2.0, random.randf_range(0.92, 1.08))
			if car.blocker.has_method("honked_at"):
				car.blocker.honked_at()
	else:
		car.waiting = 0.0
	if car.engine:
		car.engine.pitch_scale = 0.75 + car.speed * 0.065
	_hit_player(car)


## Distance from the car's centre to the middle of the next crossing.
func _to_crossing(car: Car) -> float:
	var along := car.position.dot(car.heading)
	return fposmod(-along, BLOCK)


func _choose_turn(car: Car) -> void:
	car.turn = 0
	if car.police:
		var offset: Vector3 = game.player.global_position - (car.position + car.heading * _to_crossing(car))
		var right := car.heading.cross(Vector3.UP)
		if absf(offset.dot(right)) > 20.0 and absf(offset.dot(right)) > offset.dot(car.heading):
			car.turn = 1 if offset.dot(right) > 0.0 else -1
	elif random.randf() < 0.45:
		car.turn = 1 if random.randf() < 0.6 else -1


func _begin_curve(car: Car) -> void:
	var right := car.heading.cross(Vector3.UP)
	var center := car.position + car.heading * _to_crossing(car) - right * LANE
	var out := right * car.turn
	var end := center + out * ENTRY + out.cross(Vector3.UP) * LANE
	var corner := center + right * LANE + out.cross(Vector3.UP) * LANE
	car.curve = [car.position, corner, end]
	car.curve_at = 0.0
	car.curve_length = (car.position.distance_to(corner) + corner.distance_to(end) + car.position.distance_to(end)) * 0.5


## Finds what stops this car: a red light, a person or another car.
func _look_ahead(car: Car) -> void:
	var free := 40.0
	car.blocker = null
	if car.parked:
		return
	if car.curve.is_empty() and not car.police:
		var axis := 0 if absf(car.heading.x) > 0.5 else 1
		var stop := _to_crossing(car) - STOP_LINE - car.half
		var state := light(axis)
		if stop > -0.8 and (state == 2 or (state == 1 and stop > car.speed * car.speed / 14.0)):
			free = minf(free, stop)
	var reach := car.half + 3.0 + car.speed * car.speed / 9.0
	var side := car.heading.cross(Vector3.UP)
	if car.position.distance_squared_to(game.player.global_position) < 4900.0:
		for person in game.people_within(car.position + car.heading * reach * 0.5, reach):
			var offset: Vector3 = person.global_position - car.position
			var ahead := offset.dot(car.heading)
			if ahead > 0.0 and absf(offset.dot(side)) < 1.45:
				var gap := ahead - car.half - 1.1
				if gap < free:
					free = gap
					car.blocker = person
	for other in cars:
		if other == car:
			continue
		var offset := other.position - car.position
		var ahead := offset.dot(car.heading)
		if ahead > 0.0 and ahead < 32.0 and absf(offset.dot(side)) < 1.5:
			# Oncoming cars in a curve wait for the straight one, never both.
			if not other.curve.is_empty() and car.curve.is_empty():
				continue
			free = minf(free, ahead - car.half - other.half - 1.4)
	if car.police:
		var distance := car.position.distance_to(game.player.global_position)
		if distance < 13.0 or (distance < 30.0 and car.speed < 0.3 and free < 1.0):
			car.parked = true
			car.speed = 0.0
			car.model.set_instance_shader_parameter("lamps", Vector3(0.5, 0.2, 3.5))
	# Never wait for ever behind something that will not move.
	if car.waiting > 25.0 and car.position.distance_to(game.player.global_position) > 30.0:
		car.position = Vector3(1e5, 0, 0)
	car.limit = free


func _hit_player(car: Car) -> void:
	if car.speed < 2.5 or game.player.downed > 0.0:
		return
	var offset: Vector3 = game.player.global_position - car.position
	if absf(offset.y) > 1.2 or absf(offset.dot(car.heading)) > car.half + 0.35 or absf(offset.dot(car.heading.cross(Vector3.UP))) > 1.2:
		return
	if game.player.dodge_timer > 0.0:
		return
	game.player.take_hit(int(clampf(car.speed * 5.0, 15.0, 45.0)), car.position, "hit_body")
	game.sound.play_at("punch_heavy", game.player.global_position + Vector3.UP, 2.0, 0.8)
	car.speed = 0.5


# ---------------------------------------------------------------- pool

func _make(kind: String, paint: Color) -> Car:
	var car := Car.new()
	var size := World.car_size(kind)
	car.half = size.z * 0.5
	car.cruise = random.randf_range(7.5, 10.5)
	car.body = AnimatableBody3D.new()
	car.body.sync_to_physics = false
	car.body.collision_layer = 3
	add_child(car.body)
	car.model = World.car(car.body, kind, Vector3.ZERO, 0.0, paint)
	car.model.visibility_range_end = 0.0
	World.add_box(car.body, AABB(Vector3(-size.x * 0.5, 0.05, -size.z * 0.5), size))
	if is_instance_valid(game.sound):
		car.engine = game.sound.loop_on(car.body, "engine", -14.0, 22.0)
	cars.append(car)
	return car


## Puts a car on a random lane, out of sight unless the game just started.
func _place(car: Car, anywhere: bool = false) -> void:
	var player: Vector3 = game.player.global_position
	for attempt in 14:
		var heading: Vector3 = [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD][random.randi() % 4]
		var right := heading.cross(Vector3.UP)
		var line := (roundf(player.dot(right.abs()) / BLOCK) + random.randi_range(-1, 1)) * BLOCK
		var along := player.dot(heading.abs()) + random.randf_range(-92.0, 92.0)
		var position := right.abs() * line + right * LANE + heading.abs() * along
		var distance := position.distance_to(player)
		if distance > FARTHEST - 6.0 or absf(fposmod(along + 32.0, BLOCK) - 32.0) < 15.0:
			continue
		if not anywhere and (distance < NEAREST_SPAWN or (distance < 85.0 and game.player.camera.is_position_in_frustum(position))):
			continue
		if anywhere and distance < 12.0:
			continue
		var clear := true
		for other in cars:
			if other != car and other.position.distance_to(position) < 11.0:
				clear = false
				break
		if not clear:
			continue
		car.position = position
		car.heading = heading
		car.speed = car.cruise * 0.8
		car.curve.clear()
		car.waiting = 0.0
		car.limit = 10.0
		_choose_turn(car)
		car.body.global_transform = Transform3D(Basis(Vector3.UP, atan2(heading.x, heading.z)), position)
		car.body.reset_physics_interpolation()
		return


func dispatch_police(count: int) -> void:
	var present := 0
	for car in cars:
		if car.police:
			present += 1
	for i in range(present, count):
		var car := _make("police", Color(0.86, 0.87, 0.88))
		car.police = true
		car.cruise = 14.0
		car.siren = game.sound.loop_on(car.body, "siren", -4.0, 90.0)
		_place(car)


func dismiss_police() -> void:
	for car in cars.duplicate():
		if car.police:
			cars.erase(car)
			car.body.queue_free()


func shift_origin(amount: Vector3) -> void:
	for car in cars:
		car.position -= amount
		for i in car.curve.size():
			car.curve[i] -= amount
		car.body.global_position -= amount
