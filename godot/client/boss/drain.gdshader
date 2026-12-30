shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// The hole he comes out of and goes down: black water that turns, foam where it meets the rim (and him). A flat disc of radius 1.
uniform float open = 1.0;
uniform float waist = 0.0;                 // how wide he is where he stands in it, 0..1 of the disc
float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	if (r > open) discard;
	float a = atan(p.y, p.x);
	float e = r / max(open, 0.01);
	float arm = fract(a * 0.6366 + log(e + 0.08) * 1.7 + TIME * 1.35);
	float line = smoothstep(0.45, 0.55, arm) * (1.0 - smoothstep(0.75, 0.9, arm));
	vec3 deep = mix(vec3(0.004, 0.002, 0.012), vec3(0.03, 0.09, 0.12), smoothstep(0.2, 0.95, e));
	float lace = hash(floor(vec2(a * 14.0 - TIME * 5.0, e * 9.0)));
	float foam = smoothstep(0.86, 0.93, e + lace * 0.07);
	foam = max(foam, (1.0 - smoothstep(0.03, 0.1, abs(e - waist - 0.03 * sin(a * 7.0 + TIME * 8.0)))) * step(0.02, waist));
	ALBEDO = mix(deep + line * vec3(0.12, 0.3, 0.33) * e, vec3(0.75, 0.95, 0.9), clamp(foam, 0.0, 1.0));
	ALPHA = 1.0;
}
