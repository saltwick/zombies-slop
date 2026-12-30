shader_type spatial;
// Same rules as the crowd renderer: UV2.x*16 = accessory group, UV2.y = 1 optional.
// COLOR.rgb = cloth colour that ships in the glb, COLOR.a says which tint slot replaces it.
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D glow : source_color, filter_linear_mipmap;
uniform int mask = 65535;
uniform vec4 tint_a : source_color = vec4(0.0);
uniform vec4 tint_b : source_color = vec4(0.0);
uniform vec4 tint_skin : source_color = vec4(0.0);
uniform float glow_power = 2.2;
void vertex() {
	int g = int(UV2.x * 16.0 + 0.5);
	if (UV2.y > 0.5 && ((mask >> g) & 1) == 0) { VERTEX = vec3(0.0, -50.0, 0.0); }
}
void fragment() {
	vec3 c = COLOR.rgb;
	if (COLOR.a > 0.83) c = mix(c, tint_a.rgb, tint_a.a);
	else if (COLOR.a > 0.5) c = mix(c, tint_b.rgb, tint_b.a);
	else if (COLOR.a > 0.16) c = mix(c, tint_skin.rgb, tint_skin.a);
	ALBEDO = texture(atlas, UV).rgb * c;
	ROUGHNESS = 0.85;
	SPECULAR = 0.25;
	RIM = 0.25;
	EMISSION = texture(glow, UV).rgb * glow_power;
}
