shader_type canvas_item;
render_mode unshaded;

uniform float strength = 0.6;
uniform float exposure = 1.0;
uniform float contrast = 1.0;
uniform float saturation = 1.0;
uniform vec3 shadow_tint = vec3(1.0);
uniform vec3 lamp_tint = vec3(1.0);

void fragment() {
	float l = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));
	vec3 cool = vec3(0.55, 0.62, 0.85) * shadow_tint;
	vec3 warm = vec3(1.05, 0.93, 0.79) * lamp_tint;
	vec3 tint = mix(cool, warm, smoothstep(0.32, 0.85, l));
	vec3 c = mix(vec3(l), COLOR.rgb, saturation) * mix(vec3(1.0), tint, strength);
	COLOR.rgb = clamp(((c - 0.5) * contrast + 0.5) * exposure, 0.0, 1.0);
}
