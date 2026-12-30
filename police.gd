extends Node3D

const OfficerScript = preload("res://officer.gd")
const HELICOPTER = preload("res://assets/preview/cars/helicopter.glb")

var game: Node3D
var heat := 0
var officers: Array[CharacterBody3D] = []
var last_report := 0
var last_seen := Vector3.ZERO
var unseen := 0.0
var arrest_time := 0.0
var fine_total := 0
var scene_level := 0
var helicopter: Node3D
var response: Node3D
var arrest_delay := 0.0
var disguised := false


func setup(owner_game: Node3D) -> void:
	game = owner_game


func _ready() -> void:
	response = Node3D.new()
	add_child(response)


func report(witness: CharacterBody3D, incident: int) -> void:
	if incident <= last_report:
		return
	last_report = incident
	heat = mini(5, heat + 1)
	last_seen = game.player.global_position
	unseen = 0.0
	game.say(witness.first_name, "I'm calling the police.", witness)
	_deploy()


func officer_attacked(officer: CharacterBody3D) -> void:
	heat = mini(5, maxi(2, heat + 1))
	last_seen = game.player.global_position
	unseen = 0.0
	game.say("Officer " + officer.first_name, "That's enough. You're under arrest.", officer)
	_deploy()


func talk(officer: CharacterBody3D) -> void:
	if heat == 1:
		game.say("Officer " + officer.first_name, "All right. Keep the peace.", officer)
		_clear()
	elif heat >= 2:
		game.say("Officer " + officer.first_name, "Stop moving and cooperate.", officer)


func _process(delta: float) -> void:
	if arrest_delay > 0.0:
		arrest_delay -= delta
		if arrest_delay <= 0.0:
			_finish_arrest()
		return
	if heat == 0:
		return
	var seen := heat >= 5 and _helicopter_sees_player()
	var arresting := false
	for officer in officers:
		if not is_instance_valid(officer) or officer.knocked_out:
			continue
		var distance := officer.global_position.distance_to(game.player.global_position)
		var can_see := distance < 22.0 and _has_line_of_sight(officer)
		if can_see:
			seen = true
		if heat >= 2 and distance < 1.8 and can_see and game.player.dodge_timer <= 0:
			arresting = true
	if seen:
		last_seen = game.player.global_position
		unseen = 0.0
	else:
		unseen += delta
	var outside: bool = game.player.global_position.distance_to(last_seen) > 65.0
	if unseen > (8.0 if outside else 20.0):
		heat -= 1
		unseen = 0.0
		if heat == 0:
			_clear()
			game.say("Milo", "Anyway.", game.player)
			return
	arrest_time = arrest_time + delta if arresting else maxf(0.0, arrest_time - delta * 2.0)
	if arrest_time >= 3.0:
		arrest()
	if is_instance_valid(helicopter):
		var target := last_seen + Vector3(0, 20, 0)
		helicopter.global_position = helicopter.global_position.lerp(target, minf(delta * 0.5, 1.0))


func _has_line_of_sight(officer: CharacterBody3D) -> bool:
	var query := PhysicsRayQueryParameters3D.create(officer.global_position + Vector3.UP * 1.4, game.player.global_position + Vector3.UP * 1.4)
	query.exclude = [officer.get_rid()]
	var result := get_world_3d().direct_space_state.intersect_ray(query)
	return result.is_empty() or result.collider == game.player


func _helicopter_sees_player() -> bool:
	if not is_instance_valid(helicopter):
		return false
	var target: Vector3 = game.player.global_position + Vector3.UP
	if helicopter.global_position.distance_to(target) > 38.0:
		return false
	var query := PhysicsRayQueryParameters3D.create(helicopter.global_position, target)
	var result := get_world_3d().direct_space_state.intersect_ray(query)
	return result.is_empty() or result.collider == game.player


func _deploy() -> void:
	var count := 1 if heat == 1 else (2 if heat < 5 else 4)
	while officers.size() < count:
		var officer: CharacterBody3D = OfficerScript.new()
		officer.controller = self
		officer.first_name = ["Morgan", "Lee", "Drew", "Vale"][officers.size()]
		officer.temper = ["patient", "stern", "alert", "focused"][officers.size()]
		officer.role = ["baton", "taser", "baton", "tactical"][officers.size()]
		response.add_child(officer)
		var spawn: Vector3 = game.player.global_position + Vector3(12 + officers.size() * 2, 0, 6)
		var map := get_world_3d().navigation_map
		if NavigationServer3D.map_get_iteration_id(map) > 0:
			spawn = NavigationServer3D.map_get_closest_point(map, spawn) + Vector3.UP * 0.1
		officer.global_position = spawn
		officers.append(officer)
	if heat >= 3 and is_instance_valid(game.traffic):
		game.traffic.dispatch_police(1 if heat == 3 else 3)
	if heat >= 5 and not is_instance_valid(helicopter):
		helicopter = Node3D.new()
		response.add_child(helicopter)
		helicopter.global_position = game.player.global_position + Vector3(0, 20, 0)
		var model: Node3D = HELICOPTER.instantiate()
		model.scale = Vector3.ONE * 3.0
		helicopter.add_child(model)
		var light := SpotLight3D.new()
		light.rotation_degrees.x = -90
		light.spot_range = 30
		light.spot_angle = 20
		light.light_energy = 5
		helicopter.add_child(light)
		game.sound.loop_on(helicopter, "rotor", 0.0, 120.0)
	scene_level = maxi(scene_level, heat)


func arrest() -> void:
	if arrest_delay > 0.0:
		return
	if is_instance_valid(game.player.sitting_seat):
		game.player._stand_up()
	game.player.arrested = true
	game.player.combat.cancel()
	game.player.animator.play("m_cower", 0.25, 0.3)
	game.say("Officer Morgan", "You're under arrest.")
	arrest_delay = 1.5
	if is_instance_valid(game.hud):
		game.hud.blackout(1.0, 1.1, "Arrested. The fine is $%d." % (100 * heat))


func _finish_arrest() -> void:
	fine_total += 100 * heat
	game.player.health = 100
	game.player.global_position = game.spawn_point()
	game.player.reset_physics_interpolation()
	game.player.pivot.global_position = game.player.global_position + game.player.HEAD_HEIGHT
	game.player.move = Vector3.ZERO
	game.player.downed = 0.0
	game.player.animator.release(0.1)
	game.player.velocity = Vector3.ZERO
	game.player.stun_timer = 0.0
	game.player.dodge_timer = 0.0
	game.player.action_cooldown = 0.0
	game.player.blocking = false
	game.player.punch_held = false
	game.player.arrested = false
	game.say("Officer Morgan", "Fine issued. Stay out of trouble.")
	_clear()


func disguise() -> void:
	if heat > 0 and not disguised and unseen >= 2.0:
		disguised = true
		unseen += 8.0
		game.say("Milo", "Different shirt. Same day.", game.player)


func _clear() -> void:
	heat = 0
	unseen = 0.0
	arrest_time = 0.0
	arrest_delay = 0.0
	disguised = false
	scene_level = 0
	helicopter = null
	for child in response.get_children():
		child.queue_free()
	officers.clear()
	if is_instance_valid(game.traffic):
		game.traffic.dismiss_police()


func shift_origin(amount: Vector3) -> void:
	last_seen -= amount
	for node in response.get_children():
		node.global_position -= amount
		if node.has_method("shift_origin"):
			node.shift_origin(amount)
