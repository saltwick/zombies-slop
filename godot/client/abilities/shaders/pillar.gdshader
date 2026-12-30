shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_front, depth_test_disabled, shadows_disabled, depth_draw_never;
// Something standing in a round pillar of air, looked through in a few steps: no skin, no edges, whoever is in it stays visible.
// The mesh is a unit pillar standing on its foot; the node's scale is radius and height.
// kind 0 light that comes down, 1 fire that shoots up, 2 a low curtain of light round a ring, 3 a whirl over a hole, 4 thin rays that gather before 0
#include "vfx.gdshaderinc"
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
instance uniform float age = 0.0;
instance uniform float life = 0.5;
instance uniform float kind = 0.0;
instance uniform float tone_ = 2.0;
instance uniform float power_ = 1.0;
varying flat vec3 v_foot;
varying flat vec2 v_size;
varying vec3 v_at;
void vertex() {
	v_foot = MODEL_MATRIX[3].xyz;
	v_size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	v_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float k = age / life;
	int what = int(kind + 0.5), tone = int(tone_ + 0.5);
	vec3 cam = CAMERA_POSITION_WORLD, d = normalize(v_at - cam);
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	float solid_at = length(v.xyz / v.w);
	vec2 o = cam.xz - v_foot.xz;
	float R = v_size.x, H = v_size.y;
	float A = max(dot(d.xz, d.xz), 1e-5), B = dot(o, d.xz), C = dot(o, o) - R * R;
	float disc = B * B - A * C;
	if (disc <= 0.0) discard;
	float t0 = max((-B - sqrt(disc)) / A, 0.0), t1 = (-B + sqrt(disc)) / A;
	float y0 = (v_foot.y - cam.y) / d.y, y1 = (v_foot.y + H - cam.y) / d.y;
	t0 = max(t0, min(y0, y1));
	t1 = min(min(t1, max(y0, y1)), solid_at);
	if (t1 <= t0) discard;
	const int STEPS = 8;
	float jit = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	float sum = 0.0, hot = 0.0;
	for (int i = 0; i < STEPS; i++) {
		float t = mix(t0, t1, (float(i) + jit) / float(STEPS));
		vec3 p = cam + d * t - v_foot;
		float r = length(p.xz) / R, h = p.y / H;
		float turn = atan(p.z, p.x) / 6.28318;
		float dens = 0.0;
		if (what == 0) {
			float wide = mix(0.30, 1.0, smoothstep(0.02, 0.13, k)) * (1.0 - 0.75 * smoothstep(0.55, 1.0, k));
			float q = r / wide;
			float streak = textureLod(noise_tex, vec2(turn * 3.0 + floor(q * 3.0) * 0.21, p.y * 0.035 + clock * 0.9), 1.0).g;
			float fine = textureLod(noise_tex, vec2(turn * 7.0, p.y * 0.05 + clock * 1.6), 1.0).b;
			dens = exp(-q * q * 7.0) * 1.15;                                                      // the beam itself, soft all round
			dens += exp(-q * q * 2.6) * smoothstep(1.0, 0.6, q) * (0.12 + 1.1 * streak * streak + 0.35 * fine * streak);
			dens += exp(-pow((q - 0.80) / 0.09, 2.0)) * smoothstep(0.45, 0.95, streak) * 0.55;   // single rays round it
			dens *= smoothstep(1.02 - k * 9.0, 1.10 - k * 9.0, h) ;                       // it falls out of the ceiling
			dens *= 1.0 + 1.3 * exp(-p.y * 0.9);
			dens *= smoothstep(1.0, 0.86, h);
		} else if (what == 1) {
			float shape = (0.42 + 0.5 * h + 0.10 * sin(p.y * 2.2 - clock * 12.0));
			float n = textureLod(noise_tex, vec2(turn * 2.0, p.y * 0.16 - clock * 1.7), 1.0).g * 0.65 + textureLod(noise_tex, vec2(turn * 4.0 + 0.3, p.y * 0.34 - clock * 2.5), 1.0).g * 0.35;
			dens = smoothstep(1.0, 0.45, r / shape + (0.5 - n) * 0.9) * (0.5 + n);
			float top = smoothstep(0.0, 0.2, k) * (1.0 - 0.4 * smoothstep(0.6, 1.0, k));
			dens *= smoothstep(top, top - 0.35, h + (0.5 - n) * 0.3) * 1.5;
		} else if (what == 2) {
			float n = textureLod(noise_tex, vec2(turn * 5.0 + clock * 0.015, p.y * 0.12 - clock * 0.13), 1.0).g;
			float ray = textureLod(noise_tex, vec2(turn * 9.0 - clock * 0.03, 0.37), 1.0).g;
			dens = exp(-pow((r - 0.93) / 0.05, 2.0)) * pow(max(0.0, 1.0 - h), 1.6) * (0.25 + 1.1 * n * ray) * 2.4;
		} else if (what == 3) {
			float neck = 0.16 + 0.84 * h * h;
			float q = r / neck;
			float arm = textureLod(noise_tex, vec2(turn * 2.0 + h * 0.8 + clock * 0.55, h * 0.7 - clock * 0.35 + q * 0.2), 1.0).g;
			dens = smoothstep(1.0, 0.72, q) * smoothstep(0.35, 0.85, q) * smoothstep(0.35, 0.85, arm) * 2.2 * smoothstep(1.0, 0.45, h);
		} else {
			float ray = textureLod(noise_tex, vec2(turn * 6.0 + 0.1, 0.13), 0.0).g;
			dens = smoothstep(0.62, 0.9, ray) * exp(-pow((r - mix(0.95, 0.55, k)) / 0.13, 2.0)) * (0.4 + 1.6 * k) * smoothstep(1.0, 0.3, h);
		}
		sum += dens;
		hot = max(hot, dens);
	}
	float thick = (t1 - t0) / max(R, 0.3);
	float body = sum / float(STEPS) * clamp(thick, 0.0, 1.6) * power_;
	float fade;
	if (what == 0) {
		fade = mix(1.0, 0.32, smoothstep(0.10, 0.34, k)) * (1.0 - smoothstep(0.5, 1.0, k));
	} else if (what == 1) {
		fade = 1.0 - smoothstep(0.6, 1.0, k);
	} else if (what == 4) {
		fade = smoothstep(0.0, 0.2, k);
	} else {
		fade = smoothstep(0.0, 0.5, age) * smoothstep(0.0, 0.5, life - age);
	}
	body *= fade;
	if (what == 0) body *= mix(0.4, 1.0, smoothstep(R * 0.8, R * 2.4, length(o)));   // standing in it I still have to see them
	float a = 1.0 - exp(-body * 1.35);
	a *= smoothstep(0.0, 0.6, solid_at - t0);
	if (a < 0.004) discard;
	vec3 c = pal(tone, (what == 1 ? 0.10 : (what == 0 ? 0.34 : 0.26)) + a * (what == 0 ? 0.62 : 0.72));
	ALBEDO = c * a * (what == 0 ? 0.92 : 0.85);
	ALPHA = a * (what == 1 ? 0.85 : (what == 3 ? 0.65 : 0.30));
}
