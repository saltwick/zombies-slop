shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// Paper speech bubble with a tail, always turned to the camera. The quad is (size + room for the tail).
instance uniform vec2 size = vec2(1.0, 0.3);      // half the paper, metres
instance uniform float pop = 1.0;
const vec3 INK = vec3(0.022, 0.012, 0.05);
varying vec2 p;
void vertex() {
	p = VERTEX.xy * (size * 2.0 + vec2(0.3, 0.7)) + vec2(0.0, -0.1);
	vec3 mid = MODEL_MATRIX[3].xyz;
	vec3 right = INV_VIEW_MATRIX[0].xyz, up = INV_VIEW_MATRIX[1].xyz;
	float s = length(MODEL_MATRIX[0].xyz) * pop;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(mid + (right * p.x + up * p.y) * s, 1.0);
}
void fragment() {
	vec2 q = abs(p) - size + 0.12;
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - 0.12;
	vec2 t = p - vec2(-0.12, -size.y - 0.14);
	float tail = max(abs(t.x - t.y * 0.35) - (t.y + 0.16) * 0.42, abs(t.y) - 0.16);
	d = min(d, tail);
	if (d > 0.035) discard;
	ALBEDO = mix(vec3(0.93, 0.88, 0.78), INK, smoothstep(-0.006, 0.0, d));
	ALPHA = 0.97;
}
