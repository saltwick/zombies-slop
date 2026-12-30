// The light a blade leaves in the air, drawn with the hands' field of view. Colour and strength come from the vertices.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float view_fov = 60.0;
uniform float depth_scale = 0.12;

void vertex() {
	float flip = sign(PROJECTION_MATRIX[1][1]);
	float aspect = PROJECTION_MATRIX[1][1] / PROJECTION_MATRIX[0][0];
	float f = flip / tan(view_fov * PI / 360.0);
	PROJECTION_MATRIX[0][0] = f / aspect;
	PROJECTION_MATRIX[1][1] = f;
	Z_CLIP_SCALE = depth_scale;
}

void fragment() {
	ALBEDO = COLOR.rgb * COLOR.a;
}
