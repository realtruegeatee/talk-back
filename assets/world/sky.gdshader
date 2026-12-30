shader_type sky;

/* Photographed upper hemisphere; below the horizon a haze that matches the fog. */
uniform sampler2D panorama : source_color, filter_linear, repeat_enable;
uniform vec3 haze : source_color = vec3(0.66, 0.74, 0.83);
uniform vec3 ground : source_color = vec3(0.33, 0.33, 0.32);
uniform float energy = 1.0;

void sky() {
	float height = EYEDIR.y;
	vec2 uv = vec2(SKY_COORDS.x, clamp(SKY_COORDS.y * 2.0, 0.0, 0.998));
	vec3 color = texture(panorama, uv).rgb;
	// The photo is tone mapped already: open the bright parts up again.
	float bright = max(color.r, max(color.g, color.b));
	color /= max(1.0 - 0.72 * bright * bright, 0.2);
	color = mix(haze, color, smoothstep(-0.01, 0.16, height));
	color = mix(color, ground, smoothstep(-0.02, -0.35, height));
	COLOR = color * energy;
}
