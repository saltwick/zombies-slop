shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_add;
// Light that stands over a place everybody should come to. Mesh: BossShapes.tube(), turned upright.
instance uniform float power = 1.0;
varying vec2 u;
void vertex() {
	u = UV;
	VERTEX.xy *= 1.0 + 0.35 * VERTEX.z;
}
void fragment() {
	float run = fract(u.x * 3.0 + u.y * 1.4 - TIME * 0.45);
	float band = smoothstep(0.3, 0.5, run) * (1.0 - smoothstep(0.55, 0.8, run));
	float face = pow(abs(dot(NORMAL, VIEW)), 1.5);
	ALBEDO = vec3(0.12, 0.75, 0.8) * (0.25 + band) * face * pow(1.0 - u.y, 1.4) * smoothstep(0.0, 0.03, u.y) * power;
}
