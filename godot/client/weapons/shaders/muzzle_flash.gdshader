// The star at the muzzle, drawn with the gun's own field of view. One quad, a new shape every shot.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec3 color : source_color = vec3(1.0, 0.75, 0.35);
uniform float seed = 0.0;
uniform float life = 0.0;                  // 1 = just fired, 0 = gone
uniform float view_fov = 60.0;
uniform float depth_scale = 0.12;
instance uniform float tongue = 0.0;       // 1 = the card along the barrel

void vertex() {
	float flip = sign(PROJECTION_MATRIX[1][1]);
	float aspect = PROJECTION_MATRIX[1][1] / PROJECTION_MATRIX[0][0];
	float f = flip / tan(view_fov * PI / 360.0);
	PROJECTION_MATRIX[0][0] = f / aspect;
	PROJECTION_MATRIX[1][1] = f;
	Z_CLIP_SCALE = depth_scale;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p), a = atan(p.y, p.x) + seed;
	float spikes = 0.42 + 0.30 * abs(sin(a * 2.5 + seed * 3.0)) + 0.24 * pow(abs(sin(a * 3.5 - seed)), 3.0);
	float star = 1.0 - smoothstep(spikes * 0.55, spikes, r / max(0.05, 0.55 + 0.45 * life));
	float core = 1.0 - smoothstep(0.0, 0.30, r);
	if (tongue > 0.5) {
		float y = UV.y, x = abs(p.x);
		float w = (0.30 + 0.5 * sin(min(y * 1.7, 1.0) * PI * 0.8)) * (1.0 - y) * (0.8 + 0.25 * sin(y * 19.0 + seed * 7.0));
		star = 1.0 - smoothstep(w * 0.8, w + 0.01, x);
		core = (1.0 - smoothstep(w * 0.3, w * 0.55, x)) * (1.0 - smoothstep(0.35, 0.7, y));
	}
	float k = (star * 1.1 + core * 2.2) * life;
	ALBEDO = mix(color * color * 1.6, vec3(1.0, 0.95, 0.82), clamp(core * 1.3, 0.0, 1.0)) * k * 3.0;
	ALPHA = clamp(k, 0.0, 1.0);
}
