shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, shadows_disabled, depth_draw_never, skip_vertex_transform;
// Standing flames of everything that burns on floors and walls (client/abilities/fire_lines.gd). They turn to the camera and overlap, so a line is one curtain.
// Transform: origin = root, x = height, width, born; y = which way it leans (out from the wall); z = end, how fast it dies, random. INSTANCE_CUSTOM = palette, solid, -, -.
#include "vfx.gdshaderinc"
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
varying flat vec4 v_d;          // palette, solid, random, share of its height
varying flat float v_w;
void vertex() {
	vec3 a = MODEL_MATRIX[0].xyz, lean = MODEL_MATRIX[1].xyz, b = MODEL_MATRIX[2].xyz;
	float age = clock - a.z, left = b.x - clock, rnd = b.z;
	float k = clamp(age / 0.28, 0.0, 1.0);
	k = 1.0 - (1.0 - k) * (1.0 - k);
	k *= smoothstep(0.0, b.y * (0.45 + 0.55 * rnd), left);
	if (age < 0.0 || left <= 0.0) {
		VERTEX = vec3(0.0, 0.0, 10.0);
	} else {
		float lick = 0.86 + 0.20 * sin(clock * (5.0 + 3.0 * rnd) + rnd * 40.0) + 0.10 * sin(clock * 13.0 + rnd * 90.0);
		vec3 root = MODEL_MATRIX[3].xyz;
		vec3 to = normalize(CAMERA_POSITION_WORLD - root);
		vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), to) + vec3(0.0001, 0.0, 0.0));
		vec3 up = normalize(vec3(0.0, 1.0, 0.0) + normalize(cross(to, side)) * 0.35);
		float y = UV.y = 1.0 - UV.y;
		float h = a.x * lick * k;
		vec3 p = root + up * (y * h - 0.06) + lean * (y * (1.0 - 0.45 * y)) * h + side * (UV.x - 0.5) * a.y * (0.55 + 0.45 * k);
		VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
		v_w = a.y;
	}
	v_d = vec4(INSTANCE_CUSTOM.x, INSTANCE_CUSTOM.y, rnd, k);
	NORMAL = vec3(0.0, 0.0, 1.0);
}
void fragment() {
	float x = UV.x * 2.0 - 1.0, y = UV.y;
	float s = v_d.z * 13.7, t = clock * (0.85 + 0.35 * v_d.z);
	vec4 n = grain(vec2(x * 0.13 * v_w + s, y * 0.22 - t * 0.55));
	x += (n.r - 0.5) * 1.1 * y;
	vec4 m = grain(vec2(x * 0.30 * v_w + s * 2.0, y * 0.42 - t * 1.05));
	float g = n.g * 0.6 + m.g * 0.4;
	float body = (1.0 - x * x) * (1.12 - 0.98 * y) + (g - 0.5) * (0.35 + 1.35 * y) - 0.16;
	body *= smoothstep(1.0, 0.72, abs(UV.x * 2.0 - 1.0)) * smoothstep(1.0, 0.86, y);
	float a = smoothstep(0.03, 0.16, body);
	a *= smoothstep(0.0, 0.10, y);
	float z = VERTEX.z;
	a *= mix(0.35, 1.0, off_solid(depth_tex, SCREEN_UV, INV_PROJECTION_MATRIX, z, 0.30));
	a *= smoothstep(0.45, 1.5, -z);
	if (a < 0.01) discard;
	vec3 c = pal(int(v_d.x + 0.5), body * (0.63 - 0.10 * y));
	ALBEDO = c * a;
	ALPHA = a * v_d.y * (1.0 - 0.45 * y);
}
