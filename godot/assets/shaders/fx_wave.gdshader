// Shock rings, flat on the floor or (second column not zero) upright and flying. A negative radius runs inwards: something is being pulled in. The crest stands up a little, so a ring still reads when the eye is close to the floor. See client/fx/blasts.gd.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;
uniform float clock;
uniform float flashes = 1.0;
varying float across;
varying float around;
varying flat float left_over;
varying flat float salt;

void vertex() {
	vec3 k0 = MODEL_MATRIX[0].xyz;
	float life = COLOR.a, t = clock - INSTANCE_CUSTOM.w, age = t / life;
	float reach = abs(k0.x), pull = step(k0.x, 0.0);
	left_over = mix(1.0 - age, smoothstep(0.0, 0.25, age) * 0.8, pull);
	salt = k0.z;
	across = UV.y;
	around = UV.x;
	if (t < 0.0 || age >= 1.0) {
		VERTEX = vec3(0.0, 0.0, 10.0);
	} else {
		float r = reach * mix(1.0 - 0.92 * left_over * left_over * left_over, max(0.02, 1.0 - age * age), pull);
		float a = UV.x * TAU;
		float bite = 0.5 + 0.5 * sin(a * 7.0 + salt) * sin(a * 11.0 - salt * 2.0);
		float w = min(r * 0.85, min(reach, 3.4 + reach * 0.12) * (0.08 + 0.20 * left_over) * (0.75 + 0.5 * bite));
		float rr = r - (1.0 - across) * w;
		float y = k0.y * left_over * smoothstep(0.35, 0.9, across) * (0.7 + 0.6 * bite);
		vec3 p = MODEL_MATRIX[3].xyz + vec3(cos(a) * rr, y, sin(a) * rr);
		vec3 way = MODEL_MATRIX[1].xyz;
		if (dot(way, way) > 0.01) { // on its edge, flying along `way`
			vec3 n = normalize(way), s = normalize(cross(abs(n.y) > 0.95 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0), n));
			p = MODEL_MATRIX[3].xyz + way * (1.0 - (1.0 - age) * (1.0 - age)) + (s * cos(a) + cross(n, s) * sin(a)) * rr - n * y;
		}
		VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	}
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float line = smoothstep(0.62, 0.74, across) * (1.0 - smoothstep(0.93, 1.0, across));
	float hot = smoothstep(0.78, 0.86, across) * line;
	float veil = across * across * 0.42 * (1.0 - smoothstep(0.93, 1.0, across));
	float k = smoothstep(0.0, 0.45, left_over) * smoothstep(0.4, 1.4, -VERTEX.z);
	vec3 c = COLOR.rgb;
	float bright = 1.0 + 1.3 * left_over * flashes;
	ALBEDO = (c * line * bright + mix(c, vec3(1.0), 0.6) * hot * 1.2 * left_over * bright + c * veil * 0.7) * k;
	ALPHA = clamp(line * 0.85 + veil * 0.35, 0.0, 1.0) * k;
}
