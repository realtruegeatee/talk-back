extends Node3D

const HumanVisual = preload("res://preview_human.gd")
const WorldAssets = preload("res://preview_assets.gd")
const PUNCH_SOUNDS = [
	preload("res://assets/preview/audio/impactPunch_medium_000.ogg"),
	preload("res://assets/preview/audio/impactPunch_medium_001.ogg"),
	preload("res://assets/preview/audio/impactPunch_heavy_000.ogg")
]
const WHOOSH_SOUNDS = [
	preload("res://assets/preview/audio/swosh-01.wav"),
	preload("res://assets/preview/audio/swosh-04.wav"),
	preload("res://assets/preview/audio/swosh-06.wav")
]
const GRUNT_SOUNDS = [
	preload("res://assets/preview/audio/slightscream-01.wav"),
	preload("res://assets/preview/audio/slightscream-02.wav"),
	preload("res://assets/preview/audio/slightscream-08.wav")
]
const SOFT_SOUNDS = [
	preload("res://assets/preview/audio/impactSoft_medium_000.ogg"),
	preload("res://assets/preview/audio/impactSoft_medium_001.ogg")
]
const SLAP_SOUNDS = [
	preload("res://assets/preview/audio/qubodupImpactMeat01.ogg"),
	preload("res://assets/preview/audio/qubodupImpactMeat02.ogg")
]

var player: CharacterBody3D
var dummy: Node3D
var player_model: Node3D
var dummy_model: Node3D
var player_anim: AnimationPlayer
var player_skeleton: Skeleton3D
var dummy_anim: AnimationPlayer
var dummy_bubble: Label3D
var camera: Camera3D
var camera_pivot: Node3D
var spring_arm: SpringArm3D
var ui: Label
var state_label: Label
var target_panel: PanelContainer
var mood_bar: ProgressBar
var target_label: Label
var sound: AudioStreamPlayer
var whoosh_sound: AudioStreamPlayer
var grunt_sound: AudioStreamPlayer
var thud_sound: AudioStreamPlayer
var slap_sound: AudioStreamPlayer
var fall_sound: AudioStreamPlayer
var attack := 0
var attack_time := 0.0
var attack_hit := false
var contact_pending := false
var combo := 0
var combo_window := 0.0
var punch_queued := false
var queued_charged := false
var hit_flash := 0.0
var shake := 0.0
var camera_kick := 0.0
var knockout := false
var hits := 0
var camera_target := Vector3.ZERO
var base_fov := 58.0
var attack_speed := 1.0
var charge_started := 0
var dodge_time := 0.0
var dodge_cooldown := 0.0
var practice_attacks := false
var dummy_cooldown := 2.0
var dummy_attacking := false
var dummy_struck := false
var dummy_reacting := false
var dummy_knockback := Vector3.ZERO
var dummy_reaction: Tween
var dummy_spawn := Vector3(0.7, 0.05, -0.3)
var dummy_ko_time := 0.0
var dummy_recovery: Tween
var jump_requested := false
var landing := false
var has_been_grounded := false
var slow_until := 0
var freeze_until := 0
var slow_after_hit := false
var player_reaction_time := 0.0
var fps_label: Label
var benchmark_time := 0.0
var benchmark_min := 10000
var benchmark_saved := false


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if freeze_until > 0 and now >= freeze_until:
		freeze_until = 0
		if slow_after_hit:
			Engine.time_scale = 0.35
			slow_until = now + 180
			slow_after_hit = false
		else:
			Engine.time_scale = 1.0
	if slow_until > 0 and now >= slow_until:
		slow_until = 0
		Engine.time_scale = 1.0
	if is_instance_valid(target_panel):
		var offset := dummy.global_position - camera.global_position
		var visible_target := offset.length() < 12.0 and (-camera.global_basis.z).dot(offset.normalized()) > 0.9
		target_panel.visible = visible_target and not knockout
		mood_bar.value = minf(hits * 34.0, 100.0)
		target_label.text = "RILEY   /   " + ("ANGRY" if hits >= 2 else ("WARY" if hits > 0 else "WATCHFUL"))
		if charge_started > 0 and now - charge_started >= 450 and attack == 0:
			state_label.text = "CHARGED — release to swing"
	benchmark_time += _delta
	if benchmark_time > 3.0:
		var fps := Engine.get_frames_per_second()
		if fps > 0:
			benchmark_min = mini(benchmark_min, fps)
			fps_label.text = "%d FPS" % fps
	if benchmark_time >= 13.0 and not benchmark_saved:
		benchmark_saved = true
		var stamp := Time.get_datetime_string_from_system().replace(":", "-")
		var file := FileAccess.open("user://talk-back-performance-" + stamp + ".txt", FileAccess.WRITE)
		if file == null:
			push_error("Could not save preview performance measurement")
		else:
			file.store_string("GPU: %s\nMinimum reported FPS in a 10-second preview window: %d\n" % [RenderingServer.get_video_adapter_name(), benchmark_min])


