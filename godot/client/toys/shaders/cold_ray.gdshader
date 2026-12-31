shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// One ribbon. World metres keep the twists the same size up close and across a room.
instance uniform float metres = 1.0;
instance uniform float wash = 0.0;
instance uniform float now = 0.0;
void fragment() {
	float x = UV.x * metres;
	float y = UV.y * 2.0 - 1.0;
	float wave = x * 6.8 - now * 19.0;
	float spiral = sin(wave) * (0.30 + 0.07 * sin(wave * 0.43));
	float stream = sin(13.0*x - 34.0*now + sin(wave));
	float frost = smoothstep(0.04, 0.5, x);
	float a = abs(y);
	float edge = fwidth(y) * 0.55;
	float core = 1.0 - smoothstep(0.075-edge, 0.14+edge, a + stream * 0.016);
	float mist = max(0.0, 1.0 - a) * (0.67 + 0.12*stream);
	float curl = min(abs(y-spiral), abs(y+spiral*0.85));
	float threads = (1.0 - smoothstep(0.01, 0.057+edge, curl)) * frost;
	vec3 tone = mix(vec3(0.025,0.42,1.0), vec3(0.21,0.15,1.0), wash);
	vec3 light = mix(tone, vec3(0.1,0.97,1.24), mist + threads * 0.35);
	ALBEDO = mix(light, vec3(1.2,1.45,1.6), max(core, threads * 0.65));
	ALPHA = clamp(mist * mist * 1.6 + core + threads*0.87, 0.0, 1.0);
}
