shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Steam that fills a small room: soft puffs that face you and rise, INSTANCE_CUSTOM = four random numbers. They stay inside the box, so nobody outside loses the view.
uniform sampler2D grime : filter_linear_mipmap, repeat_enable;
uniform vec3 low;
uniform vec3 size;
uniform float thick = 0.0;           // 0..1
uniform vec3 color : source_color = vec3(1.0, 0.95, 0.88);
varying float v_a;
varying float v_seed;
void vertex() {
	vec4 r = INSTANCE_CUSTOM;
	float life = fract(r.w + TIME * (0.16 + r.x * 0.12));
	float big = mix(0.7, 1.35, r.y) * mix(0.6, 1.2, life);
	vec3 room = max(size - vec3(big * 1.1, 0.0, big * 1.1), vec3(0.1));
	vec3 c = low + vec3(big * 0.55, 0.3, big * 0.55) + vec3(r.x, 0.0, r.z) * room + vec3(sin(TIME * 0.7 + r.z * 9.0) * 0.18, life * (size.y - 0.6), cos(TIME * 0.6 + r.x * 9.0) * 0.18);
	vec4 v = VIEW_MATRIX * vec4(c, 1.0);
	v_a = smoothstep(0.0, 0.2, life) * smoothstep(1.0, 0.65, life) * smoothstep(0.5, 1.8, -v.z);
	v_seed = r.y;
	v.xyz += vec3(VERTEX.xy * big * 1.7, 0.0);
	POSITION = PROJECTION_MATRIX * v;
}
void fragment() {
	vec2 p = UV - 0.5;
	float n = texture(grime, UV * 0.35 + vec2(v_seed * 3.1, v_seed * 1.7 - TIME * 0.02)).r;
	float d = 1.0 - smoothstep(0.12, 0.5, length(p) + (n - 0.5) * 0.16);
	ALBEDO = color * (0.78 + 0.22 * (1.0 - UV.y));
	ALPHA = d * v_a * thick * 0.5;
}
