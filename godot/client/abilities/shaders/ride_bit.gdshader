shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
// Icicles, frozen splash and columns of the Ice Slide: MultiMesh, hanging down from their origin (y 0 .. -1). INSTANCE_CUSTOM = born, random, seconds until it
// melts, 0 icicle / 1 crystal on the rim / 2 column.
#include "res://assets/shaders/world_light.gdshaderinc"
#include "vfx.gdshaderinc"
const float MELT = 1.5;
varying vec3 v_w;
varying vec3 v_n;
varying float v_y;
void vertex() {
	float age = clock - INSTANCE_CUSTOM.x;
	float melt = clamp((age - INSTANCE_CUSTOM.z) / MELT, 0.0, 1.0);
	float grow = smoothstep(0.0, 0.35, age - INSTANCE_CUSTOM.y * 0.1);
	vec3 p = VERTEX;
	float fall = 0.0;
	v_y = -p.y;
	if (INSTANCE_CUSTOM.w > 1.5) {                                        // it goes down from the top and stands in its own water
		p.xz *= mix(1.0 - 0.8 * melt, 1.0 + 0.9 * melt, v_y) * step(melt, 0.999);
		p.xz *= mix(1.0, 0.35, smoothstep(0.0, 0.3, melt) * smoothstep(0.3, 0.05, v_y));
		p.y = -max(v_y, smoothstep(0.0, 1.0, melt));
	} else {
		float go = max(0.0, melt * MELT - INSTANCE_CUSTOM.y * 0.8);
		if (INSTANCE_CUSTOM.w < 0.5) {                                    // runs to a drop, and the drop falls
			p *= mix(vec3(1.0), vec3(0.7, 0.35, 0.7), smoothstep(0.0, 0.2, go));
			fall = go * go * 7.0;
			p *= 1.0 - smoothstep(0.45, 0.7, go);
		} else {
			p *= 1.0 - smoothstep(0.0, 0.45, go);
		}
	}
	p *= grow;
	v_w = (MODEL_MATRIX * vec4(p, 1.0)).xyz - vec3(0.0, fall, 0.0);
	vec3 s = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	v_n = normalize(mat3(MODEL_MATRIX) * (NORMAL / (s * s)));
	VERTEX = (inverse(MODEL_MATRIX) * vec4(v_w, 1.0)).xyz;
}
void fragment() {
	vec3 v = normalize(CAMERA_POSITION_WORLD - v_w);
	vec3 n = normalize(v_n);
	float face = clamp(dot(n, v), 0.0, 1.0);
	vec3 lit = cold_light(world_light(v_w, n), 0.6);
	vec3 thru = world_light(v_w - v * 0.6, -v);
	vec3 c = mix(vec3(0.92, 0.98, 1.0), vec3(0.25, 0.66, 0.88), smoothstep(0.0, 0.75, v_y + (grain(v_w.xy * 0.7 + v_w.z).g - 0.5) * 0.3));
	vec3 o = c * (lit * (0.6 + 0.4 * clamp(n.y * 0.5 + 0.5, 0.0, 1.0)) + 0.2);
	o += vec3(0.16, 0.55, 0.80) * thru * 0.3;
	o += vec3(0.30, 0.70, 1.0) * pow(1.0 - face, 2.5) * 0.3;
	o += vec3(0.85, 0.95, 1.0) * pow(max(0.0, dot(reflect(-v, n), normalize(vec3(0.3, 0.85, 0.35)))), 24.0) * (0.3 + lit) * 0.8;
	ALBEDO = o;
}
