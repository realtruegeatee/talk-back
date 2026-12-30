shader_type spatial;
render_mode cull_back;

/* Window with a cheap parallax room behind it.
   UV = 0..1 inside the pane, UV2 = pane size in metres,
   COLOR.r/g = random per room, COLOR.b = lit, COLOR.a = 1 shop, 0 flat, 0.5 office. */
uniform sampler2DArray color_map : source_color, filter_linear_mipmap, repeat_enable;

varying vec3 eye;

void vertex() {
	vec3 view = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz - VERTEX;
	eye = vec3(dot(view, TANGENT), view.y, dot(view, NORMAL)); // panes are always upright
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5);
}

void fragment() {
	vec2 size = UV2;
	vec3 dir = -normalize(eye);
	vec3 start = vec3(UV.x * size.x, (1.0 - UV.y) * size.y, 0.0);
	bool shop = COLOR.a > 0.8;
	float depth = shop ? 5.0 : 3.6;
	float margin = shop ? 0.2 : 0.9;
	vec3 low = vec3(-margin, shop ? -0.1 : -0.9, -depth);
	vec3 high = vec3(size.x + margin, size.y + 0.45, 0.0);
	vec3 far = mix(low, high, step(vec3(0.0), dir));
	vec3 t = (far - start) / (dir + vec3(0.00001));
	float hit = min(t.x, min(t.y, t.z));
	vec3 p = start + dir * hit;
	vec3 wall = mix(vec3(0.42, 0.38, 0.33), vec3(0.30, 0.36, 0.40), COLOR.g) * (0.55 + 0.5 * COLOR.r);
	vec3 room = wall;
	if (hit == t.y) {
		room = dir.y > 0.0 ? vec3(0.62, 0.60, 0.56) : vec3(0.20, 0.13, 0.08);
	} else if (hit == t.z) {
		// Furniture silhouettes, shelves or a picture on the back wall.
		vec2 q = vec2(p.x, p.y - low.y);
		if (shop) {
			float shelf = step(0.12, fract(q.y * 1.6));
			float goods = hash(floor(vec2(q.x * 5.0, q.y * 1.6)) + COLOR.rg * 40.0);
			vec3 ware = 0.5 + 0.5 * cos(6.2832 * (goods * 3.0 + COLOR.r + vec3(0.0, 0.12, 0.28)));
			ware = mix(ware, vec3(dot(ware, vec3(0.33))), 0.35) * (0.15 + 0.6 * fract(goods * 7.7));
			room = q.y < 2.5 ? mix(vec3(0.05, 0.035, 0.025), ware, shelf) : wall;
		} else {
			float x = q.x + COLOR.r * 1.7;
			room = mix(room, vec3(0.13, 0.10, 0.08), step(q.y, 0.9 + step(0.5, fract(x * 0.4)) * 1.1) * step(0.35, fract(x * 0.4)));
		}
	}
	float fade = exp(p.z * (shop ? 0.18 : 0.42));
	float lit = COLOR.b;
	vec3 inside = room * mix(0.16 * fade, shop ? 0.45 * fade + 0.08 : 0.8, lit);
	inside += room * vec3(1.0, 0.86, 0.66) * lit * (shop ? 0.12 : 0.35);
	if (!shop && COLOR.a < 0.3) {
		// Curtains or blinds, different in every window.
		float cover = fract(COLOR.r * 7.3);
		float edge = min(UV.x, 1.0 - UV.x);
		float fold = 0.8 + 0.2 * sin(UV.x * size.x * 60.0);
		vec3 cloth = mix(vec3(0.62, 0.58, 0.52), vec3(0.36, 0.38, 0.42), COLOR.g) * fold * 0.42;
		if (cover < 0.45 && edge < 0.12 + cover * 0.45) {
			inside = cloth;
		} else if (cover > 0.7 && UV.y < (cover - 0.62) * 2.2) {
			inside = vec3(0.34, 0.33, 0.30) * (0.72 + 0.28 * step(0.25, fract(UV.y * size.y * 18.0)));
		}
	}
	ALBEDO = inside * 0.35;
	EMISSION = inside * 0.55;
	ROUGHNESS = 0.06;
	METALLIC = 0.0;
	SPECULAR = 0.9;
	// Reflect more at grazing angles than plain dielectric glass would.
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION *= 1.0 - rim * 0.8;
	ALBEDO *= 1.0 - rim;
}
