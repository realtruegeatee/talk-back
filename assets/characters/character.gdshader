shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// One shader for the whole cast. Per-actor look lives in instance uniforms so
// every copy of a character shares its material.
uniform sampler2D color_map : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap, repeat_disable;
instance uniform vec4 shirt_tint : source_color, instance_index(0) = vec4(1.0, 1.0, 1.0, 0.0);
instance uniform float flash : instance_index(1) = 0.0;

void fragment() {
	vec4 texel = texture(color_map, UV);
	vec3 color = texel.rgb;
	float light = dot(color, vec3(0.3, 0.59, 0.11));
	// Keep folds and seams of the fabric, replace only its hue.
	vec3 dyed = shirt_tint.rgb * clamp(light * 2.6 + 0.12, 0.0, 1.35);
	color = mix(color, dyed, texel.a * shirt_tint.a);
	float head = step(0.5, UV.x);
	ALBEDO = color;
	NORMAL_MAP = texture(normal_map, UV).rgb;
	NORMAL_MAP_DEPTH = 0.9;
	ROUGHNESS = mix(0.86, 0.58, head);
	SPECULAR = mix(0.3, 0.42, head);
	EMISSION = vec3(1.0, 0.86, 0.7) * flash * 0.10;
}
