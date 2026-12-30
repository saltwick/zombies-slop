shader_type canvas_item;
// What I see with my head under water, or in a room full of steam. Under the HUD.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform vec4 tint : source_color = vec4(0.05, 0.45, 0.55, 1.0);
uniform float amount = 0.0;          // 0..1
uniform float cover = 0.5;           // how much of the picture the colour takes at 1
uniform float wobble = 0.012;
uniform float bubbles = 1.0;
uniform float aspect = 1.78;
float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 45758.5); }
float bubble(vec2 uv, float n, float speed, float seed) {
	vec2 p = vec2(uv.x * aspect, uv.y) * n;
	p.y += TIME * speed;
	vec2 g = floor(p);
	vec2 f = fract(p) - 0.5;
	float h = hash(g + seed);
	f += vec2(sin(TIME * 3.0 + h * 40.0) * 0.18, (h - 0.5) * 0.4);
	float r = 0.06 + 0.16 * fract(h * 7.3);
	float d = length(f);
	return step(0.62, h) * (smoothstep(r, r - 0.03, d) * 0.22 + smoothstep(0.035, 0.0, abs(d - r)) * 0.75 + smoothstep(0.05, 0.0, length(f + vec2(r * 0.4))) * 0.9);
}
void fragment() {
	vec2 uv = SCREEN_UV;
	uv += vec2(sin(uv.y * 16.0 + TIME * 4.0), cos(uv.x * 13.0 + TIME * 3.3)) * wobble * amount;
	vec3 c = texture(screen, clamp(uv, vec2(0.001), vec2(0.999))).rgb;
	float edge = smoothstep(0.25, 0.85, length((SCREEN_UV - 0.5) * vec2(1.1, 1.0)));
	c = mix(c, tint.rgb, clamp(cover + edge * 0.3, 0.0, 0.96) * amount);
	float b = (bubble(SCREEN_UV, 5.0, 1.5, 3.0) + bubble(SCREEN_UV, 9.0, 2.6, 9.0) + bubble(SCREEN_UV, 15.0, 3.6, 17.0) * 0.5) * bubbles * amount;
	COLOR = vec4(c + vec3(0.75, 0.97, 1.0) * min(b, 1.0) * 0.7, 1.0);
}
