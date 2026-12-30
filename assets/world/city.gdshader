shader_type spatial;
render_mode cull_back;

/* One material for ground, walls, trims, signs and road paint.
   UV in tiles, UV2.x = texture layer, COLOR.rgb = tint, COLOR.a = baked occlusion. */
uniform sampler2DArray color_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float roughness_of[20];

varying flat float layer;
varying vec3 world;

void vertex() {
	layer = UV2.x;
	// Every chunk is 64 m wide, so local coordinates tile without seams or origin jumps.
	world = VERTEX;
}

void fragment() {
	vec3 albedo = texture(color_map, vec3(UV, layer)).rgb;
	// Slow large-scale variation hides the repetition.
	vec2 far = abs(NORMAL.y) > 0.9 ? world.xz : vec2(world.x + world.z, world.y);
	float macro = texture(color_map, vec3(world.xz / 16.0 + world.y * 0.03, 10.0)).g * texture(color_map, vec3(vec2(world.x + world.z, world.y + world.x * 0.25) / 32.0, 2.0)).g;
	albedo *= COLOR.rgb * mix(0.62, 1.22, macro);
	ALBEDO = albedo;
	NORMAL_MAP = texture(normal_map, vec3(UV, layer)).rgb;
	NORMAL_MAP_DEPTH = 0.9;
	int id = int(layer + 0.5);
	ROUGHNESS = clamp(roughness_of[id] - (macro - 0.72) * 0.25, 0.05, 1.0);
	SPECULAR = 0.35;
	AO = COLOR.a;
	AO_LIGHT_AFFECT = 0.35;
}
