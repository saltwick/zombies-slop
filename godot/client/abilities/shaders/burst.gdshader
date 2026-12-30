shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// A ball that grows and is eaten away in flat patches. kind 0 = fire (Hot Potato, Little Sun), 1 = snow, 2 = a wave of pushed air (rim only).
instance uniform float flashes = 1.0;
instance uniform float age = 0.0;
instance uniform float life = 0.5;
instance uniform float kind = 0.0;
varying vec3 v_d;
float h3(vec3 p) { p = fract(p * vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yxz + 33.33); return fract((p.x + p.y) * p.z); }
float n3(vec3 p) { vec3 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1,0,0)), f.x), mix(h3(i + vec3(0,1,0)), h3(i + vec3(1,1,0)), f.x), f.y), mix(mix(h3(i + vec3(0,0,1)), h3(i + vec3(1,0,1)), f.x), mix(h3(i + vec3(0,1,1)), h3(i + vec3(1,1,1)), f.x), f.y), f.z); }
void vertex() {
	float k = age / life;
	v_d = normalize(VERTEX);
	float grow = 1.0 - pow(1.0 - clamp(k * 1.5, 0.0, 1.0), 3.0);
	if (kind > 1.5) grow = clamp((k * 1.25 - 0.15) / 0.85, 0.0, 1.0); // a wave runs at one speed, like the blow it stands for
	float lump = 1.0 + (n3(v_d * 3.0 + age * 1.5) - 0.5) * (kind > 1.5 ? 0.05 : 0.38);
	VERTEX *= (0.15 + 0.85 * grow) * lump;
}
void fragment() {
	float k = age / life;
	float n = n3(v_d * 3.6 + vec3(0.0, -age * 2.5, 0.0)) * 0.65 + n3(v_d * 8.0) * 0.35;
	float face = abs(dot(normalize(NORMAL), VIEW));
	if (kind > 1.5) {
		float rim = pow(1.0 - face, 3.0);
		ALBEDO = vec3(1.05, 1.02, 0.92);
		ALPHA = rim * 0.75 * mix(0.25, 1.0, flashes) * (1.0 - k) * (1.0 - k);
	} else {
		float eaten = 0.12 + smoothstep(0.08, 1.0, k) * 0.95;
		if (n < eaten) discard;
		float hot = (n - eaten) * 1.6 + (1.0 - k) * 0.22 * flashes;
		vec3 c;
		if (kind < 0.5) c = hot > 0.86 ? vec3(1.5, 1.05, 0.30) : (hot > 0.52 ? vec3(1.35, 0.50, 0.05) : (hot > 0.24 ? vec3(0.85, 0.14, 0.03) : vec3(0.13, 0.04, 0.06)));
		else c = hot > 0.72 ? vec3(0.95, 1.05, 1.1) : (hot > 0.38 ? vec3(0.42, 0.76, 0.95) : vec3(0.12, 0.42, 0.70));
		ALBEDO = c * mix(0.3, 1.0, flashes);
		ALPHA = !FRONT_FACING ? 0.0 : smoothstep(0.0, 0.25, face) * mix(1.0, 0.75, k) * smoothstep(1.2, 4.5, length(VERTEX)); // never a wall of fire right before the eyes
		if (ALPHA < 0.02) discard;
	}
}