func _ready() -> void:
	_world()
	_characters()
	_hud()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(delta: float) -> void:
	_advance_player_animation(delta)
	if combo_window > 0.0:
		combo_window -= delta
	dodge_time = maxf(0.0, dodge_time - delta)
	dodge_cooldown = maxf(0.0, dodge_cooldown - delta)
	player_reaction_time = maxf(0.0, player_reaction_time - delta)
	var move := Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
	).normalized()
	var direction := camera_pivot.global_basis.x * move.x + camera_pivot.global_basis.z * move.y
	direction.y = 0.0
	direction = direction.normalized()
	var sprinting := Input.is_physical_key_pressed(KEY_SHIFT)
	var speed := 7.75 if sprinting else 3.1
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		speed = 1.5
	if dodge_time > 0.0:
		if direction.length() < 0.1:
			direction = camera_pivot.global_basis.x
		speed = 7.5
	if attack > 0:
		speed = 0.0
		attack_time += delta
		if not player_anim.is_playing():
			attack = 0
			if punch_queued:
				var charged := queued_charged
				punch_queued = false
				_start_punch(charged)
	elif player_reaction_time > 0.0:
		speed = 0.0
	elif direction.length() > 0.1:
		player_model.rotation.y = lerp_angle(player_model.rotation.y, atan2(direction.x, direction.z), delta * 12.0)
		if player.is_on_floor() and not landing:
			if sprinting:
				_play_named(player_anim, "locomotion/Sprint")
			else:
				_play(player_anim, "Walk")
	else:
		if player.is_on_floor() and not landing:
			_play(player_anim, "Idle")
	var tilt := -0.16 if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) else (0.25 if dodge_time > 0 else 0.0)
	player_model.rotation.z = lerpf(player_model.rotation.z, tilt, minf(delta * 12.0, 1.0))
	player.velocity.x = direction.x * speed
	player.velocity.z = direction.z * speed
	var was_on_floor := player.is_on_floor()
	if jump_requested and was_on_floor and attack == 0:
		player.velocity.y = 7.0
		landing = false
		_play_named(player_anim, "locomotion/Jump_Start", true)
	jump_requested = false
	player.velocity.y -= 20.0 * delta
	player.move_and_slide()
	if dummy_knockback.length_squared() > 0.001:
		var collision := (dummy as CharacterBody3D).move_and_collide(dummy_knockback * delta)
		if collision:
			dummy_knockback = Vector3.ZERO
		else:
			dummy_knockback = dummy_knockback.move_toward(Vector3.ZERO, delta * 16.0)
	if not was_on_floor and player.is_on_floor() and has_been_grounded:
		landing = true
		_play_named(player_anim, "locomotion/Jump_Land", true)
	elif not player.is_on_floor() and player.velocity.y <= 0.0 and attack == 0:
		_play_named(player_anim, "locomotion/Jump")
	if player.is_on_floor():
		has_been_grounded = true
	if landing and not player_anim.is_playing():
		landing = false
	if knockout and dummy_ko_time > 0.0:
		dummy_ko_time -= delta
		if dummy_ko_time <= 0.0:
			_get_up_dummy()
	if dummy_reacting and not dummy_anim.is_playing():
		dummy_reacting = false
		if not knockout and not dummy_attacking:
			_play(dummy_anim, "Idle", 1.0, true)
	_practice_step(delta)
	camera_target = camera_target.lerp(player.global_position + Vector3(0, 1.65, 0), 1.0 - exp(-8.0 * delta))
	camera_pivot.global_position = camera_target
	if hit_flash > 0.0:
		hit_flash -= delta
		if hit_flash <= 0.0:
			_set_flash(dummy_model, false)
	shake = maxf(0.0, shake - delta * 3.0)
	camera.h_offset = randf_range(-shake, shake) * 0.08
	camera.v_offset = randf_range(-shake, shake) * 0.06
	camera_kick = lerpf(camera_kick, 0.0, minf(delta * 12.0, 1.0))
	camera.rotation.x = camera_kick
	camera.fov = lerpf(camera.fov, base_fov + (4.0 if sprinting and direction.length() > 0.1 else 0.0), delta * 8.0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		camera_pivot.rotate_y(-event.relative.x * 0.003)
		spring_arm.rotation.x = clampf(spring_arm.rotation.x - event.relative.y * 0.003, -1.05, 0.48)
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		elif event.keycode == KEY_R:
			_reset_dummy()
		elif event.keycode == KEY_T:
			practice_attacks = not practice_attacks
			state_label.text = "Counterattacks " + ("ON" if practice_attacks else "OFF")
		elif event.keycode == KEY_SPACE:
			jump_requested = true
		elif event.keycode == KEY_CTRL and dodge_cooldown <= 0.0:
			dodge_time = 0.3
			dodge_cooldown = 0.8
			_play_random(whoosh_sound, WHOOSH_SOUNDS)
		elif event.keycode == KEY_F12:
			await RenderingServer.frame_post_draw
			var stamp := Time.get_datetime_string_from_system().replace(":", "-")
			var path := OS.get_user_data_dir().path_join("talk-back-screenshot-" + stamp + ".png")
			var error := get_viewport().get_texture().get_image().save_png(path)
			state_label.text = "Screenshot: " + path if error == OK else "Screenshot failed: %s" % error
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			charge_started = 0
		elif event.pressed:
			charge_started = Time.get_ticks_msec()
		elif not event.pressed and charge_started > 0:
			var charged := Time.get_ticks_msec() - charge_started >= 450
			charge_started = 0
			_request_punch(charged)


func _request_punch(charged: bool) -> void:
	if attack > 0:
		punch_queued = true
		queued_charged = charged
	else:
		_start_punch(charged)


func _start_punch(charged: bool = false) -> void:
	combo = 4 if charged else ((combo % 3) + 1 if combo_window > 0.0 else 1)
	combo_window = 1.25
	attack = combo
	attack_time = 0.0
	attack_hit = false
	contact_pending = false
	attack_speed = 1.25 if combo < 3 else (0.8 if charged else 0.9)
	var forward := -camera_pivot.global_basis.z
	player_model.rotation.y = atan2(forward.x, forward.z)
	player_anim.play(["combat/Jab", "combat/Cross", "combat/Hook", "combat/Charged"][combo - 1], 0.12, attack_speed)
	state_label.text = ["JAB", "CROSS", "HEAVY", "CHARGED"][combo - 1] + " — experimental timing"


func _on_player_whoosh() -> void:
	if attack > 0:
		_play_random(whoosh_sound, WHOOSH_SOUNDS)


func _on_player_contact() -> void:
	if attack > 0 and not attack_hit:
		attack_hit = true
		contact_pending = true


func _advance_player_animation(delta: float) -> void:
	player_anim.advance(delta)
	if contact_pending:
		contact_pending = false
		_impact()


func _impact() -> void:
	var offset := dummy.global_position - player.global_position
	offset.y = 0.0
	var forward := -camera_pivot.global_basis.z
	forward.y = 0.0
	if knockout or offset.length() > 2.2 or forward.normalized().dot(offset.normalized()) < 0.15 or not _fist_reaches_dummy():
		state_label.text = "MISSED"
		return
	hits += 1
	dummy_attacking = false
	dummy_cooldown = 2.0
	dummy_bubble.text = "Hey! Watch it!" if hits == 1 else "You picked the wrong sidewalk."
	var heavy := attack >= 3
	shake = 1.0 if heavy else 0.6
	camera_kick = -0.055 if heavy else -0.025
	camera.fov = base_fov + (4.0 if heavy else 2.0)
	freeze_until = Time.get_ticks_msec() + 85
	slow_until = 0
	slow_after_hit = heavy or hits >= 3
	Engine.time_scale = 0.0
	_set_flash(dummy_model, true)
	hit_flash = 0.12
	sound.stream = PUNCH_SOUNDS[mini(attack - 1, 2)]
	sound.pitch_scale = randf_range(0.93, 1.08)
	sound.play()
	_play_random(slap_sound, SLAP_SOUNDS)
	thud_sound.stream = SOFT_SOUNDS[randi() % SOFT_SOUNDS.size()]
	thud_sound.pitch_scale = 0.78 if heavy else randf_range(0.92, 1.06)
	thud_sound.play()
	grunt_sound.stream = GRUNT_SOUNDS[randi() % GRUNT_SOUNDS.size()]
	grunt_sound.pitch_scale = randf_range(0.92, 1.08)
	grunt_sound.play()
	_impact_particles(dummy.global_position + Vector3(0, 1.2, 0), offset.normalized(), heavy)
	dummy_knockback = offset.normalized() * (4.0 if heavy else 2.4)
	if dummy_reaction and dummy_reaction.is_valid():
		dummy_reaction.kill()
	if hits >= 3:
		knockout = true
		dummy_ko_time = 5.0
		dummy_reacting = false
		_play(dummy_anim, "Idle", 1.0, true)
		dummy_recovery = create_tween()
		dummy_recovery.tween_property(dummy_model, "rotation:z", PI / 2.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		dummy_recovery.tween_callback(_dummy_landed)
		state_label.text = "KNOCKOUT — dummy will get up"
	else:
		dummy_reacting = true
		_play_named(dummy_anim, "locomotion/Hit_Knockback", true)
		var side := dummy_model.global_basis.x.dot(offset.normalized())
		dummy_model.rotation.z = clampf(side * 0.22, -0.22, 0.22)
		dummy_reaction = create_tween()
		dummy_reaction.tween_property(dummy_model, "rotation:z", 0.0, 0.3)
		state_label.text = "CONTACT — %d / 3" % hits


func _fist_reaches_dummy() -> bool:
	var bone := player_skeleton.find_bone("Fist.L" if attack == 1 else "Fist.R")
	var fist := player_skeleton.to_global(player_skeleton.get_bone_global_pose(bone).origin)
	var target := dummy.global_position
	target.y = clampf(fist.y, target.y + 0.35, target.y + 1.45)
	return fist.distance_to(target) <= 0.6


func _reset_dummy() -> void:
	hits = 0
	knockout = false
	dummy_attacking = false
	dummy_reacting = false
	dummy_ko_time = 0.0
	if dummy_recovery and dummy_recovery.is_valid():
		dummy_recovery.kill()
	dummy_model.rotation.z = 0.0
	dummy_cooldown = 2.0
	dummy_knockback = Vector3.ZERO
	if dummy_reaction and dummy_reaction.is_valid():
		dummy_reaction.kill()
	dummy.position = dummy_spawn
	_set_flash(dummy_model, false)
	hit_flash = 0.0
	dummy_bubble.text = "Enjoying the view?"
	_play(dummy_anim, "Idle", 1.0, true)
	state_label.text = "Dummy reset"


func _get_up_dummy() -> void:
	dummy_recovery = create_tween()
	dummy_recovery.tween_property(dummy_model, "rotation:z", 0.0, 0.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	dummy_recovery.tween_callback(_finish_dummy_recovery)


func _dummy_landed() -> void:
	_play_random(fall_sound, SOFT_SOUNDS)
	_impact_particles(dummy.global_position + Vector3(0, 0.12, 0), Vector3.UP, true, Color(0.65, 0.56, 0.43, 0.7))


func _finish_dummy_recovery() -> void:
	knockout = false
	hits = 0
	dummy_cooldown = 2.0
	_play(dummy_anim, "Idle", 1.0, true)
	state_label.text = "Dummy recovered"


func _practice_step(delta: float) -> void:
	if knockout or not practice_attacks:
		return
	dummy_cooldown -= delta
	if not dummy_attacking and not dummy_reacting and dummy_cooldown <= 0.0:
		dummy_cooldown = 2.5
		dummy_attacking = true
		dummy_struck = false
		_play(dummy_anim, "Punch", 0.9, true)
		state_label.text = "INCOMING — block or dodge"
	if dummy_attacking and not dummy_struck and dummy_anim.current_animation_position >= 0.20:
		dummy_struck = true
		if dummy.global_position.distance_to(player.global_position) < 2.5:
			if dodge_time > 0.0:
				var perfect := dodge_time > 0.18
				state_label.text = "PERFECT DODGE" if perfect else "DODGED"
				_play_random(whoosh_sound, WHOOSH_SOUNDS)
				if perfect:
					_impact_particles(player.global_position + Vector3(0, 1.0, 0), Vector3.UP, false, Color(0.45, 0.85, 1.0, 0.8))
			elif Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
				state_label.text = "BLOCKED"
				_play_random(thud_sound, SOFT_SOUNDS)
				_impact_particles(player.global_position + Vector3(0, 1.0, 0), Vector3.UP, false, Color(1.0, 0.74, 0.3, 0.8))
			else:
				state_label.text = "HIT"
				_play_random(sound, PUNCH_SOUNDS)
				shake = 0.55
				player_reaction_time = 0.55
				_play(player_anim, "RecieveHit", 1.0, true)
	if dummy_attacking and not dummy_anim.is_playing():
		dummy_attacking = false
		_play(dummy_anim, "Idle", 1.0, true)


func _play_random(audio: AudioStreamPlayer, samples: Array) -> void:
	audio.stream = samples[randi() % samples.size()]
	audio.pitch_scale = randf_range(0.93, 1.07)
	audio.play()


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _play(anim: AnimationPlayer, suffix: String, speed: float = 1.0, force: bool = false) -> void:
	var clip := "CharacterArmature|" + suffix
	if anim.has_animation(clip) and (force or anim.current_animation != clip or not anim.is_playing()):
		anim.play(clip, 0.12, speed)


func _play_named(anim: AnimationPlayer, clip: String, force: bool = false) -> void:
	if not anim.has_animation(clip):
		push_error("Missing animation: " + clip)
	elif force or anim.current_animation != clip or not anim.is_playing():
		anim.play(clip, 0.12)


func _set_flash(node: Node, enabled: bool) -> void:
	if node is GeometryInstance3D:
		if enabled:
			var material := StandardMaterial3D.new()
			material.albedo_color = Color.WHITE
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			node.material_overlay = material
		else:
			node.material_overlay = null
	for child in node.get_children():
		_set_flash(child, enabled)


func _characters() -> void:
	player = CharacterBody3D.new()
	add_child(player)
	player.position = Vector3(0, 0.05, 2.0)
	var collider := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.height = 1.8
	shape.radius = 0.35
	collider.shape = shape
	collider.position.y = 0.9
	player.add_child(collider)
	player_model = HumanVisual.create(player, false, Color(0.7, 0.47, 0.34))
	player_model.rotation.y = PI
	player_anim = _animation(player_model)
	player_skeleton = HumanVisual.find_skeleton(player_model)
	HumanVisual.add_locomotion(player_model)
	_add_combat_animations(player_anim)
	player_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	player_anim.callback_mode_method = AnimationMixer.ANIMATION_CALLBACK_MODE_METHOD_IMMEDIATE
	_play(player_anim, "Idle")
	dummy = CharacterBody3D.new()
	add_child(dummy)
	dummy.position = dummy_spawn
	var dummy_collider := CollisionShape3D.new()
	var dummy_shape := CapsuleShape3D.new()
	dummy_shape.height = 1.8
	dummy_shape.radius = 0.35
	dummy_collider.shape = dummy_shape
	dummy_collider.position.y = 0.9
	dummy.add_child(dummy_collider)
	dummy_model = HumanVisual.create(dummy, true, Color(0.76, 0.54, 0.4))
	dummy_anim = _animation(dummy_model)
	HumanVisual.add_locomotion(dummy_model)
	_play(dummy_anim, "Idle")
	dummy_bubble = Label3D.new()
	dummy.add_child(dummy_bubble)
	dummy_bubble.position = Vector3(0, 2.5, 0)
	dummy_bubble.text = "Enjoying the view?"
	dummy_bubble.font_size = 40
	dummy_bubble.pixel_size = 0.006
	dummy_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	dummy_bubble.modulate = Color(1.0, 0.96, 0.84)
	dummy_bubble.outline_modulate = Color(0.12, 0.09, 0.11)
	dummy_bubble.outline_size = 10
	camera_pivot = Node3D.new()
	add_child(camera_pivot)
	camera_target = player.position + Vector3(0, 1.65, 0)
	camera_pivot.position = camera_target
	spring_arm = SpringArm3D.new()
	spring_arm.position = Vector3(0.65, 0.05, 0)
	spring_arm.rotation.x = -0.12
	spring_arm.spring_length = 4.2
	var camera_shape := SphereShape3D.new()
	camera_shape.radius = 0.2
	spring_arm.shape = camera_shape
	camera_pivot.add_child(spring_arm)
	spring_arm.add_excluded_object(player.get_rid())
	camera = Camera3D.new()
	camera.fov = base_fov
	spring_arm.add_child(camera)
	camera.current = true
	sound = AudioStreamPlayer.new()
	add_child(sound)
	whoosh_sound = AudioStreamPlayer.new()
	add_child(whoosh_sound)
	grunt_sound = AudioStreamPlayer.new()
	grunt_sound.volume_db = -6
	add_child(grunt_sound)
	thud_sound = AudioStreamPlayer.new()
	thud_sound.volume_db = -7
	add_child(thud_sound)
	slap_sound = AudioStreamPlayer.new()
	slap_sound.volume_db = -9
	add_child(slap_sound)
	fall_sound = AudioStreamPlayer.new()
	fall_sound.volume_db = -5
	add_child(fall_sound)


func _impact_particles(location: Vector3, direction: Vector3, heavy: bool, color: Color = Color(1.0, 0.85, 0.58, 0.8)) -> void:
	var particles := GPUParticles3D.new()
	add_child(particles)
	particles.global_position = location
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.amount = 18 if heavy else 10
	particles.lifetime = 0.38
	var material := ParticleProcessMaterial.new()
	material.direction = direction + Vector3.UP * 0.4
	material.spread = 65
	material.initial_velocity_min = 1.3
	material.initial_velocity_max = 3.2 if heavy else 2.4
	material.gravity = Vector3(0, -6.0, 0)
	material.scale_min = 0.03
	material.scale_max = 0.09
	material.color = color
	particles.process_material = material
	var draw := SphereMesh.new()
	draw.radius = 0.06
	draw.height = 0.12
	particles.draw_pass_1 = draw
	particles.emitting = true
	get_tree().create_timer(1.0).timeout.connect(particles.queue_free)


func _animation(root: Node) -> AnimationPlayer:
	if root is AnimationPlayer:
		return root
	for child in root.get_children():
		var found := _animation(child)
		if found != null:
			return found
	return null


func _add_combat_animations(anim: AnimationPlayer) -> void:
	var library := AnimationLibrary.new()
	var names := ["Jab", "Cross", "Hook", "Charged"]
	var sources := ["Punch_Jab", "Punch_Cross", "Melee_Hook", "Melee_Hook"]
	var contacts := [0.20, 0.26, 0.28, 0.424]
	var whooshes := [0.12, 0.18, 0.20, 0.34]
	for i in names.size():
		var clip: Animation = anim.get_animation("locomotion/" + sources[i]).duplicate(true)
		if names[i] == "Charged":
			for track in clip.get_track_count():
				for key in range(clip.track_get_key_count(track) - 1, -1, -1):
					var time := clip.track_get_key_time(track, key)
					var retimed := time * 1.8 if time <= 0.2 else (0.36 + (time - 0.2) * 0.8 if time <= 0.28 else 0.424 + (time - 0.28) * 1.2)
					clip.track_set_key_time(track, key, retimed)
			clip.length = 0.424 + (clip.length - 0.28) * 1.2
		var contact_track: int = clip.add_track(Animation.TYPE_METHOD)
		clip.track_set_path(contact_track, anim.get_node(anim.root_node).get_path_to(self))
		clip.track_insert_key(contact_track, contacts[i], {"method": "_on_player_contact", "args": []})
		clip.track_insert_key(contact_track, whooshes[i], {"method": "_on_player_whoosh", "args": []})
		library.add_animation(names[i], clip)
	anim.add_animation_library("combat", library)


func _asset(path: String, pos: Vector3, size: float = 1.0, yaw: float = 0.0) -> void:
	if not path.contains("/roads/road-straight"):
		WorldAssets.add_solid(self, path, pos, Vector3.ONE * size, yaw)
		return
	var scene: PackedScene = load(path)
	var model := scene.instantiate() as Node3D
	add_child(model)
	model.position = pos
	model.scale = Vector3.ONE * size
	model.rotation.y = yaw


func _surface(size: Vector3, position: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	add_child(body)
	body.position = position
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mesh.material_override = mat
	body.add_child(mesh)


func _world() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_material := PhysicalSkyMaterial.new()
	sky_material.rayleigh_coefficient = 1.5
	sky_material.turbidity = 6.0
	sky.sky_material = sky_material
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 1.15
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 0.9
	e.ssao_enabled = true
	e.ssao_intensity = 1.5
	e.glow_enabled = true
	e.glow_intensity = 0.18
	e.fog_enabled = true
	e.fog_light_color = Color(0.69, 0.57, 0.48)
	e.fog_density = 0.005
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-28, -35, 0)
	sun.light_color = Color(1.0, 0.76, 0.54)
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	sun.light_angular_distance = 3.0
	sun.directional_shadow_max_distance = 55.0
	add_child(sun)
	_surface(Vector3(70, 0.3, 70), Vector3(0, -0.25, 0), Color(0.68, 0.63, 0.48))
	for x in range(-2, 3):
		for z in range(-2, 3):
			_asset("res://assets/preview/roads/road-straight.glb", Vector3(x * 5, -0.04, z * 5), 5.0)
	for i in range(4):
		var x := -12.0 + i * 7.0
		_asset("res://assets/preview/city/building-%s.glb" % ["a", "b", "c", "d"][i], Vector3(x, 0, -10), 6.0)
		_asset("res://assets/preview/nature/tree_palm%s.glb" % ("" if i % 2 == 0 else "Tall"), Vector3(x + 2.5, 0, -5.8), 3.5)
	_sign("TIDE & TONIC", Vector3(-5.0, 4.3, -6.99))
	_sign("MORNING MARKET", Vector3(2.0, 4.3, -6.99))
	_asset("res://assets/preview/city/detail-parasol-a.glb", Vector3(5, 0.08, -6), 3.0)
	_asset("res://assets/preview/cars/sedan.glb", Vector3(-6, 0.1, 4), 3.0, PI / 2.0)
	_asset("res://assets/preview/roads/road-sign-stop.glb", Vector3(7, 0.05, -4), 3.5)
	_asset("res://assets/preview/roads/traffic-light.glb", Vector3(-8, 0.05, -4), 3.5)


func _sign(text: String, pos: Vector3) -> void:
	var label := Label3D.new()
	add_child(label)
	label.position = pos
	label.text = text
	label.font_size = 48
	label.pixel_size = 0.012
	label.modulate = Color(0.24, 0.12, 0.08)
	label.outline_size = 1
	label.outline_modulate = Color(0.95, 0.82, 0.65)


func _hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	ui = Label.new()
	ui.position = Vector2(24, 18)
	ui.text = "TALK BACK   /   CORNER LAB\nWASD move   •   Shift sprint   •   Mouse look\nClick punch   •   Hold click charge   •   Right click block   •   Space jump   •   Ctrl dodge\nT toggle counterattacks   •   R reset   •   Esc release mouse   •   F12 screenshot"
	ui.add_theme_font_size_override("font_size", 17)
	ui.add_theme_color_override("font_shadow_color", Color.BLACK)
	ui.add_theme_constant_override("shadow_offset_x", 2)
	ui.add_theme_constant_override("shadow_offset_y", 2)
	layer.add_child(ui)
	state_label = Label.new()
	state_label.position = Vector2(24, 145)
	state_label.add_theme_font_size_override("font_size", 20)
	state_label.text = "EXPERIMENTAL PREVIEW — approach the dummy"
	layer.add_child(state_label)
	target_panel = PanelContainer.new()
	target_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	target_panel.position = Vector2(-270, 20)
	target_panel.size = Vector2(240, 75)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.08, 0.1, 0.14, 0.9)
	panel_style.content_margin_left = 14
	panel_style.content_margin_right = 14
	panel_style.content_margin_top = 9
	panel_style.content_margin_bottom = 9
	panel_style.corner_radius_top_left = 4
	panel_style.corner_radius_top_right = 4
	panel_style.corner_radius_bottom_left = 4
	panel_style.corner_radius_bottom_right = 4
	target_panel.add_theme_stylebox_override("panel", panel_style)
	layer.add_child(target_panel)
	fps_label = Label.new()
	fps_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	fps_label.position = Vector2(-105, -36)
	fps_label.text = "FPS --"
	fps_label.add_theme_font_size_override("font_size", 16)
	layer.add_child(fps_label)
	var box := VBoxContainer.new()
	target_panel.add_child(box)
	target_label = Label.new()
	target_label.add_theme_font_size_override("font_size", 16)
	target_label.text = "RILEY   /   WATCHFUL"
	box.add_child(target_label)
	mood_bar = ProgressBar.new()
	mood_bar.max_value = 100
	mood_bar.show_percentage = false
	mood_bar.custom_minimum_size = Vector2(210, 8)
	var background := StyleBoxFlat.new()
	background.bg_color = Color(0.24, 0.28, 0.3)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.99, 0.53, 0.27)
	mood_bar.add_theme_stylebox_override("background", background)
	mood_bar.add_theme_stylebox_override("fill", fill)
	box.add_child(mood_bar)
