shader_type spatial;
render_mode cull_disabled;
// Small thrown and flying things: one colour, maybe a second one in stripes round the middle.
uniform vec4 paint : source_color = vec4(1.0);
uniform vec4 stripe : source_color = vec4(0.0);
uniform float glow = 0.0;
varying vec3 own;
void vertex() {
	own = VERTEX;
}
void fragment() {
	vec3 c = paint.rgb;
	if (stripe.a > 0.5) {
		c = mix(c, stripe.rgb, step(0.5, fract(atan(own.y, own.x) * 0.9549 + length(own.xy) * 1.2)));
	}
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	ALBEDO = c;
	EMISSION = c * (0.35 + glow) + edge * vec3(0.12);
	ROUGHNESS = 0.35;
}
void light() {
	DIFFUSE_LIGHT += (0.2 + 0.8 * smoothstep(-0.1, 0.2, dot(NORMAL, LIGHT))) * ATTENUATION * LIGHT_COLOR / PI;
}
