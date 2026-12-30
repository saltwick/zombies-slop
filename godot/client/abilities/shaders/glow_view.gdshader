shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
#define VIEWMODEL
// Parts of spell props that are lamps: vertex colour, bright, breathing a little. Same look in the world and in my hand.
#ifdef VIEWMODEL
uniform float view_fov = 54.0;
uniform float depth_scale = 0.12;
#endif
uniform float power = 1.7;
instance uniform float beat = 0.0;
instance uniform float fade = 1.0;
void vertex() {
#ifdef VIEWMODEL
	float flip = sign(PROJECTION_MATRIX[1][1]);
	float aspect = PROJECTION_MATRIX[1][1] / PROJECTION_MATRIX[0][0];
	float f = flip / tan(view_fov * PI / 360.0);
	PROJECTION_MATRIX[0][0] = f / aspect;
	PROJECTION_MATRIX[1][1] = f;
	Z_CLIP_SCALE = depth_scale;
#endif
}
float bite(vec2 p) {
	return fract(52.9829189 * fract(dot(floor(p), vec2(0.06711056, 0.00583715))));
}
void fragment() {
	if (fade < 0.999 && bite(FRAGCOORD.xy) >= fade) discard;
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = COLOR.rgb * power * (1.0 + 0.18 * sin(TIME * 5.0 + beat)) * mix(1.15, 0.8, rim * rim);
}
