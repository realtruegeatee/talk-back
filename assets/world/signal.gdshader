shader_type spatial;

/* Traffic light. UV2.x: 0 pole, 1 red, 2 yellow, 3 green, 4 don't walk, 5 walk.
   `road` says which street the light belongs to. */
instance uniform float road = 0.0;
uniform vec2 states = vec2(0.0, 2.0); // per road: 0 green, 1 yellow, 2 red

varying flat float lens;

void vertex() {
	lens = UV2.x;
}

void fragment() {
	float state = road < 0.5 ? states.x : states.y;
	int id = int(lens + 0.5);
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.5;
	vec3 glow = vec3(0.0);
	if (id == 1) { glow = vec3(1.0, 0.05, 0.03) * step(1.5, state); }
	if (id == 2) { glow = vec3(1.0, 0.55, 0.04) * step(0.5, state) * step(state, 1.5); }
	if (id == 3) { glow = vec3(0.05, 1.0, 0.42) * step(state, 0.5); }
	if (id == 4) { glow = vec3(1.0, 0.22, 0.05) * step(0.5, state); }
	if (id == 5) { glow = vec3(0.7, 0.95, 1.0) * step(state, 0.5); }
	EMISSION = glow * 3.0;
}
