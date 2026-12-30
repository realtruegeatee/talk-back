shader_type spatial;
render_mode cull_back;

/* Distant blocks: plain boxes, windows are only painted on.
   UV = metres along the wall and up, UV2 = bay width and storey height, COLOR = wall colour,
   COLOR.a = 0 for ground and roofs. */
varying vec4 wall;

void vertex() {
	wall = COLOR;
}

void fragment() {
	vec2 cell = UV / UV2;
	vec2 f = fract(cell);
	float width = fwidth(cell.x) * 1.5;
	float window = smoothstep(0.24 - width, 0.24 + width, f.x) * smoothstep(0.76 + width, 0.76 - width, f.x);
	window *= smoothstep(0.24, 0.30, f.y) * smoothstep(0.86, 0.80, f.y);
	// Far away single windows blur into an even tone instead of flickering.
	window = mix(window, 0.30, clamp(width * 2.5, 0.0, 1.0)) * step(0.5, wall.a);
	float random = fract(sin(dot(floor(cell), vec2(12.98, 78.23))) * 43758.5);
	ALBEDO = mix(wall.rgb, mix(vec3(0.035, 0.05, 0.065), vec3(0.16, 0.19, 0.22), random * random), window);
	ROUGHNESS = mix(0.92, 0.12, window);
	SPECULAR = mix(0.3, 0.6, window);
}
