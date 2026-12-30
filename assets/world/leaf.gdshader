shader_type spatial;
render_mode cull_disabled;

uniform sampler2D color_map : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float sway = 1.0;

varying vec3 shade;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float phase = origin.x * 0.7 + origin.z * 0.9;
	// COLOR.r = distance from the stem, COLOR.g = brightness.
	float gust = 0.6 + 0.4 * sin(TIME * 0.45 + phase * 0.3);
	VERTEX.x += sin(TIME * 1.3 + phase + VERTEX.y) * 0.07 * COLOR.r * sway * gust;
	VERTEX.z += cos(TIME * 1.1 + phase * 1.3) * 0.05 * COLOR.r * sway * gust;
	VERTEX.y += sin(TIME * 1.9 + phase + VERTEX.x * 2.0) * 0.035 * COLOR.r * sway * gust;
	shade = vec3(COLOR.g);
}

void fragment() {
	vec4 leaf = texture(color_map, UV);
	vec3 green = mix(vec3(dot(leaf.rgb, vec3(0.3, 0.6, 0.1))), leaf.rgb, 0.72) * vec3(0.62, 0.64, 0.60);
	ALBEDO = green * tint * shade;
	ALPHA = leaf.a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ROUGHNESS = 0.7;
	SPECULAR = 0.25;
	BACKLIGHT = green * 0.4;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
