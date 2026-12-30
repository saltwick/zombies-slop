shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, shadows_disabled, depth_draw_never, skip_vertex_transform;
// What gathers round my hand before and while a spell leaves it (client/abilities/aura.gd). Cards that face the lens, with the hand's own field of view.
// Transform: origin = place, x = width, height, tilt; INSTANCE_CUSTOM = form, random, order it comes in, -.
#include "vfx.gdshaderinc"
uniform float view_fov = 54.0;
uniform float depth_scale = 0.12;
uniform float strength = 0.0;
uniform float size = 1.0;
uniform float tone = 0.0;
uniform vec3 palm = vec3(0.0);         // where the hand is, as the lens sees it
const int TONGUE = 0, ORB = 1, ARC = 2, RAY = 3, GLINT = 4, MIST = 5, HALO = 6;
varying flat int form;
varying flat float v_rnd;
varying flat float v_k;
void vertex() {
	float flip = sign(PROJECTION_MATRIX[1][1]);
	float aspect = PROJECTION_MATRIX[1][1] / PROJECTION_MATRIX[0][0];
	float f = flip / tan(view_fov * PI / 360.0);
	PROJECTION_MATRIX[0][0] = f / aspect;
	PROJECTION_MATRIX[1][1] = f;
	Z_CLIP_SCALE = depth_scale;
	form = int(INSTANCE_CUSTOM.x + 0.5);
	v_rnd = INSTANCE_CUSTOM.y;
	float k = clamp(strength * 1.5 - INSTANCE_CUSTOM.z * 0.5, 0.0, 1.4);
	v_k = k;
	vec3 s = MODEL_MATRIX[0].xyz;
	s.xy *= size;
	vec3 at = palm + MODEL_MATRIX[3].xyz + vec3(0.0, 0.02, -0.03) * (size - 1.0);
	vec2 c = VERTEX.xy * 2.0;
	float tilt = s.z;
	if (form == GLINT) {
		float a = clock * (1.6 + v_rnd) + v_rnd * 6.283;
		at += vec3(cos(a), sin(a * 1.3) * 0.7, sin(a)) * 0.085 * (0.6 + 0.6 * v_rnd);
		tilt = clock * 3.0 * (v_rnd - 0.5);
	} else if (form == ARC) {
		tilt += floor(clock * 11.0 + v_rnd * 7.0) * 1.3;
	} else if (form == RAY) {
		tilt += clock * 0.25;
	}
	vec3 p = at;
	if (form == TONGUE || form == MIST) c.y += 1.0;
	c *= vec2(s.x, s.y) * (form == TONGUE || form == MIST ? vec2(0.6 + 0.4 * k, k) : vec2(0.35 + 0.65 * k));
	c = mat2(vec2(cos(tilt), sin(tilt)), vec2(-sin(tilt), cos(tilt))) * c;
	p.xy += c;
	if (k <= 0.01) p = vec3(0.0, 0.0, 10.0);
	VERTEX = p;
	NORMAL = vec3(0.0, 0.0, 1.0);
}
void fragment() {
	vec2 q = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0);
	float r = length(q), y = 1.0 - UV.y, a = 0.0, solid = 0.6;
	int p = int(tone + 0.5);
	vec3 c = vec3(0.0);
	if (form == TONGUE || form == MIST) {
		float slow = form == MIST ? 0.32 : 1.0;
		float s = v_rnd * 13.7, t = clock * (1.0 + 0.5 * v_rnd) * slow;
		vec4 n = grain(vec2(q.x * 0.12 + s, y * 0.22 - t * 0.75));
		float x = q.x + (n.r - 0.5) * 1.2 * y;
		vec4 m = grain(vec2(x * 0.28 + s * 2.0, y * 0.42 - t * 1.35));
		float body = (1.0 - x * x) * (1.05 - y) + (n.g * 0.6 + m.g * 0.4 - 0.5) * (0.4 + 1.3 * y) - 0.14;
		body *= smoothstep(1.0, 0.7, abs(q.x)) * smoothstep(1.0, 0.85, y);
		a = (form == MIST ? smoothstep(0.0, 0.5, body) * 0.6 : smoothstep(0.03, 0.17, body)) * smoothstep(0.0, 0.16, y);
		c = pal(p, body * 0.82);
		solid = 0.45;
	} else if (form == ORB) {
		vec4 o = orb(q, p, v_rnd, clock);
		c = o.rgb;
		a = o.a;
		solid = 0.85;
	} else if (form == ARC) {
		float jump = floor(clock * 11.0 + v_rnd * 7.0);
		float d = thread(q.x, y, v_rnd, jump);
		float ends = smoothstep(0.0, 0.1, y) * smoothstep(1.0, 0.75, y);
		float core = smoothstep(0.10, 0.03, d) * ends, halo = smoothstep(0.55, 0.0, d);
		halo *= halo * ends * 0.5;
		a = max(core, halo);
		c = mix(PALS[p * 4] * 2.2, pal(p, 0.45 + core * 0.5), core);
		solid = 0.3;
	} else if (form == RAY) {
		float ang = atan(q.y, q.x);
		float ray = grain(vec2(ang * 0.6366 * 0.5 + v_rnd, clock * 0.02)).r;
		a = smoothstep(0.45, 0.9, ray) * pow(max(0.0, 1.0 - r), 1.5) * smoothstep(0.05, 0.25, r) * 0.9;
		c = pal(p, 0.62);
		solid = 0.0;
	} else if (form == GLINT) {
		float w = abs(fract(atan(q.x, q.y) * 4.0 / 6.2831) - 0.5) * 2.0;
		float s = 1.0 - r / mix(0.22, 1.0, pow(w, 3.0));
		a = smoothstep(0.0, 0.2, s) * (0.6 + 0.4 * sin(clock * 7.0 + v_rnd * 30.0));
		c = pal(p, 0.55 + s * 0.4);
		solid = 0.4;
	} else {
		float g = max(0.0, 1.0 - r);
		a = g * g * 0.62;
		c = PALS[p * 4 + 2] * (0.85 + 0.15 * sin(clock * 9.0));
		solid = 0.0;
	}
	a *= min(1.0, v_k * 1.2);
	if (a < 0.006) discard;
	ALBEDO = c * a;
	ALPHA = a * solid;
}
