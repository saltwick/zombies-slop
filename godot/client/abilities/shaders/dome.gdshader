shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, shadows_disabled, depth_draw_never;
// A soap bubble that means it: a film of colours that drifts, thick at the rim, nearly nothing in the middle, so attacks outside stay readable. It gives
// where it was hit, rings run over it, and it cracks when it has taken a lot. charge: 0 plain, 1 lightning over it, 2 fire round its foot. ball = it rolls.
#include "vfx.gdshaderinc"
#include "ground.gdshaderinc"
instance uniform float age = 0.0;
instance uniform float left = 9.0;
instance uniform float charge = 0.0;
instance uniform float worn = 0.0;                      // 0 new .. 1 about to pop
instance uniform vec4 hit = vec4(0.0, 1.0, 0.0, 9.0);   // direction of the last blow, seconds since
instance uniform float ball = 0.0;
varying vec3 v_dir;
varying flat float cam_in;
void vertex() {
	cam_in = step(length((inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz), 1.04);
	v_dir = VERTEX;
	float near_ = max(0.0, dot(v_dir, normalize(hit.xyz)) - 0.55);
	float dent = near_ * exp(-hit.w * 6.0) * cos(hit.w * 26.0) * 0.55;
	float wob = 0.016 * sin(clock * 3.1 + VERTEX.y * 5.0 + VERTEX.x * 4.0) + 0.010 * sin(clock * 4.7 - VERTEX.z * 6.0) + exp(-age * 6.0) * 0.16 * sin(age * 24.0 + VERTEX.y * 3.0);
	VERTEX *= 1.0 - dent + wob;
}
void fragment() {
	float face = abs(dot(normalize(NORMAL), VIEW));
	float rim = pow(1.0 - face, 2.4);
	float turn = atan(v_dir.z, v_dir.x) / 6.28318;
	float top = smoothstep(0.97, 0.80, abs(v_dir.y));                       // the noise is pinched at the pole
	vec4 n = textureLod(noise_tex, vec2(turn * 3.0, v_dir.y * 0.42 - clock * 0.03), 1.0);
	vec4 m = textureLod(noise_tex, vec2(turn * 6.0 + n.r * 0.12, v_dir.y * 0.90 + clock * 0.045), 1.0);
	float drift = mix(0.5, n.g * 0.65 + m.g * 0.35, top);
	vec3 soap = 0.55 + 0.45 * cos(6.28318 * (drift * 1.5 + v_dir.y * 0.6 + vec3(0.0, 0.33, 0.62)));
	vec3 c = mix(pal(6, 0.45 + 0.35 * rim), soap * vec3(1.0, 1.15, 1.2), 0.38);
	float a = 0.05 + 0.72 * rim * (0.65 + 0.5 * drift) + 0.10 * smoothstep(0.62, 0.95, drift);
	vec3 s1 = normalize(vec3(-0.5, 0.75, 0.35)), s2 = normalize(vec3(-0.18, 0.92, 0.34));
	float shine = smoothstep(0.24, 0.16, distance(v_dir, s1)) * smoothstep(0.10, 0.17, distance(v_dir, s1)) + smoothstep(0.075, 0.045, distance(v_dir, s2));
	if (ball < 0.5) { c = mix(c, vec3(1.35), shine * 0.8); a = max(a, shine * 0.5); }
	float meets = 1.0 - off_solid(depth_tex, SCREEN_UV, INV_PROJECTION_MATRIX, VERTEX.z, 0.14);   // it glows where it touches the floor and whoever leans on it
	meets *= 1.0 - ball;
	c = mix(c, pal(6, 0.78), meets * 0.8);
	a = max(a, meets * (0.45 + 0.35 * m.g));
	if (ball > 0.5) {
		float stripe = 1.0 - smoothstep(0.03, 0.05, min(min(abs(v_dir.x), abs(v_dir.y)), abs(v_dir.z)));
		c = mix(c, pal(6, 0.80), stripe);
		a = max(a, stripe * 0.7);
	}
	float where_ = dot(v_dir, normalize(hit.xyz));
	float ring = smoothstep(0.12, 0.0, abs(acos(clamp(where_, -1.0, 1.0)) - hit.w * 3.4)) * exp(-hit.w * 4.0);
	float blow = max(exp(-hit.w * 6.0) * smoothstep(0.55, 0.97, where_), ring);
	c = mix(c, vec3(1.45, 1.5, 1.4), blow * 0.6);
	a = max(a, blow * 0.6);
	vec2 sheet = v_dir.xz / (0.55 + 0.45 * max(v_dir.y, 0.0)) * 2.3 + (n.rg - 0.5) * 0.5;
	float crack = smoothstep(0.014 + 0.022 * worn, 0.005, cells(sheet, 0.0).y) * smoothstep(worn * 1.25, worn * 1.25 - 0.3, n.r);
	c = mix(c, vec3(1.5, 1.5, 1.4), crack);
	a = max(a, crack * 0.85);
	if (charge > 0.5 && charge < 1.5) {
		float z = abs(textureLod(noise_tex, vec2(turn * 3.0 + clock * 0.21, v_dir.y * 0.5 - clock * 0.17), 0.0).r - 0.5) + (m.b - 0.5) * 0.06;
		float bolt = smoothstep(0.034, 0.010, abs(z)) * top;
		float halo = smoothstep(0.16, 0.02, abs(z)) * top;
		c = mix(c, vec3(0.95, 0.62, 0.10), 0.5 * rim + 0.6 * halo);
		c = mix(c, vec3(1.8, 1.75, 1.4), bolt);
		a = max(a, max(bolt * 0.95, halo * 0.35));
	} else if (charge > 1.5) {
		float lick = textureLod(noise_tex, vec2(turn * 5.0, v_dir.y * 0.55 - clock * 0.42), 0.0).g * 0.65 + textureLod(noise_tex, vec2(turn * 10.0, v_dir.y * 1.1 - clock * 0.75), 0.0).g * 0.35;
		float heat = (1.0 - smoothstep(0.0, 0.85, v_dir.y + 0.05)) * 1.05 + (lick - 0.5) * 1.3 - 0.25;
		float f = smoothstep(0.02, 0.2, heat);
		c = mix(c, pal(0, heat), f);
		a = max(a, f * mix(0.85, 0.35, smoothstep(0.1, 0.5, face)));
	}
	if (cam_in > 0.5) {                                                     // I stand in it: a breath of colour and what happens to it, never a bar across the view
		float line = ball > 0.5 ? 1.0 - smoothstep(0.004, 0.012, min(min(abs(v_dir.x), abs(v_dir.y)), abs(v_dir.z))) : 0.0;
		a = min(a, 0.05 + 0.05 * smoothstep(0.6, 0.95, drift));
		a = max(a, max(line * 0.16, max(meets * 0.30, max(crack * 0.35, blow * 0.30))));
		if (charge > 0.5 && charge < 1.5) a = max(a, smoothstep(0.02, 0.006, abs(textureLod(noise_tex, vec2(turn * 3.0 + clock * 0.21, v_dir.y * 0.5 - clock * 0.17), 0.0).r - 0.5)) * 0.25 * top);
		else if (charge > 1.5) a = max(a, smoothstep(0.24, 0.02, v_dir.y + 0.10 * m.g) * 0.38);
	} else {
		if (!FRONT_FACING) a *= 0.42;
		a *= mix(1.0, 0.35, 1.0 - smoothstep(1.2, 4.5, -VERTEX.z));          // a dome in my face must not become a wall
	}
	a *= mix(0.55 + 0.45 * sin(clock * 12.0), 1.0, smoothstep(0.0, 1.6, left));     // two blinks a second before it is over
	a *= smoothstep(0.0, 0.12, age);
	if (VERTEX.z > -0.05) a = 0.0;
	ALBEDO = c * a;
	ALPHA = clamp(a, 0.0, 0.92) * 0.55;
}
