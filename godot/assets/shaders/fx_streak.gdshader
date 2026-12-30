// Sparks and the hot tails of flying chunks: a ribbon along the way the thing has just come. See client/fx/blasts.gd.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;
#include "res://assets/shaders/fx_fly.gdshaderinc"
uniform float clock;
uniform float flashes = 1.0;
varying float side;
varying float along;
varying flat float hot;

void vertex() {
	vec3 k0 = MODEL_MATRIX[0].xyz, k1 = MODEL_MATRIX[1].xyz;
	float life = COLOR.a, t = clock - INSTANCE_CUSTOM.w;
	hot = 1.0 - t / life;
	side = UV.x * 2.0 - 1.0;
	along = UV.y;
	if (t < 0.0 || hot <= 0.0) {
		VERTEX = vec3(0.0, 0.0, 10.0);
	} else {
		float a = max(0.0, t - k0.y * along), b = max(0.0, a - 0.012);
		vec3 p = fly(MODEL_MATRIX[3].xyz, INSTANCE_CUSTOM.xyz, a, k0.z, k1.x);
		vec3 q = fly(MODEL_MATRIX[3].xyz, INSTANCE_CUSTOM.xyz, b, k0.z, k1.x);
		vec3 eye = CAMERA_POSITION_WORLD - p;
		float w = clamp(k0.x * min(1.0, hot * 1.6), length(eye) * 0.0014, length(eye) * 0.011) * (1.0 - along * 0.85) * smoothstep(-0.12, 0.12, along);
		p += normalize(cross(p - q + vec3(0.0, 0.0001, 0.0), eye)) * side * w;
		VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	}
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float d = abs(side);
	float core = (1.0 - smoothstep(0.35, 0.55, d)) * (1.0 - smoothstep(0.2, 0.75, along));
	float k = (1.0 - smoothstep(0.75, 1.0, d)) * (1.0 - along) * smoothstep(0.0, 0.35, hot) * smoothstep(0.5, 1.6, -VERTEX.z);
	vec3 c = COLOR.rgb;
	ALBEDO = mix(c * 1.5, mix(c, vec3(1.0, 0.97, 0.86), 0.8) * (1.4 + 1.6 * flashes), core * smoothstep(0.2, 0.7, hot)) * k;
	ALPHA = k * 0.75;
}
