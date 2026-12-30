shader_type spatial;
render_mode cull_back;
// The big tube of a water slide, everything that is not see-through. COLOR = paint (linear). UV = (round the tube 0..1, 0 = lowest line; metres along it).
// UV2.x = what it is: 0 outside, 1 inside, 2 steel and flanges, 3 light rings inside, 4 painted plate. UV2.y = how much daylight falls in from a clear section next to it.
#include "res://assets/shaders/world_light.gdshaderinc"
uniform sampler2D grime : filter_linear_mipmap, repeat_enable;
uniform vec3 stripe : source_color = vec3(1.0, 0.96, 0.86);
uniform float wound = 0.115;            // turns of the painted ribbon per metre
uniform float show_ribbon = 1.0;
varying vec3 v_pos;
varying vec3 v_nrm;
varying float v_in;             // 1 = inside: lamps outside only shine through a little
void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
}
void fragment() {
	vec3 c = COLOR.rgb;
	float kind = floor(UV2.x + 0.5);
	float leak = UV2.y;
	vec4 g = texture(grime, vec2(UV.x * 3.0, UV.y * 0.22));
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float rough = 0.24;
	vec3 glow = vec3(0.0);
	if (kind < 0.5) {
		// a painted ribbon winds round the outside, with two thin lines next to it
		float w = abs(fract(UV.x - UV.y * wound) - 0.5);
		float aa = fwidth(UV.x) * 1.2 + 0.002;
		float ribbon = 1.0 - smoothstep(0.075, 0.075 + aa, w);
		ribbon = max(ribbon, (1.0 - smoothstep(0.012, 0.012 + aa, abs(w - 0.108))));
		c = mix(c, stripe, ribbon * show_ribbon);
		c *= mix(0.84, 1.04, smoothstep(0.25, 0.75, g.r));
		c *= mix(0.72, 1.0, smoothstep(-1.0, 0.15, v_nrm.y));       // belly in its own shade
	} else if (kind < 1.5) {
		// wet fibreglass from inside: the shell glows a little with the light outside, more towards the top and next to the clear sections
		float top = smoothstep(0.12, 0.5, abs(fract(UV.x + 0.5) - 0.5));
		float ribs = 0.5 + 0.5 * sin(UV.y * 25.13);
		c *= mix(0.80, 1.0, smoothstep(0.2, 0.8, g.g)) * mix(0.94, 1.0, ribs);
		vec3 out_light = world_light(v_pos - v_nrm * 1.6, -v_nrm);
		float amount = dot(out_light, vec3(0.3, 0.59, 0.11));
		glow = c * (vec3(0.10) + min(amount, 1.6) * vec3(0.55)) * mix(0.30, 1.0, top) + c * vec3(0.75, 0.95, 1.0) * leak * 0.55;
		rough = 0.10;
	} else if (kind < 2.5) {
		c *= mix(0.8, 1.05, g.r);
		rough = 0.38;
	} else if (kind < 3.5) {
		float run = fract(UV.y * 0.045 - TIME * 0.55);               // a light runs down ahead of you
		glow = c * (0.75 + 1.7 * smoothstep(0.80, 1.0, run)) * mix(0.45, 1.0, power);
	} else {
		c *= mix(0.82, 1.03, g.b);
		rough = 0.45;
	}
	if (dark > 0.0) {
		float grey = dot(c, vec3(0.3, 0.59, 0.11));
		c = mix(c, mix(vec3(grey), c, 0.86) * mix(0.66, 0.92, smoothstep(-0.8, 0.5, v_nrm.y)), dark);
	}
	vec3 lit = world_light(v_pos, v_nrm);
	float ndl = max(dot(NORMAL, normalize(VIEW + vec3(0.0, 0.8, 0.0))), 0.0);
	v_in = kind == 1.0 ? 1.0 : 0.0;
	ALBEDO = c;
	EMISSION = c * lit + lit * rim * 0.28 + lit * pow(ndl, 60.0) * 0.35 * (1.0 - rough) + glow;
	ROUGHNESS = rough;
	SPECULAR = 0.5;
}
void light() {
	DIFFUSE_LIGHT += toy_ramp(dot(NORMAL, LIGHT)) * ATTENUATION * LIGHT_COLOR / PI * mix(1.0, 0.22, v_in);
	SPECULAR_LIGHT += pow(max(dot(NORMAL, normalize(VIEW + LIGHT)), 0.0), mix(140.0, 10.0, ROUGHNESS)) * (1.0 - ROUGHNESS) * ATTENUATION * LIGHT_COLOR * SPECULAR_AMOUNT * step(0.0, dot(NORMAL, LIGHT)) * mix(1.0, 0.12, v_in);
}
