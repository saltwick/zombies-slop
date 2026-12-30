shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled, depth_test_disabled;
// Dots that hop from the hand to where something will land. The bow is worked out here, the script only says where it starts, bends and ends.
uniform float clock = 0.0;
instance uniform vec4 tint : source_color = vec4(1.0);
instance uniform vec3 a = vec3(0.0);
instance uniform vec3 b = vec3(0.0);
instance uniform vec3 c = vec3(0.0);
void vertex() {
	float t = fract((float(INSTANCE_ID) + clock * 5.0) / 18.0);
	float u = 1.0 - t;
	vec3 at = u * u * a + 2.0 * u * t * b + t * t * c;
	float s = mix(0.012, 0.05, t) * smoothstep(0.0, 0.12, t) * smoothstep(1.0, 0.94, t);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at + VERTEX * s, 1.0)).xyz;
}
void fragment() {
	ALBEDO = tint.rgb * 1.3;
	ALPHA = tint.a;
}
