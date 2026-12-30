// Paint of guns, knives and gloves. Vertex colour (or a texture) as base, a soft rim, a little painted studio light so steel reads in the dark.
// packed_mix = how much of the surface the machine's living pattern covers. tint_mix/tint = tier colour. glow = element or tier light.

uniform sampler2D albedo_tex : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 albedo : source_color = vec3(1.0);
uniform bool use_vertex_color = true;
uniform float roughness : hint_range(0.0, 1.0) = 0.5;
uniform float metallic : hint_range(0.0, 1.0) = 0.12;
uniform vec3 tint : source_color = vec3(0.6);
uniform float tint_mix : hint_range(0.0, 1.0) = 0.0;
uniform float tint_anim = 0.0;             // 1 = the colour wanders (bananas)
uniform vec3 glow : source_color = vec3(0.0);
uniform float glow_power = 0.0;
uniform float glow_beat = 0.0;             // pulses per second
uniform float packed_mix : hint_range(0.0, 1.0) = 0.0;
uniform vec3 pack_a : source_color = vec3(0.25, 0.03, 0.55);
uniform vec3 pack_b : source_color = vec3(0.05, 0.85, 0.75);
uniform vec3 pack_c : source_color = vec3(1.0, 0.25, 0.75);
uniform float heat = 0.0;                  // hot barrel, 0..1
uniform float doppler = 0.0;               // the gold knife

#ifdef VIEWMODEL
uniform float view_fov = 60.0;             // own field of view, so guns look the same at every setting
uniform float depth_scale = 0.12;          // squeezed towards the lens: never cuts into a wall
#endif

varying vec3 local_pos;

float cell(vec3 p, out float edge) { // distance to the nearest wandering point and to the border between two
	vec3 i = floor(p), f = fract(p);
	float a = 9.0, b = 9.0;
	for (int x = -1; x <= 1; x++) for (int y = -1; y <= 1; y++) for (int z = -1; z <= 1; z++) {
		vec3 g = vec3(float(x), float(y), float(z)), h = i + g;
		vec3 r = fract(sin(vec3(dot(h, vec3(127.1, 311.7, 74.7)), dot(h, vec3(269.5, 183.3, 246.1)), dot(h, vec3(113.5, 271.9, 124.6)))) * 43758.5453);
		vec3 d = g + 0.5 + 0.42 * sin(TIME * 0.7 + 6.2831 * r) - f;
		float l = dot(d, d);
		if (l < a) { b = a; a = l; } else if (l < b) { b = l; }
	}
	edge = sqrt(b) - sqrt(a);
	return sqrt(a);
}

void vertex() {
	local_pos = VERTEX;
#ifdef VIEWMODEL
	float flip = sign(PROJECTION_MATRIX[1][1]);
	float aspect = PROJECTION_MATRIX[1][1] / PROJECTION_MATRIX[0][0];
	float f = flip / tan(view_fov * PI / 360.0);
	PROJECTION_MATRIX[0][0] = f / aspect;
	PROJECTION_MATRIX[1][1] = f;
	Z_CLIP_SCALE = depth_scale;
#endif
}

void fragment() {
	vec3 base = albedo * texture(albedo_tex, UV).rgb;
	if (use_vertex_color) base *= COLOR.rgb;
	vec3 t = tint;
	if (tint_anim > 0.0) {
		float w = sin(local_pos.z * 34.0 + local_pos.y * 20.0 - TIME * 5.0);
		t = mix(vec3(1.0, 0.36, 0.0), vec3(1.0, 0.74, 0.03), 0.5 + 0.5 * w);
	}
	float lum = dot(base, vec3(0.3, 0.59, 0.11));
	base = mix(base, t * (0.35 + 0.9 * lum), tint_mix);
	vec3 light = glow * glow_power * (1.0 + 0.35 * sin(TIME * glow_beat * 6.2831) * step(0.001, glow_beat));
	light += t * tint_mix * (0.06 + 0.34 * tint_anim);
	if (packed_mix > 0.0) {
		vec3 p = local_pos * 26.0;
		p += 0.6 * vec3(sin(p.y * 0.7 + TIME * 0.5), sin(p.z * 0.5 - TIME * 0.4), sin(p.x * 0.8 + TIME * 0.3));
		float edge;
		float c = cell(p, edge);
		float vein = 1.0 - smoothstep(0.02, 0.16, edge);
		float wave = 0.5 + 0.5 * sin(local_pos.z * 22.0 + c * 3.0 - TIME * 2.4);
		vec3 deep = mix(pack_a * 0.28, pack_a, c);
		vec3 hot = mix(pack_b, pack_c, wave);
		base = mix(base, deep + hot * vein * 0.35, packed_mix);
		light += packed_mix * (hot * vein * (0.7 + 1.3 * wave) + pack_a * 0.10);
	}
	if (doppler > 0.0) {
		vec2 q = local_pos.zy * 26.0;
		float a = TIME * 0.55;
		q += vec2(sin(q.y * 1.3 + a * 1.7), cos(q.x * 1.1 - a * 1.3)) * 1.1;
		q += vec2(sin(q.y * 2.1 - a), cos(q.x * 1.9 + a * 1.4)) * 0.55;
		float f = 0.5 + 0.5 * sin(q.x * 1.2 + q.y * 1.6 + a), h = 0.5 + 0.5 * sin(q.x * 2.3 - q.y * 1.1 - a * 1.6);
		vec3 col = mix(vec3(0.12, 0.02, 0.55), vec3(0.95, 0.03, 0.42), smoothstep(0.15, 0.75, f));
		col = mix(col, vec3(1.0, 0.62, 0.08), smoothstep(0.7, 1.0, h) * 0.9);
		col = mix(col, vec3(0.05, 0.55, 1.0), smoothstep(0.75, 1.0, 1.0 - f) * 0.8);
		base = mix(base, col, doppler);
		light += col * 0.35 * doppler;
	}
	// painted studio: a bright strip high on the left, a cool floor. Tiny, it only keeps shapes apart in the dark.
	vec3 n = NORMAL;
	float strip = smoothstep(0.35, 0.95, dot(n, normalize(vec3(-0.45, 0.8, 0.4))));
	float rim = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 3.0);
	light += base * (strip * (0.10 + 0.25 * metallic) + 0.035) + vec3(0.35, 0.42, 0.75) * rim * 0.10;
	light += vec3(1.0, 0.18, 0.02) * heat * heat * 2.5;
	ALBEDO = base;
	ROUGHNESS = roughness;
	METALLIC = metallic;
	EMISSION = light;
}
