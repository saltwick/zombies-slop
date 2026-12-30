shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, shadows_disabled, fog_disabled;
// Painted night on a dome that follows the camera: big toy moon with a face you can almost see, stars, drifting clouds, two rows of silhouettes.
uniform sampler2D grime : filter_linear_mipmap, repeat_enable;
uniform vec3 zenith : source_color = vec3(0.045, 0.05, 0.16);
uniform vec3 horizon : source_color = vec3(0.20, 0.22, 0.42);
uniform vec3 haze : source_color = vec3(0.42, 0.30, 0.42);
uniform vec3 moon_dir = vec3(0.24, 0.50, -0.83);
uniform vec3 moon_col : source_color = vec3(1.0, 0.93, 0.74);
uniform float cloud = 0.6;
uniform float skyline = 1.0;
varying vec3 dir;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5); }
void vertex() {
	dir = VERTEX;
	vec4 p = PROJECTION_MATRIX * vec4(mat3(VIEW_MATRIX) * VERTEX, 1.0);
	p.z = 0.0;
	POSITION = p;
}
float roofs(float a, float seed, float n) {
	float c = floor(a * n);
	float f = fract(a * n) - 0.5;
	float h = 0.03 + 0.06 * hash(vec2(c, seed));
	float kind = hash(vec2(c, seed + 5.0));
	float top = kind < 0.45 ? h + max(0.0, 0.4 - abs(f)) * 0.09 : (kind < 0.75 ? h : h + step(abs(f - 0.2), 0.05) * 0.03);
	return kind > 0.92 ? h + 0.05 * step(abs(f), 0.12) + max(0.0, 0.16 - abs(f)) * 0.3 : top;
}
void fragment() {
	vec3 d = normalize(dir);
	float y = max(d.y, 0.0);
	vec3 c = mix(horizon, zenith, pow(smoothstep(0.0, 0.75, y), 0.7));
	c = mix(c, haze, exp(-y * 9.0) * 0.55);
	vec3 md = normalize(moon_dir);
	float ang = acos(clamp(dot(d, md), -1.0, 1.0));
	vec2 sg = vec2(atan(d.x, d.z) * 24.0, d.y * 38.0);
	vec2 cell = floor(sg);
	float r = hash(cell);
	vec2 o = vec2(hash(cell + 3.1), hash(cell + 7.7)) * 0.7 + 0.15;
	float s = 1.0 - smoothstep(0.0, 0.05 + 0.08 * step(0.97, r), length(fract(sg) - o));
	c += s * step(0.72, r) * (0.5 + 0.5 * sin(TIME * (1.0 + r * 2.0) + r * 40.0)) * mix(vec3(0.6, 0.75, 1.0), vec3(1.0, 0.85, 0.6), hash(cell + 1.0)) * smoothstep(0.05, 0.3, y);
	float disc = 1.0 - smoothstep(0.103, 0.107, ang);
	vec3 rt = normalize(cross(md, vec3(0.0, 1.0, 0.0)));
	vec3 upv = cross(rt, md);
	vec2 mp = vec2(dot(d, rt), dot(d, upv)) / 0.105;
	float crater = smoothstep(0.52, 0.56, texture(grime, mp * 0.13 + 0.21).r) * 0.16 + smoothstep(0.56, 0.6, texture(grime, mp * 0.3).g) * 0.08;
	float eye = min(length((mp - vec2(-0.3, 0.12)) * vec2(1.0, 0.8)), length((mp - vec2(0.3, 0.12)) * vec2(1.0, 0.8)));
	float brow = min(abs(mp.y - 0.36 - (mp.x + 0.3) * -0.35) + step(0.2, abs(mp.x + 0.3)) * 9.0, abs(mp.y - 0.36 - (mp.x - 0.3) * 0.35) + step(0.2, abs(mp.x - 0.3)) * 9.0);
	float face = max(1.0 - smoothstep(0.10, 0.12, eye), 1.0 - smoothstep(0.03, 0.05, brow)) * 0.14;
	c = mix(c, moon_col * (1.0 - crater - face) * 1.25, disc);
	c += moon_col * (0.35 * exp(-ang * 7.0) + 0.10 * exp(-ang * 2.2)) * (1.0 - disc);
	vec2 cu = d.xz / (y + 0.22);
	float n = texture(grime, cu * 0.05 + vec2(TIME * 0.0016, 0.0)).r * 0.65 + texture(grime, cu * 0.13 + vec2(TIME * 0.0035, TIME * 0.001)).g * 0.35;
	float cl = smoothstep(0.52, 0.60, n + (cloud - 0.6) * 0.3) * smoothstep(0.02, 0.2, y) * 0.8;
	float lit = smoothstep(0.60, 0.53, n);
	c = mix(c, mix(vec3(0.10, 0.10, 0.22), mix(vec3(0.30, 0.31, 0.48), moon_col, 0.6 * exp(-ang * 2.0)), lit), cl * 0.75);
	float a = atan(d.x, d.z) / 6.28318 + 0.5;
	float far = step(d.y, roofs(a, 1.0, 70.0) + 0.02) * skyline;
	c = mix(c, vec3(0.085, 0.085, 0.19), far);
	float near = step(d.y, roofs(a, 9.0, 42.0) - 0.015) * skyline;
	vec2 w = vec2(a * 640.0, d.y * 150.0);
	float win = step(0.86, hash(floor(w))) * step(0.3, fract(w.x)) * step(0.3, fract(w.y)) * step(0.0, d.y);
	c = mix(c, vec3(0.045, 0.045, 0.11) + win * vec3(0.9, 0.55, 0.2), near);
	ALBEDO = c;
}
