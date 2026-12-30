extends RefCounted

## Sky photo, sun and grading. The sun stands exactly where the photo shows it.

const SUN_UV := Vector2(0.5928, 0.2305)
const HAZE := Color(0.70, 0.77, 0.85)


static func sun_direction() -> Vector3:
	var azimuth := (SUN_UV.x - 0.5) * TAU
	var polar := SUN_UV.y * PI
	return Vector3(sin(azimuth) * sin(polar), cos(polar), -cos(azimuth) * sin(polar))


static func environment() -> Environment:
	var result := Environment.new()
	var material := ShaderMaterial.new()
	material.shader = preload("res://assets/world/sky.gdshader")
	material.set_shader_parameter("panorama", preload("res://assets/world/sky.webp"))
	material.set_shader_parameter("haze", HAZE)
	material.set_shader_parameter("energy", 1.05)
	var sky := Sky.new()
	sky.sky_material = material
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	result.background_mode = Environment.BG_SKY
	result.sky = sky
	result.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	result.ambient_light_energy = 1.0
	result.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	result.tonemap_mode = Environment.TONE_MAPPER_AGX
	result.tonemap_exposure = 1.12
	result.tonemap_white = 6.0
	result.ssao_enabled = true
	result.ssao_radius = 1.2
	result.ssao_intensity = 1.6
	result.ssao_light_affect = 0.15
	result.glow_enabled = true
	result.glow_intensity = 0.35
	result.glow_bloom = 0.02
	result.glow_hdr_threshold = 1.4
	result.fog_enabled = true
	result.fog_mode = Environment.FOG_MODE_DEPTH
	result.fog_light_color = HAZE
	result.fog_light_energy = 0.95
	result.fog_sun_scatter = 0.12
	result.fog_depth_begin = 45.0
	result.fog_depth_end = 270.0
	result.fog_depth_curve = 1.3
	result.fog_density = 1.0
	result.fog_sky_affect = 0.0
	result.adjustment_enabled = true
	result.adjustment_contrast = 1.12
	result.adjustment_saturation = 1.18
	return result


static func sun() -> DirectionalLight3D:
	var light := DirectionalLight3D.new()
	light.name = "Sun"
	light.look_at_from_position(Vector3.ZERO, -sun_direction(), Vector3.UP)
	light.light_color = Color(1.0, 0.95, 0.86)
	light.light_energy = 2.1
	light.light_angular_distance = 0.6
	light.shadow_enabled = true
	light.shadow_blur = 1.2
	light.shadow_bias = 0.04
	light.shadow_normal_bias = 1.2
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	light.directional_shadow_max_distance = 95.0
	light.directional_shadow_split_1 = 0.07
	light.directional_shadow_split_2 = 0.2
	light.directional_shadow_split_3 = 0.5
	light.directional_shadow_blend_splits = false
	light.directional_shadow_fade_start = 0.85
	return light
