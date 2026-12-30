shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// One veil per swarm. The bees stay opaque and cast their silhouettes against it.
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0].xyz), INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[1].xyz), INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * vec2(1.0, 1.24);
	float r = length(p) + 0.055 * sin(p.x * 12.0 + TIME * 2.1) * cos(p.y * 9.0 - TIME * 1.6);
	ALBEDO = mix(vec3(1.7, 0.87, 0.07), vec3(1.0, 0.26, 0.012), smoothstep(0.0, 0.83, r));
	ALPHA = 0.5 * (1.0 - smoothstep(0.16, 1.0, r)) * smoothstep(0.65, 2.0, -VERTEX.z);
}
