// What stays on the floor: soot with embers that cool (kind 0), or a burnt star that still crackles (kind 1). See client/fx/blasts.gd.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled;
uniform float clock;
uniform float flashes = 1.0;
varying flat float t;
varying flat float life;
varying flat float kind;
varying flat float salt;
varying vec2 at;

float h(float n) { return fract(sin(n * 12.9898) * 4375.5453); }

void vertex() {
	life = COLOR.a;
	t = clock - INSTANCE_CUSTOM.w;
	kind = INSTANCE_CUSTOM.x;
	salt = INSTANCE_CUSTOM.y;
	at = UV * 2.0 - 1.0;
	if (t < 0.0 || t >= life) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	float r = length(at), a = atan(at.y, at.x);
	float edge = 0.62 + 0.13 * sin(a * 5.0 + salt) + 0.10 * sin(a * 9.0 - salt * 2.1) + 0.07 * sin(a * 17.0 + salt * 3.0);
	float soot = 1.0 - smoothstep(edge - 0.10, edge, r);
	float thin = 1.0 - smoothstep(edge, edge + 0.28, r);
	float fade = 1.0 - smoothstep(life * 0.6, life, t);
	vec3 c = COLOR.rgb;
	vec3 glow = vec3(0.0);
	if (kind < 0.5) {
		float vein = abs(sin(at.x * 9.0 + sin(at.y * 7.0 + salt) * 1.6) * sin(at.y * 8.0 - sin(at.x * 6.0) * 1.8));
		float cool = exp(-t * 1.5);
		glow = (c * 1.9 * (1.0 - smoothstep(0.05, 0.05 + 0.22 * cool, vein)) + mix(c, vec3(1.0, 0.8, 0.4), 0.5) * 1.6 * (1.0 - smoothstep(0.0, 0.32 * cool, abs(r - edge + 0.08)))) * thin * cool;
	} else { // seven cracks, drawn again many times a second while there is charge left
		float charge = 1.0 - smoothstep(0.25, 1.5, t);
		float beat = floor(t * mix(6.0, 17.0, flashes));
		float s = floor(r * 9.0), f = fract(r * 9.0);
		float bend = mix(h(s + salt + beat * 3.1), h(s + 1.0 + salt + beat * 3.1), f) - 0.5;
		float spoke = abs(fract((a / TAU) * 7.0 + bend * 0.85 + salt) - 0.5) * r;
		float on = step(h(beat + floor((a / TAU) * 7.0 + salt) * 7.7), charge * 1.1);
		glow = (mix(c, vec3(1.0), 0.75) * 2.6 * (1.0 - smoothstep(0.012, 0.03, spoke)) + c * 0.9 * (1.0 - smoothstep(0.02, 0.10, spoke))) * on * (1.0 - smoothstep(0.75, 0.98, r)) * charge * smoothstep(0.02, 0.1, r);
		glow += c * 0.5 * charge * (1.0 - smoothstep(0.0, 0.5, r));
	}
	ALPHA = (soot * 0.72 + thin * 0.18) * fade * min(1.0, t * 30.0);
	ALBEDO = vec3(0.022, 0.016, 0.034) * ALPHA + glow * fade * (0.5 + 0.5 * flashes);
}
