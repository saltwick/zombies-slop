shader_type spatial;
render_mode unshaded, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;
// Torn paper star behind a comic word. Always faces the camera.
instance uniform vec4 tint : source_color = vec4(1.0, 0.85, 0.3, 1.0);
instance uniform float age = 0.0;
instance uniform float fade = 1.0;
instance uniform float seed = 0.0;
void vertex() {
	mat4 face = INV_VIEW_MATRIX;
	face[3] = MODEL_MATRIX[3];
	float s = length(MODEL_MATRIX[0].xyz) * 1.5;
	MODELVIEW_MATRIX = VIEW_MATRIX * face;
	VERTEX *= vec3(s * 1.25, s, s);
}
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float a = atan(p.y, p.x) + seed;
	float r = length(p);
	float saw = abs(fract(a * 11.0 / TAU) - 0.5) * 2.0;
	float edge = 0.60 + 0.24 * saw + 0.07 * sin(a * 3.0 + seed * 4.0);
	edge *= min(1.0, age * 14.0);
	if (r > edge) discard;
	ALBEDO = r > edge - 0.075 ? vec3(0.013, 0.012, 0.038) : tint.rgb * (r > edge - 0.17 ? 1.0 : 0.88);
	ALPHA = fade;
}
