// Lightning, see client/fx/bolts.gd. One instance is one channel: the main one, or a branch that leaves it at `from`.
// The path is worked out here from a seed, so that a strike can fork again two or three times without the script.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;
uniform float clock;
uniform float flashes = 1.0;
const float AGAIN = 0.095;                 // seconds between two strikes of one bolt
const float HALO = 7.0;                    // the band is this many core widths wide
varying float power;
varying float side;
varying float along;
varying float left_over;
varying flat float salt;

float h(float n) { return fract(sin(n * 12.9898) * 4375.5453) * 2.0 - 1.0; }

vec2 jag(float u, float s, float loose) {
	vec2 o = vec2(0.0);
	float amp = 1.0, f = 6.0;
	for (int k = 0; k < 3; k++) {
		float x = u * f, i = floor(x);
		o += amp * mix(vec2(h(i + s), h(i + s + 57.0)), vec2(h(i + 1.0 + s), h(i + 58.0 + s)), x - i);
		f *= 2.0;
		amp *= 0.52;
		s += 17.3;
	}
	return o * min(1.0, min(u * 7.0, loose + (1.0 - u) * 7.0));
}

void vertex() {
	vec3 a = MODEL_MATRIX[3].xyz, ab = MODEL_MATRIX[0].xyz;
	float width = MODEL_MATRIX[1].x, seed = MODEL_MATRIX[1].y, rank = MODEL_MATRIX[1].z;
	float from = MODEL_MATRIX[2].x, len = MODEL_MATRIX[2].y, wild = MODEL_MATRIX[2].z;
	float lead = INSTANCE_CUSTOM.x, again = floor(INSTANCE_CUSTOM.y + 0.5) * step(0.5, flashes), life = COLOR.a;
	float t = clock - INSTANCE_CUSTOM.w;
	float s = t - lead;
	float n = clamp(floor(s / AGAIN), 0.0, again);
	float since = s - n * AGAIN;
	float u = UV.y;
	power = 0.0;
	left_over = 1.0;
	float reveal = 1.0;
	if (s < 0.0) { // the leader feels its way: thin, dim, trembling
		reveal = t / max(lead, 0.001);
		power = 0.16 + 0.12 * step(0.0, h(floor(t * 60.0) + seed));
	} else {
		float peak = n < 0.5 ? 1.0 : (n < 1.5 ? 0.85 : 0.62);
		power = peak * mix(0.30, 1.0, exp(-max(0.0, since - 0.035) * 20.0));
		left_over = 1.0 - smoothstep(again * AGAIN + 0.10, life - lead, s);
		power *= mix(0.4, 1.0, left_over);
	}
	u = min(u, max(0.0, rank < 0.5 ? reveal : (reveal - from) * 3.0));
	float len0 = max(length(ab), 0.01);
	vec3 axis = ab / len0;
	vec3 x = normalize(cross(axis, abs(axis.y) > 0.9 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0)));
	vec3 y = cross(axis, x);
	float sd = seed + n * 31.7;
	float amp = min(len0 * 0.075, 0.75) * wild;
	vec3 p, q;
	const float STEP = 1.0 / 48.0;
	if (rank < 0.5) {
		vec2 j = jag(u, sd, 0.0), k = jag(u + STEP, sd, 0.0);
		p = a + ab * u + (x * j.x + y * j.y) * amp;
		q = a + ab * (u + STEP) + (x * k.x + y * k.y) * amp;
	} else {
		vec2 j = jag(from, sd, 0.0);
		vec3 root = a + ab * from + (x * j.x + y * j.y) * amp;
		float bs = sd + rank * 7.31;
		vec3 dir = normalize(axis * (0.55 + 0.35 * h(bs + 3.0)) + x * h(bs) * 1.2 + y * h(bs + 1.0) * 1.2);
		vec3 bx = normalize(cross(dir, vec3(0.31, 0.2, 0.93))), by = cross(dir, bx);
		float l = len * (0.75 + 0.35 * h(bs + 5.0));
		float ba = l * 0.11 * wild;
		j = jag(u, bs, 1.0);
		vec2 k = jag(u + STEP, bs, 1.0);
		p = root + dir * l * u + (bx * j.x + by * j.y) * ba;
		q = root + dir * l * (u + STEP) + (bx * k.x + by * k.y) * ba;
		if (reveal <= from) {
			power = 0.0;
		}
	}
	float w = width * (0.35 + 0.65 * power) * (s > 0.0 && s < 0.05 ? 1.35 : 1.0) * (1.0 + 0.3 * h(floor(u * 24.0) + sd));
	w *= rank > 0.5 ? pow(1.0 - u * 0.93, 0.8) : 1.0;
	vec3 eye = CAMERA_POSITION_WORLD - p;
	w = clamp(w, length(eye) * 0.0017 * (0.4 + power), length(eye) * 0.016 + 0.004); // never a hair, never a plank in front of my nose
	vec3 out_side = normalize(cross(q - p, eye) + vec3(0.0, 1e-5, 0.0));
	side = UV.x * 2.0 - 1.0;
	along = u;
	salt = sd;
	p += out_side * side * w * HALO * 0.5;
	if (t < 0.0 || t > life) {
		p = a;
		power = 0.0;
	}
	VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	if (power <= 0.0) {
		discard;
	}
	float d = abs(side) * HALO;
	float crumble = smoothstep(0.0, 0.25, left_over - 0.45 * (0.5 + 0.5 * h(floor(along * 40.0) + salt))) ; // the after-image falls apart along its length
	float core = 1.0 - smoothstep(0.62, 0.95, d);
	float body = 1.0 - smoothstep(1.25, 1.6, d);
	float ink = smoothstep(1.3, 1.6, d) * (1.0 - smoothstep(1.8, 2.5, d));
	float halo = pow(max(0.0, 1.0 - d / HALO), 1.8);
	float glow = mix(1.0, 0.5 + 0.5 * flashes, step(0.7, power));
	vec3 c = COLOR.rgb;
	vec3 hot = mix(c * 1.5, vec3(1.0), smoothstep(0.12, 0.5, power)) * (1.2 + 2.6 * power * glow);
	vec3 rgb = mix(c * (0.8 + 1.5 * power * glow), hot, core) * body + c * halo * power * 1.0 * glow;
	float near = smoothstep(0.15, 0.7, -VERTEX.z);
	float a = max(body, ink * 0.55 * power) * crumble * near;
	ALBEDO = rgb * crumble * near;
	ALPHA = a;
}
