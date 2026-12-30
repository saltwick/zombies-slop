shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, shadows_disabled, depth_draw_never, skip_vertex_transform;
// A boiling ball of an element, always facing the eye: what flies, what somebody gathers over their head, ball lightning. Scale of the node = its size.
#include "vfx.gdshaderinc"
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
instance uniform float tone_ = 0.0;
instance uniform float seed_ = 0.0;
instance uniform float arcs_ = 0.0;       // 1 = threads of lightning crawl over it
void vertex() {
	float s = length(MODEL_MATRIX[0].xyz);
	vec4 p = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	p.xy += VERTEX.xy * 2.0 * s * 1.75;
	VERTEX = p.xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	int p = int(tone_ + 0.5);
	if (arcs_ > 0.5) {                     // ball lightning: nothing that burns. A white point, a thin skin of glass, threads that jump between the two
		float t = clock + seed_ * 7.0, rr = length(q), turn = atan(q.y, q.x) / 6.28318;
		float live = floor(clock * 14.0 + seed_ * 5.0);
		float wave = (textureLod(noise_tex, vec2(turn + seed_, t * 0.45), 1.0).g - 0.5) * 0.10;
		float skin = 0.56 + wave;
		float shell = smoothstep(0.075, 0.0, abs(rr - skin)) * (0.35 + 0.65 * textureLod(noise_tex, vec2(turn * 2.0 - seed_, t * 0.8), 1.0).a);
		float inside = smoothstep(skin, skin - 0.05, rr);
		vec3 e = PALS[p * 4 + 1] * inside * (0.10 + 0.30 * smoothstep(0.1, skin, rr)) + PALS[p * 4 + 2] * shell * 0.95;
		float there = inside * 0.42 + shell * 0.5;
		for (int i = 0; i < 7; i++) {
			float s = fract(sin((live * 1.37 + float(i) * 3.1 + seed_ * 11.0) * 12.9898) * 43758.5453);
			float an = (float(i) + s * 0.8) * 0.8976;
			vec2 u = vec2(dot(q, vec2(-sin(an), cos(an))), dot(q, vec2(cos(an), sin(an))));
			float len = i < 5 ? skin : 0.92;                                    // two of them leave the ball
			float y = u.y / len;
			if (y < 0.0 || y > 1.0) continue;
			float zig = (abs(fract(y * 3.0 + s) - 0.5) - 0.25) * 0.20 + (abs(fract(y * 7.0 + s * 5.0) - 0.5) - 0.25) * 0.09;
			float x = abs(u.x - zig * smoothstep(0.0, 0.2, y) * (i < 5 ? smoothstep(1.0, 0.85, y) : 1.0));
			float core = smoothstep(0.026, 0.008, x) * (i < 5 ? 1.0 : 1.0 - y);
			float glow = smoothstep(0.13, 0.0, x) * 0.40 * (i < 5 ? 1.0 : 1.0 - y);
			e += PALS[p * 4 + 3] * core * 1.25 + PALS[p * 4 + 2] * glow;
			there = max(there, core * 0.9);
		}
		float mid = smoothstep(0.15, 0.03, rr);
		e += vec3(1.7, 1.8, 2.0) * mid + PALS[p * 4 + 2] * pow(max(0.0, 1.0 - rr / 0.5), 2.0) * 0.9;
		e += PALS[p * 4 + 1] * pow(max(0.0, 1.0 - rr), 2.0) * 0.55 * (1.0 - inside);
		float near = off_solid(depth_tex, SCREEN_UV, INV_PROJECTION_MATRIX, VERTEX.z, 0.2) * smoothstep(0.3, 1.0, -VERTEX.z);
		ALBEDO = e * near;
		ALPHA = clamp(max(there, mid) * near, 0.0, 1.0);
	} else {
	vec4 o = orb(q, p, seed_, clock);
	vec3 c = o.rgb * o.a;
	float a = o.a * 0.9;
	float r = length(q);
	float g = pow(max(0.0, 1.0 - r), 2.2);
	c += PALS[p * 4 + 2] * g * 0.55 * (1.0 - o.a);
	float soft = off_solid(depth_tex, SCREEN_UV, INV_PROJECTION_MATRIX, VERTEX.z, 0.2) * smoothstep(0.3, 1.0, -VERTEX.z);
	if (a + g < 0.01) discard;
	ALBEDO = c * soft;
	ALPHA = clamp(a * soft, 0.0, 1.0);
	}
}
