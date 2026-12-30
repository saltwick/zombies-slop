shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// Bubble round him while the hearts feed him: soap film with a comb in it. A shot that bounces off makes a ring where it hit.
uniform vec4 hit = vec4(0.0);              // world place, w = seconds since
uniform float power = 1.0;                // 0 bursting .. 1 whole
varying vec3 own;
varying vec3 place;
float comb(vec2 p) {
	const vec2 s = vec2(1.0, 1.7320508);
	vec4 h = floor(vec4(p, p - vec2(0.5, 1.0)) / s.xyxy) + 0.5;
	vec4 q = vec4(p - h.xy * s, p - (h.zw + 0.5) * s);
	vec2 a = dot(q.xy, q.xy) < dot(q.zw, q.zw) ? q.xy : q.zw;
	a = abs(a);
	return 0.5 - max(dot(a, s * 0.5), a.x);
}
void vertex() {
	own = normalize(VERTEX);
	VERTEX *= 1.0 + 0.012 * sin(TIME * 3.0 + own.y * 7.0) + (1.0 - power) * 0.25;
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 3.4);
	float lines = 1.0 - smoothstep(0.02, 0.06, comb(vec2(atan(own.x, own.z) * 4.77, own.y * 5.5)));
	float d = distance(place, hit.xyz);
	float pulse = (1.0 - smoothstep(0.0, 0.5, abs(d - hit.w * 6.0))) * (1.0 - smoothstep(0.1, 0.6, hit.w));
	vec3 c = mix(vec3(0.62, 0.1, 0.95), vec3(1.0, 0.45, 1.3), rim);
	ALBEDO = c * (0.7 + rim * 1.1) + pulse * vec3(1.4, 1.0, 1.5);
	ALPHA = clamp((rim * 0.6 + lines * (0.07 + rim * 0.4)) + pulse * 0.6, 0.0, 0.85) * power;
}
