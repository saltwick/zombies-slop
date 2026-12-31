// The painted light of the world. Any shader may include this: call WorldView.bind_light(material) once and add
// world_light(world_pos, world_normal) * ALBEDO to EMISSION. Two volumes: what always burns, and what needs the power.
uniform sampler3D light_base : filter_linear, repeat_disable, hint_default_black;
uniform sampler3D light_power : filter_linear, repeat_disable, hint_default_black;
uniform vec3 light_origin = vec3(0.0);
uniform vec3 light_scale = vec3(0.01);
uniform float power = 1.0;          // 0..1, flickers while the grid wakes up
uniform float light_gain = 1.0;
uniform float lamp_gain = 1.0;
uniform float outline_gain = 1.0;
uniform vec3 shadow_tint = vec3(1.0);
uniform vec3 lamp_tint = vec3(1.0);
uniform float dark = 0.0;           // 0 = today, 1 = the darker look (WorldLook)
uniform vec3 figure_rim = vec3(0.30, 0.42, 0.60);    // outline of bodies: the colour this room has none of, set by WorldView on entering

vec3 world_light(vec3 p, vec3 n) {
	// Half a metre out along the normal: surfaces that look at a lamp read a brighter voxel, so the volume shades form.
	vec3 uvw = (p + n * 0.62 - light_origin) * light_scale;
	vec3 far = (p + n * 1.5 - light_origin) * light_scale;
	vec3 l = texture(light_base, uvw).rgb * 0.65 + texture(light_base, far).rgb * 0.35;
	if (power > 0.001) {
		l += (texture(light_power, uvw).rgb * 0.65 + texture(light_power, far).rgb * 0.35) * power;
	}
	if (dark > 0.0) {
		// Light stays where the lamps are: what was dim sinks into cold blue, what was bright stays warm.
		float m = max(l.r, max(l.g, l.b));
		float pool = smoothstep(0.05, 1.15, m);
		l = mix(l, l * mix(0.24, 1.10, pool) * mix(shadow_tint * vec3(0.50, 0.82, 1.45), lamp_tint * vec3(1.10, 0.97, 0.80), pool), dark);
	}
	return l * light_gain * lamp_gain;
}

// Light ramp of the whole game: soft step instead of a flat cosine, keeps shadows.
float toy_ramp(float ndl) {
	return mix(clamp(ndl, 0.0, 1.0), smoothstep(-0.08, 0.5, ndl), 0.55);
}

// What makes a body stand out from the wall behind it. ndv = normal * view, dist = metres to the eye. Near: a thin edge. From 8 m on the edge gets wide
// and strong and the body a little brighter, because at 20 m only the outline is left to see. Works on every quality level.
vec3 figure_light(vec3 albedo, float ndv, float dist) {
	float far = smoothstep(5.0, 17.0, dist);
	float edge = pow(1.0 - clamp(ndv, 0.0, 1.0), mix(2.7, 1.35, far));
	return outline_gain * figure_rim * edge * mix(mix(0.42, 0.30, dark), mix(1.0, 0.85, dark), far) + albedo * far * mix(0.32, 0.20, dark);
}
