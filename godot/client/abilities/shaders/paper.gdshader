shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://assets/shaders/world_light.gdshaderinc"
// A flat cut-out of somebody: printed colours, white border, cardboard back. ghost = 1 is the same shape as a dotted outline: the preview of a landing.
uniform sampler2D albedo_tex : source_color, hint_default_white, filter_linear_mipmap;
uniform vec3 albedo : source_color = vec3(1.0);
uniform float tinted = 0.0;                     // 1 = these are the clothes in the player's colour
uniform float use_vertex_color = 0.0;
uniform float border = 0.0;                     // metres, > 0 = this pass is the white border
uniform float ghost = 0.0;
instance uniform vec4 tint : source_color = vec4(1.0);
instance uniform float age = 0.0;
instance uniform float left = 1.0;              // seconds until it falls over
varying vec3 v_pos;
varying vec3 v_loc;
varying float v_flat;
void vertex() {
	v_loc = VERTEX;
	v_flat = abs(NORMAL.z);
	vec3 p = VERTEX;
	vec2 out_ = normalize(NORMAL.xy + vec2(1e-4));
	p.xy += out_ * border;
	p.z = p.z * 0.012 - border * 0.12;
	if (ghost < 0.5) {
		float land = exp(-age * 9.0) * sin(age * 34.0) * 0.22;       // wobbles after the owner has left
		float bend = land * p.y * p.y * 0.28;
		p.z += bend;
		float over = 1.0 - clamp(left / 0.22, 0.0, 1.0);              // then it tips on its back
		float a = -over * over * 1.5;
		p.yz = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * p.yz;
	}
	VERTEX = p;
	v_pos = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(v_pos, 1.0)); // always: written once, it counts for every figure
	// The preview is drawn in front of zombies: where I land matters more than who stands before it. It keeps its own depth, so it covers itself.
	if (ghost > 0.5) POSITION.z = mix(POSITION.z, POSITION.w, 0.35);
}
void fragment() {
	if (ghost > 0.5) {
		float line = step(v_flat, 0.16);                               // the outline of somebody, and moving stripes inside it
		float dash = step(0.42, fract((v_loc.y * 7.0 + v_loc.x * 4.0) - TIME * 1.4));
		if (line + dash < 0.5) discard;
		ALBEDO = tint.rgb * mix(1.1, 1.5, line);
	} else {
		vec3 c = albedo * texture(albedo_tex, UV).rgb;
		if (use_vertex_color > 0.5) c *= COLOR.rgb;
		c = mix(c, tint.rgb * (0.45 + 0.75 * dot(c, vec3(0.35))), tinted);
		c = floor(c * 5.0 + 0.5) / 5.0 * 0.6 + c * 0.4;                // printed, few inks
		if (border > 0.001) c = vec3(0.93, 0.91, 0.84);
		else if (!FRONT_FACING) c = vec3(0.55, 0.40, 0.24);
		vec3 n = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
		ALBEDO = c * (world_light(v_pos, vec3(n.x, 0.4, n.z)) + 0.34);
	}
}
