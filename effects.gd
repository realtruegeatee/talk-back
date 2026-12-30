extends Node3D

## Pooled one-shot particles for hits, dust and tyre smoke.

var pools := {}


func impact(location: Vector3, direction: Vector3, heavy: bool) -> void:
	_emit("spark", 6, location, direction, 1.35 if heavy else 0.9)
	if heavy:
		_emit("puff", 4, location, direction, 0.7)


func dust(location: Vector3) -> void:
	_emit("puff", 4, location + Vector3.UP * 0.1, Vector3.UP, 1.4)


func _emit(kind: String, count: int, location: Vector3, direction: Vector3, size: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if not pools.has(kind):
		pools[kind] = {"next": 0, "items": []}
	var pool: Dictionary = pools[kind]
	if pool.items.size() < count:
		pool.items.append(_make(kind))
		add_child(pool.items[-1])
	var item: GPUParticles3D = pool.items[pool.next % pool.items.size()]
	pool.next += 1
	item.global_position = location
	item.scale = Vector3.ONE * size
	if absf(direction.normalized().y) < 0.99:
		item.look_at(location + direction, Vector3.UP)
	else:
		item.rotation = Vector3(PI / 2.0, 0, 0)
	item.restart()


## Builds one of each up front so the first punch does not compile shaders.
func warm_up() -> void:
	impact(Vector3(0, -30, 0), Vector3.FORWARD, true)


func _make(kind: String) -> GPUParticles3D:
	var particles := GPUParticles3D.new()
	particles.one_shot = true
	particles.emitting = false
	particles.explosiveness = 1.0
	particles.fixed_fps = 0
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.visibility_aabb = AABB(Vector3(-2, -2, -2), Vector3(4, 4, 4))
	var process := ParticleProcessMaterial.new()
	process.direction = Vector3(0, 0.25, -1)
	var quad := QuadMesh.new()
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = _soft_dot()
	var ramp := Gradient.new()
	var ramp_texture := GradientTexture1D.new()
	ramp_texture.gradient = ramp
	process.color_ramp = ramp_texture
	if kind == "spark":
		# Fine sweat and dust thrown off by a hit.
		particles.amount = 14
		particles.lifetime = 0.32
		process.spread = 48.0
		process.initial_velocity_min = 1.2
		process.initial_velocity_max = 4.2
		process.gravity = Vector3(0, -7.0, 0)
		process.scale_min = 0.4
		process.scale_max = 1.2
		quad.size = Vector2(0.03, 0.03)
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ramp.colors = PackedColorArray([Color(1, 0.97, 0.9, 0.9), Color(1, 0.95, 0.88, 0.0)])
	else:
		particles.amount = 9
		particles.lifetime = 0.75
		process.spread = 80.0
		process.initial_velocity_min = 0.3
		process.initial_velocity_max = 1.1
		process.gravity = Vector3(0, 0.2, 0)
		process.damping_min = 1.0
		process.damping_max = 2.0
		process.scale_min = 0.7
		process.scale_max = 1.5
		quad.size = Vector2(0.3, 0.3)
		ramp.colors = PackedColorArray([Color(0.62, 0.58, 0.52, 0.12), Color(0.72, 0.68, 0.62, 0.0)])
	quad.material = material
	particles.process_material = process
	particles.draw_pass_1 = quad
	return particles


static func _soft_dot() -> GradientTexture2D:
	var texture := GradientTexture2D.new()
	texture.width = 32
	texture.height = 32
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	texture.gradient = gradient
	return texture
