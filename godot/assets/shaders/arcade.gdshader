shader_type spatial;
render_mode cull_back, diffuse_lambert;
#include "res://assets/shaders/world_light.gdshaderinc"

uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
varying vec3 world_pos;
varying vec3 world_normal;
varying flat float kind;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = mat3(MODEL_MATRIX) * NORMAL;
	kind = UV2.y; // vinyl, marquee, CRT
}

void fragment() {
	vec2 pixel = UV;
	float glass = 1.0;
	if (kind > 1.5) {
		vec2 pos = (mod(pixel, 128.0) - vec2(64.0, 48.0)) / vec2(63.0, 47.0);
		vec2 corner = max(abs(pos) - vec2(0.91, 0.88), vec2(0.0));
		glass = (1.0 - 0.25 * dot(pos, pos)) * (1.0 - smoothstep(0.098, 0.123, length(corner)));
		float scan = 1.0 - smoothstep(0.4, 1.0, fwidth(pixel.y));
		glass *= 1.0 + 0.09 * scan * sin(pixel.y * PI);
		float frame = mod(floor(TIME * 3.0) + floor(pixel.y / 128.0), 8.0);
		pixel.x += frame * 128.0;
	}
	vec3 art = texture(atlas, pixel / 1536.0).rgb;
	vec3 print_color = kind > 1.5 ? vec3(0.012, 0.016, 0.029) : art;
	ALBEDO = print_color * 0.65;
	EMISSION = print_color * world_light(world_pos, world_normal) * 0.68;
	if (kind > 0.5) {
		EMISSION += art * power * glass * (kind > 1.5 ? 1.95 : 1.14);
	}
	ROUGHNESS = kind > 1.5 ? 0.36 : 0.7;
	SPECULAR = 0.2;
}
