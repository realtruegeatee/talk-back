shader_type canvas_item;

uniform float amount = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float edge = smoothstep(0.75, 1.6, length(p * vec2(0.95, 1.0)));
	COLOR = vec4(0.55, 0.015, 0.01, edge * amount);
}
