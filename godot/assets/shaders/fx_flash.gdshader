// The first frames of anything loud: a hard painted star, and the soft glow around it that lives a little longer. Always turned to the eye. See client/fx/blasts.gd.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;
uniform float clock;
uniform float flashes = 1.0;
varying flat float left_over;
varying flat float kind;
varying flat float salt;
varying float over;                        // height over the floor, 1 = as high as it is wide

void vertex() {
	float life = COLOR.a, t = clock - INSTANCE_CUSTOM.w;
	left_over = 1.0 - t / life;
	over = 1.0;
	kind = INSTANCE_CUSTOM.x;
	salt = INSTANCE_CUSTOM.y;
	float size = MODEL_MATRIX[0].x * (kind < 0.5 ? 0.7 + 0.5 * (1.0 - left_over) : 0.75 + 0.35 * (1.0 - left_over));
	if (t < 0.0 || left_over <= 0.0 || flashes < 0.02) {
		VERTEX = vec3(0.0, 0.0, 10.0);
	} else {
		vec3 mid = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
		mid += normalize(-mid) * min(MODEL_MATRIX[0].x * 0.35, -mid.z * 0.4); // in front of the floor it stands on
		VERTEX = mid + vec3((UV * 2.0 - 1.0) * size, 0.0);
		over = ((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).y - MODEL_MATRIX[0].y) / size;
	}
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p), a = atan(p.y, p.x);
	vec3 c = COLOR.rgb;
	float near = smoothstep(0.2, 1.4, -VERTEX.z) * smoothstep(0.02, kind < 0.5 ? 0.14 : 0.45, over);
	if (kind < 0.5) {
		float spike = 0.24 + 0.26 * pow(abs(sin(a * 4.0 + salt)), 14.0) + 0.46 * pow(abs(sin(a * 2.5 - salt * 1.7)), 26.0) + 0.10 * pow(abs(sin(a * 6.5 + salt)), 9.0);
		float body = 1.0 - smoothstep(spike - 0.03, spike, r), core = 1.0 - smoothstep(spike * 0.62 - 0.03, spike * 0.62, r);
		float k = smoothstep(0.0, 0.3, left_over) * near;
		ALBEDO = mix(c * 2.0, mix(c, vec3(1.0, 0.98, 0.9), 0.9) * (1.6 + 2.4 * flashes), core) * body * k * 0.62;
		ALPHA = body * k * 0.62;
	} else {
		float g = pow(max(0.0, 1.0 - r), 2.2) * left_over * left_over * near * flashes;
		ALBEDO = c * g * 1.5;
		ALPHA = 0.0;
	}
}
