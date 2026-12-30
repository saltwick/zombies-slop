// A lump of an explosion: white hot, then fire in flat painted steps, then smoke with volume that falls into holes. See client/fx/blasts.gd.
// Solid, so lumps cut into each other and there is nothing to sort.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, skip_vertex_transform;
#include "res://assets/shaders/world_light.gdshaderinc"
uniform float clock;
uniform float flashes = 1.0;
varying vec3 ball;
varying vec3 at;
varying vec3 up_side;
varying flat float t;
varying flat float age;
varying flat float heat_for;
varying flat vec3 smoke;
varying flat float seed;
varying flat float coverage;
varying flat float inside;                 // a cloud that is lit from within when its bolt goes off

float lump(vec3 p, float s) {
	vec3 q = sin(p * vec3(4.1, 3.7, 4.4) + vec3(s, s * 1.7, s * 0.6));
	vec3 r = sin(p.yzx * vec3(8.3, 7.4, 7.9) - vec3(s * 1.3, s * 0.4, s));
	return 0.70 + abs(q.x * q.y + q.z * 0.5) * 0.34 + abs(r.x * r.y) * 0.15; // round bumps, sharp creases
}

void vertex() {
	vec3 k0 = MODEL_MATRIX[0].xyz, k2 = MODEL_MATRIX[2].xyz;
	smoke = MODEL_MATRIX[1].xyz;
	seed = k0.z;
	heat_for = max(k2.x, 0.01);
	inside = 0.0;
	coverage = 1.0;
	float life = COLOR.a, drag = k2.y;
	t = clock - INSTANCE_CUSTOM.w;
	age = t / life;
	ball = vec3(0.0);
	if (t < 0.0 || age >= 1.0) {
		VERTEX = vec3(0.0, 0.0, 10.0);
	} else {
		vec3 mid = MODEL_MATRIX[3].xyz + INSTANCE_CUSTOM.xyz * (1.0 - exp(-drag * t)) / drag + vec3(0.0, k2.z * t * min(1.0, 0.35 + age), 0.0);
		float size = k0.x * (1.0 - 0.75 * exp(-t * 38.0)) + (k0.y - k0.x) * (1.0 - exp(-t * 2.6));
		size *= 1.0 - 0.45 * smoothstep(0.6, 1.0, age);
		size = min(size, max(0.02, distance(mid, CAMERA_POSITION_WORLD) - 0.55) * 0.42); // nothing of this ever fills the picture
		if (k2.x < 0.0) {
			inside = exp(-max(0.0, t + k2.x) * 9.0) * step(0.0, t + k2.x) * (0.6 + 0.4 * sin(t * 90.0)) * (0.4 + 0.6 * flashes);
		}
		else {
			// All overlapping puffs leave the same pixels open, even in a salvo.
			// Keep the storm cloud (negative heat) solid.
			coverage = mix(0.68, 0.38, smoothstep(0.05, 0.31, t)) * (1.0 - smoothstep(0.36, 0.79, age));
			size *= 1.0 - 0.24 * smoothstep(0.08, 0.45, t);
		}
		float a = seed * 3.0 + t * 0.7 * sign(fract(seed * 1.37) - 0.5);
		mat3 turn = mat3(vec3(cos(a), 0.0, -sin(a)), vec3(0.0, 1.0, 0.0), vec3(sin(a), 0.0, cos(a)));
		vec3 n = normalize(VERTEX);
		vec3 e1 = normalize(cross(n, vec3(0.3, 1.0, 0.2))), e2 = cross(n, e1);
		const float STEP = 0.12;
		vec3 p0 = n * lump(n, seed), p1 = normalize(n + e1 * STEP), p2 = normalize(n + e2 * STEP);
		p1 *= lump(p1, seed);
		p2 *= lump(p2, seed);
		vec3 bent = normalize(cross(p1 - p0, p2 - p0));
		bent *= sign(dot(bent, n));
		ball = n;
		up_side = turn * bent;
		at = mid + turn * p0 * size;
		VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
		NORMAL = normalize(mat3(VIEW_MATRIX) * up_side);
	}
}

void fragment() {
	float grain = fract(52.982 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
	if (grain > coverage) discard;
	vec3 n = normalize(up_side);
	vec3 curl = cos(ball * 9.0 + seed * 2.0) * sin(ball.yzx * 11.0 - seed) + 0.6 * cos(ball.zxy * 19.0 + seed) * sin(ball * 17.0); // small folds the mesh has no corners for
	n = normalize(n + (curl - n * dot(curl, n)) * 0.42);
	float facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	vec3 w = sin(ball * vec3(7.1, 6.3, 7.7) + seed * 5.0 + vec3(0.0, -t * 5.0, 0.0));
	vec3 v = sin(ball.zxy * vec3(13.0, 14.6, 12.1) - seed * 3.0);
	float rough = w.x * w.y * 0.6 + w.z * 0.25 + v.x * v.y * 0.3;
	// holes, and nothing at the tip of my nose
	float gone = max(smoothstep(0.36, 0.96, age + (coverage < 1.0 ? 0.15 : 0.0)), 1.0 - smoothstep(0.45, 0.8, -VERTEX.z));
	if (0.5 + 0.5 * rough + 0.12 * (1.0 - facing) < gone * 1.25 - 0.12) {
		discard;
	}
	float heat = 1.0 - t / heat_for;
	float q = heat * 1.3 + rough * 0.24 - (1.0 - facing) * 0.42;
	vec3 c = COLOR.rgb;
	vec3 day = max(world_light(at, n) * 1.15, vec3(0.0)) + vec3(0.21, 0.19, 0.27) * mix(1.0, 0.55, dark);
	float top = smoothstep(-0.35, 0.05, n.y + rough * 0.25) * 0.45 + smoothstep(0.35, 0.5, n.y + rough * 0.25) * 0.3 + 0.35;
	vec3 grey = smoke * day * top * 1.35 + c * 0.3 * clamp(heat + 0.35, 0.0, 1.0) * smoothstep(0.3, -0.5, n.y);
	grey *= mix(0.45, 1.0, smoothstep(0.16, 0.34, facing)); // ink
	float bright = 0.55 + 0.45 * flashes;
	grey += (c * 1.1 + 0.25) * inside * smoothstep(0.75, -0.6, n.y + rough * 0.4);
	vec3 col = mix(grey, c * vec3(0.42, 0.20, 0.24) + c.bgr * 0.02, smoothstep(0.02, 0.07, q));
	col = mix(col, c * 1.25, smoothstep(0.19, 0.24, q));
	col = mix(col, mix(c, vec3(1.0, 0.78, 0.30), 0.55) * 2.0 * bright, smoothstep(0.42, 0.47, q));
	col = mix(col, mix(c, vec3(1.0, 0.96, 0.82), 0.86) * 3.0 * bright, smoothstep(0.70, 0.76, q));
	ALBEDO = col;
}
