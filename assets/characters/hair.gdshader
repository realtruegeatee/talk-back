shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform sampler2D color_map : source_color, filter_linear_mipmap, repeat_disable;
instance uniform float flash : instance_index(1) = 0.0;

void fragment() {
	vec4 texel = texture(color_map, UV);
	ALBEDO = texel.rgb;
	ALPHA = texel.a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ROUGHNESS = 0.62;
	SPECULAR = 0.35;
	EMISSION = vec3(1.0, 0.86, 0.7) * flash * 0.10;
}
