shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// Little signs that rise from a patch, facing the camera: plus signs over holy ground, sparks over live water.
#include "patch_rows.gdshaderinc"
varying flat int kind;
varying float v_a;
void vertex() {
	int slot = int(INSTANCE_CUSTOM.x + 0.5);
	vec4 b = texelFetch(rows, ivec2(slot, 1), 0);
	float left = left_of(texelFetch(rows, ivec2(slot, 2), 0).x);
	kind = int(b.z + 0.5);
	float rnd = INSTANCE_CUSTOM.y;
	vec3 at = MODEL_MATRIX[3].xyz;
	float s = 0.0;
	v_a = 1.0;
	if (kind == HOLY || kind == HOLY_FIRE) {
		float t = fract(clock * (0.28 + 0.15 * rnd) + rnd * 7.0);
		at.y += 0.1 + t * 1.5;
		at.x += sin(t * 6.0 + rnd * 20.0) * 0.12;
		s = 0.075 * (0.7 + 0.6 * rnd);
		v_a = smoothstep(0.0, 0.15, t) * smoothstep(1.0, 0.6, t);
	} else if (kind == LIVE) {
		float beat = clock * 1.6 + rnd * 9.0;                 // each one jumps to a new place, one after the other
		float f = fract(beat);
		at.xz += vec2(sin(floor(beat) * 12.9 + rnd * 40.0), cos(floor(beat) * 7.7 + rnd * 23.0)) * 0.45;
		at.y += 0.22;
		s = 0.24 * step(f, 0.45);
	}
	if (left <= 0.0) s = 0.0;
	s *= smoothstep(0.0, 0.4, clock - b.w) * smoothstep(0.0, 0.5, left);
	mat4 face = INV_VIEW_MATRIX;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(face[0], kind == LIVE ? vec4(0.0, 1.0, 0.0, 0.0) : face[1], face[2], vec4(at, 1.0));
	VERTEX *= s;
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	if (kind == LIVE) {
		float x = p.x * 1.6 + (abs(fract(p.y * 1.5) - 0.5) * 2.0 - 0.5) * 0.7;
		float w = 0.22 * (1.0 - abs(p.y));
		if (abs(x) > w + 0.12) discard;
		ALBEDO = abs(x) < w ? vec3(1.5, 1.45, 1.0) : vec3(1.2, 0.85, 0.1);
		ALPHA = 1.0;
	} else {
		float plus = min(max(abs(p.x) * 3.2, abs(p.y)), max(abs(p.y) * 3.2, abs(p.x)));
		if (plus > 1.0) discard;
		ALBEDO = plus > 0.72 ? vec3(1.1, 0.72, 0.2) : vec3(1.25, 1.2, 0.95);
		ALPHA = v_a;
	}
}
