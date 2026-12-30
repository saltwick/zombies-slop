// Bits of floor and scenery an explosion throws: dark, glowing edges that cool, one hop, then they shrink away. See client/fx/blasts.gd.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, skip_vertex_transform;
#include "res://assets/shaders/world_light.gdshaderinc"
#include "res://assets/shaders/fx_fly.gdshaderinc"
uniform float clock;
varying vec3 at;
varying vec3 out_side;
varying vec3 own;
varying flat float t;
varying flat vec3 glow;

void vertex() {
	vec3 k0 = MODEL_MATRIX[0].xyz, k1 = MODEL_MATRIX[1].xyz;
	glow = MODEL_MATRIX[2].xyz;
	float life = COLOR.a;
	t = clock - INSTANCE_CUSTOM.w;
	own = VERTEX;
	if (t < 0.0 || t >= life) {
		VERTEX = vec3(0.0, 0.0, 10.0);
	} else {
		float a = k1.y + t * 9.0 * exp(-t * 0.9), b = k1.y * 2.3 + t * 7.0 * exp(-t * 0.9);
		mat3 r = mat3(vec3(cos(a), sin(a), 0.0), vec3(-sin(a), cos(a), 0.0), vec3(0.0, 0.0, 1.0)) * mat3(vec3(cos(b), 0.0, -sin(b)), vec3(0.0, 1.0, 0.0), vec3(sin(b), 0.0, cos(b)));
		float s = k0.x * (1.0 - smoothstep(0.75, 1.0, t / life));
		at = fly(MODEL_MATRIX[3].xyz, INSTANCE_CUSTOM.xyz, t, k0.z, k1.x + s * 0.4) + r * (VERTEX * vec3(1.0, 0.65, 0.8 + 0.4 * sin(k1.y * 7.0))) * s;
		out_side = r * NORMAL;
		VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
		NORMAL = mat3(VIEW_MATRIX) * out_side;
	}
}

void fragment() {
	vec3 n = normalize(out_side);
	vec3 c = COLOR.rgb * (world_light(at, n) + 0.06) * (0.65 + 0.35 * step(0.0, n.y)) * 1.3;
	float vein = step(0.35, sin(own.x * 9.0 + own.y * 5.0) * sin(own.z * 8.0 - own.y * 6.0));
	ALBEDO = c + glow * (0.35 + 1.6 * vein) * exp(-t * 3.2) * 1.6;
	if (-VERTEX.z < 0.6) {
		discard;
	}
}
