// Creatures, props and pool noodles of the special weapons: vertex paint, the world's light, a little light of their own and a soft rim,
// so they read at night. fade = 1 whole, 0 gone (moth bites, no sorting trouble). near = 1 for things in my own hands: close up their
// depth is squeezed so they never cut into a wall, further out they sit in the world like everything else.
#include "res://assets/shaders/world_light.gdshaderinc"
uniform float gain = 0.0;                                 // 1 = the surface is a lamp
#ifdef ATLAS
uniform sampler2D atlas : source_color, filter_linear_mipmap;
uniform sampler2D glow : source_color, hint_default_black, filter_linear_mipmap;
#endif
instance uniform float fade = 1.0;
instance uniform vec4 flash : source_color = vec4(0.0);   // rgb, a = how much
instance uniform float near = 0.0;
varying vec3 v_pos;
varying vec3 v_nrm;
#ifdef NOODLE
// A straight tube along the model's z (0..1), radius 1, bent over three points. All in world space, the node itself never moves.
instance uniform vec4 p_a;                                // xyz, w = radius there
instance uniform vec4 p_c;                                // the point it bends over, w = ripple
instance uniform vec4 p_b;                                // the end, w = radius
instance uniform vec4 dye : source_color = vec4(1.0, 0.5, 0.72, 1.0);
varying float v_along;
#endif
void vertex() {
#ifdef NOODLE
	float t = VERTEX.z, u = 1.0 - t;
	v_along = t * distance(p_a.xyz, p_b.xyz);
	vec3 way = normalize(2.0 * u * (p_c.xyz - p_a.xyz) + 2.0 * t * (p_b.xyz - p_c.xyz) + vec3(1e-4));
	vec3 side = normalize(cross(way, vec3(0.02, 1.0, 0.03)));
	vec3 up = cross(side, way);
	float r = mix(p_a.w, p_b.w, t) * (1.0 + p_c.w * sin(t * 30.0 - TIME * 44.0) * 4.0 * t * u);
	vec3 n = side * VERTEX.x + up * VERTEX.y;
	vec3 at = u * u * p_a.xyz + 2.0 * u * t * p_c.xyz + t * t * p_b.xyz + n * r;
	v_pos = at;
	v_nrm = normalize(n);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
	NORMAL = normalize(inverse(mat3(MODEL_MATRIX)) * v_nrm);
#else
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
#endif
	if (near > 0.5) Z_CLIP_SCALE = mix(0.12, 1.0, smoothstep(0.7, 2.6, distance(v_pos, CAMERA_POSITION_WORLD)));
}
#ifdef GHOST
// What an arm leaves behind for a moment where it was: see-through, one colour, strongest along its outline. fade = how much of it is left.
void fragment() {
	float rim = 1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	ALBEDO = flash.rgb * (0.75 + 0.6 * rim);
	ALPHA = fade * (0.35 + 0.65 * rim);
}
#else
float bite(vec2 p) {
	return fract(52.9829189 * fract(dot(floor(p), vec2(0.06711056, 0.00583715))));
}
void fragment() {
	if (fade < 0.999 && bite(FRAGCOORD.xy) >= fade) discard;
	vec3 c = COLOR.rgb;
#ifdef ATLAS
	c *= texture(atlas, UV).rgb;
#endif
#ifdef NOODLE
	c *= mix(dye.rgb, vec3(1.0, 0.93, 0.78), step(0.72, fract(v_along * 2.2 + 0.35 * UV.x + 0.1)));   // foam with a candy stripe
#endif
	vec3 lit = world_light(v_pos, v_nrm);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float sky = 0.5 + 0.5 * v_nrm.y;
	ALBEDO = mix(c, vec3(0.0), gain);
	EMISSION = mix(c * (lit + vec3(0.13, 0.14, 0.2) + 0.12 * sky) + (lit * 0.15 + vec3(0.12, 0.16, 0.34)) * rim, c * 2.3, gain);
#ifdef ATLAS
	EMISSION += texture(glow, UV).rgb * 1.6;
#endif
	EMISSION = mix(EMISSION, flash.rgb * 1.4, flash.a);
	ROUGHNESS = 0.6;
	SPECULAR = 0.4;
}
void light() {
	DIFFUSE_LIGHT += toy_ramp(dot(NORMAL, LIGHT)) * ATTENUATION * LIGHT_COLOR / PI;
}
#endif
