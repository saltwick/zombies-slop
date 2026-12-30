shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Soft halo cards and light cones, merged in one mesh. COLOR rgb colour, a strength · UV -1..1 · UV2.x size of a halo that faces you (VERTEX = its centre), 0 = cone · UV2.y glow code of the lamp
uniform float power = 1.0;
uniform float gain = 1.0;
varying float v_on;
void vertex() {
	v_on = UV2.y > 1.5 ? power : 1.0;
	if (UV2.x > 0.01) {
		vec3 c = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		c += vec3(UV * UV2.x, 0.0) + normalize(-c) * 0.35;
		POSITION = PROJECTION_MATRIX * vec4(c, 1.0);
	}
}
void fragment() {
	float a;
	if (UV2.x > 0.01) {
		float d = clamp(1.0 - length(UV), 0.0, 1.0);
		a = d * d * 0.55 + pow(d, 8.0) * 0.6;
	} else {
		a = pow(1.0 - UV.y, 1.6) * pow(abs(dot(NORMAL, VIEW)), 1.5) * 0.35;
	}
	ALBEDO = COLOR.rgb * COLOR.a * a * v_on * gain;
}
