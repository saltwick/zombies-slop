// A playing card. UV2.x = 1 on the front, 0 on the back, 0.5 on the rim. cell picks the picture in the atlas.
uniform sampler2D faces : source_color, filter_linear_mipmap_anisotropic, hint_default_white;
uniform vec2 cells = vec2(5.0, 3.0);
instance uniform float cell = 0.0;
instance uniform float locked = 0.0;
instance uniform float shine = 0.0;       // magic light from behind the paint
instance uniform float burn = 0.0;        // 0 whole, 1 burnt away from the edge
instance uniform vec4 ink : source_color = vec4(0.64, 0.42, 0.98, 1.0);
#ifdef VIEWMODEL
uniform float view_fov = 54.0;
uniform float depth_scale = 0.12;
#endif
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
void fragment() {
	float n = UV2.x > 0.75 ? cell : cells.x * cells.y - 1.0;
	vec2 at = (vec2(mod(n, cells.x), floor(n / cells.x)) + UV) / cells;
	vec3 c = UV2.x > 0.4 && UV2.x < 0.6 ? vec3(0.9, 0.83, 0.65) : texture(faces, at).rgb;
	float edge = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y) * 1.4) * 2.0;
	if (locked > 0.5 && UV2.x > 0.75) {
		vec2 p = (UV - vec2(0.75, 0.61)) * vec2(1., 1.4);
		if (length(p) < 0.225) c = vec3(0.045,0.012,0.045);
		if (length(p) < 0.19) c = vec3(0.76,0.035,0.07);
		if (length(p) < 0.16 && abs(abs(p.x)-abs(p.y)) < 0.05) c = vec3(1.);
	}
	if (shine > 0.5 && edge < 0.1) c = vec3(1., 0.82, 0.2);
	float eat = burn * 1.25 - edge - 0.16 * sin(UV.x * 31.0) * sin(UV.y * 27.0 + 1.0);
	if (burn > 0.001 && eat > 0.0) discard;
	float hot = burn > 0.001 ? smoothstep(-0.16, 0.0, eat) : 0.0;
	ALBEDO = c * 0.25;
	EMISSION = c * (0.72 + 0.25 * shine) + ink.rgb * (hot * 3.0 + shine * 0.35 * smoothstep(0.35, 0.0, edge));
	ROUGHNESS = 0.6;
}
