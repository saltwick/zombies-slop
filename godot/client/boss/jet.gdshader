shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Water under pressure along a tube (BossShapes.tube). Yellow: jump over it. mood 1: the violet stream between a heart and him.
instance uniform float len = 10.0;
instance uniform float wide = 0.3;
instance uniform float mood = 0.0;
instance uniform float arc = 0.0;          // how high the middle hangs
instance uniform float open = 1.0;         // 0..1 opens from the start
varying vec2 u;
void vertex() {
	u = UV;
	float z = VERTEX.z;
	float w = wide * (0.7 + 0.3 * z) * (1.0 + 0.13 * sin(z * len * 2.1 - TIME * 24.0)) * step(z, open + 0.001);
	if (mood > 0.5) w = wide * (0.55 + 0.75 * pow(0.5 + 0.5 * sin(z * len * 0.9 - TIME * 7.0), 4.0));
	VERTEX = vec3(VERTEX.xy * w, z * len);
	VERTEX.y += arc * 4.0 * z * (1.0 - z);
}
void fragment() {
	float run = fract(u.y * len * 0.35 - TIME * 3.4 + sin(u.x * 12.566) * 0.12);
	float edge = pow(1.0 - abs(dot(NORMAL, VIEW)), 1.5);
	if (mood > 0.5) {
		ALBEDO = mix(vec3(0.75, 0.1, 0.95), vec3(1.5, 0.75, 1.6), step(0.7, run)) * (0.6 + edge);
		ALPHA = 0.6 + 0.3 * edge;
	} else {
		ALBEDO = mix(vec3(1.0, 0.62, 0.02), vec3(1.6, 1.45, 1.0), max(step(0.62, run), edge * 0.7));
		ALPHA = 0.9;
	}
}
