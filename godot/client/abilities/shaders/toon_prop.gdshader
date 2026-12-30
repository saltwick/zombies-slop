shader_type spatial;
render_mode unshaded, cull_back;
// Things out of a cartoon: two clear tones and a bright edge, a little grain so wood and iron are not plastic, squashed and stretched by whoever moves them.
#include "res://assets/shaders/world_light.gdshaderinc"
#include "vfx.gdshaderinc"
instance uniform float fade = 1.0;
varying vec3 v_w;
varying vec3 v_n;
varying vec3 v_l;
varying vec3 v_ln;
void vertex() {
	v_l = VERTEX;
	v_ln = NORMAL;
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	vec3 n = normalize(v_n), v = normalize(CAMERA_POSITION_WORLD - v_w);
	vec3 a = abs(v_ln);
	vec2 uv = a.y > a.x && a.y > a.z ? v_l.xz : (a.x > a.z ? v_l.zy : v_l.xy);
	float g = grain(uv * vec2(1.6, 0.35)).g * 0.6 + grain(uv * vec2(3.4, 0.9)).b * 0.4;      // runs along the thing
	vec3 lit = world_light(v_w, n);
	float up = 0.5 + 0.5 * n.y;
	float shade = smoothstep(0.30, 0.52, up * 0.75 + 0.25 * max(dot(n, v), 0.0));
	vec3 c = COLOR.rgb * mix(0.80, 1.16, smoothstep(0.25, 0.8, g));
	c *= mix(vec3(0.50, 0.44, 0.62), vec3(1.0), shade);
	vec3 h = normalize(v + normalize(vec3(0.3, 0.9, 0.4)));
	float shine = smoothstep(0.90, 0.955, dot(n, h)) * 0.30;
	float rim = smoothstep(0.62, 0.82, 1.0 - max(dot(n, v), 0.0)) * up;
	ALBEDO = c * (lit * 0.85 + 0.24) + (shine + rim * 0.18) * (lit * 0.6 + 0.2);
	if (fade < 0.999 && fract(52.98 * fract(dot(FRAGCOORD.xy, vec2(0.0671, 0.00584)))) > fade) discard;
}
