shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, skip_vertex_transform;
// Solid bits that tumble: ice, stone, splinters. Data as in vfx_bits.gdshader; INSTANCE_CUSTOM.y = how much it shines by itself.
#include "res://assets/shaders/world_light.gdshaderinc"
uniform float clock = 0.0;
varying vec3 v_c;
void vertex() {
	float age = clock - INSTANCE_CUSTOM.x;
	vec3 speed = MODEL_MATRIX[0].xyz, size = MODEL_MATRIX[1].xyz, way = MODEL_MATRIX[2].xyz;
	float k = age / max(size.z, 0.001);
	if (k < 0.0 || k >= 1.0) {
		VERTEX = vec3(0.0, 0.0, 10.0);
	} else {
		float brake = max(way.y, 0.001), rnd = INSTANCE_CUSTOM.z;
		float floor_ = INSTANCE_CUSTOM.w;
		vec3 p = MODEL_MATRIX[3].xyz + speed * (1.0 - exp(-brake * age)) / brake + vec3(0.0, way.x * 0.5 * age * age, 0.0);
		float lies = step(p.y, floor_);
		p.y = max(p.y, floor_ + size.x * 0.2);
		vec3 ax = normalize(vec3(sin(rnd * 40.0), cos(rnd * 23.0), sin(rnd * 71.0 + 1.0)));
		float an = rnd * 9.0 + min(age, 0.7) * (6.0 + 9.0 * rnd);
		float s = sin(an), c = cos(an);
		vec3 v = VERTEX * vec3(1.0, way.z, 1.0) * size.x * smoothstep(1.0, 0.75, k);
		v = v * c + cross(ax, v) * s + ax * dot(ax, v) * (1.0 - c);
		vec3 n = NORMAL * c + cross(ax, NORMAL) * s + ax * dot(ax, NORMAL) * (1.0 - c);
		v_c = COLOR.rgb * (world_light(p, n) * (0.72 + 0.4 * n.y) + 0.12 + INSTANCE_CUSTOM.y * (0.6 + 0.5 * max(n.y, 0.0)));
		VERTEX = (VIEW_MATRIX * vec4(p + v, 1.0)).xyz;
	}
	NORMAL = vec3(0.0, 0.0, 1.0);
}
void fragment() {
	ALBEDO = v_c;
}
