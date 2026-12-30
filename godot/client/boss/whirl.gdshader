shader_type canvas_item;
// Down the plughole (or up again): water closes over the picture from the rim, turns, and lets go.
uniform float k = 0.0;                     // 0 clear .. 1 closed .. 2 clear again
uniform float up = 0.0;
uniform vec2 screen = vec2(1920.0, 1080.0);
void fragment() {
	vec2 p = (UV - 0.5) * vec2(screen.x / screen.y, 1.0) * 2.0;
	float r = length(p);
	float shut = 1.0 - abs(k - 1.0);
	float a = atan(p.y, p.x) * mix(1.0, -1.0, up);
	float hole = mix(2.4, -0.25, smoothstep(0.0, 1.0, shut)) + 0.09 * sin(a * 5.0 + r * 6.0 - TIME * 9.0);
	float arm = fract(a * 0.4775 + log(r + 0.15) * 1.3 + TIME * 1.6);
	float line = smoothstep(0.35, 0.5, arm) * (1.0 - smoothstep(0.7, 0.85, arm));
	vec3 water = mix(vec3(0.01, 0.13, 0.2), vec3(0.05, 0.5, 0.55), line * 0.8 + 0.12 * r);
	float foam = 1.0 - smoothstep(0.02, 0.11, abs(r - hole - 0.05));
	COLOR = vec4(mix(water, vec3(0.86, 0.98, 0.95), foam), smoothstep(hole - 0.01, hole + 0.03, r));
}
