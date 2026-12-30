shader_type spatial;
render_mode cull_back;

instance uniform vec4 paint : source_color, instance_index(0) = vec4(0.5, 0.5, 0.52, 1.0);
instance uniform float spin : instance_index(1) = 0.0;
instance uniform float steer : instance_index(2) = 0.0;
instance uniform vec3 lamps : instance_index(3) = vec3(0.0); // head, brake, beacon

varying vec4 part;

void vertex() {
	part = vec4(UV, UV2.x, COLOR.a);
	if (CUSTOM0.w > 0.5) {
		vec3 local = VERTEX - CUSTOM0.xyz;
		float c = cos(spin);
		float s = sin(spin);
		mat3 roll = mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, c, s), vec3(0.0, -s, c));
		float turn = CUSTOM0.z > 0.0 ? steer : 0.0;
		float tc = cos(turn);
		float ts = sin(turn);
		mat3 yaw = mat3(vec3(tc, 0.0, -ts), vec3(0.0, 1.0, 0.0), vec3(ts, 0.0, tc));
		VERTEX = yaw * roll * local + CUSTOM0.xyz;
		NORMAL = yaw * roll * NORMAL;
	}
}

void fragment() {
	ALBEDO = mix(COLOR.rgb, paint.rgb, part.w);
	ROUGHNESS = mix(part.x, 0.42, part.w);
	METALLIC = mix(part.y, 0.45, part.w);
	SPECULAR = 0.6;
	CLEARCOAT = part.w;
	CLEARCOAT_ROUGHNESS = 0.06;
	float code = floor(part.z + 0.5);
	if (code > 0.5 && code < 1.5) {
		EMISSION = vec3(1.0, 0.96, 0.88) * lamps.x;
	} else if (code > 1.5 && code < 2.5) {
		EMISSION = vec3(1.0, 0.03, 0.02) * lamps.y;
	} else if (code > 2.5) {
		float blink = step(0.5, fract(TIME * 2.4 + (code > 3.5 ? 0.5 : 0.0)));
		EMISSION = (code > 3.5 ? vec3(1.0, 0.04, 0.03) : vec3(0.05, 0.15, 1.0)) * blink * lamps.z;
	}
}
