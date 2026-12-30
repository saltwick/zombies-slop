shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
// The ink line round cartoon things: their shape once more, a little bigger, from the inside. CUSTOM0 = which way is out, the same for all faces of a corner.
instance uniform float fade = 1.0;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 out_ = normalize(mat3(MODEL_MATRIX) * CUSTOM0.xyz);
	float far = distance(CAMERA_POSITION_WORLD, w);
	w += out_ * clamp(far * 0.0042, 0.006, 0.07) * step(0.5, fade);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
}
void fragment() {
	ALBEDO = vec3(0.022, 0.012, 0.035);
}
