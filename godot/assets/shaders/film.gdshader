shader_type canvas_item;
render_mode unshaded;

uniform float grain = 0.0;
uniform float vignette = 0.0;

void fragment() {
	vec2 d = (UV - 0.5) * 2.0;
	float edge = smoothstep(0.25, 2.0, dot(d, d)) * vignette;
	float n = fract(52.982 * fract(dot(floor(FRAGCOORD.xy) + floor(TIME * 16.0), vec2(0.06711056, 0.00583715)))) - 0.5;
	COLOR = vec4(vec3(step(0.0, n) * (1.0 - edge)), edge + abs(n) * grain);
}
