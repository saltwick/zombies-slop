shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, shadows_disabled, depth_draw_never, depth_test_disabled;
// Ward: a curved wall of held air. Nearly nothing in the middle, bright where it ends, where it meets the floor and above all where somebody leans on it:
// there it bends towards its owner and rings run out. The more weight, the warmer it gets, then it cracks.
// The mesh is a sheet, x = -1..1 across, y = 0..1 up. Node: at the owner's feet, -Z = where it looks.
#include "vfx.gdshaderinc"
#include "ground.gdshaderinc"
uniform vec4 form = vec4(5.0, 3.0, 1.5, 0.5);        // width, height, metres in front, how much the ends bend back
uniform vec4 press[8];                               // x, y in metres, how hard, random
uniform vec4 blow = vec4(0.0, 1.0, 9.0, 0.0);        // x, y, seconds since
uniform float grow = 1.0;
uniform float load = 0.0;
uniform float own = 0.0;
uniform float push = 0.0;                            // metres it runs off when it is thrown
uniform float gone = 0.0;                            // 0..1 it is over
varying vec2 v_p;
varying float v_bent;
void vertex() {
	float u = VERTEX.x, w = form.x * 0.5 * mix(0.35, 1.0, grow);
	vec2 p = vec2(u * w, VERTEX.y * form.y * mix(0.5, 1.0, grow));
	float bent = 0.0;
	for (int i = 0; i < 8; i++) {
		vec2 d = (p - press[i].xy) * vec2(1.0, 0.75);
		bent += press[i].z * exp(-dot(d, d) * 2.2);
	}
	float hit = exp(-blow.z * 5.0) * cos(blow.z * 24.0) * exp(-dot(p - blow.xy, p - blow.xy) * 1.6);
	bent = min(bent, 1.6);
	float shiver = (sin(clock * 31.0 + p.x * 5.0) + sin(clock * 23.0 + p.y * 7.0)) * 0.006 * load * load;
	v_bent = bent;
	v_p = p;
	VERTEX = vec3(p.x, p.y, -(form.z - form.w * u * u) - push + bent * 0.20 + hit * 0.16 + shiver);
}
void fragment() {
	vec2 half_ = vec2(form.x * 0.5 * mix(0.35, 1.0, grow), form.y * mix(0.5, 1.0, grow));
	float cr = 1.0;                                                         // round shoulders, a flat foot
	vec2 q = vec2(abs(v_p.x) - half_.x + cr, v_p.y - half_.y + cr);
	float inside = -(length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - cr);
	vec4 n = grain(v_p * 0.12 + vec2(0.0, clock * 0.045));
	vec4 m = grain(v_p * 0.31 + n.rg * 0.13 + vec2(clock * 0.03, -clock * 0.02));
	inside += (m.g - 0.5) * 0.10;
	if (inside < 0.0) discard;
	float rim = smoothstep(0.34, 0.0, inside) * (0.45 + 0.75 * m.g);
	rim = max(rim, smoothstep(0.07, 0.02, inside) * 0.9);
	float film = 0.05 + 0.15 * smoothstep(0.45, 0.95, n.g) + 0.22 * smoothstep(0.80, 0.98, m.a);
	float foot = exp(-v_p.y * 5.0) * (0.35 + 0.5 * m.g);
	float lean = 0.0, wave = 0.0;
	for (int i = 0; i < 8; i++) {
		float s = press[i].z;
		if (s < 0.01) continue;
		float l = length((v_p - press[i].xy) * vec2(1.0, 0.8));
		lean += s * exp(-l * l * 5.0);
		float t = fract(clock * 0.75 + press[i].w);
		wave = max(wave, s * smoothstep(0.13, 0.0, abs(l - t * 1.25)) * (1.0 - t));
	}
	float bl = length(v_p - blow.xy);
	float ring = smoothstep(0.20, 0.0, abs(bl - blow.z * 4.2)) * exp(-blow.z * 4.5) + exp(-bl * bl * 5.0) * exp(-blow.z * 8.0);
	float solid_at = 1.0 - off_solid(depth_tex, SCREEN_UV, INV_PROJECTION_MATRIX, VERTEX.z, 0.16);
	solid_at *= step(0.02, solid_at);
	float strain = smoothstep(0.40, 0.95, load);
	vec2 bent = v_p + (n.rg - 0.5) * 0.28;
	float net = smoothstep(0.012 + 0.012 * strain, 0.004, cells(bent * 0.85, 0.0).y) * smoothstep(strain * 1.35, strain * 1.35 - 0.3, n.r);
	net = max(net, smoothstep(0.03, 0.01, cells(bent * 2.1 + 3.0, 0.0).y) * smoothstep(strain * 1.2 - 0.45, strain * 1.2 - 0.7, m.r) * step(0.5, strain));
	float heat = max(max(rim, foot), max(film, max(min(lean, 1.0) * (0.55 + 0.3 * m.g), max(wave * 0.7, ring))));
	heat = max(heat, solid_at * 0.75);
	vec3 c = mix(pal(6, 0.16 + heat * 0.75), pal(2, 0.20 + heat * 0.72), strain * 0.75);
	c = mix(c, vec3(1.7, 1.55, 1.25), net);
	float a = max(heat, net);
	a *= mix(1.0, 0.82, own);
	a = a * a * (1.6 - 0.6 * a);                                           // quiet stays quiet
	a = max(a, 0.05);
	a = min(a, mix(1.0, 0.25, own * (1.0 - net)));                         // I have to see who is there
	a *= smoothstep(0.0, 0.5, grow) * (1.0 - gone) * smoothstep(0.35, 1.0, -VERTEX.z);
	// Whoever is pressed against it has his nose through it: he still counts as behind. Only what is clearly nearer (my hand, a post) covers it.
	vec4 there = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	a *= smoothstep(0.75, 0.55, there.z / there.w - VERTEX.z);
	ALBEDO = c * a;
	ALPHA = a * 0.34;
}
