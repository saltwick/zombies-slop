shader_type spatial;
render_mode unshaded, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled, blend_mix;
// Floating sign of a player. kind 0 = health bar, 1 = "help me" cross with the revive progress round it.
instance uniform float fill : hint_range(0.0, 1.0) = 1.0;
instance uniform float progress : hint_range(0.0, 1.0) = 0.0;
instance uniform vec4 tint : source_color = vec4(0.49, 1.0, 0.61, 1.0);
uniform int kind = 0;

void vertex() {
	mat4 face = INV_VIEW_MATRIX;
	face[3] = MODEL_MATRIX[3];
	float sx = length(MODEL_MATRIX[0].xyz), sy = length(MODEL_MATRIX[1].xyz);
	face[0] *= sx;
	face[1] *= sy;
	MODELVIEW_MATRIX = VIEW_MATRIX * face;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	if (kind == 0) {
		float inside = step(abs(p.x), 0.96) * step(abs(p.y), 0.6);
		vec3 bar = UV.x < 0.02 + fill * 0.96 ? tint.rgb : vec3(0.05);
		ALBEDO = mix(vec3(0.0), bar, inside);
		ALPHA = 0.85;
	} else {
		float r = length(p);
		float a = fract(atan(p.x, p.y) / 6.2831853);
		float disc = 1.0 - smoothstep(0.68, 0.72, r);
		float cross_ = max(step(abs(p.x), 0.14) * step(abs(p.y), 0.46), step(abs(p.y), 0.14) * step(abs(p.x), 0.46));
		float ring = smoothstep(0.76, 0.79, r) * (1.0 - smoothstep(0.95, 0.99, r));
		vec3 c = mix(vec3(0.85, 0.16, 0.11), vec3(1.0), cross_);
		c = mix(c, -a < 0.0 && fract(a + 1.0) < progress ? vec3(0.49, 1.0, 0.61) : vec3(0.08), ring);
		ALBEDO = c;
		ALPHA = max(disc, ring * 0.9);
	}
}
